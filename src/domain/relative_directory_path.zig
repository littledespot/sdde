//! Shared lexical policy for root-relative Unicode directory inputs.
const std = @import("std");
const policy = @import("configured_path_policy.zig");

pub const max_bytes = 4096;
pub const max_segment_bytes = 255;
pub const Error = error{InvalidRelativeDirectory};

/// The first `count` segments of `path`, or null when it has fewer.
pub fn leading(path: []const u8, count: usize) ?[]const u8 {
    var end: usize = 0;
    for (0..count) |index| {
        if (index != 0) {
            if (end == path.len) return null;
            end += 1;
        }
        end = std.mem.indexOfScalarPos(u8, path, end, '/') orelse path.len;
    }
    return path[0..end];
}

test "a path's leading segments are whole segments, and a path has no more than it holds" {
    try std.testing.expectEqualStrings("a", leading("a/b/c", 1).?);
    try std.testing.expectEqualStrings("a/b", leading("a/b/c", 2).?);
    try std.testing.expectEqualStrings("a/b/c", leading("a/b/c", 3).?);
    try std.testing.expect(leading("a/b/c", 4) == null);
    try std.testing.expect(leading("a", 2) == null);
}

pub fn validate(bytes: []const u8) Error!void {
    if (bytes.len == 0 or bytes.len > max_bytes or bytes[0] == '/' or bytes[bytes.len - 1] == '/' or
        policy.hasEncodedDotOrSeparator(bytes)) return error.InvalidRelativeDirectory;
    const view = std.unicode.Utf8View.init(bytes) catch return error.InvalidRelativeDirectory;
    var scalars = view.iterator();
    while (scalars.nextCodepoint()) |scalar| {
        if (scalar <= 0x1f or (scalar >= 0x7f and scalar <= 0x9f)) return error.InvalidRelativeDirectory;
    }
    var components = std.mem.splitScalar(u8, bytes, '/');
    while (components.next()) |component| {
        policy.validateComponent(max_segment_bytes, component, .unicode) catch return error.InvalidRelativeDirectory;
    }
}

/// Input has already passed the pinned NFC normalizer. Preserve empty segments
/// for validation; only literal dot segments and separators are canonicalized.
pub fn normalize(allocator: std.mem.Allocator, nfc: []const u8) std.mem.Allocator.Error![]u8 {
    var normalized: std.Io.Writer.Allocating = .init(allocator);
    errdefer normalized.deinit();
    var segments = std.mem.splitAny(u8, nfc, "/\\");
    var first = true;
    while (segments.next()) |segment| {
        if (std.mem.eql(u8, segment, ".")) continue;
        if (!first) normalized.writer.writeByte('/') catch return error.OutOfMemory;
        normalized.writer.writeAll(segment) catch return error.OutOfMemory;
        first = false;
    }
    return normalized.toOwnedSlice() catch return error.OutOfMemory;
}

pub fn contains(root: []const u8, path: []const u8) bool {
    return std.ascii.eqlIgnoreCase(root, path) or
        (path.len > root.len and std.ascii.startsWithIgnoreCase(path, root) and path[root.len] == '/');
}
