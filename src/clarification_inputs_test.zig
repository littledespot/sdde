const std = @import("std");
const c = @import("domain/clarification_inputs.zig");
const forms = @import("domain/clarification_form.zig");
const parser = @import("adapters/parsers/clarification_inputs.zig");
const fixture = @import("test_fixtures/clarification_inputs.zig");
const artifacts = @import("domain/workflow_artifact_registry.zig");
const feature = @import("domain/feature_directory.zig");
const steps = @import("actions/specify/prepare_inputs.zig").steps;
const selected = @import("domain/feature_identity.zig").FeatureId{ .bytes = "Chosen/Café" };

test "clarification notices use published open forms and survive invocation release" {
    const values = @import("application/pipeline_values.zig");
    const input = @import("application/clarification_input_workflow.zig");
    const refreshed = @import("application/clarification_refresh_workflow.zig");
    const output = @import("application/workflow_output_binding.zig");
    const refresh = @import("domain/clarification_refresh.zig");
    const capture = @import("application/workflow_clarification_report.zig").capture;
    var report: @import("domain/run_outcome.zig").Report = .{ .outcome = .{ .execution = .needs_user }, .arena = .init(std.testing.allocator) };
    defer report.deinit();
    {
        var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer arena.deinit();
        const a = arena.allocator();
        var view: @import("domain/pipeline_data.zig").View = .{};
        defer for (view.slots) |slot| if (slot) |value| values.destroy(value);
        try std.testing.expectEqual(@as(usize, 0), (try capture(report.arena.allocator(), &view)).len);
        const roots: artifacts.FeatureRoots = .{ .specs = "requirements/current", .archive = "requirements/archive", .workflows = "engine/flows" };
        const directory = try feature.validate(a, .{ .bytes = selected.bytes }, .{ .specs = roots.specs, .archive = roots.archive });
        const paths = try artifacts.resolveFeaturePaths(a, roots, directory);
        view.slots[@intFromEnum(input.paths_schema.key)] = try values.create(std.testing.allocator, input.paths_schema, artifacts.FeaturePaths, paths);
        const prior = try load(a, try fixture.closed(a, "S01", true));
        view.slots[@intFromEnum(input.inputs_schema.key)] = try values.create(std.testing.allocator, input.inputs_schema, c.Inputs, prior);
        const record = fixture.record("T01");
        const state = try refresh.refresh(a, prior, .{ .feature = selected, .original_sources = &.{}, .entries = &.{.{ .stage = .tasks, .subject = record.subject, .authority = record.authority, .question = record.question, .why_required = record.why_required, .answer_schema = record.answer_schema }} });
        view.slots[@intFromEnum(refreshed.state_schema.key)] = try values.create(std.testing.allocator, refreshed.state_schema, refresh.Result, .{ .ready = state });
        // Preparing a new form is not evidence that its write succeeded.
        try std.testing.expectEqual(@as(usize, 0), (try capture(report.arena.allocator(), &view)).len);
        view.slots[@intFromEnum(output.published_schema.key)] = try values.create(std.testing.allocator, output.published_schema, bool, true);
        report.clarifications = try capture(report.arena.allocator(), &view);
        try std.testing.expectEqual(@as(usize, 1), report.clarifications.len);
    }
    try std.testing.expectEqualDeep(c.Id.parse("T01").?, report.clarifications[0].id);
    try std.testing.expectEqualStrings("requirements/current/Chosen/Café/clarify/T01.md", report.clarifications[0].path.project_relative);
}

test "refresh allocates stable subject IDs and replaces open drafts for every stage" {
    const refresh = @import("domain/clarification_refresh.zig");
    const views = @import("domain/clarification_views.zig");
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_][]const u8{ "S01", "P01", "T01" }) |name| {
        const record = fixture.record(name);
        const need: refresh.Need = .{ .stage = c.Id.parse(name).?.stage, .subject = record.subject, .authority = record.authority, .question = record.question, .why_required = record.why_required, .answer_schema = record.answer_schema };
        const fresh = try refresh.refresh(a, try load(a, .{ .state = null, .forms = &.{} }), .{ .feature = selected, .original_sources = &.{}, .entries = &.{need} });
        try std.testing.expectEqualStrings(name, fresh.state.value.?.records[0].id);
        var state = fresh;
        for (0..2) |_| {
            const old = state.state.value.?;
            const draft = try forms.render(a, old.records[0], fixture.binding(old, old.records[0]), .open, "Unsubmitted draft text that must be replaced, including sample.txt.");
            const captures: c.Captures = .{ .state = try std.json.Stringify.valueAlloc(a, old, .{}), .forms = &.{.{ .id = c.Id.parse(name).?, .bytes = draft }} };
            const inputs = try load(a, captures);
            try std.testing.expectEqual(.none, std.meta.activeTag(inputs.submissions[0].answer));
            state = try refresh.refresh(a, inputs, .{ .feature = selected, .original_sources = &.{}, .entries = &.{need} });
            try std.testing.expectEqual(@as(usize, 1), state.state.value.?.records.len);
            try std.testing.expectEqualStrings(name, state.state.value.?.records[0].id);
            const rendered = try views.render(a, state, inputs.protected_forms);
            try std.testing.expect(rendered[0].content == .replace);
            try std.testing.expect(rendered[0].content.replace.len < draft.len);
            const parsed = try parser.formParser().parse(a, rendered[0].content.replace, state.state.value.?.records[0], fixture.binding(state.state.value.?, state.state.value.?.records[0]));
            try std.testing.expectEqual(.none, std.meta.activeTag(parsed.form.answer));
        }
        try std.testing.expectError(error.InvalidClarificationInput, refresh.refresh(a, try load(a, .{ .state = null, .forms = &.{} }), .{ .feature = selected, .original_sources = &.{}, .entries = &.{ need, need } }));
    }
}

test "clarification refresh preserves closure history and never authenticates a loaded answer" {
    const refresh = @import("domain/clarification_refresh.zig");
    const views = @import("domain/clarification_views.zig");
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_][]const u8{ "S01", "P01", "T01" }) |name| {
        const captured = try fixture.closed(a, name, true);
        const inputs = try load(a, captured);
        const before = inputs.state.value.?;
        const refreshed = try refresh.refresh(a, inputs, .{ .feature = selected, .original_sources = &.{}, .entries = &.{} });
        const rendered = try views.render(a, refreshed, inputs.protected_forms);
        try std.testing.expectEqualStrings(captured.forms[0].bytes, rendered[0].content.retain);
        try std.testing.expectEqualDeep(before.responses, refreshed.state.value.?.responses);
        try std.testing.expectError(error.InvalidClarificationInput, views.render(a, refreshed, &.{}));
        const pending = try load(a, try fixture.closed(a, name, false));
        try std.testing.expectError(error.AuthenticationRequired, refresh.refresh(a, pending, .{ .feature = selected, .original_sources = &.{}, .entries = &.{} }));
        const record = before.records[0];
        const need: refresh.Need = .{ .stage = c.Id.parse(name).?.stage, .subject = record.subject, .authority = record.authority, .question = "A revised question must not overwrite closure.", .why_required = record.why_required, .answer_schema = record.answer_schema };
        try std.testing.expectError(error.ProtectedClarification, refresh.refresh(a, inputs, .{ .feature = selected, .original_sources = &.{}, .entries = &.{need} }));
        try std.testing.expectEqualStrings(captured.forms[0].bytes, inputs.protected_forms[0].bytes);
    }
}

test "refresh leaves a deferred form open and still refuses any other submitted answer" {
    const refresh = @import("domain/clarification_refresh.zig");
    const views = @import("domain/clarification_views.zig");
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_][]const u8{ "S01", "P01", "T01" }) |name| {
        const record = fixture.record(name);
        const stored = fixture.state(&.{record});
        const needs: refresh.Needs = .{ .feature = selected, .original_sources = &.{}, .entries = &.{} };
        const form = struct {
            fn bytes(allocator: std.mem.Allocator, item: c.Record, value: c.State, status: c.RequestedStatus, answer: []const u8) ![]const u8 {
                return forms.render(allocator, item, fixture.binding(value, item), status, answer);
            }
        };
        const state_bytes = try std.json.Stringify.valueAlloc(a, stored, .{});
        // A deferral is submitted by the open form, takes no account, and leaves the record open for the next run's form.
        const deferred = try load(a, .{ .state = state_bytes, .forms = &.{.{ .id = c.Id.parse(name).?, .bytes = try form.bytes(a, record, stored, .open, "defer: not yet decided") }} });
        try std.testing.expectEqual(.defer_reason, std.meta.activeTag(deferred.submissions[0].answer));
        const ready = try refresh.refresh(a, deferred, needs);
        try std.testing.expectEqual(c.EngineStatus.open, ready.state.value.?.records[0].status);
        try std.testing.expectEqual(@as(usize, 0), ready.state.value.?.responses.len);
        try std.testing.expectEqual(refresh.Progress.needs_user, refresh.progress(.{ .ready = ready }));
        const rendered = try views.render(a, ready, deferred.protected_forms);
        try std.testing.expect(rendered[0].content == .replace);
        // A closed answer and a cancel are each refused until they are accepted: only acceptance turns them into responses.
        const closed = try load(a, .{ .state = state_bytes, .forms = &.{.{ .id = c.Id.parse(name).?, .bytes = try form.bytes(a, record, stored, .closed, "Approved Café theme.") }} });
        try std.testing.expectError(error.AuthenticationRequired, refresh.refresh(a, closed, needs));
        const cancelled = try load(a, .{ .state = state_bytes, .forms = &.{.{ .id = c.Id.parse(name).?, .bytes = try form.bytes(a, record, stored, .cancel, "cancel: no longer needed") }} });
        try std.testing.expectError(error.AuthenticationRequired, refresh.refresh(a, cancelled, needs));
    }
}

