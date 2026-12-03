const std = @import("std");
const c = @import("../e2e/contracts.zig");
const fixture = @import("../e2e/fixture.zig");
const oracle = @import("../e2e/oracle.zig");
const run_directory = @import("../e2e/run_directory.zig");
const artifacts = @import("../../../src/domain/workflow_artifact_registry.zig");
const expected = [_]c.Artifact{ .specification, .clarification_state };
const selected: c.Case = .{
    .schema = "spec-e2e-case/v6",
    .id = "one-reference",
    .workflow_id = "spec-generation",
    .expected_outcome = .publication,
    .answers = &.{},
    .feature = "chosen",
    .reference = "first",
    .config = "config.json",
    .evaluation_case = "evaluation.case.json",
    .directories = &.{"empty"},
    .files = &.{.{ .source = "source.md", .destination = "references/first/source.md" }},
    .expected_artifacts = &expected,
};

test {
    _ = @import("../e2e/acceptance_test.zig");
}

const materializeQuiet = @import("quiet_project.zig").materialize;

test "E2E command selects one live case and rejects mock modes and extra cases" {
    const parse = @import("../e2e/cli.zig").parse;
    try std.testing.expectEqualStrings("case.json", try parse(&.{ "--case", "case.json" }));
    for ([_][]const []const u8{ &.{}, &.{"case.json"}, &.{ "--case", "one.json", "--case", "two.json" }, &.{ "--case", "case.json", "--mock" }, &.{ "--case", "case.json", "--scripted" }, &.{ "--suite", "suite.json" }, &.{ "--case", "../case.json" }, &.{ "--case", "/case.json" } }) |arguments| {
        if (parse(arguments)) |_| return error.AcceptedInvalidE2EArguments else |err| switch (err) {
            error.InvalidArguments, error.InvalidEvaluationContract => {},
            else => return err,
        }
    }
}

test "E2E case is closed and cannot preseed arbitrary destination collisions" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const valid = try std.json.Stringify.valueAlloc(a, selected, .{});
    _ = try c.parse(a, valid);
    for ([_][2][]const u8{
        .{ "\"spec-e2e-case/v6\"", "\"spec-e2e-case/v5\"" },
        // An answer belongs to a case that answers a form, exactly one of it, and a key the form can carry.
        .{ "\"answers\":[]", "\"answers\":[{\"key\":\"a.md.1\"}]" },
        .{ "\"answers\":[],", "" },
        .{ "\"expected_outcome\":\"publication\"", "\"expected_outcome\":\"clarification_then_publication\"" },
        // A retired judge configuration is not accepted case content.
        .{ "\"id\":", "\"evaluation_config\":\"evaluation.json\",\"id\":" },
        .{ "\"expected_outcome\":\"publication\",", "" },
        .{ "\"expected_outcome\":\"publication\"", "\"expected_outcome\":\"unknown\"" },
        .{ "\"id\":", "\"unknown\":true,\"id\":" },
        .{ "\"id\":", "\"provider_script\":\"script.json\",\"id\":" },
        .{ "\"id\":", "\"expected_specification\":\"expected.md\",\"id\":" },
        .{ "\"id\":", "\"id\":\"duplicate\",\"id\":" },
        .{ "references/first/source.md", "../spec.md" },
        .{ "references/first/source.md", ".sddtoolkit.json" },
        .{ "source.md\",\"destination", "/source.md\",\"destination" },
        .{ "\"clarification_state\"", "\"specification\"" },
    }) |change| {
        const invalid = try std.mem.replaceOwned(u8, a, valid, change[0], change[1]);
        try std.testing.expect(!std.mem.eql(u8, valid, invalid));
        if (c.parse(a, invalid)) |_| return error.AcceptedInvalidE2ECase else |err| switch (err) {
            error.InvalidE2ECase, error.InvalidEvaluationContract => {},
            else => return err,
        }
    }
    // A case that answers a form declares exactly one answer, and its legs state their own outcomes (never the combined one).
    var answering = selected;
    answering.expected_outcome = .clarification_then_publication;
    answering.answers = &.{.{ .key = "stories.md.8" }};
    const accepted = try c.parse(a, try std.json.Stringify.valueAlloc(a, answering, .{}));
    try std.testing.expectEqual(c.ExpectedOutcome.clarification_then_publication, accepted.expected_outcome);
    for ([_][]const c.Answer{ &.{}, &.{ .{ .key = "a.md.1" }, .{ .key = "a.md.2" } }, &.{.{ .key = "has space" }}, &.{.{ .key = "" }} }) |bad| {
        answering.answers = bad;
        try std.testing.expectError(error.InvalidE2ECase, c.parse(a, try std.json.Stringify.valueAlloc(a, answering, .{})));
    }
    var collision = selected;
    collision.files = &.{
        .{ .source = "one.md", .destination = "refs/Source.md" },
        .{ .source = "two.md", .destination = "refs/source.md/child" },
    };
    try std.testing.expectError(error.InvalidE2ECase, c.parse(a, try std.json.Stringify.valueAlloc(a, collision, .{})));
}

fn writeEvaluation(io: std.Io, repository: std.Io.Dir) !void {
    try repository.writeFile(io, .{ .sub_path = "evaluation.case.json", .data =
        \\{"schema":"evaluation-case/v2","id":"one-reference","sources":[{"id":"source","path":"source.md"}],"rubric":"rubric.json","grading_qualification":{"panel":"panel.json","review":"review.json","qualification":"qualification.json"}}
    });
    try repository.writeFile(io, .{ .sub_path = "rubric.json", .data = @embedFile("../../e2e/wf-001-hello-world/node-vitest/rubric/spec.json") });
}

fn preparedOutput(allocator: std.mem.Allocator, paths: artifacts.FeaturePaths) !@import("../../../src/domain/workflow_output.zig").Prepared {
    const output = @import("../../../src/domain/workflow_output.zig");
    const files = try allocator.alloc(output.File, expected.len);
    inline for (expected, 0..) |artifact, index| files[index] = .{
        .target = .{ .artifact = @field(@FieldType(output.Target, "artifact"), @tagName(artifact)) },
        .bytes = "published bytes\n",
    };
    return .{
        .terminal_outcome = .ok,
        .feature = .{ .selector = paths.feature, .root_observation = .absent, .observation = .absent },
        .paths = paths,
        .prior = .{ .state = null, .forms = &.{} },
        .files = files,
    };
}

test "the clarification-expected case answers one form, holds exactly one pair of contradictory bullets, and binds its rubric to the same source bytes" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const choice = try c.parse(a, @embedFile("../../e2e/wf-003-loan-renewal-conflict/workflow.case.json"));
    try std.testing.expectEqual(c.ExpectedOutcome.clarification_then_publication, choice.expected_outcome);
    try std.testing.expectEqual(@as(usize, 1), choice.answers.len);
    const captured = try fixture.capture(std.testing.io, a, .cwd(), choice);
    try fixture.validateEvaluationSources(a, captured, "references", choice.reference);
    const stories = captured.evaluation.sources[0].text;
    // The answer names the line of the bullet it keeps, the key the form of that bullet offers (the source's path in the
    // reference directory, then the line), and that line holds the bullet the rubric says the user kept.
    var lines = std.mem.splitScalar(u8, stories, '\n');
    var number: usize = 0;
    var kept: ?[]const u8 = null;
    var bullets: usize = 0;
    while (lines.next()) |line| {
        number += 1;
        if (std.mem.startsWith(u8, line, "- A loan may be renewed")) bullets += 1;
        if (number == 8) kept = line;
    }
    try std.testing.expectEqualStrings("stories.md.8", choice.answers[0].key);
    try std.testing.expectEqualStrings("- A loan may be renewed only once.", kept.?);
    // Exactly two bullets state a renewal limit, and they contradict each other.
    try std.testing.expectEqual(@as(usize, 2), bullets);
    try std.testing.expect(std.mem.indexOf(u8, stories, "- A loan may be renewed up to twice.") != null);
    var named = false;
    for (captured.evaluation.rubric.criteria) |criterion| named = named or std.mem.eql(u8, criterion.id, "conflict-resolution");
    try std.testing.expect(named);
}

test "explicit loan renewal case binds generation and rubric to the same source bytes" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const choice = try c.parse(a, @embedFile("../../e2e/wf-002-loan-renewal/workflow.case.json"));
    const captured = try fixture.capture(std.testing.io, a, .cwd(), choice);
    try fixture.validateEvaluationSources(a, captured, "references", choice.reference);
    try std.testing.expectEqualStrings(choice.id, captured.evaluation.case.id);
    for (captured.evaluation.case.sources, captured.evaluation.sources) |source, document| {
        const file = for (captured.files) |file| {
            if (std.mem.eql(u8, file.mapping.source, source.path)) break file;
        } else return error.MissingEvaluationSource;
        try std.testing.expectEqualStrings(file.bytes, document.text);
        try std.testing.expect(captured.evaluation.rubric.criteria.len > 0);
    }
}

test "shipped workflow conforms to native registrations and rejects contract drift before invocation" {
    const Runtime = @import("../../../src/composition/root.zig").Runtime;
    const io = std.testing.io;
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const choice = try c.parse(a, @embedFile("../../e2e/wf-001-hello-world/node-vitest/workflow.case.json"));
    const captured = try fixture.capture(io, a, .cwd(), choice);
    const workflow_file = for (captured.files) |file| {
        if (std.mem.eql(u8, file.mapping.source, "design/workflows/spec.workflow.yaml")) break file;
    } else return error.MissingWorkflowFixture;
    const mutations = [_][2][]const u8{
        .{ "use: collect-specification-support", "use: unregistered-support-reader" },
        .{ "use: collect-specification-support", "use: apply-specification-support" },
        .{ "retry-limit: 1", "retry-limit: -1" },
        // The selection is derived from the input packet: a definition declaring it is an unknown parameter.
        .{ "result-schema: extraction-schema, retry-limit: 1", "result-schema: extraction-schema, result-selection: input, retry-limit: 1" },
        .{ "composition-part: content", "composition-part: classifications" },
        // A registered operation in a part's retention position: the composition flow rejects it, not the registry.
        .{ "use: retain-json-part", "use: release-model-request" },
        // Draft admission cannot bypass scenarios, linking, assembly and coverage before publication.
        .{ "  generate:\n    call: generate-specification\n    on:\n      ok: scenarios", "  generate:\n    call: generate-specification\n    on:\n      ok: publish" },
        // Scenarios cannot be skipped: linking cannot follow generation directly, which would leave
        // the scenario steps unreachable.
        .{ "  generate:\n    call: generate-specification\n    on:\n      ok: scenarios", "  generate:\n    call: generate-specification\n    on:\n      ok: link" },
        // Linking cannot be skipped: assembly cannot follow generation directly, which would leave the
        // scenario and link steps unreachable. That assembly needs the criteria and the links is
        // proven by every scripted run, whose steps see only the data their contracts declare.
        .{ "  generate:\n    call: generate-specification\n    on:\n      ok: scenarios", "  generate:\n    call: generate-specification\n    on:\n      ok: assemble" },
        // Routing both of the preservation policy's outcomes to generation leaves its requirements step unreachable.
        .{ "ok: preservation-requirements, more: generate, invalid: end.invalid", "ok: generate, more: generate, invalid: end.invalid" },
    };
    for (0..mutations.len + 1) |index| {
        var project = std.testing.tmpDir(.{});
        defer project.cleanup();
        try materializeQuiet(io, project.dir, captured);
        if (index > 0) {
            const change = mutations[index - 1];
            const changed = try std.mem.replaceOwned(u8, a, workflow_file.bytes, change[0], change[1]);
            try std.testing.expect(!std.mem.eql(u8, workflow_file.bytes, changed));
            try project.dir.writeFile(io, .{ .sub_path = workflow_file.mapping.destination, .data = changed });
        }
        var runtime: Runtime = undefined;
        runtime.init(io, std.testing.allocator, project.dir, .{});
        defer runtime.deinit();
        try std.testing.expectEqual(index == 0, runtime.boot == .ready);
        if (index == 0) {
            // Exercise the existing registry's cross-owner checks, with no model
            // provider or workflow invocation. No parallel contract is constructed.
            try std.testing.expect(runtime.native.registry.validate());
            // Every operation implementation the assembly holds is registered exactly once, bound to that very
            // implementation, and no two share an id.
            inline for (std.meta.fields(@TypeOf(runtime.native.ops))) |field| {
                const id = comptime if (@hasDecl(field.type, "Action")) field.type.Action.contract.id else field.type.contract.id;
                var registered: usize = 0;
                for (runtime.native.entries) |entry| {
                    if (!std.mem.eql(u8, entry.contract.id, id)) continue;
                    registered += 1;
                    try std.testing.expect(entry.binding.context == @as(?*anyopaque, &@field(runtime.native.ops, field.name)));
                }
                try std.testing.expectEqual(@as(usize, 1), registered);
            }
            // The request operations keep their own tables, derived from their structs: a selectable operation has
            // one entry row and a stage context one stage row, each bound to that very field, and no implementation
            // is in the other table. The stage rows follow the kernel's stages in order.
            const requests = &runtime.native.model_requests;
            inline for (std.meta.fields(@TypeOf(requests.selectable))) |field| {
                const id = comptime field.type.contract.id;
                const address: ?*anyopaque = &@field(requests.selectable, field.name);
                var registered: usize = 0;
                for (requests.entries) |row| {
                    if (!std.mem.eql(u8, row.contract.id, id)) continue;
                    registered += 1;
                    try std.testing.expect(row.binding.context == address);
                }
                try std.testing.expectEqual(@as(usize, 1), registered);
                for (requests.request_stages) |row| try std.testing.expect(!std.mem.eql(u8, row.contract.id, id));
            }
            const kernel_stages = std.enums.values(@import("../../../src/domain/model_request_kernel.zig").Stage);
            inline for (std.meta.fields(@TypeOf(requests.stages))) |field| {
                const id = comptime field.type.contract.id;
                const address: ?*anyopaque = &@field(requests.stages, field.name);
                var registered: usize = 0;
                for (requests.request_stages) |row| {
                    if (!std.mem.eql(u8, row.contract.id, id)) continue;
                    registered += 1;
                    try std.testing.expect(row.binding.context == address);
                    try std.testing.expectEqualStrings(field.name, @tagName(row.stage));
                }
                try std.testing.expectEqual(@as(usize, 1), registered);
                for (requests.entries) |row| try std.testing.expect(!std.mem.eql(u8, row.contract.id, id));
            }
            for (kernel_stages, requests.request_stages) |stage_tag, row| try std.testing.expectEqual(stage_tag, row.stage);
            const graph = runtime.boot.ready.workflows.registry().resolve(.{ .bytes = choice.workflow_id }).?;
            // A registered native request remains forbidden inside active
            // composition, even when its ordinary data contract still matches.
            const InvalidSelection = enum { unknown_part, ordinary_request, missing_schema };
            for ([_]InvalidSelection{ .unknown_part, .ordinary_request, .missing_schema }) |fault| {
                var invalid_graph = graph.*;
                const steps = try a.dupe(@import("../../../src/domain/workflow_compilation.zig").CompiledStep, graph.authority.steps);
                invalid_graph.authority.steps = steps;
                var changed_part = false;
                for (steps) |*step| {
                    if (fault == .missing_schema and !@import("../../../src/domain/workflow_model.zig").startsRequest(step.*)) continue;
                    const parameters = try a.dupe(@import("../../../src/domain/workflow_compilation.zig").CompiledParameter, step.parameters);
                    for (parameters, 0..) |*parameter, parameter_index| {
                        if (!std.mem.eql(u8, parameter.id.bytes, if (fault == .missing_schema) "result-schema" else "composition-part")) continue;
                        if (fault == .ordinary_request) {
                            parameter.id.bytes = "result-schema";
                            parameter.value = .{ .resource = .{ .bytes = "extraction-schema" } };
                        } else if (fault == .missing_schema) {
                            std.mem.copyForwards(@import("../../../src/domain/workflow_compilation.zig").CompiledParameter, parameters[parameter_index .. parameters.len - 1], parameters[parameter_index + 1 ..]);
                        } else parameter.value = .{ .string = "unknown-part" };
                        step.parameters = if (fault == .missing_schema) parameters[0 .. parameters.len - 1] else parameters;
                        changed_part = true;
                        break;
                    }
                    if (changed_part) break;
                }
                try std.testing.expect(changed_part);
                try std.testing.expectError(error.WorkflowGraphCompileInvalid, @import("../../../src/domain/workflow_graph_validation.zig").validate(a, &.{invalid_graph}, &runtime.native.registry, null));
            }
            const protocol = for (captured.files) |file| {
                if (std.mem.eql(u8, file.mapping.source, "design/workflows/spec/protocol.prompt.md")) break file.bytes;
            } else return error.MissingProtocolPrompt;
            var model_requests: usize = 0;
            for (graph.authority.steps) |step| {
                if (step.model == null) continue;
                model_requests += 1;
                const prompt_id = for (step.parameters) |parameter| {
                    if (std.mem.eql(u8, parameter.id.bytes, "protocol-prompt")) break parameter.value.resource;
                } else return error.MissingProtocolPrompt;
                const resource = for (graph.authority.resources) |resource| {
                    if (std.mem.eql(u8, resource.id.bytes, prompt_id.bytes)) break resource;
                } else return error.MissingProtocolPrompt;
                try std.testing.expectEqualStrings(protocol, resource.content.prompt);
            }
            try std.testing.expect(model_requests > 0);
            var missing_schema = runtime.native.registry;
            missing_schema.data_schemas = &.{};
            try std.testing.expect(!missing_schema.validate());
            var duplicate = runtime.native.registry;
            const entries = try a.alloc(@TypeOf(duplicate.operations[0]), duplicate.operations.len + 1);
            @memcpy(entries[0..duplicate.operations.len], duplicate.operations);
            entries[duplicate.operations.len] = duplicate.operations[0];
            duplicate.operations = entries;
            try std.testing.expect(!duplicate.validate());
        }
    }
}

test "shared production runtime preserves deferred environment capture and isolated snapshots" {
    const Runtime = @import("../../../src/composition/root.zig").Runtime;
    const io = std.testing.io;
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const choice = try c.parse(a, @embedFile("../../e2e/wf-001-hello-world/node-vitest/workflow.case.json"));
    const captured = try fixture.capture(io, a, .cwd(), choice);
    var project = std.testing.tmpDir(.{});
    defer project.cleanup();
    try materializeQuiet(io, project.dir, captured);
    const target = try configured(a, captured);
    const variable = @import("../../../src/adapters/system/provider_api_key_source.zig").variable(target.family);
    for ([_]?[]const u8{ null, "", "invalid key", "isolated-credential" }) |raw| {
        inline for (.{ false, true }) |from_environment| {
            var environment: std.process.Environ.Map = .init(std.testing.allocator);
            defer environment.deinit();
            if (from_environment) {
                if (raw) |bytes| try environment.put(variable, bytes);
            } else {
                // A direct missing/invalid credential cannot use an ambient key.
                try environment.put(variable, "ambient-credential");
            }
            var runtime: Runtime = undefined;
            runtime.init(io, std.testing.allocator, project.dir, .{});
            defer runtime.deinit();
            try std.testing.expect(runtime.boot == .ready);
            var invocation = runtime.invocation(&.{ choice.workflow_id, "--feature", choice.feature, "--reference", choice.reference }, if (from_environment)
                .{ .environment = &environment }
            else
                .{ .snapshots = try familySnapshots(target.family, raw) });
            defer invocation.deinit();
            if (from_environment) try std.testing.expect(runtime.provider_runtime.authorization.materials.get(target.family).* == .unavailable);
            const bindings = invocation.bindings();
            try std.testing.expectEqual(.ok, bindings.invokeValidateOperationRegistry());
            try std.testing.expectEqual(.ok, bindings.invokeParseInvocation());
            try std.testing.expectEqual(.ok, bindings.invokeSelectWorkflow());
            try std.testing.expectEqual(.ok, bindings.invokePrepareWorkflow());
            try std.testing.expect(runtime.provider_runtime.provider != null);
            const material = runtime.provider_runtime.authorization.materials.get(target.family).*;
            const valid = if (raw) |bytes| std.mem.eql(u8, bytes, "isolated-credential") else false;
            try std.testing.expectEqual(valid, material == .ready);
            if (valid) {
                try environment.put(variable, "changed-credential");
                try std.testing.expectEqualStrings(raw.?, material.ready.bytes);
            }
            // Preparation exercises production binding without invoking HTTP.
        }
    }
}

test "production E2E binding honors configured models and cannot succeed without real credentials" {
    const io = std.testing.io;
    var catalogue_arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer catalogue_arena.deinit();
    const shipped = try fixture.capture(io, catalogue_arena.allocator(), .cwd(), try c.parse(catalogue_arena.allocator(), @embedFile("../../e2e/wf-001-hello-world/node-vitest/workflow.case.json")));
    const catalogue_bytes = for (shipped.files) |file| {
        if (std.mem.endsWith(u8, file.mapping.destination, ".sddproviders.json")) break file.bytes;
    } else return error.MissingProviderCatalogue;
    const catalogue = try std.json.parseFromSliceLeaky(std.json.Value, catalogue_arena.allocator(), catalogue_bytes, .{});
    // Every entry the shipped catalogue offers is honored as configured, and
    // none can succeed without its family's real credential.
    var entries: usize = 0;
    for (catalogue.object.get("providers").?.array.items) |provider_entry| for (provider_entry.object.get("models").?.array.items) |model_entry| {
        entries += 1;
        const provider = provider_entry.object.get("provider").?.string;
        const model = model_entry.object.get("model").?.string;
        var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer arena.deinit();
        const a = arena.allocator();
        const choice = try c.parse(a, @embedFile("../../e2e/wf-001-hello-world/node-vitest/workflow.case.json"));
        const captured = try fixture.capture(io, a, .cwd(), choice);
        var project = std.testing.tmpDir(.{});
        defer project.cleanup();
        try materializeQuiet(io, project.dir, captured);
        var model_config = try std.json.parseFromSliceLeaky(std.json.Value, a, captured.config, .{});
        for (model_config.object.get("models").?.object.get("slots").?.object.values()) |*slot| {
            try slot.object.put(a, "provider", .{ .string = provider });
            try slot.object.put(a, "model", .{ .string = model });
            // Omitted effort is valid for every registered model.
            _ = slot.object.swapRemove("reasoningEffort");
        }
        try model_config.object.getPtr("logs").?.object.put(a, "console", .{ .bool = false });
        try project.dir.writeFile(io, .{ .sub_path = ".sddtoolkit.json", .data = try std.json.Stringify.valueAlloc(a, model_config, .{}) });
        var report: c.Report = .{ .started_at_utc = "2026-09-11T00:00:00Z", .status = .input_invalid };
        var evidence_run = std.testing.tmpDir(.{});
        defer evidence_run.cleanup();
        const store: @import("../evidence.zig").Store = .{ .io = io, .allocator = a, .run = evidence_run.dir, .secrets = &.{} };
        const output = try @import("../e2e/invoke.zig").run(io, a, project.dir, choice, captured, .initFill(null), store, &report, .{ .purpose = .whole_workflow });
        try std.testing.expect(output == null);
        try std.testing.expectEqual(.live, report.origin);
        try std.testing.expectEqual(.workflow_failed, report.status);
        try std.testing.expectEqual(.failed, report.workflow_outcome.?);
        try std.testing.expectEqualStrings("failed", report.diagnostic.?);
        try std.testing.expectEqualStrings("authentication_failed", report.provider_diagnostic.?);
        try std.testing.expectEqual(@as(usize, 0), report.model_calls);
        try std.testing.expectEqualStrings(model, report.models[0].model);
        try std.testing.expectEqualStrings(provider, report.models[0].provider);
        const events = try @import("../files.zig").read(io, a, evidence_run.dir, report.events_file.?);
        try std.testing.expect(std.mem.indexOf(u8, events, "authentication_failed") != null);
        try std.testing.expect(report.last_model_call == null);
        try std.testing.expect(report.evaluation_inputs == null);
        try std.testing.expectError(error.FileNotFound, project.dir.access(io, "specs/hello-world/spec.md", .{}));
        try fixture.verifySources(io, a, .cwd(), captured);
    };
    try std.testing.expect(entries != 0);
}

test "evaluation source capture accounts every selected reference and remains immutable" {
    const io = std.testing.io;
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var repository = std.testing.tmpDir(.{});
    defer repository.cleanup();
    try repository.dir.writeFile(io, .{ .sub_path = "config.json", .data = "config" });
    try repository.dir.writeFile(io, .{ .sub_path = "source.md", .data = "New UTC requirement.\n" });
    try writeEvaluation(io, repository.dir);
    const captured = try fixture.capture(io, a, repository.dir, selected);
    try std.testing.expectEqualStrings("New UTC requirement.\n", captured.evaluation.sources[0].text);
    try fixture.validateEvaluationSources(a, captured, "references/", "first");
    try std.testing.expectError(error.EvaluationSourceMismatch, fixture.validateEvaluationSources(a, captured, "references", "other"));
    var extra = captured;
    extra.files = &.{ captured.files[0], .{ .mapping = .{ .source = "extra.md", .destination = "references/first/extra.md" }, .bytes = "Unrepresented requirement." } };
    try std.testing.expectError(error.EvaluationSourceMismatch, fixture.validateEvaluationSources(a, extra, "references", "first"));
    // Equal counts must not hide one source duplicated and another omitted.
    extra.evaluation.case.sources = &.{ .{ .id = "source", .path = "source.md" }, .{ .id = "other", .path = "other.md" } };
    extra.evaluation.sources = &.{ captured.evaluation.sources[0], .{ .id = "other", .text = "Other requirement." } };
    extra.files = &.{ captured.files[0], .{ .mapping = .{ .source = "source.md", .destination = "references/first/duplicate.md" }, .bytes = captured.files[0].bytes } };
    try std.testing.expectError(error.EvaluationSourceMismatch, fixture.validateEvaluationSources(a, extra, "references", "first"));
    try repository.dir.writeFile(io, .{ .sub_path = "source.md", .data = "Changed later." });
    try std.testing.expectEqualStrings("New UTC requirement.\n", captured.evaluation.sources[0].text);
    try std.testing.expectError(error.FixtureChanged, fixture.verifySources(io, a, repository.dir, captured));
}

test "published artifact replacement cannot be graded as the generating execution" {
    const io = std.testing.io;
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var project = std.testing.tmpDir(.{});
    defer project.cleanup();
    const paths = try resolve(a);
    const prepared = try preparedOutput(a, paths);
    inline for (expected) |artifact| {
        const path = paths.get(@field(artifacts.Artifact, @tagName(artifact))).project_relative;
        try project.dir.createDirPath(io, std.fs.path.dirname(path).?);
        try project.dir.writeFile(io, .{ .sub_path = path, .data = "published bytes\n" });
    }
    const first = try oracle.inspect(io, a, project.dir, .ok, .{ .confirmed = &prepared }, &expected, paths);
    try std.testing.expectEqualStrings("published bytes\n", first.specification_bytes.?);
    try project.dir.writeFile(io, .{ .sub_path = paths.get(.specification).project_relative, .data = "An unrelated replacement." });
    const changed = try oracle.inspect(io, a, project.dir, .ok, .{ .confirmed = &prepared }, &expected, paths);
    try std.testing.expectEqual(.artifact_changed, changed.status);
    try std.testing.expect(changed.specification_bytes == null);
    try std.testing.expectEqualStrings("published bytes\n", first.specification_bytes.?);
}

test "publication handoff captures poor output for adjudication without changing workflow authority" {
    const io = std.testing.io;
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const choice = try c.parse(a, @embedFile("../../e2e/wf-001-hello-world/node-vitest/workflow.case.json"));
    const captured = try fixture.capture(io, a, .cwd(), choice);
    const evaluation = @import("../e2e/evaluation.zig");
    var report: c.Report = .{ .started_at_utc = "2026-09-11T00:00:00Z", .execution_id = "run-123", .expected_outcome = .publication, .evaluation_case_id = captured.evaluation.case.id, .status = .generated, .workflow_outcome = .ok, .publication_check = .passed, .specification = "specs/hello-world/spec.md", .models = &.{.{ .slot = "spec_generation", .provider = "aws-bedrock", .model = "openai.gpt-oss-20b-1:0" }} };
    const inputs = try evaluation.inputs(a, report, captured.evaluation, "Readable but poor output.", "run-123");
    report.evaluation_inputs = inputs;
    try std.testing.expectEqualStrings("Readable but poor output.", inputs.specification);
    try std.testing.expectEqualStrings("run-123", inputs.generation.execution_id.?);
    try std.testing.expectEqual(.live_generation, inputs.generation.origin);
    for ([_]@import("../../../src/domain/workflow.zig").OutcomeTag{ .failed, .invalid, .blocked, .cancelled, .needs_user }) |outcome| {
        var failed = report;
        failed.workflow_outcome = outcome;
        try std.testing.expectError(error.GenerationNotCompleted, evaluation.inputs(a, failed, captured.evaluation, "stale output", "run-124"));
    }
    // The capture is evidence for adjudication; it changes no workflow state.
    try std.testing.expectEqual(.generated, report.status);
    try std.testing.expectEqual(.ok, report.workflow_outcome.?);
    try std.testing.expectEqualStrings(captured.evaluation.rubric_bytes, inputs.rubric_bytes);
    const terminal = try @import("../e2e/report.zig").terminal(a, report, "runs", "sample");
    try std.testing.expect(std.mem.indexOf(u8, terminal, "Specification publication: passed") != null);
    try std.testing.expect(std.mem.indexOf(u8, terminal, "score") == null);
}

test "one dated E2E directory retains one isolated project per invocation" {
    const io = std.testing.io;
    var parent = std.testing.tmpDir(.{});
    defer parent.cleanup();
    const first = try run_directory.Run.create(io, parent.dir);
    defer first.close(io);
    const second = try run_directory.Run.create(io, parent.dir);
    defer second.close(io);
    try std.testing.expect(!std.mem.eql(u8, &first.name, &second.name));
    try first.project.writeFile(io, .{ .sub_path = "spec.md", .data = "first" });
    try std.testing.expectError(error.FileNotFound, second.project.access(io, "spec.md", .{}));
    try std.testing.expectError(error.FileNotFound, first.dir.access(io, "case-00", .{}));
    const name = run_directory.directoryName("2026-09-10T09:08:07Z".*, @splat(0x11));
    try std.testing.expectEqualStrings("2026-09-10T09-08-07Z-11111111111111111111111111111111", &name);
    const concurrent = run_directory.directoryName("2026-09-10T09:08:07Z".*, @splat(0x22));
    try std.testing.expect(!std.mem.eql(u8, &name, &concurrent));
}

test "fixture copy preserves declared reference bytes and rejects preseeded output and aliases" {
    const io = std.testing.io;
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var repository = std.testing.tmpDir(.{});
    defer repository.cleanup();
    var project = std.testing.tmpDir(.{});
    defer project.cleanup();
    try repository.dir.writeFile(io, .{ .sub_path = "config.json", .data = "declared config" });
    try repository.dir.writeFile(io, .{ .sub_path = "source.md", .data = "The library renews a loan.\n" });
    try writeEvaluation(io, repository.dir);
    const captured = try fixture.capture(io, a, repository.dir, selected);
    try materializeQuiet(io, project.dir, captured);
    const copy = try project.dir.readFileAlloc(io, "references/first/source.md", a, .limited(1024));
    try std.testing.expectEqualStrings("The library renews a loan.\n", copy);
    try fixture.verifySources(io, a, repository.dir, captured);
    try fixture.validateOutputs(captured, .{ .specs = "outputs", .archive = "archive", .workflows = "engine" }, a);
    var forged = captured;
    forged.files = &.{.{ .mapping = .{ .source = "source.md", .destination = "outputs/chosen/spec.md" }, .bytes = "stale" }};
    try std.testing.expectError(error.FixtureContainsWorkflowOutput, fixture.validateOutputs(forged, .{ .specs = "outputs", .archive = "archive", .workflows = "engine" }, a));
    try repository.dir.writeFile(io, .{ .sub_path = "source.md", .data = "changed" });
    try std.testing.expectError(error.FixtureChanged, fixture.verifySources(io, a, repository.dir, captured));
    try repository.dir.symLink(io, "source.md", "alias.md", .{});
    var aliased = selected;
    aliased.files = &.{.{ .source = "alias.md", .destination = "references/first/source.md" }};
    try std.testing.expectError(error.InputUnavailable, fixture.capture(io, a, repository.dir, aliased));
}

