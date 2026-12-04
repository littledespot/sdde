//! Native bindings only. The selected YAML owns the order of the plan's steps, its one model request and the request's
//! retries; each binding reads its declared data, runs one action and publishes the action's result.
const std = @import("std");
const data = @import("../domain/pipeline_data.zig");
const pipeline = @import("../domain/pipeline.zig");
const workflow = @import("../domain/workflow.zig");
const feature = @import("../domain/feature_directory.zig");
const artifacts = @import("../domain/workflow_artifact_registry.zig");
const clarification = @import("../domain/clarification_inputs.zig");
const output = @import("../domain/workflow_output.zig");
const principles = @import("../domain/principle_registry.zig");
const invocation_types = @import("../domain/plan_invocation.zig");
const plan = @import("../domain/plan.zig");
const plan_inputs = @import("../domain/plan_inputs.zig");
const operations = @import("../ports/workflow_operation_registry.zig");
const execution = @import("../domain/workflow_execution.zig");
const values = @import("pipeline_values.zig");
const publish = @import("workflow_candidate.zig").publish;
const requests = @import("model_request_workflow.zig");
const handoff = @import("model_candidate_handoff.zig");
const feature_values = @import("feature_directory_workflow.zig");
const clarification_values = @import("clarification_input_workflow.zig");
const principle_values = @import("principle_workflow.zig");
const logging_values = @import("feature_logging_workflow.zig");
const output_values = @import("workflow_output_binding.zig");
const stage = @import("../actions/plan/prepare_plan_inputs.zig");

pub const invocation_schema = values.schema(.plan_invocation, invocation_types.Invocation, 1, 64 * 1024);
/// `spec.md` as the inputs stage read it, or null when the feature holds none.
pub const specification_schema = values.schema(.plan_specification, ?[]const u8, 1, values.max_value_bytes);
/// What the gate decided: the inputs a plan is made from, or why it can't be made.
pub const inputs_schema = values.schema(.plan_inputs, plan_inputs.Result, 1, values.max_value_bytes);
/// What admission made of the model's answer: the plan, or that none can be made from it.
pub const document_schema = values.schema(.plan_document, plan.Admission, 1, values.max_value_bytes);
pub const rendered_schema = values.schema(.rendered_plan, []const u8, 1, values.max_value_bytes);
pub const schemas = [_]data.Schema{ invocation_schema, specification_schema, inputs_schema, document_schema, rendered_schema };

/// The inputs a later step plans from. The YAML routes the gate's refusal to its end, so a step that runs finds them.
fn readInputs(view: *const data.View) operations.Error!plan_inputs.Inputs {
    const held = values.read(view, inputs_schema, plan_inputs.Result) catch |operation_error| return operation_error;
    return switch (held.*) {
        .ready => |inputs| inputs,
        .rejected => error.MissingRequiredData,
    };
}

/// The plan a later step renders, with the same routing guarantee.
fn readAdmitted(view: *const data.View) operations.Error!plan.Plan {
    const held = values.read(view, document_schema, plan.Admission) catch |operation_error| return operation_error;
    return switch (held.*) {
        .admitted => |admitted| admitted,
        .invalid => error.MissingRequiredData,
    };
}

/// The workflow's invocation: the feature directory to plan, and nothing else.
pub const Invocation = struct {
    pub const Action = @import("../actions/plan/parse_plan_invocation.zig").Action;
    pub const kind: @import("../domain/workflow_operation.zig").Kind = .invocation;
    pub const outcomes = [_]workflow.OutcomeTag{.ok};
    allocator: std.mem.Allocator,
    action: Action = .{},
    pub fn invoke(context: ?*@This(), input: operations.Input) operations.Error!execution.Candidate {
        const self = context.?;
        const arguments = switch (input) {
            .invocation => |value| value.arguments,
            .step => return error.OperationWrongKind,
        };
        const parsed = self.action.execute(arguments) catch |operation_error| return operation_error;
        return publish(self.allocator, invocation_schema, invocation_types.Invocation, parsed);
    }
};

// One binding runs the one stage action. YAML owns where it sits in the graph; the stage's internal steps are
// functions, not operations, and its intermediates never become pipeline data.
pub const PrepareInputs = struct {
    pub const Action = stage.Action;
    allocator: std.mem.Allocator,
    action: Action,
    pub fn invoke(context: ?*@This(), input: operations.Input) operations.Error!execution.Candidate {
        const self = context.?;
        const invocation = values.read(&input.step.data, invocation_schema, invocation_types.Invocation) catch |operation_error| return operation_error;
        var scratch: std.heap.ArenaAllocator = .init(self.allocator);
        defer scratch.deinit();
        var diagnostic: stage.Diagnostic = .{};
        const staged = self.action.execute(scratch.allocator(), input.step.runtime, &diagnostic, invocation.*) catch |operation_error| {
            // The stage-owned slot is read before the unchanged error propagates; the runner records the step in the
            // failed action's event (ADR 0031).
            if (input.step.stage_step) |slot| slot.name = if (diagnostic.step) |step| @tagName(step) else null;
            return operation_error;
        };
        var delta: pipeline.NodeDelta = .{};
        errdefer for (delta.data_writes) |slot| if (slot) |written| values.destroy(written);
        delta.data_writes[@intFromEnum(feature_values.directory.key)] = values.create(self.allocator, feature_values.directory, feature.Directory, staged.feature) catch |operation_error| return operation_error;
        delta.data_writes[@intFromEnum(clarification_values.paths_schema.key)] = values.create(self.allocator, clarification_values.paths_schema, artifacts.FeaturePaths, staged.paths) catch |operation_error| return operation_error;
        delta.data_writes[@intFromEnum(clarification_values.captures_schema.key)] = values.create(self.allocator, clarification_values.captures_schema, clarification.Captures, staged.captures) catch |operation_error| return operation_error;
        delta.data_writes[@intFromEnum(specification_schema.key)] = values.create(self.allocator, specification_schema, ?[]const u8, staged.specification) catch |operation_error| return operation_error;
        return .{ .outcome = .ok, .delta = delta };
    }
};

