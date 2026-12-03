//! The Plan workflow's values. A plan covers each behavioural record of a published specification with one text that the
//! model writes, a design for a requirement or behaviour and a verification for a scenario, and quotes the record as
//! `spec.md` prints it, so no requirement text is the model's. It also answers for each principle file the project
//! captured with one text, which says how the feature meets that file and how that is checked, or why it does not apply,
//! so an obligation that only a principle states has a row. The model never names a record or a file or chooses what it
//! writes for it: it numbers its rows, and the engine owns which record or file each number is and what its text is.
const std = @import("std");
const spec = @import("specification.zig");
const markdown = @import("specification_markdown.zig");
const schema = @import("model_result_schema.zig");
const json = @import("model_candidate_json.zig");
const relative_path = @import("relative_directory_path.zig");

pub const Error = markdown.Error || error{InvalidPlan};

/// A choice set holds at most this many members (ADR 0006), so an answer holds at most this many rows.
pub const max_rows: usize = schema.max_choices;

/// Whether one answer can hold a row for each of `records` covered records and each of `files` principle files.
pub fn rowsFit(records: usize, files: usize) bool {
    return records + files <= max_rows;
}

/// What the model writes for a covered record. A requirement or a behaviour states what the system must do, so the model
/// writes how it will be met. A scenario states a case, so the model writes how a reviewer will check it. A statement is
/// therefore given a design and the scenario written for it a verification, not both each; two statements of one claim each
/// get a design.
pub const Write = enum { design, verification };

/// What a record of this kind is written for, or null for a kind a plan skips: an entity, an assumption and a non-goal
/// state no behaviour. The record's role decides it, so the model never does.
pub fn writes(kind: spec.Kind) ?Write {
    return switch (kind.role()) {
        .requirement, .behaviour => .design,
        .scenario => .verification,
        .scope, .entity => null,
    };
}

/// Whether a plan covers records of this kind.
pub fn covers(kind: spec.Kind) bool {
    return writes(kind) != null;
}

/// How many records of the document a plan covers.
pub fn count(document: spec.CapturedDocument) usize {
    var covered: usize = 0;
    for (document.records) |record| covered += @intFromBool(covers(std.meta.activeTag(record.content)));
    return covered;
}

/// One row of the model's answer. `number` is the position of a covered record, counted from one in document order, or,
/// after the last record, of a principle file in the registry's order. `text` is what the record is written for
/// (`writes`), or how the feature meets the file.
pub const Row = struct { number: u32, text: []const u8 };
/// What the model writes: an approach for the whole specification and one row for each covered record and principle file.
pub const Response = struct { approach: []const u8, coverage: []const Row };

/// An admitted answer. `texts[index]` belongs to the row numbered `index + 1`: the covered record at that position in
/// document order, then the principle file at that position among the files, whatever order the answer wrote its rows in.
pub const Plan = struct { approach: []const u8, texts: []const []const u8 };

/// The admitted plan for `covered` records and `files` principle files. The answer passed the request's schema admission,
/// which holds each number exactly once, before this runs; this repeats that membership so the plan never rests on it
/// alone, and refuses text that is only whitespace. The caller owns an arena: the result lives until it is released.
pub fn admit(allocator: std.mem.Allocator, covered: usize, files: usize, bytes: []const u8) Error!Plan {
    const rows = covered + files;
    const response = json.decode(Response, allocator, bytes) catch |err| return if (err == error.OutOfMemory) error.OutOfMemory else error.InvalidPlan;
    if (!written(response.approach) or response.coverage.len != rows) return error.InvalidPlan;
    const texts = try allocator.alloc([]const u8, rows);
    const seen = try allocator.alloc(bool, rows);
    @memset(seen, false);
    for (response.coverage) |row| {
        if (row.number == 0 or row.number > rows or seen[row.number - 1] or !written(row.text)) return error.InvalidPlan;
        seen[row.number - 1] = true;
        texts[row.number - 1] = row.text;
    }
    return .{ .approach = response.approach, .texts = texts };
}

/// What admission makes of an answer: the plan, or that no plan can be made from it. A rejected answer is an expected
/// result of a model that wrote something the schema permits, such as whitespace for a design; the run ends invalid.
pub const Admission = union(enum) { admitted: Plan, invalid };

/// `admit`, with an answer that is no plan as a result and every other failure as an error.
pub fn admission(allocator: std.mem.Allocator, covered: usize, files: usize, bytes: []const u8) std.mem.Allocator.Error!Admission {
    return .{ .admitted = admit(allocator, covered, files, bytes) catch |err| return switch (err) {
        error.OutOfMemory => error.OutOfMemory,
        else => .invalid,
    } };
}

