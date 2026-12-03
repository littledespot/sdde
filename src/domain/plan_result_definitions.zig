//! The result definitions that the Plan workflow's native request builder selects from its result schema resource
//! (`design/workflows/plan/plan.schema.json`). The schema has one closed enum, so the builder names a definition by a
//! typed member, never by a string literal, and renaming or removing a member is a compile error at every site. The
//! generic `DefinitionId` stays a parsed name (ADR 0013, 0016); only Plan-owned code uses this enum, as only
//! Spec-owned code uses `specification_result_definitions.zig`. `plan_result_definitions_test.zig` loads the shipped
//! schema through the production compiler and requires every member to be selectable.
const std = @import("std");
const schema = @import("model_result_schema.zig");

/// `plan.schema.json`: the plan, which is an approach and one text for each covered record and each principle file.
pub const Plan = enum {
    plan,

    pub fn id(self: Plan) schema.DefinitionId {
        return .{ .bytes = @tagName(self) };
    }

    /// The member a request's selected definition names, or null for a definition outside this schema.
    pub fn parse(selected: schema.DefinitionId) ?Plan {
        return std.meta.stringToEnum(Plan, selected.bytes);
    }
};
