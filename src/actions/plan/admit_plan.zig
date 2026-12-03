const std = @import("std");
const pipeline = @import("../../domain/pipeline.zig");
const plan = @import("../../domain/plan.zig");
const plan_inputs = @import("../../domain/plan_inputs.zig");

pub const Action = struct {
    pub const contract: pipeline.NodeContract = .{ .id = "admit-plan", .kind = .action, .requires = &.{ .plan_inputs, .model_request_identity_ledger, .prepared_model_request, .model_input_packet, .model_payload_schema_result }, .produces = &.{.plan_document}, .side_effect = .none };

    /// The plan the model's answer makes: in each list of the answer, one written text for each record of that kind in the
    /// specification. The answer passed the request's payload-schema admission before this runs.
    pub fn execute(_: Action, allocator: std.mem.Allocator, inputs: plan_inputs.Inputs, body: []const u8) std.mem.Allocator.Error!plan.Admission {
        return plan.admission(allocator, plan.shape(inputs.specification), body);
    }
};
