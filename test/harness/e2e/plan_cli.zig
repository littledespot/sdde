const std = @import("std");
const c = @import("contracts.zig");
const cli = @import("cli.zig");
const fixture = @import("fixture.zig");
const plan_case = @import("plan_case.zig");
const plan_report = @import("plan_report.zig");
const plan_run = @import("plan_run.zig");
const reports = @import("report.zig");
pub const output_root = "zig-out/e2e-plan";

pub fn main(init: std.process.Init) !void {
    if (!try command(init)) std.process.exit(1);
}

fn command(init: std.process.Init) !bool {
    const io = init.io;
    const allocator = init.arena.allocator();
    var iterator = try std.process.Args.Iterator.initAllocator(init.minimal.args, allocator);
    defer iterator.deinit();
    _ = iterator.skip();
    var arguments: std.ArrayList([]const u8) = .empty;
    while (iterator.next()) |argument| try arguments.append(allocator, argument);
    if (arguments.items.len == 1 and std.mem.eql(u8, arguments.items[0], "--help")) {
        try std.Io.File.stdout().writeStreamingAll(io, "Usage: zig build e2e-plan -- --case <relative-plan.case.json>\nRuns the real LLM selected by the case's .sddtoolkit.json on the Plan workflow, over a project that holds a published specification, and captures the plan it publishes. The run is never accepted here and the command always exits nonzero: /evaluate-plan-e2e judges the retained plan offline and applies its judgment with zig build adjudicate-plan. The harness makes no judge call. This command makes live API calls. Live generation permits only the cost policy's tuples (" ++ @import("../model_cost_policy.zig").generation_tuples ++ "). Each configured slot's provider needs its test key: " ++ @import("../environment.zig").generation_key_help ++ "; load .env.e2e explicitly before running. Retains one UTC-dated run under zig-out/e2e-plan.\n");
        return true;
    }
    const case_path = cli.parse(arguments.items) catch {
        try std.Io.File.stderr().writeStreamingAll(io, "Select exactly one E2E case with --case; use --help.\n");
        return false;
    };
    const parent = try @import("../../../src/adapters/filesystem/directory_access.zig").ensure(io, .cwd(), output_root);
    defer parent.close(io);
    const run = try @import("run_directory.zig").Run.create(io, parent);
    defer run.close(io);
    const output = try reports.Output.reserve(io, run.dir);
    defer output.close(io);
    var evidence: c.Report = .{ .started_at_utc = &run.started_at_utc, .execution_id = &run.name, .case_source = case_path, .status = .input_invalid };
    evidence.build = .{
        .source = (try @import("../contracts.zig").decode(@import("../../../build/provenance.zig").Bundle, allocator, @embedFile("build_provenance"))).identity,
        .zig_version = @import("builtin").zig_version_string,
        .target = @tagName(@import("builtin").cpu.arch) ++ "-" ++ @tagName(@import("builtin").os.tag) ++ "-" ++ @tagName(@import("builtin").abi),
        .optimize = @tagName(@import("builtin").mode),
    };
    var plan: ?[]const u8 = null;
    execute(io, allocator, init.environ_map, case_path, run.dir, run.project, &evidence, &plan) catch |err| {
        if (evidence.status != .input_invalid) evidence.status = .harness_error;
        evidence.diagnostic = @errorName(err);
    };
    return try finish(io, allocator, output, evidence, plan, output_root, &run.name, .stdout(), .stderr());
}

