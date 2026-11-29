const std = @import("std");
const pipeline = @import("../../domain/pipeline.zig");
const state = @import("../../domain/specification_state.zig");
const output = @import("../../domain/workflow_output.zig");
const c = @import("../../domain/clarification_inputs.zig");
const codec = @import("../../domain/specification_markdown.zig");
pub const Action = struct {
    normalizer: state.Normalizer,
    contracts: ?state.ContractSource = null,
    pub const contract: pipeline.NodeContract = .{
        .id = "prepare-specification-output",
        .kind = .action,
        .requires = &.{ .activated_feature_directory, .feature_artifact_paths, .raw_clarification_inputs, .clarification_inputs, .refreshed_clarification_state, .clarification_views, .specification_publication_state, .citable_reference_inputs, .accounted_reference_reconciliation, .reference_passive_literals, .rendered_specification, .validated_specification_rendering },
        .produces = &.{.prepared_workflow_output},
        .side_effect = .none,
    };
    pub fn execute(self: Action, allocator: std.mem.Allocator, feature: @import("../../domain/feature_directory.zig").Directory, paths: @import("../../domain/workflow_artifact_registry.zig").FeaturePaths, captured: c.Captures, inputs: c.Inputs, clarifications: @import("../../domain/clarification_refresh.zig").Result, views: []const @import("../../domain/clarification_views.zig").View, value: state.State, context: @import("../../domain/specification_provenance.zig").Context, specification: []const u8) !output.Prepared {
        if (clarifications != .ready) return error.InvalidWorkflowOutput;
        try state.validate(allocator, value, feature.selector.feature_id, self.contracts, self.normalizer);
        const resolved = try state.checkClarifications(try clarifications.ready.validateFor(allocator, context.inputs));
        if (value.clarification.state_ordinal != resolved.state_ordinal or value.clarification.revision != resolved.revision) return error.InvalidWorkflowOutput;
        if (!value.reference.inputs.corpus.state_id.eql(context.inputs.corpus.state_id)) return error.InvalidWorkflowOutput;
        const projection = @import("../../domain/specification_projection.zig");
        const document = try projection.project(allocator, context, value.reference.directory, value.content);
        const rendered = try codec.render(allocator, document);
        if (!std.mem.eql(u8, specification, rendered)) return error.InvalidWorkflowOutput;
        var prepared = try @import("../../domain/clarification_output.zig").prepare(allocator, feature, paths, captured, inputs, clarifications, views);
        if (prepared.terminal_outcome != .ok) return error.InvalidWorkflowOutput;
        const files = try allocator.alloc(output.File, prepared.files.len + 1);
        files[0] = .{ .target = .{ .artifact = .specification }, .bytes = specification };
        @memcpy(files[1..], prepared.files);
        prepared.files = files;
        try output.validateShape(prepared);
        return prepared;
    }
};
