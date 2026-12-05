//! The project's files under the selected kinds' roots (ADR 0050 Decisions 4 and 6; 18-plan.md §18.2), from one walk
//! that walks each folder once. Every entry the walk meets in a root joins a file, a rejection or a prune record, or is a
//! folder it walked through. A file's kind is `project_path.classify`'s; no file is read, and nothing here names a stack.
//! Every path is in NFC, so a name in another Unicode form is the same name, in a preset and on disk alike.
const std = @import("std");
const inventory = @import("source_inventory.zig");
const toolchain = @import("toolchain.zig");
const project_path = @import("project_path.zig");
const relative = @import("relative_directory_path.zig");
const unicode = @import("../ports/unicode_normalizer.zig");

pub const Error = project_path.Error || error{InvalidProjectFiles};

/// The walk's limits: every entry it meets across every root, the entries of each folder it lists once to find a root
/// included, depth within each root, and the whole walk's time (ADR 0050 Decision 6). No run has measured the entry
/// limit.
pub const limits: inventory.Limits = .{ .entries = 8192, .depth = 16, .duration_ms = 5000 };
/// The registry's bound: the most files one choice set can offer the model (12-model-boundary.md:155).
pub const max_files: usize = @import("model_result_schema.zig").max_choices;

/// Why a folder is never opened: it is one of the engine's own roots, or a selected preset, named by its package
/// reference, excludes it.
pub const Source = union(enum) { engine, preset: []const u8 };
pub const Exclusion = struct { path: []const u8, source: Source };
/// A root to walk, the folders inside it never to open, and the selected kinds' roots that lie inside it, whose
/// spelling the walk checks where it meets them, each relative to the root.
pub const Root = struct { path: []const u8, skip: []const []const u8, inner: []const []const u8 = &.{} };
/// What to walk: each selected kind's root once, a root inside another walked as part of it; the roots pruned whole
/// because an excluded folder holds them; and every exclusion.
pub const Plan = struct { roots: []const Root, pruned: []const Prune, excluded: []const Exclusion };
/// The walk's plan, or two selected roots that spell one folder in different letter case, which no walk can tell apart
/// on every target: each root as its preset writes it, in NFC. The collision blocks the run, and nothing is walked.
pub const Planned = union(enum) { walk: Plan, collision: inventory.Collision };

/// Which limit a walk passed.
pub const Limit = enum { entries, depth, time };
/// What a root is that the walk does not descend: a symlink, never followed; an entry that is no folder; or a folder found
/// only in another letter case, which the walk does not take for the root on any host. A name in another Unicode form is
/// the root.
pub const RootRejection = enum { symlink, not_folder, case_variant };
/// The entry on the way to a root that stopped the walk: the root itself or the first of the folders that hold it, by its
/// path as found on disk, and why. `build` records it in NFC.
pub const Stopped = struct { path: []const u8, why: RootRejection };
/// One root as the walk found it. A root that doesn't exist yet gives no entry and is no failure, since a project may have
/// no source (ADR 0050 Decision 6). Two entries that both spell the root or a folder that holds it collide: each path as
/// found on disk, which `build` names in NFC.
pub const RootState = union(enum) {
    absent,
    rejected: Stopped,
    collision: inventory.Collision,
    walked: Tree,
};
/// A walked root: its entries, the folders the walk skipped, the folders holding a name not every target accepts, and,
/// where an inner root lies, each entry the walk did not take for it and never opened, each relative to the root (`""`
/// for the root itself).
pub const Tree = struct {
    entries: []const inventory.Descriptor,
    skipped: []const []const u8,
    unnamed: []const []const u8,
    stopped: []const Stopped = &.{},
};
/// The walk: each planned root's state, in the plan's order, or the limit it passed, which ends it.
pub const Walked = union(enum) { roots: []const RootState, limit: Limit };

pub const FileId = struct {
    pub const model_scalar = "ordinal";
    ordinal: u32,
};
pub const File = struct { id: FileId, path: []const u8, kind: project_path.Located };
pub const Reason = enum {
    symlink,
    special,
    unreadable,
    /// A kind's root that is a file or another entry that is no folder.
    not_folder,
    /// A file no selected kind classifies.
    no_kind,
    /// A file in one of the engine's own roots, such as its provider catalogue.
    engine_file,
    /// A name not every target accepts, recorded by the folder that holds it.
    unrepresentable_name,
    /// A kind's root, or a folder that holds it, found on disk only under another spelling.
    case_variant,
    /// One physical file or folder with another entry the walk met, as a hard link is. Each is left out, so no plan reaches
    /// one file by two paths.
    alias,
};
pub const Rejection = struct { path: []const u8, reason: Reason };
pub const Prune = struct { path: []const u8, source: Source };
pub const Registry = struct {
    files: []const File,
    rejections: []const Rejection,
    prunes: []const Prune,
    /// The next file ordinal and each retired one: a removed file's ID never returns (18-plan.md:113-114).
    next_file: u32,
    retired: []const FileId,
};
/// Why the project can't be planned against as it stands. Each blocks the run with its reason.
pub const Blocked = union(enum) {
    limit: Limit,
    /// Two paths that differ only in letter case or Unicode form, each project-relative.
    collision: inventory.Collision,
    /// The number of files found, above `max_files`.
    too_many_files: u32,
};
pub const Result = union(enum) { registry: Registry, blocked: Blocked };
/// A prior registry's IDs: a surviving file keeps its own, and no retired one returns. Plan's state holds one once Phase 5
/// builds it (ADR 0050 Decision 3); until then each run passes none.
pub const Prior = struct { files: []const File, next_file: u32, retired: []const FileId };

pub const Cause = error{ ProjectWalkEntryLimit, ProjectWalkDepthLimit, ProjectWalkTimeLimit, ProjectCaseFoldCollision, ProjectTooManyFiles };

pub fn cause(blocked: Blocked) Cause {
    return switch (blocked) {
        .limit => |limit| switch (limit) {
            .entries => error.ProjectWalkEntryLimit,
            .depth => error.ProjectWalkDepthLimit,
            .time => error.ProjectWalkTimeLimit,
        },
        .collision => error.ProjectCaseFoldCollision,
        .too_many_files => error.ProjectTooManyFiles,
    };
}

