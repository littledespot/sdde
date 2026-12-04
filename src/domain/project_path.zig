//! Project-relative file paths and the selected presets' file kinds: the steps of the path chain that need no filesystem
//! (11-path-validation.md steps 3, 6, 8 and 10 to 13; ADR 0050 Decision 4). A path a placement builds declares its kind
//! and meets that kind alone, so another kind that also matches is no ambiguity; an existing file belongs to the
//! matching kind of highest inference priority, which the safety gate keeps unique (10-toolchain-presets.md §10.8). A
//! name meets a rule after the canonical normalization, under the rule's declared case sensitivity. Discovery owns the
//! filesystem steps: existence, symlinks, and case-fold collisions with existing files.
const std = @import("std");
const toolchain = @import("toolchain.zig");
const naming = @import("naming_rule.zig");
const naming_policy = @import("naming_policy.zig");
const relative = @import("relative_directory_path.zig");
const transforms = @import("name_transform.zig");
const unicode = @import("../ports/unicode_normalizer.zig");

pub const Error = naming_policy.Error;

/// Whether `path`, already in NFC (11-path-validation.md step 2), is a project-relative POSIX path that every target
/// accepts, whatever the host: no leading or trailing `/`, no empty, `.` or `..` segment, no encoded separator or
/// control character, and no Windows reserved device name, disallowed character or trailing dot or space in any segment.
pub fn valid(path: []const u8) bool {
    relative.validate(path) catch return false;
    return true;
}

/// Whether `path` lies under `root`, by whole segments: `src2/a.ts` is not under `src`.
pub fn within(root: []const u8, path: []const u8) bool {
    return path.len > root.len + 1 and std.mem.startsWith(u8, path, root) and path[root.len] == '/';
}

/// Whether `path` is one of the engine's roots or lies under one, in any letter case, where no project operation goes
/// (11-path-validation.md step 6): a case-insensitive target holds `Specs/x` inside `specs`. Both sides compare by
/// their case-fold key. The caller supplies the engine's roots.
pub fn locked(allocator: std.mem.Allocator, roots: []const []const u8, path: []const u8, normalizer: unicode.Normalizer, folder: unicode.CaseFolder) Error!bool {
    const key = try naming_policy.normalize(allocator, path, false, normalizer, folder);
    defer allocator.free(key);
    for (roots) |root| {
        const root_key = try naming_policy.normalize(allocator, root, false, normalizer, folder);
        defer allocator.free(root_key);
        if (relative.contains(root_key, key)) return true;
    }
    return false;
}

fn basename(path: []const u8) []const u8 {
    return if (std.mem.lastIndexOfScalar(u8, path, '/')) |slash| path[slash + 1 ..] else path;
}

/// The file kind a path belongs to, by policy and kind ID.
pub const Located = struct { policy: []const u8, kind: []const u8 };
pub const Classification = union(enum) { kind: Located, unclassified, locked };

/// The kind an existing file belongs to: of the selected kinds it is a file of, the one of highest inference priority.
/// The safety gate keeps that kind unique; a tie it could not see, such as one root spelled in two Unicode forms, fails
/// rather than resolving by list order. The caller has checked `valid(path)`.
pub fn classify(allocator: std.mem.Allocator, policies: []const toolchain.PolicyContract, roots: []const []const u8, path: []const u8, normalizer: unicode.Normalizer, folder: unicode.CaseFolder) Error!Classification {
    if (try locked(allocator, roots, path, normalizer, folder)) return .locked;
    var found: ?Located = null;
    var highest: u16 = 0;
    var tied = false;
    for (policies) |policy| for (policy.files) |kind| {
        if (found != null and kind.inference_priority < highest) continue;
        if (!try belongs(allocator, policies, kind, path, normalizer, folder)) continue;
        if (found != null and kind.inference_priority == highest) {
            tied = true;
            continue;
        }
        found = .{ .policy = policy.id, .kind = kind.id };
        highest = kind.inference_priority;
        tied = false;
    };
    if (tied) return error.InvalidNamingPolicy;
    return if (found) |located| .{ .kind = located } else .unclassified;
}