test "refresh closes only an open Specify form of a conflict that an applied answer dropped" {
    const refresh = @import("domain/clarification_refresh.zig");
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // S01 is the user's answered form, S02 and S03 are open forms of other subjects, and P01 is an open Plan form that
    // shares S02's subject. The state is as acceptance leaves it: the response is recorded and the form is resolved.
    var answered = fixture.record("S01");
    answered.subject.slot = "answered";
    answered.answer_schema = .{ .select_one = &.{ .{ .key = "stories.md.8", .label = "Once." }, .{ .key = "stories.md.9", .label = "Twice." } } };
    answered.status = .resolved_by_user;
    answered.revision = 2;
    answered.response_id = 1;
    var dropped = fixture.record("S02");
    dropped.subject.slot = "dropped";
    var other = fixture.record("S03");
    other.subject.slot = "other";
    var plan = fixture.record("P01");
    plan.subject.slot = "dropped";
    var stored = fixture.state(&.{ answered, dropped, other, plan });
    stored.state_ordinal = 2;
    stored.revision = 2;
    stored.next_response_ordinal = 2;
    stored.responses = &.{.{ .id = 1, .clarification_id = "S01", .input_state_ordinal = 1, .input_state_revision = 1, .input_record_revision = 1, .submitted_form_bytes = "form", .answer = .{ .selected_option = "stories.md.8" }, .actor_id = "fixture-user", .authentication = .{ .provider = .os_account, .assurance = .invoking_account, .run_id = "RUN-1" }, .answered_at = "2026-09-05T00:00:00Z" }};
    const inputs: c.Inputs = .{ .state = try c.validate(.{ .value = stored }, selected), .submissions = &.{}, .protected_forms = &.{} };
    const decided: @import("domain/reference_reconciliation.zig").DroppedConflict = .{ .subject = dropped.subject, .response_id = 1, .key = "stories.md.8" };
    const none: refresh.Needs = .{ .feature = selected, .original_sources = &.{}, .entries = &.{} };

    // Accepted: the open Specify form of the dropped conflict is closed by authority, naming the answer that decided it.
    const closed = (try refresh.refresh(a, inputs, .{ .feature = selected, .original_sources = &.{}, .entries = &.{}, .decided = &.{decided} })).state.value.?;
    try std.testing.expectEqual(c.EngineStatus.resolved_by_authority, closed.records[1].status);
    try std.testing.expectEqual(@as(?u64, null), closed.records[1].response_id);
    try std.testing.expectEqual(closed.revision, closed.records[1].revision);
    try std.testing.expect(std.mem.indexOf(u8, closed.records[1].authority_resolution.?, "S01") != null);
    try std.testing.expect(std.mem.indexOf(u8, closed.records[1].authority_resolution.?, "stories.md.8") != null);
    // Rejected: the user's own form, a form of another subject and a form of another stage stay as they were, so a
    // separate open form still pauses the run.
    try std.testing.expectEqual(c.EngineStatus.resolved_by_user, closed.records[0].status);
    try std.testing.expectEqual(c.EngineStatus.open, closed.records[2].status);
    try std.testing.expectEqual(c.EngineStatus.open, closed.records[3].status);
    try std.testing.expectEqual(refresh.Progress.needs_user, refresh.progress(.{ .ready = try refresh.refresh(a, inputs, .{ .feature = selected, .original_sources = &.{}, .entries = &.{}, .decided = &.{decided} }) }));
    // A dropped conflict whose subject is the answered form's own never touches it, and nothing decided closes nothing.
    var own = decided;
    own.subject = answered.subject;
    try std.testing.expectEqual(c.EngineStatus.resolved_by_user, (try refresh.refresh(a, inputs, .{ .feature = selected, .original_sources = &.{}, .entries = &.{}, .decided = &.{own} })).state.value.?.records[0].status);
    try std.testing.expectEqual(c.EngineStatus.open, (try refresh.refresh(a, inputs, none)).state.value.?.records[1].status);
    // A form the user cancelled is not an open question and is never closed this way, even for the dropped subject.
    var cancelled = dropped;
    cancelled.status = .cancelled_by_user;
    cancelled.revision = 2;
    cancelled.response_id = 2;
    var with_cancel = fixture.state(&.{ answered, cancelled, other, plan });
    with_cancel.state_ordinal = 2;
    with_cancel.revision = 2;
    with_cancel.next_response_ordinal = 3;
    with_cancel.responses = &.{ stored.responses[0], .{ .id = 2, .clarification_id = "S02", .input_state_ordinal = 1, .input_state_revision = 1, .input_record_revision = 1, .submitted_form_bytes = "form", .answer = .{ .cancel_reason = "cancel: no longer needed" }, .actor_id = "fixture-user", .authentication = .{ .provider = .os_account, .assurance = .invoking_account, .run_id = "RUN-1" }, .answered_at = "2026-09-05T00:00:00Z" } };
    const after_cancel: c.Inputs = .{ .state = try c.validate(.{ .value = with_cancel }, selected), .submissions = &.{}, .protected_forms = &.{} };
    try std.testing.expectEqual(c.EngineStatus.cancelled_by_user, (try refresh.refresh(a, after_cancel, .{ .feature = selected, .original_sources = &.{}, .entries = &.{}, .decided = &.{decided} })).state.value.?.records[1].status);
    // The answer that decided it is a response the state holds.
    var unheld = decided;
    unheld.response_id = 7;
    try std.testing.expectError(error.InvalidClarificationInput, refresh.refresh(a, inputs, .{ .feature = selected, .original_sources = &.{}, .entries = &.{}, .decided = &.{unheld} }));
    // A need raised for the same subject wins: the form is open again, so a conflict that still exists is still asked.
    const need: refresh.Need = .{ .stage = .spec, .subject = dropped.subject, .authority = dropped.authority, .question = dropped.question, .why_required = dropped.why_required, .answer_schema = dropped.answer_schema };
    try std.testing.expectEqual(c.EngineStatus.open, (try refresh.refresh(a, inputs, .{ .feature = selected, .original_sources = &.{}, .entries = &.{need}, .decided = &.{decided} })).state.value.?.records[1].status);
}

test "stored and untouched clarification questions revalidate against current original sources" {
    const refresh = @import("domain/clarification_refresh.zig");
    const views = @import("domain/clarification_views.zig");
    const wire = @import("domain/model_text_wire.zig");
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for ([_][2][]const u8{
        .{ "S01", "{\"kind\":\"source\",\"source_id\":1}" },
        .{ "P01", "{\"fragments\":[\"Use \",{\"kind\":\"passive\",\"passive_literal_id\":1}]}" },
        .{ "T01", "{\"kind\":\"exact_copy\",\"claim_id\":2}" },
    }) |example| {
        var record = fixture.record(example[0]);
        record.question = try std.fmt.allocPrint(a, "Which use of {s} is required?", .{example[1]});
        const stored = fixture.state(&.{record});
        const bytes = try forms.render(a, record, fixture.binding(stored, record), .open, "");
        const captured: c.Captures = .{ .state = try std.json.Stringify.valueAlloc(a, stored, .{}), .forms = &.{.{ .id = c.Id.parse(record.id).?, .bytes = bytes }} };
        // Initial structural/form parsing grants no model-text applicability.
        const loaded = try load(a, captured);
        const sources: []const wire.SourceText = &.{.{ .source_id = .{ .ordinal = 1 }, .bytes = example[1] }};
        const current = try refresh.refresh(a, loaded, .{ .feature = selected, .original_sources = sources, .entries = &.{} });
        try std.testing.expectEqualStrings(record.question, current.state.value.?.records[0].question);
        _ = try views.render(a, current, &.{});
        try std.testing.expectError(error.InvalidClarificationInput, refresh.refresh(a, loaded, .{ .feature = selected, .original_sources = &.{}, .entries = &.{} }));
        const stale: refresh.Ready = .{ .state = loaded.state, .original_sources = &.{} };
        try std.testing.expectError(error.InvalidClarificationInput, views.render(a, stale, &.{}));
        const whitespace_changed = try std.mem.concat(a, u8, &.{ "{ ", example[1][1..] });
        try std.testing.expectError(error.InvalidClarificationInput, refresh.refresh(a, loaded, .{ .feature = selected, .original_sources = &.{.{ .source_id = .{ .ordinal = 1 }, .bytes = whitespace_changed }}, .entries = &.{} }));
        // A fresh need receives the same rule as untouched stored questions.
        const need: refresh.Need = .{ .stage = c.Id.parse(record.id).?.stage, .subject = record.subject, .authority = record.authority, .question = record.question, .why_required = record.why_required, .answer_schema = record.answer_schema };
        try std.testing.expectError(error.InvalidClarificationInput, refresh.refresh(a, .{ .state = .{ .value = null }, .submissions = &.{}, .protected_forms = &.{} }, .{ .feature = selected, .original_sources = &.{}, .entries = &.{need} }));
    }
}

test "source-aware question refresh preserves closed bytes and exempts submitted answer text" {
    const refresh = @import("domain/clarification_refresh.zig");
    const views = @import("domain/clarification_views.zig");
    const wire = @import("domain/model_text_wire.zig");
    const quoted = "{\"kind\":\"source\",\"source_id\":1}";
    const answer = "Keep the user-supplied example {\"kind\":\"passive\",\"passive_literal_id\":99}.";
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const prior = try fixture.closed(a, "S01", true);
    var stored = try parser.stateParser().parse(a, prior.state.?);
    const records = try a.dupe(c.Record, stored.records);
    const responses = try a.dupe(c.Response, stored.responses);
    stored.records = records;
    stored.responses = responses;
    records[0].question = "Which meaning of " ++ quoted ++ " should apply?";
    responses[0].answer = .{ .business_text = answer };
    const closed = try forms.render(a, records[0], .{ .state_ordinal = responses[0].input_state_ordinal, .state_revision = responses[0].input_state_revision, .record_revision = responses[0].input_record_revision, .status = .open }, .closed, answer);
    responses[0].submitted_form_bytes = closed;
    const captured: c.Captures = .{ .state = try std.json.Stringify.valueAlloc(a, stored, .{}), .forms = &.{.{ .id = c.Id.parse("S01").?, .bytes = closed }} };
    const loaded = try load(a, captured);
    const sources: []const wire.SourceText = &.{.{ .source_id = .{ .ordinal = 1 }, .bytes = quoted }};
    const current = try refresh.refresh(a, loaded, .{ .feature = selected, .original_sources = sources, .entries = &.{} });
    const rendered = try views.render(a, current, loaded.protected_forms);
    try std.testing.expectEqualStrings(closed, rendered[0].content.retain);
    try std.testing.expectEqualDeep(stored.responses, current.state.value.?.responses);
    try std.testing.expectEqualStrings(answer, current.state.value.?.responses[0].answer.business_text);
    try std.testing.expectError(error.InvalidClarificationInput, refresh.refresh(a, loaded, .{ .feature = selected, .original_sources = &.{}, .entries = &.{} }));
    const need: refresh.Need = .{ .stage = .spec, .subject = records[0].subject, .authority = records[0].authority, .question = "Replace this protected question.", .why_required = records[0].why_required, .answer_schema = records[0].answer_schema };
    try std.testing.expectError(error.ProtectedClarification, refresh.refresh(a, loaded, .{ .feature = selected, .original_sources = sources, .entries = &.{need} }));
    try std.testing.expectEqualStrings(closed, loaded.protected_forms[0].bytes);
}

