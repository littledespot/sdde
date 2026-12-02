//! Explicit development invocation. Supplied artifacts never imply engine success.
const std = @import("std");
const c = @import("contracts.zig");
const files = @import("files.zig");
const configuration = @import("configuration.zig");
const environment = @import("environment.zig");
const reports = @import("report.zig");
const qualification = @import("grader_qualification.zig");
const gate = @import("acceptance_gate.zig");
const directories = @import("../../src/adapters/filesystem/directory_access.zig");
pub const Options = struct { case: []const u8, spec: []const u8, config: []const u8, output: []const u8 };
pub fn parse(args: []const []const u8) error{InvalidArguments}!Options {
    var selected: ?[]const u8 = null;
    var spec: ?[]const u8 = null;
    var config: ?[]const u8 = null;
    var output: ?[]const u8 = null;
    var live = false;
    var index: usize = 0;
    while (index < args.len) : (index += 1) {
        const name = args[index];
        if (std.mem.eql(u8, name, "--live")) {
            if (live) return error.InvalidArguments;
            live = true;
            continue;
        }
        if (index + 1 == args.len) return error.InvalidArguments;
        const value = args[index + 1];
        c.path(value) catch return error.InvalidArguments;
        const slot = if (std.mem.eql(u8, name, "--case")) &selected else if (std.mem.eql(u8, name, "--spec")) &spec else if (std.mem.eql(u8, name, "--config")) &config else if (std.mem.eql(u8, name, "--output")) &output else return error.InvalidArguments;
        if (slot.* != null) return error.InvalidArguments;
        slot.* = value;
        index += 1;
    }
    if (!live) return error.InvalidArguments;
    return .{ .case = selected orelse return error.InvalidArguments, .spec = spec orelse return error.InvalidArguments, .config = config orelse return error.InvalidArguments, .output = output orelse return error.InvalidArguments };
}

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const a = init.arena.allocator();
    var iterator = try std.process.Args.Iterator.initAllocator(init.minimal.args, a);
    defer iterator.deinit();
    _ = iterator.skip();
    var args: std.ArrayList([]const u8) = .empty;
    while (iterator.next()) |arg| try args.append(a, arg);
    if (args.items.len == 1 and std.mem.eql(u8, args.items[0], "--help")) {
        try std.Io.File.stdout().writeStreamingAll(io, "Usage: zig build evaluate-spec -- --case <relative-json> --spec <relative-md> --config <relative-json> --output <existing-relative-directory> --live\nAll paths are relative to the current directory. Live execution sends source/spec/rubric to the selected provider and may incur charges. Explicitly set TEST_EVALUATION_PROVIDER=bedrock, TEST_EVALUATION_MODEL=openai.gpt-oss-20b-1:0, TEST_EVALUATION_REGION=ap-southeast-2, TEST_EVALUATION_FAMILY=gpt-oss and TEST_AWS_BEARER_TOKEN_BEDROCK. GPT-OSS-20B judge settings may select low, medium or high reasoning_effort; temperature follows the registered provider controls. No .env file is loaded automatically.\n");
        return;
    }
    const options = parse(args.items) catch return fail(io, "Invalid arguments; use --help. No API call made.");
    const config_bytes = files.read(io, a, .cwd(), options.config) catch return fail(io, "Evaluator configuration is unavailable. No API call made.");
    const selection = environment.selection(init.environ_map) catch |err| return fail(io, if (err == error.DisallowedTestModel)
        "Live judge model rejected by the test cost policy. Explicitly select TEST_EVALUATION_PROVIDER=bedrock, TEST_EVALUATION_MODEL=openai.gpt-oss-20b-1:0, TEST_EVALUATION_REGION=ap-southeast-2 and TEST_EVALUATION_FAMILY=gpt-oss. No API call made."
    else
        "Invalid TEST_EVALUATION_PROVIDER, TEST_EVALUATION_MODEL, TEST_EVALUATION_REGION or TEST_EVALUATION_FAMILY. No API call made.");
    const config = configuration.parse(a, config_bytes, selection) catch return fail(io, "Invalid evaluator settings or unavailable native-schema capability. GPT-OSS-20B requires a supported reasoning effort and registered provider controls. No API call made.");
    const key = environment.credential(init.environ_map, selection.api) catch |err| return fail(io, try std.fmt.allocPrint(a, "{s} is {s}. No API call made.", .{ environment.credentialName(selection.api), switch (err) {
        error.MissingTestApiKey => "missing",
        error.InvalidTestApiKey => "invalid",
    } }));
    var random: [16]u8 = undefined;
    try io.randomSecure(&random);
    const id = try std.fmt.allocPrint(a, "eval-{s}", .{std.fmt.bytesToHex(random, .lower)});
    const inputs = files.capture(io, a, .cwd(), options.case, options.spec, id, .{
        .origin = .supplied,
        .workflow_status = .not_run,
        .execution_id = null,
        .models = &.{},
    }) catch return fail(io, "Invalid or unavailable case, rubric, source or specification. No API call made.");
    const declared = inputs.case.grading_qualification orelse return fail(io, "The case declares no grader qualification. No API call made.");
    const grader = try qualification.inspect(io, a, .cwd(), declared, inputs.case, inputs.rubric_bytes, inputs.sources, config);
    const output = directories.open(io, .cwd(), options.output) catch return fail(io, "Output must be an existing safe directory. No API call made.");
    defer output.close(io);
    // Exclusive new reports cannot overwrite source/spec/clarification files.
    const json_name = try std.fmt.allocPrint(a, "{s}.json", .{id});
    const md_name = try std.fmt.allocPrint(a, "{s}.md", .{id});
    const json_file = output.createFile(io, json_name, .{ .exclusive = true, .permissions = .fromMode(0o600) }) catch return fail(io, "Cannot create a new report. No API call made.");
    defer json_file.close(io);
    const md_file = output.createFile(io, md_name, .{ .exclusive = true, .permissions = .fromMode(0o600) }) catch return fail(io, "Cannot create the report view. No API call made; an empty JSON report may remain.");
    defer md_file.close(io);
    // Every supplied-spec evaluation gets its own exclusive raw exchange store.
    try output.createDir(io, id, .default_dir);
    const evidence_dir = try directories.open(io, output, id);
    defer evidence_dir.close(io);
    const store: @import("evidence.zig").Store = .{ .io = io, .allocator = a, .run = evidence_dir, .secrets = &.{key} };
    var result = @import("live.zig").run(io, a, config, key, inputs, store) catch return fail(io, "Evaluator aborted; reserved report files may be incomplete. No quality result is available.");
    result.grader_qualification = grader;
    if (result.outcome == .evaluated) {
        // Supplied artifacts do not prove their generator identity. Calibration
        // retains raw judgments while acceptance remains explicitly unresolved.
        result.acceptance = gate.from(inputs.rubric, result.outcome.evaluated, if (grader == .qualified) .qualified else .unresolved);
    }
    if (!try unchanged(io, a, options, inputs, config_bytes, config, grader)) {
        result.acceptance.qualification = .unresolved;
        result.acceptance.decision = .input_changed;
    }
    try json_file.writeStreamingAll(io, try reports.json(a, result));
    try json_file.sync(io);
    try md_file.writeStreamingAll(io, try reports.markdown(a, result));
    try md_file.sync(io);
    const message = try std.fmt.allocPrint(a, "Evaluation report: {s}/{s}\nModel exchanges: {s}/{s}\n", .{ options.output, md_name, options.output, id });
    try std.Io.File.stdout().writeStreamingAll(io, message);
    switch (result.outcome) {
        .evaluator_error => std.process.exit(1),
        // A model-scored decision is always unresolved pending human adjudication.
        .evaluated => std.process.exit(2),
    }
}
fn unchanged(io: std.Io, a: std.mem.Allocator, options: Options, inputs: c.Capture, config_bytes: []const u8, config: configuration.Config, grader: qualification.Evidence) !bool {
    const current = files.capture(io, a, .cwd(), options.case, options.spec, inputs.evaluation_id, inputs.generation) catch |err| return switch (err) {
        error.OutOfMemory, error.Cancelled => err,
        else => false,
    };
    const current_grader = qualification.inspect(io, a, .cwd(), current.case.grading_qualification orelse return false, current.case, current.rubric_bytes, current.sources, config) catch |err| return switch (err) {
        error.OutOfMemory, error.Cancelled => err,
        else => false,
    };
    const current_config = files.read(io, a, .cwd(), options.config) catch |err| return switch (err) {
        error.OutOfMemory, error.Cancelled => err,
        else => false,
    };
    return std.mem.eql(u8, try std.json.Stringify.valueAlloc(a, current, .{}), try std.json.Stringify.valueAlloc(a, inputs, .{})) and
        std.mem.eql(u8, try std.json.Stringify.valueAlloc(a, grader, .{}), try std.json.Stringify.valueAlloc(a, current_grader, .{})) and
        std.mem.eql(u8, config_bytes, current_config);
}
fn fail(io: std.Io, message: []const u8) !void {
    try std.Io.File.stderr().writeStreamingAll(io, message);
    try std.Io.File.stderr().writeStreamingAll(io, "\n");
    std.process.exit(1);
}
