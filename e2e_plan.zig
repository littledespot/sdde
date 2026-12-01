//! Development-only single-case Plan E2E command. Never installed with SDDE.
pub const main = @import("test/harness/e2e/plan_cli.zig").main;
pub const live_model_connections = true;
