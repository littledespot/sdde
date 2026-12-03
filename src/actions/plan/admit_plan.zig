const std = @import("std");
const pipeline = @import("../../domain/pipeline.zig");
const plan = @import("../../domain/plan.zig");
const plan_inputs = @import("../../domain/plan_inputs.zig");
const principles = @import("../../domain/principle_registry.zig");

pub const Action = struct {
    pub const contract: pipeline.NodeContract = .{ .id = "admit-plan", .kind = .action, .requires = &.{ .plan_inputs, .principle_registry, .model_request_identity_ledger, .prepared_model_request, .model_input_packet, .model_payload_schema_result }, .produces = &.{.plan_document}, .side_effect = .none };

    /// The plan the model's answer makes: one written text for each covered record of the specification and each principle
    /// file the project captured. The answer passed the request's payload-schema admission before this runs.
    pub fn execute(_: Action, allocator: std.mem.Allocator, inputs: plan_inputs.Inputs, project_principles: principles.Registry, body: []const u8) std.mem.Allocator.Error!plan.Admission {
        return plan.admission(allocator, plan.count(inputs.specification), project_principles.sources.len, body);
    }
};
