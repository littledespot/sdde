//! The stored inputs of the Plan E2E cases: a published Spec run's `spec.md`, corrected, and the
//! clarification form it was published beside. Each specification stays valid under this build's
//! codec, so a codec change fails here before any live run, and the stored form stays closed.
const std = @import("std");
const markdown = @import("domain/specification_markdown.zig");
const clarification = @import("domain/clarification_inputs.zig");
const clarification_form = @import("domain/clarification_form.zig");
const testing = std.testing;

const inputs = [_][]const u8{
    "test/e2e/wf-001-hello-world/node-vitest/plan",
    "test/e2e/wf-002-loan-renewal/plan",
    "test/e2e/wf-003-loan-renewal-conflict/plan",
};
const form_input = "test/e2e/wf-003-loan-renewal-conflict/plan";

fn read(a: std.mem.Allocator, directory: []const u8, name: []const u8) ![]const u8 {
    const path = try std.fmt.allocPrint(a, "{s}/{s}", .{ directory, name });
    return std.Io.Dir.cwd().readFileAlloc(testing.io, path, a, .limited(1 << 20));
}

/// A stored specification is valid when it parses and renders back to its own bytes, which the codec
/// refuses unless every record holds an ID. That is stricter than a user's edit needs to be: it keeps
/// the stored copies in the codec's canonical form.
fn validSpecification(a: std.mem.Allocator, bytes: []const u8) std.mem.Allocator.Error!bool {
    const parsed = markdown.parse(a, bytes) catch |err| return refusal(err);
    const rendered = markdown.render(a, parsed) catch |err| return refusal(err);
    return std.mem.eql(u8, rendered, bytes);
}

/// An invalid specification is a result; running out of memory is not.
fn refusal(err: markdown.Error) std.mem.Allocator.Error!bool {
    return switch (err) {
        error.OutOfMemory => error.OutOfMemory,
        else => false,
    };
}

test "every stored Plan input specification is valid and the stored form is closed" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for (inputs) |directory| try testing.expect(try validSpecification(a, try read(a, directory, "spec.md")));
    try testing.expectEqual(clarification.RequestedStatus.closed, clarification_form.read(try read(a, form_input, "clarify/S01.md")).?.form.status);
}

test "a specification that fails to parse, loses a record ID or does not render back to its bytes is not valid" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const base = try read(a, inputs[1], "spec.md");
    try testing.expect(try validSpecification(a, base));
    for ([_][2][]const u8{
        .{ "### Acceptance Criteria", "## Acceptance Criteria" },
        .{ "**AC-001**", "**AC**" },
        .{ "\n\n## Requirements", "\n\n\n## Requirements" },
    }) |mutation| {
        const changed = try std.mem.replaceOwned(u8, a, base, mutation[0], mutation[1]);
        try testing.expect(!std.mem.eql(u8, changed, base));
        try testing.expect(!try validSpecification(a, changed));
    }
}

test "a form that is open is not closed" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const base = try read(a, form_input, "clarify/S01.md");
    const open = try std.mem.replaceOwned(u8, a, base, "requestedStatus: closed", "requestedStatus: open");
    try testing.expect(!std.mem.eql(u8, open, base));
    try testing.expectEqual(clarification.RequestedStatus.open, clarification_form.read(open).?.form.status);
}

