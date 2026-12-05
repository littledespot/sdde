# 13.2 Invocation, feature, and stage-gate actions

Part of [design §13](../../design.md#13-action-catalogue). Action names define responsibility
boundaries under [§6](../06-pipeline-nodes.md). Results remain execution-local until
whole-workflow publication; [§25](../25-publication.md) and the clarification exception apply.

> **Not built ([ADR 0031](../../decisions/0031-stage-actions.md),
> [ADR 0032](../../decisions/0032-engine-routines.md)).** The two `specify` invocation actions
> below become the parse-then-validate internal functions of one invocation stage action with
> side effect `none`, run as [§14.0](../14-orchestration.md#140-workflowengineorchestrator)
> states.

## Core operations

[`core_workflow_operations.zig`](../../../src/composition/core_workflow_operations.zig) registers
two capability-free operations any workflow may use; neither reads or writes data.

- **`core.empty-invocation`:** an invocation operation that accepts no arguments; any argument,
  or use as a step, fails. Outcome `ok`.
- **`core.noop`:** a step that does nothing; use as an invocation fails. Outcome `ok`.

## `specify_invocation_runner.Invocation` (`specify-invocation`)

- **Owner:** [`src/application/specify_invocation_runner.zig`](../../../src/application/specify_invocation_runner.zig)
- **Reads:** none (the workflow arguments) · **Writes:** `specify_invocation` · **Side effect:** `none`
- **Does:** The Spec workflow's registered invocation operation: runs `parse-specify-invocation`
  then `validate-specify-arguments` through its capability-free orchestrator and publishes only
  the validated invocation; the parsed arguments stay private. Neither action receives the
  invocation contract itself or invokes the other.
- **Rejects:** the two actions' `InvalidSpecifyArguments`.

## `ParseSpecifyInvocationAction` (`parse-specify-invocation`)

- **Owner:** [`src/actions/specify/parse_specify_invocation.zig`](../../../src/actions/specify/parse_specify_invocation.zig)
- **Reads:** none (the remaining workflow arguments) · **Writes:** `parsed_specify_invocation` · **Side effect:** `none`
- **Does:** Parse `--feature` and `--reference` flag/value pairs without resolving paths or
  reading files.
- **Rejects:** `InvalidSpecifyArguments` for a flag with no value, a repeated flag, or a
  positional or unknown input.

## `ValidateSpecifyArgumentsAction` (`validate-specify-arguments`)

- **Owner:** [`src/actions/specify/validate_specify_arguments.zig`](../../../src/actions/specify/validate_specify_arguments.zig)
- **Reads:** `parsed_specify_invocation` · **Writes:** `specify_invocation` · **Side effect:** `none`
- **Does:** Require both values, each non-empty, within the relative-path byte limit and not
  starting with `-`.
- **Rejects:** `InvalidSpecifyArguments`.

## `PrepareInputsAction` (`prepare-inputs`)

One [ADR 0031](../../decisions/0031-stage-actions.md) stage action with eleven internal steps.
[F0100](../../features/F0100-SpecWorkflow.md) owns where it sits in the Specify workflow.

- **Owner:** [`src/actions/specify/prepare_inputs.zig`](../../../src/actions/specify/prepare_inputs.zig)
  (binding [`input_preparation_workflow.zig`](../../../src/application/input_preparation_workflow.zig);
  adapters [`feature_directory_inspector.zig`](../../../src/adapters/filesystem/feature_directory_inspector.zig),
  [`reference_directory_inspector.zig`](../../../src/adapters/filesystem/reference_directory_inspector.zig),
  [`feature_input_source.zig`](../../../src/adapters/filesystem/feature_input_source.zig))
- **Reads:** `specify_invocation` · **Writes:** `feature_directory`, `relative_feature_directory`,
  `reference_directory`, `feature_artifact_paths`, `raw_clarification_inputs`,
  `clarification_inputs` · **Side effect:** `filesystem_read`
- **Ports:** the Unicode normalizer and the feature-directory, reference-directory
  and feature-input ports, one per step; the binding derives `feature-read`, `reference-read` and
  `feature-input-read` only.
- **Outcomes:** `ok`, `blocked` (step 11's rejected forms), `failed`. Each internal step's
  success continues to the next and every failure ends the stage with the step's own error. The
  stage records the step it stopped at in its diagnostic slot, which the binding hands the
  runner's step slot, and the runner records it as `step_id` in the failed action's event
  ([§27](../27-observability.md)). It checks the runtime between steps, so a cancelled run stops
  before the next step.
- **Does:** Runs these functions in order. Intermediates are function-local values.
  1. `normalizeFeature`: NFC-normalizes the raw `--feature` value through the Unicode port, then
     applies the shared relative-path normalization; it adds no slug, truncation or suffix.
     Rejects the port's `InvalidUtf8`, `NormalizationLimitExceeded` and `NormalizationFailed`.
  2. `validateFeature`: parses the feature ID and joins it to the configured specs root; requires
     lexical path safety, containment in the specs root and exclusion from the archive root. No
     filesystem access or ownership lookup. Rejects `InvalidFeatureDirectory`, also when no roots
     are bound.
  3. `inspectFeature`: through the bound read capability, observes only the selected directory and
     its specs root: absent, or a readable directory with its identity. No other feature is
     scanned. Rejects `FeatureDirectoryUnavailable` for a missing capability, a selector that no
     longer revalidates, or an unreadable or unsafe node, and `Cancelled` for a cancelled call.
  4. `normalizeReference`: NFC-normalizes the raw `--reference` value within the selector byte
     limit, then normalizes it as a relative directory path. Rejects the Unicode port's errors.
  5. `validateReference`: requires a safe relative selector. Rejects `InvalidReferenceSelector`.
  6. `inspectReference`: observes the selected reference directory through the read-only
     inspector. Rejects `ReferenceDirectoryUnavailable`, and `Cancelled` for a cancelled call.
  7. `resolvePaths`: derives every registered artifact path for the feature (specification,
     clarification forms and state, event and prompt logs)
     from the configured roots; no model or user supplies a path. Rejects
     `InvalidFeatureArtifactPath` when roots are unbound or the selector no longer revalidates.
  8. `captureClarifications`: captures the feature's clarification-state bytes and every
     `clarify/` form through the feature-input port, leaving alone a regular file whose name is
     not form-shaped ([§23.2](../23-rendering.md)). Rejects the port's typed errors.
  9. `parseClarificationState`: parses the captured state bytes through the state-parser port;
     no bytes give no state. Rejects `InvalidClarificationInput` from the parser.
  10. `validateClarificationState`: checks the schema and feature, then each record: stage IDs in
      order with no gap, revisions within the state's, nonempty bounded question and reason, at
      most 64 distinct authorities, and one record per stage and subject. Rejects
      `InvalidClarificationInput`.
  11. `validateClarificationForms`: pairs each record with exactly one captured form by ID and
      parses it against the record's binding. A `select_many` answer's value lists its options in
      the record's option order; the submitted form bytes are never rewritten. An
      authority-resolved form must equal its re-rendered
      audit bytes, and a recorded response's form must equal its saved bytes and answer. A
      `closed` form becomes protected. A form that verifiably holds no submission
      (`clarification_form.holding`) is set aside, not rejected, when it does not parse against its
      record, belongs to no record, or has no registry to match
      ([§23.2](../23-rendering.md)). A form that breaks a rule is no error: the step returns every
      such form with the typed reason of the rule it broke (`clarification_form_rejection.Reason`),
      and none of the answers is accepted. The reasons are a record without a form
      (`form_missing`), a form of no record that holds a submission (`form_without_record`), a form
      that is not one UTF-8 form with one answer region (`form_structure`), changed engine text
      (`engine_text_changed`), an unknown or unterminated requested status
      (`requested_status_invalid`), an answer that is not valid bounded text
      (`answer_text_invalid`), a `cancel` without its reason (`cancel_reason_missing`), an option the
      record does not offer, named twice, or selected in the wrong number (`option_unknown`,
      `option_duplicate`, `selection_count`), changed audit bytes (`audit_changed`), changed saved
      bytes (`saved_form_changed`), a changed answer (`answer_changed`) and a requested status the
      record contradicts (`status_contradicts_record`). The stage ends with them and the binding
      returns the `blocked` outcome with the `InvalidClarificationInput` diagnostic, before any
      model call; the CLI prints each form's handle and reason after the outcome. A form that
      cannot be rendered for its record is still the failed `InvalidClarificationInput`.

## `ParsePlanInvocationAction` (`plan-invocation`)

The Plan workflow's invocation ([ADR 0049](../../decisions/0049-plan-first-slice.md)).

- **Owner:** [`src/actions/plan/parse_plan_invocation.zig`](../../../src/actions/plan/parse_plan_invocation.zig)
  (binding [`plan_workflow.zig`](../../../src/application/plan_workflow.zig))
- **Reads:** none · **Writes:** `plan_invocation` · **Side effect:** `none`
- **Does:** Accept exactly `--feature <value>`. Plan reads no reference, so there is no
  reference argument.
- **Rejects:** `InvalidPlanArguments`.

## `PreparePlanInputsAction` (`prepare-plan-inputs`)

One [ADR 0031](../../decisions/0031-stage-actions.md) stage action with six internal steps
([ADR 0049](../../decisions/0049-plan-first-slice.md)). It reads and judges nothing it read: the
feature log activates after it, and `gate-plan-inputs` then judges what it read, so a refused
entry is logged ([ADR 0050](../../decisions/0050-plan-design-decisions.md) Decision 7).

- **Owner:** [`src/actions/plan/prepare_plan_inputs.zig`](../../../src/actions/plan/prepare_plan_inputs.zig)
  (binding [`plan_workflow.zig`](../../../src/application/plan_workflow.zig); adapter
  [`feature_input_source.zig`](../../../src/adapters/filesystem/feature_input_source.zig))
- **Reads:** `plan_invocation` · **Writes:** `feature_directory`, `feature_artifact_paths`,
  `raw_clarification_inputs`, `plan_specification` · **Side effect:** `filesystem_read`
- **Ports:** the Unicode normalizer, the feature-directory port and the feature-input port (its
  specification and clarification capturers), one per step; the binding derives `feature-read` and
  `feature-input-read` only.
- **Outcomes:** `ok`, `failed`. A step's success continues to the next and a failure ends the
  stage with the step's own error, named in the diagnostic slot as for `prepare-inputs`. The
  runtime is checked between steps.
- **Does:** Runs these functions in order.
  1. `normalizeFeature`, 2. `validateFeature`, 3. `inspectFeature`, 4. `resolvePaths`: the
     feature-selection steps of `prepare-inputs`, with the same rules and rejections. They have
     one owner, [`feature_selection_steps.zig`](../../../src/domain/feature_selection_steps.zig).
  5. `captureSpecification`: reads the feature's `spec.md` as exact bytes, at most 4 MiB, through
     the feature-input port, written as `plan_specification`: null when the feature has none.
     Rejects the port's typed errors.
  6. `captureClarifications`: as step 8 of `prepare-inputs`. The state is kept opaque for the
     output writer's recheck; no plan decision rests on it.

## `GatePlanInputsAction` (`gate-plan-inputs`)

Plan's predecessor gate ([ADR 0049](../../decisions/0049-plan-first-slice.md) Decision 2), after
the feature log activates and before every model request (ADR 0050 Decision 7).

- **Owner:** [`src/actions/plan/gate_plan_inputs.zig`](../../../src/actions/plan/gate_plan_inputs.zig)
  (binding [`plan_workflow.zig`](../../../src/application/plan_workflow.zig); rule
  [`plan_inputs.zig`](../../../src/domain/plan_inputs.zig))
- **Reads:** `plan_specification`, `raw_clarification_inputs` · **Writes:** `plan_inputs` ·
  **Side effect:** `none`
- **Outcomes:** `ok`, `blocked` (the rejection, with its cause as the diagnostic), `failed`.
- **Does:** parses `spec.md` with the codec and requires every record to have an ID; reads each
  `S` form through `clarification_form.read` (a closed form must also hold the template's
  question, reason, options and instruction regions and one non-empty answer region that ends the
  form); and requires at least one covered record, at most 1,024 to design and at most 1,024 to
  verify (a list of the answer holds at most one choice set). The result is `plan_inputs`: the
  parsed specification, its bytes, each closed form's question, options and answer
  (`clarification_form.answered`) and a digest of the specification and the closed forms. A
  result that is not ready carries one rejection, which is the `blocked` outcome:
  `PlanSpecificationMissing`, `PlanSpecificationInvalid`, `PlanClarificationOpen`,
  `PlanClarificationUnreadable`, `PlanNothingToCover` or `PlanTooManyRecords`.

## `PrepareRepositoryAction` (`prepare-repository`)

One [ADR 0031](../../decisions/0031-stage-actions.md) stage action with four internal steps: the
project's files under the selected kinds' roots and the toolchain's repository facts
([ADR 0050](../../decisions/0050-plan-design-decisions.md) Decisions 4, 6 and 9). It runs after
the gate, so a blocked walk is logged, and before every model request. It reads no file.

- **Owner:** [`src/actions/plan/prepare_repository.zig`](../../../src/actions/plan/prepare_repository.zig)
  (binding [`repository_workflow.zig`](../../../src/application/repository_workflow.zig); rules
  [`project_files.zig`](../../../src/domain/project_files.zig) and
  [`repository_facts.zig`](../../../src/domain/repository_facts.zig); adapter
  [`project_source.zig`](../../../src/adapters/filesystem/project_source.zig) over the shared
  [`directory_inventory.zig`](../../../src/adapters/filesystem/directory_inventory.zig))
- **Reads:** `valid_toolchain` · **Writes:** `project_files`, `repository_facts` ·
  **Side effect:** `filesystem_read`
- **Ports:** the Unicode services and the project reader, whose capability the root registry
  issues (`projectFilesRead`); the binding derives `project-read` only, which
  `core.plan-output@1` alone permits.
- **Outcomes:** `ok`, `blocked` (the block, with its cause as the diagnostic), `failed`. A step's
  success continues to the next and a failure ends the stage with the step's own error, named in
  the diagnostic slot. The runtime is checked between steps.
- **Does:** Runs these functions in order.
  1. `planWalk`: the selected kinds' roots, a root inside another walked as part of it; the
     folders never opened, the engine's own locations (`BootstrapRootRegistry.engineLocations`)
     and each selected preset's `excludedFolders`; and a root an exclusion holds, pruned whole.
     Two roots that spell a folder they share differently, in letter case or Unicode form, are
     planned as a collision naming both, and nothing is walked.
  2. `walk`: one no-follow walk through the project reader, within ADR 0050 Decision 6's limits
     (`project_files.limits`): entries and time count across every root, the entries of each
     folder listed once to find a root included, and depth within each. Each segment of a root
     is looked for by listing the folder that holds it, in any letter case or Unicode form. A
     missing root gives no entry; a root, or a folder holding it, that is a link, no folder, or
     found only under another spelling is rejected at the entry the walk met, by its path on
     disk; and two entries that both spell it collide. A kind root inside a walked root is
     checked where the walk meets it, the same way, and what it stops at is never opened.
     Rejects the reader's `ProjectSourceUnavailable`.
  3. `buildRegistry`: each file of a selected kind, numbered `FileId` in path order; every other
     entry a rejection (link, special, unreadable, no kind, an engine file, a name not every
     target accepts, a root that is no folder or is under another spelling, or one physical
     file or folder met under two paths, across every root) or a prune record naming its preset
     or the engine, each path in NFC. The result is `project_files`. Roots spelled apart, a walk
     over a limit, a case-fold collision (both paths named) or more files than one choice set
     holds (`project_files.max_files`) is its block: `ProjectWalkEntryLimit`,
     `ProjectWalkDepthLimit`, `ProjectWalkTimeLimit`, `ProjectCaseFoldCollision` or
     `ProjectTooManyFiles`.
  4. `buildFacts`: the selected presets' commands by role, then their kinds with their roots,
     numbered `FactId`, written as `repository_facts`, with no gate policy.

## `ValidateWorkflowMetadataAction`

Proposed, no code: validate one reference, state or artifact expectation of a stage gate
([§14](../14-orchestration.md), [§24](../24-workflow-state.md)).

## `ValidateWorkflowStateAction`

Proposed, no code: prove monotonic revision, a legal transition, sorted unique bound workflow
IDs (the selected one added when it first participates, each resolving in the current
bootstrap registry), exact current pointers, open sets and approvals, and no dangling authority.
Only a feature's initial `specifying` revision, with no clarification history, request or
specification, may lack its reference pointer ([§24](../24-workflow-state.md)).

Proposed, no code: the SDD stage gates and persisted workflow state that Plan, Tasks and
Implement need: predecessor order, required-artifact presence and readability, and building,
parsing and serializing the next workflow-state revision ([§14](../14-orchestration.md),
[§21.1](../21-validation.md#211-cross-stage-validators), [§24](../24-workflow-state.md)).
