# PLAN01 — Plan workflow intent and feasibility

The Plan workflow's intent, a feasibility assessment of building it on the current engine, the
decisions it needs and the phases that would deliver it ([convention](README.md)).
[ADR 0034](../design/decisions/0034-spec-quality-gate.md) "What waits" governs when Plan work
starts; [SPEC01](SPEC01.md) §1 records the gate's status. This record is research: it amends no
contract, and no **Recommended** item below is a decision, except PD3, PD4 and PD5, which the
user decided on 29 November 2026, and PD17's input, decided on 30 November 2026 (each below).
None amends a contract until the Plan ADR (§9 Phase 0) records it.

## 1. Intent

> A supported technical approach that satisfies the specification and applicable project
> constraints.

[intent.md](../design/intent.md):35. The statement orients judgment and isn't contract
authority (intent.md:3-9).

**Owners:**

- **Stage design:** design.md §18 and [18-plan.md](../design/contracts/18-plan.md), as amended
  by the accepted ADRs (design.md §32); **Proposed design**.
- **Model and engine split:** design.md §4 (design.md:247-249, 269, 273-274) and
  [21-validation.md](../design/contracts/21-validation.md) §21.3's semantic remainders and
  §21.6 (21-validation.md:119).
- **Delivery:** design.md §30 Increment 3 (design.md:715-725). Its only exit rule is that an
  increment "must be usable with a fake `LLMProviderInterface` before integrating a real
  provider" (design.md:748).
- **Acceptance:** design.md §31, written for the whole engine. Criteria 9, 10, 13, 19, 20, 22,
  23 and 38 name Plan's work (design.md:842-852, :897-898, :920-943, :950-963, :1037-1040).

## 2. Verdict (22 November 2026; rechecked 29 November 2026)

**Feasible on the current engine, not as §18 stands.**

- **The generic engine takes a second workflow (§3).**
  - Selection, compilation and the runner don't branch on workflow names: the first argument
    names the workflow, and several definitions already run side by side.
  - Shared code already names Plan in four places: the authority registry makes it the owner
    of `design_decision` and `policy_predicate`, clarification IDs and allocation handle `PNN`,
    the request-owner unions declare `plan_unit`, and log events carry a `plan` stage.
  - The request step, repairs, ID restrictions, model slots, the output writer and the
    clarification-answer authentication chain are generic too.
  - Below selection it isn't: the data keys, the operation, error and diagnostic sets and the
    outcome association hold only Spec's members, and Spec's field names sit at the model
    boundary. Each changes for a second workflow (§4).
- **Most of what §18 needs doesn't exist.** The engine can't yet:
  - see the target project: discovery, file kinds, path policy, commands (§4);
  - start from a feature directory alone, or publish under any policy but Spec's (§4);
  - read a published `spec.md` in a later invocation;
  - record an approval, or authenticate a user for anything but a Spec clarification answer
    (§3).
  - No Plan workflow definition, prompt or schema exists (§4).
  - The §13 catalogue lists every Plan action only as "Proposed, no code" (13-01:442-512,
    13-02:135-151, 13-05:469-566, 13-06:17-35), to be rewritten when Plan design starts
    (design.md:392-394). The exception is `AuthenticateActorAction`, which §18.1 names
    (18-plan.md:67): it is built for Spec clarifications (13-05:418-427), and its Plan uses,
    the edit lease (18-plan.md:63) and the review binding (13-05:558-566), are proposed.
- **The design has open conflicts (§5).** Six decisions still block design. They include whether
  plan output gets a model review, how approval happens, whether Plan runs commands and which
  existing files the model sees.
- **Much of the plan could be computed (§6, recommended).** Repository facts, IDs, paths, the
  rows of coverage and quickstart, `data-model.md` applicability and every restated requirement
  could be engine-built, leaving the model the design choices, their rationale and the
  verification methods.
- **Size.** The Spec stage is 17,619 of the engine's 72,381 production Zig lines (29 November
  2026): 8,043 on the generation side (domain, action and application files whose file names
  contain specification or specify), 9,295 on the reference side (file names containing
  reference or source) and 281 whose names contain both. The count covers `src/**/*.zig`
  without `*_test.zig`, `*_test_fixture.zig` or `test_fixtures/`, inline tests included; another
  filter gives a somewhat different figure.
  Plan has no reference side, but needs discovery, file and path policy and its renderers, which
  Spec never had. §4 gives what one new operation costs in shared code. No estimate beyond that
  is made.
- **No way to judge Plan output exists (§8).** There is no Plan case, rubric, report or
  adjudication, and neither development case has a project for Plan to plan against.
- **It can be delivered in phases that are each proven offline (§9, recommended).** Phases 1
  to 5 make no model call, Phases 6 to 8 use a scripted transport, and Phase 9 is the first
  live set.

## 3. What exists and is reusable

| Mechanism | State | Evidence |
| --- | --- | --- |
| Multi-workflow selection, compiler, runner | Generic | `src/actions/workflow/parse_workflow_invocation.zig:14-21`; `test/integration/workflow_tests.zig`, test "unrelated workflows do not load toolchain documents even with a toolchain workflow installed"; no `spec-generation` literal outside tests (one inline test, `src/domain/llm_provider_identity.zig:81`); the definition schema holds no Spec member (`design/schemas/workflow-definition-v1.schema.json`) |
| One `request-model` step per model request (E1) | Generic | One step per model request, in an engine-compiled stage order that is "the same for every workflow" and that YAML can't change (ADR 0030:30, :91-92) |
| Model slots | Generic: open configured keys | 09-configuration.md:98, :111-112; the case configuration already holds `design_section_generation` and `implementation` (`test/e2e/wf-001-hello-world/.sddtoolkit.json:10-21`) |
| Integer-choice and exact-member restrictions | Generic; Spec and reference users; a choice set holds at most 1,024 members | 12-model-boundary.md:84, :126, :155 (ADR 0046; ADR 0006); `src/domain/model_result_schema.zig` |
| Generic repair operations and contract variants (E4) | Generic; 12 Specify owners, 28 variants | ADR 0033:44; `src/domain/repair_owner.zig:72-85`. A new owner adds its binding, one `RepairOwner` member with an arm in each owner switch (`repair_owner.zig:104-148`), an arm and a `frozen` row for each generic operation it joins, and its YAML steps (Z_SPEC01 E4; `src/repair_operations_test.zig:215`) |
| Stage actions (E2) | Generic; five Spec stage actions; side effects `none` or `filesystem_read` only | ADR 0031:3-4, :77; `pub const steps` in `prepare_toolchain`, `prepare_inputs`, `prepare_reference_evidence`, `prepare_reference_tokens` and `accept_clarification_responses` |
| Required-authority ledger, reconcile, routing, gate | Generic; Plan owns `design_decision` and `policy_predicate`; no Plan seed producer | `src/domain/required_authority.zig:16`, `:94-96`, `:410-413`; seeds only `specification_authority.zig`, `source_preservation.zig` |
| Clarification registry, `PNN` IDs, forms, refresh | Generic for S/P/T; a rejected form of any stage blocks before any model call (E7 stage 1); a valid closed form or `cancel` is authenticated and accepted before refresh, by code that reads no stage (E7 stage 4; PD3); refresh rejects an unauthenticated answer and allocates IDs per stage; the views re-render every stage's forms; progress ignores the stage (§4) | `src/domain/clarification_inputs.zig:27`; `src/domain/clarification_acceptance.zig:11-21`; `src/domain/clarification_refresh.zig:54-61`, `:66-72`, `:100-119`; `src/domain/clarification_views.zig:7-41`; SPEC01 §5 E7 |
| Authentication chain | Built for Spec clarification answers: the invoking OS account, a runner-issued single-use lease, evidence on each response in `state/clarifications.json`; ADR 0025 scopes it to Specify | 13-05:381-497, :422-425; `src/actions/clarification/authenticate_actor.zig`; ADR 0025:6-7, :337-342 (Decisions 1 to 4) |
| Toolchain capture and registered policies | Generic; two policies, naming rules only | `src/composition/toolchain_policy_registry.zig:6-22`; `src/domain/toolchain.zig:40-46` |
| Workspace filesystem policy | Resolved at startup | `runInProjectWithRegistry` in `src/composition/root.zig`; `src/adapters/filesystem/workspace_path_policy.zig:1` |
| Principle capture | Generic, persisted, read by the Spec records request only (Z_SPEC01 Q17); bounded by engine constants | `spec.workflow.yaml` step `principles`; 09-configuration.md:346; 13-01:430-432 |
| `spec.md` codec | Renders and parses; used only in Spec publication, on a document projected from run values (PD4) | `src/domain/specification_markdown.zig:14`, `:101`; `validate_specification_rendering.zig:13-20`; `project_specification_document.zig:9` |
| Input stage | Thirteen typed steps; ten read no reference argument | `src/actions/specify/prepare_inputs.zig:154-157`; the three reference steps, `:172-184` |
| Output writer | Generic `publish-workflow-output`: the whole set is validated first, its read preconditions are rechecked before each replacement, and completion state is written last | `src/domain/workflow_output.zig:11-23`, `:40-59`; `src/adapters/filesystem/workflow_output.zig:40-83`; 25-publication.md:13-15, :29-31 |
| Bounded no-follow directory scan | Root-generic; two users; prunes nothing before descent | `src/adapters/filesystem/directory_inventory.zig:8-35`; users `src/adapters/filesystem/principle_source.zig:7`, `src/adapters/filesystem/reference_corpus_source.zig:42` |
| Request-owner and state ID types | Declared, with `plan_unit` in the owner unions; never built in production | `src/domain/model_request_identity.zig:15-19`, `:53-60`, `:67-88` |
| Log events and the request debugger | Generic; events carry a `plan` stage, and the debugger keys calls by lineage, not by workflow | `src/domain/telemetry.zig:156`; `src/debugger/app.js:6-14` |
| Offline proof of a workflow | Generic: the production composition with a scripted transport, fixture definitions with test operations, and request projection. Non-Spec definitions already run this way; none has model-backed operations of its own | `test/harness/integration/tests.zig`, test "an offline Spec run of each development case reaches publication through the production composition and the harness oracle"; `test/integration/workflow_tests.zig`, the `hello` definition and the `test.propose-extraction` operations; design/harness/e2e.md:728-763 |

## 4. What is missing

Each item has no code; the owner column names where its contract is.

