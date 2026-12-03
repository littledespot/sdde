const std = @import("std");
const log_event_registry = @import("log_event_registry.zig");
const log_limits = @import("feature_log_limits.zig");
const telemetry = @import("telemetry.zig");
const log_binding = @import("feature_log_binding.zig");
const log_stream = @import("feature_log_stream.zig");
const prompt_log = @import("sanitized_prompt_log.zig");

pub const event_heading = "record_kind|schema_version|stream|column_schema_id|log_policy_id|feature_log_binding_id|segment_ordinal|workflow_shortcode|event_id|sequence|occurred_at_utc|monotonic_offset|level|event_type|message_template_id|run_id|feature_id|stage|node_id|parent_event_id|correlation_id|attempt|task_id|duration_ms|diagnostic_code|validator_id|rule_id|step_id|model_route_id|model_profile_id|input_tokens|output_tokens|repair_unit_kind|command_id|exit_code|evidence_status|outcome|count\n";
pub const event_column_count = std.mem.countScalar(u8, event_heading, '|') + 1;

pub const prompt_heading = "record_kind|schema_version|stream|column_schema_id|log_policy_id|feature_log_binding_id|segment_ordinal|workflow_shortcode|event_id|sequence|occurred_at_utc|monotonic_offset|level|event_type|message_template_id|run_id|feature_id|stage|node_id|attempt|request_id|route_id|model_profile_id|fragment_id|direction|body_class|content|retained_bytes|truncated|redacted|workflow_id|action_id|call_id|call_kind|original_call_id|parent_call_id|body_bytes\n";

pub const prompt_column_count = std.mem.countScalar(u8, prompt_heading, '|') + 1;

/// The heading row that opens every segment of a stream.
pub fn segmentHeading(stream: log_stream.Stream) []const u8 {
    return switch (stream) {
        .event => event_heading,
        .prompt => prompt_heading,
    };
}

/// Evaluated at compile time only (`eventColumn`, `promptColumn`, `sharedColumn`).
fn columnIn(comptime heading: []const u8, comptime name: []const u8) usize {
    @setEvalBranchQuota(100_000);
    var index: usize = 0;
    var names = std.mem.splitScalar(u8, std.mem.trimEnd(u8, heading, "\n"), '|');
    while (names.next()) |candidate| : (index += 1) if (std.mem.eql(u8, candidate, name)) return index;
    @compileError("the heading has no column " ++ name);
}

/// A column's index in the event heading, resolved at compile time: a misspelt or removed column fails to
/// compile instead of reading another column.
pub fn eventColumn(comptime name: []const u8) usize {
    return comptime columnIn(event_heading, name);
}

/// A column's index in the prompt heading, resolved at compile time.
pub fn promptColumn(comptime name: []const u8) usize {
    return comptime columnIn(prompt_heading, name);
}

/// A column both headings hold at one index, such as the control columns every row begins with. A heading that
/// moves it in only one stream fails to compile.
pub fn sharedColumn(comptime name: []const u8) usize {
    return comptime shared: {
        const index = columnIn(event_heading, name);
        if (index != columnIn(prompt_heading, name)) @compileError("the headings place the column " ++ name ++ " differently");
        break :shared index;
    };
}

pub const Error = error{ InvalidFeatureLogRecord, OutOfMemory };

pub const EventRecord = struct {
    log_policy_id: telemetry.Identifier,
    binding_id: telemetry.Identifier,
    segment_ordinal: u16,
    workflow_shortcode: telemetry.WorkflowShortcode,
    event_id: telemetry.Identifier,
    sequence: u64,
    occurred_at_utc: []const u8,
    monotonic_offset: u64,
    run_id: telemetry.Identifier,
    feature_id: @import("feature_identity.zig").FeatureId,
    fact: telemetry.TelemetryFact,
};

pub fn eventId(buffer: *[32]u8, sequence: u64) ?telemetry.Identifier {
    if (sequence == 0) return null;
    return telemetry.Identifier.validate(std.fmt.bufPrint(buffer, "EVENT-{d}", .{sequence}) catch return null);
}

/// The one bounded canonical emergency record of a logging failure (F0002, ADR 0032): a fixed template over the
/// workflow's shortcode and the failure's closed code, which cannot exceed its bound. Null only if it would.
pub fn emergencyLine(buffer: *[log_limits.emergency_max_ascii_bytes]u8, shortcode: telemetry.WorkflowShortcode, code: log_stream.FailureCode) ?[]const u8 {
    return std.fmt.bufPrint(buffer, "SDDE_LOG_FAILURE workflow={s} level=fatal code={s}\n", .{ shortcode.slice(), @tagName(code) }) catch null;
}

pub const PromptRecord = struct {
    log_policy_id: telemetry.Identifier,
    binding_id: telemetry.Identifier,
    segment_ordinal: u16,
    event_id: telemetry.Identifier,
    sequence: u64,
    occurred_at_utc: []const u8,
    monotonic_offset: u64,
    run_id: telemetry.Identifier,
    feature_id: @import("feature_identity.zig").FeatureId,
    fragment: prompt_log.SanitizedPromptFragment,
};

