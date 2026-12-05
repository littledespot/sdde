//! Discovery (ADR 0050 Decisions 4, 6 and 9): the `prepare-repository` stage with a fake reader, and the production
//! reader and the shared scan on real trees.
const std = @import("std");
const pipeline = @import("domain/pipeline.zig");
const toolchain = @import("domain/toolchain.zig");
const safety = @import("domain/toolchain_safety.zig");
const files = @import("domain/project_files.zig");
const roots = @import("domain/bootstrap_root_registry.zig");
const port = @import("ports/project_source.zig");
const stage = @import("actions/plan/prepare_repository.zig");
const inventory = @import("adapters/filesystem/directory_inventory.zig");
const text = @import("test_fixtures/reference_text.zig");

fn rule(comptime id: []const u8, kind: @import("domain/naming_rule.zig").Kind, comptime value: []const u8) @import("domain/naming_rule.zig").Rule {
    return .{ .id = .{ .bytes = id }, .kind = kind, .value = value, .case_sensitive = true };
}

/// A stack the engine knows nothing of: modules and checks under `src`, a build command, and generated modules never
/// opened.
const stack: toolchain.PolicyContract = .{
    .id = "stack@1.0.0",
    .naming = &.{ rule("stack.source", .extension, ".src"), rule("stack.check", .glob, "*.check.src") },
    .files = &.{
        .{ .id = "stack.module", .root = "src", .include = &.{"stack.source"}, .exclude = &.{}, .intents = &.{ .read, .create }, .inference_priority = 10 },
        .{ .id = "stack.check", .root = "src", .include = &.{"stack.check"}, .exclude = &.{}, .intents = &.{.read}, .inference_priority = 20 },
    },
    .placements = &.{},
    .commands = &.{.{ .id = "stack.build", .role = .build, .argv = &.{ "stackbuild", "all" }, .mutability = .workspaceWrite }},
    .excluded_folders = &.{"src/generated"},
};
const engine_locations = [_][]const u8{ ".sdd/workflows", "specs" };

/// The captured toolchain the stage reads: the engine's policy, then the stack's.
fn validToolchain() !*safety.Owner {
    return validToolchainOf(stack);
}

fn validToolchainOf(policy: toolchain.PolicyContract) !*safety.Owner {
    return safety.validate(std.testing.allocator, &.{policy}, .{ .contracts = &.{.{ .id = "core.safety@1", .naming = &.{}, .files = &.{}, .placements = &.{}, .commands = &.{} }} });
}

var capability_storage: u8 = 0;
fn capability() *const roots.ProjectFilesReadCapability {
    return @ptrCast(&capability_storage);
}

const descriptor_file: @import("domain/source_inventory.zig").Observation = .{ .file = .{ .identity = .{ .filesystem_id = 1, .file_id = 1 }, .size = 1, .modified_ns = 0, .changed_ns = 0 } };

/// A reader that hands back what the test sets and records what it was asked to walk.
const Fake = struct {
    walked: files.Walked = .{ .roots = &.{} },
    fail: bool = false,
    calls: usize = 0,
    asked: []const files.Root = &.{},
    fn reader(self: *Fake) port.Reader {
        return .{ .context = self, .capability = capability(), .walk_fn = walk };
    }
    fn walk(context: *anyopaque, _: *const roots.ProjectFilesReadCapability, _: std.mem.Allocator, planned: []const files.Root) port.Error!files.Walked {
        const self: *Fake = @ptrCast(@alignCast(context));
        self.calls += 1;
        self.asked = planned;
        if (self.fail) return error.ProjectSourceUnavailable;
        return self.walked;
    }
    fn action(self: *Fake) stage.Action {
        return .{ .normalizer = text.normalizer, .case_folder = text.folder, .engine_locations = &engine_locations, .source = self.reader() };
    }
};

/// Reports cancelled from its `cancel_at`-th status check on.
const Countdown = struct {
    checks: usize = 0,
    cancel_at: usize = std.math.maxInt(usize),
    fn runtime(self: *Countdown) pipeline.NodeRuntime {
        return .{ .context = self, .status_fn = status };
    }
    fn status(context: ?*anyopaque) pipeline.RuntimeStatus {
        const self: *Countdown = @ptrCast(@alignCast(context.?));
        self.checks += 1;
        return if (self.checks >= self.cancel_at) .cancelled else .active;
    }
};

