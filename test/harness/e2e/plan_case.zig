//! The Plan E2E case: a project built from a published specification, and the one workflow that plans it. The project is
//! built as a Spec case's is (the configuration, directories and copied files), and the feature directory it holds is
//! the specification and forms a Spec run published. A Plan case names no reference and no answer. It names the evaluation
//! case its plan is judged under, whose sources are files the project is built from.
const std = @import("std");
const evaluator = @import("../contracts.zig");
const c = @import("contracts.zig");
const fixture = @import("fixture.zig");

pub const schema = "plan-e2e-case/v2";
/// The workflow a Plan case runs, which a case names so that its project installs exactly that definition.
pub const workflow_id = "plan-generation";

pub const Case = struct {
    schema: []const u8,
    id: []const u8,
    workflow_id: []const u8,
    feature: []const u8,
    config: []const u8,
    evaluation_case: []const u8,
    directories: []const []const u8,
    files: []const c.Copy,
};

pub fn parse(allocator: std.mem.Allocator, bytes: []const u8) !Case {
    const value = try evaluator.decode(Case, allocator, bytes);
    if (!std.mem.eql(u8, value.schema, schema) or value.id.len == 0 or value.id.len > 128 or
        !std.mem.eql(u8, value.workflow_id, workflow_id) or
        value.files.len == 0 or value.files.len > 128 or value.directories.len > 32) return error.InvalidE2ECase;
    try evaluator.path(value.feature);
    try evaluator.path(value.evaluation_case);
    try c.validateFixture(value.config, value.directories, value.files);
    return value;
}

/// The feature's own inputs, which the engine reads from its directory: its published specification and its answered questions.
fn isFeatureInput(feature: []const u8, destination: []const u8) bool {
    const parent = std.fs.path.dirname(destination) orelse return false;
    if (std.mem.eql(u8, std.fs.path.basename(destination), "spec.md")) return std.mem.eql(u8, std.fs.path.basename(parent), feature);
    const grandparent = std.fs.path.dirname(parent) orelse return false;
    return std.mem.eql(u8, std.fs.path.basename(parent), "clarify") and std.mem.eql(u8, std.fs.path.basename(grandparent), feature);
}

/// The judge reads what the engine read: every file of the feature's own inputs that the project is built from is one of the
/// evaluation case's sources, and the project holds the feature's specification. A source the project doesn't hold is
/// already rejected when the evaluation is captured.
pub fn validateEvaluation(selected: Case, evaluation: fixture.Evaluation) error{EvaluationSourceMismatch}!void {
    var specification = false;
    for (selected.files) |file| {
        if (!isFeatureInput(selected.feature, file.destination)) continue;
        specification = specification or std.mem.eql(u8, std.fs.path.basename(file.destination), "spec.md");
        const named = for (evaluation.case.sources) |source| {
            if (std.mem.eql(u8, source.path, file.source)) break true;
        } else false;
        if (!named) return error.EvaluationSourceMismatch;
    }
    if (!specification) return error.EvaluationSourceMismatch;
}

const testing = std.testing;

/// The stored cases, one for each Spec development case.
pub const stored = [_][]const u8{
    "test/e2e/wf-001-hello-world/node-vitest/plan.case.json",
    "test/e2e/wf-002-loan-renewal/plan.case.json",
    "test/e2e/wf-003-loan-renewal-conflict/plan.case.json",
};

test "every stored Plan case parses, installs its own workflow and starts from a published specification" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for (stored) |path| {
        const bytes = try std.Io.Dir.cwd().readFileAlloc(testing.io, path, a, .limited(64 * 1024));
        const parsed = try parse(a, bytes);
        var installs_workflow = false;
        var holds_specification = false;
        for (parsed.files) |file| {
            installs_workflow = installs_workflow or std.mem.eql(u8, file.destination, ".sddtoolkit/workflows/plan.workflow.yaml");
            holds_specification = holds_specification or (std.mem.endsWith(u8, file.destination, "/spec.md") and std.mem.indexOf(u8, file.destination, parsed.feature) != null);
            // Every file a case copies exists, so a run never starts on a case that can't build its project.
            _ = try std.Io.Dir.cwd().readFileAlloc(testing.io, file.source, a, .limited(1024 * 1024));
        }
        try testing.expect(installs_workflow and holds_specification);
        // The case is judged under an evaluation case that carries a threshold, and every source it names is a file the
        // project is built from, so the judge reads what the engine read.
        const project = try fixture.captureProject(testing.io, a, .cwd(), parsed.config, parsed.directories, parsed.files);
        const evaluation = try fixture.captureEvaluation(testing.io, a, .cwd(), parsed.evaluation_case, project.files);
        try testing.expectEqualStrings(parsed.id, evaluation.case.id);
        try testing.expect(evaluation.rubric.pass_threshold_percent != null);
        try testing.expect(evaluation.case.grading_qualification == null);
        try validateEvaluation(parsed, evaluation);
    }
}

/// The stored cases whose project a calibration panel is made for, as indexes into `stored`: the two development cases. The
/// conflict case is judged under its own question and has no panel. A panel sits beside its case as `plan.panel.json`.
const paneled = [_]usize{ 0, 1 };

fn readStored(a: std.mem.Allocator, path: []const u8) ![]const u8 {
    return std.Io.Dir.cwd().readFileAlloc(testing.io, path, a, .limited(1024 * 1024));
}