pub const ControlKind = enum { segment_header, segment_trailer };
pub const ControlRecord = struct {
    kind: ControlKind,
    log_policy_id: telemetry.Identifier,
    binding_id: telemetry.Identifier,
    segment_ordinal: u16,
    final_sequence: ?u64 = null,
    occurred_at_utc: []const u8,
    run_id: telemetry.Identifier,
    feature_id: @import("feature_identity.zig").FeatureId,
};

pub fn serializeControl(allocator: std.mem.Allocator, stream: log_stream.Stream, record: ControlRecord) Error![]u8 {
    var encoder: ControlEncoder = .{ .allocator = allocator };
    errdefer encoder.row.deinit(allocator);
    try encodeControl(&encoder, stream, record);
    try validateEncodedRow(allocator, encoder.row.items, controlColumnCount(stream));
    return encoder.row.toOwnedSlice(allocator) catch return error.OutOfMemory;
}

/// Uses the same field sequence and escaping rules as serialization, without
/// constructing a row merely to decide whether a segment must rotate.
pub fn controlLength(stream: log_stream.Stream, record: ControlRecord) Error!usize {
    var encoder: ControlEncoder = .{};
    try encodeControl(&encoder, stream, record);
    return encoder.length;
}

const ControlEncoder = struct {
    allocator: ?std.mem.Allocator = null,
    row: std.ArrayList(u8) = .empty,
    length: usize = 0,
    first: bool = true,

    fn cell(self: *ControlEncoder, value: []const u8) Error!void {
        self.length += @as(usize, @intFromBool(!self.first)) + encodedCellLength(value);
        if (self.allocator) |allocator| try appendCell(allocator, &self.row, &self.first, value) else self.first = false;
    }

    fn optional(self: *ControlEncoder, value: ?[]const u8) Error!void {
        if (value) |present| return self.cell(present);
        self.length += @as(usize, @intFromBool(!self.first)) + 2;
        if (self.allocator) |allocator| try appendOptional(allocator, &self.row, &self.first, null) else self.first = false;
    }

    fn unsigned(self: *ControlEncoder, value: ?u64) Error!void {
        if (value) |present| {
            var buffer: [32]u8 = undefined;
            return self.cell(std.fmt.bufPrint(&buffer, "{d}", .{present}) catch return error.InvalidFeatureLogRecord);
        }
        return self.optional(null);
    }

    fn finish(self: *ControlEncoder) Error!void {
        self.length += 1;
        if (self.length > log_limits.max_record_bytes) return error.InvalidFeatureLogRecord;
        if (self.allocator) |allocator| self.row.append(allocator, '\n') catch return error.OutOfMemory;
    }
};

fn encodedCellLength(value: []const u8) usize {
    var length = value.len;
    for (value) |byte| switch (byte) {
        '\\', '|', '\r', '\n' => {
            length += 1;
        },
        else => {},
    };
    return length;
}

fn controlColumnCount(stream: log_stream.Stream) usize {
    return switch (stream) {
        .event => event_column_count,
        .prompt => prompt_column_count,
    };
}

fn encodeControl(encoder: *ControlEncoder, stream: log_stream.Stream, record: ControlRecord) Error!void {
    if (record.segment_ordinal == 0 or !validUtcTimestamp(record.occurred_at_utc) or
        !validControlSequence(record.kind, record.final_sequence)) return error.InvalidFeatureLogRecord;
    try encoder.cell(@tagName(record.kind));
    try encoder.cell(log_limits.schema_version);
    try encoder.cell(@tagName(stream));
    try encoder.cell(switch (stream) {
        .event => log_limits.event_column_schema_id,
        .prompt => log_limits.prompt_column_schema_id,
    });
    try encoder.cell(record.log_policy_id.bytes);
    try encoder.cell(record.binding_id.bytes);
    try encoder.unsigned(record.segment_ordinal);
    try encoder.optional(null);
    try encoder.optional(null);
    try encoder.unsigned(record.final_sequence);
    try encoder.cell(record.occurred_at_utc);
    for (0..sharedColumn("run_id") - sharedColumn("occurred_at_utc") - 1) |_| try encoder.optional(null);
    try encoder.cell(record.run_id.bytes);
    try encoder.cell(record.feature_id.bytes);
    for (0..controlColumnCount(stream) - (sharedColumn("feature_id") + 1)) |_| try encoder.optional(null);
    try encoder.finish();
}

