//! The Plan E2E report. A run's evidence is projected into the Spec report type by the code both runs share, and this
//! report keeps the members that say what happened to a plan: the outcome, the calls and tokens, the rejections and the
//! diagnostics, with each member's type the Spec report's own. Spec-only members, the specification, its sources and the
//! rubric, have no member here.
const std = @import("std");
const c = @import("contracts.zig");
const reports = @import("report.zig");

pub const Schema = enum { @"plan-e2e-report/v2" };

pub const Report = struct {
    schema: Schema = .@"plan-e2e-report/v2",
    origin: enum { live } = .live,
    started_at_utc: []const u8,
    build: ?c.Build = null,
    execution_id: ?[]const u8 = null,
    case_source: ?[]const u8 = null,
    case_id: ?[]const u8 = null,
    evaluation_case_id: ?[]const u8 = null,
    workflow_id: ?[]const u8 = null,
    status: c.Status,
    workflow_outcome: ?@import("../../../src/domain/workflow.zig").OutcomeTag = null,
    /// The published plan, relative to the run's `project/`. Null unless the run published one that the oracle confirmed.
    plan: ?[]const u8 = null,
    /// Whether a published plan is any good is judged outside the harness, from `evaluation_inputs` and a
    /// `plan-adjudication-record/v1`, which this report never holds.
    semantic: enum { not_assessed } = .not_assessed,
    /// The exact case, rubric, sources and plan a judge is given. Null unless the run published a plan the oracle confirmed.
    /// The judgment contract names the document it judges `specification`: here it is the plan.
    evaluation_inputs: ?@import("../contracts.zig").Capture = null,
    terminal_step: ?[]const u8 = null,
    terminal_rejection: ?c.TerminalRejection = null,
    first_cause: ?c.FirstCause = null,
    last_operation_rejection: ?@import("../../../src/domain/workflow_execution.zig").OperationRejection = null,
    model_calls: usize = 0,
    not_sent_operations: usize = 0,
    token_accounting: ?@import("../../../src/domain/workflow_token_accounting.zig").Snapshot = null,
    retry_settings: []const @import("../../../src/domain/workflow_retry.zig").Observation = &.{},
    attempts: []const c.Attempt = &.{},
    models: []const @import("../contracts.zig").GenerationModel = &.{},
    total_tokens: u128 = 0,
    last_model_usage: ?@import("../../../src/domain/llm_provider_operation.zig").ProviderUsage = null,
    usage_complete: bool = true,
    diagnostic: ?[]const u8 = null,
    provider_diagnostic: ?[]const u8 = null,
    provider_content_diagnostic: ?@import("../../../src/domain/llm_provider_operation.zig").ProviderContentDiagnostic = null,
    model_diagnostic: ?[]const u8 = null,
    last_protocol_rejection: ?c.ProtocolRejection = null,
    last_provider_rejection: ?c.ProviderRejection = null,
    first_native_rejection: ?c.NativeRejection = null,
    corrections: []const c.Correction = &.{},
    outstanding_work: []const c.WorkLink = &.{},
    last_model_step: ?[]const u8 = null,
    last_model_origin: ?@import("../../../src/domain/model_candidate_origin.zig").Origin = null,
    provider_origin: ?@import("../../../src/domain/model_candidate_origin.zig").Origin = null,
    exchange_evidence: ?c.ExchangeEvidence = null,
    repairs: []const @import("../../../src/domain/atomic_repair.zig").Merge = &.{},
    candidate_model_call: ?usize = null,
    candidate_model_step: ?[]const u8 = null,
    candidate_model_output: ?[]const u8 = null,
    candidate_error: ?@import("../../../src/domain/candidate_validation_diagnostic.zig").Diagnostic = null,
    retry_error: ?@import("../../../src/domain/workflow_retry.zig").Exhaustion.Description = null,
    schema_error: ?@import("../../../src/domain/model_schema_diagnostic.zig").Description = null,
    json_error: ?@import("../../../src/domain/strict_json.zig").Diagnostic = null,
    composition_error: ?@import("../../../src/domain/model_text_composition.zig").Diagnostic = null,
    events_file: ?[]const u8 = null,
    evidence_root: ?[]const u8 = null,
    evidence_error: ?[]const u8 = null,
    last_model_call: ?usize = null,
    last_model_output: ?[]const u8 = null,
    publication_check: c.PublicationCheck = .not_run,

    /// Plan's own members, which the evidence the runs share doesn't carry.
    const own = [_][]const u8{ "schema", "origin", "plan", "semantic" };

    /// The members of the shared evidence that this report keeps, copied as the Spec report holds them.
    pub fn project(evidence: c.Report, plan: ?[]const u8) Report {
        var report: Report = .{ .started_at_utc = evidence.started_at_utc, .status = evidence.status, .plan = plan };
        inline for (std.meta.fields(Report)) |field| {
            if (comptime for (own) |name| {
                if (std.mem.eql(u8, name, field.name)) break true;
            } else false) continue;
            if (field.type != @FieldType(c.Report, field.name)) @compileError("the Plan report member " ++ field.name ++ " is not the shared evidence's type");
            @field(report, field.name) = @field(evidence, field.name);
        }
        return report;
    }
};

