//! A preset's stack rules beyond naming: its file kinds, placements and commands (ADR 0050 Decision 4). Each rule set
//! validates alone; a set of rule sets validates as a selection. The toolchain stage's registry step checks every
//! installed preset alone and with the presets it extends, since presets compose (10-toolchain-presets.md:27), so
//! whether the registry is valid never depends on what a project selects; the safety gate then checks the selected
//! set. The engine reads them by kind and by role and names no stack (ADR 0051).
const std = @import("std");
const toolchain = @import("toolchain.zig");
const naming = @import("naming_rule.zig");
const paths = @import("project_path.zig");

pub const max_entries = 64;
pub const max_arguments = 32;

/// One rule set alone. A kind has a portable root, at least one include rule and a read intent; a placement a portable
/// directory, a prefix and a suffix within one segment, the suffix not empty; a command its executable, then a whole
/// argument for each placeholder its role takes, a mutability its role admits, and a role no other command of the set
/// fills; an excluded folder is a portable project-relative path, listed once.
pub fn validatePolicy(policy: toolchain.PolicyContract) toolchain.Error!void {
    if (policy.files.len > max_entries or policy.placements.len > max_entries or policy.commands.len > max_entries or policy.excluded_folders.len > max_entries) return error.InvalidToolchain;
    for (policy.excluded_folders, 0..) |folder, index| {
        if (!paths.valid(folder)) return error.InvalidToolchain;
        for (policy.excluded_folders[0..index]) |prior| if (std.mem.eql(u8, prior, folder)) return error.InvalidToolchain;
    }
    for (policy.files, 0..) |kind, index| {
        if (!naming.idValid(kind.id) or !paths.valid(kind.root) or kind.include.len == 0 or !hasIntent(kind.intents, .read)) return error.InvalidToolchain;
        for (kind.include) |id| if (!naming.idValid(id)) return error.InvalidToolchain;
        for (kind.exclude) |id| if (!naming.idValid(id)) return error.InvalidToolchain;
        for (kind.intents, 0..) |intent, at| for (kind.intents[0..at]) |prior| if (prior == intent) return error.InvalidToolchain;
        for (policy.files[0..index]) |prior| if (std.mem.eql(u8, prior.id, kind.id)) return error.InvalidToolchain;
    }
    for (policy.placements, 0..) |placement, index| {
        if (!naming.idValid(placement.id) or !naming.idValid(placement.kind) or !paths.valid(placement.directory)) return error.InvalidToolchain;
        if (placement.suffix.len == 0 or std.mem.indexOfAny(u8, placement.suffix, "/\\") != null or std.mem.indexOfAny(u8, placement.prefix, "/\\") != null) return error.InvalidToolchain;
        for (policy.placements[0..index]) |prior| if (std.mem.eql(u8, prior.id, placement.id)) return error.InvalidToolchain;
    }
    for (policy.commands, 0..) |command, index| {
        if (!naming.idValid(command.id) or !command.role.admits(command.mutability)) return error.InvalidToolchain;
        try validateArguments(command);
        for (policy.commands[0..index]) |prior| if (std.mem.eql(u8, prior.id, command.id) or prior.role == command.role) return error.InvalidToolchain;
    }
    for (policy.files, 0..) |kind, index| for (policy.files[0..index]) |prior| if (tied(kind, prior)) return error.InvalidToolchain;
}

/// Rule sets as one selection, each already valid alone (`validatePolicy` and the naming-rule contract): no two sets
/// share a naming-rule, kind, placement or command ID, so none redefines another's, or fill one role, so the engine
/// finds a role's command without choosing between stacks; every kind's rules and every placement's kind lie within
/// the selection, the kind creatable and its root holding the placement's directory; and no two sets' kinds tie.
pub fn validateSelection(policies: []const toolchain.PolicyContract) toolchain.Error!void {
    for (policies, 0..) |policy, index| for (policies[0..index]) |other| {
        for (policy.naming) |rule| for (other.naming) |prior| if (std.mem.eql(u8, prior.id.bytes, rule.id.bytes)) return error.InvalidToolchain;
        for (policy.files) |kind| for (other.files) |prior| if (std.mem.eql(u8, prior.id, kind.id) or tied(kind, prior)) return error.InvalidToolchain;
        for (policy.placements) |placement| for (other.placements) |prior| if (std.mem.eql(u8, prior.id, placement.id)) return error.InvalidToolchain;
        for (policy.commands) |command| for (other.commands) |prior| {
            if (std.mem.eql(u8, prior.id, command.id) or prior.role == command.role) return error.InvalidToolchain;
        };
    };
    for (policies) |policy| {
        for (policy.files) |kind| {
            for (kind.include) |id| if (!hasRule(policies, id)) return error.InvalidToolchain;
            for (kind.exclude) |id| if (!hasRule(policies, id)) return error.InvalidToolchain;
        }
        for (policy.placements) |placement| {
            const kind = findKind(policies, placement.kind) orelse return error.InvalidToolchain;
            if (!hasIntent(kind.intents, .create)) return error.InvalidToolchain;
            if (!std.mem.eql(u8, placement.directory, kind.root) and !paths.within(kind.root, placement.directory)) return error.InvalidToolchain;
        }
    }
}

