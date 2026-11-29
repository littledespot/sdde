//! The validated Specify publication candidate: what whole-specification validation checks before a run publishes
//! `spec.md`. It lives in memory for one run and is never persisted or read back; a run starts again from its inputs
//! (ADR 0009).
const std = @import("std");
const spec = @import("specification.zig");
const reference = @import("reference_snapshot.zig");
const clarification = @import("clarification_inputs.zig");
pub const State = struct {
    feature: @import("feature_identity.zig").FeatureId,
    reference: reference.Snapshot,
    brief: spec.Brief,
    content: spec.IdentifiedContent,
    coverage: @import("specification_coverage.zig").Coverage,
    clarification: struct { state_ordinal: u64, revision: u64 },
};
pub const Error = @import("reference_extraction_contract.zig").Error || error{InvalidSpecificationState};
pub const ContractSource = @import("../ports/workflow_contract_source.zig").Source;
/// The Unicode port that the candidate's checks re-quote extraction claims with (ADR 0036).
pub const Normalizer = @import("../ports/unicode_normalizer.zig").Normalizer;

pub fn validateReference(allocator: std.mem.Allocator, value: reference.Snapshot, contracts: ?ContractSource, normalizer: Normalizer) Error!void {
    const binding = value.extraction_contract orelse return error.REFERENCE_EXTRACTION_CONTRACT_UNAVAILABLE;
    const source = contracts orelse return error.REFERENCE_EXTRACTION_CONTRACT_UNAVAILABLE;
    try @import("reference_extraction_contract.zig").validate(allocator, binding, source.resolve(binding.workflow_id), value.inputs.chunks.partition);
    reference.validate(allocator, value, normalizer) catch |err| return if (err == error.OutOfMemory) error.OutOfMemory else error.InvalidSpecificationState;
}

pub fn validate(allocator: std.mem.Allocator, state: State, feature: @import("feature_identity.zig").FeatureId, contracts: ?ContractSource, normalizer: Normalizer) Error!void {
    try validateReference(allocator, state.reference, contracts, normalizer);
    if (!std.mem.eql(u8, state.feature.bytes, feature.bytes) or
        !std.mem.eql(u8, state.reference.inputs.corpus.feature_id.bytes, feature.bytes) or
        state.clarification.state_ordinal == 0 or state.clarification.revision == 0 or
        !state.reference.inputs.corpus.state_id.eql(state.reference.extraction.state_id) or
        state.reference.conflicts.len != 0) return error.InvalidSpecificationState;
    var entity_count: usize = 0;
    for (state.content.records) |record| if (record.proposal.content == .entity) {
        entity_count += 1;
    };
    if (!spec.entityMembershipSatisfied(state.content.entities.disposition, entity_count)) return error.InvalidSpecificationState;
    validateAssociations(allocator, state) catch |err| return if (err == error.OutOfMemory) error.OutOfMemory else error.InvalidSpecificationState;
    var largest: [std.meta.tags(spec.Kind).len]u32 = @splat(0);
    for (spec.required_record_families) |kind| if (!spec.hasRecords(state.content, kind)) return error.InvalidSpecificationState;
    for (state.content.records, 0..) |record, position| {
        const index = @intFromEnum(record.id.kind);
        if (record.id.kind != std.meta.activeTag(record.proposal.content) or record.id.ordinal <= largest[index]) return error.InvalidSpecificationState;
        largest[index] = record.id.ordinal;
        // An edge case links to an acceptance criterion it may link to; no other record links.
        if (!@import("scenario_link.zig").validStored(state.content.records, position)) return error.InvalidSpecificationState;
    }
}

pub fn checkClarifications(state: clarification.ValidatedState) Error!clarification.State {
    const value = state.value orelse return error.InvalidSpecificationState;
    for (value.records) |record| {
        const id = clarification.Id.parse(record.id) orelse return error.InvalidSpecificationState;
        if (id.stage == .spec and record.status == .open) return error.InvalidSpecificationState;
    }
    return value;
}

fn validateAssociations(backing: std.mem.Allocator, state: State) !void {
    var scratch: std.heap.ArenaAllocator = .init(backing);
    defer scratch.deinit();
    const allocator = scratch.allocator();
    const records = try @import("reference_support.zig").snapshot(allocator, state.reference);
    try @import("specification_provenance.zig").validateStored(allocator, state.reference.inputs, .{ .records = state.reference.passive_records, .occurrences = state.reference.passive_occurrences }, records, state.brief, state.content);
    // ADR 0048: the title is the one the captured sources yield.
    try @import("specification_title.zig").validateStored(allocator, state.reference.inputs, state.content.display_name);
    const coverage = @import("specification_coverage.zig");
    const checked = try coverage.checkRecords(allocator, records, state.brief, state.content);
    if (checked != .valid) return error.InvalidSpecificationState;
    const canonical = @import("canonical_json.zig");
    if (!std.mem.eql(u8, try canonical.encode(coverage.Coverage, allocator, checked.valid), try canonical.encode(coverage.Coverage, allocator, state.coverage))) return error.InvalidSpecificationState;
}