/// The gate, after the feature log activates: a specification that can't be planned from blocks the run, logged, before
/// any model call.
pub const Gate = struct {
    pub const Action = @import("../actions/plan/gate_plan_inputs.zig").Action;
    pub const outcomes = [_]workflow.OutcomeTag{ .ok, .blocked, .failed };
    allocator: std.mem.Allocator,
    action: Action = .{},
    pub fn invoke(context: ?*@This(), input: operations.Input) operations.Error!execution.Candidate {
        const self = context.?;
        const view = &input.step.data;
        const specification = values.read(view, specification_schema, ?[]const u8) catch |operation_error| return operation_error;
        const captured = values.read(view, clarification_values.captures_schema, clarification.Captures) catch |operation_error| return operation_error;
        var arena: std.heap.ArenaAllocator = .init(self.allocator);
        defer arena.deinit();
        const result = self.action.execute(arena.allocator(), specification.*, captured.*) catch |operation_error| return operation_error;
        var candidate = try publish(self.allocator, inputs_schema, plan_inputs.Result, result);
        if (result == .rejected) {
            candidate.outcome = .blocked;
            candidate.diagnostic = plan_inputs.cause(result.rejected);
        }
        return candidate;
    }
};

pub const BuildInput = struct {
    pub const Action = @import("../actions/plan/build_plan_input.zig").Action;
    allocator: std.mem.Allocator,
    action: Action = .{},
    pub fn invoke(context: ?*@This(), input: operations.Input) operations.Error!execution.Candidate {
        const self = context.?;
        const inputs = try readInputs(&input.step.data);
        const project_principles = values.read(&input.step.data, principle_values.registry_schema, principles.Registry) catch |operation_error| return operation_error;
        const packet = self.action.execute(self.allocator, inputs, project_principles.*) catch |operation_error| return operation_error;
        return requests.publishPacket(self.allocator, packet);
    }
};

pub const Admit = struct {
    pub const Action = @import("../actions/plan/admit_plan.zig").Action;
    /// An answer the schema admitted that no plan can be made from, such as whitespace for a design, ends the run invalid.
    pub const outcomes = [_]workflow.OutcomeTag{ .ok, .invalid, .failed };
    allocator: std.mem.Allocator,
    action: Action = .{},
    pub fn invoke(context: ?*@This(), input: operations.Input) operations.Error!execution.Candidate {
        const self = context.?;
        const inputs = try readInputs(&input.step.data);
        const source = try handoff.read(&input.step.data);
        var arena: std.heap.ArenaAllocator = .init(self.allocator);
        defer arena.deinit();
        const admitted = self.action.execute(arena.allocator(), inputs, source.body) catch |operation_error| return operation_error;
        var candidate = try publish(self.allocator, document_schema, plan.Admission, admitted);
        if (admitted == .invalid) {
            candidate.outcome = .invalid;
            candidate.diagnostic = error.InvalidPlan;
        }
        return candidate;
    }
};

pub const Render = struct {
    pub const Action = @import("../actions/plan/render_plan.zig").Action;
    allocator: std.mem.Allocator,
    action: Action = .{},
    pub fn invoke(context: ?*@This(), input: operations.Input) operations.Error!execution.Candidate {
        const self = context.?;
        var arena: std.heap.ArenaAllocator = .init(self.allocator);
        defer arena.deinit();
        const rendered = self.action.execute(arena.allocator(), try readInputs(&input.step.data), try readAdmitted(&input.step.data)) catch |operation_error| return operation_error;
        return publish(self.allocator, rendered_schema, []const u8, rendered);
    }
};

pub const PrepareOutput = struct {
    pub const Action = @import("../actions/plan/prepare_plan_output.zig").Action;
    allocator: std.mem.Allocator,
    action: Action = .{},
    pub fn invoke(context: ?*@This(), input: operations.Input) operations.Error!execution.Candidate {
        const self = context.?;
        const view = &input.step.data;
        const directory = values.read(view, logging_values.directory, feature.Directory) catch |operation_error| return operation_error;
        const paths = values.read(view, clarification_values.paths_schema, artifacts.FeaturePaths) catch |operation_error| return operation_error;
        const captured = values.read(view, clarification_values.captures_schema, clarification.Captures) catch |operation_error| return operation_error;
        const rendered = values.read(view, rendered_schema, []const u8) catch |operation_error| return operation_error;
        const inputs = try readInputs(view);
        var arena: std.heap.ArenaAllocator = .init(self.allocator);
        defer arena.deinit();
        const prepared = self.action.execute(arena.allocator(), directory.*, paths.*, captured.*, inputs, rendered.*) catch |operation_error| return operation_error;
        return publish(self.allocator, output_values.prepared_schema, output.Prepared, prepared);
    }
};