/// The one command the selected toolchain declares for a role, or null when no preset fills it.
pub fn commandFor(policies: []const toolchain.PolicyContract, role: toolchain.CommandRole) ?toolchain.Command {
    for (policies) |policy| for (policy.commands) |command| if (command.role == role) return command;
    return null;
}

/// Whether two kinds tie: their roots are equal or nested and they share an inference priority, so an existing file
/// both match would have no kind. A tie fails at compilation (10-toolchain-presets.md §10.8).
fn tied(kind: toolchain.FileKind, other: toolchain.FileKind) bool {
    return kind.inference_priority == other.inference_priority and overlaps(kind.root, other.root);
}

fn overlaps(left: []const u8, right: []const u8) bool {
    return std.mem.eql(u8, left, right) or paths.within(left, right) or paths.within(right, left);
}

fn validateArguments(command: toolchain.Command) toolchain.Error!void {
    if (command.argv.len == 0 or command.argv.len > max_arguments) return error.InvalidToolchain;
    var seen = std.enums.EnumSet(toolchain.Placeholder).initEmpty();
    for (command.argv, 0..) |argument, index| {
        if (argument.len == 0 or !std.unicode.utf8ValidateSlice(argument)) return error.InvalidToolchain;
        for (argument) |byte| if (byte < 0x20 or byte == 0x7f) return error.InvalidToolchain;
        if (std.mem.indexOfAny(u8, argument, "{}") == null) continue;
        // A value the engine supplies is a whole argument (10-toolchain-presets.md:216), one the role takes, and never
        // the executable, which the preset names (:218).
        const placeholder = placeholderOf(argument) orelse return error.InvalidToolchain;
        if (index == 0 or !takes(command.role.placeholders(), placeholder) or seen.contains(placeholder)) return error.InvalidToolchain;
        seen.insert(placeholder);
    }
    for (command.role.placeholders()) |placeholder| if (!seen.contains(placeholder)) return error.InvalidToolchain;
}

fn placeholderOf(argument: []const u8) ?toolchain.Placeholder {
    inline for (@typeInfo(toolchain.Placeholder).@"enum".fields) |field| {
        const member: toolchain.Placeholder = @enumFromInt(field.value);
        if (std.mem.eql(u8, argument, member.token())) return member;
    }
    return null;
}

fn hasRule(policies: []const toolchain.PolicyContract, id: []const u8) bool {
    for (policies) |policy| for (policy.naming) |rule| if (std.mem.eql(u8, rule.id.bytes, id)) return true;
    return false;
}

fn findKind(policies: []const toolchain.PolicyContract, id: []const u8) ?toolchain.FileKind {
    for (policies) |policy| for (policy.files) |kind| if (std.mem.eql(u8, kind.id, id)) return kind;
    return null;
}

fn hasIntent(intents: []const toolchain.Intent, intent: toolchain.Intent) bool {
    for (intents) |present| if (present == intent) return true;
    return false;
}

fn takes(placeholders: []const toolchain.Placeholder, placeholder: toolchain.Placeholder) bool {
    for (placeholders) |present| if (present == placeholder) return true;
    return false;
}

fn ruleOf(comptime id: []const u8, kind: naming.Kind, comptime value: []const u8) naming.Rule {
    return .{ .id = .{ .bytes = id }, .kind = kind, .value = value, .case_sensitive = true };
}

