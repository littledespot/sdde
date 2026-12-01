//! The steps every workflow that is invoked on one feature directory takes to select it: normalize the supplied
//! name, validate it against the configured roots, inspect it and resolve its artifact paths. Each takes only the
//! port it reaches, so a stage action (ADR 0031) calls them in its own order and owns its own diagnostics.
const std = @import("std");
const feature = @import("feature_directory.zig");
const path = @import("relative_directory_path.zig");
const artifacts = @import("workflow_artifact_registry.zig");
const normalizer_port = @import("../ports/unicode_normalizer.zig");
const feature_port = @import("../ports/feature_directory_inspector.zig");

pub fn normalize(normalizer: normalizer_port.Normalizer, allocator: std.mem.Allocator, raw_feature: []const u8) normalizer_port.Error!feature.NormalizedCandidate {
    const nfc = try normalizer.nfc(allocator, raw_feature, path.max_bytes);
    defer allocator.free(nfc);
    return .{ .bytes = try path.normalize(allocator, nfc) };
}

pub fn validate(allocator: std.mem.Allocator, candidate: feature.NormalizedCandidate, roots: ?feature.Roots) feature.Error!feature.Selector {
    return feature.validate(allocator, candidate, roots orelse return error.InvalidFeatureDirectory);
}

pub fn inspect(inspector: feature_port.Inspector, allocator: std.mem.Allocator, selector: feature.Selector) feature_port.Error!feature.Directory {
    return inspector.inspect(allocator, selector);
}

pub fn resolvePaths(allocator: std.mem.Allocator, roots: ?artifacts.FeatureRoots, selected: feature.Directory) artifacts.FeaturePathError!artifacts.FeaturePaths {
    return artifacts.resolveFeaturePaths(allocator, roots orelse return error.InvalidFeatureArtifactPath, selected.selector);
}
