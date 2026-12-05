//! Native binding only. The selected YAML places discovery in its graph; the binding reads the captured toolchain, runs
//! the one stage action and publishes the registry and the facts it built.
const std = @import("std");
const data = @import("../domain/pipeline_data.zig");
const pipeline = @import("../domain/pipeline.zig");
const workflow = @import("../domain/workflow.zig");
const safety = @import("../domain/toolchain_safety.zig");
const project_files = @import("../domain/project_files.zig");
const repository_facts = @import("../domain/repository_facts.zig");
const operations = @import("../ports/workflow_operation_registry.zig");
const execution = @import("../domain/workflow_execution.zig");
const values = @import("pipeline_values.zig");
const toolchain_values = @import("toolchain_workflow_values.zig");
const stage = @import("../actions/plan/prepare_repository.zig");

/// The project's files under the selected kinds' roots, or why the walk blocked.
pub const files_schema = values.schema(.project_files, project_files.Result, 1, values.max_value_bytes);
pub const facts_schema = values.schema(.repository_facts, repository_facts.Facts, 1, values.max_value_bytes);
pub const schemas = [_]data.Schema{ files_schema, facts_schema };

/// One binding runs the one stage action. A walk over a limit, a case-fold collision or too many files publishes the
/// typed block and ends the run blocked with its cause; the stage's internal steps are functions, not operations, and
/// its intermediates never become pipeline data.
pub const Prepare = struct {
    pub const Action = stage.Action;
    pub const outcomes = [_]workflow.OutcomeTag{ .ok, .blocked, .failed };
    allocator: std.mem.Allocator,
    action: Action,
    pub fn invoke(context: ?*@This(), input: operations.Input) operations.Error!execution.Candidate {
        const self = context.?;
        const current = values.read(&input.step.data, toolchain_values.valid, safety.ValidToolchain) catch |operation_error| return operation_error;
        var scratch: std.heap.ArenaAllocator = .init(self.allocator);
        defer scratch.deinit();
        var diagnostic: stage.Diagnostic = .{};
        const staged = self.action.execute(scratch.allocator(), input.step.runtime, &diagnostic, current) catch |operation_error| {
            // The stage-owned slot is read before the unchanged error propagates; the runner records the step in the
            // failed action's event (ADR 0031).
            if (input.step.stage_step) |slot| slot.name = if (diagnostic.step) |step| @tagName(step) else null;
            return operation_error;
        };
        var delta: pipeline.NodeDelta = .{};
        errdefer for (delta.data_writes) |slot| if (slot) |written| values.destroy(written);
        delta.data_writes[@intFromEnum(files_schema.key)] = values.create(self.allocator, files_schema, project_files.Result, staged.files) catch |operation_error| return operation_error;
        delta.data_writes[@intFromEnum(facts_schema.key)] = values.create(self.allocator, facts_schema, repository_facts.Facts, staged.facts) catch |operation_error| return operation_error;
        var candidate: execution.Candidate = .{ .outcome = .ok, .delta = delta };
        switch (staged.files) {
            .registry => {},
            .blocked => |blocked| {
                candidate.outcome = .blocked;
                candidate.diagnostic = project_files.cause(blocked);
            },
        }
        return candidate;
    }
};
