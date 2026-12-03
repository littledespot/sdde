const std = @import("std");
const contracts = @import("contracts.zig");
const files = @import("../files.zig");
const directories = @import("../../../src/adapters/filesystem/directory_access.zig");
const relative = @import("../../../src/domain/relative_directory_path.zig");
const evaluator = @import("../contracts.zig");
pub const CapturedFile = struct { mapping: contracts.Copy, bytes: []const u8 };
pub const Evaluation = struct {
    case_source: []const u8,
    case_bytes: []const u8,
    case: evaluator.Case,
    rubric_bytes: []const u8,
    rubric: evaluator.Rubric,
    sources: []const evaluator.Document,
};
pub const Capture = struct {
    config_source: []const u8,
    config: []const u8,
    directories: []const []const u8,
    files: []const CapturedFile,
    evaluation: Evaluation,
};

/// The project a case builds, as its bytes were when the run started: every case contract captures this.
pub const Project = struct {
    config_source: []const u8,
    config: []const u8,
    directories: []const []const u8,
    files: []const CapturedFile,
};

/// The caller owns one arena for the case and its captured bytes.
pub fn captureProject(io: std.Io, allocator: std.mem.Allocator, repository: std.Io.Dir, config_source: []const u8, created: []const []const u8, mappings: []const contracts.Copy) !Project {
    const captured = try allocator.alloc(CapturedFile, mappings.len);
    for (mappings, captured) |mapping, *file| file.* = .{
        .mapping = mapping,
        .bytes = try files.read(io, allocator, repository, mapping.source),
    };
    return .{ .config_source = config_source, .config = try files.read(io, allocator, repository, config_source), .directories = created, .files = captured };
}

/// The caller owns one arena for the case, captured bytes and invocation.
pub fn capture(io: std.Io, allocator: std.mem.Allocator, repository: std.Io.Dir, selected: contracts.Case) !Capture {
    const project = try captureProject(io, allocator, repository, selected.config, selected.directories, selected.files);
    return .{ .config_source = selected.config, .config = project.config, .directories = selected.directories, .files = project.files, .evaluation = try captureEvaluation(io, allocator, repository, selected.evaluation_case, project.files) };
}

/// The case a run is judged under, as its bytes were when the run started: the evaluation case, its rubric and each source,
/// which must be one of the files the project was built from, so the judge reads what the engine read.
pub fn captureEvaluation(io: std.Io, allocator: std.mem.Allocator, repository: std.Io.Dir, case_source: []const u8, copied: []const CapturedFile) !Evaluation {
    const case_bytes = try files.read(io, allocator, repository, case_source);
    const evaluation_case = try evaluator.parseCase(allocator, case_bytes);
    const rubric_bytes = try files.read(io, allocator, repository, evaluation_case.rubric);
    const rubric = try evaluator.parseRubric(allocator, rubric_bytes);
    const sources = try allocator.alloc(evaluator.Document, evaluation_case.sources.len);
    for (evaluation_case.sources, sources) |source, *document| {
        const bytes = for (copied) |file| {
            if (std.mem.eql(u8, file.mapping.source, source.path)) break file.bytes;
        } else return error.EvaluationSourceNotInProject;
        document.* = .{ .id = source.id, .text = bytes };
    }
    return .{ .case_source = case_source, .case_bytes = case_bytes, .case = evaluation_case, .rubric_bytes = rubric_bytes, .rubric = rubric, .sources = sources };
}

pub fn materialize(io: std.Io, project: std.Io.Dir, captured: Capture) !void {
    try materializeProject(io, project, .{ .config_source = captured.config_source, .config = captured.config, .directories = captured.directories, .files = captured.files });
}

pub fn materializeProject(io: std.Io, project: std.Io.Dir, captured: Project) !void {
    try write(io, project, ".sddtoolkit.json", captured.config);
    for (captured.directories) |path| {
        const directory = try directories.ensure(io, project, path);
        directory.close(io);
    }
    for (captured.files) |file| try write(io, project, file.mapping.destination, file.bytes);
}