| Missing | Owner | Note |
| --- | --- | --- |
| Repository discovery, project IDs, file registry, repository facts | §10.2, §18.2; 13-01:454-462, 13-06:17-20 | No adapter reads the target project, and none of the 14 capabilities permits it (`src/domain/workflow_capability.zig:6-21`). The scan in §3 walks every directory, so a project with `node_modules` reaches its limits; §18.2 prunes before descent (18-plan.md:97-102) |
| File kinds, path-intent options, name transforms, candidates, file grants | §10.3, §11; 13-05:548-551, 13-06:28-35 | Not in the policies (§3), and §10's richer fields aren't accepted YAML (10-toolchain-presets.md:21-25); PD7 |
| Command registry | §10.4; 13-01:464-492 | 14 capabilities, none for processes (`workflow_capability.zig:6-21`); running a command is Implement's (13-07:67); PD14 |
| Plan's required-decision seeds | §18.1 (18-plan.md:30-31, :40-43) | Only Spec's projections produce seeds (§3), and principle prose is never compiled into a validator (09-configuration.md:349-350); PD12 |
| Reading the published `spec.md` in a later invocation and comparing it with stored state | §18.1, §23.1; 13-05:510-513 | The codec exists (§3), but no later invocation reads `spec.md`, and a Spec rerun overwrites it unread (`src/adapters/filesystem/workflow_output.zig:93`, `:110`; 23-rendering.md:242-243), so no edit reaches authority. Under PD4 Plan parses it and compares nothing with stored state |
| Authentication of Plan's actors | ADR 0025 Decision 4; 18-plan.md:63; 13-05:558-566 | The chain and registry exist for Spec answers (§3); ADR 0025 leaves Plan- and Tasks-stage clarifications to be decided when those workflows are built (0025:341-342), and the edit lease and review binding are proposed; PD3 |
| Review, approval and review-decision records | §14.5, §24.5; 13-05:558-566 | No approval type or state |
| Multi-stage workflow state | §24.1; 13-02:140-151 | Spec keeps no workflow state; `clarifications.json` is its one state file |
| Plan entry gate | §14.2, §18.1 | `checkClarifications` checks open `S` only and serves Spec (`specification_state.zig:117-124`). Under PD4 Plan's gate reads `spec.md` and the forms instead, and drops §18.1's reference recapture and its route back to Specify (18-plan.md:261-263, :268; 24-workflow-state.md:163) |
| Plan artifacts and their renderers | §18.5, §23 | Publication targets are Spec's two (`src/domain/workflow_output.zig:6`; `src/domain/workflow_artifact_registry.zig`) |
| Research evidence and dependency registries | §18.2 (18-plan.md:151-160); dependencies, 12-model-boundary.md:176-180 | No configuration member (09-configuration.md:76-82) |
| AST parsing and import resolution | §10.5; 18-plan.md:90 | Parser and tree-sitter libraries are a deferred choice (design.md:1125), and a production dependency needs an accepted ADR (AGENTS.md "Zig implementation expectations"); PD7 |
| Plan workflow definition, prompts, schemas and contexts | ADR 0003; ADR 0034 "What waits" | `design/workflows/` holds Spec's only, and none is written before the gate (0034:23) |
| Plan invocation contract | §18.1 (18-plan.md:8-11); ADR 0010 | §18.1 names only the feature directory. The registered contracts take a feature and a reference (`specify-invocation`, `src/application/specify_invocation_runner.zig:47-53`; `parse-specify-invocation`, `src/actions/specify/parse_specify_invocation.zig:7`; `src/composition/native_workflow_operations.zig:67-68`) or nothing (`core.empty-invocation`, `src/composition/core_workflow_operations.zig:5`). Under PD4 Plan reads no reference, so a feature-only contract needs nothing more |

**Shared code closed to Spec today.** A second workflow extends these, so each is a shared-code
change, not a Plan-local one:

| Closed set | Where | A second workflow adds |
| --- | --- | --- |
| Data keys | `src/domain/pipeline.zig:4`; one closed enum by decision (SPEC01 §8, C20) | Its keys |
| Native operations with their ports, bindings and data schemas | `src/composition/native_workflow_operations.zig:60-183`, `:187`, `:350-379`, `:382`; `Runtime`'s wiring in `src/composition/root.zig` | A field and an initializer for each operation, its ports and its schemas: about 8 production files for one operation with one new key (SPEC01 §10.3 C22) |
| Operation errors | `src/domain/operation_error.zig:60-101` | Its error sets |
| Validation diagnostics and repair observations | `src/domain/candidate_validation_diagnostic.zig:9-17`; readers `src/application/candidate_validation_diagnostics.zig:6-59`, `src/application/candidate_repair_observations.zig:8` | A variant and a probe for each validator. Until then a Plan validator's rejection emits no `validation.failed` event (`src/application/workflow_pipeline_runner.zig:850-862`) |
| Outcome association | `src/domain/workflow_outcome_association.zig:275-284`; `src/application/workflow_outcome_binding.zig:199-214` | Readers for its units' routes, and publication permission, which only a clarification subject has |
| Text fields at the model boundary | The 32-tag `text_field_policy.Field` (SPEC01 §10.3 C23) | One enum per owner, built with Plan's first text field (C23, deferred 21 November 2026) |
| Packet guidance | One closed `packet-guidance/v7` whose keys are native enums (ADR 0016:114-122) | Its keys |
| Repair owners | `src/domain/repair_owner.zig:72-85`; `src/application/repair_workflow.zig:169-271` | §3 |
| Invocation and inputs | `prepare-inputs` requires the Spec invocation and is the only producer of the feature directory, artifact paths and clarification inputs (`src/actions/specify/prepare_inputs.zig:87-93`), which feature logging requires (`src/application/feature_logging_workflow.zig:16`) | A feature-only invocation and producer (§3) |
| State capture and parser | Spec reads no workflow state | Its own state read (PD6) |
| Publication targets | `src/domain/workflow_output.zig:6`, `:34`; `src/domain/workflow_artifact_registry.zig:21`, `:49-58` | Its artifacts and paths |
| Policy profiles and capabilities | Only `core.specification-output@1` permits `feature-output-write` (`native_workflow_operations.zig:383-387`); a capability derives from a port type through one closed table (`src/application/workflow_operation_binding.zig:87-127`) | A profile and a project-read capability |
| Clarification progress | Reports `needs_user` for an open record of any stage (`clarification_refresh.zig:54-61`). Spec routes that to its pending publication (`design/workflows/spec.workflow.yaml:865-867`), which collects only open `S` records and rejects an empty set (`src/domain/incomplete_specification.zig:26`, `:46`). So with an open `PNN` and no open `S`, a Spec rerun ends `failed` (`spec.workflow.yaml:980-982`), although only an open `S` stops Spec completing (`specification_state.zig:117-124`) and a reference change returns through Specify (18-plan.md:268) | Progress scoped by stage, built with `PNN` forms (PD5) |
| Clarification acceptance | Authenticates and accepts every closed or cancelled submitted form, whatever its stage (`clarification_acceptance.zig:11-21`, `:24-29`), where ADR 0025 covers Specify only (0025:341-342), and an accepted `cancel` of any record ends the run (`:35-40`). No `P` form exists yet, so no run has shown it. Scoping acceptance by stage strands an unaccepted form (PD3) | ADR 0025 extended to every stage's forms, and `cancel` scoped by stage, before any `PNN` form ships (PD3) |
| Feature log retention | A run validates and prunes the feature's prior-run segments by the identity recorded in them, and invalid history blocks it (ADR 0026:25-59, :80-92; 26-security.md:246-253). Every run so far found only Spec's | A Plan run beside Spec's logs, and a Spec rerun beside Plan's; neither is exercised (§9 Phases 1 and 5) |
| Reserved names | `core.safety@1` reserves Spec's two artifact names (`toolchain_policy_registry.zig`) | Plan's artifact names |
| Architecture rules | In `src/architecture_test.zig`: stage-module prefixes and their recorded importers (`spec_stage_prefixes`, `generic_importers_of_spec_stages`); the child-bindings list (`child_bindings_files`); a test for each stage action ("the prepare-inputs stage action obeys ADR 0031's stage rules" and its siblings); the toolchain's two readers ("the valid toolchain has one producer and is required only by the two stages that read the toolchain") | Its prefixes and rules; a third toolchain reader (PD7) |
| Packaged smoke test | Installs and runs the Spec definition (`test/packaging/smoke.zig:324-342`) | The Plan definition |
| E2E harness and live-step lists | §8 | §8 |

## 5. Decisions Plan needs

**Blocking: settle before Plan design.**

