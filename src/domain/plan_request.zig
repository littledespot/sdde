//! The plan's one model request: the specification's covered records, numbered, with the specification's title and story,
//! the text of its closed forms and the project's principle files, numbered on from the records. The answer is a row for
//! each number. The model is offered the title's value, the story and each record exactly as the specification prints
//! them, with each record's ID and source lines and what it is written for, and each principle file's text and no path or
//! other file content: it numbers its rows and the engine owns which record or file each number is and what its text is.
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

/// The one native restriction of the answer: it names the number of every covered record and principle file, `rows` in all,
/// once and no other.
pub fn numberChoice(allocator: std.mem.Allocator, rows: usize) std.mem.Allocator.Error!schema.IntegerChoice {
    const allowed = try allocator.alloc(i64, rows);
    for (allowed, 0..) |*number, index| number.* = @intCast(index + 1);
    return .{
        .target = .{ .path = &.{ .{ .property = "coverage" }, .items, .{ .property = "number" } } },
        .definition = definition,
        .allowed = allowed,
        .collection = .{ .exact_members = .{} },
    };
}

/// The request for the plan. `project_principles` are added as the principle files the registry captured, when there are
/// any, each numbered after the last record. An answer that would need more rows than one choice set holds is no request.
/// The caller releases the packet.
pub fn packet(allocator: std.mem.Allocator, inputs: plan_inputs.Inputs, project_principles: ?registry.Registry) Error!*packets.Packet {
    var arena: std.heap.ArenaAllocator = .init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const document = inputs.specification;
    const Offered = struct { number: u32, id: []const u8, write: []const u8, record: []const u8 };
    const files: usize = if (project_principles) |held| held.sources.len else 0;
    if (!plan.rowsFit(plan.count(document), files)) return error.InvalidPlan;
    const offered = try a.alloc(Offered, plan.count(document));
    var index: usize = 0;
    for (document.records) |record| {
        const kind = std.meta.activeTag(record.content);
        const write = plan.writes(kind) orelse continue;
        var block: std.Io.Writer.Allocating = .init(a);
        try markdown.recordBlock(&block.writer, record);
        const id = record.id orelse return error.InvalidPlan;
        offered[index] = .{
            .number = @intCast(index + 1),
            .id = try std.fmt.allocPrint(a, "{s}-{d:0>3}", .{ id.kind.prefix(), id.ordinal }),
            .write = @tagName(write),
            .record = std.mem.trim(u8, block.written(), "\n"),
        };
        index += 1;
    }
    var title: std.Io.Writer.Allocating = .init(a);
    try markdown.headingText(&title.writer, document.display_name);
    var story: std.Io.Writer.Allocating = .init(a);
    try markdown.storyText(&story.writer, document.primary_user_story);
    const payload = .{
        .specification = .{ .title = title.written(), .story = story.written() },
        .records = @as([]const Offered, offered),
        .clarifications = inputs.forms,
    };
    const body = try json.encodeEvidence(@TypeOf(payload), a, payload);
    const owner: identity.ImmutableUnitOwnerId = .{ .plan_unit = .{ .plan_input_authority_state_id = .{ .bytes = &inputs.state }, .unit_slot_id = .{ .bytes = unit_slot } } };
    var result = try packets.create(allocator, body, owner, .initial_generation, definition);
    defer packets.release(result);
    if (project_principles) |held| if (held.sources.len != 0) {
        const carried = try principles.carryNumbered(allocator, result, held, @intCast(offered.len + 1));
        packets.release(result);
        result = carried;
    };
    return packets.withIntegerChoices(allocator, result, &.{try numberChoice(a, offered.len + files)});
}

const testing = std.testing;