fn resolve(a: std.mem.Allocator) !artifacts.FeaturePaths {
    const feature = try @import("../../../src/domain/feature_directory.zig").validate(a, .{ .bytes = "chosen" }, .{ .specs = "outputs", .archive = "archive" });
    return artifacts.resolveFeaturePaths(a, .{ .specs = "outputs", .archive = "archive", .workflows = "engine" }, feature);
}

test "E2E oracle requires actual publication and every expected file" {
    const io = std.testing.io;
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var project = std.testing.tmpDir(.{});
    defer project.cleanup();
    const paths = try resolve(a);
    const prepared = try preparedOutput(a, paths);
    try std.testing.expectEqual(.publication_missing, (try oracle.inspect(io, a, project.dir, .ok, .not_observed, &expected, paths)).status);
    try std.testing.expectEqual(.artifact_missing, (try oracle.inspect(io, a, project.dir, .ok, .{ .confirmed = &prepared }, &expected, paths)).status);
    inline for (expected) |artifact| {
        const path = paths.get(@field(artifacts.Artifact, @tagName(artifact))).project_relative;
        try project.dir.createDirPath(io, std.fs.path.dirname(path).?);
        try project.dir.writeFile(io, .{ .sub_path = path, .data = "published bytes\n" });
    }
    try std.testing.expectEqual(.publication_missing, (try oracle.inspect(io, a, project.dir, .ok, .not_observed, &expected, paths)).status);
    try std.testing.expectEqual(.publication_missing, (try oracle.inspect(io, a, project.dir, .needs_user, .not_observed, &expected, paths)).status);
    const passed = try oracle.inspect(io, a, project.dir, .ok, .{ .confirmed = &prepared }, &expected, paths);
    try std.testing.expectEqual(.generated, passed.status);
    try std.testing.expectEqualStrings("outputs/chosen/spec.md", passed.specification.?);
    const outcomes = [_]@import("../../../src/domain/workflow.zig").OutcomeTag{ .failed, .invalid, .blocked, .cancelled, .needs_user, .more };
    const statuses = [_]c.Status{ .workflow_failed, .workflow_invalid, .workflow_blocked, .workflow_cancelled, .awaiting_clarification, .workflow_failed };
    for (outcomes, statuses) |outcome, status| {
        const result = try oracle.inspect(io, a, project.dir, outcome, .{ .confirmed = &prepared }, &expected, paths);
        try std.testing.expectEqual(status, result.status);
        if (outcome == .needs_user) {
            try std.testing.expectEqualStrings("outputs/chosen/spec.md", result.specification.?);
            try std.testing.expect(result.specification_bytes == null);
        } else try std.testing.expect(result.specification == null);
    }
    try project.dir.deleteFile(io, paths.get(.clarification_state).project_relative);
    const missing = try oracle.inspect(io, a, project.dir, .ok, .{ .confirmed = &prepared }, &expected, paths);
    try std.testing.expectEqual(.artifact_missing, missing.status);
    try std.testing.expectEqual(.clarification_state, missing.missing_artifact.?);
    try std.testing.expect(missing.specification == null);
    try std.testing.expectEqual(.artifact_missing, (try oracle.inspect(io, a, project.dir, .needs_user, .{ .confirmed = &prepared }, &expected, paths)).status);
}

test "the Plan oracle accepts only the confirmed plan on disk as confirmed, and gives every other outcome its own status" {
    const io = std.testing.io;
    const output = @import("../../../src/domain/workflow_output.zig");
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var project = std.testing.tmpDir(.{});
    defer project.cleanup();
    const paths = try resolve(a);
    const plan_path = paths.get(.plan).project_relative;
    var prepared = try preparedOutput(a, paths);
    const plan_file: output.File = .{ .target = .{ .artifact = .plan }, .bytes = "plan bytes\n" };
    prepared.files = &.{plan_file};
    try std.testing.expectEqual(.publication_missing, (try oracle.inspectPlan(io, a, project.dir, .ok, .not_observed, paths)).status);
    // A publication that names no plan is none, and a plan the engine confirmed but the disk lacks is missing.
    prepared.files = &.{.{ .target = .{ .artifact = .specification }, .bytes = "plan bytes\n" }};
    try std.testing.expectEqual(.publication_missing, (try oracle.inspectPlan(io, a, project.dir, .ok, .{ .confirmed = &prepared }, paths)).status);
    prepared.files = &.{plan_file};
    try std.testing.expectEqual(.artifact_missing, (try oracle.inspectPlan(io, a, project.dir, .ok, .{ .confirmed = &prepared }, paths)).status);
    try project.dir.createDirPath(io, std.fs.path.dirname(plan_path).?);
    // An empty file is unreadable, and bytes other than the confirmed ones are a changed artifact.
    try project.dir.writeFile(io, .{ .sub_path = plan_path, .data = "" });
    try std.testing.expectEqual(.artifact_unreadable, (try oracle.inspectPlan(io, a, project.dir, .ok, .{ .confirmed = &prepared }, paths)).status);
    try project.dir.writeFile(io, .{ .sub_path = plan_path, .data = "other bytes\n" });
    try std.testing.expectEqual(.artifact_changed, (try oracle.inspectPlan(io, a, project.dir, .ok, .{ .confirmed = &prepared }, paths)).status);
    try project.dir.writeFile(io, .{ .sub_path = plan_path, .data = "plan bytes\n" });
    const passed = try oracle.inspectPlan(io, a, project.dir, .ok, .{ .confirmed = &prepared }, paths);
    try std.testing.expectEqual(.generated, passed.status);
    try std.testing.expectEqualStrings(plan_path, passed.plan.?);
    // A run that ends otherwise names no plan, however the disk looks: a plan never comes of a run that did not end `ok`.
    const outcomes = [_]@import("../../../src/domain/workflow.zig").OutcomeTag{ .failed, .invalid, .blocked, .cancelled, .needs_user, .more };
    const statuses = [_]c.Status{ .workflow_failed, .workflow_invalid, .workflow_blocked, .workflow_cancelled, .workflow_failed, .workflow_failed };
    for (outcomes, statuses) |outcome, status| {
        const result = try oracle.inspectPlan(io, a, project.dir, outcome, .{ .confirmed = &prepared }, paths);
        try std.testing.expectEqual(status, result.status);
        try std.testing.expect(result.plan == null);
    }
}

test "the Plan command never succeeds, however completely its run published, and reports why and where the plan is" {
    const io = std.testing.io;
    const plan_cli = @import("../e2e/plan_cli.zig");
    for ([_]c.Status{ .generated, .workflow_failed }) |status| {
        var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer arena.deinit();
        const a = arena.allocator();
        var dir = std.testing.tmpDir(.{});
        defer dir.cleanup();
        const output = try @import("../e2e/report.zig").Output.reserve(io, dir.dir);
        defer output.close(io);
        const stdout = try dir.dir.createFile(io, "MOCK-stdout.txt", .{ .read = true });
        defer stdout.close(io);
        const stderr = try dir.dir.createFile(io, "MOCK-stderr.txt", .{ .read = true });
        defer stderr.close(io);
        const evidence: c.Report = .{ .started_at_utc = "2026-12-02T00:00:00Z", .status = status, .workflow_outcome = if (status == .generated) .ok else .failed, .publication_check = if (status == .generated) .passed else .not_run };
        const plan: ?[]const u8 = if (status == .generated) "specs/x/plan.md" else null;
        try std.testing.expect(!try plan_cli.finish(io, a, output, evidence, plan, "zig-out/e2e-plan", "run", stdout, stderr));
        // The terminal text names the plan, says none is accepted and writes nothing to the error stream.
        const printed = try dir.dir.readFileAlloc(io, "MOCK-stdout.txt", a, .limited(64 * 1024));
        try std.testing.expect(std.mem.indexOf(u8, printed, "Plan acceptance: not assessed") != null);
        try std.testing.expectEqual(status == .generated, std.mem.indexOf(u8, printed, "Plan: zig-out/e2e-plan/run/project/specs/x/plan.md") != null);
        try std.testing.expectEqual(@as(usize, 0), (try dir.dir.readFileAlloc(io, "MOCK-stderr.txt", a, .limited(1024))).len);
        // The retained report is the Plan report, which names no specification.
        const retained = try dir.dir.readFileAlloc(io, "report.json", a, .limited(1024 * 1024));
        try std.testing.expect(std.mem.indexOf(u8, retained, "\"schema\": \"plan-e2e-report/v2\"") != null);
        try std.testing.expect(std.mem.indexOf(u8, retained, "\"specification\"") == null);
    }
}

test "clarification reports are ungraded normal pauses with registered IDs and paths" {
    const io = std.testing.io;
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var dir = std.testing.tmpDir(.{});
    defer dir.cleanup();
    const output = try @import("../e2e/report.zig").Output.reserve(io, dir.dir);
    defer output.close(io);
    const id = @import("../../../src/domain/clarification_inputs.zig").Id.parse("S02").?;
    const report: c.Report = .{ .started_at_utc = "2026-09-16T00:00:00Z", .expected_outcome = .clarification, .status = .awaiting_clarification, .workflow_outcome = .needs_user, .publication_check = .passed, .specification = "outputs/chosen/spec.md", .admission_audit = .{ .sources = &.{}, .checks = &.{}, .complete = true }, .admission_escape = .{ .status = .measured }, .clarifications = &.{.{ .id = id, .path = try @import("../../../src/domain/workflow_output.zig").path(a, try resolve(a), .{ .form = id }) }} };
    try output.save(io, a, report);
    const bytes = try @import("../files.zig").read(io, a, dir.dir, "report.json");
    const retained = try @import("../contracts.zig").decode(c.Report, a, bytes);
    try std.testing.expectEqualDeep(report.clarifications, retained.clarifications);
    try std.testing.expectEqual(.passed, retained.publication_check);
    try std.testing.expect(retained.diagnostic == null and retained.evaluation_inputs == null and retained.specification != null);
    try std.testing.expect(try @import("../e2e/acceptance.zig").commandSucceeded(a, retained));
    try std.testing.expectEqual(.passed, retained.acceptance);
    var unexpected = retained;
    unexpected.expected_outcome = .publication;
    try std.testing.expect(!try @import("../e2e/acceptance.zig").commandSucceeded(a, unexpected));
    const markdown = try @import("../files.zig").read(io, a, dir.dir, "report.md");
    const terminal = try @import("../e2e/report.zig").terminal(a, report, "runs", "example");
    for ([_][]const u8{ markdown, terminal }) |rendered| {
        try std.testing.expect(std.mem.indexOf(u8, rendered, "Awaiting clarification") != null);
        try std.testing.expect(std.mem.indexOf(u8, rendered, "S02") != null);
        try std.testing.expect(std.mem.indexOf(u8, rendered, "outputs/chosen/clarify/S02.md") != null);
        try std.testing.expect(std.mem.indexOf(u8, rendered, "publication: passed") != null);
        try std.testing.expect(std.mem.indexOf(u8, rendered, "Engine/harness error") == null);
    }
}

test "failure reports preserve separate engine provider and model evidence" {
    const io = std.testing.io;
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var dir = std.testing.tmpDir(.{});
    defer dir.cleanup();
    const output = try @import("../e2e/report.zig").Output.reserve(io, dir.dir);
    defer output.close(io);
    const report: c.Report = .{
        .started_at_utc = "2026-09-11T00:00:00Z",
        .execution_id = "run-failed",
        .case_source = "chosen.case.json",
        .status = .workflow_failed,
        .workflow_outcome = .failed,
        .diagnostic = "ENGINE_REJECTION",
        .retry_error = .{ .operation_instance_id = .{ .bytes = "request-account" }, .retry_limit = 4, .completed_executions = 5, .reason = .retry_limit, .defect = null, .stage = "advance-attempt" },
        .provider_diagnostic = "output_limit",
        .model_diagnostic = "InvalidModelEnvelope",
        .json_error = .{ .reason = .SyntaxError, .location = .{ .byte_offset = 9, .line = 2, .column = 8 } },
        .schema_error = .{ .reason = .missing_required_property, .path = "/statements/0/content/kind" },
        .candidate_error = .{ .token_classifications = .{
            .choices = .{ .outcome = .claims, .decisions = &.{ .preserve, .irrelevant } },
            .observed = &.{},
            .scope = .{ .state_id = .{ .bytes = "current-state" }, .chunk_id = .{ .bytes = "chunk-2" } },
            .revision = 3,
            .issues = .{ .missing = &.{.{ .source_id = .{ .ordinal = 2 }, .extractor_id = .markdown_inline_code_v1, .ordinal = 7 }}, .duplicate = &.{}, .unknown = &.{}, .forbidden = &.{} },
        } },
        .last_model_usage = @import("../../../src/domain/llm_provider_operation.zig").ProviderUsage.init(100, 512, 612).?,
    };
    try output.save(io, a, report);
    const bytes = try @import("../files.zig").read(io, a, dir.dir, "report.json");
    const retained = try @import("../contracts.zig").decode(c.Report, a, bytes);
    try std.testing.expectEqualStrings("ENGINE_REJECTION", retained.diagnostic.?);
    try std.testing.expectEqualStrings("output_limit", retained.provider_diagnostic.?);
    try std.testing.expectEqualStrings("InvalidModelEnvelope", retained.model_diagnostic.?);
    try std.testing.expectEqualDeep(report.json_error, retained.json_error);
    try std.testing.expectEqualDeep(report.retry_error, retained.retry_error);
    try std.testing.expectEqualDeep(report.schema_error, retained.schema_error);
    try std.testing.expectEqualDeep(report.candidate_error, retained.candidate_error);
    try std.testing.expectEqualStrings("run-failed", retained.execution_id.?);
    try std.testing.expect(retained.evaluation_inputs == null);
    const view = try @import("../files.zig").read(io, a, dir.dir, "report.md");
    try std.testing.expect(std.mem.indexOf(u8, view, "provider stopped generation at its output limit") != null);
    try std.testing.expect(std.mem.indexOf(u8, view, "100 input + 512 output = 612 tokens") != null);
    try std.testing.expect(std.mem.indexOf(u8, view, "The harness makes no judge call.") != null);
    const terminal = try @import("../e2e/report.zig").terminal(a, report, "runs", "example");
    for ([_][]const u8{ view, terminal }) |rendered|
        try std.testing.expect(std.mem.indexOf(u8, rendered, "JSON error: SyntaxError at line 2, column 8 (byte offset 9)") != null);
    const diagnostic = try std.json.Stringify.valueAlloc(a, report.candidate_error.?, .{});
    for ([_][]const u8{ view, terminal }) |rendered| try std.testing.expect(std.mem.indexOf(u8, rendered, diagnostic) != null);
    const schema_diagnostic = try std.json.Stringify.valueAlloc(a, report.schema_error.?, .{});
    for ([_][]const u8{ view, terminal }) |rendered| try std.testing.expect(std.mem.indexOf(u8, rendered, schema_diagnostic) != null);
    const retry_diagnostic = try std.json.Stringify.valueAlloc(a, report.retry_error.?, .{});
    for ([_][]const u8{ view, terminal }) |rendered| try std.testing.expect(std.mem.indexOf(u8, rendered, retry_diagnostic) != null);
    try std.testing.expect(std.mem.indexOf(u8, terminal, "runs/example/report.json") != null);
    try std.testing.expectError(error.PathAlreadyExists, @import("../e2e/report.zig").Output.reserve(io, dir.dir));
}

test "completed E2E reports retain the exact captured adjudication inputs" {
    const io = std.testing.io;
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const choice = try c.parse(a, @embedFile("../../e2e/wf-001-hello-world/node-vitest/workflow.case.json"));
    var captured = try fixture.capture(io, a, .cwd(), choice);
    captured.evaluation.rubric.pass_threshold_percent = 75.5;
    captured.evaluation.rubric_bytes = try std.json.Stringify.valueAlloc(a, captured.evaluation.rubric, .{});
    var report: c.Report = .{
        .started_at_utc = "2026-10-11T00:00:00Z",
        .execution_id = "MOCK-published-run",
        .expected_outcome = .publication,
        .evaluation_case_id = captured.evaluation.case.id,
        .status = .generated,
        .workflow_outcome = .ok,
        .publication_check = .passed,
        .specification = "MOCK-feature/spec.md",
        .models = &.{.{ .slot = "MOCK-slot", .provider = "aws-bedrock", .model = "openai.gpt-oss-20b-1:0" }},
    };
    report.evaluation_inputs = try @import("../e2e/evaluation.zig").inputs(a, report, captured.evaluation, "MOCK published specification", report.execution_id.?);
    var dir = std.testing.tmpDir(.{});
    defer dir.cleanup();
    const output = try @import("../e2e/report.zig").Output.reserve(io, dir.dir);
    defer output.close(io);
    // The saver must release all of its own JSON and Markdown allocations.
    try output.save(io, std.testing.allocator, report);
    const retained = try @import("../contracts.zig").decode(c.Report, a, try @import("../files.zig").read(io, a, dir.dir, "report.json"));
    try std.testing.expectEqual(.generated, retained.status);
    try std.testing.expectEqualDeep(report.evaluation_inputs, retained.evaluation_inputs);
    try std.testing.expectEqual(@as(f64, 75.5), retained.evaluation_inputs.?.rubric.pass_threshold_percent.?);
    const markdown = try @import("../files.zig").read(io, a, dir.dir, "report.md");
    try std.testing.expect(std.mem.indexOf(u8, markdown, "The harness makes no judge call.") != null);
    try std.testing.expect(std.mem.indexOf(u8, markdown, "unresolved (") != null);
}

test "E2E report finalization preserves workflow outcomes and exposes write and sync failures" {
    const io = std.testing.io;
    const Fault = enum { none, json_write, markdown_write, sync, stderr_write };
    for ([_]c.Status{ .workflow_failed, .generated, .awaiting_clarification }) |status| {
        for (std.meta.tags(Fault)) |fault| {
            var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
            defer arena.deinit();
            const a = arena.allocator();
            var dir = std.testing.tmpDir(.{});
            defer dir.cleanup();
            var output = try @import("../e2e/report.zig").Output.reserve(io, dir.dir);
            defer output.close(io);
            switch (fault) {
                .json_write, .stderr_write => {
                    output.json.close(io);
                    output.json = try dir.dir.openFile(io, "report.json", .{ .mode = .read_only });
                },
                .markdown_write => {
                    output.markdown.close(io);
                    output.markdown = try dir.dir.openFile(io, "report.md", .{ .mode = .read_only });
                },
                .none, .sync => {},
            }
            const stdout = try dir.dir.createFile(io, "MOCK-stdout.txt", .{});
            defer stdout.close(io);
            var stderr = try dir.dir.createFile(io, "MOCK-stderr.txt", .{});
            defer stderr.close(io);
            if (fault == .stderr_write) {
                stderr.close(io);
                stderr = try dir.dir.openFile(io, "MOCK-stderr.txt", .{ .mode = .read_only });
            }
            const report: c.Report = if (status == .awaiting_clarification)
                try @import("../e2e/acceptance_test.zig").pause(a)
            else if (status == .generated)
                try @import("../e2e/acceptance_test.zig").completed(a)
            else
                .{ .started_at_utc = "2026-10-11T00:00:00Z", .expected_outcome = .publication, .status = .workflow_failed, .workflow_outcome = .failed, .diagnostic = "WorkflowTokenBudgetExceeded", .terminal_rejection = .{ .kind = .token_budget, .detail = "WorkflowTokenBudgetExceeded" } };
            // Override only the standard file-sync operation; all other I/O
            // retains its real test implementation and original context.
            var vtable = io.vtable.*;
            if (fault == .sync) vtable.fileSync = struct {
                fn fail(_: ?*anyopaque, _: std.Io.File) std.Io.File.SyncError!void {
                    return error.NoSpaceLeft;
                }
            }.fail;
            const selected_io: std.Io = .{ .userdata = io.userdata, .vtable = &vtable };
            const result = @import("../e2e/cli.zig").finish(selected_io, a, output, report, "MOCK-runs", "MOCK-run", stdout, stderr);
            const succeeded = if (fault == .stderr_write) blk: {
                try std.testing.expectError(error.NotOpenForWriting, result);
                break :blk false;
            } else try result;
            try std.testing.expectEqual(fault == .none and status == .awaiting_clarification, succeeded);
            const terminal = try @import("../files.zig").read(io, a, dir.dir, "MOCK-stdout.txt");
            try std.testing.expect(std.mem.indexOf(u8, terminal, @tagName(status)) != null);
            if (status == .workflow_failed) {
                try std.testing.expect(std.mem.indexOf(u8, terminal, "WorkflowTokenBudgetExceeded") != null);
                try std.testing.expect(std.mem.indexOf(u8, terminal, "Runner rejection:") != null);
            }
            const failure = try @import("../files.zig").read(io, a, dir.dir, "MOCK-stderr.txt");
            if (fault == .none or fault == .stderr_write) {
                try std.testing.expectEqualStrings("", failure);
            } else {
                try std.testing.expect(std.mem.indexOf(u8, failure, "E2E report finalization failed:") != null);
                try std.testing.expect(std.mem.indexOf(u8, failure, "may be incomplete") != null);
                if (fault == .sync) try std.testing.expect(std.mem.indexOf(u8, failure, "NoSpaceLeft") != null);
            }
            if (fault != .json_write and fault != .stderr_write) {
                const retained = try @import("../contracts.zig").decode(c.Report, a, try @import("../files.zig").read(io, a, dir.dir, "report.json"));
                try std.testing.expectEqual(status, retained.status);
                try std.testing.expectEqualDeep(report.terminal_rejection, retained.terminal_rejection);
                try std.testing.expectEqualDeep(report.diagnostic, retained.diagnostic);
            }
        }
    }
}

test "retired protocol rejection stays associated with its call across later failures" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var snapshot: @import("../e2e/observation.zig").LastModelRejection = .{};
    defer snapshot.deinit(std.testing.allocator);
    const empty: c.Report = .{ .started_at_utc = "", .status = .workflow_failed, .workflow_outcome = .failed };
    var rejected = empty;
    rejected.model_diagnostic = "InvalidModelEnvelope";
    rejected.last_model_origin = .{ .request = .{ .value = 2 }, .attempt = .{ .value = 1 } };
    var key = "local_key".*;
    rejected.json_error = .{ .reason = .DuplicateField, .location = .{ .byte_offset = 437, .line = 1, .column = 438 }, .context = .{
        .path = "/statements/0",
        .key = &key,
        .first_occurrence = .{ .byte_offset = 16, .line = 1, .column = 17 },
        .repeated_occurrence = .{ .byte_offset = 426, .line = 1, .column = 427 },
    } };
    try snapshot.observe(std.testing.allocator, 5, rejected);
    // Transport retirement has removed the active decoder/payload slots.
    try snapshot.observe(std.testing.allocator, 5, empty);
    var exhausted = empty;
    exhausted.diagnostic = "RetryLimitExhausted";
    exhausted.retry_error = .{ .operation_instance_id = .{ .bytes = "account" }, .retry_limit = 4, .completed_executions = 5, .reason = .retry_limit, .defect = null };
    try snapshot.project(a, 5, &exhausted);
    try std.testing.expectEqualStrings("InvalidModelEnvelope", exhausted.model_diagnostic.?);
    try std.testing.expectEqualDeep(rejected.json_error, exhausted.json_error);
    @memset(&key, 'x');
    try std.testing.expectEqualStrings("local_key", snapshot.json_error.?.context.?.key.?);
    try std.testing.expectEqualStrings("local_key", exhausted.json_error.?.context.?.key.?);
    // A later call's schema error replaces the earlier syntax error.
    var path = "/items/0/kind".*;
    rejected.model_diagnostic = "missing_required_property";
    rejected.json_error = null;
    rejected.schema_error = .{ .reason = .missing_required_property, .path = &path };
    try snapshot.observe(std.testing.allocator, 6, rejected);
    @memset(&path, 'x');
    var later = empty;
    try snapshot.project(a, 6, &later);
    try std.testing.expect(later.json_error == null);
    try std.testing.expectEqualStrings("/items/0/kind", later.schema_error.?.path);
    var complete = empty;
    complete.workflow_outcome = .ok;
    try snapshot.project(a, 6, &complete);
    try std.testing.expect(complete.model_diagnostic == null);
    try snapshot.observe(std.testing.allocator, 7, empty);
    var fresh = empty;
    try snapshot.project(a, 7, &fresh);
    try std.testing.expect(fresh.model_diagnostic == null);
    try std.testing.expectEqual(@as(usize, 6), fresh.last_protocol_rejection.?.call);
    try std.testing.expectEqualDeep(rejected.last_model_origin.?, fresh.last_protocol_rejection.?.origin);
    // The final report owns its data after the observer releases the snapshot.
    try std.testing.expectEqualStrings("/items/0/kind", later.schema_error.?.path);
}

test "composition reports retain every field across retirement rendering and later failures" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var snapshot: @import("../e2e/observation.zig").LastModelRejection = .{};
    defer snapshot.deinit(std.testing.allocator);
    const empty: c.Report = .{ .started_at_utc = "", .status = .workflow_failed, .workflow_outcome = .failed };
    var rejected = empty;
    rejected.model_diagnostic = "InvalidModelEnvelope";
    rejected.last_model_call = 13;
    rejected.last_model_origin = .{ .request = .{ .value = 11 }, .attempt = .{ .value = 1 } };
    var path = "/records/0/given".*;
    const fields = [_]@import("../../../src/domain/model_text_composition.zig").FieldIssue{
        .{ .field = .ac_given, .path = &path, .issue = .{ .reason = .reference_only, .first_node = 0, .last_node = 0, .field = .ac_given } },
        .{ .field = .ac_when, .path = "/records/0/when", .issue = .{ .reason = .embedded_insertion_syntax, .first_node = 1, .last_node = 2, .field = .ac_when } },
    };
    rejected.composition_error = .{ .fields = &fields };
    try snapshot.observe(std.testing.allocator, 13, rejected);
    @memset(&path, 'x');
    try snapshot.observe(std.testing.allocator, 13, empty);
    var exhausted = empty;
    exhausted.diagnostic = "RetryLimitExhausted";
    try snapshot.project(a, 13, &exhausted);
    try std.testing.expect(exhausted.json_error == null);
    try std.testing.expectEqual(@as(usize, 2), exhausted.composition_error.?.fields.len);
    try std.testing.expectEqualStrings("/records/0/given", exhausted.composition_error.?.fields[0].path);
    try std.testing.expectEqual(.embedded_insertion_syntax, exhausted.composition_error.?.fields[1].issue.reason);
    try std.testing.expectEqualDeep(rejected.last_model_origin.?, exhausted.last_protocol_rejection.?.origin);
    const bytes = try std.json.Stringify.valueAlloc(a, exhausted, .{});
    const retained = try @import("../../../src/domain/strict_json.zig").decode(c.Report, a, bytes, .{ .maximum_depth = 64 });
    try std.testing.expect(exhausted.composition_error.?.eql(retained.composition_error.?));
    const markdown = try @import("../e2e/report.zig").renderMarkdown(a, exhausted);
    const terminal = try @import("../e2e/report.zig").terminal(a, exhausted, "output", "run");
    for ([_][]const u8{ "ac_given", "ac_when", "reference_only", "embedded_insertion_syntax" }) |needle| {
        try std.testing.expect(std.mem.indexOf(u8, markdown, needle) != null);
        try std.testing.expect(std.mem.indexOf(u8, terminal, needle) != null);
    }
    var progress: @import("../e2e/progress.zig").Progress = .init(std.testing.allocator);
    defer progress.deinit();
    exhausted.last_model_call = 13;
    exhausted.last_model_origin = rejected.last_model_origin;
    try progress.observe(1, "admit", exhausted, null);
    try std.testing.expect(exhausted.composition_error.?.eql(progress.first.?.evidence.protocol.composition_error.?));
    var later = empty;
    try snapshot.project(a, 14, &later);
    try std.testing.expect(later.composition_error == null);
    try std.testing.expectEqual(@as(usize, 13), later.last_protocol_rejection.?.call);
    try std.testing.expectEqual(@as(usize, 2), later.last_protocol_rejection.?.composition_error.?.fields.len);
    snapshot.deinit(std.testing.allocator);
    try std.testing.expectEqualStrings("/records/0/given", later.last_protocol_rejection.?.composition_error.?.fields[0].path);
}

test "candidate rejection reports retain the producing call separately from the last call" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const report: c.Report = .{
        .started_at_utc = "2026-09-12T00:00:00Z",
        .status = .workflow_failed,
        .candidate_error = .{ .token_classifications = .{
            .choices = .{ .outcome = .claims, .decisions = &.{ .preserve, .irrelevant } },
            .observed = &.{},
            .scope = .{ .state_id = .{ .bytes = "current-state" }, .chunk_id = .{ .bytes = "chunk-2" } },
            .revision = 3,
            .issues = .{ .missing = &.{}, .duplicate = &.{}, .unknown = &.{.{ .source_id = .{ .ordinal = 2 }, .extractor_id = .markdown_inline_code_v1, .ordinal = 99 }}, .forbidden = &.{} },
            .origin = .{ .request = .{ .value = 1 }, .attempt = .{ .value = 2 } },
        } },
        .candidate_model_call = 2,
        .candidate_model_step = "extract",
        .candidate_model_output = "evidence/generation-call-0002.output.txt",
        .last_model_call = 5,
        .last_model_step = "repair",
        .last_model_output = "evidence/generation-call-0005.output.txt",
    };
    const retained = try @import("../contracts.zig").decode(c.Report, a, try std.json.Stringify.valueAlloc(a, report, .{}));
    try std.testing.expectEqualDeep(report, retained);
    const diagnostic = try std.json.Stringify.valueAlloc(a, report.candidate_error.?, .{});
    for ([_][]const u8{ try @import("../e2e/report.zig").renderMarkdown(a, retained), try @import("../e2e/report.zig").terminal(a, retained, "runs", "sample") }) |rendered| {
        try std.testing.expect(std.mem.indexOf(u8, rendered, diagnostic) != null);
        try std.testing.expect(std.mem.indexOf(u8, rendered, report.candidate_model_output.?) != null);
        try std.testing.expect(std.mem.indexOf(u8, rendered, report.last_model_output.?) != null);
    }
}

test "later budget transport and capture stops retain separate protocol and exchange evidence" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const obs = @import("../e2e/observation.zig");
    const Usage = @import("../../../src/domain/llm_provider_operation.zig").ProviderUsage;
    var calls: [35]obs.Call = undefined;
    for (&calls, 1..) |*call, ordinal| call.* = .{ .origin = .{ .request = .{ .value = 1 }, .attempt = .{ .value = @intCast(ordinal) } }, .step = "repair", .raw_response_available = true, .output = if (ordinal < 35) .available else .not_projected };
    var retained: obs.LastModelRejection = .{};
    defer retained.deinit(std.testing.allocator);
    try retained.observe(std.testing.allocator, 34, .{ .started_at_utc = "", .status = .workflow_failed, .last_model_origin = calls[33].origin, .model_diagnostic = "SyntaxError", .json_error = .{ .reason = .SyntaxError } });
    for (0..4) |stop| {
        var report: c.Report = .{
            .started_at_utc = "",
            .status = .workflow_failed,
            .workflow_outcome = .failed,
            .total_tokens = 100114,
            .token_accounting = .{ .total_budget = .{ .value = 100000 }, .total_tokens = 0, .usage_unavailable = false },
            .terminal_rejection = .{ .kind = if (stop == 0) .token_budget else .operation_failed },
            .last_model_origin = calls[34].origin,
            .last_model_usage = if (stop == 2) null else Usage.init(2800, 18, 2818).?,
            .evidence_error = if (stop == 3) "EvidenceWriteFailed" else null,
        };
        calls[34].raw_response_available = stop != 2;
        calls[34].output = if (stop == 3) .capture_failed else .not_projected;
        calls[34].usage = null;
        try retained.observe(std.testing.allocator, 35, report);
        try retained.project(a, 35, &report);
        try obs.correlate(a, &calls, &report);
        try std.testing.expect(report.model_diagnostic == null and report.json_error == null);
        try std.testing.expectEqual(@as(usize, 34), report.last_protocol_rejection.?.call);
        try std.testing.expectEqual(@as(usize, 35), report.last_model_call.?);
        try std.testing.expect(report.last_model_output == null);
        const evidence = report.exchange_evidence.?;
        try std.testing.expectEqual(([_]@FieldType(c.ExchangeEvidence, "text"){ .budget_stop, .not_projected, .response_absent, .capture_failed })[stop], evidence.text);
        try std.testing.expectEqual(stop != 2, evidence.raw_response != null);
        if (stop != 2) try std.testing.expectEqual(@as(u64, 2818), report.last_model_usage.?.total_tokens) else try std.testing.expect(report.last_model_usage == null);
        const protocol = try std.json.Stringify.valueAlloc(a, report.last_protocol_rejection, .{});
        const exchange = try std.json.Stringify.valueAlloc(a, evidence, .{});
        for ([_][]const u8{ try std.json.Stringify.valueAlloc(a, report, .{}), try @import("../e2e/report.zig").terminal(a, report, "runs", "example"), try @import("../e2e/report.zig").renderMarkdown(a, report) }) |output| {
            try std.testing.expect(std.mem.indexOf(u8, output, protocol) != null);
            try std.testing.expect(std.mem.indexOf(u8, output, exchange) != null);
        }
    }
}

