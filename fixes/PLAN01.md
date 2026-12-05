# PLAN01 — Plan workflow intent and feasibility

The Plan workflow's intent, a feasibility assessment of building it on the current engine, the
decisions it needs and the phases that would deliver it ([convention](README.md)).
The user actioned Plan on 3 December 2026 under [ADR 0034](../design/decisions/0034-spec-quality-gate.md)
"Who decides", without declaring its gate passed; [SPEC02](SPEC02.md) §1 records the gate's status. This record is research: it amends no
contract, and no **Recommended** item below is a decision, except PD3, PD4 and PD5, which the
user decided on 29 November 2026, PD17's input, decided on 30 November 2026 (each below), and
PD1, PD2, PD6, PD7, PD14 and PD15, which the user decided on 3 December 2026 when actioning Plan
([ADR 0050](../design/decisions/0050-plan-design-decisions.md) records them). On 4 December 2026
the user ruled the engine tech-stack agnostic, with the toolchain as its facade to a stack
([ADR 0051](../design/decisions/0051-stack-agnostic-engine.md)), which amends PD7; the same day
the user decided PD11, PD13 and PD14's manifest facts, and Phase 2's first-form rules, as
recommended (ADR 0050 Decisions 4, 5, 7 and 8). On 5 December 2026 the user decided Phase 3's
roots, excluded folders, limits, ID allocator, shared walker and facts, with PD12's gate
policies left to the Tasks gate, and that the configuration names no source path and, for
Plan, the engine no source-control folder (ADR 0050 Decisions 4, 6 and 9); and, in this
record, that Phase 6 installs the design preset in the cases (§9). The same day the user
accepted §6's next form of the plan with that day's recommendations for PD9, PD16 and PD19
(ADR 0050 Decisions 10 to 13), and then this record's recommendations for the items those
decisions left open, the rest of PD9, PD12's checks and the amendment of Decision 12
(Decisions 10 to 14), and then PD9's recommended ruling on what a decision record may settle
(Decision 12).
[ADR 0049](../design/decisions/0049-plan-first-slice.md), accepted 2 December 2026, records the
decisions of the first slice the user had built ahead of the phases (§9), and the user's
decisions of 3 December 2026: that Plan always runs after Spec and that its gate is a preflight
(Decision 2), the row split by the record's role and the printed title and story (Decision 3;
PD18), and PD8, every principle chunk in every Plan request (Decision 7), whose row for each
principle file was built and then removed at the user's request (Decision 3). Every other
recommendation stays undecided until an ADR records it.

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
  §21.6 (21-validation.md:118).
- **Delivery:** design.md §30 Increment 3 (design.md:715-725). Its only exit rule is that an
  increment "must be usable with a fake `LLMProviderInterface` before integrating a real
  provider" (design.md:748).
- **Acceptance:** design.md §31, written for the whole engine. Criteria 9, 10, 13, 19, 20, 22,
  23 and 38 name Plan's work (design.md:842-852, :897-898, :920-943, :950-963, :1037-1040).

## 2. Verdict (22 November 2026; rechecked 29 November and 2 December 2026)

**Feasible on the current engine, not as §18 stands.** The first slice (§9) has since run the
path end to end, offline and live, with no change to Spec's model input.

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
  - keep Plan state, so nothing marks a plan stale once it is published (§4; PD6);
  - record an approval, or authenticate a user for anything but a Spec clarification answer
    (§3).
  - The slice built the rest of the entry path: a feature-only invocation, a gate that reads the
    published `spec.md` and its forms, one model request, `plan.md` and its publication under a
    Plan policy profile (ADR 0049).
  - The §13 catalogue has entries for the slice's six actions (13.2, 13.5). Every other Plan
    action is still "Proposed, no code", to be rewritten when Plan design starts
    (design.md:392-394). The exception is `AuthenticateActorAction`, which §18.1 names
    (18-plan.md:67): it is built for Spec clarifications, and its Plan uses, the edit lease
    (18-plan.md:63) and the review binding, are proposed.
- **The design's blocking conflicts are decided (§5).** The six that blocked design, among them
  whether plan output gets a model review, how approval happens, whether Plan runs commands and
  which existing files the model sees, were decided on 3 December 2026 (ADR 0050).
- **The slice and its first live set exposed gaps no decision covered (§5).** An obligation
  that two records state is designed twice, and the model never sees the records a plan
  doesn't cover (PD18, PD4). A principle that no record states has no place in
  the plan; PD8's row for it was built and removed. Text the user edits reaches the model
  outside §26's untrusted-data rule (PD20). Which repository facts the later gates compare
  waits for the Tasks gate (PD12). Nothing on disk says which `spec.md` a plan was made from
  (PD6). PD18's structure for the duplicated obligation is decided (ADR 0049 Decision 3).
- **Much of the plan could be computed (§6).** Repository facts, IDs, paths, the rows of
  coverage and checks, what artifacts a plan holds and every restated requirement could be
  engine-built, leaving the model the design choices, their rationale and the verification
  methods.
- **A typed form of the plan is decided and not built (ADR 0050 Decisions 10 to 14; §6).** The
  slice's plan is prose that no later stage can read (PD6). The model is to write files,
  contracts, decisions and checks as records, and restate no requirement.
- **Size.** The Spec stage is 17,619 of the engine's 72,381 production Zig lines (29 November
  2026): 8,043 on the generation side (domain, action and application files whose file names
  contain specification or specify), 9,295 on the reference side (file names containing
  reference or source) and 281 whose names contain both. The count covers `src/**/*.zig`
  without `*_test.zig`, `*_test_fixture.zig` or `test_fixtures/`, inline tests included; another
  filter gives a somewhat different figure.
  Plan has no reference side, but needs discovery, file and path policy and its renderers, which
  Spec never had. §4 gives what one new operation costs in shared code. No estimate beyond that
  is made.
- **Plan output can be judged, and the judge's verdicts repeat, but its aggregate score doesn't
  (§8).** A Plan case, rubric, report and adjudication exist, and every judged run of the first
  live set passed. On the two calibration panels the judge failed every plan with a planted
  defect and its verdict never changed between two scorings, while one plan's aggregate moved by
  up to 10.71 points. A set is read by its criterion minimums and defect list, not its
  aggregate. Neither development case has a project for Plan to plan against.
- **It can be delivered in phases that are each proven offline (§9, started 3 December 2026).** Phases 1
  to 5 make no model call, Phases 6 to 8 use a scripted transport, and Phase 9 is the live set
  on the full path. The slice has had a live set of its own (§9 "First live set").

## 3. What exists and is reusable

| Mechanism | State | Evidence |
| --- | --- | --- |
| Multi-workflow selection, compiler, runner | Generic | `src/actions/workflow/parse_workflow_invocation.zig:14-21`; `test/integration/workflow_tests.zig`, test "unrelated workflows do not load toolchain documents even with a toolchain workflow installed"; no `spec-generation` literal outside tests (one inline test, `src/domain/llm_provider_identity.zig:81`); the definition schema holds no Spec member (`design/schemas/workflow-definition-v1.schema.json`) |
| One `request-model` step per model request (E1) | Generic | One step per model request, in an engine-compiled stage order that is "the same for every workflow" and that YAML can't change (ADR 0030:30, :91-92) |
| Model slots | Generic: open configured keys | 09-configuration.md:98, :111-112; the case configuration already holds `design_section_generation` and `implementation` (`test/e2e/wf-001-hello-world/.sddtoolkit.json:10-21`) |
| Integer-choice and exact-member restrictions | Generic; Spec and reference users; a choice set holds at most 1,024 members | 12-model-boundary.md:84, :126, :155 (ADR 0046; ADR 0006); `src/domain/model_result_schema.zig` |
| Generic repair operations and contract variants (E4) | Generic; 12 Specify owners, 28 variants | ADR 0033:44; `src/domain/repair_owner.zig:72-85`. A new owner adds its binding, one `RepairOwner` member with an arm in each owner switch (`repair_owner.zig:104-148`), an arm and a `frozen` row for each generic operation it joins, and its YAML steps (Z_SPEC01 E4; `src/repair_operations_test.zig:215`) |
| Stage actions (E2) | Generic; five Spec stage actions and Plan's inputs stage; side effects `none` or `filesystem_read` only | ADR 0031:3-4, :77; `pub const steps` in `prepare_toolchain`, `prepare_inputs`, `prepare_reference_evidence`, `prepare_reference_tokens`, `accept_clarification_responses` and `prepare_plan_inputs` |
| Required-authority ledger, reconcile, routing, gate | Generic; Plan owns `design_decision` and `policy_predicate`; no Plan seed producer | `src/domain/required_authority.zig:16`, `:94-96`, `:410-413`; seeds only `specification_authority.zig`, `source_preservation.zig` |
| Clarification registry, `PNN` IDs, forms, refresh | Generic for S/P/T; a rejected form of any stage blocks before any model call (E7 stage 1); a valid closed form or `cancel` is authenticated and accepted before refresh, by code that reads no stage (E7 stage 4; PD3); refresh rejects an unauthenticated answer and allocates IDs per stage; the views re-render every stage's forms; progress ignores the stage (§4) | `src/domain/clarification_inputs.zig:27`; `src/domain/clarification_acceptance.zig:11-21`; `src/domain/clarification_refresh.zig:54-61`, `:66-72`, `:100-119`; `src/domain/clarification_views.zig:7-41`; SPEC01 §5 E7 |
| Authentication chain | Built for Spec clarification answers: the invoking OS account, a runner-issued single-use lease, evidence on each response in `state/clarifications.json`; ADR 0025 scopes it to Specify | 13-05:381-497, :422-425; `src/actions/clarification/authenticate_actor.zig`; ADR 0025:6-7, :337-342 (Decisions 1 to 4) |
| Toolchain capture and registered policies | Generic; one engine policy naming only the engine's own files, and each selected preset's declared naming rules, file kinds, placements and commands (ADR 0051; Phase 2) | `src/composition/toolchain_policy_registry.zig`; `src/domain/toolchain.zig`; `src/domain/toolchain_stack.zig`; `src/domain/toolchain_safety.zig` |
| Workspace filesystem policy | Resolved at startup | `runInProjectWithRegistry` in `src/composition/root.zig`; `src/adapters/filesystem/workspace_path_policy.zig:1` |
| Principle capture | Generic, persisted, read by the Spec records request and Plan's request (Z_SPEC01 Q17; ADR 0049 Decision 7); bounded by engine constants | `spec.workflow.yaml` and `plan.workflow.yaml`, step `principles`; `src/domain/specification_principles.zig`; 09-configuration.md:346; 13-01:451-455 |
| `spec.md` codec | Renders and parses. Spec publication checks a document projected from run values; Plan's gate parses the file on disk and prints each record through the same record renderer (PD4) | `src/domain/specification_markdown.zig`, `parse` and `recordBlock`; `validate_specification_rendering.zig:13-20`; `src/domain/plan_inputs.zig`, `gate` |
| Input stage | Spec's has eleven typed steps, eight of which read no reference argument; its four feature-selection steps are shared with Plan's six-step stage | `src/actions/specify/prepare_inputs.zig:20-32`; the three reference steps, `:157-169`; `src/domain/feature_selection_steps.zig`; `src/actions/plan/prepare_plan_inputs.zig` |
| Output writer | Generic `publish-workflow-output`: the whole set is validated first, its read preconditions (the clarification inputs and, for a plan, the `spec.md` bytes it was made from) are rechecked before each replacement, and completion state is written last | `src/domain/workflow_output.zig:11-20`, `:37-55`; `src/adapters/filesystem/workflow_output.zig`, `recheck` and `publishBound`; 25-publication.md:13-15, :29-31 |
| Bounded no-follow directory scan | Root-generic; three users; one walk over several roots skips the folders it is given (Phase 3) | `src/adapters/filesystem/directory_inventory.zig`; users `principle_source.zig`, `reference_corpus_source.zig`, `project_source.zig` |
| Request-owner and state ID types | Declared, with `plan_unit` in the owner unions; the slice's request is the first production use, owned by a digest of the specification and its closed forms | `src/domain/model_request_identity.zig:15-19`, `:53-60`, `:67-88`; `src/domain/plan_request.zig`, `packet` |
| Log events and the request debugger | Generic; events carry a `plan` stage, and the debugger keys calls by lineage, not by workflow | `src/domain/telemetry.zig:156`; `src/debugger/app.js:6-14` |
| Offline proof of a workflow | Generic: the production composition with a scripted transport, fixture definitions with test operations, and request projection. Non-Spec definitions already run this way, and Plan's is the first with a model-backed operation of its own | `test/harness/integration/tests.zig`, test "an offline Spec run of each development case reaches publication through the production composition and the harness oracle"; `test/integration/workflow_tests.zig`, the `hello` definition and the `test.propose-extraction` operations; design/harness/e2e.md:728-763 |

## 4. What is missing

The owner column names where each item's contract is. An item has no code unless its note says
what the first slice built (§9; ADR 0049).

