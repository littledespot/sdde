const std = @import("std");
const pipeline = @import("../../domain/pipeline.zig");
const plan = @import("../../domain/plan.zig");
const plan_inputs = @import("../../domain/plan_inputs.zig");

pub const Action = struct {
    pub const contract: pipeline.NodeContract = .{ .id = "render-plan", .kind = .action, .requires = &.{ .plan_inputs, .plan_document }, .produces = &.{.rendered_plan}, .side_effect = .none };

    /// `plan.md`, rendered from the specification's own records and the admitted plan.
    pub fn execute(_: Action, allocator: std.mem.Allocator, inputs: plan_inputs.Inputs, admitted: plan.Plan) plan.Error![]const u8 {
        return plan.render(allocator, inputs.specification, admitted);
    }
};
