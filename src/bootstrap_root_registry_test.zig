const std = @import("std");
const bootstrap_roots = @import("domain/bootstrap_roots.zig");
const bootstrap_root_registry = @import("domain/bootstrap_root_registry.zig");

fn validCandidate() bootstrap_roots.BootstrapRootRegistryCandidate {
    const paths = [_][]const u8{
        "specs",
        "references",
        "specs/archive",
        ".sdd/workflows",
        ".sdd/presets",
        ".sdd/principles",
        ".sdd/templates",
    };
    var roots: [bootstrap_roots.PathKey.count]bootstrap_roots.ValidatedConfiguredRoot = undefined;
    for (&roots, 0..) |*root, index| {
        const key: bootstrap_roots.PathKey = @enumFromInt(index);
        root.* = .{
            .path_key = key,
            .root_role = key.role(),
            .canonical_project_root = "/project",
            .configured_relative_path = paths[index],
            .canonical_path = switch (key) {
                .specs => "/project/specs",
                .references => "/project/references",
                .specs_archive => "/project/specs/archive",
                .workflows => "/project/.sdd/workflows",
                .toolchain_preset => "/project/.sdd/presets",
                .principles => "/project/.sdd/principles",
                .templates => "/project/.sdd/templates",
            },
            .access_class = key.accessClass(),
            .existence_policy = key.existencePolicy(),
            .observation = if (key == .workflows)
                .{ .directory = .{ .filesystem_id = 1, .file_id = 4 } }
            else
                .absent,
        };
    }
    return .{
        .id = .{
            .canonical_project_root = "/project",
            .contract_version = bootstrap_roots.bootstrap_root_contract_version,
        },
        .config_location = .{
            .canonical_project_root = "/project",
            .canonical_config_path = "/project/.sddtoolkit.json",
            .no_follow_file_identity = .{ .filesystem_id = 1, .file_id = 1 },
        },
        .configured_roots = roots,
        .llm_provider_config_path = .{
            .relative_path = ".sddproviders.json",
            .canonical_project_root = "/project",
            .canonical_path = "/project/.sddproviders.json",
        },
    };
}

test "accepts the exact seven mappings and sole archive nesting exception" {
    const owner = try bootstrap_root_registry.createValidated(std.testing.allocator, validCandidate());
    defer bootstrap_root_registry.deinitOwner(owner);
    const registry = bootstrap_root_registry.registry(owner);
    const workflow_authority = registry.workflowAuthority();
    try std.testing.expect(workflow_authority.isPresent());
    try std.testing.expectEqual(bootstrap_roots.PathKey.workflows, workflow_authority.pathKey());
    try std.testing.expectEqual(
        bootstrap_roots.ConfiguredRootRole.workflow_authority,
        workflow_authority.role(),
    );
}

test "publishes each configured root through one concrete typed accessor" {
    const owner = try bootstrap_root_registry.createValidated(std.testing.allocator, validCandidate());
    defer bootstrap_root_registry.deinitOwner(owner);
    const registry = bootstrap_root_registry.registry(owner);
    const capabilities = [_]*const bootstrap_root_registry.ConfiguredBaseRootCapability{
        registry.specsArtifacts(),
        registry.referenceSources(),
        registry.archivedSpecs(),
        registry.workflowAuthority(),
        registry.toolchainPresetRegistry(),
        registry.projectPrinciples(),
        registry.initializationTemplates(),
    };

    for (capabilities, 0..) |capability, index| {
        const expected: bootstrap_roots.PathKey = @enumFromInt(index);
        try std.testing.expectEqual(expected, capability.pathKey());
        try std.testing.expectEqual(expected.role(), capability.role());
        for (capabilities[0..index]) |previous| {
            try std.testing.expect(capability != previous);
        }
    }
    try std.testing.expect(registry.llmProviderConfig() == registry.llmProviderConfig());
}

test "lists the engine's own locations, which discovery never opens: each configured root in key order, then the provider document" {
    const owner = try bootstrap_root_registry.createValidated(std.testing.allocator, validCandidate());
    defer bootstrap_root_registry.deinitOwner(owner);
    const registry = bootstrap_root_registry.registry(owner);
    const expected = [_][]const u8{ "specs", "references", "specs/archive", ".sdd/workflows", ".sdd/presets", ".sdd/principles", ".sdd/templates", ".sddproviders.json" };
    try std.testing.expectEqualDeep(@as([]const []const u8, &expected), registry.engineLocations());
    // The registry owns the list: it outlives the candidate it was built from and is the same on every call.
    try std.testing.expect(registry.engineLocations().ptr == registry.engineLocations().ptr);
}

