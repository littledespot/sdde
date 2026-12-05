//! Bounded no-follow enumeration shared by source readers: principle capture, reference ingestion and project discovery
//! (ADR 0050 Decision 6). No content classification.
const std = @import("std");
const inventory = @import("../../domain/source_inventory.zig");
const paths = @import("../../domain/relative_directory_path.zig");
const project_path = @import("../../domain/project_path.zig");
const directories = @import("directory_access.zig");
const files = @import("file_access.zig");

/// Why a walk stopped. `SourceUnavailable` is a directory the walk could not iterate, or a name not every target accepts
/// in a walk that refuses the whole tree for it. Each limit is named, so a reader that reports it can say which was
/// passed; principle capture and reference ingestion report all three as their one failure.
pub const Error = std.mem.Allocator.Error || error{ SourceUnavailable, SourceEntryLimit, SourceDepthLimit, SourceTimeLimit, Cancelled };

/// What a walk does with an entry whose name not every target accepts: refuse the whole tree, as principle capture and
/// reference ingestion do, or record the folder that holds it and walk on, as discovery does.
pub const Names = enum { refuse_tree, record };

/// Every entry beneath `root`, root-relative, the whole tree refused for a name not every target accepts.
pub fn scan(io: std.Io, a: std.mem.Allocator, root: std.Io.Dir, limits: inventory.Limits) Error![]const inventory.Descriptor {
    var walk: Walk = .init(io, limits, .refuse_tree);
    return (try walk.tree(a, root, &.{}, &.{})).entries;
}

/// One root's walk: its entries, root-relative, and what the walk recorded without opening or listing.
pub const Tree = struct {
    entries: []const inventory.Descriptor,
    /// The folders the caller named not to open, each root-relative and never opened.
    skipped: []const []const u8,
    /// For each name not every target accepts, the root-relative folder that holds it, `""` for the root itself. The
    /// name is no path to record.
    unnamed: []const []const u8,
    /// Where a root the caller named lies inside this one, each entry the walk did not take for it, root-relative and
    /// never opened.
    stopped: []const Stop,
};

/// Why the walk did not take an entry for a root that lies there: it spells the root, or a folder that holds it, only in
/// another letter case; or, spelled alike, it is no folder. A name in another Unicode form is spelled alike. A link there
/// is recorded as any link is.
pub const StopReason = enum { case_variant, not_folder };
pub const Stop = struct { path: []const u8, why: StopReason };

/// An entry a folder holds under a name: its name on disk and its kind, unfollowed.
pub const Listed = struct { name: []const u8, kind: std.Io.File.Kind };
/// What a folder holds under one name: nothing in any letter case; the one entry spelled as asked, in any Unicode form;
/// the one entry in another letter case, by its name on disk; or two entries of that name, which no case-insensitive
/// target holds, by the first two names on disk in byte order.
pub const Named = union(enum) { none, exact: Listed, variant: []const u8, collision: [2][]const u8 };