pub fn serializePrompt(allocator: std.mem.Allocator, record: PromptRecord) Error![]u8 {
    const fragment = record.fragment;
    if (record.segment_ordinal == 0 or record.sequence == 0 or
        !validUtcTimestamp(record.occurred_at_utc)) return error.InvalidFeatureLogRecord;
    prompt_log.validate(fragment) catch return error.InvalidFeatureLogRecord;
    var row: std.ArrayList(u8) = .empty;
    errdefer row.deinit(allocator);
    row.ensureTotalCapacity(allocator, 512 + fragment.content.len) catch return error.OutOfMemory;
    var first = true;
    var number_buffer: [32]u8 = undefined;
    try appendCell(allocator, &row, &first, "prompt");
    try appendCell(allocator, &row, &first, log_limits.schema_version);
    try appendCell(allocator, &row, &first, "prompt");
    try appendCell(allocator, &row, &first, log_limits.prompt_column_schema_id);
    try appendCell(allocator, &row, &first, record.log_policy_id.bytes);
    try appendCell(allocator, &row, &first, record.binding_id.bytes);
    try appendUnsigned(allocator, &row, &first, record.segment_ordinal, &number_buffer);
    try appendCell(allocator, &row, &first, fragment.workflow_shortcode.slice());
    try appendCell(allocator, &row, &first, record.event_id.bytes);
    try appendUnsigned(allocator, &row, &first, record.sequence, &number_buffer);
    try appendCell(allocator, &row, &first, record.occurred_at_utc);
    try appendUnsigned(allocator, &row, &first, record.monotonic_offset, &number_buffer);
    try appendCell(allocator, &row, &first, "debug");
    try appendCell(allocator, &row, &first, "model.prompt_fragment");
    try appendCell(allocator, &row, &first, "model.prompt_fragment/v1");
    try appendCell(allocator, &row, &first, record.run_id.bytes);
    try appendCell(allocator, &row, &first, record.feature_id.bytes);
    try appendOptional(allocator, &row, &first, if (fragment.stage) |value| stageText(value) else null);
    try appendOptionalId(allocator, &row, &first, fragment.node_id);
    try appendUnsigned(allocator, &row, &first, fragment.attempt, &number_buffer);
    try appendCell(allocator, &row, &first, fragment.request_id.bytes);
    try appendCell(allocator, &row, &first, fragment.route_id.bytes);
    try appendCell(allocator, &row, &first, fragment.model_profile_id.bytes);
    try appendCell(allocator, &row, &first, fragment.fragment_id.bytes);
    try appendCell(allocator, &row, &first, @tagName(fragment.direction));
    try appendCell(allocator, &row, &first, @tagName(fragment.body_class));
    try appendCell(allocator, &row, &first, fragment.content);
    try appendUnsigned(allocator, &row, &first, fragment.retained_bytes, &number_buffer);
    try appendCell(allocator, &row, &first, if (fragment.truncated) "true" else "false");
    try appendCell(allocator, &row, &first, if (fragment.redacted) "true" else "false");
    if (fragment.attribution) |attribution| {
        var call_buffer: [96]u8 = undefined;
        const lineage = @import("model_call_lineage.zig");
        try appendCell(allocator, &row, &first, attribution.workflow_id.bytes);
        try appendCell(allocator, &row, &first, attribution.action_id.bytes);
        try appendCell(allocator, &row, &first, lineage.callId(&call_buffer, attribution.call) catch return error.InvalidFeatureLogRecord);
        try appendCell(allocator, &row, &first, @tagName(attribution.links.kind));
        try appendCell(allocator, &row, &first, lineage.callId(&call_buffer, attribution.links.original) catch return error.InvalidFeatureLogRecord);
        try appendOptional(allocator, &row, &first, if (attribution.links.parent) |parent| lineage.callId(&call_buffer, parent) catch return error.InvalidFeatureLogRecord else null);
    } else for (0..6) |_| try appendOptional(allocator, &row, &first, null);
    try appendOptionalUnsigned(allocator, &row, &first, fragment.body_bytes, &number_buffer);
    row.append(allocator, '\n') catch return error.OutOfMemory;
    try validateEncodedRow(allocator, row.items, prompt_column_count);
    return row.toOwnedSlice(allocator) catch return error.OutOfMemory;
}

