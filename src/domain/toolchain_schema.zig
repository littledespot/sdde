const std = @import("std");
const toolchain = @import("toolchain.zig");
const naming = @import("naming_rule.zig");
const stack = @import("toolchain_stack.zig");
const transforms = @import("name_transform.zig");

/// The project layer: exactly `schema` and `presets`. It names no rule of its own (ADR 0051).
pub fn parseProject(allocator: std.mem.Allocator, document: toolchain.RawDocument) toolchain.Error!toolchain.Project {
    const map = mapping(document.root) orelse return error.InvalidToolchain;
    if (map.len != 2 or !scalarEquals(field(map, "schema"), toolchain.project_schema)) return error.InvalidToolchain;
    return .{ .presets = try refList(allocator, field(map, "presets"), toolchain.max_refs, packageRefValid) };
}

pub fn parseRegistry(allocator: std.mem.Allocator, documents: []const toolchain.RawDocument) toolchain.Error!toolchain.Registry {
    if (documents.len > toolchain.max_presets) return error.InvalidToolchain;
    const presets = allocator.alloc(toolchain.Preset, documents.len) catch return error.InvalidToolchain;
    for (documents, presets) |document, *preset| {
        const map = mapping(document.root) orelse return error.InvalidToolchain;
        if (map.len != 9 or !scalarEquals(field(map, "schema"), toolchain.preset_schema)) return error.InvalidToolchain;
        const package = scalar(field(map, "package")) orelse return error.InvalidToolchain;
        if (!packageRefValid(package)) return error.InvalidToolchain;
        const split = std.mem.lastIndexOfScalar(u8, package, '@') orelse return error.InvalidToolchain;
        preset.* = .{
            .package = package,
            .package_id = package[0..split],
            .layer = std.meta.stringToEnum(toolchain.Layer, scalar(field(map, "layer")) orelse return error.InvalidToolchain) orelse return error.InvalidToolchain,
            .extends = try refList(allocator, field(map, "extends"), toolchain.max_refs, packageRefValid),
            .naming = try namingList(allocator, field(map, "naming")),
            .files = try fileKinds(allocator, field(map, "files")),
            .placements = try placementList(allocator, field(map, "placements")),
            .commands = try commandList(allocator, field(map, "commands")),
            .excluded_folders = try scalarList(allocator, field(map, "excludedFolders"), stack.max_entries),
        };
        try stack.validatePolicy(preset.policy());
    }
    std.mem.sort(toolchain.Preset, presets, {}, lessPreset);
    for (presets, 0..) |preset, index| {
        if (index != 0 and std.mem.eql(u8, presets[index - 1].package, preset.package)) return error.InvalidToolchain;
    }
    return .{ .presets = presets };
}

pub fn lessPreset(_: void, left: toolchain.Preset, right: toolchain.Preset) bool {
    const layer = @intFromEnum(left.layer) < @intFromEnum(right.layer);
    return if (left.layer != right.layer) layer else std.mem.order(u8, left.package, right.package) == .lt;
}

fn mapping(node: *const toolchain.RawNode) ?[]const toolchain.Pair {
    return switch (node.*) {
        .mapping => |value| value,
        else => null,
    };
}

fn scalar(node: ?*const toolchain.RawNode) ?[]const u8 {
    const present = node orelse return null;
    return switch (present.*) {
        .scalar => |value| value,
        else => null,
    };
}

fn scalarEquals(node: ?*const toolchain.RawNode, expected: []const u8) bool {
    return if (scalar(node)) |actual| std.mem.eql(u8, actual, expected) else false;
}

fn field(map: []const toolchain.Pair, name: []const u8) ?*const toolchain.RawNode {
    for (map) |pair| {
        const key = scalar(pair.key) orelse return null;
        if (std.mem.eql(u8, key, name)) return pair.value;
    }
    return null;
}

fn refList(
    allocator: std.mem.Allocator,
    node: ?*const toolchain.RawNode,
    maximum: usize,
    validator: *const fn ([]const u8) bool,
) toolchain.Error![]const []const u8 {
    const present = node orelse return error.InvalidToolchain;
    const values = switch (present.*) {
        .sequence => |items| items,
        else => return error.InvalidToolchain,
    };
    if (values.len > maximum) return error.InvalidToolchain;
    const result = allocator.alloc([]const u8, values.len) catch return error.InvalidToolchain;
    for (values, result, 0..) |item, *destination, index| {
        destination.* = scalar(item) orelse return error.InvalidToolchain;
        if (!validator(destination.*)) return error.InvalidToolchain;
        for (result[0..index]) |prior| if (std.mem.eql(u8, prior, destination.*)) return error.InvalidToolchain;
    }
    return result;
}

