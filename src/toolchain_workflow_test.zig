const std = @import("std");
const pipeline = @import("domain/pipeline.zig");
const toolchain = @import("domain/toolchain.zig");
const safety = @import("domain/toolchain_safety.zig");
const roots = @import("domain/bootstrap_root_registry.zig");
const compilation = @import("domain/workflow_compilation.zig");
const operations = @import("ports/workflow_operation_registry.zig");
const schemas = @import("application/toolchain_workflow_values.zig");
const runners = @import("application/toolchain_workflow_runner.zig");
const bindings = @import("application/workflow_operation_binding.zig");
const stage = @import("actions/toolchain/prepare_toolchain.zig");
const steps = stage.steps;

// ADR 0031: the nine absorbed steps are tested as functions with fake ports, and the stage
// at its edge: its contract, every failing step, cancellation between steps and cleanup.

const no_policies: toolchain.PolicyRegistry = .{ .contracts = &.{} };
const locked_policy: toolchain.PolicyRegistry = .{ .contracts = &.{.{ .id = "core.safety@1", .naming = &.{}, .files = &.{}, .placements = &.{}, .commands = &.{} }} };

const key_schema: toolchain.RawNode = .{ .scalar = "schema" };
const key_presets: toolchain.RawNode = .{ .scalar = "presets" };
const key_package: toolchain.RawNode = .{ .scalar = "package" };
const key_layer: toolchain.RawNode = .{ .scalar = "layer" };
const key_extends: toolchain.RawNode = .{ .scalar = "extends" };
const key_naming: toolchain.RawNode = .{ .scalar = "naming" };
const key_files: toolchain.RawNode = .{ .scalar = "files" };
const key_placements: toolchain.RawNode = .{ .scalar = "placements" };
const key_commands: toolchain.RawNode = .{ .scalar = "commands" };
const key_excluded: toolchain.RawNode = .{ .scalar = "excludedFolders" };
const key_id: toolchain.RawNode = .{ .scalar = "id" };
const key_kind: toolchain.RawNode = .{ .scalar = "kind" };
const key_value: toolchain.RawNode = .{ .scalar = "value" };
const key_case: toolchain.RawNode = .{ .scalar = "case" };
const project_schema_value: toolchain.RawNode = .{ .scalar = toolchain.project_schema };
const preset_schema_value: toolchain.RawNode = .{ .scalar = toolchain.preset_schema };
const base_ref: toolchain.RawNode = .{ .scalar = "base@1.0.0" };
const absent_ref: toolchain.RawNode = .{ .scalar = "absent@1.0.0" };
const missing_ref: toolchain.RawNode = .{ .scalar = "missing@1.0.0" };
const layer_value: toolchain.RawNode = .{ .scalar = "language" };
const empty_sequence: toolchain.RawNode = .{ .sequence = &.{} };
const base_sequence: toolchain.RawNode = .{ .sequence = &.{&base_ref} };
const absent_sequence: toolchain.RawNode = .{ .sequence = &.{&absent_ref} };
const missing_sequence: toolchain.RawNode = .{ .sequence = &.{&missing_ref} };

/// One naming rule as a preset declares it, with the given extension value.
fn ruleNode(comptime value: []const u8) toolchain.RawNode {
    return .{ .mapping = &.{
        .{ .key = &key_id, .value = &.{ .scalar = "base.source" } },
        .{ .key = &key_kind, .value = &.{ .scalar = "extension" } },
        .{ .key = &key_value, .value = &.{ .scalar = value } },
        .{ .key = &key_case, .value = &.{ .scalar = "sensitive" } },
    } };
}
const rule_node = ruleNode(".base");
// An extension without its dot: the lexical contract refuses the rule when the registry is read.
const invalid_rule_node = ruleNode("base");
const rule_sequence: toolchain.RawNode = .{ .sequence = &.{&rule_node} };
const invalid_rule_sequence: toolchain.RawNode = .{ .sequence = &.{&invalid_rule_node} };
const other_ref: toolchain.RawNode = .{ .scalar = "other@1.0.0" };
const both_sequence: toolchain.RawNode = .{ .sequence = &.{ &base_ref, &other_ref } };