fn written(text: []const u8) bool {
    return std.mem.trim(u8, text, " \t\r\n").len != 0;
}

/// `plan.md`: the approach, then a section of designs, a section of verifications and a section of principles. Each covered
/// record appears once, in its own section, as `spec.md` prints it and followed by the text written for it, in document
/// order. Each principle file appears once, as its path in inline code, followed by the text written for it, in the
/// registry's order (`files`); the file's own text is never printed. A section nothing belongs to is not written. The same
/// inputs render the same bytes. Model text is escaped by the specification codec and written one paragraph to a line, so
/// it can open no heading, list or markup of its own.
pub fn render(allocator: std.mem.Allocator, document: spec.CapturedDocument, files: []const []const u8, plan: Plan) Error![]const u8 {
    try spec.validateDocument(document, true);
    const records = count(document);
    if (plan.texts.len != records + files.len or !written(plan.approach)) return error.InvalidPlan;
    for (files) |file| relative_path.validate(file) catch return error.InvalidPlan;
    var out: std.Io.Writer.Allocating = .init(allocator);
    errdefer out.deinit();
    const w = &out.writer;
    try put(w, "# Implementation Plan: ");
    try markdown.headingText(w, document.display_name);
    try put(w, "\n\n## Approach\n\n");
    try paragraphs(w, plan.approach);
    inline for (comptime std.enums.values(Write)) |section| {
        var heading = false;
        var index: usize = 0;
        for (document.records) |record| {
            const kind = std.meta.activeTag(record.content);
            if (!covers(kind)) continue;
            defer index += 1;
            if (writes(kind).? != section) continue;
            if (!heading) {
                try put(w, comptime "## " ++ title(section) ++ "\n\n");
                heading = true;
            }
            try put(w, "### ");
            try markdown.identity(w, record.id.?);
            try put(w, "\n\n");
            try markdown.recordBlock(w, record);
            try paragraphs(w, plan.texts[index]);
        }
    }
    if (files.len != 0) try put(w, "## Principles\n\n");
    for (files, plan.texts[records..]) |file, text| {
        try put(w, "### ");
        try markdown.code(w, file);
        try put(w, "\n\n");
        try paragraphs(w, text);
    }
    // Every block ends with a blank line; the document ends after one line.
    const bytes = try out.toOwnedSlice();
    defer allocator.free(bytes);
    return allocator.dupe(u8, bytes[0 .. bytes.len - 1]);
}

/// The heading of the section of what is written for a record: `Design` or `Verification`.
fn title(comptime section: Write) []const u8 {
    return switch (section) {
        .design => "Design",
        .verification => "Verification",
    };
}

fn put(w: *std.Io.Writer, bytes: []const u8) Error!void {
    w.writeAll(bytes) catch return error.OutOfMemory;
}

/// Each non-blank line as one escaped paragraph.
fn paragraphs(w: *std.Io.Writer, bytes: []const u8) Error!void {
    var lines = std.mem.splitScalar(u8, bytes, '\n');
    while (lines.next()) |raw| {
        const line = std.mem.trim(u8, raw, " \t\r");
        if (line.len == 0) continue;
        try markdown.literal(w, line, .block_start);
        try put(w, "\n\n");
    }
}

const testing = std.testing;

fn scalar(bytes: []const u8) spec.Scalar {
    return .{ .bytes = bytes };
}

fn sample(kind: spec.Kind, ordinal: u32, content: spec.Content(spec.Scalar)) spec.CapturedRecord {
    return .{ .id = .{ .kind = kind, .ordinal = ordinal }, .content = content };
}

const fixture_records = [_]spec.CapturedRecord{
    sample(.acceptance_criterion, 1, .{ .acceptance_criterion = .{ .when = scalar("The app starts."), .then = scalar("It displays Hi.") } }),
    sample(.functional_requirement, 1, .{ .functional_requirement = .{ .text = scalar("The app must start.") } }),
    sample(.business_rule, 1, .{ .business_rule = .{ .text = scalar("Only once.") } }),
    sample(.assumption, 1, .{ .assumption = .{ .text = scalar("A scope guess.") } }),
    sample(.entity, 1, .{ .entity = .{ .name = scalar("Loan") } }),
};

/// A document of every kind a plan skips and of three it covers.
fn fixture() spec.CapturedDocument {
    return .{ .display_name = scalar("Loans"), .primary_user_story = scalar("A story."), .records = &fixture_records, .entity_section = .present };
}

