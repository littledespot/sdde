const std = @import("std");
const composition = @import("composition/root.zig");

pub const config = @import("domain/config.zig");
pub const RunReport = @import("domain/run_outcome.zig").Report;
pub const definition_rejection = @import("domain/definition_rejection.zig");
pub const debugRequests = @import("composition/request_debugger.zig").run;

pub fn run(io: std.Io, allocator: std.mem.Allocator, arguments: []const []const u8, environment: *const std.process.Environ.Map) !RunReport {
    return composition.run(io, allocator, arguments, environment);
}

fn refAllDeclsRecursive(comptime T: type) void {
    inline for (comptime std.meta.declarations(T)) |decl| {
        if (@TypeOf(@field(T, decl.name)) == type) {
            switch (@typeInfo(@field(T, decl.name))) {
                .@"struct", .@"enum", .@"union", .@"opaque" => refAllDeclsRecursive(@field(T, decl.name)),
                else => {},
            }
        }
        _ = &@field(T, decl.name);
    }
}

test {
    _ = @import("domain/exact_value_recognition.zig");
    _ = @import("domain/exact_value_boundary.zig");
    _ = @import("domain/source_coordinates.zig");
    _ = @import("domain/model_evidence.zig");
    _ = @import("domain/model_exact_values.zig");
    _ = @import("domain/ledger_revision.zig");
    _ = @import("domain/ledger_owner.zig");
    _ = @import("domain/clarification_form_rejection.zig");
    _ = @import("domain/plan.zig");
    _ = @import("domain/plan_invocation.zig");
    _ = @import("domain/plan_inputs.zig");
    _ = @import("domain/plan_request.zig");
    _ = @import("domain/name_transform.zig");
    _ = @import("domain/project_path.zig");
    _ = @import("domain/toolchain_stack.zig");
    _ = @import("domain/toolchain_registry.zig");
    _ = @import("domain/project_files.zig");
    _ = @import("domain/repository_facts.zig");
    _ = @import("project_discovery_test.zig");
    _ = @import("provider_conformance_test.zig");
    _ = @import("model_log_redaction_test.zig");
    _ = @import("model_exchange_capture_test.zig");
    _ = @import("request_debugger_test.zig");
    _ = @import("adapter_cancellation_test.zig");
    _ = @import("feature_log_layout_test.zig");
    _ = @import("required_authority_test.zig");
    _ = @import("specification_contract_test.zig");
    _ = @import("plan_e2e_input_test.zig");
    _ = @import("reference_model_input_test.zig");
    _ = @import("packet_guidance_test.zig");
    _ = @import("specification_generation_test.zig");
    _ = @import("principle_registry_test.zig");
    _ = @import("model_result_schema_test.zig");
    _ = @import("workflow_json_composition_test.zig");
    _ = @import("model_candidate_json_test.zig");
    _ = @import("model_capabilities_test.zig");
    refAllDeclsRecursive(@This());
    _ = @import("llm_provider_registry_test.zig");
    _ = @import("llm_provider_binding_test.zig");
    _ = @import("model_request_identity_test.zig");
    _ = @import("model_request_preparation_test.zig");
    _ = @import("model_request_workflow_test.zig");
    _ = @import("provider_invocation_validation_test.zig");
    _ = @import("model_envelope_test.zig");
    _ = @import("model_payload_schema_test.zig");
    _ = @import("invoke_model_test.zig");
    _ = @import("model_attempt_accounting_test.zig");
    _ = @import("provider_operation_lifecycle_test.zig");
    _ = @import("provider_authorization_test.zig");
    _ = @import("execution_reference_test.zig");
    _ = @import("workflow_token_accounting_test.zig");
    _ = @import("llm_provider_interface_test.zig");
    _ = @import("model_provider_bootstrap_test.zig");
    _ = @import("startup_routine_test.zig");
    _ = @import("feature_log_retention_routine_test.zig");
    _ = @import("feature_log_close_routine_test.zig");
    _ = @import("feature_log_prepare_routine_test.zig");
    _ = @import("feature_log_persist_routine_test.zig");
    _ = @import("feature_log_failure_routine_test.zig");
    _ = @import("feature_log_prior_finalization_routine_test.zig");
    _ = @import("feature_log_rows_test.zig");
    _ = @import("model_request_orchestrator_test.zig");
    _ = @import("repair_operations_test.zig");
    _ = @import("repair_routes_test.zig");
    _ = @import("binding_failure_cause_test.zig");
    _ = @import("specification_result_definitions_test.zig");
    _ = @import("plan_inputs_stage_test.zig");
    _ = @import("plan_result_definitions_test.zig");
    _ = @import("bootstrap_root_registry_test.zig");
    _ = @import("runtime_tests.zig");
}
