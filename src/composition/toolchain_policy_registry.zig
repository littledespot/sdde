const toolchain = @import("../domain/toolchain.zig");
const artifacts = @import("../domain/workflow_artifact_registry.zig");

/// The engine's own policies, applied to every toolchain. They name only the engine's files; a stack's rules come from
/// the presets a project selects, never from here (ADR 0051).
pub const registry: toolchain.PolicyRegistry = .{ .contracts = &.{
    .{ .id = "core.safety@1", .naming = &.{
        .{ .id = .{ .bytes = "core.config" }, .kind = .reserved, .value = @import("../domain/config.zig").engine_config_basename, .case_sensitive = true },
        .{ .id = .{ .bytes = "core.providers" }, .kind = .reserved, .value = @import("../domain/bootstrap_roots.zig").llm_provider_config_basename, .case_sensitive = true },
        .{ .id = .{ .bytes = "core.toolchain" }, .kind = .reserved, .value = toolchain.project_filename, .case_sensitive = true },
        .{ .id = .{ .bytes = "core.workflow" }, .kind = .extension, .value = @import("../domain/workflow_inventory.zig").definition_suffix, .case_sensitive = true },
        .{ .id = .{ .bytes = "core.preset" }, .kind = .extension, .value = toolchain.preset_suffix, .case_sensitive = true },
        .{ .id = .{ .bytes = "core.specification" }, .kind = .reserved, .value = artifacts.specification_filename, .case_sensitive = true },
        .{ .id = .{ .bytes = "core.clarification-state" }, .kind = .reserved, .value = artifacts.clarification_state_filename, .case_sensitive = true },
    }, .files = &.{}, .placements = &.{}, .commands = &.{} },
} };
