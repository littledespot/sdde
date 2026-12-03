//! Source-coordinate extractor. Values are raw source, not rendered Markdown.
const std = @import("std");
pub const Form = enum { inline_code, code_block, link_destination };
pub const Range = struct { start: usize, end: usize, form: Form = .inline_code };
const Run = struct { start: usize, end: usize, opening: bool, closing: bool = true, next: ?usize = null };

/// Equal-length backtick runs delimit an inline value. Block fences, indented
/// code, blank lines and HTML blocks separate inline regions. No Unicode or
/// Markdown whitespace normalization is applied to the captured interior.
pub fn scan(allocator: std.mem.Allocator, bytes: []const u8) std.mem.Allocator.Error![]const Range {
    const all = try scanAll(allocator, bytes);
    defer allocator.free(all);
    var result: std.ArrayList(Range) = .empty;
    errdefer result.deinit(allocator);
    for (all) |range| if (range.form == .inline_code) try result.append(allocator, range);
    return result.toOwnedSlice(allocator);
}

/// One run of a line: the bytes between inline code spans, or a span's interior.
pub const Piece = union(enum) { text: []const u8, code: []const u8 };

/// What `pieces` rejects: `LineBreak` for bytes that hold a carriage return or a line feed, and `InvalidSpan` for a span
/// that equal runs of backticks do not delimit on both sides, which no result of `scan` is.
pub const PiecesError = std.mem.Allocator.Error || error{ LineBreak, InvalidSpan };

/// The runs of one line, `bytes`, in order: each inline code span's interior as `code` and the bytes between spans as
/// `text`, with the equal backtick runs that delimit a span in neither. A run of no bytes is no piece. The scan reads a
/// carriage return or a line feed as the end of a line and lets a span cross it, so a line that holds one is rejected: a
/// span could then print a break that opens a block. Every piece borrows `bytes`; only the returned slice is the caller's.
pub fn pieces(allocator: std.mem.Allocator, bytes: []const u8) PiecesError![]const Piece {
    if (std.mem.indexOfAny(u8, bytes, "\r\n") != null) return error.LineBreak;
    const spans = try scan(allocator, bytes);
    defer allocator.free(spans);
    var result: std.ArrayList(Piece) = .empty;
    errdefer result.deinit(allocator);
    var offset: usize = 0;
    for (spans) |span| {
        // The scan's range is the span's interior; the run of backticks that follows it closes it, and an equal run opens it.
        const delimiter = std.mem.indexOfNone(u8, bytes[span.end..], "`") orelse bytes.len - span.end;
        if (delimiter == 0 or span.start < offset + delimiter or std.mem.indexOfNone(u8, bytes[span.start - delimiter .. span.start], "`") != null) return error.InvalidSpan;
        if (span.start - delimiter > offset) try result.append(allocator, .{ .text = bytes[offset .. span.start - delimiter] });
        try result.append(allocator, .{ .code = bytes[span.start..span.end] });
        offset = span.end + delimiter;
    }
    if (offset < bytes.len) try result.append(allocator, .{ .text = bytes[offset..] });
    return result.toOwnedSlice(allocator);
}

/// One source-coordinate scan owns opaque code regions and explicit link
/// destinations. The inline-only operation, `scan`, is a projection of this result.
pub fn scanAll(allocator: std.mem.Allocator, bytes: []const u8) std.mem.Allocator.Error![]const Range {
    return scanLines(allocator, bytes, null);
}

