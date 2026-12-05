const std = @import("std");
const toolchain = @import("toolchain.zig");
const reference = @import("execution_reference.zig");
const naming = @import("naming_rule.zig");
const stack = @import("toolchain_stack.zig");

pub const ValidToolchain = opaque {
    pub fn identity(self: *const ValidToolchain) reference.Ref {
        return validStorage(self).identity;
    }
    pub fn policies(self: *const ValidToolchain) []const toolchain.PolicyContract {
        return validStorage(self).policies;
    }
};

const ValidToolchainStorage = struct {
    identity: reference.Ref,
    policies: []const toolchain.PolicyContract,
};

pub const Owner = opaque {};
const OwnerStorage = struct {
    backing_allocator: std.mem.Allocator,
    arena: std.heap.ArenaAllocator,
    value: ValidToolchainStorage,
};

/// Every installed preset, selected or not, declares no rule ID an engine policy declares: the engine's rules apply to
/// every toolchain, so such a preset is invalid whatever a project selects.
pub fn validateAgainstEngine(registry: toolchain.Registry, engine: toolchain.PolicyRegistry) toolchain.Error!void {
    for (registry.presets) |preset| if (takesHeldId(engine.contracts, preset.naming)) return error.InvalidToolchain;
}

/// Whether a rule in `rules` takes the ID of a rule one of the `held` policies declares.
fn takesHeldId(held: []const toolchain.PolicyContract, rules: []const naming.Rule) bool {
    for (rules) |rule| for (held) |contract| for (contract.naming) |prior| if (std.mem.eql(u8, rule.id.bytes, prior.id.bytes)) return true;
    return false;
}

/// The engine's own policies first, every one applied, then the selected presets' declarations in resolved package
/// order: naming rules, file kinds, placements and commands. Every rule set is validated, a preset declares no
/// `reserved` rule, which names the engine's own files, and every policy ID and rule ID is unique across the whole
/// toolchain, so no preset can redefine an engine rule or another preset's. The presets' stack rules then validate as
/// a selection, their references resolving among the selected presets alone.
pub fn validate(
    backing_allocator: std.mem.Allocator,
    presets: []const toolchain.PolicyContract,
    registry: toolchain.PolicyRegistry,
) toolchain.Error!*Owner {
    for (presets) |preset| for (preset.naming) |rule| if (rule.kind == .reserved) return error.InvalidToolchain;
    const owner = backing_allocator.create(OwnerStorage) catch return error.InvalidToolchain;
    errdefer backing_allocator.destroy(owner);
    owner.* = .{ .backing_allocator = backing_allocator, .arena = .init(backing_allocator), .value = undefined };
    errdefer owner.arena.deinit();
    const allocator = owner.arena.allocator();
    const policies = allocator.alloc(toolchain.PolicyContract, registry.contracts.len + presets.len) catch return error.InvalidToolchain;
    for (registry.contracts, policies[0..registry.contracts.len]) |contract, *copy| copy.* = try owned(allocator, contract);
    for (presets, policies[registry.contracts.len..]) |contract, *copy| copy.* = try owned(allocator, contract);
    for (policies, 0..) |policy, index| {
        naming.validate(policy.naming) catch return error.InvalidToolchain;
        // Each rule set the gate seals is checked here too, whoever composed it: its kinds, placements and commands.
        try stack.validatePolicy(policy);
        for (policies[0..index]) |prior| if (std.mem.eql(u8, policy.id, prior.id)) return error.InvalidToolchain;
    }
    // An engine rule applies to every toolchain, so no other engine rule or preset rule takes its ID; the presets then
    // validate as one selection, their own rule IDs included.
    const engine = policies[0..registry.contracts.len];
    for (policies, 0..) |policy, index| if (takesHeldId(engine[0..@min(index, engine.len)], policy.naming)) return error.InvalidToolchain;
    try stack.validateSelection(policies[registry.contracts.len..]);
    owner.value = .{ .identity = reference.create(backing_allocator) catch return error.InvalidToolchain, .policies = policies };
    return @ptrCast(owner);
}

pub fn value(owner: *const Owner) *const ValidToolchain {
    return @ptrCast(&ownerStorageConst(owner).value);
}