/// Whether `path` is a file of `kind`: under its root, with a basename that meets one of the kind's include rules and
/// none of its exclude rules. The rules are the selection's; an unresolved reference means the toolchain never passed
/// the safety gate.
pub fn belongs(allocator: std.mem.Allocator, policies: []const toolchain.PolicyContract, kind: toolchain.FileKind, path: []const u8, normalizer: unicode.Normalizer, folder: unicode.CaseFolder) Error!bool {
    const root = try naming_policy.normalizeNfc(allocator, kind.root, normalizer);
    defer allocator.free(root);
    if (!within(root, path)) return false;
    const name = basename(path);
    if (!try meetsAny(allocator, policies, kind.include, name, normalizer, folder)) return false;
    return !try meetsAny(allocator, policies, kind.exclude, name, normalizer, folder);
}

fn meetsAny(allocator: std.mem.Allocator, policies: []const toolchain.PolicyContract, ids: []const []const u8, name: []const u8, normalizer: unicode.Normalizer, folder: unicode.CaseFolder) Error!bool {
    for (ids) |id| {
        const rule = findRule(policies, id) orelse return error.InvalidNamingPolicy;
        const value = try naming_policy.normalize(allocator, rule.value, rule.case_sensitive, normalizer, folder);
        defer allocator.free(value);
        const subject = try naming_policy.normalize(allocator, name, rule.case_sensitive, normalizer, folder);
        defer allocator.free(subject);
        var normalized = rule;
        normalized.value = value;
        if (naming.matches(normalized, subject)) return true;
    }
    return false;
}

fn findRule(policies: []const toolchain.PolicyContract, id: []const u8) ?naming.Rule {
    for (policies) |policy| for (policy.naming) |rule| if (std.mem.eql(u8, rule.id.bytes, id)) return rule;
    return null;
}

fn findKind(policies: []const toolchain.PolicyContract, id: []const u8) ?toolchain.FileKind {
    for (policies) |policy| for (policy.files) |kind| if (std.mem.eql(u8, kind.id, id)) return kind;
    return null;
}

/// Why a placement makes no candidate from a name source.
pub const Rejection = enum {
    /// The transform makes no stem of the name source.
    unnamed,
    /// The built path is not one every target accepts.
    invalid_path,
    /// The built path is in one of the engine's roots.
    locked,
    /// The built path is not a file of the kind the placement declares.
    outside_kind,
};
pub const Candidate = union(enum) { path: []const u8, rejected: Rejection };

/// The path a placement builds from a name source, `<directory>/<prefix><stem><suffix>` in NFC, checked through the
/// same steps as an existing path: valid on every target, outside the engine's roots, and a file of the kind the
/// placement declares. The caller owns the path.
pub fn candidate(allocator: std.mem.Allocator, policies: []const toolchain.PolicyContract, roots: []const []const u8, placement: toolchain.Placement, name_source: []const u8, normalizer: unicode.Normalizer, folder: unicode.CaseFolder, classifier: unicode.LexicalClassifier) Error!Candidate {
    const kind = findKind(policies, placement.kind) orelse return error.InvalidNamingPolicy;
    const stem = try transforms.apply(allocator, placement.transform, name_source, classifier) orelse return .{ .rejected = .unnamed };
    defer allocator.free(stem);
    const built = try std.fmt.allocPrint(allocator, "{s}/{s}{s}{s}", .{ placement.directory, placement.prefix, stem, placement.suffix });
    defer allocator.free(built);
    const path = try naming_policy.normalizeNfc(allocator, built, normalizer);
    errdefer allocator.free(path);
    const rejection: ?Rejection = if (!valid(path))
        .invalid_path
    else if (try locked(allocator, roots, path, normalizer, folder))
        .locked
    else if (!try belongs(allocator, policies, kind, path, normalizer, folder))
        .outside_kind
    else
        null;
    if (rejection) |reason| {
        allocator.free(path);
        return .{ .rejected = reason };
    }
    return .{ .path = path };
}

fn testRule(comptime id: []const u8, kind: naming.Kind, comptime value: []const u8, case_sensitive: bool) naming.Rule {
    return .{ .id = .{ .bytes = id }, .kind = kind, .value = value, .case_sensitive = case_sensitive };
}

