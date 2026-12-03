//! The Plan workflow's values. A plan covers each behavioural record of a published specification with one text that the
//! model writes, a design for a requirement or behaviour and a verification for a scenario, and quotes the record as
//! `spec.md` prints it, so no requirement text is the model's. The answer holds a list for each kind of text, so the kind of
//! every text is the name of the list it is in. The model never names a record or chooses what it writes for it: it numbers
//! its rows within a list, and the engine owns which record each number is and what its text is.
const std = @import("std");
const spec = @import("specification.zig");
const markdown = @import("specification_markdown.zig");
const code_spans = @import("markdown_code_spans.zig");
const schema = @import("model_result_schema.zig");
const json = @import("model_candidate_json.zig");

pub const Error = markdown.Error || error{InvalidPlan};

/// A choice set holds at most this many members (ADR 0006), so a list of the answer holds at most this many rows.
pub const max_rows: usize = schema.max_choices;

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
    const records = shape(document);
    return records.designs + records.verifications;
}

/// How many rows each list of an answer holds: a design for each requirement and behaviour record and a verification for
/// each scenario record.
pub const Shape = struct { designs: usize, verifications: usize };

/// The lists of the answer for `document`.
pub fn shape(document: spec.CapturedDocument) Shape {
    var result: Shape = .{ .designs = 0, .verifications = 0 };
    for (document.records) |record| {
        switch (writes(std.meta.activeTag(record.content)) orelse continue) {
            .design => result.designs += 1,
            .verification => result.verifications += 1,
        }
    }
    return result;
}

/// Whether each list of the answer for `document` fits one choice set. A document that doesn't has more records of one
/// role than an answer can number.
pub fn fits(document: spec.CapturedDocument) bool {
    const records = shape(document);
    return records.designs <= max_rows and records.verifications <= max_rows;
}

/// One row of a list of the model's answer. `number` is the position, counted from one, of a record in document order among
/// the records written for in that list. `text` is what the list's kind of text says of it.
pub const Row = struct { number: u32, text: []const u8 };
/// What the model writes: an approach for the whole specification and a list of rows for each kind of text.
pub const Response = struct { approach: []const u8, designs: []const Row, verifications: []const Row };

/// An admitted answer. In each list the text at `index` belongs to the row numbered `index + 1`, whatever order the answer
/// wrote its rows in: the record at that position among the records written for in that list.
pub const Plan = struct {
    approach: []const u8,
    designs: []const []const u8,
    verifications: []const []const u8,

    /// The texts of the list a kind of text is written in.
    pub fn texts(self: Plan, write: Write) []const []const u8 {
        return switch (write) {
            .design => self.designs,
            .verification => self.verifications,
        };
    }
};

/// The admitted plan for an answer of the given `rows` shape. The answer passed the request's schema admission, which holds
/// each number of a list exactly once, before this runs; this repeats that membership so the plan never rests on it alone,
/// and refuses text that is only whitespace. The caller owns an arena: the result lives until it is released.
pub fn admit(allocator: std.mem.Allocator, rows: Shape, bytes: []const u8) Error!Plan {
    const response = json.decode(Response, allocator, bytes) catch |err| return if (err == error.OutOfMemory) error.OutOfMemory else error.InvalidPlan;
    if (!written(response.approach)) return error.InvalidPlan;
    return .{
        .approach = response.approach,
        .designs = try list(allocator, response.designs, rows.designs),
        .verifications = try list(allocator, response.verifications, rows.verifications),
    };
}

/// The texts of one list, by row number: the list holds exactly `expected` rows, each number once, each written.
fn list(allocator: std.mem.Allocator, rows: []const Row, expected: usize) Error![]const []const u8 {
    if (rows.len != expected) return error.InvalidPlan;
    const texts = try allocator.alloc([]const u8, expected);
    const seen = try allocator.alloc(bool, expected);
    @memset(seen, false);
    for (rows) |row| {
        if (row.number == 0 or row.number > expected or seen[row.number - 1] or !written(row.text)) return error.InvalidPlan;
        seen[row.number - 1] = true;
        texts[row.number - 1] = row.text;
    }
    return texts;
}

