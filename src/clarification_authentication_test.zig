const std = @import("std");
const actor = @import("domain/actor_observation.zig");
const acceptance = @import("domain/clarification_acceptance.zig");
const c = @import("domain/clarification_inputs.zig");
const authenticating = @import("domain/clarification_authentication.zig");
const pipeline = @import("domain/pipeline.zig");
const accept_stage = @import("actions/clarification/accept_clarification_responses.zig");
const fixture = @import("test_fixtures/clarification_inputs.zig");

fn observation(account: []const u8) actor.Observation {
    var time: [20]u8 = undefined;
    @memcpy(&time, "2026-11-23T08:15:00Z");
    return .{ .provider = .os_account, .actor_id = account, .assurance = .invoking_account, .run_id = "RUN-1", .occurred_at = time };
}

fn openState(a: std.mem.Allocator, count: usize) !c.State {
    const records = try a.alloc(c.Record, count);
    for (records, 0..) |*record, index| {
        record.* = fixture.record(try std.fmt.allocPrint(a, "S{d:0>2}", .{index + 1}));
        record.subject = .{ .requirement = try std.fmt.allocPrint(a, "FR-{d:0>3}", .{index + 1}), .unit = "primary", .slot = "appearance", .sources = &.{} };
    }
    return fixture.state(records);
}

fn submission(record: c.Record, status: c.RequestedStatus, answer: c.Answer) c.Submission {
    return .{ .id = c.Id.parse(record.id).?, .subject = record.subject, .authority = record.authority, .requested_status = status, .answer = answer, .origin = .submitted };
}

fn closed(record: c.Record) c.Submission {
    return submission(record, .closed, .{ .business_text = "Approved Café theme." });
}

fn inputsOf(state: c.State, submissions: []const c.Submission) c.Inputs {
    return .{ .state = .{ .value = state }, .submissions = submissions, .protected_forms = &.{} };
}

test "an account name outside the token syntax is rejected and nothing is accepted" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const state = try openState(a, 1);
    const inputs = inputsOf(state, &.{closed(state.records[0])});
    for ([_][]const u8{ "ada lovelace", "Zoë", "", "a" ** 129 }) |name| {
        try std.testing.expectError(error.UnsupportedActorName, acceptance.accept(a, inputs, &.{.{ .id = c.Id.parse("S01").?, .form_bytes = "form", .observation = observation(name) }}));
    }
    for ([_][]const u8{ "ada", "ada.lovelace", "ada_l-1@host", "a" ** 128 }) |name| {
        _ = try acceptance.accept(a, inputs, &.{.{ .id = c.Id.parse("S01").?, .form_bytes = "form", .observation = observation(name) }});
    }
}

test "a form that needs authentication is a closed answered form of this run's" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const state = try openState(a, 1);
    const record = state.records[0];
    try std.testing.expect(acceptance.needsAuthentication(closed(record)));
    try std.testing.expect(acceptance.needsAuthentication(submission(record, .closed, .{ .selected_option = "light" })));
    try std.testing.expect(!acceptance.needsAuthentication(submission(record, .open, .{ .defer_reason = "later" })));
    // A cancel with its reason is a form of this run's too, and a cancel or a closed form without its own kind of answer is not.
    try std.testing.expect(acceptance.needsAuthentication(submission(record, .cancel, .{ .cancel_reason = "stop" })));
    try std.testing.expect(!acceptance.needsAuthentication(submission(record, .cancel, .none)));
    try std.testing.expect(!acceptance.needsAuthentication(submission(record, .cancel, .{ .business_text = "stop" })));
    try std.testing.expect(!acceptance.needsAuthentication(submission(record, .closed, .{ .cancel_reason = "stop" })));
    try std.testing.expect(!acceptance.needsAuthentication(submission(record, .closed, .none)));
    var recorded = closed(record);
    recorded.origin = .recorded;
    try std.testing.expect(!acceptance.needsAuthentication(recorded));
    const submissions = [_]c.Submission{ closed(record), submission(record, .open, .{ .defer_reason = "later" }) };
    const ids = try acceptance.pending(a, inputsOf(state, &submissions));
    try std.testing.expectEqual(@as(usize, 1), ids.len);
    try std.testing.expectEqual(@as(usize, 0), (try acceptance.pending(a, inputsOf(state, &.{}))).len);
}