fn projectRoot(presets: *const toolchain.RawNode) toolchain.RawNode {
    return .{ .mapping = &.{
        .{ .key = &key_schema, .value = &project_schema_value },
        .{ .key = &key_presets, .value = presets },
    } };
}
fn presetRoot(package: *const toolchain.RawNode, extends: *const toolchain.RawNode, naming: *const toolchain.RawNode) toolchain.RawNode {
    return .{ .mapping = &.{
        .{ .key = &key_schema, .value = &preset_schema_value },
        .{ .key = &key_package, .value = package },
        .{ .key = &key_layer, .value = &layer_value },
        .{ .key = &key_extends, .value = extends },
        .{ .key = &key_naming, .value = naming },
        .{ .key = &key_files, .value = &empty_sequence },
        .{ .key = &key_placements, .value = &empty_sequence },
        .{ .key = &key_commands, .value = &empty_sequence },
        .{ .key = &key_excluded, .value = &empty_sequence },
    } };
}
const project_root = projectRoot(&base_sequence);
const missing_preset_project_root = projectRoot(&missing_sequence);
const both_presets_project_root = projectRoot(&both_sequence);
const preset_root = presetRoot(&base_ref, &empty_sequence, &empty_sequence);
const orphan_preset_root = presetRoot(&base_ref, &absent_sequence, &empty_sequence);
const rule_preset_root = presetRoot(&base_ref, &empty_sequence, &rule_sequence);
const invalid_rule_preset_root = presetRoot(&base_ref, &empty_sequence, &invalid_rule_sequence);
// A second valid preset that declares the same rule ID as `rule_preset_root`: each is valid alone, and selecting both is
// a conflict only the safety gate sees.
const same_rule_preset_root = presetRoot(&other_ref, &empty_sequence, &rule_sequence);
// The same rule ID again, in a preset that extends the one declaring it: its own closure redefines a rule, so it is
// invalid whether or not a project selects it.
const redefining_preset_root = presetRoot(&other_ref, &base_sequence, &rule_sequence);
const redefining_preset_document: toolchain.RawDocument = .{ .name = "other.toolchain-preset.yaml", .root = &redefining_preset_root };
const both_presets_project_document: toolchain.RawDocument = .{ .name = toolchain.project_filename, .root = &both_presets_project_root };
const same_rule_preset_document: toolchain.RawDocument = .{ .name = "other.toolchain-preset.yaml", .root = &same_rule_preset_root };
const project_document: toolchain.RawDocument = .{ .name = toolchain.project_filename, .root = &project_root };
const missing_preset_project_document: toolchain.RawDocument = .{ .name = toolchain.project_filename, .root = &missing_preset_project_root };
const preset_document: toolchain.RawDocument = .{ .name = "base.toolchain-preset.yaml", .root = &preset_root };
const orphan_preset_document: toolchain.RawDocument = .{ .name = "base.toolchain-preset.yaml", .root = &orphan_preset_root };
const rule_preset_document: toolchain.RawDocument = .{ .name = "base.toolchain-preset.yaml", .root = &rule_preset_root };
const invalid_rule_preset_document: toolchain.RawDocument = .{ .name = "base.toolchain-preset.yaml", .root = &invalid_rule_preset_root };

var capability_storage: u8 = 0;
fn capability() *const roots.ConfiguredBaseRootCapability {
    return @ptrCast(&capability_storage);
}

const entry_a: toolchain.Entry = .{ .name = "a.toolchain-preset.yaml", .size = 8, .identity = .{ .filesystem_id = 1, .file_id = 1 } };
const entry_b: toolchain.Entry = .{ .name = "b.toolchain-preset.yaml", .size = 8, .identity = .{ .filesystem_id = 1, .file_id = 2 } };