/// A stack the engine knows nothing of, described completely by its preset: modules under `lib`, and tests beside them,
/// which outrank modules for an existing file both match.
const valid_preset: toolchain.Preset = .{
    .package = "stack@1.0.0",
    .package_id = "stack",
    .layer = .language,
    .extends = &.{},
    .naming = &.{ ruleOf("stack.source", .extension, ".src"), ruleOf("stack.test", .glob, "check_*.src") },
    .files = &.{
        .{ .id = "stack.module", .root = "lib", .include = &.{"stack.source"}, .exclude = &.{}, .intents = &.{ .read, .create, .update }, .inference_priority = 10 },
        .{ .id = "stack.unit-test", .root = "lib", .include = &.{"stack.test"}, .exclude = &.{}, .intents = &.{ .read, .create, .update }, .inference_priority = 20 },
    },
    .placements = &.{
        .{ .id = "stack.new-module", .kind = "stack.module", .directory = "lib", .transform = .kebab_case_v1, .prefix = "", .suffix = ".src" },
        .{ .id = "stack.new-test", .kind = "stack.unit-test", .directory = "lib", .transform = .kebab_case_v1, .prefix = "check_", .suffix = ".src" },
    },
    .commands = &.{
        .{ .id = "stack.install", .role = .install, .argv = &.{ "stackpm", "install" }, .mutability = .dependencyMutation },
        .{ .id = "stack.add", .role = .@"add-dependency", .argv = &.{ "stackpm", "add", "{package}", "{version}" }, .mutability = .dependencyMutation },
        .{ .id = "stack.test-file", .role = .@"test-file", .argv = &.{ "stacktest", "{file}" }, .mutability = .workspaceWrite },
        // A checker that keeps a cache declares the write.
        .{ .id = "stack.lint", .role = .lint, .argv = &.{"stacklint"}, .mutability = .workspaceWrite },
    },
};

test "a preset that describes its stack completely validates, and the engine finds a command by its role" {
    const policy = valid_preset.policy();
    try validatePolicy(policy);
    try validateSelection(&.{policy});
    try std.testing.expectEqualStrings("stack.test-file", commandFor(&.{policy}, .@"test-file").?.id);
    try std.testing.expect(commandFor(&.{policy}, .build) == null);
}

