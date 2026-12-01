//! The Plan workflow's values. A plan covers each behavioural record of a published specification with one design and one
//! verification that the model writes, and quotes the record as `spec.md` prints it, so no requirement text is the
//! model's. The model never names a record: it numbers its rows, and the engine owns which record each number is.
const std = @import("std");
const spec = @import("specification.zig");
const markdown = @import("specification_markdown.zig");
const schema = @import("model_result_schema.zig");
const json = @import("model_candidate_json.zig");

pub const Error = markdown.Error || error{InvalidPlan};

/// A choice set holds at most this many members (ADR 0006), so a plan covers at most this many records.
pub const max_rows: usize = schema.max_choices;

/// Whether a plan covers records of this kind: every record that states behaviour, a requirement or a scenario.
/// Entities, assumptions and non-goals state none.
pub fn covers(kind: spec.Kind) bool {
    return switch (kind) {
        .acceptance_criterion, .edge_case, .functional_requirement, .business_rule, .user_visible_outcome, .prohibited_behavior => true,
        .assumption, .non_goal, .entity => false,
    };
}

/// How many records of the document a plan covers.
pub fn count(document: spec.CapturedDocument) usize {
    var covered: usize = 0;
    for (document.records) |record| covered += @intFromBool(covers(std.meta.activeTag(record.content)));
    return covered;
}

/// One row of the model's answer. `number` is the position of a covered record, counted from one in document order.
pub const Row = struct { number: u32, design: []const u8, verification: []const u8 };
/// What the model writes: an approach for the whole specification and one row for each covered record.
pub const Response = struct { approach: []const u8, coverage: []const Row };

pub const Text = struct { design: []const u8, verification: []const u8 };
/// An admitted answer. `rows[index]` belongs to the covered record at `index` in document order, whatever order the
/// answer wrote its rows in.
pub const Plan = struct { approach: []const u8, rows: []const Text };

/// The admitted plan for `count` covered records. The answer passed the request's schema admission, which holds each
/// number exactly once, before this runs; this repeats that membership so the plan never rests on it alone, and refuses
/// text that is only whitespace. The caller owns an arena: the result lives until it is released.
pub fn admit(allocator: std.mem.Allocator, covered: usize, bytes: []const u8) Error!Plan {
    const response = json.decode(Response, allocator, bytes) catch |err| return if (err == error.OutOfMemory) error.OutOfMemory else error.InvalidPlan;
    if (!written(response.approach) or response.coverage.len != covered) return error.InvalidPlan;
    const rows = try allocator.alloc(Text, covered);
    const seen = try allocator.alloc(bool, covered);
    @memset(seen, false);
    for (response.coverage) |row| {
        if (row.number == 0 or row.number > covered or seen[row.number - 1] or !written(row.design) or !written(row.verification)) return error.InvalidPlan;
        seen[row.number - 1] = true;
        rows[row.number - 1] = .{ .design = row.design, .verification = row.verification };
    }
    return .{ .approach = response.approach, .rows = rows };
}

/// What admission makes of an answer: the plan, or that no plan can be made from it. A rejected answer is an expected
/// result of a model that wrote something the schema permits, such as whitespace for a design; the run ends invalid.
pub const Admission = union(enum) { admitted: Plan, invalid };

/// `admit`, with an answer that is no plan as a result and every other failure as an error.
pub fn admission(allocator: std.mem.Allocator, covered: usize, bytes: []const u8) std.mem.Allocator.Error!Admission {
    return .{ .admitted = admit(allocator, covered, bytes) catch |err| return switch (err) {
        error.OutOfMemory => error.OutOfMemory,
        else => .invalid,
    } };
}

fn written(text: []const u8) bool {
    return std.mem.trim(u8, text, " \t\r\n").len != 0;
}