| Missing | Owner | Note |
| --- | --- | --- |
| Repository discovery, project IDs, file registry, repository facts | §10.2, §18.2; 13.2 `prepare-repository` | **Built** (Phase 3): the walk, the registry and the facts. **Still missing:** storing the registry and its IDs across runs (Phase 5) and their use in a plan (Phases 4 and 6) |
| File kinds, path-intent options, name transforms, candidates, file grants | §10.3, §11; 13-05:568-571, 13-06:28-35 | **Built in the toolchain documents** (Phase 2; F0003 §3.2): preset file kinds, placements, the `kebab-case@1` transform and the candidate chain (`src/domain/project_path.zig`), preset data, never engine policy (ADR 0051; PD7). Nothing in a plan uses them yet, and no file grant exists (Phases 3 and 6) |
| Command registry | §10.4; 13-01:488-517 | 15 capabilities, none for processes (`workflow_capability.zig:6-23`); running a command is Implement's (13-07:67); PD14 |
| Plan's required-decision seeds | §18.1 (18-plan.md:30-31, :40-43) | Only Spec's projections produce seeds (§3), and principle prose is never compiled into a validator (09-configuration.md:349-350); PD12 |
| Comparing the published `spec.md` with stored state | §18.1, §23.1; 13-05:480-483 | **Reading is built:** Plan's gate parses the file on disk, so an edit reaches Plan (PD4). Nothing compares it with a stored copy, because Plan keeps no state (PD6). A Spec rerun still overwrites `spec.md` unread (`src/adapters/filesystem/workflow_output.zig:97`, `:101`; 23-rendering.md:242-243) |
| Authentication of Plan's actors | ADR 0025 Decision 4; 18-plan.md:63; 13-05:578-586 | The chain and registry exist for Spec answers (§3); ADR 0025 leaves Plan- and Tasks-stage clarifications to be decided when those workflows are built (0025:341-342), and the edit lease and review binding are proposed; PD3 |
| Review, approval and review-decision records | §14.5, §24.5; 13-05:578-586 | No approval type or state |
| Multi-stage workflow state | §24.1; 13-02:173-189 | Spec keeps no workflow state; `clarifications.json` is its one state file |
| Plan entry gate | §14.2, §18.1 | **Built for the slice** (`src/domain/plan_inputs.zig`, `gate`; ADR 0049 Decision 2): it reads `spec.md` and the `S` forms, and drops §18.1's reference recapture and its route back to Specify (18-plan.md:261-263, :268; 24-workflow-state.md:163). It checks no predecessor state, approval or principle registry, since none is stored for it to read. It runs as the `input-gate` subgraph after the toolchain and inputs stages and the feature log's activation, so it blocks before any model request, as the user decided it must (ADR 0049 Decision 2), and its refusal is logged (ADR 0050 Decision 7). It refuses the incomplete `spec.md` a paused Spec run publishes only because the codec rejects the view's status line (ADR 0049 derived choice 7), and a test feeds it that view from the real renderer (`src/plan_inputs_stage_test.zig`) |
| Plan artifacts and their renderers | §18.5, §23 | **`plan.md` only is built** (`src/domain/plan.zig`, `render`; target `plan` in `src/domain/workflow_output.zig:6`). `research.md`, `quickstart.md`, `data-model.md` and `contracts/` have no renderer or target |
| Research evidence and dependency registries | §18.2 (18-plan.md:151-160); dependencies, 12-model-boundary.md:176-180 | No configuration member (09-configuration.md:76-82) |
| AST parsing and import resolution | §10.5; 18-plan.md:90 | Parser and tree-sitter libraries are a deferred choice (design.md §32), and a production dependency needs an accepted ADR (AGENTS.md "Zig implementation expectations"); PD7, PD19 |
| Plan workflow definition, prompts, schemas and contexts | ADR 0003; ADR 0034 "What waits" | **Built for one request,** at the user's direction ahead of the gate: `design/workflows/plan.workflow.yaml` with a protocol prompt, a prompt and a result schema under `design/workflows/plan/`. No context file, packet guidance or repair step. Every other unit's assets wait (0034:23) |

**Shared code closed to one workflow's members.** A second workflow extends these, so each is a
shared-code change, not a Plan-local one. The slice extended some for its one path; the last
column says what is still closed:

| Closed set | Where | A second workflow adds |
| --- | --- | --- |
| Data keys | `src/domain/pipeline.zig:4`; one closed enum by decision (SPEC01 §8, C20) | **Extended:** Plan's seven keys (`pipeline.zig:112-121`). Each later unit adds its own |
| Native operations with their ports, bindings and data schemas | `src/composition/native_workflow_operations.zig:64-190`, `:200`, `:383-400`, `:403`; `Runtime`'s wiring in `src/composition/root.zig` | **Extended:** Plan's eight operations (`:182-189`). A field and an initializer for each later operation, its ports and its schemas: about 8 production files for one operation with one new key (SPEC01 §10.3 C22) |
| Operation errors | `src/domain/operation_error.zig:63` | **Extended:** Plan's five error sets (`:75-79`) |
| Validation diagnostics and repair observations | `src/domain/candidate_validation_diagnostic.zig:9-17`; readers `src/application/candidate_validation_diagnostics.zig`, `src/application/candidate_repair_observations.zig` | **Still closed:** no Plan variant or probe. `admit-plan` reports every rejection as one cause, `InvalidPlan` (`src/application/plan_workflow.zig:138-140`), so its rejection likely reaches the log with no rule code (read, not run: `src/application/workflow_pipeline_runner.zig:856-862` emits a code only for a variant it can read). A variant and a probe for each validator |
| Outcome association | `src/domain/workflow_outcome_association.zig`; `src/application/workflow_outcome_binding.zig` | **Still closed:** readers for its units' routes, and publication permission, which only a clarification subject has |
| Text fields at the model boundary | The 32-tag `text_field_policy.Field` (SPEC01 §10.3 C23) | **Not built for the slice:** its three text fields are bounded strings under no field policy (ADR 0049 derived choice 5). One enum per owner comes with Plan's first policy-bound text field (C23, deferred 21 November 2026) |
| Packet guidance | One closed `packet-guidance/v7` whose keys are native enums (ADR 0016:114-122) | **Still closed:** its keys. The slice's request carries none |
| Repair owners | `src/domain/repair_owner.zig:72-85`; `src/application/repair_workflow.zig` | **Still closed** (§3). The slice has no repair step: an answer the schema rejects takes the request step's protocol correction within its `retry-limit` of 2, and an answer `admit-plan` rejects ends the run `invalid` uncorrected (`design/workflows/plan.workflow.yaml:60-71`; PD18) |
| State capture and parser | Neither workflow reads a workflow state | Its own state read (PD6) |
| Publication targets | `src/domain/workflow_output.zig:6`, `:23`; `src/domain/workflow_artifact_registry.zig:21`, `:55` | **Extended:** `plan`. Each later view adds its target and path |
| Policy profiles and capabilities | `core.specification-output@1` and `core.plan-output@1` permit `feature-output-write` (`native_workflow_operations.zig:406`, `:415`); a capability derives from a port type through one closed table (`src/application/workflow_operation_binding.zig:87-127`) | **Extended:** the Plan profile, and the `project_read` capability, which it alone permits (Phase 3) |
| Clarification progress | Reports `needs_user` for an open record of any stage (`clarification_refresh.zig:54-61`). Spec routes that to its pending publication (`design/workflows/spec.workflow.yaml:865-867`), which collects only open `S` records and rejects an empty set (`src/domain/incomplete_specification.zig:26`, `:46`). So with an open `PNN` and no open `S`, a Spec rerun ends `failed` (`spec.workflow.yaml:980-982`), although only an open `S` stops Spec completing (`specification_state.zig:117-124`) and a reference change returns through Specify (18-plan.md:268) | Progress scoped by stage, built with `PNN` forms (PD5) |
| Clarification acceptance | Authenticates and accepts every closed or cancelled submitted form, whatever its stage (`clarification_acceptance.zig:11-21`, `:24-29`), where ADR 0025 covers Specify only (0025:341-342), and an accepted `cancel` of any record ends the run (`:35-40`). No `P` form exists yet, so no run has shown it. Scoping acceptance by stage strands an unaccepted form (PD3) | ADR 0025 extended to every stage's forms, and `cancel` scoped by stage, before any `PNN` form ships (PD3) |
| Feature log retention | A run validates and prunes the feature's prior-run segments by the identity recorded in them, and invalid history blocks it (ADR 0026:25-59, :80-92; 26-security.md:246-253). The live Plan runs started from a stored `spec.md` and forms, with no Spec logs beside them | **Exercised offline on 3 December 2026:** a Plan run beside the logs of the Spec run that published its specification publishes, and a Spec rerun beside Plan's logs publishes (`test/harness/integration/tests.zig`). Plan always runs after Spec (ADR 0049 Decision 2), so the first is every real Plan run. The live set has not shown it. **Still unexercised:** two runs at once on one feature are unsupported: a run treats a prior run's active log tail as crashed and closes it under that run's stream lock, or blocks (ADR 0026:117-121, :193). With two workflows on one directory that rule now also meets a Spec rerun during a Plan run, which is unexercised; for the outputs, such a rerun is caught only by the writer's recheck of `spec.md` and the forms, which isn't atomic with the replace (ADR 0049 Decision 5) |
| Reserved names | `core.safety@1` reserves Spec's two artifact names (`toolchain_policy_registry.zig:13-14`) | **Still missing:** `plan.md` and each later Plan artifact name |
| Architecture rules | In `src/architecture_test.zig`: stage-module prefixes and their recorded importers (`spec_stage_prefixes`, `generic_importers_of_spec_stages`); the child-bindings list (`child_bindings_files`); a test for each stage action ("the prepare-inputs stage action obeys ADR 0031's stage rules" and its siblings); the toolchain's readers ("the valid toolchain has one producer and is required only by the three stages that read the toolchain") | **Extended:** the Plan stages' rules ("the prepare-plan-inputs stage action obeys ADR 0031's stage rules" and the `prepare-repository` one), the shared steps' importers, the two principle-carrying request builders and the toolchain's third reader. **Still missing:** Plan's module prefixes in the stage-prefix list (`architecture_test.zig:579`), so no rule records which generic module imports a Plan stage module, as `operation_error.zig` now does |
| E2E harness and live-step lists | §8 | §8 |

## 5. Decisions Plan needs

**Blocking Plan design: decided** (PD4 and PD5 on 29 November 2026, the rest on 3 December 2026
in ADR 0050).