pub fn serializeEvent(
    allocator: std.mem.Allocator,
    record: EventRecord,
) Error![]u8 {
    const definition = log_event_registry.validateFact(record.fact) catch return error.InvalidFeatureLogRecord;
    if (record.segment_ordinal == 0 or record.sequence == 0 or
        !validUtcTimestamp(record.occurred_at_utc)) return error.InvalidFeatureLogRecord;

    var row: std.ArrayList(u8) = .empty;
    errdefer row.deinit(allocator);
    row.ensureTotalCapacity(allocator, 512) catch return error.OutOfMemory;
    var first = true;
    var number_buffer: [32]u8 = undefined;
    var template_buffer: [96]u8 = undefined;
    const template_id = definition.templateId(&template_buffer) catch return error.InvalidFeatureLogRecord;
    const common = telemetry.commonOf(record.fact);

    try appendCell(allocator, &row, &first, "event");
    try appendCell(allocator, &row, &first, log_limits.schema_version);
    try appendCell(allocator, &row, &first, "event");
    try appendCell(allocator, &row, &first, log_limits.event_column_schema_id);
    try appendCell(allocator, &row, &first, record.log_policy_id.bytes);
    try appendCell(allocator, &row, &first, record.binding_id.bytes);
    try appendUnsigned(allocator, &row, &first, record.segment_ordinal, &number_buffer);
    try appendCell(allocator, &row, &first, record.workflow_shortcode.slice());
    try appendCell(allocator, &row, &first, record.event_id.bytes);
    try appendUnsigned(allocator, &row, &first, record.sequence, &number_buffer);
    try appendCell(allocator, &row, &first, record.occurred_at_utc);
    try appendUnsigned(allocator, &row, &first, record.monotonic_offset, &number_buffer);
    try appendCell(allocator, &row, &first, definition.level.text());
    try appendCell(allocator, &row, &first, telemetry.eventOf(record.fact).text());
    try appendCell(allocator, &row, &first, template_id);
    try appendCell(allocator, &row, &first, record.run_id.bytes);
    try appendCell(allocator, &row, &first, record.feature_id.bytes);
    try appendOptional(allocator, &row, &first, if (common.stage) |value| stageText(value) else null);
    try appendOptionalId(allocator, &row, &first, common.node_id);
    try appendOptionalId(allocator, &row, &first, common.parent_event_id);
    try appendOptionalId(allocator, &row, &first, common.correlation_id);
    try appendOptionalUnsigned(allocator, &row, &first, common.attempt, &number_buffer);
    try appendOptionalId(allocator, &row, &first, telemetry.fieldOf(record.fact, .task_id));
    try appendOptionalUnsigned(allocator, &row, &first, telemetry.fieldOf(record.fact, .duration_ms), &number_buffer);
    try appendOptional(allocator, &row, &first, if (telemetry.fieldOf(record.fact, .diagnostic_code)) |value| value.bytes else null);
    try appendOptionalId(allocator, &row, &first, telemetry.fieldOf(record.fact, .validator_id));
    try appendOptionalId(allocator, &row, &first, telemetry.fieldOf(record.fact, .rule_id));
    try appendOptionalId(allocator, &row, &first, telemetry.fieldOf(record.fact, .step_id));
    try appendOptionalId(allocator, &row, &first, telemetry.fieldOf(record.fact, .model_route_id));
    try appendOptionalId(allocator, &row, &first, telemetry.fieldOf(record.fact, .model_profile_id));
    try appendOptionalUnsigned(allocator, &row, &first, telemetry.fieldOf(record.fact, .input_tokens), &number_buffer);
    try appendOptionalUnsigned(allocator, &row, &first, telemetry.fieldOf(record.fact, .output_tokens), &number_buffer);
    try appendOptional(allocator, &row, &first, if (telemetry.fieldOf(record.fact, .repair_unit_kind)) |value| @tagName(value) else null);
    try appendOptionalId(allocator, &row, &first, telemetry.fieldOf(record.fact, .command_id));
    try appendOptionalSigned(allocator, &row, &first, telemetry.fieldOf(record.fact, .exit_code), &number_buffer);
    try appendOptional(allocator, &row, &first, if (common.evidence_status) |value| @tagName(value) else null);
    try appendOptional(allocator, &row, &first, if (telemetry.fieldOf(record.fact, .outcome)) |value| @tagName(value) else null);
    try appendOptionalUnsigned(allocator, &row, &first, telemetry.fieldOf(record.fact, .count), &number_buffer);
    row.append(allocator, '\n') catch return error.OutOfMemory;
    if (row.items.len > log_limits.max_record_bytes) return error.InvalidFeatureLogRecord;
    return row.toOwnedSlice(allocator) catch return error.OutOfMemory;
}

pub fn validateEncodedRow(
    allocator: std.mem.Allocator,
    encoded: []const u8,
    expected_cells: usize,
) Error!void {
    if (encoded.len == 0 or encoded[encoded.len - 1] != '\n' or
        encoded.len > log_limits.max_record_bytes) return error.InvalidFeatureLogRecord;
    var cells: usize = 1;
    var escaped = false;
    // The null marker is a whole cell, so it counts only where a cell begins: at the row's start or after a separator.
    // An escaped `|` is cell text, never a separator.
    var cell_start = true;
    var index: usize = 0;
    while (index + 1 < encoded.len) : (index += 1) {
        const byte = encoded[index];
        const starts_cell = cell_start;
        cell_start = false;
        if (escaped) {
            if (!(byte == '\\' or byte == '|' or byte == 'r' or byte == 'n')) {
                return error.InvalidFeatureLogRecord;
            }
            escaped = false;
        } else if (byte == '\\') {
            if (starts_cell and index + 1 < encoded.len - 1 and encoded[index + 1] == 'N' and
                (index + 2 == encoded.len - 1 or encoded[index + 2] == '|'))
            {
                index += 1;
            } else escaped = true;
        } else if (byte == '|') {
            cells += 1;
            cell_start = true;
        } else if (byte == '\r' or byte == '\n') return error.InvalidFeatureLogRecord;
    }
    _ = allocator;
    if (escaped or cells != expected_cells) return error.InvalidFeatureLogRecord;
}

