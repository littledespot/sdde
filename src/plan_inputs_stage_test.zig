const std = @import("std");
const pipeline = @import("domain/pipeline.zig");
const feature = @import("domain/feature_directory.zig");
const artifacts = @import("domain/workflow_artifact_registry.zig");
const clarification = @import("domain/clarification_inputs.zig");
const roots = @import("domain/bootstrap_root_registry.zig");
const invocation_types = @import("domain/plan_invocation.zig");
const plan_inputs = @import("domain/plan_inputs.zig");
const feature_port = @import("ports/feature_directory_inspector.zig");
const input_port = @import("ports/feature_input_source.zig");
const fixtures = @import("test_fixtures/plan_inputs.zig");
const stage = @import("actions/plan/prepare_plan_inputs.zig");

// ADR 0031: the absorbed steps are tested as functions in their owners' test files; this file tests the stage edge. It
// fakes every port and checks the step each failure names, the checkpoints between steps, that the stage hands the gate
// action what it read, with the edge values written, so the gate refuses what can't be planned from after the feature
// log activates (ADR 0050 Decision 7), and allocation failure in each step.

const step_count = @typeInfo(stage.Step).@"enum".fields.len;
const default_invocation: invocation_types.Invocation = .{ .raw_feature = "Chosen/Café" };
const port_steps = [_]stage.Step{ .inspect_feature, .capture_specification, .capture_clarifications };
const spec_form: clarification.FormCapture = .{ .id = .{ .stage = .spec, .ordinal = 1 }, .bytes = fixtures.closed_form };

var capability_storage: u8 = 0;
fn featureCapability() *const roots.FeatureDirectoryReadCapability {
    return @ptrCast(&capability_storage);
}
fn inputCapability() *const roots.FeatureInputReadCapability {
    return @ptrCast(&capability_storage);
}

/// Fake ports. `fail` names the one port step that returns its port's error. `specification` is what the feature
/// published; the forms are what it holds of the specification's questions. Each read is copied, as an adapter's is.
const Fake = struct {
    fail: ?stage.Step = null,
    specification: ?[]const u8 = fixtures.specification,
    state: ?[]const u8 = "opaque state",
    forms: []const clarification.FormCapture = &.{spec_form},
    ran: [step_count]usize = @splat(0),

    fn action(self: *Fake) stage.Action {
        return .{
            .normalizer = .{ .normalize_fn = @import("unicode_normalization").nfc },
            .feature_roots = .{ .specs = "requirements/current", .archive = "requirements/current/archive" },
            .artifact_roots = .{ .specs = "requirements/current", .archive = "requirements/current/archive", .workflows = "engine/flows" },
            .feature_inspector = .{ .context = self, .capability = featureCapability(), .inspect_fn = inspectFeature },
            .specification_source = .{ .context = self, .capability = inputCapability(), .capture_fn = captureSpecification },
            .input_source = .{ .context = self, .capability = inputCapability(), .capture_fn = captureClarifications },
        };
    }

    fn mark(self: *Fake, step: stage.Step) bool {
        self.ran[@intFromEnum(step)] += 1;
        return self.fail == step;
    }

    fn inspectFeature(context: *anyopaque, _: *const roots.FeatureDirectoryReadCapability, _: std.mem.Allocator, selector: feature.Selector) feature_port.Error!feature.Directory {
        const self: *Fake = @ptrCast(@alignCast(context));
        if (self.mark(.inspect_feature)) return error.FeatureDirectoryUnavailable;
        return .{ .selector = selector, .root_observation = .absent, .observation = .absent };
    }
    fn captureSpecification(context: *anyopaque, _: *const roots.FeatureInputReadCapability, allocator: std.mem.Allocator, _: feature.Directory, _: artifacts.FeaturePaths) input_port.Error!?[]const u8 {
        const self: *Fake = @ptrCast(@alignCast(context));
        if (self.mark(.capture_specification)) return error.FeatureInputUnavailable;
        return if (self.specification) |bytes| try allocator.dupe(u8, bytes) else null;
    }
    fn captureClarifications(context: *anyopaque, _: *const roots.FeatureInputReadCapability, allocator: std.mem.Allocator, _: feature.Directory, _: artifacts.FeaturePaths) input_port.Error!clarification.Captures {
        const self: *Fake = @ptrCast(@alignCast(context));
        if (self.mark(.capture_clarifications)) return error.FeatureInputUnavailable;
        return .{ .state = if (self.state) |bytes| try allocator.dupe(u8, bytes) else null, .forms = self.forms };
    }
};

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

