const std = @import("std");
const pipeline = @import("../../domain/pipeline.zig");
const invocation = @import("../../domain/plan_invocation.zig");

pub const Action = struct {
    pub const contract: pipeline.NodeContract = .{
        .id = "plan-invocation",
        .kind = .action,
        .requires = &.{},
        .produces = &.{.plan_invocation},
        .side_effect = .none,
    };

    pub fn execute(_: Action, arguments: []const []const u8) invocation.Error!invocation.Invocation {
        return invocation.parse(arguments);
    }
};
