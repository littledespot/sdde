const std = @import("std");
const pipeline = @import("../../domain/pipeline.zig");
const clarification = @import("../../domain/clarification_inputs.zig");
const acceptance = @import("../../domain/clarification_acceptance.zig");
const authentication = @import("../../domain/clarification_authentication.zig");

/// The closed set of internal steps, in execution order (ADR 0031).
pub const Step = enum { bind_forms, accept_responses };

/// Stage-owned diagnostic slot: the step a failing run stopped at, or the step a cancelled run did not start.
pub const Diagnostic = struct { step: ?Step = null };

pub const Error = acceptance.Error || error{Cancelled};

/// The exact captured bytes of each pending form, in the order of the pending forms.
pub const Bound = struct { forms: []const []const u8 };

/// One stage: pair each authenticated form with its captured bytes, then accept each form as a response that carries the
/// authentication of its pass (ADR 0025). Nothing is written here: the accepted state stays in memory until the run
/// publishes it.
pub const Action = struct {
    pub const contract: pipeline.NodeContract = .{
        .id = "accept-clarification-responses",
        .kind = .action,
        .requires = &.{ .clarification_inputs, .raw_clarification_inputs, .authentication_progress },
        .produces = &.{},
        .replaces = &.{.clarification_inputs},
        .side_effect = .none,
    };

    pub fn execute(_: Action, scratch: std.mem.Allocator, runtime: pipeline.NodeRuntime, diagnostic: *Diagnostic, inputs: clarification.Inputs, captures: clarification.Captures, progress: authentication.Progress) Error!clarification.Inputs {
        try checkpoint(diagnostic, runtime, .bind_forms);
        const bound = steps.bindForms(scratch, inputs, captures, progress) catch |err| return stopped(diagnostic, .bind_forms, err);
        try checkpoint(diagnostic, runtime, .accept_responses);
        return steps.acceptResponses(scratch, inputs, progress, bound) catch |err| return stopped(diagnostic, .accept_responses, err);
    }
};

fn stopped(diagnostic: *Diagnostic, step: Step, err: Error) Error {
    diagnostic.step = step;
    return err;
}

fn checkpoint(diagnostic: *Diagnostic, runtime: pipeline.NodeRuntime, next: Step) Error!void {
    if (runtime.status() != .active) return stopped(diagnostic, next, error.Cancelled);
}

/// The two internal steps. Each is one typed function with its own tests; none is registered, addressable or composable
/// from workflow YAML, and none reaches a port.
pub const steps = struct {
    /// The loop authenticated exactly the forms that still await an account, each once.
    pub fn bindForms(allocator: std.mem.Allocator, inputs: clarification.Inputs, captures: clarification.Captures, progress: authentication.Progress) clarification.Error!Bound {
        const expected = try acceptance.pending(allocator, inputs);
        if (progress.pending.len != expected.len or progress.observations.len != progress.pending.len) return error.InvalidClarificationInput;
        const forms = try allocator.alloc([]const u8, progress.pending.len);
        for (progress.pending, expected, forms) |id, planned, *bytes| {
            if (id.index() != planned.index()) return error.InvalidClarificationInput;
            bytes.* = for (captures.forms) |capture| {
                if (capture.id.index() == id.index()) break capture.bytes;
            } else return error.InvalidClarificationInput;
        }
        return .{ .forms = forms };
    }

    pub fn acceptResponses(allocator: std.mem.Allocator, inputs: clarification.Inputs, progress: authentication.Progress, bound: Bound) acceptance.Error!clarification.Inputs {
        const accepted = try allocator.alloc(acceptance.Accepted, progress.pending.len);
        for (progress.pending, bound.forms, progress.observations, accepted) |id, bytes, observation, *item| item.* = .{ .id = id, .form_bytes = bytes, .observation = observation };
        return acceptance.accept(allocator, inputs, accepted);
    }
};
