//! The plan's one model request: the specification's covered records, numbered, with the specification's title and story,
//! the text of its closed forms and the project's principles. The answer is a row for each number. The model is offered
//! each record exactly as the specification prints it, with its ID and source lines, and no file content: it numbers its
//! rows and the engine owns which record each number is.
const std = @import("std");
const plan = @import("plan.zig");
const plan_inputs = @import("plan_inputs.zig");
const markdown = @import("specification_markdown.zig");
const packets = @import("model_input_packet.zig");
const identity = @import("model_request_identity.zig");
const schema = @import("model_result_schema.zig");
const definitions = @import("plan_result_definitions.zig");
const json = @import("model_candidate_json.zig");
const principles = @import("specification_principles.zig");
const registry = @import("principle_registry.zig");

pub const Error = plan.Error || packets.Error || @import("strict_json.zig").Error;

/// The result definition of `plan.schema.json` that the answer is selected from.
pub const definition: schema.DefinitionId = definitions.Plan.plan.id();

/// The unit a plan's request is the only one of.
const unit_slot: []const u8 = "plan";

/// The one native restriction of the answer: it names every covered record's number once and no other.
pub fn numberChoice(allocator: std.mem.Allocator, covered: usize) std.mem.Allocator.Error!schema.IntegerChoice {
    const allowed = try allocator.alloc(i64, covered);
    for (allowed, 0..) |*number, index| number.* = @intCast(index + 1);
    return .{
        .target = .{ .path = &.{ .{ .property = "coverage" }, .items, .{ .property = "number" } } },
        .definition = definition,
        .allowed = allowed,
        .collection = .{ .exact_members = .{} },
    };
}

/// The request for the plan. `project_principles` are added as the principle files the registry captured, when there are
/// any. The caller releases the packet.
pub fn packet(allocator: std.mem.Allocator, inputs: plan_inputs.Inputs, project_principles: ?registry.Registry) Error!*packets.Packet {
    var arena: std.heap.ArenaAllocator = .init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const document = inputs.specification;
    const Offered = struct { number: u32, id: []const u8, record: []const u8 };
    const offered = try a.alloc(Offered, plan.count(document));
    var index: usize = 0;
    for (document.records) |record| {
        if (!plan.covers(std.meta.activeTag(record.content))) continue;
        var block: std.Io.Writer.Allocating = .init(a);
        try markdown.recordBlock(&block.writer, record);
        const id = record.id orelse return error.InvalidPlan;
        offered[index] = .{
            .number = @intCast(index + 1),
            .id = try std.fmt.allocPrint(a, "{s}-{d:0>3}", .{ id.kind.prefix(), id.ordinal }),
            .record = std.mem.trim(u8, block.written(), "\n"),
        };
        index += 1;
    }
    const payload = .{
        .specification = .{ .title = document.display_name.bytes, .story = document.primary_user_story.bytes },
        .records = @as([]const Offered, offered),
        .clarifications = inputs.forms,
    };
    const body = try json.encodeEvidence(@TypeOf(payload), a, payload);
    const owner: identity.ImmutableUnitOwnerId = .{ .plan_unit = .{ .plan_input_authority_state_id = .{ .bytes = &inputs.state }, .unit_slot_id = .{ .bytes = unit_slot } } };
    var result = try packets.create(allocator, body, owner, .initial_generation, definition);
    defer packets.release(result);
    if (project_principles) |held| if (held.sources.len != 0) {
        const carried = try principles.carry(allocator, result, held);
        packets.release(result);
        result = carried;
    };
    return packets.withIntegerChoices(allocator, result, &.{try numberChoice(a, offered.len)});
}

const testing = std.testing;

test "the request offers each covered record's number and text, and restricts the answer to those numbers" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const text = "# Feature Specification: Loans\n\n## User Scenarios & Testing _(mandatory)_\n\n### Primary User Story\n\nA story.\n\n### Acceptance Criteria\n\n- **AC-001**: **When** The app starts. **Then** It works.\n\n## Requirements _(mandatory)_\n\n### Functional Requirements\n\n- **FR-001**: The app must start.\n\n### Key Entities _(include if feature involves data)_\n\n**EN-001**\n- **NAME** Loan\n- **RELATED STATEMENTS** FR-001";
    const inputs = (try plan_inputs.gate(a, text, .{ .state = null, .forms = &.{} })).ready;
    const built = try packet(testing.allocator, inputs, null);
    defer packets.release(built);
    // Two covered records, the entity skipped; the record's ID is a label and the model answers by number.
    const parsed = try std.json.parseFromSlice(std.json.Value, a, built.body(), .{});
    const records = parsed.value.object.get("records").?.array.items;
    try testing.expectEqual(@as(usize, 2), records.len);
    try testing.expectEqual(@as(i64, 1), records[0].object.get("number").?.integer);
    try testing.expectEqualStrings("AC-001", records[0].object.get("id").?.string);
    try testing.expectEqualStrings("- **FR-001**: The app must start.", records[1].object.get("record").?.string);
    try testing.expectEqualStrings("Loans", parsed.value.object.get("specification").?.object.get("title").?.string);
    try testing.expect(std.mem.indexOf(u8, built.body(), "EN-001") == null);
    try testing.expectEqualStrings("plan", built.resultDefinition().?.bytes);
    const choices = built.integerChoices();
    try testing.expectEqual(@as(usize, 1), choices.len);
    try testing.expectEqualSlices(i64, &.{ 1, 2 }, choices[0].allowed);
    try testing.expect(choices[0].collection == .exact_members);
    // The owner state is the inputs' own.
    try testing.expectEqualStrings(&inputs.state, built.unit().plan_unit.plan_input_authority_state_id.bytes);
}
