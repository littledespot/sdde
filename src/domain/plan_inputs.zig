//! What a plan is made from: the published specification, parsed, and the closed forms that answered its questions.
//! A plan reads nothing else of the feature: not the reference, and not the clarification state, which the output
//! writer rechecks as opaque bytes and no plan decision rests on.
const std = @import("std");
const spec = @import("specification.zig");
const markdown = @import("specification_markdown.zig");
const clarification = @import("clarification_inputs.zig");
const clarification_form = @import("clarification_form.zig");
const plan = @import("plan.zig");

/// A closed form of the specification's questions: its label, the question, the options the answer chose among (empty for
/// a free-text answer) and the answer given. The form is user-facing text to a plan, as the specification is.
pub const Form = struct { id: []const u8, question: []const u8, options: []const u8, answer: []const u8 };

pub const Inputs = struct {
    specification: spec.CapturedDocument,
    /// The exact bytes `specification` was parsed from: what the output writer rechecks before each write, so a write is
    /// stopped when the specification is no longer the one the gate read.
    specification_bytes: []const u8,
    forms: []const Form,
    /// What the plan is made from: the lowercase hex SHA-256 of the specification's bytes and of each closed form's.
    /// It is the owner state of the plan's model request.
    state: [64]u8,
};

/// Why the inputs can't be planned from. Each is an expected result: the run ends blocked with the cause.
pub const Rejection = enum {
    /// The feature holds no published `spec.md`.
    specification_missing,
    /// `spec.md` doesn't parse, or a record in it has no ID.
    specification_invalid,
    /// A form of the specification's questions requests the status open, a deferral included: the question is unanswered.
    clarification_open,
    /// A form of the specification's questions can't be read as a form: see `clarification_form.read`.
    clarification_unreadable,
    /// The specification has no record a plan covers.
    nothing_to_cover,
    /// The specification has more records to design, or more to verify, than one list of the answer's choice set holds.
    too_many_records,
};

pub const RejectionError = error{ PlanSpecificationMissing, PlanSpecificationInvalid, PlanClarificationOpen, PlanClarificationUnreadable, PlanNothingToCover, PlanTooManyRecords };

pub fn cause(rejection: Rejection) RejectionError {
    return switch (rejection) {
        .specification_missing => error.PlanSpecificationMissing,
        .specification_invalid => error.PlanSpecificationInvalid,
        .clarification_open => error.PlanClarificationOpen,
        .clarification_unreadable => error.PlanClarificationUnreadable,
        .nothing_to_cover => error.PlanNothingToCover,
        .too_many_records => error.PlanTooManyRecords,
    };
}

pub const Result = union(enum) { ready: Inputs, rejected: Rejection };

/// The gate: the published specification parses with every record identified, no form of the specification's questions is
/// open, and there is something to cover. A closed form's question, options and answer go to the plan, and its engine
/// headings, reasons and instruction do not; a cancelled form holds no answer and the audit view of a record the engine
/// resolved holds none either, so both are left out. The caller owns an arena: the result lives until it is released.
pub fn gate(allocator: std.mem.Allocator, specification: ?[]const u8, captures: clarification.Captures) std.mem.Allocator.Error!Result {
    const bytes = specification orelse return .{ .rejected = .specification_missing };
    const document = markdown.parse(allocator, bytes) catch |err| return switch (err) {
        error.OutOfMemory => error.OutOfMemory,
        else => .{ .rejected = .specification_invalid },
    };
    spec.validateDocument(document, true) catch return .{ .rejected = .specification_invalid };
    var forms: std.ArrayList(Form) = .empty;
    var digest: std.crypto.hash.sha2.Sha256 = .init(.{});
    hash(&digest, bytes);
    for (captures.forms) |capture| {
        // A plan's own questions are not the specification's.
        if (capture.id.stage != .spec) continue;
        const read_form = switch (clarification_form.read(capture.bytes) orelse return .{ .rejected = .clarification_unreadable }) {
            // The engine resolved this record itself: no question is open and none was answered.
            .authority_audit => continue,
            .form => |form_text| form_text,
        };
        switch (read_form.status) {
            .open => return .{ .rejected = .clarification_open },
            .cancel => continue,
            .closed => {},
        }
        // A closed form whose question or answer can't be found says nothing a plan can use.
        const regions = clarification_form.answered(read_form.text) orelse return .{ .rejected = .clarification_unreadable };
        const label = capture.id.filename();
        try forms.append(allocator, .{ .id = try allocator.dupe(u8, label[0..3]), .question = regions.question, .options = regions.options, .answer = regions.answer });
        hash(&digest, capture.bytes);
    }
    if (plan.count(document) == 0) return .{ .rejected = .nothing_to_cover };
    if (!plan.fits(document)) return .{ .rejected = .too_many_records };
    const state = std.fmt.bytesToHex(digest.finalResult(), .lower);
    return .{ .ready = .{ .specification = document, .specification_bytes = bytes, .forms = try forms.toOwnedSlice(allocator), .state = state } };
}