test "the stage walks the planned roots once and returns the registry and the facts" {
    const owner = try validToolchain();
    defer safety.deinitOwner(owner);
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    var fake: Fake = .{ .walked = .{ .roots = &.{.{ .walked = .{ .entries = &.{.{ .raw_path = "loan.src", .observation = descriptor_file }}, .skipped = &.{"generated"}, .unnamed = &.{} } }} } };
    var diagnostic: stage.Diagnostic = .{};
    const outputs = try fake.action().execute(scratch.allocator(), .{}, &diagnostic, safety.value(owner));
    // One walk, of the one root, skipping the preset's folder inside it.
    try std.testing.expectEqual(@as(usize, 1), fake.calls);
    try std.testing.expectEqual(@as(usize, 1), fake.asked.len);
    try std.testing.expectEqualStrings("src", fake.asked[0].path);
    try std.testing.expectEqualDeep(@as([]const []const u8, &.{"generated"}), fake.asked[0].skip);
    const registry = outputs.files.registry;
    try std.testing.expectEqualStrings("src/loan.src", registry.files[0].path);
    try std.testing.expectEqualStrings("stack.module", registry.files[0].kind.kind);
    try std.testing.expectEqualStrings("src/generated", registry.prunes[0].path);
    // The facts: the one command by its role, then each kind with its root.
    try std.testing.expectEqual(toolchain.CommandRole.build, outputs.facts.commands[0].role);
    try std.testing.expectEqual(@as(usize, 2), outputs.facts.kinds.len);
    try std.testing.expectEqual(@as(?stage.Step, null), diagnostic.step);
}

test "a walk over a limit is the stage's result, not its failure" {
    const owner = try validToolchain();
    defer safety.deinitOwner(owner);
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    var fake: Fake = .{ .walked = .{ .limit = .depth } };
    var diagnostic: stage.Diagnostic = .{};
    const outputs = try fake.action().execute(scratch.allocator(), .{}, &diagnostic, safety.value(owner));
    try std.testing.expectEqual(files.Limit.depth, outputs.files.blocked.limit);
    try std.testing.expectEqual(@as(?stage.Step, null), diagnostic.step);
}

test "roots that spell one folder differently block the stage, naming both, and nothing is walked" {
    var apart = stack;
    apart.files = &.{ stack.files[0], .{ .id = "stack.made", .root = "SRC/made", .include = &.{"stack.source"}, .exclude = &.{}, .intents = &.{.read}, .inference_priority = 30 } };
    const owner = try validToolchainOf(apart);
    defer safety.deinitOwner(owner);
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    var fake: Fake = .{};
    var diagnostic: stage.Diagnostic = .{};
    const outputs = try fake.action().execute(scratch.allocator(), .{}, &diagnostic, safety.value(owner));
    try std.testing.expectEqualStrings("SRC/made", outputs.files.blocked.collision.first);
    try std.testing.expectEqualStrings("src", outputs.files.blocked.collision.second);
    try std.testing.expectEqual(@as(usize, 0), fake.calls);
    try std.testing.expectEqual(@as(?stage.Step, null), diagnostic.step);
}

test "a failure in each internal step names that step and propagates the step's own error" {
    const owner = try validToolchain();
    defer safety.deinitOwner(owner);
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    var diagnostic: stage.Diagnostic = .{};
    // No engine locations bound: the walk can't be planned.
    var unplanned: Fake = .{};
    var action = unplanned.action();
    action.engine_locations = null;
    try std.testing.expectError(error.ProjectSourceUnavailable, action.execute(scratch.allocator(), .{}, &diagnostic, safety.value(owner)));
    try std.testing.expectEqual(@as(?stage.Step, .plan_walk), diagnostic.step);
    // A reader that can't read, and one that isn't bound.
    diagnostic = .{};
    var unreadable: Fake = .{ .fail = true };
    try std.testing.expectError(error.ProjectSourceUnavailable, unreadable.action().execute(scratch.allocator(), .{}, &diagnostic, safety.value(owner)));
    try std.testing.expectEqual(@as(?stage.Step, .walk), diagnostic.step);
    diagnostic = .{};
    action = unreadable.action();
    action.source = null;
    try std.testing.expectError(error.ProjectSourceUnavailable, action.execute(scratch.allocator(), .{}, &diagnostic, safety.value(owner)));
    try std.testing.expectEqual(@as(?stage.Step, .walk), diagnostic.step);
    // A walk that answers for a different number of roots than were planned.
    diagnostic = .{};
    var disagreeing: Fake = .{ .walked = .{ .roots = &.{ .absent, .absent } } };
    try std.testing.expectError(error.InvalidProjectFiles, disagreeing.action().execute(scratch.allocator(), .{}, &diagnostic, safety.value(owner)));
    try std.testing.expectEqual(@as(?stage.Step, .build_registry), diagnostic.step);
}