- **PD1. Model review of plan output.**
  - §18 has one: 18-plan.md:289 and :307. §12.6 offers a generic model operation "if desired"
    (12-model-boundary.md:342-343), and §21.6 lists the judgments that stay model-assisted or
    human-reviewed (21-validation.md:111-124).
  - ADR 0023 removed post-generation review for Spec and says "no other review policy
    exists" (0023:12, :62-64).
  - The 26 October source review caught 1 of 28 defects (Z_SPEC01 "Decisions that changed
    nothing", Link checks).
  - §18's semantic-review wording stays until the gate, because ADR 0034 bars Plan-specific
    design edits (0034:18-24), so it changes only with the ADR that records PD1.
  - **Recommended:** no model review; the semantic remainders rest on the user at plan review
    and on adjudication, as Spec's rest on the reviewer of `spec.md` (ADR 0023:17-22). PD16
    makes deterministic the applicability choice §18.5's review would challenge. Amends
    18-plan.md:289 and :307.
- **PD2. How approval happens.**
  - The review operation "waits" (14-orchestration.md:159-160).
  - But publication ends the run (25-publication.md:35-36; ADR 0018:76-77) with `ok`,
    `needs_user` or `cancelled` as its only outcomes, the last only for an accepted user
    `cancel` (25-publication.md:37-41), and `needs_user` saves no continuation (ADR 0009:65).
    In non-interactive use approval arrives through "an explicit API/CLI approval event or a
    deliberately selected policy profile" (14-orchestration.md:176).
  - No invocation carries an approval, and `plan_review_pending` appears only at
    18-plan.md:345 and :363. §18.7 calls `plan` complete only once the plan state has explicit
    approval (18-plan.md:351, :362).
  - A rerun of the Plan graph regenerates the plan under a new state ID (25-publication.md:50-51;
    18-plan.md:349), and an approval binds to the exact current one (24-workflow-state.md:143),
    so a rerun can't carry an approval.
  - The Tasks gate is a plan approval's first reader (19-tasks.md:8-9; 24-workflow-state.md:143);
    Implement needs it too (invariant 17, design.md:153).
  - **Recommended:** a Plan run publishes and ends at `plan_review_pending` with the outcome
    `ok`; `needs_user` stays the clarification pause (`src/main.zig:34-41`), which a first-slice
    Plan run never reaches (PD5), and "complete" in
    §18.7 describes the stage, not the run. Approval or rejection is a later invocation of a
    separate workflow definition, built with Tasks together with the blocking Tasks gate. Plan's
    first slice then needs no review records, review units or review authentication. Moves plan
    review and the Tasks gate from Increment 3 to Increment 4 (design.md:725, :727-732), and
    amends 18-plan.md:351-363.
- **PD4. What Plan reads.**
  - §18.1 compares a parsed `spec.md` with the stored specification and reads a difference back
    as an authenticated edit (18-plan.md:52-79; 24-workflow-state.md:164), and requires
    `reference-context.md` and its snapshot binding (18-plan.md:22).
  - A Spec rerun overwrites `spec.md` unread (§4), although invariant 16 makes it the one
    editable stage artifact (design.md:152), and a run replaces only its own outputs
    (23-rendering.md:316-317).
  - **Decided 29 November 2026** (user: "the user must be able to edit the spec.md! plan should
    not be using the reference-context.md"; "plan workflow should make use of the spec.md, not
    the reference-context.md, or workflow.json"; "plan should reference spec.md, spec
    clarfication md files, principles, toolchaim.yaml and source code"):
    - the user must be able to edit `spec.md`, and the `spec.md` on disk is the specification
      Plan plans from (invariant 16; criterion 20, design.md:936-940);
    - Plan's inputs are `spec.md`, the Spec clarification forms (`clarify/SNN.md`), the
      principles (`principles/*.md`), `principles/toolchain.yaml` and the project's source
      code. It reads neither `reference-context.md`, Spec's `workflow.json`,
      `clarifications.json` nor the reference files. The project configuration
      (`.sddtoolkit.json`) still sets paths, model routes and the budget, as for every
      workflow.
    - Spec no longer publishes `reference-context.md`, `actor-evidence.json` or `workflow.json`
      (user decision, 30 November 2026), so the 18-plan.md clauses that name them, and the §24
      completion-authority wording, are superseded when the Plan ADR is written.
  - **What follows (recommended):**
    - **Parse, no comparison.** Plan parses `spec.md` with the existing codec
      (`specification_markdown.zig:101`) and validates it. Every published `spec.md` already
      parses and round-trips, since publication checks it
      (`validate_specification_rendering.zig:13-20`). A file that doesn't parse ends the run
      `blocked` with the codec's typed reason. No change set, edit lease or acknowledgement
      exists: the invoking account that runs Plan is its actor, as ADR 0025 Decision 1 makes it
      for answers.
    - **Records without an ID block.** The codec reads a record without an ID
      (`src/specification_contract_test.zig:380-383`), but Spec keeps no ID ledger across
      runs, so Plan can't allocate the next ID without possibly reusing a deleted one.
      The run ends `blocked`, naming the record; the user gives it an ID.
    - **Engine-derived lines are display.** A record's source, related-statement and scenario
      lines (23-rendering.md:153-186) are read and kept with the record, never checked against
      a source, because Plan reads no trace.
    - **Spec completion, from `spec.md`.** A completed `spec.md` is published only with no open
      `S` record (`specification_state.zig:117-124`). The incomplete one has its own renderer
      (`src/domain/incomplete_specification_markdown.zig`), states its status and assigns no
      final requirement IDs (ADR 0017:31-35), and the codec rejects a status line under the
      title (`src/specification_contract_test.zig:400-404`), so it likely fails the parse;
      Phase 1's proof shows it.
    - **Clarification forms, read as text.** Plan reads each `clarify/SNN.md` and blocks on one
      whose requested status is `open`, a deferral included. A closed or cancelled form passes,
      and a closed form's question and answer go to Plan's model requests as context beside
      `spec.md`. A form's engine-owned regions are validated only by re-rendering them from the
      register's record (`src/domain/clarification_form.zig:68-69`, `:80-81`), which Plan
      doesn't read, so a form is user-facing text to Plan, as `spec.md` is. An accepted form
      keeps `engineStatus: open` with `requestedStatus: closed`, because a closed form is never
      rewritten (23-rendering.md:234); the requested status is the one Plan reads.
    - **No reference.** Plan neither recaptures the reference nor compares it with a snapshot;
      a reference change reaches Plan only through a Spec rerun, which rewrites `spec.md`.
    - **Staleness.** Plan's state keeps the parsed specification it planned from (PD6), and a
      later `spec.md` that parses to a different value makes the plan stale (18-plan.md:49-50).
    - **Principles, toolchain and source.** PD8 sets what of the principles each request
      carries, PD7 what `toolchain.yaml` selects, and PD15 what of the source code reaches the
      model: discovery reads the project's source and test roots, and PD15 recommends their
      typed file registry and manifest facts, with no file body.
  - **Trade-offs.** A record's source trace exists only for Spec's generated version: an edited
    or added record reaches Plan with none (23-rendering.md:195-199 set aside for Plan). A Spec
    rerun still overwrites an edit (23-rendering.md:242-243); the user re-applies it before
    Plan, and Spec is unchanged. A form's answer edited after Spec accepted it reaches Plan's
    model beside a `spec.md` that says otherwise; `spec.md` is the authority. `PNN` forms
    (after the slice, PD5) are records in the shared register, so they reopen whether Plan
    reads `clarifications.json`.
  - Amends 18-plan.md:15-18, :22, :23, :28, :52-79, :261-263 and :268, 23-rendering.md:195-199
    for Plan, 24-workflow-state.md:137 and :164, and 13-05:510-513. The reparse at the plan
    boundary (23-rendering.md:104-105; 24-workflow-state.md:136; 14-orchestration.md:117)
    stands.
- **PD5. `PNN` forms in the first slice, and what a pause persists.**
  - §18.4 publishes a successor input state and ID ledger (18-plan.md:252-257) and enters
    `plan_clarification_pending` (24-workflow-state.md:100-102; 12-model-boundary.md:503-505).
  - The accepted persistence exception covers clarifications, Spec's pending set and a
    cancelled run's forms and clarification state only (ADR 0009:58-60,
    :104-105; ADR 0017; ADR 0025), and "Nothing from the paused execution is reused"
    (24-workflow-state.md:107).
  - The pause ledger guards IDs that reach no authority: a `PNN` can't cite uncommitted
    records (18-plan.md:258-259).
  - `clarifications.json` is one registry across executions (24-workflow-state.md:122-124)
    that both workflows would publish. 23-rendering.md:259-261 renders "the owning workflow's"
    view set, but the code renders every record's form, whatever its stage, against the
    registry's new state ID (`clarification_views.zig:7-41`), which each form's front matter
    names (PD3).
  - **An answered `P` form strands its subject while answers go unused** (code read 29 November
    2026; not run, as no `P` form exists). An accepted answer that generation doesn't use leaves
    its record protected, and the need raised again for that subject ends the next run `blocked`
    with `ProtectedClarification` (`clarification_refresh.zig:110-111`). Spec's answers to every
    gap but a reference conflict do the same today (SPEC01 §5 E7; stage 6b is unbuilt). An answer
    that isn't accepted blocks every run instead (PD3). So without answer use, a `P` record
    closes safely only through authority resolution (18-plan.md:269-270), and the form's answer
    region invites the one input that strands it.
  - **Decided 29 November 2026** (user: "apply the PD3 and PD5 recommendations to PLAN01"),
    for the first slice: no `PNN` forms. A gap that §18.4 would publish as a
    `PNN`, a unit's own need or a seeded slot with no admissible value, ends the run `blocked`
    with its typed reason, and nothing is written. The run report names each gap's unit, slot
    and question, a new report field, and the CLI prints them as it prints rejected forms
    (`src/main.zig:42-49`). The user resolves the gap in Plan's inputs: an edit to `spec.md`
    (PD4), the principles or `toolchain.yaml`, or a reference change and a Spec rerun. The
    trade-off: the question survives only in the run's output and log, with no form or audit
    record. Amends
    §18.4 (18-plan.md:252-257, :269-270), 24-workflow-state.md:100-102 and
    12-model-boundary.md:503-505 for the slice.
    - The slice then needs no stage-scoped progress (§4), no PD3 extension and no pause state.
      Those come with `PNN` forms after the slice, with the use of an answer, which Spec's stage
      6b needs too.
    - **For that later pause, decided with it:** forms and `clarifications.json` only. Plan is
      pending while a `P` record is open, and no state is written. A plan published earlier
      stays on disk with its state through the pause; the open `P` record is what stops Tasks and
      approval (24-workflow-state.md:113-116). Republishing the registry leaves Spec's state
      readable: a `specified` state's registry binding (`specification_state.zig:20`) is
      compared only when Spec publishes (`prepare_specification_output.zig:21`) and when a
      pending state's view renders (`incomplete_specification.zig:56-59`). The alternative
      writes a pending Plan state last, as Spec's pause does to revoke its completion (ADR
      0017:26-27); that state would have to carry Plan's ledgers.
  - Rejected: keeping `PNN` forms in the slice. It needs PD3 settled before they ship,
    progress scoped by stage and the pause above, and it keeps the stranding until answers are
    used.
