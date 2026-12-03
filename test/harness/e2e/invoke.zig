//! Development invocation of the configured workflow through production ports.
const std = @import("std");
const c = @import("contracts.zig");
const fixture = @import("fixture.zig");
const root = @import("../../../src/composition/root.zig");
const trace_module = @import("trace.zig");

pub const Probe = struct {
    physical_sends: usize = 0,
    boundary: trace_module.Trace.Boundary = .open,
    request_sha256: ?[32]u8 = null,
    response_sha256: ?[32]u8 = null,
};
pub const Options = struct {
    purpose: union(enum) { whole_workflow, single_exchange: *Probe },
    experiment: ?*@import("../baseline/dispatch.zig").Gate = null,
    capture: ?*trace_module.CaptureLog = null,
    /// Only offline tests may replace the transport; the live CLI never supplies it.
    transport: ?@import("../../../src/adapters/provider/model_http_transport.zig").Port = null,
    /// Only offline tests read the invocation's runner while it runs, to answer each request from the state
    /// the engine holds. Set to the runner's slot before the first step, which is empty until the run prepares
    /// it, and dangling once `run` returns: read it only while the run is in flight.
    runner_view: ?*?*const ?@import("../../../src/application/workflow_pipeline_runner.zig").Runner = null,
    /// Only offline tests may replace the account the engine authenticates; the live CLI reads the operating-system account.
    authenticator: ?@import("../../../src/ports/actor_authentication.zig").Port = null,
};

pub fn run(io: std.Io, allocator: std.mem.Allocator, project: std.Io.Dir, selected: c.Case, captured: fixture.Capture, generation_keys: @import("../environment.zig").GenerationKeys, store: @import("../evidence.zig").Store, report: *c.Report, options: Options) !?[]const u8 {
    if (!@import("builtin").is_test and (options.transport != null or options.runner_view != null or options.authenticator != null)) return error.TestTransportForbidden;
    var interrupt = root.Interrupt.install();
    defer interrupt.restore();
    var runtime: root.Runtime = undefined;
    runtime.init(io, allocator, project, interrupt.runtime());
    defer runtime.deinit();
    if (options.authenticator) |account| runtime.native.ops.authenticate_actor.action.port = account;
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
    try fixture.validateOutputs(captured, configured, allocator);
    try fixture.validateEvaluationSources(allocator, captured, runtime.boot.ready.config.config().paths.references, selected.reference);
    const directory = try @import("../../../src/domain/feature_directory.zig").validate(allocator, .{ .bytes = selected.feature }, .{ .specs = configured.specs, .archive = configured.archive });
    const resolved = try @import("../../../src/domain/workflow_artifact_registry.zig").resolveFeaturePaths(allocator, configured, directory);
    report.status = .harness_error;
    var invocation = runtime.invocation(&.{ selected.workflow_id, "--feature", selected.feature, "--reference", selected.reference }, .{ .snapshots = try snapshots(allocator, generation_keys) });
    defer invocation.deinit();
    if (options.runner_view) |view| view.* = &invocation.pipeline_runner;
    var expected_config = try @import("../../../src/domain/engine_config_decode.zig").decode(allocator, captured.config);
    defer expected_config.deinit();

    var trace = try trace_module.Trace.init(store, &invocation, switch (options.purpose) {
        .whole_workflow => .whole_workflow,
        .single_exchange => .single_exchange,
    });
    trace.experiment = options.experiment;
    trace.capture = options.capture;
    trace.expected_models = &expected_config.value().models;
    trace.transport_override = options.transport;
    defer trace.close();
    defer switch (options.purpose) {
        .whole_workflow => {},
        .single_exchange => |probe| probe.* = .{ .physical_sends = trace.physical_sends, .boundary = trace.boundary, .request_sha256 = trace.request_sha256, .response_sha256 = trace.response_sha256 },
    };
    report.events_file = "events.jsonl";
    report.evidence_root = "evidence";
    // One production invocation. The observer forwards every selection, step
    // and HTTPS exchange unchanged, retaining diagnostic evidence as it occurs.
    const result = @import("../../../src/application/workflow_engine_orchestrator.zig").run(trace.port());
    const ended = switch (try trace.conclude(allocator, report, result, options.purpose == .whole_workflow)) {
        .stopped => return null,
        .ended => |value| value,
    };
    // The probe intentionally leaves the workflow incomplete. Its read-only
    // provider/schema report is separate from the publication oracle.
    if (options.purpose == .single_exchange) return null;
    const outcome = ended.outcome;
    const publication = ended.publication;
    const observed = try @import("oracle.zig").inspect(io, allocator, project, outcome, publication, selected.expected_artifacts, resolved);
    report.status = observed.status;
    report.missing_artifact = observed.missing_artifact;
    report.specification = observed.specification;
    report.publication_check = if (outcome != .ok and outcome != .needs_user) .not_run else if (observed.status == .generated or observed.status == .awaiting_clarification) .passed else .failed;
    if (observed.status == .publication_missing) report.diagnostic = "WORKFLOW_OUTPUT_NOT_PUBLISHED";
    if (observed.status == .artifact_changed) report.diagnostic = "PUBLISHED_ARTIFACT_CHANGED";
    return observed.specification_bytes;
}

/// The isolated test credentials as the engine's snapshots: each family's key uses the same authorization and bindings.
pub fn snapshots(allocator: std.mem.Allocator, generation_keys: @import("../environment.zig").GenerationKeys) !@import("../../../src/adapters/provider/provider_api_key.zig").Supplied {
    const keys = @import("../../../src/adapters/provider/provider_api_key.zig");
    var supplied: keys.Supplied = .initFill(null);
    for (std.enums.values(keys.Family)) |family| {
        if (generation_keys.get(family)) |key| supplied.set(family, try keys.Snapshot.capture(allocator, key));
    }
    return supplied;
}
