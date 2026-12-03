const std = @import("std");
const pipeline = @import("../../domain/pipeline.zig");
const plan = @import("../../domain/plan.zig");
const plan_inputs = @import("../../domain/plan_inputs.zig");
const principles = @import("../../domain/principle_registry.zig");

pub const Action = struct {
    pub const contract: pipeline.NodeContract = .{ .id = "render-plan", .kind = .action, .requires = &.{ .plan_inputs, .principle_registry, .plan_document }, .produces = &.{.rendered_plan}, .side_effect = .none };

    /// `plan.md`, rendered from the specification's own records, the paths of the principle files the plan answers for and
    /// the admitted plan.
    pub fn execute(_: Action, allocator: std.mem.Allocator, inputs: plan_inputs.Inputs, project_principles: principles.Registry, admitted: plan.Plan) plan.Error![]const u8 {
        return plan.render(allocator, inputs.specification, try principles.sourcePaths(allocator, project_principles), admitted);
    }
};
