//! The Plan workflow's invocation: one feature directory, named by `--feature`, and nothing else. A plan reads no
//! reference, so the invocation has no reference argument.
const std = @import("std");

pub const Error = error{InvalidPlanArguments};
pub const Invocation = struct { raw_feature: []const u8 };

pub fn parse(arguments: []const []const u8) Error!Invocation {
    if (arguments.len != 2 or !std.mem.eql(u8, arguments[0], "--feature")) return error.InvalidPlanArguments;
    return .{ .raw_feature = arguments[1] };
}

test "an invocation names the feature and nothing else" {
    try std.testing.expectEqualStrings("loan-renewal", (try parse(&.{ "--feature", "loan-renewal" })).raw_feature);
    for ([_][]const []const u8{ &.{}, &.{"--feature"}, &.{ "--reference", "r" }, &.{ "--feature", "a", "--reference", "r" }, &.{ "--feature", "a", "--feature", "b" }, &.{ "feature", "a" } }) |arguments| {
        try std.testing.expectError(error.InvalidPlanArguments, parse(arguments));
    }
}
