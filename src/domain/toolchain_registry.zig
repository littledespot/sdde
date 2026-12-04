//! The installed registry's validity, whatever a project selects: a preset is always selected with the presets it
//! extends, so each installed preset's closure must resolve and validate as a selection (F0003 §3.2-§3.3; ADR 0051).
const std = @import("std");
const toolchain = @import("toolchain.zig");
const inheritance = @import("toolchain_inheritance.zig");
const composition = @import("toolchain_composition.zig");
const stack = @import("toolchain_stack.zig");

/// Every installed preset's closure resolves, and its rule sets validate as one selection: no ID declared twice, no
/// role filled twice, every reference within it and no inference tie.
pub fn validateClosures(allocator: std.mem.Allocator, registry: toolchain.Registry) toolchain.Error!void {
    for (registry.presets) |preset| {
        const selected = [_][]const u8{preset.package};
        const resolved = try inheritance.resolve(allocator, .{ .presets = &selected }, registry);
        defer allocator.free(resolved.packages);
        const closure = try composition.compose(allocator, resolved);
        defer allocator.free(closure);
        try stack.validateSelection(closure);
    }
}

fn rule(comptime id: []const u8, comptime value: []const u8) @import("naming_rule.zig").Rule {
    return .{ .id = .{ .bytes = id }, .kind = .extension, .value = value, .case_sensitive = true };
}

const base: toolchain.Preset = .{
    .package = "base@1.0.0",
    .package_id = "base",
    .layer = .language,
    .extends = &.{},
    .naming = &.{rule("base.source", ".src")},
    .files = &.{.{ .id = "base.module", .root = "lib", .include = &.{"base.source"}, .exclude = &.{}, .intents = &.{ .read, .create }, .inference_priority = 10 }},
    .placements = &.{},
    .commands = &.{.{ .id = "base.lint", .role = .lint, .argv = &.{"baselint"}, .mutability = .readOnly }},
};
/// A layer that extends the base: its kind names its own rule and its placement the base's kind.
const layer: toolchain.Preset = .{
    .package = "layer@1.0.0",
    .package_id = "layer",
    .layer = .framework,
    .extends = &.{"base@1.0.0"},
    .naming = &.{rule("layer.view", ".view")},
    .files = &.{.{ .id = "layer.view", .root = "lib", .include = &.{"layer.view"}, .exclude = &.{}, .intents = &.{.read}, .inference_priority = 20 }},
    .placements = &.{.{ .id = "layer.new-module", .kind = "base.module", .directory = "lib", .transform = .kebab_case_v1, .prefix = "", .suffix = ".src" }},
    .commands = &.{},
};

test "every installed preset's closure validates, so the registry's validity never depends on what is selected" {
    try validateClosures(std.testing.allocator, .{ .presets = &.{ base, layer } });
    const reject = struct {
        fn case(installed: toolchain.Preset) !void {
            try std.testing.expectError(error.InvalidToolchain, validateClosures(std.testing.allocator, .{ .presets = &.{ base, installed } }));
        }
    };
    // Each defect sits in a second preset no project need select.
    var unrelated = layer;
    unrelated.extends = &.{};
    try reject.case(unrelated); // its placement names a kind outside its closure
    var redefining = layer;
    redefining.naming = &.{ rule("layer.view", ".view"), rule("base.source", ".other") };
    try reject.case(redefining); // it redeclares a rule its closure holds
    var rival = layer;
    rival.commands = &.{.{ .id = "layer.lint", .role = .lint, .argv = &.{"layerlint"}, .mutability = .readOnly }};
    try reject.case(rival); // it fills a role its closure fills
    var tied = layer;
    tied.files = &.{.{ .id = "layer.view", .root = "lib", .include = &.{"layer.view"}, .exclude = &.{}, .intents = &.{.read}, .inference_priority = 10 }};
    try reject.case(tied); // its kind ties with its closure's on one root
    var orphan = layer;
    orphan.extends = &.{"absent@1.0.0"};
    try reject.case(orphan); // its closure doesn't resolve
}