/// `scanAll`, which also appends the start of each line that opens or closes a code fence to `delimiters`.
/// An empty fence has no range, so its two delimiter lines are known only here.
fn scanLines(allocator: std.mem.Allocator, bytes: []const u8, delimiters: ?*std.ArrayList(usize)) std.mem.Allocator.Error![]const Range {
    var result: std.ArrayList(Range) = .empty;
    errdefer result.deinit(allocator);
    var runs: std.ArrayList(Run) = .empty;
    defer runs.deinit(allocator);
    var excluded_ranges: std.ArrayList(Range) = .empty;
    defer excluded_ranges.deinit(allocator);
    var fence: ?struct { byte: u8, length: usize, start: usize } = null;
    var html_block = false;
    var region_start: ?usize = null;
    var markup_end: usize = 0;
    var offset: usize = 0;
    while (offset < bytes.len) {
        const end, const next = lineAt(bytes, offset);
        const line = bytes[offset..end];
        var prefix = contentStart(line);
        // Indentation cannot start a code block in the middle of a paragraph.
        // Preserve it as raw inline content, including multiline code spans.
        if (prefix == line.len and std.mem.trim(u8, line, " \t").len != 0 and region_start != null) prefix = 0;
        const content = line[prefix..];
        const heading = isHeading(content);
        if (heading) {
            try flush(allocator, bytes, region_start orelse offset, &markup_end, &runs, &result);
            region_start = null;
        }
        const blank = std.mem.trim(u8, content, " \t").len == 0;
        var excluded = blank or prefix == line.len or isBlockSeparator(content);
        var fenced = fence != null;
        if (fence) |active| {
            excluded = true;
            const length = runLength(content, 0, active.byte);
            if (length >= active.length and std.mem.trim(u8, content[length..], " \t").len == 0) {
                if (offset > active.start) try result.append(allocator, .{ .start = active.start, .end = offset, .form = .code_block });
                if (delimiters) |list| try list.append(allocator, offset);
                fence = null;
            }
        } else if (content.len > 0 and (content[0] == '`' or content[0] == '~')) {
            const length = runLength(content, 0, content[0]);
            if (length >= 3 and (content[0] == '~' or std.mem.indexOfScalar(u8, content[length..], '`') == null)) {
                fence = .{ .byte = content[0], .length = length, .start = next };
                if (delimiters) |list| try list.append(allocator, offset);
                fenced = true;
                excluded = true;
            }
        }
        if (!fenced and html_block) {
            excluded = true;
            if (blank) html_block = false;
        } else if (!fenced and isHtmlBlock(content)) {
            html_block = true;
            excluded = true;
        }
        if (excluded) {
            try excluded_ranges.append(allocator, .{ .start = offset, .end = next });
            try flush(allocator, bytes, region_start orelse offset, &markup_end, &runs, &result);
            region_start = null;
        } else {
            if (region_start == null) region_start = offset + prefix;
            var cursor = offset + prefix;
            while (cursor < end) {
                if (bytes[cursor] == '`') {
                    const length = runLength(bytes, cursor, '`');
                    var slashes: usize = 0;
                    var before = cursor;
                    while (before > offset + prefix and bytes[before - 1] == '\\') : (before -= 1) slashes += 1;
                    // An escaped first backtick is ordinary text. Any remaining
                    // run can still open, while the full run can close code.
                    try runs.append(allocator, .{ .start = cursor, .end = cursor + length, .opening = slashes % 2 == 0 });
                    if (slashes % 2 != 0 and length > 1) try runs.append(allocator, .{ .start = cursor + 1, .end = cursor + length, .opening = true, .closing = false });
                    cursor += length;
                } else cursor += 1;
            }
        }
        if (heading) {
            try flush(allocator, bytes, region_start orelse offset, &markup_end, &runs, &result);
            region_start = null;
        }
        offset = next;
    }
    try flush(allocator, bytes, region_start orelse offset, &markup_end, &runs, &result);
    if (fence) |active| if (active.start < bytes.len) {
        try result.append(allocator, .{ .start = active.start, .end = bytes.len, .form = .code_block });
    };
    // Code regions are opaque to link parsing, including inline literals.
    try excluded_ranges.appendSlice(allocator, result.items);
    std.mem.sort(Range, excluded_ranges.items, {}, less);
    try collectLinks(allocator, bytes, excluded_ranges.items, &result);
    std.mem.sort(Range, result.items, {}, less);
    return result.toOwnedSlice(allocator);
}
fn less(_: void, a: Range, b: Range) bool {
    return a.start < b.start;
}

/// The exact value of a fenced block: its interior without the blank lines at either edge. A blank line cannot
/// be cited (ADR 0036 Decision 1), so a quote of every citable line of the block holds the value in full,
/// whether or not it also cites the fences. An interior of blank lines holds no value.
pub fn blockValue(bytes: []const u8, range: Range) ?Range {
    var first = range.start;
    while (first < range.end) {
        const end, const next = lineAt(bytes, first);
        if (std.mem.trim(u8, bytes[first..end], " \t").len != 0) break;
        first = next;
    }
    if (first >= range.end) return null;
    var cut = range.end;
    while (cut > first) {
        var content_end = cut;
        if (content_end > first and bytes[content_end - 1] == '\n') content_end -= 1;
        if (content_end > first and bytes[content_end - 1] == '\r') content_end -= 1;
        var line_start = content_end;
        while (line_start > first and std.mem.indexOfScalar(u8, "\r\n", bytes[line_start - 1]) == null) line_start -= 1;
        if (std.mem.trim(u8, bytes[line_start..content_end], " \t").len != 0) break;
        cut = line_start;
    }
    return .{ .start = first, .end = cut, .form = .code_block };
}

