# ADR 0050: Plan design decisions

- **Status:** Accepted
- **Date:** 2026-12-03
- **Decision authority:** The user actioned Plan under [ADR 0034](0034-spec-quality-gate.md)
  "Who decides" (:53-54) on 3 December 2026 ("if plan does not complete then project is not
  moving towards finalising"), and accepted [PLAN01](../../fixes/PLAN01.md)'s recommendations
  for PD1, PD2, PD6, PD7, PD14 and PD15 the same day ("yes" to recording all six as
  recommended and building from Phase 1). Where a clause raises a question a recommendation
  doesn't name, the decision takes the reading that recommendation implies and marks it
  *(derived)*; a derived reading binds no open decision.
- **Amended by:** [ADR 0051](0051-stack-agnostic-engine.md) (4 December 2026): Decision 4, and
  the manifest facts of Decisions 5 and 6, whose supplier it leaves open.
- **Amends** (current lines; each decision repeats the clauses it amends):
  - Decision 1: [18-plan.md](../contracts/18-plan.md):289 and :307; it extends
    [ADR 0023](0023-advisory-post-generation-review.md) (:12, :17-22, :62-64) to Plan.
  - Decision 2: 18-plan.md:348-349 and :351-363;
    [14-orchestration.md](../contracts/14-orchestration.md):159-160; design.md:725 and
    :727-732.
  - Decision 3: 18-plan.md:47-48, :127-131, :134-135, :227-228, :242-244 and :338-342;
    [19-tasks.md](../contracts/19-tasks.md):8-16;
    [24-workflow-state.md](../contracts/24-workflow-state.md):8-13, :20-21, :83-84 and :128-131;
    design.md:1044-1045 (§31 criterion 39); [ADR 0049](0049-plan-first-slice.md) Decisions 2
    and 5 when Phase 5 builds it.
  - Decision 4, for Plan: [10-toolchain-presets.md](../contracts/10-toolchain-presets.md):75-84,
    :159-162 and :245-254; [09-configuration.md](../contracts/09-configuration.md):186-190 and
    :216-221; invariants 4 and 18 (design.md:140, :154) as read below. The preset contract
    itself, which [F0003](../features/F0003-Toolchain.md) §5 (:258-260) asks for, is not
    written here.
  - Decision 5, for Plan: 10-toolchain-presets.md:229-230 and :234; 18-plan.md:318-319;
    design.md:247.
  - Decision 6: 18-plan.md:86, :91, :105-107 and :111-112; 09-configuration.md:177-180 and
    :230; [11-path-validation.md](../contracts/11-path-validation.md):20;
    10-toolchain-presets.md:262-263; the reading of
    [12-model-boundary.md](../contracts/12-model-boundary.md):182; it extends
    [26-security.md](../contracts/26-security.md):8-15; ADR 0049 Decision 3 when Phase 6
    builds it.

  The overall design remains **Proposed design**. [ADR 0034](0034-spec-quality-gate.md) is
  unchanged and its gate isn't declared passed. The user's actioning under its "Who decides"
  lifts "What waits" (:16-26), and design.md:717-719's hold on Increment 3, for Plan work
  only; Tasks and Implement still wait.

## Context

PLAN01 §9 Phase 0 lists the decisions that block Plan's design beyond the first slice. ADR 0049
holds for the built slice. Each decision below lands with the phase PLAN01 §9 names, and that
phase amends the ADR 0049 decision it changes.

## Decision

1. **No model review of plan output (PD1).** A Plan run makes no model call that judges the
   plan. The judgments that stay model-assisted or human-reviewed
   ([21-validation.md](../contracts/21-validation.md):110-123) rest on the user's plan review
   and on adjudication, as Spec's rest on the reviewer of `spec.md` (ADR 0023:17-22). The
   semantic-review action of 18-plan.md:289 and the "semantic review" of :307 are that user
   review. Artifact applicability (18-plan.md:288) is settled with PD16 in Phase 4.
2. **Approval (PD2).** A Plan run that publishes ends `ok` at `plan_review_pending`. *(Derived:)*
   the Plan state records it (Decision 3), and as the run's last output the state is committed
   before the plan is review-pending (24-workflow-state.md:39). `needs_user` stays the
   clarification pause.
   - Approval and rejection are a later invocation of a separate workflow definition, built in
     Increment 4 with Tasks and its blocking gate: plan review moves from Increment 3
     (design.md:725) to Increment 4 (:727-732). *(Derived:)* that definition belongs to Plan's
     domain, since ADR 0003:120-121 keeps approvals a domain contract of the initial
     workflows ([ADR 0003](0003-generic-workflow-engine.md)).
   - That increment settles rejection (PD10), the approval's authentication mechanism, and the
     non-interactive profile of 09-configuration.md:231. The actor is decided: PLAN01 PD3
     extends [ADR 0025](0025-clarification-answer-authentication.md) Decision 1, the invoking
     account, to review decisions when approval is built.
   - Until then nothing marks a plan approved, so invariant 17 (design.md:153) keeps
     Implement from starting. "Complete" in 18-plan.md:351-363 describes the stage, not a run;
     18-plan.md:348-349 and 14-orchestration.md:159-160 describe that later invocation.
3. **Plan state (PD6).** One Plan state document per feature, with its own contract version,
   written last. *(Derived:)* it is the run's last published output under ADR 0009's atomic
   publication, as `spec.md` is published, not a persistence exception
   ([ADR 0009](0009-atomic-workflow-execution.md):60-64).
   - **It holds** what later gates and later plan revisions read: the specification the plan
     was made from, as parsed from `spec.md`; the captured principle registry; the
     gate-sensitive fact values; the file registry with its ordinals and retired IDs; the file
     grants; the plan records; the artifact decisions; its workflow ID (ADR 0003:105-106); and
     the plan ID ledger, so no retired ID is reused. *(Derived:)* the review status of
     Decision 2.
   - **It replaces** the split between `PlanInputAuthorityState` and `PlanState`
     (18-plan.md:47-48, :127-131, :134-135, :338-342; 19-tasks.md:8-16) and the persisted
     candidate and review-unit registries (18-plan.md:227-228, :242-244). Path candidates and
     review units are rebuilt each run; how a rejection names what it rejects is PD10's.
   - **What a later run reads.** Plan never reads Spec's state. A later Plan run reads Plan's
     own state for its ID ledger, retired IDs and file registry; ADR 0049 Decision 2's inputs
     gain it when Phase 5 builds it, and 24-workflow-state.md:8-13 and :20-21 gain this
     document. Tasks reads the plan records it holds, never `plan.md` (invariant 16,
     design.md:152).
   - **Staleness.** A `spec.md` whose parse differs from the stored copy makes the plan stale by
     direct comparison, with no write to Plan's state; the stale views stay on disk until Plan
     reruns. This replaces, for Plan, the changing run's invalidation write
     (24-workflow-state.md:83-84, :128-131; design.md:1044-1045).
   - ADR 0049 Decision 5's single output gains the state when Phase 5 builds it.
4. **File kinds, paths and commands (PD7).** The presets a project's `toolchain.yaml` selects
   declare its typed file kinds, roots, placement options and commands as closed data, as
   §10.3-10.4 propose (10-toolchain-presets.md:86-234), and a placement option names one of the
   engine's versioned, stack-neutral name transforms. The engine registers no stack, and a new
   stack is new preset data ([ADR 0051](0051-stack-agnostic-engine.md)). The raw path fallback
   stays off (18-plan.md:211-214).

   **Amended 4 December 2026** by ADR 0051: as recorded on 3 December, these rules sat on
   engine-registered policy descriptors.
   - **In the first form,** until a later decision widens it:
     - **one environment,** the project root, under the workspace policy startup resolves.
       Invariant 4 (design.md:140) reads the configured environment as that root, and
       09-configuration.md:186-190 and :216-221 and §10.2's per-project discovery
       (10-toolchain-presets.md:75-84) are set aside for one project. A project that needs
       more blocks with its reason;
     - **name sources** (10-toolchain-presets.md:159-162) are the feature ID and the
       specification's entity names; a wider source is decided on a measured set;
     - **content coverage moves to Implement.** §10.5 (10-toolchain-presets.md:245-254;
       09-configuration.md:218-220) doesn't disable Plan's `create`: Plan grants it from the
       kind's ceiling and registers each content check it can't run as an implementation
       validator.
   - **Invariant reading.** An option, name-source and candidate ID together are invariant
     18's planning-stage `ProjectPathCandidate` reference (design.md:154).
   - `valid_toolchain` gains a third reader (F0003:36-38, :265-266).
5. **Plan runs no process (PD14).** Plan has no sandbox, process port or probe, and doesn't run
   `ProbeCommandCapabilityAction` (10-toolchain-presets.md:229-230, :234).
   - A command is available when a selected preset declares it and the manifest facts back it.
     "Available" at 18-plan.md:318-319 and design.md:247 means that, and Implement proves a
     command runs (20-implement.md:32). The availability of parsers and import resolvers
     (18-plan.md:89-90, :95) stays PD19's.

     **Amended 4 December 2026** by ADR 0051: the engine has no manifest reader named for a
     stack, and what supplies the manifest facts, here and in Decision 6, is open (ADR 0051
     "Undecided").
   - *(Derived:)* the registry of available commands that Tasks' check reads (19-tasks.md:149;
     21-validation.md:80) is the declared commands the manifest facts back.
   - The cost: a declared tool that isn't installed fails at Implement's gate, after both
     approvals, where a probe would have disabled it before a model saw its command ID.