/// One walk over one or more roots: entries and time count across every root it visits, and depth within each.
pub const Walk = struct {
    io: std.Io,
    limits: inventory.Limits,
    names: Names,
    started: std.Io.Clock.Timestamp,
    count: usize = 0,
    /// Each folder listed to find a root, by its path from where the walk starts: listed once per walk.
    listings: std.StringHashMapUnmanaged([]const Listed) = .empty,

    pub fn init(io: std.Io, limits: inventory.Limits, names: Names) Walk {
        return .{ .io = io, .limits = limits, .names = names, .started = .now(io, .boot) };
    }

    /// Walks `root`. `skip` lists root-relative folders never to open, each matched by whole segments in any letter case
    /// (`project_path.locked`); a skipped folder is an entry the walk meets and counts. `inner` lists the root-relative
    /// roots that lie inside this one: an entry on the way to one that spells it differently, or that is spelled alike but
    /// is no folder, is recorded in `stopped` and never opened. The caller owns an arena, including any partial walk on
    /// failure.
    pub fn tree(self: *Walk, a: std.mem.Allocator, root: std.Io.Dir, skip: []const []const u8, inner: []const []const u8) Error!Tree {
        var lists: Lists = .{};
        try self.directory(a, root, "", 1, skip, inner, &lists);
        return .{ .entries = try lists.entries.toOwnedSlice(a), .skipped = try lists.skipped.toOwnedSlice(a), .unnamed = try lists.unnamed.toOwnedSlice(a), .stopped = try lists.stopped.toOwnedSlice(a) };
    }

    /// What `parent`, the folder at `parent_path`, holds under `name`, compared by case-fold key in any Unicode form, as
    /// discovery finds a root on every host. Each folder is listed the first time it is asked, and each entry listed is
    /// one the walk meets and counts. The caller owns an arena, and passes the same one for the whole walk.
    pub fn find(self: *Walk, a: std.mem.Allocator, parent: std.Io.Dir, parent_path: []const u8, name: []const u8) Error!Named {
        const listed = self.listings.get(parent_path) orelse listed: {
            const fresh = try self.list(a, parent);
            try self.listings.put(a, try a.dupe(u8, parent_path), fresh);
            break :listed fresh;
        };
        return named(a, listed, name);
    }

    /// Every entry of `parent`, each one met. An entry whose kind the listing doesn't report is looked at without
    /// following a link.
    fn list(self: *Walk, a: std.mem.Allocator, parent: std.Io.Dir) Error![]const Listed {
        var listed: std.ArrayList(Listed) = .empty;
        var iterator = parent.iterate();
        while (iterator.next(self.io) catch |err| return if (directories.isCancellation(err)) error.Cancelled else error.SourceUnavailable) |entry| {
            try self.meet(1);
            const kind: std.Io.File.Kind = if (entry.kind != .unknown) entry.kind else kind: {
                // An entry the walk can't look at stays of no known kind, which is no folder.
                const stat = parent.statFile(self.io, entry.name, .{ .follow_symlinks = false }) catch |err| {
                    if (directories.isCancellation(err)) return error.Cancelled;
                    break :kind .unknown;
                };
                break :kind stat.kind;
            };
            try listed.append(a, .{ .name = try a.dupe(u8, entry.name), .kind = kind });
        }
        return listed.toOwnedSlice(a);
    }

    /// One more entry met, at `depth` within its root: each limit is checked before it counts.
    fn meet(self: *Walk, depth: usize) Error!void {
        if (self.started.durationTo(.now(self.io, .boot)).raw.toMilliseconds() > self.limits.duration_ms) return error.SourceTimeLimit;
        if (self.count >= self.limits.entries) return error.SourceEntryLimit;
        if (depth > self.limits.depth) return error.SourceDepthLimit;
        self.count += 1;
    }

    fn directory(self: *Walk, a: std.mem.Allocator, parent: std.Io.Dir, prefix: []const u8, depth: usize, skip: []const []const u8, inner: []const []const u8, lists: *Lists) Error!void {
        var iterator = parent.iterate();
        while (iterator.next(self.io) catch |err| return if (directories.isCancellation(err)) error.Cancelled else error.SourceUnavailable) |entry| {
            try self.meet(depth);
            const path = try std.mem.concat(a, u8, &.{ prefix, entry.name });
            paths.validate(path) catch switch (self.names) {
                .refuse_tree => return error.SourceUnavailable,
                .record => {
                    try lists.unnamed.append(a, prefix[0..prefix.len -| 1]);
                    continue;
                },
            };
            if (entry.kind == .directory and skip.len != 0 and try skipped(a, skip, path)) {
                try lists.skipped.append(a, path);
                continue;
            }
            if (inner.len != 0) if (try stopAt(a, inner, path, entry.kind)) |why| {
                try lists.stopped.append(a, .{ .path = path, .why = why });
                continue;
            };
            const index = lists.entries.items.len;
            try lists.entries.append(a, .{ .raw_path = path, .observation = .{ .unreadable = {} } });
            switch (entry.kind) {
                .directory => {
                    // An entry that cannot be read stays `unreadable`; a cancellation stops the scan.
                    const child = directories.open(self.io, parent, entry.name) catch |err| if (directories.isCancellation(err)) return error.Cancelled else continue;
                    defer child.close(self.io);
                    const id = directories.inspectReadable(self.io, child) catch |err| if (directories.isCancellation(err)) return error.Cancelled else continue;
                    lists.entries.items[index].observation = .{ .directory = id };
                    try self.directory(a, child, try std.mem.concat(a, u8, &.{ path, "/" }), depth + 1, skip, inner, lists);
                },
                .file => lists.entries.items[index].observation = .{ .file = files.observe(self.io, parent, entry.name) catch |err| if (directories.isCancellation(err)) return error.Cancelled else continue },
                .sym_link => lists.entries.items[index].observation = .{ .symlink = {} },
                else => lists.entries.items[index].observation = .{ .special = {} },
            }
        }
    }
};

