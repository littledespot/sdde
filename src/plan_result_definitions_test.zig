const std = @import("std");
const definitions = @import("domain/plan_result_definitions.zig");
const request = @import("domain/plan_request.zig");
const model_result_schema = @import("domain/model_result_schema.zig");
const payload = @import("domain/model_payload_schema.zig");
const schema_adapter = @import("adapters/parsers/model_result_schemas.zig");

fn compileShipped(a: std.mem.Allocator) !*const model_result_schema.Schema {
    var adapter: schema_adapter.Adapter = .{};
    const bytes = try std.Io.Dir.cwd().readFileAlloc(std.testing.io, "design/workflows/plan/plan.schema.json", a, .limited(model_result_schema.max_bytes));
    return adapter.compiler().compile(a, bytes);
}

test "every definition the plan builder can select is declared by its shipped schema" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const compiled = try compileShipped(arena.allocator());
    inline for (@typeInfo(definitions.Plan).@"enum".fields) |field| {
        const member: definitions.Plan = @enumFromInt(field.value);
        try std.testing.expect(model_result_schema.DefinitionId.parse(@tagName(member)) != null);
        try std.testing.expect(compiled.select(member.id()) != null);
        try std.testing.expectEqual(@as(?definitions.Plan, member), definitions.Plan.parse(member.id()));
    }
    // A definition of another schema is no member.
    try std.testing.expect(definitions.Plan.parse(.{ .bytes = "scenarios" }) == null);
}

fn accepted(a: std.mem.Allocator, selected: *const model_result_schema.Schema, bytes: []const u8) !bool {
    const value = try @import("domain/strict_json.zig").parse(a, bytes, .{ .maximum_depth = model_result_schema.max_json_depth }, false, null);
    return payload.validateValue(@import("domain/model_envelope.zig").value(&value.value), selected.root()) == null;
}

/// An answer with the given rows in each list, each a JSON array body, and `approach` as its approach.
fn answer(a: std.mem.Allocator, approach: []const u8, designs: []const u8, verifications: []const u8) ![]const u8 {
    return std.fmt.allocPrint(a, "{{\"approach\":\"{s}\",\"designs\":[{s}],\"verifications\":[{s}]}}", .{ approach, designs, verifications });
}

const one = "{\"number\":1,\"text\":\"T\"}";
const two = "{\"number\":2,\"text\":\"T\"}";
const three = "{\"number\":3,\"text\":\"T\"}";

test "the plan's answer is restricted to exactly one row for each number of each list, and a list nothing belongs to admits none" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const canonical = try compileShipped(a);
    // Two records to design and one to verify.
    const restricted = try model_result_schema.restrict(a, canonical.select(request.definition).?, &.{}, &.{
        try request.numberChoice(a, .designs, 2),
        try request.numberChoice(a, .verifications, 1),
    });
    defer restricted.release();
    const selected = restricted.selected();
    // Accepted: each list's numbers once each, in either order.
    try std.testing.expect(try accepted(a, selected, try answer(a, "A", one ++ "," ++ two, one)));
    try std.testing.expect(try accepted(a, selected, try answer(a, "A", two ++ "," ++ one, one)));
    // Rejected: a missing row, a repeated row and a foreign number in a list of designs.
    try std.testing.expect(!try accepted(a, selected, try answer(a, "A", one, one)));
    try std.testing.expect(!try accepted(a, selected, try answer(a, "A", one ++ "," ++ one, one)));
    try std.testing.expect(!try accepted(a, selected, try answer(a, "A", one ++ "," ++ three, one)));
    // The same faults in the list of verifications, where a number the designs hold is foreign, and a design written as a
    // verification leaves the designs short.
    try std.testing.expect(!try accepted(a, selected, try answer(a, "A", one ++ "," ++ two, "")));
    try std.testing.expect(!try accepted(a, selected, try answer(a, "A", one ++ "," ++ two, two)));
    try std.testing.expect(!try accepted(a, selected, try answer(a, "A", one ++ "," ++ two, one ++ "," ++ one)));
    try std.testing.expect(!try accepted(a, selected, try answer(a, "A", one, one ++ "," ++ two)));
    // A blank approach, and a list the answer holds that the request doesn't offer.
    try std.testing.expect(!try accepted(a, selected, try answer(a, "", one ++ "," ++ two, one)));
    try std.testing.expect(!try accepted(a, selected, "{\"approach\":\"A\",\"designs\":[" ++ one ++ "," ++ two ++ "],\"verifications\":[" ++ one ++ "],\"principles\":[" ++ one ++ "]}"));
    // A list nothing belongs to is no list the answer may skip, and it admits none: a specification of only scenarios has no
    // design to write, and one of only requirements has no verification.
    const scenarios_only = try model_result_schema.restrict(a, canonical.select(request.definition).?, &.{}, &.{
        try request.numberChoice(a, .designs, 0),
        try request.numberChoice(a, .verifications, 1),
    });
    defer scenarios_only.release();
    try std.testing.expect(try accepted(a, scenarios_only.selected(), try answer(a, "A", "", one)));
    try std.testing.expect(!try accepted(a, scenarios_only.selected(), try answer(a, "A", one, one)));
    const requirements_only = try model_result_schema.restrict(a, canonical.select(request.definition).?, &.{}, &.{
        try request.numberChoice(a, .designs, 1),
        try request.numberChoice(a, .verifications, 0),
    });
    defer requirements_only.release();
    try std.testing.expect(try accepted(a, requirements_only.selected(), try answer(a, "A", one, "")));
    try std.testing.expect(!try accepted(a, requirements_only.selected(), try answer(a, "A", one, one)));
}