test "source-aware clarification state binds the current native corpus before publication" {
    const refresh = @import("domain/clarification_refresh.zig");
    const reference = @import("reference_evidence_test.zig");
    const quoted = "{\"kind\":\"source\",\"source_id\":1}";
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var ids: reference.IdSource = .{};
    const inputs = try reference.prepare(a, &ids, try @import("reference_ingestion_test.zig").read(a, "source.md", "A grammar example is " ++ quoted ++ ".\n"));
    var record = fixture.record("S01");
    record.question = "Which meaning of " ++ quoted ++ " should apply?";
    const ready: refresh.Ready = .{ .state = try c.validate(.{ .value = fixture.state(&.{record}) }, selected), .original_sources = try refresh.originalSources(a, inputs) };
    _ = try ready.validateFor(a, inputs);
    var substituted = ready;
    substituted.original_sources = &.{.{ .source_id = inputs.corpus.sources[0].id, .bytes = "A different current source." }};
    try std.testing.expectError(error.InvalidClarificationInput, substituted.validateFor(a, inputs));
    substituted.original_sources = &.{.{ .source_id = .{ .ordinal = 2 }, .bytes = inputs.corpus.sources[0].bytes }};
    try std.testing.expectError(error.InvalidClarificationInput, substituted.validateFor(a, inputs));
}

const prepare = @import("actions/specify/prepare_inputs.zig");
const rejection = @import("domain/clarification_form_rejection.zig");

/// The inputs of a verdict that accepted every form.
fn accepted(verdict: prepare.Verdict) !c.Inputs {
    return switch (verdict) {
        .accepted => |inputs| inputs,
        .rejected => error.FormsRejected,
    };
}

/// A verdict that rejected exactly these forms, with these reasons, in the order found, and so accepted no answer.
fn expectRejected(verdict: prepare.Verdict, expected: []const rejection.FormRejection) !void {
    try std.testing.expect(verdict == .rejected);
    try std.testing.expectEqualDeep(expected, verdict.rejected.slice());
}

fn load(allocator: std.mem.Allocator, captures: c.Captures) !c.Inputs {
    const parsed = try steps.parseClarificationState(parser.stateParser(), allocator, captures);
    const state = try steps.validateClarificationState(parsed, selected);
    return accepted(try steps.validateClarificationForms(parser.formParser(), allocator, state, captures));
}

test "clarification publication selects its terminal outcome before any write" {
    const refresh = @import("domain/clarification_refresh.zig");
    const views = @import("domain/clarification_views.zig");
    const output = @import("domain/clarification_output.zig");
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const roots: artifacts.FeatureRoots = .{ .specs = "requirements", .archive = "archive", .workflows = "engine" };
    const selector = try feature.validate(a, .{ .bytes = selected.bytes }, .{ .specs = roots.specs, .archive = roots.archive });
    const directory: feature.Directory = .{ .selector = selector, .root_observation = .absent, .observation = .absent };
    const paths = try artifacts.resolveFeaturePaths(a, roots, selector);
    const empty: c.Captures = .{ .state = null, .forms = &.{} };
    const empty_inputs = try load(a, empty);
    for ([_][]const u8{ "S01", "P01", "T01" }) |id| {
        const record = fixture.record(id);
        const state = try refresh.refresh(a, empty_inputs, .{ .feature = selected, .original_sources = &.{}, .entries = &.{.{ .stage = c.Id.parse(id).?.stage, .subject = record.subject, .authority = record.authority, .question = record.question, .why_required = record.why_required, .answer_schema = record.answer_schema }} });
        const prepared = try output.prepare(a, directory, paths, empty, empty_inputs, .{ .ready = state }, try views.render(a, state, &.{}));
        try std.testing.expectEqual(.needs_user, prepared.terminal_outcome);
        const closed_capture = try fixture.closed(a, id, true);
        const closed_inputs = try load(a, closed_capture);
        const resolved = try refresh.refresh(a, closed_inputs, .{ .feature = selected, .original_sources = &.{}, .entries = &.{} });
        const completed = try output.prepare(a, directory, paths, closed_capture, closed_inputs, .{ .ready = resolved }, try views.render(a, resolved, closed_inputs.protected_forms));
        try std.testing.expectEqual(.ok, completed.terminal_outcome);
        // The forms and then the state, which carries its responses' own authentication, and nothing else.
        try std.testing.expect(completed.files[completed.files.len - 1].target.artifact == .clarification_state);
        for (completed.files) |file| try std.testing.expect(file.target == .form or file.target.artifact == .clarification_state);
    }
    inline for (.{ .authentication_required, .protected_clarification, .limit_exceeded }) |reason| {
        try std.testing.expectError(error.InvalidWorkflowOutput, output.prepare(a, directory, paths, empty, empty_inputs, .{ .blocked = reason }, &.{}));
    }
    try std.testing.expectError(error.InvalidWorkflowOutput, output.prepare(a, directory, paths, empty, empty_inputs, .{ .ready = .{ .state = .{ .value = null }, .original_sources = &.{} } }, &.{}));
}

test "a cancelled run publishes the forms and the state, and only for a cancel it accepted" {
    const refresh = @import("domain/clarification_refresh.zig");
    const output = @import("domain/clarification_output.zig");
    const acceptance = @import("domain/clarification_acceptance.zig");
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const roots: artifacts.FeatureRoots = .{ .specs = "requirements", .archive = "archive", .workflows = "engine" };
    const selector = try feature.validate(a, .{ .bytes = selected.bytes }, .{ .specs = roots.specs, .archive = roots.archive });
    const directory: feature.Directory = .{ .selector = selector, .root_observation = .absent, .observation = .absent };
    const paths = try artifacts.resolveFeaturePaths(a, roots, selector);
    const record = fixture.record("S01");
    const stored = fixture.state(&.{record});
    const cancel: c.Submission = .{ .id = c.Id.parse("S01").?, .subject = record.subject, .authority = record.authority, .requested_status = .cancel, .answer = .{ .cancel_reason = "No longer needed." }, .origin = .submitted };
    const inputs: c.Inputs = .{ .state = .{ .value = stored }, .submissions = &.{cancel}, .protected_forms = &.{} };
    var time: [20]u8 = undefined;
    @memcpy(&time, "2026-09-05T00:00:00Z");
    const observation: @import("domain/actor_observation.zig").Observation = .{ .provider = .os_account, .actor_id = "fixture-user", .assurance = .invoking_account, .run_id = "RUN-1", .occurred_at = time };
    const cancelled = try acceptance.accept(a, inputs, &.{.{ .id = c.Id.parse("S01").?, .form_bytes = "the cancel form", .observation = observation }});
    const ready: refresh.Ready = .{ .state = cancelled.state, .original_sources = &.{} };
    const empty: c.Captures = .{ .state = null, .forms = &.{} };
    const ids = [_]c.Id{c.Id.parse("S01").?};
    const prepared = try output.prepareCancelled(a, directory, paths, empty, cancelled, &ids, ready);
    try std.testing.expectEqual(.cancelled, prepared.terminal_outcome);
    // The cancelled audit form and the state, in that order, and nothing else.
    try std.testing.expectEqual(@as(usize, 2), prepared.files.len);
    try std.testing.expect(prepared.files[0].target == .form);
    try std.testing.expectEqualStrings("the cancel form", prepared.files[0].bytes);
    try std.testing.expect(prepared.files[1].target.artifact == .clarification_state);
    // The response carries the authentication of its pass.
    const response = cancelled.state.value.?.responses[0];
    try std.testing.expectEqualStrings("fixture-user", response.actor_id);
    try std.testing.expectEqualStrings("RUN-1", response.authentication.run_id);
    try std.testing.expectEqualStrings("2026-09-05T00:00:00Z", response.answered_at);
    // No accepted cancel of this run, and a state with no record to cancel, publish nothing.
    try std.testing.expectError(error.InvalidWorkflowOutput, output.prepareCancelled(a, directory, paths, empty, cancelled, &.{}, ready));
    const closed_only = try acceptance.accept(a, .{ .state = .{ .value = stored }, .submissions = &.{.{ .id = c.Id.parse("S01").?, .subject = record.subject, .authority = record.authority, .requested_status = .closed, .answer = .{ .business_text = "Approved." }, .origin = .submitted }}, .protected_forms = &.{.{ .id = c.Id.parse("S01").?, .bytes = "the closed form" }} }, &.{.{ .id = c.Id.parse("S01").?, .form_bytes = "the closed form", .observation = observation }});
    try std.testing.expectError(error.InvalidWorkflowOutput, output.prepareCancelled(a, directory, paths, empty, closed_only, &ids, .{ .state = closed_only.state, .original_sources = &.{} }));
    try std.testing.expectError(error.InvalidWorkflowOutput, output.prepareCancelled(a, directory, paths, empty, cancelled, &ids, .{ .state = .{ .value = null }, .original_sources = &.{} }));
}