test "cancellation is checked between every pair of internal steps and stops before the next" {
    const owner = try validToolchain();
    defer safety.deinitOwner(owner);
    for ([_]stage.Step{ .walk, .build_registry, .build_facts }, 1..) |expected, cancel_at| {
        var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer scratch.deinit();
        var fake: Fake = .{ .walked = .{ .roots = &.{.absent} } };
        var countdown: Countdown = .{ .cancel_at = cancel_at };
        var diagnostic: stage.Diagnostic = .{};
        try std.testing.expectError(error.Cancelled, fake.action().execute(scratch.allocator(), countdown.runtime(), &diagnostic, safety.value(owner)));
        try std.testing.expectEqual(@as(?stage.Step, expected), diagnostic.step);
        try std.testing.expectEqual(@as(usize, if (expected == .walk) 0 else 1), fake.calls);
    }
}

test "each internal step does only its own work" {
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    const a = scratch.allocator();
    const walk_plan = try stage.steps.planWalk(text.normalizer, text.folder, a, &.{stack}, &engine_locations);
    try std.testing.expectEqualStrings("src", walk_plan.walk.roots[0].path);
    var fake: Fake = .{ .walked = .{ .roots = &.{.absent} } };
    const walked = try stage.steps.walk(fake.reader(), a, walk_plan);
    try std.testing.expectEqual(@as(usize, 1), fake.calls);
    const registry = (try stage.steps.buildRegistry(text.normalizer, text.folder, a, walk_plan, walked, &.{stack})).registry;
    // An unbound step reads and plans nothing.
    try std.testing.expectError(error.ProjectSourceUnavailable, stage.steps.planWalk(text.normalizer, text.folder, a, &.{stack}, null));
    try std.testing.expectError(error.ProjectSourceUnavailable, stage.steps.walk(null, a, walk_plan));
    try std.testing.expectEqual(@as(usize, 0), registry.files.len);
    const facts = try stage.steps.buildFacts(a, &.{stack});
    try std.testing.expectEqual(@as(usize, 1), facts.commands.len);
}

/// The production reader, bound as the composition root binds it.
fn reader(adapter: *@import("adapters/filesystem/project_source.zig").Adapter) port.Reader {
    var bound = adapter.reader();
    bound.capability = capability();
    return bound;
}

fn lessText(_: void, left: []const u8, right: []const u8) bool {
    return std.mem.order(u8, left, right) == .lt;
}

fn write(project: std.Io.Dir, path: []const u8) !void {
    if (std.fs.path.dirname(path)) |parent| try project.createDirPath(std.testing.io, parent);
    try project.writeFile(std.testing.io, .{ .sub_path = path, .data = "x" });
}

test "the production reader skips a folder of more than one segment and no folder that merely starts like it" {
    var project = std.testing.tmpDir(.{});
    defer project.cleanup();
    try write(project.dir, "src/app/build/out.src");
    try write(project.dir, "src/app/builder/kept.src");
    try write(project.dir, "src/build/kept.src");
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    const a = scratch.allocator();
    var adapter: @import("adapters/filesystem/project_source.zig").Adapter = .{ .io = std.testing.io, .project_root = project.dir };
    const tree = (try reader(&adapter).walk(a, &.{.{ .path = "src", .skip = &.{"app/build"} }})).roots[0].walked;
    try std.testing.expectEqualDeep(@as([]const []const u8, &.{"app/build"}), tree.skipped);
    for (tree.entries) |entry| try std.testing.expect(!std.mem.startsWith(u8, entry.raw_path, "app/build/"));
    var kept: usize = 0;
    for (tree.entries) |entry| if (std.mem.endsWith(u8, entry.raw_path, "kept.src")) {
        kept += 1;
    };
    try std.testing.expectEqual(@as(usize, 2), kept);
}

