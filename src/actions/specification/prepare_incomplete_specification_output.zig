const std = @import("std");
const pipeline = @import("../../domain/pipeline.zig");
const draft = @import("../../domain/incomplete_specification.zig");
const state = @import("../../domain/specification_state.zig");
const c = @import("../../domain/clarification_inputs.zig");
const output = @import("../../domain/workflow_output.zig");
pub const Action = struct {
    normalizer: state.Normalizer,
    contracts: ?state.ContractSource = null,
    pub const contract: pipeline.NodeContract = .{
        .id = "prepare-incomplete-specification-output",
        .kind = .action,
        .requires = &.{ .activated_feature_directory, .feature_artifact_paths, .raw_clarification_inputs, .clarification_inputs, .refreshed_clarification_state, .clarification_views, .incomplete_specification_state, .rendered_incomplete_specification },
        .produces = &.{.prepared_workflow_output},
        .side_effect = .none,
    };
    pub fn execute(self: Action, a: std.mem.Allocator, feature: @import("../../domain/feature_directory.zig").Directory, paths: @import("../../domain/workflow_artifact_registry.zig").FeaturePaths, captured: c.Captures, inputs: c.Inputs, clarifications: @import("../../domain/clarification_refresh.zig").Result, views: []const @import("../../domain/clarification_views.zig").View, value: draft.State, rendered: []const u8) !output.Prepared {
        if (clarifications != .ready) return error.InvalidWorkflowOutput;
        try draft.validate(a, value, feature.selector.feature_id, self.contracts, self.normalizer);
        const current_clarifications = try clarifications.ready.validateFor(a, value.reference.inputs);
        const expected = try @import("../../domain/incomplete_specification_markdown.zig").render(a, value, current_clarifications, self.normalizer);
        if (!std.mem.eql(u8, expected, rendered)) return error.InvalidWorkflowOutput;
        var prepared = try @import("../../domain/clarification_output.zig").prepare(a, feature, paths, captured, inputs, clarifications, views);
        if (prepared.terminal_outcome != .needs_user) return error.InvalidWorkflowOutput;
        const files = try a.alloc(output.File, prepared.files.len + 1);
        files[0] = .{ .target = .{ .artifact = .specification }, .bytes = rendered };
        @memcpy(files[1..], prepared.files);
        prepared.files = files;
        try output.validateShape(prepared);
        return prepared;
    }
};
