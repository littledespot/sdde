const std = @import("std");
const toolchain = @import("toolchain.zig");
const reference = @import("execution_reference.zig");
const naming = @import("naming_rule.zig");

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
    for (registry.presets) |preset| for (preset.naming) |rule| for (engine.contracts) |contract| for (contract.naming) |held| {
        if (std.mem.eql(u8, rule.id.bytes, held.id.bytes)) return error.InvalidToolchain;
    };
}

/// The engine's own policies first, every one applied, then the selected presets' naming declarations in resolved
/// package order. Every rule set is validated, a preset declares no `reserved` rule, which names the engine's own files,
/// and every policy ID and rule ID is unique across the whole toolchain, so no preset can redefine an engine rule or
/// another preset's.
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
        for (policies[0..index]) |prior| {
            if (std.mem.eql(u8, policy.id, prior.id)) return error.InvalidToolchain;
            for (policy.naming) |rule| for (prior.naming) |previous| {
                if (std.mem.eql(u8, rule.id.bytes, previous.id.bytes)) return error.InvalidToolchain;
            };
        }
    }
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
    return .{ .id = allocator.dupe(u8, contract.id) catch return error.InvalidToolchain, .naming = rules };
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
const test_registry: toolchain.PolicyRegistry = .{ .contracts = &.{.{ .id = "core.safety@1", .naming = &.{engine_rule} }} };

test "safety applies the engine policies first, then each preset's rules, and owns an immutable copy" {
    var source_id = "py.source".*;
    const presets = [_]toolchain.PolicyContract{
        .{ .id = "python@3.12.0", .naming = &.{.{ .id = .{ .bytes = &source_id }, .kind = .extension, .value = ".py", .case_sensitive = true }} },
        .{ .id = "pytest@8.0.0", .naming = &.{} },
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
    try reject.case(&.{.{ .id = "a@1.0.0", .naming = &.{.{ .id = .{ .bytes = "core.toolchain" }, .kind = .exact, .value = "x.yaml", .case_sensitive = true }} }});
    const shared: naming.Rule = .{ .id = .{ .bytes = "shared.source" }, .kind = .extension, .value = ".src", .case_sensitive = true };
    try reject.case(&.{ .{ .id = "a@1.0.0", .naming = &.{shared} }, .{ .id = "b@1.0.0", .naming = &.{shared} } });
    // The same package twice, and a preset that takes an engine policy's ID.
    try reject.case(&.{ .{ .id = "a@1.0.0", .naming = &.{} }, .{ .id = "a@1.0.0", .naming = &.{} } });
    try reject.case(&.{.{ .id = "core.safety@1", .naming = &.{} }});
    // A preset may not declare a `reserved` rule, which names the engine's own files.
    try reject.case(&.{.{ .id = "a@1.0.0", .naming = &.{.{ .id = .{ .bytes = "a.reserved" }, .kind = .reserved, .value = "a.yaml", .case_sensitive = true }} }});
    // A rule the lexical contract refuses: an extension without its dot, and a value with a separator.
    try reject.case(&.{.{ .id = "a@1.0.0", .naming = &.{.{ .id = .{ .bytes = "a.source" }, .kind = .extension, .value = "py", .case_sensitive = true }} }});
    try reject.case(&.{.{ .id = "a@1.0.0", .naming = &.{.{ .id = .{ .bytes = "a.manifest" }, .kind = .manifest, .value = "src/x.toml", .case_sensitive = true }} }});
    // Two engine policies with one ID.
    const duplicate: toolchain.PolicyRegistry = .{ .contracts = &.{ .{ .id = "core.safety@1", .naming = &.{} }, .{ .id = "core.safety@1", .naming = &.{} } } };
    try std.testing.expectError(error.InvalidToolchain, validate(std.testing.allocator, &.{}, duplicate));
}

test "an installed preset that takes an engine rule's ID is invalid whether or not it is selected" {
    const own: naming.Rule = .{ .id = .{ .bytes = "stack.source" }, .kind = .extension, .value = ".src", .case_sensitive = true };
    const taken: naming.Rule = .{ .id = .{ .bytes = "core.toolchain" }, .kind = .exact, .value = "x.yaml", .case_sensitive = true };
    const valid = [_]toolchain.Preset{.{ .package = "stack@1.0.0", .package_id = "stack", .layer = .language, .extends = &.{}, .naming = &.{own} }};
    try validateAgainstEngine(.{ .presets = &valid }, test_registry);
    const clashing = [_]toolchain.Preset{
        .{ .package = "stack@1.0.0", .package_id = "stack", .layer = .language, .extends = &.{}, .naming = &.{own} },
        .{ .package = "other@1.0.0", .package_id = "other", .layer = .runtime, .extends = &.{}, .naming = &.{taken} },
    };
    try std.testing.expectError(error.InvalidToolchain, validateAgainstEngine(.{ .presets = &clashing }, test_registry));
}