test "the production reader never opens an excluded folder, in any letter case, and walks a same-named folder elsewhere" {
    var project = std.testing.tmpDir(.{});
    defer project.cleanup();
    try write(project.dir, "src/loan.src");
    try write(project.dir, "src/Generated/made.src");
    try write(project.dir, "src/lib/generated/kept.src");
    try write(project.dir, "src/specs/engine.src");
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    const a = scratch.allocator();
    var excluding = stack;
    excluding.excluded_folders = &.{"src/generated"};
    const walk_plan = try files.plan(a, &.{excluding}, &.{"src/specs"}, text.normalizer, text.folder);
    var adapter: @import("adapters/filesystem/project_source.zig").Adapter = .{ .io = std.testing.io, .project_root = project.dir };
    const walked = try reader(&adapter).walk(a, walk_plan.walk.roots);
    const tree = walked.roots[0].walked;
    for (tree.entries) |entry| {
        try std.testing.expect(!std.mem.startsWith(u8, entry.raw_path, "Generated"));
        try std.testing.expect(!std.mem.startsWith(u8, entry.raw_path, "specs"));
    }
    const registry = (try files.build(a, walk_plan, walked, &.{excluding}, null, text.normalizer, text.folder)).registry;
    try std.testing.expectEqual(@as(usize, 2), registry.files.len);
    try std.testing.expectEqualStrings("src/lib/generated/kept.src", registry.files[0].path);
    try std.testing.expectEqualStrings("src/loan.src", registry.files[1].path);
    try std.testing.expectEqualStrings("src/Generated", registry.prunes[0].path);
    try std.testing.expectEqualStrings("stack@1.0.0", registry.prunes[0].source.preset);
    try std.testing.expectEqualStrings("src/specs", registry.prunes[1].path);
    try std.testing.expect(registry.prunes[1].source == .engine);
}

test "a root that is missing, a link or a file is no failure, and a name not every target accepts is recorded" {
    var project = std.testing.tmpDir(.{});
    defer project.cleanup();
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    const a = scratch.allocator();
    var adapter: @import("adapters/filesystem/project_source.zig").Adapter = .{ .io = std.testing.io, .project_root = project.dir };
    const planned = [_]files.Root{
        .{ .path = "absent", .skip = &.{} },
        .{ .path = "linked", .skip = &.{} },
        .{ .path = "plain", .skip = &.{} },
        .{ .path = "nested/deeper", .skip = &.{} },
        .{ .path = "src", .skip = &.{} },
    };
    try write(project.dir, "real/x.src");
    try project.dir.symLink(std.testing.io, "real", "linked", .{ .is_directory = true });
    try write(project.dir, "plain");
    try write(project.dir, "nested");
    // A Windows device name is a name not every target accepts, whatever the host, at the root and in a folder below it.
    try write(project.dir, "src/aux.src");
    try write(project.dir, "src/ok.src");
    try write(project.dir, "src/lower/con.src");
    const walked = try reader(&adapter).walk(a, &planned);
    try std.testing.expect(walked.roots[0] == .absent);
    // Each rejection names the entry the walk met: the root, or the folder above it that is no folder.
    try std.testing.expectEqualDeep(files.Stopped{ .path = "linked", .why = .symlink }, walked.roots[1].rejected);
    try std.testing.expectEqualDeep(files.Stopped{ .path = "plain", .why = .not_folder }, walked.roots[2].rejected);
    try std.testing.expectEqualDeep(files.Stopped{ .path = "nested", .why = .not_folder }, walked.roots[3].rejected);
    // The walk lists in the filesystem's order, so the checks sort what it found.
    const tree = walked.roots[4].walked;
    var listed: std.ArrayList([]const u8) = .empty;
    for (tree.entries) |entry| try listed.append(a, entry.raw_path);
    std.mem.sort([]const u8, listed.items, {}, lessText);
    try std.testing.expectEqualDeep(@as([]const []const u8, &.{ "lower", "ok.src" }), listed.items);
    const holders = try a.dupe([]const u8, tree.unnamed);
    std.mem.sort([]const u8, holders, {}, lessText);
    try std.testing.expectEqualDeep(@as([]const []const u8, &.{ "", "lower" }), holders);
    // The walk that refuses a whole tree for such a name, principle capture's and reference ingestion's, still does.
    var src = try project.dir.openDir(std.testing.io, "src", .{ .iterate = true });
    defer src.close(std.testing.io);
    try std.testing.expectError(error.SourceUnavailable, inventory.scan(std.testing.io, a, src, files.limits));
}