test "provider cause survives request release without inventing a candidate rejection" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const obs = @import("../e2e/observation.zig");
    var calls = [_]obs.Call{.{
        .origin = .{ .request = .{ .value = 1 }, .attempt = .{ .value = 1 } },
        .step = "extract",
        .raw_response_available = true,
        .status = 403,
        .exception = "AccessDeniedException",
        .request_id = "request-1",
    }};
    var observed: c.Report = .{ .started_at_utc = "", .status = .workflow_failed, .provider_diagnostic = "authorization_denied", .provider_origin = calls[0].origin, .last_model_origin = calls[0].origin };
    try obs.correlate(a, &calls, &observed);
    // The next projection has no active request or provider observation slots.
    var released: c.Report = .{ .started_at_utc = "", .status = .workflow_failed, .usage_complete = false };
    try obs.correlate(a, &calls, &released);
    try std.testing.expectEqual(@as(usize, 1), released.last_model_call.?);
    try std.testing.expectEqualStrings("authorization_denied", released.provider_diagnostic.?);
    try std.testing.expect(released.model_diagnostic == null and released.last_model_output == null and released.last_model_usage == null);
    try std.testing.expect(released.last_protocol_rejection == null);
    try std.testing.expectEqual(@as(u16, 403), released.exchange_evidence.?.status.?);
    try std.testing.expect(released.exchange_evidence.?.raw_response != null);
    for ([_][]const u8{ try std.json.Stringify.valueAlloc(a, released, .{}), try @import("../e2e/report.zig").terminal(a, released, "runs", "example"), try @import("../e2e/report.zig").renderMarkdown(a, released) }, 0..) |output, index| {
        try std.testing.expect(std.mem.indexOf(u8, output, if (index == 2) "authorization\\_denied" else "authorization_denied") != null);
        try std.testing.expect(std.mem.indexOf(u8, output, "AccessDeniedException") != null);
    }
}

test "unrepairable responses preserve complete production logs and forbid publication with open clarifications" {
    for (0..3) |mode| {
        const io = std.testing.io;
        var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer arena.deinit();
        const a = arena.allocator();
        const choice = try c.parse(a, @embedFile("../../e2e/wf-001-hello-world/node-vitest/workflow.case.json"));
        const captured = try fixture.capture(io, a, .cwd(), choice);
        var project = std.testing.tmpDir(.{});
        defer project.cleanup();
        try materializeQuiet(io, project.dir, captured);
        const cf = @import("../../../src/test_fixtures/clarification_inputs.zig");
        var bootstrap: @import("../../../src/composition/root.zig").Runtime = undefined;
        bootstrap.init(io, std.testing.allocator, project.dir, .{});
        defer bootstrap.deinit();
        try std.testing.expect(bootstrap.boot == .ready);
        const roots = bootstrap.boot.ready.roots.registry();
        const selected_feature = try @import("../../../src/domain/feature_directory.zig").validate(a, .{ .bytes = choice.feature }, roots.featureDirectoryRoots());
        const paths = try artifacts.resolveFeaturePaths(a, roots.featureArtifactRoots(), selected_feature);
        const record = cf.record("S01");
        var pending = cf.state(&.{record});
        pending.feature_id = choice.feature;
        const state_bytes = try std.json.Stringify.valueAlloc(a, pending, .{});
        const form_bytes = try @import("../../../src/domain/clarification_form.zig").render(a, record, cf.binding(pending, record), .open, "");
        const form_path = try @import("../../../src/domain/workflow_output.zig").path(a, paths, .{ .form = @import("../../../src/domain/clarification_inputs.zig").Id.parse("S01").? });
        for ([_]struct { path: []const u8, bytes: []const u8 }{
            .{ .path = paths.get(.clarification_state).project_relative, .bytes = state_bytes },
            .{ .path = form_path.project_relative, .bytes = form_bytes },
        }) |file| {
            try project.dir.createDirPath(io, std.fs.path.dirname(file.path).?);
            try project.dir.writeFile(io, .{ .sub_path = file.path, .data = file.bytes });
        }
        var report: c.Report = .{ .started_at_utc = "", .status = .workflow_failed };
        {
            var runtime: @import("../../../src/composition/root.zig").Runtime = undefined;
            runtime.init(io, std.testing.allocator, project.dir, .{});
            defer runtime.deinit();
            try std.testing.expect(runtime.boot == .ready);
            const target = try configured(a, captured);
            var invocation = runtime.invocation(&.{ choice.workflow_id, "--feature", choice.feature, "--reference", choice.reference }, .{
                .snapshots = try familySnapshots(target.family, "isolated-credential"),
            });
            defer invocation.deinit();
            const bindings = invocation.bindings();
            try std.testing.expectEqual(.ok, bindings.invokeValidateOperationRegistry());
            try std.testing.expectEqual(.ok, bindings.invokeParseInvocation());
            try std.testing.expectEqual(.ok, bindings.invokeSelectWorkflow());
            try std.testing.expectEqual(.ok, bindings.invokePrepareWorkflow());
            // Reasoning alone, malformed JSON, then schema-invalid JSON, in the
            // configured provider's own wire shape.
            var wire: ProviderWire = .{ .allocator = a, .model = target.model, .text = switch (mode) {
                0 => null,
                1 => "{",
                else => "{}",
            } };
            runtime.provider_runtime.provider.?.transport = wire.port();
            const Prepared = struct {
                fn selected(_: *anyopaque) @import("../../../src/application/workflow_engine_child_bindings.zig").SelectionStepOutcome {
                    return .ok;
                }
                fn ready(_: *anyopaque) @import("../../../src/application/workflow_engine_child_bindings.zig").PreparationOutcome {
                    return .ok;
                }
            };
            // Bootstrap is already exercised; the production engine owns all execution transitions.
            var prepared = bindings.vtable.*;
            prepared.validate_operation_registry = Prepared.selected;
            prepared.parse_invocation = Prepared.selected;
            prepared.select_workflow = Prepared.selected;
            prepared.prepare_workflow = Prepared.ready;
            const outcome = @import("../../../src/application/workflow_engine_orchestrator.zig").run(.{ .context = bindings.context, .vtable = &prepared });
            try std.testing.expectEqual(.failed, outcome.executionStatus().?);
            try std.testing.expectEqual(@as(usize, 3), wire.calls);
            // Production activation, capture, retry attribution and closure use real
            // registered files even when the provider body is rejected.
            const log_runtime = &runtime.logging.?;
            const log_artifacts = @import("../../../src/domain/workflow_artifact_registry.zig");
            const log_binding = @import("../../../src/domain/feature_log_binding.zig");
            const log_paths = log_artifacts.bindFeatureLogSinkAdapter(log_artifacts.registry(log_runtime.artifact_owner.?), log_binding.binding(log_runtime.binding_owner.?)).?;
            const prompt_path = try std.fmt.allocPrint(a, "{s}/{s}/0001.log", .{ log_paths.specs_root_path, log_paths.prompt_binding_path });
            const prompt_bytes = try project.dir.readFileAlloc(io, prompt_path, a, .limited(8 * 1024 * 1024));
            try std.testing.expectEqual(@as(usize, 3), std.mem.count(u8, prompt_bytes, "inference-request-provider_body-utf8-00000000000000000000"));
            try std.testing.expectEqual(@as(usize, 3), std.mem.count(u8, prompt_bytes, "inference-response-provider_body-utf8-00000000000000000000"));
            try std.testing.expectEqual(@as(usize, 3), std.mem.count(u8, prompt_bytes, wire.last_body));
            try std.testing.expect(std.mem.indexOf(u8, prompt_bytes, "segment_trailer|") != null);
            try std.testing.expect(std.mem.indexOf(u8, prompt_bytes, "isolated-credential") == null);
            const event_path = try std.fmt.allocPrint(a, "{s}/{s}/0001.log", .{ log_paths.specs_root_path, log_paths.event_binding_path });
            const event_bytes = try project.dir.readFileAlloc(io, event_path, a, .limited(8 * 1024 * 1024));
            try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, event_bytes, "|run.started|"));
            try std.testing.expectEqual(@as(usize, 3), std.mem.count(u8, event_bytes, "|model.requested|"));
            try std.testing.expectEqual(@as(usize, 3), std.mem.count(u8, event_bytes, "|model.completed|"));
            try std.testing.expectEqual(@as(usize, 3), std.mem.count(u8, event_bytes, if (mode == 2) "|model.schema_failed|" else "|model.protocol_failed|"));
            try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, event_bytes, "|retry.exhausted|"));
            try std.testing.expectEqual(@as(usize, 1), std.mem.count(u8, event_bytes, "|run.failed|"));
            try std.testing.expect(std.mem.indexOf(u8, event_bytes, "|publication.prepared|") == null);
            try std.testing.expect(std.mem.indexOf(u8, event_bytes, "|run.completed|") == null);
            try std.testing.expect(std.mem.indexOf(u8, event_bytes, "segment_trailer|") != null);
            try std.testing.expectError(error.FileNotFound, project.dir.access(io, paths.get(.specification).project_relative, .{}));
            try std.testing.expectEqualStrings(form_bytes, try project.dir.readFileAlloc(io, form_path.project_relative, a, .limited(16384)));
            try std.testing.expectEqualStrings(state_bytes, try project.dir.readFileAlloc(io, paths.get(.clarification_state).project_relative, a, .limited(16384)));
            try std.testing.expect(log_runtime.finalized and runtime.boot.ready.logs.lifecycle.active == null);
            try std.testing.expectEqual(@as(u64, 3), outcome.execution_rejected.retry_limit.completed_executions);
            try std.testing.expectEqual(@as(u32, 2), outcome.execution_rejected.retry_limit.limit.value);
            report.terminal_rejection = c.TerminalRejection.fromNative(outcome.execution_rejected);
            const runner = &invocation.pipeline_runner.?;
            // Retire current transport views through the common delta boundary before reporting.
            const pipeline = @import("../../../src/domain/pipeline.zig");
            const retired = [_]pipeline.DataKey{
                @import("../../../src/application/model_request_workflow.zig").prepared_schema.key,
            };
            var retirement: pipeline.NodeDelta = .{};
            for (retired) |key| retirement.data_invalidations.insert(key);
            try runner.envelope.apply(.{ .id = "test.retire-request", .kind = .action, .requires = &.{}, .produces = &.{}, .invalidates = &retired, .side_effect = .none }, &retirement, .ok);
            for (retired) |key| try std.testing.expect(runner.envelope.slots[@intFromEnum(key)] == null);
            report.workflow_outcome = outcome.executionStatus();
            try @import("../e2e/observation.zig").capture(a, runner, &report);
            // The retry exhaustion replaced no earlier failure, so the report keeps no first cause.
            try std.testing.expect(report.first_cause == null);
        }
        try std.testing.expectEqual(@as(u128, 2796), report.total_tokens);
        try std.testing.expectEqual(@as(u64, 932), report.last_model_usage.?.total_tokens);
        try std.testing.expect(report.usage_complete);
        if (mode == 0) {
            try std.testing.expectEqualStrings("response_invalid", report.provider_diagnostic.?);
            try std.testing.expectEqual(.missing_final_text, report.provider_content_diagnostic.?);
            try std.testing.expect(report.last_model_output == null);
        }
        try std.testing.expectEqual(@as(usize, 3), report.attempts.len);
        for (report.attempts, 1..) |attempt, ordinal| {
            try std.testing.expectEqual(@as(u32, @intCast(ordinal)), attempt.origin.attempt.value);
            try std.testing.expectEqual(report.attempts[0].origin.request, attempt.origin.request);
        }
        const encoded = try std.json.Stringify.valueAlloc(a, report, .{});
        _ = try @import("../../../src/domain/strict_json.zig").decode(c.Report, a, encoded, .{ .maximum_depth = 64 });
        if (mode == 0) try std.testing.expect(std.mem.indexOf(u8, try @import("../e2e/report.zig").renderMarkdown(a, report), "missing_final_text") != null);
    }
}

/// A project workflow of one `request-model` step (ADR 0030): the whole request, every call and
/// every correction, runs inside that one step.
const kernel_workflow =
    \\schema: workflow/v1
    \\id: kernel-request
    \\version: 1
    \\shortcode: KREQ
    \\invoke: core.empty-invocation
    \\policy: core.model-inference@1
    \\start: initialize
    \\resources: { prompt: kernel/prompt.md, result: kernel/result.json }
    \\steps:
    \\  initialize: { use: build-initial-model-request-identity-ledger, on: { ok: request, failed: end.failed } }
    \\  request:
    \\    use: request-model
    \\    with: { slot: spec_generation, prompt: prompt, protocol-prompt: prompt, result-schema: result, retry-limit: 1 }
    \\    on: { ok: done, invalid: end.invalid, failed: end.failed, cancelled: end.cancelled }
    \\  done: { use: core.noop, on: { ok: end.ok } }
;
const kernel_schema = "{\"type\":\"object\",\"properties\":{\"answer\":{\"type\":\"string\",\"maxLength\":20000}},\"required\":[\"answer\"],\"additionalProperties\":false}";

fn installKernelWorkflow(io: std.Io, project: std.Io.Dir) !void {
    for ([_]struct { path: []const u8, bytes: []const u8 }{
        .{ .path = ".sddtoolkit/workflows/kernel.workflow.yaml", .bytes = kernel_workflow },
        .{ .path = ".sddtoolkit/workflows/kernel/prompt.md", .bytes = "Return the requested object." },
        .{ .path = ".sddtoolkit/workflows/kernel/result.json", .bytes = kernel_schema },
    }) |file| {
        try project.createDirPath(io, std.fs.path.dirname(file.path).?);
        try project.writeFile(io, .{ .sub_path = file.path, .data = file.bytes });
    }
}

test "the E2E report reads a kernel request's authorization failure from recorded history, after the step dropped it" {
    const Runtime = @import("../../../src/composition/root.zig").Runtime;
    const io = std.testing.io;
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const choice = try c.parse(a, @embedFile("../../e2e/wf-001-hello-world/node-vitest/workflow.case.json"));
    const captured = try fixture.capture(io, a, .cwd(), choice);
    var project = std.testing.tmpDir(.{});
    defer project.cleanup();
    try materializeQuiet(io, project.dir, captured);
    try installKernelWorkflow(io, project.dir);
    var runtime: Runtime = undefined;
    runtime.init(io, std.testing.allocator, project.dir, .{});
    defer runtime.deinit();
    try std.testing.expect(runtime.boot == .ready);
    // No credential is supplied, so the request's authorization fails before any call.
    const supplied: provider_keys.Supplied = .initFill(null);
    var invocation = runtime.invocation(&.{"kernel-request"}, .{ .snapshots = supplied });
    defer invocation.deinit();
    var evidence_run = std.testing.tmpDir(.{});
    defer evidence_run.cleanup();
    const store: @import("../evidence.zig").Store = .{ .io = io, .allocator = a, .run = evidence_run.dir, .secrets = &.{} };
    var trace = try @import("../e2e/trace.zig").Trace.init(store, &invocation, .whole_workflow);
    defer trace.close();
    var wire: ProviderWire = .{ .allocator = a, .model = (try configured(a, captured)).model, .text = "{" };
    trace.transport_override = wire.port();
    const result = @import("../../../src/application/workflow_engine_orchestrator.zig").run(trace.port());
    try std.testing.expect(trace.failure == null);
    try std.testing.expectEqual(.failed, result.executionStatus().?);
    try std.testing.expectEqual(@as(usize, 0), wire.calls);
    try std.testing.expectEqual(@as(usize, 0), trace.calls);
    // The kernel step ended by terminating the request, which dropped the authorization record from
    // the current envelope; the report still names the failure, and it belongs to no call.
    const runner = &invocation.pipeline_runner.?;
    try std.testing.expect(runner.envelope.slots[@intFromEnum(@import("../../../src/domain/pipeline.zig").DataKey.provider_authorization_result)] == null);
    var report: c.Report = .{ .started_at_utc = "", .status = .workflow_failed, .workflow_outcome = result.executionStatus() };
    try @import("../e2e/observation.zig").capture(a, runner, &report);
    try trace.correlate(a, &report);
    try std.testing.expectEqualStrings("authentication_failed", report.provider_diagnostic.?);
    try std.testing.expect(report.provider_origin == null);
    try std.testing.expect(report.model_diagnostic == null);
    // A lone failure keeps no first cause. One a later failure replaced is read from the runner and
    // carried whole beside the terminal rejection: in the report, and in the event of the rejected step
    // alone.
    try std.testing.expect(report.first_cause == null);
    const execution = @import("../../../src/domain/workflow_execution.zig");
    runner.first_cause = .{ .authority = .authorization_denied };
    var replaced: c.Report = .{ .started_at_utc = "", .status = .workflow_failed, .workflow_outcome = .blocked };
    try @import("../e2e/observation.zig").capture(a, runner, &replaced);
    try std.testing.expectEqualDeep(c.FirstCause{ .kind = .authority, .reason = .authorization_denied }, replaced.first_cause.?);
    const terminal: execution.Rejection = .{ .logging = .LOG_SINK_FAILURE };
    replaced.terminal_rejection = c.TerminalRejection.fromNative(terminal);
    const readback = try @import("../../../src/domain/strict_json.zig").decode(c.Report, a, try std.json.Stringify.valueAlloc(a, replaced, .{}), .{ .maximum_depth = 64 });
    try std.testing.expectEqualDeep(replaced.first_cause, readback.first_cause);
    try std.testing.expectEqualDeep(replaced.terminal_rejection, readback.terminal_rejection);
    for ([_][]const u8{ try @import("../e2e/report.zig").renderMarkdown(a, replaced), try @import("../e2e/report.zig").terminal(a, replaced, "runs", "sample") }) |rendered| {
        try std.testing.expect(std.mem.indexOf(u8, rendered, "First cause") != null);
        try std.testing.expect(std.mem.indexOf(u8, rendered, "authorization_denied") != null);
        try std.testing.expect(std.mem.indexOf(u8, rendered, "Runner rejection") != null);
    }
    const rejected_event = (try std.json.parseFromSlice(std.json.Value, a, try @import("../e2e/trace.zig").Trace.stepEvent(a, 1, .{ .bytes = "request" }, .{ .rejected = terminal }, replaced), .{})).value.object;
    try std.testing.expectEqualStrings("logging", rejected_event.get("rejection").?.object.get("kind").?.string);
    try std.testing.expectEqualStrings("authority", rejected_event.get("first_cause").?.object.get("kind").?.string);
    try std.testing.expectEqualStrings("authorization_denied", rejected_event.get("first_cause").?.object.get("reason").?.string);
    const completed_event = (try std.json.parseFromSlice(std.json.Value, a, try @import("../e2e/trace.zig").Trace.stepEvent(a, 2, .{ .bytes = "done" }, .{ .outcome = .ok }, replaced), .{})).value.object;
    try std.testing.expect(completed_event.get("rejection").? == .null);
    try std.testing.expect(completed_event.get("first_cause").? == .null);
    // An exhaustion that a later failure replaced carries the facts a terminal one carries in
    // `retry_error`, in the report, in both views and in the step event.
    runner.first_cause = .{ .retry_limit = @import("../../../src/domain/workflow_retry.zig").Exhaustion.init(.{ .bytes = "account" }, .{ .value = 1 }, 2).?.atStage(.advance_attempt) };
    var exhausted: c.Report = .{ .started_at_utc = "", .status = .workflow_failed, .workflow_outcome = .blocked, .terminal_rejection = c.TerminalRejection.fromNative(terminal) };
    try @import("../e2e/observation.zig").capture(a, runner, &exhausted);
    const facts = exhausted.first_cause.?.exhaustion.?;
    try std.testing.expectEqualStrings("account", facts.operation_instance_id.bytes);
    try std.testing.expectEqual(@as(u32, 1), facts.retry_limit);
    try std.testing.expectEqual(@as(u64, 2), facts.completed_executions);
    try std.testing.expectEqualStrings("advance-attempt", facts.stage.?);
    for ([_][]const u8{ try @import("../e2e/report.zig").renderMarkdown(a, exhausted), try @import("../e2e/report.zig").terminal(a, exhausted, "runs", "sample") }) |rendered| {
        try std.testing.expect(std.mem.indexOf(u8, rendered, "First cause") != null);
        try std.testing.expect(std.mem.indexOf(u8, rendered, "advance-attempt") != null);
    }
    const exhausted_event = (try std.json.parseFromSlice(std.json.Value, a, try @import("../e2e/trace.zig").Trace.stepEvent(a, 3, .{ .bytes = "request" }, .{ .rejected = terminal }, exhausted), .{})).value.object;
    const event_facts = exhausted_event.get("first_cause").?.object.get("exhaustion").?.object;
    try std.testing.expectEqualStrings("advance-attempt", event_facts.get("stage").?.string);
    try std.testing.expectEqual(@as(i64, 2), event_facts.get("completed_executions").?.integer);
}

test "the E2E report keeps a diagnostic of the assembled candidate without provider evidence, and rejects one that names a call the run has no evidence of" {
    const Runtime = @import("../../../src/composition/root.zig").Runtime;
    const values = @import("../../../src/application/pipeline_values.zig");
    const owned = @import("../../../src/application/specification_values.zig").storage;
    const session_schema = @import("../../../src/application/specification_workflow.zig").session_schema;
    const io = std.testing.io;
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const choice = try c.parse(a, @embedFile("../../e2e/wf-001-hello-world/node-vitest/workflow.case.json"));
    const captured = try fixture.capture(io, a, .cwd(), choice);
    var project = std.testing.tmpDir(.{});
    defer project.cleanup();
    try materializeQuiet(io, project.dir, captured);
    try installKernelWorkflow(io, project.dir);
    var runtime: Runtime = undefined;
    runtime.init(io, std.testing.allocator, project.dir, .{});
    defer runtime.deinit();
    try std.testing.expect(runtime.boot == .ready);
    var invocation = runtime.invocation(&.{"kernel-request"}, .{ .snapshots = .initFill(null) });
    defer invocation.deinit();
    const bindings = invocation.bindings();
    try std.testing.expectEqual(.ok, bindings.invokeValidateOperationRegistry());
    try std.testing.expectEqual(.ok, bindings.invokeParseInvocation());
    try std.testing.expectEqual(.ok, bindings.invokeSelectWorkflow());
    try std.testing.expectEqual(.ok, bindings.invokePrepareWorkflow());
    // No step has run, so the run made no model call and holds no provider evidence.
    const runner = &invocation.pipeline_runner.?;
    try std.testing.expectEqual(@as(usize, 0), runner.tokenLedger().accounted_operations.items.len);
    try std.testing.expect(runner.model_accounting == null);
    const slot = &runner.envelope.slots[@intFromEnum(session_schema.key)];
    try std.testing.expect(slot.* == null);
    defer slot.* = null;
    // The two rejections differ only in the call they name: the engine found the first in the assembled
    // candidate, so it names none, and the second belongs to a response.
    const without_call: @import("../../../src/domain/specification_source_binding.zig").Rejection = .{ .state_id = .{ .bytes = "state" }, .partition_id = .{ .ordinal = 0 }, .revision = 1, .origin = null, .eligible_signals = &.{} };
    var named_call = without_call;
    named_call.origin = .{ .request = .{ .value = 1 }, .attempt = .{ .value = 1 } };
    for ([_]@TypeOf(without_call){ without_call, named_call }) |rejection| {
        const value = value: {
            const owner = try owned.create(std.testing.allocator, .{});
            errdefer owned.destroy(owner);
            owner.payload = .{ .binding_rejected = rejection };
            break :value try values.adopt(std.testing.allocator, session_schema, owned.Value, owned.Owner, owner, owned.view, owned.destroy, null);
        };
        defer values.destroy(value);
        slot.* = value;
        var report: c.Report = .{ .started_at_utc = "", .status = .workflow_failed };
        if (rejection.origin == null) {
            try @import("../e2e/observation.zig").capture(a, runner, &report);
            try std.testing.expect(report.candidate_error.?.attribution() == .candidate);
            try std.testing.expectEqualDeep(without_call, report.candidate_error.?.source_catalogue);
            try std.testing.expectEqual(@as(usize, 0), report.attempts.len);
            try std.testing.expect(report.last_model_origin == null);
        } else {
            try std.testing.expectError(error.MissingProviderEvidence, @import("../e2e/observation.zig").capture(a, runner, &report));
        }
    }
}

test "the first native rejection is the first cause a later failure replaced, else the terminal rejection" {
    const execution = @import("../../../src/domain/workflow_execution.zig");
    const Progress = @import("../e2e/progress.zig").Progress;
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const terminal: execution.Rejection = .{ .logging = .LOG_SINK_FAILURE };
    const first: execution.FirstCause = .{ .authority = .authorization_denied };
    const replaced: c.Report = .{ .started_at_utc = "", .status = .workflow_failed, .terminal_rejection = c.TerminalRejection.fromNative(terminal), .first_cause = try c.FirstCause.fromNative(a, first) };
    // A later failure replaced a rejection within the step: the replaced one came first.
    var progress = Progress.init(std.testing.allocator);
    defer progress.deinit();
    var report = replaced;
    try progress.observe(4, "request", report, null);
    try progress.project(a, &report);
    try std.testing.expectEqual(@as(usize, 4), report.first_native_rejection.?.sequence);
    try std.testing.expectEqualDeep(c.TerminalRejection{ .kind = .authority, .reason = .authorization_denied }, report.first_native_rejection.?.evidence.runner);
    // A lone failure replaced nothing: the terminal rejection is the first.
    var lone_progress = Progress.init(std.testing.allocator);
    defer lone_progress.deinit();
    var lone = replaced;
    lone.first_cause = null;
    try lone_progress.observe(4, "request", lone, null);
    try lone_progress.project(a, &lone);
    try std.testing.expectEqualDeep(c.TerminalRejection{ .kind = .logging, .detail = "LOG_SINK_FAILURE" }, lone.first_native_rejection.?.evidence.runner);
    // Evidence of another kind keeps its priority over the first cause.
    var operation_progress = Progress.init(std.testing.allocator);
    defer operation_progress.deinit();
    var operation = replaced;
    operation.last_operation_rejection = .{ .cause = .UnsafeSpecificationRepair, .outcome = .blocked };
    try operation_progress.observe(4, "request", operation, null);
    try operation_progress.project(a, &operation);
    try std.testing.expectEqual(.UnsafeSpecificationRepair, operation.first_native_rejection.?.evidence.operation.cause);
}

test "reports retain scoped retry history and rejected-content usage after owner release" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const retry = @import("../../../src/domain/workflow_retry.zig");
    const counts = retained: {
        var state = retry.State.init(std.testing.allocator);
        defer state.deinit();
        for (1..4) |ordinal| {
            const permit: retry.Permit = .{ .key = .{ .scope = @splat(1), .target = @splat(@intCast(ordinal)), .family = @splat(2) }, .authorization = @splat(@intCast(ordinal)), .revision = ordinal, .maximum_targets = 3 };
            try state.commit(try state.prepare(.{ .authorized = permit }));
            _ = try state.beginAttempt(.{ .bytes = "merge" }, .{ .value = 1 }, permit);
            try state.commit(try state.prepare(.{ .merged_validated = .{ .permit = permit, .changed = true, .revision_after = ordinal + 1, .result = .resolved } }));
        }
        const epoch = try @import("../../../src/domain/execution_reference.zig").create(std.testing.allocator);
        defer epoch.release();
        const request: @import("../../../src/domain/model_request_identity.zig").ModelRequestId = .{
            .stage_run_epoch_id = .{ .reference = epoch },
            .immutable_unit_owner_id = .{ .reference_global = .{ .reference_state_id = .{ .bytes = "source" }, .unit_slot_id = .{ .bytes = "global" } } },
            .model_operation_id = .{ .workflow_id = .{ .bytes = "spec" }, .workflow_version = 1, .workflow_step_id = .{ .bytes = "prepare" } },
            .purpose = .initial_generation,
            .request_ordinal = .{ .value = 1 },
        };
        for (0..3) |_| _ = try state.beginAssignmentAttempt(.{ .bytes = "account" }, .{ .value = 2 }, .{ .request = &request, .record = .{ .value = 1 } });
        break :retained .{ .defects = try state.observe(a, .{ .bytes = "merge" }), .assignments = try state.observeAssignments(a, .{ .bytes = "account" }) };
    };
    try std.testing.expectEqual(@as(usize, 3), counts.defects.len);
    var calls = [_]@import("../e2e/observation.zig").Call{.{ .origin = .{ .request = .{ .value = 1 }, .attempt = .{ .value = 1 } }, .step = "repair", .raw_response_available = true, .status = 200 }};
    var observed: c.Report = .{
        .started_at_utc = "",
        .status = .workflow_failed,
        .workflow_outcome = .failed,
        .provider_diagnostic = "response_invalid",
        .provider_origin = calls[0].origin,
        .provider_content_diagnostic = .missing_final_text,
        .last_model_origin = calls[0].origin,
        .last_model_usage = .{ .input_tokens = 884, .output_tokens = 48, .total_tokens = 932 },
        .retry_settings = &.{
            .{ .step = "merge", .limit = 1, .scope = .repair, .operation_executions = 0, .defects = counts.defects },
            .{ .step = "account", .limit = 2, .scope = .model_request, .operation_executions = 0, .defects = &.{}, .assignments = counts.assignments },
        },
    };
    try @import("../e2e/observation.zig").correlate(a, &calls, &observed);
    var retained: c.Report = .{ .started_at_utc = "", .status = .workflow_failed, .retry_settings = observed.retry_settings };
    try @import("../e2e/observation.zig").correlate(a, &calls, &retained);
    try std.testing.expectEqual(@as(u64, 932), retained.last_model_usage.?.total_tokens);
    try std.testing.expectEqual(@as(usize, 0), retained.repairs.len);
    try std.testing.expect(retained.last_model_output == null);
    const encoded = try std.json.Stringify.valueAlloc(a, retained, .{});
    const decoded = try @import("../../../src/domain/strict_json.zig").decode(c.Report, a, encoded, .{ .maximum_depth = 64 });
    const settings = try std.json.Stringify.valueAlloc(a, decoded.retry_settings, .{});
    for ([_][]const u8{ encoded, try @import("../e2e/report.zig").renderMarkdown(a, decoded) }) |output| {
        try std.testing.expect(std.mem.indexOf(u8, output, settings) != null);
        try std.testing.expect(std.mem.indexOf(u8, output, "missing_final_text") != null);
    }
    for (decoded.retry_settings[0].defects) |defect| try std.testing.expectEqual(@as(u64, 1), defect.completed_executions);
    try std.testing.expectEqual(@as(usize, 1), decoded.retry_settings[1].assignments[0].request.value);
    try std.testing.expectEqual(@as(u64, 3), decoded.retry_settings[1].assignments[0].completed_executions);
}