test "a plan covers each behavioural record and no entity, assumption or non-goal, and writes by the record's role" {
    try testing.expectEqual(@as(usize, 3), count(fixture()));
    inline for (comptime std.meta.tags(spec.Kind)) |kind| {
        // A scenario is verified, a requirement or a behaviour is designed, and the rest are skipped.
        try testing.expectEqual(@as(?Write, switch (kind) {
            .acceptance_criterion, .edge_case => .verification,
            .functional_requirement, .business_rule, .user_visible_outcome, .prohibited_behavior => .design,
            .assumption, .non_goal, .entity => null,
        }), writes(kind));
        try testing.expectEqual(kind != .assumption and kind != .non_goal and kind != .entity, covers(kind));
    }
    // An unrelated document: no covered record at all.
    var scope: [1]spec.CapturedRecord = .{sample(.non_goal, 1, .{ .non_goal = .{ .text = scalar("Not this.") } })};
    try testing.expectEqual(@as(usize, 0), count(.{ .display_name = scalar("X"), .primary_user_story = scalar("Y"), .records = &scope, .entity_section = .omitted }));
}

test "an answer is admitted only with one written row for each covered record and principle file, in any order" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // Two records and one principle file: the file's row is the one after the records', whatever order the rows come in.
    const admitted = try admit(a, 2, 1, "{\"approach\":\"Build it.\",\"coverage\":[{\"number\":3,\"text\":\"P\"},{\"number\":2,\"text\":\"B\"},{\"number\":1,\"text\":\"A\"}]}");
    try testing.expectEqualStrings("Build it.", admitted.approach);
    try testing.expectEqualStrings("A", admitted.texts[0]);
    try testing.expectEqualStrings("B", admitted.texts[1]);
    try testing.expectEqualStrings("P", admitted.texts[2]);
    // A project with no principle file answers for the records alone.
    const records_only = "{\"approach\":\"Build it.\",\"coverage\":[{\"number\":1,\"text\":\"A\"},{\"number\":2,\"text\":\"B\"}]}";
    try testing.expectEqual(@as(usize, 2), (try admit(a, 2, 0, records_only)).texts.len);
    try testing.expect((try admission(a, 2, 0, records_only)) == .admitted);
    try testing.expect((try admission(a, 2, 1, "{\"approach\":\"Build it.\",\"coverage\":[]}")) == .invalid);
    // One rejection for each rule: the row count, each number once, a foreign number, written text, and a closed shape. A
    // principle file whose row is missing or repeated is rejected like a record's, and so is a row for a file the project
    // doesn't have.
    for ([_][]const u8{
        records_only,
        "{\"approach\":\"x\",\"coverage\":[{\"number\":1,\"text\":\"A\"},{\"number\":2,\"text\":\"B\"},{\"number\":2,\"text\":\"P\"}]}",
        "{\"approach\":\"x\",\"coverage\":[{\"number\":1,\"text\":\"A\"},{\"number\":2,\"text\":\"B\"},{\"number\":4,\"text\":\"P\"}]}",
        "{\"approach\":\"x\",\"coverage\":[{\"number\":0,\"text\":\"A\"},{\"number\":2,\"text\":\"B\"},{\"number\":3,\"text\":\"P\"}]}",
        "{\"approach\":\"x\",\"coverage\":[{\"number\":1,\"text\":\"A\"},{\"number\":2,\"text\":\"B\"},{\"number\":3,\"text\":\"\\n\"}]}",
        "{\"approach\":\"x\",\"coverage\":[{\"number\":1,\"text\":\"A\",\"design\":\"D\"},{\"number\":2,\"text\":\"B\"},{\"number\":3,\"text\":\"P\"}]}",
        "not json",
    }) |bytes| try testing.expectError(error.InvalidPlan, admit(a, 2, 1, bytes));
    try testing.expectError(error.InvalidPlan, admit(a, 2, 0, "{\"approach\":\"x\",\"coverage\":[{\"number\":1,\"text\":\"A\"},{\"number\":2,\"text\":\"B\"},{\"number\":3,\"text\":\"P\"}]}"));
}

test "one answer holds at most as many rows as a choice set has members" {
    try testing.expect(rowsFit(0, 0) and rowsFit(1000, 24) and rowsFit(1, max_rows - 1));
    try testing.expect(!rowsFit(max_rows, 1) and !rowsFit(1, max_rows) and !rowsFit(max_rows - 5, 6));
}

