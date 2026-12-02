const std = @import("std");
const builtin = @import("builtin");
const zig_version = @import("build/zig_version.zig");
const packaging_smoke = @import("test/packaging/smoke.zig");
const test_run_reuse = @import("build/test_run_reuse.zig");
const test_run_inputs = @import("build/test_run_inputs.zig");

comptime {
    if (!zig_version.isSupported(builtin.zig_version)) {
        @compileError("SDDE requires Zig 0.16.0 exactly");
    }
}

pub fn build(b: *std.Build) void {
    const graph = define(b);
    // Applied to the complete, checked graph, so every test run is fresh by default
    // or keyed under -Dreuse-test-runs; verify always runs fresh.
    test_run_reuse.apply(b, .{
        .reuse = graph.reuse_test_runs,
        .key_tool = if (graph.reuse_test_runs) graph.test_run_key_tool.getEmittedBin() else null,
        .ignored = &test_run_inputs.ignored,
        .fresh = &.{graph.verify},
    }) catch |err| std.debug.panic("test-run freshness wiring failed: {s}", .{@errorName(err)});
}

const Graph = struct {
    reuse_test_runs: bool,
    test_run_key_tool: *std.Build.Step.Compile,
    verify: *std.Build.Step,
};

/// Every step except the test-run freshness wiring, which `build` applies last.
fn define(b: *std.Build) Graph {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const reuse_test_runs = b.option(bool, test_run_reuse.option_name, test_run_reuse.option_description) orelse false;
    const unicode_dependency = b.dependency("utf8proc", .{});
    const unicode_module = b.createModule(.{
        .root_source_file = b.path("src/adapters/text/unicode_normalization.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    unicode_module.addIncludePath(unicode_dependency.path(""));
    unicode_module.addCMacro("UTF8PROC_STATIC", "1");
    unicode_module.addCSourceFile(.{ .file = unicode_dependency.path("utf8proc.c"), .flags = &.{"-DUTF8PROC_STATIC"} });
    const exact_value_unicode = b.createModule(.{
        .root_source_file = b.path("test/harness/exact_value/unicode_properties.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
        .imports = &.{.{ .name = "unicode_normalization", .module = unicode_module }},
    });
    exact_value_unicode.addIncludePath(unicode_dependency.path(""));
    b.getInstallStep().dependOn(&b.addInstallFileWithDir(unicode_dependency.path("LICENSE.md"), .prefix, "share/licenses/utf8proc/LICENSE.md").step);
    const yaml_dependency = b.dependency("yaml", .{
        .target = target,
        .optimize = optimize,
    });
    const yaml_module = yaml_dependency.module("yaml");
    const bounded_yaml_syntax_module = b.createModule(.{
        .root_source_file = b.path("src/adapters/parsers/yaml_syntax.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "yaml", .module = yaml_module },
        },
    });

    const sdde_module = b.addModule("sdde", .{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "bounded_yaml_syntax", .module = bounded_yaml_syntax_module },
            .{ .name = "unicode_normalization", .module = unicode_module },
        },
    });

    const executable = b.addExecutable(.{
        .name = "sdde",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/main.zig"),
            .target = target,
            .optimize = optimize,
            .imports = &.{
                .{ .name = "sdde", .module = sdde_module },
            },
        }),
    });
    b.installArtifact(executable);

    const run_command = b.addRunArtifact(executable);
    run_command.step.dependOn(b.getInstallStep());
    if (b.args) |args| run_command.addArgs(args);

    const run_step = b.step("run", "Run SDDE");
    run_step.dependOn(&run_command.step);

    const module_tests = b.addTest(.{
        .root_module = sdde_module,
    });
    const run_module_tests = b.addRunArtifact(module_tests);
    b.step("test-engine", "Test the engine without harness-specific cases").dependOn(&run_module_tests.step);

    const executable_tests = b.addTest(.{
        .root_module = executable.root_module,
    });
    const run_executable_tests = b.addRunArtifact(executable_tests);

    const yaml_safety_tests = b.addTest(.{
        .root_module = bounded_yaml_syntax_module,
    });
    const run_yaml_safety_tests = b.addRunArtifact(yaml_safety_tests);

    const architecture_tests = b.addTest(.{
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/architecture_test.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    const run_architecture_tests = b.addRunArtifact(architecture_tests);
    run_architecture_tests.setCwd(b.path("."));
    b.step("test-architecture", "Test repository dependency and authority boundaries").dependOn(&run_architecture_tests.step);

    const test_step = b.step("test", "Run all unit tests");
    const heuristics_module = b.createModule(.{
        .root_source_file = b.path("code_heuristics.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "unicode_normalization", .module = unicode_module }},
    });
    const heuristics_tool = b.addExecutable(.{ .name = "sdde-code-heuristics", .root_module = heuristics_module });
    const heuristics_report = b.addRunArtifact(heuristics_tool);
    heuristics_report.setCwd(b.path("."));
    heuristics_report.addArg(b.getInstallPath(.prefix, "code-heuristics"));
    // The request-projection freeze M is read from: `-- --freeze <directory>`.
    if (b.args) |args| heuristics_report.addArgs(args);
    // Source inventory is read at runtime; always refresh after local edits.
    heuristics_report.has_side_effects = true;
    b.step("code-heuristics", "Write advisory code metrics and brittleness counts to zig-out/code-heuristics/report.{md,json} (-- --freeze <dir>)").dependOn(&heuristics_report.step);
    const heuristics_tests = b.addRunArtifact(b.addTest(.{ .root_module = heuristics_module }));
    heuristics_tests.setCwd(b.path("."));
    b.step("test-code-heuristics", "Test code metrics, source inventory and deterministic report rendering").dependOn(&heuristics_tests.step);
    const evaluator_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("harness.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "unicode_normalization", .module = unicode_module }},
    }) });
    const run_evaluator_tests = b.addRunArtifact(evaluator_tests);
    const evaluator_exe = b.addExecutable(.{ .name = "sdde-evaluate-spec", .root_module = b.createModule(.{
        .root_source_file = b.path("harness.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "unicode_normalization", .module = unicode_module }},
    }) });
    const run_evaluator = b.addRunArtifact(evaluator_exe);
    if (b.args) |args| run_evaluator.addArgs(args);
    b.step("evaluate-spec", "Grade a supplied specification through OpenAI or Bedrock (explicit --live required)").dependOn(&run_evaluator.step);
    b.step("build-rubric-evaluator", "Build the development-only evaluator without an API call").dependOn(&evaluator_exe.step);
    b.step("test-rubric-evaluator", "Test development-only rubric evaluation").dependOn(&run_evaluator_tests.step);
    const adjudicator = b.addExecutable(.{ .name = "sdde-adjudicate-spec", .root_module = b.createModule(.{
        .root_source_file = b.path("adjudicate.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "unicode_normalization", .module = unicode_module }},
    }) });
    const run_adjudicator = b.addRunArtifact(adjudicator);
    if (b.args) |args| run_adjudicator.addArgs(args);
    b.step("adjudicate-spec", "Apply an adjudication record's rubric judgment offline, without model calls").dependOn(&run_adjudicator.step);
    b.step("build-adjudicator", "Build the offline adjudication tool").dependOn(&adjudicator.step);
    const adjudicator_directory = b.addTempFiles();
    const adjudicator_binary = adjudicator_directory.addCopyFile(adjudicator.getEmittedBin(), adjudicator.out_filename);
    const adjudicator_help = std.Build.Step.Run.create(b, "run standalone offline adjudicator help");
    adjudicator_help.addFileArg(adjudicator_binary);
    adjudicator_help.addArg("--help");
    adjudicator_help.setCwd(adjudicator_directory.getDirectory());
    adjudicator_help.clearEnvironment();
    adjudicator_help.expectExitCode(0);
    adjudicator_help.expectStdErrEqual("");
    const adjudicator_denied = std.Build.Step.Run.create(b, "reject missing standalone adjudicator inputs");
    adjudicator_denied.addFileArg(adjudicator_binary);
    adjudicator_denied.setCwd(adjudicator_directory.getDirectory());
    adjudicator_denied.clearEnvironment();
    adjudicator_denied.expectExitCode(1);
    adjudicator_denied.expectStdOutEqual("");
    adjudicator_denied.expectStdErrEqual("Invalid arguments; use --help. No API call is possible.\n");
    const adjudicator_smoke = b.step("smoke-adjudicator", "Test isolated adjudication startup without model calls");
    adjudicator_smoke.dependOn(&adjudicator_help.step);
    adjudicator_smoke.dependOn(&adjudicator_denied.step);
    test_step.dependOn(adjudicator_smoke);
    // The Plan adjudication command is the same offline tool over Plan's report kind.
    const plan_adjudicator = b.addExecutable(.{ .name = "sdde-adjudicate-plan", .root_module = b.createModule(.{
        .root_source_file = b.path("adjudicate_plan.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "unicode_normalization", .module = unicode_module }},
    }) });
    const run_plan_adjudicator = b.addRunArtifact(plan_adjudicator);
    if (b.args) |args| run_plan_adjudicator.addArgs(args);
    b.step("adjudicate-plan", "Apply a Plan adjudication record's rubric judgment offline, without model calls").dependOn(&run_plan_adjudicator.step);
    b.step("build-plan-adjudicator", "Build the offline Plan adjudication tool").dependOn(&plan_adjudicator.step);
    const plan_adjudicator_binary = adjudicator_directory.addCopyFile(plan_adjudicator.getEmittedBin(), plan_adjudicator.out_filename);
    const plan_adjudicator_help = std.Build.Step.Run.create(b, "run standalone offline Plan adjudicator help");
    plan_adjudicator_help.addFileArg(plan_adjudicator_binary);
    plan_adjudicator_help.addArg("--help");
    plan_adjudicator_help.setCwd(adjudicator_directory.getDirectory());
    plan_adjudicator_help.clearEnvironment();
    plan_adjudicator_help.expectExitCode(0);
    plan_adjudicator_help.expectStdErrEqual("");
    const plan_adjudicator_denied = std.Build.Step.Run.create(b, "reject missing standalone Plan adjudicator inputs");
    plan_adjudicator_denied.addFileArg(plan_adjudicator_binary);
    plan_adjudicator_denied.setCwd(adjudicator_directory.getDirectory());
    plan_adjudicator_denied.clearEnvironment();
    plan_adjudicator_denied.expectExitCode(1);
    plan_adjudicator_denied.expectStdOutEqual("");
    plan_adjudicator_denied.expectStdErrEqual("Invalid arguments; use --help. No API call is possible.\n");
    const plan_adjudicator_smoke = b.step("smoke-plan-adjudicator", "Test isolated Plan adjudication startup without model calls");
    plan_adjudicator_smoke.dependOn(&plan_adjudicator_help.step);
    plan_adjudicator_smoke.dependOn(&plan_adjudicator_denied.step);
    test_step.dependOn(plan_adjudicator_smoke);
    const measures_executable = b.addExecutable(.{ .name = "sdde-e2e-measures", .root_module = b.createModule(.{
        .root_source_file = b.path("e2e_measures.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "unicode_normalization", .module = unicode_module }},
    }) });
    const run_measures = b.addRunArtifact(measures_executable);
    if (b.args) |args| run_measures.addArgs(args);
    b.step("e2e-measures", "Write deterministic measures of retained E2E runs and a set summary offline, without model calls").dependOn(&run_measures.step);
    b.step("build-e2e-measures", "Build the offline retained-run measures tool").dependOn(&measures_executable.step);
    const measures_directory = b.addTempFiles();
    const measures_binary = measures_directory.addCopyFile(measures_executable.getEmittedBin(), measures_executable.out_filename);
    const measures_help = std.Build.Step.Run.create(b, "run standalone offline measures help");
    measures_help.addFileArg(measures_binary);
    measures_help.addArg("--help");
    measures_help.setCwd(measures_directory.getDirectory());
    measures_help.clearEnvironment();
    measures_help.expectExitCode(0);
    measures_help.expectStdErrEqual("");
    const measures_denied = std.Build.Step.Run.create(b, "reject standalone measures output inside a retained run");
    measures_denied.addFileArg(measures_binary);
    measures_denied.addArgs(&.{ "--run", "evaluations/run", "--out", "evaluations/run/measures" });
    measures_denied.setCwd(measures_directory.getDirectory());
    measures_denied.clearEnvironment();
    measures_denied.expectExitCode(1);
    measures_denied.expectStdOutEqual("");
    measures_denied.expectStdErrEqual("Invalid arguments; use --help. No API call is possible.\n");
    const measures_smoke = b.step("smoke-e2e-measures", "Test isolated retained-run measures startup without model calls");
    measures_smoke.dependOn(&measures_help.step);
    measures_smoke.dependOn(&measures_denied.step);
    test_step.dependOn(measures_smoke);
    const call_module = b.createModule(.{
        .root_source_file = b.path("e2e_call.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "unicode_normalization", .module = unicode_module }},
    });
    const call_executable = b.addExecutable(.{ .name = "sdde-e2e-call", .root_module = call_module });
    const run_call = b.addRunArtifact(call_executable);
    run_call.has_side_effects = true;
    if (b.args) |args| run_call.addArgs(args);
    b.step("e2e-call", "Run an explicitly selected captured call with diagnostic model settings").dependOn(&run_call.step);
    b.step("build-e2e-call", "Build the call diagnostic harness without API calls").dependOn(&call_executable.step);
    const call_tests = b.addRunArtifact(b.addTest(.{ .root_module = call_module }));
    call_tests.setCwd(b.path("."));
    b.step("test-e2e-call", "Test captured-call selection, binding and reporting offline").dependOn(&call_tests.step);
    const exact_value_module = b.createModule(.{
        .root_source_file = b.path("exact_value_replay.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "unicode_normalization", .module = unicode_module },
            .{ .name = "exact_value_unicode", .module = exact_value_unicode },
        },
    });
    const exact_value_executable = b.addExecutable(.{ .name = "sdde-exact-value-replay", .root_module = exact_value_module });
    const run_exact_value = b.addRunArtifact(exact_value_executable);
    run_exact_value.setCwd(b.path("."));
    run_exact_value.has_side_effects = true;
    if (b.args) |args| run_exact_value.addArgs(args);
    b.step("exact-value-replay", "Prototype exact-value recognition over retained captures offline; never send model requests").dependOn(&run_exact_value.step);
    const exact_value_tests = b.addRunArtifact(b.addTest(.{ .root_module = exact_value_module }));
    exact_value_tests.setCwd(b.path("."));
    const exact_value_test_step = b.step("test-exact-value-replay", "Test prototype recognition, independent controls and retained-capture accounting offline");
    exact_value_test_step.dependOn(&exact_value_tests.step);
    const exact_value_unicode_tests = b.addRunArtifact(b.addTest(.{ .root_module = exact_value_unicode }));
    exact_value_test_step.dependOn(&exact_value_unicode_tests.step);
    const exact_value_directory = b.addTempFiles();
    const exact_value_binary = exact_value_directory.addCopyFile(exact_value_executable.getEmittedBin(), exact_value_executable.out_filename);
    _ = exact_value_directory.addCopyFile(b.path("test/calibration/exact-value-recognition/retained.json"), "captures/retained.json");
    const exact_value_help = std.Build.Step.Run.create(b, "run standalone exact-value prototype help without development assets or credentials");
    exact_value_help.addFileArg(exact_value_binary);
    exact_value_help.addArg("--help");
    exact_value_help.setCwd(exact_value_directory.getDirectory());
    exact_value_help.clearEnvironment();
    exact_value_help.expectExitCode(0);
    exact_value_help.expectStdErrEqual("");
    const exact_value_scan = std.Build.Step.Run.create(b, "scan supplied captures with standalone exact-value prototype without source assets or credentials");
    exact_value_scan.addFileArg(exact_value_binary);
    exact_value_scan.addArgs(&.{ "--root", "captures", "--output", "report.json" });
    exact_value_scan.setCwd(exact_value_directory.getDirectory());
    exact_value_scan.clearEnvironment();
    exact_value_scan.expectExitCode(0);
    exact_value_scan.expectStdErrEqual("");
    exact_value_scan.expectStdOutEqual("Offline corpus: 3 captures, 8 measured fields; report report.json. Zero model calls.\n");
    const exact_value_smoke = b.step("smoke-exact-value-replay", "Test isolated offline exact-value prototype startup");
    exact_value_smoke.dependOn(&exact_value_help.step);
    exact_value_smoke.dependOn(&exact_value_scan.step);
    const e2e_module = b.createModule(.{
        .root_source_file = b.path("e2e.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "bounded_yaml_syntax", .module = bounded_yaml_syntax_module },
            .{ .name = "unicode_normalization", .module = unicode_module },
        },
    });
    const provenance_module = b.createModule(.{ .root_source_file = b.path("build_provenance.zig"), .target = b.graph.host, .optimize = optimize, .imports = &.{.{ .name = "unicode_normalization", .module = unicode_module }} });
    const provenance_tool = b.addExecutable(.{ .name = "capture-build-provenance", .root_module = provenance_module });
    const provenance = b.addRunArtifact(provenance_tool);
    provenance.setCwd(b.path("."));
    provenance.has_side_effects = true;
    const provenance_file = provenance.addOutputFileArg("build-provenance.json");
    // Only live E2E execution embeds the checkout identity. Offline test builds
    // must not be invalidated by changes to unrelated provenance inputs.
    e2e_module.addAnonymousImport("build_provenance", .{ .root_source_file = provenance_file });
    const compatibility_module = b.createModule(.{
        .root_source_file = b.path("provider_compatibility.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "bounded_yaml_syntax", .module = bounded_yaml_syntax_module },
            .{ .name = "unicode_normalization", .module = unicode_module },
        },
    });
    compatibility_module.addAnonymousImport("build_provenance", .{ .root_source_file = provenance_file });
    const compatibility_executable = b.addExecutable(.{ .name = "sdde-provider-compatibility", .root_module = compatibility_module });
    const run_compatibility = b.addRunArtifact(compatibility_executable);
    run_compatibility.has_side_effects = true;
    if (b.args) |args| run_compatibility.addArgs(args);
    b.step("provider-compatibility", "Manually inspect one fresh production GPT-OSS-20B exchange (explicit --live required)").dependOn(&run_compatibility.step);
    b.step("build-provider-compatibility", "Build the compatibility diagnostic without an API call").dependOn(&compatibility_executable.step);
    const compatibility_tests = b.addRunArtifact(b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("provider_compatibility.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "bounded_yaml_syntax", .module = bounded_yaml_syntax_module },
            .{ .name = "unicode_normalization", .module = unicode_module },
        },
    }) }));
    compatibility_tests.setCwd(b.path("."));
    b.step("test-provider-compatibility", "Test one-exchange limits and diagnostic reports offline").dependOn(&compatibility_tests.step);
    const baseline_module = b.createModule(.{
        .root_source_file = b.path("baseline.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "bounded_yaml_syntax", .module = bounded_yaml_syntax_module },
            .{ .name = "unicode_normalization", .module = unicode_module },
        },
    });
    baseline_module.addAnonymousImport("build_provenance", .{ .root_source_file = provenance_file });
    const baseline_executable = b.addExecutable(.{ .name = "sdde-baseline", .root_module = baseline_module });
    const run_baseline = b.addRunArtifact(baseline_executable);
    run_baseline.has_side_effects = true;
    if (b.args) |args| run_baseline.addArgs(args);
    b.step("baseline", "Prepare, acquire or score one explicit frozen development baseline").dependOn(&run_baseline.step);
    b.step("build-baseline", "Build the baseline harness without model calls").dependOn(&baseline_executable.step);
    const baseline_tests = b.addRunArtifact(b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("baseline.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "bounded_yaml_syntax", .module = bounded_yaml_syntax_module },
            .{ .name = "unicode_normalization", .module = unicode_module },
        },
    }) }));
    baseline_tests.setCwd(b.path("."));
    b.step("test-baseline", "Test baseline planning, capture and supplied assessments offline").dependOn(&baseline_tests.step);
    const baseline_directory = b.addTempFiles();
    const baseline_binary = baseline_directory.addCopyFile(offlineExecutable(b, baseline_executable).getEmittedBin(), baseline_executable.out_filename);
    const baseline_help = std.Build.Step.Run.create(b, "run baseline help without source assets or credentials");
    baseline_help.addFileArg(baseline_binary);
    baseline_help.addArg("--help");
    baseline_help.setCwd(baseline_directory.getDirectory());
    baseline_help.clearEnvironment();
    baseline_help.expectExitCode(0);
    const baseline_denied = std.Build.Step.Run.create(b, "reject baseline dispatch without explicit freeze and live opt-in");
    baseline_denied.addFileArg(baseline_binary);
    baseline_denied.setCwd(baseline_directory.getDirectory());
    baseline_denied.clearEnvironment();
    baseline_denied.expectExitCode(1);
    baseline_denied.expectStdErrEqual("Select explicit baseline prepare, acquire --live, or score inputs; use --help. No API call made.\n");
    const baseline_smoke = b.step("smoke-baseline", "Test isolated native baseline startup without model calls");
    baseline_smoke.dependOn(&baseline_help.step);
    baseline_smoke.dependOn(&baseline_denied.step);
    baseline_smoke.dependOn(&baseline_executable.step);
    const all_tests_module = b.createModule(.{
        .root_source_file = b.path("tests.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "bounded_yaml_syntax", .module = bounded_yaml_syntax_module },
            .{ .name = "unicode_normalization", .module = unicode_module },
            .{ .name = "exact_value_unicode", .module = exact_value_unicode },
        },
    });
    const all_tests = b.addRunArtifact(b.addTest(.{ .name = "repository-tests", .root_module = all_tests_module }));
    all_tests.setCwd(b.path("."));
    test_step.dependOn(&all_tests.step);
    const integration_module = b.createModule(.{
        .root_source_file = b.path("integration.zig"),
        .target = target,
        .optimize = .ReleaseSafe,
        .imports = &.{
            .{ .name = "bounded_yaml_syntax", .module = bounded_yaml_syntax_module },
            .{ .name = "unicode_normalization", .module = unicode_module },
            .{ .name = "exact_value_unicode", .module = exact_value_unicode },
        },
    });
    // Imported engine modules retain their own tests in the repository suite.
    const integration_tests = b.addTest(.{ .root_module = integration_module, .filters = &.{ "test.integration.", "test.harness.integration.tests." } });
    const run_integration_tests = b.addRunArtifact(integration_tests);
    run_integration_tests.setCwd(b.path("."));
    const exact_value_admission_tests = b.addRunArtifact(b.addTest(.{
        .root_module = integration_module,
        .filters = &.{"test.integration.exact_value.production_admission"},
    }));
    exact_value_admission_tests.setCwd(b.path("."));
    b.step("test-exact-value-admission", "Replay retained exact-value failures through production admission offline").dependOn(&exact_value_admission_tests.step);
    const launcher_tests = b.addSystemCommand(&.{"sh"});
    launcher_tests.addFileArg(b.path("test/harness/integration/launcher_test.sh"));
    launcher_tests.addFileArg(b.path("scripts/e2e-spec.sh"));
    launcher_tests.addArg("e2e-spec");
    const plan_launcher_tests = b.addSystemCommand(&.{"sh"});
    plan_launcher_tests.addFileArg(b.path("test/harness/integration/launcher_test.sh"));
    plan_launcher_tests.addFileArg(b.path("scripts/e2e-plan.sh"));
    plan_launcher_tests.addArg("e2e-plan");
    const integration_script_tests = b.addSystemCommand(&.{"sh"});
    integration_script_tests.addFileArg(b.path("test/harness/integration/integration_script_test.sh"));
    integration_script_tests.addFileArg(b.path("scripts/test-integration.sh"));
    const integration_step = b.step("test-integration", "Run offline workflow, harness and launcher integration tests");
    integration_step.dependOn(&run_integration_tests.step);
    integration_step.dependOn(&launcher_tests.step);
    integration_step.dependOn(&plan_launcher_tests.step);
    integration_step.dependOn(&integration_script_tests.step);
    const compatibility_launcher_tests = b.addSystemCommand(&.{"sh"});
    compatibility_launcher_tests.addFileArg(b.path("test/harness/integration/compatibility_launcher_test.sh"));
    compatibility_launcher_tests.addFileArg(b.path("scripts/provider-compatibility.sh"));
    integration_step.dependOn(&compatibility_launcher_tests.step);
    b.step("test-provider-compatibility-launcher", "Test compatibility launcher arguments and credentials offline").dependOn(&compatibility_launcher_tests.step);
    const baseline_launcher_tests = b.addSystemCommand(&.{"sh"});
    baseline_launcher_tests.addFileArg(b.path("test/harness/integration/baseline_launcher_test.sh"));
    baseline_launcher_tests.addFileArg(b.path("scripts/baseline.sh"));
    integration_step.dependOn(&baseline_launcher_tests.step);
    b.step("test-baseline-launcher", "Test baseline offline modes and live credential forwarding").dependOn(&baseline_launcher_tests.step);
    const call_launcher_tests = b.addSystemCommand(&.{"sh"});
    call_launcher_tests.addFileArg(b.path("test/harness/integration/call_launcher_test.sh"));
    call_launcher_tests.addFileArg(b.path("scripts/e2e-call.sh"));
    integration_step.dependOn(&call_launcher_tests.step);
    b.step("test-e2e-call-launcher", "Test call launcher arguments and environment offline").dependOn(&call_launcher_tests.step);

    const e2e_executable = b.addExecutable(.{ .name = "sdde-e2e-spec", .root_module = e2e_module });
    const run_e2e = b.addRunArtifact(e2e_executable);
    run_e2e.has_side_effects = true;
    if (b.args) |args| run_e2e.addArgs(args);
    b.step("e2e-spec", "Manually generate one selected case and capture it for adjudication").dependOn(&run_e2e.step);
    b.step("build-e2e-harness", "Build the live E2E harness without an API call").dependOn(&e2e_executable.step);
    const e2e_directory = b.addTempFiles();
    const e2e_offline = offlineExecutable(b, e2e_executable);
    const e2e_binary = e2e_directory.addCopyFile(e2e_offline.getEmittedBin(), e2e_offline.out_filename);
    const e2e_help = std.Build.Step.Run.create(b, "run standalone E2E help without development assets or credentials");
    e2e_help.addFileArg(e2e_binary);
    e2e_help.addArg("--help");
    e2e_help.setCwd(e2e_directory.getDirectory());
    e2e_help.clearEnvironment();
    e2e_help.expectExitCode(0);
    e2e_help.expectStdErrEqual("");
    const e2e_denied = std.Build.Step.Run.create(b, "reject standalone E2E invocation without explicit case selection");
    e2e_denied.addFileArg(e2e_binary);
    e2e_denied.setCwd(e2e_directory.getDirectory());
    e2e_denied.clearEnvironment();
    e2e_denied.expectExitCode(1);
    e2e_denied.expectStdOutEqual("");
    e2e_denied.expectStdErrEqual("Select exactly one E2E case with --case; use --help.\n");
    const e2e_smoke = b.step("smoke-e2e-harness", "Test standalone E2E startup without API calls");
    e2e_smoke.dependOn(&e2e_executable.step);
    e2e_smoke.dependOn(&e2e_help.step);
    e2e_smoke.dependOn(&e2e_denied.step);
    const e2e_extra_case = std.Build.Step.Run.create(b, "reject standalone E2E invocation with multiple cases");
    e2e_extra_case.addFileArg(e2e_binary);
    e2e_extra_case.addArgs(&.{ "--case", "one.json", "--case", "two.json" });
    e2e_extra_case.setCwd(e2e_directory.getDirectory());
    e2e_extra_case.clearEnvironment();
    e2e_extra_case.expectExitCode(1);
    e2e_extra_case.expectStdOutEqual("");
    e2e_extra_case.expectStdErrEqual("Select exactly one E2E case with --case; use --help.\n");
    e2e_smoke.dependOn(&e2e_extra_case.step);
    test_step.dependOn(e2e_smoke);

    // The Plan E2E command shares the Spec one's harness modules and is as manual: no automated step depends on it.
    const e2e_plan_module = b.createModule(.{
        .root_source_file = b.path("e2e_plan.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "bounded_yaml_syntax", .module = bounded_yaml_syntax_module },
            .{ .name = "unicode_normalization", .module = unicode_module },
        },
    });
    e2e_plan_module.addAnonymousImport("build_provenance", .{ .root_source_file = provenance_file });
    const e2e_plan_executable = b.addExecutable(.{ .name = "sdde-e2e-plan", .root_module = e2e_plan_module });
    const run_e2e_plan = b.addRunArtifact(e2e_plan_executable);
    run_e2e_plan.has_side_effects = true;
    if (b.args) |args| run_e2e_plan.addArgs(args);
    b.step("e2e-plan", "Manually plan one selected case's published specification and capture the plan").dependOn(&run_e2e_plan.step);
    b.step("build-e2e-plan-harness", "Build the live Plan E2E harness without an API call").dependOn(&e2e_plan_executable.step);
    const e2e_plan_offline = offlineExecutable(b, e2e_plan_executable);
    const e2e_plan_binary = e2e_directory.addCopyFile(e2e_plan_offline.getEmittedBin(), e2e_plan_offline.out_filename);
    const e2e_plan_help = std.Build.Step.Run.create(b, "run standalone Plan E2E help without development assets or credentials");
    e2e_plan_help.addFileArg(e2e_plan_binary);
    e2e_plan_help.addArg("--help");
    e2e_plan_help.setCwd(e2e_directory.getDirectory());
    e2e_plan_help.clearEnvironment();
    e2e_plan_help.expectExitCode(0);
    e2e_plan_help.expectStdErrEqual("");
    const e2e_plan_denied = std.Build.Step.Run.create(b, "reject standalone Plan E2E invocation without explicit case selection");
    e2e_plan_denied.addFileArg(e2e_plan_binary);
    e2e_plan_denied.setCwd(e2e_directory.getDirectory());
    e2e_plan_denied.clearEnvironment();
    e2e_plan_denied.expectExitCode(1);
    e2e_plan_denied.expectStdOutEqual("");
    e2e_plan_denied.expectStdErrEqual("Select exactly one E2E case with --case; use --help.\n");
    const e2e_plan_smoke = b.step("smoke-e2e-plan-harness", "Test standalone Plan E2E startup without API calls");
    e2e_plan_smoke.dependOn(&e2e_plan_executable.step);
    e2e_plan_smoke.dependOn(&e2e_plan_help.step);
    e2e_plan_smoke.dependOn(&e2e_plan_denied.step);
    test_step.dependOn(e2e_plan_smoke);
    const compatibility_directory = b.addTempFiles();
    const compatibility_offline = offlineExecutable(b, compatibility_executable);
    const compatibility_binary = compatibility_directory.addCopyFile(compatibility_offline.getEmittedBin(), compatibility_offline.out_filename);
    const compatibility_help = std.Build.Step.Run.create(b, "run standalone compatibility help without assets or credentials");
    compatibility_help.addFileArg(compatibility_binary);
    compatibility_help.addArg("--help");
    compatibility_help.setCwd(compatibility_directory.getDirectory());
    compatibility_help.clearEnvironment();
    compatibility_help.expectExitCode(0);
    compatibility_help.expectStdErrEqual("");
    const compatibility_denied = std.Build.Step.Run.create(b, "reject compatibility without explicit case and live opt-in");
    compatibility_denied.addFileArg(compatibility_binary);
    compatibility_denied.addArgs(&.{ "--case", "case.json" });
    compatibility_denied.setCwd(compatibility_directory.getDirectory());
    compatibility_denied.clearEnvironment();
    compatibility_denied.expectExitCode(1);
    compatibility_denied.expectStdOutEqual("");
    compatibility_denied.expectStdErrEqual("Select one explicit --case <path> --live; use --help. No API call made.\n");
    const compatibility_smoke = b.step("smoke-provider-compatibility", "Test standalone compatibility startup without model connections");
    compatibility_smoke.dependOn(&compatibility_executable.step);
    compatibility_smoke.dependOn(&compatibility_help.step);
    compatibility_smoke.dependOn(&compatibility_denied.step);
    test_step.dependOn(compatibility_smoke);
    const call_directory = b.addTempFiles();
    const call_offline = offlineExecutable(b, call_executable);
    const call_binary = call_directory.addCopyFile(call_offline.getEmittedBin(), call_offline.out_filename);
    const call_help = std.Build.Step.Run.create(b, "run standalone call diagnostic help without credentials");
    call_help.addFileArg(call_binary);
    call_help.addArg("--help");
    call_help.setCwd(call_directory.getDirectory());
    call_help.clearEnvironment();
    call_help.expectExitCode(0);
    call_help.expectStdErrEqual("");
    const call_denied = std.Build.Step.Run.create(b, "reject call diagnostics without explicit capture and model settings");
    call_denied.addFileArg(call_binary);
    call_denied.setCwd(call_directory.getDirectory());
    call_denied.clearEnvironment();
    call_denied.expectExitCode(1);
    call_denied.expectStdOutEqual("");
    call_denied.expectStdErrEqual("Invalid arguments; use --help. No API call made.\n");
    const call_smoke = b.step("smoke-e2e-call", "Test standalone call diagnostic startup without API calls");
    call_smoke.dependOn(&call_executable.step);
    call_smoke.dependOn(&call_help.step);
    call_smoke.dependOn(&call_denied.step);
    test_step.dependOn(call_smoke);
    const evaluator_directory = b.addTempFiles();
    const evaluator_offline = offlineExecutable(b, evaluator_exe);
    const evaluator_binary = evaluator_directory.addCopyFile(evaluator_offline.getEmittedBin(), evaluator_offline.out_filename);
    const evaluator_help = std.Build.Step.Run.create(b, "run standalone evaluator help without development assets or credentials");
    evaluator_help.addFileArg(evaluator_binary);
    evaluator_help.addArg("--help");
    evaluator_help.setCwd(evaluator_directory.getDirectory());
    evaluator_help.clearEnvironment();
    evaluator_help.expectExitCode(0);
    evaluator_help.expectStdErrEqual("");
    const evaluator_denied = std.Build.Step.Run.create(b, "reject standalone evaluator invocation without live opt-in");
    evaluator_denied.addFileArg(evaluator_binary);
    evaluator_denied.setCwd(evaluator_directory.getDirectory());
    evaluator_denied.clearEnvironment();
    evaluator_denied.expectExitCode(1);
    evaluator_denied.expectStdOutEqual("");
    evaluator_denied.expectStdErrEqual("Invalid arguments; use --help. No API call made.\n");
    const evaluator_smoke = b.step("smoke-rubric-evaluator", "Test standalone evaluator startup without API calls");
    evaluator_smoke.dependOn(&evaluator_exe.step);
    evaluator_smoke.dependOn(&evaluator_help.step);
    evaluator_smoke.dependOn(&evaluator_denied.step);
    _ = evaluator_directory.add("judge.json", "{\"schema\":\"evaluation-config/v2\",\"reasoning_effort\":\"low\",\"temperature\":0.1,\"timeout_ms\":1000,\"retry_limit\":0,\"retry_delay_ms\":0,\"total_token_budget\":100,\"max_output_tokens\":16384}");
    for ([_]struct { name: []const u8, provider: []const u8 = "openai", region: ?[]const u8 = null, family: ?[]const u8 = null, model: ?[]const u8, key: ?[]const u8, key_name: []const u8 = "TEST_OPENAI_API_KEY", expected: []const u8 }{
        .{ .name = "reject missing test evaluation model", .provider = "bedrock", .region = null, .model = null, .key_name = "TEST_AWS_BEARER_TOKEN_BEDROCK", .key = null, .expected = "Invalid TEST_EVALUATION_PROVIDER, TEST_EVALUATION_MODEL, TEST_EVALUATION_REGION or TEST_EVALUATION_FAMILY. No API call made.\n" },
        .{ .name = "reject production credential as Bedrock evaluator fallback", .provider = "bedrock", .region = "ap-southeast-2", .family = "gpt-oss", .model = "openai.gpt-oss-20b-1:0", .key_name = "TEST_AWS_BEARER_TOKEN_BEDROCK", .key = null, .expected = "TEST_AWS_BEARER_TOKEN_BEDROCK is missing. No API call made.\n" },
        .{ .name = "accept current Bedrock GPT-OSS-20B selection then reject unavailable input before any API call", .provider = "bedrock", .region = "ap-southeast-2", .family = "gpt-oss", .model = "openai.gpt-oss-20b-1:0", .key_name = "TEST_AWS_BEARER_TOKEN_BEDROCK", .key = "test-only-credential", .expected = "Invalid or unavailable case, rubric, source or specification. No API call made.\n" },
        .{ .name = "reject current Bedrock evaluator without an explicit region", .provider = "bedrock", .region = null, .model = "openai.gpt-oss-20b-1:0", .key_name = "TEST_AWS_BEARER_TOKEN_BEDROCK", .key = null, .expected = "Invalid TEST_EVALUATION_PROVIDER, TEST_EVALUATION_MODEL, TEST_EVALUATION_REGION or TEST_EVALUATION_FAMILY. No API call made.\n" },
        .{ .name = "reject invalid Bedrock evaluator credential", .provider = "bedrock", .region = "ap-southeast-2", .family = "gpt-oss", .model = "openai.gpt-oss-20b-1:0", .key_name = "TEST_AWS_BEARER_TOKEN_BEDROCK", .key = "invalid key", .expected = "TEST_AWS_BEARER_TOKEN_BEDROCK is invalid. No API call made.\n" },
        .{ .name = "reject superseded Haiku evaluation before credentials", .provider = "bedrock", .region = "ap-southeast-2", .family = "claude", .model = "au.anthropic.claude-haiku-5-5", .key_name = "TEST_AWS_BEARER_TOKEN_BEDROCK", .key = null, .expected = "Live judge model rejected by the test cost policy. Explicitly select TEST_EVALUATION_PROVIDER=bedrock, TEST_EVALUATION_MODEL=openai.gpt-oss-20b-1:0, TEST_EVALUATION_REGION=ap-southeast-2 and TEST_EVALUATION_FAMILY=gpt-oss. No API call made.\n" },
        .{ .name = "reject unknown Bedrock evaluation model before credentials", .provider = "bedrock", .region = "ap-southeast-2", .family = "converse", .model = "unregistered-model", .key_name = "TEST_AWS_BEARER_TOKEN_BEDROCK", .key = null, .expected = "Live judge model rejected by the test cost policy. Explicitly select TEST_EVALUATION_PROVIDER=bedrock, TEST_EVALUATION_MODEL=openai.gpt-oss-20b-1:0, TEST_EVALUATION_REGION=ap-southeast-2 and TEST_EVALUATION_FAMILY=gpt-oss. No API call made.\n" },
        .{ .name = "reject Bedrock Luna evaluation before invalid credentials", .provider = "bedrock", .region = "ap-southeast-2", .family = "luna", .model = "global.openai.gpt-6-luna", .key_name = "TEST_AWS_BEARER_TOKEN_BEDROCK", .key = "invalid key", .expected = "Live judge model rejected by the test cost policy. Explicitly select TEST_EVALUATION_PROVIDER=bedrock, TEST_EVALUATION_MODEL=openai.gpt-oss-20b-1:0, TEST_EVALUATION_REGION=ap-southeast-2 and TEST_EVALUATION_FAMILY=gpt-oss. No API call made.\n" },
        .{ .name = "reject Sonnet evaluation before credentials", .provider = "bedrock", .region = "ap-southeast-2", .family = "claude", .model = "au.anthropic.claude-sonnet-5-5", .key_name = "TEST_AWS_BEARER_TOKEN_BEDROCK", .key = null, .expected = "Live judge model rejected by the test cost policy. Explicitly select TEST_EVALUATION_PROVIDER=bedrock, TEST_EVALUATION_MODEL=openai.gpt-oss-20b-1:0, TEST_EVALUATION_REGION=ap-southeast-2 and TEST_EVALUATION_FAMILY=gpt-oss. No API call made.\n" },
        .{ .name = "reject Sol evaluation before missing credentials", .provider = "openai", .region = null, .model = "gpt-6-sol", .key_name = "TEST_OPENAI_API_KEY", .key = null, .expected = "Live judge model rejected by the test cost policy. Explicitly select TEST_EVALUATION_PROVIDER=bedrock, TEST_EVALUATION_MODEL=openai.gpt-oss-20b-1:0, TEST_EVALUATION_REGION=ap-southeast-2 and TEST_EVALUATION_FAMILY=gpt-oss. No API call made.\n" },
        .{ .name = "reject Sol evaluation before invalid credentials", .provider = "openai", .region = null, .model = "gpt-6.1-sol", .key_name = "TEST_OPENAI_API_KEY", .key = "invalid key", .expected = "Live judge model rejected by the test cost policy. Explicitly select TEST_EVALUATION_PROVIDER=bedrock, TEST_EVALUATION_MODEL=openai.gpt-oss-20b-1:0, TEST_EVALUATION_REGION=ap-southeast-2 and TEST_EVALUATION_FAMILY=gpt-oss. No API call made.\n" },
        .{ .name = "reject direct OpenAI Luna evaluation before credentials", .provider = "openai", .region = null, .model = "gpt-6-luna", .key_name = "TEST_OPENAI_API_KEY", .key = null, .expected = "Live judge model rejected by the test cost policy. Explicitly select TEST_EVALUATION_PROVIDER=bedrock, TEST_EVALUATION_MODEL=openai.gpt-oss-20b-1:0, TEST_EVALUATION_REGION=ap-southeast-2 and TEST_EVALUATION_FAMILY=gpt-oss. No API call made.\n" },
    }) |fixture| {
        const check = std.Build.Step.Run.create(b, fixture.name);
        check.addFileArg(evaluator_binary);
        check.addArgs(&.{ "--case", "missing-case.json", "--spec", "missing-spec.md", "--config", "judge.json", "--output", "missing-output", "--live" });
        check.setCwd(evaluator_directory.getDirectory());
        check.clearEnvironment();
        check.setEnvironmentVariable("OPENAI_API_KEY", "unused-production-credential");
        check.setEnvironmentVariable("AWS_BEARER_TOKEN_BEDROCK", "unused-production-credential");
        check.setEnvironmentVariable("TEST_EVALUATION_PROVIDER", fixture.provider);
        if (fixture.region) |region| check.setEnvironmentVariable("TEST_EVALUATION_REGION", region);
        if (fixture.family) |family| check.setEnvironmentVariable("TEST_EVALUATION_FAMILY", family);
        if (fixture.model) |model| check.setEnvironmentVariable("TEST_EVALUATION_MODEL", model);
        if (fixture.key) |key| check.setEnvironmentVariable(fixture.key_name, key);
        check.expectExitCode(1);
        check.expectStdOutEqual("");
        check.expectStdErrEqual(fixture.expected);
        evaluator_smoke.dependOn(&check.step);
    }
    test_step.dependOn(evaluator_smoke);
    test_step.dependOn(&run_executable_tests.step);
    test_step.dependOn(&run_yaml_safety_tests.step);
    const unicode_tests = b.addTest(.{ .root_module = unicode_module });
    const run_unicode_tests = b.addRunArtifact(unicode_tests);
    test_step.dependOn(&run_unicode_tests.step);
    test_step.dependOn(&exact_value_unicode_tests.step);
    test_step.dependOn(exact_value_smoke);

    const result_schema_tests = b.addTest(.{
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/model_result_schema_test.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    const result_schema_step = b.step("test-model-result-schema", "Test the closed model result-schema boundary");
    result_schema_step.dependOn(&b.addRunArtifact(result_schema_tests).step);

    const specification_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/specification_contract_test.zig"),
        .target = target,
        .optimize = optimize,
    }) });
    b.step("test-specification-contract", "Test the closed specification content and editable-view shapes").dependOn(&b.addRunArtifact(specification_tests).step);

    const authority_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/required_authority_test.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{ .{ .name = "bounded_yaml_syntax", .module = bounded_yaml_syntax_module }, .{ .name = "unicode_normalization", .module = unicode_module } },
    }) });
    b.step("test-required-authority", "Test shared required authority, ownership routing and YAML routing of rejected results").dependOn(&b.addRunArtifact(authority_tests).step);

    const request_preparation_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/model_request_preparation_test.zig"),
        .target = target,
        .optimize = optimize,
    }) });
    const request_preparation_step = b.step("test-model-request-preparation", "Test provider-neutral request construction and binding validation");
    request_preparation_step.dependOn(&b.addRunArtifact(request_preparation_tests).step);

    const request_workflow_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/model_request_workflow_test.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{ .{ .name = "bounded_yaml_syntax", .module = bounded_yaml_syntax_module }, .{ .name = "unicode_normalization", .module = unicode_module } },
    }) });
    b.step("test-model-request-workflow", "Test native YAML model requests, inference, response handling and accounting").dependOn(&b.addRunArtifact(request_workflow_tests).step);

    const attempt_accounting_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/model_attempt_accounting_test.zig"),
        .target = target,
        .optimize = optimize,
    }) });
    b.step("test-model-attempt-accounting", "Test model attempt classification and immutable accounting transitions").dependOn(&b.addRunArtifact(attempt_accounting_tests).step);

    const repair_retry_tests = b.addRunArtifact(b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/workflow_repair_retry_test.zig"),
        .target = target,
        .optimize = optimize,
    }) }));
    b.step("test-workflow-repair-retry", "Test validated repair progress and bounded recurrence").dependOn(&repair_retry_tests.step);

    const invocation_validation_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/provider_invocation_validation_test.zig"),
        .target = target,
        .optimize = optimize,
    }) });
    const invocation_validation_step = b.step("test-provider-invocation-validation", "Test provider response association and candidate eligibility");
    invocation_validation_step.dependOn(&b.addRunArtifact(invocation_validation_tests).step);

    const model_envelope_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/model_envelope_test.zig"),
        .target = target,
        .optimize = optimize,
    }) });
    const model_envelope_step = b.step("test-model-envelope", "Test strict model result decoding and retained invocation association");
    model_envelope_step.dependOn(&b.addRunArtifact(model_envelope_tests).step);

    const payload_schema_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/model_payload_schema_test.zig"),
        .target = target,
        .optimize = optimize,
    }) });
    const payload_schema_step = b.step("test-model-payload-schema", "Test bound model-result schema validation");
    payload_schema_step.dependOn(&b.addRunArtifact(payload_schema_tests).step);

    const invoke_model_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/invoke_model_test.zig"),
        .target = target,
        .optimize = optimize,
    }) });
    const invoke_model_step = b.step("test-invoke-model", "Test single-call provider invocation and outcome propagation");
    invoke_model_step.dependOn(&b.addRunArtifact(invoke_model_tests).step);

    const provider_conformance_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/provider_conformance_test.zig"),
        .target = target,
        .optimize = optimize,
    }) });
    b.step("test-provider-conformance", "Test shared fake and production Bedrock contracts without AWS calls").dependOn(&b.addRunArtifact(provider_conformance_tests).step);

    const native_http_tests = b.addRunArtifact(b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/adapters/provider/native_model_http.zig"),
        .target = target,
        .optimize = optimize,
    }) }));
    b.step("test-no-live-model-calls", "Prove native model connections are disabled in test executables").dependOn(&native_http_tests.step);
    const isolation_fixture = b.addTempFiles();
    const isolation_build = isolation_fixture.addCopyFile(b.path("test/build/live_step_isolation.zig"), "build.zig");
    _ = isolation_fixture.addCopyFile(b.path("build/live_step_isolation.zig"), "live_step_isolation.zig");
    const isolation_tests = b.addSystemCommand(&.{ b.graph.zig_exe, "build", "--build-file" });
    isolation_tests.addFileArg(isolation_build);
    isolation_tests.addArgs(&.{ "test", "--cache-dir" });
    isolation_tests.addArg(b.cache_root.path orelse ".zig-cache");
    b.step("test-build-isolation", "Reject direct and transitive live harness dependencies from automated steps").dependOn(&isolation_tests.step);
    test_step.dependOn(&isolation_tests.step);

    const registration_fixture = b.addTempFiles();
    const registration_build = registration_fixture.addCopyFile(b.path("test/build/test_registration.zig"), "build.zig");
    _ = registration_fixture.addCopyFile(b.path("build/test_registration.zig"), "test_registration.zig");
    const registration_tests = b.addSystemCommand(&.{ b.graph.zig_exe, "build", "--build-file" });
    registration_tests.addFileArg(registration_build);
    registration_tests.addArgs(&.{ "test", "--cache-dir" });
    registration_tests.addArg(b.cache_root.path orelse ".zig-cache");
    b.step("test-build-registration", "Reject extra or missing full-suite test executions").dependOn(&registration_tests.step);
    test_step.dependOn(&registration_tests.step);

    const test_run_key_tool = b.addExecutable(.{ .name = "test-run-key", .root_module = b.createModule(.{
        .root_source_file = b.path("build_test_run_key.zig"),
        .target = b.graph.host,
        .optimize = .ReleaseSafe,
        .imports = &.{.{ .name = "unicode_normalization", .module = unicode_module }},
    }) });
    const reuse_tests = b.addSystemCommand(&.{"sh"});
    reuse_tests.addFileArg(b.path("test/build/test_run_reuse.sh"));
    reuse_tests.addArg(b.graph.zig_exe);
    reuse_tests.addFileArg(b.path("test/build/test_run_reuse.zig"));
    reuse_tests.addFileArg(b.path("test/build/test_run_reuse_counted.zig"));
    reuse_tests.addFileArg(b.path("build/test_run_reuse.zig"));
    reuse_tests.addArtifactArg(test_run_key_tool);
    b.step("test-build-reuse", "Prove test runs are fresh by default and opt-in reuse reruns on any input change and never in verify").dependOn(&reuse_tests.step);
    test_step.dependOn(&reuse_tests.step);

    const untraced_allocator_tests = b.addRunArtifact(b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/test_fixtures/untraced_allocator.zig"),
        .target = target,
        .optimize = optimize,
    }) }));
    b.step("test-untraced-allocator", "Test leak-checked untraced test allocation and its allocation-failure sweep").dependOn(&untraced_allocator_tests.step);

    const reference_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/reference_preflight_test.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "unicode_normalization", .module = unicode_module }},
    }) });
    const reference_step = b.step("test-reference-preflight", "Test Specify arguments and reference selector contracts");
    reference_step.dependOn(&b.addRunArtifact(reference_tests).step);
    reference_step.dependOn(&run_unicode_tests.step);

    const ingestion_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/reference_ingestion_test.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "unicode_normalization", .module = unicode_module }},
    }) });
    const ingestion_step = b.step("test-reference-ingestion", "Test read-only Markdown reference evidence");
    ingestion_step.dependOn(&b.addRunArtifact(ingestion_tests).step);

    const principle_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/principle_registry_test.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "unicode_normalization", .module = unicode_module }},
    }) });
    b.step("test-principle-registry", "Test canonical principle capture and configured selection").dependOn(&b.addRunArtifact(principle_tests).step);

    const evidence_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/reference_evidence_test.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "unicode_normalization", .module = unicode_module }},
    }) });
    const evidence_step = b.step("test-reference-evidence", "Test reference identities chunks and citation boundaries");
    evidence_step.dependOn(&b.addRunArtifact(evidence_tests).step);

    const extraction_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/reference_extraction_test.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "unicode_normalization", .module = unicode_module }},
    }) });
    const extraction_step = b.step("test-reference-extraction", "Test closed reference claim candidates and complete chunk accounting");
    extraction_step.dependOn(&b.addRunArtifact(extraction_tests).step);

    const reconciliation_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/reference_reconciliation_test.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "unicode_normalization", .module = unicode_module }},
    }) });
    const reconciliation_step = b.step("test-reference-reconciliation", "Test hierarchical reference reconciliation and blocking conflicts");
    reconciliation_step.dependOn(&b.addRunArtifact(reconciliation_tests).step);

    const reference_model_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/reference_model_input_test.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "unicode_normalization", .module = unicode_module }},
    }) });
    b.step("test-reference-model-input", "Test engine-owned reference model packets and exact response membership").dependOn(&b.addRunArtifact(reference_model_tests).step);

    const specification_generation_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/specification_generation_test.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "unicode_normalization", .module = unicode_module }},
    }) });
    b.step("test-specification-generation", "Test reference-grounded specification units and engine-owned IDs").dependOn(&b.addRunArtifact(specification_generation_tests).step);

    const candidate_json_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/model_candidate_json_test.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "unicode_normalization", .module = unicode_module }},
    }) });
    b.step("test-model-candidate-json", "Test compact model wire contracts against independent schema cases").dependOn(&b.addRunArtifact(candidate_json_tests).step);

    const model_logging_step = b.step("test-model-logging", "Test complete model exchange capture and credential redaction");
    for ([_][]const u8{
        "src/model_log_redaction_test.zig",
        "src/model_exchange_capture_test.zig",
        "src/request_debugger_test.zig",
        "src/feature_log_layout_test.zig",
    }) |source| {
        const tests = b.addTest(.{ .root_module = b.createModule(.{
            .root_source_file = b.path(source),
            .target = target,
            .optimize = optimize,
            .imports = &.{.{ .name = "unicode_normalization", .module = unicode_module }},
        }) });
        model_logging_step.dependOn(&b.addRunArtifact(tests).step);
    }

    const structured_token_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/structured_token_test.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "unicode_normalization", .module = unicode_module }},
    }) });
    const structured_token_step = b.step("test-structured-tokens", "Test exact-value extraction classification and claim accounting");
    structured_token_step.dependOn(&b.addRunArtifact(structured_token_tests).step);

    const path_token_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/path_token_test.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "unicode_normalization", .module = unicode_module }},
    }) });
    const path_token_step = b.step("test-path-tokens", "Test shared naming-policy compilation and inert path-token detection");
    path_token_step.dependOn(&b.addRunArtifact(path_token_tests).step);

    const typed_text_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/typed_text_test.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "unicode_normalization", .module = unicode_module }},
    }) });
    const typed_text_step = b.step("test-typed-text", "Test source-backed display literals and shared extraction text validation");
    typed_text_step.dependOn(&b.addRunArtifact(typed_text_tests).step);

    const feature_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/feature_directory_test.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "unicode_normalization", .module = unicode_module }},
    }) });
    const feature_step = b.step("test-feature-directory", "Test explicit config-root-relative feature directories");
    feature_step.dependOn(&b.addRunArtifact(feature_tests).step);
    feature_step.dependOn(&run_unicode_tests.step);

    const clarification_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/clarification_inputs_test.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "unicode_normalization", .module = unicode_module }},
    }) });
    const clarification_step = b.step("test-clarification-inputs", "Test fixed artifact paths and read-only clarification inputs");
    clarification_step.dependOn(&b.addRunArtifact(clarification_tests).step);

    const graph_step = b.step("test-workflow-graph", "Test workflow compilation, graph bounds and runner execution");
    const operation_registry_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/workflow_operation_registry_test.zig"),
        .target = target,
        .optimize = optimize,
    }) });
    b.step("test-workflow-operation-registry", "Test current operation registry schemas, bindings and authority").dependOn(&b.addRunArtifact(operation_registry_tests).step);
    for ([_][]const u8{ "src/workflow_definition_test.zig", "src/workflow_registry_test.zig", "src/workflow_json_composition_test.zig", "src/operation_variant_test.zig" }) |source| {
        const graph_tests = b.addTest(.{ .root_module = b.createModule(.{
            .root_source_file = b.path(source),
            .target = target,
            .optimize = optimize,
            .imports = &.{.{ .name = "bounded_yaml_syntax", .module = bounded_yaml_syntax_module }},
        }) });
        graph_step.dependOn(&b.addRunArtifact(graph_tests).step);
    }

    const atomic_execution_step = b.step("test-atomic-execution", "Test execution isolation, provider lifecycle, authorization and logging cleanup");
    const envelope_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/pipeline_data_test.zig"),
        .target = target,
        .optimize = optimize,
    }) });
    b.step("test-pipeline-envelope", "Test pipeline value ownership and origin metadata").dependOn(&b.addRunArtifact(envelope_tests).step);
    for ([_][]const u8{
        "src/provider_operation_lifecycle_test.zig",
        "src/provider_authorization_test.zig",
        "src/feature_log_runtime_test.zig",
        "src/workflow_execution_test.zig",
        "src/workflow_token_accounting_test.zig",
    }) |source| {
        const tests = b.addTest(.{ .root_module = b.createModule(.{
            .root_source_file = b.path(source),
            .target = target,
            .optimize = optimize,
        }) });
        const run_tests = b.addRunArtifact(tests);
        atomic_execution_step.dependOn(&run_tests.step);
        if (std.mem.eql(u8, source, "src/feature_log_runtime_test.zig"))
            b.step("test-feature-log-runtime", "Test feature log serialization, rotation and failures").dependOn(&run_tests.step);
        if (std.mem.eql(u8, source, "src/workflow_execution_test.zig")) graph_step.dependOn(&run_tests.step);
    }

    const smoke_command = packaging_smoke.add(b, offlineExecutable(b, executable));
    const smoke_step = b.step("smoke", "Test the packaged executable in a clean directory");
    smoke_step.dependOn(baseline_smoke);
    smoke_step.dependOn(&smoke_command.step);
    smoke_step.dependOn(&executable.step);
    const network_probe = b.addExecutable(.{ .name = "model-network-probe", .root_module = b.createModule(.{
        .root_source_file = b.path("test/packaging/model_network_probe.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "native_model_http", .module = b.createModule(.{
            .root_source_file = b.path("src/adapters/provider/native_model_http.zig"),
            .target = target,
            .optimize = optimize,
        }) }},
    }) });
    const run_network_probe = b.addRunArtifact(offlineExecutable(b, network_probe));
    run_network_probe.clearEnvironment();
    run_network_probe.expectExitCode(0);
    b.step("smoke-no-live-model-calls", "Prove ordinary automated subprocesses cannot open model connections").dependOn(&run_network_probe.step);
    smoke_step.dependOn(&run_network_probe.step);

    const lint_command = b.addSystemCommand(&.{
        b.graph.zig_exe,
        "fmt",
        "--check",
        "--ast-check",
    });
    lint_command.setName("lint Zig source");
    lint_command.addFileArg(b.path("build.zig"));
    lint_command.addFileArg(b.path("build.zig.zon"));
    lint_command.addFileArg(b.path("build_provenance.zig"));
    lint_command.addFileArg(b.path("build_test_run_key.zig"));
    lint_command.addFileArg(b.path("code_heuristics.zig"));
    lint_command.addFileArg(b.path("harness.zig"));
    lint_command.addFileArg(b.path("adjudicate.zig"));
    lint_command.addFileArg(b.path("adjudicate_plan.zig"));
    lint_command.addFileArg(b.path("e2e_measures.zig"));
    lint_command.addFileArg(b.path("e2e.zig"));
    lint_command.addFileArg(b.path("e2e_plan.zig"));
    lint_command.addFileArg(b.path("e2e_call.zig"));
    lint_command.addFileArg(b.path("exact_value_replay.zig"));
    lint_command.addFileArg(b.path("provider_compatibility.zig"));
    lint_command.addFileArg(b.path("baseline.zig"));
    lint_command.addFileArg(b.path("tests.zig"));
    lint_command.addFileArg(b.path("integration.zig"));
    lint_command.addDirectoryArg(b.path("build"));
    lint_command.addDirectoryArg(b.path("src"));
    lint_command.addDirectoryArg(b.path("test"));

    const lint_step = b.step("lint", "Check Zig formatting and AST validity");
    lint_step.dependOn(&lint_command.step);

    const verify_step = b.step("verify", "Run all repository verification");
    verify_step.dependOn(lint_step);
    verify_step.dependOn(test_step);
    verify_step.dependOn(integration_step);
    verify_step.dependOn(smoke_step);
    @import("build/test_registration.zig").check(b.allocator, verify_step, &.{
        all_tests, run_integration_tests, run_executable_tests, run_yaml_safety_tests, run_unicode_tests, exact_value_unicode_tests,
    }) catch |err| std.debug.panic("full-suite test registration failed: {s}", .{@errorName(err)});
    // Live execution is reachable only from the explicitly selected manual
    // commands. Check transitive dependencies, including every targeted suite.
    for (b.top_level_steps.values()) |entry| {
        const name = entry.step.name;
        if (std.mem.eql(u8, name, "test") or std.mem.eql(u8, name, "verify") or
            std.mem.eql(u8, name, "smoke") or std.mem.startsWith(u8, name, "test-") or
            std.mem.startsWith(u8, name, "smoke-"))
        {
            @import("build/live_step_isolation.zig").check(b.allocator, &entry.step, &.{ &run_e2e.step, &run_e2e_plan.step, &run_evaluator.step, &run_call.step, &run_compatibility.step, &run_baseline.step }) catch |err|
                std.debug.panic("automated step {s} violates manual-only model execution: {s}", .{ name, @errorName(err) });
        }
    }
    return .{ .reuse_test_runs = reuse_test_runs, .test_run_key_tool = test_run_key_tool, .verify = verify_step };
}

fn offlineExecutable(b: *std.Build, application: *std.Build.Step.Compile) *std.Build.Step.Compile {
    return b.addExecutable(.{ .name = application.name, .root_module = b.createModule(.{
        .root_source_file = b.path("test/packaging/offline.zig"),
        .target = application.root_module.resolved_target,
        .optimize = application.root_module.optimize,
        .imports = &.{.{ .name = "application", .module = application.root_module }},
    }) });
}