/// Fake ports. `fail` names the one port step that returns its port's error.
const Fake = struct {
    documents: []const toolchain.RawDocument = &.{ project_document, preset_document },
    entries: []const toolchain.Entry = &.{entry_a},
    fail: ?stage.Step = null,
    /// The failing source step reports a cancellation instead of an invalid source.
    cancel: bool = false,
    project_reads: usize = 0,
    inventories: usize = 0,
    preset_reads: usize = 0,
    parses: usize = 0,
    parsed_captures: usize = 0,
    first_capture: []const u8 = "",

    fn action(self: *Fake, policies: toolchain.PolicyRegistry) stage.Action {
        return .{
            .project_source = .{ .context = self, .capability = capability(), .capture_project_fn = captureProject },
            .preset_source = .{ .context = self, .capability = capability(), .inventory_presets_fn = inventory },
            .preset_capture = .{ .context = self, .capability = capability(), .capture_preset_fn = capturePreset },
            .parser = .{ .context = self, .parse_fn = parse },
            .policies = policies,
        };
    }
    fn captureProject(context: *anyopaque, _: *const roots.ConfiguredBaseRootCapability, allocator: std.mem.Allocator) @import("ports/toolchain_authority_source.zig").Error!toolchain.Capture {
        const self: *Fake = @ptrCast(@alignCast(context));
        self.project_reads += 1;
        if (self.fail == .capture_project) return self.sourceFault();
        return .{ .name = toolchain.project_filename, .bytes = allocator.dupe(u8, "project") catch return error.InvalidToolchainSource };
    }
    fn inventory(context: *anyopaque, _: *const roots.ConfiguredBaseRootCapability, allocator: std.mem.Allocator) @import("ports/toolchain_authority_source.zig").Error![]const toolchain.Entry {
        const self: *Fake = @ptrCast(@alignCast(context));
        self.inventories += 1;
        if (self.fail == .inventory_presets) return self.sourceFault();
        return allocator.dupe(toolchain.Entry, self.entries) catch error.InvalidToolchainSource;
    }
    fn capturePreset(context: *anyopaque, _: *const roots.ConfiguredBaseRootCapability, entry: toolchain.Entry, allocator: std.mem.Allocator) @import("ports/toolchain_authority_source.zig").Error!toolchain.Capture {
        const self: *Fake = @ptrCast(@alignCast(context));
        self.preset_reads += 1;
        if (self.fail == .capture_presets) return self.sourceFault();
        return .{ .name = entry.name, .bytes = allocator.dupe(u8, "preset") catch return error.InvalidToolchainSource };
    }
    fn sourceFault(self: *const Fake) @import("ports/toolchain_authority_source.zig").Error {
        return if (self.cancel) error.Cancelled else error.InvalidToolchainSource;
    }
    fn parse(context: *anyopaque, _: std.mem.Allocator, captures: []const toolchain.Capture) @import("ports/toolchain_document_parser.zig").Error![]const toolchain.RawDocument {
        const self: *Fake = @ptrCast(@alignCast(context));
        self.parses += 1;
        self.parsed_captures = captures.len;
        self.first_capture = captures[0].name;
        if (self.fail == .parse_documents) return error.InvalidToolchainDocument;
        return self.documents;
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

test "the binding derives exactly the toolchain read and parser capabilities" {
    const derived = comptime bindings.inspect(runners.PrepareToolchain, &.{});
    try std.testing.expect(derived.valid and derived.has(.toolchain_read) and derived.has(.toolchain_parser));
    try std.testing.expect(!derived.has(.model_provider) and !derived.has(.feature_logging) and !derived.has(.principle_read) and !derived.has(.feature_output_write) and !derived.has(.feature_read));
}

test "the stage contract is one read-only operation that produces only the valid toolchain" {
    const contract = stage.Action.contract;
    try std.testing.expectEqualStrings("prepare-toolchain", contract.id);
    try std.testing.expectEqual(pipeline.SideEffect.filesystem_read, contract.side_effect);
    try std.testing.expectEqual(@as(usize, 0), contract.requires.len);
    try std.testing.expectEqual(@as(usize, 0), contract.optional.len + contract.replaces.len + contract.invalidates.len);
    try std.testing.expectEqualSlices(pipeline.DataKey, &.{.valid_toolchain}, contract.produces);
    try std.testing.expectEqual(@import("domain/workflow_retry.zig").Role.none, contract.repair_role);
    try std.testing.expectEqual(pipeline.RunnerAccountingCapability.none, contract.runner_accounting);
}

test "the stage runs the nine steps in order and returns one safety-valid toolchain that outlives its scratch space" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    var fake: Fake = .{};
    var diagnostic: stage.Diagnostic = .{};
    const owner = try fake.action(locked_policy).execute(arena.allocator(), std.testing.allocator, .{}, &diagnostic);
    // Every intermediate lived in the scratch space; the owner must not point into it.
    arena.deinit();
    defer safety.deinitOwner(owner);
    // The engine's own policy, then the one preset the project selects.
    const policies = safety.value(owner).policies();
    try std.testing.expectEqual(@as(usize, 2), policies.len);
    try std.testing.expectEqualStrings("core.safety@1", policies[0].id);
    try std.testing.expectEqualStrings("base@1.0.0", policies[1].id);
    try std.testing.expectEqual(@as(?stage.Step, null), diagnostic.step);
    try std.testing.expectEqual(@as(usize, 1), fake.project_reads);
    try std.testing.expectEqual(@as(usize, 1), fake.inventories);
    try std.testing.expectEqual(@as(usize, 1), fake.preset_reads);
    try std.testing.expectEqual(@as(usize, 1), fake.parses);
    // The project capture precedes the presets, so the parser's first document is the project's.
    try std.testing.expectEqual(@as(usize, 2), fake.parsed_captures);
    try std.testing.expectEqualStrings(toolchain.project_filename, fake.first_capture);
}

fn expectStops(fake: *Fake, policies: toolchain.PolicyRegistry, step: stage.Step, expected: stage.Error) !void {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var diagnostic: stage.Diagnostic = .{};
    try std.testing.expectError(expected, fake.action(policies).execute(arena.allocator(), std.testing.allocator, .{}, &diagnostic));
    try std.testing.expectEqual(@as(?stage.Step, step), diagnostic.step);
}

test "a failure in each internal step names that step and propagates the step's own error" {
    var capture_project: Fake = .{ .fail = .capture_project };
    try expectStops(&capture_project, no_policies, .capture_project, error.InvalidToolchain);
    var inventory_presets: Fake = .{ .fail = .inventory_presets };
    try expectStops(&inventory_presets, no_policies, .inventory_presets, error.InvalidToolchain);
    var capture_presets: Fake = .{ .fail = .capture_presets };
    try expectStops(&capture_presets, no_policies, .capture_presets, error.InvalidToolchain);
    var parse_documents: Fake = .{ .fail = .parse_documents };
    try expectStops(&parse_documents, no_policies, .parse_documents, error.InvalidToolchain);
    // A preset document is not a project document.
    var validate_project: Fake = .{ .documents = &.{ preset_document, preset_document } };
    try expectStops(&validate_project, no_policies, .validate_project, error.InvalidToolchain);
    // A preset whose parent is absent fails its closure check.
    var validate_registry: Fake = .{ .documents = &.{ project_document, orphan_preset_document } };
    try expectStops(&validate_registry, no_policies, .validate_registry, error.InvalidToolchain);
    // The project selects a preset the registry does not hold.
    var resolve_inheritance: Fake = .{ .documents = &.{ missing_preset_project_document, preset_document } };
    try expectStops(&resolve_inheritance, no_policies, .resolve_inheritance, error.InvalidToolchain);
    // Each selected preset is valid alone, and the two declare one rule ID: only the selected set conflicts.
    var validate_safety: Fake = .{ .documents = &.{ both_presets_project_document, rule_preset_document, same_rule_preset_document }, .entries = &.{ entry_a, entry_b } };
    try expectStops(&validate_safety, no_policies, .validate_safety, error.InvalidToolchain);
    // An installed preset with a rule the lexical contract refuses stops the registry step, though nothing selects it.
    var unselected_invalid: Fake = .{ .documents = &.{ missing_preset_project_document, invalid_rule_preset_document } };
    try expectStops(&unselected_invalid, no_policies, .validate_registry, error.InvalidToolchain);
    // So does an installed preset whose own closure redeclares a rule, though the project selects only the preset it
    // extends.
    var unselected_closure: Fake = .{ .documents = &.{ project_document, rule_preset_document, redefining_preset_document }, .entries = &.{ entry_a, entry_b } };
    try expectStops(&unselected_closure, no_policies, .validate_registry, error.InvalidToolchain);
}

test "a source that reports a cancellation stops its step cancelled, and one that fails stays an invalid toolchain" {
    // The same three steps as above, each failing once as a cancellation: the step is named, the error is the cancellation.
    var capture_project: Fake = .{ .fail = .capture_project, .cancel = true };
    try expectStops(&capture_project, no_policies, .capture_project, error.Cancelled);
    var inventory_presets: Fake = .{ .fail = .inventory_presets, .cancel = true };
    try expectStops(&inventory_presets, no_policies, .inventory_presets, error.Cancelled);
    var capture_presets: Fake = .{ .fail = .capture_presets, .cancel = true };
    try expectStops(&capture_presets, no_policies, .capture_presets, error.Cancelled);
}

test "a parser result that is not one document per capture fails the parse step" {
    // One capture for the project and one for the preset: none, too few and too many all reject.
    var none: Fake = .{ .documents = &.{} };
    try expectStops(&none, no_policies, .parse_documents, error.InvalidToolchain);
    var short: Fake = .{ .documents = &.{project_document} };
    try expectStops(&short, no_policies, .parse_documents, error.InvalidToolchain);
    var long: Fake = .{ .documents = &.{ project_document, preset_document, preset_document } };
    try expectStops(&long, no_policies, .parse_documents, error.InvalidToolchain);
}

test "cancellation is checked between every pair of internal steps and stops before the next" {
    var checkpoint: usize = 1;
    while (checkpoint <= 8) : (checkpoint += 1) {
        var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer arena.deinit();
        var fake: Fake = .{};
        var countdown: Countdown = .{ .cancel_at = checkpoint };
        var diagnostic: stage.Diagnostic = .{};
        try std.testing.expectError(error.Cancelled, fake.action(no_policies).execute(arena.allocator(), std.testing.allocator, countdown.runtime(), &diagnostic));
        try std.testing.expectEqual(@as(?stage.Step, @enumFromInt(checkpoint)), diagnostic.step);
        try std.testing.expectEqual(checkpoint, countdown.checks);
        // Each port step before the checkpoint ran once and none after it ran.
        try std.testing.expectEqual(@as(usize, 1), fake.project_reads);
        try std.testing.expectEqual(@as(usize, if (checkpoint >= 2) 1 else 0), fake.inventories);
        try std.testing.expectEqual(@as(usize, if (checkpoint >= 3) 1 else 0), fake.preset_reads);
        try std.testing.expectEqual(@as(usize, if (checkpoint >= 4) 1 else 0), fake.parses);
    }
}

test "an allocation failure in an internal step reports that step and propagates the same error" {
    var seen = [_]bool{false} ** @typeInfo(stage.Step).@"enum".fields.len;
    var fail_index: usize = 0;
    while (true) : (fail_index += 1) {
        var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer arena.deinit();
        var failing: std.testing.FailingAllocator = .init(arena.allocator(), .{ .fail_index = fail_index });
        // The selected preset declares a rule, so composition and the schema allocate for it.
        var fake: Fake = .{ .documents = &.{ project_document, rule_preset_document } };
        var diagnostic: stage.Diagnostic = .{};
        if (fake.action(locked_policy).execute(failing.allocator(), std.testing.allocator, .{}, &diagnostic)) |owner| {
            safety.deinitOwner(owner);
            break;
        } else |err| {
            // An induced allocation failure and a rejection are the same error, so a failure with
            // none induced is a rejection every later index repeats: fail rather than loop forever.
            if (!failing.has_induced_failure) return error.FailureNotInduced;
            try std.testing.expectEqual(error.InvalidToolchain, err);
            seen[@intFromEnum(diagnostic.step.?)] = true;
        }
    }
    // Every step that allocates from the stage's scratch space was the failing one at some index.
    for (seen[0..@intFromEnum(stage.Step.validate_safety)]) |hit| try std.testing.expect(hit);
}

test "an allocation failure while building the safety owner reports validate_safety and leaks nothing" {
    var fail_index: usize = 0;
    while (true) : (fail_index += 1) {
        var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer arena.deinit();
        var failing: std.testing.FailingAllocator = .init(std.testing.allocator, .{ .fail_index = fail_index });
        var fake: Fake = .{};
        var diagnostic: stage.Diagnostic = .{};
        if (fake.action(no_policies).execute(arena.allocator(), failing.allocator(), .{}, &diagnostic)) |owner| {
            safety.deinitOwner(owner);
            break;
        } else |err| {
            // As above: a rejection at validate_safety would otherwise repeat at every later index.
            if (!failing.has_induced_failure) return error.FailureNotInduced;
            try std.testing.expectEqual(error.InvalidToolchain, err);
            try std.testing.expectEqual(@as(?stage.Step, .validate_safety), diagnostic.step);
        }
    }
}

test "a source port without its root capability rejects as an invalid toolchain" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var fake: Fake = .{};
    var action = fake.action(no_policies);
    action.project_source.capability = null;
    action.preset_source.capability = null;
    action.preset_capture.capability = null;
    try std.testing.expectError(error.InvalidToolchain, steps.captureProject(action.project_source, arena.allocator()));
    try std.testing.expectError(error.InvalidToolchain, steps.inventoryPresets(action.preset_source, arena.allocator()));
    try std.testing.expectError(error.InvalidToolchain, steps.capturePresets(action.preset_capture, arena.allocator(), .{ .name = toolchain.project_filename, .bytes = "" }, &.{entry_a}));
    try std.testing.expectEqual(@as(usize, 0), fake.project_reads + fake.inventories + fake.preset_reads);
}