test "acceptance resolves each authenticated form in one later state and records its authentication" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const state = try openState(a, 3);
    const submissions = [_]c.Submission{ closed(state.records[0]), closed(state.records[1]), submission(state.records[2], .open, .{ .defer_reason = "later" }) };
    const inputs = inputsOf(state, &submissions);
    const accepted = try acceptance.accept(a, inputs, &.{
        .{ .id = c.Id.parse("S01").?, .form_bytes = "first form", .observation = observation("ada") },
        .{ .id = c.Id.parse("S02").?, .form_bytes = "second form", .observation = observation("ada") },
    });
    const next = accepted.state.value.?;
    try std.testing.expectEqual(@as(u64, 2), next.state_ordinal);
    try std.testing.expectEqual(@as(u64, 2), next.revision);
    try std.testing.expectEqual(@as(u64, 3), next.next_response_ordinal);
    try std.testing.expectEqual(@as(usize, 2), next.responses.len);
    for (next.responses, 0..) |response, index| {
        try std.testing.expectEqual(@as(u64, index + 1), response.id);
        try std.testing.expectEqual(@as(u64, 1), response.input_state_ordinal);
        try std.testing.expectEqual(@as(u64, 1), response.input_state_revision);
        try std.testing.expectEqual(@as(u64, 1), response.input_record_revision);
        try std.testing.expectEqualStrings("ada", response.actor_id);
        try std.testing.expectEqualStrings("2026-11-23T08:15:00Z", response.answered_at);
        try std.testing.expectEqual(actor.Provider.os_account, response.authentication.provider);
        try std.testing.expectEqual(actor.Assurance.invoking_account, response.authentication.assurance);
        try std.testing.expectEqualStrings("RUN-1", response.authentication.run_id);
        try std.testing.expectEqual(@as(u64, index + 1), next.records[index].response_id.?);
        try std.testing.expectEqual(c.EngineStatus.resolved_by_user, next.records[index].status);
        try std.testing.expectEqual(@as(u64, 2), next.records[index].revision);
        try std.testing.expect(accepted.submissions[index].origin == .recorded);
    }
    try std.testing.expectEqualStrings("first form", next.responses[0].submitted_form_bytes);
    try std.testing.expectEqual(c.EngineStatus.open, next.records[2].status);
    try std.testing.expectEqual(@as(u64, 1), next.records[2].revision);
    try std.testing.expectEqual(@as(usize, 0), (try acceptance.pending(a, accepted)).len);
    // A later run continues the response ordinals, and its response carries its own run.
    var later_run = observation("ada");
    later_run.run_id = "RUN-2";
    const third = [_]c.Submission{closed(next.records[2])};
    const continued = try acceptance.accept(a, inputsOf(next, &third), &.{.{ .id = c.Id.parse("S03").?, .form_bytes = "third form", .observation = later_run }});
    const final = continued.state.value.?;
    try std.testing.expectEqual(@as(u64, 3), final.state_ordinal);
    try std.testing.expectEqual(@as(usize, 3), final.responses.len);
    try std.testing.expectEqual(@as(u64, 3), final.responses[2].id);
    try std.testing.expectEqualStrings("RUN-2", final.responses[2].authentication.run_id);
    try std.testing.expectEqualStrings("RUN-1", final.responses[0].authentication.run_id);
}