/// Each input is length-prefixed, so two inputs can't read as a different split of the same bytes.
fn hash(digest: *std.crypto.hash.sha2.Sha256, bytes: []const u8) void {
    var length: [8]u8 = undefined;
    std.mem.writeInt(u64, &length, bytes.len, .little);
    digest.update(&length);
    digest.update(bytes);
}

const testing = std.testing;

const fixtures = @import("../test_fixtures/clarification_inputs.zig");
const closed_form = @import("../test_fixtures/plan_inputs.zig").closed_form;
const specification_text = @import("../test_fixtures/plan_inputs.zig").specification;

fn form(stage_label: []const u8, bytes: []const u8) clarification.FormCapture {
    return .{ .id = clarification.Id.parse(stage_label).?, .bytes = bytes };
}

/// The file a Spec run writes into the clarification folder for a record the engine resolved by authority.
fn auditView(allocator: std.mem.Allocator) ![]const u8 {
    var resolved = fixtures.record("S01");
    resolved.status = .resolved_by_authority;
    resolved.authority_resolution = "Dropped by an applied answer.";
    return clarification_form.renderAuthorityAudit(allocator, resolved, fixtures.state(&.{resolved}));
}

test "the gate accepts a specification that parses beside closed forms, and names what it is made from" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const forms = [_]clarification.FormCapture{form("S01", closed_form)};
    const ready = (try gate(a, specification_text, .{ .state = "opaque state", .forms = &forms })).ready;
    try testing.expectEqual(@as(usize, 2), plan.count(ready.specification));
    try testing.expectEqualStrings("S01", ready.forms[0].id);
    // The model is given what the form says, and none of the engine's own words.
    try testing.expectEqualStrings("Which?", ready.forms[0].question);
    try testing.expectEqualStrings("- a: First\n- b: Second", ready.forms[0].options);
    try testing.expectEqualStrings("a", ready.forms[0].answer);
    // The state names the specification and the forms, not the clarification state.
    const same = (try gate(a, specification_text, .{ .state = "another state", .forms = &forms })).ready;
    try testing.expectEqualStrings(&ready.state, &same.state);
    const without = (try gate(a, specification_text, .{ .state = null, .forms = &.{} })).ready;
    try testing.expect(!std.mem.eql(u8, &ready.state, &without.state));
    // A form of a plan's own questions is not the specification's.
    const plan_form = [_]clarification.FormCapture{form("P01", "not read at all")};
    try testing.expectEqual(@as(usize, 0), (try gate(a, specification_text, .{ .state = null, .forms = &plan_form })).ready.forms.len);
    // A cancelled question holds no answer: it blocks nothing, goes to no plan and is no part of what the plan is made from.
    const cancelled = [_]clarification.FormCapture{form("S01", try std.mem.replaceOwned(u8, a, closed_form, "requestedStatus: closed", "requestedStatus: cancel"))};
    const left_out = (try gate(a, specification_text, .{ .state = null, .forms = &cancelled })).ready;
    try testing.expectEqual(@as(usize, 0), left_out.forms.len);
    try testing.expectEqualStrings(&without.state, &left_out.state);
    // So is the audit view a Spec run writes for a record the engine resolved: it is no form, and it blocks nothing.
    const audit = [_]clarification.FormCapture{form("S01", try auditView(a))};
    const audited = (try gate(a, specification_text, .{ .state = null, .forms = &audit })).ready;
    try testing.expectEqual(@as(usize, 0), audited.forms.len);
    try testing.expectEqualStrings(&without.state, &audited.state);
}

