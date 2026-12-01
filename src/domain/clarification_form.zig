const std = @import("std");
const clarification = @import("clarification_inputs.zig");

pub const answer_start = "<!-- sdd:answer:start -->\n";
pub const answer_end = "\n<!-- sdd:answer:end -->\n";
/// The answer region's bytes are read trimmed of these, by the parser and by `holding` alike.
pub const answer_trim = " \t\r\n";
const defer_prefix = "defer: ";
const form_schema_line = "schemaVersion: clarification-form/v1";
const question_heading = "## Question (engine-owned)";
const why_heading = "## Why this is required (engine-owned)";
const allowed_heading = "## Allowed answer (engine-owned)";
const instruction_line = "Change requestedStatus to closed to answer, or use open with defer: <reason> or cancel with cancel: <reason>.";
const answer_heading = "## Answer (user-editable)";
const audit_schema_line = "schemaVersion: clarification-audit/v1";
const audit_status_line = "engineStatus: resolved_by_authority";

/// A trimmed answer of an open-status form that submits it: a deferral, the one way an open form submits.
pub fn isDeferral(trimmed_answer: []const u8) bool {
    return std.mem.startsWith(u8, trimmed_answer, defer_prefix);
}

/// The reason of a deferral, as written after its prefix.
pub fn deferralReason(trimmed_answer: []const u8) []const u8 {
    return trimmed_answer[defer_prefix.len..];
}

const FrontMatter = struct {
    /// The closing `---` line was found.
    terminated: bool = false,
    /// Where the text after the closing line starts.
    body_start: usize = 0,
    form_schema: bool = false,
    /// It names the audit schema and says the engine resolved the record by authority.
    audit_schema: bool = false,
    resolved_by_authority: bool = false,
    /// How many `requestedStatus:` lines it holds, whether any says `closed`, and the status the last names (null when it
    /// names none).
    statuses: usize = 0,
    any_closed: bool = false,
    last_status: ?clarification.RequestedStatus = null,
};

fn frontMatter(bytes: []const u8) ?FrontMatter {
    var lines = std.mem.splitScalar(u8, bytes, '\n');
    if (!std.mem.eql(u8, lines.next() orelse return null, "---")) return null;
    var result: FrontMatter = .{};
    while (lines.next()) |line| {
        if (std.mem.eql(u8, line, "---")) {
            result.terminated = true;
            result.body_start = lines.index orelse bytes.len;
            break;
        }
        if (std.mem.eql(u8, line, form_schema_line)) result.form_schema = true;
        if (std.mem.eql(u8, line, audit_schema_line)) result.audit_schema = true;
        if (std.mem.eql(u8, line, audit_status_line)) result.resolved_by_authority = true;
        if (std.mem.startsWith(u8, line, "requestedStatus:")) {
            const status = std.mem.trim(u8, line["requestedStatus:".len..], " \t\r");
            result.statuses += 1;
            result.last_status = std.meta.stringToEnum(clarification.RequestedStatus, status);
            if (std.mem.eql(u8, status, "closed")) result.any_closed = true;
        }
    }
    return result;
}

/// What a form file verifiably holds. A rerun sets a form aside, instead of failing on it, only when it holds
/// `.unsubmitted` (ADR 0009: unresolved forms are overwritten, unsubmitted drafts included). Everything else,
/// a closed or cancelled form, a deferral, or a file this cannot read as an open form, is `.submission` and keeps
/// the rejection of a form that does not validate.
pub const Holding = enum { submission, unsubmitted };

pub fn holding(bytes: []const u8) Holding {
    if (bytes.len == 0 or bytes.len > clarification.max_form_bytes or !std.unicode.utf8ValidateSlice(bytes)) return .submission;
    if (std.mem.count(u8, bytes, answer_start) != 1 or std.mem.count(u8, bytes, answer_end) != 1) return .submission;
    const front = frontMatter(bytes) orelse return .submission;
    if (!front.terminated or !front.form_schema or front.statuses != 1 or front.last_status != .open) return .submission;
    const start = std.mem.indexOf(u8, bytes, answer_start).? + answer_start.len;
    const end = std.mem.indexOf(u8, bytes, answer_end).?;
    if (end < start) return .submission;
    return if (isDeferral(std.mem.trim(u8, bytes[start..end], answer_trim))) .submission else .unsubmitted;
}

