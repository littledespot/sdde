//! The Plan E2E case: a project built from a published specification, and the one workflow that plans it. The project is
//! built as a Spec case's is (the configuration, directories and copied files), and the feature directory it holds is
//! the specification and forms a Spec run published. A Plan case names no reference, no rubric and no answer.
const std = @import("std");
const evaluator = @import("../contracts.zig");
const c = @import("contracts.zig");

pub const schema = "plan-e2e-case/v1";
/// The workflow a Plan case runs, which a case names so that its project installs exactly that definition.
pub const workflow_id = "plan-generation";

pub const Case = struct {
    schema: []const u8,
    id: []const u8,
    workflow_id: []const u8,
    feature: []const u8,
    config: []const u8,
    directories: []const []const u8,
    files: []const c.Copy,
};

pub fn parse(allocator: std.mem.Allocator, bytes: []const u8) !Case {
    const value = try evaluator.decode(Case, allocator, bytes);
    if (!std.mem.eql(u8, value.schema, schema) or value.id.len == 0 or value.id.len > 128 or
        !std.mem.eql(u8, value.workflow_id, workflow_id) or
        value.files.len == 0 or value.files.len > 128 or value.directories.len > 32) return error.InvalidE2ECase;
    try evaluator.path(value.feature);
    try c.validateFixture(value.config, value.directories, value.files);
    return value;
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
    }
}

test "a Plan case that names another schema or workflow, an unknown field or an unsafe project is rejected" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const base = try std.Io.Dir.cwd().readFileAlloc(testing.io, stored[1], a, .limited(64 * 1024));
    _ = try parse(a, base);
    for ([_][2][]const u8{
        .{ "plan-e2e-case/v1", "spec-e2e-case/v6" },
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