test "evidence store retains distinct attempts excludes credentials and refuses overwrites" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const io = std.testing.io;
    var run = std.testing.tmpDir(.{});
    defer run.cleanup();
    var secret: [32]u8 = undefined;
    io.random(&secret);
    for (&secret) |*byte| byte.* = 'A' + byte.* % 26;
    const store: @import("../evidence.zig").Store = .{ .io = io, .allocator = a, .run = run.dir, .secrets = &.{&secret} };
    for ([_][]const u8{ "```json\n{}\n```", "{\"unrelated\": }" }, 1..) |body, ordinal| {
        try store.write(.generation, ordinal, .model_output, body);
        const path = try @import("../evidence.zig").Store.path(a, .generation, ordinal, .model_output);
        try std.testing.expectEqualStrings(body, try @import("../files.zig").read(io, a, run.dir, path));
        try std.testing.expectError(error.PathAlreadyExists, store.write(.generation, ordinal, .model_output, "replacement"));
    }
    const body = try std.fmt.allocPrint(a, "{{\"echo\":\"{s}\",\"result\":42}}", .{secret});
    try store.write(.evaluation, 1, .response, body);
    const saved = try @import("../files.zig").read(io, a, run.dir, "evidence/evaluation/call-000001/response.json");
    try std.testing.expect(std.mem.indexOf(u8, saved, &secret) == null);
    try std.testing.expectEqualStrings("{\"echo\":\"[REDACTED_CREDENTIAL]\",\"result\":42}", saved);
    const metadata = try store.redact(std.testing.allocator, body);
    defer std.testing.allocator.free(metadata);
    try std.testing.expectEqualStrings(saved, metadata);
}

test "input failure report explains environment setup and escapes untrusted labels" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const report: c.Report = .{
        .started_at_utc = "2026-09-12T00:00:00Z",
        .case_id = "<script> [click](untrusted)",
        .status = .input_invalid,
        .diagnostic = "MissingTestApiKey",
    };
    const view = try @import("../e2e/report.zig").renderMarkdown(arena.allocator(), report);
    try std.testing.expect(std.mem.indexOf(u8, view, "Input setup failed before workflow execution") != null);
    try std.testing.expect(std.mem.indexOf(u8, view, "scripts/e2e-spec.sh") != null);
    try std.testing.expect(std.mem.indexOf(u8, view, "workflow: not_run") == null);
    try std.testing.expect(std.mem.indexOf(u8, view, "Workflow outcome: not_run") != null);
    try std.testing.expect(std.mem.indexOf(u8, view, "<script>") == null);
    try std.testing.expect(std.mem.indexOf(u8, view, "\\[click\\]") != null);
}

test "step events keep the newer exchange usage separate from an older rejected candidate" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const obs = @import("../e2e/observation.zig");
    const Origin = @import("../../../src/domain/model_candidate_origin.zig").Origin;
    const original: Origin = .{ .request = .{ .value = 1 }, .attempt = .{ .value = 1 } };
    const repair: Origin = .{ .request = .{ .value = 2 }, .attempt = .{ .value = 1 } };
    const Usage = @import("../../../src/domain/llm_provider_operation.zig").ProviderUsage;
    var calls = [_]obs.Call{
        .{ .origin = original, .step = "extract", .usage = Usage.init(100, 20, 120).?, .output = .available },
        .{ .origin = repair, .step = "repair", .output = .available },
    };
    var report: c.Report = .{
        .started_at_utc = "",
        .status = .workflow_failed,
        .last_model_origin = repair,
        .last_model_usage = Usage.init(300, 40, 340).?,
        .candidate_error = .{ .token_classifications = .{
            .choices = .{ .outcome = .claims, .decisions = &.{ .preserve, .irrelevant } },
            .observed = &.{},
            .scope = .{ .state_id = .{ .bytes = "state" }, .chunk_id = .{ .bytes = "chunk" } },
            .revision = 1,
            .origin = original,
            .issues = .{ .missing = &.{}, .duplicate = &.{}, .unknown = &.{.{ .source_id = .{ .ordinal = 1 }, .extractor_id = .markdown_inline_code_v1, .ordinal = 99 }}, .forbidden = &.{} },
        } },
    };
    try obs.correlate(a, &calls, &report);
    try std.testing.expectEqual(@as(usize, 2), report.last_model_call.?);
    try std.testing.expectEqual(@as(usize, 1), report.candidate_model_call.?);
    try std.testing.expectEqualStrings("repair", report.last_model_step.?);
    try std.testing.expectEqualStrings("extract", report.candidate_model_step.?);
    try std.testing.expectEqual(@as(u64, 340), report.last_model_usage.?.total_tokens);
    const event = try @import("../e2e/trace.zig").Trace.stepEvent(a, 91, .{ .bytes = "validate-selections" }, .{ .outcome = .invalid }, report);
    const tree = try std.json.parseFromSlice(std.json.Value, a, event, .{});
    try std.testing.expectEqualStrings(@import("../e2e/trace.zig").step_event_schema, tree.value.object.get("schema").?.string);
    const exchange = tree.value.object.get("exchange").?.object;
    const candidate = tree.value.object.get("candidate_source").?.object;
    try std.testing.expectEqual(@as(i64, 2), exchange.get("call").?.integer);
    try std.testing.expectEqual(@as(i64, 1), candidate.get("call").?.integer);
    try std.testing.expectEqual(@as(i64, 340), exchange.get("usage").?.object.get("total_tokens").?.integer);
    try std.testing.expect(!tree.value.object.contains("model_call"));
    try std.testing.expect(!tree.value.object.contains("usage"));
    // A later deterministic failure keeps its own step after request retirement.
    report.last_model_usage = null;
    report.last_model_origin = null;
    report.terminal_step = "validate-accounting";
    report.terminal_rejection = .{ .kind = .operation_failed };
    try obs.correlate(a, &calls, &report);
    try std.testing.expectEqual(@as(u64, 340), report.last_model_usage.?.total_tokens);
    for ([_][]const u8{ try @import("../e2e/report.zig").renderMarkdown(a, report), try @import("../e2e/report.zig").terminal(a, report, "runs", "sample") }) |rendered| {
        try std.testing.expect(std.mem.indexOf(u8, rendered, "validate-accounting") != null);
        try std.testing.expect(std.mem.indexOf(u8, rendered, "operation_failed") != null);
    }
    // Correlation cannot fill missing evidence by assuming the latest call.
    calls[0].output = .not_projected;
    try std.testing.expectError(error.MissingRequestEvidence, obs.correlate(a, &calls, &report));
    calls[0].output = .available;
    report.candidate_error.?.token_classifications.origin.?.attempt.value = 9;
    try std.testing.expectError(error.MissingRequestEvidence, obs.correlate(a, &calls, &report));
    report.candidate_error.?.token_classifications.origin = null;
    try std.testing.expectEqual(.missing_response, report.candidate_error.?.attribution());
    try std.testing.expectError(error.MissingRequestEvidence, obs.correlate(a, &calls, &report));
    // A missing classification has no producer: the assembled candidate keeps
    // its diagnostic without a call link, while a lost origin above still rejects.
    report.candidate_error.?.token_classifications.issues = .{ .missing = &.{.{ .source_id = .{ .ordinal = 1 }, .extractor_id = .markdown_inline_code_v1, .ordinal = 1 }}, .duplicate = &.{}, .unknown = &.{}, .forbidden = &.{} };
    try std.testing.expectEqual(.candidate, report.candidate_error.?.attribution());
    try obs.correlate(a, &calls, &report);
    try std.testing.expect(report.candidate_model_call == null and report.candidate_model_step == null);
    try std.testing.expect(std.mem.indexOf(u8, try @import("../e2e/report.zig").renderMarkdown(a, report), "Validation applies to the assembled candidate") != null);
    report.candidate_error.?.token_classifications.issues.unknown = &.{.{ .source_id = .{ .ordinal = 1 }, .extractor_id = .markdown_inline_code_v1, .ordinal = 99 }};
    try std.testing.expectEqual(.missing_response, report.candidate_error.?.attribution());
    try std.testing.expectError(error.MissingRequestEvidence, obs.correlate(a, &calls, &report));
    // A correlation failure does not erase a successfully captured response.
    report.candidate_error = null;
    report.evidence_error = "MissingRequestEvidence";
    try obs.correlate(a, &calls, &report);
    try std.testing.expectEqual(.available, report.exchange_evidence.?.text);
    try std.testing.expect(report.last_model_output != null);
    calls[1].output = .not_projected;
    calls[1].raw_response_available = true;
    try obs.correlate(a, &calls, &report);
    try std.testing.expectEqual(.not_projected, report.exchange_evidence.?.text);
    calls[0].origin = repair;
    try std.testing.expectError(error.MissingRequestEvidence, obs.correlate(a, &calls, &report));
}

test "reports preserve native extraction reconciliation authoring coverage specification and review failures after source release" {
    const reference_fixture = @import("../../../src/reference_reconciliation_test.zig");
    const references = @import("../../../src/test_fixtures/reference_reconciliation.zig");
    const Diagnostic = @import("../../../src/domain/candidate_validation_diagnostic.zig").Diagnostic;
    const Origin = @import("../../../src/domain/model_candidate_origin.zig").Origin;
    const origin: Origin = .{ .request = .{ .value = 3 }, .attempt = .{ .value = 2 } };
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var retained: [6]Diagnostic = undefined;
    var title_block: Diagnostic = undefined;
    {
        var source: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer source.deinit();
        const scratch = source.allocator();
        const input = try reference_fixture.prepare(scratch, &.{ "# Reservations\nConfirm a reservation.\n", "Renew a loan.\n" });
        defer input.deinit();
        const global = try references.summaries(scratch, try references.initialize(scratch, input.inputs, input.extracted, 2), input.context());
        const proposal = try references.global(scratch, global);
        var bad = proposal;
        bad.claim_dispositions = proposal.claim_dispositions[1..];
        const rejected = (try references.validate_dispositions.execute(scratch, .{ .input = global, .proposal = .{ .global = bad }, .source = .{ .origin = origin } })).invalid;
        retained[0] = try (Diagnostic{ .reconciliation = rejected }).copy(a);
        const accounted = (try references.finish(scratch, global, proposal, input.context())).valid;
        const context: @import("../../../src/domain/specification_provenance.zig").Context = .{ .inputs = input.inputs, .references = accounted, .registry = input.context().registry };
        const review_inputs = try @import("../../../src/domain/specification_authority.zig").projectFor(scratch, input.inputs.corpus.feature_id, accounted, .first);
        var omission_inputs = review_inputs;
        omission_inputs.review_origin = origin;
        retained[4] = try (Diagnostic{ .support_findings = .from(omission_inputs, .unlocalized_omission) }).copy(a);
        const missing = (try @import("../../../src/domain/specification_support.zig").Source.validate(scratch, review_inputs, context.inputs, .{
            .review = .{ .entries = &.{} },
            .origin = origin,
            .origins = &.{},
            .omission_conflict_claims = context.references.records.assignments.checked.prior.prior.source.omission_conflict_claims,
            .omission_released_claims = context.references.records.assignments.checked.prior.prior.source.omission_released_claims,
        })).rejected;
        try std.testing.expect(missing.rejection.diagnostics.len > 1);
        retained[3] = try (Diagnostic{ .support = missing.rejection }).copy(a);
        const current = (try @import("../../../src/domain/specification_session.zig").initialize(scratch, .{ .bytes = "chosen" }, context)).ready;
        const action = @import("../../../src/actions/specification/validate_specification_unit.zig").Action{ .validator = @import("../../../src/test_fixtures/reference_text.zig").validator };
        const groups = try @import("../../../src/domain/specification_source_binding.zig").catalogue(scratch, @import("../../../src/domain/reference_support.zig").records(accounted), .content);
        try std.testing.expect(groups.len > 0);
        const unsupported: @import("../../../src/domain/specification.zig").Model.AttributedValue = .{ .value = .{ .segments = &.{.{ .literal = .{ .value = "A reservation is confirmed." } }} }, .source_group_ids = &.{groups[0].signal_id}, .provenance = .{ .claim_ids = &.{.{ .ordinal = 999 }}, .clarification_response_ids = &.{} } };
        const spec = (try action.execute(scratch, current, context, .{ .origins = .{ .initial = origin }, .response = .{ .content = .{ .brief = .{ .description = unsupported, .primary_goal = unsupported } } } })).invalid;
        retained[1] = try (Diagnostic{ .specification = spec }).copy(a);
        const extraction_action = @import("../../../src/actions/reference/validate_reference_extraction_text.zig").Action{ .validator = @import("../../../src/test_fixtures/reference_text.zig").validator };
        const lexical = (try extraction_action.execute(scratch, context.registry, input.inputs, .{ .entries = &.{.{ .scope = .{ .state_id = input.inputs.corpus.state_id, .chunk_id = input.inputs.chunks.entries[0].id }, .origin = origin, .token_classifications = &.{}, .outcome = .{ .no_feature_claim = .{ .nodes = &.{.{ .literal = .{ .value = "Invalid\x01text" } }} } } }} })).invalid;
        retained[2] = try (Diagnostic{ .extraction_text = lexical }).copy(a);
        var partial = context;
        partial.references.records.signals = &.{};
        partial.references.records.assignments.checked.prior.prior.source.fields = &.{.{ .unit = .signals, .field = .record, .origin = origin }};
        const gap = (try @import("../../../src/domain/specification_session.zig").initialize(scratch, .{ .bytes = "chosen" }, partial)).blocked;
        retained[5] = try (Diagnostic{ .source_catalogue = gap }).copy(a);
        title_block = try (Diagnostic{ .source_catalogue = @import("../../../src/domain/specification_source_binding.zig").titleRejection(accounted, .conflicting_title_headings) }).copy(a);
    }
    // ADR 0048: a title block enters the report as the candidate's, with no model origin.
    {
        const report: c.Report = .{ .started_at_utc = "", .status = .workflow_blocked, .workflow_outcome = .blocked, .terminal_step = "initialize-specification-generation", .candidate_error = title_block };
        const decoded = try @import("../contracts.zig").decode(c.Report, a, try std.json.Stringify.valueAlloc(a, report, .{}));
        try std.testing.expectEqualDeep(report, decoded);
        try std.testing.expect(decoded.candidate_error.?.origin() == null);
        try std.testing.expectEqual(.conflicting_title_headings, decoded.candidate_error.?.source_catalogue.reason);
    }
    for (retained) |diagnostic| {
        const report: c.Report = .{ .started_at_utc = "", .status = if (diagnostic == .source_catalogue) .workflow_blocked else .workflow_failed, .workflow_outcome = if (diagnostic == .source_catalogue) .blocked else .invalid, .terminal_step = "native-validation", .candidate_error = diagnostic };
        const decoded = try @import("../contracts.zig").decode(c.Report, a, try std.json.Stringify.valueAlloc(a, report, .{}));
        try std.testing.expectEqualDeep(report, decoded);
        try std.testing.expectEqualDeep(origin, decoded.candidate_error.?.origin().?);
        const bytes = try std.json.Stringify.valueAlloc(a, diagnostic, .{});
        for ([_][]const u8{ try @import("../e2e/report.zig").renderMarkdown(a, decoded), try @import("../e2e/report.zig").terminal(a, decoded, "runs", "case") }) |output| {
            try std.testing.expect(std.mem.indexOf(u8, output, bytes) != null);
            try std.testing.expect(std.mem.indexOf(u8, output, "native-validation") != null);
            if (diagnostic == .support_findings) try std.testing.expect(std.mem.indexOf(u8, output, "No upstream repair target can be authorized") != null);
        }
    }
}

test "events and reports preserve native repair changes and text spans after release" {
    const reconciliation_fixture = @import("../../../src/reference_reconciliation_test.zig");
    const reference = @import("../../../src/test_fixtures/reference_reconciliation.zig");
    const repair = @import("../../../src/domain/reference_reconciliation_repair.zig");
    const Diagnostic = @import("../../../src/domain/candidate_validation_diagnostic.zig").Diagnostic;
    const Merge = @import("../../../src/domain/atomic_repair.zig").Merge;
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var retained: Diagnostic = undefined;
    var merged: [2]Merge = undefined;
    {
        var source: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer source.deinit();
        const scratch = source.allocator();
        const inputs = try reconciliation_fixture.prepare(scratch, &.{ "Display a greeting.\n", "Confirm a reservation.\n" });
        defer inputs.deinit();
        const current = try reference.summaries(scratch, try reference.initialize(scratch, inputs.inputs, inputs.extracted, 2), inputs.context());
        var proposal = try reference.global(scratch, current);
        const signals = try scratch.dupe(reference.r.SignalProposal, proposal.signals);
        const good = signals[0].content;
        signals[0].content = .{ .model = .{ .business = .{ .segments = &.{.{ .literal = .{ .value = "Invalid\x01text" } }} } } };
        proposal.signals = signals;
        const candidate: reference.r.Parsed = .{ .input = current, .proposal = .{ .global = proposal } };
        const rejected = (try reference.validate_signals.execute(scratch, (try reference.validate_dispositions.execute(scratch, candidate)).valid, inputs.context())).invalid;
        const authorization = (try repair.authorize(scratch, candidate, inputs.context(), rejected)).model;
        for (0..2) |index| {
            const value = try repair.merge(scratch, try @import("../../../src/domain/typed_text.zig").CanonicalText.fromInputs(scratch, @import("../../../src/test_fixtures/reference_text.zig").normalizer, inputs.inputs), candidate, inputs.context(), authorization, if (index == 0) authorization.operation.replace else .{ .content = good }, .{ .request = .{ .value = 5 }, .attempt = .{ .value = 2 } });
            merged[index] = try value.source.last_repair.?.copy(a);
            const validation = try reference.validate_signals.execute(scratch, (try reference.validate_dispositions.execute(scratch, value)).valid, inputs.context());
            if (index == 0) retained = try (Diagnostic{ .reconciliation = validation.invalid }).copy(a) else try std.testing.expect(validation == .valid);
        }
    }
    try std.testing.expectEqual(.invalid_scalar, retained.reconciliation.issue.expected.text_issue.reason);
    for (merged, 0..) |merge, index| {
        const report: c.Report = .{ .started_at_utc = "", .status = .workflow_failed, .workflow_outcome = if (index == 0) .invalid else .ok, .terminal_step = "validate-signals", .candidate_error = if (index == 0) retained else null, .repairs = &.{merge} };
        const decoded = try @import("../contracts.zig").decode(c.Report, a, try std.json.Stringify.valueAlloc(a, report, .{}));
        try std.testing.expectEqualDeep(report, decoded);
        try std.testing.expectEqual(index == 1, decoded.repairs[0].changed);
        try std.testing.expectEqual(@as(u64, 1), merge.revision_before);
        try std.testing.expectEqual(@as(u64, 2), merge.revision_after);
        const bytes = try std.json.Stringify.valueAlloc(a, report.repairs, .{});
        for ([_][]const u8{ try @import("../e2e/report.zig").renderMarkdown(a, decoded), try @import("../e2e/report.zig").terminal(a, decoded, "runs", "case") }) |output| try std.testing.expect(std.mem.indexOf(u8, output, bytes) != null);
        const event = try @import("../e2e/trace.zig").Trace.stepEvent(a, index + 1, .{ .bytes = "validate-signals" }, .{ .outcome = report.workflow_outcome.? }, decoded);
        const tree = try std.json.parseFromSlice(std.json.Value, a, event, .{});
        try std.testing.expectEqual(index == 1, tree.value.object.get("repairs").?.array.items[0].object.get("changed").?.bool);
    }
}

test "persisted extraction rejection retains its terminal diagnostic in report readback" {
    const native: @import("../../../src/domain/workflow_execution.zig").Rejection = .{ .operation_failed = error.REFERENCE_EXTRACTION_CONTRACT_UNAVAILABLE };
    const value = c.TerminalRejection.fromNative(native);
    const bytes = try std.json.Stringify.valueAlloc(std.testing.allocator, value, .{});
    defer std.testing.allocator.free(bytes);
    var decoded = try std.json.parseFromSlice(c.TerminalRejection, std.testing.allocator, bytes, .{});
    defer decoded.deinit();
    try std.testing.expectEqual(.operation_failed, decoded.value.kind);
    try std.testing.expectEqualStrings("REFERENCE_EXTRACTION_CONTRACT_UNAVAILABLE", decoded.value.detail.?);
}

test "capture failure report retains the failing boundary and subsequent logging failure" {
    const native: @import("../../../src/domain/workflow_execution.zig").Rejection = .{ .model_capture = .{
        .code = .LOG_SERIALIZATION_FAILURE,
        .stage = .source_snapshot,
        .cause = .{ .source_snapshot = .missing_source_chain },
        .origin = .{ .request = .{ .value = 4 }, .kind = .inference, .attempt = .{ .value = 2 } },
        .direction = .request,
        .subsequent_logging_failure = .LOG_SINK_FAILURE,
    } };
    const value = c.TerminalRejection.fromNative(native);
    const bytes = try std.json.Stringify.valueAlloc(std.testing.allocator, value, .{});
    defer std.testing.allocator.free(bytes);
    var decoded = try std.json.parseFromSlice(c.TerminalRejection, std.testing.allocator, bytes, .{});
    defer decoded.deinit();
    try std.testing.expectEqual(.model_capture, decoded.value.kind);
    try std.testing.expectEqualStrings("MODEL_CAPTURE_SOURCE_SNAPSHOT_FAILURE", decoded.value.detail.?);
    try std.testing.expectEqualDeep(native.model_capture, decoded.value.capture_failure.?);
}

test "a terminal rejection names its authority reason, and only an authority rejection has one" {
    const execution = @import("../../../src/domain/workflow_execution.zig");
    const strict = @import("../../../src/domain/strict_json.zig");
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // Every authority reason, and one rejection of every other tag.
    var examples: std.ArrayList(execution.Rejection) = .empty;
    for (std.enums.values(execution.AuthorityReason)) |reason| try examples.append(a, .{ .authority = reason });
    try examples.appendSlice(a, &.{
        .{ .gate = .missing_evidence },
        .{ .operation_failed = error.InvalidCandidatePayload },
        .{ .logging = .LOG_SINK_FAILURE },
        .{ .model_capture = .{ .code = .LOG_SERIALIZATION_FAILURE, .stage = .persistence, .cause = .{ .sink = .LOG_FLUSH_FAILURE }, .origin = null, .direction = .request } },
        .cancelled,
        .deadline_exhausted,
        .{ .token_budget = error.WorkflowTokenBudgetExceeded },
        .{ .retry_limit = @import("../../../src/domain/workflow_retry.zig").Exhaustion.init(.{ .bytes = "account" }, .{ .value = 1 }, 2).? },
    });
    // No tag is left out of the examples, so a new one cannot be left out of the projection.
    inline for (@typeInfo(execution.Rejection).@"union".fields) |field| {
        var seen = false;
        for (examples.items) |native| seen = seen or std.mem.eql(u8, @tagName(native), field.name);
        try std.testing.expect(seen);
    }
    const later: execution.Rejection = .{ .logging = .LOG_FLUSH_FAILURE };
    for (examples.items) |native| {
        const value = c.TerminalRejection.fromNative(native);
        try std.testing.expectEqual(native == .authority, value.reason != null);
        if (native == .authority) {
            try std.testing.expectEqual(native.authority, value.reason.?);
            try std.testing.expect(value.detail == null);
        }
        // As the terminal rejection, and as the first cause it replaced, through the report's writer and
        // strict reader: a capture failure is never a first cause, and a lone failure has none.
        const first = execution.FirstCause.replacedBy(native, later);
        const report: c.Report = .{ .started_at_utc = "", .status = .workflow_failed, .terminal_rejection = value, .first_cause = if (first) |cause| try c.FirstCause.fromNative(a, cause) else null };
        const readback = try strict.decode(c.Report, a, try std.json.Stringify.valueAlloc(a, report, .{}), .{ .maximum_depth = 64 });
        try std.testing.expectEqualDeep(report.terminal_rejection, readback.terminal_rejection);
        try std.testing.expectEqualDeep(report.first_cause, readback.first_cause);
        try std.testing.expectEqual(native != .model_capture, readback.first_cause != null);
        if (first) |cause| {
            try std.testing.expectEqual(std.meta.activeTag(cause) == .authority, readback.first_cause.?.reason != null);
            try std.testing.expectEqual(std.meta.activeTag(cause) == .retry_limit, readback.first_cause.?.exhaustion != null);
            // Widened for the first native rejection, it is the projection of the same rejection.
            try std.testing.expectEqualDeep(c.TerminalRejection.fromNative(cause.rejection()), readback.first_cause.?.asTerminal());
        }
    }
    // The pairing is closed: a reason on another tag, an authority rejection without one and an unknown
    // reason are rejected; a member left out is too.
    const members = ",\"detail\":null,\"capture_failure\":null}";
    for ([_][]const u8{
        "{\"kind\":\"authority\",\"reason\":null" ++ members,
        "{\"kind\":\"cancelled\",\"reason\":\"gate_drift\"" ++ members,
        "{\"kind\":\"authority\",\"reason\":\"not_a_reason\"" ++ members,
        "{\"kind\":\"authority\"" ++ members,
    }) |bytes| try std.testing.expectError(error.InvalidJsonDocument, strict.decode(c.TerminalRejection, a, bytes, .{ .maximum_depth = 8 }));
    const accepted = try strict.decode(c.TerminalRejection, a, "{\"kind\":\"authority\",\"reason\":\"registry_drift\"" ++ members, .{ .maximum_depth = 8 });
    try std.testing.expectEqual(.registry_drift, accepted.reason.?);
    // The first cause is closed likewise, and its kind has no capture failure: a report that names one, a
    // reason or exhaustion facts beside another kind, an authority cause or an exhaustion without them,
    // a member left out and a member it does not have are all rejected.
    const facts = try std.json.Stringify.valueAlloc(a, try @import("../../../src/domain/workflow_retry.zig").Exhaustion.init(.{ .bytes = "account" }, .{ .value = 1 }, 2).?.describe(a), .{});
    const first_members = ",\"detail\":null,\"exhaustion\":null}";
    for ([_][]const u8{
        "{\"kind\":\"model_capture\",\"reason\":null" ++ first_members,
        "{\"kind\":\"authority\",\"reason\":null" ++ first_members,
        "{\"kind\":\"cancelled\",\"reason\":\"gate_drift\"" ++ first_members,
        "{\"kind\":\"retry_limit\",\"reason\":null" ++ first_members,
        "{\"kind\":\"cancelled\",\"reason\":null,\"detail\":null}",
        "{\"kind\":\"cancelled\",\"reason\":null,\"detail\":null,\"exhaustion\":null,\"unknown\":true}",
        try std.fmt.allocPrint(a, "{{\"kind\":\"cancelled\",\"reason\":null,\"detail\":null,\"exhaustion\":{s}}}", .{facts}),
    }) |bytes| try std.testing.expectError(error.InvalidJsonDocument, strict.decode(c.FirstCause, a, bytes, .{ .maximum_depth = 16 }));
    const exhausted = try strict.decode(c.FirstCause, a, try std.fmt.allocPrint(a, "{{\"kind\":\"retry_limit\",\"reason\":null,\"detail\":null,\"exhaustion\":{s}}}", .{facts}), .{ .maximum_depth = 16 });
    try std.testing.expectEqual(@as(u64, 2), exhausted.exhaustion.?.completed_executions);
}

test "provider content rejection survives retirement and projects exact native event evidence" {
    const obs = @import("../e2e/observation.zig");
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var retained: obs.LastModelRejection = .{};
    defer retained.deinit(std.testing.allocator);
    var reason = "missing_final_text".*;
    const origin: @import("../../../src/domain/model_candidate_origin.zig").Origin = .{ .request = .{ .value = 8 }, .attempt = .{ .value = 2 } };
    const observed: c.Report = .{ .started_at_utc = "", .status = .workflow_failed, .last_model_origin = origin, .provider_origin = origin, .provider_diagnostic = &reason, .provider_content_diagnostic = .missing_final_text };
    try retained.observe(std.testing.allocator, 11, observed);
    @memset(&reason, 'x');
    var terminal: c.Report = .{ .started_at_utc = "", .status = .workflow_failed };
    try retained.observe(std.testing.allocator, 12, terminal);
    try retained.project(a, 12, &terminal);
    retained.deinit(std.testing.allocator);
    try std.testing.expectEqualStrings("missing_final_text", terminal.last_provider_rejection.?.reason);
    try std.testing.expectEqualDeep(origin, terminal.last_provider_rejection.?.origin.?);
    try std.testing.expectEqual(@as(usize, 11), terminal.last_provider_rejection.?.call.?);
    try std.testing.expect(terminal.last_protocol_rejection == null);
    const event = try @import("../e2e/trace.zig").Trace.stepEvent(a, 14, .{ .bytes = "observe-provider" }, .{ .outcome = .failed }, observed);
    const tree = try std.json.parseFromSlice(std.json.Value, a, event, .{});
    try std.testing.expectEqualStrings("missing_final_text", tree.value.object.get("provider_content_diagnostic").?.string);
    // Pre-call authorization never inherits the previous exchange's origin.
    for ([_]usize{ 0, 12 }) |prior_calls| {
        terminal.provider_diagnostic = "authentication_failed";
        terminal.last_model_origin = if (prior_calls == 0) null else origin;
        try retained.observe(std.testing.allocator, prior_calls, terminal);
        try retained.project(a, prior_calls, &terminal);
        try std.testing.expect(terminal.last_provider_rejection.?.call == null);
        try std.testing.expect(terminal.last_provider_rejection.?.origin == null);
    }
    var calls = [_]obs.Call{.{ .origin = origin, .step = "prior-call", .provider_diagnostic = "missing_final_text" }};
    try obs.correlate(a, &calls, &terminal);
    try std.testing.expectEqualStrings("missing_final_text", calls[0].provider_diagnostic.?);
    try std.testing.expectEqualStrings("authentication_failed", terminal.provider_diagnostic.?);
    try std.testing.expect(terminal.provider_origin == null);
}

test "native correction links retain first observation invalidation rebuild and unresolved work" {
    const execution = @import("../../../src/domain/workflow_execution.zig");
    const Progress = @import("../e2e/progress.zig").Progress;
    var progress = Progress.init(std.testing.allocator);
    defer progress.deinit();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var report: c.Report = .{ .started_at_utc = "", .status = .workflow_failed, .last_operation_rejection = .{ .cause = .UnsafeSpecificationRepair, .outcome = .blocked } };
    try progress.observe(2, "authorize", report, null);
    report.last_operation_rejection = null;
    const permit: @import("../../../src/domain/workflow_retry.zig").Permit = .{ .key = .{ .scope = @splat(1), .target = @splat(2), .family = @splat(3) }, .authorization = @splat(4), .revision = 1, .maximum_targets = 1 };
    try progress.observe(3, "merge", report, execution.AppliedEffects{ .invalidations = .initMany(&.{ .identified_specification_content, .specification_support_review }), .repair = .{ .merged = .{ .permit = permit, .changed = true, .revision_after = 2, .validation = .dependent_review } } });
    try progress.observe(4, "rebuild-content", report, execution.AppliedEffects{ .writes = .initOne(.identified_specification_content) });
    try progress.observe(5, "failed-merge", report, null);
    try progress.project(a, &report);
    progress.deinit();
    progress = Progress.init(std.testing.allocator);
    try std.testing.expectEqual(@as(usize, 2), report.first_native_rejection.?.sequence);
    try std.testing.expectEqualStrings("authorize", report.first_native_rejection.?.step);
    try std.testing.expectEqual(.UnsafeSpecificationRepair, report.first_native_rejection.?.evidence.operation.cause);
    try std.testing.expectEqual(@as(usize, 2), report.corrections.len);
    try std.testing.expectEqualDeep(permit, report.corrections[0].repair.?.merged.permit);
    try std.testing.expectEqual(@as(u64, 2), report.corrections[0].repair.?.merged.revision_after);
    try std.testing.expectEqualDeep(c.WorkLink{ .key = .identified_specification_content, .invalidated_at = 3 }, report.corrections[1].rebuilt[0]);
    try std.testing.expectEqualDeep(&[_]c.WorkLink{.{ .key = .specification_support_review, .invalidated_at = 3 }}, report.outstanding_work);
    const readback = try @import("../contracts.zig").decode(c.Report, a, try std.json.Stringify.valueAlloc(a, report, .{}));
    try std.testing.expectEqualDeep(report.corrections, readback.corrections);
    const renamed = try std.json.Stringify.valueAlloc(a, report, .{});
    try std.testing.expect(std.mem.indexOf(u8, renamed, "\"first_native_rejection\"") != null);
    const removed_label = "first_" ++ "observed_defect";
    const obsolete = try std.mem.replaceOwned(u8, a, renamed, "first_native_rejection", removed_label);
    try std.testing.expectError(error.InvalidEvaluationContract, @import("../contracts.zig").decode(c.Report, a, obsolete));
    const old_version = try std.mem.replaceOwned(u8, a, renamed, @tagName(c.report_schema), "spec-e2e-report/v2");
    try std.testing.expectError(error.InvalidEvaluationContract, @import("../contracts.zig").decode(c.Report, a, old_version));
    const previous_version = try std.mem.replaceOwned(u8, a, renamed, @tagName(c.report_schema), "spec-e2e-report/v24");
    try std.testing.expectError(error.InvalidEvaluationContract, @import("../contracts.zig").decode(c.Report, a, previous_version));
    // Every member is required: the previous version's shape, which has no first cause, is not readable
    // under the current name either.
    const previous_shape = try std.mem.replaceOwned(u8, a, renamed, "\"first_cause\":null,", "");
    try std.testing.expectError(error.InvalidEvaluationContract, @import("../contracts.zig").decode(c.Report, a, previous_shape));
    const missing_version = try std.mem.replaceOwned(u8, a, renamed, "\"schema\":\"" ++ @tagName(c.report_schema) ++ "\",", "");
    try std.testing.expectError(error.InvalidEvaluationContract, @import("../contracts.zig").decode(c.Report, a, missing_version));
    const text = try @import("../e2e/report.zig").renderMarkdown(a, readback);
    try std.testing.expect(std.mem.indexOf(u8, text, "First native rejection") != null);
    try std.testing.expect(std.mem.indexOf(u8, text, "not proven root cause") != null);
    var fresh: c.Report = .{ .started_at_utc = "", .status = .workflow_failed };
    try progress.project(a, &fresh);
    try std.testing.expect(fresh.first_native_rejection == null and fresh.corrections.len == 0 and fresh.outstanding_work.len == 0);
}

