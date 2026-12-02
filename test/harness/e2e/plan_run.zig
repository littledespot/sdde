//! Development invocation of the Plan workflow through production ports, on a project built from a published specification.
const std = @import("std");
const c = @import("contracts.zig");
const plan_case = @import("plan_case.zig");
const fixture = @import("fixture.zig");
const invoke = @import("invoke.zig");
const oracle = @import("oracle.zig");
const root = @import("../../../src/composition/root.zig");
const trace_module = @import("trace.zig");
const artifacts = @import("../../../src/domain/workflow_artifact_registry.zig");

/// The options of `invoke.run` that matter to a Plan run: a test replaces the transport, a live run never does.
pub const Options = struct {
    /// Only offline tests may replace the transport; the live CLI never supplies it.
    transport: ?@import("../../../src/adapters/provider/model_http_transport.zig").Port = null,
};

/// Runs the case's workflow once and records what happened in `report`, which the caller has opened with the case. Returns
/// the plan the oracle confirmed, or null when the run published none.
pub fn run(io: std.Io, allocator: std.mem.Allocator, project: std.Io.Dir, selected: plan_case.Case, captured: fixture.Project, generation_keys: @import("../environment.zig").GenerationKeys, store: @import("../evidence.zig").Store, report: *c.Report, options: Options) !?Published {
    if (!@import("builtin").is_test and options.transport != null) return error.TestTransportForbidden;
    var interrupt = root.Interrupt.install();
    defer interrupt.restore();
    var runtime: root.Runtime = undefined;
    runtime.init(io, allocator, project, interrupt.runtime());
    defer runtime.deinit();
    switch (runtime.boot) {
        .ready => {},
        .failed => |reason| {
            report.status = .bootstrap_failed;
            report.diagnostic = @tagName(reason);
            return null;
        },
        .cancelled => {
            report.status = .workflow_cancelled;
            report.workflow_outcome = .cancelled;
            return null;
        },
    }
    const roots = runtime.boot.ready.roots.registry();
    const configured = roots.featureArtifactRoots();
    const directory = try @import("../../../src/domain/feature_directory.zig").validate(allocator, .{ .bytes = selected.feature }, .{ .specs = configured.specs, .archive = configured.archive });
    const resolved = try artifacts.resolveFeaturePaths(allocator, configured, directory);
    try fixture.validatePlanOutputs(captured, resolved.get(.plan).project_relative, configured, allocator);
    report.status = .harness_error;
    var invocation = runtime.invocation(&.{ selected.workflow_id, "--feature", selected.feature }, .{ .snapshots = try invoke.snapshots(allocator, generation_keys) });
    defer invocation.deinit();
    var expected_config = try @import("../../../src/domain/engine_config_decode.zig").decode(allocator, captured.config);
    defer expected_config.deinit();

    var trace = try trace_module.Trace.init(store, &invocation, .whole_workflow);
    trace.expected_models = &expected_config.value().models;
    trace.transport_override = options.transport;
    defer trace.close();
    report.events_file = "events.jsonl";
    report.evidence_root = "evidence";
    // One production invocation. The observer forwards every selection, step and HTTPS exchange unchanged, retaining
    // diagnostic evidence as it occurs.
    const result = @import("../../../src/application/workflow_engine_orchestrator.zig").run(trace.port());
    const ended = switch (try trace.conclude(allocator, report, result, true)) {
        .stopped => return null,
        .ended => |value| value,
    };
    const observed = try oracle.inspectPlan(io, allocator, project, ended.outcome, ended.publication, resolved);
    report.status = observed.status;
    report.publication_check = if (ended.outcome != .ok) .not_run else if (observed.status == .generated) .passed else .failed;
    if (observed.status == .publication_missing) report.diagnostic = "WORKFLOW_OUTPUT_NOT_PUBLISHED";
    if (observed.status == .artifact_changed) report.diagnostic = "PUBLISHED_ARTIFACT_CHANGED";
    return .{ .path = observed.plan orelse return null, .bytes = observed.bytes orelse return null };
}

/// The plan a run published: its path relative to the project, and the bytes the oracle found there.
pub const Published = struct { path: []const u8, bytes: []const u8 };

/// What a judge is given: the plan the engine published and the oracle confirmed, with the sources it was made from. A run
/// that published none has nothing to judge.
pub fn attachEvaluation(allocator: std.mem.Allocator, report: *c.Report, evaluation: fixture.Evaluation, published: ?Published) !void {
    const found = published orelse return;
    report.evaluation_inputs = try @import("evaluation.zig").planInputs(allocator, report.*, evaluation, found.bytes, report.execution_id orelse return error.GenerationNotCompleted);
}