test "the capture budget rejects before any preset is read and accepted presets are read once each in order" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var fake: Fake = .{};
    const port = fake.action(no_policies).preset_capture;
    const project: toolchain.Capture = .{ .name = toolchain.project_filename, .bytes = "project" };
    const oversize: toolchain.Entry = .{ .name = "big", .size = toolchain.max_document_bytes + 1, .identity = .{ .filesystem_id = 1, .file_id = 3 } };
    try std.testing.expectError(error.InvalidToolchain, steps.capturePresets(port, arena.allocator(), project, &.{ entry_a, oversize }));
    try std.testing.expectEqual(@as(usize, 0), fake.preset_reads);
    const captures = try steps.capturePresets(port, arena.allocator(), project, &.{ entry_a, entry_b });
    try std.testing.expectEqual(@as(usize, 2), fake.preset_reads);
    try std.testing.expectEqualStrings(entry_a.name, captures[0].name);
    try std.testing.expectEqualStrings(entry_b.name, captures[1].name);
}

test "parsing sends the project capture first and rejects a parser failure as an invalid toolchain" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var fake: Fake = .{};
    const project: toolchain.Capture = .{ .name = toolchain.project_filename, .bytes = "project" };
    const documents = try steps.parseDocuments(fake.action(no_policies).parser, arena.allocator(), project, &.{.{ .name = "preset", .bytes = "" }});
    try std.testing.expectEqual(@as(usize, 2), documents.len);
    try std.testing.expectEqual(@as(usize, 2), fake.parsed_captures);
    try std.testing.expectEqualStrings(toolchain.project_filename, fake.first_capture);
    fake.fail = .parse_documents;
    try std.testing.expectError(error.InvalidToolchain, steps.parseDocuments(fake.action(no_policies).parser, arena.allocator(), project, &.{}));
}

