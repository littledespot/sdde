const std = @import("std");
const toolchain = @import("toolchain.zig");

/// The resolved presets' declarations in resolved package order, each under its package reference: its naming rules,
/// file kinds, placements, commands and excluded folders. A preset that declares none still appears, so the selection's
/// provenance is complete. The safety gate validates the set.
pub fn compose(allocator: std.mem.Allocator, resolved: toolchain.Resolved) toolchain.Error![]const toolchain.PolicyContract {
    const sources = allocator.alloc(toolchain.PolicyContract, resolved.packages.len) catch return error.InvalidToolchain;
    for (resolved.packages, sources) |preset, *source| source.* = preset.policy();
    return sources;
}

test "composition keeps each resolved preset's naming rules in resolved package order" {
    const rule: @import("naming_rule.zig").Rule = .{ .id = .{ .bytes = "base.source" }, .kind = .extension, .value = ".src", .case_sensitive = true };
    const presets = [_]toolchain.Preset{
        .{ .package = "base@1.0.0", .package_id = "base", .layer = .language, .extends = &.{}, .naming = &.{rule}, .files = &.{}, .placements = &.{}, .commands = &.{} },
        .{ .package = "app@1.0.0", .package_id = "app", .layer = .framework, .extends = &.{}, .naming = &.{}, .files = &.{}, .placements = &.{}, .commands = &.{} },
    };
    const packages = [_]*const toolchain.Preset{ &presets[0], &presets[1] };
    const composed = try compose(std.testing.allocator, .{ .packages = &packages });
    defer std.testing.allocator.free(composed);
    try std.testing.expectEqual(@as(usize, 2), composed.len);
    try std.testing.expectEqualStrings("base@1.0.0", composed[0].id);
    try std.testing.expectEqualStrings("base.source", composed[0].naming[0].id.bytes);
    // A preset that declares no rule is still part of the selection.
    try std.testing.expectEqualStrings("app@1.0.0", composed[1].id);
    try std.testing.expectEqual(@as(usize, 0), composed[1].naming.len);
}