/// The walk's plan: the selected kinds' roots, the engine's own roots and each selected preset's excluded folders; or the
/// first two roots, in byte order, that spell a folder they share differently.
pub fn plan(a: std.mem.Allocator, policies: []const toolchain.PolicyContract, engine_roots: []const []const u8, normalizer: unicode.Normalizer, folder: unicode.CaseFolder) Error!Planned {
    // Every path in NFC, so a root or exclusion in another Unicode form is the same path, as a name on disk is.
    var excluded: std.ArrayList(Exclusion) = .empty;
    for (engine_roots) |path| try excluded.append(a, .{ .path = try nfc(a, path, normalizer), .source = .engine });
    for (policies) |policy| for (policy.excluded_folders) |path| try excluded.append(a, .{ .path = try nfc(a, path, normalizer), .source = .{ .preset = policy.id } });
    var candidates: std.ArrayList([]const u8) = .empty;
    for (policies) |policy| for (policy.files) |kind| {
        const root = try nfc(a, kind.root, normalizer);
        for (candidates.items) |prior| {
            if (std.mem.eql(u8, prior, root)) break;
        } else try candidates.append(a, root);
    };
    std.mem.sort([]const u8, candidates.items, {}, pathLess);
    for (candidates.items, 0..) |root, index| for (candidates.items[index + 1 ..]) |other| {
        if (try spelledApart(a, root, other, normalizer, folder)) return .{ .collision = .{ .first = root, .second = other } };
    };
    // Outer roots first, so a root another holds is walked as part of it and no folder is opened twice.
    std.mem.sort([]const u8, candidates.items, {}, outerFirst);
    var walked: std.ArrayList([]const u8) = .empty;
    for (candidates.items) |root| if (!try project_path.locked(a, walked.items, root, normalizer, folder)) try walked.append(a, root);
    std.mem.sort([]const u8, walked.items, {}, pathLess);
    var roots: std.ArrayList(Root) = .empty;
    var pruned: std.ArrayList(Prune) = .empty;
    for (walked.items) |root| {
        if (try containing(a, excluded.items, root, normalizer, folder)) |exclusion| {
            try pruned.append(a, .{ .path = root, .source = exclusion.source });
            continue;
        }
        var skip: std.ArrayList([]const u8) = .empty;
        const depth = segments(root);
        for (excluded.items) |exclusion| {
            if (segments(exclusion.path) > depth and try project_path.locked(a, &.{root}, exclusion.path, normalizer, folder)) try skip.append(a, after(exclusion.path, depth));
        }
        // With no roots spelled apart, a root another holds by its case-fold key holds it by its spelling too.
        var inner: std.ArrayList([]const u8) = .empty;
        for (candidates.items) |candidate| if (project_path.within(root, candidate)) try inner.append(a, after(candidate, depth));
        try roots.append(a, .{ .path = root, .skip = try skip.toOwnedSlice(a), .inner = try inner.toOwnedSlice(a) });
    }
    return .{ .walk = .{ .roots = try roots.toOwnedSlice(a), .pruned = try pruned.toOwnedSlice(a), .excluded = try excluded.toOwnedSlice(a) } };
}

/// Whether two roots name a folder they share in different spellings: from the first segment, each pair the same or of
/// one case-fold key, until a pair whose bytes differ though their keys match. `lib` and `LIB`, or `src` and `SRC/gen`,
/// are; `lib` and `lib/checks`, or `lib` and `docs`, are not.
fn spelledApart(a: std.mem.Allocator, left: []const u8, right: []const u8, normalizer: unicode.Normalizer, folder: unicode.CaseFolder) Error!bool {
    var lefts = std.mem.splitScalar(u8, left, '/');
    var rights = std.mem.splitScalar(u8, right, '/');
    while (lefts.next()) |segment| {
        const other = rights.next() orelse return false;
        if (std.mem.eql(u8, segment, other)) continue;
        return project_path.locked(a, &.{segment}, other, normalizer, folder);
    }
    return false;
}