/// The end of the line at `offset`, without its ending, and the next line's start.
fn lineAt(bytes: []const u8, offset: usize) struct { usize, usize } {
    const end = std.mem.indexOfAnyPos(u8, bytes, offset, "\r\n") orelse bytes.len;
    var next = end;
    if (next < bytes.len and bytes[next] == '\r') next += 1;
    if (next < bytes.len and bytes[next] == '\n') next += 1;
    return .{ end, next };
}

/// One source line, the top-level list item it belongs to and whether it is
/// fenced code. Segments never decrease through a source: item `k` is segment
/// `2k + 1`, and the lines after `k` items and before the next are segment `2k`.
/// An ATX heading line ends any item. `heading` also marks the text lines of a Setext
/// heading, which change no segment. `markup` marks a line that is Markdown structure
/// and has no wording of its own: a code fence's opening or closing line, a table
/// delimiter row, a thematic break or a Setext underline. `wording` is where the
/// line's words start: after its indentation, and after a list marker only where
/// `listSegments` accepts it as an item (so a wrapped `2024.` stays wording); a code
/// line keeps every byte (0). `html` marks a line of an HTML block or comment, its
/// opening line included.
pub const ListLine = struct {
    start: usize,
    segment: u32,
    code: bool,
    heading: bool,
    markup: bool,
    html: bool,
    wording: usize,

    /// Whether the line belongs to a top-level list item, not a gap between items.
    pub fn inItem(self: ListLine) bool {
        return self.segment % 2 == 1;
    }
};

/// Top-level list structure in source coordinates (ADR 0036, ADR 0038). An
/// unindented marker starts an item; indented, fenced-code and continuation
/// lines belong to it. A heading, thematic break, HTML block or comment, or
/// unindented text after a blank line ends it. Within a paragraph, including an
/// item's continuation text, an ordered marker starts an item only as `1.`/`1)`
/// or as a sibling with the open list's delimiter, after CommonMark's
/// paragraph-interruption rule, so a wrapped number stays wording.
pub fn listSegments(allocator: std.mem.Allocator, bytes: []const u8) std.mem.Allocator.Error![]const ListLine {
    var delimiters: std.ArrayList(usize) = .empty;
    defer delimiters.deinit(allocator);
    const ranges = try scanLines(allocator, bytes, &delimiters);
    defer allocator.free(ranges);
    var fence_cursor: usize = 0;
    var result: std.ArrayList(ListLine) = .empty;
    errdefer result.deinit(allocator);
    var block: usize = 0;
    var item: ?u32 = null;
    var items: u32 = 0;
    var delimiter: ?u8 = null;
    // The open nested list's delimiter, under the same interruption rule.
    var nested: ?u8 = null;
    var boundary = true;
    var html_block = false;
    var comment_end: usize = 0;
    var offset: usize = 0;
    while (offset < bytes.len) {
        const end, const next = lineAt(bytes, offset);
        const line = bytes[offset..end];
        while (block < ranges.len and (ranges[block].form != .code_block or ranges[block].end <= offset)) block += 1;
        const code = block < ranges.len and ranges[block].start <= offset;
        const blank = std.mem.trim(u8, line, " \t").len == 0;
        var heading = false;
        var html = false;
        // Words start after the indentation, and after a list marker only where
        // this line's classification accepts it as an item marker.
        var wording = indentation(line);
        if (code) {
            wording = 0;
        } else if (offset < comment_end) {
            html = true;
        } else if (html_block and !blank) {
            html = true;
        } else if (blank) {
            html_block = false;
            boundary = true;
        } else if (line[0] == ' ' or line[0] == '\t') {
            if (listMarker(line[wording..])) |marker| {
                if (marker.bullet or marker.first or boundary or nested == marker.delimiter) {
                    wording += marker.len;
                    nested = marker.delimiter;
                }
            } else if (boundary) nested = null;
            boundary = false;
        } else if (isHeading(line) or isBlockSeparator(line) or isHtmlBlock(line) or std.mem.startsWith(u8, line, "<!--")) {
            // Each ends the open item and paragraph. A comment runs to its
            // closing line and an HTML block to a blank line.
            item = null;
            delimiter = null;
            nested = null;
            boundary = true;
            heading = isHeading(line);
            if (std.mem.startsWith(u8, line, "<!--")) {
                comment_end = htmlEnd(bytes, offset) orelse bytes.len;
                html = true;
            } else {
                html_block = isHtmlBlock(line);
                html = html_block;
            }
        } else if (listMarker(line)) |marker| {
            if (marker.bullet or marker.first or boundary or delimiter == marker.delimiter) {
                item = items;
                items += 1;
                delimiter = marker.delimiter;
                nested = null;
                wording = marker.len;
            }
            boundary = false;
        } else {
            if (boundary) {
                item = null;
                delimiter = null;
                nested = null;
            }
            boundary = false;
        }
        while (fence_cursor < delimiters.items.len and delimiters.items[fence_cursor] < offset) fence_cursor += 1;
        const fence_delimiter = fence_cursor < delimiters.items.len and delimiters.items[fence_cursor] == offset;
        const markup = fence_delimiter or (!code and !html and !blank and markupText(line));
        try result.append(allocator, .{ .start = offset, .segment = if (item) |value| 2 * value + 1 else 2 * items, .code = code, .heading = heading, .markup = markup, .html = html, .wording = wording });
        offset = next;
    }
    // A Setext heading's text is heading text, the way an ATX heading line is (ADR 0047).
    for (result.items, 0..) |_, index| if (setextHeading(bytes, result.items, index)) |setext| {
        for (result.items[setext.first..index]) |*member| member.heading = true;
    };
    return result.toOwnedSlice(allocator);
}