test "the project step reads the first document and the registry step the rest" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const documents = [_]toolchain.RawDocument{ project_document, preset_document };
    const project = try steps.validateProject(arena.allocator(), &documents);
    try std.testing.expectEqual(@as(usize, 1), project.presets.len);
    const registry = try steps.validateRegistry(arena.allocator(), &documents, locked_policy);
    try std.testing.expectEqual(@as(usize, 1), registry.presets.len);
    try std.testing.expectError(error.InvalidToolchain, steps.validateProject(arena.allocator(), &.{}));
    try std.testing.expectError(error.InvalidToolchain, steps.validateRegistry(arena.allocator(), &.{}, locked_policy));
    try std.testing.expectError(error.InvalidToolchain, steps.validateProject(arena.allocator(), &.{preset_document}));
    try std.testing.expectError(error.InvalidToolchain, steps.validateRegistry(arena.allocator(), &.{ project_document, orphan_preset_document }, locked_policy));
    // An installed preset with a rule the lexical contract refuses, or one that takes an engine rule's ID, is invalid
    // though nothing selects it.
    try std.testing.expectError(error.InvalidToolchain, steps.validateRegistry(arena.allocator(), &.{ project_document, invalid_rule_preset_document }, locked_policy));
    const engine_rule_policy: toolchain.PolicyRegistry = .{ .contracts = &.{.{ .id = "core.safety@1", .naming = &.{.{ .id = .{ .bytes = "base.source" }, .kind = .reserved, .value = "engine.yaml", .case_sensitive = true }}, .files = &.{}, .placements = &.{}, .commands = &.{} }} };
    try std.testing.expectError(error.InvalidToolchain, steps.validateRegistry(arena.allocator(), &.{ project_document, rule_preset_document }, engine_rule_policy));
}