/// What admission makes of an answer: the plan, or that no plan can be made from it. A rejected answer is an expected
/// result of a model that wrote something the schema permits, such as whitespace for a design; the run ends invalid.
pub const Admission = union(enum) { admitted: Plan, invalid };

/// `admit`, with an answer that is no plan as a result and every other failure as an error.
pub fn admission(allocator: std.mem.Allocator, rows: Shape, bytes: []const u8) std.mem.Allocator.Error!Admission {
    return .{ .admitted = admit(allocator, rows, bytes) catch |err| return switch (err) {
        error.OutOfMemory => error.OutOfMemory,
        else => .invalid,
    } };
}

fn written(text: []const u8) bool {
    return std.mem.trim(u8, text, " \t\r\n").len != 0;
}

/// `plan.md`: the approach, then a section of designs and a section of verifications. Each covered record appears once, in
/// its own section, as `spec.md` prints it and followed by the text written for it, in document order. A section nothing
/// belongs to is not written. The same inputs render the same bytes. Model text is written one paragraph to a line: its
/// inline code spans as inline code and every other byte through the specification codec's escape table, so it can open no
/// heading, list or markup of its own.
pub fn render(allocator: std.mem.Allocator, document: spec.CapturedDocument, plan: Plan) Error![]const u8 {
    try spec.validateDocument(document, true);
    const rows = shape(document);
    if (plan.designs.len != rows.designs or plan.verifications.len != rows.verifications or !written(plan.approach)) return error.InvalidPlan;
    var out: std.Io.Writer.Allocating = .init(allocator);
    errdefer out.deinit();
    const w = &out.writer;
    try put(w, "# Implementation Plan: ");
    try markdown.headingText(w, document.display_name);
    try put(w, "\n\n## Approach\n\n");
    try paragraphs(allocator, w, plan.approach);
    inline for (comptime std.enums.values(Write)) |section| {
        var heading = false;
        var index: usize = 0;
        for (document.records) |record| {
            const kind = std.meta.activeTag(record.content);
            if ((writes(kind) orelse continue) != section) continue;
            defer index += 1;
            if (!heading) {
                try put(w, comptime "## " ++ title(section) ++ "\n\n");
                heading = true;
            }
            try put(w, "### ");
            try markdown.identity(w, record.id.?);
            try put(w, "\n\n");
            try markdown.recordBlock(w, record);
            try paragraphs(allocator, w, plan.texts(section)[index]);
        }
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

/// Each non-blank line as one paragraph (ADR 0049 Decision 4): each inline code span the shared scan finds in it, which is
/// Markdown's own syntax and judges no meaning, as inline code, and every byte between spans through the escape table.
/// A backtick that no equal run closes stays text, so it is escaped. A line ends at a carriage return, a line feed or both,
/// as Markdown reads it, so no line holds a break that a span could print raw.
fn paragraphs(allocator: std.mem.Allocator, w: *std.Io.Writer, bytes: []const u8) Error!void {
    var lines = std.mem.splitAny(u8, bytes, "\r\n");
    while (lines.next()) |raw| {
        const line = std.mem.trim(u8, raw, " \t");
        if (line.len == 0) continue;
        const parts = code_spans.pieces(allocator, line) catch |err| switch (err) {
            error.OutOfMemory => return error.OutOfMemory,
            error.LineBreak, error.InvalidSpan => return error.InvalidPlan,
        };
        defer allocator.free(parts);
        for (parts, 0..) |part, index| switch (part) {
            .text => |text| try markdown.literal(w, text, if (index == 0) .block_start else .inline_text),
            .code => |code| try markdown.code(w, code),
        };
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
    // Two requirements or behaviours are designed and one scenario is verified.
    try testing.expectEqualDeep(Shape{ .designs = 2, .verifications = 1 }, shape(fixture()));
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

/// An answer with the given lists, each already a JSON array of rows.
fn answerOf(a: std.mem.Allocator, approach: []const u8, designs: []const u8, verifications: []const u8) ![]const u8 {
    return std.fmt.allocPrint(a, "{{\"approach\":\"{s}\",\"designs\":{s},\"verifications\":{s}}}", .{ approach, designs, verifications });
}

test "an answer is admitted only with one written row for each record in its list, in any order" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // Two designs and one verification: each list numbers its own rows from one, whatever order they come in.
    const rows: Shape = .{ .designs = 2, .verifications = 1 };
    const complete = try answerOf(a, "Build it.", "[{\"number\":2,\"text\":\"B\"},{\"number\":1,\"text\":\"A\"}]", "[{\"number\":1,\"text\":\"V\"}]");
    const admitted = try admit(a, rows, complete);
    try testing.expectEqualStrings("Build it.", admitted.approach);
    try testing.expectEqualStrings("A", admitted.designs[0]);
    try testing.expectEqualStrings("B", admitted.designs[1]);
    try testing.expectEqualStrings("V", admitted.verifications[0]);
    try testing.expectEqualStrings("V", admitted.texts(.verification)[0]);
    try testing.expect((try admission(a, rows, complete)) == .admitted);
    // A list nothing belongs to is empty, and only empty: a specification with only scenarios.
    const scenarios_only = try answerOf(a, "Build it.", "[]", "[{\"number\":1,\"text\":\"V\"}]");
    try testing.expectEqual(@as(usize, 0), (try admit(a, .{ .designs = 0, .verifications = 1 }, scenarios_only)).designs.len);
    try testing.expect((try admission(a, .{ .designs = 1, .verifications = 1 }, scenarios_only)) == .invalid);
    // One rejection for each rule, in each list: the row count, each number once, a foreign number, written text and a closed
    // shape. A text of the wrong kind is a row in the wrong list, so it is a missing row in one list and a foreign or extra
    // row in the other.
    const design = "[{\"number\":1,\"text\":\"A\"},{\"number\":2,\"text\":\"B\"}]";
    const verification = "[{\"number\":1,\"text\":\"V\"}]";
    for ([_][]const u8{
        try answerOf(a, "x", "[{\"number\":1,\"text\":\"A\"}]", verification),
        try answerOf(a, "x", "[{\"number\":1,\"text\":\"A\"},{\"number\":1,\"text\":\"B\"}]", verification),
        try answerOf(a, "x", "[{\"number\":1,\"text\":\"A\"},{\"number\":3,\"text\":\"B\"}]", verification),
        try answerOf(a, "x", "[{\"number\":0,\"text\":\"A\"},{\"number\":2,\"text\":\"B\"}]", verification),
        try answerOf(a, "x", design, "[{\"number\":2,\"text\":\"V\"}]"),
        try answerOf(a, "x", design, "[]"),
        try answerOf(a, "x", design, "[{\"number\":1,\"text\":\"V\"},{\"number\":2,\"text\":\"W\"}]"),
        try answerOf(a, "x", design, "[{\"number\":1,\"text\":\"\\n\"}]"),
        try answerOf(a, " ", design, verification),
        try answerOf(a, "x", "[{\"number\":1,\"text\":\"A\",\"kind\":\"design\"},{\"number\":2,\"text\":\"B\"}]", verification),
        "{\"approach\":\"x\",\"designs\":[{\"number\":1,\"text\":\"A\"},{\"number\":2,\"text\":\"B\"}],\"verifications\":[{\"number\":1,\"text\":\"V\"}],\"principles\":[]}",
        "{\"approach\":\"x\",\"coverage\":[{\"number\":1,\"text\":\"A\"}]}",
        "{\"approach\":\"x\",\"designs\":[],\"verifications\":[]}",
        "not json",
    }) |bytes| try testing.expectError(error.InvalidPlan, admit(a, rows, bytes));
}

test "each list of an answer is bounded by one choice set, whatever the other holds" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const designs = try a.alloc(spec.CapturedRecord, max_rows + 1);
    for (designs, 1..) |*record, ordinal| record.* = sample(.functional_requirement, @intCast(ordinal), .{ .functional_requirement = .{ .text = scalar("A.") } });
    const verifications = try a.alloc(spec.CapturedRecord, max_rows + 1);
    for (verifications, 1..) |*record, ordinal| record.* = sample(.acceptance_criterion, @intCast(ordinal), .{ .acceptance_criterion = .{ .when = scalar("W."), .then = scalar("T.") } });
    const document = struct {
        fn of(records: []const spec.CapturedRecord) spec.CapturedDocument {
            return .{ .display_name = scalar("X"), .primary_user_story = scalar("Y"), .records = records, .entity_section = .omitted };
        }
    }.of;
    // One list full and the other full too: together twice the bound, and each fits.
    try testing.expect(fits(document(try std.mem.concat(a, spec.CapturedRecord, &.{ designs[0..max_rows], verifications[0..max_rows] }))));
    // One list over its bound is too many whichever list it is, and the other list's room doesn't make up for it.
    try testing.expect(!fits(document(designs)));
    try testing.expect(!fits(document(verifications)));
    try testing.expect(!fits(document(try std.mem.concat(a, spec.CapturedRecord, &.{ designs, verifications[0..1] }))));
    try testing.expect(!fits(document(try std.mem.concat(a, spec.CapturedRecord, &.{ designs[0..1], verifications }))));
    try testing.expect(fits(document(&.{})));
}

test "a plan renders the specification's own text, the model's text escaped, and the same bytes every time" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // The requirement's and the rule's designs in document order, then the criterion's verification.
    const designs = [_][]const u8{ "Start the app.\n\n# Not a heading\n- not a list", "D3" };
    const verifications = [_][]const u8{"Run it <b>now</b>."};
    const plan: Plan = .{ .approach = "One module.", .designs = &designs, .verifications = &verifications };
    const first = try render(a, fixture(), plan);
    try testing.expectEqualStrings(first, try render(a, fixture(), plan));
    // Designs first, then verifications; each record once, as the specification prints it, in the section of what it is
    // written for. The skipped kinds do not appear.
    try testing.expectEqualStrings("# Implementation Plan: Loans\n\n## Approach\n\nOne module.\n\n" ++
        "## Design\n\n### FR-001\n\n- **FR-001**: The app must start.\n\nStart the app.\n\n\\# Not a heading\n\n\\- not a list\n\n" ++
        "### BR-001\n\n- **BR-001**: Only once.\n\nD3\n\n" ++
        "## Verification\n\n### AC-001\n\n- **AC-001**: **When** The app starts. **Then** It displays Hi.\n\nRun it \\<b\\>now\\</b\\>.\n", first);
    try testing.expect(std.mem.indexOf(u8, first, "AS-001") == null and std.mem.indexOf(u8, first, "EN-001") == null);
    var only_scenario: [1]spec.CapturedRecord = .{fixture_records[0]};
    const alone = try render(a, .{ .display_name = scalar("X"), .primary_user_story = scalar("Y"), .records = &only_scenario, .entity_section = .omitted }, .{ .approach = "A.", .designs = &.{}, .verifications = &.{"V."} });
    // A section that nothing belongs to is not written.
    try testing.expect(std.mem.indexOf(u8, alone, "## Design") == null and std.mem.indexOf(u8, alone, "## Verification\n\n### AC-001\n\n") != null);
    // A plan whose lists do not match the records, or an approach that is blank, is not rendered, and a list of the wrong
    // kind is no better than a missing one.
    try testing.expectError(error.InvalidPlan, render(a, fixture(), .{ .approach = "x", .designs = designs[0..1], .verifications = &verifications }));
    try testing.expectError(error.InvalidPlan, render(a, fixture(), .{ .approach = "x", .designs = &verifications, .verifications = &designs }));
    try testing.expectError(error.InvalidPlan, render(a, fixture(), .{ .approach = " ", .designs = &designs, .verifications = &verifications }));
}

test "a plan prints the inline code spans of the model's text as inline code and escapes every other byte" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // A loan's exact message and a gallery's, in the approach, a design and a verification. The markup inside a span is its
    // own bytes. A longer delimiter holds a backtick, a backtick that no equal run closes stays text, and a line that opens
    // with a span, or with a list marker before one, can still open no block.
    const designs = [_][]const u8{
        "Show `Loan renewed!` and <b>the date</b>.",
        "Keep `a_b*c<d>` as written; a ``x`y`` span holds a backtick, a lone ` does not.",
    };
    const verifications = [_][]const u8{"- `Out of stock.` is shown\n`Only` this"};
    const plan: Plan = .{ .approach = "Build `Greeter` once.", .designs = &designs, .verifications = &verifications };
    try testing.expectEqualStrings("# Implementation Plan: Loans\n\n## Approach\n\nBuild `Greeter` once.\n\n" ++
        "## Design\n\n### FR-001\n\n- **FR-001**: The app must start.\n\nShow `Loan renewed!` and \\<b\\>the date\\</b\\>.\n\n" ++
        "### BR-001\n\n- **BR-001**: Only once.\n\nKeep `a_b*c<d>` as written; a ``x`y`` span holds a backtick, a lone \\` does not.\n\n" ++
        "## Verification\n\n### AC-001\n\n- **AC-001**: **When** The app starts. **Then** It displays Hi.\n\n\\- `Out of stock.` is shown\n\n`Only` this\n", try render(a, fixture(), plan));
    // A text with no span is escaped as before, a backtick that is escaped is text, and a line that is a fence is no span.
    const plain = [_][]const u8{ "a\\`b` c", "```" };
    const rendered = try render(a, fixture(), .{ .approach = "x", .designs = &plain, .verifications = &verifications });
    try testing.expect(std.mem.indexOf(u8, rendered, "a\\\\\\`b\\` c\n\n") != null);
    try testing.expect(std.mem.indexOf(u8, rendered, "\\`\\`\\`\n\n") != null);
    // A carriage return ends a line as a line feed does, so no span carries one: each line is a paragraph of its own and
    // opens no block, whatever it begins with.
    const breaks = [_][]const u8{ "Show `a\r- b` now", "Then\r> quote\r\n1. item" };
    const broken = try render(a, fixture(), .{ .approach = "x", .designs = &breaks, .verifications = &verifications });
    try testing.expect(std.mem.indexOfScalar(u8, broken, '\r') == null);
    try testing.expect(std.mem.indexOf(u8, broken, "Show \\`a\n\n\\- b\\` now\n\n") != null);
    try testing.expect(std.mem.indexOf(u8, broken, "Then\n\n\\> quote\n\n1\\. item\n\n") != null);
}

