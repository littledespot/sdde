//! The repository facts Plan builds: the selected presets' commands, by role, and their file kinds with their roots, each
//! from the captured toolchain alone (ADR 0050 Decision 9). No manifest, dependency, entry-point or parser fact is built,
//! and no fact carries a gate policy until the Tasks gate, its first reader, is built.
const std = @import("std");
const toolchain = @import("toolchain.zig");

pub const FactId = struct {
    pub const model_scalar = "ordinal";
    ordinal: u32,
};
/// A command a selected preset declares: the role a plan names it by, the preset and command IDs, and what it runs. A role
/// no selected preset fills has no fact.
pub const Command = struct {
    id: FactId,
    preset: []const u8,
    role: toolchain.CommandRole,
    command: []const u8,
    argv: []const []const u8,
    mutability: toolchain.Mutability,
};
/// A file kind a selected preset declares, with its root and the intents a plan may use a file of it for.
pub const FileKind = struct {
    id: FactId,
    preset: []const u8,
    kind: []const u8,
    root: []const u8,
    intents: []const toolchain.Intent,
};
pub const Facts = struct { commands: []const Command, kinds: []const FileKind };

/// The facts in a fixed order, numbered from one: the commands by the engine's role order, then the kinds in the order
/// the selection declares them. The same toolchain gives the same facts.
pub fn build(a: std.mem.Allocator, policies: []const toolchain.PolicyContract) std.mem.Allocator.Error!Facts {
    var next: u32 = 1;
    var commands: std.ArrayList(Command) = .empty;
    for (std.enums.values(toolchain.CommandRole)) |role| {
        for (policies) |policy| for (policy.commands) |command| if (command.role == role) {
            try commands.append(a, .{ .id = .{ .ordinal = next }, .preset = policy.id, .role = role, .command = command.id, .argv = command.argv, .mutability = command.mutability });
            next += 1;
        };
    }
    var kinds: std.ArrayList(FileKind) = .empty;
    for (policies) |policy| for (policy.files) |kind| {
        try kinds.append(a, .{ .id = .{ .ordinal = next }, .preset = policy.id, .kind = kind.id, .root = kind.root, .intents = kind.intents });
        next += 1;
    };
    return .{ .commands = try commands.toOwnedSlice(a), .kinds = try kinds.toOwnedSlice(a) };
}

test "the same toolchain gives the same facts: one for each role a selected preset fills and for each kind with its root" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const engine: toolchain.PolicyContract = .{ .id = "core.safety@1", .naming = &.{}, .files = &.{}, .placements = &.{}, .commands = &.{} };
    // A test layer declared before the runtime layer it extends: facts still follow the engine's role order.
    const tests: toolchain.PolicyContract = .{
        .id = "checks@1.0.0",
        .naming = &.{},
        .files = &.{.{ .id = "checks.unit", .root = "lib", .include = &.{"checks.rule"}, .exclude = &.{}, .intents = &.{ .read, .create }, .inference_priority = 20 }},
        .placements = &.{},
        .commands = &.{.{ .id = "checks.file", .role = .@"test-file", .argv = &.{ "runner", "{file}" }, .mutability = .workspaceWrite }},
    };
    const runtime: toolchain.PolicyContract = .{
        .id = "runtime@1.0.0",
        .naming = &.{},
        .files = &.{.{ .id = "runtime.module", .root = "lib", .include = &.{"runtime.rule"}, .exclude = &.{}, .intents = &.{.read}, .inference_priority = 10 }},
        .placements = &.{},
        .commands = &.{
            .{ .id = "runtime.build", .role = .build, .argv = &.{ "pm", "build" }, .mutability = .workspaceWrite },
            .{ .id = "runtime.install", .role = .install, .argv = &.{ "pm", "install" }, .mutability = .dependencyMutation },
        },
    };
    const policies = [_]toolchain.PolicyContract{ engine, tests, runtime };
    const facts = try build(a, &policies);
    try std.testing.expectEqual(@as(usize, 3), facts.commands.len);
    try std.testing.expectEqual(toolchain.CommandRole.install, facts.commands[0].role);
    try std.testing.expectEqualStrings("runtime@1.0.0", facts.commands[0].preset);
    try std.testing.expectEqual(toolchain.CommandRole.build, facts.commands[1].role);
    try std.testing.expectEqualStrings("checks.file", facts.commands[2].command);
    try std.testing.expectEqualDeep(@as([]const []const u8, &.{ "runner", "{file}" }), facts.commands[2].argv);
    try std.testing.expectEqual(@as(usize, 2), facts.kinds.len);
    try std.testing.expectEqualStrings("checks.unit", facts.kinds[0].kind);
    try std.testing.expectEqualStrings("lib", facts.kinds[1].root);
    // Numbered from one across both lists, with no gaps.
    for (facts.commands, 1..) |fact, ordinal| try std.testing.expectEqual(@as(u32, @intCast(ordinal)), fact.id.ordinal);
    for (facts.kinds, facts.commands.len + 1..) |fact, ordinal| try std.testing.expectEqual(@as(u32, @intCast(ordinal)), fact.id.ordinal);
    try std.testing.expectEqualDeep(facts, try build(a, &policies));
    // No selected preset, no fact: a role nobody fills has none.
    const none = try build(a, &.{engine});
    try std.testing.expectEqual(@as(usize, 0), none.commands.len + none.kinds.len);
}