/// The registry from one walk: each file classified by the selected kinds, every other entry a rejection or a prune
/// record, files sorted by path and numbered against `prior`, if any. A file in one of the engine's own locations, which
/// the plan's exclusions name, is refused, and entries that are one physical file or folder, across every root, are each
/// refused. Two roots spelled apart, a limit, a case-fold collision or more files than the bound blocks with its reason;
/// a walk that disagrees with its plan is an error.
pub fn build(a: std.mem.Allocator, planned: Planned, walked: Walked, policies: []const toolchain.PolicyContract, prior: ?Prior, normalizer: unicode.Normalizer, folder: unicode.CaseFolder) Error!Result {
    const walk_plan = switch (planned) {
        .collision => |pair| return .{ .blocked = .{ .collision = pair } },
        .walk => |walk_plan| walk_plan,
    };
    const states = switch (walked) {
        .limit => |limit| return .{ .blocked = .{ .limit = limit } },
        .roots => |states| states,
    };
    if (states.len != walk_plan.roots.len) return error.InvalidProjectFiles;
    var engine: std.ArrayList([]const u8) = .empty;
    for (walk_plan.excluded) |exclusion| if (exclusion.source == .engine) try engine.append(a, exclusion.path);
    const engine_roots = engine.items;
    var met: std.ArrayList(inventory.Entry) = .empty;
    var rejections: std.ArrayList(Rejection) = .empty;
    var prunes: std.ArrayList(Prune) = .empty;
    try prunes.appendSlice(a, walk_plan.pruned);
    for (walk_plan.roots, states) |root, state| switch (state) {
        .absent => {},
        .rejected => |stopped| {
            // The entry met is the root or one of the folders that hold it, never another path: by its own spelling, or,
            // when the walk found it only under another, by its case-fold key and not by its spelling.
            const path = try nfc(a, stopped.path, normalizer);
            const spelled = std.mem.eql(u8, path, root.path) or project_path.within(path, root.path);
            const on_the_way = switch (stopped.why) {
                .symlink, .not_folder => spelled,
                .case_variant => !spelled and try project_path.locked(a, &.{path}, root.path, normalizer, folder),
            };
            if (!on_the_way) return error.InvalidProjectFiles;
            try rejections.append(a, .{ .path = path, .reason = reasonFor(stopped.why) });
        },
        .collision => |pair| {
            // Two different entries, each the root or a folder that holds it by its case-fold key.
            const first = try nfc(a, pair.first, normalizer);
            const second = try nfc(a, pair.second, normalizer);
            if (std.mem.eql(u8, first, second)) return error.InvalidProjectFiles;
            for ([_][]const u8{ first, second }) |path| if (!try project_path.locked(a, &.{path}, root.path, normalizer, folder)) return error.InvalidProjectFiles;
            return .{ .blocked = .{ .collision = ordered(first, second) } };
        },
        .walked => |tree| {
            const checked = inventory.check(a, tree.entries, limits, normalizer, folder) catch |err| return if (err == error.OutOfMemory) error.OutOfMemory else error.InvalidProjectFiles;
            const entries = switch (checked) {
                .entries => |entries| entries,
                .collision => |pair| return .{ .blocked = .{ .collision = .{ .first = try join(a, root.path, pair.first), .second = try join(a, root.path, pair.second) } } },
            };
            for (entries) |entry| try met.append(a, .{ .path = try join(a, root.path, entry.path), .raw_path = entry.raw_path, .observation = entry.observation });
            var stops: std.ArrayList([]const u8) = .empty;
            for (tree.stopped) |stopped| {
                // Only where an inner root lies: the entry spells its leading segments differently, or alike and is no
                // folder. Two entries of one key, a stop beside an entry or beside another stop, are a case-fold
                // collision, as in any tree.
                const relative_path = try nfc(a, stopped.path, normalizer);
                if (!try innerStop(a, root.inner, relative_path, stopped.why, normalizer, folder)) return error.InvalidProjectFiles;
                const path = try join(a, root.path, relative_path);
                for (entries) |entry| if (try sameKey(a, entry.path, relative_path, normalizer, folder)) {
                    return .{ .blocked = .{ .collision = ordered(try join(a, root.path, entry.path), path) } };
                };
                for (stops.items) |other| if (try sameKey(a, other, relative_path, normalizer, folder)) {
                    return .{ .blocked = .{ .collision = ordered(try join(a, root.path, other), path) } };
                };
                try stops.append(a, relative_path);
                try rejections.append(a, .{ .path = path, .reason = reasonFor(stopped.why) });
            }
            for (tree.skipped) |skipped| {
                const path = try join(a, root.path, try nfc(a, skipped, normalizer));
                const exclusion = (try containing(a, walk_plan.excluded, path, normalizer, folder)) orelse return error.InvalidProjectFiles;
                try prunes.append(a, .{ .path = path, .source = exclusion.source });
            }
            for (tree.unnamed) |holder| try rejections.append(a, .{ .path = if (holder.len == 0) root.path else try join(a, root.path, try nfc(a, holder, normalizer)), .reason = .unrepresentable_name });
        },
    };
    var found: std.ArrayList(Found) = .empty;
    for (met.items, try inventory.aliases(a, met.items)) |entry, aliased| {
        const reason: Reason = if (aliased) .alias else switch (entry.observation) {
            .directory => continue,
            .symlink => .symlink,
            .special => .special,
            .unreadable => .unreadable,
            .file => switch (try project_path.classify(a, policies, engine_roots, entry.path, normalizer, folder)) {
                .kind => |located| {
                    try found.append(a, .{ .path = entry.path, .kind = located });
                    continue;
                },
                .unclassified => .no_kind,
                .locked => .engine_file,
            },
        };
        try rejections.append(a, .{ .path = entry.path, .reason = reason });
    }
    if (found.items.len > max_files) return .{ .blocked = .{ .too_many_files = @intCast(found.items.len) } };
    std.mem.sort(Found, found.items, {}, struct {
        fn less(_: void, left: Found, right: Found) bool {
            return pathLess({}, left.path, right.path);
        }
    }.less);
    std.mem.sort(Rejection, rejections.items, {}, struct {
        fn less(_: void, left: Rejection, right: Rejection) bool {
            return switch (std.mem.order(u8, left.path, right.path)) {
                .lt => true,
                .gt => false,
                .eq => @intFromEnum(left.reason) < @intFromEnum(right.reason),
            };
        }
    }.less);
    std.mem.sort(Prune, prunes.items, {}, struct {
        fn less(_: void, left: Prune, right: Prune) bool {
            return pathLess({}, left.path, right.path);
        }
    }.less);
    const allocation = try allocate(a, found.items, prior);
    const files = try a.alloc(File, found.items.len);
    for (found.items, allocation.ids, files) |item, id, *file| file.* = .{ .id = id, .path = item.path, .kind = item.kind };
    const registry: Registry = .{ .files = files, .rejections = try rejections.toOwnedSlice(a), .prunes = try prunes.toOwnedSlice(a), .next_file = allocation.next, .retired = allocation.retired };
    try validate(registry);
    return .{ .registry = registry };
}

/// A registry is valid when its paths are portable and sorted, each file's ID is unique, issued and not retired, and its
/// files fit the bound.
pub fn validate(registry: Registry) Error!void {
    if (registry.files.len > max_files or registry.next_file == 0) return error.InvalidProjectFiles;
    for (registry.files, 0..) |file, index| {
        if (!project_path.valid(file.path) or file.id.ordinal == 0 or file.id.ordinal >= registry.next_file) return error.InvalidProjectFiles;
        if (index != 0 and !pathLess({}, registry.files[index - 1].path, file.path)) return error.InvalidProjectFiles;
        for (registry.files[0..index]) |other| if (other.id.ordinal == file.id.ordinal) return error.InvalidProjectFiles;
        for (registry.retired) |retired| if (retired.ordinal == file.id.ordinal) return error.InvalidProjectFiles;
    }
    for (registry.retired, 0..) |retired, index| {
        if (retired.ordinal == 0 or retired.ordinal >= registry.next_file) return error.InvalidProjectFiles;
        if (index != 0 and registry.retired[index - 1].ordinal >= retired.ordinal) return error.InvalidProjectFiles;
    }
    for (registry.rejections) |rejection| if (!project_path.valid(rejection.path)) return error.InvalidProjectFiles;
    for (registry.prunes) |prune| if (!project_path.valid(prune.path)) return error.InvalidProjectFiles;
}

const Found = struct { path: []const u8, kind: project_path.Located };
const Allocation = struct { ids: []const FileId, next: u32, retired: []const FileId };