/// A stack the engine knows nothing of: modules under `lib` but for generated ones, tests beside them that outrank
/// modules, and documents whose extension matches in any case.
const stack: toolchain.PolicyContract = .{
    .id = "stack@1.0.0",
    .naming = &.{
        testRule("stack.source", .extension, ".src", true),
        testRule("stack.test", .glob, "*.spec.src", true),
        testRule("stack.generated", .glob, "*.gen.src", true),
        testRule("stack.doc", .extension, ".MD", false),
    },
    .files = &.{
        .{ .id = "stack.module", .root = "lib", .include = &.{"stack.source"}, .exclude = &.{"stack.generated"}, .intents = &.{ .read, .create, .update }, .inference_priority = 10 },
        .{ .id = "stack.unit-test", .root = "lib", .include = &.{"stack.test"}, .exclude = &.{}, .intents = &.{ .read, .create, .update }, .inference_priority = 20 },
        .{ .id = "stack.doc", .root = "docs", .include = &.{"stack.doc"}, .exclude = &.{}, .intents = &.{.read}, .inference_priority = 10 },
    },
    .placements = &.{
        .{ .id = "stack.new-module", .kind = "stack.module", .directory = "lib", .transform = .kebab_case_v1, .prefix = "", .suffix = ".src" },
        .{ .id = "stack.new-test", .kind = "stack.unit-test", .directory = "lib", .transform = .kebab_case_v1, .prefix = "", .suffix = ".spec.src" },
        // A placement whose suffix makes no file of the kind it declares.
        .{ .id = "stack.misplaced", .kind = "stack.unit-test", .directory = "lib", .transform = .kebab_case_v1, .prefix = "", .suffix = ".src" },
        .{ .id = "stack.engine", .kind = "stack.module", .directory = "lib/engine", .transform = .kebab_case_v1, .prefix = "", .suffix = ".src" },
    },
    .commands = &.{},
};
const engine_roots = [_][]const u8{ ".engine", "lib/engine" };

fn identityNfc(allocator: std.mem.Allocator, input: []const u8, _: usize) unicode.Error![]u8 {
    return allocator.dupe(u8, input);
}
fn asciiFold(allocator: std.mem.Allocator, input: []const u8, _: usize) unicode.Error![]u8 {
    return std.ascii.allocLowerString(allocator, input);
}
fn noBoundary(_: u21) bool {
    return false;
}
const test_normalizer: unicode.Normalizer = .{ .normalize_fn = identityNfc };
const test_folder: unicode.CaseFolder = .{ .fold_fn = asciiFold };
const test_classifier: unicode.LexicalClassifier = .{ .boundary_fn = noBoundary };

test "a valid path normalizes to itself, and the portable rules reject a path on every host" {
    for ([_][]const u8{ "lib/loan.src", "lib/nested/deep/loan.spec.src", "a" }) |path| {
        try std.testing.expect(valid(path));
        const normalized = try relative.normalize(std.testing.allocator, path);
        defer std.testing.allocator.free(normalized);
        try std.testing.expectEqualStrings(path, normalized);
    }
    for ([_][]const u8{ "", "/lib/a.src", "lib/a.src/", "lib//a.src", "lib/./a.src", "lib/../a.src", "lib\\a.src", "lib/con.src", "lib/CON", "lib/a.src.", "lib/a.src ", "lib/a:b.src", "lib/a%2fb.src", "lib/a\x01.src" }) |path| {
        try std.testing.expect(!valid(path));
    }
}

test "containment is by whole segments, and an engine root holds no project file" {
    try std.testing.expect(within("lib", "lib/a.src"));
    try std.testing.expect(within("lib", "lib/nested/a.src"));
    try std.testing.expect(!within("lib", "lib2/a.src"));
    try std.testing.expect(!within("lib", "lib"));
    try std.testing.expect(!within("lib/nested", "lib/a.src"));
    const a = std.testing.allocator;
    try std.testing.expect(try locked(a, &engine_roots, ".engine", test_normalizer, test_folder));
    try std.testing.expect(try locked(a, &engine_roots, "lib/engine/a.src", test_normalizer, test_folder));
    try std.testing.expect(try locked(a, &engine_roots, "LIB/Engine/a.src", test_normalizer, test_folder));
    try std.testing.expect(try locked(a, &engine_roots, ".ENGINE/x", test_normalizer, test_folder));
    try std.testing.expect(!try locked(a, &engine_roots, "lib/engines/a.src", test_normalizer, test_folder));
}

