//! Adjudication of one retained Plan E2E report from a `plan-adjudication-record/v1`: the shared adjudication owner over
//! Plan's report kind. A plan is accepted only when the run completed and published a plan the oracle confirmed, the judge
//! was given exactly that plan, and the rubric judgment passes the quality policy. The original report never changes.
const std = @import("std");
const c = @import("contracts.zig");
const adjudication = @import("adjudication.zig");
const gate = @import("e2e/acceptance.zig");
const plan_report = @import("e2e/plan_report.zig");
const judgment = @import("judgment.zig");
const relative = @import("../../src/domain/relative_directory_path.zig");
const strict = @import("../../src/domain/strict_json.zig");

pub const PlanKind = struct {
    pub const RecordSchema = enum { @"plan-adjudication-record/v1" };
    pub const AdjudicationSchema = enum { @"plan-adjudication/v1" };
    pub const adjudication_schema: AdjudicationSchema = .@"plan-adjudication/v1";

    pub fn parseOriginal(a: std.mem.Allocator, bytes: []const u8) adjudication.Error!plan_report.Report {
        const limits: strict.Limits = .{ .maximum_depth = 128 };
        var tree = strict.parse(a, bytes, limits, false, null) catch |err| return adjudication.invalid(err);
        defer tree.deinit();
        if (tree.value != .object or !tree.value.object.contains("schema") or !tree.value.object.contains("origin")) return error.InvalidAdjudication;
        const report = strict.decode(plan_report.Report, a, bytes, limits) catch |err| return adjudication.invalid(err);
        if (report.origin != .live) return error.InvalidAdjudication;
        return report;
    }

    pub fn capture(report: plan_report.Report) ?c.Capture {
        return report.evaluation_inputs;
    }

    pub fn acceptance(a: std.mem.Allocator, report: plan_report.Report, scored: judgment.Result) adjudication.Error!gate.Result {
        const native = nativeResult(report);
        if (native != .passed) return native;
        return gate.judged(a, report.evaluation_inputs.?, scored);
    }
};

const plan = adjudication.Adjudicator(PlanKind);
pub const Record = plan.ReviewRecord;
pub const Adjudication = plan.Decision;
pub const evaluate = plan.evaluate;
pub const evaluateReporting = plan.evaluateReporting;

/// What the run's native outcome and its published plan make of it, before any judgment: passed, or the failure or gap that
/// stops a judgment from accepting it.
fn nativeResult(report: plan_report.Report) gate.Result {
    if (report.evidence_error != null) return .{ .failed = .harness_failed };
    switch (report.status) {
        .input_invalid, .harness_error, .bootstrap_failed, .fixture_changed => return .{ .failed = .harness_failed },
        .threshold_unconfigured => return .{ .unresolved = .grading_unresolved },
        .artifact_missing, .artifact_unreadable, .artifact_changed => return .{ .failed = .artifact_failed },
        .publication_missing => return .{ .failed = .publication_failed },
        // A plan run never pauses to ask: any such status is not the outcome the run is expected to reach.
        .awaiting_clarification, .answer_unavailable => return .{ .failed = .unexpected_outcome },
        .workflow_failed, .workflow_invalid, .workflow_blocked, .workflow_cancelled => return .{ .failed = .native_workflow_failed },
        .generated => {},
    }
    const outcome = report.workflow_outcome orelse return .{ .unresolved = .not_evaluated };
    if (outcome != .ok) return .{ .failed = .native_workflow_failed };
    const plan_path = report.plan orelse return .{ .failed = .publication_failed };
    if (report.publication_check != .passed) return .{ .failed = .publication_failed };
    relative.validate(plan_path) catch return .{ .failed = .artifact_failed };
    // The judge was given inputs captured by this run, under this run's case and models. The plan in them is the one the
    // oracle confirmed on disk when the capture was made, and the sources are bound to the project when the case is built.
    const inputs = report.evaluation_inputs orelse return .{ .unresolved = .missing_grading_evidence };
    const execution = report.execution_id orelse return .{ .unresolved = .missing_grading_evidence };
    const case_id = report.evaluation_case_id orelse return .{ .unresolved = .missing_grading_evidence };
    if (!std.mem.eql(u8, execution, inputs.generation.execution_id orelse "") or !std.mem.eql(u8, case_id, inputs.case.id) or
        !gate.sameGeneration(report.models, inputs.generation)) return .{ .failed = .grading_mismatch };
    return .passed;
}

test {
    _ = @import("plan_adjudication_test.zig");
}