- **PD6. State layout.**
  - The specification Plan compared against is stored in `PlanState` according to
    14-orchestration.md:119 and 23-rendering.md:200-201, but in `PlanInputAuthorityState`
    according to 18-plan.md:338-342 and 19-tasks.md:9-10 and :13.
  - The repository-fact registry splits the same way: `PlanInputAuthorityState`
    (18-plan.md:127-129) against `PlanState` (20-implement.md:31).
  - The split lets a pause publish input authority (18-plan.md:252-253), which PD5 removes, and
    gives plan-unit requests an owner before any `PlanState` exists
    (`model_request_identity.zig:53-56`), which an execution-local identity also gives
    (13-01:508-510).
  - §18 adds about ten persisted registries and states (18-plan.md:113-131, :207, :242-244,
    :297; 24-workflow-state.md:184; 13-05:533-538). No version migrates
    (24-workflow-state.md:38-40), and Spec's one state contract is at v30
    (`specification_state.zig:8`), two versions past the v28 of 22 November 2026 (Z_SPEC01 "E7
    stage 4"; ENGINE01 §10); a persisted shape that embeds another contract's goes stale with
    it.
  - **Recommended:** one Plan state document beside Spec's, with its own version, written last.
    - It holds what later gates and later plan revisions read: the specification it planned
      from, as parsed from `spec.md` (PD4), the captured principle registry
      (24-workflow-state.md:166),
      the gate-sensitive fact values, the file registry
      with its ordinals and retired IDs, the file grants, the plan records, the artifact
      decisions, its workflow ID (ADR 0003:105-106) and the plan ID ledger, so no retired ID is
      reused (18-plan.md:113-114, :238-244).
    - Path candidates and review units are rebuilt each run.
    - Plan never reads Spec's state (PD4). An edit
      or a Spec rerun that changes `spec.md`'s parsed value makes a plan stale by direct
      comparison with the stored copy, with no write to Plan's state.
    - The cost: the stale plan views stay on disk, unmarked, until Plan reruns, because a run
      replaces only its own workflow's outputs (23-rendering.md:316-317).

    Amends §24.1, which allows no other layout (24-workflow-state.md:8-10, :21-22);
    24-workflow-state.md:183-186 and 28-testing.md:190-193, which have the changing run write
    its descendants' invalidation; 18-plan.md:227-228 and :242-244 for the candidate and
    review-unit registries; and 18-plan.md:338-342 and 19-tasks.md:13 for the input and output
    split.
- **PD7. Where file kinds, path rules and commands live.**
  - §18 needs file kinds, roots, path-intent options, templates, transforms, commands and the
    raw-fallback switch, and §10's preset fields for them aren't accepted YAML (§4).
  - Under the implemented contract (10-toolchain-presets.md:21-25), package documents define
    no command, path, capability or safety exception, and YAML selects registered policy IDs
    only (F0003:200-201, :259-260). Two policies are registered, the locked `core.safety@1` and
    the selectable `project.zig@1` (`toolchain_policy_registry.zig:6-22`).
  - Without them no planned path can be validated, so the intent's "applicable project
    constraints" (intent.md:35) can't be checked.
  - Four things §10 and §11 require have no owner or conflict with §18:
    - environments and target platforms (09-configuration.md:186-190, :216-221; invariant 4,
      design.md:140), which no accepted schema carries;
    - the semantic name source a name transform consumes (10-toolchain-presets.md:159-162),
      which no section defines;
    - content-reference coverage: §10.5 disables a kind's `create` capability, or fails the
      preset, when a parser or scanner is missing (10-toolchain-presets.md:244-254), while §18
      records a missing parser as a fact (18-plan.md:90, :95) and leaves content checks to
      Implement (18-plan.md:309; 11-path-validation.md:29);
    - invariant 18 allows "a typed `fileId` or a planning-stage `ProjectPathCandidate`"
      (design.md:154), while §18.3 has the model return option, name-source and candidate IDs
      (11-path-validation.md:95).
  - **Recommended:** extend the registered policy descriptors (§3) with typed file kinds, roots,
    placement and command descriptors, selected by policy ID from `toolchain.yaml` as today.
    That adds no YAML schema or merge rule, and the project still supplies no code or
    capability (AGENTS.md:11-12). The cost: a new stack is an engine change, and the development
    cases' stack is the first (§8). The raw fallback stays off, as the hardened default sets it
    (18-plan.md:211-214). For the first slice:
    - one environment, the project root, under the workspace policy startup already resolves
      (§3); a project that needs more blocks with its reason;
    - name sources are typed values the run already holds, the feature ID and the
      specification's entity names; a wider source is decided on a measured set;
    - §10.5's coverage rule moves to Implement: Plan grants `create` from the kind's ceiling and
      registers each content check it can't run as an implementation validator;
    - the three IDs are read as invariant 18's planning-stage candidate reference, and a
      policy-defined command that configuration selects as invariant 13's "preset/config-defined"
      command (design.md:149). The ADR says so or amends the wording.

    Narrows the rule sources of §10.3-10.4 and 09-configuration.md:353-355 to engine policy,
    amends 10-toolchain-presets.md:244-254 for Plan, and for the slice reads invariant 4's
    configured environment as the project root, setting aside 09-configuration.md:186-190 and
    :216-221. `valid_toolchain` gains a third reader (F0003:30-32, :255-257; §4).
- **PD14. Whether Plan runs commands.**
  - §18.2 builds tool availability (18-plan.md:89-90, :95), and §10.4 exposes a command ID to a
    model only after sandbox validation and a probe, disabling an unsupported one with a reason
    (10-toolchain-presets.md:226, :229-230, :234).
  - No process capability exists (§4); Implement rechecks availability before it runs anything
    (20-implement.md:32).
  - **Recommended:** Plan runs no process. "Available" becomes "declared by the selected policy
    and supported by the manifest facts" (an npm script, or the package that provides the
    binary), and Implement proves it runs. Plan then needs no sandbox, process port or probe.
    The trade-off: a tool that is declared but not installed fails at Implement's gate, after
    both approvals, where §10.4's probe would disable it before a model sees its command ID.
    Amends 10-toolchain-presets.md:229-230 and :234 for Plan, and the meaning of "available"
    in 18-plan.md:318-319 and design.md:247; §21.4's Tasks row (21-validation.md:81) keeps its
    meaning.
- **PD15. Which existing files the model sees.**
  - §18.2 builds "current files near requirement-relevant terms" (18-plan.md:91). Matching
    specification words against file names is a word-list heuristic over prose, which AGENTS.md
    "Model output, prompts and evidence" forbids, and as a filter it can hide a file the plan
    needs.
  - §12 sends no "raw whole-repository listings" (12-model-boundary.md:182) and rejects a
    choice set above 1,024 members before the request (12-model-boundary.md:155).
  - Nothing states discovery's rule for a symlink inside the project or a file that matches no
    kind, and 09-configuration.md:230 rejects an absent discovery limit that the closed
    configuration has no member for (09-configuration.md:76-82). §26 treats only model and
    reference content as untrusted data and redacts only the run's own credentials
    (26-security.md:8-15, :138-142).
  - **Recommended:** send the complete typed file registry of the selected project's source and
    test roots (file IDs, normalized paths, kinds), with protected, generated and dependency
    roots pruned before descent; the model selects files by ID. The decision includes:
    - reading 12-model-boundary.md:182 as not covering that registry, which is typed and
      limited to those roots;
    - no file body in any request: facts carry dependency names and versions and script names.
      §26 then needs no new rule for secrets in project files, and its untrusted-data rule
      extends to the paths and names that are sent. A plan that depends on what an existing
      file contains is beyond the slice;
    - a symlink is never followed, and it and a file of no kind are recorded as rejections and
      left out (18-plan.md:103-104);
    - discovery's limits are engine constants, as principle capture's are (§3);
    - a registry over the 1,024 bound blocks with its reason, and a provider size failure
      follows the workflow's outcome transitions, as for principles (09-configuration.md:345).

    For the development cases it is a few files. Amends 18-plan.md:91 and
    09-configuration.md:230, and fixes the reading of 12-model-boundary.md:182.

**Settle before any `PNN` form is published (after the first slice under PD5).**

- **PD3. Who authenticates, and which run accepts a `P` answer.**
  - Spec edits, `PNN` answers and review decisions all need an authenticated actor
    (18-plan.md:63-67, :269-270; 14-orchestration.md:164-167).
  - The chain is built for Spec answers: the invoking account, a runner-issued single-use
    lease and the evidence on each response (§3; SPEC01 §5 E7). ADR 0025 scopes it to Specify and
    leaves Plan- and Tasks-stage clarifications to be decided when those workflows are built
    (0025:341-342); its approval doesn't choose the provider for plan or task review approvals
    (0025:6-7). Under PD4 Plan reads `spec.md` as it stands, with no `specification_edit`
    lease.
  - With PD2 and PD4, only `PNN` answers would remain in the first slice, and PD5 leaves them out.
  - **The shared registry decides which run accepts** (code read 29 November 2026; not run, as no
    `P` form exists):
    - every run that reads the registry validates every record's form, whatever its stage, and
      one rejected form blocks it (`prepare_inputs.zig:211-291`);
    - acceptance reads no stage (`clarification_acceptance.zig:11-29`), and an accepted `cancel`
      of any record ends the run `cancelled` (`:35-40`);
    - refresh refuses any submitted answer that wasn't accepted before it, whatever its stage
      (`clarification_refresh.zig:66-72`), and the views refuse a closed form whose record the
      user didn't resolve (`clarification_views.zig:25`);
    - a form's front matter names the registry's state ID and revision
      (`clarification_form.zig:97`), which every refresh of an existing registry advances
      (`clarification_refresh.zig:88-89`), and Spec refreshes before every publication
      (`spec.workflow.yaml:862-870`). A closed form that one run leaves unaccepted is
      therefore `engine_text_changed` at the next (`clarification_form_rejection.zig:13-14`),
      and neither workflow rewrites a closed form.
    - So acceptance scoped by stage alone fails the run at refresh, and scoping refresh and the
      views as well strands the form. A run that reads a valid closed form has to accept it.
  - **Decided 29 November 2026** (user: "apply the PD3 and PD5 recommendations to PLAN01"):
    extend ADR 0025 Decision 1, where the invoking account is the actor, to every stage's forms,
    accepted by whichever workflow's run reads them, since the registry, its forms and their
    binding are shared. Scope `cancels` by stage, so that another stage's `cancel` is recorded
    without ending the run. Extend it to review decisions when approval is built. It is built
    and recorded with the first `PNN` form, after the first slice (PD5), and the Plan ADR
    (§9 Phase 0) amends ADR 0025 Decision 4 for it.

**Settle during Plan design.**

