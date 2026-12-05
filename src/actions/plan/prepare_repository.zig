const std = @import("std");
const pipeline = @import("../../domain/pipeline.zig");
const toolchain = @import("../../domain/toolchain.zig");
const safety = @import("../../domain/toolchain_safety.zig");
const files = @import("../../domain/project_files.zig");
const facts = @import("../../domain/repository_facts.zig");
const text_port = @import("../../ports/unicode_normalizer.zig");
const project_port = @import("../../ports/project_source.zig");

/// The closed set of internal steps, in execution order (ADR 0031).
pub const Step = enum {
    plan_walk,
    walk,
    build_registry,
    build_facts,
};

/// Stage-owned diagnostic slot: the step a failing run stopped at, or the step a cancelled run did not start. The binding
/// hands it to the runner (ADR 0031).
pub const Diagnostic = struct { step: ?Step = null };

/// The failure representation of the stage's steps. Roots spelled apart, a walk over a limit, a case-fold collision or too
/// many files is no failure: it is the registry result's typed block, and the run ends blocked.
pub const Error = files.Error || project_port.Error || error{Cancelled};

/// What crosses the stage edge, allocated from the scratch allocator.
pub const Outputs = struct { files: files.Result, facts: facts.Facts };

/// One stage: the project's files under the selected kinds' roots, and the toolchain's repository facts (ADR 0050
/// Decisions 4, 6 and 9). It reads the captured toolchain, the toolchain's third reader, and walks once; it reads no file
/// and sends nothing to a model. Its steps route no outcome of their own: each success continues to the next and every
/// failure ends the stage.
pub const Action = struct {
    normalizer: text_port.Normalizer,
    case_folder: text_port.CaseFolder,
    /// The engine's own locations, which the walk never opens (`BootstrapRootRegistry.engineLocations`), and the
    /// project reader, each bound once startup has validated the roots.
    engine_locations: ?[]const []const u8 = null,
    source: ?project_port.Reader = null,
    pub const contract: pipeline.NodeContract = .{
        .id = "prepare-repository",
        .kind = .action,
        .requires = &.{.valid_toolchain},
        .produces = &.{ .project_files, .repository_facts },
        .side_effect = .filesystem_read,
    };

    /// Intermediates and the edge values live in `scratch`.
    pub fn execute(self: Action, scratch: std.mem.Allocator, runtime: pipeline.NodeRuntime, diagnostic: *Diagnostic, current: *const safety.ValidToolchain) Error!Outputs {
        const policies = current.policies();
        const planned = steps.planWalk(self.normalizer, self.case_folder, scratch, policies, self.engine_locations) catch |err| return stopped(diagnostic, .plan_walk, err);
        try checkpoint(diagnostic, runtime, .walk);
        const walked = steps.walk(self.source, scratch, planned) catch |err| return stopped(diagnostic, .walk, err);
        try checkpoint(diagnostic, runtime, .build_registry);
        const registry = steps.buildRegistry(self.normalizer, self.case_folder, scratch, planned, walked, policies) catch |err| return stopped(diagnostic, .build_registry, err);
        try checkpoint(diagnostic, runtime, .build_facts);
        const built = steps.buildFacts(scratch, policies) catch |err| return stopped(diagnostic, .build_facts, err);
        return .{ .files = registry, .facts = built };
    }
};

fn stopped(diagnostic: *Diagnostic, step: Step, err: Error) Error {
    diagnostic.step = step;
    return err;
}

fn checkpoint(diagnostic: *Diagnostic, runtime: pipeline.NodeRuntime, next: Step) Error!void {
    if (runtime.status() != .active) return stopped(diagnostic, next, error.Cancelled);
}

/// The four internal steps. Each is one typed function with its own tests; none is registered, addressable or
/// composable from workflow YAML. A step that reaches a port takes exactly that port, never the `Action`; the Unicode
/// services count as one port family (ADR 0031).
pub const steps = struct {
    /// A walk can't be planned before startup has bound the engine's own locations.
    pub fn planWalk(normalizer: text_port.Normalizer, folder: text_port.CaseFolder, allocator: std.mem.Allocator, policies: []const toolchain.PolicyContract, engine: ?[]const []const u8) (files.Error || error{ProjectSourceUnavailable})!files.Planned {
        return files.plan(allocator, policies, engine orelse return error.ProjectSourceUnavailable, normalizer, folder);
    }

    /// An unbound reader reads nothing, and roots spelled apart are not walked.
    pub fn walk(source: ?project_port.Reader, allocator: std.mem.Allocator, planned: files.Planned) project_port.Error!files.Walked {
        const reader = source orelse return error.ProjectSourceUnavailable;
        return switch (planned) {
            .collision => .{ .roots = &.{} },
            .walk => |walk_plan| reader.walk(allocator, walk_plan.roots),
        };
    }

    /// Phase 3 passes no prior registry; Plan's state holds one once Phase 5 builds it (ADR 0050 Decision 3).
    pub fn buildRegistry(normalizer: text_port.Normalizer, folder: text_port.CaseFolder, allocator: std.mem.Allocator, planned: files.Planned, walked: files.Walked, policies: []const toolchain.PolicyContract) files.Error!files.Result {
        return files.build(allocator, planned, walked, policies, null, normalizer, folder);
    }

    pub fn buildFacts(allocator: std.mem.Allocator, policies: []const toolchain.PolicyContract) std.mem.Allocator.Error!facts.Facts {
        return facts.build(allocator, policies);
    }
};