test "build evidence preserves bytes deletion and incompleteness and marks credential redaction" {
    const provenance = @import("../../../build/provenance.zig");
    const save = @import("../e2e/build_evidence.zig").save;
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    for (0..3) |example| {
        var destination = std.testing.tmpDir(.{});
        defer destination.cleanup();
        const store: @import("../evidence.zig").Store = .{ .io = std.testing.io, .allocator = a, .run = destination.dir, .secrets = &.{"MOCK_CREDENTIAL"} };
        const bundle: provenance.Bundle = .{ .identity = .{ .revision = "MOCK_REVISION", .source_sha256 = "MOCK_HASH", .modified = true }, .inputs = &.{ .{ .path = "src/untracked.zig", .state = .captured, .bytes = if (example == 1) "MOCK_CREDENTIAL" else "new source" }, .{ .path = "src/deleted.zig", .state = .deleted } }, .complete = example != 2 };
        const state = try save(store, try std.json.Stringify.valueAlloc(a, bundle, .{}));
        try std.testing.expectEqual(@as(@TypeOf(state), if (example == 0) .captured else if (example == 1) .redacted else .incomplete), state);
        const bytes = try @import("../files.zig").read(std.testing.io, a, destination.dir, "build-inputs.json");
        try std.testing.expect(std.mem.indexOf(u8, bytes, "MOCK_CREDENTIAL") == null);
        const readback = try @import("../contracts.zig").decode(provenance.Bundle, a, bytes);
        try std.testing.expectEqualStrings(if (example == 1) "[REDACTED_CREDENTIAL]" else "new source", readback.inputs[0].bytes.?);
        try std.testing.expectEqual(.deleted, readback.inputs[1].state);
        try std.testing.expectEqual(example == 0, readback.complete);
        try std.testing.expectError(error.PathAlreadyExists, save(store, bytes));
        var invalid = bundle;
        invalid.schema = "build-inputs/v2";
        try std.testing.expectError(error.InvalidBuildInputs, save(store, try std.json.Stringify.valueAlloc(a, invalid, .{})));
        invalid = bundle;
        invalid.inputs = &.{.{ .path = "src/missing.zig", .state = .captured }};
        try std.testing.expectError(error.InvalidBuildInputs, save(store, try std.json.Stringify.valueAlloc(a, invalid, .{})));
    }
}

const ProductionRun = struct {
    const Runner = @import("../../../src/application/workflow_pipeline_runner.zig").Runner;
    const Bindings = @import("../../../src/application/workflow_engine_child_bindings.zig");
    const execution = @import("../../../src/domain/workflow_execution.zig");
    const workflow = @import("../../../src/domain/workflow.zig");
    const admission = @import("../baseline/admission.zig");
    const provider = @import("../../../src/domain/llm_provider_operation.zig");
    const Mode = enum { global_budget, required_output_limit, required_source_output_limit };
    allocator: std.mem.Allocator,
    runner: *Runner,
    base: Bindings.ChildBindings,
    fake: *@import("../../../src/adapters/provider/fake_llm_provider.zig").FakeLLMProvider,
    tracker: *admission.Tracker,
    mode: Mode,
    sequence: usize = 0,
    exchanges: std.ArrayList(admission.Exchange) = .empty,
    required_source_sends: usize = 0,
    records_sends: usize = 0,
    semantic_after_generation: usize = 0,
    budget_before_stop: ?u128 = null,
    budget_stop_call: ?usize = null,
    stop_sends: usize = 0,
    /// ADR 0039: runaway re-sends, each the identical request at the
    /// configured runaway-retry temperature.
    resend_sends: usize = 0,
    failure: ?anyerror = null,
    /// The provider call in flight: its scripted answer's arena and what `beforeInvoke` observed.
    call_arena: ?std.heap.ArenaAllocator = null,
    call_origin: ?@import("../../../src/domain/model_candidate_origin.zig").Origin = null,
    call_usage: ?provider.ProviderUsage = null,
    call_stopped: bool = false,
    call_required_source: bool = false,
    call_records: bool = false,

    fn consumeLease(context: *@import("../../../src/ports/provider_authorization_lease.zig").Context, reference: *const provider.ValidatedProviderAuthorizationLeaseRef, binding: *const @import("../../../src/domain/llm_provider_binding.zig").ValidatedProviderModelBinding, request: *const provider.IdentifiedProviderNeutralModelRequest, invoked: *const provider.InvokedProviderOperation, now: @import("../../../src/ports/provider_authorization_lease.zig").Error!u64) @import("../../../src/ports/provider_authorization_lease.zig").Error!@import("../../../src/ports/provider_authorization_lease.zig").Capability {
        const runner: *Runner = @ptrCast(@alignCast(context));
        const state = if (runner.model_accounting) |*value| value else return error.AuthorizationDenied;
        const port = state.authorization_leases.port(runner.provider_clock.?, runner.runtime);
        return port.consume_fn(port.context, reference, binding, request, invoked, now);
    }

    fn bindings(self: *@This()) Bindings.ChildBindings {
        return .{ .context = self, .vtable = &.{ .validate_operation_registry = selectValid, .parse_invocation = selectValid, .select_workflow = selectValid, .prepare_workflow = ready, .selected_graph = graph, .invoke_invocation = invocation, .invoke_step = step, .finalize = finalize } };
    }
    fn cast(context: *anyopaque) *@This() {
        return @ptrCast(@alignCast(context));
    }
    fn selectValid(_: *anyopaque) Bindings.SelectionStepOutcome {
        return .ok;
    }
    fn ready(_: *anyopaque) Bindings.PreparationOutcome {
        return .ok;
    }
    fn graph(context: *const anyopaque) *const @import("../../../src/domain/workflow_compilation.zig").CompiledWorkflow {
        const self: *const @This() = @ptrCast(@alignCast(context));
        return self.runner.selected.graph;
    }
    fn invocation(context: *anyopaque) execution.Applied {
        return cast(context).base.invokeInvocation();
    }
    fn finalize(context: *anyopaque, outcome: @import("../../../src/domain/run_outcome.zig").Outcome) @import("../../../src/domain/run_outcome.zig").Outcome {
        return cast(context).base.finalizeOutcome(outcome);
    }
    /// A failed check ends its hook and is the run's failure, which the test returns after the run.
    fn hookFailed(self: *@This(), failure: anyerror) void {
        if (self.failure == null) self.failure = failure;
    }
    /// Runs inside the provider call: a `request-model` step runs every stage of a request in one
    /// step (ADR 0030), so no step boundary precedes the call. The scripted answer outlives this
    /// hook in `call_arena` until `afterInvoke`.
    fn beforeInvoke(context: *anyopaque) void {
        const self = cast(context);
        const data = @import("../../../src/domain/pipeline_data.zig");
        const requests = @import("../../../src/application/model_request_workflow.zig");
        const Origin = @import("../../../src/domain/model_candidate_origin.zig").Origin;
        std.debug.assert(self.call_arena == null);
        self.call_arena = .init(self.allocator);
        const arena = &self.call_arena.?;
        var origin: ?Origin = null;
        var usage: ?provider.ProviderUsage = null;
        var stopped = false;
        var required_source = false;
        var records = false;
        {
            const view: data.View = .{ .slots = self.runner.envelope.slots };
            const request = requests.readCurrent(&view, requests.prepared_schema) catch unreachable;
            const attempt = @import("../../../src/domain/model_attempt_accounting.zig").latestAttempt(self.runner.model_accounting.?.attempts).ordinal();
            origin = .{ .request = request.ledger().indexOf(request.id()).?, .attempt = attempt };
            if (request.runawayResend()) |repeated| {
                // The re-send directly follows the runaway attempt it repeats, at
                // the configured runaway-retry temperature.
                std.testing.expectEqual(attempt.value, repeated.model_attempt_ordinal.value + 1) catch |err| return self.hookFailed(err);
                std.testing.expectEqual(.runaway_resend, request.prepared().?.sampling) catch |err| return self.hookFailed(err);
                std.testing.expectEqualDeep(request.binding().controls.temperature(.runaway_resend), request.prepared().?.temperature()) catch |err| return self.hookFailed(err);
                self.resend_sends += 1;
            } else std.testing.expectEqual(.configured, request.prepared().?.sampling) catch |err| return self.hookFailed(err);
            const generating = view.contains(.specification_generation_session) or view.contains(.identified_specification_content);
            required_source = request.id().purpose == .semantic_review;
            // Spec reviews sources only before generation.
            if (required_source and generating) self.semantic_after_generation += 1;
            records = request.id().immutable_unit_owner_id == .specification_unit and request.id().purpose == .initial_generation and
                @import("../../../src/domain/specification_result_definitions.zig").Generation.parse(request.packet().?.resultDefinition().?) == .records;
            // Every request carries the configured model's registered controls,
            // whichever provider the shipped case selects.
            std.testing.expectEqual(request.binding().registry_entry.capabilities.inferenceControls(@import("../../../src/test_fixtures/model_temperatures.zig").temperatures), request.prepared().?.controls) catch |err| return self.hookFailed(err);
            const body = @import("../../../src/test_fixtures/spec_generation_responses.zig").build(arena.allocator(), view, .{ .attempt = attempt.value, .entities_required = self.mode == .global_budget }) catch |err| std.debug.panic("offline production candidate: {s}", .{@errorName(err)});
            self.fake.invocation_plan = .{ .complete = .{ .content = body, .input_tokens = 5, .output_tokens = 2 } };
            if ((self.mode == .required_output_limit and request.id().immutable_unit_owner_id == .specification_unit) or
                (self.mode == .required_source_output_limit and required_source))
            {
                self.fake.invocation_plan = .{ .stopped = .{ .reason = .output_limit, .input_tokens = 5, .output_tokens = 2048 } };
                stopped = true;
                usage = provider.ProviderUsage.init(5, 2048, 2053).?;
            } else if (self.mode == .global_budget and records and self.records_sends == 0) {
                const tokens = self.runner.tokenLedger().snapshot();
                std.testing.expect(tokens.total_tokens < tokens.total_budget.value) catch |err| return self.hookFailed(err);
                self.budget_before_stop = tokens.total_tokens;
                const crossing_usage = std.math.cast(u64, @as(u128, tokens.total_budget.value) + 1 - tokens.total_tokens).?;
                self.fake.invocation_plan.complete.input_tokens = crossing_usage - 1;
                self.fake.invocation_plan.complete.output_tokens = 1;
                usage = provider.ProviderUsage.init(crossing_usage - 1, 1, crossing_usage).?;
            } else usage = provider.ProviderUsage.init(5, 2, 7).?;
        }
        self.call_origin = origin;
        self.call_usage = usage;
        self.call_stopped = stopped;
        self.call_required_source = required_source;
        self.call_records = records;
    }
    fn afterInvoke(context: *anyopaque) void {
        const self = cast(context);
        defer {
            self.call_arena.?.deinit();
            self.call_arena = null;
        }
        self.exchanges.append(self.allocator, .{ .call = self.fake.invocation_call_count, .origin = self.call_origin.?, .usage = self.call_usage }) catch |err| return self.hookFailed(err);
        if (self.mode == .global_budget and self.call_records and self.records_sends == 0) {
            std.testing.expect(self.budget_stop_call == null) catch |err| return self.hookFailed(err);
            self.budget_stop_call = self.fake.invocation_call_count;
        }
        if (self.call_records) self.records_sends += 1;
        if (self.call_required_source) self.required_source_sends += 1;
        if (self.call_stopped) self.stop_sends += 1;
    }
    fn step(context: *anyopaque, id: workflow.WorkflowStepId) execution.Applied {
        const self = cast(context);
        const data = @import("../../../src/domain/pipeline_data.zig");
        const result = self.base.invokeStep(id);
        self.sequence += 1;
        const current: data.View = .{ .slots = self.runner.envelope.slots };
        self.tracker.observe(&current, self.sequence, self.fake.invocation_call_count) catch |err| {
            self.failure = err;
            return .{ .rejected = .{ .operation_failed = error.HarnessFailureStopped } };
        };
        return result;
    }
};

/// Counts production feature-log event rows containing both fragments.
fn featureLogRows(io: std.Io, a: std.mem.Allocator, project: std.Io.Dir, event: []const u8, code: []const u8) !usize {
    var specs = try project.openDir(io, "specs", .{ .iterate = true });
    defer specs.close(io);
    var walker = try specs.walk(a);
    defer walker.deinit();
    var count: usize = 0;
    while (try walker.next(io)) |entry| {
        if (entry.kind != .file or !std.mem.endsWith(u8, entry.basename, ".log") or std.mem.indexOf(u8, entry.path, "logs/events/") == null) continue;
        const bytes = try entry.dir.readFileAlloc(io, entry.basename, a, .limited(64 * 1024 * 1024));
        var lines = std.mem.splitScalar(u8, bytes, '\n');
        while (lines.next()) |line| {
            if (std.mem.indexOf(u8, line, event) != null and std.mem.indexOf(u8, line, code) != null) count += 1;
        }
    }
    return count;
}

test "production workflow enforces one global token budget and fails required stops typed" {
    const Runtime = @import("../../../src/composition/root.zig").Runtime;
    const Mode = ProductionRun.Mode;
    const admission = @import("../baseline/admission.zig");
    const io = std.testing.io;
    for (std.meta.tags(Mode)) |mode| {
        errdefer std.debug.print("offline production scenario: {s}\n", .{@tagName(mode)});
        var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer arena.deinit();
        const a = arena.allocator();
        const choice = try c.parse(a, if (mode == .global_budget) @embedFile("../../e2e/wf-002-loan-renewal/workflow.case.json") else @embedFile("../../e2e/wf-001-hello-world/node-vitest/workflow.case.json"));
        var captured = try fixture.capture(io, a, .cwd(), choice);
        // ADR 0011: the project configuration supplies the budget. A value unlike the
        // shipped one shows the ledger starts from the configuration.
        captured.config = try std.mem.replaceOwned(u8, a, captured.config, "\"workflowTokenBudget\": 125000", "\"workflowTokenBudget\": 90000");
        try std.testing.expect(std.mem.indexOf(u8, captured.config, "\"workflowTokenBudget\": 90000") != null);
        if (mode == .required_source_output_limit) {
            captured.config = try std.mem.replaceOwned(u8, a, captured.config, "\"sourcePreservationCheck\": false", "\"sourcePreservationCheck\": true");
            try std.testing.expect(std.mem.indexOf(u8, captured.config, "\"sourcePreservationCheck\": true") != null);
        }
        var project = std.testing.tmpDir(.{});
        defer project.cleanup();
        try materializeQuiet(io, project.dir, captured);
        var runtime: Runtime = undefined;
        runtime.init(io, std.testing.allocator, project.dir, .{});
        defer runtime.deinit();
        try std.testing.expect(runtime.boot == .ready);
        var invocation = runtime.invocation(&.{ choice.workflow_id, "--feature", choice.feature, "--reference", choice.reference }, .{ .snapshots = try familySnapshots((try configured(a, captured)).family, "offline-production-credential") });
        defer invocation.deinit();
        const bindings = invocation.bindings();
        try std.testing.expectEqual(.ok, bindings.invokeValidateOperationRegistry());
        try std.testing.expectEqual(.ok, bindings.invokeParseInvocation());
        try std.testing.expectEqual(.ok, bindings.invokeSelectWorkflow());
        try std.testing.expectEqual(.ok, bindings.invokePrepareWorkflow());
        const runner = &invocation.pipeline_runner.?;
        var clock: @import("../../../src/provider_authorization_test_fixture.zig").TestClock = .{};
        runner.provider_clock = clock.port();
        var authorization: @import("../../../src/adapters/provider/fake_provider_authorization.zig").FakeProviderAuthorization = .{ .allocator = std.testing.allocator };
        runtime.native.model_requests.stages.prepare_authorization.action = .{ .authorization = authorization.port() };
        var fake: @import("../../../src/adapters/provider/fake_llm_provider.zig").FakeLLMProvider = .{
            .allocator = std.testing.allocator,
            .authorization_leases = .{ .context = @ptrCast(runner), .clock = runner.provider_clock.?, .runtime = runner.runtime, .consume_fn = ProductionRun.consumeLease },
            .invocation_plan = .{ .complete = .{ .content = "{}", .input_tokens = 5, .output_tokens = 2 } },
        };
        runtime.native.model_requests.stages.invoke_model.action = .{ .provider = fake.interface() };
        var tracker: admission.Tracker = .init(std.testing.allocator);
        defer tracker.deinit();
        var scripted: ProductionRun = .{ .allocator = a, .runner = runner, .base = bindings, .fake = &fake, .tracker = &tracker, .mode = mode };
        fake.before_invoke = .{ .context = &scripted, .run = ProductionRun.beforeInvoke };
        fake.after_invoke = .{ .context = &scripted, .run = ProductionRun.afterInvoke };
        const outcome = @import("../../../src/application/workflow_engine_orchestrator.zig").run(scripted.bindings());
        if (scripted.failure) |err| return err;
        try std.testing.expectEqual(@as(usize, 0), scripted.semantic_after_generation);
        // ADR 0011: every provider-applied stop reaches the production feature log
        // with its exact reason; nothing else emits it.
        const provider_stops = try featureLogRows(io, a, project.dir, "|model.provider_stopped|", "|OUTPUT_LIMIT|");
        // ADR 0039: each runaway is re-sent once and logged; the re-send's own
        // runaway is logged as a stop and ends the request.
        const resent = try featureLogRows(io, a, project.dir, "|model.runaway_resent|", "|OUTPUT_LIMIT|");
        // A runaway is never logged as a missing final answer.
        try std.testing.expectEqual(@as(usize, 0), try featureLogRows(io, a, project.dir, "|", "|MISSING_FINAL_TEXT|"));
        const required_stop = mode != .global_budget;
        try std.testing.expectEqual(@as(usize, if (required_stop) 2 else 0), provider_stops);
        try std.testing.expectEqual(@as(usize, @intFromBool(required_stop)), resent);
        try std.testing.expectEqual(@as(usize, @intFromBool(required_stop)), scripted.resend_sends);
        // The E2E report marks each re-send and the attempt it repeats.
        var report: @import("../e2e/contracts.zig").Report = .{ .started_at_utc = "", .status = .workflow_failed };
        try @import("../e2e/observation.zig").capture(a, runner, &report);
        var marked: usize = 0;
        for (report.attempts) |entry| if (entry.resends) |repeated| {
            try std.testing.expectEqual(entry.origin.attempt.value - 1, repeated);
            // Each attempt is attributed by the native identity the runaway targeted.
            const stage = @import("../baseline/stages.zig").classify(entry.purpose, entry.owner_kind);
            try std.testing.expectEqual(@as(@TypeOf(stage), if (mode == .required_source_output_limit) .review else .generation), stage);
            marked += 1;
        };
        try std.testing.expectEqual(scripted.resend_sends, marked);
        const audit = tracker.snapshot(true);
        try admission.validate(a, audit, scripted.exchanges.items);
        const escaped = try admission.measure(audit, scripted.exchanges.items);
        try std.testing.expectEqual(.measured, escaped.status);
        try std.testing.expectEqual(@as(u64, 0), escaped.escaped_values);
        try std.testing.expectEqual(@as(u64, 0), escaped.escaped_origins);
        try std.testing.expect(escaped.admitted_values > 0);
        const tokens = runner.tokenLedger().snapshot();
        var actual_tokens: u128 = 0;
        for (scripted.exchanges.items) |exchange| actual_tokens += exchange.usage.?.total_tokens;
        try std.testing.expectEqual(actual_tokens, tokens.total_tokens);
        try std.testing.expectEqual(@as(u64, 90_000), tokens.total_budget.value);
        const roots = runtime.boot.ready.roots.registry();
        const selected_feature = try @import("../../../src/domain/feature_directory.zig").validate(a, .{ .bytes = choice.feature }, roots.featureDirectoryRoots());
        const paths = try artifacts.resolveFeaturePaths(a, roots.featureArtifactRoots(), selected_feature);
        try std.testing.expectError(error.FileNotFound, project.dir.access(io, paths.get(.specification).project_relative, .{}));
        if (mode == .global_budget) {
            try std.testing.expect(outcome == .execution_rejected);
            try std.testing.expect(outcome.execution_rejected == .token_budget);
            try std.testing.expectEqual(error.WorkflowTokenBudgetExceeded, outcome.execution_rejected.token_budget);
            try std.testing.expectEqual(@as(u128, 90_001), tokens.total_tokens);
            try std.testing.expect(scripted.budget_before_stop.? > 0);
            const last = scripted.exchanges.items[scripted.exchanges.items.len - 1];
            try std.testing.expectEqual(tokens.total_tokens, scripted.budget_before_stop.? + last.usage.?.total_tokens);
            try std.testing.expectEqual(scripted.budget_stop_call.?, scripted.exchanges.items.len);
            try std.testing.expectEqual(fake.invocation_call_count, scripted.budget_stop_call.?);
            try std.testing.expectEqual(@as(usize, 1), scripted.records_sends);
            const view: @import("../../../src/domain/pipeline_data.zig").View = .{ .slots = runner.envelope.slots };
            try std.testing.expect(!view.contains(.published_workflow_output));
            var entity_fields: usize = 0;
            for (audit.checks) |check| if (check.subject == .specification and check.subject.specification.unit == .entities and check.subject.specification.record_kind == .entity) {
                entity_fields += 1;
            };
            try std.testing.expect(entity_fields >= 1);
            continue;
        }
        try std.testing.expect(outcome == .execution);
        try std.testing.expectEqual(.failed, outcome.executionStatus().?);
        // The runaway and its re-send both stopped; the request fails typed.
        try std.testing.expectEqual(@as(usize, 2), scripted.stop_sends);
        try std.testing.expectEqual(.RunawayRepeated, runner.last_operation_rejection.?.cause);
        if (mode == .required_source_output_limit) {
            try std.testing.expectEqual(@as(usize, 2), scripted.required_source_sends);
            const view: @import("../../../src/domain/pipeline_data.zig").View = .{ .slots = runner.envelope.slots };
            try std.testing.expect((try @import("../../../src/application/specification_support_workflow.zig").progress(&view)) == .initial);
        } else try std.testing.expectEqual(@as(usize, 0), scripted.required_source_sends);
    }
}

const provider_keys = @import("../../../src/adapters/provider/provider_api_key.zig");
const provider_transport = @import("../../../src/adapters/provider/model_http_transport.zig");

/// The provider and model the shipped case's generation slot configures, so
/// these tests follow the case instead of naming a provider.
const Configured = struct { family: provider_keys.Family, provider: []const u8, model: []const u8 };

fn configured(a: std.mem.Allocator, captured: fixture.Capture) !Configured {
    const config = try std.json.parseFromSliceLeaky(std.json.Value, a, captured.config, .{});
    const slot = config.object.get("models").?.object.get("slots").?.object.get("spec_generation").?;
    const provider = slot.object.get("provider").?.string;
    for (std.enums.values(provider_keys.Family)) |family| {
        if (std.mem.eql(u8, family.configSchema().providerId().?, provider)) return .{ .family = family, .provider = provider, .model = slot.object.get("model").?.string };
    }
    return error.UnknownConfiguredProvider;
}

/// A harness-supplied key for one family and none for any other.
fn familySnapshots(family: provider_keys.Family, raw: ?[]const u8) !provider_keys.Supplied {
    var supplied: provider_keys.Supplied = .initFill(null);
    supplied.set(family, try provider_keys.Snapshot.capture(std.testing.allocator, raw));
    return supplied;
}

/// Answers each request in its own family's wire shape: one fixed text, or
/// reasoning alone when `text` is null, with usage of 884 input and 48 output.
const ProviderWire = struct {
    allocator: std.mem.Allocator,
    model: []const u8,
    text: ?[]const u8,
    calls: usize = 0,
    last_body: []const u8 = "",

    fn port(self: *ProviderWire) provider_transport.Port {
        return .{ .context = @ptrCast(self), .exchange_fn = exchange };
    }

    fn exchange(context: *provider_transport.Context, _: std.mem.Allocator, request: provider_transport.Request) provider_transport.Error!provider_transport.Response {
        const self: *ProviderWire = @ptrCast(@alignCast(context));
        self.calls += 1;
        self.last_body = switch (request.target) {
            .aws_bedrock => if (self.text) |text| try std.json.Stringify.valueAlloc(self.allocator, .{
                .output = .{ .message = .{ .role = "assistant", .content = .{.{ .text = text }} } },
                .stopReason = "end_turn",
                .usage = .{ .inputTokens = 884, .outputTokens = 48, .totalTokens = 932 },
            }, .{}) else "{\"output\":{\"message\":{\"role\":\"assistant\",\"content\":[{\"reasoningContent\":{\"reasoningText\":{\"text\":\"metadata\"}}}]}},\"stopReason\":\"end_turn\",\"usage\":{\"inputTokens\":884,\"outputTokens\":48,\"totalTokens\":932}}",
            .anthropic => try messagesBody(self.allocator, self.model, self.text),
        };
        return .{ .received = .{ .status = 200, .body = self.last_body } };
    }

    fn messagesBody(allocator: std.mem.Allocator, model: []const u8, text: ?[]const u8) std.mem.Allocator.Error![]const u8 {
        const Usage = struct { input_tokens: u64 = 884, output_tokens: u64 = 48, cache_creation_input_tokens: ?u64 = null, cache_read_input_tokens: ?u64 = null, cache_creation: ?u8 = null, output_tokens_details: ?u8 = null, server_tool_use: ?u8 = null, service_tier: []const u8 = "standard", inference_geo: ?[]const u8 = null, speed: ?[]const u8 = null };
        const Envelope = struct { id: []const u8 = "msg_offline", type: []const u8 = "message", role: []const u8 = "assistant", model: []const u8, content: []const u8, stop_reason: []const u8 = "end_turn", stop_sequence: ?u8 = null, stop_details: ?u8 = null, usage: Usage = .{}, container: ?u8 = null, diagnostics: ?u8 = null };
        const content = if (text) |value| try std.json.Stringify.valueAlloc(allocator, .{.{ .type = "text", .text = value, .citations = null }}, .{}) else "[{\"type\":\"thinking\",\"thinking\":\"metadata\",\"signature\":\"offline\"}]";
        const placeholder = "@@CONTENT@@";
        const shell = try std.json.Stringify.valueAlloc(allocator, Envelope{ .model = model, .content = placeholder }, .{});
        return std.mem.replaceOwned(u8, allocator, shell, "\"" ++ placeholder ++ "\"", content);
    }
};

/// A two-provider catalogue: both Claude models the slots below may select,
/// and the case's Bedrock model.
const two_provider_catalogue =
    \\{"providers":[
    \\{"provider":"anthropic","models":[
    \\{"model":"claude-haiku-5-5","config":{"maxOutputTokens":128000,"requestTimeoutMs":180000}},
    \\{"model":"claude-opus-5-5","config":{"maxOutputTokens":128000,"requestTimeoutMs":180000}}]},
    \\{"provider":"aws-bedrock","models":[
    \\{"model":"openai.gpt-oss-20b-1:0","config":{"region":"ap-southeast-2","family":"gpt-oss","maxOutputTokens":16384,"requestTimeoutMs":180000}}]}]}
;

const claude_slot = "{\"provider\":\"anthropic\",\"model\":\"claude-haiku-5-5\",\"reasoningEffort\":\"low\"}";
const bedrock_slot = "{\"provider\":\"aws-bedrock\",\"model\":\"openai.gpt-oss-20b-1:0\",\"reasoningEffort\":\"low\"}";

/// Materialize the hello-world case with the two-provider catalogue, binding
/// the Spec workflow's generation and repair slots as given. The other slots,
/// which the Spec workflow never calls, stay on Bedrock.
fn twoProviderProject(io: std.Io, a: std.mem.Allocator, project: std.Io.Dir, captured: fixture.Capture, generation: []const u8, repair: []const u8) !void {
    try fixture.materialize(io, project, captured);
    var config = try std.json.parseFromSliceLeaky(std.json.Value, a, captured.config, .{});
    const slots = config.object.getPtr("models").?.object.getPtr("slots").?;
    for (slots.object.keys(), slots.object.values()) |name, *value| {
        const binding = if (std.mem.eql(u8, name, "spec_generation")) generation else if (std.mem.eql(u8, name, "repair")) repair else bedrock_slot;
        value.* = try std.json.parseFromSliceLeaky(std.json.Value, a, binding, .{});
    }
    try config.object.getPtr("logs").?.object.put(a, "console", .{ .bool = false });
    try project.writeFile(io, .{ .sub_path = ".sddtoolkit.json", .data = try std.json.Stringify.valueAlloc(a, config, .{}) });
    try project.writeFile(io, .{ .sub_path = ".sddtoolkit/providers/.sddproviders.json", .data = two_provider_catalogue });
}

test "configuration alone selects Claude, Bedrock or both per slot and reads only their keys" {
    const Runtime = @import("../../../src/composition/root.zig").Runtime;
    const io = std.testing.io;
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const choice = try c.parse(a, @embedFile("../../e2e/wf-001-hello-world/node-vitest/workflow.case.json"));
    const captured = try fixture.capture(io, a, .cwd(), choice);
    const Layout = struct { generation: []const u8, repair: []const u8, anthropic: bool, bedrock: bool };
    for ([_]Layout{
        // Claude only: no Bedrock key is read even though unused slots name Bedrock.
        .{ .generation = claude_slot, .repair = claude_slot, .anthropic = true, .bedrock = false },
        // Mixed: each family's key is read once.
        .{ .generation = claude_slot, .repair = bedrock_slot, .anthropic = true, .bedrock = true },
        // An unused Claude catalogue entry reads no Anthropic key.
        .{ .generation = bedrock_slot, .repair = bedrock_slot, .anthropic = false, .bedrock = true },
    }) |layout| {
        var project = std.testing.tmpDir(.{});
        defer project.cleanup();
        try twoProviderProject(io, a, project.dir, captured, layout.generation, layout.repair);
        var environment: std.process.Environ.Map = .init(std.testing.allocator);
        defer environment.deinit();
        try environment.put("AWS_BEARER_TOKEN_BEDROCK", "bedrock-credential");
        try environment.put("ANTHROPIC_API_KEY", "anthropic-credential");
        var runtime: Runtime = undefined;
        runtime.init(io, std.testing.allocator, project.dir, .{});
        defer runtime.deinit();
        try std.testing.expect(runtime.boot == .ready);
        var invocation = runtime.invocation(&.{ choice.workflow_id, "--feature", choice.feature, "--reference", choice.reference }, .{ .environment = &environment });
        defer invocation.deinit();
        const bindings = invocation.bindings();
        try std.testing.expectEqual(.ok, bindings.invokeValidateOperationRegistry());
        try std.testing.expectEqual(.ok, bindings.invokeParseInvocation());
        try std.testing.expectEqual(.ok, bindings.invokeSelectWorkflow());
        try std.testing.expectEqual(.ok, bindings.invokePrepareWorkflow());
        try std.testing.expect(runtime.provider_runtime.provider != null);
        const materials = &runtime.provider_runtime.authorization.materials;
        try std.testing.expectEqual(layout.anthropic, materials.get(.anthropic).* == .ready);
        try std.testing.expectEqual(layout.bedrock, materials.get(.aws_bedrock).* == .ready);
        if (layout.anthropic) try std.testing.expectEqualStrings("anthropic-credential", materials.get(.anthropic).ready.bytes);
        if (layout.bedrock) try std.testing.expectEqualStrings("bedrock-credential", materials.get(.aws_bedrock).ready.bytes);
    }
}