/// `plan.md`: the approach, then each covered record as `spec.md` prints it, followed by its design and verification.
/// The same inputs render the same bytes. Model text is escaped by the specification codec and written one paragraph to
/// a line, so it can open no heading, list or markup of its own.
pub fn render(allocator: std.mem.Allocator, document: spec.CapturedDocument, plan: Plan) Error![]const u8 {
    try spec.validateDocument(document, true);
    if (plan.rows.len != count(document) or !written(plan.approach)) return error.InvalidPlan;
    var out: std.Io.Writer.Allocating = .init(allocator);
    errdefer out.deinit();
    const w = &out.writer;
    try put(w, "# Implementation Plan: ");
    try markdown.headingText(w, document.display_name);
    try put(w, "\n\n## Approach\n\n");
    try paragraphs(w, plan.approach);
    try put(w, "## Coverage\n\n");
    var index: usize = 0;
    for (document.records) |record| {
        if (!covers(std.meta.activeTag(record.content))) continue;
        const row = plan.rows[index];
        index += 1;
        try put(w, "### ");
        try markdown.identity(w, record.id.?);
        try put(w, "\n\n");
        try markdown.recordBlock(w, record);
        try put(w, "**Design**\n\n");
        try paragraphs(w, row.design);
        try put(w, "**Verification**\n\n");
        try paragraphs(w, row.verification);
    }
    // Every block ends with a blank line; the document ends after one line.
    const bytes = try out.toOwnedSlice();
    defer allocator.free(bytes);
    return allocator.dupe(u8, bytes[0 .. bytes.len - 1]);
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

test "a plan covers each behavioural record and no entity, assumption or non-goal" {
    try testing.expectEqual(@as(usize, 3), count(fixture()));
    inline for (comptime std.meta.tags(spec.Kind)) |kind| {
        try testing.expectEqual(switch (kind) {
            .assumption, .non_goal, .entity => false,
            else => true,
        }, covers(kind));
    }
    // An unrelated document: no covered record at all.
    var scope: [1]spec.CapturedRecord = .{sample(.non_goal, 1, .{ .non_goal = .{ .text = scalar("Not this.") } })};
    try testing.expectEqual(@as(usize, 0), count(.{ .display_name = scalar("X"), .primary_user_story = scalar("Y"), .records = &scope, .entity_section = .omitted }));
}

test "an answer is admitted only with one written row for each covered record, in any order" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const admitted = try admit(a, 2, "{\"approach\":\"Build it.\",\"coverage\":[{\"number\":2,\"design\":\"B\",\"verification\":\"Vb\"},{\"number\":1,\"design\":\"A\",\"verification\":\"Va\"}]}");
    try testing.expectEqualStrings("Build it.", admitted.approach);
    try testing.expectEqualStrings("A", admitted.rows[0].design);
    try testing.expectEqualStrings("Vb", admitted.rows[1].verification);
    try testing.expect((try admission(a, 2, "{\"approach\":\"Build it.\",\"coverage\":[{\"number\":1,\"design\":\"A\",\"verification\":\"V\"},{\"number\":2,\"design\":\"B\",\"verification\":\"W\"}]}")) == .admitted);
    try testing.expect((try admission(a, 2, "{\"approach\":\"Build it.\",\"coverage\":[]}")) == .invalid);
    // One rejection for each rule: the row count, each number once, written text, and a closed shape.
    for ([_][]const u8{
        "{\"approach\":\"x\",\"coverage\":[{\"number\":1,\"design\":\"A\",\"verification\":\"V\"}]}",
        "{\"approach\":\"x\",\"coverage\":[{\"number\":1,\"design\":\"A\",\"verification\":\"V\"},{\"number\":1,\"design\":\"B\",\"verification\":\"W\"}]}",
        "{\"approach\":\"x\",\"coverage\":[{\"number\":1,\"design\":\"\\n\",\"verification\":\"V\"},{\"number\":2,\"design\":\"B\",\"verification\":\"W\"}]}",
        "not json",
    }) |bytes| try testing.expectError(error.InvalidPlan, admit(a, 2, bytes));
}

test "a plan renders the specification's own text, the model's text escaped, and the same bytes every time" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const rows = [_]Text{
        .{ .design = "Start the app.\n\n# Not a heading\n- not a list", .verification = "Run it <b>now</b>." },
        .{ .design = "D2", .verification = "V2" },
        .{ .design = "D3", .verification = "V3" },
    };
    const plan: Plan = .{ .approach = "One module.", .rows = &rows };
    const first = try render(a, fixture(), plan);
    try testing.expectEqualStrings(first, try render(a, fixture(), plan));
    try testing.expect(std.mem.startsWith(u8, first, "# Implementation Plan: Loans\n\n## Approach\n\nOne module.\n\n## Coverage\n\n### AC-001\n\n- **AC-001**: **When** The app starts. **Then** It displays Hi.\n\n**Design**\n\nStart the app.\n\n\\# Not a heading\n\n\\- not a list\n\n**Verification**\n\nRun it \\<b\\>now\\</b\\>.\n\n### FR-001\n\n"));
    // Each covered record appears exactly as the specification prints it; the skipped kinds do not appear.
    try testing.expect(std.mem.indexOf(u8, first, "- **FR-001**: The app must start.\n\n**Design**") != null);
    try testing.expect(std.mem.indexOf(u8, first, "AS-001") == null and std.mem.indexOf(u8, first, "EN-001") == null);
    try testing.expect(std.mem.endsWith(u8, first, "V3\n") and !std.mem.endsWith(u8, first, "\n\n"));
    // A plan whose rows do not match the covered records, or an approach that is blank, is not rendered.
    try testing.expectError(error.InvalidPlan, render(a, fixture(), .{ .approach = "x", .rows = rows[0..2] }));
    try testing.expectError(error.InvalidPlan, render(a, fixture(), .{ .approach = " ", .rows = &rows }));
}
