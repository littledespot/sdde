//! Execution-local semantic candidates. Structural validation is not proof that
//! a model found every conflict; no record here is a persisted snapshot.
const std = @import("std");
pub const extraction = @import("reference_extraction.zig");
pub const evidence = @import("reference_evidence.zig");
pub const text = extraction.text;
pub const Error = extraction.Error || error{InvalidReferenceReconciliation};
pub const ClaimId = extraction.ClaimId;
pub const CitationId = extraction.CitationId;
pub const PartitionId = struct {
    pub const model_scalar = "ordinal";
    ordinal: u32,
};
pub const SummaryId = struct {
    pub const model_scalar = "ordinal";
    ordinal: u32,
};
pub const StatementId = struct {
    pub const model_scalar = "ordinal";
    ordinal: u32,
};
pub const SignalId = struct {
    pub const model_scalar = "ordinal";
    ordinal: u32,
};
pub const ConflictId = struct {
    pub const model_scalar = "ordinal";
    ordinal: u32,
};
pub const Item = struct {
    claim: extraction.Claim,
    source_id: evidence.identity.SourceId,
    /// The source's path in the reference directory, which a form names where it quotes the source's lines.
    source_path: []const u8,
    block_id: evidence.identity.BlockId,
    citations: []const extraction.Citation,
};
pub const Items = struct { state_id: evidence.identity.StateId, entries: []const Item, extraction: []const extraction.ChunkResult = &.{} };
pub const Level = enum { within_source, cross_source, global };
/// Local grouping coordinates are not canonical identities or model input.
pub const GroupIndex = struct { value: usize };
pub const Group = struct { level: Level, round: u32, claim_ids: []const ClaimId, children: []const GroupIndex };
pub const Layout = struct { items: Items, group_size: u32, groups: []const Group };
pub const Partition = struct { id: PartitionId, group: Group };
pub const Plan = struct { layout: Layout, partitions: []const Partition };
pub const TokenReference = struct { token_id: extraction.tokens.Id };
pub const ContentProposal = union(enum) {
    model: extraction.ProposalContent,
    preserved_token: TokenReference,
    pub const model_tags = .{ .preserved_token = "exact_text" };
};
pub const Content = union(enum) {
    model: extraction.Content,
    preserved_token: TokenReference,
    pub const model_tags = .{ .preserved_token = "exact_text" };
};
pub const StatementProposal = struct { claim_ids: []const ClaimId, content: ContentProposal };
pub fn equivalentContent(left: Content, right: Content) bool {
    if (std.meta.activeTag(left) != std.meta.activeTag(right)) return false;
    return switch (left) {
        .preserved_token => |token| std.meta.eql(token, right.preserved_token),
        .model => |model| result: {
            if (std.meta.activeTag(model) != std.meta.activeTag(right.model)) break :result false;
            break :result switch (model) {
                inline .business, .scope_guard => |value, tag| text.equivalentBusiness(value, @field(right.model, @tagName(tag))),
                inline else => |value, tag| text.equivalentReference(value, @field(right.model, @tagName(tag))),
            };
        },
    };
}
pub const ValidatedStatement = struct { claim_ids: []const ClaimId, content: Content };
pub const Statement = struct { id: StatementId, claim_ids: []const ClaimId, content: Content };
pub const SummaryProposal = struct { statements: []const StatementProposal };
/// Native projection evidence, excluded from model-facing summaries. Original
/// candidate indices, field origins and repair occurrences remain unchanged.
pub const SummaryProjection = struct {
    source: diagnostic.Source,
    originals: []const ValidatedStatement,
    /// At each original candidate index, the retained statement's local index.
    statement_indices: []const usize,
    /// Native parent construction; the child's original producer stays in history.
    carried_from: ?SummaryId = null,
};
pub const Summary = struct { id: SummaryId, partition_id: PartitionId, member_claim_ids: []const ClaimId, member_summary_ids: []const SummaryId, statements: []const Statement, projection: SummaryProjection, validation: @import("atomic_repair.zig").Snapshot };
/// Immutable append-only execution history; appending a summary does not copy
/// every previous summary or mutate an older workflow value.
pub const SummaryHistory = struct { value: Summary, previous: ?*const SummaryHistory };
pub const Progress = struct { plan: Plan, latest: ?*const SummaryHistory, summary_count: usize, next_statement_ordinal: u32 };
pub const Input = struct { progress: Progress, partition: Partition, items: []const Item, summaries: []const Summary, member_summary_ids: []const SummaryId, purpose: enum { summary, global } };
pub const Disposition = enum { retained, superseded, duplicate, conflicting };
pub const ClaimDisposition = struct { claim_id: ClaimId, disposition: Disposition, related_claim_ids: []const ClaimId };
pub const ClaimDispositionProposal = struct {
    claim_id: ClaimId,
    disposition: union(Disposition) {
        retained: struct {},
        superseded: struct { related_claim_ids: []const ClaimId },
        duplicate: struct { target_claim_id: ClaimId },
        conflicting: struct { related_claim_ids: []const ClaimId },
    },

    /// Shape conversion only; native relationship validation owns acceptance.
    pub fn canonical(self: ClaimDispositionProposal, allocator: std.mem.Allocator) std.mem.Allocator.Error!ClaimDisposition {
        return .{ .claim_id = self.claim_id, .disposition = self.disposition, .related_claim_ids = switch (self.disposition) {
            .retained => &.{},
            .duplicate => |choice| try allocator.dupe(ClaimId, &.{choice.target_claim_id}),
            inline .superseded, .conflicting => |choice| choice.related_claim_ids,
        } };
    }
};
pub const SignalProposal = struct { claim_ids: []const ClaimId, content: ContentProposal };
pub const SignalSelectionId = struct {
    ordinal: u32,
    pub const model_scalar = "ordinal";
};
pub const ValidatedSignal = struct { claim_ids: []const ClaimId, citation_ids: []const CitationId, content: Content };
pub const ConflictKind = enum { mutually_exclusive, precedence_missing, value_mismatch, scope_mismatch };
pub const ConflictProposal = struct {
    pub const model_fields = .{ .summary = @import("text_field_policy.zig").Field.reconciliation_conflict };
    claim_ids: []const ClaimId,
    kind: ConflictKind,
    summary: text.ReferenceSemanticText,
};
pub const ValidatedConflict = struct { claim_ids: []const ClaimId, citation_ids: []const CitationId, kind: ConflictKind, summary: text.ValidatedReferenceSemanticText, resolution: enum { unresolved } };
pub const Proposal = struct { conflict_groups: []const @import("reference_conflict_groups.zig").Group = &.{}, claim_dispositions: []const ClaimDispositionProposal, signals: []const SignalProposal, conflicts: []const ConflictProposal };
pub const diagnostic = @import("reference_reconciliation_diagnostic.zig");
pub const Raw = struct { source: diagnostic.Source = .{}, input: Input, bytes: []const u8 };
pub const Phase = enum { dispositions, signals, complete };
pub const Parsed = struct { phase: Phase = .complete, source: diagnostic.Source = .{}, input: Input, proposal: union(enum) { summary: SummaryProposal, global: Proposal }, carried_from: ?SummaryId = null };
pub const CheckedSummary = struct { input: Input, statements: []const ValidatedStatement, projection: SummaryProjection, validation: @import("atomic_repair.zig").Snapshot };
pub const SummaryAssignment = struct { checked: CheckedSummary, id: SummaryId, statement_ids: []const StatementId, next_statement_ordinal: u32 };
pub const CheckedDispositions = struct { phase: Phase = .complete, source: diagnostic.Source = .{}, input: Input, proposal: Proposal, dispositions: []const ClaimDisposition };
pub const CheckedSignals = struct { prior: CheckedDispositions, signals: []const ValidatedSignal };
pub const CheckedConflicts = struct { prior: CheckedSignals, conflicts: []const ValidatedConflict };
pub const RecordAssignments = struct {
    checked: CheckedConflicts,
    signal_ids: []const SignalId,
    conflict_ids: []const ConflictId,

    /// The validated dispositions the signals and conflicts were built on. The one place the checked chain is
    /// unwound, so no reader spells its nesting.
    pub fn global(self: RecordAssignments) CheckedDispositions {
        return self.checked.prior.prior;
    }

    /// The same chain over other dispositions, proposal, signals and conflicts, with their identities: the one place the
    /// checked chain is rebuilt, as `global` is the one place it is unwound. The caller owns the validity of what it passes.
    pub fn rebuilt(self: RecordAssignments, dispositions: []const ClaimDisposition, proposal: Proposal, signals: []const ValidatedSignal, signal_ids: []const SignalId, conflicts: []const ValidatedConflict, conflict_ids: []const ConflictId) RecordAssignments {
        var checked = self.checked;
        checked.prior.prior.dispositions = dispositions;
        checked.prior.prior.proposal = proposal;
        checked.prior.signals = signals;
        checked.conflicts = conflicts;
        return .{ .checked = checked, .signal_ids = signal_ids, .conflict_ids = conflict_ids };
    }
};
pub const Signal = struct { id: SignalId, value: ValidatedSignal };
pub const Conflict = struct { id: ConflictId, value: ValidatedConflict };
pub const Records = struct {
    assignments: RecordAssignments,
    signals: []const Signal,
    conflicts: []const Conflict,
    /// The claims an applied user answer superseded (ADR 0025). Execution-local: a supersession the model proposed is not
    /// one, and the persisted snapshot does not carry it.
    answer_superseded: []const ClaimId = &.{},
    /// The claims an applied user answer kept (ADR 0025). Unlike `answer_superseded` it is persisted with the snapshot, since
    /// what a retained question claim may map to depends on it each time the snapshot is read back.
    answer_retained: []const ClaimId = &.{},
    /// The conflicts an applied user answer dropped, each with the subject of the form that conflict owned. Execution-local:
    /// it lets the clarification refresh close such a form that is still open (ADR 0025), and the persisted snapshot does
    /// not carry it.
    answer_dropped: []const DroppedConflict = &.{},
};
/// A conflict an applied answer dropped: the subject of its clarification form, and the answer that decided it by the
/// response it came from and the option key it chose.
pub const DroppedConflict = struct { subject: @import("clarification_inputs.zig").Subject, response_id: u64, key: []const u8 };
pub const Accounted = struct {
    records: Records,
    outcome: enum { complete, blocked },

    pub fn global(self: Accounted) CheckedDispositions {
        return self.records.assignments.global();
    }
};

