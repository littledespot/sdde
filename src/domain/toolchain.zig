const filesystem_identity = @import("filesystem_identity.zig");
const naming_rule = @import("naming_rule.zig");

pub const project_schema = "project-toolchain/v2";
pub const preset_schema = "toolchain-preset/v2";
pub const project_filename = "toolchain.yaml";
pub const preset_suffix = ".toolchain-preset.yaml";
pub const max_document_bytes: usize = 1024 * 1024;
pub const max_total_bytes: usize = 16 * 1024 * 1024;
pub const max_presets: usize = 256;
pub const max_refs: usize = 32;
pub const max_yaml_events: usize = 4096;
pub const max_yaml_tokens: usize = 4096;
pub const max_yaml_nesting_depth: usize = 16;
pub const max_yaml_scalar_bytes: usize = 4096;

pub const Error = error{InvalidToolchain};
pub const Entry = struct { name: []const u8, size: u64, identity: filesystem_identity.FileIdentity };
pub const Capture = struct { name: []const u8, bytes: []const u8 };

pub const RawNode = union(enum) {
    scalar: []const u8,
    sequence: []const *const RawNode,
    mapping: []const Pair,
};
pub const Pair = struct { key: *const RawNode, value: *const RawNode };
pub const RawDocument = struct { name: []const u8, root: *const RawNode };

pub const Layer = enum { language, runtime, framework, build, @"test", environment };
/// The project layer selects presets; every stack fact comes from the presets it selects (ADR 0051).
pub const Project = struct { presets: []const []const u8 };
pub const Preset = struct {
    package: []const u8,
    package_id: []const u8,
    layer: Layer,
    extends: []const []const u8,
    /// The stack's lexical naming rules. Explicit empty means the preset declares none.
    naming: []const naming_rule.Rule,
};
pub const Registry = struct { presets: []const Preset };
pub const Resolved = struct { packages: []const *const Preset };
/// A named set of naming rules: an engine-owned policy, which names only the engine's own files and is always applied, or
/// one resolved preset's declarations under its package reference. No engine policy carries a stack fact (ADR 0051).
pub const PolicyContract = struct {
    id: []const u8,
    // Explicit empty means this policy contributes no naming rules.
    naming: []const naming_rule.Rule,
};
/// The engine-owned policies, each applied to every toolchain.
pub const PolicyRegistry = struct { contracts: []const PolicyContract };