pub fn save(output: reports.Output, io: std.Io, allocator: std.mem.Allocator, report: Report, root: []const u8, run: []const u8) !void {
    const json = try std.json.Stringify.valueAlloc(allocator, report, .{ .whitespace = .indent_2 });
    defer allocator.free(json);
    const text = try terminal(allocator, report, root, run);
    defer allocator.free(text);
    const markdown = try std.fmt.allocPrint(allocator, "# Plan E2E report\n\n```text\n{s}```\n", .{text});
    defer allocator.free(markdown);
    try output.json.writeStreamingAll(io, json);
    try output.json.sync(io);
    try output.markdown.writeStreamingAll(io, markdown);
    try output.markdown.sync(io);
}

/// What the launch prints: the outcome, where the plan is, what went wrong and where the evidence is.
pub fn terminal(allocator: std.mem.Allocator, report: Report, root: []const u8, run: []const u8) ![]const u8 {
    var out: std.Io.Writer.Allocating = .init(allocator);
    defer out.deinit();
    const writer = &out.writer;
    try writer.print("E2E result: {s}\n", .{@tagName(report.status)});
    try writer.print("Plan publication: {s}\n", .{@tagName(report.publication_check)});
    try writer.writeAll("Plan acceptance: not assessed; judge the plan offline with /evaluate-plan-e2e\n");
    if (report.plan) |path| try writer.print("Plan: {s}/{s}/project/{s}\n", .{ root, run, path });
    try writer.print("Model calls: {d}; tokens: {d}\n", .{ report.model_calls, report.total_tokens });
    const fields = [_]struct { label: []const u8, value: ?[]const u8 }{
        .{ .label = "Terminal step", .value = report.terminal_step },
        .{ .label = "Model step", .value = report.last_model_step },
        .{ .label = "Candidate source step", .value = report.candidate_model_step },
        .{ .label = "Engine/harness error", .value = report.diagnostic },
        .{ .label = "Provider error", .value = report.provider_diagnostic },
        .{ .label = "Model validation error", .value = report.model_diagnostic },
        .{ .label = "Evidence capture error", .value = report.evidence_error },
    };
    for (fields) |field| if (field.value) |value| {
        try writer.print("{s}: ", .{field.label});
        // JSON escaping prevents model and configuration text from injecting terminal controls.
        try std.json.Stringify.value(value, .{}, writer);
        try writer.writeByte('\n');
    };
    if (report.terminal_rejection) |rejection| {
        try writer.writeAll("Runner rejection: ");
        try std.json.Stringify.value(rejection, .{}, writer);
        try writer.writeByte('\n');
    }
    if (report.retry_error) |diagnostic| {
        try writer.writeAll("Retry exhaustion: ");
        try std.json.Stringify.value(diagnostic, .{}, writer);
        try writer.writeByte('\n');
    }
    if (report.candidate_error) |diagnostic| {
        try writer.writeAll("Candidate validation: ");
        try std.json.Stringify.value(diagnostic, .{}, writer);
        try writer.writeByte('\n');
    }
    if (report.schema_error) |diagnostic| {
        try writer.writeAll("Schema validation: ");
        try std.json.Stringify.value(diagnostic, .{}, writer);
        try writer.writeByte('\n');
    }
    if (report.last_model_output) |path| try writer.print("Model output: {s}/{s}/{s}\n", .{ root, run, path });
    if (report.candidate_model_output) |path| try writer.print("Candidate source output: {s}/{s}/{s}\n", .{ root, run, path });
    if (report.events_file) |path| try writer.print("Events: {s}/{s}/{s}\n", .{ root, run, path });
    try writer.print("Report: {s}/{s}/report.md\nDetails: {s}/{s}/report.json\n", .{ root, run, root, run });
    return out.toOwnedSlice();
}

test "a report keeps the members of the shared evidence under the Spec report's own types, and no Spec-only member" {
    var evidence: c.Report = .{ .started_at_utc = "2026-12-02T00:00:00Z", .status = .generated, .workflow_outcome = .ok, .model_calls = 3, .total_tokens = 900 };
    evidence.diagnostic = "Example";
    evidence.specification = "specs/x/spec.md";
    const kept = Report.project(evidence, "specs/x/plan.md");
    try std.testing.expectEqual(c.Status.generated, kept.status);
    try std.testing.expectEqual(@as(usize, 3), kept.model_calls);
    try std.testing.expectEqual(@as(u128, 900), kept.total_tokens);
    try std.testing.expectEqualStrings("Example", kept.diagnostic.?);
    try std.testing.expectEqualStrings("specs/x/plan.md", kept.plan.?);
    // The judge's inputs are kept, and the Spec members that name a specification or hold an acceptance are not.
    try std.testing.expect(@hasField(Report, "evaluation_inputs") and !@hasField(Report, "specification") and !@hasField(Report, "acceptance"));
    // Terminal and file text never depend on model text unescaped, and name the plan only through the run's project.
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const text = try terminal(arena.allocator(), kept, "zig-out/e2e-plan", "run");
    try std.testing.expect(std.mem.indexOf(u8, text, "Plan: zig-out/e2e-plan/run/project/specs/x/plan.md\n") != null);
    try std.testing.expect(std.mem.indexOf(u8, text, "Plan acceptance: not assessed") != null);
    const json = try std.json.Stringify.valueAlloc(arena.allocator(), kept, .{});
    try std.testing.expect(std.mem.indexOf(u8, json, "\"schema\":\"plan-e2e-report/v2\"") != null);
}
