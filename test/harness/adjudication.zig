//! Pure adjudication of one immutable retained E2E report from an adjudication record. The original workflow report remains
//! unchanged. The adjudication owner is one function of the workflow's report kind: what its report is, what a judge is
//! given from it, and the acceptance its native outcome and the judgment give together. Spec's is instantiated here, and
//! Plan's in `plan_adjudication.zig`.
const std = @import("std");
const c = @import("contracts.zig");
const native = @import("e2e/contracts.zig");
const gate = @import("e2e/acceptance.zig");
const judgment = @import("judgment.zig");
const identity = @import("review_identity.zig");
const strict = @import("../../src/domain/strict_json.zig");

pub const Error = std.mem.Allocator.Error || error{InvalidAdjudication};

/// The stage that rejected a record or its original report, in the order they run.
pub const Stage = enum { report, record, reviewer, capture, judgment };
/// Why `evaluateReporting` returned `InvalidAdjudication`: the stage and, for the judgment stage, the
/// rubric-judgment diagnostic (criterion, evidence index and reason) when the judgment owner gave one.
pub const Rejection = struct { stage: Stage, judgment: ?judgment.Diagnostic = null };

/// What a workflow's report kind supplies:
/// - `RecordSchema` and `AdjudicationSchema`, the one-member enums that version the record and its result;
/// - `Report`, the retained report's closed type;
/// - `parseOriginal`, which decodes the retained bytes into it;
/// - `capture`, the inputs a judge was given, or null when the report holds none;
/// - `acceptance`, the native outcome and the judgment joined.
pub fn Adjudicator(comptime Kind: type) type {
    return struct {
        pub const ReviewRecord = struct {
            schema: Kind.RecordSchema,
            reviewer: []const u8,
            reviewed_at_utc: []const u8,
            proposal: judgment.Proposal,
        };
        pub const Decision = struct {
            schema: Kind.AdjudicationSchema = Kind.adjudication_schema,
            reviewer: []const u8,
            reviewed_at_utc: []const u8,
            judgment: judgment.Result,
            acceptance: gate.Result,
        };

        /// All returned strings and judgments belong to the caller's arena.
        pub fn evaluate(a: std.mem.Allocator, record_bytes: []const u8, original_report_bytes: []const u8) Error!Decision {
            var rejection: ?Rejection = null;
            return @This().evaluateReporting(a, record_bytes, original_report_bytes, &rejection);
        }

        /// `evaluate`, and on `InvalidAdjudication` it also names the stage that rejected in `rejection`, so a
        /// command-line caller can say why instead of only that the record is invalid.
        pub fn evaluateReporting(a: std.mem.Allocator, record_bytes: []const u8, original_report_bytes: []const u8, rejection: *?Rejection) Error!Decision {
            rejection.* = null;
            const original = Kind.parseOriginal(a, original_report_bytes) catch |err| return stageFailure(rejection, .report, err);
            const record = c.decode(ReviewRecord, a, record_bytes) catch |err| return stageFailure(rejection, .record, err);
            if (!identity.validReviewer(record.reviewer) or !identity.validUtcTimestamp(record.reviewed_at_utc)) return stageFailure(rejection, .reviewer, error.InvalidAdjudication);
            // The capture is created at the production publication handoff, before any
            // adjudication. A capture supplied elsewhere cannot substitute it.
            const input = Kind.capture(original) orelse return stageFailure(rejection, .capture, error.InvalidAdjudication);
            validateCapture(a, input) catch |err| return stageFailure(rejection, .capture, err);
            var diagnostic: ?judgment.Diagnostic = null;
            const scored = judgment.validate(a, &diagnostic, input, try std.json.Stringify.valueAlloc(a, record.proposal, .{})) catch |err| {
                if (err == error.OutOfMemory) return error.OutOfMemory;
                rejection.* = .{ .stage = .judgment, .judgment = diagnostic };
                return error.InvalidAdjudication;
            };
            return .{
                .reviewer = record.reviewer,
                .reviewed_at_utc = record.reviewed_at_utc,
                .judgment = scored,
                .acceptance = try Kind.acceptance(a, original, scored),
            };
        }
    };
}

const SpecKind = struct {
    const RecordSchema = enum { @"spec-adjudication-record/v1" };
    const AdjudicationSchema = enum { @"spec-adjudication/v3" };
    const adjudication_schema: AdjudicationSchema = .@"spec-adjudication/v3";

    fn parseOriginal(a: std.mem.Allocator, bytes: []const u8) Error!native.Report {
        const limits: strict.Limits = .{ .maximum_depth = 128 };
        var tree = strict.parse(a, bytes, limits, false, null) catch |err| return invalid(err);
        defer tree.deinit();
        if (tree.value != .object or !tree.value.object.contains("schema") or !tree.value.object.contains("origin")) return error.InvalidAdjudication;
        const report = strict.decode(native.Report, a, bytes, limits) catch |err| return invalid(err);
        if (report.origin != .live) return error.InvalidAdjudication;
        return report;
    }

    fn capture(report: native.Report) ?c.Capture {
        return report.evaluation_inputs;
    }

    fn acceptance(a: std.mem.Allocator, report: native.Report, scored: judgment.Result) Error!gate.Result {
        return gate.evaluateJudgment(a, report, scored);
    }
};

const spec = Adjudicator(SpecKind);
pub const Record = spec.ReviewRecord;
pub const Adjudication = spec.Decision;
pub const evaluate = spec.evaluate;
pub const evaluateReporting = spec.evaluateReporting;

/// The judge's inputs are internally consistent and are the case and rubric they carry, as their own bytes parse.
pub fn validateCapture(a: std.mem.Allocator, input: c.Capture) Error!void {
    c.validateCapture(input) catch |err| return invalid(err);
    const selected = c.parseCase(a, input.case_bytes) catch |err| return invalid(err);
    const rubric = c.parseRubric(a, input.rubric_bytes) catch |err| return invalid(err);
    if (!std.mem.eql(u8, try std.json.Stringify.valueAlloc(a, selected, .{}), try std.json.Stringify.valueAlloc(a, input.case, .{})) or
        !std.mem.eql(u8, try std.json.Stringify.valueAlloc(a, rubric, .{}), try std.json.Stringify.valueAlloc(a, input.rubric, .{}))) return error.InvalidAdjudication;
}

pub fn invalid(err: anyerror) Error {
    return if (err == error.OutOfMemory) error.OutOfMemory else error.InvalidAdjudication;
}

/// An allocation failure stays one; any other failure of `stage` is a rejection that names it.
fn stageFailure(rejection: *?Rejection, stage: Stage, err: anyerror) Error {
    if (err == error.OutOfMemory) return error.OutOfMemory;
    rejection.* = .{ .stage = stage };
    return error.InvalidAdjudication;
}