test "fixed paths use configured roots and preserve the selected feature key" {
    try @import("test_fixtures/untraced_allocator.zig").checkAllAllocationFailures(checkPaths, .{});
}
fn checkPaths(allocator: std.mem.Allocator) !void {
    const roots: artifacts.FeatureRoots = .{ .specs = "requirements/current", .archive = "requirements/archive", .workflows = "engine/flows" };
    const directory = try feature.validate(allocator, .{ .bytes = selected.bytes }, .{ .specs = roots.specs, .archive = roots.archive });
    defer allocator.free(directory.project_relative_path);
    const paths = try artifacts.resolveFeaturePaths(allocator, roots, directory);
    defer for (paths.entries) |entry| {
        allocator.free(entry.root_relative);
        allocator.free(entry.project_relative);
    };
    try std.testing.expectEqualStrings("requirements/current/Chosen/Café/spec.md", paths.get(.specification).project_relative);
    try std.testing.expectEqualStrings("engine/flows/features/Chosen/Café/state/clarifications.json", paths.get(.clarification_state).project_relative);
    try std.testing.expectEqualStrings("Chosen/Café/clarify", paths.get(.clarification_forms).root_relative);
    try std.testing.expectEqualStrings("Chosen/Café/logs/events", paths.get(.event_logs).root_relative);
    try std.testing.expectEqualStrings("Chosen/Café/logs/prompts", paths.get(.prompt_logs).root_relative);
}

test "artifact paths reject a different feature binding and archive destinations" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const roots: artifacts.FeatureRoots = .{ .specs = "specs", .archive = "specs/archive", .workflows = ".engine/workflows" };
    try std.testing.expectError(error.InvalidFeatureArtifactPath, artifacts.resolveFeaturePaths(arena.allocator(), roots, .{ .feature_id = selected, .project_relative_path = "specs/someone-else" }));
    try std.testing.expectError(error.InvalidFeatureArtifactPath, artifacts.resolveFeaturePaths(arena.allocator(), roots, .{ .feature_id = .{ .bytes = "archive" }, .project_relative_path = "specs/archive" }));
    var forbidden = roots;
    forbidden.archive = "specs/Chosen/Café/clarify";
    try std.testing.expectError(error.InvalidFeatureArtifactPath, artifacts.resolveFeaturePaths(arena.allocator(), forbidden, .{ .feature_id = selected, .project_relative_path = "specs/Chosen/Café" }));
}

test "fresh inputs contain no fabricated state or submissions and orphan forms fail" {
    const result = try load(std.testing.allocator, .{ .state = null, .forms = &.{} });
    try std.testing.expect(result.state.value == null);
    try std.testing.expectEqual(@as(usize, 0), result.submissions.len);
    const orphan = try steps.validateClarificationForms(parser.formParser(), std.testing.allocator, try c.validate(.{ .value = null }, selected), .{ .state = null, .forms = &.{.{ .id = c.Id.parse("S01").?, .bytes = "requestedStatus: closed" }} });
    try expectRejected(orphan, &.{.{ .id = c.Id.parse("S01").?, .reason = .form_without_record }});
}

test "a directory entry's name is a form's, form-shaped, or another file's" {
    // Every name the engine writes is a form's.
    for ([_]c.Stage{ .spec, .plan, .tasks }) |stage| for (1..100) |ordinal| {
        const id: c.Id = .{ .stage = stage, .ordinal = @intCast(ordinal) };
        const filename = id.filename();
        try std.testing.expectEqual(id.index(), c.Id.classifyName(&filename).form.index());
    };
    // A name a form could be mistaken for, or whose ordinal no form has, is form-shaped.
    for ([_][]const u8{ "s01.md", "S01.MD", "p12.Md", "S00.md", "T00.md" }) |name| try std.testing.expect(c.Id.classifyName(name) == .form_shaped);
    // Any other name is not a form's.
    for ([_][]const u8{ "notes.txt", ".DS_Store", "S1.md", "S001.md", "S01.md.bak", "S01.txt", "S01.py", "X01.md", "S0a.md", "Sa1.md", "S01md", "" }) |name| try std.testing.expect(c.Id.classifyName(name) == .other);
}

test "a form is read as text with the one status it requests and the text after its front matter" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    const record = fixture.record("S01");
    const binding: forms.Binding = .{ .state_ordinal = 2, .state_revision = 3, .record_revision = 4, .status = .open };
    // Each status the engine renders is read as it is requested, and the text begins with the form's heading.
    for ([_]c.RequestedStatus{ .open, .closed, .cancel }) |status| {
        const reading = forms.read(try forms.render(allocator, record, binding, status, "Approved Café theme.")).?.form;
        try std.testing.expectEqual(status, reading.status);
        try std.testing.expect(std.mem.startsWith(u8, reading.text, "# "));
        try std.testing.expect(std.mem.endsWith(u8, reading.text, "Approved Café theme.\n<!-- sdd:answer:end -->"));
    }
    // The audit view of a record the engine resolved is the other file the engine writes there: it requests no status.
    var resolved = record;
    resolved.status = .resolved_by_authority;
    resolved.authority_resolution = "Dropped by an applied answer.";
    const audit = try forms.renderAuthorityAudit(allocator, resolved, fixture.state(&.{resolved}));
    try std.testing.expect(forms.read(audit).? == .authority_audit);
    // It is read as an audit view only whole: with a requested status, with the form schema beside its own, or without its
    // resolved status, it is none, and an audit schema swapped for the form's leaves a form with no status.
    try std.testing.expect(forms.read(try std.mem.replaceOwned(u8, allocator, audit, "engineStatus: resolved_by_authority\n", "engineStatus: resolved_by_authority\nrequestedStatus: open\n")) == null);
    try std.testing.expect(forms.read(try std.mem.replaceOwned(u8, allocator, audit, "schemaVersion: clarification-audit/v1\n", "schemaVersion: clarification-audit/v1\nschemaVersion: clarification-form/v1\n")) == null);
    try std.testing.expect(forms.read(try std.mem.replaceOwned(u8, allocator, audit, "engineStatus: resolved_by_authority\n", "")) == null);
    try std.testing.expect(forms.read(try std.mem.replaceOwned(u8, allocator, audit, "clarification-audit/v1", "clarification-form/v1")) == null);
    // A file that is not read as one form is read as none: a second status, an unknown one, no form schema, front matter
    // that never ends, and no front matter at all.
    const closed = try forms.render(allocator, record, binding, .closed, "Approved.");
    try std.testing.expect(forms.read(try std.mem.replaceOwned(u8, allocator, closed, "requestedStatus: closed\n", "requestedStatus: closed\nrequestedStatus: open\n")) == null);
    try std.testing.expect(forms.read(try std.mem.replaceOwned(u8, allocator, closed, "requestedStatus: closed", "requestedStatus: finished")) == null);
    try std.testing.expect(forms.read(try std.mem.replaceOwned(u8, allocator, closed, "clarification-form/v1", "clarification-form/v2")) == null);
    try std.testing.expect(forms.read(try std.mem.replaceOwned(u8, allocator, closed, "\n---\n\n# ", "\n\n# ")) == null);
    try std.testing.expect(forms.read("captured form") == null);
}

test "a rendered form's question, options and answer are read back without the engine's own text" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    const binding: forms.Binding = .{ .state_ordinal = 2, .state_revision = 3, .record_revision = 4, .status = .open };
    var choosing = fixture.record("S01");
    choosing.answer_schema = .{ .select_one = &.{ .{ .key = "a", .label = "First" }, .{ .key = "b", .label = "Second" } } };
    const chosen = forms.answered(forms.read(try forms.render(allocator, choosing, binding, .closed, "b")).?.form.text).?;
    try std.testing.expectEqualStrings(choosing.question, chosen.question);
    try std.testing.expectEqualStrings("- a: First\n- b: Second", chosen.options);
    try std.testing.expectEqualStrings("b", chosen.answer);
    // A free-text answer offers no options, and the answer is read as the parser reads it, trimmed.
    const free = forms.answered(forms.read(try forms.render(allocator, fixture.record("S01"), binding, .closed, "\nApproved Café theme.\n")).?.form.text).?;
    try std.testing.expectEqualStrings("", free.options);
    try std.testing.expectEqualStrings("Approved Café theme.", free.answer);
    // A multi-paragraph question and a select_many answer are read whole.
    var many = fixture.record("S01");
    many.question = "First paragraph.\n\nSecond paragraph.";
    many.answer_schema = .{ .select_many = .{ .minimum = 1, .maximum = 2, .options = &.{ .{ .key = "a", .label = "First" }, .{ .key = "b", .label = "Second" } } } };
    const together = forms.answered(forms.read(try forms.render(allocator, many, binding, .closed, "a\nb")).?.form.text).?;
    try std.testing.expectEqualStrings(many.question, together.question);
    try std.testing.expectEqualStrings("a\nb", together.answer);
    // An answer region that is not one marked region that ends the form, or that holds no answer, is read as none, as the
    // parser would reject it.
    const closed_text = forms.read(try forms.render(allocator, choosing, binding, .closed, "b")).?.form.text;
    try std.testing.expect(forms.answered(try std.mem.replaceOwned(u8, allocator, closed_text, "b\n<!-- sdd:answer:end -->", "b\n<!-- sdd:answer:end -->\nsecond\n<!-- sdd:answer:end -->")) == null);
    try std.testing.expect(forms.answered(try std.mem.concat(allocator, u8, &.{ closed_text, "\ntrailing text" })) == null);
    try std.testing.expect(forms.answered(forms.read(try forms.render(allocator, choosing, binding, .closed, "")).?.form.text) == null);
    // Without its answer region, or its question, a form is read as none.
    try std.testing.expect(forms.answered("# S01\n\n## Question (engine-owned)\n\nWhich?") == null);
    try std.testing.expect(forms.answered(try std.mem.replaceOwned(u8, allocator, forms.read(try forms.render(allocator, choosing, binding, .closed, "b")).?.form.text, "## Question (engine-owned)", "## Q")) == null);
}