test "resolution, composition and safety validation chain, and only safety constructs the valid toolchain" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    const documents = [_]toolchain.RawDocument{ project_document, rule_preset_document };
    const project = try steps.validateProject(allocator, &documents);
    const registry = try steps.validateRegistry(allocator, &documents, locked_policy);
    const resolved = try steps.resolveInheritance(allocator, project, registry);
    try std.testing.expectEqual(@as(usize, 1), resolved.packages.len);
    // Composition hands the safety gate the selected preset's own rules under its package reference.
    const selected = try steps.compose(allocator, resolved);
    try std.testing.expectEqual(@as(usize, 1), selected.len);
    try std.testing.expectEqualStrings("base@1.0.0", selected[0].id);
    try std.testing.expectEqualStrings(".base", selected[0].naming[0].value);
    const owner = try steps.validateSafety(std.testing.allocator, selected, locked_policy);
    defer safety.deinitOwner(owner);
    const policies = safety.value(owner).policies();
    try std.testing.expectEqualStrings("core.safety@1", policies[0].id);
    try std.testing.expectEqualStrings("base@1.0.0", policies[1].id);
    // A preset that takes an engine policy's ID is refused.
    try std.testing.expectError(error.InvalidToolchain, steps.validateSafety(std.testing.allocator, &.{.{ .id = "core.safety@1", .naming = &.{}, .files = &.{}, .placements = &.{}, .commands = &.{} }}, locked_policy));
}

fn bindingStep() compilation.CompiledStep {
    return .{
        .id = .{ .bytes = "toolchain" },
        .operation_id = .{ .bytes = stage.Action.contract.id },
        .parameters = &.{},
        .requires = stage.Action.contract.requires,
        .produces = stage.Action.contract.produces,
        .replaces = &.{},
        .invalidates = &.{},
        .outcomes = &.{ .ok, .failed },
        .side_effect = .filesystem_read,
        .gates = &.{},
        .capabilities = &.{},
        .retry_authority = null,
    };
}

fn invokeBinding(runner: *runners.PrepareToolchain, runtime: pipeline.NodeRuntime, slot: ?*pipeline.StageStepSlot) operations.Error!@import("domain/workflow_execution.zig").Candidate {
    const step = bindingStep();
    return runners.PrepareToolchain.invoke(runner, .{ .step = .{
        .data = .{},
        .step = &step,
        .resources = &.{},
        .model_binding = null,
        .runtime = runtime,
        .stage_step = slot,
    } });
}

test "the binding publishes the valid toolchain once and cleans up on every allocation failure" {
    try @import("test_fixtures/untraced_allocator.zig").checkAllAllocationFailures(bindingAllocationCase, .{});
}

fn bindingAllocationCase(allocator: std.mem.Allocator) !void {
    var fake: Fake = .{};
    var runner: runners.PrepareToolchain = .{ .allocator = allocator, .action = fake.action(no_policies) };
    var candidate = invokeBinding(&runner, .{}, null) catch return error.OutOfMemory;
    const store = @import("application/pipeline_envelope.zig").PipelineEnvelope.init(std.testing.allocator, &.{schemas.valid});
    defer store.discard(&candidate.delta);
    try std.testing.expectEqual(@import("domain/workflow.zig").OutcomeTag.ok, candidate.outcome);
    try std.testing.expect(candidate.delta.data_writes[@intFromEnum(schemas.valid.key)] != null);
}

const Recorder = struct {
    last: ?@import("domain/telemetry.zig").WorkflowTelemetryFact = null,
    fn port(self: *Recorder) @import("ports/telemetry_barrier.zig").Barrier {
        return .{ .context = self, .process_fn = process };
    }
    fn process(context: *anyopaque, fact: @import("domain/telemetry.zig").WorkflowTelemetryFact) @import("domain/feature_log_stream.zig").Outcome {
        const self: *Recorder = @ptrCast(@alignCast(context));
        self.last = fact;
        return .{ .persisted = .{ .segment_ordinal = 1, .sequence = 1, .bytes_written = 1, .flushed = true } };
    }
};