test "a cancel is accepted with the other valid forms, cancels its record and ends the run" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const state = try openState(a, 3);
    const submissions = [_]c.Submission{ closed(state.records[0]), submission(state.records[1], .cancel, .{ .cancel_reason = "No longer needed." }), submission(state.records[2], .open, .{ .defer_reason = "later" }) };
    const inputs = inputsOf(state, &submissions);
    const planned = try acceptance.pending(a, inputs);
    try std.testing.expectEqual(@as(usize, 2), planned.len);
    const accepted = try acceptance.accept(a, inputs, &.{
        .{ .id = c.Id.parse("S01").?, .form_bytes = "first form", .observation = observation("ada") },
        .{ .id = c.Id.parse("S02").?, .form_bytes = "cancel form", .observation = observation("ada") },
    });
    const next = accepted.state.value.?;
    try std.testing.expectEqual(c.EngineStatus.resolved_by_user, next.records[0].status);
    try std.testing.expectEqual(c.EngineStatus.cancelled_by_user, next.records[1].status);
    try std.testing.expectEqual(c.EngineStatus.open, next.records[2].status);
    try std.testing.expectEqualStrings("No longer needed.", next.responses[1].answer.cancel_reason);
    try std.testing.expectEqualStrings("cancel form", next.responses[1].submitted_form_bytes);
    // The run is cancelled by a cancel it accepted, and by no other: not by closed forms alone, and not by a cancel an earlier
    // run accepted, which no longer awaits an account.
    try std.testing.expect(acceptance.cancels(accepted, planned));
    try std.testing.expect(!acceptance.cancels(accepted, planned[0..1]));
    // The check action routes that one typed fact: the run ends `cancelled` for it and continues otherwise.
    const check: @import("actions/clarification/check_clarification_cancellation.zig").Action = .{};
    try std.testing.expectEqual(@as(@import("domain/workflow.zig").OutcomeTag, .cancelled), check.execute(accepted, .{ .pending = planned, .observations = &.{} }));
    try std.testing.expectEqual(@as(@import("domain/workflow.zig").OutcomeTag, .ok), check.execute(accepted, .{ .pending = planned[0..1], .observations = &.{} }));
    try std.testing.expectEqual(@as(@import("domain/workflow.zig").OutcomeTag, .ok), check.execute(inputs, .{ .pending = planned, .observations = &.{} }));
    try std.testing.expect(!acceptance.cancels(accepted, &.{}));
    try std.testing.expect(!acceptance.cancels(inputs, planned));
    try std.testing.expectEqual(@as(usize, 0), (try acceptance.pending(a, accepted)).len);
    const only_closed = try acceptance.accept(a, inputsOf(state, submissions[0..1]), &.{.{ .id = c.Id.parse("S01").?, .form_bytes = "first form", .observation = observation("ada") }});
    try std.testing.expect(!acceptance.cancels(only_closed, planned[0..1]));
    // A cancel whose reason is no cancel reason is not accepted.
    const bad = [_]c.Submission{submission(state.records[0], .cancel, .{ .business_text = "stop" })};
    try std.testing.expectError(error.InvalidClarificationInput, acceptance.accept(a, inputsOf(state, &bad), &.{.{ .id = c.Id.parse("S01").?, .form_bytes = "form", .observation = observation("ada") }}));
}

test "acceptance rejects a form that was not authenticated for this run" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const state = try openState(a, 3);
    const proof = observation("ada");
    var withdrawn = submission(state.records[2], .cancel, .{ .cancel_reason = "stop" });
    withdrawn.origin = .recorded;
    const submissions = [_]c.Submission{ closed(state.records[0]), submission(state.records[1], .open, .{ .defer_reason = "later" }), withdrawn };
    const inputs = inputsOf(state, &submissions);
    const unchanged = try acceptance.accept(a, inputs, &.{});
    try std.testing.expectEqual(inputs.submissions.ptr, unchanged.submissions.ptr);
    // A defer stays open, a form already recorded takes no second authentication, an unknown form was never submitted.
    for ([_][]const u8{ "S02", "S03", "S09" }) |id| {
        try std.testing.expectError(error.InvalidClarificationInput, acceptance.accept(a, inputs, &.{.{ .id = c.Id.parse(id).?, .form_bytes = "form", .observation = proof }}));
    }
    // One form is accepted once.
    try std.testing.expectError(error.InvalidClarificationInput, acceptance.accept(a, inputs, &.{
        .{ .id = c.Id.parse("S01").?, .form_bytes = "form", .observation = proof },
        .{ .id = c.Id.parse("S01").?, .form_bytes = "form", .observation = proof },
    }));
    // No prior state, so no record to resolve.
    try std.testing.expectError(error.InvalidClarificationInput, acceptance.accept(a, .{ .state = .{ .value = null }, .submissions = &submissions, .protected_forms = &.{} }, &.{.{ .id = c.Id.parse("S01").?, .form_bytes = "form", .observation = proof }}));
    // A record that is already resolved takes no second response.
    const accepted = try acceptance.accept(a, inputs, &.{.{ .id = c.Id.parse("S01").?, .form_bytes = "form", .observation = proof }});
    var again = closed(accepted.state.value.?.records[0]);
    try std.testing.expectError(error.InvalidClarificationInput, acceptance.accept(a, inputsOf(accepted.state.value.?, &.{again}), &.{.{ .id = c.Id.parse("S01").?, .form_bytes = "form", .observation = proof }}));
    again.origin = .recorded;
    try std.testing.expectError(error.InvalidClarificationInput, acceptance.accept(a, inputsOf(accepted.state.value.?, &.{again}), &.{.{ .id = c.Id.parse("S01").?, .form_bytes = "form", .observation = proof }}));
}