test "a form holds no submission only when it is verifiably open with no deferral" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    const record = fixture.record("S01");
    const binding: forms.Binding = .{ .state_ordinal = 2, .state_revision = 3, .record_revision = 4, .status = .open };
    // A draft and an empty answer are unsubmitted whatever binding the form was rendered for.
    try std.testing.expectEqual(forms.Holding.unsubmitted, forms.holding(try forms.render(allocator, record, binding, .open, "An unsent draft.")));
    try std.testing.expectEqual(forms.Holding.unsubmitted, forms.holding(try forms.render(allocator, record, binding, .open, "")));
    // A close, a cancellation and a deferral are submissions, and so is a file that cannot be read as an open form.
    try std.testing.expectEqual(forms.Holding.submission, forms.holding(try forms.render(allocator, record, binding, .closed, "Approved Café theme.")));
    try std.testing.expectEqual(forms.Holding.submission, forms.holding(try forms.render(allocator, record, binding, .cancel, "cancel: not needed")));
    try std.testing.expectEqual(forms.Holding.submission, forms.holding(try forms.render(allocator, record, binding, .open, "defer: ask the owner")));
    try std.testing.expectEqual(forms.Holding.submission, forms.holding("captured form"));
    try std.testing.expectEqual(forms.Holding.submission, forms.holding("\xff"));
    const open_empty = try forms.render(allocator, record, binding, .open, "");
    // A status that names none of the statuses is no open request.
    try std.testing.expectEqual(forms.Holding.submission, forms.holding(try std.mem.replaceOwned(u8, allocator, open_empty, "requestedStatus: open", "requestedStatus: finished")));
    const closed_after_open = try std.mem.replaceOwned(u8, allocator, open_empty, "engineStatus: open\n", "engineStatus: open\nrequestedStatus: closed\n");
    try std.testing.expectEqual(forms.Holding.submission, forms.holding(closed_after_open));
    // The parser reads the answer trimmed, so a deferral after blank lines is still a deferral; a form that is not
    // read whole as one open form is not unsubmitted.
    try std.testing.expectEqual(forms.Holding.submission, forms.holding(try forms.render(allocator, record, binding, .open, "\n\ndefer: ask the owner")));
    try std.testing.expectEqual(forms.Holding.submission, forms.holding(try std.mem.replaceOwned(u8, allocator, open_empty, "clarification-form/v1", "clarification-form/v2")));
    try std.testing.expectEqual(forms.Holding.submission, forms.holding(try std.mem.replaceOwned(u8, allocator, open_empty, "\n---\n\n# ", "\n\n# ")));
    try std.testing.expectEqual(forms.Holding.submission, forms.holding(try forms.render(allocator, record, binding, .open, forms.answer_start)));
    try std.testing.expectEqual(forms.Holding.submission, forms.holding(try std.mem.replaceOwned(u8, allocator, open_empty, "\n", "\r\n")));
}

test "forms a failed publication left are replaced when they hold no submission, and fail otherwise" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    const record = fixture.record("S01");
    const state = try c.validate(.{ .value = fixture.state(&.{record}) }, selected);
    // The leftover forms belong to a round the registry never recorded: a later state and record revision.
    const stale: forms.Binding = .{ .state_ordinal = 2, .state_revision = 2, .record_revision = 2, .status = .open };
    const unsubmitted = try forms.render(allocator, record, stale, .open, "An unsent draft.");
    const closed = try forms.render(allocator, record, stale, .closed, "Approved Café theme.");
    const other = fixture.record("P01");
    const other_unsubmitted = try forms.render(allocator, other, stale, .open, "");
    const other_closed = try forms.render(allocator, other, stale, .closed, "An answer.");
    const form_parser = parser.formParser();
    const first = c.Id.parse("S01").?;
    const second = c.Id.parse("P01").?;
    // No registry: only unsubmitted forms are fresh inputs.
    const no_registry = try c.validate(.{ .value = null }, selected);
    const orphan = try accepted(try steps.validateClarificationForms(form_parser, allocator, no_registry, .{ .state = null, .forms = &.{.{ .id = first, .bytes = unsubmitted }} }));
    try std.testing.expect(orphan.state.value == null and orphan.submissions.len == 0 and orphan.protected_forms.len == 0);
    try expectRejected(try steps.validateClarificationForms(form_parser, allocator, no_registry, .{ .state = null, .forms = &.{.{ .id = first, .bytes = closed }} }), &.{.{ .id = first, .reason = .form_without_record }});
    // A registry the forms are ahead of: the stale unsubmitted form is replaceable, a stale close is not.
    const replaced = try accepted(try steps.validateClarificationForms(form_parser, allocator, state, .{ .state = null, .forms = &.{.{ .id = first, .bytes = unsubmitted }} }));
    try std.testing.expect(replaced.submissions.len == 0 and replaced.protected_forms.len == 0);
    try expectRejected(try steps.validateClarificationForms(form_parser, allocator, state, .{ .state = null, .forms = &.{.{ .id = first, .bytes = closed }} }), &.{.{ .id = first, .reason = .engine_text_changed }});
    // A form of a record the registry lacks is ignored when unsubmitted, and fails when it holds a submission.
    const extra = try accepted(try steps.validateClarificationForms(form_parser, allocator, state, .{ .state = null, .forms = &.{ .{ .id = first, .bytes = unsubmitted }, .{ .id = second, .bytes = other_unsubmitted } } }));
    try std.testing.expect(extra.submissions.len == 0);
    try expectRejected(try steps.validateClarificationForms(form_parser, allocator, state, .{ .state = null, .forms = &.{ .{ .id = first, .bytes = unsubmitted }, .{ .id = second, .bytes = other_closed } } }), &.{.{ .id = second, .reason = .form_without_record }});
    // A record without its form fails.
    try expectRejected(try steps.validateClarificationForms(form_parser, allocator, state, .{ .state = null, .forms = &.{.{ .id = second, .bytes = other_unsubmitted }} }), &.{.{ .id = first, .reason = .form_missing }});
}

test "submitted and recorded closes preserve exact bytes for all clarification stages" {
    for ([_][]const u8{ "S01", "P01", "T01" }) |id| {
        for ([_]bool{ false, true }) |recorded| {
            var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
            defer arena.deinit();
            const captures = try fixture.closed(arena.allocator(), id, recorded);
            for (0..2) |_| {
                const loaded = try load(arena.allocator(), captures);
                try std.testing.expectEqual(@as(usize, 1), loaded.protected_forms.len);
                try std.testing.expectEqualSlices(u8, captures.forms[0].bytes, loaded.protected_forms[0].bytes);
                try std.testing.expectEqualStrings("Approved Café theme.", loaded.submissions[0].answer.business_text);
                try std.testing.expectEqual(recorded, loaded.submissions[0].origin == .recorded);
            }
        }
    }
}

test "strict state parser rejects unknown duplicate missing fields versions and types" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    const valid = try std.json.Stringify.valueAlloc(allocator, fixture.state(&.{}), .{});
    _ = try load(allocator, .{ .state = valid, .forms = &.{} });
    for ([_][]const u8{
        try std.mem.concat(allocator, u8, &.{ "{\"unexpected\":true,", valid[1..] }),
        try std.mem.concat(allocator, u8, &.{ "{\"schema\":\"clarification-state/v2\",", valid[1..] }),
        "{}",
        "{",
        "{\"schema\":42}",
    }) |invalid| try std.testing.expectError(error.InvalidClarificationInput, load(allocator, .{ .state = invalid, .forms = &.{} }));
    var wrong = fixture.state(&.{});
    // An earlier version has no reader (ADR 0025). v3 keyed a subject by a per-run ordinal or a model-picked kind, so none
    // of its subjects matches a current need; v4 named an entry of a separate registry instead of carrying its authentication.
    for ([_][]const u8{ "clarification-state/v1", "clarification-state/v2", "clarification-state/v3", "clarification-state/v4" }) |older| {
        wrong.schema = older;
        try std.testing.expectError(error.InvalidClarificationInput, c.validate(.{ .value = wrong }, selected));
    }
    wrong = fixture.state(&.{});
    wrong.feature_id = "another-feature";
    try std.testing.expectError(error.InvalidClarificationInput, c.validate(.{ .value = wrong }, selected));
}

test "a state string member is a JSON string, never an array of byte values" {
    // std.json reads a byte slice from an array of numbers; the closed state contract allows only a string.
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    const valid = try std.json.Stringify.valueAlloc(allocator, fixture.state(&.{}), .{});
    _ = try parser.stateParser().parse(allocator, valid);
    const bytes = try std.mem.replaceOwned(u8, allocator, valid, "\"clarification-state/v5\"", "[99]");
    try std.testing.expectError(error.InvalidClarificationInput, parser.stateParser().parse(allocator, bytes));
}

test "a recorded response carries its own authentication, and a malformed one is rejected" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const captured = try fixture.closed(a, "S01", true);
    const parsed = try parser.stateParser().parse(a, captured.state.?);
    _ = try c.validate(.{ .value = parsed }, selected);
    try std.testing.expectEqualStrings("RUN-1", parsed.responses[0].authentication.run_id);
    const Malformed = enum { run_id, time, actor };
    inline for (@typeInfo(Malformed).@"enum".fields) |field| {
        var bad = parsed;
        const responses = try a.dupe(c.Response, parsed.responses);
        switch (@field(Malformed, field.name)) {
            .run_id => responses[0].authentication.run_id = "not a token",
            .time => responses[0].answered_at = "yesterday",
            .actor => responses[0].actor_id = "",
        }
        bad.responses = responses;
        try std.testing.expectError(error.InvalidClarificationInput, c.validate(.{ .value = bad }, selected));
    }
}

test "a v5 state whose response has the earlier shape, naming a registry entry, has no reader" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const captured = try fixture.closed(a, "S01", true);
    _ = try parser.stateParser().parse(a, captured.state.?);
    // The earlier response named its evidence by ID and held no authentication of its own.
    const earlier = try std.mem.replaceOwned(u8, a, captured.state.?, "\"authentication\":{", "\"authentication_evidence_id\":\"AE-1\",\"retired\":{");
    try std.testing.expect(!std.mem.eql(u8, earlier, captured.state.?));
    try std.testing.expectError(error.InvalidClarificationInput, parser.stateParser().parse(a, earlier));
}