pub fn validatePersistedIdentityRow(
    line: []const u8,
    binding: *const log_binding.ValidatedFeatureLogBinding,
    ordinal: u16,
    stream: log_stream.Stream,
) Error!void {
    if (!std.mem.eql(u8, cellAt(line, sharedColumn("schema_version")) orelse return error.InvalidFeatureLogRecord, log_limits.schema_version) or
        !std.mem.eql(u8, cellAt(line, sharedColumn("stream")) orelse return error.InvalidFeatureLogRecord, @tagName(stream)) or
        !std.mem.eql(u8, cellAt(line, sharedColumn("column_schema_id")) orelse return error.InvalidFeatureLogRecord, if (stream == .event) log_limits.event_column_schema_id else log_limits.prompt_column_schema_id) or
        !std.mem.eql(u8, logPolicyCell(line) orelse return error.InvalidFeatureLogRecord, binding.logPolicyId().bytes) or
        !std.mem.eql(u8, cellAt(line, sharedColumn("feature_log_binding_id")) orelse return error.InvalidFeatureLogRecord, binding.bindingId().bytes) or
        (std.fmt.parseInt(u16, cellAt(line, sharedColumn("segment_ordinal")) orelse return error.InvalidFeatureLogRecord, 10) catch return error.InvalidFeatureLogRecord) != ordinal or
        !std.mem.eql(u8, cellAt(line, sharedColumn("run_id")) orelse return error.InvalidFeatureLogRecord, binding.runId().bytes) or
        !std.mem.eql(u8, cellAt(line, sharedColumn("feature_id")) orelse return error.InvalidFeatureLogRecord, binding.featureId().bytes))
    {
        return error.InvalidFeatureLogRecord;
    }
}

pub fn validatePersistedControlRow(
    line: []const u8,
    kind: ControlKind,
    stream: log_stream.Stream,
    final_sequence: ?u64,
) Error!void {
    if (!std.mem.eql(u8, cellAt(line, sharedColumn("record_kind")) orelse return error.InvalidFeatureLogRecord, @tagName(kind)) or
        parseUtcMs(cellAt(line, sharedColumn("occurred_at_utc")) orelse return error.InvalidFeatureLogRecord) == null) return error.InvalidFeatureLogRecord;
    const null_columns: []const usize = if (stream == .event) event_control_nulls else prompt_control_nulls;
    for (null_columns) |column| {
        if (!std.mem.eql(u8, cellAt(line, column) orelse return error.InvalidFeatureLogRecord, "\\N")) {
            return error.InvalidFeatureLogRecord;
        }
    }
    const sequence = cellAt(line, sharedColumn("sequence")) orelse return error.InvalidFeatureLogRecord;
    if (final_sequence) |expected| {
        const actual = std.fmt.parseInt(u64, sequence, 10) catch return error.InvalidFeatureLogRecord;
        if (actual != expected) return error.InvalidFeatureLogRecord;
    } else if (!std.mem.eql(u8, sequence, "\\N")) return error.InvalidFeatureLogRecord;
}

pub fn cellAt(line: []const u8, expected: usize) ?[]const u8 {
    var cell: usize = 0;
    var start: usize = 0;
    var escaped = false;
    for (line, 0..) |byte, index| {
        if (escaped) {
            escaped = false;
            continue;
        }
        if (byte == '\\') {
            escaped = true;
        } else if (byte == '|') {
            if (cell == expected) return line[start..index];
            cell += 1;
            start = index + 1;
        }
    }
    return if (cell == expected) line[start..] else null;
}

/// The log policy ID cell of a persisted identity row.
pub fn logPolicyCell(row: []const u8) ?[]const u8 {
    return cellAt(row, sharedColumn("log_policy_id"));
}

const event_control_nulls = controlNulls(event_column_count);
const prompt_control_nulls = controlNulls(prompt_column_count);

/// The columns a control row (a segment header or trailer) leaves null: every column but its identity, its
/// sequence and its time. Evaluated at compile time, for the two constants above.
fn controlNulls(comptime count: usize) []const usize {
    comptime {
        @setEvalBranchQuota(100_000);
        const held = [_]usize{
            sharedColumn("record_kind"),
            sharedColumn("schema_version"),
            sharedColumn("stream"),
            sharedColumn("column_schema_id"),
            sharedColumn("log_policy_id"),
            sharedColumn("feature_log_binding_id"),
            sharedColumn("segment_ordinal"),
            sharedColumn("sequence"),
            sharedColumn("occurred_at_utc"),
            sharedColumn("run_id"),
            sharedColumn("feature_id"),
        };
        var result: [count - held.len]usize = undefined;
        var next: usize = 0;
        for (0..count) |column| {
            if (std.mem.indexOfScalar(usize, &held, column) != null) continue;
            result[next] = column;
            next += 1;
        }
        const final = result;
        return &final;
    }
}

pub fn trailerUnixMs(bytes: []const u8) ?u64 {
    if (bytes.len == 0 or bytes[bytes.len - 1] != '\n') return null;
    const without_lf = bytes[0 .. bytes.len - 1];
    const start = (std.mem.lastIndexOfScalar(u8, without_lf, '\n') orelse return null) + 1;
    const line = without_lf[start..];
    if (!std.mem.eql(u8, cellAt(line, sharedColumn("record_kind")) orelse return null, "segment_trailer")) return null;
    return parseUtcMs(cellAt(line, sharedColumn("occurred_at_utc")) orelse return null);
}