/// Answers every Messages request with one valid envelope and records targets. The first `texts.len`
/// requests take their own answer from `texts`; every later one takes `text`.
const MessagesWire = struct {
    calls: usize = 0,
    foreign_targets: usize = 0,
    bodies: std.ArrayList([]u8) = .empty,
    text: []const u8,
    texts: []const []const u8 = &.{},

    fn port(self: *MessagesWire) @import("../../../src/adapters/provider/model_http_transport.zig").Port {
        return .{ .context = @ptrCast(self), .exchange_fn = exchange };
    }

    fn deinit(self: *MessagesWire) void {
        for (self.bodies.items) |body| std.testing.allocator.free(body);
        self.bodies.deinit(std.testing.allocator);
    }

    fn exchange(context: *@import("../../../src/adapters/provider/model_http_transport.zig").Context, allocator: std.mem.Allocator, request: @import("../../../src/adapters/provider/model_http_transport.zig").Request) @import("../../../src/adapters/provider/model_http_transport.zig").Error!@import("../../../src/adapters/provider/model_http_transport.zig").Response {
        const self: *MessagesWire = @ptrCast(@alignCast(context));
        self.calls += 1;
        if (request.target != .anthropic) self.foreign_targets += 1;
        try self.bodies.append(std.testing.allocator, try std.testing.allocator.dupe(u8, request.body));
        return messagesResponse(allocator, if (self.calls <= self.texts.len) self.texts[self.calls - 1] else self.text);
    }
};

/// One valid Messages envelope whose only content is `text`.
fn messagesResponse(allocator: std.mem.Allocator, text: []const u8) provider_transport.Error!provider_transport.Response {
    const body = try std.json.Stringify.valueAlloc(allocator, .{
        .id = "msg_offline",
        .type = "message",
        .role = "assistant",
        .model = "claude-haiku-5-5",
        .content = .{.{ .type = "text", .text = text, .citations = null }},
        .stop_reason = "end_turn",
        .stop_sequence = null,
        .stop_details = null,
        .usage = .{ .input_tokens = 884, .output_tokens = 48, .cache_creation_input_tokens = null, .cache_read_input_tokens = null, .cache_creation = null, .output_tokens_details = null, .server_tool_use = null, .service_tier = "standard", .inference_geo = null, .speed = null },
        .container = null,
        .diagnostics = null,
    }, .{});
    return .{ .received = .{ .status = 200, .request_id = "req_offline", .body = body } };
}

test "a Claude-only Spec run sends every call through the shared adapter to the Messages endpoint" {
    const io = std.testing.io;
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const choice = try c.parse(a, @embedFile("../../e2e/wf-001-hello-world/node-vitest/workflow.case.json"));
    const captured = try fixture.capture(io, a, .cwd(), choice);
    var project = std.testing.tmpDir(.{});
    defer project.cleanup();
    try twoProviderProject(io, a, project.dir, captured, claude_slot, claude_slot);
    var runtime: @import("../../../src/composition/root.zig").Runtime = undefined;
    runtime.init(io, std.testing.allocator, project.dir, .{});
    defer runtime.deinit();
    try std.testing.expect(runtime.boot == .ready);
    const keys = @import("../../../src/adapters/provider/provider_api_key.zig");
    var supplied: keys.Supplied = .initFill(null);
    supplied.set(.anthropic, try keys.Snapshot.capture(std.testing.allocator, "offline-anthropic-credential"));
    var invocation = runtime.invocation(&.{ choice.workflow_id, "--feature", choice.feature, "--reference", choice.reference }, .{ .snapshots = supplied });
    defer invocation.deinit();
    const bindings = invocation.bindings();
    try std.testing.expectEqual(.ok, bindings.invokeValidateOperationRegistry());
    try std.testing.expectEqual(.ok, bindings.invokeParseInvocation());
    try std.testing.expectEqual(.ok, bindings.invokeSelectWorkflow());
    try std.testing.expectEqual(.ok, bindings.invokePrepareWorkflow());
    // Every candidate is malformed JSON, so the first request exhausts its retries.
    var wire: MessagesWire = .{ .text = "{" };
    defer wire.deinit();
    runtime.provider_runtime.provider.?.transport = wire.port();
    const Prepared = struct {
        fn selected(_: *anyopaque) @import("../../../src/application/workflow_engine_child_bindings.zig").SelectionStepOutcome {
            return .ok;
        }
        fn ready(_: *anyopaque) @import("../../../src/application/workflow_engine_child_bindings.zig").PreparationOutcome {
            return .ok;
        }
    };
    var prepared = bindings.vtable.*;
    prepared.validate_operation_registry = Prepared.selected;
    prepared.parse_invocation = Prepared.selected;
    prepared.select_workflow = Prepared.selected;
    prepared.prepare_workflow = Prepared.ready;
    const outcome = @import("../../../src/application/workflow_engine_orchestrator.zig").run(.{ .context = bindings.context, .vtable = &prepared });
    try std.testing.expectEqual(.failed, outcome.executionStatus().?);
    try std.testing.expectEqual(@as(usize, 3), wire.calls);
    try std.testing.expectEqual(@as(usize, 0), wire.foreign_targets);
    for (wire.bodies.items) |body| {
        var sent = try std.json.parseFromSlice(std.json.Value, std.testing.allocator, body, .{});
        defer sent.deinit();
        try std.testing.expectEqualStrings("claude-haiku-5-5", sent.value.object.get("model").?.string);
        try std.testing.expectEqual(@as(i64, 128000), sent.value.object.get("max_tokens").?.integer);
        try std.testing.expectEqualStrings("low", sent.value.object.get("output_config").?.object.get("effort").?.string);
        // Native JSON-schema output is the only mode.
        try std.testing.expectEqualStrings("json_schema", sent.value.object.get("output_config").?.object.get("format").?.object.get("type").?.string);
        try std.testing.expect(std.mem.indexOf(u8, body, "offline-anthropic-credential") == null);
    }
    try std.testing.expectEqual(@as(u64, 3), outcome.execution_rejected.retry_limit.completed_executions);
    // Captured prompt logs never hold the key.
    const log_runtime = &runtime.logging.?;
    const log_artifacts = @import("../../../src/domain/workflow_artifact_registry.zig");
    const log_paths = log_artifacts.bindFeatureLogSinkAdapter(log_artifacts.registry(log_runtime.artifact_owner.?), @import("../../../src/domain/feature_log_binding.zig").binding(log_runtime.binding_owner.?)).?;
    const prompt_path = try std.fmt.allocPrint(a, "{s}/{s}/0001.log", .{ log_paths.specs_root_path, log_paths.prompt_binding_path });
    const prompt_bytes = try project.dir.readFileAlloc(io, prompt_path, a, .limited(8 * 1024 * 1024));
    try std.testing.expectEqual(@as(usize, 3), std.mem.count(u8, prompt_bytes, "inference-request-provider_body-utf8-00000000000000000000"));
    try std.testing.expect(std.mem.indexOf(u8, prompt_bytes, "offline-anthropic-credential") == null);
    try std.testing.expect(std.mem.indexOf(u8, prompt_bytes, "\"model\":\"claude-haiku-5-5\"") != null);
}

test "a whole-workflow run reports every repair merge it made, including the one a later merge replaced" {
    const io = std.testing.io;
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const choice = try c.parse(a, @embedFile("../../e2e/wf-001-hello-world/node-vitest/workflow.case.json"));
    const captured = try fixture.capture(io, a, .cwd(), choice);
    var project = std.testing.tmpDir(.{});
    defer project.cleanup();
    try materializeQuiet(io, project.dir, captured);
    // Two sources that state nothing about the feature and hold no exact value, so each chunk's answer is a
    // no-feature-claim reason and its classifications are empty.
    try project.dir.writeFile(io, .{ .sub_path = "references/hello-world/stories.md", .data = "Reading notes.\n" });
    try project.dir.writeFile(io, .{ .sub_path = "references/hello-world/more.md", .data = "More reading notes.\n" });
    // Each chunk's answer holds a control character, which response admission accepts and the text
    // validation rejects. A no-feature-claim answer's classifications are forced natively, so each chunk takes
    // one request, and the next two repair the chunks one after the other. Both merges are on the one
    // extraction candidate, so the second replaces the first in the state the run ends with. One repaired
    // chunk would not show it: its merge is still in the final state.
    const parser = @import("../../../src/domain/reference_extraction_parser.zig");
    const codec = @import("../../../src/domain/model_candidate_json.zig");
    const rejected = try codec.encode(parser.Response, a, .{ .no_feature_claim = .{ .reason = .{ .nodes = &.{.{ .literal = .{ .value = "Invalid\x01text" } }} }, .token_classifications = &.{} } });
    const repaired = try codec.encodeSelected(@import("../../../src/domain/reference_extraction_text_repair.zig").Replacement, a, .{ .reference = .{ .nodes = &.{.{ .literal = .{ .value = "The text is reading notes." } }} } });
    // The extraction composition asks for the content as its own part, without the classifications.
    const whole = try std.json.parseFromSliceLeaky(std.json.Value, a, rejected, .{});
    var content = try whole.object.clone(a);
    _ = content.swapRemove("token_classifications");
    const content_part = try std.json.Stringify.valueAlloc(a, std.json.Value{ .object = content }, .{});
    const parts = [_][]const u8{ content_part, content_part, repaired, repaired };
    // Every later request is malformed, so the run ends at the first one that follows the repairs.
    var wire: MessagesWire = .{ .text = "{", .texts = &parts };
    defer wire.deinit();
    var keys: @import("../environment.zig").GenerationKeys = .initFill(null);
    keys.set(.anthropic, "offline-anthropic-credential");
    var report: c.Report = .{ .started_at_utc = "2026-09-11T00:00:00Z", .status = .input_invalid };
    var evidence_run = std.testing.tmpDir(.{});
    defer evidence_run.cleanup();
    const store: @import("../evidence.zig").Store = .{ .io = io, .allocator = a, .run = evidence_run.dir, .secrets = &.{"offline-anthropic-credential"} };
    _ = try @import("../e2e/invoke.zig").run(io, a, project.dir, choice, captured, keys, store, &report, .{ .purpose = .whole_workflow, .transport = wire.port() });
    // Both repairs happened and the run went on past them.
    try std.testing.expect(wire.calls > parts.len);
    try std.testing.expectEqual(@as(usize, 0), wire.foreign_targets);
    // The report lists both merges once, in the order they were made, though the run's final state keeps
    // only the later one.
    try std.testing.expectEqual(@as(usize, 2), report.repairs.len);
    const first = report.repairs[0];
    const second = report.repairs[1];
    try std.testing.expect(!std.mem.eql(u8, first.authorization.bytes, second.authorization.bytes));
    try std.testing.expect(first.operation == .replace and second.operation == .replace);
    try std.testing.expect(first.changed and second.changed);
    // The second merge took the candidate the first left, and each repaired its own chunk.
    try std.testing.expectEqual(first.revision_after, second.revision_before);
    try std.testing.expect(!@import("../../../src/domain/model_request_identity.zig").unitOwnerEql(first.owner, second.owner));
}

test "every Spec case installs the workflow definition and exactly the resources it names" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const resources = comptime @import("../../../src/test_fixtures/workflow_resources.zig").paths(@embedFile("../../../design/workflows/spec.workflow.yaml"));
    for ([_][]const u8{
        @embedFile("../../e2e/wf-001-hello-world/node-vitest/workflow.case.json"),
        @embedFile("../../e2e/wf-002-loan-renewal/workflow.case.json"),
        @embedFile("../../integration/fixtures/baseline/protocol.workflow.case.json"),
    }) |bytes| {
        const choice = try c.parse(a, bytes);
        var installed: usize = 0;
        for (choice.files) |file| {
            if (!std.mem.startsWith(u8, file.source, "design/workflows/")) continue;
            installed += 1;
            // Each asset lands at the path the definition resolves, beside the definition.
            try std.testing.expectEqualStrings(".sddtoolkit/workflows/", file.destination[0..".sddtoolkit/workflows/".len]);
            try std.testing.expectEqualStrings(file.source["design/workflows/".len..], file.destination[".sddtoolkit/workflows/".len..]);
        }
        try std.testing.expectEqual(resources.len + 1, installed);
        for (resources) |path| {
            var found = false;
            for (choice.files) |file| {
                if (std.mem.startsWith(u8, file.source, "design/workflows/") and std.mem.eql(u8, file.source["design/workflows/".len..], path)) found = true;
            }
            try std.testing.expect(found);
        }
    }
}

/// Answers every Messages request as the scripted matrix answers the fake provider: from the state the
/// runner holds as the request is sent, so a run through the production composition can finish. The
/// answers come from the one builder the matrix uses; only the transport is scripted.
const ScriptedWire = struct {
    runner: ?*const ?@import("../../../src/application/workflow_pipeline_runner.zig").Runner = null,
    calls: usize = 0,
    foreign_targets: usize = 0,
    /// The first request the scripted answers could not be built for; the exchange then fails.
    failure: ?anyerror = null,
    /// The builder's fault shape; the attempt is read from the ledger as each request is answered.
    options: @import("../../../src/test_fixtures/spec_generation_responses.zig").Options = .{},
    /// Raises the operator's interrupt (a real SIGINT) while this request is in flight, then answers it.
    interrupt_on_call: ?usize = null,
    /// The semantic review requests answered, and the requirements of the latest one's pass that are conflict
    /// records and that are not.
    reviews: usize = 0,
    conflict_requirements: usize = 0,
    other_requirements: usize = 0,
    /// Authoring requests (those assigning source requirements), and how many requests from the first of them on,
    /// scenarios and repairs included, carry `watched` in their body.
    authoring: usize = 0,
    watched: ?[]const u8 = null,
    authoring_watched: usize = 0,

    fn port(self: *ScriptedWire) provider_transport.Port {
        return .{ .context = @ptrCast(self), .exchange_fn = exchange };
    }

    fn exchange(context: *provider_transport.Context, allocator: std.mem.Allocator, request: provider_transport.Request) provider_transport.Error!provider_transport.Response {
        const self: *ScriptedWire = @ptrCast(@alignCast(context));
        self.calls += 1;
        if (std.mem.indexOf(u8, request.body, "source_assignment") != null) self.authoring += 1;
        // No review runs after generation, so from the first authoring request on every request is authoring's.
        if (self.authoring != 0) if (self.watched) |bytes| if (std.mem.indexOf(u8, request.body, bytes) != null) {
            self.authoring_watched += 1;
        };
        if (request.target != .anthropic) self.foreign_targets += 1;
        if (self.interrupt_on_call == self.calls) std.posix.raise(.INT) catch |err| {
            if (self.failure == null) self.failure = err;
            return error.Cancelled;
        };
        var scratch: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer scratch.deinit();
        const scripted = self.answer(scratch.allocator()) catch |err| {
            if (self.failure == null) self.failure = err;
            return error.Cancelled;
        };
        return messagesResponse(allocator, scripted);
    }

    fn answer(self: *ScriptedWire, allocator: std.mem.Allocator) ![]const u8 {
        const slot = self.runner orelse return error.RunnerNotObserved;
        const runner = if (slot.*) |*prepared| prepared else return error.RunnerNotPrepared;
        const view: @import("../../../src/domain/pipeline_data.zig").View = .{ .slots = runner.envelope.slots };
        const requests = @import("../../../src/application/model_request_workflow.zig");
        if ((try requests.readCurrent(&view, requests.prepared_schema)).id().purpose == .semantic_review) {
            const pass = try @import("../../../src/application/required_authority_values.zig").read(&view, @import("../../../src/application/required_authority_workflow.zig").inputs_schema, .inputs);
            self.reviews += 1;
            self.conflict_requirements = 0;
            self.other_requirements = 0;
            for (pass.seeds) |seed| {
                if (seed.id.unit == .conflict) self.conflict_requirements += 1 else self.other_requirements += 1;
            }
        }
        const attempt = @import("../../../src/domain/model_attempt_accounting.zig").latestAttempt(runner.model_accounting.?.attempts).ordinal().value;
        var options = self.options;
        options.attempt = attempt;
        return @import("../../../src/test_fixtures/spec_generation_responses.zig").build(allocator, view, options);
    }
};

/// One offline Spec run through the harness's `invoke.run` and the production composition, with only the
/// transport scripted. It owns the materialized project and the evidence directory the run writes.
const OfflineRun = struct {
    arena: std.heap.ArenaAllocator,
    project: std.testing.TmpDir,
    evidence: std.testing.TmpDir,
    choice: c.Case,
    captured: fixture.Capture,
    report: c.Report,
    specification: ?[]const u8,
    /// The account the engine authenticates; the operating-system account when none is set.
    authenticator: ?@import("../../../src/ports/actor_authentication.zig").Port = null,

    const hello_world = @embedFile("../../e2e/wf-001-hello-world/node-vitest/workflow.case.json");
    const loan_renewal = @embedFile("../../e2e/wf-002-loan-renewal/workflow.case.json");
    const credential = "offline-anthropic-credential";

    fn init(self: *OfflineRun, io: std.Io, case_bytes: []const u8) !void {
        self.arena = .init(std.testing.allocator);
        errdefer self.arena.deinit();
        const a = self.arena.allocator();
        self.choice = try c.parse(a, case_bytes);
        self.captured = try fixture.capture(io, a, .cwd(), self.choice);
        self.project = std.testing.tmpDir(.{});
        errdefer self.project.cleanup();
        try materializeQuiet(io, self.project.dir, self.captured);
        self.evidence = std.testing.tmpDir(.{});
        self.report = .{ .started_at_utc = "2026-09-11T00:00:00Z", .status = .input_invalid };
        self.specification = null;
        self.authenticator = null;
    }

    fn deinit(self: *OfflineRun) void {
        self.evidence.cleanup();
        self.project.cleanup();
        self.arena.deinit();
    }

    /// Runs the case. Every request must reach the configured provider and be answered, and the report counts
    /// each one.
    fn execute(self: *OfflineRun, io: std.Io, wire: *ScriptedWire) !void {
        try self.run(io, wire);
        try std.testing.expect(wire.calls > 0);
        try std.testing.expectEqual(@as(usize, 0), wire.foreign_targets);
        try std.testing.expectEqual(@as(?usize, wire.calls), self.report.last_model_call);
    }

    /// Runs a case that must end before its first request: the provider is never reached and no call is counted.
    fn executeWithoutModel(self: *OfflineRun, io: std.Io, wire: *ScriptedWire) !void {
        try self.run(io, wire);
        try std.testing.expectEqual(@as(usize, 0), wire.calls);
        try std.testing.expectEqual(@as(?usize, null), self.report.last_model_call);
        try std.testing.expectEqual(@as(usize, 0), self.report.model_calls);
    }

    fn run(self: *OfflineRun, io: std.Io, wire: *ScriptedWire) !void {
        const a = self.arena.allocator();
        var keys: @import("../environment.zig").GenerationKeys = .initFill(null);
        keys.set(.anthropic, credential);
        const store: @import("../evidence.zig").Store = .{ .io = io, .allocator = a, .run = self.evidence.dir, .secrets = &.{credential} };
        self.specification = try @import("../e2e/invoke.zig").run(io, a, self.project.dir, self.choice, self.captured, keys, store, &self.report, .{ .purpose = .whole_workflow, .transport = wire.port(), .runner_view = &wire.runner, .authenticator = self.authenticator });
        if (wire.failure) |failure| std.debug.print("scripted answer unavailable: {s}\n", .{@errorName(failure)});
        try std.testing.expect(wire.failure == null);
    }

    /// No specification exists, and the harness read none.
    fn expectNothingPublished(self: *OfflineRun, io: std.Io) !void {
        const a = self.arena.allocator();
        var config = try @import("../../../src/domain/engine_config_decode.zig").decode(a, self.captured.config);
        defer config.deinit();
        const paths = config.value().paths;
        try std.testing.expect(self.specification == null);
        try std.testing.expect(self.report.specification == null);
        try std.testing.expectEqual(.not_run, self.report.publication_check);
        for ([_][]const u8{
            try std.fs.path.join(a, &.{ paths.specs, self.choice.feature, artifacts.specification_filename }),
        }) |path| try std.testing.expectError(error.FileNotFound, self.project.dir.access(io, path, .{}));
    }

    /// The production feature log's rows that end a run: a published run logs `publication.prepared` as its
    /// finalizer's reason, and a run that ends otherwise logs its own terminal row.
    fn terminalRows(self: *OfflineRun, io: std.Io) !struct { published: usize, failed: usize, cancelled: usize } {
        const a = self.arena.allocator();
        return .{
            .published = try featureLogRows(io, a, self.project.dir, "|publication.prepared|", "|"),
            .failed = try featureLogRows(io, a, self.project.dir, "|run.failed|", "|"),
            .cancelled = try featureLogRows(io, a, self.project.dir, "|run.cancelled|", "|"),
        };
    }
};

test "an offline Spec run of each development case reaches publication through the production composition and the harness oracle" {
    const io = std.testing.io;
    // The control of the interrupt test below: no interrupt is raised, so the flag the other tests clear stays clear.
    @import("../../../src/composition/root.zig").Interrupt.resetForTest();
    for ([_][]const u8{ OfflineRun.hello_world, OfflineRun.loan_renewal }) |case_bytes| {
        var offline: OfflineRun = undefined;
        try offline.init(io, case_bytes);
        defer offline.deinit();
        var wire: ScriptedWire = .{};
        errdefer std.debug.print("offline run of {s}\n", .{offline.choice.id});
        try offline.execute(io, &wire);
        // The harness's success path: the workflow completed, published, and the oracle found every expected file.
        try std.testing.expectEqual(@as(?@import("../../../src/domain/workflow.zig").OutcomeTag, .ok), offline.report.workflow_outcome);
        try std.testing.expectEqual(c.Status.generated, offline.report.status);
        try std.testing.expectEqual(.passed, offline.report.publication_check);
        try std.testing.expect(offline.report.missing_artifact == null);
        try std.testing.expect(offline.specification != null and offline.specification.?.len != 0);
        try std.testing.expect(offline.report.specification != null and std.mem.indexOf(u8, offline.report.specification.?, offline.choice.feature) != null);
        const rows = try offline.terminalRows(io);
        try std.testing.expectEqual(@as(usize, 1), rows.published);
        try std.testing.expectEqual(@as(usize, 0), rows.failed + rows.cancelled);
    }
}

test "an invalid closed clarification form blocks the Spec workflow before its first request and publishes nothing" {
    const io = std.testing.io;
    @import("../../../src/composition/root.zig").Interrupt.resetForTest();
    const forms = @import("../../../src/domain/clarification_form.zig");
    const clarification = @import("../../../src/test_fixtures/clarification_inputs.zig");
    for ([_][]const u8{ OfflineRun.hello_world, OfflineRun.loan_renewal }) |case_bytes| {
        var offline: OfflineRun = undefined;
        try offline.init(io, case_bytes);
        defer offline.deinit();
        const a = offline.arena.allocator();
        var config = try @import("../../../src/domain/engine_config_decode.zig").decode(a, offline.captured.config);
        defer config.deinit();
        // A closed form of no record: it holds a submission nothing can take, so the run accepts no answer.
        const directory = try std.fs.path.join(a, &.{ config.value().paths.specs, offline.choice.feature, "clarify" });
        try offline.project.dir.createDirPath(io, directory);
        const form_path = try std.fs.path.join(a, &.{ directory, "S01.md" });
        const bytes = try forms.render(a, clarification.record("S01"), .{ .state_ordinal = 1, .state_revision = 1, .record_revision = 1, .status = .open }, .closed, "An answer.");
        try offline.project.dir.writeFile(io, .{ .sub_path = form_path, .data = bytes });
        var wire: ScriptedWire = .{};
        errdefer std.debug.print("blocked run of {s}\n", .{offline.choice.id});
        try offline.executeWithoutModel(io, &wire);
        // The run is blocked, distinct from failed and cancelled, and publishes nothing.
        try std.testing.expectEqual(@as(?@import("../../../src/domain/workflow.zig").OutcomeTag, .blocked), offline.report.workflow_outcome);
        try std.testing.expectEqual(c.Status.workflow_blocked, offline.report.status);
        try offline.expectNothingPublished(io);
        try std.testing.expectEqualStrings(bytes, try offline.project.dir.readFileAlloc(io, form_path, a, .limited(16 * 1024)));
    }
}

/// The account the engine authenticates in these scenarios, in place of the operating system's: the host's own name may be
/// outside the stored-identifier syntax, and a test must not depend on it. It counts each observation, one for each lease.
const FakeAccount = struct {
    actor: []const u8 = "tester",
    failure: ?@import("../../../src/ports/actor_authentication.zig").Error = null,
    observations: usize = 0,

    fn port(self: *FakeAccount) @import("../../../src/ports/actor_authentication.zig").Port {
        return .{ .context = @ptrCast(self), .observe_fn = observe };
    }

    fn observe(context: *@import("../../../src/ports/actor_authentication.zig").Context, allocator: std.mem.Allocator) @import("../../../src/ports/actor_authentication.zig").Error!@import("../../../src/domain/actor_observation.zig").Observation {
        const self: *FakeAccount = @ptrCast(@alignCast(context));
        self.observations += 1;
        if (self.failure) |failure| return failure;
        return .{ .provider = .os_account, .actor_id = try allocator.dupe(u8, self.actor), .assurance = .invoking_account, .run_id = "RUN-fake", .occurred_at = "2026-11-23T08:15:00Z".* };
    }
};

test "an authenticated closed clarification form is accepted, published with its authentication, and reused by the rerun" {
    const io = std.testing.io;
    @import("../../../src/composition/root.zig").Interrupt.resetForTest();
    const forms = @import("../../../src/domain/clarification_form.zig");
    const fixtures = @import("../../../src/test_fixtures/clarification_inputs.zig");
    const cl = @import("../../../src/domain/clarification_inputs.zig");
    const strict_json = @import("../../../src/domain/strict_json.zig");
    var account: FakeAccount = .{};
    var offline: OfflineRun = undefined;
    try offline.init(io, OfflineRun.hello_world);
    defer offline.deinit();
    offline.authenticator = account.port();
    const a = offline.arena.allocator();
    var config = try @import("../../../src/domain/engine_config_decode.zig").decode(a, offline.captured.config);
    defer config.deinit();
    const feature = offline.choice.feature;
    const paths = config.value().paths;
    // One open record and the closed form a user answered it with.
    const record = fixtures.record("S01");
    const records = [_]cl.Record{record};
    var seeded = fixtures.state(&records);
    seeded.feature_id = feature;
    const form_directory = try std.fs.path.join(a, &.{ paths.specs, feature, "clarify" });
    const state_directory = try std.fs.path.join(a, &.{ paths.workflows, "features", feature, "state" });
    try offline.project.dir.createDirPath(io, form_directory);
    try offline.project.dir.createDirPath(io, state_directory);
    const form_path = try std.fs.path.join(a, &.{ form_directory, "S01.md" });
    const state_path = try std.fs.path.join(a, &.{ state_directory, artifacts.clarification_state_filename });
    const form = try forms.render(a, record, fixtures.binding(seeded, record), .closed, "Approved theme.");
    try offline.project.dir.writeFile(io, .{ .sub_path = form_path, .data = form });
    try offline.project.dir.writeFile(io, .{ .sub_path = state_path, .data = try std.json.Stringify.valueAlloc(a, seeded, .{}) });

    var wire: ScriptedWire = .{};
    errdefer std.debug.print("accepting run of {s}\n", .{offline.choice.id});
    try offline.execute(io, &wire);
    try std.testing.expectEqual(@as(?@import("../../../src/domain/workflow.zig").OutcomeTag, .ok), offline.report.workflow_outcome);
    try std.testing.expectEqual(.passed, offline.report.publication_check);
    // The published state holds the response, which carries the authentication of the observed account itself.
    const state_limits: strict_json.Limits = .{ .maximum_bytes = cl.max_state_bytes, .maximum_depth = cl.max_state_depth };
    const published = try strict_json.decode(cl.State, a, try offline.project.dir.readFileAlloc(io, state_path, a, .limited(cl.max_state_bytes)), state_limits);
    try std.testing.expectEqualStrings(cl.schema_version, published.schema);
    try std.testing.expectEqual(@as(usize, 1), published.responses.len);
    try std.testing.expectEqual(cl.EngineStatus.resolved_by_user, published.records[0].status);
    try std.testing.expectEqualStrings(account.actor, published.responses[0].actor_id);
    try std.testing.expectEqualStrings("RUN-fake", published.responses[0].authentication.run_id);
    try std.testing.expectEqualStrings("2026-11-23T08:15:00Z", published.responses[0].answered_at);
    // One lease, so one observation, for the one form.
    try std.testing.expectEqual(@as(usize, 1), account.observations);
    try std.testing.expectEqualStrings(form, published.responses[0].submitted_form_bytes);
    // The user's closed form is preserved byte for byte.
    try std.testing.expectEqualStrings(form, try offline.project.dir.readFileAlloc(io, form_path, a, .limited(cl.max_form_bytes)));
    // No file of the feature's holds a run's output but the specification, the forms and the clarification state.
    for ([_][]const u8{ "reference-context.md", "actor-evidence.json", "workflow.json" }) |name| {
        try std.testing.expectError(error.FileNotFound, offline.project.dir.access(io, try std.fs.path.join(a, &.{ paths.specs, feature, name }), .{}));
        try std.testing.expectError(error.FileNotFound, offline.project.dir.access(io, try std.fs.path.join(a, &.{ state_directory, name }), .{}));
    }

    // The rerun reuses the response: nothing awaits an account, and the form is still protected.
    offline.evidence.cleanup();
    offline.evidence = std.testing.tmpDir(.{});
    offline.report = .{ .started_at_utc = "2026-09-11T00:00:00Z", .status = .input_invalid };
    var rerun: ScriptedWire = .{};
    try offline.execute(io, &rerun);
    try std.testing.expectEqual(@as(?@import("../../../src/domain/workflow.zig").OutcomeTag, .ok), offline.report.workflow_outcome);
    try std.testing.expectEqual(@as(usize, 1), account.observations);
    const reused = try strict_json.decode(cl.State, a, try offline.project.dir.readFileAlloc(io, state_path, a, .limited(cl.max_state_bytes)), state_limits);
    try std.testing.expectEqual(@as(usize, 1), reused.responses.len);
    try std.testing.expectEqualStrings(form, try offline.project.dir.readFileAlloc(io, form_path, a, .limited(cl.max_form_bytes)));
}

test "a conflict's form is answered by option key, the next run applies the choice and publishes, and a rerun reuses it" {
    try conflictAnsweredByOptionKey(false);
}

// A model may file two lines that contradict each other as open questions. The answer decides them, so the claim it keeps
// is no longer one and the run publishes (ADR 0025).
test "a conflict between claims filed as open questions is answered by option key, publishes, and its snapshot keeps the chosen claim" {
    try conflictAnsweredByOptionKey(true);
}