test "the shared walk names which limit it passed and counts entries and time across every root" {
    var project = std.testing.tmpDir(.{});
    defer project.cleanup();
    try write(project.dir, "one/a.src");
    try write(project.dir, "one/b.src");
    try write(project.dir, "two/c.src");
    try write(project.dir, "two/d.src");
    try write(project.dir, "deep/1/2/3.src");
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    const a = scratch.allocator();
    const io = std.testing.io;
    var one = try project.dir.openDir(io, "one", .{ .iterate = true });
    defer one.close(io);
    var two = try project.dir.openDir(io, "two", .{ .iterate = true });
    defer two.close(io);
    var deep = try project.dir.openDir(io, "deep", .{ .iterate = true });
    defer deep.close(io);
    // Three entries across two roots of two each: the second root passes the entry limit.
    var shared: inventory.Walk = .init(io, .{ .entries = 3, .depth = 16, .duration_ms = 5000 }, .record);
    _ = try shared.tree(a, one, &.{}, &.{});
    try std.testing.expectError(error.SourceEntryLimit, shared.tree(a, two, &.{}, &.{}));
    // Depth counts within each root.
    var shallow: inventory.Walk = .init(io, .{ .entries = 100, .depth = 2, .duration_ms = 5000 }, .record);
    try std.testing.expectError(error.SourceDepthLimit, shallow.tree(a, deep, &.{}, &.{}));
    _ = try shallow.tree(a, one, &.{}, &.{});
    var late: inventory.Walk = .init(io, .{ .entries = 100, .depth = 16, .duration_ms = -1 }, .record);
    try std.testing.expectError(error.SourceTimeLimit, late.tree(a, one, &.{}, &.{}));
    // Principle capture's and reference ingestion's walk reports the same limits.
    try std.testing.expectError(error.SourceEntryLimit, inventory.scan(io, a, one, .{ .entries = 1, .depth = 16, .duration_ms = 5000 }));
}

test "a root on disk only under another spelling is rejected there on every host, and one in another Unicode form is the root" {
    var project = std.testing.tmpDir(.{});
    defer project.cleanup();
    try write(project.dir, "Src/x.src");
    try write(project.dir, "lib/SUB/x.src");
    try write(project.dir, "cafe\u{301}/x.src");
    try write(project.dir, "Cafe\u{301}s/x.src");
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    const a = scratch.allocator();
    var adapter: @import("adapters/filesystem/project_source.zig").Adapter = .{ .io = std.testing.io, .project_root = project.dir };
    const planned = [_]files.Root{
        .{ .path = "src", .skip = &.{} },
        .{ .path = "lib/sub/inner", .skip = &.{} },
        .{ .path = "caf\u{e9}", .skip = &.{} },
        .{ .path = "caf\u{e9}s", .skip = &.{} },
    };
    const walked = try reader(&adapter).walk(a, &planned);
    // Rejected at the entry met, by its name on disk: the root, or the folder above it.
    try std.testing.expectEqualDeep(files.Stopped{ .path = "Src", .why = .case_variant }, walked.roots[0].rejected);
    try std.testing.expectEqualDeep(files.Stopped{ .path = "lib/SUB", .why = .case_variant }, walked.roots[1].rejected);
    // The same name in another Unicode form is the root; one in another letter case is not, outside ASCII too.
    try std.testing.expectEqualStrings("x.src", walked.roots[2].walked.entries[0].raw_path);
    try std.testing.expectEqualDeep(files.Stopped{ .path = "Cafe\u{301}s", .why = .case_variant }, walked.roots[3].rejected);
    // The registry records each rejection in NFC, whatever form the disk holds it in.
    const registry = (try files.build(a, .{ .walk = .{ .roots = &planned, .pruned = &.{}, .excluded = &.{} } }, walked, &.{}, null, text.normalizer, text.folder)).registry;
    try std.testing.expectEqualDeep(@as([]const files.Rejection, &.{
        .{ .path = "Caf\u{e9}s", .reason = .case_variant },
        .{ .path = "Src", .reason = .case_variant },
        .{ .path = "caf\u{e9}/x.src", .reason = .no_kind },
        .{ .path = "lib/SUB", .reason = .case_variant },
    }), registry.rejections);
}