/// The text of a source's first level-1 heading that has text (ADR 0048), or null. A
/// level-1 heading is CommonMark's, at the top level and outside code, HTML and comments: one
/// `#` after at most three spaces, followed by a space, a tab or the line's end (ATX), or a
/// paragraph underlined by a line of `=` (Setext). A heading inside a list item or block quote
/// is not one. The text is the heading's as written, less the opening `#` and the spaces or
/// tabs after it, a closing run of `#` that follows a space or tab, and outer spaces and tabs;
/// a Setext paragraph's lines, each so trimmed, are joined by a line feed. Nothing else
/// changes. The caller owns the result.
pub fn levelOneHeading(allocator: std.mem.Allocator, bytes: []const u8) std.mem.Allocator.Error!?[]u8 {
    const lines = try listSegments(allocator, bytes);
    defer allocator.free(lines);
    for (lines, 0..) |line, index| {
        if (!topLevel(line)) continue;
        const text = lineText(bytes, line);
        if (atxLevel(text)) |level| {
            const content = atxText(text);
            if (level == 1 and content.len != 0) return try allocator.dupe(u8, content);
            continue;
        }
        const setext = setextHeading(bytes, lines, index) orelse continue;
        if (setext.level != 1) continue;
        var joined: std.ArrayList(u8) = .empty;
        errdefer joined.deinit(allocator);
        for (lines[setext.first..index], 0..) |member, position| {
            if (position != 0) try joined.append(allocator, '\n');
            try joined.appendSlice(allocator, std.mem.trim(u8, lineText(bytes, member), " \t"));
        }
        return try joined.toOwnedSlice(allocator);
    }
    return null;
}

/// The line's bytes without its ending, or a leading byte-order mark.
fn lineText(bytes: []const u8, line: ListLine) []const u8 {
    const end, _ = lineAt(bytes, line.start);
    const text = bytes[line.start..end];
    return if (line.start == 0 and std.mem.startsWith(u8, text, "\xef\xbb\xbf")) text[3..] else text;
}

fn topLevel(line: ListLine) bool {
    return !line.code and !line.html and !line.inItem();
}

/// The level of an ATX heading line: one to six `#` after at most three spaces, then a
/// space, a tab or the line's end.
fn atxLevel(line: []const u8) ?usize {
    const indent = std.mem.indexOfNone(u8, line, " ") orelse return null;
    if (indent > 3) return null;
    const count = runLength(line, indent, '#');
    const after = indent + count;
    if (count == 0 or count > 6 or (after < line.len and line[after] != ' ' and line[after] != '\t')) return null;
    return count;
}

/// An ATX heading's text: its opening run, a closing run of `#` that follows a space or tab
/// (or is all the text), and outer spaces and tabs removed.
fn atxText(line: []const u8) []const u8 {
    const indent = std.mem.indexOfNone(u8, line, " ").?;
    const content = std.mem.trim(u8, line[indent + runLength(line, indent, '#') ..], " \t");
    var start = content.len;
    while (start > 0 and content[start - 1] == '#') start -= 1;
    if (start == 0) return content[0..0];
    if (start < content.len and (content[start - 1] == ' ' or content[start - 1] == '\t')) return std.mem.trimEnd(u8, content[0..start], " \t");
    return content;
}

/// A Setext underline's heading level: a run of `=` is level 1 and a run of `-` is level 2, after at
/// most three spaces and with only spaces and tabs after the run.
fn setextLevel(line: []const u8) ?usize {
    const indent = std.mem.indexOfNone(u8, line, " ") orelse return null;
    if (indent > 3 or (line[indent] != '=' and line[indent] != '-')) return null;
    if (std.mem.trim(u8, line[indent + runLength(line, indent, line[indent]) ..], " \t").len != 0) return null;
    return if (line[indent] == '=') 1 else 2;
}

