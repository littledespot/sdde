//! Immutable captured principle prose, chunked for transport. No semantic inference.
const std = @import("std");
const inventory = @import("source_inventory.zig");
const identity = @import("filesystem_identity.zig");
const coordinates = @import("source_coordinates.zig");
pub const Error = std.mem.Allocator.Error || @import("canonical_json.zig").Error || error{InvalidPrincipleRegistry};
pub const limits: inventory.Limits = .{ .entries = 1024, .depth = 16, .duration_ms = 5000 };
pub const max_source_bytes: usize = 1024 * 1024;
pub const max_total_bytes: usize = 8 * 1024 * 1024;
pub const chunk_bytes: usize = 16 * 1024;
pub const Root = struct { path: []const u8, identity: identity.FileIdentity };
pub const Id = struct { root: identity.FileIdentity, ordinal: u64, revision: u64 };
pub const SourceId = struct {
    pub const model_scalar = "ordinal";
    ordinal: u32,
};
pub const ChunkId = struct {
    pub const model_scalar = "ordinal";
    ordinal: u32,
};
pub const Kind = enum { directory, mechanical_toolchain_layer_excluded, semantic_markdown };
pub const Entry = struct { descriptor: inventory.Entry, kind: Kind };
pub const Raw = struct { root: Root, entries: []const inventory.Descriptor };
pub const Inventory = struct { root: Root, entries: []const Entry, source_bytes: usize };
pub const Capture = struct { entry: u32, bytes: []const u8 };
pub const Captured = struct { inventory: Inventory, sources: []const Capture };
pub const Source = struct { id: SourceId, entry: u32, bytes: []const u8 };
pub const Chunk = struct { id: ChunkId, source: SourceId, span: coordinates.Span };
pub const Registry = struct {
    id: Id,
    inventory: Inventory,
    sources: []const Source,
    chunks: []const Chunk,
    next_source: u32,
    next_chunk: u32,
};

pub fn classify(a: std.mem.Allocator, raw: Raw, normalizer: @import("../ports/unicode_normalizer.zig").Normalizer, folder: @import("../ports/unicode_normalizer.zig").CaseFolder) Error!Inventory {
    @import("relative_directory_path.zig").validate(raw.root.path) catch return error.InvalidPrincipleRegistry;
    const checked = inventory.validate(a, raw.entries, limits, normalizer, folder) catch |err| return if (err == error.OutOfMemory) error.OutOfMemory else error.InvalidPrincipleRegistry;
    const entries = try a.alloc(Entry, checked.len);
    for (checked, entries) |item, *entry| {
        const kind: Kind = switch (item.observation) {
            .directory => .directory,
            .file => if (std.mem.eql(u8, item.path, @import("toolchain.zig").project_filename)) .mechanical_toolchain_layer_excluded else if (std.mem.endsWith(u8, item.path, ".md")) .semantic_markdown else return error.InvalidPrincipleRegistry,
            else => return error.InvalidPrincipleRegistry,
        };
        entry.* = .{ .descriptor = item, .kind = kind };
    }
    var result: Inventory = .{ .root = raw.root, .entries = entries, .source_bytes = 0 };
    for (entries) |entry| if (entry.kind == .semantic_markdown) {
        const size = entry.descriptor.observation.file.size;
        if (size > max_source_bytes or size > max_total_bytes - result.source_bytes) return error.InvalidPrincipleRegistry;
        result.source_bytes += @intCast(size);
    };
    try validateInventory(result);
    return result;
}

pub fn validateInventory(value: Inventory) Error!void {
    @import("relative_directory_path.zig").validate(value.root.path) catch return error.InvalidPrincipleRegistry;
    if (value.entries.len > limits.entries) return error.InvalidPrincipleRegistry;
    var mechanical: usize = 0;
    var total: usize = 0;
    for (value.entries, 0..) |entry, index| {
        const path = entry.descriptor.path;
        @import("relative_directory_path.zig").validate(path) catch return error.InvalidPrincipleRegistry;
        @import("relative_directory_path.zig").validate(entry.descriptor.raw_path) catch return error.InvalidPrincipleRegistry;
        if (std.mem.count(u8, path, "/") >= limits.depth or (index != 0 and std.mem.order(u8, value.entries[index - 1].descriptor.path, path) != .lt)) return error.InvalidPrincipleRegistry;
        switch (entry.kind) {
            .directory => if (entry.descriptor.observation != .directory) return error.InvalidPrincipleRegistry,
            .mechanical_toolchain_layer_excluded => {
                if (entry.descriptor.observation != .file or !std.mem.eql(u8, path, @import("toolchain.zig").project_filename)) return error.InvalidPrincipleRegistry;
                mechanical += 1;
            },
            .semantic_markdown => {
                if (entry.descriptor.observation != .file or !std.mem.endsWith(u8, path, ".md")) return error.InvalidPrincipleRegistry;
                const size = entry.descriptor.observation.file.size;
                if (size > max_source_bytes or size > max_total_bytes - total) return error.InvalidPrincipleRegistry;
                total += @intCast(size);
            },
        }
        if (std.mem.lastIndexOfScalar(u8, path, '/')) |slash| {
            for (value.entries[0..index]) |parent| {
                if (std.mem.eql(u8, parent.descriptor.path, path[0..slash]) and parent.kind == .directory) break;
            } else return error.InvalidPrincipleRegistry;
        }
    }
    if (mechanical != 1 or total != value.source_bytes) return error.InvalidPrincipleRegistry;
}