fn conflictAnsweredByOptionKey(open_question_claims: bool) !void {
    const io = std.testing.io;
    @import("../../../src/composition/root.zig").Interrupt.resetForTest();
    const cl = @import("../../../src/domain/clarification_inputs.zig");
    const strict_json = @import("../../../src/domain/strict_json.zig");
    const workflow = @import("../../../src/domain/workflow.zig");
    var account: FakeAccount = .{};
    var offline: OfflineRun = undefined;
    try offline.init(io, OfflineRun.loan_renewal);
    defer offline.deinit();
    offline.authenticator = account.port();
    const a = offline.arena.allocator();
    var config = try @import("../../../src/domain/engine_config_decode.zig").decode(a, offline.captured.config);
    defer config.deinit();
    const feature = offline.choice.feature;
    const paths = config.value().paths;
    // Two sources make two claims (the scripted extraction answers one claim for each chunk), and the scripted
    // reconciliation holds them in conflict. The sources are read in path order, so "twice" is the first claim.
    try offline.project.dir.writeFile(io, .{ .sub_path = try std.fs.path.join(a, &.{ "references", feature, "a-twice.md" }), .data = "A loan may be renewed twice.\n" });
    try offline.project.dir.writeFile(io, .{ .sub_path = try std.fs.path.join(a, &.{ "references", feature, "stories.md" }), .data = "# Library Loan Renewal\n\nA loan may be renewed once.\n" });
    const form_path = try std.fs.path.join(a, &.{ paths.specs, feature, "clarify", "S01.md" });
    const state_path = try std.fs.path.join(a, &.{ paths.workflows, "features", feature, "state", artifacts.clarification_state_filename });
    const state_limits: strict_json.Limits = .{ .maximum_bytes = cl.max_state_bytes, .maximum_depth = cl.max_state_depth };

    // Run 1 raises one form that offers each claim as an option, and publishes no specification.
    var first: ScriptedWire = .{ .options = .{ .conflict = true, .open_question_claims = open_question_claims } };
    errdefer std.debug.print("conflict run 1 of {s}\n", .{offline.choice.id});
    try offline.execute(io, &first);
    try std.testing.expectEqual(@as(?workflow.OutcomeTag, .needs_user), offline.report.workflow_outcome);
    try std.testing.expect(offline.specification == null);
    const raised = try strict_json.decode(cl.State, a, try offline.project.dir.readFileAlloc(io, state_path, a, .limited(cl.max_state_bytes)), state_limits);
    try std.testing.expectEqual(@as(usize, 1), raised.records.len);
    try std.testing.expectEqual(cl.EngineStatus.open, raised.records[0].status);
    const options = raised.records[0].answer_schema.select_one;
    try std.testing.expectEqual(@as(usize, 2), options.len);
    try std.testing.expectEqualStrings("A loan may be renewed twice.", options[0].label);
    try std.testing.expect(!std.mem.eql(u8, options[0].label, options[1].label));
    try std.testing.expectEqual(@as(usize, 0), account.observations);
    // The blocked pass reviews its conflict record alone: one request for each, and no other requirement.
    try std.testing.expect(first.conflict_requirements != 0);
    try std.testing.expectEqual(@as(usize, 0), first.other_requirements);
    try std.testing.expectEqual(first.conflict_requirements, first.reviews);
    try std.testing.expectEqual(first.conflict_requirements, raised.records.len);

    // The user chooses the first claim by its key; run 2 authenticates the account, applies the choice and publishes.
    const chosen = options[0].key;
    const answer = @import("../e2e/answer.zig");
    // The harness's own answer: a key the form does not offer, and a project with no state, are not answered.
    try std.testing.expectEqual(answer.Unavailable.answer_not_offered, (try answer.prepare(io, a, offline.project.dir, paths.specs, paths.workflows, feature, "no.such.key")).unavailable);
    var empty = std.testing.tmpDir(.{});
    defer empty.cleanup();
    try std.testing.expectEqual(answer.Unavailable.no_clarification_state, (try answer.prepare(io, a, empty.dir, paths.specs, paths.workflows, feature, chosen)).unavailable);
    const prepared = (try answer.prepare(io, a, offline.project.dir, paths.specs, paths.workflows, feature, chosen)).ready;
    try std.testing.expectEqualStrings(form_path, prepared.path);
    const answered = prepared.bytes;
    // What the harness does after each leg. The first leg paused, so its report says so and it retained no completed
    // specification (`offline.specification` is null above); it is still answered, because the answer never waits on
    // specification bytes.
    try std.testing.expectEqual(.awaiting_clarification, offline.report.status);
    const paused: answer.Finished = .{ .expected = .clarification, .status = offline.report.status, .specification = offline.specification };
    const answered_next = try answer.after(io, a, offline.project.dir, paths.specs, paths.workflows, feature, chosen, paused);
    try std.testing.expect(answered_next == .answer);
    try std.testing.expectEqualStrings(prepared.path, answered_next.answer.path);
    try std.testing.expectEqualStrings(prepared.bytes, answered_next.answer.bytes);
    // Any other state stops with the leg's own report, or reports that there was no form to answer.
    try std.testing.expect((try answer.after(io, a, offline.project.dir, paths.specs, paths.workflows, feature, null, paused)) == .stop);
    var did_not_pause = paused;
    did_not_pause.status = .workflow_invalid;
    try std.testing.expect((try answer.after(io, a, offline.project.dir, paths.specs, paths.workflows, feature, chosen, did_not_pause)) == .stop);
    try std.testing.expectEqual(answer.Unavailable.answer_not_offered, (try answer.after(io, a, offline.project.dir, paths.specs, paths.workflows, feature, "no.such.key", paused)).unavailable);
    try std.testing.expectEqual(answer.Unavailable.no_clarification_state, (try answer.after(io, a, empty.dir, paths.specs, paths.workflows, feature, chosen, paused)).unavailable);
    // A first leg whose open forms are one form twice over, or are not selections, has no form to answer.
    {
        var crowded_dir = std.testing.tmpDir(.{});
        defer crowded_dir.cleanup();
        try crowded_dir.dir.createDirPath(io, std.fs.path.dirname(state_path).?);
        var crowded = raised;
        crowded.records = try a.dupe(cl.Record, &.{ raised.records[0], raised.records[0] });
        try crowded_dir.dir.writeFile(io, .{ .sub_path = state_path, .data = try std.json.Stringify.valueAlloc(a, crowded, .{}) });
        try std.testing.expectEqual(answer.Unavailable.answer_form_count, (try answer.after(io, a, crowded_dir.dir, paths.specs, paths.workflows, feature, chosen, paused)).unavailable);
        var typed = raised;
        const text_only = try a.dupe(cl.Record, &.{raised.records[0]});
        text_only[0].answer_schema = .{ .bounded_business_text = 100 };
        typed.records = text_only;
        try crowded_dir.dir.writeFile(io, .{ .sub_path = state_path, .data = try std.json.Stringify.valueAlloc(a, typed, .{}) });
        try std.testing.expectEqual(answer.Unavailable.answer_not_offered, (try answer.after(io, a, crowded_dir.dir, paths.specs, paths.workflows, feature, chosen, paused)).unavailable);
        // Beside the form that offers the key, other open forms are left as they were: the harness answers the one form that
        // offers the key and no other, and the state it read is unchanged.
        var other = raised.records[0];
        other.id = "S02";
        other.subject.slot = "other";
        other.answer_schema = .{ .select_one = &.{ .{ .key = "other.1", .label = "One." }, .{ .key = "other.2", .label = "Two." } } };
        var prose = other;
        prose.id = "S03";
        prose.subject.slot = "prose";
        prose.answer_schema = .{ .bounded_business_text = 100 };
        var several = raised;
        several.records = try a.dupe(cl.Record, &.{ other, raised.records[0], prose });
        const several_bytes = try std.json.Stringify.valueAlloc(a, several, .{});
        try crowded_dir.dir.writeFile(io, .{ .sub_path = state_path, .data = several_bytes });
        const among = try answer.after(io, a, crowded_dir.dir, paths.specs, paths.workflows, feature, chosen, paused);
        try std.testing.expect(among == .answer);
        try std.testing.expect(std.mem.endsWith(u8, among.answer.path, "S01.md"));
        try std.testing.expectEqualStrings(prepared.bytes, among.answer.bytes);
        try std.testing.expectEqualStrings(several_bytes, try crowded_dir.dir.readFileAlloc(io, state_path, a, .limited(cl.max_state_bytes)));
        // The other form's own key answers that form, and a key that no open selection offers answers none.
        const other_key = (try answer.after(io, a, crowded_dir.dir, paths.specs, paths.workflows, feature, "other.2", paused)).answer;
        try std.testing.expect(std.mem.endsWith(u8, other_key.path, "S02.md"));
        try std.testing.expectEqual(answer.Unavailable.answer_not_offered, (try answer.after(io, a, crowded_dir.dir, paths.specs, paths.workflows, feature, "no.such.key", paused)).unavailable);
        // A key two open forms offer is no choice for the harness to make.
        var shared = other;
        shared.answer_schema = .{ .select_one = &.{ .{ .key = chosen, .label = "The same option." }, .{ .key = "other.2", .label = "Two." } } };
        several.records = try a.dupe(cl.Record, &.{ shared, raised.records[0] });
        try crowded_dir.dir.writeFile(io, .{ .sub_path = state_path, .data = try std.json.Stringify.valueAlloc(a, several, .{}) });
        try std.testing.expectEqual(answer.Unavailable.answer_form_count, (try answer.after(io, a, crowded_dir.dir, paths.specs, paths.workflows, feature, chosen, paused)).unavailable);
        // Forms that are no longer open leave nothing to answer.
        var closed = raised.records[0];
        closed.status = .resolved_by_authority;
        closed.authority_resolution = "Decided by the answer to S09 (option x), which left this conflict with one claim.";
        several.records = try a.dupe(cl.Record, &.{closed});
        try crowded_dir.dir.writeFile(io, .{ .sub_path = state_path, .data = try std.json.Stringify.valueAlloc(a, several, .{}) });
        try std.testing.expectEqual(answer.Unavailable.answer_form_count, (try answer.after(io, a, crowded_dir.dir, paths.specs, paths.workflows, feature, chosen, paused)).unavailable);
    }
    // A leg that expects publication is evaluated when it retained a specification and stops when it did not; the case's
    // combined outcome is no leg's.
    const completed: answer.Finished = .{ .expected = .publication, .status = .generated, .specification = "A completed specification." };
    const evaluated = try answer.after(io, a, offline.project.dir, paths.specs, paths.workflows, feature, chosen, completed);
    try std.testing.expect(evaluated == .evaluate);
    try std.testing.expectEqualStrings("A completed specification.", evaluated.evaluate);
    var unretained = completed;
    unretained.specification = null;
    try std.testing.expect((try answer.after(io, a, offline.project.dir, paths.specs, paths.workflows, feature, chosen, unretained)) == .stop);
    var combined = paused;
    combined.expected = .clarification_then_publication;
    try std.testing.expectError(error.CombinedOutcomeIsNotALeg, answer.after(io, a, offline.project.dir, paths.specs, paths.workflows, feature, chosen, combined));
    // The first leg's project is evidence: the second leg starts from a copy of it with the answered form written over the form.
    var continued = std.testing.tmpDir(.{});
    {
        var source = try offline.project.dir.openDir(io, ".", .{ .iterate = true });
        defer source.close(io);
        try answer.continueProject(io, a, source, continued.dir, prepared);
        // Every entry keeps its permissions, which the engine's feature log history demands: owner-only.
        var walker = try source.walk(a);
        defer walker.deinit();
        var entries: usize = 0;
        while (try walker.next(io)) |entry| {
            const before = try entry.dir.statFile(io, entry.basename, .{ .follow_symlinks = false });
            const after = try continued.dir.statFile(io, entry.path, .{ .follow_symlinks = false });
            try std.testing.expectEqual(before.permissions.toMode(), after.permissions.toMode());
            if (std.mem.indexOf(u8, entry.path, "/logs/") != null) try std.testing.expectEqual(@as(u32, 0), @as(u32, @intCast(after.permissions.toMode() & 0o077)));
            entries += 1;
        }
        try std.testing.expect(entries > 0);
    }
    try std.testing.expectEqualStrings(answered, try continued.dir.readFileAlloc(io, form_path, a, .limited(cl.max_form_bytes)));
    // The first leg's project is untouched, and the second leg runs on the copy.
    try std.testing.expect(!std.mem.eql(u8, answered, try offline.project.dir.readFileAlloc(io, form_path, a, .limited(cl.max_form_bytes))));
    offline.project.cleanup();
    offline.project = continued;
    offline.evidence.cleanup();
    offline.evidence = std.testing.tmpDir(.{});
    offline.report = .{ .started_at_utc = "2026-09-11T00:00:00Z", .status = .input_invalid };
    var second: ScriptedWire = .{ .options = .{ .conflict = true, .open_question_claims = open_question_claims }, .watched = "A loan may be renewed once." };
    errdefer std.debug.print("conflict run 2 of {s}: outcome {any}, step {?s}, diagnostic {?s}\n", .{ offline.choice.id, offline.report.workflow_outcome, offline.report.terminal_step, offline.report.diagnostic });
    try offline.execute(io, &second);
    try std.testing.expectEqual(@as(?workflow.OutcomeTag, .ok), offline.report.workflow_outcome);
    // Authoring never reads the line the answer superseded (ADR 0025, amended 27 November 2026).
    try std.testing.expect(second.authoring > 0);
    try std.testing.expectEqual(@as(usize, 0), second.authoring_watched);
    try std.testing.expectEqual(.passed, offline.report.publication_check);
    try std.testing.expectEqual(@as(usize, 1), account.observations);
    const published = try strict_json.decode(cl.State, a, try offline.project.dir.readFileAlloc(io, state_path, a, .limited(cl.max_state_bytes)), state_limits);
    try std.testing.expectEqual(cl.EngineStatus.resolved_by_user, published.records[0].status);
    try std.testing.expectEqual(@as(usize, 1), published.responses.len);
    try std.testing.expectEqualStrings(chosen, published.responses[0].answer.selected_option);
    // With the form resolved, no open form is left to answer; and a project holding anything but directories and files is
    // not copied.
    try std.testing.expectEqual(answer.Unavailable.answer_form_count, (try answer.prepare(io, a, offline.project.dir, paths.specs, paths.workflows, feature, chosen)).unavailable);
    {
        var odd = std.testing.tmpDir(.{ .iterate = true });
        defer odd.cleanup();
        var target = std.testing.tmpDir(.{});
        defer target.cleanup();
        try odd.dir.symLink(io, "elsewhere", "link", .{});
        try std.testing.expectError(error.UnsupportedProjectEntry, answer.continueProject(io, a, odd.dir, target.dir, prepared));
    }
    // The specification holds the claim the user chose and not the one the answer superseded.
    const text = offline.specification.?;
    try std.testing.expect(std.mem.indexOf(u8, text, "renewed twice") != null);
    try std.testing.expect(std.mem.indexOf(u8, text, "renewed once") == null);
    // The form is protected byte for byte.
    try std.testing.expectEqualStrings(answered, try offline.project.dir.readFileAlloc(io, form_path, a, .limited(cl.max_form_bytes)));

    // A rerun starts again from its inputs, reuses the recorded response and publishes again.
    offline.evidence.cleanup();
    offline.evidence = std.testing.tmpDir(.{});
    offline.report = .{ .started_at_utc = "2026-09-11T00:00:00Z", .status = .input_invalid };
    var third: ScriptedWire = .{ .options = .{ .conflict = true, .open_question_claims = open_question_claims } };
    errdefer std.debug.print("conflict run 3 of {s}\n", .{offline.choice.id});
    try offline.execute(io, &third);
    try std.testing.expectEqual(@as(?workflow.OutcomeTag, .ok), offline.report.workflow_outcome);
    try std.testing.expectEqual(.passed, offline.report.publication_check);
    try std.testing.expectEqual(@as(usize, 1), account.observations);
    const rerun_state = try strict_json.decode(cl.State, a, try offline.project.dir.readFileAlloc(io, state_path, a, .limited(cl.max_state_bytes)), state_limits);
    try std.testing.expectEqual(@as(usize, 1), rerun_state.responses.len);
    try std.testing.expectEqualStrings(answered, try offline.project.dir.readFileAlloc(io, form_path, a, .limited(cl.max_form_bytes)));
}

// ADR 0025: an answer that leaves another conflict with one claim drops it, so that conflict's form has no question left to
// ask. The engine closes such a form by authority instead of leaving it open, which would pause every later run.
test "answering one of two overlapping conflict forms closes the other, which the answer dropped, and the run publishes" {
    const io = std.testing.io;
    @import("../../../src/composition/root.zig").Interrupt.resetForTest();
    const cl = @import("../../../src/domain/clarification_inputs.zig");
    const forms = @import("../../../src/domain/clarification_form.zig");
    const strict_json = @import("../../../src/domain/strict_json.zig");
    const workflow = @import("../../../src/domain/workflow.zig");
    var account: FakeAccount = .{};
    var offline: OfflineRun = undefined;
    try offline.init(io, OfflineRun.loan_renewal);
    defer offline.deinit();
    offline.authenticator = account.port();
    const a = offline.arena.allocator();
    var config = try @import("../../../src/domain/engine_config_decode.zig").decode(a, offline.captured.config);
    defer config.deinit();
    const feature = offline.choice.feature;
    const paths = config.value().paths;
    // Three sources make three claims, read in path order: "twice", "thrice" and "once". The scripted reconciliation holds
    // two conflicts that share the second, and the review judges both genuine, so each raises a form.
    try offline.project.dir.writeFile(io, .{ .sub_path = try std.fs.path.join(a, &.{ "references", feature, "a-twice.md" }), .data = "A loan may be renewed twice.\n" });
    try offline.project.dir.writeFile(io, .{ .sub_path = try std.fs.path.join(a, &.{ "references", feature, "b-thrice.md" }), .data = "A loan may be renewed thrice.\n" });
    try offline.project.dir.writeFile(io, .{ .sub_path = try std.fs.path.join(a, &.{ "references", feature, "stories.md" }), .data = "# Library Loan Renewal\n\nA loan may be renewed once.\n" });
    const state_path = try std.fs.path.join(a, &.{ paths.workflows, "features", feature, "state", artifacts.clarification_state_filename });
    const state_limits: strict_json.Limits = .{ .maximum_bytes = cl.max_state_bytes, .maximum_depth = cl.max_state_depth };
    const options: @import("../../../src/test_fixtures/spec_generation_responses.zig").Options = .{ .conflict = true, .overlapping_conflicts = true };

    var first: ScriptedWire = .{ .options = options };
    errdefer std.debug.print("overlap run 1 of {s}\n", .{offline.choice.id});
    try offline.execute(io, &first);
    try std.testing.expectEqual(@as(?workflow.OutcomeTag, .needs_user), offline.report.workflow_outcome);
    const raised = try strict_json.decode(cl.State, a, try offline.project.dir.readFileAlloc(io, state_path, a, .limited(cl.max_state_bytes)), state_limits);
    try std.testing.expectEqual(@as(usize, 2), raised.records.len);
    // The conflict between "twice" and "thrice" is the one the user answers, keeping "twice".
    const offers = struct {
        fn label(record: cl.Record, text: []const u8) bool {
            for (record.answer_schema.select_one) |option| if (std.mem.eql(u8, option.label, text)) return true;
            return false;
        }
    }.label;
    const real = for (raised.records) |record| {
        if (offers(record, "A loan may be renewed twice.")) break record;
    } else return error.TestUnexpectedResult;
    const dropped = for (raised.records) |record| {
        if (!std.mem.eql(u8, record.id, real.id)) break record;
    } else return error.TestUnexpectedResult;
    const key = for (real.answer_schema.select_one) |option| {
        if (std.mem.eql(u8, option.label, "A loan may be renewed twice.")) break option.key;
    } else return error.TestUnexpectedResult;
    const answered = try forms.render(a, real, .{ .state_ordinal = raised.state_ordinal, .state_revision = raised.revision, .record_revision = real.revision, .status = real.status }, .closed, key);
    const real_name = cl.Id.parse(real.id).?.filename();
    const dropped_name = cl.Id.parse(dropped.id).?.filename();
    try offline.project.dir.writeFile(io, .{ .sub_path = try std.fs.path.join(a, &.{ paths.specs, feature, "clarify", &real_name }), .data = answered });

    // Run 2 accepts the answer, which supersedes "thrice" and leaves the other conflict with "once" alone: the conflict is
    // dropped, its form is closed by authority, and nothing is left open, so the run publishes.
    offline.evidence.cleanup();
    offline.evidence = std.testing.tmpDir(.{});
    offline.report = .{ .started_at_utc = "2026-09-11T00:00:00Z", .status = .input_invalid };
    var second: ScriptedWire = .{ .options = options };
    errdefer std.debug.print("overlap run 2 of {s}: outcome {any}, step {?s}\n", .{ offline.choice.id, offline.report.workflow_outcome, offline.report.terminal_step });
    try offline.execute(io, &second);
    try std.testing.expectEqual(@as(?workflow.OutcomeTag, .ok), offline.report.workflow_outcome);
    try std.testing.expectEqual(.passed, offline.report.publication_check);
    const published = try strict_json.decode(cl.State, a, try offline.project.dir.readFileAlloc(io, state_path, a, .limited(cl.max_state_bytes)), state_limits);
    for (published.records) |record| {
        if (std.mem.eql(u8, record.id, real.id)) {
            try std.testing.expectEqual(cl.EngineStatus.resolved_by_user, record.status);
        } else {
            try std.testing.expectEqual(cl.EngineStatus.resolved_by_authority, record.status);
            try std.testing.expectEqual(@as(?u64, null), record.response_id);
            try std.testing.expect(std.mem.indexOf(u8, record.authority_resolution.?, real.id) != null);
            try std.testing.expect(std.mem.indexOf(u8, record.authority_resolution.?, key) != null);
        }
    }
    // The closed form's file is the engine's audit view, and the user's answered form is untouched.
    const audit = try offline.project.dir.readFileAlloc(io, try std.fs.path.join(a, &.{ paths.specs, feature, "clarify", &dropped_name }), a, .limited(cl.max_form_bytes));
    try std.testing.expect(std.mem.indexOf(u8, audit, "engineStatus: resolved_by_authority") != null);
    try std.testing.expectEqualStrings(answered, try offline.project.dir.readFileAlloc(io, try std.fs.path.join(a, &.{ paths.specs, feature, "clarify", &real_name }), a, .limited(cl.max_form_bytes)));

    // A rerun reads the published state back, applies the same answer, finds the form already closed and publishes again.
    offline.evidence.cleanup();
    offline.evidence = std.testing.tmpDir(.{});
    offline.report = .{ .started_at_utc = "2026-09-11T00:00:00Z", .status = .input_invalid };
    var third: ScriptedWire = .{ .options = options };
    errdefer std.debug.print("overlap run 3 of {s}\n", .{offline.choice.id});
    try offline.execute(io, &third);
    try std.testing.expectEqual(@as(?workflow.OutcomeTag, .ok), offline.report.workflow_outcome);
    const again = try strict_json.decode(cl.State, a, try offline.project.dir.readFileAlloc(io, state_path, a, .limited(cl.max_state_bytes)), state_limits);
    for (again.records, published.records) |now, before| {
        try std.testing.expectEqual(before.status, now.status);
        try std.testing.expectEqualStrings(before.authority_resolution orelse "", now.authority_resolution orelse "");
    }
}

// ADR 0025: two answers to overlapping conflicts apply together when each would drop the other's conflict, so a user who
// answers both forms is not stopped by the form they answered second.
test "answering both overlapping conflict forms keeps both chosen claims, closes neither form by authority, and the run publishes" {
    const io = std.testing.io;
    @import("../../../src/composition/root.zig").Interrupt.resetForTest();
    const cl = @import("../../../src/domain/clarification_inputs.zig");
    const forms = @import("../../../src/domain/clarification_form.zig");
    const strict_json = @import("../../../src/domain/strict_json.zig");
    const workflow = @import("../../../src/domain/workflow.zig");
    var account: FakeAccount = .{};
    var offline: OfflineRun = undefined;
    try offline.init(io, OfflineRun.loan_renewal);
    defer offline.deinit();
    offline.authenticator = account.port();
    const a = offline.arena.allocator();
    var config = try @import("../../../src/domain/engine_config_decode.zig").decode(a, offline.captured.config);
    defer config.deinit();
    const feature = offline.choice.feature;
    const paths = config.value().paths;
    // Three sources make three claims, read in path order: "twice", "thrice" and "once". The scripted reconciliation holds
    // two conflicts that share the second, and the review judges both genuine, so each raises a form.
    try offline.project.dir.writeFile(io, .{ .sub_path = try std.fs.path.join(a, &.{ "references", feature, "a-twice.md" }), .data = "A loan may be renewed twice.\n" });
    try offline.project.dir.writeFile(io, .{ .sub_path = try std.fs.path.join(a, &.{ "references", feature, "b-thrice.md" }), .data = "A loan may be renewed thrice.\n" });
    try offline.project.dir.writeFile(io, .{ .sub_path = try std.fs.path.join(a, &.{ "references", feature, "stories.md" }), .data = "# Library Loan Renewal\n\nA loan may be renewed once.\n" });
    const state_path = try std.fs.path.join(a, &.{ paths.workflows, "features", feature, "state", artifacts.clarification_state_filename });
    const state_limits: strict_json.Limits = .{ .maximum_bytes = cl.max_state_bytes, .maximum_depth = cl.max_state_depth };
    const options: @import("../../../src/test_fixtures/spec_generation_responses.zig").Options = .{ .conflict = true, .overlapping_conflicts = true };

    var first: ScriptedWire = .{ .options = options };
    errdefer std.debug.print("both-answers run 1 of {s}\n", .{offline.choice.id});
    try offline.execute(io, &first);
    try std.testing.expectEqual(@as(?workflow.OutcomeTag, .needs_user), offline.report.workflow_outcome);
    const raised = try strict_json.decode(cl.State, a, try offline.project.dir.readFileAlloc(io, state_path, a, .limited(cl.max_state_bytes)), state_limits);
    try std.testing.expectEqual(@as(usize, 2), raised.records.len);
    // The user keeps "twice" in the conflict between "twice" and "thrice", and "once" in the one between "thrice" and "once":
    // each answer supersedes "thrice", and each keeps the claim the other would have retained.
    const keeps = [_][]const u8{ "twice", "once" };
    var names: [2][]const u8 = undefined;
    var answers: [2][]const u8 = undefined;
    const offers = struct {
        fn label(record: cl.Record, word: []const u8) bool {
            for (record.answer_schema.select_one) |option| if (std.mem.indexOf(u8, option.label, word) != null) return true;
            return false;
        }
    }.label;
    for (keeps, &names, &answers) |keep, *name, *text| {
        // Each kept claim is offered by one form only.
        const record = for (raised.records) |candidate| {
            if (offers(candidate, keep)) break candidate;
        } else return error.TestUnexpectedResult;
        const key = for (record.answer_schema.select_one) |option| {
            if (std.mem.indexOf(u8, option.label, keep) != null) break option.key;
        } else return error.TestUnexpectedResult;
        text.* = try forms.render(a, record, .{ .state_ordinal = raised.state_ordinal, .state_revision = raised.revision, .record_revision = record.revision, .status = record.status }, .closed, key);
        const file = cl.Id.parse(record.id).?.filename();
        name.* = try a.dupe(u8, &file);
        try offline.project.dir.writeFile(io, .{ .sub_path = try std.fs.path.join(a, &.{ paths.specs, feature, "clarify", name.* }), .data = text.* });
    }

    // Run 2 accepts both answers, applies them together and has nothing left open, so it publishes.
    offline.evidence.cleanup();
    offline.evidence = std.testing.tmpDir(.{});
    offline.report = .{ .started_at_utc = "2026-09-11T00:00:00Z", .status = .input_invalid };
    var second: ScriptedWire = .{ .options = options };
    errdefer std.debug.print("both-answers run 2 of {s}: outcome {any}, step {?s}\n", .{ offline.choice.id, offline.report.workflow_outcome, offline.report.terminal_step });
    try offline.execute(io, &second);
    try std.testing.expectEqual(@as(?workflow.OutcomeTag, .ok), offline.report.workflow_outcome);
    try std.testing.expectEqual(.passed, offline.report.publication_check);
    const published = try strict_json.decode(cl.State, a, try offline.project.dir.readFileAlloc(io, state_path, a, .limited(cl.max_state_bytes)), state_limits);
    // Both forms stay the user's: neither was dropped by an answer, so the engine closes none.
    for (published.records) |record| try std.testing.expectEqual(cl.EngineStatus.resolved_by_user, record.status);
    // The specification holds both claims the answers kept, and not the one they dropped.
    const text = offline.specification.?;
    try std.testing.expect(std.mem.indexOf(u8, text, "renewed twice") != null);
    try std.testing.expect(std.mem.indexOf(u8, text, "renewed once") != null);
    try std.testing.expect(std.mem.indexOf(u8, text, "renewed thrice") == null);
    for (names, answers) |name, answered| {
        try std.testing.expectEqualStrings(answered, try offline.project.dir.readFileAlloc(io, try std.fs.path.join(a, &.{ paths.specs, feature, "clarify", name }), a, .limited(cl.max_form_bytes)));
    }

    // A rerun starts again from its inputs, reuses both recorded responses and publishes again.
    offline.evidence.cleanup();
    offline.evidence = std.testing.tmpDir(.{});
    offline.report = .{ .started_at_utc = "2026-09-11T00:00:00Z", .status = .input_invalid };
    var third: ScriptedWire = .{ .options = options };
    errdefer std.debug.print("both-answers run 3 of {s}\n", .{offline.choice.id});
    try offline.execute(io, &third);
    try std.testing.expectEqual(@as(?workflow.OutcomeTag, .ok), offline.report.workflow_outcome);
}

test "a valid cancel beside an answered form ends the run cancelled before its first request and publishes only the forms and the clarification state" {
    const io = std.testing.io;
    @import("../../../src/composition/root.zig").Interrupt.resetForTest();
    const forms = @import("../../../src/domain/clarification_form.zig");
    const fixtures = @import("../../../src/test_fixtures/clarification_inputs.zig");
    const cl = @import("../../../src/domain/clarification_inputs.zig");
    const strict_json = @import("../../../src/domain/strict_json.zig");
    var account: FakeAccount = .{};
    var offline: OfflineRun = undefined;
    try offline.init(io, OfflineRun.hello_world);
    defer offline.deinit();
    offline.authenticator = account.port();
    const a = offline.arena.allocator();
    var config = try @import("../../../src/domain/engine_config_decode.zig").decode(a, offline.captured.config);
    defer config.deinit();
    const feature = offline.choice.feature;
    const paths = config.value().paths;
    // Three open records: the first answered, the second cancelled, and the third left as it was.
    const records = [_]cl.Record{ fixtures.record("S01"), fixtures.record("S02"), fixtures.record("S03") };
    var seeded_records = records;
    for (&seeded_records, 1..) |*record, index| record.subject.slot = ([_][]const u8{ "appearance", "colour", "layout" })[index - 1];
    var seeded = fixtures.state(&seeded_records);
    seeded.feature_id = feature;
    const form_directory = try std.fs.path.join(a, &.{ paths.specs, feature, "clarify" });
    const state_directory = try std.fs.path.join(a, &.{ paths.workflows, "features", feature, "state" });
    try offline.project.dir.createDirPath(io, form_directory);
    try offline.project.dir.createDirPath(io, state_directory);
    const state_path = try std.fs.path.join(a, &.{ state_directory, artifacts.clarification_state_filename });
    const answered = try forms.render(a, seeded_records[0], fixtures.binding(seeded, seeded_records[0]), .closed, "Approved theme.");
    const withdrawn = try forms.render(a, seeded_records[1], fixtures.binding(seeded, seeded_records[1]), .cancel, "cancel: No longer needed.");
    const waiting = try forms.render(a, seeded_records[2], fixtures.binding(seeded, seeded_records[2]), .open, "");
    const names = [_][]const u8{ "S01.md", "S02.md", "S03.md" };
    for (names, [_][]const u8{ answered, withdrawn, waiting }) |name, bytes| {
        try offline.project.dir.writeFile(io, .{ .sub_path = try std.fs.path.join(a, &.{ form_directory, name }), .data = bytes });
    }
    try offline.project.dir.writeFile(io, .{ .sub_path = state_path, .data = try std.json.Stringify.valueAlloc(a, seeded, .{}) });

    var wire: ScriptedWire = .{};
    errdefer std.debug.print("cancelling run of {s}\n", .{offline.choice.id});
    try offline.executeWithoutModel(io, &wire);
    // The run is cancelled, distinct from blocked and failed, and the harness read no specification.
    try std.testing.expectEqual(@as(?@import("../../../src/domain/workflow.zig").OutcomeTag, .cancelled), offline.report.workflow_outcome);
    try std.testing.expectEqual(c.Status.workflow_cancelled, offline.report.status);
    try std.testing.expect(offline.specification == null);
    try std.testing.expectEqual(.not_run, offline.report.publication_check);
    // Its output is the forms and the clarification state; no specification exists.
    try std.testing.expectError(error.FileNotFound, offline.project.dir.access(io, try std.fs.path.join(a, &.{ paths.specs, feature, artifacts.specification_filename }), .{}));
    const state_limits: strict_json.Limits = .{ .maximum_bytes = cl.max_state_bytes, .maximum_depth = cl.max_state_depth };
    const published = try strict_json.decode(cl.State, a, try offline.project.dir.readFileAlloc(io, state_path, a, .limited(cl.max_state_bytes)), state_limits);
    try std.testing.expectEqual(@as(usize, 2), published.responses.len);
    try std.testing.expectEqual(cl.EngineStatus.resolved_by_user, published.records[0].status);
    try std.testing.expectEqual(cl.EngineStatus.cancelled_by_user, published.records[1].status);
    try std.testing.expectEqual(cl.EngineStatus.open, published.records[2].status);
    try std.testing.expectEqualStrings(answered, published.responses[0].submitted_form_bytes);
    try std.testing.expectEqualStrings(withdrawn, published.responses[1].submitted_form_bytes);
    try std.testing.expectEqualStrings("No longer needed.", published.responses[1].answer.cancel_reason);
    for (published.responses) |response| {
        try std.testing.expectEqualStrings(account.actor, response.actor_id);
        try std.testing.expectEqualStrings("RUN-fake", response.authentication.run_id);
    }
    // The loop ran two passes under two leases: one observation for each form that awaited an account, none for the form left open.
    try std.testing.expectEqual(@as(usize, 2), account.observations);
    // The user's closed form is preserved byte for byte.
    try std.testing.expectEqualStrings(answered, try offline.project.dir.readFileAlloc(io, try std.fs.path.join(a, &.{ form_directory, names[0] }), a, .limited(cl.max_form_bytes)));
    // The run logged its publication, as any run that publishes does, and no failure.
    const rows = try offline.terminalRows(io);
    try std.testing.expectEqual(@as(usize, 1), rows.published);
    try std.testing.expectEqual(@as(usize, 0), rows.failed + rows.cancelled);
}