/// Each file's ID: a surviving path keeps the prior registry's, a new path takes the next ordinal in path order, and a
/// removed file's ID retires for good.
fn allocate(a: std.mem.Allocator, found: []const Found, prior: ?Prior) Error!Allocation {
    var next: u32 = 1;
    var retired: std.ArrayList(FileId) = .empty;
    if (prior) |previous| {
        try validate(.{ .files = previous.files, .rejections = &.{}, .prunes = &.{}, .next_file = previous.next_file, .retired = previous.retired });
        next = previous.next_file;
        try retired.appendSlice(a, previous.retired);
        for (previous.files) |file| {
            for (found) |item| {
                if (std.mem.eql(u8, item.path, file.path)) break;
            } else try retired.append(a, file.id);
        }
    }
    const ids = try a.alloc(FileId, found.len);
    for (found, ids) |item, *id| id.* = keptId(prior, item.path) orelse .{ .ordinal = try take(&next) };
    std.mem.sort(FileId, retired.items, {}, struct {
        fn less(_: void, left: FileId, right: FileId) bool {
            return left.ordinal < right.ordinal;
        }
    }.less);
    return .{ .ids = ids, .next = next, .retired = try retired.toOwnedSlice(a) };
}

/// The prior registry's ID for `path`, if the file survives.
fn keptId(prior: ?Prior, path: []const u8) ?FileId {
    const previous = prior orelse return null;
    for (previous.files) |file| if (std.mem.eql(u8, file.path, path)) return file.id;
    return null;
}

fn take(next: *u32) Error!u32 {
    const value = next.*;
    next.* = std.math.add(u32, value, 1) catch return error.InvalidProjectFiles;
    return value;
}

/// `path` in NFC, as every path the registry records is (11-path-validation.md step 2).
fn nfc(a: std.mem.Allocator, path: []const u8, normalizer: unicode.Normalizer) Error![]const u8 {
    return normalizer.nfc(a, path, relative.max_bytes) catch |err| return if (err == error.OutOfMemory) error.OutOfMemory else error.InvalidProjectFiles;
}

/// Whether two paths of one depth have one case-fold key.
fn sameKey(a: std.mem.Allocator, left: []const u8, right: []const u8, normalizer: unicode.Normalizer, folder: unicode.CaseFolder) Error!bool {
    return segments(left) == segments(right) and try project_path.locked(a, &.{left}, right, normalizer, folder);
}

/// Two paths in byte order.
fn ordered(left: []const u8, right: []const u8) inventory.Collision {
    return if (pathLess({}, right, left)) .{ .first = right, .second = left } else .{ .first = left, .second = right };
}

fn reasonFor(why: RootRejection) Reason {
    return switch (why) {
        .symlink => .symlink,
        .not_folder => .not_folder,
        .case_variant => .case_variant,
    };
}

/// Whether `path`, an entry the walk met and recorded, is where one of the root's inner roots lies or a folder that holds
/// one, as `why` says: its leading segments of the same key in another spelling for a variant, or spelled alike for an
/// entry that is no folder. A walk records no link there.
fn innerStop(a: std.mem.Allocator, inner: []const []const u8, path: []const u8, why: RootRejection, normalizer: unicode.Normalizer, folder: unicode.CaseFolder) Error!bool {
    if (why == .symlink) return false;
    for (inner) |root| {
        const place = try nfc(a, relative.leading(root, segments(path)) orelse continue, normalizer);
        const alike = std.mem.eql(u8, place, path);
        switch (why) {
            .not_folder => if (alike) return true,
            .case_variant => if (!alike and try project_path.locked(a, &.{place}, path, normalizer, folder)) return true,
            .symlink => unreachable,
        }
    }
    return false;
}

/// The first exclusion that is `path` or holds it, by whole segments in any letter case.
fn containing(a: std.mem.Allocator, excluded: []const Exclusion, path: []const u8, normalizer: unicode.Normalizer, folder: unicode.CaseFolder) Error!?Exclusion {
    for (excluded) |exclusion| if (try project_path.locked(a, &.{exclusion.path}, path, normalizer, folder)) return exclusion;
    return null;
}

fn join(a: std.mem.Allocator, root: []const u8, inside: []const u8) Error![]const u8 {
    return std.mem.concat(a, u8, &.{ root, "/", inside });
}

fn segments(path: []const u8) usize {
    return std.mem.count(u8, path, "/") + 1;
}

/// `path` without its first `count` segments.
fn after(path: []const u8, count: usize) []const u8 {
    var index: usize = 0;
    for (0..count) |_| index = (std.mem.indexOfScalarPos(u8, path, index, '/') orelse return "") + 1;
    return path[index..];
}

fn pathLess(_: void, left: []const u8, right: []const u8) bool {
    return std.mem.order(u8, left, right) == .lt;
}

fn outerFirst(_: void, left: []const u8, right: []const u8) bool {
    const left_depth = segments(left);
    const right_depth = segments(right);
    return if (left_depth != right_depth) left_depth < right_depth else pathLess({}, left, right);
}

fn identityNfc(allocator: std.mem.Allocator, input: []const u8, _: usize) unicode.Error![]u8 {
    return allocator.dupe(u8, input);
}
fn asciiFold(allocator: std.mem.Allocator, input: []const u8, _: usize) unicode.Error![]u8 {
    return std.ascii.allocLowerString(allocator, input);
}
const test_normalizer: unicode.Normalizer = .{ .normalize_fn = identityNfc };
const test_folder: unicode.CaseFolder = .{ .fold_fn = asciiFold };

fn testRule(comptime id: []const u8, kind: @import("naming_rule.zig").Kind, comptime value: []const u8) @import("naming_rule.zig").Rule {
    return .{ .id = .{ .bytes = id }, .kind = kind, .value = value, .case_sensitive = true };
}