/// A preset's naming rules: a sequence of exactly `{id, kind, value, case}` mappings, where `case` is `sensitive` or
/// `insensitive`. A preset names its stack's files only, so `reserved`, which names the engine's own, is not a kind a
/// preset may declare. Each preset's rules are validated here, selected or not, so whether the installed registry is
/// valid never depends on what a project selects; the safety gate checks the selected set as a whole.
fn namingList(allocator: std.mem.Allocator, node: ?*const toolchain.RawNode) toolchain.Error![]const naming.Rule {
    const present = node orelse return error.InvalidToolchain;
    const items = switch (present.*) {
        .sequence => |values| values,
        else => return error.InvalidToolchain,
    };
    if (items.len > naming.max_rules) return error.InvalidToolchain;
    const rules = allocator.alloc(naming.Rule, items.len) catch return error.InvalidToolchain;
    for (items, rules) |item, *rule| {
        const map = mapping(item) orelse return error.InvalidToolchain;
        if (map.len != 4) return error.InvalidToolchain;
        const kind = std.meta.stringToEnum(PresetKind, scalar(field(map, "kind")) orelse return error.InvalidToolchain) orelse return error.InvalidToolchain;
        const case = std.meta.stringToEnum(Case, scalar(field(map, "case")) orelse return error.InvalidToolchain) orelse return error.InvalidToolchain;
        rule.* = .{
            .id = .{ .bytes = scalar(field(map, "id")) orelse return error.InvalidToolchain },
            .kind = switch (kind) {
                inline else => |tag| @field(naming.Kind, @tagName(tag)),
            },
            .value = scalar(field(map, "value")) orelse return error.InvalidToolchain,
            .case_sensitive = case == .sensitive,
        };
    }
    naming.validate(rules) catch return error.InvalidToolchain;
    return rules;
}

/// The naming kinds a preset may declare: every kind but `reserved`.
const PresetKind = enum { extension, exact, glob, manifest };

/// A preset's file kinds: exactly `{id, root, include, exclude, intents, inferencePriority}`, the include and exclude
/// lists naming rules by ID and the priority a YAML integer the engine's priority type holds.
fn fileKinds(allocator: std.mem.Allocator, node: ?*const toolchain.RawNode) toolchain.Error![]const toolchain.FileKind {
    const items = try sequenceOf(node, stack.max_entries);
    const kinds = allocator.alloc(toolchain.FileKind, items.len) catch return error.InvalidToolchain;
    for (items, kinds) |item, *kind| {
        const map = try exactly(item, &.{ "id", "root", "include", "exclude", "intents", "inferencePriority" });
        kind.* = .{
            .id = scalar(field(map, "id")) orelse return error.InvalidToolchain,
            .root = scalar(field(map, "root")) orelse return error.InvalidToolchain,
            .include = try scalarList(allocator, field(map, "include"), stack.max_entries),
            .exclude = try scalarList(allocator, field(map, "exclude"), stack.max_entries),
            .intents = try enumList(toolchain.Intent, allocator, field(map, "intents")),
            .inference_priority = try integer(u16, field(map, "inferencePriority")),
        };
    }
    return kinds;
}

fn integer(comptime T: type, node: ?*const toolchain.RawNode) toolchain.Error!T {
    const present = node orelse return error.InvalidToolchain;
    return switch (present.*) {
        .integer => |value| std.math.cast(T, value) orelse error.InvalidToolchain,
        else => error.InvalidToolchain,
    };
}

/// A preset's placements: exactly `{id, kind, directory, transform, prefix, suffix}`, the transform one of the
/// engine's by its versioned ID.
fn placementList(allocator: std.mem.Allocator, node: ?*const toolchain.RawNode) toolchain.Error![]const toolchain.Placement {
    const items = try sequenceOf(node, stack.max_entries);
    const placements = allocator.alloc(toolchain.Placement, items.len) catch return error.InvalidToolchain;
    for (items, placements) |item, *placement| {
        const map = try exactly(item, &.{ "id", "kind", "directory", "transform", "prefix", "suffix" });
        placement.* = .{
            .id = scalar(field(map, "id")) orelse return error.InvalidToolchain,
            .kind = scalar(field(map, "kind")) orelse return error.InvalidToolchain,
            .directory = scalar(field(map, "directory")) orelse return error.InvalidToolchain,
            .transform = transforms.Transform.parse(scalar(field(map, "transform")) orelse return error.InvalidToolchain) orelse return error.InvalidToolchain,
            .prefix = scalar(field(map, "prefix")) orelse return error.InvalidToolchain,
            .suffix = scalar(field(map, "suffix")) orelse return error.InvalidToolchain,
        };
    }
    return placements;
}