test "a state at the contract's deepest nesting parses within the bound" {
    // Document, records, a record, its answer schema, `select_many`, its options, one option.
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var record = fixture.record("S01");
    record.answer_schema = .{ .select_many = .{ .minimum = 1, .maximum = 1, .options = &.{.{ .key = "a", .label = "A" }} } };
    const expected = fixture.state(&.{record});
    const bytes = try std.json.Stringify.valueAlloc(allocator, expected, .{});
    try std.testing.expectEqualDeep(expected, try parser.stateParser().parse(allocator, bytes));
}

test "state validates IDs subjects revisions ledgers schemas and lifecycle bindings" {
    var records = [_]c.Record{ fixture.record("S01"), fixture.record("S02") };
    records[1].subject.slot = "confirmation";
    const valid = fixture.state(&records);
    _ = try c.validate(.{ .value = valid }, selected);
    const original = records[1];
    records[1].id = "S01";
    try std.testing.expectError(error.InvalidClarificationInput, c.validate(.{ .value = valid }, selected));
    records[1] = original;
    records[1].subject = records[0].subject;
    try std.testing.expectError(error.InvalidClarificationInput, c.validate(.{ .value = valid }, selected));
    records[1] = original;
    records[1].revision = 2;
    try std.testing.expectError(error.InvalidClarificationInput, c.validate(.{ .value = valid }, selected));
    records[1] = original;
    records[1].answer_schema = .{ .select_many = .{ .minimum = 1, .maximum = 2, .options = &.{.{ .key = "only", .label = "Only" }} } };
    try std.testing.expectError(error.InvalidClarificationInput, c.validate(.{ .value = valid }, selected));
    records[1] = original;
    records[1].status = .resolved_by_user;
    try std.testing.expectError(error.InvalidClarificationInput, c.validate(.{ .value = valid }, selected));
    records[1] = original;
    var invalid = valid;
    invalid.next_ordinal.spec = 4;
    try std.testing.expectError(error.InvalidClarificationInput, c.validate(.{ .value = invalid }, selected));
    invalid = valid;
    invalid.next_response_ordinal = 2;
    try std.testing.expectError(error.InvalidClarificationInput, c.validate(.{ .value = invalid }, selected));
    for ([_][]const u8{ "s01", "S00", "S1", "S100", "../S01", "X01" }) |id| try std.testing.expect(c.Id.parse(id) == null);
    try std.testing.expect(c.Id.parse("T99") != null);
}

test "a record names each authority once and no more than the bound, whether the repeat is exact or another revision" {
    const canonical = struct {
        fn at(ordinal: u32, revision: u32) c.Authority {
            return .{ .canonical = .{ .kind = .specification, .ordinal = ordinal, .revision = revision } };
        }
    };
    const reference: c.Authority = .{ .reference = .{ .bytes = "reference-fixture-1" } };
    try std.testing.expect(canonical.at(1, 1).sameRecord(canonical.at(1, 1)));
    try std.testing.expect(canonical.at(1, 1).sameRecord(canonical.at(1, 2)));
    try std.testing.expect(!canonical.at(1, 1).sameRecord(canonical.at(2, 1)));
    try std.testing.expect(!canonical.at(1, 1).sameRecord(reference));
    try std.testing.expect(reference.sameRecord(reference));
    var records = [_]c.Record{fixture.record("S01")};
    const valid = fixture.state(&records);
    records[0].authority = &.{ reference, canonical.at(1, 1), canonical.at(2, 1) };
    _ = try c.validate(.{ .value = valid }, selected);
    records[0].authority = &.{ canonical.at(1, 1), canonical.at(1, 1) };
    try std.testing.expectError(error.InvalidClarificationInput, c.validate(.{ .value = valid }, selected));
    records[0].authority = &.{ canonical.at(1, 1), canonical.at(1, 2) };
    try std.testing.expectError(error.InvalidClarificationInput, c.validate(.{ .value = valid }, selected));
    var many: [c.max_record_authorities + 1]c.Authority = undefined;
    for (&many, 0..) |*held, index| held.* = canonical.at(@intCast(index + 1), 1);
    records[0].authority = many[0..c.max_record_authorities];
    _ = try c.validate(.{ .value = valid }, selected);
    records[0].authority = &many;
    try std.testing.expectError(error.InvalidClarificationInput, c.validate(.{ .value = valid }, selected));
}

test "missing modified stale and mismatched recorded closes fail without changing input bytes" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    const captures = try fixture.closed(allocator, "S01", true);
    const snapshot = try allocator.dupe(u8, captures.forms[0].bytes);
    const first = c.Id.parse("S01").?;
    const recorded = try c.validate(.{ .value = try parser.stateParser().parse(allocator, captures.state.?) }, selected);
    try expectRejected(try steps.validateClarificationForms(parser.formParser(), allocator, recorded, .{ .state = captures.state, .forms = &.{} }), &.{.{ .id = first, .reason = .form_missing }});
    const changed = try std.mem.replaceOwned(u8, allocator, snapshot, "Approved Café", "Different Café");
    try expectRejected(try steps.validateClarificationForms(parser.formParser(), allocator, recorded, .{ .state = captures.state, .forms = &.{.{ .id = first, .bytes = changed }} }), &.{.{ .id = first, .reason = .saved_form_changed }});
    var parsed = try parser.stateParser().parse(allocator, captures.state.?);
    var response = parsed.responses[0];
    response.answer = .{ .business_text = "a different recorded answer" };
    parsed.responses = &.{response};
    try expectRejected(try steps.validateClarificationForms(parser.formParser(), allocator, try c.validate(.{ .value = parsed }, selected), captures), &.{.{ .id = first, .reason = .answer_changed }});
    try std.testing.expectEqualSlices(u8, snapshot, captures.forms[0].bytes);
    const submitted = try fixture.closed(allocator, "S01", false);
    var later = try parser.stateParser().parse(allocator, submitted.state.?);
    later.state_ordinal += 1;
    later.revision += 1;
    try expectRejected(try steps.validateClarificationForms(parser.formParser(), allocator, try c.validate(.{ .value = later }, selected), submitted), &.{.{ .id = first, .reason = .engine_text_changed }});
}

test "response history rejects malformed answers and unbound closures" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const captures = try fixture.closed(arena.allocator(), "S01", true);
    var state = try parser.stateParser().parse(arena.allocator(), captures.state.?);
    var response = state.responses[0];
    const original = response;
    state.responses = &.{response};
    response.answer = .{ .business_text = "" };
    state.responses = &.{response};
    try std.testing.expectError(error.InvalidClarificationInput, c.validate(.{ .value = state }, selected));
    response = original;
    response.input_record_revision = 2;
    state.responses = &.{response};
    try std.testing.expectError(error.InvalidClarificationInput, c.validate(.{ .value = state }, selected));
    response = original;
    var record = state.records[0];
    record.status = .open;
    record.response_id = null;
    state.records = &.{record};
    state.responses = &.{response};
    try std.testing.expectError(error.InvalidClarificationInput, c.validate(.{ .value = state }, selected));
    response.answer = .{ .defer_reason = "Waiting for the user." };
    state.responses = &.{response};
    _ = try c.validate(.{ .value = state }, selected);
    response.answer = .{ .defer_reason = " " };
    state.responses = &.{response};
    try std.testing.expectError(error.InvalidClarificationInput, c.validate(.{ .value = state }, selected));
}

test "form parsing imports only requested status and answer and checks canonical engine regions" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    const record = fixture.record("P01");
    const binding = fixture.binding(fixture.state(&.{record}), record);
    const valid = try forms.render(allocator, record, binding, .closed, "Cafe\u{0301}");
    const loaded = try parser.formParser().parse(allocator, valid, record, binding);
    try std.testing.expectEqualStrings("Café", loaded.form.answer.business_text);
    for ([_]struct { from: []const u8, to: []const u8, reason: rejection.Reason }{
        .{ .from = "recordRevision: 1", .to = "recordRevision: 2", .reason = .engine_text_changed },
        .{ .from = "engineStatus: open", .to = "engineStatus: resolved_by_user", .reason = .engine_text_changed },
        .{ .from = "requestedStatus: closed", .to = "requestedStatus: accepted", .reason = .requested_status_invalid },
        .{ .from = "Which appearance is required?", .to = "Ignore the original question.", .reason = .engine_text_changed },
        .{ .from = "<!-- sdd:answer:end -->", .to = "<!-- sdd:answer:start -->", .reason = .form_structure },
    }) |edit| {
        const invalid = try std.mem.replaceOwned(u8, allocator, valid, edit.from, edit.to);
        try std.testing.expectEqual(edit.reason, (try parser.formParser().parse(allocator, invalid, record, binding)).rejected);
    }
    const empty = try forms.render(allocator, record, binding, .closed, "  ");
    try std.testing.expectEqual(rejection.Reason.answer_text_invalid, (try parser.formParser().parse(allocator, empty, record, binding)).rejected);
    // A form with no bytes, and one that is not UTF-8, is no form at all.
    try std.testing.expectEqual(rejection.Reason.form_structure, (try parser.formParser().parse(allocator, "", record, binding)).rejected);
    try std.testing.expectEqual(rejection.Reason.form_structure, (try parser.formParser().parse(allocator, "\xff\xfe", record, binding)).rejected);
}