/// A stack the engine knows nothing of: modules under `lib`, checks beside them that outrank modules, and documents under
/// `docs`, which is no source or test root; its generated modules are never opened.
const stack: toolchain.PolicyContract = .{
    .id = "stack@1.0.0",
    .naming = &.{ testRule("stack.source", .extension, ".src"), testRule("stack.check", .glob, "*.check.src"), testRule("stack.doc", .extension, ".doc") },
    .files = &.{
        .{ .id = "stack.module", .root = "lib", .include = &.{"stack.source"}, .exclude = &.{}, .intents = &.{.read}, .inference_priority = 10 },
        .{ .id = "stack.check", .root = "lib/checks", .include = &.{"stack.check"}, .exclude = &.{}, .intents = &.{.read}, .inference_priority = 20 },
        .{ .id = "stack.doc", .root = "docs", .include = &.{"stack.doc"}, .exclude = &.{}, .intents = &.{.read}, .inference_priority = 10 },
    },
    .placements = &.{},
    .commands = &.{},
    .excluded_folders = &.{"lib/generated"},
};
const test_engine_roots = [_][]const u8{ "lib/engine", ".sdd/workflows", "lib/catalogue.json" };

fn folderEntry(comptime path: []const u8, comptime n: u128) inventory.Descriptor {
    return .{ .raw_path = path, .observation = .{ .directory = .{ .filesystem_id = 1, .file_id = n } } };
}
fn fileEntry(comptime path: []const u8, comptime n: u128) inventory.Descriptor {
    return .{ .raw_path = path, .observation = .{ .file = .{ .identity = .{ .filesystem_id = 1, .file_id = n }, .size = 1, .modified_ns = 0, .changed_ns = 0 } } };
}

test "the plan walks each kind's root once, skips the folders it excludes and prunes a root an exclusion holds" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const walk_plan = (try plan(a, &.{stack}, &test_engine_roots, test_normalizer, test_folder)).walk;
    // `lib/checks` lies in `lib`, so it is walked as part of it; `docs` is a root of its own.
    try std.testing.expectEqual(@as(usize, 2), walk_plan.roots.len);
    try std.testing.expectEqualStrings("docs", walk_plan.roots[0].path);
    try std.testing.expectEqualStrings("lib", walk_plan.roots[1].path);
    // The engine root and the preset's folder inside `lib` are skipped there, relative to it; `.sdd/workflows` lies
    // in no root, and the engine's file is no folder to skip but stays an exclusion.
    try std.testing.expectEqual(@as(usize, 3), walk_plan.roots[1].skip.len);
    try std.testing.expectEqualStrings("engine", walk_plan.roots[1].skip[0]);
    try std.testing.expectEqualStrings("catalogue.json", walk_plan.roots[1].skip[1]);
    try std.testing.expectEqualStrings("generated", walk_plan.roots[1].skip[2]);
    try std.testing.expectEqual(@as(usize, 0), walk_plan.roots[0].skip.len);
    try std.testing.expectEqual(@as(usize, 0), walk_plan.pruned.len);
    // `lib` carries the root inside it, relative to it, for the walk to check where it meets it.
    try std.testing.expectEqualDeep(@as([]const []const u8, &.{"checks"}), walk_plan.roots[1].inner);
    try std.testing.expectEqual(@as(usize, 0), walk_plan.roots[0].inner.len);
    // A root an exclusion holds, in any letter case, is pruned whole and never walked; a same-named root elsewhere is.
    var excluding = stack;
    excluding.excluded_folders = &.{"DOCS"};
    const pruning = (try plan(a, &.{excluding}, &.{}, test_normalizer, test_folder)).walk;
    try std.testing.expectEqual(@as(usize, 1), pruning.roots.len);
    try std.testing.expectEqualStrings("lib", pruning.roots[0].path);
    try std.testing.expectEqualStrings("docs", pruning.pruned[0].path);
    try std.testing.expectEqualStrings("stack@1.0.0", pruning.pruned[0].source.preset);
    // A root whose name only begins like an excluded folder's is no part of it.
    excluding.excluded_folders = &.{"li"};
    try std.testing.expectEqual(@as(usize, 2), (try plan(a, &.{excluding}, &.{}, test_normalizer, test_folder)).walk.roots.len);
}

fn rootKind(comptime id: []const u8, comptime root: []const u8) toolchain.FileKind {
    return .{ .id = id, .root = root, .include = &.{"stack.source"}, .exclude = &.{}, .intents = &.{.read}, .inference_priority = 30 };
}

test "two roots that spell a folder they share differently block, naming both, and nothing is walked" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // In letter case, at the root itself or at a folder that holds one of them, across presets too.
    for ([_][3][]const u8{ .{ "LIB", "LIB", "lib" }, .{ "LIB/inner", "LIB/inner", "lib" }, .{ "Lib/a", "Lib/a", "lib" } }) |case| {
        var kinds = [_]toolchain.FileKind{rootKind("other.module", "")};
        kinds[0].root = case[0];
        var other = stack;
        other.id = "other@1.0.0";
        other.files = &kinds;
        other.excluded_folders = &.{};
        const pair = (try plan(a, &.{ stack, other }, &.{}, test_normalizer, test_folder)).collision;
        try std.testing.expectEqualStrings(case[1], pair.first);
        try std.testing.expectEqualStrings(case[2], pair.second);
        const result = try build(a, .{ .collision = pair }, .{ .roots = &.{} }, &.{ stack, other }, null, test_normalizer, test_folder);
        try std.testing.expectEqual(@as(Cause, error.ProjectCaseFoldCollision), cause(result.blocked));
    }
    // Roots spelled alike, one inside another or apart, are no collision: `lib/inner` is walked as part of `lib`, and
    // `library` is a root of its own.
    var alike = stack;
    alike.files = &.{ stack.files[0], rootKind("stack.inner", "lib/inner"), rootKind("stack.apart", "library") };
    const alike_plan = (try plan(a, &.{alike}, &.{}, test_normalizer, test_folder)).walk;
    try std.testing.expectEqual(@as(usize, 2), alike_plan.roots.len);
    try std.testing.expectEqualStrings("library", alike_plan.roots[1].path);
}