/// Reports cancelled from its `cancel_at`-th status check on.
const Countdown = struct {
    checks: usize = 0,
    cancel_at: usize = std.math.maxInt(usize),
    fn runtime(self: *Countdown) pipeline.NodeRuntime {
        return .{ .context = self, .status_fn = status };
    }
    fn status(context: ?*anyopaque) pipeline.RuntimeStatus {
        const self: *Countdown = @ptrCast(@alignCast(context.?));
        self.checks += 1;
        return if (self.checks >= self.cancel_at) .cancelled else .active;
    }
};

/// Two closed forms and one deferred form, with the observations the loop made for the two closed ones.
fn authenticatedForms(a: std.mem.Allocator) !struct { inputs: c.Inputs, captures: c.Captures, progress: authenticating.Progress } {
    const state = try openState(a, 3);
    const submissions = try a.dupe(c.Submission, &.{ closed(state.records[0]), closed(state.records[1]), submission(state.records[2], .open, .{ .defer_reason = "later" }) });
    const inputs = inputsOf(state, submissions);
    const forms = try a.dupe(c.FormCapture, &.{ .{ .id = c.Id.parse("S01").?, .bytes = "first form" }, .{ .id = c.Id.parse("S02").?, .bytes = "second form" } });
    var progress = try authenticating.plan(a, inputs);
    progress = try authenticating.advance(a, progress, observation("ada"));
    progress = try authenticating.advance(a, progress, observation("ada"));
    return .{ .inputs = inputs, .captures = .{ .state = null, .forms = forms }, .progress = progress };
}

test "the accept stage pairs each authenticated form with its bytes and accepts the responses" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const held = try authenticatedForms(a);
    var diagnostic: accept_stage.Diagnostic = .{};
    const outputs = try (accept_stage.Action{}).execute(a, .{}, &diagnostic, held.inputs, held.captures, held.progress);
    try std.testing.expectEqual(@as(?accept_stage.Step, null), diagnostic.step);
    const next = outputs.state.value.?;
    try std.testing.expectEqual(@as(usize, 2), next.responses.len);
    try std.testing.expectEqualStrings("first form", next.responses[0].submitted_form_bytes);
    try std.testing.expectEqualStrings("second form", next.responses[1].submitted_form_bytes);
    try std.testing.expectEqualStrings("ada", next.responses[1].actor_id);
    // The deferred form stays open and unanswered.
    try std.testing.expectEqual(c.EngineStatus.open, next.records[2].status);
    // A run with no form to authenticate returns its inputs as they were.
    const none = try authenticating.plan(a, inputsOf(held.inputs.state.value.?, &.{}));
    const unchanged = try (accept_stage.Action{}).execute(a, .{}, &diagnostic, inputsOf(held.inputs.state.value.?, &.{}), held.captures, none);
    try std.testing.expectEqual(held.inputs.state.value.?.revision, unchanged.state.value.?.revision);
}

fn expectAcceptStops(inputs: c.Inputs, captures: c.Captures, progress: authenticating.Progress, step: accept_stage.Step, expected: accept_stage.Error) !void {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var diagnostic: accept_stage.Diagnostic = .{};
    try std.testing.expectError(expected, (accept_stage.Action{}).execute(arena.allocator(), .{}, &diagnostic, inputs, captures, progress));
    try std.testing.expectEqual(@as(?accept_stage.Step, step), diagnostic.step);
}

