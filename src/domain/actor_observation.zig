//! What the authentication port reports for one lease (ADR 0025): the public provider, account, assurance level, run and
//! trusted time of one authentication, and no credential, digest or form byte. An accepted clarification response carries
//! these fields itself; there is no separate evidence store.
pub const Provider = enum { os_account };
pub const Assurance = enum { invoking_account };

pub const Observation = struct {
    provider: Provider,
    actor_id: []const u8,
    assurance: Assurance,
    run_id: []const u8,
    occurred_at: [20]u8,
};

/// A UTC reading (`2026-11-23T08:15:00Z`) in range, by the one check the feature log makes; the trusted clock owns its value.
pub fn validUtc(bytes: []const u8) bool {
    return @import("feature_log_format.zig").validUtcTimestamp(bytes);
}
