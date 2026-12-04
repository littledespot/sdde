//! The engine's stack-neutral, versioned name transforms: a semantic name source, such as a feature ID or an entity
//! name, becomes one file-name stem (10-toolchain-presets.md:159-166; ADR 0050 Decision 4). A preset placement names the
//! transform it uses; the engine owns each transform's tokenization, case conversion and empty or invalid results, and no
//! host-library default stands in.
const std = @import("std");
const unicode = @import("../ports/unicode_normalizer.zig");

/// The closed set of transforms. A preset names one by its versioned ID; an unknown ID rejects the preset.
pub const Transform = enum {
    /// ASCII kebab-case. Words split at every character that is not an ASCII letter or digit, at a lower-case letter or
    /// digit followed by an upper-case letter, and before the last upper-case letter of a run of capitals followed by a
    /// lower-case letter (`HTTPServer` is `http-server`). Words join lower-cased with `-`. Non-ASCII punctuation, spaces,
    /// controls and format characters split words as ASCII ones do. A non-ASCII letter, mark, digit or symbol has no
    /// ASCII spelling but a transliteration, so a source with one yields no stem (ADR 0007; ADR 0050 Decision 4), and so
    /// does one with no letter or digit.
    kebab_case_v1,

    pub fn id(self: Transform) []const u8 {
        return switch (self) {
            .kebab_case_v1 => "kebab-case@1",
        };
    }

    pub fn parse(bytes: []const u8) ?Transform {
        inline for (@typeInfo(Transform).@"enum".fields) |field| {
            const member: Transform = @enumFromInt(field.value);
            if (std.mem.eql(u8, bytes, member.id())) return member;
        }
        return null;
    }
};

/// The stem the transform makes of `source`, or null when it makes none. The classifier says which non-ASCII characters
/// separate words. The caller owns the result.
pub fn apply(allocator: std.mem.Allocator, transform: Transform, source: []const u8, classifier: unicode.LexicalClassifier) std.mem.Allocator.Error!?[]u8 {
    return switch (transform) {
        .kebab_case_v1 => kebab(allocator, source, classifier),
    };
}

fn kebab(allocator: std.mem.Allocator, source: []const u8, classifier: unicode.LexicalClassifier) std.mem.Allocator.Error!?[]u8 {
    const view = std.unicode.Utf8View.init(source) catch return null;
    var scalars = view.iterator();
    while (scalars.nextCodepoint()) |scalar| if (scalar >= 0x80 and !classifier.isBoundary(scalar)) return null;
    var out: std.ArrayList(u8) = .empty;
    errdefer out.deinit(allocator);
    var pending_break = false;
    // Every byte of a non-ASCII separator is outside ASCII, so it splits words as an ASCII separator does.
    for (source, 0..) |byte, index| {
        if (!std.ascii.isAlphanumeric(byte)) {
            pending_break = true;
            continue;
        }
        if (index > 0 and std.ascii.isUpper(byte)) {
            const previous = source[index - 1];
            const next_lower = index + 1 < source.len and std.ascii.isLower(source[index + 1]);
            if (std.ascii.isLower(previous) or std.ascii.isDigit(previous) or (std.ascii.isUpper(previous) and next_lower)) pending_break = true;
        }
        if (pending_break and out.items.len != 0) try out.append(allocator, '-');
        pending_break = false;
        try out.append(allocator, std.ascii.toLower(byte));
    }
    if (out.items.len == 0) {
        out.deinit(allocator);
        return null;
    }
    return try out.toOwnedSlice(allocator);
}

/// A classifier for the tests: the non-ASCII punctuation and spaces they use, and nothing else.
fn testBoundary(scalar: u21) bool {
    return scalar == 0x2019 or scalar == 0x2014 or scalar == 0x00A0;
}
const test_classifier: unicode.LexicalClassifier = .{ .boundary_fn = testBoundary };

test "kebab-case@1 gives each fixed vector its stem" {
    const vectors = [_][2][]const u8{
        .{ "Loan renewal", "loan-renewal" },
        .{ "loanRenewal", "loan-renewal" },
        .{ "LoanRenewal", "loan-renewal" },
        .{ "HTTPServer", "http-server" },
        .{ "hello-world", "hello-world" },
        .{ "a/b_c", "a-b-c" },
        .{ "  Loan  ", "loan" },
        .{ "Order2Item", "order2-item" },
        .{ "v2", "v2" },
        // Non-ASCII punctuation and spaces split words.
        .{ "Customer\u{2019}s account", "customer-s-account" },
        .{ "Loan\u{2014}renewal", "loan-renewal" },
        .{ "Loan\u{00A0}renewal", "loan-renewal" },
    };
    for (vectors) |vector| {
        const stem = (try apply(std.testing.allocator, .kebab_case_v1, vector[0], test_classifier)).?;
        defer std.testing.allocator.free(stem);
        try std.testing.expectEqualStrings(vector[1], stem);
    }
}

test "kebab-case@1 makes no stem of an empty source or one with a non-ASCII letter, and transforms parse by their versioned ID" {
    for ([_][]const u8{ "", "  ", "--", "\u{2019}", "Caf\u{00E9}", "\u{540D}\u{524D}", "bad\xff" }) |source| {
        try std.testing.expect(try apply(std.testing.allocator, .kebab_case_v1, source, test_classifier) == null);
    }
    try std.testing.expectEqual(@as(?Transform, .kebab_case_v1), Transform.parse("kebab-case@1"));
    try std.testing.expect(Transform.parse("kebab-case@2") == null);
    try std.testing.expect(Transform.parse("kebab-case") == null);
}
