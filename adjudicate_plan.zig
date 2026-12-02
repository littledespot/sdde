//! Offline development authority for retained Plan runs. This executable has no model connections.
const std = @import("std");
const adjudicate_cli = @import("test/harness/adjudicate_cli.zig");

pub fn main(init: std.process.Init) !void {
    return adjudicate_cli.run(init, .{ .Adjudicator = @import("test/harness/plan_adjudication.zig"), .step = "adjudicate-plan", .report_name = "relative-plan-e2e-report.json", .document = "plan" });
}
pub const live_model_connections = false;