const Lists = struct {
    entries: std.ArrayList(inventory.Descriptor) = .empty,
    skipped: std.ArrayList([]const u8) = .empty,
    unnamed: std.ArrayList([]const u8) = .empty,
    stopped: std.ArrayList(Stop) = .empty,
};

const unicode = @import("unicode_normalization");
const nfc_normalizer: @import("../../ports/unicode_normalizer.zig").Normalizer = .{ .normalize_fn = unicode.nfc };
const case_folder: @import("../../ports/unicode_normalizer.zig").CaseFolder = .{ .fold_fn = unicode.caseFold };

fn skipped(a: std.mem.Allocator, skip: []const []const u8, path: []const u8) Error!bool {
    return project_path.locked(a, skip, path, nfc_normalizer, case_folder) catch |err| return if (err == error.OutOfMemory) error.OutOfMemory else error.SourceUnavailable;
}

/// How `listed` holds `name`: by case-fold key in any Unicode form, and spelled alike when their NFC forms are equal.
fn named(a: std.mem.Allocator, listed: []const Listed, name: []const u8) Error!Named {
    var matches: std.ArrayList(Listed) = .empty;
    for (listed) |entry| if (try sameKey(a, name, entry.name)) try matches.append(a, entry);
    switch (matches.items.len) {
        0 => return .none,
        1 => {
            const only = matches.items[0];
            return if (try alike(a, name, only.name)) .{ .exact = only } else .{ .variant = only.name };
        },
        else => {
            const names = try a.alloc([]const u8, matches.items.len);
            for (matches.items, names) |match, *slot| slot.* = match.name;
            std.mem.sort([]const u8, names, {}, struct {
                fn less(_: void, left: []const u8, right: []const u8) bool {
                    return std.mem.order(u8, left, right) == .lt;
                }
            }.less);
            return .{ .collision = .{ names[0], names[1] } };
        },
    }
}

/// Whether the walk stops at `path`, an entry of `kind`, because a root in `inner` lies there or in it: the entry spells
/// the root's leading segments only under another spelling, or spells them alike and is no folder. Every inner root's
/// leading segments are spelled one way, since the plan blocks roots spelled apart.
fn stopAt(a: std.mem.Allocator, inner: []const []const u8, path: []const u8, kind: std.Io.File.Kind) Error!?StopReason {
    const depth = std.mem.count(u8, path, "/") + 1;
    for (inner) |root| {
        const place = paths.leading(root, depth) orelse continue;
        if (!try sameKey(a, place, path)) continue;
        if (!try alike(a, place, path)) return .case_variant;
        if (kind != .directory and kind != .sym_link) return .not_folder;
    }
    return null;
}

/// Whether two paths of one depth have one case-fold key. A name that can't be normalized is no spelling of a valid one.
fn sameKey(a: std.mem.Allocator, left: []const u8, right: []const u8) Error!bool {
    if (std.mem.count(u8, left, "/") != std.mem.count(u8, right, "/")) return false;
    return project_path.locked(a, &.{left}, right, nfc_normalizer, case_folder) catch |err| if (err == error.OutOfMemory) error.OutOfMemory else false;
}

/// Whether two names are spelled alike: one name in any Unicode form.
fn alike(a: std.mem.Allocator, left: []const u8, right: []const u8) Error!bool {
    const left_nfc = unicode.nfc(a, left, paths.max_bytes) catch |err| return if (err == error.OutOfMemory) error.OutOfMemory else false;
    const right_nfc = unicode.nfc(a, right, paths.max_bytes) catch |err| return if (err == error.OutOfMemory) error.OutOfMemory else false;
    return std.mem.eql(u8, left_nfc, right_nfc);
}
