//! The plan's one model request: the specification's covered records in two lists, the records to design and the records to
//! verify, each numbered from one, with the specification's title and story, the text of its closed forms and the project's
//! principle files as context. The answer holds a list of the same name for each list of records, with a row for each
//! number. The model is offered the title's value, the story and each record exactly as the specification prints them, with
//! each record's ID and source lines, and each principle file's text and no path or other file content: it numbers its rows
//! and the engine owns which record each number is and what its text is.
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

/// A list of the answer, which the request offers under the same name: its kind of text is the list's name.
pub const List = enum { designs, verifications };

/// The native restriction of one list of the answer: it names the number of each of its `rows` once and no other. A list
/// nothing belongs to has no member to name, so it binds nothing and admits only `[]` (ADR 0046). The numbers and the path
/// are allocated from `allocator`, an arena the choice must not outlive.
pub fn numberChoice(allocator: std.mem.Allocator, list: List, rows: usize) std.mem.Allocator.Error!schema.IntegerChoice {
    const allowed = try allocator.alloc(i64, rows);
    for (allowed, 0..) |*number, index| number.* = @intCast(index + 1);
    const path = try allocator.alloc(schema.ChoiceStep, 3);
    path[0] = .{ .property = @tagName(list) };
    path[1] = .items;
    path[2] = .{ .property = "number" };
    var choice: schema.IntegerChoice = .{ .target = .{ .path = path }, .definition = definition, .allowed = allowed };
    if (rows != 0) choice.collection = .{ .exact_members = .{} };
    return choice;
}

/// The request for the plan. `project_principles` are added as the principle files the registry captured, when there are
/// any, in the registry's order and as the Spec records request carries them. The caller releases the packet.
pub fn packet(allocator: std.mem.Allocator, inputs: plan_inputs.Inputs, project_principles: ?registry.Registry) Error!*packets.Packet {
    var arena: std.heap.ArenaAllocator = .init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const document = inputs.specification;
    const Offered = struct { number: u32, id: []const u8, record: []const u8 };
    const rows = plan.shape(document);
    const designs = try a.alloc(Offered, rows.designs);
    const verifications = try a.alloc(Offered, rows.verifications);
    var designed: usize = 0;
    var verified: usize = 0;
    for (document.records) |record| {
        const write = plan.writes(std.meta.activeTag(record.content)) orelse continue;
        var block: std.Io.Writer.Allocating = .init(a);
        try markdown.recordBlock(&block.writer, record);
        const id = record.id orelse return error.InvalidPlan;
        const offered = switch (write) {
            .design => &designs[designed],
            .verification => &verifications[verified],
        };
        // Each list counts its own records from one, so the row the model writes for a record is in the list it was offered in.
        offered.* = .{
            .number = @intCast(switch (write) {
                .design => designed + 1,
                .verification => verified + 1,
            }),
            .id = try std.fmt.allocPrint(a, "{s}-{d:0>3}", .{ id.kind.prefix(), id.ordinal }),
            .record = std.mem.trim(u8, block.written(), "\n"),
        };
        switch (write) {
            .design => designed += 1,
            .verification => verified += 1,
        }
    }
    var title: std.Io.Writer.Allocating = .init(a);
    try markdown.headingText(&title.writer, document.display_name);
    var story: std.Io.Writer.Allocating = .init(a);
    try markdown.storyText(&story.writer, document.primary_user_story);
    const payload = .{
        .specification = .{ .title = title.written(), .story = story.written() },
        .designs = @as([]const Offered, designs),
        .verifications = @as([]const Offered, verifications),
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
    return packets.withIntegerChoices(allocator, result, &.{
        try numberChoice(a, .designs, rows.designs),
        try numberChoice(a, .verifications, rows.verifications),
    });
}

const testing = std.testing;

test "the request offers the records to design and to verify in lists of their own, and restricts each list of the answer to its numbers" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // A title with markup and a story whose message is inline code that ends in the sentence's own full stop: the two
    // values whose printed form differs from the codec's parsed bytes.
    const text = "# Feature Specification: Loans \\*beta\\*\n\n## User Scenarios & Testing _(mandatory)_\n\n### Primary User Story\n\nDisplay `Refused.`.\n\n### Acceptance Criteria\n\n- **AC-001**: **When** The app starts. **Then** It works.\n\n## Requirements _(mandatory)_\n\n### Functional Requirements\n\n- **FR-001**: The app must start.\n- **FR-002**: The app must stop.\n\n### Key Entities _(include if feature involves data)_\n\n**EN-001**\n- **NAME** Loan\n- **RELATED STATEMENTS** FR-001";
    const inputs = (try plan_inputs.gate(a, text, .{ .state = null, .forms = &.{} })).ready;
    const built = try packet(testing.allocator, inputs, null);
    defer packets.release(built);
    // Two covered records, the entity skipped; the record's ID is a label and the model answers by number. A requirement is
    // offered to be designed and a scenario to be verified: the list names the kind, and the model doesn't choose.
    const parsed = try std.json.parseFromSlice(std.json.Value, a, built.body(), .{});
    const designs = parsed.value.object.get("designs").?.array.items;
    const verifications = parsed.value.object.get("verifications").?.array.items;
    try testing.expectEqual(@as(usize, 2), designs.len);
    try testing.expectEqual(@as(usize, 1), verifications.len);
    try testing.expect(parsed.value.object.get("records") == null);
    try testing.expectEqual(@as(i64, 1), designs[0].object.get("number").?.integer);
    try testing.expectEqualStrings("FR-001", designs[0].object.get("id").?.string);
    try testing.expectEqualStrings("- **FR-001**: The app must start.", designs[0].object.get("record").?.string);
    try testing.expectEqual(@as(i64, 2), designs[1].object.get("number").?.integer);
    try testing.expectEqualStrings("FR-002", designs[1].object.get("id").?.string);
    // Each list counts from one, and an item carries nothing that names a kind of its own.
    try testing.expectEqual(@as(i64, 1), verifications[0].object.get("number").?.integer);
    try testing.expectEqualStrings("AC-001", verifications[0].object.get("id").?.string);
    try testing.expectEqual(@as(usize, 3), verifications[0].object.count());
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
    // One restriction for each list, each over its own list's numbers: two designs and one verification.
    const choices = built.integerChoices();
    try testing.expectEqual(@as(usize, 2), choices.len);
    try testing.expectEqualSlices(i64, &.{ 1, 2 }, choices[0].allowed);
    try testing.expectEqualSlices(i64, &.{1}, choices[1].allowed);
    try testing.expect(choices[0].collection == .exact_members and choices[1].collection == .exact_members);
    for (choices, [_][]const u8{ "designs", "verifications" }) |choice, name| {
        try testing.expectEqualStrings(name, choice.target.path[0].property);
    }
    // The owner state is the inputs' own.
    try testing.expectEqualStrings(&inputs.state, built.unit().plan_unit.plan_input_authority_state_id.bytes);
    // A project with no principle file adds no principle part.
    const unprincipled = try packet(testing.allocator, inputs, try principle_fixture.registry(a, null));
    defer packets.release(unprincipled);
    try testing.expectEqualStrings(built.body(), unprincipled.body());
    try testing.expect(parsed.value.object.get("principles") == null);
}