test "the stage runs its port steps once each and returns the specification's inputs with the edge values" {
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    var fake: Fake = .{};
    var diagnostic: stage.Diagnostic = .{};
    const outputs = try fake.action().execute(scratch.allocator(), .{}, &diagnostic, default_invocation);
    try std.testing.expectEqual(@as(?stage.Step, null), diagnostic.step);
    try std.testing.expectEqualStrings("Chosen/Café", outputs.feature.selector.feature_id.bytes);
    try std.testing.expectEqualStrings("Chosen/Café", outputs.paths.feature.feature_id.bytes);
    // The clarification inputs are kept as read, for the output writer's recheck.
    try std.testing.expectEqualStrings("opaque state", outputs.captures.state.?);
    try std.testing.expectEqual(@as(usize, 1), outputs.captures.forms.len);
    // The stage judges nothing: it hands the gate `spec.md` as read, and the gate finds the inputs a plan is made from.
    try std.testing.expectEqualStrings(fake.specification.?, outputs.specification.?);
    const ready = (try gated(scratch.allocator(), outputs)).ready;
    try std.testing.expectEqual(@as(usize, 1), ready.forms.len);
    try std.testing.expectEqualStrings("S01", ready.forms[0].id);
    for (port_steps) |step| try std.testing.expectEqual(@as(usize, 1), fake.ran[@intFromEnum(step)]);
}

/// The gate action run on what the stage read, as the YAML runs it after the feature log activates.
fn gated(allocator: std.mem.Allocator, outputs: stage.Outputs) !plan_inputs.Result {
    return (@import("actions/plan/gate_plan_inputs.zig").Action{}).execute(allocator, outputs.specification, outputs.captures);
}

fn expectRejects(fake: *Fake, expected: plan_inputs.Rejection) !void {
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    var diagnostic: stage.Diagnostic = .{};
    const outputs = try fake.action().execute(scratch.allocator(), .{}, &diagnostic, default_invocation);
    // The stage runs to its end on inputs that can't be planned from, writing every edge value; the gate refuses them.
    try std.testing.expectEqual(@as(?stage.Step, null), diagnostic.step);
    try std.testing.expectEqualStrings("Chosen/Café", outputs.paths.feature.feature_id.bytes);
    try std.testing.expectEqual(fake.forms.len, outputs.captures.forms.len);
    for (port_steps) |step| try std.testing.expectEqual(@as(usize, 1), fake.ran[@intFromEnum(step)]);
    try std.testing.expectEqual(expected, (try gated(scratch.allocator(), outputs)).rejected);
}

test "a specification that can't be planned from passes the stage, which writes every edge value, and the gate refuses it" {
    var missing: Fake = .{ .specification = null };
    try expectRejects(&missing, .specification_missing);
    var unparsed: Fake = .{ .specification = "not a specification" };
    try expectRejects(&unparsed, .specification_invalid);
    var texts: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer texts.deinit();
    var open_form: clarification.FormCapture = spec_form;
    open_form.bytes = try std.mem.replaceOwned(u8, texts.allocator(), fixtures.closed_form, "requestedStatus: closed", "requestedStatus: open");
    var open: Fake = .{ .forms = &.{open_form} };
    try expectRejects(&open, .clarification_open);
    var unreadable: Fake = .{ .forms = &.{.{ .id = spec_form.id, .bytes = "not a form" }} };
    try expectRejects(&unreadable, .clarification_unreadable);
}

// The gate's own rule, tested here and not in the gate's file because the incomplete renderer needs the reference fixtures, which
// the architecture tests' module doesn't carry.
test "the gate rejects the incomplete specification a paused Spec run publishes, with or without an answer beside it" {
    var texts: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer texts.deinit();
    const a = texts.allocator();
    // The incomplete renderer's own view, which is what Spec leaves in place while a question is open and until it runs again.
    const paused = try @import("specification_generation_test.zig").pausedSpecification(a, "The borrower receives a renewal receipt.");
    try std.testing.expect(std.mem.indexOf(u8, paused, "**Status: Incomplete") != null);
    const open_form: clarification.FormCapture = .{ .id = spec_form.id, .bytes = try std.mem.replaceOwned(u8, a, fixtures.closed_form, "requestedStatus: closed", "requestedStatus: open") };
    // `spec_form` is a closed form, as when the user has answered and Spec has not yet run again to accept the answer.
    const beside = [_][]const clarification.FormCapture{ &.{}, &.{open_form}, &.{spec_form} };
    for (beside) |forms| {
        const result = try plan_inputs.gate(a, paused, .{ .state = null, .forms = forms });
        try std.testing.expectEqual(plan_inputs.Rejection.specification_invalid, result.rejected);
    }
}

