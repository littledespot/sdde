//! Reads the project beneath the selected kinds' roots as one bounded no-follow walk (ADR 0050 Decision 6). The port
//! lists entries and reads no file.
const std = @import("std");
const files = @import("../domain/project_files.zig");
const roots = @import("../domain/bootstrap_root_registry.zig");
pub const Error = @import("../domain/operation_error.zig").ProjectSource;
pub const Reader = struct {
    context: *anyopaque,
    capability: ?*const roots.ProjectFilesReadCapability = null,
    walk_fn: *const fn (*anyopaque, *const roots.ProjectFilesReadCapability, std.mem.Allocator, []const files.Root) Error!files.Walked,
    /// Each planned root's state, in order, or the limit the walk passed. The caller owns an arena.
    pub fn walk(self: Reader, a: std.mem.Allocator, planned: []const files.Root) Error!files.Walked {
        return self.walk_fn(self.context, self.capability orelse return error.ProjectSourceUnavailable, a, planned);
    }
};