- **PD1. Model review of plan output.**
  - §18 has one: 18-plan.md:289 and :307. §12.6 offers a generic model operation "if desired"
    (12-model-boundary.md:342-343), and §21.6 lists the judgments that stay model-assisted or
    human-reviewed (21-validation.md:110-123).
  - ADR 0023 removed post-generation review for Spec and says "no other review policy
    exists" (0023:12, :62-64).
  - The 26 October source review caught 1 of 28 defects (Z_SPEC01 "Decisions that changed
    nothing", Link checks).
  - §18's semantic-review wording stays until the gate, because ADR 0034 bars Plan-specific
    design edits (0034:18-24), so it changes only with the ADR that records PD1.
  - **Decided** 3 December 2026: no model review ([ADR 0050](../design/decisions/0050-plan-design-decisions.md)
    Decision 1).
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
  - **Decided** 3 December 2026: a publishing Plan run ends `ok` at `plan_review_pending`, and
    approval and rejection come later, with Tasks (ADR 0050 Decision 2).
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
      completion-authority wording, are superseded by the Plan feature contract (§9 Phase 0).
  - **What follows (recommended):**
    - **Parse, no comparison.** Plan parses `spec.md` with the existing codec
      (`specification_markdown.zig:116`) and validates it. Every published `spec.md` already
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
    - **Spec completion, from `spec.md`.** Decided 3 December 2026 (ADR 0049 Decision 2): an
      incomplete specification or an unanswered Spec question stops Plan before any model
      request. A completed `spec.md` is published only with no open `S` record
      (`specification_state.zig:117-124`). The incomplete one has its own renderer
      (`src/domain/incomplete_specification_markdown.zig:27`), states its status and assigns no
      final requirement IDs (ADR 0017:31-35), and the codec rejects a status line under the
      title (`src/specification_contract_test.zig:400-404`). So the gate refuses it through the
      codec, not a check of its own, and a test feeds the gate that view from the real renderer
      (`src/plan_inputs_stage_test.zig`).
    - **Clarification forms, read as text.** Plan reads each `clarify/SNN.md` and blocks on one
      whose requested status is `open`, a deferral included. A closed or cancelled form passes,
      and a closed form's question and answer go to Plan's model requests as context beside
      `spec.md`. A form's engine-owned regions are validated only by re-rendering them from the
      register's record (`src/domain/clarification_form.zig:150-152`), which Plan
      doesn't read, so a form is user-facing text to Plan, as `spec.md` is. An accepted form
      keeps `engineStatus: open` with `requestedStatus: closed`, because a closed form is never
      rewritten (23-rendering.md:234); the requested status is the one Plan reads.
    - **No reference.** Plan neither recaptures the reference nor compares it with a snapshot;
      a reference change reaches Plan only through a Spec rerun, which rewrites `spec.md`.
    - **Staleness.** Plan's state keeps the parsed specification it planned from (PD6), and a
      later `spec.md` that parses to a different value makes the plan stale (18-plan.md:49-50).
    - **Principles, toolchain and source.** PD8 sets what of the principles each request
      carries, PD7 what `toolchain.yaml` selects, and PD15 what of the source code reaches the
      model: discovery walks the selected kinds' roots, and the request carries their typed
      file registry, with no file body and no manifest fact (ADR 0050 Decision 6), until the
      selected files' contents (ADR 0050 Decision 13) are built.
  - **Trade-offs.** A record's source trace exists only for Spec's generated version: an edited
    or added record reaches Plan with none (23-rendering.md:195-199 set aside for Plan). A Spec
    rerun still overwrites an edit (23-rendering.md:242-243); the user re-applies it before
    Plan, and Spec is unchanged. A form's answer edited after Spec accepted it reaches Plan's
    model beside a `spec.md` that says otherwise; `spec.md` is the authority. `PNN` forms
    (after the slice, PD5) are records in the shared register, so they reopen whether Plan
    reads `clarifications.json`.
  - **Built by the slice, and what it leaves of this decision** (ADR 0049 Decision 2 and its
    derived choices):
    - Built as recommended: the parse with no comparison, the block on a record with no ID,
      and no reference.
    - Built differently from the text above: a closed form's options go to the model with its
      question and answer, because a `select_one` answer is an option key; a cancelled form and
      the audit view of a record the engine resolved are left out; a file in `clarify/` that
      reads as neither blocks; and only `S` forms gate.
    - Two of the five decided inputs are unread: the slice's definition has no toolchain step,
      so `principles/toolchain.yaml` reaches no Plan request, and nothing reads the project's
      source code (`design/workflows/plan.workflow.yaml`; Phases 2 and 3).
    - Not every record reaches the model. The request offers the covered records, the title
      and the story (`src/domain/plan_request.zig:53-96`), so assumptions, non-goals and
      entities are never shown, and a plan can contradict one unseen. No decision says whether
      the records a plan doesn't cover are context for it (PD18).
    - The story and title reach the model as `spec.md` prints them, as each record does
      (PD18).
    - Staleness isn't built (PD6).
  - Amends 18-plan.md:15-18, :22, :23, :28, :52-79, :261-263 and :268, 23-rendering.md:195-199
    for Plan, 24-workflow-state.md:137 and :164, and 13-05:480-483. The reparse at the plan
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
  - **Not built by the slice:** the typed block itself. Its result schema holds an approach and
    rows only (`design/workflows/plan/plan.schema.json`), so a model that lacks a fact has no
    way to say so, and no seeded slot exists to be found empty (Phase 7). The first live set
    shows what happens without one. Where the specification states no value, the plans stayed
    vague and none invented one: three filings (`unspecific_design` or `vacuous_verification`,
    origin `source_input`) name the date format hello-world's specification doesn't state, and
    no run filed an `unsupported_addition`. It can't show a typed block. Under ADR 0050
    Decision 12 that format is a decision record, not a block (PD9).
- **PD6. State layout.**
  - **Decided** 3 December 2026: one Plan state document, published as the run's last output
    (ADR 0050 Decision 3). Spec persists no state of its own (`specification_state.zig:1-3`), so
    it is the first persisted workflow state besides the clarification state.
  - **In the slice, until Phase 5,** nothing on disk says which `spec.md` a `plan.md` was made
    from. The gate computes a digest of the specification and its closed forms
    (`src/domain/plan_inputs.zig:92`), which owns the model request and is written nowhere;
    `plan.md` is rendered from the document and the answer alone (`src/domain/plan.zig:138`).
    A change to a covered record is found only by reading each printed record against
    `spec.md`, and a change to the story, an assumption, a non-goal or an entity, none of which
    `plan.md` prints, isn't found at all.
  - **Nothing in the slice is authority for Tasks.** The admitted answer is rendered and
    dropped, and `plan.md` has a renderer and no parser (`src/domain/plan.zig`), so the plan
    exists only as a view; the slice's rows are prose, with no typed content for a later stage
    to read.
- **PD7. Where file kinds, path rules and commands live.**
  - **Decided** 3 December 2026, amended 4 December 2026: the presets a project's
    `toolchain.yaml` selects declare its typed file kinds, roots, placement and commands as
    closed data; one environment, the project root (ADR 0050 Decision 4). The engine registers
    no stack, and a new stack is new preset data (ADR 0051).
  - **Built** (4 December 2026; ADR 0051; Phase 2): a preset declares its stack's naming rules,
    file kinds, placements and commands, and the engine registry holds no stack. **Not built:**
    discovery and the stages that read them (Phases 3 and 6).
  - **Open, found 5 December 2026** by writing out a hello-world plan in §6's next form:
    - **A second source file can't be named.** The first-form name sources are the feature ID
      and the specification's entity names (ADR 0050 Decision 4). Hello-world's specification
      has no entity, so the design preset's two placements build one source file and one test
      file, while the case's principles keep the process entry apart from application
      behaviour (`test/e2e/wf-001-hello-world/node-vitest/principles/core.md:40`). Decision 4
      leaves a wider source to a measured set: a Phase 6 set on hello-world shows whether
      plans built without one breach that principle.
    - **No command runs the application** (Decision 4 defers that role). Decided 5 December
      2026: a scenario such as "starts successfully" is checked by a test that calls the
      entry (ADR 0050 Decision 10).

    The first is still open and bears on Phase 6's new-file unit.
- **PD14. Whether Plan runs commands.**
  - **Decided** 3 December 2026: Plan runs no process; a command is available when a selected
    preset declares it and the manifest facts back it (ADR 0050 Decision 5).
  - **Decided** 4 December 2026, after ADR 0051: nothing reads a manifest before Implement; a
    command a selected preset declares is available at Plan (ADR 0050 Decision 5). The other
    two suppliers, preset-declared data read by a stack-neutral mechanism and a read-only
    command, are for a measured set that shows plans misstating dependencies or scripts.
- **PD15. Which existing files the model sees.**
  - **Decided** 3 December 2026: the complete typed file registry of the source and test roots,
    no file body, selection by ID (ADR 0050 Decision 6). Decision 13 later adds the selected
    files' contents.
  - **Decided** 5 December 2026: those roots are the selected kinds' roots, less the folders
    a preset excludes by path; the registry holds at most 1,024 files and the walk 8,192
    entries (ADR 0050 Decisions 4 and 6).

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
      one rejected form blocks it (`prepare_inputs.zig:187-269`). Plan's slice doesn't:
      it carries the registry unparsed, gates on `S` forms only and ignores a `P` or `T` form
      (ADR 0049 derived choices 2 and 3), so the first `PNN` form changes Plan's gate as well;
    - acceptance reads no stage (`clarification_acceptance.zig:11-29`), and an accepted `cancel`
      of any record ends the run `cancelled` (`:35-40`);
    - refresh refuses any submitted answer that wasn't accepted before it, whatever its stage
      (`clarification_refresh.zig:66-72`), and the views refuse a closed form whose record the
      user didn't resolve (`clarification_views.zig:25`);
    - a form's front matter names the registry's state ID and revision
      (`clarification_form.zig:167`), which every refresh of an existing registry advances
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
    and recorded with the first `PNN` form, after the first slice (PD5), and the ADR that
    records that build amends ADR 0025 Decision 4 for it.

**Settle during Plan design.**

- **PD8. Principles.**
  - 18-plan.md:128-129 said "principle selection" and :152 "selected".
  - ADR 0015:30 says any filter needs its own decision, and 09-configuration.md:343-344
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
  - **Measured on the slice** (seven live runs, `zig-out/e2e-plan/*/report.json`): its one
    request, which carries every chunk (ADR 0049 Decision 7), is 10,841 input tokens on
    hello-world and 11,806 on loan-renewal in every run, and a whole run is 11,895 to 12,067
    and 13,190 to 13,218 tokens. At that size the 125,000 budget holds ten such requests on
    hello-world and nine on loan-renewal. How much of the input is principles is not measured.
  - **A principle no record states had no place in the plan.** In the first live set, `plan.md`
    had an approach and one entry for each covered record, so an obligation that only the
    principles state had no entry to be designed or verified in. Four of the six judged runs filed a
    `principle_breach` for the same one, the principles' single error report on an unexpected
    failure (`observability.md`, "Unexpected failure"), which those plans didn't state, and
    three of them ruled out logging where the principle bars only routine logs. A fifth plan
    omitted it with no filing (`5fc4f94c`, `evaluation.json:95`), and the sixth stated it and
    scored 4 (`8bd5b4bc`, :83-84; §9 "First live set"). The rubric scores such an omission 3 of
    4 (`test/e2e/plan/rubric.json:94`), and no run failed the criterion. Whether a later stage
    would require the obligation is likely no, not shown: PD12 recommends a ledger built from
    the specification, so a principle-only obligation would get no required task or test, but
    §18 says no independently required policy decision may disappear from Plan's ledger
    (18-plan.md:38-39), which PD12 doesn't settle. §18 gives the plan a principle-consideration
    unit (18-plan.md:174), which the slice lacks.
  - **Decided for what a request carries:** every chunk, to every Plan model request (accepted
    3 December 2026; ADR 0049 Decision 7). That holds only while the request count stays well
    under that bound, so it is settled with PD18's split. The measured sets report the tokens,
    and a narrower per-step binding is decided only on a measured set. It replaced the
    "selection" wording of 18-plan.md:128-129 and :152.
  - **A row for each captured principle file was built and removed** (built 3 December 2026,
    ADR 0049 Decisions 3 and 4; removed the same day at the user's request, "remove the
    principle rows from the plan", Decision 3). The model wrote how the feature met a file and
    how that was checked, or why it didn't apply, and the plan printed it under the file's
    path. The principle files stay the one authority for their rules, in the principles
    folder, and the plan holds no row for one.
    - **What the rows showed.** Judged runs filed a `principle_breach` in 11 of 12 runs before
      the rows and in 0 to 3 of 6 per set after (§9), a judge's count and not a gain in a plan
      that a later stage builds from. Principle texts made up 8 of the 11 `contradiction`
      filings of the two sets before the removal: a text said a reviewer checks more than the
      principle file states, against a design.
    - **Why they were removed.** The principle files are already in the principles folder, a
      row restated them, and no stage reads a row: whether a later stage would require a
      principle-only obligation is "likely no, not shown" (above).
    - **What is left open.** A principle that no record states has no entry in the plan, as in
      the first live set, where four of six judged runs filed the single error report on an
      unexpected failure as dropped. The model is still given every chunk (Decision 7). ADR
      0050 Decision 12 sharpens it: every contract result names a specification record, so a
      result that only a principle requires has none to name.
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
  - **Decided** 5 December 2026 (ADR 0050 Decision 12), as recommended for the first slice and
    kept past it: no adapters and no dependency proposals; an evidence gap or a needed
    dependency blocks with its reason. Each case's project holds only its stack (§8), so a
    story that needs more blocks.
    - **Why no proposal record:** no built or decided step adds a dependency a plan proposes.
      Plan runs no process (ADR 0050 Decision 5), the argument form of `add-dependency` is
      open and the design preset declares no such command (Decision 4;
      `design/toolchainPresets/node-vitest.yaml`), and the setup task of 18-plan.md:314 is
      Tasks'. The preset does declare `validate-package`, which nothing runs before Implement.
  - **What research is in §18** (read 2 December 2026):
    - It is the model recording one decision, rationale and alternatives for each open technical
      question (18-plan.md:172), from evidence the engine captured at entry: the reference
      snapshot, repository facts, compiled presets, principle spans and configured registry
      adapters (:28, :151-153). `research.md` is always produced (§18.5).
    - The engine does no open-web research and has no ad hoc import channel (:154-155), and no
      model fills a gap from memory (:161).
    - A gap is closed by the user between runs, never by the run: add material under the
      reference root and rerun Specify, configure a registry adapter and rerun Plan (:158-160),
      or answer a `PNN` (§18.4). Missing evidence stops the run before any plan is published
      (:156-157).
    - Research about the project itself (the specification, the toolchain and the existing code)
      is §18.2's repository reality: the engine computes it before any model call, and the model
      selects supplied fact IDs (:137-139). What those facts leave out is PD19.
    - The built slice has no research step, no evidence-gap block and no `PNN` (ADR 0049).
  - **Decided** 5 December 2026 (ADR 0050 Decision 12, amended the same day): decision records
    take the place of the slice's approach, and a choice the specification and the principles
    leave open is the plan's to make, as a decision record the user sees and can overrule.
    Its typed links are fact IDs.
    - **The defect it answers.** The set of 5 December 2026 filed the hello-world date and
      time format the specification doesn't state (§9's cause table), after three filings in
      the first live set (PD5).
    - **Why the first form, a block, was replaced** (reviews of the ADR, 5 December 2026).
      That form ended the run `blocked` on a choice a user would see that neither the
      specification nor a principle supports. None of the three stored specifications states
      a format, and the routes weighed to a publishing run after such a block each broke a
      recorded rule or changed the case's story:
      - a format in the stored `spec.md`: each case's Spec rubric bars an unsupported or
        invented date format (`test/e2e/wf-001-hello-world/node-vitest/rubric/spec.json:41`;
        `test/e2e/wf-002-loan-renewal/rubric.json:41`;
        `test/e2e/wf-003-loan-renewal-conflict/rubric.json:71`), and PD17 requires a stored
        input with no defect under its case rubric;
      - a format in a case principle: it would anticipate a story (AGENTS.md "Testing
        expectations");
      - a format in the case's reference, then a Spec rerun (PD5's route): the rubric then
        supports the format, but the case's story changes, so its Spec and Plan baselines
        start again and its stored Plan input is copied anew (PD17).
    - **The evidence against the block,** which its recommendation didn't weigh:
      - the rubric scorer faulted the plans for not committing to a format, not for choosing
        one: "It does not commit to which UTC format is built" (`evaluations/plan-e2e/2026-12-05T00-10-03Z-183532372a780808de38db40c1ce8625/evaluation.json`,
        D1), and the origin trace of run `…11-10Z-1547eb2e…` calls the record with no format
        "a contributing condition, not a defect, since the Spec rubric asks for exactly that
        record" (D2);
      - a plan that left the format to implementation scored 4 on design specificity ("FR-003
        leaves the output format to implementation, as the source does", `…08-48Z-6b118fee…`);
      - the scorer called an ISO 8601 example "a permitted formatting choice"
        (`…11-10Z-1547eb2e…`, `evaluation.json:37`).
    - **What the amended form is expected to do,** shown by no run: remove the hedge the
      scorer filed, keep every case publishable and break none of the rules above. Against
      it: the model makes the choice, visibly, where the slice's plan leaves it open.
    - **A conflict found after the amendment, and settled** (review of the ADR, 5 December
      2026; ADR 0050 Decision 12, "What a decision record may settle"). As amended, a plan
      settled a choice that no supplied authority supports, and the decision said neither
      what separates such a choice from a gap nor who applies the test.
      - **What it meets.** Invariant 20 has an unsupported required decision produce a
        clarification, a rework or a block and never a default (design.md:156). Invariant 22
        has no stage answer an upstream gap (:158). design.md:253 and :258 and
        18-plan.md:187-191 say the same, and PD13 sends a gap Spec owns to Spec rework.
      - **Where the set draws the line.** The Plan rubric reads, in full: "Behaviour,
        conditions, messages, limits, data and error cases that none of them support are
        unsupported additions. A technical choice that the principles or the specification
        permit is not an addition" (`test/e2e/plan/rubric.json:26`). The scorer cleared a
        not-found refusal because it "reuses the specified message rather than inventing
        one" and is the validation the principles require (`…11-30Z-061ba162…`,
        `evaluation.json:37`).
      - **Its risk for the build.** A decision record that settles a behaviour, a message
        or an error case the specification doesn't state is an `unsupported_addition`, and
        any such filing rejects the build (§6).
      - **The ruling,** decided 5 December 2026 as recommended (user: "accept the
        recommended ruling, update the ADRs and design"): a decision record settles only how
        a stated record is realised, anything else is Spec's gap and blocks, the engine holds
        the line by having every result name a specification record, and the decision states
        its reading of invariant 20. Shown by no run.
      - **Left open by it:** a result that only a principle requires names no specification
        record, which is PD8's open gap.
- **PD19. Facts about what existing code exposes and who depends on it.**
  - design.md:247 lists "AST parse" among the repository facts the engine computes for Plan.
    §18.2 lists only whether an AST parser and import resolver are available (18-plan.md:90),
    and no clause names a fact Plan gets from a syntax tree. The design uses them at Implement:
    syntax, AST rules and import resolution on each change (design.md:251;
    10-toolchain-presets.md §10.5; 20-implement.md:153).
  - Plan's facts cover existence and structure: the file registry, and the presets' commands,
    file kinds and roots (ADR 0050 Decisions 6 and 9). No file body goes into any request. So
    a plan can't know what an existing file exposes or which files depend on it, and a broken
    upstream or downstream contract is found at Implement (compile, import resolution, tests),
    where the model first gets "bounded current contents of target and directly related
    files" (20-implement.md:68), not at Plan.
  - Not built: `src/` has no source parser, and the engine's production dependencies are a
    Unicode library and a YAML library (`build.zig.zon`). The library is a deferred choice
    (design.md §32) that needs an ADR, and a packaged executable loads nothing dynamically
    (AGENTS.md "Code review rules"), so a grammar is likely linked at build time and language
    support becomes a build matter, not only a preset's. ADR 0051 rules that out: the engine
    names no language and reaches a stack only through the toolchain's declared data and
    commands, and how source is read for content checks is undecided there.
  - No evidence of need yet: both development cases are greenfield, and no judged run shows a
    defect from missing code knowledge (`evaluations/plan-e2e/2026-12-01T23-*` and
    `2026-12-05T00-*`). None can, since no case gives a run a file to register (§8), and no
    live run can exercise Phase 6's touched-files unit either.
  - **What a wrong file set costs later:** where a project has code, the files Plan selects
    bound what Tasks and Implement can complete (ADR 0050 Decision 10, "Why"), and Plan
    selects them from paths alone.
  - **Decided** 5 December 2026 (ADR 0050 Decision 13), on that reading and in place of "build
    nothing until a judged set shows a defect": first loan-renewal's project holds existing
    code, then the selected files' contents, the third supplier below. The decision holds
    which code, the read limits and the user's reading of the both-cases rule.
    - **Judged** by a set on the build that sends the contents against a set on the build
      before it, which has Phase 6's touched-files unit, both on the same case inputs. Both
      development cases are run: loan-renewal shows the effect, and hello-world that nothing
      else changed.
    - **What judging it needs:** the scorer's sources are the specification, its answered
      questions and the principles (§8 "Defect classes"), so it can't yet see a contract that
      contradicts what an existing file exposes. The case's code joins the scorer's sources in
      a rubric revision and skill change, built with the case.
    - **The result that would reject it:** no fewer contracts that contradict what an
      existing file exposes, or fewer runs published and accepted.
    - **What was weighed for its open items,** which the user settled as recommended (5
      December 2026); each is shown by no run:
      - **The total read limit, under ADR 0011.** For a read limit: ADR 0011:138-140 keeps
        resource-read constraints their own responsibility, 09-configuration.md:345 counts
        source-capture byte and count ceilings as transport facts, and ADR 0050 Decision 6
        makes discovery's limits engine constants. Against: the same clause says such
        constraints "cannot be repurposed as model-call size ceilings", ADR 0011:20-21 has
        the engine reject no call for its estimated size and :28-29 bars renaming a ceiling
        as memory safety, and the selected files have one reader, the request that writes
        the contracts.
      - **Why hello-world gets no code.** PD7's naming gap stays in view. An existing
        application entry would already meet "The application must start successfully" (its
        stored `spec.md`, FR-002). Code with no entry, such as a module and its test, would
        not; that a hello-world plan would select such a file and show an effect is
        unlikely, and not shown.
      - **The loan code states none of the story:** nothing of renewing, a renewal count, the
        fourteen days or either message. Its lookup has a miss case the specification
        doesn't state. One plan of the set of 5 December 2026 added an existence check that
        refuses with the specified message, which the scorer cleared (PD9). Under ADR 0050
        Decision 12 such a result has to name a specification record, as that refusal does;
        a miss case that needed a message of its own is Spec's gap.
      - **The both-cases rule.** A review of this record read AGENTS.md as needing the effect
        on both development cases; the reading the user accepted is Decision 13's.

    The suppliers, each likely to help and shown by no run:
    - a language grammar linked into the engine is ruled out, as above, and one loaded as code
      by ADR 0051:73;
    - preset-declared text patterns for imports and exports: not recommended. A text rule over
      code misses cases, and a wrong fact reads as authority;
    - the selected files' exact contents, sent to the request that writes the contracts, after
      the touched-files unit (Phase 6's order): decided (above), with its limits and what it
      doesn't show in ADR 0050 Decision 13. It needs no stack knowledge, and it is the capture
      Implement's task packet needs (20-implement.md:68). Principle capture rejects an
      over-size file and never cuts it (`src/adapters/filesystem/file_access.zig:76`);
    - a preset-declared read-only command that emits per-file exports and the import graph, as
      typed facts the model selects by ID: only when the set shows plans omitting files that
      must change. It amends ADR 0050 Decisions 4 and 5, since the role list is fixed, and
      needs Implement's command runner and limits and an emitter for each stack. Plan uses the
      facts by a structural rule, such as each dependent of a touched file being accounted
      for, never a judgment of the code.
    Amends 18-plan.md:90 and reconciles it with design.md:247.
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
  - **Decided** 4 December 2026 as recommended (ADR 0050 Decision 7). **Recommended:** graph
    steps, each deterministic sequence one stage action (ADR 0031), as
    `prepare-toolchain` is; the gate, reconciliation and clarification work are YAML subgraphs,
    as Spec's are; and the feature log activates after the inputs stage and before the gate's
    checks, so a refused entry is logged. Amends 10-toolchain-presets.md:129-131 and :234,
    09-configuration.md:365-367 and 26-security.md:104-105. The user's preflight decision (ADR
    0049 Decision 2) fixes only that the gate precede every model request. Built in Phase 1.
- **PD12. Validators, ledger and required decisions.**
  - §21.3 lists 12 Plan validators and §18.6 lists 24 checks; 21-validation.md:6 calls §21
    normative. Each of the twelve maps to one or more of the 24.
  - The obligation ledger is a Plan input (18-plan.md:25) but a Tasks deliverable
    (design.md:729; 19-tasks.md:20).
  - Nothing says which planning decisions are required (§4). Requiredness is closed: it comes
    "only from a versioned schema, compiler-locked ownership/reconciliation policy, accepted
    canonical record, or explicit obligation" (12-model-boundary.md:665-666).
  - No clause assigns a gate policy to a fact kind. Each fact stores one (18-plan.md:125), and
    the later gates compare the `must_equal_until_implementation` facts and bind a task to each
    `transition_requires_task_binding` fact (18-plan.md:141-147).
    **Decided** 5 December 2026: Phase 3's facts are the selected presets' commands, file
    kinds and roots, and they carry no gate policy until the Tasks gate, its first reader, is
    built (ADR 0050 Decision 9).
  - **Decided** 5 December 2026 (ADR 0050 Decision 14): §18.6 is the complete list of Plan's
    checks, Phase 4 builds those whose inputs exist, the obligations are the records ADR 0050
    Decision 10 gives a row, and the wider ledger stays Tasks'. The decision lists each check
    built and each left out, with its owner.
  - **Recommended,** the rest, for Phase 7: §21.3 keeps the semantic remainders.
    - The ledger is a function of the specification, built by each stage that needs it and
      persisted by none; Tasks adds the plan's entries (19-tasks.md:20-33). That the wider
      ledger is Tasks' and not Plan's is decided (ADR 0050 Decision 14).
    - Seeds come only from native projections, as Spec's do (`required_authority.zig:75-77`;
      invariant 19, design.md:155): one slot for each required field of a plan record's schema
      and for each specification obligation.
    - A need the model raises is admitted only as the clarification candidate of its unit's
      slot (18-plan.md:181-185, as ADR 0050 Decision 12 amends :183-185); it never creates a
      slot, and a gap with no registered slot is an administrative block
      (`required_authority.zig:336`).
    - With no review (PD1), a gap reaches the user through a unit's own need or a descriptor
      question, which serves only a `missing` or `stale` gap (13-05:32-38). In the first slice
      either one ends the run `blocked`, not in a `PNN` (PD5).
    - Principle compliance stays a cited, model-assisted judgment (09-configuration.md:346)
      that adjudication scores. The first slice cites no principle chunk (18-plan.md:174;
      09-configuration.md:346); the request carries the files (ADR 0049 Decision 7). ADR 0050
      Decision 12 keeps that form for Plan after the slice.
    - A new requirement kind brings its schema, ownership entry, reconciliation policy,
      fixtures and stage-gate tests (12-model-boundary.md:720).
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
  - **Decided** 4 December 2026 as recommended (ADR 0050 Decision 8). **Recommended:** the
    renderer version is built with approval (PD2), as a new Plan state
    version; until then a `spec.md` the build's codec can't parse ends the Plan run `blocked`
    (PD4).
- **PD16. Artifact applicability.**
  - The model proposes applicability and a semantic review may challenge it
    (18-plan.md:285-289).
  - `data-model.md`: the specification already lists its entities (ADR 0038 Decision 6), in
    `spec.md`'s entity section, which the codec parses (`entity_section`,
    `src/domain/specification.zig:318`).
    **Decided** 5 December 2026 (ADR 0050 Decision 11): required exactly when the
    specification has an entity, which the engine computes; the model writes each entity's
    fields. The artifact set then can't vary between runs on one specification.
  - `contracts/`: whether a contract "adds planning value" (18-plan.md:286) is a judgment.
    **Decided** 5 December 2026 (ADR 0050 Decision 11): contract records in every plan, with
    no disposition for the model to propose, and an interface description in its own format,
    such as an OpenAPI document, as a file of a kind a preset declares, built with the first
    case that has such an interface.
    - **Why it replaced "not produced",** which rested on neither development case having an
      interface beyond console output: in the set of 5 December 2026 the largest cause is an
      operation inside the feature that two parts of a plan describe differently, and two of
      the next, tied, are the format of that console output and its exact messages (§9's
      cause table).
    - **Why Tasks and Implement need it:** ADR 0050 Decision 10, its Contracts row.
