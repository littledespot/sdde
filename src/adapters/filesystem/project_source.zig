//! Walks the project beneath the selected kinds' roots through the shared no-follow scan (ADR 0050 Decision 6). Each root
//! is found segment by segment by listing the folder that holds it, once per walk, so a root on disk only under another
//! spelling is found the same way on every host, and opened without following a link; a root inside another is checked
//! where the walk meets it. One walk counts entries and time across every root, the entries it lists to find a root
//! included, and records a name not every target accepts by the folder that holds it. No file is read.
const std = @import("std");
const files = @import("../../domain/project_files.zig");
const roots = @import("../../domain/bootstrap_root_registry.zig");
const port = @import("../../ports/project_source.zig");
const directories = @import("directory_access.zig");
const inventory = @import("directory_inventory.zig");

pub const Adapter = struct {
    io: std.Io,
    project_root: std.Io.Dir,

    pub fn reader(self: *Adapter) port.Reader {
        return .{ .context = self, .walk_fn = walk };
    }

    fn walk(context: *anyopaque, _: *const roots.ProjectFilesReadCapability, a: std.mem.Allocator, planned: []const files.Root) port.Error!files.Walked {
        const self: *Adapter = @ptrCast(@alignCast(context));
        var shared: inventory.Walk = .init(self.io, files.limits, .record);
        const states = try a.alloc(files.RootState, planned.len);
        for (planned, states) |root, *state| state.* = self.rootState(&shared, a, root) catch |err| return switch (err) {
            error.SourceEntryLimit => .{ .limit = .entries },
            error.SourceDepthLimit => .{ .limit = .depth },
            error.SourceTimeLimit => .{ .limit = .time },
            error.SourceUnavailable => error.ProjectSourceUnavailable,
            error.OutOfMemory => error.OutOfMemory,
            error.Cancelled => error.Cancelled,
        };
        return .{ .roots = states };
    }

    fn rootState(self: *Adapter, shared: *inventory.Walk, a: std.mem.Allocator, root: files.Root) inventory.Error!files.RootState {
        const folder = switch (try self.open(shared, a, root.path)) {
            .found => |state| return state,
            .folder => |opened| opened,
        };
        defer folder.close(self.io);
        const tree = try shared.tree(a, folder, root.skip, root.inner);
        const stopped = try a.alloc(files.Stopped, tree.stopped.len);
        for (tree.stopped, stopped) |stop, *slot| slot.* = .{ .path = stop.path, .why = switch (stop.why) {
            .case_variant => .case_variant,
            .not_folder => .not_folder,
        } };
        return .{ .walked = .{ .entries = tree.entries, .skipped = tree.skipped, .unnamed = tree.unnamed, .stopped = stopped } };
    }

    const Opened = union(enum) { found: files.RootState, folder: std.Io.Dir };

    /// The root's folder. Each segment is looked for in the folder that holds it, in any letter case or Unicode form: a
    /// missing segment means the root doesn't exist yet; one found only under another spelling, or that is a link or no
    /// folder, rejects the root at the entry the walk met, by its path on disk; and two entries that both spell it
    /// collide. A folder the walk cannot list or open fails it.
    fn open(self: *Adapter, shared: *inventory.Walk, a: std.mem.Allocator, path: []const u8) inventory.Error!Opened {
        var current = self.project_root.openDir(self.io, ".", .{ .iterate = true }) catch |err| return if (directories.isCancellation(err)) error.Cancelled else error.SourceUnavailable;
        var owned = true;
        defer if (owned) current.close(self.io);
        var segments = std.mem.splitScalar(u8, path, '/');
        var start: usize = 0;
        while (segments.next()) |segment| {
            const prefix = path[0..start];
            start += segment.len + 1;
            const met = path[0 .. start - 1];
            const listed = switch (try shared.find(a, current, prefix, segment)) {
                .none => return .{ .found = .absent },
                .variant => |name| return .{ .found = .{ .rejected = .{ .path = try std.mem.concat(a, u8, &.{ prefix, name }), .why = .case_variant } } },
                .collision => |names| return .{ .found = .{ .collision = .{
                    .first = try std.mem.concat(a, u8, &.{ prefix, names[0] }),
                    .second = try std.mem.concat(a, u8, &.{ prefix, names[1] }),
                } } },
                .exact => |listed| listed,
            };
            switch (listed.kind) {
                .directory => {},
                .sym_link => return .{ .found = .{ .rejected = .{ .path = met, .why = .symlink } } },
                else => return .{ .found = .{ .rejected = .{ .path = met, .why = .not_folder } } },
            }
            // Opened by its name on disk, which the listing found.
            const next = directories.open(self.io, current, listed.name) catch |err| return switch (err) {
                error.DirectoryMissing => .{ .found = .absent },
                error.DirectoryUnavailable => error.SourceUnavailable,
                error.Cancelled => error.Cancelled,
            };
            current.close(self.io);
            current = next;
        }
        // The caller owns the opened root.
        owned = false;
        return .{ .folder = current };
    }
};