test "every entry the walk meets joins a file, a rejection or a prune record, or is a folder it walked" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const walk_plan = try plan(a, &.{stack}, &test_engine_roots, test_normalizer, test_folder);
    const docs: RootState = .{ .rejected = .{ .path = "docs", .why = .symlink } };
    const lib: RootState = .{ .walked = .{
        .entries = &.{
            folderEntry("checks", 1),
            fileEntry("checks/loan.check.src", 2),
            fileEntry("loan.src", 3),
            fileEntry("notes.txt", 4),
            fileEntry("catalogue.json", 5),
            .{ .raw_path = "link.src", .observation = .symlink },
            .{ .raw_path = "pipe", .observation = .special },
            .{ .raw_path = "hidden", .observation = .unreadable },
        },
        .skipped = &.{ "generated", "Engine" },
        .unnamed = &.{ "", "checks" },
    } };
    const result = try build(a, walk_plan, .{ .roots = &.{ docs, lib } }, &.{stack}, null, test_normalizer, test_folder);
    const registry = result.registry;
    // Files in path order, numbered from one, each of the kind of highest priority it meets.
    try std.testing.expectEqual(@as(usize, 2), registry.files.len);
    try std.testing.expectEqualStrings("lib/checks/loan.check.src", registry.files[0].path);
    try std.testing.expectEqualStrings("stack.check", registry.files[0].kind.kind);
    try std.testing.expectEqual(@as(u32, 1), registry.files[0].id.ordinal);
    try std.testing.expectEqualStrings("lib/loan.src", registry.files[1].path);
    try std.testing.expectEqualStrings("stack.module", registry.files[1].kind.kind);
    try std.testing.expectEqual(@as(u32, 3), registry.next_file);
    // The rest are rejections with their reasons, or prunes naming who excluded them.
    const expected_rejections = [_]Rejection{
        .{ .path = "docs", .reason = .symlink },
        .{ .path = "lib", .reason = .unrepresentable_name },
        .{ .path = "lib/catalogue.json", .reason = .engine_file },
        .{ .path = "lib/checks", .reason = .unrepresentable_name },
        .{ .path = "lib/hidden", .reason = .unreadable },
        .{ .path = "lib/link.src", .reason = .symlink },
        .{ .path = "lib/notes.txt", .reason = .no_kind },
        .{ .path = "lib/pipe", .reason = .special },
    };
    try std.testing.expectEqualDeep(@as([]const Rejection, &expected_rejections), registry.rejections);
    try std.testing.expectEqual(@as(usize, 2), registry.prunes.len);
    try std.testing.expectEqualStrings("lib/Engine", registry.prunes[0].path);
    try std.testing.expect(registry.prunes[0].source == .engine);
    try std.testing.expectEqualStrings("lib/generated", registry.prunes[1].path);
    try std.testing.expectEqualStrings("stack@1.0.0", registry.prunes[1].source.preset);
    // Every entry is accounted for: eight listed, two skipped, two unnamed, one rejected root.
    const folders = 1;
    try std.testing.expectEqual(@as(usize, 8 + 2 + 2 + 1), registry.files.len + registry.rejections.len + registry.prunes.len + folders);
    // The same walk gives the same registry.
    const again = try build(a, walk_plan, .{ .roots = &.{ docs, lib } }, &.{stack}, null, test_normalizer, test_folder);
    try std.testing.expectEqualDeep(result, again);
}

test "a root that doesn't exist gives no entry and no failure" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const walk_plan = try plan(a, &.{stack}, &.{}, test_normalizer, test_folder);
    const registry = (try build(a, walk_plan, .{ .roots = &.{ .absent, .absent } }, &.{stack}, null, test_normalizer, test_folder)).registry;
    try std.testing.expectEqual(@as(usize, 0), registry.files.len + registry.rejections.len + registry.prunes.len);
    try std.testing.expectEqual(@as(u32, 1), registry.next_file);
    // A walk with no selected kind has nothing to walk.
    const nothing = try plan(a, &.{}, &.{}, test_normalizer, test_folder);
    try std.testing.expectEqual(@as(usize, 0), nothing.walk.roots.len);
    try std.testing.expectEqual(@as(usize, 0), (try build(a, nothing, .{ .roots = &.{} }, &.{}, null, test_normalizer, test_folder)).registry.files.len);
}

test "a limit, a case-fold collision or more files than one choice set holds blocks with its reason" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const walk_plan = try plan(a, &.{stack}, &.{}, test_normalizer, test_folder);
    inline for (.{ Limit.entries, Limit.depth, Limit.time }, .{ error.ProjectWalkEntryLimit, error.ProjectWalkDepthLimit, error.ProjectWalkTimeLimit }) |limit, expected| {
        const result = try build(a, walk_plan, .{ .limit = limit }, &.{stack}, null, test_normalizer, test_folder);
        try std.testing.expectEqual(limit, result.blocked.limit);
        try std.testing.expectEqual(@as(Cause, expected), cause(result.blocked));
    }
    const colliding: RootState = .{ .walked = .{ .entries = &.{ fileEntry("Loan.src", 1), fileEntry("loan.src", 2) }, .skipped = &.{}, .unnamed = &.{} } };
    const collision = (try build(a, walk_plan, .{ .roots = &.{ .absent, colliding } }, &.{stack}, null, test_normalizer, test_folder)).blocked;
    try std.testing.expectEqualStrings("lib/Loan.src", collision.collision.first);
    try std.testing.expectEqualStrings("lib/loan.src", collision.collision.second);
    try std.testing.expectEqual(@as(Cause, error.ProjectCaseFoldCollision), cause(collision));
    // One file more than the bound blocks; the bound itself is planned against.
    var entries: [max_files + 1]inventory.Descriptor = undefined;
    for (&entries, 0..) |*entry, index| entry.* = .{ .raw_path = try std.fmt.allocPrint(a, "m{d}.src", .{index}), .observation = .{ .file = .{ .identity = .{ .filesystem_id = 1, .file_id = index + 1 }, .size = 1, .modified_ns = 0, .changed_ns = 0 } } };
    const over: RootState = .{ .walked = .{ .entries = &entries, .skipped = &.{}, .unnamed = &.{} } };
    const blocked = (try build(a, walk_plan, .{ .roots = &.{ .absent, over } }, &.{stack}, null, test_normalizer, test_folder)).blocked;
    try std.testing.expectEqual(@as(u32, max_files + 1), blocked.too_many_files);
    const at: RootState = .{ .walked = .{ .entries = entries[0..max_files], .skipped = &.{}, .unnamed = &.{} } };
    try std.testing.expectEqual(@as(usize, max_files), (try build(a, walk_plan, .{ .roots = &.{ .absent, at } }, &.{stack}, null, test_normalizer, test_folder)).registry.files.len);
    // A walk that disagrees with its plan is an error, not a result: a root missing, or a rejection at a path that neither
    // is the root nor holds it.
    try std.testing.expectError(error.InvalidProjectFiles, build(a, walk_plan, .{ .roots = &.{.absent} }, &.{stack}, null, test_normalizer, test_folder));
    try std.testing.expectError(error.InvalidProjectFiles, build(a, walk_plan, .{ .roots = &.{ .{ .rejected = .{ .path = "docs/inner", .why = .symlink } }, .absent } }, &.{stack}, null, test_normalizer, test_folder));
    // A rejection at a folder that holds the root names that folder, the entry the walk met.
    var deep = stack;
    deep.files = &.{.{ .id = "stack.module", .root = "lib/sub", .include = &.{"stack.source"}, .exclude = &.{}, .intents = &.{.read}, .inference_priority = 10 }};
    const nested = (try build(a, try plan(a, &.{deep}, &.{}, test_normalizer, test_folder), .{ .roots = &.{.{ .rejected = .{ .path = "lib", .why = .not_folder } }} }, &.{deep}, null, test_normalizer, test_folder)).registry;
    try std.testing.expectEqualDeep(@as([]const Rejection, &.{.{ .path = "lib", .reason = .not_folder }}), nested.rejections);
}