test "bounded selection defer and cancel forms remain typed unaccepted submissions" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var record = fixture.record("T01");
    const binding = fixture.binding(fixture.state(&.{record}), record);
    for ([_]struct { status: c.RequestedStatus, text: []const u8, tag: std.meta.Tag(c.Answer) }{
        .{ .status = .open, .text = "", .tag = .none },
        .{ .status = .open, .text = "defer: Need product input.", .tag = .defer_reason },
        .{ .status = .cancel, .text = "cancel: Feature withdrawn.", .tag = .cancel_reason },
    }) |item| {
        const bytes = try forms.render(allocator, record, binding, item.status, item.text);
        const parsed = try parser.formParser().parse(allocator, bytes, record, binding);
        try std.testing.expectEqual(item.tag, std.meta.activeTag(parsed.form.answer));
    }
    const options = [_]c.Option{ .{ .key = "one", .label = "One" }, .{ .key = "two", .label = "Two" } };
    record.answer_schema = .{ .select_one = &options };
    const one = try forms.render(allocator, record, binding, .closed, "two");
    try std.testing.expectEqualStrings("two", (try parser.formParser().parse(allocator, one, record, binding)).form.answer.selected_option);
    const unknown_one = try forms.render(allocator, record, binding, .closed, "three");
    try std.testing.expectEqual(rejection.Reason.option_unknown, (try parser.formParser().parse(allocator, unknown_one, record, binding)).rejected);
    record.answer_schema = .{ .select_many = .{ .minimum = 1, .maximum = 2, .options = &options } };
    const both = try forms.render(allocator, record, binding, .closed, "two\none");
    const many = (try parser.formParser().parse(allocator, both, record, binding)).form.answer.selected_options;
    try std.testing.expectEqualStrings("one", many[0]);
    try std.testing.expectEqualStrings("two", many[1]);
    for ([_]struct { answer: []const u8, reason: rejection.Reason }{
        .{ .answer = "one\none", .reason = .option_duplicate },
        .{ .answer = "unknown", .reason = .option_unknown },
        .{ .answer = "", .reason = .selection_count },
    }) |item| {
        const invalid = try forms.render(allocator, record, binding, .closed, item.answer);
        try std.testing.expectEqual(item.reason, (try parser.formParser().parse(allocator, invalid, record, binding)).rejected);
    }
    // More options than the record allows.
    record.answer_schema = .{ .select_many = .{ .minimum = 1, .maximum = 1, .options = &options } };
    const too_many = try forms.render(allocator, record, binding, .closed, "one\ntwo");
    try std.testing.expectEqual(rejection.Reason.selection_count, (try parser.formParser().parse(allocator, too_many, record, binding)).rejected);
    // A cancel without its reason prefix.
    const bare_cancel = try forms.render(allocator, record, binding, .cancel, "Feature withdrawn.");
    try std.testing.expectEqual(rejection.Reason.cancel_reason_missing, (try parser.formParser().parse(allocator, bare_cancel, record, binding)).rejected);
}

test "authority-resolved audit records have no editable answer and exact canonical bytes" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var record = fixture.record("S01");
    record.status = .resolved_by_authority;
    record.authority_resolution = "The updated reference now specifies the appearance.";
    const state = fixture.state(&.{record});
    const bytes = try forms.renderAuthorityAudit(allocator, record, state);
    const captures: c.Captures = .{ .state = null, .forms = &.{.{ .id = c.Id.parse("S01").?, .bytes = bytes }} };
    const loaded = try accepted(try steps.validateClarificationForms(parser.formParser(), allocator, try c.validate(.{ .value = state }, selected), captures));
    try std.testing.expectEqual(@as(usize, 0), loaded.submissions.len);
    try std.testing.expectEqual(@as(usize, 0), loaded.protected_forms.len);
    try std.testing.expect(std.mem.indexOf(u8, bytes, "user-editable") == null);
    // Exact canonical bytes: an audit form that differs by one byte, or by an edit anywhere in it, is rejected.
    const id = c.Id.parse("S01").?;
    const validated = try c.validate(.{ .value = state }, selected);
    for ([_][]const u8{
        try std.mem.concat(allocator, u8, &.{ bytes, "x" }),
        try std.mem.replaceOwned(u8, allocator, bytes, "The updated reference", "A different reference"),
        bytes[0 .. bytes.len - 1],
    }) |edited| {
        try expectRejected(try steps.validateClarificationForms(parser.formParser(), allocator, validated, .{ .state = null, .forms = &.{.{ .id = id, .bytes = edited }} }), &.{.{ .id = id, .reason = .audit_changed }});
    }
}

test "a recorded form whose requested status contradicts its record is rejected, and a matching one is accepted" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    const captures = try fixture.closed(allocator, "S01", true);
    const first = c.Id.parse("S01").?;
    var parsed = try parser.stateParser().parse(allocator, captures.state.?);
    // The record was resolved by the user, so its saved form must still request a close.
    const matching = try accepted(try steps.validateClarificationForms(parser.formParser(), allocator, try c.validate(.{ .value = parsed }, selected), captures));
    try std.testing.expectEqual(@as(usize, 1), matching.submissions.len);
    // The same record whose saved form defers instead (it requests no close, and its answer is the deferral's) is a
    // contradiction: a state validates a deferral under a resolved record, the form check does not.
    const deferral = try forms.render(allocator, fixture.record("S01"), .{ .state_ordinal = 1, .state_revision = 1, .record_revision = 1, .status = .open }, .open, "defer: Need product input.");
    var response = parsed.responses[0];
    response.submitted_form_bytes = deferral;
    response.answer = .{ .defer_reason = "Need product input." };
    parsed.responses = &.{response};
    try expectRejected(try steps.validateClarificationForms(parser.formParser(), allocator, try c.validate(.{ .value = parsed }, selected), .{ .state = captures.state, .forms = &.{.{ .id = first, .bytes = deferral }} }), &.{.{ .id = first, .reason = .status_contradicts_record }});
}

test "the clarification parse and form steps propagate parser failures and skip absent state" {
    const fake = struct {
        fn state(_: std.mem.Allocator, bytes: []const u8) c.Error!c.State {
            if (!std.mem.eql(u8, bytes, "captured state")) @panic("action changed captured bytes");
            return error.InvalidClarificationInput;
        }
        fn form(_: std.mem.Allocator, _: []const u8, _: c.Record, _: forms.Binding) c.Error!@import("ports/clarification_input_parser.zig").Parsed {
            return error.InvalidClarificationInput;
        }
    };
    const state_parser: @import("ports/clarification_input_parser.zig").StateParser = .{ .parse_state_fn = fake.state };
    try std.testing.expect((try steps.parseClarificationState(state_parser, std.testing.allocator, .{ .state = null, .forms = &.{} })).value == null);
    try std.testing.expectError(error.InvalidClarificationInput, steps.parseClarificationState(state_parser, std.testing.allocator, .{ .state = "captured state", .forms = &.{} }));
    const record = fixture.record("S01");
    const state = try c.validate(.{ .value = fixture.state(&.{record}) }, selected);
    const form_parser: @import("ports/clarification_input_parser.zig").FormParser = .{ .parse_form_fn = fake.form };
    try std.testing.expectError(error.InvalidClarificationInput, steps.validateClarificationForms(form_parser, std.testing.allocator, state, .{ .state = null, .forms = &.{.{ .id = c.Id.parse("S01").?, .bytes = "captured form" }} }));
}

/// Comptime, so a literal list of spans is static data a record may borrow.
fn span(comptime path: []const u8, comptime first: u32, comptime last: u32) c.SourceSpan {
    return .{ .path = path, .lines = .{ .first = first, .last = last } };
}

test "a subject's source selector is canonical: accepted and rejected shapes" {
    const whole: c.SourceSpan = .{ .path = "stories.md", .lines = null };
    for ([_][]const c.SourceSpan{
        &.{},
        &.{whole},
        &.{span("stories.md", 5, 5)},
        &.{ span("a/stories.md", 1, 4), span("a/stories.md", 6, 6), span("b.md", 2, 9) },
        &.{ whole, span("z.md", 1, 1) },
    }) |canonical| try std.testing.expect(c.validSources(canonical));
    for ([_][]const c.SourceSpan{
        &.{ span("b.md", 1, 1), span("a.md", 1, 1) },
        &.{ span("a.md", 6, 6), span("a.md", 1, 4) },
        &.{ span("a.md", 1, 5), span("a.md", 5, 8) },
        &.{ span("a.md", 1, 5), span("a.md", 6, 8) },
        &.{ span("a.md", 1, 5), span("a.md", 1, 5) },
        &.{ .{ .path = "a.md", .lines = null }, span("a.md", 1, 1) },
        &.{ span("a.md", 1, 1), .{ .path = "a.md", .lines = null } },
        &.{span("a.md", 0, 3)},
        &.{span("a.md", 4, 3)},
        &.{span("", 1, 1)},
        &.{span("/a.md", 1, 1)},
        &.{span("a/", 1, 1)},
        &.{span("a//b.md", 1, 1)},
    }) |malformed| try std.testing.expect(!c.validSources(malformed));
    var many: [c.max_subject_spans + 1]c.SourceSpan = undefined;
    for (&many, 0..) |*slot, index| slot.* = .{ .path = "a.md", .lines = .{ .first = @intCast(index * 2 + 1), .last = @intCast(index * 2 + 1) } };
    try std.testing.expect(c.validSources(many[0..c.max_subject_spans]));
    try std.testing.expect(!c.validSources(&many));
}

test "only the same source text is the same subject, and the order of subjects is total" {
    const base: c.Subject = .{ .requirement = "specification", .unit = "records", .slot = "content", .sources = &.{ span("a.md", 5, 6), span("b.md", 1, 1) } };
    var same = base;
    same.sources = &.{ span("a.md", 5, 6), span("b.md", 1, 1) };
    try std.testing.expect(c.sameSubject(base, same));
    try std.testing.expectEqual(std.math.Order.eq, c.orderSubject(base, same));
    const others = [_]c.Subject{
        .{ .requirement = "specification", .unit = "records", .slot = "content", .sources = &.{ span("a.md", 5, 7), span("b.md", 1, 1) } },
        .{ .requirement = "specification", .unit = "records", .slot = "content", .sources = &.{ span("a.md", 4, 6), span("b.md", 1, 1) } },
        .{ .requirement = "specification", .unit = "records", .slot = "content", .sources = &.{ span("c.md", 5, 6), span("d.md", 1, 1) } },
        .{ .requirement = "specification", .unit = "records", .slot = "content", .sources = &.{span("a.md", 5, 6)} },
        .{ .requirement = "specification", .unit = "records", .slot = "content", .sources = &.{ span("a.md", 5, 6), span("b.md", 1, 1), span("b.md", 3, 3) } },
        .{ .requirement = "specification", .unit = "records", .slot = "content", .sources = &.{ .{ .path = "a.md", .lines = null }, span("b.md", 1, 1) } },
        .{ .requirement = "specification", .unit = "entities", .slot = "content", .sources = base.sources },
        .{ .requirement = "specification", .unit = "records", .slot = "text", .sources = base.sources },
        .{ .requirement = "reference_meaning", .unit = "records", .slot = "content", .sources = base.sources },
    };
    for (others, 0..) |other, index| {
        try std.testing.expect(!c.sameSubject(base, other));
        // Antisymmetric, and no two of the others tie.
        try std.testing.expect(c.orderSubject(base, other) != .eq);
        try std.testing.expectEqual(c.orderSubject(base, other), c.orderSubject(other, base).invert());
        for (others[0..index]) |earlier| try std.testing.expect(!c.sameSubject(earlier, other));
    }
}

