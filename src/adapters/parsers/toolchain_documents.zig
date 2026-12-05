const std = @import("std");
const syntax = @import("bounded_yaml_syntax");
const toolchain = @import("../../domain/toolchain.zig");
const toolchain_schema = @import("../../domain/toolchain_schema.zig");
const parser_port = @import("../../ports/toolchain_document_parser.zig");
pub const Adapter = struct {
    pub fn parser(self: *Adapter) parser_port.Parser {
        return .{ .context = self, .parse_fn = parse };
    }
    fn parse(_: *anyopaque, allocator: std.mem.Allocator, captures: []const toolchain.Capture) parser_port.Error![]const toolchain.RawDocument {
        const result = allocator.alloc(toolchain.RawDocument, captures.len) catch return error.InvalidToolchainDocument;
        for (captures, result) |capture, *document| {
            var diagnostic: syntax.Diagnostic = .{};
            var loaded = syntax.parse(allocator, capture.bytes, .{
                .max_input_bytes = toolchain.max_document_bytes,
                .max_event_count = toolchain.max_yaml_events,
                .max_token_count = toolchain.max_yaml_tokens,
                .max_nesting_depth = toolchain.max_yaml_nesting_depth,
                .max_scalar_bytes = toolchain.max_yaml_scalar_bytes,
            }, &diagnostic) catch return error.InvalidToolchainDocument;
            defer loaded.deinit();
            document.* = .{ .name = capture.name, .root = convert(allocator, loaded.root) catch return error.InvalidToolchainDocument };
        }
        return result;
    }
};
fn convert(allocator: std.mem.Allocator, source: *const syntax.Node) toolchain.Error!*toolchain.RawNode {
    const destination = allocator.create(toolchain.RawNode) catch return error.InvalidToolchain;
    destination.* = switch (source.*) {
        .scalar => |value| .{ .scalar = allocator.dupe(u8, value.value) catch return error.InvalidToolchain },
        .int_value => |value| .{ .integer = value.value },
        .sequence => |sequence| blk: {
            const items = allocator.alloc(*const toolchain.RawNode, sequence.items.len) catch return error.InvalidToolchain;
            for (sequence.items, items) |item, *converted| converted.* = try convert(allocator, item);
            break :blk .{ .sequence = items };
        },
        .mapping => |mapping| blk: {
            const pairs = allocator.alloc(toolchain.Pair, mapping.pairs.len) catch return error.InvalidToolchain;
            for (mapping.pairs, pairs) |pair, *converted| converted.* = .{ .key = try convert(allocator, pair.key), .value = try convert(allocator, pair.value) };
            break :blk .{ .mapping = pairs };
        },
        else => return error.InvalidToolchain,
    };
    return destination;
}

test "parses the closed project and preset YAML shapes" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    var adapter: Adapter = .{};
    const captures = [_]toolchain.Capture{
        .{ .name = toolchain.project_filename, .bytes = "schema: project-toolchain/v2\npresets: [app@1.0.0]\n" },
        .{ .name = "app.toolchain-preset.yaml", .bytes = "schema: toolchain-preset/v4\npackage: app@1.0.0\nlayer: framework\nextends: []\nfiles: []\nplacements: []\ncommands: []\nexcludedFolders: [src/generated, Vendor]\nnaming: []\n" },
    };
    const documents = try adapter.parser().parse(arena.allocator(), &captures);
    const project = try toolchain_schema.parseProject(arena.allocator(), documents[0]);
    const registry = try toolchain_schema.parseRegistry(arena.allocator(), documents[1..]);
    try std.testing.expectEqualStrings("app@1.0.0", project.presets[0]);
    try std.testing.expectEqualStrings("app@1.0.0", registry.presets[0].package);
    try std.testing.expectEqual(@as(usize, 0), registry.presets[0].naming.len);
    // The excluded folders arrive as written, in order; matching them is discovery's.
    try std.testing.expectEqual(@as(usize, 2), registry.presets[0].excluded_folders.len);
    try std.testing.expectEqualStrings("src/generated", registry.presets[0].excluded_folders[0]);
    try std.testing.expectEqualStrings("Vendor", registry.presets[0].excluded_folders[1]);
}