/// Once ordinary bootstrap validates configuration, reject any fixture which
/// pre-seeds feature output. A file's prior existence cannot satisfy the oracle.
pub fn validateOutputs(captured: Capture, roots: @import("../../../src/domain/workflow_artifact_registry.zig").FeatureRoots, allocator: std.mem.Allocator) !void {
    const states = try std.mem.concat(allocator, u8, &.{ roots.workflows, "/features" });
    defer allocator.free(states);
    for (captured.files) |file| {
        if (relative.contains(roots.specs, file.mapping.destination) or relative.contains(states, file.mapping.destination)) return error.FixtureContainsWorkflowOutput;
    }
}

/// A Plan fixture holds the published specification and its forms, so it may seed the feature directory. It may not seed
/// what a plan run writes, `plan.md` and the workflow state: a file's prior existence cannot satisfy the oracle.
pub fn validatePlanOutputs(captured: Project, plan_path: []const u8, roots: @import("../../../src/domain/workflow_artifact_registry.zig").FeatureRoots, allocator: std.mem.Allocator) !void {
    const states = try std.mem.concat(allocator, u8, &.{ roots.workflows, "/features" });
    defer allocator.free(states);
    for (captured.files) |file| {
        if (relative.contains(plan_path, file.mapping.destination) or relative.contains(states, file.mapping.destination)) return error.FixtureContainsWorkflowOutput;
    }
}

pub fn verifySources(io: std.Io, allocator: std.mem.Allocator, repository: std.Io.Dir, captured: Capture) !void {
    try verifyEvaluation(io, allocator, repository, captured.evaluation);
    try verifyProject(io, allocator, repository, .{ .config_source = captured.config_source, .config = captured.config, .directories = captured.directories, .files = captured.files });
}

/// The evaluation case and its rubric still hold the bytes the run captured. The sources are files of the project.
pub fn verifyEvaluation(io: std.Io, allocator: std.mem.Allocator, repository: std.Io.Dir, captured: Evaluation) !void {
    for ([_]struct { path: []const u8, bytes: []const u8 }{
        .{ .path = captured.case_source, .bytes = captured.case_bytes },
        .{ .path = captured.case.rubric, .bytes = captured.rubric_bytes },
    }) |input| {
        const current = try files.read(io, allocator, repository, input.path);
        defer allocator.free(current);
        if (!std.mem.eql(u8, current, input.bytes)) return error.FixtureChanged;
    }
}

/// Every file the project was built from still holds the bytes the run captured.
pub fn verifyProject(io: std.Io, allocator: std.mem.Allocator, repository: std.Io.Dir, captured: Project) !void {
    const config = try files.read(io, allocator, repository, captured.config_source);
    defer allocator.free(config);
    if (!std.mem.eql(u8, config, captured.config)) return error.FixtureChanged;
    for (captured.files) |file| {
        const current = try files.read(io, allocator, repository, file.mapping.source);
        defer allocator.free(current);
        if (!std.mem.eql(u8, current, file.bytes)) return error.FixtureChanged;
    }
}

/// Adjudication receives exactly the reference files supplied to this invocation,
/// with bytes borrowed from the same immutable fixture capture.
pub fn validateEvaluationSources(allocator: std.mem.Allocator, captured: Capture, root: []const u8, selector: []const u8) !void {
    const selected_root = try std.fs.path.join(allocator, &.{ root, selector });
    defer allocator.free(selected_root);
    var count: usize = 0;
    for (captured.files) |file| {
        if (!relative.contains(selected_root, file.mapping.destination)) continue;
        const found = for (captured.evaluation.case.sources) |source| {
            if (std.mem.eql(u8, source.path, file.mapping.source)) break true;
        } else false;
        if (!found) return error.EvaluationSourceMismatch;
        count += 1;
    }
    if (count != captured.evaluation.sources.len) return error.EvaluationSourceMismatch;
    for (captured.evaluation.case.sources) |source| {
        var matches: usize = 0;
        for (captured.files) |file| {
            if (relative.contains(selected_root, file.mapping.destination) and std.mem.eql(u8, source.path, file.mapping.source)) matches += 1;
        }
        if (matches != 1) return error.EvaluationSourceMismatch;
    }
}

fn write(io: std.Io, root: std.Io.Dir, path: []const u8, bytes: []const u8) !void {
    const parent_path = std.fs.path.dirname(path);
    const parent = if (parent_path) |name| try directories.ensure(io, root, name) else root;
    defer if (parent_path != null) parent.close(io);
    const file = try parent.createFile(io, std.fs.path.basename(path), .{ .exclusive = true });
    defer file.close(io);
    try file.writeStreamingAll(io, bytes);
}