test "each stored Plan calibration panel is closed and bound to its rubric, its sources and its specimens" {
    const qualification = @import("../grader_qualification.zig");
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for (paneled) |index| {
        const parsed = try parse(a, try readStored(a, stored[index]));
        const project = try fixture.captureProject(testing.io, a, .cwd(), parsed.config, parsed.directories, parsed.files);
        const evaluation = try fixture.captureEvaluation(testing.io, a, .cwd(), parsed.evaluation_case, project.files);
        const panel = try qualification.parsePanel(a, try readStored(a, try std.fs.path.join(a, &.{ std.fs.path.dirname(stored[index]).?, "plan.panel.json" })));
        // The panel is for this case's evaluation, and a changed rubric or source leaves it stale.
        try testing.expectEqualStrings(evaluation.case.id, panel.case_id);
        try testing.expectEqualStrings(try qualification.sha256(a, evaluation.rubric_bytes), panel.rubric_sha256);
        try testing.expectEqual(evaluation.sources.len, panel.sources.len);
        for (evaluation.sources, panel.sources) |source, bound| {
            try testing.expectEqualStrings(source.id, bound.id);
            try testing.expectEqualStrings(try qualification.sha256(a, source.text), bound.sha256);
        }
        // Each specimen is the plan of this case's specification, with the bytes the panel names: a specimen edited after its
        // label was set is stale, never relabelled to match what a judge scored. It carries the case's own title and, for
        // every covered record, the record exactly as the engine prints it under its heading, so a planted defect is in the
        // model's text and never in text the engine owns.
        const plan = @import("../../../src/domain/plan.zig");
        const markdown = @import("../../../src/domain/specification_markdown.zig");
        const input = for (evaluation.sources) |source| {
            if (std.mem.eql(u8, source.id, "input-specification")) break source.text;
        } else return error.InputSpecificationMissing;
        const title_prefix = "# Feature Specification: ";
        const first_line = input[0..std.mem.indexOfScalar(u8, input, '\n').?];
        try testing.expect(std.mem.startsWith(u8, first_line, title_prefix));
        const heading = try std.fmt.allocPrint(a, "# Implementation Plan: {s}\n", .{first_line[title_prefix.len..]});
        const document = try markdown.parse(a, input);
        for (panel.specimens) |specimen| {
            const bytes = try readStored(a, specimen.path);
            try testing.expectEqualStrings(try qualification.sha256(a, bytes), specimen.sha256);
            try testing.expect(std.mem.startsWith(u8, bytes, heading));
            for (document.records) |record| {
                if (!plan.covers(std.meta.activeTag(record.content))) continue;
                var printed: std.Io.Writer.Allocating = .init(a);
                try printed.writer.writeAll("### ");
                try markdown.identity(&printed.writer, record.id.?);
                try printed.writer.writeAll("\n\n");
                try markdown.recordBlock(&printed.writer, record);
                try testing.expect(std.mem.indexOf(u8, bytes, printed.written()) != null);
            }
        }
    }
}

test "an evaluation case that leaves out a feature input the engine reads is rejected" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // The conflict case has a specification and an answered question, each of which the judge must read.
    const selected = try parse(a, try std.Io.Dir.cwd().readFileAlloc(testing.io, stored[2], a, .limited(64 * 1024)));
    const project = try fixture.captureProject(testing.io, a, .cwd(), selected.config, selected.directories, selected.files);
    const evaluation = try fixture.captureEvaluation(testing.io, a, .cwd(), selected.evaluation_case, project.files);
    try validateEvaluation(selected, evaluation);
    for (0..2) |dropped| {
        var narrowed = evaluation;
        const kept = try a.alloc(evaluator.Source, evaluation.case.sources.len - 1);
        for (evaluation.case.sources, 0..) |source, index| {
            if (index != dropped) kept[index - @intFromBool(index > dropped)] = source;
        }
        narrowed.case.sources = kept;
        try testing.expectError(error.EvaluationSourceMismatch, validateEvaluation(selected, narrowed));
    }
}

test "a Plan case that names another schema or workflow, an unknown field or an unsafe project is rejected" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const base = try std.Io.Dir.cwd().readFileAlloc(testing.io, stored[1], a, .limited(64 * 1024));
    _ = try parse(a, base);
    for ([_][2][]const u8{
        .{ "plan-e2e-case/v2", "spec-e2e-case/v6" },
        .{ "\"evaluation_case\": ", "\"evaluation_case_x\": " },
        .{ "\"workflow_id\": \"plan-generation\"", "\"workflow_id\": \"spec-generation\"" },
        .{ "\"feature\": ", "\"reference\": \"x\", \"feature\": " },
        // A copied file may not shadow the configuration, nor land inside another copied file.
        .{ "\"destination\": \".sddtoolkit/workflows/plan.workflow.yaml\"", "\"destination\": \".sddtoolkit.json\"" },
        .{ "\"destination\": \".sddtoolkit/workflows/plan.workflow.yaml\"", "\"destination\": \".sddtoolkit/principles/core.md/inside\"" },
    }) |change| {
        const changed = try std.mem.replaceOwned(u8, a, base, change[0], change[1]);
        try testing.expect(!std.mem.eql(u8, changed, base));
        // A decode failure and a rule of the contract are both rejections.
        try testing.expect(if (parse(a, changed)) |_| false else |_| true);
    }
}