test "a preset's excluded folders are a required list of portable paths, in the current version only" {
    const base = "package: app@1.0.0\nlayer: framework\nextends: []\nfiles: []\nplacements: []\ncommands: []\nnaming: []\n";
    for ([_][]const u8{
        // The earlier version, with or without the list: no document is upgraded.
        "schema: toolchain-preset/v3\n" ++ base,
        "schema: toolchain-preset/v3\n" ++ base ++ "excludedFolders: []\n",
        // The current version without the list, with the list as a scalar, or with a path no target accepts.
        "schema: toolchain-preset/v4\n" ++ base,
        "schema: toolchain-preset/v4\n" ++ base ++ "excludedFolders: generated\n",
        "schema: toolchain-preset/v4\n" ++ base ++ "excludedFolders: [../outside]\n",
        "schema: toolchain-preset/v4\n" ++ base ++ "excludedFolders: [/generated]\n",
        // An unknown field beside it.
        "schema: toolchain-preset/v4\n" ++ base ++ "excludedFolders: []\nprotection: []\n",
    }) |bytes| {
        var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
        defer arena.deinit();
        const a = arena.allocator();
        var adapter: Adapter = .{};
        const captures = [_]toolchain.Capture{.{ .name = "app.toolchain-preset.yaml", .bytes = bytes }};
        try std.testing.expectError(error.InvalidToolchain, toolchain_schema.parseRegistry(a, try adapter.parser().parse(a, &captures)));
    }
}

/// A preset document with the given naming list, as YAML.
fn presetWith(allocator: std.mem.Allocator, naming: []const u8) ![]const u8 {
    return std.fmt.allocPrint(allocator, "schema: toolchain-preset/v4\npackage: stack@1.0.0\nlayer: language\nextends: []\nfiles: []\nplacements: []\ncommands: []\nexcludedFolders: []\nnaming:\n{s}", .{naming});
}

test "a preset declares its stack's naming rules, so two unrelated stacks need no engine change" {
    // Two stacks the engine knows nothing of, each described by its preset alone.
    for ([_]struct { []const u8, []const u8, toolchain_naming_kind }{
        .{ "  - {id: py.source, kind: extension, value: .py, case: sensitive}\n  - {id: py.manifest, kind: manifest, value: pyproject.toml, case: sensitive}\n", "pyproject.toml", .manifest },
        .{ "  - id: go.source\n    kind: extension\n    value: .go\n    case: sensitive\n  - id: go.manifest\n    kind: manifest\n    value: go.mod\n    case: insensitive\n", "go.mod", .manifest },
    }) |stack| {
        var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
        defer arena.deinit();
        const a = arena.allocator();
        var adapter: Adapter = .{};
        const captures = [_]toolchain.Capture{.{ .name = "stack.toolchain-preset.yaml", .bytes = try presetWith(a, stack[0]) }};
        const registry = try toolchain_schema.parseRegistry(a, try adapter.parser().parse(a, &captures));
        const rules = registry.presets[0].naming;
        try std.testing.expectEqual(@as(usize, 2), rules.len);
        try std.testing.expectEqual(@import("../../domain/naming_rule.zig").Kind.extension, rules[0].kind);
        try std.testing.expectEqual(stack[2], rules[1].kind);
        try std.testing.expectEqualStrings(stack[1], rules[1].value);
        try std.testing.expect(rules[0].case_sensitive);
        // `case: insensitive` is the Go manifest's.
        try std.testing.expectEqual(!std.mem.eql(u8, stack[1], "go.mod"), rules[1].case_sensitive);
    }
}

const toolchain_naming_kind = @import("../../domain/naming_rule.zig").Kind;

