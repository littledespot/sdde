//! A stack described by a preset, as tests select one: its naming rules arrive as toolchain data, never from the engine's
//! registry (ADR 0051). The rules are a Zig project's source extension and manifest.
const toolchain = @import("../domain/toolchain.zig");

/// The composed naming declarations of one selected preset, as `toolchain_composition.compose` hands them to the safety
/// gate.
pub const zig: toolchain.PolicyContract = .{ .id = "zig@0.16.0", .naming = &.{
    .{ .id = .{ .bytes = "zig.source" }, .kind = .extension, .value = ".zig", .case_sensitive = true },
    .{ .id = .{ .bytes = "zig.manifest" }, .kind = .manifest, .value = "build.zig.zon", .case_sensitive = true },
}, .files = &.{}, .placements = &.{}, .commands = &.{} };

/// The same preset as a project's preset root holds it, and the project layer that selects it.
pub const zig_preset_yaml =
    \\schema: toolchain-preset/v4
    \\package: zig@0.16.0
    \\layer: language
    \\extends: []
    \\files: []
    \\placements: []
    \\commands: []
    \\excludedFolders: []
    \\naming:
    \\  - {id: zig.source, kind: extension, value: .zig, case: sensitive}
    \\  - {id: zig.manifest, kind: manifest, value: build.zig.zon, case: sensitive}
    \\
;
pub const zig_project_yaml = "schema: project-toolchain/v2\npresets: [zig@0.16.0]\n";
pub const zig_preset_filename = "zig.toolchain-preset.yaml";
