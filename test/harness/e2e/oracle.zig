//! Observe the engine's output; this module never manufactures a specification or a plan.
const std = @import("std");
const c = @import("contracts.zig");
const paths = @import("../../../src/domain/workflow_artifact_registry.zig");
const directories = @import("../../../src/adapters/filesystem/directory_access.zig");
const files = @import("../../../src/adapters/filesystem/file_access.zig");
pub const Publication = union(enum) { not_observed, confirmed: *const @import("../../../src/domain/workflow_output.zig").Prepared };
pub const Result = struct { status: c.Status, missing_artifact: ?c.Artifact = null, specification: ?[]const u8 = null, specification_bytes: ?[]const u8 = null };
/// What a Plan run left: the harness status, and the project-relative path and the bytes of the plan it published. The
/// caller owns the bytes.
pub const PlanResult = struct { status: c.Status, plan: ?[]const u8 = null, bytes: ?[]const u8 = null };

/// The status a native outcome ends the run with before any file is looked at, or null when the run published.
fn unpublished(outcome: @import("../../../src/domain/workflow.zig").OutcomeTag) ?c.Status {
    return switch (outcome) {
        .ok, .needs_user => null,
        .invalid => .workflow_invalid,
        .blocked => .workflow_blocked,
        .cancelled => .workflow_cancelled,
        .failed, .more => .workflow_failed,
    };
}

/// What one published file holds on disk: the bytes the engine confirmed, or why they are not there.
const Observed = union(enum) { bytes: []const u8, missing, unreadable, changed };

/// The file at `path` must be there and hold exactly `confirmed`, the bytes the engine said it published; with none confirmed
/// any non-empty file will do. The caller owns the bytes.
fn observe(io: std.Io, allocator: std.mem.Allocator, project: std.Io.Dir, path: []const u8, confirmed: ?[]const u8) !Observed {
    const parent = directories.open(io, project, std.fs.path.dirname(path).?) catch |err| return switch (err) {
        error.DirectoryMissing => .missing,
        else => .unreadable,
    };
    defer parent.close(io);
    const captured = files.capture(io, allocator, parent, std.fs.path.basename(path), null, std.math.maxInt(usize) - 1) catch |err| return switch (err) {
        error.OutOfMemory => error.OutOfMemory,
        else => .unreadable,
    };
    const bytes = captured orelse return .missing;
    // Bytes that are not returned are released here: only a file that is there, non-empty and as confirmed is handed on.
    if (bytes.len == 0 or (confirmed != null and !std.mem.eql(u8, confirmed.?, bytes))) {
        const empty = bytes.len == 0;
        allocator.free(bytes);
        return if (empty) .unreadable else .changed;
    }
    return .{ .bytes = bytes };
}

/// The bytes the engine confirmed for one artifact, if its publication names it.
fn confirmedBytes(publication: *const @import("../../../src/domain/workflow_output.zig").Prepared, artifact: []const u8) ?[]const u8 {
    for (publication.files) |file| {
        if (file.target == .artifact and std.mem.eql(u8, @tagName(file.target.artifact), artifact)) return file.bytes;
    }
    return null;
}

pub fn inspect(io: std.Io, allocator: std.mem.Allocator, project: std.Io.Dir, outcome: @import("../../../src/domain/workflow.zig").OutcomeTag, publication: Publication, expected: []const c.Artifact, resolved: paths.FeaturePaths) !Result {
    if (unpublished(outcome)) |status| return .{ .status = status };
    if (publication != .confirmed) return .{ .status = .publication_missing };
    var specification_bytes: ?[]const u8 = null;
    var retained = false;
    defer if (!retained) {
        if (specification_bytes) |bytes| allocator.free(bytes);
    };
    for (expected) |artifact| {
        const path = switch (artifact) {
            inline else => |tag| resolved.get(@field(paths.Artifact, @tagName(tag))).project_relative,
        };
        const confirmed = confirmedBytes(publication.confirmed, @tagName(artifact));
        switch (try observe(io, allocator, project, path, confirmed)) {
            .missing => return .{ .status = .artifact_missing, .missing_artifact = artifact },
            .unreadable => return .{ .status = .artifact_unreadable, .missing_artifact = artifact },
            .changed => return .{ .status = .artifact_changed, .missing_artifact = artifact },
            .bytes => |bytes| {
                defer allocator.free(bytes);
                // A file the publication doesn't name was not published by this run, whatever it holds.
                if (confirmed == null) return .{ .status = .publication_missing, .missing_artifact = artifact };
                if (artifact == .specification and outcome == .ok) specification_bytes = try allocator.dupe(u8, bytes);
            },
        }
    }
    retained = true;
    return .{ .status = if (outcome == .needs_user) .awaiting_clarification else .generated, .specification = resolved.get(.specification).project_relative, .specification_bytes = specification_bytes };
}

/// A Plan run publishes `plan.md` and nothing else, and only when it ends `ok`.
pub fn inspectPlan(io: std.Io, allocator: std.mem.Allocator, project: std.Io.Dir, outcome: @import("../../../src/domain/workflow.zig").OutcomeTag, publication: Publication, resolved: paths.FeaturePaths) !PlanResult {
    if (unpublished(outcome)) |status| return .{ .status = status };
    if (outcome != .ok) return .{ .status = .workflow_failed };
    if (publication != .confirmed) return .{ .status = .publication_missing };
    const path = resolved.get(.plan).project_relative;
    const confirmed = confirmedBytes(publication.confirmed, "plan") orelse return .{ .status = .publication_missing };
    const bytes = switch (try observe(io, allocator, project, path, confirmed)) {
        .missing => return .{ .status = .artifact_missing },
        .unreadable => return .{ .status = .artifact_unreadable },
        .changed => return .{ .status = .artifact_changed },
        .bytes => |observed| observed,
    };
    return .{ .status = .generated, .plan = path, .bytes = bytes };
}