pub fn retainedBytes(owner: *const Owner) usize {
    const storage = ownerStorageConst(owner);
    return @sizeOf(OwnerStorage) + storage.arena.queryCapacity();
}

pub fn deinitOwner(owner: *Owner) void {
    const storage = ownerStorage(owner);
    const allocator = storage.backing_allocator;
    storage.value.identity.release();
    storage.arena.deinit();
    allocator.destroy(storage);
}

/// A copy the owner's arena holds, so the valid toolchain borrows nothing from the registry or the parsed documents.
fn owned(allocator: std.mem.Allocator, contract: toolchain.PolicyContract) toolchain.Error!toolchain.PolicyContract {
    const rules = allocator.alloc(naming.Rule, contract.naming.len) catch return error.InvalidToolchain;
    for (contract.naming, rules) |rule, *item| {
        item.* = rule;
        item.id.bytes = allocator.dupe(u8, rule.id.bytes) catch return error.InvalidToolchain;
        item.value = allocator.dupe(u8, rule.value) catch return error.InvalidToolchain;
    }
    const files = allocator.alloc(toolchain.FileKind, contract.files.len) catch return error.InvalidToolchain;
    for (contract.files, files) |kind, *item| item.* = .{
        .id = try text(allocator, kind.id),
        .root = try text(allocator, kind.root),
        .include = try texts(allocator, kind.include),
        .exclude = try texts(allocator, kind.exclude),
        .intents = allocator.dupe(toolchain.Intent, kind.intents) catch return error.InvalidToolchain,
        .inference_priority = kind.inference_priority,
    };
    const placements = allocator.alloc(toolchain.Placement, contract.placements.len) catch return error.InvalidToolchain;
    for (contract.placements, placements) |placement, *item| item.* = .{
        .id = try text(allocator, placement.id),
        .kind = try text(allocator, placement.kind),
        .directory = try text(allocator, placement.directory),
        .transform = placement.transform,
        .prefix = try text(allocator, placement.prefix),
        .suffix = try text(allocator, placement.suffix),
    };
    const commands = allocator.alloc(toolchain.Command, contract.commands.len) catch return error.InvalidToolchain;
    for (contract.commands, commands) |command, *item| item.* = .{
        .id = try text(allocator, command.id),
        .role = command.role,
        .argv = try texts(allocator, command.argv),
        .mutability = command.mutability,
    };
    return .{ .id = try text(allocator, contract.id), .naming = rules, .files = files, .placements = placements, .commands = commands, .excluded_folders = try texts(allocator, contract.excluded_folders) };
}

fn text(allocator: std.mem.Allocator, bytes: []const u8) toolchain.Error![]const u8 {
    return allocator.dupe(u8, bytes) catch return error.InvalidToolchain;
}

fn texts(allocator: std.mem.Allocator, items: []const []const u8) toolchain.Error![]const []const u8 {
    const copies = allocator.alloc([]const u8, items.len) catch return error.InvalidToolchain;
    for (items, copies) |item, *copy| copy.* = try text(allocator, item);
    return copies;
}

fn ownerStorage(owner: *Owner) *OwnerStorage {
    return @ptrCast(@alignCast(owner));
}

fn ownerStorageConst(owner: *const Owner) *const OwnerStorage {
    return @ptrCast(@alignCast(owner));
}

fn validStorage(valid: *const ValidToolchain) *const ValidToolchainStorage {
    return @ptrCast(@alignCast(valid));
}

const engine_rule: naming.Rule = .{ .id = .{ .bytes = "core.toolchain" }, .kind = .reserved, .value = "toolchain.yaml", .case_sensitive = true };
const test_registry: toolchain.PolicyRegistry = .{ .contracts = &.{.{ .id = "core.safety@1", .naming = &.{engine_rule}, .files = &.{}, .placements = &.{}, .commands = &.{} }} };