test "the request offers each covered record's number, text and what it is written for, and restricts the answer to those numbers" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // A title with markup and a story whose message is inline code that ends in the sentence's own full stop: the two
    // values whose printed form differs from the codec's parsed bytes.
    const text = "# Feature Specification: Loans \\*beta\\*\n\n## User Scenarios & Testing _(mandatory)_\n\n### Primary User Story\n\nDisplay `Refused.`.\n\n### Acceptance Criteria\n\n- **AC-001**: **When** The app starts. **Then** It works.\n\n## Requirements _(mandatory)_\n\n### Functional Requirements\n\n- **FR-001**: The app must start.\n\n### Key Entities _(include if feature involves data)_\n\n**EN-001**\n- **NAME** Loan\n- **RELATED STATEMENTS** FR-001";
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
    // A scenario is verified and a requirement designed: the engine says which, the model doesn't choose.
    try testing.expectEqualStrings(@tagName(plan.Write.verification), records[0].object.get("write").?.string);
    try testing.expectEqualStrings(@tagName(plan.Write.design), records[1].object.get("write").?.string);
    // The title and the story are offered as the specification prints them, which is what `plan.md` prints for the title
    // and what `spec.md` holds for the story, not as the parsed bytes the codec keeps without its inline-code marks.
    const shown = parsed.value.object.get("specification").?.object;
    var printed: std.Io.Writer.Allocating = .init(a);
    try markdown.headingText(&printed.writer, inputs.specification.display_name);
    try testing.expectEqualStrings(printed.written(), shown.get("title").?.string);
    try testing.expect(!std.mem.eql(u8, inputs.specification.display_name.bytes, shown.get("title").?.string));
    var story: std.Io.Writer.Allocating = .init(a);
    try markdown.storyText(&story.writer, inputs.specification.primary_user_story);
    try testing.expectEqualStrings(story.written(), shown.get("story").?.string);
    try testing.expectEqualStrings("Display `Refused.`.", shown.get("story").?.string);
    try testing.expect(std.mem.indexOf(u8, built.body(), "EN-001") == null);
    try testing.expectEqualStrings("plan", built.resultDefinition().?.bytes);
    const choices = built.integerChoices();
    try testing.expectEqual(@as(usize, 1), choices.len);
    try testing.expectEqualSlices(i64, &.{ 1, 2 }, choices[0].allowed);
    try testing.expect(choices[0].collection == .exact_members);
    // The owner state is the inputs' own.
    try testing.expectEqualStrings(&inputs.state, built.unit().plan_unit.plan_input_authority_state_id.bytes);
    // A project with no principle file adds no principle part and no row.
    const unprincipled = try packet(testing.allocator, inputs, try principle_fixture.registry(a, null));
    defer packets.release(unprincipled);
    try testing.expectEqualStrings(built.body(), unprincipled.body());
    try testing.expectEqualSlices(i64, &.{ 1, 2 }, unprincipled.integerChoices()[0].allowed);
}

const principle_fixture = @import("../test_fixtures/principles.zig");

test "the request numbers each principle file after the records, shows no path, and restricts the answer to every number" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // A domain unrelated to the stored cases, with principle files of its own.
    const text = "# Feature Specification: Photo gallery\n\n## User Scenarios & Testing _(mandatory)_\n\n### Primary User Story\n\nA visitor browses photos.\n\n### Acceptance Criteria\n\n- **AC-001**: **When** A visitor opens an album. **Then** Its photos are listed.\n\n## Requirements _(mandatory)_\n\n### Functional Requirements\n\n- **FR-001**: The gallery must list an album's photos.\n\n### Key Entities _(include if feature involves data)_\n\n**EN-001**\n- **NAME** Photo\n- **RELATED STATEMENTS** FR-001";
    const inputs = (try plan_inputs.gate(a, text, .{ .state = null, .forms = &.{} })).ready;
    const held = try principle_fixture.registryOf(a, &.{ "Keep photos private.", "Show thumbnails only.", "Log nothing." });
    const built = try packet(testing.allocator, inputs, held);
    defer packets.release(built);
    const parsed = try std.json.parseFromSlice(std.json.Value, a, built.body(), .{});
    // Two covered records are numbered 1 and 2, and the three files continue the numbering, in the registry's order, each
    // with its text as captured and nothing else: no path reaches the model.
    try testing.expectEqual(@as(usize, 2), parsed.value.object.get("records").?.array.items.len);
    const files = parsed.value.object.get("principles").?.array.items;
    try testing.expectEqual(@as(usize, 3), files.len);
    for (files, held.sources, 3..) |file, source, number| {
        try testing.expectEqual(@as(i64, @intCast(number)), file.object.get("number").?.integer);
        try testing.expectEqualStrings(source.bytes, file.object.get("text").?.string);
        try testing.expectEqual(@as(usize, 2), file.object.count());
    }
    try testing.expect(std.mem.indexOf(u8, built.body(), "core.md") == null and std.mem.indexOf(u8, built.body(), "p0001.md") == null);
    // The answer must hold one row for each of the five numbers.
    const choices = built.integerChoices();
    try testing.expectEqual(@as(usize, 1), choices.len);
    try testing.expectEqualSlices(i64, &.{ 1, 2, 3, 4, 5 }, choices[0].allowed);
    try testing.expect(choices[0].collection == .exact_members);
    // The records and the files together fill one choice set exactly, and no more: one file over is no request, because the
    // answer could not be made.
    const crowd = try a.alloc([]const u8, plan.max_rows - 1);
    @memset(crowd, "x");
    const full = try packet(testing.allocator, inputs, try principle_fixture.registryOf(a, crowd[0 .. plan.max_rows - 2]));
    defer packets.release(full);
    try testing.expectEqual(plan.max_rows, full.integerChoices()[0].allowed.len);
    try testing.expectError(error.InvalidPlan, packet(testing.allocator, inputs, try principle_fixture.registryOf(a, crowd)));
}