/// Conservative write protection only, never form validity or answer authority.
/// Full controlled-region validation is still required before preparation.
pub fn isClosed(bytes: []const u8) bool {
    return (frontMatter(bytes) orelse return false).any_closed;
}

/// A file of the clarification folder read as user-facing text, as a workflow that holds no clarification state reads one.
pub const Reading = union(enum) {
    /// A form of a record: the status its front matter requests, and the text after the front matter.
    form: struct { status: clarification.RequestedStatus, text: []const u8 },
    /// The audit view of a record the engine resolved by authority. It requests no status and nothing in it is answerable.
    authority_audit,
};

/// Null unless the front matter is terminated and is either a form's (the form schema and exactly one `requestedStatus:`
/// line that names a status) or an audit view's (the audit schema, the resolved-by-authority status and no requested
/// status). It checks no engine-owned region and no answer: that needs the register's record, which such a workflow
/// doesn't read, so it is never form validity or answer authority.
pub fn read(bytes: []const u8) ?Reading {
    if (bytes.len == 0 or bytes.len > clarification.max_form_bytes or !std.unicode.utf8ValidateSlice(bytes)) return null;
    const front = frontMatter(bytes) orelse return null;
    if (!front.terminated) return null;
    if (front.audit_schema) return if (front.form_schema or front.statuses != 0 or !front.resolved_by_authority) null else .authority_audit;
    if (!front.form_schema or front.statuses != 1) return null;
    return .{ .form = .{ .status = front.last_status orelse return null, .text = std.mem.trim(u8, bytes[front.body_start..], "\n") } };
}
/// What a form says to a reader that holds no register: the question, the options an answer chooses among (empty for a
/// free-text answer) and the answer given. The engine's headings, its reasons and its instruction line are left out,
/// since the option keys alone mean nothing to the reader without the options.
pub const Answered = struct { question: []const u8, options: []const u8, answer: []const u8 };

/// The end marker as it stands at the end of a `Reading.form`'s text, whose trailing newlines are trimmed.
const answer_close = answer_end[0 .. answer_end.len - 1];

/// The regions of a `Reading.form`'s text, found by the template's own headings, instruction line and markers. Null when
/// one is missing, when the answer region is not one marked region that ends the form, as the parser requires, or when it
/// holds no answer. It compares none of the engine's text with a record and checks no answer against its options: that
/// needs the record.
pub fn answered(text: []const u8) ?Answered {
    if (std.mem.count(u8, text, answer_start) != 1 or std.mem.count(u8, text, answer_close) != 1 or !std.mem.endsWith(u8, text, answer_close)) return null;
    const question_start = std.mem.indexOf(u8, text, question_heading ++ "\n\n") orelse return null;
    const question_from = question_start + question_heading.len + 2;
    const question_end = std.mem.indexOfPos(u8, text, question_from, "\n\n" ++ why_heading ++ "\n\n") orelse return null;
    const allowed_start = std.mem.indexOfPos(u8, text, question_end, allowed_heading ++ "\n\n") orelse return null;
    const allowed_from = allowed_start + allowed_heading.len + 2;
    const allowed_end = std.mem.indexOfPos(u8, text, allowed_from, "\n" ++ instruction_line ++ "\n\n" ++ answer_heading ++ "\n\n") orelse return null;
    // The first line of the allowed region says what to enter; the options follow it, one to a line.
    const allowed = text[allowed_from..allowed_end];
    const options = if (std.mem.indexOfScalar(u8, allowed, '\n')) |line_end| allowed[line_end + 1 ..] else "";
    const answer_from = (std.mem.indexOfPos(u8, text, allowed_end, answer_start) orelse return null) + answer_start.len;
    const answer_to = std.mem.indexOfPos(u8, text, answer_from, answer_close) orelse return null;
    const answer = std.mem.trim(u8, text[answer_from..answer_to], answer_trim);
    if (answer.len == 0) return null;
    return .{
        .question = std.mem.trim(u8, text[question_from..question_end], "\n"),
        .options = std.mem.trim(u8, options, "\n"),
        .answer = answer,
    };
}
pub const Binding = struct { state_ordinal: u64, state_revision: u64, record_revision: u64, status: clarification.EngineStatus };
pub const Template = struct {
    before_status: []const u8,
    before_answer: []const u8,
    after_answer: []const u8 = answer_end,
};