test "every text of backticks, backslashes, letters, spaces, line breaks and block markers renders as paragraphs whose code spans are the spans a reader finds" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const alphabet = "`\\a \r->";
    const before = "# Implementation Plan: Loans\n\n## Approach\n\n";
    var bytes: [5]u8 = undefined;
    for (1..bytes.len + 1) |length| {
        for (0..std.math.pow(usize, alphabet.len, length)) |number| {
            var rest = number;
            for (bytes[0..length]) |*byte| {
                byte.* = alphabet[rest % alphabet.len];
                rest /= alphabet.len;
            }
            const text = bytes[0..length];
            if (!written(text)) continue;
            _ = arena.reset(.retain_capacity);
            const a = arena.allocator();
            const rendered = try render(a, fixture(), .{ .approach = text, .designs = &.{ "D1", "D2" }, .verifications = &.{"V"} });
            // No carriage return reaches the file: a reader would read it as a line end that opens a block.
            try testing.expect(std.mem.indexOfScalar(u8, rendered, '\r') == null);
            const approach = rendered[before.len..std.mem.indexOf(u8, rendered, "\n\n## Design").?];
            var spans: usize = 0;
            var lines = std.mem.splitAny(u8, text, "\r\n");
            while (lines.next()) |raw| {
                for (try code_spans.pieces(a, std.mem.trim(u8, raw, " \t"))) |part| spans += @intFromBool(part == .code);
            }
            // The approach reads back with the spans the engine wrote and no other: no escaped backtick opens one.
            try testing.expectEqual(spans, (try code_spans.scan(a, approach)).len);
        }
    }
}