test "an existing file belongs to the matching kind of highest priority, under each rule's case sensitivity" {
    const policies = [_]toolchain.PolicyContract{stack};
    const of = struct {
        fn kind(path: []const u8) !Classification {
            return classify(std.testing.allocator, &policies, &engine_roots, path, test_normalizer, test_folder);
        }
    };
    try std.testing.expectEqualStrings("stack.module", (try of.kind("lib/loan.src")).kind.kind);
    // A test file matches the module kind too; the test kind outranks it.
    try std.testing.expectEqualStrings("stack.unit-test", (try of.kind("lib/loan.spec.src")).kind.kind);
    // An extension declared case-insensitive matches in any case; a case-sensitive one doesn't.
    try std.testing.expectEqualStrings("stack.doc", (try of.kind("docs/guide.md")).kind.kind);
    try std.testing.expect(try of.kind("lib/loan.SRC") == .unclassified);
    // Excluded, outside every root, or a name no kind includes.
    try std.testing.expect(try of.kind("lib/loan.gen.src") == .unclassified);
    try std.testing.expect(try of.kind("other/loan.src") == .unclassified);
    try std.testing.expect(try of.kind("lib2/loan.src") == .unclassified);
    // In an engine root, whatever kind would match.
    try std.testing.expect(try of.kind("lib/engine/loan.src") == .locked);
    // Two matching kinds of one priority, which the safety gate would refuse, never resolve by list order.
    var tied = stack;
    tied.files = &.{ stack.files[0], .{ .id = "stack.other", .root = "lib", .include = &.{"stack.source"}, .exclude = &.{}, .intents = &.{.read}, .inference_priority = 10 } };
    try std.testing.expectError(error.InvalidNamingPolicy, classify(std.testing.allocator, &.{tied}, &engine_roots, "lib/loan.src", test_normalizer, test_folder));
    // A tie below a higher matching kind is no tie: the higher kind takes the file.
    tied.files = &.{ stack.files[0], .{ .id = "stack.other", .root = "lib", .include = &.{"stack.source"}, .exclude = &.{}, .intents = &.{.read}, .inference_priority = 10 }, .{ .id = "stack.high", .root = "lib", .include = &.{"stack.source"}, .exclude = &.{}, .intents = &.{.read}, .inference_priority = 30 } };
    try std.testing.expectEqualStrings("stack.high", (try classify(std.testing.allocator, &.{tied}, &engine_roots, "lib/loan.src", test_normalizer, test_folder)).kind.kind);
}

test "a candidate a placement builds meets the kind it declares through the same steps as an existing path" {
    const a = std.testing.allocator;
    const policies = [_]toolchain.PolicyContract{stack};
    const build = struct {
        fn path(placement: toolchain.Placement, source: []const u8) !Candidate {
            return candidate(std.testing.allocator, &policies, &engine_roots, placement, source, test_normalizer, test_folder, test_classifier);
        }
    };
    const module = try build.path(stack.placements[0], "Loan renewal");
    defer if (module == .path) a.free(module.path);
    try std.testing.expectEqualStrings("lib/loan-renewal.src", module.path);
    try std.testing.expectEqualStrings("stack.module", (try classify(a, &policies, &engine_roots, module.path, test_normalizer, test_folder)).kind.kind);
    // A test file meets the module kind too; it declares the test kind, so that is no ambiguity.
    const test_file = try build.path(stack.placements[1], "LoanRenewal");
    defer if (test_file == .path) a.free(test_file.path);
    try std.testing.expectEqualStrings("lib/loan-renewal.spec.src", test_file.path);
    try std.testing.expectEqualStrings("stack.unit-test", (try classify(a, &policies, &engine_roots, test_file.path, test_normalizer, test_folder)).kind.kind);
    // A prefix goes before the stem.
    const prefixed = try build.path(.{ .id = "stack.prefixed", .kind = "stack.unit-test", .directory = "lib", .transform = .kebab_case_v1, .prefix = "t_", .suffix = ".spec.src" }, "Loan");
    defer if (prefixed == .path) a.free(prefixed.path);
    try std.testing.expectEqualStrings("lib/t_loan.spec.src", prefixed.path);
    // No stem from the name source, a path no target accepts, one in an engine root, and one not of its declared kind.
    try std.testing.expectEqual(Rejection.unnamed, (try build.path(stack.placements[0], "Caf\u{00E9}")).rejected);
    try std.testing.expectEqual(Rejection.invalid_path, (try build.path(.{ .id = "r", .kind = "stack.module", .directory = "lib", .transform = .kebab_case_v1, .prefix = "", .suffix = "." }, "Loan")).rejected);
    try std.testing.expectEqual(Rejection.locked, (try build.path(stack.placements[3], "Loan")).rejected);
    try std.testing.expectEqual(Rejection.outside_kind, (try build.path(stack.placements[2], "Loan")).rejected);
    // A placement for a kind the selection lacks never passed the safety gate.
    try std.testing.expectError(error.InvalidNamingPolicy, build.path(.{ .id = "x", .kind = "absent", .directory = "lib", .transform = .kebab_case_v1, .prefix = "", .suffix = ".src" }, "Loan"));
}