const SetextHeading = struct { first: usize, level: usize };

/// The heading that the underline at `lines[index]` closes: the paragraph above it and the underline's
/// level. The paragraph must open at a top-level boundary, not continue an item, a quote or an HTML
/// block, and its first line must not be indented code.
fn setextHeading(bytes: []const u8, lines: []const ListLine, index: usize) ?SetextHeading {
    if (!topLevel(lines[index])) return null;
    const level = setextLevel(lineText(bytes, lines[index])) orelse return null;
    var first = index;
    while (first > 0 and paragraphLine(bytes, lines[first - 1])) first -= 1;
    if (first == index or (first > 0 and !paragraphBoundary(bytes, lines[first - 1])) or
        indentedCode(lineText(bytes, lines[first]))) return null;
    return .{ .first = first, .level = level };
}

/// A line that is Markdown structure with no wording: a thematic break, a Setext underline or a table
/// delimiter row. A code fence's lines are found by the scan that owns fences.
fn markupText(line: []const u8) bool {
    return isBlockSeparator(std.mem.trimStart(u8, line, " \t")) or tableDelimiter(line);
}

/// A GFM table delimiter row: dashes with optional alignment colons in each cell, the cells set apart
/// by pipes. At least one pipe, so a bare run of dashes stays a thematic break or an underline.
fn tableDelimiter(line: []const u8) bool {
    var row = std.mem.trim(u8, line, " \t");
    if (std.mem.indexOfScalar(u8, row, '|') == null) return false;
    if (row[0] == '|') row = row[1..];
    if (row.len != 0 and row[row.len - 1] == '|') row = row[0 .. row.len - 1];
    if (row.len == 0) return false;
    var cells = std.mem.splitScalar(u8, row, '|');
    while (cells.next()) |raw| {
        var cell = std.mem.trim(u8, raw, " \t");
        if (cell.len != 0 and cell[0] == ':') cell = cell[1..];
        if (cell.len != 0 and cell[cell.len - 1] == ':') cell = cell[0 .. cell.len - 1];
        if (cell.len == 0 or std.mem.indexOfNone(u8, cell, "-") != null) return false;
    }
    return true;
}

/// A top-level line of paragraph text: not blank, not a heading, break, fence, quote, or an
/// indented HTML block or comment opener.
fn paragraphLine(bytes: []const u8, line: ListLine) bool {
    if (!topLevel(line)) return false;
    const text = lineText(bytes, line);
    const content = std.mem.trimStart(u8, text, " ");
    return std.mem.trim(u8, text, " \t").len != 0 and atxLevel(text) == null and !isBlockSeparator(content) and
        !fenceLine(content) and !std.mem.startsWith(u8, content, ">") and !isHtmlBlock(content) and !std.mem.startsWith(u8, content, "<!--");
}

/// A line after which a top-level paragraph opens: a blank line, which ends any list item
/// before it, a heading, a break or underline, a code fence, or the end of an HTML block or
/// comment.
fn paragraphBoundary(bytes: []const u8, line: ListLine) bool {
    const text = lineText(bytes, line);
    if (line.html or (!line.code and std.mem.trim(u8, text, " \t").len == 0)) return true;
    if (line.code or line.inItem()) return false;
    const content = std.mem.trimStart(u8, text, " ");
    return atxLevel(text) != null or isBlockSeparator(content) or fenceLine(content);
}

fn fenceLine(content: []const u8) bool {
    return std.mem.startsWith(u8, content, "```") or std.mem.startsWith(u8, content, "~~~");
}

/// Whether a line that opens a block is indented code: four columns of spaces or a tab.
fn indentedCode(line: []const u8) bool {
    const indent = std.mem.indexOfNone(u8, line, " ") orelse return false;
    return indent > 3 or line[indent] == '\t';
}

fn indentation(line: []const u8) usize {
    var cursor: usize = 0;
    while (cursor < line.len and (line[cursor] == ' ' or line[cursor] == '\t')) cursor += 1;
    return cursor;
}