/// One open record with the closed form a user answered it with, and the state that names it, written where the feature's
/// inputs are read. Returns the form's bytes and the paths of the form and the state.
const SeededAnswer = struct { form: []const u8, form_path: []const u8, state_path: []const u8, state_bytes: []const u8 };

fn seedAnsweredForm(io: std.Io, offline: *OfflineRun) !SeededAnswer {
    const forms = @import("../../../src/domain/clarification_form.zig");
    const fixtures = @import("../../../src/test_fixtures/clarification_inputs.zig");
    const cl = @import("../../../src/domain/clarification_inputs.zig");
    const a = offline.arena.allocator();
    var config = try @import("../../../src/domain/engine_config_decode.zig").decode(a, offline.captured.config);
    defer config.deinit();
    const feature = offline.choice.feature;
    const paths = config.value().paths;
    const record = fixtures.record("S01");
    const records = [_]cl.Record{record};
    var seeded = fixtures.state(&records);
    seeded.feature_id = feature;
    const form_directory = try std.fs.path.join(a, &.{ paths.specs, feature, "clarify" });
    const state_directory = try std.fs.path.join(a, &.{ paths.workflows, "features", feature, "state" });
    try offline.project.dir.createDirPath(io, form_directory);
    try offline.project.dir.createDirPath(io, state_directory);
    const result: SeededAnswer = .{
        .form = try forms.render(a, record, fixtures.binding(seeded, record), .closed, "Approved theme."),
        .form_path = try std.fs.path.join(a, &.{ form_directory, "S01.md" }),
        .state_path = try std.fs.path.join(a, &.{ state_directory, artifacts.clarification_state_filename }),
        .state_bytes = try std.json.Stringify.valueAlloc(a, seeded, .{}),
    };
    try offline.project.dir.writeFile(io, .{ .sub_path = result.form_path, .data = result.form });
    try offline.project.dir.writeFile(io, .{ .sub_path = result.state_path, .data = result.state_bytes });
    return result;
}

test "an account the engine cannot read or cannot name ends the run failed before its first request and accepts nothing" {
    const io = std.testing.io;
    @import("../../../src/composition/root.zig").Interrupt.resetForTest();
    const OutcomeTag = @import("../../../src/domain/workflow.zig").OutcomeTag;
    const cl = @import("../../../src/domain/clarification_inputs.zig");
    // An unreadable account, an unsupported platform, a failing clock and a name outside the stored-identifier syntax are
    // each typed: the user cannot fix them by editing forms, so the run ends failed, never blocked and never accepted.
    for ([_]FakeAccount{
        .{ .failure = error.AccountUnavailable },
        .{ .failure = error.UnsupportedPlatform },
        .{ .failure = error.ClockUnavailable },
        .{ .actor = "ada lovelace" },
    }) |scenario| {
        var account = scenario;
        var offline: OfflineRun = undefined;
        try offline.init(io, OfflineRun.hello_world);
        defer offline.deinit();
        offline.authenticator = account.port();
        const a = offline.arena.allocator();
        const seeded = try seedAnsweredForm(io, &offline);
        var wire: ScriptedWire = .{};
        errdefer std.debug.print("unauthenticated run with {any} / {s}\n", .{ account.failure, account.actor });
        try offline.executeWithoutModel(io, &wire);
        try std.testing.expectEqual(@as(?OutcomeTag, .failed), offline.report.workflow_outcome);
        try std.testing.expectEqual(c.Status.workflow_failed, offline.report.status);
        try std.testing.expectEqual(@as(usize, 1), account.observations);
        // Nothing was published: the user's form and the state are as they were.
        try std.testing.expectEqualStrings(seeded.form, try offline.project.dir.readFileAlloc(io, seeded.form_path, a, .limited(cl.max_form_bytes)));
        try std.testing.expectEqualStrings(seeded.state_bytes, try offline.project.dir.readFileAlloc(io, seeded.state_path, a, .limited(cl.max_state_bytes)));
        try offline.expectNothingPublished(io);
    }
}

test "a run that fails after accepting a form publishes nothing, and the next run accepts the same form again" {
    const io = std.testing.io;
    @import("../../../src/composition/root.zig").Interrupt.resetForTest();
    const OutcomeTag = @import("../../../src/domain/workflow.zig").OutcomeTag;
    const cl = @import("../../../src/domain/clarification_inputs.zig");
    const strict_json = @import("../../../src/domain/strict_json.zig");
    var account: FakeAccount = .{};
    var offline: OfflineRun = undefined;
    try offline.init(io, OfflineRun.hello_world);
    defer offline.deinit();
    offline.authenticator = account.port();
    const a = offline.arena.allocator();
    const seeded = try seedAnsweredForm(io, &offline);
    // Run 1 authenticates and accepts the form, then fails in generation: a repair that never converges.
    var failing: ScriptedWire = .{ .options = .{ .repair = true, .failed_repair = true, .repeated_provenance_fault = true } };
    errdefer std.debug.print("failing run of {s}\n", .{offline.choice.id});
    try offline.execute(io, &failing);
    try std.testing.expectEqual(@as(?OutcomeTag, .failed), offline.report.workflow_outcome);
    try std.testing.expectEqual(@as(usize, 1), account.observations);
    try std.testing.expectEqualStrings(seeded.form, try offline.project.dir.readFileAlloc(io, seeded.form_path, a, .limited(cl.max_form_bytes)));
    try std.testing.expectEqualStrings(seeded.state_bytes, try offline.project.dir.readFileAlloc(io, seeded.state_path, a, .limited(cl.max_state_bytes)));
    // Run 2 finds the form as the user left it, authenticates it again and publishes it with its own authentication.
    offline.evidence.cleanup();
    offline.evidence = std.testing.tmpDir(.{});
    offline.report = .{ .started_at_utc = "2026-09-11T00:00:00Z", .status = .input_invalid };
    var succeeding: ScriptedWire = .{};
    try offline.execute(io, &succeeding);
    try std.testing.expectEqual(@as(?OutcomeTag, .ok), offline.report.workflow_outcome);
    try std.testing.expectEqual(@as(usize, 2), account.observations);
    const published = try strict_json.decode(cl.State, a, try offline.project.dir.readFileAlloc(io, seeded.state_path, a, .limited(cl.max_state_bytes)), .{ .maximum_bytes = cl.max_state_bytes, .maximum_depth = cl.max_state_depth });
    try std.testing.expectEqual(@as(usize, 1), published.responses.len);
    try std.testing.expectEqualStrings(account.actor, published.responses[0].actor_id);
    try std.testing.expectEqualStrings("RUN-fake", published.responses[0].authentication.run_id);
}

test "an operator interrupt raised while a request is in flight cancels the harness run and publishes nothing" {
    const io = std.testing.io;
    const Interrupt = @import("../../../src/composition/root.zig").Interrupt;
    // The raised interrupt sets a process-wide flag the production code never clears; clear it before the run and
    // after it, so no other run in this binary starts cancelled.
    Interrupt.resetForTest();
    defer Interrupt.resetForTest();
    for ([_]struct { []const u8, usize }{
        .{ OfflineRun.hello_world, 1 },
        .{ OfflineRun.loan_renewal, 3 },
    }) |case| {
        var before: std.posix.Sigaction = undefined;
        std.posix.sigaction(.INT, null, &before);
        var offline: OfflineRun = undefined;
        try offline.init(io, case[0]);
        defer offline.deinit();
        var wire: ScriptedWire = .{ .interrupt_on_call = case[1] };
        errdefer std.debug.print("interrupted run of {s} on call {d}\n", .{ offline.choice.id, case[1] });
        try offline.execute(io, &wire);
        // The request in flight finished, and the run stopped at its next boundary: it sent no request after it.
        try std.testing.expectEqual(case[1], wire.calls);
        try std.testing.expectEqual(@as(?@import("../../../src/domain/workflow.zig").OutcomeTag, .cancelled), offline.report.workflow_outcome);
        try std.testing.expectEqual(c.Status.workflow_cancelled, offline.report.status);
        try offline.expectNothingPublished(io);
        // Cancelled stays distinct from failed and completed in the production feature log.
        const rows = try offline.terminalRows(io);
        try std.testing.expectEqual(@as(usize, 1), rows.cancelled);
        try std.testing.expectEqual(@as(usize, 0), rows.failed + rows.published);
        // `invoke.run` restored the disposition it replaced, though the one-shot handler had already reset it.
        var after: std.posix.Sigaction = undefined;
        std.posix.sigaction(.INT, null, &after);
        try std.testing.expect(after.handler.handler == before.handler.handler);
        Interrupt.resetForTest();
    }
}

test "an answer repaired once publishes, and a repair that never converges fails the run through the production composition without publishing" {
    const io = std.testing.io;
    @import("../../../src/composition/root.zig").Interrupt.resetForTest();
    const responses = @import("../../../src/test_fixtures/spec_generation_responses.zig");
    const OutcomeTag = @import("../../../src/domain/workflow.zig").OutcomeTag;
    for ([_]struct { responses.Options, OutcomeTag }{
        .{ .{ .repair = true }, .ok },
        .{ .{ .repair = true, .failed_repair = true, .repeated_provenance_fault = true }, .failed },
    }) |row| {
        var offline: OfflineRun = undefined;
        try offline.init(io, OfflineRun.hello_world);
        defer offline.deinit();
        var wire: ScriptedWire = .{ .options = row[0] };
        errdefer std.debug.print("repair run expecting {s}\n", .{@tagName(row[1])});
        try offline.execute(io, &wire);
        try std.testing.expectEqual(@as(?OutcomeTag, row[1]), offline.report.workflow_outcome);
        const rows = try offline.terminalRows(io);
        try std.testing.expectEqual(@as(usize, 0), rows.cancelled);
        // Both runs repaired one specification unit through the repair slot.
        var repairs: usize = 0;
        for (offline.report.attempts) |attempt| {
            if (attempt.purpose == .atomic_repair and attempt.owner_kind == .specification_unit) repairs += 1;
        }
        try std.testing.expect(repairs >= 1);
        if (row[1] == .ok) {
            try std.testing.expectEqual(c.Status.generated, offline.report.status);
            try std.testing.expectEqual(.passed, offline.report.publication_check);
            try std.testing.expectEqual(@as(usize, 1), rows.published);
            try std.testing.expectEqual(@as(usize, 0), rows.failed);
        } else {
            try std.testing.expectEqual(c.Status.workflow_failed, offline.report.status);
            try std.testing.expect(offline.report.terminal_rejection != null);
            try std.testing.expectEqual(.retry_limit, offline.report.terminal_rejection.?.kind);
            // The request that exhausted the allowance is a repair of one specification unit, and the run ended there.
            const last = offline.report.attempts[offline.report.attempts.len - 1];
            try std.testing.expectEqual(.atomic_repair, last.purpose);
            try std.testing.expectEqual(.specification_unit, last.owner_kind);
            try offline.expectNothingPublished(io);
            try std.testing.expectEqual(@as(usize, 1), rows.failed);
            try std.testing.expectEqual(@as(usize, 0), rows.published);
        }
    }
}

/// The answer a model gives for a plan of `rows` rows, one for each covered record and each principle file: an approach and
/// one text for each.
fn planAnswer(a: std.mem.Allocator, rows: usize) ![]const u8 {
    var out: std.Io.Writer.Allocating = .init(a);
    try out.writer.writeAll("{\"approach\":\"Build it in one module.\",\"coverage\":[");
    for (1..rows + 1) |number| {
        if (number > 1) try out.writer.writeAll(",");
        try out.writer.print("{{\"number\":{d},\"text\":\"Text {d}.\"}}", .{ number, number });
    }
    try out.writer.writeAll("]}");
    return out.toOwnedSlice();
}

/// How many principle files a captured project installs: the Markdown files under its principles root, not the toolchain layer.
fn principleFiles(files: []const fixture.CapturedFile) usize {
    var found: usize = 0;
    for (files) |file| {
        const destination = file.mapping.destination;
        if (std.mem.indexOf(u8, destination, "/principles/") != null and std.mem.endsWith(u8, destination, ".md")) found += 1;
    }
    return found;
}

/// One offline Plan run of a stored case through the harness's `plan_run.run` and the production composition, with only the
/// transport scripted. It owns the materialized project and the evidence directory the run writes.
const OfflinePlan = struct {
    arena: std.heap.ArenaAllocator,
    project: std.testing.TmpDir,
    evidence: std.testing.TmpDir,
    selected: @import("../e2e/plan_case.zig").Case,
    captured: fixture.Project,
    evaluation: fixture.Evaluation,
    report: c.Report,
    plan: ?[]const u8,
    covered: usize,
    /// The principle files the case installs, which the plan answers for after its records.
    principles: usize,

    const credential = "offline-anthropic-credential";

    fn init(self: *OfflinePlan, io: std.Io, path: []const u8) !void {
        self.arena = .init(std.testing.allocator);
        errdefer self.arena.deinit();
        const a = self.arena.allocator();
        const plan_case = @import("../e2e/plan_case.zig");
        self.selected = try plan_case.parse(a, try std.Io.Dir.cwd().readFileAlloc(io, path, a, .limited(64 * 1024)));
        self.captured = try fixture.captureProject(io, a, .cwd(), self.selected.config, self.selected.directories, self.selected.files);
        self.evaluation = try fixture.captureEvaluation(io, a, .cwd(), self.selected.evaluation_case, self.captured.files);
        self.project = std.testing.tmpDir(.{});
        errdefer self.project.cleanup();
        try @import("quiet_project.zig").materializeProject(io, self.project.dir, self.captured);
        self.evidence = std.testing.tmpDir(.{});
        self.report = .{ .started_at_utc = "2026-12-02T00:00:00Z", .status = .input_invalid, .execution_id = "MOCK-plan-run", .evaluation_case_id = self.evaluation.case.id };
        self.plan = null;
        // What the project's specification covers, as the engine counts it.
        const specification = for (self.captured.files) |file| {
            if (std.mem.endsWith(u8, file.mapping.destination, "/spec.md")) break file.bytes;
        } else return error.NoSpecification;
        self.covered = @import("../../../src/domain/plan.zig").count(try @import("../../../src/domain/specification_markdown.zig").parse(a, specification));
        self.principles = principleFiles(self.captured.files);
    }

    fn deinit(self: *OfflinePlan) void {
        self.evidence.cleanup();
        self.project.cleanup();
        self.arena.deinit();
    }

    fn run(self: *OfflinePlan, io: std.Io, wire: *MessagesWire) !void {
        const a = self.arena.allocator();
        var keys: @import("../environment.zig").GenerationKeys = .initFill(null);
        keys.set(.anthropic, credential);
        const store: @import("../evidence.zig").Store = .{ .io = io, .allocator = a, .run = self.evidence.dir, .secrets = &.{credential} };
        const plan_run = @import("../e2e/plan_run.zig");
        const published = try plan_run.run(io, a, self.project.dir, self.selected, self.captured, keys, store, &self.report, .{ .transport = wire.port() });
        self.plan = if (published) |found| found.path else null;
        // As the command does, once the run is back: what a judge is given.
        try plan_run.attachEvaluation(a, &self.report, self.evaluation, published);
        try std.testing.expectEqual(@as(usize, 0), wire.foreign_targets);
    }
};

test "an offline Plan run of each stored case publishes plan.md through the harness, the production composition and the oracle" {
    const io = std.testing.io;
    for (@import("../e2e/plan_case.zig").stored) |path| {
        var offline: OfflinePlan = undefined;
        try offline.init(io, path);
        defer offline.deinit();
        const a = offline.arena.allocator();
        // A case installs principle files, so the answer holds a row for each after the records'.
        try std.testing.expect(offline.principles != 0);
        var wire: MessagesWire = .{ .text = try planAnswer(a, offline.covered + offline.principles) };
        defer wire.deinit();
        try offline.run(io, &wire);
        // One request, answered once, and a plan the oracle found on disk exactly as the engine confirmed it.
        try std.testing.expectEqual(@as(usize, 1), wire.calls);
        try std.testing.expectEqual(c.Status.generated, offline.report.status);
        try std.testing.expectEqual(c.PublicationCheck.passed, offline.report.publication_check);
        try std.testing.expectEqual(@as(usize, 1), offline.report.model_calls);
        const published = try offline.project.dir.readFileAlloc(io, offline.plan.?, a, .limited(4 * 1024 * 1024));
        // A heading for each covered record and each principle file, and each file's path once, in inline code.
        try std.testing.expectEqual(offline.covered + offline.principles, std.mem.count(u8, published, "\n### "));
        try std.testing.expectEqual(offline.principles, std.mem.count(u8, published, "\n### `"));
        try std.testing.expect(std.mem.indexOf(u8, published, "\n## Principles\n\n### `") != null);
        // The report names the plan and nothing of a specification, and its terminal text says no plan is accepted.
        const projected = @import("../e2e/plan_report.zig").Report.project(offline.report, offline.plan);
        try std.testing.expectEqualStrings(offline.plan.?, projected.plan.?);
        try std.testing.expectEqual(@as(usize, 1), projected.model_calls);
        const text = try @import("../e2e/plan_report.zig").terminal(a, projected, "zig-out/e2e-plan", "run");
        try std.testing.expect(std.mem.indexOf(u8, text, "Plan acceptance: not assessed") != null);
        // The judge is given the published plan and every source the case names, and adjudication of the retained report
        // accepts a judgment that scores every criterion and rejects a plan that fails a critical one.
        const inputs = projected.evaluation_inputs.?;
        try std.testing.expectEqualStrings(published, inputs.specification);
        try std.testing.expectEqual(offline.evaluation.sources.len, inputs.sources.len);
        const adjudication = @import("../plan_adjudication.zig");
        const retained = try std.json.Stringify.valueAlloc(a, projected, .{});
        const passing = try rubricJudgment(a, inputs.rubric, 4);
        const accepted = try adjudication.evaluate(a, try planRecord(a, passing), retained);
        try std.testing.expectEqual(.passed, accepted.acceptance);
        const critical = try adjudication.evaluate(a, try planRecord(a, try rubricJudgment(a, inputs.rubric, 2)), retained);
        try std.testing.expectEqual(.critical_failed, critical.acceptance.failed);
    }
}

/// A judgment that gives every criterion of `rubric` the same score, citing the first line of the plan and of the first source.
fn rubricJudgment(a: std.mem.Allocator, rubric: @import("../contracts.zig").Rubric, score: u16) ![]const @import("../judgment.zig").CriterionResult {
    const results = try a.alloc(@import("../judgment.zig").CriterionResult, rubric.criteria.len);
    for (rubric.criteria, results) |criterion, *result| result.* = .{
        .criterion_id = criterion.id,
        .disposition = .scored,
        .score = score,
        .explanation = "Offline fixture judgment.",
        .evidence = &.{ .{ .document_id = "input-specification", .first_line = 1, .last_line = 1 }, .{ .document_id = "specification", .first_line = 1, .last_line = 1 } },
        .missing_from_specification = false,
    };
    return results;
}

fn planRecord(a: std.mem.Allocator, results: []const @import("../judgment.zig").CriterionResult) ![]const u8 {
    return std.json.Stringify.valueAlloc(a, @import("../plan_adjudication.zig").Record{
        .schema = .@"plan-adjudication-record/v1",
        .reviewer = "offline-fixture-reviewer",
        .reviewed_at_utc = "2026-12-02T01:00:00Z",
        .proposal = .{ .results = results },
    }, .{});
}

test "an offline Plan run whose project holds no specification ends blocked before any request and publishes no plan" {
    const io = std.testing.io;
    var offline: OfflinePlan = undefined;
    try offline.init(io, @import("../e2e/plan_case.zig").stored[0]);
    defer offline.deinit();
    const a = offline.arena.allocator();
    const feature = offline.selected.feature;
    try offline.project.dir.deleteFile(io, try std.fmt.allocPrint(a, "specs/{s}/spec.md", .{feature}));
    var wire: MessagesWire = .{ .text = try planAnswer(a, offline.covered + offline.principles) };
    defer wire.deinit();
    try offline.run(io, &wire);
    try std.testing.expectEqual(@as(usize, 0), wire.calls);
    try std.testing.expectEqual(c.Status.workflow_blocked, offline.report.status);
    try std.testing.expectEqual(c.PublicationCheck.not_run, offline.report.publication_check);
    try std.testing.expect(offline.plan == null);
    try std.testing.expectError(error.FileNotFound, offline.project.dir.access(io, try std.fmt.allocPrint(a, "specs/{s}/plan.md", .{feature}), .{}));
}

/// How many runs of the workflow whose shortcode is `shortcode` the feature log shows started and published.
fn loggedRuns(io: std.Io, a: std.mem.Allocator, project: std.Io.Dir, shortcode: []const u8) !struct { started: usize, published: usize } {
    const column = try std.fmt.allocPrint(a, "|{s}|", .{shortcode});
    return .{
        .started = try featureLogRows(io, a, project, "|run.started|", column),
        .published = try featureLogRows(io, a, project, "|publication.prepared|", column),
    };
}

/// Every segment the feature log opened in its event streams has its trailer: each run closed its own, so no later run had to
/// finalize one as a crashed tail (ADR 0026), and a later run that accepts the history has validated a closed one.
fn expectEventSegmentsClosed(io: std.Io, a: std.mem.Allocator, project: std.Io.Dir) !void {
    const opened = try featureLogRows(io, a, project, "segment_header|", "|");
    try std.testing.expect(opened != 0);
    try std.testing.expectEqual(opened, try featureLogRows(io, a, project, "segment_trailer|", "|"));
}

test "a Plan run beside the logs of the Spec run that published its specification publishes, and a Spec rerun beside Plan's logs publishes" {
    const io = std.testing.io;
    @import("../../../src/composition/root.zig").Interrupt.resetForTest();
    const plan_case = @import("../e2e/plan_case.zig");
    // Plan always runs after Spec, in the feature directory Spec published to, so its feature log starts beside Spec's.
    for ([_]struct { spec: []const u8, plan: []const u8 }{
        .{ .spec = OfflineRun.hello_world, .plan = plan_case.stored[0] },
        .{ .spec = OfflineRun.loan_renewal, .plan = plan_case.stored[1] },
    }) |pair| {
        var offline: OfflineRun = undefined;
        try offline.init(io, pair.spec);
        defer offline.deinit();
        const a = offline.arena.allocator();
        errdefer std.debug.print("Spec, Plan and a Spec rerun of {s}\n", .{offline.choice.id});

        var first: ScriptedWire = .{};
        try offline.execute(io, &first);
        try std.testing.expectEqual(c.Status.generated, offline.report.status);
        const specification = offline.specification orelse return error.SpecificationNotPublished;
        const spec_runs = try loggedRuns(io, a, offline.project.dir, "SGEN");
        try std.testing.expectEqual(@as(usize, 1), spec_runs.started);
        try std.testing.expectEqual(@as(usize, 1), spec_runs.published);
        try expectEventSegmentsClosed(io, a, offline.project.dir);

        // The Plan workflow beside Spec's, installed as the Plan case installs it. Nothing else of the Plan case reaches the
        // project: its inputs are what Spec published.
        const plan_choice = try plan_case.parse(a, try std.Io.Dir.cwd().readFileAlloc(io, pair.plan, a, .limited(64 * 1024)));
        try std.testing.expectEqualStrings(offline.choice.feature, plan_choice.feature);
        const plan_project = try fixture.captureProject(io, a, .cwd(), plan_choice.config, plan_choice.directories, plan_choice.files);
        // One project holds both workflows only if both cases configure it alike.
        try std.testing.expectEqualStrings(offline.captured.config, plan_project.config);
        var config = try @import("../../../src/domain/engine_config_decode.zig").decode(a, offline.captured.config);
        defer config.deinit();
        const workflows = try std.fmt.allocPrint(a, "{s}/", .{config.value().paths.workflows});
        var installed: usize = 0;
        for (plan_project.files) |file| {
            if (!std.mem.startsWith(u8, file.mapping.destination, workflows)) continue;
            if (std.fs.path.dirname(file.mapping.destination)) |parent| try offline.project.dir.createDirPath(io, parent);
            try offline.project.dir.writeFile(io, .{ .sub_path = file.mapping.destination, .data = file.bytes });
            installed += 1;
        }
        // The definition and exactly the resources it names.
        const plan_resources = comptime @import("../../../src/test_fixtures/workflow_resources.zig").paths(@embedFile("../../../design/workflows/plan.workflow.yaml"));
        try std.testing.expectEqual(1 + plan_resources.len, installed);

        const covered = @import("../../../src/domain/plan.zig").count(try @import("../../../src/domain/specification_markdown.zig").parse(a, specification));
        var plan_evidence = std.testing.tmpDir(.{});
        defer plan_evidence.cleanup();
        var plan_report: c.Report = .{ .started_at_utc = "2026-12-03T00:00:00Z", .status = .input_invalid };
        var keys: @import("../environment.zig").GenerationKeys = .initFill(null);
        keys.set(.anthropic, OfflineRun.credential);
        const store: @import("../evidence.zig").Store = .{ .io = io, .allocator = a, .run = plan_evidence.dir, .secrets = &.{OfflineRun.credential} };
        // The project is the Spec run's, so its principle files are the ones the Plan run captures.
        const principles = principleFiles(offline.captured.files);
        var plan_wire: MessagesWire = .{ .text = try planAnswer(a, covered + principles) };
        defer plan_wire.deinit();
        const plan = try @import("../e2e/plan_run.zig").run(io, a, offline.project.dir, plan_choice, plan_project, keys, store, &plan_report, .{ .transport = plan_wire.port() });
        // The run found Spec's history and went on: it was not blocked by the log sink, and it published the plan.
        try std.testing.expectEqual(@as(usize, 0), plan_wire.foreign_targets);
        try std.testing.expectEqual(c.Status.generated, plan_report.status);
        try std.testing.expectEqual(c.PublicationCheck.passed, plan_report.publication_check);
        try std.testing.expectEqual(@as(usize, 1), plan_wire.calls);
        try std.testing.expectEqual(covered + principles, std.mem.count(u8, (plan orelse return error.PlanNotPublished).bytes, "\n### "));
        // Each workflow's history is its own: Spec's stays whole beside Plan's, and Plan closed its own streams.
        const after_plan = try loggedRuns(io, a, offline.project.dir, "PLAN");
        try std.testing.expectEqual(@as(usize, 1), after_plan.started);
        try std.testing.expectEqual(@as(usize, 1), after_plan.published);
        try std.testing.expectEqual(spec_runs, try loggedRuns(io, a, offline.project.dir, "SGEN"));
        try expectEventSegmentsClosed(io, a, offline.project.dir);

        // Spec again, beside Plan's logs: it validates them as the history of a run of another workflow and goes on.
        offline.evidence.cleanup();
        offline.evidence = std.testing.tmpDir(.{});
        offline.report = .{ .started_at_utc = "2026-09-11T00:00:00Z", .status = .input_invalid };
        var rerun: ScriptedWire = .{};
        try offline.execute(io, &rerun);
        try std.testing.expectEqual(c.Status.generated, offline.report.status);
        try std.testing.expectEqual(.passed, offline.report.publication_check);
        const respec = try loggedRuns(io, a, offline.project.dir, "SGEN");
        try std.testing.expectEqual(@as(usize, 2), respec.started);
        try std.testing.expectEqual(@as(usize, 2), respec.published);
        try std.testing.expectEqual(after_plan, try loggedRuns(io, a, offline.project.dir, "PLAN"));
        // Three runs of two workflows, every one published and none failed or cancelled, each with its streams closed.
        const rows = try offline.terminalRows(io);
        try std.testing.expectEqual(@as(usize, 3), rows.published);
        try std.testing.expectEqual(@as(usize, 0), rows.failed + rows.cancelled);
        try expectEventSegmentsClosed(io, a, offline.project.dir);
    }
}

test "a Plan fixture may seed the specification and its forms and may not seed a plan or the workflow state" {
    const roots: artifacts.FeatureRoots = .{ .specs = "specs", .archive = "specs/_archive", .workflows = ".sddtoolkit/workflows" };
    const seeded = [_]fixture.CapturedFile{
        .{ .mapping = .{ .source = "a", .destination = "specs/x/spec.md" }, .bytes = "" },
        .{ .mapping = .{ .source = "b", .destination = "specs/x/clarify/S01.md" }, .bytes = "" },
    };
    const project: fixture.Project = .{ .config_source = "config.json", .config = "{}", .directories = &.{}, .files = &seeded };
    try fixture.validatePlanOutputs(project, "specs/x/plan.md", roots, std.testing.allocator);
    for ([_][]const u8{ "specs/x/plan.md", ".sddtoolkit/workflows/features/x/state/clarifications.json" }) |destination| {
        const with_output = [_]fixture.CapturedFile{.{ .mapping = .{ .source = "c", .destination = destination }, .bytes = "" }};
        try std.testing.expectError(error.FixtureContainsWorkflowOutput, fixture.validatePlanOutputs(.{ .config_source = "config.json", .config = "{}", .directories = &.{}, .files = &with_output }, "specs/x/plan.md", roots, std.testing.allocator));
    }
}

test "a request-model retry exhaustion names its stage in the report and the step event, and another step names none" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    const Exhaustion = @import("../../../src/domain/workflow_retry.zig").Exhaustion;
    const trace = @import("../e2e/trace.zig");
    const kernel = Exhaustion.init(.{ .bytes = "extract" }, .{ .value = 2 }, 3).?.atStage(.advance_attempt);
    const plain = Exhaustion.init(.{ .bytes = "account" }, .{ .value = 2 }, 3).?;
    for ([_]struct { Exhaustion, ?[]const u8 }{ .{ kernel, "advance-attempt" }, .{ plain, null } }) |case| {
        const described = try case[0].describe(a);
        const report: c.Report = .{ .started_at_utc = "", .status = .workflow_failed, .retry_error = described };
        const readback = try @import("../contracts.zig").decode(c.Report, a, try std.json.Stringify.valueAlloc(a, report, .{}));
        try std.testing.expectEqualDeep(report.retry_error, readback.retry_error);
        const event = try trace.Trace.stepEvent(a, 1, .{ .bytes = "extract" }, .{ .rejected = .{ .retry_limit = case[0] } }, report);
        const tree = try std.json.parseFromSlice(std.json.Value, a, event, .{});
        try std.testing.expectEqualStrings(@import("../e2e/trace.zig").step_event_schema, tree.value.object.get("schema").?.string);
        const member = tree.value.object.get("retry_error").?.object.get("stage").?;
        if (case[1]) |name| try std.testing.expectEqualStrings(name, member.string) else try std.testing.expect(member == .null);
    }
}
