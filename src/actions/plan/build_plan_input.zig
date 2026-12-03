const std = @import("std");
const pipeline = @import("../../domain/pipeline.zig");
const request = @import("../../domain/plan_request.zig");
const plan_inputs = @import("../../domain/plan_inputs.zig");
const principles = @import("../../domain/principle_registry.zig");
const packets = @import("../../domain/model_input_packet.zig");

pub const Action = struct {
    pub const contract: pipeline.NodeContract = .{ .id = "build-plan-input", .kind = .action, .requires = &.{ .plan_inputs, .principle_registry }, .produces = &.{.model_input_packet}, .side_effect = .none };

    /// The plan's one request: the covered records, the closed forms and the project's principles.
    pub fn execute(_: Action, allocator: std.mem.Allocator, inputs: plan_inputs.Inputs, project_principles: principles.Registry) request.Error!*packets.Packet {
        return request.packet(allocator, inputs, project_principles);
    }
};