test "the gate rejects what a plan can't be made from, each with its cause" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const none: clarification.Captures = .{ .state = null, .forms = &.{} };
    try testing.expectEqual(Rejection.specification_missing, (try gate(a, null, none)).rejected);
    try testing.expectEqual(Rejection.specification_invalid, (try gate(a, "not a specification", none)).rejected);
    const without_id = try std.mem.replaceOwned(u8, a, specification_text, "**FR-001**", "**FR**");
    try testing.expectEqual(Rejection.specification_invalid, (try gate(a, without_id, none)).rejected);
    const open = try std.mem.replaceOwned(u8, a, closed_form, "requestedStatus: closed", "requestedStatus: open");
    const open_forms = [_]clarification.FormCapture{form("S01", open)};
    try testing.expectEqual(Rejection.clarification_open, (try gate(a, specification_text, .{ .state = null, .forms = &open_forms })).rejected);
    // A form that can't be read as one is unreadable, never taken for closed: a second status line is a request to be both.
    const twice = [_]clarification.FormCapture{form("S01", try std.mem.replaceOwned(u8, a, closed_form, "requestedStatus: closed", "requestedStatus: closed\nrequestedStatus: open"))};
    try testing.expectEqual(Rejection.clarification_unreadable, (try gate(a, specification_text, .{ .state = null, .forms = &twice })).rejected);
    // A closed form that holds no answer region says nothing a plan can use.
    const regionless = [_]clarification.FormCapture{form("S01", try std.mem.replaceOwned(u8, a, closed_form, "<!-- sdd:answer:start -->\n", ""))};
    try testing.expectEqual(Rejection.clarification_unreadable, (try gate(a, specification_text, .{ .state = null, .forms = &regionless })).rejected);
    const unterminated = [_]clarification.FormCapture{form("S01", "---\nrequestedStatus: closed\nnever closed")};
    try testing.expectEqual(Rejection.clarification_unreadable, (try gate(a, specification_text, .{ .state = null, .forms = &unterminated })).rejected);
    // An audit view that requests a status is no audit view: nothing is asked in one.
    const answerable = [_]clarification.FormCapture{form("S01", try std.mem.replaceOwned(u8, a, try auditView(a), "engineStatus: resolved_by_authority\n", "engineStatus: resolved_by_authority\nrequestedStatus: closed\n"))};
    try testing.expectEqual(Rejection.clarification_unreadable, (try gate(a, specification_text, .{ .state = null, .forms = &answerable })).rejected);
    // An unrelated specification with nothing to cover: scope only.
    const scope_only = "# Feature Specification: X\n\n## User Scenarios & Testing _(mandatory)_\n\n### Primary User Story\n\nA story.\n\n### Acceptance Criteria\n\n## Requirements _(mandatory)_\n\n### Functional Requirements";
    try testing.expectEqual(Rejection.nothing_to_cover, (try gate(a, scope_only, none)).rejected);
    // One list of the answer holds at most 1,024 rows: more records to design, or to verify, are blocked, and the other kind
    // does not make room for them.
    for ([_]bool{ true, false }) |overflow_designs| {
        var many: std.Io.Writer.Allocating = .init(a);
        try many.writer.writeAll("# Feature Specification: X\n\n## User Scenarios & Testing _(mandatory)_\n\n### Primary User Story\n\nA story.\n\n### Acceptance Criteria\n\n");
        if (!overflow_designs) for (1..plan.max_rows + 2) |n| try many.writer.print("- **AC-{d:0>3}**: **When** It runs. **Then** It works.\n", .{n});
        try many.writer.writeAll("\n## Requirements _(mandatory)_\n\n### Functional Requirements\n\n");
        if (overflow_designs) for (1..plan.max_rows + 2) |n| try many.writer.print("- **FR-{d:0>3}**: It works.\n", .{n});
        try testing.expectEqual(Rejection.too_many_records, (try gate(a, many.written(), none)).rejected);
    }
}

test "a user's edit of the specification is planned from while it still parses with every record identified" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const none: clarification.Captures = .{ .state = null, .forms = &.{} };
    const base = (try gate(a, specification_text, none)).ready;
    // A changed record, a removed record and an added record with a new ID: each is planned from as it now reads.
    for ([_]struct { []const u8, []const u8, usize }{
        .{ "The app must start.", "The app must start within a second.", 2 },
        .{ "- **AC-001**: **When** The app starts. **Then** It works.\n\n", "", 1 },
        .{ "- **FR-001**: The app must start.", "- **FR-001**: The app must start.\n\n- **FR-002**: The app must stop.", 3 },
    }) |edit| {
        const edited = try std.mem.replaceOwned(u8, a, specification_text, edit[0], edit[1]);
        try testing.expect(!std.mem.eql(u8, edited, specification_text));
        const ready = (try gate(a, edited, none)).ready;
        try testing.expectEqual(edit[2], plan.count(ready.specification));
        // The plan is made from the edited bytes, so it is not the plan of the specification as it was.
        try testing.expectEqualStrings(edited, ready.specification_bytes);
        try testing.expect(!std.mem.eql(u8, &base.state, &ready.state));
    }
}

test "an edit that repeats an ID, or a deferred question, blocks the plan" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const none: clarification.Captures = .{ .state = null, .forms = &.{} };
    // Each record parses on its own; the specification names one record twice. The codec's own tests cover a record that
    // doesn't parse.
    const repeated = try std.mem.replaceOwned(u8, a, specification_text, "- **FR-001**: The app must start.", "- **FR-001**: The app must start.\n\n- **FR-001**: The app must stop.");
    try testing.expect(!std.mem.eql(u8, repeated, specification_text));
    try testing.expectEqual(Rejection.specification_invalid, (try gate(a, repeated, none)).rejected);
    // A deferral is a request to leave the question open, with a reason in place of an answer: the question is unanswered.
    const open = try std.mem.replaceOwned(u8, a, closed_form, "requestedStatus: closed", "requestedStatus: open");
    const deferred = try std.mem.replaceOwned(u8, a, open, "<!-- sdd:answer:start -->\na\n", "<!-- sdd:answer:start -->\ndefer: later\n");
    try testing.expect(!std.mem.eql(u8, open, closed_form) and !std.mem.eql(u8, deferred, open));
    const forms = [_]clarification.FormCapture{form("S01", deferred)};
    try testing.expectEqual(Rejection.clarification_open, (try gate(a, specification_text, .{ .state = null, .forms = &forms })).rejected);
}