test "rejects duplicate missing relabelled and case-fold-equivalent capabilities" {
    var duplicate = validCandidate();
    duplicate.configured_roots[1].path_key = .specs;
    try std.testing.expectError(
        error.BootstrapRootRegistryInvalid,
        bootstrap_root_registry.createValidated(std.testing.allocator, duplicate),
    );

    var relabelled = validCandidate();
    relabelled.configured_roots[1].root_role = .workflow_authority;
    try std.testing.expectError(
        error.BootstrapRootRegistryInvalid,
        bootstrap_root_registry.createValidated(std.testing.allocator, relabelled),
    );

    var collision = validCandidate();
    collision.configured_roots[1].configured_relative_path = "SPECS";
    collision.configured_roots[1].canonical_path = "/project/SPECS";
    try std.testing.expectError(
        error.BootstrapRootRegistryInvalid,
        bootstrap_root_registry.createValidated(std.testing.allocator, collision),
    );
}

test "rejects every undeclared nesting direction and physical alias" {
    var nested = validCandidate();
    nested.configured_roots[1].configured_relative_path = "specs/reference";
    nested.configured_roots[1].canonical_path = "/project/specs/reference";
    try std.testing.expectError(
        error.BootstrapRootRegistryInvalid,
        bootstrap_root_registry.createValidated(std.testing.allocator, nested),
    );

    var reverse_archive = validCandidate();
    reverse_archive.configured_roots[0].configured_relative_path = "specs/archive/active";
    reverse_archive.configured_roots[0].canonical_path = "/project/specs/archive/active";
    try std.testing.expectError(
        error.BootstrapRootRegistryInvalid,
        bootstrap_root_registry.createValidated(std.testing.allocator, reverse_archive),
    );

    var alias = validCandidate();
    alias.configured_roots[0].observation = .{
        .directory = .{ .filesystem_id = 9, .file_id = 77 },
    };
    alias.configured_roots[1].observation = .{
        .directory = .{ .filesystem_id = 9, .file_id = 77 },
    };
    try std.testing.expectError(
        error.BootstrapRootRegistryInvalid,
        bootstrap_root_registry.createValidated(std.testing.allocator, alias),
    );
}

test "does not confuse equal file ids from different filesystems" {
    var candidate = validCandidate();
    candidate.configured_roots[0].observation = .{
        .directory = .{ .filesystem_id = 1, .file_id = 77 },
    };
    candidate.configured_roots[1].observation = .{
        .directory = .{ .filesystem_id = 2, .file_id = 77 },
    };

    const owner = try bootstrap_root_registry.createValidated(std.testing.allocator, candidate);
    defer bootstrap_root_registry.deinitOwner(owner);
}

test "rejects a canonical path that does not match its normalized relative path" {
    var mismatched = validCandidate();
    mismatched.configured_roots[1].canonical_path = "/project/other";
    try std.testing.expectError(
        error.BootstrapRootRegistryInvalid,
        bootstrap_root_registry.createValidated(std.testing.allocator, mismatched),
    );
}

test "rejects provider document collision nesting and wrong basename" {
    var nested = validCandidate();
    nested.llm_provider_config_path = .{
        .relative_path = ".sdd/workflows/.sddproviders.json",
        .canonical_project_root = "/project",
        .canonical_path = "/project/.sdd/workflows/.sddproviders.json",
    };
    try std.testing.expectError(
        error.BootstrapRootRegistryInvalid,
        bootstrap_root_registry.createValidated(std.testing.allocator, nested),
    );

    var wrong_basename = validCandidate();
    wrong_basename.llm_provider_config_path = .{
        .relative_path = "providers.json",
        .canonical_project_root = "/project",
        .canonical_path = "/project/providers.json",
    };
    try std.testing.expectError(
        error.BootstrapRootRegistryInvalid,
        bootstrap_root_registry.createValidated(std.testing.allocator, wrong_basename),
    );

    var beneath_engine_config = validCandidate();
    beneath_engine_config.llm_provider_config_path = .{
        .relative_path = ".sddtoolkit.json/.sddproviders.json",
        .canonical_project_root = "/project",
        .canonical_path = "/project/.sddtoolkit.json/.sddproviders.json",
    };
    try std.testing.expectError(
        error.BootstrapRootRegistryInvalid,
        bootstrap_root_registry.createValidated(std.testing.allocator, beneath_engine_config),
    );
}

test "rejects provider document nesting beneath every configured directory role" {
    for (0..bootstrap_roots.PathKey.count) |index| {
        var candidate = validCandidate();
        candidate.configured_roots[index].configured_relative_path = "reserved";
        candidate.configured_roots[index].canonical_path = "/project/reserved";
        candidate.llm_provider_config_path = .{
            .relative_path = "reserved/.sddproviders.json",
            .canonical_project_root = "/project",
            .canonical_path = "/project/reserved/.sddproviders.json",
        };
        try std.testing.expectError(
            error.BootstrapRootRegistryInvalid,
            bootstrap_root_registry.createValidated(std.testing.allocator, candidate),
        );
    }
}