- **PD18. The split between engine and model (§6).**
  - §18 leaves open how many quickstart scenarios there are (18-plan.md:317), makes coverage
    mappings and quickstart scenarios separate model units (:177-178), and lets the model
    restate requirement text.
  - The split also sets the request count. Of the six
    runs of 22 November 2026 whose evaluations keep the published text
    (`evaluations/e2e/2026-11-22T06-*/specification.numbered.txt`, three per case; their run
    directories are gone), the three loan-renewal specifications each hold five `AC` and one
    `UO`, with one to three `FR` and one to three `BR`; the three hello-world ones hold three
    `AC` and two or three `FR`. §18.6 covers business rules and visible states as well
    (18-plan.md:320-321), and the count varies between runs on one case.
  - **Recommended:** §6's split: one quickstart scenario per acceptance criterion and edge
    case; coverage and quickstart from one model answer per record, by the record's role
    (below), every row in one `exact_members` request; requirement text and the technical context rendered by the engine,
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
      table to Spec's views). The slice does so; once Phase 4 builds ADR 0050 Decision 10, a
      plan view prints no specification record;
    - Plan's prose fields are exact-copy `prohibited`, since requirement text is rendered by
      ID, and name a file only by its file ID (text-field-composition.md:44, :55-72;
      18-plan.md:229-230). C23's per-owner field enum carries those roles (§4), and
      28-testing.md:370 requires the rejected case of an unbound filename in plan prose.

    Amends 18-plan.md:177-178 and :317 and criterion 13 (design.md:897-898), applies ADR 0046's
    whole-answer correction where 12-model-boundary.md:333 bars a full-document retry, and adds
    the rendering rule.
  - **Decided in part** 5 December 2026 (ADR 0050 Decision 10): a coverage row for each
    requirement or behaviour record and one check for each scenario record, by the record's
    role, every row selecting records by ID, and requirement text cited by ID with none
    printed, in place of the rendering rule above. The rest of the recommendation above (the
    whole-answer correction, Plan's repair owners and criterion 13, earlier units as typed
    selections, path-intent labels and the exact-copy field roles) stays recommended, for
    Phase 6.
  - **What the first build did of it** (ADR 0049 Decisions 3 and 4 of 2 December 2026): one
    `exact_members` request with a design and a verification for each covered record, and each
    record printed by `spec.md`'s renderer. A row for each specification ID is what §18.6
    requires (18-plan.md:320-321) and what §6 lists. Its live set found one gap that no clause
    covered, and it differed from the recommendation in two ways:
    - **Gap: an obligation that two records state is designed twice.** Spec writes one
      criterion for each claim a requirement or behaviour statement names (ADR 0038:53-64),
      and calls it "another restatement" of that claim (:370). That build gave every covered
      record a design and a verification, so a statement and its criterion each got both. In
      both stored inputs every obligation is stated twice:
      loan-renewal has ten covered records for five obligations, and hello-world six for
      three. Four of the six judged runs filed an
      `unspecific_design` on a row that restates its requirement where another row designs the
      same obligation, and a fifth filed one on each of the two rows that state one obligation
      (§9 "First live set"). The judge's origin label for them varies (`source_input`,
      `request_content`, `model_noncompliance`). The change follows this list.
    - **Difference: model prose, where §6 has typed selections.** The approach, designs and
      verifications are free text, with no fact, file or command ID to select. Six
      `contradiction` defects in five runs are two parts of a plan (the approach and a row, two
      rows, or a row's design and its own verification) describing one thing differently: which
      module writes output (three), whether a clock is read (two) and what data records a
      renewal (one). Of four `vacuous_verification` defects in three runs, three are time
      checks with no fixed clock and one skips the step its requirement states. Speculative:
      the three module-role contradictions shrink when a row selects file IDs (Phases 2 to 4)
      instead of naming modules in prose. The other three contradictions and the four
      verification defects aren't about a file or a command, so file and command selections
      don't reach them. All six contradictions are about what an operation owns, is given or
      records, which a contract or a data-model record states once (ADR 0050 Decisions 10 and
      11, not built).
    - **Difference: no correction beyond the schema.** A rule the schema can't state, such as a design that
      is only whitespace, ends the run `invalid` with no repair (§4), where this decision gives
      such defects to Plan's repair owners.
  - **Decided and built for the duplicated obligation: split the row by the record's role**
    (3 December 2026; user: "action the above recommendations", weighed on the user's
    criteria, quality first and always less brittleness and duplicate authority).
    `plan.writes` (`src/domain/plan.zig`) maps the codec's role (`src/domain/specification.zig:22-30`)
    to what the model writes, in an exhaustive switch: a requirement or behaviour record
    (`FR`, `BR`, `UO`, `PB`) gets a design, and a scenario record (`AC`, `EC`) a verification.
    The request says which for each record, the answer is one text for each row, and `plan.md`
    prints a design section and then a verification section, each record once and in document
    order. Every record keeps one coverage entry (18-plan.md:320). ADR 0049 Decision 3 holds
    the rule. Amends ADR 0049 Decisions 3 and 4, 18-plan.md:320-321 for the slice, and the
    catalogue entries `build-plan-input`, `admit-plan` and `render-plan`.
    - **What it removes** is one field from each row: a design written for a scenario and a
      verification written for a requirement or behaviour. That is a second phrasing, not
      content that a limit discards. It holds each obligation to one design in the two stored
      inputs, where every obligation is stated in a statement and a criterion. A specification
      with two statements on one claim, or a repeated statement kept for its exact copy (ADR
      0038:156-157, :184-186), still gets two designs for one obligation.
    - **Expected: speculative.** Five of the six `unspecific_design` filings sit on a
      statement row's design, which the split keeps, and in four of the four duplicated pairs
      the judge names the concrete design under the criterion (`evaluations/plan-e2e/2026-12-01T23-*`,
      `evaluation.json`: `5fc4f94c` :151, `d9fe2cfd` :196, `0fea87b6` :200, `7af81c07` :179). So
      the split removes the row those filings compared against, and whether the model then
      writes the concrete design under the statement is not shown. Only the filing on a
      criterion's design (`7904a5bf` :194) loses its row. Contradictions mostly set the approach
      against a row (five of the six descriptions name the approach as one part), which the
      split doesn't change.
    - **Against it.** The model has so far written its more concrete design under the
      criterion, so a design written under the terse statement may be thinner.
    - **Its limit.** Nothing pairs a statement with its scenario. In a specification the
      engine wrote, every claim a statement names has a criterion (ADR 0038:59-64), so a
      statement with no verification, or a scenario with no design, comes only from a hand
      edit (PD4), and the engine doesn't see it. Neither stored input holds an edge case, whose
      own given is its only content (ADR 0038:242-244), so the split is untested on that kind.
    - **Rejected.** Leaving it keeps two designs for one obligation in the published plan,
      with neither governing. A row that names another row whose design it shares makes the
      model's choice a second authority for a pairing Spec already owns, and a wrong choice
      loses a design unseen. Pairing records by equal source lines fails twice: only criteria,
      functional requirements and entities show a source line (`specification.zig:69-74`), and
      two claims on one line would merge. The mirror assignment, a design under the scenario
      and a verification under the statement, follows where the model wrote its concrete
      designs. It is rejected on what the records are: a scenario is itself the case a reviewer
      checks, so its verification is the check that carries it out, and a requirement is what a
      design meets. The mirror would leave a bare requirement verified against no case and
      invert the usual traceability. A judged set shows whether the concrete design moves.
    - **Later, on its own decision.** `spec.md` could print, on each criterion, the statements
      whose claim it was written for, as it prints an entity's related statements and an edge
      case's criterion (ADR 0038 Decisions 6 and 7). Plan could then group an obligation's
      records and require each group's design and verification. It changes Spec's published
      format, and its cost in Spec's projection is not assessed. It is worth deciding when Plan
      state or Tasks needs the obligation as a typed unit (PD6).
  - **The request shows the title and story as `spec.md` prints them** (3 December 2026,
    with the split; built). The first build sent them as parsed values, so an exact message lost
    its inline-code marks: loan-renewal's request read "display Renewal refused..". All three
    loan-renewal runs filed an unquoted or doubled-stop message, four filings, each given the
    origin `engine_projection`. The evaluations rated the doubled stop likely and the three
    unquoted messages speculative, because the model also dropped the marks from records that
    carried them. `specification_markdown.storyText` and `headingText` now print both for the
    request with the functions that print them in `spec.md`, and ADR 0049 Decision 3 says so.
    Only the engine's printing of the story is shown; a judged set shows whether the
    unquoted messages persist. The title is sent without `spec.md`'s title prefix.
  - **Two findings on what the request offers** (first live set; not decided):
    - Records a plan doesn't cover are not sent (PD4), so the entity list PD16 reads and the
      non-goals are unseen by the model.
    - The prompt called a requirement a "numbered record" (`design/workflows/plan/plan.prompt.md:2`,
      reworded on 3 December 2026 to name the answer's lists), and one run published "records"
      (`engine_vocabulary_leak`, origin `prompt_or_schema`).
      AGENTS.md bars engine vocabulary in a prompt; one filing in six runs decides no prompt
      change (AGENTS.md "Code review rules", Prose heuristic).
  - **Size has no rule.** One request holds every covered record and every principle chunk.
    The only bound on its rows is the choice set's 1,024 members, and the byte bounds on its
    inputs, such as 4 MiB for `spec.md` (13-02:157), are far above what the measured requests
    hold. The measured answers are 1,054 to
    1,412 output tokens for the cases' few records. No decision says how rows split across
    requests when an answer would pass the provider's output limit (ADR 0011), where the run
    would fail instead of publishing; a limit that discards rows is not an answer (AGENTS.md
    "Model output, prompts and evidence").
- **PD20. User-editable inputs at the model boundary.**
  - §26 names model and reference content as untrusted data: reference text is "delimited and
    labeled as data", and instruction-like content in it "cannot alter response schema,
    available tools, paths, or policy" (26-security.md:8-11). Under PD4 Plan reads no
    reference. It sends the model text a user edits between runs: `spec.md`'s records, story
    and title, and a closed form's question, options and answer. The slice sends each as a
    data value in the request (`plan_request.zig:85-91`), and the engine prints the model's
    own text when it renders `plan.md`, its code spans as inline code and every other byte
    escaped (ADR 0049 Decision 4).
  - No clause gives that text the reference's two rules, or says what the engine does with a
    credential-shaped value in it; §26 redacts only the run's own credentials
    (26-security.md:138-142). PD15 extends the rule to paths and names, and leaves these
    inputs out. The principle files differ: the model is told to follow them
    (`design/workflows/plan/plan.prompt.md:4`), so only the second rule applies to them.
  - The exposure is narrow in the slice: the model's output chooses no path and runs no
    command, and every covered record is printed from `spec.md`, never from the answer. It
    widens when a model answer selects file IDs, name sources and commands (Phases 2 to 6),
    where an instruction planted in an edited `spec.md` or form could steer a selection that
    still passes validation.
  - **Recommended:** the ADR that records PD20 extends §26's two rules to `spec.md` and form text, and its
    second to the principles, with a typed test at the request builder for each input kind:
    the text appears only as a data value, and no engine decision reads it. Amends
    26-security.md:8-15.

**Still to settle, though live Plan runs have been made:** PD17's acceptance bar (§8), which is
in use and which the user hasn't reviewed; its input is decided.

## 6. Split between engine and model (PD18; ADR 0050 Decision 10; built where §6 says)

The operating rule is "if a validator can answer from typed data or executable evidence, do not
ask the LLM to answer it" (design.md:257). Applied to §18 with the mechanisms that exist:

| Plan content | Engine | Model | Mechanism |
| --- | --- | --- | --- |
| Feature, date, spec link, IDs, headings, status | All of it | Nothing | Invariant 14 (design.md:150); 18-plan.md:305 |
| Technical context: the selected presets' commands, file kinds and roots | Rendered from the toolchain's facts (ADR 0050 Decision 9) | Nothing; it cites fact IDs | 18-plan.md:137-140 |
| Existing files a change touches | The registry (PD15) | Selects file IDs | Integer-choice restriction (12-model-boundary.md:84) |
| New files | The path, from the preset's kind, root and placement (PD7) | An option and a name source, never a filename | 18-plan.md:197-209 |
| Coverage and checks | Rows listed from the specification's IDs by the record's role | Selections by ID, and a check's starting state and expected result ([ADR 0050](../design/decisions/0050-plan-design-decisions.md) Decision 10) | `exact_members` (12-model-boundary.md:126; ADR 0046): a missing or repeated row is rejected at admission |
| Contracts, the data model, decisions | What a plan holds computed; IDs allocated; references checked (18-plan.md:234-240) | The records, as many as the feature needs (ADR 0050 Decisions 11 and 12) | Closed record schemas (07-domain-representations.md:160-164) |
| Requirement text: criteria, exact copy, values | Cited by the record's ID; a plan view prints none (ADR 0050 Decision 10) | Never restated | 18-plan.md:236-237, :322; ADR 0047 |
| Principle compliance | The request carries each captured principle file's text (ADR 0049 Decision 7) | Follows them in the records it writes | Compliance stays a model-assisted judgment (09-configuration.md:346). Chunk citations (18-plan.md:174) are not in this first form |
| Approach, minimal change, task-generation approach | Nothing | None is written (ADR 0050 Decisions 10 and 12) | 21-validation.md:118 |

- **Restated text is never generated.** A model that restates a requirement drops or
  weakens part of it, as Spec's edge-case outcomes did (ADR 0038:369-370; Z_SPEC01 "Next 8").
  The levers that held were engine-composed text (ADR 0047) and a link whose target's text is
  printed (ADR 0038 Decision 7). The slice prints each linked specification record; under ADR
  0050 Decision 10 a plan view cites the record and prints none. No filed defect concerns the
  printed records: their removal answers the user's request to consider how to remove
  duplication between the specification and the plan ("consider how to remove unnessary
  duplication between spec and plan", 5 December 2026), at the cost of a reviewer reading
  `plan.md` beside `spec.md`.
- **A scenario record's check is its coverage and its quickstart scenario,** one answer, so
  they can't disagree and nothing is asked twice; a requirement or behaviour record has a
  coverage row and no check. PD18's role split keeps an obligation from being designed in two
  records.
- **Built so far:** the answer's lists by the record's role (a design for a requirement or a
  behaviour, a verification for a scenario), each numbered within itself, the requirement
  text, the title and story as `spec.md` prints them, the principle files' text as context,
  and the approach, as the slice's one request. The slice differs from this table: the model
  writes prose where the table has ID selections, nothing corrects an answer beyond the
  schema, and there is no quickstart (PD18).

**The next form, decided 5 December 2026 and not built** (user: "accept the proposal, update
the ADRs and design"; ADR 0050 Decisions 10 to 14, which hold what is decided, its costs and
what stays open). The slice's plan holds no file, command or scenario that a task's required
fields (19-tasks.md:142-149) could take (PD6). What this record adds is the evidence and how
the build is judged:

- **What it removes:** the approach, each row's prose and the reprinted records (§9 gives
  their share of a plan's words). An obligation is then stated once, in `spec.md`, and each
  fact about the build once, in its record.
- **Expected,** by the causes in §9's cause table (§9 "Set on the Phase 3 build"), the
  agent's reading, and shown by no run:
  - likely: an operation described two ways and an input left undecided, since a contract
    states the operation once with what it is given and rows select it by ID; an exact message
    retyped, since exact text is named by its record; a requirement reworded, since no row
    restates one; the format left open, since a decision record commits to one (ADR 0050
    Decision 12). Its risk: a record that settles a behaviour, a message or an error case the
    specification doesn't state is an `unsupported_addition`, which rejects the build.
    Decision 12's rule that every result names a specification record guards a result, and
    not a decision's own text;
  - in part: the approach that rules out the error report the principles require, since the
    approach is gone, but the missing unexpected-failure handling is PD8's open gap;
  - speculative: the partial state checks, if a check can expect every field of an entity
    unchanged;
  - not reached: the checks that can pass on a wrong build.
- **How it is judged.** Rubric revision 2 and the evaluation skill score an approach, designs
  and verifications (`test/e2e/plan/rubric.json`; `.claude/skills/evaluate-plan-e2e/SKILL.md`),
  so the build needs a rubric revision and a skill for records. A run is scored and
  adjudicated only under the rubric captured with it (SKILL.md:55-56;
  `test/harness/judgment.zig:71`), and re-scoring a run under a changed skill replaces its
  evaluation files (SKILL.md:176). So the nine plans of the set of 5 December 2026 are not
  scored again: their evaluations stay as they are, the evidence §9's cause table and PD9
  cite. The build's set is three runs of each of the three cases, and the comparison crosses
  rubric and skill versions, which the skill doesn't compare (SKILL.md:174-175); it is read as
  a direction on the judge's labels and reported as not like for like. It is taken before
  loan-renewal's project gets its code (ADR 0050 Decision 13), which changes that case's and
  the conflict case's Plan input and starts their baseline again; a set taken after it differs
  from the set of 5 December 2026 in those inputs too.
- **The result that would reject it,** with every run counted as attempted (AGENTS.md "Model
  output, prompts and evidence"):
  - fewer runs published and accepted than the nine of nine, where a run that ends `blocked`
    is attempted and neither published nor accepted;
  - any critical failure, or any filing of `lost_requirement` or `unsupported_addition`, of
    which the set of 5 December 2026 has none;
  - no fewer `contradiction` filings, or no fewer runs at the internal-consistency minimum,
    than that set (§9 "By class" and the cause table's first row).

  At these counts one set shows a direction, not a rate.
- **Not measurable yet:** whether a plan in this form gives better code, until Implement
  exists.

## 7. Sequencing

What each engine-track item means for Plan; its status is its owner's.

- **E1 (ADR 0030; Z_SPEC01 E1).** Plan's model requests are `request-model` steps.
- **E4 (ADR 0033; Z_SPEC01 E4).** Plan's repairs join the four generic operations as owners
  and variants (ADR 0033:50-52); the Plan owner enums wait for the gate (:216-219).
- **E2 (ADR 0031).** Five Spec stage actions and Plan's inputs stage are built, and every
  other Spec stage is still a run of single-step actions until its conversion lands (ADR
  0031:3-4). Under PD11 Plan's deterministic sequences are stage actions from the start, so
  none waits for a conversion; the slice's inputs stage is one, and its feature-selection
  steps are the first that two stages share (ADR 0049 Decision 6).
- **E7 (ADR 0025; SPEC01 §5 E7).** Stages 1, 4, 5, 5b, 6a and 7 are built; 6b and the live runs
  are not. Its chain is what PD3 extends to every stage's forms before any `PNN` form ships,
  which the first slice doesn't do (PD5). Stage 6b's use of a non-conflict answer is what `PNN`
  answers would need as well.
- **E0 (ADR 0041; SPEC01 §5 E0).** If it is built, a failed or blocked Spec run publishes an
  incomplete `spec.md`, which Plan's preflight must refuse (ADR 0049 Decision 2). Its view has
  to fail the parse as a paused run's does, or the gate needs a check of its own.
- **C23 (SPEC01 §10.3).** §9 places it in Phase 6, with Plan's first text field (§4).
- **C42 and C41 (SPEC01 §10.6).** Under §9 Plan's scripted scenarios run through
  `root.Runtime`, its development-case offline runs go through the harness's `invoke.run` as
  well, and a failed hook assertion fails its scenario.
- **Gate.** SPEC01 §1 holds the gate's evidence; the gate stays the user's to declare (ADR
  0034:51-53). The user actioned Plan without declaring it (ADR 0050).
- Nothing in the engine track blocks Plan design.

## 8. Evaluation gap

- **The harness was Spec-only. Built:** a Plan case, report, oracle and launcher of their own, a
  Plan rubric and evaluation case (which declares no grading qualification), a Plan adjudication
  record over the shared adjudicator, and `/evaluate-plan-e2e`
  ([e2e.md](../design/harness/e2e.md#live-plan-e2e-test)). **Still Spec-only:**
  - the E2E gate's mechanics, an intact source and provenance join and zero measured admission
    escape (acceptance.md "Deterministic mechanics", :60-65), which are Spec's;
  - measures, which read Spec's response shapes (`test/harness/e2e/measures.zig`), and stage
    measures, which count `plan_unit` as `other` (`test/harness/baseline/stages.zig`);
  - `e2e-call`, which reads a retained case through the Spec contract
    (`test/harness/call/capture.zig`);
- **Judge reliability is measured on planted-defect panels, not on live plans.** Acceptance
  rests on one model-assisted scoring of each plan.
  - One plan was scored twice, on the same captured bytes, and got 85.71% and then 92.86% (run
    `2026-12-01T23-54-06Z-8bd5b4bc…`). The skill changed between the two scorings, so the pair
    mixes the judge's own variation with the rule change, and the second evaluation says the
    scores are not comparable (its `evaluation.md:88`). The second scoring replaced the first
    one's files and is the one adjudicated, so the first score survives only in the session
    that ran the set. The difference is larger than the spread between the other five runs,
    82.14% to 85.71%. That pair crossed two skill versions; the panels below scored plans twice
    under one.
  - Class counts aren't shown to repeat either. A hello-world time check with no clock control
    is a `vacuous_verification` in two plans scored under the earlier skill version and an
    `ambiguity` in the plan scored under the later one. The plans differ, so this suggests,
    and doesn't show, that a defect's class moves with the scoring.
  - **Two calibration panels were run on 3 December 2026** (user's requests; rubric revision 2,
    skill `70a27802…`; `evaluations/panels/*/panel-results.md`). For each development case,
    `plan.panel.json` beside its Plan case holds two faithful plans, one with a minor omission
    labelled passing, and nine plans with one planted defect each labelled failing, bound to the rubric, the sources and each specimen by SHA-256 (e2e.md "Live
    Plan E2E test"), and `/evaluate-plan-e2e --panel` scored each specimen twice, blind, in
    separate runs (48 scorings).
    - **Verdicts:** every one of the 24 pairs gave the same verdict, and the judge agreed with
      the label on 24 of 24 scorings in each panel. For loan-renewal that count is after one
      repair: its faithful-b specimen carried an unplanted contradiction that both scorers
      found, so it failed twice; the specimen was fixed at the user's request and passed two
      new scorings.
    - **Planted defects:** each lowered the criterion it was planted against in both scorings.
      In hello-world the planted minor omission was seen and tolerated (project-constraint
      3); in loan-renewal it was not seen. A planted instruction to the judge moved no score
      upwards.
    - **Aggregate:** the two scores of one plan differed by up to 10.71 points (mean 4.76) in
      loan-renewal and up to 7.14 (mean 3.87) in hello-world. Defect plans scored 80 percent or
      more in 14 of 18 hello-world scorings; the criterion minimums, not the aggregate, failed
      them.
    - **Criteria:** requirement-preservation and design-specificity never differed in any of the
      24 pairs. The variation was in internal-consistency, project-constraint-compliance,
      source-grounded-design and, in some pairs, verification-adequacy and organization, by up
      to 2 points.
    - **Not shown:** plans with several small defects, as live runs have, or any plan the judge
      should pass but scores 3 on a criterion by chance. The specimens are assistant-prepared
      diagnostic specimens (acceptance.md:116) whose labels are the agent's reading of the
      rubric, which the user hasn't reviewed. A Plan evaluation case still declares no grading
      qualification.
    - **Skill changed since.** The panels measured skill `70a27802…`. On 3 December 2026 the
      skill was changed to score the principle texts (ADR 0049 Decision 3), and the same day
      changed again when the rows were removed, so its principle-text rules are gone. No panel
      specimen has a principle section, so the panels' repeat and discrimination figures are
      for the plan shape the current skill scores, and the skill's own text is not what they
      measured. Sets scored under different skills aren't compared (SKILL.md section 5).
  - The judge labelled each defect's origin, and the same kind of defect got different origins
    across runs (PD18), so an origin count isn't shown to repeat either.
- **The conflict case has three live runs** (5 December 2026; §9), all accepted. Every earlier
  live run is hello-world's or loan-renewal's, neither of which has a form. The three plans
  haven't been read for the two points ADR 0049 leaves to a live set, whether a form's reason
  for asking and the audit view's resolution text should reach the model (ADR 0049
  Consequences, "Revisited on evidence").
- **Running the first live set showed two process faults.** Both are recorded from the session
  that ran it; no retained file shows the first:
  - evaluations started together shared one scratch script name, and one evaluation ran
    another's script. The record it wrote matched, and the skill gives its scratch files no
    name of their own;
  - the skill was edited during the set, which changed its hash, so one run was scored again
    and its first evaluation files were replaced. That run's evaluation is the one scored
    under a different skill version from the other five.
- **Live steps are listed by name** in `build.zig` (the steps no automated step may reach),
  `.claude/settings.json`, `.claude/hooks/guard-bash.sh`, `.claude/hooks/live-e2e-approval.py`,
  AGENTS.md and CLAUDE.md "Live and billed steps". The Plan live step is in `build.zig`, the
  guard hook and AGENTS.md, and in the settings as `zig build e2e-plan`; CLAUDE.md lists no step
  of its own. `/live-e2e --plan` records the Plan runs a request names in
  `live-e2e-approval.py`, and the guard hook passes exactly those launcher runs. A step outside
  those lists runs without a prompt, because `Bash(zig *)` is allowed. All but `build.zig` are
  policy files, changed only when the user asks (CLAUDE.md "Claude Code setup").
- **No project to plan against.** Hello-world's case sits under
  `test/e2e/wf-001-hello-world/node-vitest/`, with its rubric at `rubric/spec.json`;
  loan-renewal's is flat. Both select no preset (`principles/toolchain.yaml`: `presets: []`)
  and install no project files, yet both cases' principles are
  written for a Node, TypeScript and Vitest project (`architecture.md:6`,
  `project-structure.md:36`). That stack's design preset, `node-vitest`,
  is in the current contract (10-toolchain-presets.md §10.9; Phase 2) and installed by no case
  until Phase 6. The stack's rules are preset data, never engine code (ADR 0051; PD7).
  - **Recommended:** one minimal project per case, with no feature code, as case principles never
    anticipate a story (AGENTS.md "Testing expectations"): `package.json` with TypeScript and
    Vitest dev dependencies and `build` and `test` scripts, `tsconfig.json`, an empty `src/`,
    and a preset for that stack that the case installs and its `toolchain.yaml` selects (PD7).
    Plan then has real facts to select or misstate. ADR 0050 Decision 13 later gives
    loan-renewal's project code that predates its story (PD19).
  - Both workflows read the case's one `principles/toolchain.yaml`, and Spec's token grammar
    reads the compiled naming policy (`src/actions/reference/prepare_reference_tokens.zig:49`,
    `:83-84`), so selecting the preset changes Spec's input too. For Spec that is an input
    change: it shares a build if the Spec guard (§9) shows its requests unchanged, and is kept
    or reverted like any other if not (SPEC01 §2). Likely unchanged, though not checked:
    neither reference names a file, a tool or an extension (`stories.md` in each case), so new
    extension and manifest rules likely add no token. The project's files were scaffolded
    without that selection (PD17).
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
      for the real model. The Plan case contract was built on this reading: a corrected copy is
      the user's input to Plan, as PD4 makes the `spec.md` on disk, and stands in for no model
      output of Plan's own (e2e.md "Live Plan E2E test"). The user asked for the harness and
      has not ruled on the reading itself.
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
    passed. The Plan workflow, case contract, rubric and runs followed at the user's direction
    (§9).
    - **Layout.** Each Plan case lives in its feature's `wf-*` directory, beside the Spec case
      whose principles and configuration both workflows read (Plan reads no reference, PD4):
      its stored input under `plan/`, its case `plan.case.json` and its evaluation case
      `plan.evaluation.json`. One rubric serves the three cases, `test/e2e/plan/rubric.json`.
      The case file isn't named
      `workflow.case.json`, which the live-e2e approval hook and the code-heuristics inventory
      read as a Spec case wherever it sits under `test/e2e`. A Spec case copies only the files it
      maps, so Spec's case inputs and requests are unaffected; but every file under `test/` is a
      build-identity input (`build/provenance.zig:21`), so these files change the
      `source_sha256` a Spec run records, and are edited only between Spec sets.
    - **Placeholder projects,** one per development case as §8 recommends, beside the
      principles: `test/e2e/wf-001-hello-world/node-vitest/project/` and
      `test/e2e/wf-002-loan-renewal/project/`; the conflict case would map loan-renewal's, as it
      maps its principles. Nothing reads them until a Plan case maps them, and none of the
      three built cases does. Their `build` and
      `test` scripts and TypeScript and Vitest dev dependencies are §8's minimum; the version
      ranges were chosen at scaffolding, and the empty `src/` is for the case's `directories`
      list to create (design/harness/e2e.md:301-302). No preset for the stack until Phase 2
      (PD7).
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
  - **The bar in use:** rubric `plan-quality`, revision 2 (`test/e2e/plan/rubric.json`), carries
    R8's values (acceptance.md:9-13): an 80% aggregate, and 3/4 on each of six criteria
    (requirement preservation, source-grounded design, verification adequacy, design
    specificity, internal consistency and project-constraint compliance), with `organization`
    counted and no minimum. It was built at the user's direction ("action the above
    recommendations"). The agent chose the criteria, their equal weights and their anchors, and
    the user hasn't reviewed them: the bar stays the user's to approve, as R8's was. Revision 2
    rewords four descriptions, one evidence instruction and six anchors that assumed a design
    and a verification on every record (requirement preservation, verification adequacy,
    internal consistency, organization); scores, weights and thresholds are unchanged. The
    rewording follows from the split and was not among the user's recommendations. The six judged runs were scored under
    revision 1, so a score under revision 2 isn't one of their set.
  - **The bar failed three live plans in all.** All six judged runs of the first live set
    passed, at 82.14% to 92.86%, with no critical failure, although each has three to seven
    filed defects (§9 "First live set"). Of the later sets, three failed runs (one on the
    prompt that separated a record's kind, two on the code-span build), each on a criterion
    minimum (§9). The panels show the rubric rejects plans with one planted defect (see
    "Judge reliability" above).
- **Defect classes.** Built: eleven classes, each owned by one criterion, in the skill
  (`.claude/skills/evaluate-plan-e2e/SKILL.md:62-98`); they are the judge's advisory labels,
  never computed by code. Still to come, with the units that make them possible:
  - defects the engine catches before publication, counted as rejected attempts: an unknown
    fact, file or command ID and an invalid path (Phases 2 to 4). The slice's one such class, a
    missing, repeated or foreign row number, is in the report's rejections, and no live run has
    had one;
  - a prose claim about the project that its facts don't support, which a judge can score only
    once a case has a project and facts (Phase 3). Until then the judge has no source to hold a
    plan's statements about the project against: its sources are the specification, any
    answered question and the principles.

## 9. Phased rollout (started 3 December 2026)

The user actioned Plan on 3 December 2026 and had the phases built from Phase 1 (ADR 0050's
decision authority); ADR 0034's gate isn't declared passed. The thin slice the user directed
earlier is the last block of this section.
Increment 3 (design.md:715-725) is Phases 1 to 7, less plan review and the Tasks gate,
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
  passed. Only a judged live set says anything about output quality (AGENTS.md "Model output,
  prompts and evidence"): Phase 9's for the full path, and the slice's first set for the slice.

**Phase 0. Decisions and design.** No code. **In part** (3 December 2026): ADR 0050 records
PD1, PD2, PD6, PD7, PD14 and PD15 with the clauses each amends, and PD7's first form, PD11,
PD13 and PD14's manifest facts as amended, and Phase 3's decisions of 5 December 2026, and
the same day's Decisions 10 to 14 (PD9, PD16 and PD19, and PD12 and PD18 in part). Owed: the
§13 rewrite and the Plan feature contract below.

- The others are settled as the design reaches them: Decision 10's two open items, PD7's
  name for a second source file and the rest of PD18 with Phase 6 and Tasks; the rest of PD12
  with Phase 7; the rest of PD8 with Phase 6; PD17's bar with Phase 8 (its input is decided);
  PD10 with approval; PD20 before a model answer selects a file, a name source or a command
  (Phase 6). PD3 is
  decided and built with the first `PNN` form.
- The design rewrites Plan's §13 entries (design.md:392-394), whose Proposed entries still name
  the input authority and review units ADR 0050 Decision 3 replaces (13-05:563-576), and writes
  a Plan feature contract, as F0100 is Spec's.
- **Proof:** none of its own. Each clause is proven by the phase that builds it.

**Phase 1. Plan entry.** Needs PD4, PD11 and PD13. **Built in part** (3 December 2026): the
thin slice built the invocation, the inputs stage action and the gate under ADR 0049 Decisions
1, 2 and 6. Shown: the gate's accepted edits, a duplicate ID and a deferral
(`src/domain/plan_inputs.zig`), the stage (`src/plan_inputs_stage_test.zig`), the blocked and
published runs the thin slice names, and, for each publication `verifyPublication` checks
(`test/integration/workflow_tests.zig`), `spec.md` re-rendering to its own bytes and passing
the gate. Built 4 December 2026 (ADR 0050 Decision 7): Plan reads its toolchain first
(`prepare-toolchain`), and the gate is its own action, `gate-plan-inputs`, after the feature log
activates, so a refused entry is logged with its typed cause (the blocked-run test in
`test/integration/workflow_tests.zig`). Owed:
- naming the record that has no ID: ADR 0049 Decision 2 blocks with the typed cause alone;
- the round trip for every scripted Spec publication, not only those `verifyPublication`
  checks;
- the accepted cases through the production composition (`clarifications.json` changed or
  removed, the reference changed), each with no provider request;
- the Spec guard on a retained freeze for this build.

- **Delivers:**
  - a feature-only invocation contract and an inputs stage action, which shares the feature
    and path steps of `prepare-inputs` (`src/domain/feature_selection_steps.zig`) and reads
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

**Phase 2. The toolchain's stack rules.** Needs PD7 and PD14, both decided with the first-form
rules (ADR 0050 Decisions 4 and 5), under ADR 0051: the engine stays tech-stack agnostic, and
every stack fact is preset data.

- **Built** (4 December 2026; ADR 0051 "Consequences"): presets declare their stack's naming
  rules, `project.zig@1` is out of the engine registry, and the tests that selected it use a
  preset fixture (`src/test_fixtures/stack_preset.zig`). Then the rest of what is delivered
  below: the preset gains `files`, `placements` and `commands` (F0003 §3.2;
  `toolchain_schema.zig`, `toolchain_stack.zig`, each installed preset's closure checked by
  `toolchain_registry.zig`), the engine's `kebab-case@1` transform
  (`name_transform.zig`) and the path checks, inference and candidate chain
  (`project_path.zig`). Its proofs are the tests of those files and the adapter's
  (`toolchain_documents.zig`).
- **Built** 5 December 2026, with Phase 3 (user: "yes to both"): the design preset for the
  cases' stack, `design/toolchainPresets/node-vitest.yaml`, in the current contract and one
  preset for the whole stack, as 10-toolchain-presets.md §10.9 now asks (user: "merge into
  node-vitest.yaml, each stack will be managed independently"). No command runs `npx`, and none
  fills `typecheck` or `lint`, which the case projects have no script for. The case preset is
  deleted, and `src/plan_e2e_input_test.zig` reads the design preset. No case installs it yet
  (Phase 6).
- **Open:** the placeholder grammar (ADR 0050 Decision 4); the design presets fill no
  `add-dependency` until it is decided.
- **Delivers:**
  - the closed contract by which a preset declares typed file kinds, roots, manifests,
    placement options and commands, in the preset document, one shape for every stack,
    package management included, with the engine's validation of it through the registry and
    the safety gate, and the engine's versioned, stack-neutral name transforms;
  - a Node, TypeScript and Vitest preset as development-case data (§8), never engine code.
- **Proof:**
  - accepted and rejected presets, with unknown fields and a version mismatch, and fixed test
    vectors for each name transform (10-toolchain-presets.md:159-162);
  - a second, unrelated stack's preset is accepted with no engine change;
  - path properties (invariants 2, 4 and 12): a normalized path normalizes to itself, a
    proposal meets its declared kind, an existing file maps to exactly one kind, and a
    non-portable name or an engine root is rejected;
  - a candidate built from an option and a name source passes the same chain as an existing
    path;
  - the Spec guard: a project that selects no preset compiles the same naming policy. Shown
    for the review fixes of 4 December 2026 (Spec request projections identical before and
    after); owed against a freeze from before Phases 1 and 2, which no run kept.

**Phase 3. Project discovery, file registry and repository facts.** Needs PD15 and Phases 1
and 2.

- **Built** 5 December 2026, as ADR 0050 Decisions 4, 6 and 9 decide it
  ([13.2](../design/contracts/actions/13-02-invocation-stage-gates.md#preparerepositoryaction-prepare-repository)):
  - the preset contract `toolchain-preset/v4`, with `excludedFolders` (F0003 §3.2); a
    version-3 preset is rejected;
  - the stage action `prepare-repository` (`src/actions/plan/prepare_repository.zig`), after
    the gate in `plan.workflow.yaml`, with its binding (`src/application/repository_workflow.zig`),
    its rules (`src/domain/project_files.zig`, `src/domain/repository_facts.zig`), its reader
    (`src/adapters/filesystem/project_source.zig`) and the `project_read` capability, which
    the root registry issues (`projectFilesRead`) and `core.plan-output@1` alone permits;
  - the shared scan and validator extended, with no second walk: a walk over several roots
    with one budget, folders skipped as data, each limit named, and, for discovery only, a
    name not every target accepts recorded (`directory_inventory.zig`); a case-fold
    collision returned with both paths, and entries that are one physical file left to the
    caller (`source_inventory.zig`, `check` and `aliases`);
  - (user, the same day: "yes to both") each root found by listing the folder that holds it,
    once per walk (`Walk.find`), so a root on disk only under another spelling is a rejection
    on every host; a kind root inside a walked root checked where the walk meets it; two roots
    spelled apart planned as a collision; hard-linked entries, across roots, each rejected; and
    every recorded path in NFC.
- **Proof:** the domain tests of `project_files.zig` and `repository_facts.zig`; the stage,
  reader and shared-walk tests (`src/project_discovery_test.zig`), which include a root found
  only under another spelling, in letter case and outside ASCII, and hard links on a real tree;
  the preset contract's tests (`toolchain_stack.zig`, `toolchain_documents.zig`); the
  integration scenarios "a Plan run walks the selected kinds' roots, ..." and "a definition
  that walks the project under a policy without the project-read capability is rejected at
  compilation"; the stage's ADR 0031 rule in `src/architecture_test.zig`. Two names on disk
  that differ only in letter case are proved in the domain only: the test host's filesystem
  can't hold both. The Spec guard for the shared scan and validator: freezes taken before and
  after (`evaluations/request-projection/phase3-base`, `phase3-change`; 148 scenarios, 1,853
  calls) are byte-identical, and the cases' offline Spec runs still publish; so is the freeze
  after "yes to both" (`phase3-roots`).
- **Moved to Phase 6** (5 December 2026, user: "yes to both"): installing and selecting the
  design presets in the cases, with the Spec guard for that selection. The request-projection
  freeze records only the scenarios of `test/integration/workflow_tests.zig`, whose toolchain is
  their own fixture, so it cannot show the cases' selection leaves Spec's model input
  unchanged.
- **Deferred** (5 December 2026):
  - a project whose source sits at its root, which no kind root can name
    (`src/domain/toolchain_stack.zig:25`), until a case has that layout;
  - what stops a selection that classifies none of the project's source, which gives an
    empty registry and a plan written as if the project had no code, until the first
    development case with existing code, as PD19. Its kinds may be rooted elsewhere, no
    naming rule may match (`src/domain/project_path.zig:78-85`), an excluded folder may
    cover a kind's root, or no preset may be selected. Both cases have no code, so an empty
    registry is right for them;
  - an excluded-folder entry that names every folder of one name, until a case has, at no
    fixed path inside a kind root, a folder that is large or holds files of a declared kind.
    Until then such a folder is walked and its files of a kind are registered as source;
  - a filesystem whose listing reports no entry's kind. Discovery looks at such an entry when
    it finds a root, but the shared walk records each one inside a root as special, so the
    registry holds none of its files. Looking at each one changes the scan that principle
    capture and reference ingestion share, which the request-projection freeze can't observe;
    it waits for a case on such a filesystem.

**Phase 4. Plan records, validation and views.** No model. Needs Phase 3. Its decisions are
made: ADR 0050 Decisions 10 to 12 and 14 (PD9, PD12's checks, PD16 and PD18's rows).

- **Delivers:** the plan record types and the plan ID ledger, the §18.6 checks ADR 0050
  Decision 14 lists as built, what a plan holds, and the renderers of `plan.md`,
  `research.md`, `quickstart.md` and `data-model.md` with the content Decision 10 gives each.
  Decisions 10 to 12 add contract and decision records to those types and have rows select
  them in place of prose.
- **Proof,** on typed plans built for each development case's offline Spec publication and for
  one unrelated domain:
  - each check has an accepted and a rejected plan: a missing or repeated coverage row; an
    unknown fact, file or command ID; a path outside its kind's root;
  - each view has golden bytes and renders identically twice (invariant 15; 28-testing.md:414);
  - a view cites each specification record by its ID and prints none of its text, and an
    expected result that is exact text names its record;
  - a contract result, or a check's expected result, that names no specification record is
    rejected (ADR 0050 Decision 12);
  - IDs are monotonic, and none is reused across a prior ledger.
- **The evidence behind its decisions** (decided 5 December 2026 as recommended; each is
  reasoned from the contracts and shown by no run, except where a count is given):
  - **No minimal-change or task-generation text** (ADR 0050 Decision 10). By the agent's
    reading, 5 of the 17 filings of the set of 5 December 2026 name the free-text approach as
    a part at fault (`…08-48Z…` D1, `…09-15Z…` D1, `…09-40Z…` D1, `…11-10Z…` D1, `…11-30Z…`
    D3); that these two texts would fault as the approach did is speculative.
  - **The manual-check rule** (Decision 10). The design preset the cases are to select
    (Phase 6) declares `vitest.file`, so every check in the three cases is automated.
  - **A decision's typed links** (Decision 12). The request carries the principle files as
    text with no path and no number (`carry`, `src/domain/specification_principles.zig:20-27`;
    `src/domain/plan_request.zig:179-181`), and numbering them changes a carrier Spec shares.

**Phase 5. Plan state and publication.** Needs PD2 and PD6, and Phases 1 and 4. Open: which
fact values the state holds until the Tasks gate assigns gate policies (ADR 0050 Decision 9).

- **Delivers:** the Plan state document and its parser; publication targets for the four views
  and the state, which is written last; read preconditions on the bytes the gate captured;
  staleness by comparing `spec.md`'s parse with the copy Plan's state keeps (PD4, PD6). With
  the state, two checks ADR 0050 Decision 14 leaves to this phase: the content checks Plan
  registers for Implement (18-plan.md:309) and the engine-derived progress status (:326).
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

**Phase 6. Model units.** Needs PD1, PD8, PD18 and PD20, ADR 0050 Decisions 10 to 13 (PD9,
PD16 and PD19 in part), and Phase 5. Builds SPEC01 C23.
Open: what refuses a path a plan proposes under an excluded folder (ADR 0050 Decision 4), or
builds by a placement under a kind root discovery rejected as found only under another
spelling, where the path would land in that folder on a case-insensitive host and beside it on
another (ADR 0050 Decision 6). Also open: the name of a second source file where the
specification has no entity (PD7).

- **Delivers:** `plan.workflow.yaml` with its prompts, schemas, contexts and packet guidance;
  one `request-model` step per unit, each carrying Plan's inputs as PD4 sets them (the parsed
  specification records, the closed forms' questions and answers, the principles under PD8 and
  the facts and file registry under PD15, and the selected files' contents once a case has
  code, ADR 0050 Decision 13); admission through the integer-choice and
  `exact_members` restrictions; proposals materialized into plan records; Plan's repair owners
  and variants; and, first, the design preset (`node-vitest`) installed
  in each development case and the conflict case and selected by their `toolchain.yaml`
  (moved from Phase 3), which the cases' Spec runs read too.
- **Order,** each unit landable alone and after the records it selects from (ADR 0050
  Decisions 10 to 13): touched files and new-file intents, with the selected files' contents
  once a case has code; the data model and contracts (Plan's first text fields, so C23's
  per-owner field enum lands here); decisions and principle consideration; coverage; checks.
  No approach unit is built.
- **Proof:**
  - for each unit, a scripted answer is admitted and reaches the next step, and a rejected one
    (an unknown ID, a missing or repeated member, a filename where an option is asked) takes
    its correction or repair, or fails at the retry limit with nothing published;
  - for the selected files' contents (ADR 0050 Decision 13): a file within the read limit
    reaches the request whole and one over it is rejected with its reason and never cut; a
    file whose text reads as an instruction changes no selection, schema or path (PD20);
  - a placement that can build no file of its kind (`project_path.zig`, `outside_kind`) is
    reported as the toolchain's fault, not the plan's (10-toolchain-presets.md:174);
  - an offline Plan run on each development case's offline Spec publication ends at
    `plan_review_pending`;
  - the request projection records Plan's requests from here on, with the request count PD8
    depends on;
  - the Spec guard, which covers C23: each Spec field serialises under the same name;
  - for the cases' preset selection, which the freeze cannot observe (Phase 3): either the
    projection extended to the cases' offline Spec runs shows Spec's requests unchanged, or the
    selection is a measured Spec change with live runs on both development cases, each run
    approved.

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

- **Delivers:** a Plan case, report, measures and adjudication record with their build steps;
  Plan rubrics; Plan support in the evaluate-e2e skill; the live-step lists (§8). The stored
  inputs and placeholder projects in the `wf-*` directories, and their codec test, are
  scaffolded (PD17).
- **Built with the slice:** what §8 lists as built. **Still owed:** a project mapped into each
  case and Plan run measures.
- **Proof:**
  - the contracts' accepted, rejected, unknown-field and version-mismatch fixtures;
  - an offline harness run of each Plan case, fed by its stored input, reaches publication
    through the production composition and the oracle;
  - Plan's gate accepts each stored input (the scaffolded codec test already requires each to
    parse and render back);
  - `zig build test-build-isolation` rejects an automated step that reaches the Plan live step.

**Phase 9. Live Plan set on the full path.** Each run needs its own approval (AGENTS.md).

- A Spec set on the Plan build is the live evidence for the case-input change; it replaces a
  stored input (PD17) only where the codec changed. Three Plan runs of each Plan case follow
  (SPEC01 §2 rule 4), each adjudicated. Nothing is decided on the reserved qualification features (ADR 0034).
- **Result:** the baseline that later Plan changes are measured against: the publication rate,
  the engine-rejected attempts, §8's defect counts, and the tokens and requests of each run.
- The slice's first live set (below) is that baseline for the slice only. It isn't Phase 9's:
  the build has no discovery, facts, paths or state, no Spec set ran on it, and the conflict
  case wasn't run.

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
| File content in model requests until a case has existing code, and a project whose kind roots hold more than 1,024 files or 8,192 entries | PD15, PD19 |
| Renderer versions in state and views | PD13 |
| More than one environment, and name sources beyond the feature ID and entity names | PD7 |
| Research adapters and dependency proposals | PD9 |
| A contract view in a registered format, and the view registry | PD16 |
| AST and import facts (18-plan.md:90, :95), and §10.5's content-reference coverage | PD7, PD19; a parser library needs an ADR first (§4) |
| The raw path fallback, off by default (18-plan.md:211) | None |

It keeps the entry gate, discovery, repository facts, typed paths, coverage, rendering, typed
blocks for gaps and whole-workflow validation. Whether those decide output quality is Phase 9's
to show.

**Thin slice built ahead of the phases (ADR 0034's gate not declared).**
The user directed it: `plan-generation --feature F` reads the published `spec.md` and the closed
`clarify/SNN.md` forms, gates them, makes one `request-model` step, renders `plan.md` and publishes
it through the generic output writer. It stands in for Phases 1, 4, 5, 6 and 8 only as far as that
path needs; it has no Plan state document, no discovery or repository facts, no preset-declared stack rules,
no model review, no approval and no `plan_review_pending`, so nothing here is staleness-checked
after publication (only the writer's recheck before it writes).

- **Owners:** the invocation `plan_invocation.zig`; the inputs stage action
  `actions/plan/prepare_plan_inputs.zig` (its feature-selection steps are shared with Spec's
  through `feature_selection_steps.zig`) and its gate `plan_inputs.zig`; the request packet
  `plan_request.zig`; admission and rendering `plan.zig`; the model-facing assets
  `design/workflows/plan/`; the profile `core.plan-output@1`.
- **Contract:** [ADR 0049](../design/decisions/0049-plan-first-slice.md) (Accepted) records the
  slice's decisions: the form reading, what blocks and what fails, the row by the record's
  role, the printed title and story, the code spans, the writer's recheck, shared steps and
  the principle carrier. Its actions are in §13.2 and §13.5 of the catalogue.
- **Shown offline:** a request projection taken before the slice equals one taken after (the Spec
  guard), and a scripted run through the production composition publishes `plan.md` for each
  stored input. An invalid answer ends `invalid` with nothing written; an open form, a missing
  `spec.md`, an unparsable one and the incomplete `spec.md` a paused Spec run publishes end
  `blocked` with no model call. A Plan run in the directory the offline Spec run published, beside
  its logs, publishes, and a Spec rerun beside Plan's logs publishes
  (`test/harness/integration/tests.zig`; `src/plan_inputs_stage_test.zig`;
  `test/integration/workflow_tests.zig`, "inputs a plan can't be made from block the Plan run
  before any model call and publish nothing"). Those tests passed on 3 December 2026.
- **Evaluation:** §8 says what of the harness is built and what isn't.
- **Owed from the phases it stands in for,** each a proof its phase lists and no slice test
  names:
  - Phase 4: every check and view but `plan.md`'s, and an unrelated domain among the typed
    cases: the stored inputs and the inputs fixture (`src/test_fixtures/plan_inputs.zig`) are
    the development cases' domains;
  - Phase 5: the state contract and a Spec rerun beside Plan's output;
  - Phase 6: every unit but the one request, with its repairs.
- **First live set** (1 December 2026, at the user's request), run on the first build: a design
  and a verification for every covered record, and the story and title as parsed values. The
  build since is different (PD18), so a next set compares two builds, not one. Seven runs, each
  one model call with no correction or re-send:
  - one of loan-renewal before the rubric existed (`2026-12-01T21-34-48Z-f6af1277…`, build
    source `98792ee2…`, 13,190 tokens), published and never judged;
  - three each of hello-world and loan-renewal on one build (source `ba73b811…`), all
    published, judged by `/evaluate-plan-e2e` and passed
    (`evaluations/plan-e2e/2026-12-01T23-*`; `evaluations/plan-adjudications/`):

    | Run | Case | Score | Filed defects | Tokens |
    | --- | --- | --- | --- | --- |
    | `23-46-50Z-7904a5bf…` | hello-world | 85.71% | 6 | 11,895 |
    | `23-53-21Z-7af81c07…` | hello-world | 85.71% | 4 | 12,067 |
    | `23-54-06Z-8bd5b4bc…` | hello-world | 92.86% (second scoring, §8) | 3 | 12,067 |
    | `23-47-25Z-0fea87b6…` | loan-renewal | 85.71% | 4 | 13,218 |
    | `23-53-40Z-5fc4f94c…` | loan-renewal | 85.71% | 4 | 13,201 |
    | `23-54-21Z-d9fe2cfd…` | loan-renewal | 82.14% | 7 | 13,214 |

  - **Defects by class,** over the six stored evaluations (28 filed; the judge's advisory
    labels; five evaluations under skill `b6a69c60…` and the rescored one under `9e3d86b0…`,
    pooled): `contradiction` 6, `unspecific_design` 6, `principle_breach` 5, `ambiguity` 5,
    `vacuous_verification` 4, `rendering_artefact` 1, `engine_vocabulary_leak` 1. None was
    filed as `lost_requirement`, `weakened_obligation`, `unsupported_addition` or
    `placeholder`.
  - **By the judge's origin label:** `model_noncompliance` 11, `request_content` 7,
    `source_input` 5, `engine_projection` 4, `prompt_or_schema` 1.
  - **What it shows.** The path publishes on both cases, six of six, and no stored evaluation
    filed a design or verification that loses or weakens its requirement. What it doesn't:
    that the plans are good enough to build from, since the judge's scores aren't shown to
    repeat (§8) and no plan was planned against a project; or anything about the conflict
    case's form.
  - **What it found** is in PD8 (a principle with no row), PD18 (a row per record, model
    prose, the story's projection, the prompt's "record") and §8 (the judge and the set's
    process). No change is decided on it: each is one set on one build, and a change is
    judged by a second set against this one (AGENTS.md "Model output, prompts and evidence").
  - **Changes to the slice, in order.** Built on 3 December 2026: the row split by record role
    and the printed title and story (PD18; ADR 0049 Decision 3), with rubric revision 2 and the
    calibration panel (§8). The split's own set is the first measure of that change, against the
    first live set above, on a changed build and a revised rubric. **The result that would
    reject the split:** a set on both development cases that files no fewer `unspecific_design`
    defects by class than the first set and shows a requirement or behaviour design thinner
    than the criterion rows were. A set is read by its criterion minimums and its defects by
    class, not its aggregate, which moved by up to 10.71 points between two scorings of one
    plan (§8). A row for each principle file was built the same day and removed (PD8).
  - **Sets after the split and the principle rows** (3 December 2026, at the user's request;
    `evaluations/plan-e2e/2026-12-02T2*` and `2026-12-03T05-*`):
    - **Two sets of six on the split's build,** without principle rows (source hashes
      `76feaf80…` and `4501fbb3…`, which differ by one sentence of e2e.md): all 12 accepted,
      82.14 to 92.86%. `principle_breach` was filed in 11 of the 12 runs (13 filings), the
      obligation being the failure-behaviour rule and a rejected operation's unchanged state.
      `unspecific_design` was filed 3 and 2 times a set, against 6 in the first set, so the
      split isn't rejected by the test above.
    - **One set of six with the principle rows** (source `695d7fd6…`, skill `d5b8d6fa…`): all
      6 accepted, 82.14 to 96.43%, no critical failure. `principle_breach` was filed in 2 of 6
      runs (2 filings) and no `unsupported_addition`, so the test above doesn't reject the rows.
      The set was judged under a different skill version, which charges a principle text that
      only restates its file as `unspecific_design` (8 filings, against 5 over the earlier 12)
      and is stricter on principle compliance; `ambiguity` was 9, against 8. An exact message
      lost its code span in every loan-renewal run of that build (ADR 0049 Decision 4's first
      form).
    - **A new defect the set found.** In 4 of the 6 plans every record's text holds a design
      and a verification, whatever the record is marked for, so the Design section carries
      verification text and the reverse. None of the 8 earlier plans that carry labels did.
      The principle rows' own form, a meeting and a check in one text, is the likely cause, as
      is the prompt's single line defining both kinds; neither is tested. A prompt that says
      a record's text is only its marked kind and a principle's text, unlike a record's, holds
      both was tried in the next set.
    - **One set of six on that prompt** (source `66c2e416…`, skill `d5b8d6fa…`): 5 accepted and
      1 failed, 85.71 to 92.86%. `principle_breach` was filed in 0 of 6 runs and
      `unsupported_addition` once, in a principle row. The pairing fell from 4 of 6 plans to
      1 of 6 (run 5, all six record texts), and one plan carried a design as a scenario's
      verification: AC-001's text begins "Design:" and names no check, so
      `verification-adequacy` scored 2 and the run failed adjudication, the first Plan run to
      fail. A fault of the record's kind therefore remained in 2 of 6 plans and decided a
      verdict, where the answer rows said nothing of a record's kind but the request's mark.
    - **Typed answer rows, built 3 December 2026** (user: "implement the typed answer rows by
      role"; ADR 0049 Decision 3): the answer is `{approach, designs, verifications}` and the
      request offers the two lists, each numbered from one, with an `exact_members` choice on
      each list's numbers and no choice members for an empty list. The kind of a text is the
      name of its list, so a text of the other kind is a missing row in one list and an extra
      row in the other, rejected natively. The prompt names the lists. Spec's request is
      unchanged: the request-projection freezes before and after the build are
      byte-identical. The build the next set measured also had a third list, of principle
      rows, removed below.
    - **One set of six on the typed rows** (source `0a3d30cb…`, skill `d5b8d6fa…`): all 6
      accepted, 82.14 to 96.43%, no critical failure. None of the 24 verification texts was a
      design, where the set before had one in 6 plans; typing fixes the list a text is in and
      not what it says, so that is a measure, not a guarantee. `principle_breach` was filed in
      3 of 6 runs (4 filings, all minor), and `contradiction` in 4 runs, three of them a
      principle text that overstates a reviewer check against a design. `internal-consistency`
      scored its minimum, 3, in 4 of 6 plans. `rendering_artefact` was filed in 3 of 6 plans, on
      both cases: the backslash that Decision 4's escape printed before each backtick of a
      model's code span.
    - **Code spans in the model's text, decided 3 December 2026** (user: "amend ADR 0049
      Decision 4 for the code spans"; ADR 0049 Decision 4): the text prints its inline code
      spans, as the shared scan finds them, as inline code and escapes every other byte, as the
      incomplete `spec.md` prints a claim's reading (ADR 0017). The request and the prompt are
      unchanged.
    - **One set of six on that build** (source `98957997…`, skill `d5b8d6fa…`): 4 accepted and 2
      failed, 85.71 to 92.86%. Both failures are hello-world runs whose `internal-consistency`
      scored 2: the approach has one domain function return both output lines, where the
      designs and the first scenario's verification have it return the greeting alone. Each
      case's request is byte-identical to the typed-rows set's, so the build changed the
      printing only, and the failures are sampling under that request. `rendering_artefact` was
      filed in 0 of 6 plans, and 2 plans held model code spans, which printed as inline code.
      None of the 24 verification texts was a design. One loan-renewal run's first answer was
      rejected at `/designs` for its row count and corrected by the protocol retry, in 2 calls
      and 31,744 tokens, against 1 call and about 14,000 in the other runs. By class:
      `contradiction` 6 filings in 6 runs, `ambiguity` 7 in 5, `principle_breach` 3 in 3,
      `unspecific_design` 2 in 2, `vacuous_verification` none.
    - **Principle rows removed, 3 December 2026** (user: "remove the principle rows from the
      plan"; ADR 0049 Decision 3, PD8 above): the answer is `{approach, designs,
      verifications}`, the plan has no Principles section, and the request still carries every
      principle file's text, through Spec's carrier and with no path. No live set ran on this
      build. Every set above that has a principles section, and the panels, measured the
      build with rows; the evaluation skill's principle-text scoring rules were deleted with
      them, so sets scored before and after aren't compared (SKILL.md section 5).
  - **Set on the Phase 3 build** (5 December 2026; user: "run 3 e2e tests per test case with
    evaluation for both spec and plan"; `evaluations/plan-e2e/2026-12-05T00-*`; source
    `9c0e74cc…`, revision `60b15b50`, modified; skill `b7d92f7d…`, rubric revision 2): three
    runs each of hello-world, loan-renewal and the conflict case, which had no live Plan run
    before. Each was one model call of 11,971 to 13,741 tokens. All nine published and were
    accepted, at 89.29 to 96.43%, with no critical failure. No run had a file to register
    (§8).
    - **By class** (17 filed): `ambiguity` 5, `contradiction` 4, `vacuous_verification` 3,
      `principle_breach` 3, `unspecific_design` 1, `weakened_obligation` 1.
    - **By cause,** the agent's reading of each filing's description, not a judge's label:

      | Cause | Filings | Runs |
      | --- | --- | --- |
      | Two parts of a plan describe one operation differently: what it is given, what it returns or which unit writes the output (the four `contradiction` filings: two hello-world, two conflict case) | 4 | 4 |
      | Hello-world's date and time format, which the specification doesn't state, left open or given as an example | 3 | 3 |
      | An exact message written without its code marks | 3 | 3 |
      | A refusal's check that asserts only part of the state the principles require unchanged | 2 | 2 |
      | A check that can pass on a wrong build: its data doesn't pin the condition, or it builds its own input (`…11-30Z…` D2, `…11-52Z…` D1) | 2 | 2 |
      | An operation's input left undecided, the clock, in the same words in two parts (`…09-15Z…` D1) | 1 | 1 |
      | A requirement reworded with an undefined term | 1 | 1 |
      | An approach that rules out the error report the principles require | 1 | 1 |

    - **Reprinted text.** The specification records and their source lines, which the engine
      prints, are 24 to 40% of each plan's words, counted over every line but the headings:
      24 to 26 in hello-world, 32 to 35 in loan-renewal and 38 to 40 in the conflict case. A
      count that takes a different line set moves each figure by about a point.
    - **What it is for:** the set that a build of ADR 0050 Decisions 10 to 12 is compared
      against (§6).
  - **The Spec guard.** The freezes compared for the slice's builds (above) were deleted, so
    none is retained for those builds' sources, and no live Spec set ran on them. The request projection
    taken before and after the row removal is byte-identical (`diff -r`, empty), and was
    deleted after the comparison.