test "a rule set's file kinds, placements and commands are rejected when malformed" {
    const reject = struct {
        fn case(policy: toolchain.PolicyContract) !void {
            try std.testing.expectError(error.InvalidToolchain, validatePolicy(policy));
        }
    };
    const base = valid_preset.policy();
    // A kind with no read intent, a root no target accepts, no include rule, or a repeated intent.
    var kind_bad = base;
    for ([_]toolchain.FileKind{
        .{ .id = "k", .root = "lib", .include = &.{"stack.source"}, .exclude = &.{}, .intents = &.{.create}, .inference_priority = 1 },
        .{ .id = "k", .root = "../lib", .include = &.{"stack.source"}, .exclude = &.{}, .intents = &.{.read}, .inference_priority = 1 },
        .{ .id = "k", .root = "lib", .include = &.{}, .exclude = &.{}, .intents = &.{.read}, .inference_priority = 1 },
        .{ .id = "k", .root = "lib", .include = &.{"stack.source"}, .exclude = &.{}, .intents = &.{ .read, .read }, .inference_priority = 1 },
    }) |kind| {
        kind_bad.files = &.{kind};
        try reject.case(kind_bad);
    }
    // Two kinds whose roots overlap with one inference priority leave an existing file a tie; disjoint roots may share one.
    kind_bad.files = &.{ base.files[0], .{ .id = "stack.nested", .root = "lib/nested", .include = &.{"stack.source"}, .exclude = &.{}, .intents = &.{.read}, .inference_priority = 10 } };
    try reject.case(kind_bad);
    kind_bad.files = &.{ base.files[0], .{ .id = "stack.docs", .root = "docs", .include = &.{"stack.source"}, .exclude = &.{}, .intents = &.{.read}, .inference_priority = 10 } };
    try validatePolicy(kind_bad);
    // A placement whose suffix or prefix has a separator, whose suffix is empty, or whose directory no target accepts.
    var placement_bad = base;
    for ([_]toolchain.Placement{
        .{ .id = "p", .kind = "stack.module", .directory = "lib", .transform = .kebab_case_v1, .prefix = "", .suffix = "/x.src" },
        .{ .id = "p", .kind = "stack.module", .directory = "lib", .transform = .kebab_case_v1, .prefix = "x/", .suffix = ".src" },
        .{ .id = "p", .kind = "stack.module", .directory = "lib", .transform = .kebab_case_v1, .prefix = "", .suffix = "" },
        .{ .id = "p", .kind = "stack.module", .directory = "lib/con", .transform = .kebab_case_v1, .prefix = "", .suffix = ".src" },
    }) |placement| {
        placement_bad.placements = &.{placement};
        try reject.case(placement_bad);
    }
    // A command with a placeholder its role doesn't take, a missing or repeated one, one inside an argument, a
    // placeholder as the executable, a mutability its role may not declare, or no arguments at all.
    var command_bad = base;
    for ([_]toolchain.Command{
        .{ .id = "c", .role = .lint, .argv = &.{ "stacklint", "{file}" }, .mutability = .readOnly },
        .{ .id = "c", .role = .@"test-file", .argv = &.{"stacktest"}, .mutability = .workspaceWrite },
        .{ .id = "c", .role = .@"test-file", .argv = &.{ "stacktest", "{file}", "{file}" }, .mutability = .workspaceWrite },
        .{ .id = "c", .role = .@"test-file", .argv = &.{ "stacktest", "--file={file}" }, .mutability = .workspaceWrite },
        .{ .id = "c", .role = .@"test-file", .argv = &.{"{file}"}, .mutability = .workspaceWrite },
        .{ .id = "c", .role = .lint, .argv = &.{"stacklint"}, .mutability = .dependencyMutation },
        .{ .id = "c", .role = .install, .argv = &.{ "stackpm", "install" }, .mutability = .readOnly },
        .{ .id = "c", .role = .build, .argv = &.{}, .mutability = .workspaceWrite },
        .{ .id = "c", .role = .build, .argv = &.{ "stackbuild", "" }, .mutability = .workspaceWrite },
    }) |command| {
        command_bad.commands = &.{command};
        try reject.case(command_bad);
    }
    // A build or a generator writes declared outputs, never the dependencies; a build may write its workspace.
    for ([_]toolchain.CommandRole{ .build, .regenerate }) |role| {
        command_bad.commands = &.{.{ .id = "c", .role = role, .argv = &.{"stackgen"}, .mutability = .dependencyMutation }};
        try reject.case(command_bad);
    }
    command_bad.commands = &.{.{ .id = "c", .role = .build, .argv = &.{"stackbuild"}, .mutability = .workspaceWrite }};
    try validatePolicy(command_bad);
    // One preset filling a role twice can never be selected, nor one declaring a command ID twice.
    command_bad.commands = &.{ base.commands[3], .{ .id = "stack.lint2", .role = .lint, .argv = &.{"other"}, .mutability = .readOnly } };
    try reject.case(command_bad);
    command_bad.commands = &.{ base.commands[3], .{ .id = "stack.lint", .role = .build, .argv = &.{"other"}, .mutability = .workspaceWrite } };
    try reject.case(command_bad);
}

test "a rule set's excluded folders are portable project-relative paths, each listed once" {
    var policy = valid_preset.policy();
    policy.excluded_folders = &.{ "lib/generated", "node_modules", "lib/Build" };
    try validatePolicy(policy);
    // An absolute, escaping, empty, trailing-separator or reserved-name path, or one listed twice.
    for ([_][]const []const u8{
        &.{"/lib/generated"},
        &.{"../outside"},
        &.{"lib/../lib"},
        &.{""},
        &.{"lib/"},
        &.{"lib/con"},
        &.{"lib\\generated"},
        &.{ "lib/generated", "lib/generated" },
    }) |folders| {
        policy.excluded_folders = folders;
        try std.testing.expectError(error.InvalidToolchain, validatePolicy(policy));
    }
    // A list longer than any other rule list may be.
    var many: [max_entries + 1][]const u8 = undefined;
    var names: [max_entries + 1][8]u8 = undefined;
    for (&many, &names, 0..) |*folder, *name, index| folder.* = try std.fmt.bufPrint(name, "f{d}", .{index});
    policy.excluded_folders = &many;
    try std.testing.expectError(error.InvalidToolchain, validatePolicy(policy));
    policy.excluded_folders = many[0..max_entries];
    try validatePolicy(policy);
}

