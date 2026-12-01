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

test "the plan's answer is restricted to exactly one row for each covered record's number" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const canonical = try compileShipped(a);
    const restricted = try model_result_schema.restrict(a, canonical.select(request.definition).?, &.{}, &.{try request.numberChoice(a, 2)});
    defer restricted.release();
    const selected = restricted.selected();
    const row = "{\"number\":%d,\"design\":\"D\",\"verification\":\"V\"}";
    const first = try std.mem.replaceOwned(u8, a, row, "%d", "1");
    const second = try std.mem.replaceOwned(u8, a, row, "%d", "2");
    const third = try std.mem.replaceOwned(u8, a, row, "%d", "3");
    // Accepted: both numbers, once each, in either order.
    try std.testing.expect(try accepted(a, selected, try std.fmt.allocPrint(a, "{{\"approach\":\"A\",\"coverage\":[{s},{s}]}}", .{ first, second })));
    try std.testing.expect(try accepted(a, selected, try std.fmt.allocPrint(a, "{{\"approach\":\"A\",\"coverage\":[{s},{s}]}}", .{ second, first })));
    // Rejected: a missing row, a repeated row, a foreign number.
    try std.testing.expect(!try accepted(a, selected, try std.fmt.allocPrint(a, "{{\"approach\":\"A\",\"coverage\":[{s}]}}", .{first})));
    try std.testing.expect(!try accepted(a, selected, try std.fmt.allocPrint(a, "{{\"approach\":\"A\",\"coverage\":[{s},{s}]}}", .{ first, first })));
    try std.testing.expect(!try accepted(a, selected, try std.fmt.allocPrint(a, "{{\"approach\":\"A\",\"coverage\":[{s},{s}]}}", .{ first, third })));
    // A blank approach is no text the shipped schema admits.
    try std.testing.expect(!try accepted(a, selected, try std.fmt.allocPrint(a, "{{\"approach\":\"\",\"coverage\":[{s},{s}]}}", .{ first, second })));
}
