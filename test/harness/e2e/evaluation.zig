//! Bind a successful publication to the exact source, rubric and published
//! bytes that offline adjudication revalidates.
const std = @import("std");
const c = @import("contracts.zig");
const evaluator = @import("../contracts.zig");
const fixture = @import("fixture.zig");

pub fn inputs(allocator: std.mem.Allocator, report: c.Report, captured: fixture.Evaluation, specification: []const u8, execution_id: []const u8) !evaluator.Capture {
    if (report.expected_outcome != .publication or report.status != .generated or report.workflow_outcome != .ok or report.publication_check != .passed or report.specification == null or
        report.execution_id == null or !std.mem.eql(u8, report.execution_id.?, execution_id) or report.evaluation_case_id == null or !std.mem.eql(u8, report.evaluation_case_id.?, captured.case.id)) return error.GenerationNotCompleted;
    return capture(allocator, captured, specification, execution_id, report.models);
}

/// What a Plan run is judged on: the plan it published, which the oracle confirmed on disk, under the case's evaluation
/// case. A run that did not complete, publish and pass the oracle has nothing to judge.
pub fn planInputs(allocator: std.mem.Allocator, report: c.Report, captured: fixture.Evaluation, plan: []const u8, execution_id: []const u8) !evaluator.Capture {
    if (report.status != .generated or report.workflow_outcome != .ok or report.publication_check != .passed or
        report.execution_id == null or !std.mem.eql(u8, report.execution_id.?, execution_id) or report.evaluation_case_id == null or !std.mem.eql(u8, report.evaluation_case_id.?, captured.case.id)) return error.GenerationNotCompleted;
    return capture(allocator, captured, plan, execution_id, report.models);
}

/// The captured case, rubric and sources, and the document the run published, as a completed live generation by `models`.
/// The document is the one the rubric judges, which the judgment contract names `specification` whatever the workflow is.
pub fn capture(allocator: std.mem.Allocator, captured: fixture.Evaluation, document: []const u8, execution_id: []const u8, models: []const evaluator.GenerationModel) !evaluator.Capture {
    const value: evaluator.Capture = .{
        .evaluation_id = try std.mem.concat(allocator, u8, &.{ "eval-", execution_id }),
        .case = captured.case,
        .case_bytes = captured.case_bytes,
        .rubric = captured.rubric,
        .rubric_bytes = captured.rubric_bytes,
        .sources = captured.sources,
        .specification = document,
        .generation = .{
            .origin = .live_generation,
            .workflow_status = .completed,
            .execution_id = execution_id,
            .models = models,
        },
    };
    try evaluator.validateCapture(value);
    return value;
}