test "a failure in each accept step names that step and accepts nothing" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const held = try authenticatedForms(a);
    const pending = held.progress.pending;
    const observations = held.progress.observations;
    // The loop must have authenticated exactly the pending forms, each once, in their order.
    try expectAcceptStops(held.inputs, held.captures, .{ .pending = pending, .observations = observations[0..1] }, .bind_forms, error.InvalidClarificationInput);
    try expectAcceptStops(held.inputs, held.captures, .{ .pending = pending[0..1], .observations = observations[0..1] }, .bind_forms, error.InvalidClarificationInput);
    try expectAcceptStops(held.inputs, held.captures, .{ .pending = &.{ pending[1], pending[0] }, .observations = observations }, .bind_forms, error.InvalidClarificationInput);
    // Every authenticated form needs the bytes that were captured for it.
    try expectAcceptStops(held.inputs, .{ .state = null, .forms = held.captures.forms[0..1] }, held.progress, .bind_forms, error.InvalidClarificationInput);
    // An account the response cannot name is not recorded, so no form is accepted.
    const nameless = try a.dupe(actor.Observation, observations);
    nameless[1].actor_id = "ada lovelace";
    try expectAcceptStops(held.inputs, held.captures, .{ .pending = pending, .observations = nameless }, .accept_responses, error.UnsupportedActorName);
    // A form that is already resolved is no longer pending, so an observation for it is stopped at the binding, however
    // the loop came by it.
    const open = try openState(a, 1);
    const resolved = try acceptance.accept(a, inputsOf(open, &.{closed(open.records[0])}), &.{.{ .id = c.Id.parse("S01").?, .form_bytes = "form", .observation = observation("ada") }});
    var again = try authenticating.plan(a, inputsOf(open, &.{closed(open.records[0])}));
    again = try authenticating.advance(a, again, observation("ada"));
    try expectAcceptStops(resolved, .{ .state = null, .forms = &.{.{ .id = c.Id.parse("S01").?, .bytes = "form" }} }, again, .bind_forms, error.InvalidClarificationInput);
    // A submission whose record is no longer open is not accepted, whatever its state says it is.
    var settled = try openState(a, 1);
    const settled_records = try a.dupe(c.Record, settled.records);
    settled_records[0].status = .resolved_by_user;
    settled_records[0].response_id = 1;
    settled.records = settled_records;
    var settled_progress = try authenticating.plan(a, inputsOf(settled, &.{closed(settled_records[0])}));
    settled_progress = try authenticating.advance(a, settled_progress, observation("ada"));
    try expectAcceptStops(inputsOf(settled, &.{closed(settled_records[0])}), .{ .state = null, .forms = &.{.{ .id = c.Id.parse("S01").?, .bytes = "form" }} }, settled_progress, .accept_responses, error.InvalidClarificationInput);
}

fn acceptStageUnderFailure(allocator: std.mem.Allocator) !void {
    var arena: std.heap.ArenaAllocator = .init(allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const held = try authenticatedForms(a);
    var diagnostic: accept_stage.Diagnostic = .{};
    // An allocation failure in a step is that step's own, and propagates as the same error.
    _ = (accept_stage.Action{}).execute(a, .{}, &diagnostic, held.inputs, held.captures, held.progress) catch |err| {
        try std.testing.expectEqual(error.OutOfMemory, err);
        try std.testing.expect(diagnostic.step != null);
        return err;
    };
}

test "an allocation failure in the accept stage propagates as itself, names its step and leaks nothing" {
    try @import("test_fixtures/untraced_allocator.zig").checkAllAllocationFailures(acceptStageUnderFailure, .{});
}

test "cancellation is checked before every accept step and stops before the next" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const held = try authenticatedForms(a);
    const steps_count = @typeInfo(accept_stage.Step).@"enum".fields.len;
    for (1..steps_count + 1) |cancel_at| {
        var countdown: Countdown = .{ .cancel_at = cancel_at };
        var diagnostic: accept_stage.Diagnostic = .{};
        try std.testing.expectError(error.Cancelled, (accept_stage.Action{}).execute(a, countdown.runtime(), &diagnostic, held.inputs, held.captures, held.progress));
        try std.testing.expectEqual(@as(?accept_stage.Step, @enumFromInt(cancel_at - 1)), diagnostic.step);
        try std.testing.expectEqual(cancel_at, countdown.checks);
    }
}
