const std = @import("std");
const adjudication = @import("plan_adjudication.zig");
const shared = @import("adjudication.zig");
const plan_report = @import("e2e/plan_report.zig");
const judgment = @import("judgment.zig");
const fixture = @import("e2e/acceptance_test.zig");

/// A completed Plan run's report over the synthetic evidence the Spec gate tests use: the same capture, models and
/// execution, with the published plan named.
fn completed(a: std.mem.Allocator) !plan_report.Report {
    return plan_report.Report.project(try fixture.completed(a), "specs/mock/plan.md");
}

fn record(a: std.mem.Allocator, proposal: judgment.Proposal) ![]const u8 {
    const value: adjudication.Record = .{
        .schema = .@"plan-adjudication-record/v1",
        .reviewer = "unit-fixture-reviewer",
        .reviewed_at_utc = "2026-12-02T01:00:00Z",
        .proposal = proposal,
    };
    return std.json.Stringify.valueAlloc(a, value, .{});
}

fn bytes(a: std.mem.Allocator, report: plan_report.Report) ![]const u8 {
    return std.json.Stringify.valueAlloc(a, report, .{});
}

test "a plan record's judgment decides acceptance, and the decision names the Plan schema and carries no hash" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const original = try bytes(a, try completed(a));
    const result = try adjudication.evaluate(a, try record(a, .{ .results = &fixture.passing }), original);
    try std.testing.expectEqual(.passed, result.acceptance);
    try std.testing.expectEqual(@as(f64, 100), result.judgment.score_percent.?);
    const decision = try std.json.Stringify.valueAlloc(a, result, .{});
    try std.testing.expect(std.mem.startsWith(u8, decision, "{\"schema\":\"plan-adjudication/v1\","));
    try std.testing.expect(std.mem.indexOf(u8, decision, "sha256") == null);
}

test "a plan's scores retain critical, aggregate and uncertainty decisions" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const original = try bytes(a, try completed(a));
    const results = try a.dupe(judgment.CriterionResult, &fixture.passing);
    results[0].score = 2;
    try std.testing.expectEqual(.critical_failed, (try adjudication.evaluate(a, try record(a, .{ .results = results }), original)).acceptance.failed);
    results[0].score = 3;
    results[1].score = 3;
    try std.testing.expectEqual(.threshold_failed, (try adjudication.evaluate(a, try record(a, .{ .results = results }), original)).acceptance.failed);
    results[0].score = 4;
    results[1].score = null;
    results[1].disposition = .uncertain;
    try std.testing.expectEqual(.grading_unresolved, (try adjudication.evaluate(a, try record(a, .{ .results = results }), original)).acceptance.unresolved);
}

test "a record cannot override a plan run's native failure, a missing plan or a judgment of another run" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for (std.enums.values(enum { workflow, blocked, publication, evidence, no_plan, another_case, another_run, another_models })) |fault| {
        var report = try completed(a);
        switch (fault) {
            .workflow => report.workflow_outcome = .failed,
            .blocked => {
                report.status = .workflow_blocked;
                report.workflow_outcome = .blocked;
            },
            .publication => report.publication_check = .failed,
            .evidence => report.evidence_error = "EvidenceCaptureFailed",
            .no_plan => report.plan = null,
            .another_case => report.evaluation_case_id = "another-case",
            .another_run => report.execution_id = "another-run",
            .another_models => report.models = &.{.{ .slot = "other-slot", .provider = "aws-bedrock", .model = "MOCK-generator" }},
        }
        const result = try adjudication.evaluate(a, try record(a, .{ .results = &fixture.passing }), try bytes(a, report));
        switch (fault) {
            .workflow, .blocked => try std.testing.expectEqual(.native_workflow_failed, result.acceptance.failed),
            .publication, .no_plan => try std.testing.expectEqual(.publication_failed, result.acceptance.failed),
            .evidence => try std.testing.expectEqual(.harness_failed, result.acceptance.failed),
            .another_case, .another_run, .another_models => try std.testing.expectEqual(.grading_mismatch, result.acceptance.failed),
        }
    }
}

test "plan adjudication rejects a Spec report, a foreign criterion and a missing capture, each at its own stage" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var rejection: ?shared.Rejection = null;
    const valid = try record(a, .{ .results = &fixture.passing });
    // A Spec run's report is no Plan report.
    const spec_report = try std.json.Stringify.valueAlloc(a, try fixture.completed(a), .{});
    try std.testing.expectError(error.InvalidAdjudication, adjudication.evaluateReporting(a, valid, spec_report, &rejection));
    try std.testing.expectEqual(shared.Stage.report, rejection.?.stage);
    // A Spec record is no Plan record.
    const original = try bytes(a, try completed(a));
    try std.testing.expectError(error.InvalidAdjudication, adjudication.evaluateReporting(a, try std.mem.replaceOwned(u8, a, valid, "plan-adjudication-record/v1", "spec-adjudication-record/v1"), original, &rejection));
    try std.testing.expectEqual(shared.Stage.record, rejection.?.stage);
    // A report with no judge inputs has nothing to judge.
    var no_capture = try completed(a);
    no_capture.evaluation_inputs = null;
    try std.testing.expectError(error.InvalidAdjudication, adjudication.evaluateReporting(a, valid, try bytes(a, no_capture), &rejection));
    try std.testing.expectEqual(shared.Stage.capture, rejection.?.stage);
    // A judgment of a criterion the rubric does not have is rejected by the judgment owner.
    const foreign = try a.dupe(judgment.CriterionResult, &fixture.passing);
    foreign[0].criterion_id = "not-in-the-rubric";
    try std.testing.expectError(error.InvalidAdjudication, adjudication.evaluateReporting(a, try record(a, .{ .results = foreign }), original, &rejection));
    try std.testing.expectEqual(shared.Stage.judgment, rejection.?.stage);
    _ = try adjudication.evaluateReporting(a, valid, original, &rejection);
    try std.testing.expect(rejection == null);
}