/// Sole renderer for engine-owned form regions; parsing compares these exact
/// regions and imports only the requested status and bounded answer.
pub fn template(allocator: std.mem.Allocator, record: clarification.Record, binding: Binding) clarification.Error!Template {
    const id = clarification.Id.parse(record.id) orelse return error.InvalidClarificationInput;
    var allowed: std.Io.Writer.Allocating = .init(allocator);
    defer allowed.deinit();
    switch (record.answer_schema) {
        .bounded_business_text => |maximum| allowed.writer.print("Enter at most {d} UTF-8 bytes.", .{maximum}) catch return error.OutOfMemory,
        .select_one => |options| {
            allowed.writer.writeAll("Enter one option key.") catch return error.OutOfMemory;
            try writeOptions(&allowed.writer, options);
        },
        .select_many => |many| {
            allowed.writer.print("Enter {d} to {d} option keys, one per line.", .{ many.minimum, many.maximum }) catch return error.OutOfMemory;
            try writeOptions(&allowed.writer, many.options);
        },
    }
    const before_status = try std.fmt.allocPrint(allocator, "---\n" ++ form_schema_line ++ "\nclarificationId: {s}\nstage: {s}\nclarificationStateId: clarification-state-{d}\nclarificationStateRevision: {d}\nrecordRevision: {d}\nengineStatus: {s}\nrequestedStatus: ", .{ record.id, @tagName(id.stage), binding.state_ordinal, binding.state_revision, binding.record_revision, @tagName(binding.status) });
    errdefer allocator.free(before_status);
    const before_answer = try std.fmt.allocPrint(allocator, "\nanswerKind: {s}\n---\n\n# {s} — {s} clarification\n\n" ++ question_heading ++ "\n\n{s}\n\n" ++ why_heading ++ "\n\n{s}\n\n" ++ allowed_heading ++ "\n\n{s}\n" ++ instruction_line ++ "\n\n" ++ answer_heading ++ "\n\n{s}", .{ @tagName(record.answer_schema), record.id, switch (id.stage) {
        .spec => "Specification",
        .plan => "Planning",
        .tasks => "Tasks",
    }, record.question, record.why_required, allowed.written(), answer_start });
    return .{ .before_status = before_status, .before_answer = before_answer };
}

fn writeOptions(writer: *std.Io.Writer, options: []const clarification.Option) clarification.Error!void {
    for (options) |option| writer.print("\n- {s}: {s}", .{ option.key, option.label }) catch return error.OutOfMemory;
}

pub fn render(allocator: std.mem.Allocator, record: clarification.Record, binding: Binding, status: clarification.RequestedStatus, answer: []const u8) clarification.Error![]u8 {
    const regions = try template(allocator, record, binding);
    defer allocator.free(regions.before_status);
    defer allocator.free(regions.before_answer);
    return std.mem.concat(allocator, u8, &.{ regions.before_status, @tagName(status), regions.before_answer, answer, regions.after_answer });
}

pub fn renderAuthorityAudit(allocator: std.mem.Allocator, record: clarification.Record, state: clarification.State) clarification.Error![]u8 {
    return std.fmt.allocPrint(allocator, "---\n" ++ audit_schema_line ++ "\nclarificationId: {s}\nclarificationStateId: clarification-state-{d}\nclarificationStateRevision: {d}\nrecordRevision: {d}\n" ++ audit_status_line ++ "\n---\n\n# {s} — Resolved clarification\n\n" ++ question_heading ++ "\n\n{s}\n\n## Resolution (engine-owned)\n\n{s}\n", .{ record.id, state.state_ordinal, state.revision, record.revision, record.id, record.question, record.authority_resolution orelse return error.InvalidClarificationInput });
}