test "a root found only under another spelling is rejected, and two entries that both spell it block" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var deep = stack;
    deep.files = &.{rootKind("stack.module", "lib/sub")};
    deep.excluded_folders = &.{};
    const planned = try plan(a, &.{deep}, &.{}, test_normalizer, test_folder);
    // At the root, or at a folder that holds it, by the spelling found on disk.
    for ([_][]const u8{ "lib/SUB", "Lib" }) |path| {
        const registry = (try build(a, planned, .{ .roots = &.{.{ .rejected = .{ .path = path, .why = .case_variant } }} }, &.{deep}, null, test_normalizer, test_folder)).registry;
        try std.testing.expectEqualDeep(@as([]const Rejection, &.{.{ .path = path, .reason = .case_variant }}), registry.rejections);
    }
    // A walk that calls the root's own spelling, or a folder of another name, a variant disagrees with its plan.
    for ([_][]const u8{ "lib/sub", "lib", "lab" }) |path| {
        try std.testing.expectError(error.InvalidProjectFiles, build(a, planned, .{ .roots = &.{.{ .rejected = .{ .path = path, .why = .case_variant } }} }, &.{deep}, null, test_normalizer, test_folder));
    }
    // Two entries that each spell the root or a folder that holds it collide; anything else disagrees with the plan.
    const pair: inventory.Collision = .{ .first = "lib/SUB", .second = "lib/sub" };
    const blocked = (try build(a, planned, .{ .roots = &.{.{ .collision = pair }} }, &.{deep}, null, test_normalizer, test_folder)).blocked;
    try std.testing.expectEqualDeep(pair, blocked.collision);
    try std.testing.expectEqual(@as(Cause, error.ProjectCaseFoldCollision), cause(blocked));
    for ([_]inventory.Collision{ .{ .first = "lib/sub", .second = "lib/sub" }, .{ .first = "lib/sub", .second = "lab/sub" } }) |wrong| {
        try std.testing.expectError(error.InvalidProjectFiles, build(a, planned, .{ .roots = &.{.{ .collision = wrong }} }, &.{deep}, null, test_normalizer, test_folder));
    }
}

test "where an inner root lies, an entry spelled differently or that is no folder is rejected, and a variant beside its own spelling collides" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const planned = try plan(a, &.{stack}, &.{}, test_normalizer, test_folder);
    const Case = struct { stopped: Stopped, reason: ?Reason };
    for ([_]Case{
        .{ .stopped = .{ .path = "Checks", .why = .case_variant }, .reason = .case_variant },
        .{ .stopped = .{ .path = "checks", .why = .not_folder }, .reason = .not_folder },
        // Disagreements with the plan: a variant spelled alike, a non-folder spelled differently, a link, and a place no
        // inner root lies.
        .{ .stopped = .{ .path = "checks", .why = .case_variant }, .reason = null },
        .{ .stopped = .{ .path = "Checks", .why = .not_folder }, .reason = null },
        .{ .stopped = .{ .path = "checks", .why = .symlink }, .reason = null },
        .{ .stopped = .{ .path = "other", .why = .case_variant }, .reason = null },
    }) |case| {
        const lib: RootState = .{ .walked = .{ .entries = &.{fileEntry("loan.src", 1)}, .skipped = &.{}, .unnamed = &.{}, .stopped = &.{case.stopped} } };
        const walked: Walked = .{ .roots = &.{ .absent, lib } };
        if (case.reason) |reason| {
            const registry = (try build(a, planned, walked, &.{stack}, null, test_normalizer, test_folder)).registry;
            try std.testing.expectEqualDeep(@as([]const Rejection, &.{.{ .path = try join(a, "lib", case.stopped.path), .reason = reason }}), registry.rejections);
        } else try std.testing.expectError(error.InvalidProjectFiles, build(a, planned, walked, &.{stack}, null, test_normalizer, test_folder));
    }
    // A variant beside the folder of its own spelling: two names of one key in one folder.
    const both: RootState = .{ .walked = .{ .entries = &.{ folderEntry("checks", 1), fileEntry("checks/a.check.src", 2) }, .skipped = &.{}, .unnamed = &.{}, .stopped = &.{.{ .path = "Checks", .why = .case_variant }} } };
    const blocked = (try build(a, planned, .{ .roots = &.{ .absent, both } }, &.{stack}, null, test_normalizer, test_folder)).blocked;
    try std.testing.expectEqualDeep(inventory.Collision{ .first = "lib/Checks", .second = "lib/checks" }, blocked.collision);
    // Two stops of one key collide too: two variants, or an entry spelled alike that is no folder beside a variant.
    const Twice = struct { stops: [2]Stopped, named: inventory.Collision };
    for ([_]Twice{
        .{ .stops = .{ .{ .path = "CHECKS", .why = .case_variant }, .{ .path = "Checks", .why = .case_variant } }, .named = .{ .first = "lib/CHECKS", .second = "lib/Checks" } },
        .{ .stops = .{ .{ .path = "checks", .why = .not_folder }, .{ .path = "Checks", .why = .case_variant } }, .named = .{ .first = "lib/Checks", .second = "lib/checks" } },
    }) |case| {
        const twice: RootState = .{ .walked = .{ .entries = &.{}, .skipped = &.{}, .unnamed = &.{}, .stopped = &case.stops } };
        const two = (try build(a, planned, .{ .roots = &.{ .absent, twice } }, &.{stack}, null, test_normalizer, test_folder)).blocked;
        try std.testing.expectEqual(@as(Cause, error.ProjectCaseFoldCollision), cause(two));
        try std.testing.expectEqualDeep(case.named, two.collision);
    }
}