/// The registry of the principles this run captured. Every run numbers its sources and chunks afresh.
pub fn build(a: std.mem.Allocator, captured: Captured) Error!Registry {
    try validateInventory(captured.inventory);
    var result: Registry = .{
        .id = .{ .root = captured.inventory.root.identity, .ordinal = 1, .revision = 1 },
        .inventory = captured.inventory,
        .sources = &.{},
        .chunks = &.{},
        .next_source = 1,
        .next_chunk = 1,
    };
    var sources: std.ArrayList(Source) = .empty;
    var chunks: std.ArrayList(Chunk) = .empty;
    var cursor: usize = 0;
    for (captured.inventory.entries, 0..) |entry, index| {
        if (entry.kind != .semantic_markdown) continue;
        if (cursor >= captured.sources.len) return error.InvalidPrincipleRegistry;
        const source = captured.sources[cursor];
        cursor += 1;
        if (source.entry != index + 1 or source.bytes.len != entry.descriptor.observation.file.size or !std.unicode.utf8ValidateSlice(source.bytes)) return error.InvalidPrincipleRegistry;
        const id: SourceId = .{ .ordinal = try allocate(&result.next_source) };
        try sources.append(a, .{ .id = id, .entry = @intCast(index + 1), .bytes = source.bytes });
        var start: coordinates.Position = .{ .byte = 0, .line = 1, .column = 1 };
        while (start.byte < source.bytes.len) {
            var end = start;
            while (end.byte < source.bytes.len and end.byte - start.byte < chunk_bytes) end = coordinates.advance(source.bytes, end) catch return error.InvalidPrincipleRegistry;
            const span: coordinates.Span = .{ .start = start, .end = end };
            try chunks.append(a, .{ .id = .{ .ordinal = try allocate(&result.next_chunk) }, .source = id, .span = span });
            start = end;
        }
    }
    if (cursor != captured.sources.len) return error.InvalidPrincipleRegistry;
    result.sources = try sources.toOwnedSlice(a);
    result.chunks = try chunks.toOwnedSlice(a);
    try validate(result);
    return result;
}

/// The path, under the principles root, of the file a captured source came from. `source` belongs to `value`, whose
/// validation holds that its entry is one of the inventory's.
pub fn sourcePath(value: Registry, source: Source) []const u8 {
    return value.inventory.entries[source.entry - 1].descriptor.path;
}

/// The path of each captured principle file, in the registry's order: the toolchain layer is no principle file and has none.
pub fn sourcePaths(a: std.mem.Allocator, value: Registry) std.mem.Allocator.Error![]const []const u8 {
    const paths = try a.alloc([]const u8, value.sources.len);
    for (value.sources, paths) |source, *path| path.* = sourcePath(value, source);
    return paths;
}

pub fn validate(value: Registry) Error!void {
    try validateInventory(value.inventory);
    if (value.id.ordinal == 0 or value.id.revision == 0 or !value.id.root.eql(value.inventory.root.identity) or value.next_source == 0 or value.next_chunk == 0) return error.InvalidPrincipleRegistry;
    var source_cursor: usize = 0;
    var chunk_cursor: usize = 0;
    for (value.inventory.entries, 0..) |entry, entry_index| {
        if (entry.kind != .semantic_markdown) continue;
        if (source_cursor >= value.sources.len) return error.InvalidPrincipleRegistry;
        const source = value.sources[source_cursor];
        if (source.entry != entry_index + 1 or source.id.ordinal == 0 or source.id.ordinal >= value.next_source or source.bytes.len != entry.descriptor.observation.file.size or !std.unicode.utf8ValidateSlice(source.bytes)) return error.InvalidPrincipleRegistry;
        for (value.sources[0..source_cursor]) |other| if (std.meta.eql(other.id, source.id)) return error.InvalidPrincipleRegistry;
        source_cursor += 1;
        var position: coordinates.Position = .{ .byte = 0, .line = 1, .column = 1 };
        while (position.byte < source.bytes.len) {
            if (chunk_cursor >= value.chunks.len) return error.InvalidPrincipleRegistry;
            const chunk = value.chunks[chunk_cursor];
            if (chunk.id.ordinal == 0 or chunk.id.ordinal >= value.next_chunk or !std.meta.eql(chunk.source, source.id) or !std.meta.eql(chunk.span.start, position)) return error.InvalidPrincipleRegistry;
            for (value.chunks[0..chunk_cursor]) |other| if (std.meta.eql(other.id, chunk.id)) return error.InvalidPrincipleRegistry;
            const start = position;
            while (position.byte < source.bytes.len and position.byte - start.byte < chunk_bytes) position = coordinates.advance(source.bytes, position) catch return error.InvalidPrincipleRegistry;
            if (!std.meta.eql(position, chunk.span.end)) return error.InvalidPrincipleRegistry;
            chunk_cursor += 1;
        }
    }
    if (source_cursor != value.sources.len or chunk_cursor != value.chunks.len) return error.InvalidPrincipleRegistry;
}
fn allocate(next: *u32) Error!u32 {
    const value = next.*;
    next.* = std.math.add(u32, value, 1) catch return error.InvalidPrincipleRegistry;
    return value;
}
