const std = @import("std");
const pipeline = @import("../../domain/pipeline.zig");
const clarification = @import("../../domain/clarification_inputs.zig");
const plan_inputs = @import("../../domain/plan_inputs.zig");

/// Plan's predecessor gate (ADR 0049 Decision 2): whether a plan can be made from the published specification and the
/// closed forms the inputs stage read. It runs after the feature log activates, so a refused entry is logged, and before
/// every model request (ADR 0050 Decision 7). A specification that can't be planned from is no failure: the result is
/// the typed rejection, and the run ends blocked.
pub const Action = struct {
    pub const contract: pipeline.NodeContract = .{ .id = "gate-plan-inputs", .kind = .action, .requires = &.{ .plan_specification, .raw_clarification_inputs }, .produces = &.{.plan_inputs}, .side_effect = .none };

    pub fn execute(_: Action, allocator: std.mem.Allocator, specification: ?[]const u8, captures: clarification.Captures) std.mem.Allocator.Error!plan_inputs.Result {
        return plan_inputs.gate(allocator, specification, captures);
    }
};