- **PD8. Principles.**
  - 18-plan.md:128-129 says "principle selection" and :152 "selected".
  - ADR 0015:29 says any filter needs its own decision, and 09-configuration.md:344-345
    sends every chunk, untruncated.
  - The case principles are 28,067 and 29,399 bytes (each case's `principles/*.md`;
    hello-world's sit under `node-vitest/`). In ENGINE01's set they are an estimated 9,700 to
    11,300 tokens and 68% of the characters of Spec's records request (ENGINE01 §4), above Z_SPEC01
    Q17's earlier 5.5k to 6k.
  - The budget is one total for an execution (ADR 0011), 125,000 tokens in the case
    configuration (`test/e2e/wf-001-hello-world/.sddtoolkit.json:6`), so about 11 to 13
    carrying requests use it all before any other input or output (ENGINE01 §4 "Other
    workflows", §10 item 8). The closing set's whole Spec runs used 18.7k to 24.1k tokens
    (Z_SPEC01 "Closing set"); the twelve runs of 22 November 2026, set B and the Q26 follow-up's
    set, used 38,580 to 105,999 (`evaluations/e2e/<run>/measures.json`, `actual_tokens`).
  - **Recommended:** every chunk, to every Plan model request. That holds only while the
    request count stays well under that bound, so it is settled with PD18's split. The
    measured sets report the tokens, and a narrower per-step binding is decided only on a
    measured set. Amends the "selection" wording of 18-plan.md:128-129 and :152.
  - **Staleness, settled by PD4:** a specification generated under an older principle registry
    is not stale at Plan's gate. Spec state stores the registry it captured
    (`specification_state.zig:21-23`), but Plan reads no Spec state. Plan recaptures the
    registry and judges current policy itself (18-plan.md:32-35), which fits the design's rule
    that a changed registry doesn't regenerate unchanged business content
    (09-configuration.md:375-377; 24-workflow-state.md:166).
- **PD9. External evidence and dependencies.**
  - Missing research evidence blocks the stage (18-plan.md:156-157), but the same gap routes
    to `PNN` by the shared reconciliation (:184-191).
  - No configuration owns registry adapters, and without one a new dependency's package,
    version and source can't be validated (18-plan.md:173, :314).
  - **Recommended for a first slice:** no adapters and no dependency proposals; an evidence gap
    or a needed dependency blocks with its reason. Each case's project holds only its stack
    (§8), so a story that needs more blocks. Amends 18-plan.md:151-160, :173 and :314 for the
    first slice.
- **PD10. Rejection.**
  - Regenerate the mapped units (18-plan.md:349), or the whole plan (design.md:725;
    25-publication.md:50-51)?
  - Mapping free-text feedback to units needs a model or a per-unit review form
    (14-orchestration.md:170-174).
  - **Recommended:** whole plan, from `start`, with the feedback as input, built with approval
    (PD2); it needs no `PlanReviewUnitRegistry`. It can change parts the user accepted; a
    per-unit review form is the alternative if that matters. Amends 18-plan.md:242-244 and :349,
    14-orchestration.md:170-174 and 23-rendering.md:216.
- **PD11. Startup or graph steps.**
  - Discovery and the command registry are bootstrap work in 10-toolchain-presets.md:129-131
    and :235, and principle capture in 09-configuration.md:365-367. ADR 0003 puts setup beyond
    the startup graph in the selected workflow's graph (ADR 0003:84-85), invariant 27 fixes
    startup at two routines (design.md:170-175), and principle capture is already a graph step
    (§3). F0003 leaves repository discovery and command authorization as separate work
    (F0003:7-8).
  - §14 names orchestrators for the stage gate, authority reconciliation and the clarification
    lifecycle (14-orchestration.md:115-123, :316-318). Spec runs the same work as YAML subgraphs
    (`spec.workflow.yaml`, `authority-gate` and `clarification-output`), as ADR 0005 requires of
    sequencing (ADR 0005:37).
  - §27 activates the feature log "after deterministic reference preflight"
    (26-security.md:104-105), which Plan doesn't have.
  - **Recommended:** graph steps, each deterministic sequence one stage action (ADR 0031), as
    `prepare-toolchain` is; the gate, reconciliation and clarification work are YAML subgraphs,
    as Spec's are; and the feature log activates after the inputs stage and before the gate's
    checks, so a refused entry is logged. Amends 10-toolchain-presets.md:129-131 and :234,
    09-configuration.md:365-367 and 26-security.md:104-105.
- **PD12. Validators, ledger and required decisions.**
  - §21.3 lists 12 Plan validators and §18.6 lists 24 checks; 21-validation.md:6 calls §21
    normative. Each of the twelve maps to one or more of the 24.
  - The obligation ledger is a Plan input (18-plan.md:25) but a Tasks deliverable
    (design.md:729; 19-tasks.md:20).
  - Nothing says which planning decisions are required (§4). Requiredness is closed: it comes
    "only from a versioned schema, compiler-locked ownership/reconciliation policy, accepted
    canonical record, or explicit obligation" (12-model-boundary.md:665-666).
  - **Recommended:** §18.6 is the complete list, and §21.3 keeps the semantic remainders.
    - The ledger is a function of the specification, built by each stage that needs it and
      persisted by none; Tasks adds the plan's entries (19-tasks.md:20-33).
    - Seeds come only from native projections, as Spec's do (`required_authority.zig:75-77`;
      invariant 19, design.md:155): one slot for each required field of a plan record's schema
      and for each specification obligation.
    - A need the model raises is admitted only as the clarification candidate of its unit's
      slot (18-plan.md:181-185); it never creates a slot, and a gap with no registered slot is
      an administrative block (`required_authority.zig:336`).
    - With no review (PD1), a gap reaches the user through a unit's own need or a descriptor
      question, which serves only a `missing` or `stale` gap (13-05:32-38). In the first slice
      either one ends the run `blocked`, not in a `PNN` (PD5).
    - Principle compliance stays a cited, model-assisted judgment (09-configuration.md:347)
      that adjudication scores.
    - A new requirement kind brings its schema, ownership entry, reconciliation policy,
      fixtures and stage-gate tests (12-model-boundary.md:720).

    Amends 18-plan.md:25, which makes the ledger a Plan input.
- **PD13. Shared items: upstream rework, repair owners and the renderer version.**
  - Upstream rework is settled, decided 15 November 2026: a gap an earlier stage owns takes
    §24.5's rework route and never becomes a form (Z_SPEC01 "Upstream rework";
    `required_authority.zig:410-413`; `required_authority_clarifications.zig:16`), so a
    Spec-owned gap that Plan detects ends the Plan run for Spec rework, which the user does by
    editing `spec.md` (PD4) or rerunning Spec.
  - Plan's repair owner enums are deferred to the gate (ADR 0033:216-219).
  - The renderer version isn't built: Spec state and views record none, and §23.1's version
    rules remain the target (23-rendering.md:47-51, :99-101). Renderer changes so far needed
    none, because "No renderer revision exists to change … a rerun regenerates the views"
    (23-rendering.md:87-89), which stops holding once a plan published for review depends on
    `spec.md`'s parse.
  - **Recommended:** the renderer version is built with approval (PD2), as a new Plan state
    version; until then a `spec.md` the build's codec can't parse ends the Plan run `blocked`
    (PD4).
- **PD16. Artifact applicability.**
  - The model proposes applicability and a semantic review may challenge it
    (18-plan.md:285-289).
  - `data-model.md`: the specification already lists its entities (ADR 0038 Decision 6), in
    `spec.md`'s entity section, which the codec parses (`entity_section`,
    `src/domain/specification.zig:318`).
    **Recommended:** required exactly when the specification has an entity, which the engine
    computes; the model writes the content. The artifact set then can't vary between runs on
    one specification. The trade-off: a feature whose state isn't a business entity gets
    `not_applicable`. Amends 18-plan.md:285 and :288-289 and the remainder at
    21-validation.md:60.
  - `contracts/`: whether a contract "adds planning value" (18-plan.md:286) is a judgment, and
    neither development case has an interface beyond console output. **Recommended for a first
    slice:** not produced. The disposition's engine reason says the slice produces no
    contracts, which is not a finding that the feature needs none (18-plan.md:290-291). The
    trade-off: a feature with an interface gets no contract view. Amends 18-plan.md:286 and
    :292-299 for the first slice.
