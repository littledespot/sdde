const std = @import("std");
const pipeline = @import("../../domain/pipeline.zig");
const feature = @import("../../domain/feature_directory.zig");
const selection = @import("../../domain/feature_selection_steps.zig");
const artifacts = @import("../../domain/workflow_artifact_registry.zig");
const clarification = @import("../../domain/clarification_inputs.zig");
const invocation_types = @import("../../domain/plan_invocation.zig");
const plan_inputs = @import("../../domain/plan_inputs.zig");
const normalizer_port = @import("../../ports/unicode_normalizer.zig");
const feature_port = @import("../../ports/feature_directory_inspector.zig");
const input_port = @import("../../ports/feature_input_source.zig");

/// The closed set of internal steps, in execution order (ADR 0031).
pub const Step = enum {
    normalize_feature,
    validate_feature,
    inspect_feature,
    resolve_paths,
    capture_specification,
    capture_clarifications,
    gate_inputs,
};

/// Stage-owned diagnostic slot: the step a failing run stopped at, or the step a cancelled run did not start. The
/// binding hands it to the runner (ADR 0031).
pub const Diagnostic = struct { step: ?Step = null };

/// The failure representation of the stage's steps. `Cancelled` means the runtime stopped being active or a port call was
/// cancelled; the runner reports the cancellation.
pub const Error = normalizer_port.Error || feature.Error || feature_port.Error || artifacts.FeaturePathError || input_port.Error || error{Cancelled};

/// What crosses the stage edge, all allocated from the scratch allocator. `captures` are the clarification inputs as
/// read, kept for the output writer's recheck; the stage decides nothing from the state file in them.
pub const Outputs = struct {
    feature: feature.Directory,
    paths: artifacts.FeaturePaths,
    captures: clarification.Captures,
    result: plan_inputs.Result,
};

/// One stage: select the feature directory, read its published specification and clarification forms, and decide whether
/// a plan can be made from them. A specification that can't be planned from is no failure: the stage ends with the typed
/// rejection (`result`), and its other edge values are still written. Its steps route no outcome of their own: each
/// success continues to the next and every failure ends the stage.
pub const Action = struct {
    normalizer: normalizer_port.Normalizer,
    feature_roots: ?feature.Roots = null,
    artifact_roots: ?artifacts.FeatureRoots = null,
    feature_inspector: feature_port.Inspector,
    specification_source: input_port.SpecificationCapturer,
    input_source: input_port.Capturer,
    pub const contract: pipeline.NodeContract = .{
        .id = "prepare-plan-inputs",
        .kind = .action,
        .requires = &.{.plan_invocation},
        .produces = &.{ .feature_directory, .feature_artifact_paths, .raw_clarification_inputs, .plan_inputs },
        .side_effect = .filesystem_read,
    };

    /// Intermediates and the edge values live in `scratch`.
    pub fn execute(self: Action, scratch: std.mem.Allocator, runtime: pipeline.NodeRuntime, diagnostic: *Diagnostic, invocation: invocation_types.Invocation) Error!Outputs {
        const candidate = steps.normalizeFeature(self.normalizer, scratch, invocation) catch |err| return stopped(diagnostic, .normalize_feature, err);
        try checkpoint(diagnostic, runtime, .validate_feature);
        const selector = steps.validateFeature(scratch, candidate, self.feature_roots) catch |err| return stopped(diagnostic, .validate_feature, err);
        try checkpoint(diagnostic, runtime, .inspect_feature);
        const observed = steps.inspectFeature(self.feature_inspector, scratch, selector) catch |err| return stopped(diagnostic, .inspect_feature, err);
        try checkpoint(diagnostic, runtime, .resolve_paths);
        const paths = steps.resolvePaths(scratch, self.artifact_roots, observed) catch |err| return stopped(diagnostic, .resolve_paths, err);
        try checkpoint(diagnostic, runtime, .capture_specification);
        const specification = steps.captureSpecification(self.specification_source, scratch, observed, paths) catch |err| return stopped(diagnostic, .capture_specification, err);
        try checkpoint(diagnostic, runtime, .capture_clarifications);
        const captures = steps.captureClarifications(self.input_source, scratch, observed, paths) catch |err| return stopped(diagnostic, .capture_clarifications, err);
        try checkpoint(diagnostic, runtime, .gate_inputs);
        const result = steps.gateInputs(scratch, specification, captures) catch |err| return stopped(diagnostic, .gate_inputs, err);
        return .{ .feature = observed, .paths = paths, .captures = captures, .result = result };
    }
};

fn stopped(diagnostic: *Diagnostic, step: Step, err: Error) Error {
    diagnostic.step = step;
    return err;
}

fn checkpoint(diagnostic: *Diagnostic, runtime: pipeline.NodeRuntime, next: Step) Error!void {
    if (runtime.status() != .active) return stopped(diagnostic, next, error.Cancelled);
}

/// The seven internal steps. Each is one typed function with its own tests; none is registered, addressable or
/// composable from workflow YAML. A step that reaches a port takes exactly that port, never the `Action`, and a step that
/// reads does not parse.
pub const steps = struct {
    pub fn normalizeFeature(normalizer: normalizer_port.Normalizer, allocator: std.mem.Allocator, invocation: invocation_types.Invocation) normalizer_port.Error!feature.NormalizedCandidate {
        return selection.normalize(normalizer, allocator, invocation.raw_feature);
    }

    pub fn validateFeature(allocator: std.mem.Allocator, candidate: feature.NormalizedCandidate, roots: ?feature.Roots) feature.Error!feature.Selector {
        return selection.validate(allocator, candidate, roots);
    }

    pub fn inspectFeature(inspector: feature_port.Inspector, allocator: std.mem.Allocator, selector: feature.Selector) feature_port.Error!feature.Directory {
        return selection.inspect(inspector, allocator, selector);
    }

    pub fn resolvePaths(allocator: std.mem.Allocator, roots: ?artifacts.FeatureRoots, selected: feature.Directory) artifacts.FeaturePathError!artifacts.FeaturePaths {
        return selection.resolvePaths(allocator, roots, selected);
    }

    pub fn captureSpecification(source: input_port.SpecificationCapturer, allocator: std.mem.Allocator, observed: feature.Directory, paths: artifacts.FeaturePaths) input_port.Error!?[]const u8 {
        return source.capture(allocator, observed, paths);
    }

    pub fn captureClarifications(source: input_port.Capturer, allocator: std.mem.Allocator, observed: feature.Directory, paths: artifacts.FeaturePaths) input_port.Error!clarification.Captures {
        return source.capture(allocator, observed, paths);
    }

    pub fn gateInputs(allocator: std.mem.Allocator, specification: ?[]const u8, captured: clarification.Captures) std.mem.Allocator.Error!plan_inputs.Result {
        return plan_inputs.gate(allocator, specification, captured);
    }
};