test "a selection resolves every reference within itself, so a preset composes with the presets it extends" {
    const reject = struct {
        fn case(policies: []const toolchain.PolicyContract) !void {
            try std.testing.expectError(error.InvalidToolchain, validateSelection(policies));
        }
    };
    const stack = valid_preset.policy();
    // A test layer: its kind names the stack's rule, and its placement the stack's kind.
    const layered: toolchain.PolicyContract = .{
        .id = "layer@1.0.0",
        .naming = &.{ruleOf("layer.check", .glob, "*.check.src")},
        .files = &.{.{ .id = "layer.check", .root = "lib", .include = &.{"layer.check"}, .exclude = &.{"stack.test"}, .intents = &.{ .read, .create }, .inference_priority = 30 }},
        .placements = &.{.{ .id = "layer.module", .kind = "stack.module", .directory = "lib/extra", .transform = .kebab_case_v1, .prefix = "", .suffix = ".src" }},
        .commands = &.{},
    };
    try validateSelection(&.{ stack, layered });
    // Without the stack its include, exclude and placement references resolve to nothing.
    var lone = layered;
    lone.placements = &.{};
    lone.files = &.{.{ .id = "layer.check", .root = "lib", .include = &.{"layer.check"}, .exclude = &.{"stack.test"}, .intents = &.{.read}, .inference_priority = 30 }};
    try reject.case(&.{lone});
    try reject.case(&.{layered});
    // A placement for a kind that may not be created, or outside its kind's root; a kind tied with the stack's.
    var bad = layered;
    bad.files = &.{.{ .id = "layer.check", .root = "lib", .include = &.{"layer.check"}, .exclude = &.{}, .intents = &.{.read}, .inference_priority = 30 }};
    bad.placements = &.{.{ .id = "layer.p", .kind = "layer.check", .directory = "lib", .transform = .kebab_case_v1, .prefix = "", .suffix = ".check.src" }};
    try reject.case(&.{ stack, bad });
    bad = layered;
    bad.placements = &.{.{ .id = "layer.p", .kind = "stack.module", .directory = "other", .transform = .kebab_case_v1, .prefix = "", .suffix = ".src" }};
    try reject.case(&.{ stack, bad });
    bad = layered;
    bad.files = &.{.{ .id = "layer.check", .root = "lib", .include = &.{"layer.check"}, .exclude = &.{}, .intents = &.{ .read, .create }, .inference_priority = 20 }};
    try reject.case(&.{ stack, bad });
    // A layer redeclaring one of the stack's naming rules, filling a role the stack fills, or reusing one of its kind
    // or placement IDs.
    bad = layered;
    bad.naming = &.{ ruleOf("layer.check", .glob, "*.check.src"), ruleOf("stack.source", .extension, ".src") };
    try reject.case(&.{ stack, bad });
    bad = layered;
    bad.commands = &.{.{ .id = "layer.lint", .role = .lint, .argv = &.{"layerlint"}, .mutability = .readOnly }};
    try reject.case(&.{ stack, bad });
    bad = layered;
    bad.files = &.{.{ .id = "stack.module", .root = "lib", .include = &.{"layer.check"}, .exclude = &.{}, .intents = &.{.read}, .inference_priority = 30 }};
    try reject.case(&.{ stack, bad });
    bad = layered;
    bad.placements = &.{.{ .id = "stack.new-module", .kind = "stack.module", .directory = "lib", .transform = .kebab_case_v1, .prefix = "", .suffix = ".src" }};
    try reject.case(&.{ stack, bad });
}

test "two selected presets may not declare one command ID or fill one role" {
    const first: toolchain.PolicyContract = .{ .id = "a@1.0.0", .naming = &.{}, .files = &.{}, .placements = &.{}, .commands = &.{.{ .id = "a.test", .role = .@"test", .argv = &.{"a"}, .mutability = .workspaceWrite }} };
    const same_role: toolchain.PolicyContract = .{ .id = "b@1.0.0", .naming = &.{}, .files = &.{}, .placements = &.{}, .commands = &.{.{ .id = "b.test", .role = .@"test", .argv = &.{"b"}, .mutability = .workspaceWrite }} };
    const same_id: toolchain.PolicyContract = .{ .id = "b@1.0.0", .naming = &.{}, .files = &.{}, .placements = &.{}, .commands = &.{.{ .id = "a.test", .role = .lint, .argv = &.{"b"}, .mutability = .readOnly }} };
    const other: toolchain.PolicyContract = .{ .id = "b@1.0.0", .naming = &.{}, .files = &.{}, .placements = &.{}, .commands = &.{.{ .id = "b.lint", .role = .lint, .argv = &.{"b"}, .mutability = .readOnly }} };
    try std.testing.expectError(error.InvalidToolchain, validateSelection(&.{ first, same_role }));
    try std.testing.expectError(error.InvalidToolchain, validateSelection(&.{ first, same_id }));
    try validateSelection(&.{ first, other });
}