/// A preset's commands: exactly `{id, role, argv, mutability}`, the role one of the engine's fixed roles and the
/// mutability one of §10.4's.
fn commandList(allocator: std.mem.Allocator, node: ?*const toolchain.RawNode) toolchain.Error![]const toolchain.Command {
    const items = try sequenceOf(node, stack.max_entries);
    const commands = allocator.alloc(toolchain.Command, items.len) catch return error.InvalidToolchain;
    for (items, commands) |item, *command| {
        const map = try exactly(item, &.{ "id", "role", "argv", "mutability" });
        command.* = .{
            .id = scalar(field(map, "id")) orelse return error.InvalidToolchain,
            .role = std.meta.stringToEnum(toolchain.CommandRole, scalar(field(map, "role")) orelse return error.InvalidToolchain) orelse return error.InvalidToolchain,
            .argv = try scalarList(allocator, field(map, "argv"), stack.max_arguments),
            .mutability = std.meta.stringToEnum(toolchain.Mutability, scalar(field(map, "mutability")) orelse return error.InvalidToolchain) orelse return error.InvalidToolchain,
        };
    }
    return commands;
}

fn sequenceOf(node: ?*const toolchain.RawNode, maximum: usize) toolchain.Error![]const *const toolchain.RawNode {
    const present = node orelse return error.InvalidToolchain;
    const items = switch (present.*) {
        .sequence => |values| values,
        else => return error.InvalidToolchain,
    };
    if (items.len > maximum) return error.InvalidToolchain;
    return items;
}

/// A mapping with exactly the named keys, each once.
fn exactly(node: *const toolchain.RawNode, comptime names: []const []const u8) toolchain.Error![]const toolchain.Pair {
    const map = mapping(node) orelse return error.InvalidToolchain;
    if (map.len != names.len) return error.InvalidToolchain;
    inline for (names) |name| if (field(map, name) == null) return error.InvalidToolchain;
    return map;
}

fn scalarList(allocator: std.mem.Allocator, node: ?*const toolchain.RawNode, maximum: usize) toolchain.Error![]const []const u8 {
    const items = try sequenceOf(node, maximum);
    const values = allocator.alloc([]const u8, items.len) catch return error.InvalidToolchain;
    for (items, values) |item, *value| value.* = scalar(item) orelse return error.InvalidToolchain;
    return values;
}

fn enumList(comptime T: type, allocator: std.mem.Allocator, node: ?*const toolchain.RawNode) toolchain.Error![]const T {
    const items = try sequenceOf(node, @typeInfo(T).@"enum".fields.len);
    const values = allocator.alloc(T, items.len) catch return error.InvalidToolchain;
    for (items, values) |item, *value| value.* = std.meta.stringToEnum(T, scalar(item) orelse return error.InvalidToolchain) orelse return error.InvalidToolchain;
    return values;
}
/// Whether a rule's value matches with or without case folding.
const Case = enum { sensitive, insensitive };

fn packageRefValid(reference: []const u8) bool {
    const split = std.mem.lastIndexOfScalar(u8, reference, '@') orelse return false;
    return idValid(reference[0..split]) and semverValid(reference[split + 1 ..]);
}

fn idValid(id: []const u8) bool {
    if (id.len == 0 or !std.ascii.isLower(id[0])) return false;
    var separator = false;
    for (id) |byte| if (std.ascii.isLower(byte) or std.ascii.isDigit(byte)) {
        separator = false;
    } else if (byte == '.' or byte == '-') {
        if (separator) return false;
        separator = true;
    } else return false;
    return !separator;
}

fn semverValid(version: []const u8) bool {
    var parts = std.mem.splitScalar(u8, version, '.');
    var count: usize = 0;
    while (parts.next()) |part| {
        count += 1;
        if (part.len == 0 or (part.len > 1 and part[0] == '0')) return false;
        for (part) |byte| if (!std.ascii.isDigit(byte)) return false;
    }
    return count == 3;
}

test "closed references reject ranges latest and leading zero versions" {
    try std.testing.expect(packageRefValid("zig@0.16.0"));
    try std.testing.expect(!packageRefValid("zig@latest"));
    try std.testing.expect(!packageRefValid("zig@^0.16.0"));
    try std.testing.expect(!packageRefValid("zig@00.16.0"));
}