const Marker = struct { len: usize, delimiter: u8, bullet: bool, first: bool };
/// A list marker at the start of `line`, with its following space or tab.
fn listMarker(line: []const u8) ?Marker {
    if (line.len > 1 and std.mem.indexOfScalar(u8, "-+*", line[0]) != null and (line[1] == ' ' or line[1] == '\t')) return .{ .len = 2, .delimiter = line[0], .bullet = true, .first = false };
    var digits: usize = 0;
    while (digits < line.len and digits < 9 and std.ascii.isDigit(line[digits])) digits += 1;
    if (digits == 0 or digits + 1 >= line.len or (line[digits] != '.' and line[digits] != ')') or (line[digits + 1] != ' ' and line[digits + 1] != '\t')) return null;
    return .{ .len = digits + 2, .delimiter = line[digits], .bullet = false, .first = digits == 1 and line[0] == '1' };
}

fn collectLinks(a: std.mem.Allocator, bytes: []const u8, protected: []const Range, output: *std.ArrayList(Range)) std.mem.Allocator.Error!void {
    var i: usize = 0;
    var protected_index: usize = 0;
    var labels: usize = 0;
    while (i < bytes.len) {
        while (protected_index < protected.len and protected[protected_index].end <= i) protected_index += 1;
        if (protected_index < protected.len and i >= protected[protected_index].start) {
            i = protected[protected_index].end;
            continue;
        }
        if (bytes[i] == '\\') {
            i += @min(@as(usize, 2), bytes.len - i);
            continue;
        }
        if (bytes[i] == '<') if (htmlEnd(bytes, i)) |end| {
            i = end;
            continue;
        };
        if (bytes[i] == '[') labels += 1;
        if (bytes[i] == ']' and labels != 0) {
            labels -= 1;
            if (i + 1 < bytes.len and bytes[i + 1] == '(') {
                var examined_end = i + 2;
                if (linkDestination(bytes, i + 2, &examined_end)) |link| {
                    // This bounded extractor does not resolve ambiguous Markdown
                    // precedence. Keep existing exact spans and raw source evidence
                    // instead of emitting overlapping candidate identities.
                    const overlap = for (protected[protected_index..]) |range| {
                        if (range.start >= link.range.end) break false;
                        if (range.end > link.range.start) break true;
                    } else false;
                    if (!overlap) try output.append(a, link.range);
                    i = link.end;
                    continue;
                }
                // Malformed destinations must not repeatedly rescan a long suffix.
                i = examined_end;
                continue;
            }
        }
        if (bytes[i] == '\n') labels = 0;
        i += 1;
    }
}
const Link = struct { range: Range, end: usize };
fn linkDestination(bytes: []const u8, begin: usize, examined_end: *usize) ?Link {
    var i = begin;
    defer examined_end.* = i;
    while (i < bytes.len and (bytes[i] == ' ' or bytes[i] == '\t')) i += 1;
    if (i == bytes.len) return null;
    const angle = bytes[i] == '<';
    if (angle) i += 1;
    const start = i;
    var depth: usize = 0;
    while (i < bytes.len) : (i += 1) {
        const c = bytes[i];
        if (c == '\\') {
            if (i + 1 == bytes.len) return null;
            i += 1;
            continue;
        }
        if (c == '\r' or c == '\n' or c == '<') return null;
        if (angle) {
            if (c == '>') break;
        } else if (c == '(') {
            depth += 1;
        } else if (c == ')') {
            if (depth == 0) break;
            depth -= 1;
        } else if (c == ' ' or c == '\t') break;
    }
    const end = i;
    if (start == end or depth != 0 or i == bytes.len) return null;
    if (angle) {
        if (bytes[i] != '>') return null;
        i += 1;
    }
    const before_space = i;
    while (i < bytes.len and (bytes[i] == ' ' or bytes[i] == '\t')) i += 1;
    if (i < bytes.len and i > before_space and (bytes[i] == '\"' or bytes[i] == '\'' or bytes[i] == '(')) {
        const closing: u8 = if (bytes[i] == '(') ')' else bytes[i];
        i += 1;
        while (i < bytes.len and bytes[i] != closing) : (i += 1) {
            if (bytes[i] == '\\') {
                if (i + 1 == bytes.len) return null;
                i += 1;
            }
        }
        if (i == bytes.len) return null;
        i += 1;
        while (i < bytes.len and (bytes[i] == ' ' or bytes[i] == '\t')) i += 1;
    }
    if (i == bytes.len or bytes[i] != ')') return null;
    return .{ .range = .{ .start = start, .end = end, .form = .link_destination }, .end = i + 1 };
}