6. **Files the model sees (PD15).** The request carries the complete typed file registry of the
   selected project's source and test roots: file IDs, normalized paths and kinds. The model
   selects files by ID. ADR 0049 Decision 3's answer gains that selection when Phase 6 builds it.
   - **Roots.** Source and test roots only (18-plan.md:86); protected, generated and dependency
     roots are pruned before descent. No term matching picks files (18-plan.md:91).
     *(Derived:)* with generated roots pruned, Plan grants no `generated_existing` read
     (18-plan.md:105-107, :111-112; 09-configuration.md:177-180; 11-path-validation.md:20;
     10-toolchain-presets.md:262-263).
   - **No file body** goes into any request. Facts carry dependency names and versions and script
     names. 12-model-boundary.md:182's "raw whole-repository listings" doesn't cover this
     registry, which is typed and limited to those roots. §26's untrusted-data rule, which
     covers model and reference content ([26-security.md](../contracts/26-security.md):8-15),
     is extended to the paths and names sent.
   - **Discovery rules.** A symlink is never followed; it and a file of no kind are recorded as
     rejections and left out (18-plan.md:103-104). Discovery's limits are engine constants, as
     principle capture's are ([13-01](../contracts/actions/13-01-bootstrap-configuration.md):447),
     so 09-configuration.md:230's configured limit doesn't apply. A registry over the 1,024
     bound blocks with its reason (12-model-boundary.md:155), and a provider size failure
     follows the workflow's outcome transitions (09-configuration.md:344).

## Consequences

- **Where each lands** and what stays open: [PLAN01](../../fixes/PLAN01.md) §9. Decision 1 adds
  no step.
- **Quality.** Nothing here is shown to change plan quality. A judged live set on the full path
  is the evidence.
