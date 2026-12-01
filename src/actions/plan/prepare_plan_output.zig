const std = @import("std");
const pipeline = @import("../../domain/pipeline.zig");
const feature = @import("../../domain/feature_directory.zig");
const artifacts = @import("../../domain/workflow_artifact_registry.zig");
const clarification = @import("../../domain/clarification_inputs.zig");
const plan_inputs = @import("../../domain/plan_inputs.zig");
const output = @import("../../domain/workflow_output.zig");

pub const Action = struct {
    pub const contract: pipeline.NodeContract = .{ .id = "prepare-plan-output", .kind = .action, .requires = &.{ .activated_feature_directory, .feature_artifact_paths, .raw_clarification_inputs, .plan_inputs, .rendered_plan }, .produces = &.{.prepared_workflow_output}, .side_effect = .none };

    /// The output the generic writer publishes: `plan.md` alone. The writer's read precondition is every input the plan was
    /// made from: the clarification inputs and the exact bytes of the specification. Nothing is written here.
    pub fn execute(_: Action, allocator: std.mem.Allocator, directory: feature.Directory, paths: artifacts.FeaturePaths, captured: clarification.Captures, inputs: plan_inputs.Inputs, rendered: []const u8) output.Error!output.Prepared {
        const files = try allocator.alloc(output.File, 1);
        files[0] = .{ .target = .{ .artifact = .plan }, .bytes = rendered };
        const prepared: output.Prepared = .{ .terminal_outcome = .ok, .feature = directory, .paths = paths, .prior = captured, .specification = inputs.specification_bytes, .files = files };
        try output.validateShape(prepared);
        return prepared;
    }
};
