const std = @import("std");
const pipeline = @import("../../domain/pipeline.zig");
const state = @import("../../domain/specification_state.zig");
const snapshot = @import("../../domain/reference_snapshot.zig");
const coverage = @import("../../domain/specification_coverage.zig");
pub const Action = struct {
    normalizer: state.Normalizer,
    contracts: ?state.ContractSource = null,
    pub const contract: pipeline.NodeContract = .{
        .id = "build-specification-state",
        .kind = .action,
        .requires = &.{ .reference_snapshot, .citable_reference_inputs, .accounted_reference_reconciliation, .reference_passive_literals, .specification_generation_session, .identified_specification_content, .specification_coverage, .refreshed_clarification_state, .validated_specification_rendering },
        .produces = &.{.specification_publication_state},
        .side_effect = .none,
    };
    pub fn execute(self: Action, allocator: std.mem.Allocator, reference: snapshot.Snapshot, context: @import("../../domain/specification_provenance.zig").Context, brief: @import("../../domain/specification.zig").Brief, content: @import("../../domain/specification.zig").IdentifiedContent, accounted: coverage.Coverage, clarifications: @import("../../domain/clarification_refresh.zig").Result) !state.State {
        if (clarifications != .ready or !reference.inputs.corpus.state_id.eql(context.inputs.corpus.state_id)) return error.InvalidSpecificationState;
        const clarification = try state.checkClarifications(try clarifications.ready.validateFor(allocator, context.inputs));
        const expected = try coverage.validate(allocator, context.references, brief, content);
        const canonical = @import("../../domain/canonical_json.zig");
        if (!std.mem.eql(u8, try canonical.encode(coverage.Coverage, allocator, expected), try canonical.encode(coverage.Coverage, allocator, accounted))) return error.InvalidSpecificationState;
        const feature = context.inputs.corpus.feature_id;
        const value: state.State = .{
            .feature = feature,
            .reference = reference,
            .brief = brief,
            .content = content,
            .coverage = accounted,
            .clarification = .{ .state_ordinal = clarification.state_ordinal, .revision = clarification.revision },
        };
        try state.validate(allocator, value, feature, self.contracts, self.normalizer);
        return value;
    }
};