fn appendCell(
    allocator: std.mem.Allocator,
    row: *std.ArrayList(u8),
    first: *bool,
    value: []const u8,
) Error!void {
    if (!first.*) row.append(allocator, '|') catch return error.OutOfMemory;
    first.* = false;
    for (value) |byte| switch (byte) {
        '\\' => row.appendSlice(allocator, "\\\\") catch return error.OutOfMemory,
        '|' => row.appendSlice(allocator, "\\|") catch return error.OutOfMemory,
        '\r' => row.appendSlice(allocator, "\\r") catch return error.OutOfMemory,
        '\n' => row.appendSlice(allocator, "\\n") catch return error.OutOfMemory,
        else => row.append(allocator, byte) catch return error.OutOfMemory,
    };
}

fn appendOptional(
    allocator: std.mem.Allocator,
    row: *std.ArrayList(u8),
    first: *bool,
    value: ?[]const u8,
) Error!void {
    if (value) |present| return appendCell(allocator, row, first, present);
    if (!first.*) row.append(allocator, '|') catch return error.OutOfMemory;
    first.* = false;
    row.appendSlice(allocator, "\\N") catch return error.OutOfMemory;
}

fn appendOptionalId(
    allocator: std.mem.Allocator,
    row: *std.ArrayList(u8),
    first: *bool,
    value: ?telemetry.Identifier,
) Error!void {
    return appendOptional(allocator, row, first, if (value) |present| present.bytes else null);
}

fn appendUnsigned(
    allocator: std.mem.Allocator,
    row: *std.ArrayList(u8),
    first: *bool,
    value: u64,
    buffer: []u8,
) Error!void {
    const text = std.fmt.bufPrint(buffer, "{d}", .{value}) catch return error.InvalidFeatureLogRecord;
    return appendCell(allocator, row, first, text);
}

fn appendOptionalUnsigned(
    allocator: std.mem.Allocator,
    row: *std.ArrayList(u8),
    first: *bool,
    value: ?u64,
    buffer: []u8,
) Error!void {
    if (value) |present| return appendUnsigned(allocator, row, first, present, buffer);
    return appendOptional(allocator, row, first, null);
}

fn appendOptionalSigned(
    allocator: std.mem.Allocator,
    row: *std.ArrayList(u8),
    first: *bool,
    value: ?i32,
    buffer: []u8,
) Error!void {
    if (value) |present| {
        const text = std.fmt.bufPrint(buffer, "{d}", .{present}) catch {
            return error.InvalidFeatureLogRecord;
        };
        return appendCell(allocator, row, first, text);
    }
    return appendOptional(allocator, row, first, null);
}

/// The one syntax and range check of a UTC reading (`2026-11-23T08:15:00Z`): the log's own, and a clarification response's.
pub fn validUtcTimestamp(value: []const u8) bool {
    return parseUtcMs(value) != null;
}

fn validControlSequence(kind: ControlKind, final_sequence: ?u64) bool {
    return switch (kind) {
        .segment_header => final_sequence == null,
        .segment_trailer => final_sequence != null,
    };
}

fn parseUtcMs(value: []const u8) ?u64 {
    if (value.len != 20 or value[4] != '-' or value[7] != '-' or value[10] != 'T' or
        value[13] != ':' or value[16] != ':' or value[19] != 'Z') return null;
    const year = std.fmt.parseInt(u16, value[0..4], 10) catch return null;
    const month = std.fmt.parseInt(u8, value[5..7], 10) catch return null;
    const day = std.fmt.parseInt(u8, value[8..10], 10) catch return null;
    const hour = std.fmt.parseInt(u8, value[11..13], 10) catch return null;
    const minute = std.fmt.parseInt(u8, value[14..16], 10) catch return null;
    const second = std.fmt.parseInt(u8, value[17..19], 10) catch return null;
    if (year < 1970 or month == 0 or month > 12 or day == 0 or hour > 23 or minute > 59 or second > 59) return null;
    var days: u64 = 0;
    var current_year: u16 = 1970;
    while (current_year < year) : (current_year += 1) days += if (isLeapYear(current_year)) 366 else 365;
    const month_days = [_]u8{ 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 };
    var current_month: u8 = 1;
    while (current_month < month) : (current_month += 1) {
        days += month_days[current_month - 1] + @as(u8, if (current_month == 2 and isLeapYear(year)) 1 else 0);
    }
    const max_day = month_days[month - 1] + @as(u8, if (month == 2 and isLeapYear(year)) 1 else 0);
    if (day > max_day) return null;
    days += day - 1;
    return (((days * 24 + hour) * 60 + minute) * 60 + second) * 1000;
}

fn isLeapYear(year: u16) bool {
    return (year % 4 == 0 and year % 100 != 0) or year % 400 == 0;
}

fn stageText(value: telemetry.Stage) []const u8 {
    return @tagName(value);
}

test "built-in headings are byte stable and have exact widths" {
    try std.testing.expectEqual(@as(usize, 38), std.mem.countScalar(u8, event_heading, '|') + 1);
    try std.testing.expectEqual(@as(usize, 37), std.mem.countScalar(u8, prompt_heading, '|') + 1);
    try std.testing.expect(std.mem.endsWith(u8, event_heading, "|count\n"));
    try std.testing.expect(std.mem.endsWith(u8, prompt_heading, "|body_bytes\n"));
}