test "a preset's naming list is closed: no reserved name, unknown field, missing field or loose flag" {
    for ([_][]const u8{
        // `reserved` names the engine's own files; a preset may not declare one.
        "  - {id: x.reserved, kind: reserved, value: toolchain.yaml, case: sensitive}\n",
        // An unknown field, a missing field, an unknown kind and a case that is neither choice.
        "  - {id: x.source, kind: extension, value: .x, case: sensitive, extra: x}\n",
        "  - {id: x.source, kind: extension, value: .x}\n",
        "  - {id: x.source, kind: module, value: .x, case: sensitive}\n",
        "  - {id: x.source, kind: extension, value: .x, case: maybe}\n",
        // A well-shaped rule the lexical contract refuses: an extension without its dot.
        "  - {id: x.source, kind: extension, value: x, case: sensitive}\n",
        // A rule that is not a mapping, and a naming value that is not a list.
        "  - x.source\n",
    }) |naming| {
        var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
        defer arena.deinit();
        const a = arena.allocator();
        var adapter: Adapter = .{};
        const captures = [_]toolchain.Capture{.{ .name = "stack.toolchain-preset.yaml", .bytes = try presetWith(a, naming) }};
        try std.testing.expectError(error.InvalidToolchain, toolchain_schema.parseRegistry(a, try adapter.parser().parse(a, &captures)));
    }
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    var adapter: Adapter = .{};
    const scalar_naming = [_]toolchain.Capture{.{ .name = "stack.toolchain-preset.yaml", .bytes = "schema: toolchain-preset/v4\npackage: stack@1.0.0\nlayer: language\nextends: []\nfiles: []\nplacements: []\ncommands: []\nexcludedFolders: []\nnaming: .x\n" }};
    try std.testing.expectError(error.InvalidToolchain, toolchain_schema.parseRegistry(arena.allocator(), try adapter.parser().parse(arena.allocator(), &scalar_naming)));
}

/// A preset of a stack the engine knows nothing of, with the given file kinds, placements and commands, as YAML.
fn stackPreset(allocator: std.mem.Allocator, files: []const u8, placements: []const u8, commands: []const u8) ![]const u8 {
    return std.fmt.allocPrint(allocator, "schema: toolchain-preset/v4\npackage: py@3.12.0\nlayer: language\nextends: []\nexcludedFolders: []\nnaming:\n  - {{id: py.source, kind: extension, value: .py, case: sensitive}}\n  - {{id: py.test, kind: glob, value: \"test_*.py\", case: sensitive}}\nfiles:{s}placements:{s}commands:{s}", .{ files, placements, commands });
}

/// The registry as the toolchain stage's registry step reads it: parsed, then each installed preset's closure checked.
fn registryOf(allocator: std.mem.Allocator, bytes: []const u8) !toolchain.Registry {
    var adapter: Adapter = .{};
    const captures = [_]toolchain.Capture{.{ .name = "py.toolchain-preset.yaml", .bytes = bytes }};
    const registry = try toolchain_schema.parseRegistry(allocator, try adapter.parser().parse(allocator, &captures));
    try @import("../../domain/toolchain_registry.zig").validateClosures(allocator, registry);
    return registry;
}

const none = " []\n";
const py_files = "\n  - {id: py.module, root: app, include: [py.source], exclude: [py.test], intents: [read, create, update], inferencePriority: 10}\n  - {id: py.unit-test, root: tests, include: [py.test], exclude: [], intents: [read, create, update], inferencePriority: 10}\n";
const py_placements = "\n  - {id: py.new-module, kind: py.module, directory: app, transform: kebab-case@1, prefix: \"\", suffix: .py}\n  - {id: py.new-test, kind: py.unit-test, directory: tests, transform: kebab-case@1, prefix: test_, suffix: .py}\n";
const py_commands = "\n  - {id: pip.install, role: install, argv: [pip, install, -r, requirements.txt], mutability: dependencyMutation}\n  - {id: pytest.file, role: test-file, argv: [pytest, \"{file}\"], mutability: workspaceWrite}\n  - {id: ruff.check, role: lint, argv: [ruff, check], mutability: workspaceWrite}\n";