/// Reports the run, and says whether the command succeeded. A plan is never accepted here: acceptance comes only from a
/// judgment applied afterwards, offline, to the retained report (`zig build adjudicate-plan`), so the command never
/// succeeds, however completely the run published; a report that could not be finalized is told apart on the error stream.
pub fn finish(io: std.Io, allocator: std.mem.Allocator, output: reports.Output, evidence: c.Report, plan: ?[]const u8, root: []const u8, run: []const u8, stdout: std.Io.File, stderr: std.Io.File) !bool {
    const report = plan_report.Report.project(evidence, plan);
    var report_error: ?[]const u8 = null;
    plan_report.save(output, io, allocator, report, root, run) catch |err| {
        report_error = @errorName(err);
    };
    const message = try plan_report.terminal(allocator, report, root, run);
    defer allocator.free(message);
    try stdout.writeStreamingAll(io, message);
    if (report_error) |cause| {
        try stderr.writeStreamingAll(io, "E2E report finalization failed: ");
        try stderr.writeStreamingAll(io, cause);
        try stderr.writeStreamingAll(io, ". report.json and report.md may be incomplete; inspect the retained workflow result and events.\n");
    }
    return false;
}

fn execute(io: std.Io, allocator: std.mem.Allocator, environment: *const std.process.Environ.Map, case_path: []const u8, run: std.Io.Dir, project: std.Io.Dir, evidence: *c.Report, plan: *?[]const u8) !void {
    const case_bytes = try @import("../files.zig").read(io, allocator, .cwd(), case_path);
    try @import("../output.zig").write(io, run, "case.json", case_bytes);
    const selected = try plan_case.parse(allocator, case_bytes);
    evidence.case_id = selected.id;
    evidence.workflow_id = selected.workflow_id;
    const captured = try fixture.captureProject(io, allocator, .cwd(), selected.config, selected.directories, selected.files);
    const evaluation = try fixture.captureEvaluation(io, allocator, .cwd(), selected.evaluation_case, captured.files);
    try plan_case.validateEvaluation(selected, evaluation);
    evidence.evaluation_case_id = evaluation.case.id;
    try @import("../output.zig").write(io, run, "inputs.json", try std.json.Stringify.valueAlloc(allocator, captured, .{ .whitespace = .indent_2 }));
    try fixture.materializeProject(io, project, captured);
    var generation_config = try @import("../../../src/domain/engine_config_decode.zig").decode(allocator, captured.config);
    defer generation_config.deinit();
    try @import("../model_cost_policy.zig").requireConfiguredSlots(&generation_config.value().models);
    // Adjudication applies the rubric threshold, so a rubric without one could never accept this run; stop before any
    // billed send.
    if (evaluation.rubric.pass_threshold_percent == null) {
        evidence.status = .threshold_unconfigured;
        evidence.diagnostic = "ACCEPTANCE_THRESHOLD_UNCONFIGURED";
        return;
    }
    const generation_keys = try @import("../environment.zig").generationKeys(environment, &generation_config.value().models);
    try std.Io.File.stdout().writeStreamingAll(io, "Planning with the selected project's configured LLM...\n");
    const secrets = try @import("../environment.zig").secrets(allocator, generation_keys);
    const store: @import("../evidence.zig").Store = .{ .io = io, .allocator = allocator, .run = run, .secrets = secrets };
    const reconstruction = try @import("build_evidence.zig").save(store, @embedFile("build_provenance"));
    evidence.build.?.inputs_file = "build-inputs.json";
    evidence.build.?.reconstruction = reconstruction;
    const published = try plan_run.run(io, allocator, project, selected, captured, generation_keys, store, evidence, .{});
    // A source that changed while the run was in flight is not what the run planned from, or what it is judged on.
    const current = try @import("../files.zig").read(io, allocator, .cwd(), case_path);
    defer allocator.free(current);
    var changed = !std.mem.eql(u8, current, case_bytes);
    fixture.verifyProject(io, allocator, .cwd(), captured) catch |err| switch (err) {
        error.FixtureChanged => changed = true,
        else => return err,
    };
    fixture.verifyEvaluation(io, allocator, .cwd(), evaluation) catch |err| switch (err) {
        error.FixtureChanged => changed = true,
        else => return err,
    };
    if (changed) {
        evidence.status = .fixture_changed;
        evidence.diagnostic = "SOURCE_FIXTURE_CHANGED";
        return;
    }
    try plan_run.attachEvaluation(allocator, evidence, evaluation, published);
    if (published) |found| plan.* = found.path;
}