test "safety applies the engine policies first, then each preset's rules, and owns an immutable copy" {
    var source_id = "py.source".*;
    const presets = [_]toolchain.PolicyContract{
        .{ .id = "python@3.12.0", .naming = &.{.{ .id = .{ .bytes = &source_id }, .kind = .extension, .value = ".py", .case_sensitive = true }}, .files = &.{}, .placements = &.{}, .commands = &.{} },
        .{ .id = "pytest@8.0.0", .naming = &.{}, .files = &.{}, .placements = &.{}, .commands = &.{} },
    };
    const owner = try validate(std.testing.allocator, &presets, test_registry);
    defer deinitOwner(owner);
    const policies = value(owner).policies();
    try std.testing.expectEqual(@as(usize, 3), policies.len);
    try std.testing.expectEqualStrings("core.safety@1", policies[0].id);
    try std.testing.expectEqualStrings("python@3.12.0", policies[1].id);
    try std.testing.expectEqualStrings("pytest@8.0.0", policies[2].id);
    // The copy is the owner's: changing the input afterwards changes nothing it holds.
    source_id[0] = 'x';
    try std.testing.expectEqualStrings("py.source", policies[1].naming[0].id.bytes);
    // No preset selected: the engine's own policies alone.
    const engine_only = try validate(std.testing.allocator, &.{}, test_registry);
    defer deinitOwner(engine_only);
    try std.testing.expectEqual(@as(usize, 1), value(engine_only).policies().len);
}

test "safety rejects a preset that redefines a rule, repeats an ID or declares an invalid rule" {
    const reject = struct {
        fn case(presets: []const toolchain.PolicyContract) !void {
            try std.testing.expectError(error.InvalidToolchain, validate(std.testing.allocator, presets, test_registry));
        }
    };
    // A preset rule that takes an engine rule's ID, and two presets that declare the same rule ID.
    try reject.case(&.{.{ .id = "a@1.0.0", .naming = &.{.{ .id = .{ .bytes = "core.toolchain" }, .kind = .exact, .value = "x.yaml", .case_sensitive = true }}, .files = &.{}, .placements = &.{}, .commands = &.{} }});
    const shared: naming.Rule = .{ .id = .{ .bytes = "shared.source" }, .kind = .extension, .value = ".src", .case_sensitive = true };
    try reject.case(&.{ .{ .id = "a@1.0.0", .naming = &.{shared}, .files = &.{}, .placements = &.{}, .commands = &.{} }, .{ .id = "b@1.0.0", .naming = &.{shared}, .files = &.{}, .placements = &.{}, .commands = &.{} } });
    // The same package twice, and a preset that takes an engine policy's ID.
    try reject.case(&.{ .{ .id = "a@1.0.0", .naming = &.{}, .files = &.{}, .placements = &.{}, .commands = &.{} }, .{ .id = "a@1.0.0", .naming = &.{}, .files = &.{}, .placements = &.{}, .commands = &.{} } });
    try reject.case(&.{.{ .id = "core.safety@1", .naming = &.{}, .files = &.{}, .placements = &.{}, .commands = &.{} }});
    // A preset may not declare a `reserved` rule, which names the engine's own files.
    try reject.case(&.{.{ .id = "a@1.0.0", .naming = &.{.{ .id = .{ .bytes = "a.reserved" }, .kind = .reserved, .value = "a.yaml", .case_sensitive = true }}, .files = &.{}, .placements = &.{}, .commands = &.{} }});
    // A rule the lexical contract refuses: an extension without its dot, and a value with a separator.
    try reject.case(&.{.{ .id = "a@1.0.0", .naming = &.{.{ .id = .{ .bytes = "a.source" }, .kind = .extension, .value = "py", .case_sensitive = true }}, .files = &.{}, .placements = &.{}, .commands = &.{} }});
    try reject.case(&.{.{ .id = "a@1.0.0", .naming = &.{.{ .id = .{ .bytes = "a.manifest" }, .kind = .manifest, .value = "src/x.toml", .case_sensitive = true }}, .files = &.{}, .placements = &.{}, .commands = &.{} }});
    // Two engine policies with one ID.
    const duplicate: toolchain.PolicyRegistry = .{ .contracts = &.{ .{ .id = "core.safety@1", .naming = &.{}, .files = &.{}, .placements = &.{}, .commands = &.{} }, .{ .id = "core.safety@1", .naming = &.{}, .files = &.{}, .placements = &.{}, .commands = &.{} } } };
    try std.testing.expectError(error.InvalidToolchain, validate(std.testing.allocator, &.{}, duplicate));
}