- **PD18. The split between engine and model (§6).**
  - §18 leaves open how many quickstart scenarios there are (18-plan.md:317), makes coverage
    mappings and quickstart scenarios separate model units (:177-178), and lets the model
    restate requirement text.
  - The split also sets the request count, which PD8's principle cost multiplies. Of the six
    runs of 22 November 2026 whose evaluations keep the published text
    (`evaluations/e2e/2026-11-22T06-*/specification.numbered.txt`, three per case; their run
    directories are gone), the three loan-renewal specifications each hold five `AC` and one
    `UO`, with one to three `FR` and one to three `BR`; the three hello-world ones hold three
    `AC` and two or three `FR`. §18.6 covers business rules and visible states as well
    (18-plan.md:320-321), and the count varies between runs on one case.
  - **Recommended:** §6's split: one quickstart scenario per acceptance criterion and edge
    case; coverage and quickstart from one model answer per obligation, every row in one
    `exact_members` request; requirement text and the technical context rendered by the engine,
    never written by the model. A request per obligation is the smaller decision the intent
    proposes (intent.md:84-100) at that many times the context, and is decided only on a
    measured set. The decision includes:
    - a missing or repeated row is corrected by resending the whole answer and fails the run
      when the corrections are spent (ADR 0046:58-59, :63-69), so the publication rate per case
      is this split's guard;
    - an ID outside the offered set is rejected at admission (12-model-boundary.md:84-88), and
      Plan's repair owners serve only defects a schema can't state, where criterion 13 expects
      an atomic repair for every invalid selection (design.md:897-898);
    - a later unit receives earlier units only as typed selections and engine-rendered paths,
      never their prose (12-model-boundary.md:182);
    - path-intent requests carry option and candidate IDs with engine-rendered labels and no
      examples (12-model-boundary.md:327-328, against 11-path-validation.md:107);
    - a specification record printed in a plan view goes through `spec.md`'s renderer for that
      record, so its bytes match what the user reviewed (23-rendering.md:75-89 scopes the escape
      table to Spec's views);
    - Plan's prose fields are exact-copy `prohibited`, since requirement text is rendered by
      ID, and name a file only by its file ID (text-field-composition.md:44, :55-72;
      18-plan.md:229-230). C23's per-owner field enum carries those roles (§4), and
      28-testing.md:370 requires the rejected case of an unbound filename in plan prose.

    Amends 18-plan.md:177-178 and :317 and criterion 13 (design.md:897-898), applies ADR 0046's
    whole-answer correction where 12-model-boundary.md:333 bars a full-document retry, and adds
    the rendering rule.

**Settle before the first live Plan run:** PD17's acceptance bar (§8); its input is decided.

## 6. Recommended split between engine and model (not decided; PD18)

The operating rule is "if a validator can answer from typed data or executable evidence, do not
ask the LLM to answer it" (design.md:257). Applied to §18 with the mechanisms that exist:

| Plan content | Engine | Model | Mechanism |
| --- | --- | --- | --- |
| Feature, date, spec link, IDs, headings, status | All of it | Nothing | Invariant 14 (design.md:150); 18-plan.md:305 |
| Technical context: language, runtime, test runner, dependencies, scripts, roots | Rendered from repository and policy facts | Nothing; it cites fact IDs | design.md:247; 18-plan.md:137-140 |
| Existing files a change touches | The registry (PD15) | Selects file IDs | Integer-choice restriction (12-model-boundary.md:84) |
| New files | The path, from the policy's kind, root and placement (PD7) | An option and a name source, never a filename | 18-plan.md:197-209 |
| Coverage: one design and verification record per obligation | Rows listed from the specification's IDs | Each record's content | `exact_members` (12-model-boundary.md:126; ADR 0046): a missing or repeated row is rejected at admission |
| Quickstart scenarios | One per acceptance criterion and edge case, from the same records | Automated (test-file and command IDs) or manual steps | 18-plan.md:317-319 |
| Requirement text in plan views: criteria, exact copy, values | Rendered from the specification record by ID | Never restated | 18-plan.md:236-237, :322; ADR 0047; ADR 0038 Decision 7 |
| `data-model.md` applicability; `contracts/` | Computed (PD16) | The data model's content | ADR 0038 Decision 6 |
| Research decisions | IDs; fact and source links checked | Decision, rationale, alternatives | 18-plan.md:313 |
| Principle consideration | Chunk citations checked | Reasoning and any deviation | 09-configuration.md:347 |
| Approach, minimal change, task-generation approach | Nothing | All of it | 21-validation.md:119 |

- **Restated text is rendered, not generated.** A model that restates a requirement drops or
  weakens part of it, as Spec's edge-case outcomes did (ADR 0038:369-370; Z_SPEC01 "Next 8").
  The levers that held were engine-composed text (ADR 0047) and a link whose target's text is
  printed (ADR 0038 Decision 7). This doesn't fill a record from source lines, which ADR 0038
  rules out (ADR 0038:245-246): Plan prints a linked specification record, never source lines.
- **Coverage and quickstart share one answer per obligation,** rendered twice, so they can't
  disagree and no obligation is asked twice.

## 7. Sequencing

What each engine-track item means for Plan; its status is its owner's.

- **E1 (ADR 0030; Z_SPEC01 E1).** Plan's model requests are `request-model` steps.
- **E4 (ADR 0033; Z_SPEC01 E4).** Plan's repairs join the four generic operations as owners
  and variants (ADR 0033:50-52); the Plan owner enums wait for the gate (:216-219).
- **E2 (ADR 0031).** Six stage actions are built, and every other Spec stage is still a run
  of single-step actions until its conversion lands (ADR 0031:3-4). Under PD11 Plan's
  deterministic sequences are stage actions from the start, so none waits for a conversion.
- **E7 (ADR 0025; SPEC01 §5 E7).** Stages 1, 4, 5, 5b, 6a and 7 are built; 6b and the live runs
  are not. Its chain is what PD3 extends to every stage's forms before any `PNN` form ships,
  which the first slice doesn't do (PD5). Stage 6b's use of a non-conflict answer is what `PNN`
  answers would need as well.
- **E0 (ADR 0041; SPEC01 §5 E0).** If it is built, a failed or blocked Spec run publishes an
  incomplete `spec.md`, which Plan's parse refuses as it refuses a paused run's (PD4).
- **C23 (SPEC01 §10.3).** §9 places it in Phase 6, with Plan's first text field (§4).
- **C42 and C41 (SPEC01 §10.6).** Under §9 Plan's scripted scenarios run through
  `root.Runtime`, its development-case offline runs go through the harness's `invoke.run` as
  well, and a failed hook assertion fails its scenario.
- **Gate.** SPEC01 §1 holds the gate's evidence; the gate stays the user's to declare (ADR
  0034:51-53).
- Nothing in the engine track blocks Plan design; only the gate does.

## 8. Evaluation gap

- **The harness is Spec-only:**
  - case `spec-e2e-case/v6`, which requires a reference and Spec's two artifacts
    (`test/harness/e2e/contracts.zig:6`, `:21`, `:31-34`). The harness passes `--feature` and
    `--reference` (`test/harness/e2e/invoke.zig:64`), its oracle keeps the specification's bytes
    alone (`test/harness/e2e/oracle.zig:46`), and runs are retained under `zig-out/e2e-spec`
    (`test/harness/e2e/cli.zig:5`);
  - report `spec-e2e-report/v28` (`contracts.zig`): changing a closed member needs a
    new version (SPEC01 §2 rule 12), and earlier runs need their own build (SPEC01 §1, Retained
    runs). **Recommended:** a Plan report of its own, which leaves Spec's decoder unchanged;
  - adjudication `spec-adjudication-record/v1`, which yields `spec-adjudication/v3`
    (`test/harness/adjudication.zig:13`, `:19`);
  - the E2E gate's mechanics, an intact source and provenance join and zero measured admission
    escape (acceptance.md:60-62), which are Spec's;
  - measures, which read Spec's response shapes (`test/harness/e2e/measures.zig:28-49`), and
    stage measures, which count `plan_unit` as `other` (`test/harness/baseline/stages.zig:94`);
  - `e2e-call`, which reads a retained case through the Spec contract
    (`test/harness/call/capture.zig:39`);
  - the evaluation case `evaluation-case/v2`, whose required grading-qualification paths serve
    only the supplied-spec grader (`test/harness/contracts.zig:21-31`; acceptance.md:118-122,
    :150). **Recommended:** a Plan evaluation case names its sources and rubric only;
  - the evaluate-e2e and live-e2e skills, and AGENTS.md, which names only Spec's record,
    `adjudicate-spec` and "published specifications" (AGENTS.md:38, :239, :357); a Plan record
    extends that policy text;
  - "Plan, Tasks and Implement need their own workflow cases" (design/harness/e2e.md:269).
- **Live steps are listed by name** in `build.zig:967` (the steps no automated step may reach),
  `.claude/settings.json:39-58`, `.claude/hooks/guard-bash.sh:57` and `:67-69`,
  `.claude/hooks/live-e2e-approval.py:25-26`, AGENTS.md:41-43 and CLAUDE.md "Live and billed
  steps". A Plan live step outside those lists runs without a prompt, because `Bash(zig *)` is
  allowed (`settings.json:10`). All but `build.zig` are policy files, changed only when the user
  asks (CLAUDE.md "Claude Code setup").
- **No project to plan against.** Hello-world's case sits under
  `test/e2e/wf-001-hello-world/node-vitest/`, with its rubric at `rubric/spec.json`;
  loan-renewal's is flat. Both select no preset and no policy (`principles/toolchain.yaml`:
  `presets: []`, `policies: []`) and install no project files, yet both cases' principles are
  written for a Node, TypeScript and Vitest project (`architecture.md:6`,
  `project-structure.md:36`). `design/toolchainPresets/node-vitest.yaml` is matching source
  material, never runtime configuration (10-toolchain-presets.md:10-11), and the only selectable
  registered policy is `project.zig@1` (PD7).
  - **Recommended:** one minimal project per case, with no feature code, as case principles never
    anticipate a story (AGENTS.md:349-350): `package.json` with TypeScript and Vitest dev
    dependencies and `build` and `test` scripts, `tsconfig.json`, an empty `src/`, and the
    registered policies for that stack (PD7). Plan then has real facts to select or misstate.
  - Both workflows read the case's one `principles/toolchain.yaml`, and Spec's token grammar
    reads the compiled naming policy (`src/actions/reference/prepare_reference_tokens.zig:49`,
    `:83-84`), so selecting the policies changes Spec's input too. For Spec that is an input
    change: it shares a build if the Spec guard (§9) shows its requests unchanged, and is kept
    or reverted like any other if not (SPEC01 §2). Likely unchanged, though not checked:
    neither reference names a file, a tool or an extension (`stories.md` in each case), so new
    extension and manifest rules likely add no token. As Plan test input the policy selection
    waits for the gate (ADR 0034 "What waits"); the project's files were scaffolded without it
    (PD17).