const principle_fixture = @import("../test_fixtures/principles.zig");

test "the request carries each principle file's text as context, in the registry's order, shows no path, and adds no row for it" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // A domain unrelated to the stored cases, with principle files of its own.
    const text = "# Feature Specification: Photo gallery\n\n## User Scenarios & Testing _(mandatory)_\n\n### Primary User Story\n\nA visitor browses photos.\n\n### Acceptance Criteria\n\n- **AC-001**: **When** A visitor opens an album. **Then** Its photos are listed.\n\n## Requirements _(mandatory)_\n\n### Functional Requirements\n\n- **FR-001**: The gallery must list an album's photos.\n- **FR-002**: The gallery must show one photo.\n\n### Key Entities _(include if feature involves data)_\n\n**EN-001**\n- **NAME** Photo\n- **RELATED STATEMENTS** FR-001";
    const inputs = (try plan_inputs.gate(a, text, .{ .state = null, .forms = &.{} })).ready;
    const held = try principle_fixture.registryOf(a, &.{ "Keep photos private.", "Show thumbnails only.", "Log nothing." });
    const built = try packet(testing.allocator, inputs, held);
    defer packets.release(built);
    const parsed = try std.json.parseFromSlice(std.json.Value, a, built.body(), .{});
    // One record to design and one to verify, each numbered 1 in its own list, and the three files in the registry's order,
    // each with its text as captured and nothing else: no path reaches the model, and no number, since nothing answers for a
    // file.
    try testing.expectEqual(@as(usize, 2), parsed.value.object.get("designs").?.array.items.len);
    try testing.expectEqual(@as(usize, 1), parsed.value.object.get("verifications").?.array.items.len);
    const files = parsed.value.object.get("principles").?.array.items;
    try testing.expectEqual(@as(usize, 3), files.len);
    for (files, held.sources) |file, source| {
        try testing.expectEqualStrings(source.bytes, file.object.get("text").?.string);
        try testing.expectEqual(@as(usize, 1), file.object.count());
    }
    try testing.expect(std.mem.indexOf(u8, built.body(), "core.md") == null and std.mem.indexOf(u8, built.body(), "p0001.md") == null);
    // Only the two lists of records are restricted, however many files the project holds.
    const choices = built.integerChoices();
    try testing.expectEqual(@as(usize, 2), choices.len);
    try testing.expectEqualSlices(i64, &.{ 1, 2 }, choices[0].allowed);
    try testing.expectEqualSlices(i64, &.{1}, choices[1].allowed);
    for (choices) |choice| try testing.expect(choice.collection == .exact_members);
    // The files are carried as the Spec records request carries them.
    const base = try packet(testing.allocator, inputs, null);
    defer packets.release(base);
    const carried = try principles.carry(testing.allocator, base, held);
    defer packets.release(carried);
    try testing.expectEqualStrings(built.body(), carried.body());
}
