const filesystem_identity = @import("filesystem_identity.zig");
const naming_rule = @import("naming_rule.zig");

pub const project_schema = "project-toolchain/v2";
pub const preset_schema = "toolchain-preset/v4";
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
    integer: i128,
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
    files: []const FileKind,
    placements: []const Placement,
    commands: []const Command,
    /// Project-relative folders discovery never opens (ADR 0050 Decision 4). The document requires the list; an
    /// in-memory preset that declares none leaves it empty.
    excluded_folders: []const []const u8 = &.{},

    /// The preset's declarations under its package reference.
    pub fn policy(self: Preset) PolicyContract {
        return .{ .id = self.package, .naming = self.naming, .files = self.files, .placements = self.placements, .commands = self.commands, .excluded_folders = self.excluded_folders };
    }
};
pub const Registry = struct { presets: []const Preset };
pub const Resolved = struct { packages: []const *const Preset };

/// What a file of a kind may be used for in a plan (10-toolchain-presets.md:315). A write is never inferred from read.
pub const Intent = enum { read, create, update, delete };
/// A kind of file a stack has: those under `root` whose basename matches one of its `include` naming rules and none of
/// its `exclude` ones, each named by ID from its preset or one the preset extends (ADR 0050 Decision 4). A path a plan
/// proposes declares its kind; an existing file belongs to the matching kind of highest `inference_priority`, and two
/// kinds whose roots overlap never share one (10-toolchain-presets.md §10.8).
pub const FileKind = struct {
    id: []const u8,
    root: []const u8,
    include: []const []const u8,
    exclude: []const []const u8,
    intents: []const Intent,
    inference_priority: u16,
};
/// Where a new file of a kind goes: `<directory>/<prefix><stem><suffix>`, the stem made of a name source by an engine
/// transform (10-toolchain-presets.md:161). The prefix may be empty; the suffix may not.
pub const Placement = struct {
    id: []const u8,
    kind: []const u8,
    directory: []const u8,
    transform: @import("name_transform.zig").Transform,
    prefix: []const u8,
    suffix: []const u8,
};
/// The engine's fixed, stack-neutral command roles (ADR 0050 Decision 4). The engine asks for a command by role, never by
/// tool; each preset maps the roles it fills to its own stack's command.
pub const CommandRole = enum {
    install,
    @"add-dependency",
    @"validate-package",
    build,
    typecheck,
    lint,
    @"test",
    @"test-file",
    regenerate,

    /// The argument placeholders the engine supplies for the role, each a whole argument after the executable
    /// (10-toolchain-presets.md:216). Every one is required.
    pub fn placeholders(self: CommandRole) []const Placeholder {
        return switch (self) {
            .@"add-dependency" => &.{ .package, .version },
            .@"validate-package" => &.{.package},
            .@"test-file" => &.{.file},
            .install, .build, .typecheck, .lint, .@"test", .regenerate => &.{},
        };
    }

    /// The mutability a command of the role may declare. The install and add roles change the dependencies, and no
    /// other role may: a validation command cannot alias them (10-toolchain-presets.md:228), and a build or generator
    /// writes only declared ephemeral or generated outputs, never a manifest or lockfile (:224, :265-267;
    /// 20-implement.md:235-238). Whether another role writes at all, such as a checker's cache, is its preset's to
    /// declare.
    pub fn admits(self: CommandRole, mutability: Mutability) bool {
        return switch (self) {
            .install, .@"add-dependency" => mutability == .dependencyMutation,
            .@"validate-package", .build, .typecheck, .lint, .@"test", .@"test-file", .regenerate => mutability != .dependencyMutation,
        };
    }
};
/// An argument the engine supplies: `{file}`, `{package}` or `{version}`, written as a whole argument.
pub const Placeholder = enum {
    file,
    package,
    version,

    pub fn token(self: Placeholder) []const u8 {
        return switch (self) {
            .file => "{file}",
            .package => "{package}",
            .version => "{version}",
        };
    }
};
/// What a command may change, as §10.4 declares it (10-toolchain-presets.md:220): nothing, files of the project's
/// workspace (such as build output or a test cache), or its dependencies.
pub const Mutability = enum { readOnly, workspaceWrite, dependencyMutation };
/// A command a preset declares for a role. It runs from the project root, without a shell; `argv[0]` is the executable,
/// never a placeholder. Its timeout, sandbox, network and effect limits come with Implement (ADR 0050 Decision 4).
pub const Command = struct {
    id: []const u8,
    role: CommandRole,
    argv: []const []const u8,
    mutability: Mutability,
};

/// A named set of rules: an engine-owned policy, which names only the engine's own files and is always applied, or one
/// resolved preset's declarations under its package reference. No engine policy carries a stack fact (ADR 0051).
pub const PolicyContract = struct {
    id: []const u8,
    // Explicit empty means this policy contributes no naming rules.
    naming: []const naming_rule.Rule,
    files: []const FileKind,
    placements: []const Placement,
    commands: []const Command,
    /// Project-relative folders discovery never opens, each matched by whole segments in any letter case, as the
    /// engine's own roots are (ADR 0050 Decision 4). A path, never a naming rule, so Spec's token scan never reads it. An
    /// engine policy declares none: the engine's own roots are pruned from the root registry.
    excluded_folders: []const []const u8 = &.{},
};
/// The engine-owned policies, each applied to every toolchain.
pub const PolicyRegistry = struct { contracts: []const PolicyContract };