test "a preset path in another Unicode form is the same path, and the registry records every path in NFC" {
    var project = std.testing.tmpDir(.{});
    defer project.cleanup();
    try write(project.dir, "cafe\u{301}/x.src");
    try write(project.dir, "cafe\u{301}/ge\u{301}n/y.src");
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    const a = scratch.allocator();
    // The preset writes its root and its excluded folder in NFD, as the disk holds them.
    var decomposed = stack;
    decomposed.files = &.{.{ .id = "stack.module", .root = "cafe\u{301}", .include = &.{"stack.source"}, .exclude = &.{}, .intents = &.{.read}, .inference_priority = 10 }};
    decomposed.excluded_folders = &.{"cafe\u{301}/ge\u{301}n"};
    const planned = try files.plan(a, &.{decomposed}, &.{}, text.normalizer, text.folder);
    try std.testing.expectEqualStrings("caf\u{e9}", planned.walk.roots[0].path);
    var adapter: @import("adapters/filesystem/project_source.zig").Adapter = .{ .io = std.testing.io, .project_root = project.dir };
    const registry = (try files.build(a, planned, try reader(&adapter).walk(a, planned.walk.roots), &.{decomposed}, null, text.normalizer, text.folder)).registry;
    try std.testing.expectEqual(@as(usize, 1), registry.files.len);
    try std.testing.expectEqualStrings("caf\u{e9}/x.src", registry.files[0].path);
    try std.testing.expectEqualStrings("stack.module", registry.files[0].kind.kind);
    try std.testing.expectEqualStrings("caf\u{e9}/g\u{e9}n", registry.prunes[0].path);
}

test "a kind's root inside another's is checked where the walk meets it, and the walk doesn't open what it stops at" {
    var project = std.testing.tmpDir(.{});
    defer project.cleanup();
    try write(project.dir, "src/loan.src");
    try write(project.dir, "src/Checks/loan.check.src");
    try write(project.dir, "src/Deep/inner/x.src");
    try write(project.dir, "src/flat");
    try write(project.dir, "src/fine/kept.src");
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    const a = scratch.allocator();
    var nested = stack;
    nested.excluded_folders = &.{};
    nested.files = &.{
        stack.files[0],
        .{ .id = "stack.check", .root = "src/checks", .include = &.{"stack.check"}, .exclude = &.{}, .intents = &.{.read}, .inference_priority = 20 },
        .{ .id = "stack.deep", .root = "src/deep/inner", .include = &.{"stack.source"}, .exclude = &.{}, .intents = &.{.read}, .inference_priority = 30 },
        .{ .id = "stack.flat", .root = "src/flat", .include = &.{"stack.source"}, .exclude = &.{}, .intents = &.{.read}, .inference_priority = 40 },
        .{ .id = "stack.fine", .root = "src/fine", .include = &.{"stack.source"}, .exclude = &.{}, .intents = &.{.read}, .inference_priority = 50 },
    };
    const planned = try files.plan(a, &.{nested}, &.{}, text.normalizer, text.folder);
    try std.testing.expectEqual(@as(usize, 1), planned.walk.roots.len);
    var adapter: @import("adapters/filesystem/project_source.zig").Adapter = .{ .io = std.testing.io, .project_root = project.dir };
    const walked = try reader(&adapter).walk(a, planned.walk.roots);
    // Nothing inside a folder the walk stopped at is met.
    for (walked.roots[0].walked.entries) |entry| {
        try std.testing.expect(!std.mem.startsWith(u8, entry.raw_path, "Checks/"));
        try std.testing.expect(!std.mem.startsWith(u8, entry.raw_path, "Deep/"));
    }
    const registry = (try files.build(a, planned, walked, &.{nested}, null, text.normalizer, text.folder)).registry;
    try std.testing.expectEqual(@as(usize, 2), registry.files.len);
    try std.testing.expectEqualStrings("src/fine/kept.src", registry.files[0].path);
    try std.testing.expectEqualStrings("stack.fine", registry.files[0].kind.kind);
    try std.testing.expectEqualStrings("src/loan.src", registry.files[1].path);
    // The same outcomes as a root the walk starts from: a variant at the folder that spells it, and an entry that is no
    // folder.
    try std.testing.expectEqualDeep(@as([]const files.Rejection, &.{
        .{ .path = "src/Checks", .reason = .case_variant },
        .{ .path = "src/Deep", .reason = .case_variant },
        .{ .path = "src/flat", .reason = .not_folder },
    }), registry.rejections);
}