pub fn item(items: Items, id: ClaimId) Error!Item {
    if (id.ordinal == 0 or id.ordinal > items.entries.len) return error.InvalidReferenceReconciliation;
    const result = items.entries[id.ordinal - 1];
    if (result.claim.id.ordinal != id.ordinal) return error.InvalidReferenceReconciliation;
    return result;
}
/// Canonical citation union in selected-claim order. Callers validate selection
/// uniqueness and stage eligibility; this constructor does not decide support.
/// The caller owns the returned slice.
pub fn citationUnion(allocator: std.mem.Allocator, items: Items, ids: []const ClaimId) Error![]const CitationId {
    var result: std.ArrayList(CitationId) = .empty;
    errdefer result.deinit(allocator);
    for (ids) |id| for ((try item(items, id)).claim.citation_ids) |citation| {
        if (!contains(CitationId, result.items, citation)) try result.append(allocator, citation);
    };
    return result.toOwnedSlice(allocator);
}
pub fn contains(comptime Id: type, ids: []const Id, id: Id) bool {
    for (ids) |value| if (value.ordinal == id.ordinal) return true;
    return false;
}
pub fn unique(comptime Id: type, ids: []const Id) Error!void {
    for (ids, 0..) |id, index| if (id.ordinal == 0 or contains(Id, ids[0..index], id)) return error.InvalidReferenceReconciliation;
}
pub fn sameSet(comptime Id: type, a: []const Id, b: []const Id) Error!void {
    try unique(Id, a);
    try unique(Id, b);
    if (a.len != b.len) return error.InvalidReferenceReconciliation;
    for (a) |id| if (!contains(Id, b, id)) return error.InvalidReferenceReconciliation;
}
pub fn next(current: u32) Error!u32 {
    return std.math.add(u32, current, 1) catch error.InvalidReferenceReconciliation;
}
pub fn ordinal(index: usize) Error!u32 {
    return std.math.cast(u32, index + 1) orelse error.InvalidReferenceReconciliation;
}