test "a failed action's event records the stage step, and no other action event does" {
    const telemetry = @import("domain/telemetry.zig");
    const execution = @import("domain/workflow_execution.zig");
    const registry = @import("domain/log_event_registry.zig");
    var recorder: Recorder = .{};
    const capture: @import("application/workflow_event_capture.zig").Capture = .{ .barrier = recorder.port(), .shortcode = try telemetry.WorkflowShortcode.parse("TEST") };
    const node: @import("domain/workflow.zig").WorkflowStepId = .{ .bytes = "toolchain" };
    const rejected: execution.Applied = .{ .rejected = .{ .operation_failed = error.InvalidToolchain } };
    try std.testing.expectEqual(@as(?@import("domain/feature_log_stream.zig").Stop, null), capture.action(node, null, rejected, null, "validate_registry"));
    const failed = recorder.last.?.fact;
    try std.testing.expectEqual(telemetry.EventType.action_failed, telemetry.eventOf(failed));
    try std.testing.expectEqualStrings("validate_registry", telemetry.fieldOf(failed, .step_id).?.bytes);
    _ = try registry.validateFact(failed);
    // A failure with no stage step, and a completed action given one, record none.
    try std.testing.expectEqual(@as(?@import("domain/feature_log_stream.zig").Stop, null), capture.action(node, null, rejected, null, null));
    try std.testing.expectEqual(@as(?telemetry.Identifier, null), telemetry.fieldOf(recorder.last.?.fact, .step_id));
    try std.testing.expectEqual(@as(?@import("domain/feature_log_stream.zig").Stop, null), capture.action(node, null, .{ .outcome = .ok }, null, "validate_registry"));
    try std.testing.expectEqual(telemetry.EventType.action_completed, telemetry.eventOf(recorder.last.?.fact));
    try std.testing.expectEqual(@as(?telemetry.Identifier, null), telemetry.fieldOf(recorder.last.?.fact, .step_id));
    // The field is for action events only: no other event's row names it.
    inline for (std.enums.values(telemetry.EventType)) |event| {
        const action_event = comptime switch (event) {
            .action_started, .action_completed, .action_invalid, .action_failed => true,
            else => false,
        };
        try std.testing.expectEqual(action_event, @hasField(telemetry.Payload(event), "step_id"));
    }
}

test "every event of a request stage names the stage, and a stage action's other events do not" {
    const telemetry = @import("domain/telemetry.zig");
    const execution = @import("domain/workflow_execution.zig");
    const registry = @import("domain/log_event_registry.zig");
    var recorder: Recorder = .{};
    const capture: @import("application/workflow_event_capture.zig").Capture = .{ .barrier = recorder.port(), .shortcode = try telemetry.WorkflowShortcode.parse("TEST") };
    const node: @import("domain/workflow.zig").WorkflowStepId = .{ .bytes = "request" };
    const failure: ?@import("domain/feature_log_stream.zig").Stop = null;
    // A stage's start and each kind of end name the stage, and the registry admits each fact.
    const ends = [_]struct { result: execution.Applied, event: telemetry.EventType }{
        .{ .result = .{ .outcome = .ok }, .event = .action_completed },
        .{ .result = .{ .outcome = .invalid }, .event = .action_invalid },
        .{ .result = .{ .outcome = .failed }, .event = .action_failed },
        .{ .result = .{ .outcome = .cancelled }, .event = .action_failed },
        .{ .result = .{ .rejected = .{ .authority = .kernel_stage } }, .event = .action_failed },
    };
    for (std.enums.values(@import("domain/model_request_stage.zig").Stage)) |request_stage| {
        try std.testing.expect(capture.start(node, request_stage.name()) == .logged);
        try std.testing.expectEqual(telemetry.EventType.action_started, telemetry.eventOf(recorder.last.?.fact));
        try std.testing.expectEqualStrings(request_stage.name(), telemetry.fieldOf(recorder.last.?.fact, .step_id).?.bytes);
        _ = try registry.validateFact(recorder.last.?.fact);
        for (ends) |end| {
            try std.testing.expectEqual(failure, capture.requestStage(node, request_stage.name(), null, end.result, null));
            const fact = recorder.last.?.fact;
            try std.testing.expectEqual(end.event, telemetry.eventOf(fact));
            try std.testing.expectEqualStrings(request_stage.name(), telemetry.fieldOf(fact, .step_id).?.bytes);
            _ = try registry.validateFact(fact);
        }
    }
    // The same events of a step that is no stage name nothing unless a stage action failed (ADR 0031).
    try std.testing.expect(capture.start(node, null) == .logged);
    try std.testing.expectEqual(@as(?telemetry.Identifier, null), telemetry.fieldOf(recorder.last.?.fact, .step_id));
    for (ends) |end| {
        try std.testing.expectEqual(failure, capture.action(node, null, end.result, null, null));
        try std.testing.expectEqual(@as(?telemetry.Identifier, null), telemetry.fieldOf(recorder.last.?.fact, .step_id));
        _ = try registry.validateFact(recorder.last.?.fact);
    }
}