test "entries that are one physical file or folder are each refused, within a root and across roots, and the walk goes on" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const planned = try plan(a, &.{stack}, &.{}, test_normalizer, test_folder);
    const docs: RootState = .{ .walked = .{ .entries = &.{ fileEntry("guide.doc", 7), fileEntry("other.doc", 8) }, .skipped = &.{}, .unnamed = &.{} } };
    const lib: RootState = .{
        .walked = .{
            .entries = &.{
                fileEntry("loan.src", 1),
                fileEntry("copy.src", 1),
                fileEntry("guide.src", 7),
                fileEntry("kept.src", 2),
                // One folder reached by two names: each name, and each file inside under both, is refused.
                folderEntry("one", 3),
                folderEntry("two", 3),
                fileEntry("one/inner.src", 4),
                fileEntry("two/inner.src", 4),
            },
            .skipped = &.{},
            .unnamed = &.{},
        },
    };
    const registry = (try build(a, planned, .{ .roots = &.{ docs, lib } }, &.{stack}, null, test_normalizer, test_folder)).registry;
    try std.testing.expectEqual(@as(usize, 2), registry.files.len);
    try std.testing.expectEqualStrings("docs/other.doc", registry.files[0].path);
    try std.testing.expectEqualStrings("lib/kept.src", registry.files[1].path);
    const expected = [_]Rejection{
        .{ .path = "docs/guide.doc", .reason = .alias },
        .{ .path = "lib/copy.src", .reason = .alias },
        .{ .path = "lib/guide.src", .reason = .alias },
        .{ .path = "lib/loan.src", .reason = .alias },
        .{ .path = "lib/one", .reason = .alias },
        .{ .path = "lib/one/inner.src", .reason = .alias },
        .{ .path = "lib/two", .reason = .alias },
        .{ .path = "lib/two/inner.src", .reason = .alias },
    };
    try std.testing.expectEqualDeep(@as([]const Rejection, &expected), registry.rejections);
}

test "with a prior registry a surviving file keeps its ID, a new one takes the next and a removed one retires for good" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const walk_plan = try plan(a, &.{stack}, &.{}, test_normalizer, test_folder);
    const located: project_path.Located = .{ .policy = "stack@1.0.0", .kind = "stack.module" };
    const prior: Prior = .{
        .files = &.{ .{ .id = .{ .ordinal = 4 }, .path = "lib/kept.src", .kind = located }, .{ .id = .{ .ordinal = 2 }, .path = "lib/removed.src", .kind = located } },
        .next_file = 6,
        .retired = &.{ .{ .ordinal = 1 }, .{ .ordinal = 3 } },
    };
    const lib: RootState = .{ .walked = .{ .entries = &.{ fileEntry("added.src", 1), fileEntry("kept.src", 2), fileEntry("later.src", 3) }, .skipped = &.{}, .unnamed = &.{} } };
    const registry = (try build(a, walk_plan, .{ .roots = &.{ .absent, lib } }, &.{stack}, prior, test_normalizer, test_folder)).registry;
    try std.testing.expectEqualStrings("lib/added.src", registry.files[0].path);
    try std.testing.expectEqual(@as(u32, 6), registry.files[0].id.ordinal);
    try std.testing.expectEqual(@as(u32, 4), registry.files[1].id.ordinal);
    try std.testing.expectEqual(@as(u32, 7), registry.files[2].id.ordinal);
    try std.testing.expectEqual(@as(u32, 8), registry.next_file);
    try std.testing.expectEqualDeep(@as([]const FileId, &.{ .{ .ordinal = 1 }, .{ .ordinal = 2 }, .{ .ordinal = 3 } }), registry.retired);
    // A prior registry that reuses a retired ID, or issues one past its next, is refused.
    var reused = prior;
    reused.retired = &.{.{ .ordinal = 4 }};
    try std.testing.expectError(error.InvalidProjectFiles, build(a, walk_plan, .{ .roots = &.{ .absent, lib } }, &.{stack}, reused, test_normalizer, test_folder));
    var ahead = prior;
    ahead.next_file = 4;
    try std.testing.expectError(error.InvalidProjectFiles, build(a, walk_plan, .{ .roots = &.{ .absent, lib } }, &.{stack}, ahead, test_normalizer, test_folder));
}

test "a registry is refused when its files are unsorted, repeat an ID or use a retired one" {
    const located: project_path.Located = .{ .policy = "stack@1.0.0", .kind = "stack.module" };
    const one: File = .{ .id = .{ .ordinal = 1 }, .path = "lib/a.src", .kind = located };
    const two: File = .{ .id = .{ .ordinal = 2 }, .path = "lib/b.src", .kind = located };
    try validate(.{ .files = &.{ one, two }, .rejections = &.{}, .prunes = &.{}, .next_file = 3, .retired = &.{} });
    for ([_]Registry{
        .{ .files = &.{ two, one }, .rejections = &.{}, .prunes = &.{}, .next_file = 3, .retired = &.{} },
        .{ .files = &.{ one, .{ .id = .{ .ordinal = 1 }, .path = "lib/b.src", .kind = located } }, .rejections = &.{}, .prunes = &.{}, .next_file = 3, .retired = &.{} },
        .{ .files = &.{ one, two }, .rejections = &.{}, .prunes = &.{}, .next_file = 3, .retired = &.{.{ .ordinal = 2 }} },
        .{ .files = &.{ one, two }, .rejections = &.{}, .prunes = &.{}, .next_file = 2, .retired = &.{} },
        .{ .files = &.{.{ .id = .{ .ordinal = 1 }, .path = "../a.src", .kind = located }}, .rejections = &.{}, .prunes = &.{}, .next_file = 2, .retired = &.{} },
    }) |registry| try std.testing.expectError(error.InvalidProjectFiles, validate(registry));
}