test "UTC timestamps reject impossible calendar dates" {
    try std.testing.expect(validUtcTimestamp("2024-02-29T12:30:05Z"));
    try std.testing.expect(!validUtcTimestamp("2023-02-29T12:30:05Z"));
}

test "event rows use fixed columns escaping and reserved nulls" {
    const allocator = std.testing.allocator;
    const row = try serializeEvent(allocator, .{
        .log_policy_id = telemetry.Identifier.validate("LOGPOL-1").?,
        .binding_id = telemetry.Identifier.validate("LOGBIND-1").?,
        .segment_ordinal = 1,
        .workflow_shortcode = try telemetry.WorkflowShortcode.parse("IMPL"),
        .event_id = telemetry.Identifier.validate("EVENT-1").?,
        .sequence = 1,
        .occurred_at_utc = "2026-08-30T10:15:30Z",
        .monotonic_offset = 42,
        .run_id = telemetry.Identifier.validate("RUN-1").?,
        .feature_id = @import("feature_identity.zig").FeatureId.parse("F0002").?,
        .fact = .{ .task_started = .{ .task_id = telemetry.Identifier.validate("TASK-1").? } },
    });
    defer allocator.free(row);
    try validateEncodedRow(allocator, row, event_column_count);
    try std.testing.expect(std.mem.indexOf(u8, row, "|IMPL|") != null);
    try std.testing.expect(std.mem.indexOf(u8, row, "|info|task.started|task.started/v1|") != null);
}

test "a failed action's row carries its stage step in the step_id column and a row without one leaves it null" {
    const allocator = std.testing.allocator;
    const base: EventRecord = .{
        .log_policy_id = telemetry.Identifier.validate("LOGPOL-1").?,
        .binding_id = telemetry.Identifier.validate("LOGBIND-1").?,
        .segment_ordinal = 1,
        .workflow_shortcode = try telemetry.WorkflowShortcode.parse("IMPL"),
        .event_id = telemetry.Identifier.validate("EVENT-1").?,
        .sequence = 1,
        .occurred_at_utc = "2026-08-30T10:15:30Z",
        .monotonic_offset = 42,
        .run_id = telemetry.Identifier.validate("RUN-1").?,
        .feature_id = @import("feature_identity.zig").FeatureId.parse("F0002").?,
        .fact = .{ .action_failed = .{
            .diagnostic_code = telemetry.DiagnosticCode.validate("INVALIDTOOLCHAIN").?,
            .outcome = .failed,
            .step_id = telemetry.Identifier.validate("validate_registry").?,
        } },
    };
    const row = try serializeEvent(allocator, base);
    defer allocator.free(row);
    try validateEncodedRow(allocator, row, event_column_count);
    var column: usize = 0;
    var cells = std.mem.splitScalar(u8, std.mem.trimEnd(u8, event_heading, "\n"), '|');
    while (cells.next()) |name| : (column += 1) if (std.mem.eql(u8, name, "step_id")) break;
    try std.testing.expectEqualStrings("validate_registry", cellAt(row, column).?);
    // A completed action that names no step, and a row that has no step field at all, leave the column null.
    var unnamed = base;
    unnamed.fact = .{ .action_completed = .{ .outcome = .completed } };
    const unnamed_row = try serializeEvent(allocator, unnamed);
    defer allocator.free(unnamed_row);
    try std.testing.expectEqualStrings("\\N", cellAt(unnamed_row, column).?);
    unnamed.fact = .{ .task_started = .{ .task_id = telemetry.Identifier.validate("TASK-1").? } };
    const task_row = try serializeEvent(allocator, unnamed);
    defer allocator.free(task_row);
    try std.testing.expectEqualStrings("\\N", cellAt(task_row, column).?);
}

test "dialect rejects unknown dangling escapes and wrong width" {
    try std.testing.expectError(error.InvalidFeatureLogRecord, validateEncodedRow(std.testing.allocator, "a|b\\q\n", 2));
    try std.testing.expectError(error.InvalidFeatureLogRecord, validateEncodedRow(std.testing.allocator, "a|b\\\n", 2));
    try std.testing.expectError(error.InvalidFeatureLogRecord, validateEncodedRow(std.testing.allocator, "a|b\n", 3));
}

test "the null marker is a whole cell: it is accepted at a cell's start and never after an escaped separator or inside a cell" {
    const allocator = std.testing.allocator;
    // Accepted: a null cell first, between cells and last, and an escaped backslash followed by a letter that is not a marker.
    try validateEncodedRow(allocator, "\\N|b\n", 2);
    try validateEncodedRow(allocator, "a|\\N|c\n", 3);
    try validateEncodedRow(allocator, "a|\\N\n", 2);
    try validateEncodedRow(allocator, "a|\\\\N\n", 2);
    // Rejected: the marker after an escaped `|` is not at a cell's start, nor is it in the middle of a cell or beside text.
    try std.testing.expectError(error.InvalidFeatureLogRecord, validateEncodedRow(allocator, "a|x\\|\\N\n", 2));
    try std.testing.expectError(error.InvalidFeatureLogRecord, validateEncodedRow(allocator, "a|x\\N\n", 2));
    try std.testing.expectError(error.InvalidFeatureLogRecord, validateEncodedRow(allocator, "a|\\Nx\n", 2));
}

