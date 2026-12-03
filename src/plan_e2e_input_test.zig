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