fn flush(allocator: std.mem.Allocator, bytes: []const u8, region_start: usize, markup_end: *usize, runs: *std.ArrayList(Run), result: *std.ArrayList(Range)) std.mem.Allocator.Error!void {
    // Index runs once: unmatched delimiters must not cause quadratic rescans.
    var following: std.AutoHashMap(usize, usize) = .init(allocator);
    defer following.deinit();
    var cursor = runs.items.len;
    while (cursor > 0) {
        cursor -= 1;
        const run = &runs.items[cursor];
        run.next = following.get(run.end - run.start);
        if (run.closing) try following.put(run.end - run.start, cursor);
    }
    cursor = 0;
    var plain = @max(region_start, markup_end.*);
    while (cursor < runs.items.len) {
        const run = runs.items[cursor];
        // Inline HTML is opaque only outside code. A comment/tag spelled inside
        // an already matched span is part of that exact scalar, not markup.
        while (plain < run.start) {
            if (bytes[plain] == '<') if (htmlEnd(bytes, plain)) |end| {
                plain = end;
                markup_end.* = end;
                continue;
            };
            plain += 1;
        }
        if (run.start < plain) {
            cursor += 1;
            continue;
        }
        if (run.opening) if (run.next) |closing| {
            const stop = runs.items[closing];
            if (run.end < stop.start) {
                // A code span cannot cross a blank/block boundary (flush), and
                // its raw scalar may include ordinary single line endings.
                std.debug.assert(stop.start <= bytes.len);
                try result.append(allocator, .{ .start = run.end, .end = stop.start });
                plain = stop.end;
                cursor = closing + 1;
                continue;
            }
        };
        cursor += 1;
    }
    runs.clearRetainingCapacity();
}

fn htmlEnd(bytes: []const u8, start: usize) ?usize {
    if (std.mem.startsWith(u8, bytes[start..], "<!--")) return if (std.mem.indexOfPos(u8, bytes, start + 4, "-->")) |end| end + 3 else bytes.len;
    var cursor = start + 1;
    if (cursor < bytes.len and bytes[cursor] == '/') cursor += 1;
    if (cursor == bytes.len or !std.ascii.isAlphabetic(bytes[cursor])) return null;
    var quote: ?u8 = null;
    while (cursor < bytes.len) : (cursor += 1) {
        const byte = bytes[cursor];
        if (quote) |active| {
            if (byte == active) quote = null;
        } else if (byte == '\'' or byte == '"') {
            quote = byte;
        } else if (byte == '>') return cursor + 1;
    }
    return null;
}

fn runLength(bytes: []const u8, start: usize, byte: u8) usize {
    var cursor = start;
    while (cursor < bytes.len and bytes[cursor] == byte) cursor += 1;
    return cursor - start;
}

fn isHeading(line: []const u8) bool {
    const count = runLength(line, 0, '#');
    return count > 0 and count <= 6 and (count == line.len or line[count] == ' ' or line[count] == '\t');
}

fn isBlockSeparator(line: []const u8) bool {
    if (line.len == 0 or std.mem.indexOfScalar(u8, "-_*=", line[0]) == null) return false;
    var count: usize = 0;
    for (line) |byte| {
        if (byte == line[0]) count += 1 else if (byte != ' ' and byte != '\t') return false;
    }
    return count >= 3 or (count > 0 and (line[0] == '=' or line[0] == '-'));
}

fn contentStart(line: []const u8) usize {
    var cursor: usize = 0;
    while (cursor < line.len) {
        var spaces: usize = 0;
        while (cursor < line.len and line[cursor] == ' ') : (cursor += 1) spaces += 1;
        if (spaces >= 4 or (cursor < line.len and line[cursor] == '\t')) return line.len;
        if (cursor < line.len and line[cursor] == '>') {
            cursor += 1;
            if (cursor < line.len and line[cursor] == ' ') cursor += 1;
            continue;
        }
        const marker = listMarker(line[cursor..]) orelse return cursor;
        cursor += marker.len;
    }
    return cursor;
}

fn isHtmlBlock(line: []const u8) bool {
    if (line.len < 2 or line[0] != '<') return false;
    // Block HTML has no inline Markdown interpretation. Comments are handled
    // separately so Markdown after an inline closing comment remains eligible.
    const names = [_][]const u8{ "address", "article", "aside", "blockquote", "body", "div", "dl", "fieldset", "figure", "footer", "form", "h1", "h2", "h3", "h4", "h5", "h6", "header", "hr", "html", "li", "main", "nav", "ol", "p", "pre", "script", "section", "style", "table", "tbody", "td", "th", "thead", "tr", "ul" };
    const start: usize = if (line[1] == '/') 2 else 1;
    for (names) |name| {
        if (line.len > start + name.len and std.ascii.eqlIgnoreCase(line[start..][0..name.len], name) and std.mem.indexOfScalar(u8, " \t>/", line[start + name.len]) != null) return true;
    }
    return false;
}