test "event rows reject the obsolete transaction column" {
    const obsolete_heading = "record_kind|schema_version|stream|column_schema_id|log_policy_id|feature_log_binding_id|segment_ordinal|workflow_shortcode|event_id|sequence|occurred_at_utc|monotonic_offset|level|event_type|message_template_id|run_id|feature_id|stage|node_id|parent_event_id|correlation_id|attempt|task_id|duration_ms|diagnostic_code|validator_id|transaction_id|rule_id|step_id|model_route_id|model_profile_id|input_tokens|output_tokens|repair_unit_kind|command_id|exit_code|evidence_status|outcome|count\n";
    try std.testing.expectError(error.InvalidFeatureLogRecord, validateEncodedRow(std.testing.allocator, obsolete_heading, event_column_count));
    try std.testing.expect(std.mem.indexOf(u8, event_heading, "transaction_id") == null);
}

test "event control rows use the same exact heading width" {
    const allocator = std.testing.allocator;
    const row = try serializeControl(allocator, .event, .{
        .kind = .segment_header,
        .log_policy_id = telemetry.Identifier.validate("LOGPOL-1").?,
        .binding_id = telemetry.Identifier.validate("LOGBIND-1").?,
        .segment_ordinal = 1,
        .occurred_at_utc = "2026-08-30T10:15:30Z",
        .run_id = telemetry.Identifier.validate("RUN-1").?,
        .feature_id = @import("feature_identity.zig").FeatureId.parse("F0002").?,
    });
    defer allocator.free(row);
    try validateEncodedRow(allocator, row, event_column_count);
    try std.testing.expect(std.mem.startsWith(u8, row, "segment_header|feature-log/v2|event|"));

    try std.testing.expectError(error.InvalidFeatureLogRecord, serializeControl(allocator, .event, .{
        .kind = .segment_trailer,
        .log_policy_id = telemetry.Identifier.validate("LOGPOL-1").?,
        .binding_id = telemetry.Identifier.validate("LOGBIND-1").?,
        .segment_ordinal = 1,
        .occurred_at_utc = "2026-08-30T10:15:30Z",
        .run_id = telemetry.Identifier.validate("RUN-1").?,
        .feature_id = @import("feature_identity.zig").FeatureId.parse("F0002").?,
    }));
}

test "control lengths match serialized rows for both streams and sequence widths" {
    const allocator = std.testing.allocator;
    for ([_]log_stream.Stream{ .event, .prompt }) |stream| {
        for ([_]?u64{ null, 0, 9, 10, std.math.maxInt(u64) }) |sequence| {
            const record: ControlRecord = .{
                .kind = if (sequence == null) .segment_header else .segment_trailer,
                .log_policy_id = telemetry.Identifier.validate("LOGPOL-1").?,
                .binding_id = telemetry.Identifier.validate("LOGBIND-1").?,
                .segment_ordinal = 16,
                .final_sequence = sequence,
                .occurred_at_utc = "2026-08-30T10:15:30Z",
                .run_id = telemetry.Identifier.validate("RUN-1").?,
                .feature_id = @import("feature_identity.zig").FeatureId.parse("F0002").?,
            };
            const row = try serializeControl(allocator, stream, record);
            defer allocator.free(row);
            try std.testing.expectEqual(row.len, try controlLength(stream, record));
        }
    }
}

test "prompt rows are scalar bounded and use the exact prompt schema" {
    const allocator = std.testing.allocator;
    const row = try serializePrompt(allocator, .{
        .log_policy_id = telemetry.Identifier.validate("LOGPOL-1").?,
        .binding_id = telemetry.Identifier.validate("LOGBIND-1").?,
        .segment_ordinal = 1,
        .event_id = telemetry.Identifier.validate("EVENT-1").?,
        .sequence = 1,
        .occurred_at_utc = "2026-08-30T10:15:30Z",
        .monotonic_offset = 42,
        .run_id = telemetry.Identifier.validate("RUN-1").?,
        .feature_id = @import("feature_identity.zig").FeatureId.parse("F0002").?,
        .fragment = .{
            .workflow_shortcode = try telemetry.WorkflowShortcode.parse("IMPL"),
            .attempt = 1,
            .request_id = telemetry.Identifier.validate("REQ-1").?,
            .route_id = telemetry.Identifier.validate("ROUTE-1").?,
            .model_profile_id = telemetry.Identifier.validate("PROFILE-1").?,
            .fragment_id = telemetry.Identifier.validate("FRAG-1").?,
            .direction = .request,
            .body_class = .ordinary,
            .content = "safe|body",
            .retained_bytes = 9,
            .truncated = false,
            .redacted = true,
        },
    });
    defer allocator.free(row);
    try validateEncodedRow(allocator, row, prompt_column_count);
    try std.testing.expect(std.mem.indexOf(u8, row, "|debug|model.prompt_fragment|") != null);
    try std.testing.expect(std.mem.indexOf(u8, row, "|safe\\|body|9|false|true|") != null);
}