/// Keeps the event type and diagnostic code of the last fact it is handed, copied while the fact's
/// own buffers are live, and refuses a fact the event registry does not admit.
const CodeRecorder = struct {
    event: ?@import("domain/telemetry.zig").EventType = null,
    code: [96]u8 = undefined,
    code_len: usize = 0,

    fn port(self: *CodeRecorder) @import("ports/telemetry_barrier.zig").Barrier {
        return .{ .context = self, .process_fn = process };
    }
    fn process(context: *anyopaque, fact: @import("domain/telemetry.zig").WorkflowTelemetryFact) @import("domain/feature_log_stream.zig").Outcome {
        const self: *CodeRecorder = @ptrCast(@alignCast(context));
        _ = @import("domain/log_event_registry.zig").validateFact(fact.fact) catch return .{ .blocked = .LOG_SERIALIZATION_FAILURE };
        const telemetry = @import("domain/telemetry.zig");
        const bytes = (telemetry.fieldOf(fact.fact, .diagnostic_code) orelse return .{ .blocked = .LOG_SERIALIZATION_FAILURE }).bytes;
        self.event = telemetry.eventOf(fact.fact);
        @memcpy(self.code[0..bytes.len], bytes);
        self.code_len = bytes.len;
        return .{ .persisted = .{ .segment_ordinal = 1, .sequence = 1, .bytes_written = 1, .flushed = true } };
    }
    fn written(self: *const CodeRecorder) []const u8 {
        return self.code[0..self.code_len];
    }
};

test "an authority rejection's events carry its reason as their diagnostic code" {
    const telemetry = @import("domain/telemetry.zig");
    const execution = @import("domain/workflow_execution.zig");
    var recorder: CodeRecorder = .{};
    const capture: @import("application/workflow_event_capture.zig").Capture = .{ .barrier = recorder.port(), .shortcode = try telemetry.WorkflowShortcode.parse("TEST") };
    const node: @import("domain/workflow.zig").WorkflowStepId = .{ .bytes = "request" };
    const accepted: ?@import("domain/feature_log_stream.zig").Stop = null;
    for (std.enums.values(execution.AuthorityReason)) |reason| {
        // The existing token rule upper-cases the reason: no new code family, and each reason is its own code.
        var upper: [64]u8 = undefined;
        const expected = std.ascii.upperString(&upper, @tagName(reason));
        try std.testing.expectEqual(accepted, capture.action(node, null, .{ .rejected = .{ .authority = reason } }, null, null));
        try std.testing.expectEqual(@as(?telemetry.EventType, .action_failed), recorder.event);
        try std.testing.expectEqualStrings(expected, recorder.written());
        try std.testing.expectEqual(accepted, capture.terminal(.{ .execution_rejected = .{ .authority = reason } }));
        try std.testing.expectEqual(@as(?telemetry.EventType, .run_failed), recorder.event);
        try std.testing.expectEqualStrings(expected, recorder.written());
    }
    // Every other tag keeps the code it had, so the reason sits beside the tag and changes none of them.
    try std.testing.expectEqual(accepted, capture.terminal(.{ .execution_rejected = .deadline_exhausted }));
    try std.testing.expectEqualStrings("FAILED", recorder.written());
    try std.testing.expectEqual(accepted, capture.terminal(.{ .execution_rejected = .{ .operation_failed = error.InvalidToolchain } }));
    try std.testing.expectEqualStrings("INVALIDTOOLCHAIN", recorder.written());
}

test "the binding hands the runner's slot the failing step and propagates the unchanged error" {
    var fake: Fake = .{ .fail = .capture_presets };
    var runner: runners.PrepareToolchain = .{ .allocator = std.testing.allocator, .action = fake.action(no_policies) };
    var slot: pipeline.StageStepSlot = .{};
    try std.testing.expectError(error.InvalidToolchain, invokeBinding(&runner, .{}, &slot));
    try std.testing.expectEqualStrings("capture_presets", slot.name.?);
    // A successful invocation leaves a fresh slot empty.
    fake.fail = null;
    var fresh: pipeline.StageStepSlot = .{};
    var recovered = try invokeBinding(&runner, .{}, &fresh);
    const store = @import("application/pipeline_envelope.zig").PipelineEnvelope.init(std.testing.allocator, &.{schemas.valid});
    defer store.discard(&recovered.delta);
    try std.testing.expectEqual(@as(?[]const u8, null), fresh.name);
    // A cancelled stage names the step it did not start.
    var countdown: Countdown = .{ .cancel_at = 1 };
    var cancelled_fake: Fake = .{};
    var cancelled: runners.PrepareToolchain = .{ .allocator = std.testing.allocator, .action = cancelled_fake.action(no_policies) };
    var cancelled_slot: pipeline.StageStepSlot = .{};
    try std.testing.expectError(error.Cancelled, invokeBinding(&cancelled, countdown.runtime(), &cancelled_slot));
    try std.testing.expectEqualStrings("inventory_presets", cancelled_slot.name.?);
}