test "safety owns its copy of a preset's stack rules and rejects a selection that conflicts or names what it lacks" {
    var root = "lib".*;
    var executable = "stacktest".*;
    const rule: naming.Rule = .{ .id = .{ .bytes = "stack.source" }, .kind = .extension, .value = ".src", .case_sensitive = true };
    const kinds = [_]toolchain.FileKind{.{ .id = "stack.module", .root = &root, .include = &.{"stack.source"}, .exclude = &.{}, .intents = &.{ .read, .create }, .inference_priority = 10 }};
    const commands = [_]toolchain.Command{.{ .id = "stack.test", .role = .@"test", .argv = &.{&executable}, .mutability = .workspaceWrite }};
    const stack_policy: toolchain.PolicyContract = .{ .id = "stack@1.0.0", .naming = &.{rule}, .files = &kinds, .placements = &.{.{ .id = "stack.new", .kind = "stack.module", .directory = "lib", .transform = .kebab_case_v1, .prefix = "", .suffix = ".src" }}, .commands = &commands };
    const owner = try validate(std.testing.allocator, &.{stack_policy}, test_registry);
    defer deinitOwner(owner);
    root[0] = 'x';
    executable[0] = 'x';
    const held = value(owner).policies()[1];
    try std.testing.expectEqualStrings("lib", held.files[0].root);
    try std.testing.expectEqual(@as(u16, 10), held.files[0].inference_priority);
    try std.testing.expectEqualStrings("stacktest", held.commands[0].argv[0]);
    try std.testing.expectEqualStrings("stack.module", held.placements[0].kind);
    // A second preset filling the same role, and a placement for a kind no selected preset declares.
    const rival: toolchain.PolicyContract = .{ .id = "rival@1.0.0", .naming = &.{}, .files = &.{}, .placements = &.{}, .commands = &.{.{ .id = "rival.test", .role = .@"test", .argv = &.{"rival"}, .mutability = .workspaceWrite }} };
    try std.testing.expectError(error.InvalidToolchain, validate(std.testing.allocator, &.{ stack_policy, rival }, test_registry));
    const orphan: toolchain.PolicyContract = .{ .id = "orphan@1.0.0", .naming = &.{}, .files = &.{}, .placements = &.{.{ .id = "orphan.new", .kind = "absent", .directory = "lib", .transform = .kebab_case_v1, .prefix = "", .suffix = ".src" }}, .commands = &.{} };
    try std.testing.expectError(error.InvalidToolchain, validate(std.testing.allocator, &.{orphan}, test_registry));
    // An engine rule is no preset's to name: a kind can't include one.
    const engine_named: toolchain.PolicyContract = .{ .id = "engine-named@1.0.0", .naming = &.{}, .files = &.{.{ .id = "e.kind", .root = "e", .include = &.{"core.toolchain"}, .exclude = &.{}, .intents = &.{.read}, .inference_priority = 1 }}, .placements = &.{}, .commands = &.{} };
    try std.testing.expectError(error.InvalidToolchain, validate(std.testing.allocator, &.{engine_named}, test_registry));
}

test "an installed preset that takes an engine rule's ID is invalid whether or not it is selected" {
    const own: naming.Rule = .{ .id = .{ .bytes = "stack.source" }, .kind = .extension, .value = ".src", .case_sensitive = true };
    const taken: naming.Rule = .{ .id = .{ .bytes = "core.toolchain" }, .kind = .exact, .value = "x.yaml", .case_sensitive = true };
    const valid = [_]toolchain.Preset{.{ .package = "stack@1.0.0", .package_id = "stack", .layer = .language, .extends = &.{}, .naming = &.{own}, .files = &.{}, .placements = &.{}, .commands = &.{} }};
    try validateAgainstEngine(.{ .presets = &valid }, test_registry);
    const clashing = [_]toolchain.Preset{
        .{ .package = "stack@1.0.0", .package_id = "stack", .layer = .language, .extends = &.{}, .naming = &.{own}, .files = &.{}, .placements = &.{}, .commands = &.{} },
        .{ .package = "other@1.0.0", .package_id = "other", .layer = .runtime, .extends = &.{}, .naming = &.{taken}, .files = &.{}, .placements = &.{}, .commands = &.{} },
    };
    try std.testing.expectError(error.InvalidToolchain, validateAgainstEngine(.{ .presets = &clashing }, test_registry));
}