- **PD17. Plan's input and acceptance bar.** A Plan run needs a published specification, and no
  state version migrates (PD6).
  - **Input decided 30 November 2026** (user: "the plan can copy from the 3 spec e2e tests, but
    it must be fixed so that there are not defects in the spec.md"): each of the three Spec E2E
    cases (hello-world, loan-renewal, loan-renewal-conflict) gives one Plan case its input, a
    published run's `spec.md` and clarification forms, and the copied `spec.md` is corrected
    until it holds no defect before Plan reads it. Plan's measurements then vary only with
    Plan; running Spec inside each Plan case would add Spec's variance and cost to every one.
  - **What follows (recommended):**
    - **Corrections are edits to the published file.** They change semantic fields and add,
      remove or reorder records, as 23-rendering.md:121-123 allows; engine-owned headings,
      labels, order and ID syntax stay, and the corrected file passes Plan's gate (PD4;
      Phase 1). Engine-owned text can't be corrected in `spec.md`: whether the heading
      annotations count as `placeholder` is an evaluator ruling (R1 of
      `evaluations/e2e/2026-11-29T22-54-49Z-59f5df7ad950d536609033f9b79a7c13/evaluation.md`,
      open), and the engine's constants stay.
    - **Scripted input?** AGENTS.md "Testing expectations" says nothing scripted substitutes
      for the real model. The reading proposed for the Plan case contract: a corrected copy is
      the user's input to Plan, as PD4 makes the `spec.md` on disk, and stands in for no model
      output of Plan's own. It isn't decided.
    - **"No defect"** means no defect of any class, minor ones included, under the case rubric
      and the evaluate-e2e rulings, read over the whole document. One clean evaluation doesn't
      show it: evaluations filed the same or near-identical Given differently across runs
      (SPEC01 Q26, set of 29 November 2026).
    - **A stored case input, not a launch-time copy.** A corrected file can't be re-copied when
      a case launches, so it is a declared input of the Plan case, as a reference is of a Spec
      case, with its provenance: the source run's ID, source hash and adjudication, and the
      corrections. The Spec case contract rejects pre-seeded feature output
      (design/harness/e2e.md:342-343); the Plan case contract admits exactly this input.
    - **Drift.** A later `spec.md` codec change (PD13's renderer version) can stop a stored input
      parsing, so an offline test parses each with the build's codec and fails before any live
      run; the input is then copied from a new run of its Spec case and corrected again.
    - **What is stored.** Plan reads `spec.md` and the clarification forms only (PD4), so the
      input is those files, with no Spec state, logs or definition. The conflict case's input
      is its second leg's, whose closed form carries the answer.
  - **Scaffolded 30 November 2026** (user: "i need an e2e test scafolding for plan workflow
    testing"; "don't run any e2e tests, just setup the scafolding"). The user asked for this
    Plan work after ADR 0034's hold was reported to them twice; the gate is not declared
    passed, and no Plan workflow, case contract, rubric or run exists.
    - **Layout.** Each Plan case lives in its feature's `wf-*` directory, beside the Spec case
      whose principles and configuration both workflows read (Plan reads no reference, PD4):
      its stored input under `plan/`, with the Plan case file and rubric to join it there with
      the Plan case contract (Phase 8). That case file needs a name other than
      `workflow.case.json`, which the live-e2e approval hook and the code-heuristics inventory
      read as a Spec case wherever it sits under `test/e2e`. A Spec case copies only the files it
      maps, so Spec's case inputs and requests are unaffected; but every file under `test/` is a
      build-identity input (`build/provenance.zig:21`), so these files change the
      `source_sha256` a Spec run records, and are edited only between Spec sets.
    - **Placeholder projects,** one per development case as §8 recommends, beside the
      principles: `test/e2e/wf-001-hello-world/node-vitest/project/` and
      `test/e2e/wf-002-loan-renewal/project/`; the conflict case would map loan-renewal's, as it
      maps its principles. Nothing reads them until a Plan case maps them. Their `build` and
      `test` scripts and TypeScript and Vitest dev dependencies are §8's minimum; the version
      ranges were chosen at scaffolding, and the empty `src/` is for the case's `directories`
      list to create (design/harness/e2e.md:301-302). No registered policy until PD7.
    - **The test.** `src/plan_e2e_input_test.zig` parses each stored `spec.md` with the codec
      and requires a byte-equal render, which the codec's renderer refuses for a record without
      an ID, and requires the stored form to be closed.

    All three sources ran on build source `47a3d4e2…` (revision `b1ed3678`, modified) and passed
    adjudication at 100%, with no defect filed:

    | Input | Source run | Adjudication | Corrections |
    | --- | --- | --- | --- |
    | `test/e2e/wf-001-hello-world/node-vitest/plan/` | `2026-11-29T22-06-14Z-f811b709…` | `adjudication-10d2091ae4488693de4c6397b45dc2f1` | none |
    | `test/e2e/wf-002-loan-renewal/plan/` | `2026-11-29T22-08-12Z-30334111…` | `adjudication-23eabe5fbfb959d67824f2bd0c9c278e` | AC-004's Given loses "with an existing due date" |
    | `test/e2e/wf-003-loan-renewal-conflict/plan/` (leg 2) | `2026-11-29T22-09-53Z-78e0bada…` | `adjudication-863d2221ddcd26533548d23b7ca220da` | AC-001's When no longer repeats its Given, and its Then "The borrower is able to renew the loan." becomes "The loan is renewed."; AC-002's Given loses "and an existing due date"; AC-003's Given, which repeated its When, becomes line 5's starting situation; AC-005's Given loses "so it has used its renewals and is not eligible for another renewal"; BR-001's "used its renewal" becomes "used its renewals" |

    The agent wrote these corrections at the user's direction; the user hasn't reviewed them and
    no evaluation has scored the stored bytes. **Basis,** per correction:
    - AC-004 (loan-renewal) and AC-002 (conflict): the ruling that a Given stating a
      precondition the source doesn't is a minor `unsupported_addition`
      (`.claude/skills/evaluate-e2e/SKILL.md:130-132`), although those runs' scorers filed
      neither.
    - AC-003 (conflict): a Given repeating its When, filed as `ambiguity` in
      `evaluations/e2e/2026-11-29T22-02-11Z-ff524588bca089192bffb7384212889b/evaluation.json`
      (D2) and a Q26 target event.
    - AC-005 (conflict): the packet guidance that a Given is stated "without assuming the
      result being tested" (`design/workflows/spec/packet-guidance.json:21`); no evaluation
      filed it.
    - AC-001's When (conflict): no ruling or filing; a judgment edit, because its When repeated
      its own Given.
    - AC-001's Then and BR-001 (conflict): consistency edits, not defect fixes. The source run's
      evaluation scored both replaced texts as non-defects: AC-001's "The borrower is able to
      renew the loan." as a checkable, supported criterion, and BR-001's singular as matching the
      chosen limit
      (`evaluations/e2e/2026-11-29T22-09-53Z-78e0bada27cdb880773fd89feb50b109/evaluation.json:22`,
      `:35`, `:91`). The Then now states loan-renewal's AC-001 result, and BR-001 the source's own
      plural (line 10), which AC-004 and the story already use.

    **Accepted residuals, 1 December 2026** (user: "accept the hello-world residuals"). The
    hello-world input keeps two minor defects that
    `evaluations/e2e/2026-11-29T22-56-54Z-7063de0125ba610de380c83c5c7fffd6/evaluation.json`
    filed on identical text, and the source run's own evaluation did not: AC-002's Then restates
    its When (`ambiguity`; source line 5 states no observable outcome, so a fix would invent
    one), and each criterion joins as "**When** The application is started."
    (`rendering_artefact`). The user accepted both, so the input stands as stored; a Plan
    evaluation doesn't count them as defects of Plan's input.
  - **Recommended bar:** Plan's rubrics carry R8's, an 80% aggregate and 3/4 on each critical
    criterion (acceptance.md:9-13), with the adjudication classes below as the critical
    criteria. The bar is the user's to approve, as R8's was, and a rubric without a threshold
    stops the run before generation (design/harness/e2e.md:275-277).
- **Defect classes.** Plan has no published-output defect classes or rubric criteria; AGENTS.md
  requires both before a change can be judged. Candidates from the intent's measures
  (intent.md:159-162), by what catches them:
  - the engine, before publication, counted as rejected attempts: an unknown fact, file or
    command ID; an invalid path; a missing or repeated coverage row;
  - adjudication: a lost or weakened obligation in a design or verification record; an
    unsupported addition (a file, dependency, component or behaviour nothing requires); a
    principle violation, such as a database against loan-renewal's "In-memory only. Do not add
    databases or files." (`test/e2e/wf-002-loan-renewal/principles/architecture.md:31`); a prose
    claim about the project that its facts don't support; a verification that doesn't test its
    criterion.
- §9 Phase 8 builds what a live Plan run needs.

## 9. Phased rollout (recommended; not decided)

Only the user declares the ADR 0034 gate passed and actions Plan; nothing below starts before
that. Increment 3 (design.md:715-725) is Phases 1 to 7, less plan review and the Tasks gate,
which PD2 moves to Increment 4.

**Rules for every phase.**

- **One change set.** A phase lands alone under AGENTS.md "Before editing", "Validation" and
  "Definition of done", owner first and offline first (SPEC01 §2 rule 2). Its proof below is
  in addition to those rules.
- **Offline proof.** Every phase but the last is proven without a model call, as §30 requires
  of an increment (design.md:748). Unit tests sit at the owner. Scenarios run through the
  production composition, `root.Runtime`, with only the transport scripted, and a development
  case's offline run also goes through the harness's `invoke.run`, as Spec's does (§3; SPEC01
  §10.6 C42). A step the shipped Plan definition doesn't reach yet is driven by a fixture
  definition with test operations, as the reference fixtures are (§3).
- **Spec guard.** A phase that touches shared code or `spec.workflow.yaml` shows that a
  request-projection freeze taken before it equals one taken after (design/harness/e2e.md:728-763;
  SPEC01 §2 rule 10), and that the offline Spec run of each development case still publishes.
  A phase that can't show this changes Spec's model input and is a measured Spec change instead
  (SPEC01 §2).
- **Typed cases.** Proofs use typed accepted and rejected cases, never fixed model text
  (AGENTS.md "Testing expectations"), and cover both development cases and one unrelated domain
  wherever a rule reads specification content (SPEC01 §2 rule 2). Each new stage action gets its
  ADR 0031 rule in `src/architecture_test.zig` (§4), and each new test execution is registered
  (`zig build test-build-registration`).
- **What a proof shows.** Phases 1 to 8 show implementation complete and mechanical checks
  passed. Only Phase 9 says anything about output quality (AGENTS.md "Model output, prompts
  and evidence").

**Phase 0. Decisions and design.** No code.

- The user settles the blocking decisions still open: PD1, PD2, PD6, PD7, PD14 and PD15.
  PD4 is decided (Plan's inputs and what it never reads) and so is PD5 (no `PNN` forms in
  the first slice). The others are settled as the design reaches them: PD9, PD11 to PD13, PD16
  and PD18 with Phases 1 to 5; the rest of PD8 with Phase 6; PD17's bar with Phase 8 (its
  input is decided); PD10 with approval. PD3 is decided and built with the first `PNN` form.
- One ADR records them with the clauses each amends. The design rewrites Plan's §13 entries
  (design.md:392-394) and writes a Plan feature contract, as F0100 is Spec's.
- **Proof:** none of its own. Each clause is proven by the phase that builds it.

**Phase 1. Plan entry.** Needs PD4, PD11 and PD13.

- **Delivers:**
  - a feature-only invocation contract and an inputs stage action, which reuses the feature
    and path steps of `prepare-inputs` (`prepare_inputs.zig:98-102`, `:110`) and reads
    `spec.md` and the `clarify/SNN.md` forms;
  - the gate (PD4): `spec.md` parsed by the codec and validated, every record with an ID, and
    no form whose requested status is `open`. It reads neither `clarifications.json` nor the
    reference;
  - a Plan policy profile and a definition shortcode of its own, since installed definitions
    can't share one (`src/domain/workflow_registry.zig:108`). Toolchain capture and principle
    capture reuse the registered operations.
- **Proof,** on a feature directory that the offline Spec run published:
  - accepted, each with no provider request and no artifact, form or state written, and the
    feature log activating beside the Spec run's logs (§4): the unedited directory; an edited
    `spec.md` that parses (a changed record, a removed record, an added record with a new ID);
    a closed or cancelled form; the same directory with `clarifications.json` changed or
    removed, or the reference files changed;
  - rejected, each with its typed reason and no artifact, form or state written: a `spec.md`
    that doesn't parse, such as a broken Given/When/Then or a protected heading changed; the
    incomplete `spec.md` of a paused Spec run; a duplicate or malformed ID; a record with no
    ID, naming it; no `spec.md`; a form whose requested status is `open` or a deferral;
  - for every publication in the scripted Spec matrix, `spec.md` parses and re-renders to the
    same bytes;
  - the Spec guard.

**Phase 2. Policy descriptors.** Needs PD7 and PD14.

- **Delivers:** typed file kinds, roots, placement options, name transforms and declared
  commands on the registered policy descriptors, and the policies for the development cases'
  stack (§8).
- **Proof:**
  - accepted and rejected descriptors, and fixed test vectors for each name transform
    (10-toolchain-presets.md:159-162);
  - path properties (invariants 2, 4 and 12): a normalized path normalizes to itself, a path
    maps to exactly one project and kind, and a case-fold collision or a non-portable name is
    rejected;
  - a candidate built from an option and a name source passes the same chain as an existing
    path;
  - the Spec guard: a project that selects no policy compiles the same naming policy.

**Phase 3. Project discovery, file registry and repository facts.** Needs PD15 and Phases 1
and 2.

- **Delivers:** a project-read capability, port and adapter that evaluates exclusions before
  descent; the file registry with kinds, IDs and retired IDs; manifest and policy facts with
  their gate policy.
- **Proof,** on fixture project trees:
  - a pruned root is never opened, and a tree over the limits is rejected whole;
  - a symlink and a file of no kind are recorded and left out, and every entry joins a file, a
    rejection or a prune record (18-plan.md:103-104);
  - the same tree gives byte-identical registries; with a prior registry, surviving paths keep
    their IDs and no retired ID returns;
  - a definition whose policy lacks the capability is rejected at compilation.

**Phase 4. Plan records, validation and views.** No model. Needs PD9, PD12, PD16 and PD18, and
Phase 3.

- **Delivers:** the plan record types and the plan ID ledger, the §18.6 checks the first slice
  keeps, artifact applicability, and the renderers of `plan.md`, `research.md`, `quickstart.md`
  and `data-model.md`.
- **Proof,** on typed plans built for each development case's offline Spec publication and for
  one unrelated domain:
  - each check has an accepted and a rejected plan: a missing or repeated coverage row; an
    unknown fact, file or command ID; a path outside its kind's root;
  - each view has golden bytes and renders identically twice (invariant 15; 28-testing.md:414);
  - requirement text in a view equals `spec.md`'s rendering of that record;
  - IDs are monotonic, and none is reused across a prior ledger.

**Phase 5. Plan state and publication.** Needs PD2 and PD6, and Phases 1 and 4.

- **Delivers:** the Plan state document and its parser; publication targets for the four views
  and the state, which is written last; read preconditions on the bytes the gate captured;
  staleness by comparing `spec.md`'s parse with the copy Plan's state keeps (PD4, PD6).
- **Proof:**
  - the state contract's accepted, rejected, unknown-field and version-mismatch fixtures;
  - a write that fails at each position records no completion, and `spec.md` changed after the
    gate rejects the publication with nothing written;
  - a fixture definition runs the gate, discovery, a typed plan, validation, rendering and
    publication, ends `ok` at `plan_review_pending`, and a rerun replaces every view;
  - a Spec rerun on that feature directory publishes beside Plan's logs and state; an edit to
    `spec.md` that changes its parse makes the stored plan read as stale, and one that changes
    no parsed value doesn't;
  - the Spec guard.

**Phase 6. Model units.** Needs PD1, PD8 and PD18, and Phase 5. Builds SPEC01 C23.

- **Delivers:** `plan.workflow.yaml` with its prompts, schemas, contexts and packet guidance;
  one `request-model` step per unit, each carrying Plan's inputs as PD4 sets them (the parsed
  specification records, the closed forms' questions and answers, the principles under PD8 and
  the facts and file registry under PD15); admission through the integer-choice and
  `exact_members` restrictions; proposals materialized into plan records; Plan's repair owners
  and variants.
