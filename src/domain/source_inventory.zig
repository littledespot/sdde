//! Shared physical source inventory; owning domains classify and account its entries.
const std = @import("std");
const identity = @import("filesystem_identity.zig");
const paths = @import("relative_directory_path.zig");
const unicode = @import("../ports/unicode_normalizer.zig");
pub const Observation = union(enum) { directory: identity.FileIdentity, file: identity.FileObservation, symlink: void, special: void, unreadable: void };
pub const Descriptor = struct { raw_path: []const u8, observation: Observation };
pub const Entry = struct { path: []const u8, raw_path: []const u8, observation: Observation };
pub const Limits = struct { entries: usize, depth: usize, duration_ms: i64 };
pub const Error = std.mem.Allocator.Error || error{InvalidSourceInventory};
/// Two entries whose paths differ only in letter case or Unicode form, so no target holds both: each normalized path.
pub const Collision = struct { first: []const u8, second: []const u8 };
pub const Checked = union(enum) { entries: []const Entry, collision: Collision };

/// The entries, checked, normalized and sorted by path; any invalid inventory, a case-fold collision or two entries that
/// are one physical file or folder included, is refused.
pub fn validate(a: std.mem.Allocator, raw: []const Descriptor, limits: Limits, normalizer: unicode.Normalizer, folder: unicode.CaseFolder) Error![]const Entry {
    const entries = switch (try check(a, raw, limits, normalizer, folder)) {
        .entries => |entries| entries,
        .collision => return error.InvalidSourceInventory,
    };
    for (try aliases(a, entries)) |aliased| if (aliased) return error.InvalidSourceInventory;
    return entries;
}

/// As `validate`, except that a case-fold collision is returned with both paths, so a reader that reports it can name
/// them, and entries that are one physical file or folder are left to the caller, who finds them with `aliases` (ADR 0050
/// Decision 6). Every other invalid inventory is still refused.
pub fn check(a: std.mem.Allocator, raw: []const Descriptor, limits: Limits, normalizer: unicode.Normalizer, folder: unicode.CaseFolder) Error!Checked {
    if (raw.len > limits.entries) return error.InvalidSourceInventory;
    const entries = try a.alloc(Entry, raw.len);
    const keys = try a.alloc([]const u8, raw.len);
    for (raw, 0..) |item, index| {
        paths.validate(item.raw_path) catch return error.InvalidSourceInventory;
        const normalized = normalizer.nfc(a, item.raw_path, paths.max_bytes) catch |err| return if (err == error.OutOfMemory) error.OutOfMemory else error.InvalidSourceInventory;
        paths.validate(normalized) catch return error.InvalidSourceInventory;
        if (std.mem.count(u8, normalized, "/") >= limits.depth) return error.InvalidSourceInventory;
        keys[index] = folder.key(a, normalized, paths.max_bytes * 4) catch |err| return if (err == error.OutOfMemory) error.OutOfMemory else error.InvalidSourceInventory;
        for (keys[0..index], 0..) |key, prior| if (std.mem.eql(u8, key, keys[index])) return .{ .collision = .{ .first = entries[prior].path, .second = normalized } };
        entries[index] = .{ .path = normalized, .raw_path = item.raw_path, .observation = item.observation };
    }
    std.mem.sort(Entry, entries, {}, struct {
        fn less(_: void, left: Entry, right: Entry) bool {
            return std.mem.order(u8, left.path, right.path) == .lt;
        }
    }.less);
    for (entries, 0..) |entry, index| if (std.mem.lastIndexOfScalar(u8, entry.raw_path, '/')) |slash| {
        const parent = for (entries[0..index]) |candidate| {
            if (std.mem.eql(u8, candidate.raw_path, entry.raw_path[0..slash])) break candidate;
        } else return error.InvalidSourceInventory;
        if (parent.observation != .directory) return error.InvalidSourceInventory;
    };
    return .{ .entries = entries };
}

/// For each entry, whether another is the same physical file or folder, as a hard link is. The entries may come from
/// more than one inventory.
pub fn aliases(a: std.mem.Allocator, entries: []const Entry) std.mem.Allocator.Error![]const bool {
    const flags = try a.alloc(bool, entries.len);
    @memset(flags, false);
    const order = try a.alloc(usize, entries.len);
    for (order, 0..) |*slot, index| slot.* = index;
    const Order = struct {
        entries: []const Entry,
        fn less(context: @This(), left: usize, right: usize) bool {
            const left_id = physical(context.entries[left].observation) orelse return false;
            const right_id = physical(context.entries[right].observation) orelse return true;
            if (left_id.filesystem_id != right_id.filesystem_id) return left_id.filesystem_id < right_id.filesystem_id;
            if (left_id.file_id != right_id.file_id) return left_id.file_id < right_id.file_id;
            return left_id.generation_id < right_id.generation_id;
        }
    };
    // Entries with an identity sort together, the rest last, so equal identities are neighbours.
    std.mem.sort(usize, order, Order{ .entries = entries }, Order.less);
    for (order[0..order.len -| 1], order[@min(order.len, 1)..]) |left, right| {
        const left_id = physical(entries[left].observation) orelse break;
        const right_id = physical(entries[right].observation) orelse break;
        if (left_id.eql(right_id)) {
            flags[left] = true;
            flags[right] = true;
        }
    }
    return flags;
}

fn physical(observation: Observation) ?identity.FileIdentity {
    return switch (observation) {
        .directory => |id| id,
        .file => |file| file.identity,
        else => null,
    };
}