test "a preset declares its stack's file kinds, placements and commands, and the engine reads them by kind and role" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const preset = (try registryOf(a, try stackPreset(a, py_files, py_placements, py_commands))).presets[0];
    try std.testing.expectEqual(@as(usize, 2), preset.files.len);
    try std.testing.expectEqualStrings("tests", preset.files[1].root);
    try std.testing.expectEqual(@as(u16, 10), preset.files[1].inference_priority);
    try std.testing.expectEqual(@import("../../domain/name_transform.zig").Transform.kebab_case_v1, preset.placements[0].transform);
    try std.testing.expectEqualStrings("", preset.placements[0].prefix);
    try std.testing.expectEqualStrings("test_", preset.placements[1].prefix);
    try std.testing.expectEqual(toolchain.CommandRole.@"test-file", preset.commands[1].role);
    try std.testing.expectEqual(toolchain.Mutability.workspaceWrite, preset.commands[2].mutability);
    try std.testing.expectEqual(toolchain.Mutability.workspaceWrite, preset.commands[1].mutability);
    try std.testing.expectEqualStrings("{file}", preset.commands[1].argv[1]);
}

test "a preset's file kinds, placements and commands are closed: unknown fields, values and engine names reject it" {
    for ([_][3][]const u8{
        // A file kind with an unknown field, a missing field, an unknown intent, or a rule no visible preset declares.
        .{ "\n  - {id: k, root: app, include: [py.source], exclude: [], intents: [read], inferencePriority: 1, extra: x}\n", none, none },
        .{ "\n  - {id: k, root: app, include: [py.source], intents: [read], inferencePriority: 1}\n", none, none },
        .{ "\n  - {id: k, root: app, include: [py.source], exclude: [], intents: [read]}\n", none, none },
        .{ "\n  - {id: k, root: app, include: [py.source], exclude: [], intents: [read, execute], inferencePriority: 1}\n", none, none },
        .{ "\n  - {id: k, root: app, include: [absent], exclude: [], intents: [read], inferencePriority: 1}\n", none, none },
        // An inference priority that is text, negative or beyond the engine's priority type.
        .{ "\n  - {id: k, root: app, include: [py.source], exclude: [], intents: [read], inferencePriority: \"1\"}\n", none, none },
        .{ "\n  - {id: k, root: app, include: [py.source], exclude: [], intents: [read], inferencePriority: -1}\n", none, none },
        .{ "\n  - {id: k, root: app, include: [py.source], exclude: [], intents: [read], inferencePriority: 70000}\n", none, none },
        // A placement with a transform the engine doesn't have, for an absent kind, or with no prefix field.
        .{ py_files, "\n  - {id: p, kind: py.module, directory: app, transform: snake-case@1, prefix: \"\", suffix: .py}\n", none },
        .{ py_files, "\n  - {id: p, kind: absent, directory: app, transform: kebab-case@1, prefix: \"\", suffix: .py}\n", none },
        .{ py_files, "\n  - {id: p, kind: py.module, directory: app, transform: kebab-case@1, suffix: .py}\n", none },
        // A command with a role the engine doesn't have, a mutability §10.4 doesn't name, one its role may not declare,
        // or the key the second version had.
        .{ none, none, "\n  - {id: c, role: deploy, argv: [x], mutability: readOnly}\n" },
        .{ none, none, "\n  - {id: c, role: lint, argv: [x], mutability: network}\n" },
        .{ none, none, "\n  - {id: c, role: lint, argv: [x], mutability: dependencyMutation}\n" },
        .{ none, none, "\n  - {id: c, role: lint, argv: [x], writes: nothing}\n" },
    }) |case| {
        var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
        defer arena.deinit();
        const a = arena.allocator();
        try std.testing.expectError(error.InvalidToolchain, registryOf(a, try stackPreset(a, case[0], case[1], case[2])));
    }
}