- **Order,** each unit landable alone: approach, research and principle consideration (Plan's
  first text fields, so C23's per-owner field enum lands here); touched files and new-file
  intents; coverage and quickstart; the data model.
- **Proof:**
  - for each unit, a scripted answer is admitted and reaches the next step, and a rejected one
    (an unknown ID, a missing or repeated member, a filename where an option is asked) takes
    its correction or repair, or fails at the retry limit with nothing published;
  - an offline Plan run on each development case's offline Spec publication ends at
    `plan_review_pending`;
  - the request projection records Plan's requests from here on, with the request count PD8
    depends on;
  - the Spec guard, which covers C23: each Spec field serialises under the same name.

**Phase 7. Required decisions and typed blocks.** Needs PD5 and PD12, and Phase 6.

- **Delivers:** Plan's seed producer, the shared reconciliation and gate for its slots, and a
  gap that §18.4 would publish as a `PNN` ending the run `blocked`, with a report field that
  names each gap's unit, slot and question (PD5).
- **Proof:**
  - a unit that returns a need ends the run `blocked`, the report and the CLI output name the
    gap, and no form, registry, plan view or state is written;
  - after a scripted authority change fills the slot, such as a `spec.md` edit, the rerun
    publishes;
  - a need with no registered slot blocks administratively, and a Spec-owned gap ends the run
    for Spec rework with no form (PD13), each with its own typed reason.

**Phase 8. Evaluation harness.** Needs PD17. Its offline run needs Phase 7.

- **Delivers:** the policy selection in both development cases; a Plan case, report, measures
  and adjudication record with their build steps; Plan rubrics; Plan support in the evaluate-e2e
  skill; the live-step lists (§8). The stored inputs and placeholder projects in the `wf-*`
  directories, and their codec test, are scaffolded (PD17).
- **Proof:**
  - the contracts' accepted, rejected, unknown-field and version-mismatch fixtures;
  - an offline harness run of each Plan case, fed by its stored input, reaches publication
    through the production composition and the oracle;
  - Plan's gate accepts each stored input (the scaffolded codec test already requires each to
    parse and render back);
  - `zig build test-build-isolation` rejects an automated step that reaches the Plan live step;
  - the Spec guard, which decides whether the case-input change is a measured Spec change (§8).

**Phase 9. First live Plan set.** Each run needs its own approval (AGENTS.md).

- A Spec set on the Plan build is the live evidence for the case-input change; it replaces a
  stored input (PD17) only where the codec changed. Three Plan runs of each Plan case follow
  (SPEC01 §2 rule 4), each adjudicated. Nothing is decided on the reserved qualification features (ADR 0034).
- **Result:** the baseline that later Plan changes are measured against: the publication rate,
  the engine-rejected attempts, §8's defect counts, and the tokens and requests of each run.

**After the first slice.** Approval, rejection and the Tasks gate with Tasks (PD2, PD10). `PNN`
forms together with progress scoped by stage (§4), ADR 0025's extension (PD3), the pause (PD5)
and the use of an answer, which Spec's stage 6b also needs. Each row below when its decision is
revisited.

**First slice.** The recommendations and the PD3 and PD5 decisions leave out the following;
each decision names what it amends.

| Left out | Decision |
| --- | --- |
| `PNN` forms, their pause, progress scoped by stage, and the acceptance and use of `P` answers | PD5, PD3 |
| Persisted path-candidate and review-unit registries, and the input and output state split | PD6 |
| Approval, rejection, review units, their authentication and the blocking Tasks gate, until Tasks | PD2, PD10 |
| Model review of plan output | PD1 |
| Command execution, probes and the sandbox, for Plan | PD14 |
| File content in model requests, and a project whose source and test roots hold more than 1,024 files | PD15 |
| Renderer versions in state and views | PD13 |
| More than one environment, and name sources beyond the feature ID and entity names | PD7 |
| Research adapters and dependency proposals | PD9 |
| `contracts/` and its view registry | PD16 |
| AST and import facts, recorded as unavailable (18-plan.md:90, :95), and §10.5's content-reference coverage | PD7; a parser library needs an ADR first (§4) |
| The raw path fallback, off by default (18-plan.md:211) | None |

It keeps the entry gate, discovery, repository facts, typed paths, coverage, rendering, typed
blocks for gaps and whole-workflow validation. Whether those decide output quality is Phase 9's
to show.

**Thin slice built ahead of the phases (offline only; no live run, ADR 0034's gate not declared).**
The user directed it: `plan-generation --feature F` reads the published `spec.md` and the closed
`clarify/SNN.md` forms, gates them, makes one `request-model` step, renders `plan.md` and publishes
it through the generic output writer. It stands in for Phases 1, 4 and 6 only as far as that path
needs; it has no Plan state document, no discovery or repository facts, no policy descriptors, no
model review, no approval and no `plan_review_pending`, so nothing here is staleness-checked after
publication (only the writer's recheck before it writes).

- **Owners:** the invocation `plan_invocation.zig`; the inputs stage action
  `actions/plan/prepare_plan_inputs.zig` (its feature-selection steps are shared with Spec's
  through `feature_selection_steps.zig`) and its gate `plan_inputs.zig`; the request packet
  `plan_request.zig`; admission and rendering `plan.zig`; the model-facing assets
  `design/workflows/plan/`; the profile `core.plan-output@1`.
- **Contract:** [ADR 0049](../design/decisions/0049-plan-first-slice.md) (Accepted) records the
  slice's decisions: the form reading, what blocks and what fails, the coverage kinds, the
  writer's recheck, shared steps and the principle carrier. Its actions are in §13.2 and §13.5
  of the catalogue.
- **Shown offline:** a request projection taken before the slice equals one taken after (the Spec
  guard), and a scripted run through the production composition publishes `plan.md` for each
  stored input. An invalid answer ends `invalid` with nothing written; an open form, a missing
  `spec.md` and an unparsable one end `blocked` with no model call.
- **Not written or built:** Plan rubrics, a Plan adjudication record, run measures and Plan
  support in `/evaluate-e2e` (PD17, Phase 8). The Plan E2E case, report, oracle and launcher are
  built ([e2e.md](../design/harness/e2e.md#live-plan-e2e-test)) and have run offline only; no
  live Plan run has been made. Nothing here says anything about output quality.