test "entries that are one physical file are each refused, across roots, and the rest are registered" {
    var project = std.testing.tmpDir(.{});
    defer project.cleanup();
    const io = std.testing.io;
    try write(project.dir, "src/loan.src");
    try write(project.dir, "src/kept.src");
    try project.dir.createDirPath(io, "other");
    try project.dir.hardLink("src/loan.src", project.dir, "src/copy.src", io, .{});
    try project.dir.hardLink("src/loan.src", project.dir, "other/loan.src", io, .{});
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    const a = scratch.allocator();
    var two_roots = stack;
    two_roots.files = &.{ stack.files[0], .{ .id = "stack.other", .root = "other", .include = &.{"stack.source"}, .exclude = &.{}, .intents = &.{.read}, .inference_priority = 10 } };
    const planned = try files.plan(a, &.{two_roots}, &.{}, text.normalizer, text.folder);
    var adapter: @import("adapters/filesystem/project_source.zig").Adapter = .{ .io = io, .project_root = project.dir };
    const registry = (try files.build(a, planned, try reader(&adapter).walk(a, planned.walk.roots), &.{two_roots}, null, text.normalizer, text.folder)).registry;
    try std.testing.expectEqual(@as(usize, 1), registry.files.len);
    try std.testing.expectEqualStrings("src/kept.src", registry.files[0].path);
    try std.testing.expectEqualDeep(@as([]const files.Rejection, &.{
        .{ .path = "other/loan.src", .reason = .alias },
        .{ .path = "src/copy.src", .reason = .alias },
        .{ .path = "src/loan.src", .reason = .alias },
    }), registry.rejections);
    // Principle capture's and reference ingestion's validator still refuses the tree.
    var src = try project.dir.openDir(io, "src", .{ .iterate = true });
    defer src.close(io);
    const shared = @import("domain/source_inventory.zig");
    try std.testing.expectError(error.InvalidSourceInventory, shared.validate(a, try inventory.scan(io, a, src, files.limits), files.limits, text.normalizer, text.folder));
}

test "a folder listed to find a root is listed once per walk, and its entries count toward the walk's limits" {
    var project = std.testing.tmpDir(.{ .iterate = true });
    defer project.cleanup();
    try write(project.dir, "a.txt");
    try write(project.dir, "b.txt");
    try write(project.dir, "src/x.src");
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    const a = scratch.allocator();
    // Three entries beside the root are listed to find it, so a walk of two entries stops there.
    var tight: inventory.Walk = .init(std.testing.io, .{ .entries = 2, .depth = 16, .duration_ms = 5000 }, .record);
    try std.testing.expectError(error.SourceEntryLimit, tight.find(a, project.dir, "", "src"));
    // A walk of three lists the folder once and answers every later name from that listing.
    var room: inventory.Walk = .init(std.testing.io, .{ .entries = 3, .depth = 16, .duration_ms = 5000 }, .record);
    try std.testing.expectEqualStrings("src", (try room.find(a, project.dir, "", "SRC")).variant);
    try std.testing.expectEqual(std.Io.File.Kind.directory, (try room.find(a, project.dir, "", "src")).exact.kind);
    try std.testing.expect(try room.find(a, project.dir, "", "lib") == .none);
    try std.testing.expectEqual(@as(usize, 3), room.count);
}

test "the production reader reports a walk over a limit as the walk's result" {
    var project = std.testing.tmpDir(.{});
    defer project.cleanup();
    // One folder deeper than discovery's depth limit.
    var path: std.ArrayList(u8) = .empty;
    defer path.deinit(std.testing.allocator);
    try path.appendSlice(std.testing.allocator, "src");
    for (0..files.limits.depth + 1) |_| try path.appendSlice(std.testing.allocator, "/d");
    try path.appendSlice(std.testing.allocator, "/x.src");
    try write(project.dir, path.items);
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    var adapter: @import("adapters/filesystem/project_source.zig").Adapter = .{ .io = std.testing.io, .project_root = project.dir };
    const walked = try reader(&adapter).walk(scratch.allocator(), &.{.{ .path = "src", .skip = &.{} }});
    try std.testing.expectEqual(files.Limit.depth, walked.limit);
}