test "a form of a plan's own questions blocks nothing and is not read" {
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    var fake: Fake = .{ .forms = &.{.{ .id = .{ .stage = .plan, .ordinal = 1 }, .bytes = "requestedStatus: open" }} };
    var diagnostic: stage.Diagnostic = .{};
    const outputs = try fake.action().execute(scratch.allocator(), .{}, &diagnostic, default_invocation);
    try std.testing.expectEqual(@as(usize, 0), (try gated(scratch.allocator(), outputs)).ready.forms.len);
}

fn expectStops(action: stage.Action, invocation: invocation_types.Invocation, step: stage.Step, expected: stage.Error) !void {
    var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer scratch.deinit();
    var diagnostic: stage.Diagnostic = .{};
    try std.testing.expectError(expected, action.execute(scratch.allocator(), .{}, &diagnostic, invocation));
    try std.testing.expectEqual(@as(?stage.Step, step), diagnostic.step);
}

const bad_utf8 = "\xed\xa0\x80";

test "a failure in each internal step names that step and propagates the step's own error" {
    var fake: Fake = .{};
    try expectStops(fake.action(), .{ .raw_feature = bad_utf8 }, .normalize_feature, error.InvalidUtf8);
    var unrooted = fake.action();
    unrooted.feature_roots = null;
    try expectStops(unrooted, default_invocation, .validate_feature, error.InvalidFeatureDirectory);
    try expectStops(fake.action(), .{ .raw_feature = "../outside" }, .validate_feature, error.InvalidFeatureDirectory);
    var inspect_feature: Fake = .{ .fail = .inspect_feature };
    try expectStops(inspect_feature.action(), default_invocation, .inspect_feature, error.FeatureDirectoryUnavailable);
    var without_artifact_roots = fake.action();
    without_artifact_roots.artifact_roots = null;
    try expectStops(without_artifact_roots, default_invocation, .resolve_paths, error.InvalidFeatureArtifactPath);
    var capture_specification: Fake = .{ .fail = .capture_specification };
    try expectStops(capture_specification.action(), default_invocation, .capture_specification, error.FeatureInputUnavailable);
    var capture_clarifications: Fake = .{ .fail = .capture_clarifications };
    try expectStops(capture_clarifications.action(), default_invocation, .capture_clarifications, error.FeatureInputUnavailable);
    // A port with no capability granted can't read.
    var ungranted = fake.action();
    ungranted.specification_source.capability = null;
    try expectStops(ungranted, default_invocation, .capture_specification, error.FeatureInputUnavailable);
}

test "cancellation is checked between every pair of internal steps and stops before the next" {
    var checkpoint: usize = 1;
    while (checkpoint < step_count) : (checkpoint += 1) {
        var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer scratch.deinit();
        var fake: Fake = .{};
        var countdown: Countdown = .{ .cancel_at = checkpoint };
        var diagnostic: stage.Diagnostic = .{};
        try std.testing.expectError(error.Cancelled, fake.action().execute(scratch.allocator(), countdown.runtime(), &diagnostic, default_invocation));
        try std.testing.expectEqual(@as(?stage.Step, @enumFromInt(checkpoint)), diagnostic.step);
        try std.testing.expectEqual(checkpoint, countdown.checks);
        // Each port step before the checkpoint ran once and none after it ran.
        for (port_steps) |step| try std.testing.expectEqual(@as(usize, if (@intFromEnum(step) < checkpoint) 1 else 0), fake.ran[@intFromEnum(step)]);
    }
}

test "an allocation failure in the scratch space names the failing step and propagates out-of-memory" {
    var seen = [_]bool{false} ** step_count;
    var fail_index: usize = 0;
    while (true) : (fail_index += 1) {
        var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer scratch.deinit();
        var failing: std.testing.FailingAllocator = .init(scratch.allocator(), .{ .fail_index = fail_index });
        var fake: Fake = .{};
        var diagnostic: stage.Diagnostic = .{};
        if (fake.action().execute(failing.allocator(), .{}, &diagnostic, default_invocation)) |_| {
            break;
        } else |err| {
            try std.testing.expectEqual(error.OutOfMemory, err);
            seen[@intFromEnum(diagnostic.step.?)] = true;
        }
    }
    // Every step that allocates from the scratch space was the failing one at some index.
    for ([_]stage.Step{ .normalize_feature, .validate_feature, .resolve_paths, .capture_specification, .capture_clarifications }) |step| try std.testing.expect(seen[@intFromEnum(step)]);
}
