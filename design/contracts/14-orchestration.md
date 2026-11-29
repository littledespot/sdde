# 14. Orchestrator composition

Part of the [proposed design](../design.md#14-orchestrator-composition), as amended by the
[accepted ADRs](../design.md#32-accepted-and-deferred-implementation-choices).

[View the Orchestrator composition sample](../code.md#orchestrator-composition).

An orchestrator “contains” children through composition. It does not contain their logic. Actions expose no child collection or dispatcher, so an action cannot contain or call an orchestrator.

- For project workflow execution, every reusable workflow operation described in this section is
  available through one unversioned registered operation ID and is selected only by a YAML
  `use` field, directly or inside compiler-expanded local subgraphs under ADR 0013.
- An operation may coordinate the actions needed for its single atomic responsibility, but it
  returns a typed outcome without selecting the next workflow operation.
- The YAML `on` mapping alone selects that successor.
- Whole-stage `Specify`, `Plan`, `Tasks`, and `Implement` orchestrators are prohibited because
  they would duplicate and hide the compiled workflow graph.
- Only engine-kernel work ([ADR 0005](../decisions/0005-workflow-defined-operations.md)) is
  not callable from YAML. It includes the [ADR 0032](../decisions/0032-engine-routines.md)
  engine routines and [ADR 0030](../decisions/0030-engine-owned-model-request.md)'s stage
  sequence of one model request ([§6.2](06-pipeline-nodes.md#62-orchestrator-rules)): the
  `request-model` step is selected by `use` and its successors by `on`; its stages are not.

### 14.0 `WorkflowEngineOrchestrator`

This capability-free root orchestrator executes one explicitly requested
workflow without branching on workflow names:

1. receive the validated result of the startup engine routine
   ([ADR 0032](../decisions/0032-engine-routines.md)), which the composition root runs
   before the engine starts so configuration roots, the complete workflow inventory,
   compiled graphs, and registry validate before workflow-specific work; the engine
   invokes no binding for it, and it acquires no workflow execution
   capability;
2. invoke `validate-workflow-operation-registry`, then `ParseWorkflowInvocationAction`
   (`parse-workflow-invocation`), through runner-owned bindings to obtain one explicit
   `WorkflowId` and the unchanged workflow-specific arguments;
3. invoke `select-compiled-workflow` through its runner-owned binding for that
   validated `WorkflowId`;
4. receive from the runner the selected graph's bound registered operations;
5. invoke the fixed provider-bootstrap engine routine through its runner-owned
   binding; its requirement step inspects only the selected graph's compiled model-binding
   requirements and provider-call capability, and its provider-file steps run only when
   those require it ([ADR 0004](../decisions/0004-model-provider-bootstrap.md),
   ADR 0032, [§15](15-bootstrap.md));
6. invoke the selected graph's registered capability-free invocation-contract
   node through its runner-owned binding to validate the remaining arguments
   and produce the typed run context;
7. start at the compiled entry node with that context; the selected graph owns
   any later project, feature, toolchain, or other workflow-specific setup.
   After each applied child outcome, follow only the matching validated typed
   transition; and
8. return the compiled terminal outcome.

- It does not parse a workflow definition, compile a graph, construct a node or binding, invoke
  a node directly, inspect domain data, or receive any operation port.
- Unknown workflow IDs, missing operation bindings, unhandled outcomes, invalid graphs, and
  capability-policy failures stop before the selected graph runs.
- The runner remains the sole node invocation and delta-application owner. It also owns the
  execution allowance and finite-iteration state, starting from the compiled retry-derived
  allowance ([§6.3](06-pipeline-nodes.md#63-reordering-and-composition-rules) item 8). The
  orchestrator neither inspects population data nor chooses an implicit loop successor.

- An invocation operation has one responsibility: turn the preserved workflow-specific arguments
  into that workflow's validated typed run context.
- It may be a capability-free orchestrator over runner-bound parse and validation actions,
  neither of which receives the invocation contract itself or invokes the other.
- It may instead be an [ADR 0031](../decisions/0031-stage-actions.md) stage action
  ([ADR 0032](../decisions/0032-engine-routines.md)). Such a stage action is named by the
  definition's `invoke:` field, not a graph step, and has no `on` map; the engine runs it
  through its binding before the graph starts and reads its `ok` or `failed` outcome.
- [13.2](actions/13-02-invocation-stage-gates.md) catalogues the `specify` invocation
  operation.

### 14.1 Model-operation composition

- Generation is not a hidden orchestrator.
- A workflow declares separate generic steps for authority reconciliation, context construction,
  model invocation, result validation, clarification, repair, and acceptance as required by that
  workflow.
- Each step returns only its registered typed outcomes.
- The YAML graph declares every branch, including clarification, retry, repair, failure, and
  cancellation. Under [ADR 0030](../decisions/0030-engine-owned-model-request.md), model
  invocation is one `request-model` step, and its protocol correction runs inside that step
  under its declared `retry-limit`.
- Every retry-capable operation instance declares its own bounded limit, which the compiler
  binds to monotonic accounting and which no transition cycle can bypass.
- The workflow execution's total-token budget comes from the project configuration
  ([ADR 0011](../decisions/0011-provider-owned-request-limits.md)), not the selected policy.

Bounded collection operations may return `more` for successful progress with
remaining work. It is a registered, non-terminal outcome: YAML declares its
successor and every cycle still requires the existing monotonic bound. No policy
may admit `end.more`; it grants no acceptance, gate or completion authority.

Native iteration may instead use the registered finite-population and cursor
contract of [§6.3](06-pipeline-nodes.md#63-reordering-and-composition-rules) item 8.

Configured JSON part composition is specified once in
[ADR 0016](../decisions/0016-configured-json-response-composition.md). It reuses
model-request subgraphs with explicit part call sites and ordinary typed transitions.
The compiler proves declared part dependencies; the composition resource schedules
nothing. Generic assembly is a pure child action with no model port or prompt.
The 1,024-step ceiling (ADR 0016) preserves visible detailed operations and
independent retry identities; there is no hidden dispatcher. Extraction uses this
shared implementation. Under ADR 0030, each part call site is one
`request-model` step with its `composition-part`; its retry identity stays independent.
Steps an [ADR 0031](../decisions/0031-stage-actions.md) stage action absorbs are its internal
functions, not visible operations.

### 14.2 `StageGateOrchestrator`

For the selected initial SDD workflow's predecessor gate it:

1. invokes stage-order validation;
2. invokes prerequisite presence/readability validation;
3. loads authoritative predecessor inputs through read/parse actions for editable `spec.md` and canonical-state read actions for generated stages;
4. invokes the registered predecessor validators;
5. invokes `CompareSpecificationIRAction` wherever the stage or fresh-invocation validation matrix requires the current normalized spec to equal the exact specification stored in `PlanState` (and records typed changed-record evidence when it does not);
6. loads/validates the current clarification registry and invokes `ValidateClarificationStageGateAction` for the requested stage;
7. invokes `ValidateWorkflowMetadataAction` for each metadata invariant, such as whether a reference view is expected;
8. invokes `AuthorityReconciliationOrchestrator` over the complete requested-stage gate projection and continues only from `all_resolved`;
9. returns the typed predecessor context or stops.

An unresolved `SNN` causes plan to terminate with `UPSTREAM_SPEC_CLARIFICATION_OPEN`; an unresolved `SNN` or `PNN` causes tasks to terminate with `UPSTREAM_PLAN_CLARIFICATION_OPEN`; any unresolved `SNN`, `PNN`, or `TNN` causes implement to terminate with `UPSTREAM_TASKS_CLARIFICATION_OPEN`. These are deterministic user-input errors with nonzero command status, not model-repair attempts.

The persisted stage status is advisory until these current artifacts pass. This provides sequential safety without fingerprints.

### 14.3 Task-scheduling operation

- The YAML-selected task-scheduling operation invokes `CalculateRunnableSetAction` over phase,
  dependencies, path sets, shared-resource locks, and command mutability, invokes
  `SelectRunnableTaskAction`, and invokes `ClaimTaskLeaseAction` to atomically reserve state and
  locks.
- It returns the typed lease outcome to the YAML graph and does not select the next operation.
- Every lease is released through its declared cleanup boundary on success, failure or
  cancellation; release evidence remains execution-local until the complete workflow output is
  validated.
- The initial execution policy uses concurrency one.
- Higher concurrency is permitted only for tasks whose validated graph says they are independent
  and whose candidate overlay changes can be applied without resource conflicts.
- “Different files” alone is never sufficient.

### 14.4 Atomic-repair operation

- Under [ADR 0033](../decisions/0033-generic-repair-operations.md), one atomic repair is a
  sequence of YAML steps: `authorize-repair` (which orders and selects the engine-chosen unit
  and binds its authorization), `build-repair-input`, `request-model` (ADR 0030, which takes
  no `owner`), `parse-repair` and `merge-repair`. The four repair operations each take the
  route's `owner`.
- The sequence performs one authorized repair attempt and returns its typed result; the runner
  applies native progress and operation/defect accounting under
  [§22.7](22-repair.md#227-repair-retry-limit-and-escalation).
- A further attempt, candidate validation, clarification, or terminal outcome is a YAML
  transition, not an internal successor choice.

### 14.5 User-review operation

- This YAML-selected operation presents engine-rendered plan or task views and waits for an
  explicit decision tied to the current `planStateId` or immutable `taskDefinitionStateId`.
- It first captures the raw submission and runs `ValidateReviewSubmissionAction` against the
  expected workflow revision, exact target, review-unit registry, decision shape, and bounded
  feedback.
- A stale or malformed submission is rejected before its authentication lease is consumed.
- Only a statically valid submission proceeds through `AuthenticateActorAction`,
  authentication-observation/evidence validation, and `BindAuthenticatedReviewSubmissionAction`;
  decision allocation/build/validation then consumes that exact binding.

- `approve` records approval and returns the typed approved outcome.
- `reject` records feedback without changing generated files and returns the
  typed rejected outcome with mapped IR unit IDs. The YAML graph selects the
  declared regeneration, repair, validation, and rendering steps; prior
  approval is cleared.
- Feedback that cannot be safely mapped to a bounded unit blocks for clarification; the engine does not treat direct edits to a generated view as feedback.

In non-interactive use, approval must arrive through an explicit API/CLI approval event or a deliberately selected policy profile. Merely invoking the next stage does not silently approve review output in the hardened default.

- The complete review output binds actor evidence, the review record/registry, state identities
  and the exact approved or rejected target; every join is validated before it publishes under
  [§25.1](25-publication.md#251-one-execution-one-output-boundary), and a failure records no new
  approval transition.

### 14.6 Protocol-retry operation

> [§22.7](22-repair.md#227-repair-retry-limit-and-escalation) states the
> [ADR 0030](../decisions/0030-engine-owned-model-request.md) change;
> the rules below apply to the `request-model` step's correction stage.

- The correction stage handles decoding/schema rejection and the approved
  missing-final-answer case under [§22.6](22-repair.md#226-unparseable-output). It prepares
  correction content; runner-owned bindings then reuse ordinary attempt and token accounting,
  provider invocation, observation validation and response admission (decoding and schema
  validation are one admission stage).
- [Explicit error guidance](22-repair.md#2262-explicit-error-guidance) changes
  request preparation, not orchestration authority. The kernel orchestrator follows typed
  outcomes; it neither derives explanations nor compares rejection evidence.
- A missing or invalid trusted call association fails closed; it is not malformed model content
  eligible for protocol repair.
- The stage cannot invoke candidate/semantic validators or reach `merge-repair`, because no
  repair authorization exists. The runner owns every retry count; exhausting the step's
  `retry-limit` is a terminal runner rejection, not a YAML outcome (ADR 0030).

### 14.7 `ClarificationLifecycleOrchestrator`

- This shared orchestrator coordinates Specify, Plan and Tasks clarification work through
  runner-owned bindings.
- For a typed need, it constructs the subject key, looks up the exact registry entry, validates
  uniqueness, allocates only when absent, and prepares the complete registry/forms through
  §23.2's persistence exception.
- It never interprets a question, chooses an answer or edits a form.
- Existing need-building bindings apply [§12.7's preparation contract](12-model-boundary.md#127-workflow-defined-model-operations);
  the orchestrator does not summarize evidence or merge answer authority.

- Reference refresh reconciles the complete previous/current conflict-subject sets in canonical
  key order.
- Same-key entries retain their IDs; answered entries require validated option correspondence.
- Obsolete protected closures remain untouched, unprotected obsolete entries use the permitted
  authority-resolution route, and new subjects use global lookup before allocation.
- Validate the complete set and its exact open-form projection before publication; no per-entry
  intermediate registry is published.
- Unequal keys never imply correspondence.

- On a new invocation, capture controlled submissions before preparing replacement forms.
- Validate revisions, authentication and current applicability; §23.2 protects user-closed
  bytes.
- Accepted answers stay in memory and persist only with the run's own publication
  ([ADR 0025](../decisions/0025-clarification-answer-authentication.md)); validated resolutions
  persist under the clarification exception. The owning workflow regenerates under
  [§25.2](25-publication.md#252-abandonment-and-reruns).
- A deferred/open need retains its subject ID and receives a complete replacement form with a blank
  open answer region; a deferral takes no authentication and records nothing.
- Old submissions become stale.
- Resolved/cancelled forms expose no submittable region.
- A valid cancel ends the run `cancelled` and publishes the clarification state and its actor evidence
  only; an unresolved need ends `needs_user`.

The orchestrator branches only on typed child results; §23.2 owns write-time
protection and §25 owns publication failure.

### 14.8 Execution abandonment

There is no transaction-recovery orchestrator; abandonment and reruns follow
[§25.2](25-publication.md#252-abandonment-and-reruns). Runner cleanup releases the
abandoned execution's resources.

### 14.9 Feature-logging failure report

The feature-logging sequences in §§14.9–14.10 (persist, prepare, close, retention, prior-run finalization and failure) are [ADR 0032](../decisions/0032-engine-routines.md) engine routines, called as [§5.2](05-architecture.md#52-dependency-direction) states. Every lock is released on every path.

The runtime logging lifecycle reports a feature-sink failure once, after the failing routine's own stop and lock release, through the failure routine: it formats the bounded emergency diagnostic and writes it exactly once, never recursively, and the write is excluded from logging observation. The failure routine performs no transaction stabilization or recovery and has no sink or filesystem capability beyond its one emergency port. The failure the lifecycle returns abandons the run fail-closed. A cancellation under the feature log is no sink failure: it is not reported, emits no emergency diagnostic and ends the run `cancelled` after the lock is released (ADR 0032 "Cancellation mapping").

### 14.10 Logging policy per run and restart

- A run keeps the one logging binding and policy its activation built in memory
  ([ADR 0032](../decisions/0032-engine-routines.md)). A changed logging candidate
  ([§9.4](09-configuration.md)) takes effect on the next run: no route switches policy mid-run, so
  there is no policy-transition orchestrator, successor sink or buffered-fact handoff, and no
  bootstrap authority, pointer or durable lineage is written for one
  ([ADR 0009](../decisions/0009-atomic-workflow-execution.md)).

- A process restart deliberately creates a fresh `runId`; it never pretends to resume or
  activate the crashed run's in-memory transition.
- Each run handles prior-run logs in this order
  ([ADR 0026](../decisions/0026-header-identity-log-retention.md)): its own activation, so the
  current binding, its sink and the active logger exist before any prior run is touched; prior-run
  discovery; prior-run finalization; retention; then `run.started`.
  [13.9](actions/13-09-logging.md#prior-run-finalization-routine) owns discovery and
  finalization.
- Crash recovery therefore needs no durable run-local transition pointer, and neither a current
  binding nor a dual-binding capability is applied to a historical run.

### 14.11 Implementation workflow composition

- There is no `ImplementOrchestrator` selected by the workflow name.
- The implementation YAML explicitly orders its gate, process-lease, feature-lock, scheduling,
  task, final-validation, reconciliation, cleanup, and release operations.
- Every terminal branch declares cleanup and release transitions.
- The compiler rejects a graph in which task execution, model, overlay, or command steps are
  reachable before the required lease and lock facts.
- Opaque handles remain runner-owned and never enter YAML, durable state, logs, or model
  context.

### 14.12 Per-task implementation composition

- There is no hidden `ImplementTaskOrchestrator`.
- The implementation YAML explicitly composes task-attempt, operation-intent, model-generation,
  savepoint, validation, command/manual-evidence, and task-result operations and declares their
  outcomes.
- Registered contracts prevent any step from broadening the task's file/capability set.
- Task completion is published only with the whole workflow output (§25.1), never from model
  prose or a checklist claim.

### 14.13 Task execution lifetime

- Task work belongs to the containing workflow execution.
- [§25.1](25-publication.md#251-one-execution-one-output-boundary) bans persisted restart
  authority.
- Current-execution ownership and cleanup remain runner responsibilities.
- Interruption abandons the entire execution
  ([§25.2](25-publication.md#252-abandonment-and-reruns)).

### 14.14 `AuthorityReconciliationOrchestrator`

- This reusable orchestrator runs at each stage's pre-generation boundary, after every authority
  refresh or clarification response, after candidate repair, immediately before whole-workflow
  publication, and at downstream/rerun gates.
- It invokes the discrete ledger-build/validate, per-requirement candidate-build/validate,
  optional bounded semantic-assessment, outcome-build/validate, complete-ledger-build/validate,
  and gap-routing actions from Section 13.10.
- The runner owns iteration in canonical requirement order; the orchestrator neither interprets
  a requirement nor chooses an owner or resolution.

- A fully resolved ledger yields only validation evidence for the current candidate/gate.
- Any non-success entry prevents generation continuation or commit.
- The gate returns its typed outcome and YAML routes it: a same-stage gap to the generic
  need-builder action, which constructs the registered typed need, and then to the
  clarification lifecycle (§14.7); an earlier-owner gap to the §24.5 invalidation/rework
  route. An unregistered or administratively owned gap blocks.
- Only a gate whose gaps are all `clarification_required` reaches the need builder; an
  upstream-rework or administrative-block entry blocks the gate first
  (`required_authority.reconcile`). The builder converts every such gap in one run: one
  registered typed need per stage and structural subject, owned by its requirement's registered
  owner stage (user decision, 9 November 2026). Gaps of one stage over one subject, such as two
  signals over one line, are one need that asks each of their questions and binds the union of
  their authorities (user decision, 23 November 2026; §12.7; ADR 0025). The shared clarification
  refresh opens or updates one form per need, keyed by its structural subject, and rejects two
  needs with the same stage and subject. A conflict's need is a selection among its claims; the engine applies the chosen
  claim to the reconciliation before the ledger is built (ADR 0025, "The answer to a conflict"), so an answered conflict raises
  no gap.
- No gap is treated as resolved or omitted; a rerun rebuilds the ledger from current authority,
  including the sources and accepted answers.
- The complete reference-conflict set transition keeps its separate snapshot-consistency
  contract, which requires atomic set equality.

The orchestrator has no domain-specific branches. A new requirement kind becomes usable only through the common registry, actions, and conformance suite; adding a caller condition to this orchestrator is an architecture violation.