test "a plan renders the specification's own text, the model's text escaped, and the same bytes every time" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // The texts in document order: the criterion's verification, then the requirement's and the rule's designs.
    const texts = [_][]const u8{ "Run it <b>now</b>.", "Start the app.\n\n# Not a heading\n- not a list", "D3" };
    const plan: Plan = .{ .approach = "One module.", .texts = &texts };
    const first = try render(a, fixture(), &.{}, plan);
    try testing.expectEqualStrings(first, try render(a, fixture(), &.{}, plan));
    // Designs first, then verifications; each record once, as the specification prints it, in the section of what it is
    // written for. The skipped kinds do not appear, and with no principle file there is no principle section.
    try testing.expectEqualStrings("# Implementation Plan: Loans\n\n## Approach\n\nOne module.\n\n" ++
        "## Design\n\n### FR-001\n\n- **FR-001**: The app must start.\n\nStart the app.\n\n\\# Not a heading\n\n\\- not a list\n\n" ++
        "### BR-001\n\n- **BR-001**: Only once.\n\nD3\n\n" ++
        "## Verification\n\n### AC-001\n\n- **AC-001**: **When** The app starts. **Then** It displays Hi.\n\nRun it \\<b\\>now\\</b\\>.\n", first);
    try testing.expect(std.mem.indexOf(u8, first, "AS-001") == null and std.mem.indexOf(u8, first, "EN-001") == null);
    try testing.expect(std.mem.indexOf(u8, first, "## Principles") == null);
    // Each principle file after the records, as its path in inline code and followed by the text written for it, in the
    // registry's order, and its own text never printed. Model text for a file is escaped like any other.
    const with_files = [_][]const u8{ "Run it <b>now</b>.", "Start the app.", "D3", "Meets it.\n# Not a heading", "Does not apply." };
    const principled = try render(a, fixture(), &.{ "core.md", "docs/p_1.md" }, .{ .approach = "One module.", .texts = &with_files });
    try testing.expectEqualStrings("# Implementation Plan: Loans\n\n## Approach\n\nOne module.\n\n" ++
        "## Design\n\n### FR-001\n\n- **FR-001**: The app must start.\n\nStart the app.\n\n" ++
        "### BR-001\n\n- **BR-001**: Only once.\n\nD3\n\n" ++
        "## Verification\n\n### AC-001\n\n- **AC-001**: **When** The app starts. **Then** It displays Hi.\n\nRun it \\<b\\>now\\</b\\>.\n\n" ++
        "## Principles\n\n### `core.md`\n\nMeets it.\n\n\\# Not a heading\n\n### `docs/p_1.md`\n\nDoes not apply.\n", principled);
    var only_scenario: [1]spec.CapturedRecord = .{fixture_records[0]};
    const alone = try render(a, .{ .display_name = scalar("X"), .primary_user_story = scalar("Y"), .records = &only_scenario, .entity_section = .omitted }, &.{}, .{ .approach = "A.", .texts = &.{"V."} });
    // A section that nothing belongs to is not written.
    try testing.expect(std.mem.indexOf(u8, alone, "## Design") == null and std.mem.indexOf(u8, alone, "## Verification\n\n### AC-001\n\n") != null);
    // A plan whose texts do not match the covered records and files, an approach that is blank, or a file without a path is
    // not rendered.
    try testing.expectError(error.InvalidPlan, render(a, fixture(), &.{}, .{ .approach = "x", .texts = texts[0..2] }));
    try testing.expectError(error.InvalidPlan, render(a, fixture(), &.{}, .{ .approach = " ", .texts = &texts }));
    try testing.expectError(error.InvalidPlan, render(a, fixture(), &.{"core.md"}, plan));
    try testing.expectError(error.InvalidPlan, render(a, fixture(), &.{ "core.md", "p1.md", "p2.md" }, .{ .approach = "x", .texts = &with_files }));
    // A file's path is a validated relative path: an empty one, or one with a line break, is not rendered.
    for ([_][]const u8{ "", "docs\nx.md", "/core.md" }) |path| {
        try testing.expectError(error.InvalidPlan, render(a, fixture(), &.{ "core.md", path }, .{ .approach = "x", .texts = &with_files }));
    }
    // A path with a backtick in it is still one inline code span: the fence is one longer than the longest run.
    const odd = try render(a, fixture(), &.{ "core.md", "a`b.md" }, .{ .approach = "x", .texts = &with_files });
    try testing.expect(std.mem.indexOf(u8, odd, "### ``a`b.md``\n\nDoes not apply.\n") != null);
}
