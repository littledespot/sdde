//! Pure question/context projection into caller-arena storage. Semantic findings
//! and answer authority stay with their owners.
const std = @import("std");
const c = @import("clarification_inputs.zig");
const r = @import("reference_reconciliation.zig");
const coordinates = @import("source_coordinates.zig");
pub const Prepared = struct { question: []const u8, why_required: []const u8 };
pub const Evidence = struct { citation_ids: []const r.CitationId = &.{}, source_ids: []const @import("reference_identity.zig").SourceId = &.{} };
/// A form names each source it quotes by its path in the reference directory, as `spec.md` does, and the cited lines.
pub fn prepare(allocator: std.mem.Allocator, question: []const u8, reason: []const u8, items: []const r.Item, evidence: Evidence) c.Error!Prepared {
    if (!c.validText(question, c.max_text_bytes) or !c.validText(reason, c.max_text_bytes)) return error.InvalidClarificationInput;
    var quoted: std.ArrayList(u8) = .empty;
    defer quoted.deinit(allocator);
    var located: std.ArrayList(u8) = .empty;
    defer located.deinit(allocator);
    const Selected = struct { citation: r.extraction.Citation, path: []const u8 };
    var selected: std.ArrayList(Selected) = .empty;
    defer selected.deinit(allocator);
    for (items) |item| {
        for (item.citations) |citation| next: {
            if (evidence.citation_ids.len != 0) {
                if (!r.contains(r.CitationId, evidence.citation_ids, citation.id)) continue;
            } else if (!r.contains(@import("reference_identity.zig").SourceId, evidence.source_ids, item.source_id)) continue;
            for (selected.items) |prior| if (std.meta.eql(prior.citation.id, citation.id) or contains(prior.citation.value, citation.value)) break :next;
            var index: usize = 0;
            while (index < selected.items.len) {
                if (contains(citation.value, selected.items[index].citation.value)) {
                    _ = selected.orderedRemove(index);
                } else index += 1;
            }
            try selected.append(allocator, .{ .citation = citation, .path = item.source_path });
        }
    }
    for (selected.items) |entry| {
        const value = entry.citation.value;
        // The lines a span covers are `source_coordinates.lines`'s, as in `spec.md`: a whole line ends at column 1 of
        // the next, which is not part of the citation, and one line reads `line N`.
        const cited = coordinates.lines(value.location) catch return error.InvalidClarificationInput;
        const place = if (cited.first == cited.last)
            try std.fmt.allocPrint(allocator, "\nSource {s}, line {d}", .{ entry.path, cited.first })
        else
            try std.fmt.allocPrint(allocator, "\nSource {s}, lines {d}–{d}", .{ entry.path, cited.first, cited.last });
        defer allocator.free(place);
        try located.appendSlice(allocator, place);
        try quoted.appendSlice(allocator, place);
        if (value.verbatim) |excerpt| {
            try quoted.appendSlice(allocator, ": ");
            try quoted.appendSlice(allocator, excerpt);
        }
    }
    const heading = "\n\nCurrent source evidence:";
    // When the excerpts exceed the form contract, the form keeps where the cited lines are and drops only their text;
    // never truncate a quotation or invent a semantic summary to make it fit.
    const fallback = "\n\nCurrent source evidence: see the cited lines of the reference sources.";
    if (items.len != 0 and question.len + fallback.len > c.max_text_bytes) {
        if (reason.len + fallback.len > c.max_text_bytes) return error.InvalidClarificationInput;
        return .{ .question = try allocator.dupe(u8, question), .why_required = try std.fmt.allocPrint(allocator, "{s}{s}", .{ reason, fallback }) };
    }
    const result = if (items.len == 0) try allocator.dupe(u8, question) else if (quoted.items.len != 0 and question.len + heading.len + quoted.items.len <= c.max_text_bytes)
        try std.fmt.allocPrint(allocator, "{s}{s}{s}", .{ question, heading, quoted.items })
    else if (located.items.len != 0 and question.len + heading.len + located.items.len <= c.max_text_bytes)
        try std.fmt.allocPrint(allocator, "{s}{s}{s}", .{ question, heading, located.items })
    else
        try std.fmt.allocPrint(allocator, "{s}{s}", .{ question, fallback });
    return .{ .question = result, .why_required = reason };
}

/// Presentation only: suppress an excerpt only when a selected outer quotation
/// contains its exact bytes at the same captured source coordinates.
fn contains(outer: r.evidence.ValidatedCitation, inner: r.evidence.ValidatedCitation) bool {
    if (!std.meta.eql(outer.source_id, inner.source_id) or !std.meta.eql(outer.block_id, inner.block_id) or outer.location.start.byte > inner.location.start.byte or outer.location.end.byte < inner.location.end.byte) return false;
    const bytes = outer.verbatim orelse return false;
    const excerpt = inner.verbatim orelse return false;
    const offset = inner.location.start.byte - outer.location.start.byte;
    return offset <= bytes.len and excerpt.len <= bytes.len - offset and std.mem.eql(u8, bytes[offset..][0..excerpt.len], excerpt);
}