test "the development cases' design preset is valid under this build's toolchain contract" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const toolchain = @import("domain/toolchain.zig");
    // The cases' one stack preset, under the name a case installs it by (10-toolchain-presets.md §10.9).
    const captures = [_]toolchain.Capture{.{
        .name = "node-vitest" ++ toolchain.preset_suffix,
        .bytes = try read(a, "design/toolchainPresets", "node-vitest.yaml"),
    }};
    var parser: @import("adapters/parsers/toolchain_documents.zig").Adapter = .{};
    const documents = try parser.parser().parse(a, &captures);
    const registry = try @import("domain/toolchain_schema.zig").parseRegistry(a, documents);
    const stack = @import("domain/toolchain_stack.zig");
    try @import("domain/toolchain_registry.zig").validateClosures(a, registry);
    // A stack is one preset, managed on its own: it extends nothing.
    const resolved = try @import("domain/toolchain_inheritance.zig").resolve(a, .{ .presets = &.{"node-vitest@1.0.0"} }, registry);
    try testing.expectEqual(@as(usize, 1), resolved.packages.len);
    try testing.expectEqual(@as(usize, 0), resolved.packages[0].extends.len);
    const composed = try @import("domain/toolchain_composition.zig").compose(a, resolved);
    const safety = @import("domain/toolchain_safety.zig");
    const owner = try safety.validate(testing.allocator, composed, @import("composition/toolchain_policy_registry.zig").registry);
    defer safety.deinitOwner(owner);
    const policies = safety.value(owner).policies();
    // The roles the case projects' scripts prove: `build` and `test`, with no typecheck or lint script.
    for ([_]toolchain.CommandRole{ .install, .@"validate-package", .build, .@"test", .@"test-file" }) |role| try testing.expect(stack.commandFor(policies, role) != null);
    for ([_]toolchain.CommandRole{ .typecheck, .lint, .@"add-dependency" }) |role| try testing.expect(stack.commandFor(policies, role) == null);
    // No command runs through `npx`; each binds to a project script or to npm itself (10-toolchain-presets.md §10.9).
    for (policies) |policy| for (policy.commands) |command| try testing.expectEqualStrings("npm", command.argv[0]);
    // Its placements build the paths of its kinds from a name source, and each, as an existing file, is of that kind.
    const paths = @import("domain/project_path.zig");
    const text = @import("test_fixtures/reference_text.zig");
    for ([_][3][]const u8{ .{ "ts.new-module", "src/loan-renewal.ts", "ts.module" }, .{ "vitest.new-unit-test", "src/loan-renewal.test.ts", "vitest.unit-test" } }) |expected| {
        const placement = find: {
            for (policies) |policy| for (policy.placements) |item| if (std.mem.eql(u8, item.id, expected[0])) break :find item;
            return error.TestUnexpectedResult;
        };
        const built = (try paths.candidate(a, policies, &.{}, placement, "Loan renewal", text.normalizer, text.folder, text.classifier)).path;
        try testing.expectEqualStrings(expected[1], built);
        try testing.expectEqualStrings(expected[2], (try paths.classify(a, policies, &.{}, built, text.normalizer, text.folder)).kind.kind);
    }
}

test "kebab-case@1 splits words at non-ASCII punctuation and spaces and names nothing with another non-ASCII character, under the production classifier" {
    const transforms = @import("domain/name_transform.zig");
    const text = @import("test_fixtures/reference_text.zig");
    for ([_][2][]const u8{
        .{ "Customer\u{2019}s account", "customer-s-account" }, // a right single quotation mark (Pf)
        .{ "Loan\u{2014}renewal", "loan-renewal" }, // an em dash (Pd)
        .{ "Loan\u{00A0}renewal", "loan-renewal" }, // a no-break space (Zs)
        .{ "Loan\u{00AD}renewal", "loan-renewal" }, // a soft hyphen (Cf)
    }) |vector| {
        const stem = (try transforms.apply(testing.allocator, .kebab_case_v1, vector[0], text.classifier)).?;
        defer testing.allocator.free(stem);
        try testing.expectEqualStrings(vector[1], stem);
    }
    // A letter, a combining mark, a digit and a symbol outside ASCII have no ASCII spelling but a transliteration.
    for ([_][]const u8{ "Caf\u{00E9}", "Cafe\u{0301}", "Size\u{00B2}", "Widget\u{2122}", "Price \u{20AC}", "\u{0661}2" }) |source| {
        try testing.expect(try transforms.apply(testing.allocator, .kebab_case_v1, source, text.classifier) == null);
    }
}

test "an engine root in another letter case is the same root to a case-folding filesystem, outside ASCII too" {
    const paths = @import("domain/project_path.zig");
    const text = @import("test_fixtures/reference_text.zig");
    try testing.expect(try paths.locked(testing.allocator, &.{"Sp\u{00E9}cs"}, "SP\u{00C9}CS/x.md", text.normalizer, text.folder));
    try testing.expect(try paths.locked(testing.allocator, &.{"Sp\u{00E9}cs"}, "spe\u{0301}cs/x.md", text.normalizer, text.folder));
    try testing.expect(!try paths.locked(testing.allocator, &.{"Sp\u{00E9}cs"}, "Specs/x.md", text.normalizer, text.folder));
}