test "the earlier versions and the policy selector they carried are rejected" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var adapter: Adapter = .{};
    for ([_][]const u8{
        // The version alone differs from a valid document.
        "schema: project-toolchain/v1\npresets: []\n",
        "schema: project-toolchain/v1\npresets: []\npolicies: []\n",
        "schema: project-toolchain/v2\npresets: []\npolicies: []\n",
    }) |bytes| {
        const captures = [_]toolchain.Capture{.{ .name = toolchain.project_filename, .bytes = bytes }};
        try std.testing.expectError(error.InvalidToolchain, toolchain_schema.parseProject(a, (try adapter.parser().parse(a, &captures))[0]));
    }
    for ([_][]const u8{
        // The version alone differs from a valid document.
        "schema: toolchain-preset/v1\npackage: app@1.0.0\nlayer: framework\nextends: []\nfiles: []\nplacements: []\ncommands: []\nnaming: []\n",
        "schema: toolchain-preset/v2\npackage: app@1.0.0\nlayer: framework\nextends: []\nfiles: []\nplacements: []\ncommands: []\nnaming: []\n",
        "schema: toolchain-preset/v1\npackage: app@1.0.0\nlayer: framework\nextends: []\npolicies: []\n",
        "schema: toolchain-preset/v2\npackage: app@1.0.0\nlayer: framework\nextends: []\npolicies: []\n",
    }) |bytes| {
        const captures = [_]toolchain.Capture{.{ .name = "app.toolchain-preset.yaml", .bytes = bytes }};
        try std.testing.expectError(error.InvalidToolchain, toolchain_schema.parseRegistry(a, try adapter.parser().parse(a, &captures)));
    }
}

test "rejects unsafe YAML and closed-schema violations" {
    const syntax_invalid = [_][]const u8{
        "schema: project-toolchain/v2\nschema: duplicate\npresets: []\n",
        "base: &base value\ncopy: *base\n",
        "value: !custom tagged\n",
        "---\nschema: project-toolchain/v2\n---\nschema: project-toolchain/v2\n",
    };
    for (syntax_invalid) |bytes| {
        var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
        defer arena.deinit();
        var adapter: Adapter = .{};
        const captures = [_]toolchain.Capture{.{ .name = toolchain.project_filename, .bytes = bytes }};
        try std.testing.expectError(
            error.InvalidToolchainDocument,
            adapter.parser().parse(arena.allocator(), &captures),
        );
    }

    const schema_invalid = [_][]const u8{
        "schema: project-toolchain/v2\npresets: []\nunknown: rejected\n",
        "schema: project-toolchain/v2\npresets: latest\n",
        "version: \"1.0\"\nframework: placeholder\n",
    };
    for (schema_invalid) |bytes| {
        var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
        defer arena.deinit();
        var adapter: Adapter = .{};
        const captures = [_]toolchain.Capture{.{ .name = toolchain.project_filename, .bytes = bytes }};
        const documents = try adapter.parser().parse(arena.allocator(), &captures);
        try std.testing.expectError(
            error.InvalidToolchain,
            toolchain_schema.parseProject(arena.allocator(), documents[0]),
        );
    }
}

test "enforces the compiler-owned scalar limit" {
    const scalar = try std.testing.allocator.alloc(u8, toolchain.max_yaml_scalar_bytes + 1);
    defer std.testing.allocator.free(scalar);
    @memset(scalar, 'a');
    const bytes = try std.fmt.allocPrint(std.testing.allocator, "value: {s}\n", .{scalar});
    defer std.testing.allocator.free(bytes);
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    var adapter: Adapter = .{};
    const captures = [_]toolchain.Capture{.{ .name = toolchain.project_filename, .bytes = bytes }};
    try std.testing.expectError(
        error.InvalidToolchainDocument,
        adapter.parser().parse(arena.allocator(), &captures),
    );
}