/// One character for each line of `source`: `M` for markup, `H` for a heading, `c` for code, `.` for the rest.
fn structureOf(a: std.mem.Allocator, source: []const u8) ![]const u8 {
    const lines = try listSegments(a, source);
    defer a.free(lines);
    const kinds = try a.alloc(u8, lines.len);
    for (lines, kinds) |line, *kind| kind.* = if (line.markup) 'M' else if (line.heading) 'H' else if (line.code) 'c' else '.';
    return kinds;
}

test "line structure marks fence lines, table delimiter rows, breaks and underlines as markup and a Setext heading's text as heading" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_]struct { source: []const u8, lines: []const u8 }{
        // Markup: a fence's two lines, with or without an info string, in either fence kind, and an empty fence's.
        .{ .source = "Intro.\n\n```zig\nloan.renew()\n```\n", .lines = "..McM" },
        .{ .source = "~~~\nx\n~~~\n", .lines = "McM" },
        .{ .source = "```\n```\n", .lines = "MM" },
        // Markup: a table's delimiter row with and without alignment and outer pipes, not its other rows.
        .{ .source = "| a | b |\n| :--- | ---: |\n| 1 | 2 |\n", .lines = ".M." },
        .{ .source = "a | b\n-|-\n1 | 2\n", .lines = ".M." },
        // Markup and heading: an underline is markup and the paragraph above it is heading text.
        .{ .source = "Loan renewal\n============\nBody.\n", .lines = "HM." },
        .{ .source = "Loan\nrenewal\n---\nBody.\n", .lines = "HHM." },
        // Markup: a thematic break under no paragraph heads nothing.
        .{ .source = "One.\n\n***\n\nTwo.\n", .lines = "..M.." },
        // Not markup: code that looks like structure, prose, a list, and a pipe row that is no delimiter.
        .{ .source = "```\n| --- |\n---\n```\n", .lines = "MccM" },
        .{ .source = "a - b\nPeriod | 14 days\n", .lines = ".." },
        .{ .source = "- Item.\n- Item two.\n", .lines = ".." },
        // Not a heading: the paragraph above an underline that follows a list item is the item's, and the
        // underline is a thematic break there.
        .{ .source = "- Item.\n---\n", .lines = ".M" },
    }) |case| try std.testing.expectEqualStrings(case.lines, try structureOf(a, case.source));
}

/// `pieces` of `bytes` as text: `t[...]` for each run of text and `c[...]` for each span's interior.
fn piecesOf(a: std.mem.Allocator, bytes: []const u8) ![]const u8 {
    var out: std.Io.Writer.Allocating = .init(a);
    for (try pieces(a, bytes)) |piece| switch (piece) {
        .text => |text| try out.writer.print("t[{s}]", .{text}),
        .code => |code| try out.writer.print("c[{s}]", .{code}),
    };
    return out.toOwnedSlice();
}

test "a line's pieces are its text and the interiors of its code spans, with the delimiter runs in neither" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_]struct { line: []const u8, expected: []const u8 }{
        // Spans: one, two, one that fills the line, and one whose longer delimiter holds a backtick.
        .{ .line = "Show `Loan renewed!` now", .expected = "t[Show ]c[Loan renewed!]t[ now]" },
        .{ .line = "`a` and `b`", .expected = "c[a]t[ and ]c[b]" },
        .{ .line = "`Only`", .expected = "c[Only]" },
        .{ .line = "a ``x`y`` b", .expected = "t[a ]c[x`y]t[ b]" },
        // The interior is exact, padding and markup included.
        .{ .line = "` _x_ `", .expected = "c[ _x_ ]" },
        // Text: no backtick, a backtick no equal run closes, an escaped one, runs of unequal length, and a fence line.
        .{ .line = "Loan renewed!", .expected = "t[Loan renewed!]" },
        .{ .line = "a ` b", .expected = "t[a ` b]" },
        .{ .line = "a\\`b`", .expected = "t[a\\`b`]" },
        .{ .line = "`a``", .expected = "t[`a``]" },
        .{ .line = "```", .expected = "t[```]" },
        // The tail of an escaped run opens a span that an equal run closes.
        .{ .line = "\\``x`", .expected = "t[\\`]c[x]" },
    }) |case| try std.testing.expectEqualStrings(case.expected, try piecesOf(a, case.line));
    try std.testing.expectEqual(@as(usize, 0), (try pieces(a, "")).len);
    // A line holds no carriage return or line feed: the scan lets a span cross one, and a span that does would print it.
    for ([_][]const u8{ "`a\r- b`", "a\rb", "a\nb", "`a\r\nb`" }) |line| try std.testing.expectError(error.LineBreak, pieces(a, line));
}