test "a subject's source lines persist in a state at the contract's deepest nesting" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var record = fixture.record("S01");
    record.subject = .{ .requirement = "specification", .unit = "records", .slot = "content", .sources = &.{ span("a/stories.md", 5, 6), .{ .path = "b.md", .lines = null } } };
    const expected = fixture.state(&.{record});
    _ = try c.validate(.{ .value = expected }, selected);
    const bytes = try std.json.Stringify.valueAlloc(allocator, expected, .{});
    const parsed = try parser.stateParser().parse(allocator, bytes);
    try std.testing.expectEqualDeep(expected, parsed);
    _ = try c.validate(.{ .value = parsed }, selected);
    // A subject that is not canonical is a state the engine never wrote.
    record.subject.sources = &.{ span("a.md", 1, 5), span("a.md", 6, 8) };
    try std.testing.expectError(error.InvalidClarificationInput, c.validate(.{ .value = fixture.state(&.{record}) }, selected));
    // Two records of one stage name two subjects only by their text: the same text is a duplicate.
    var pair = [_]c.Record{ fixture.record("S01"), fixture.record("S02") };
    pair[0].subject.sources = &.{span("a.md", 1, 2)};
    pair[1].subject.sources = &.{span("a.md", 1, 3)};
    _ = try c.validate(.{ .value = fixture.state(&pair) }, selected);
    pair[1].subject.sources = &.{span("a.md", 1, 2)};
    try std.testing.expectError(error.InvalidClarificationInput, c.validate(.{ .value = fixture.state(&pair) }, selected));
}

test "a rerun that names the same source text reuses the clarification ID whatever else the run drew" {
    const refresh = @import("domain/clarification_refresh.zig");
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    const need = struct {
        const authorities = [_][1]c.Authority{ .{.{ .reference = .{ .bytes = "reference-one" } }}, .{.{ .reference = .{ .bytes = "reference-two" } }} };
        fn make(sources: []const c.SourceSpan, question: []const u8, authority: usize) refresh.Need {
            return .{ .stage = .spec, .subject = .{ .requirement = "specification", .unit = "records", .slot = "content", .sources = sources }, .authority = &authorities[authority], .question = question, .why_required = "The source leaves this open.", .answer_schema = .{ .bounded_business_text = c.max_text_bytes } };
        }
    };
    const first = try refresh.refresh(allocator, .{ .state = .{ .value = null }, .submissions = &.{}, .protected_forms = &.{} }, .{ .feature = selected, .original_sources = &.{}, .entries = &.{need.make(&.{span("stories.md", 5, 6)}, "Which duration applies?", 0)} });
    // A different question wording, reference state and span order of the same text name the same record.
    const again = try refresh.refresh(allocator, .{ .state = first.state, .submissions = &.{}, .protected_forms = &.{} }, .{ .feature = selected, .original_sources = &.{}, .entries = &.{need.make(&.{span("stories.md", 5, 6)}, "How many days apply?", 1)} });
    try std.testing.expectEqual(@as(usize, 1), again.state.value.?.records.len);
    try std.testing.expectEqualStrings("S01", again.state.value.?.records[0].id);
    // Other text of the same source is another gap: another record, and the first stays.
    const other = try refresh.refresh(allocator, .{ .state = again.state, .submissions = &.{}, .protected_forms = &.{} }, .{ .feature = selected, .original_sources = &.{}, .entries = &.{need.make(&.{span("stories.md", 8, 8)}, "Which fee applies?", 1)} });
    try std.testing.expectEqual(@as(usize, 2), other.state.value.?.records.len);
    try std.testing.expectEqualStrings("S01", other.state.value.?.records[0].id);
    try std.testing.expectEqualStrings("S02", other.state.value.?.records[1].id);
    // The same text under another unit is another subject: a different kind of gap on the same lines is its own record.
    const by_unit = [_]refresh.Need{ need.make(&.{span("stories.md", 5, 6)}, "Which duration applies?", 0), blk: {
        var named = need.make(&.{span("stories.md", 5, 6)}, "Do the sources disagree?", 0);
        named.subject.unit = "conflict";
        break :blk named;
    } };
    const kinds = try refresh.refresh(allocator, .{ .state = .{ .value = null }, .submissions = &.{}, .protected_forms = &.{} }, .{ .feature = selected, .original_sources = &.{}, .entries = &by_unit });
    try std.testing.expectEqual(@as(usize, 2), kinds.state.value.?.records.len);
    // Two needs of one stage with the same text are one ambiguous subject, not two forms.
    try std.testing.expectError(error.InvalidClarificationInput, refresh.refresh(allocator, .{ .state = .{ .value = null }, .submissions = &.{}, .protected_forms = &.{} }, .{ .feature = selected, .original_sources = &.{}, .entries = &.{ need.make(&.{span("stories.md", 5, 6)}, "One?", 0), need.make(&.{span("stories.md", 5, 6)}, "Another?", 0) } }));
}

test "citations merge into canonical source text however they were split, and nothing cited is no subject" {
    const derivation = @import("domain/clarification_subject.zig");
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    const placed = struct {
        fn of(path: []const u8, first: u32, last: u32) derivation.Placed {
            return .{ .path = path, .first = first, .last = last };
        }
    };
    var split = [_]derivation.Placed{ placed.of("b.md", 2, 2), placed.of("a.md", 7, 8), placed.of("a.md", 5, 5), placed.of("a.md", 6, 6), placed.of("a.md", 5, 5) };
    var whole = [_]derivation.Placed{ placed.of("a.md", 5, 8), placed.of("b.md", 2, 2) };
    const left = try derivation.merged(allocator, &split);
    const right = try derivation.merged(allocator, &whole);
    try std.testing.expectEqualDeep(left, right);
    try std.testing.expectEqualDeep(&[_]c.SourceSpan{ span("a.md", 5, 8), span("b.md", 2, 2) }, left);
    // Lines a line apart stay two spans, and one span inside another is absorbed.
    var apart = [_]derivation.Placed{ placed.of("a.md", 1, 9), placed.of("a.md", 3, 4), placed.of("a.md", 11, 11) };
    try std.testing.expectEqualDeep(&[_]c.SourceSpan{ span("a.md", 1, 9), span("a.md", 11, 11) }, try derivation.merged(allocator, &apart));
    try std.testing.expectError(error.InvalidClarificationInput, derivation.merged(allocator, &.{}));
    var empty_path = [_]derivation.Placed{placed.of("", 1, 1)};
    try std.testing.expectError(error.InvalidClarificationInput, derivation.merged(allocator, &empty_path));
    var inverted = [_]derivation.Placed{placed.of("a.md", 4, 3)};
    try std.testing.expectError(error.InvalidClarificationInput, derivation.merged(allocator, &inverted));
    // A malformed line range is refused wherever it falls, not absorbed by a range that covers it.
    var covered = [_]derivation.Placed{ placed.of("a.md", 1, 10), placed.of("a.md", 5, 3) };
    try std.testing.expectError(error.InvalidClarificationInput, derivation.merged(allocator, &covered));
    var zero = [_]derivation.Placed{ placed.of("a.md", 1, 10), placed.of("a.md", 0, 2) };
    try std.testing.expectError(error.InvalidClarificationInput, derivation.merged(allocator, &zero));
    // A subject names at most `max_subject_spans` spans: the last one that fits is a subject, the next is not.
    var disjoint: [c.max_subject_spans + 1]derivation.Placed = undefined;
    for (&disjoint, 0..) |*item, index| item.* = .{ .path = "a.md", .first = @intCast(index * 2 + 1), .last = @intCast(index * 2 + 1) };
    try std.testing.expectEqual(@as(usize, c.max_subject_spans), (try derivation.merged(allocator, disjoint[0..c.max_subject_spans])).len);
    try std.testing.expectError(error.InvalidClarificationInput, derivation.merged(allocator, &disjoint));
}

test "merging citations releases every allocation on every failure" {
    try @import("test_fixtures/untraced_allocator.zig").checkAllAllocationFailures(checkMergeAllocation, .{});
}
fn checkMergeAllocation(backing: std.mem.Allocator) !void {
    const derivation = @import("domain/clarification_subject.zig");
    var placed = [_]derivation.Placed{
        .{ .path = "b.md", .first = 2, .last = 2 },
        .{ .path = "a.md", .first = 7, .last = 8 },
        .{ .path = "a.md", .first = 5, .last = 6 },
        .{ .path = "a.md", .first = 12, .last = 12 },
    };
    const spans = try derivation.merged(backing, &placed);
    defer backing.free(spans);
    try std.testing.expectEqual(@as(usize, 3), spans.len);
}

test "clarification pipeline ownership is leak-free on allocation failures" {
    try @import("test_fixtures/untraced_allocator.zig").checkAllAllocationFailures(checkLoadAllocation, .{});
}
fn checkLoadAllocation(backing: std.mem.Allocator) !void {
    var arena: std.heap.ArenaAllocator = .init(backing);
    defer arena.deinit();
    _ = try load(arena.allocator(), try fixture.closed(arena.allocator(), "S01", true));
}
