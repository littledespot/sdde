# ADR 0050: Plan design decisions

- **Status:** Accepted
- **Date:** 2026-12-03
- **Decision authority:** The user actioned Plan under [ADR 0034](0034-spec-quality-gate.md)
  "Who decides" (:53-54) on 3 December 2026 ("if plan does not complete then project is not
  moving towards finalising"), and accepted [PLAN01](../../fixes/PLAN01.md)'s recommendations
  for PD1, PD2, PD6, PD7, PD14 and PD15 the same day ("yes" to recording all six as
  recommended and building from Phase 1). Where a clause raises a question a recommendation
  doesn't name, the decision takes the reading that recommendation implies and marks it
  *(derived)*; a derived reading binds no open decision. On 4 December 2026 the user said
  "yes" to Decision 4's first-form rules, the manifest facts of Decisions 5 and 6, and PD11
  and PD13 (Decisions 7 and 8), each as recommended. On 5 December 2026 the user said "yes to
  all recommendations" for PLAN01 §9 Phase 3: Decision 4's excluded folders, Decision 6's
  roots, pruned folders, limits and allocator, and Decision 9; that the configuration names
  no source path, since the toolchain presets hold every one (Decision 6); and "yes to folder
  paths" and "yes to ignoring letter case" for the form and comparison of Decision 4's
  excluded folders; and, on a later "yes to all recommendations", that for Plan the engine
  names no source-control folder and that discovery extends the shared scan and validator
  (Decision 6); and "yes to both" for discovery's handling of a root spelled differently on
  disk or by two presets, and of entries that are one physical file (Decision 6). The same
  day the user accepted PLAN01's proposed next form of the plan with its recommendations for
  PD9, PD16 and PD19 ("accept the proposal, update the ADRs and design"), which Decisions 10
  to 13 record; and then PLAN01's recommendations for the items those decisions left open,
  for the rest of PD9, for PD12's checks and to amend Decision 12's block ("accept the
  recommendations, update the ADRs and design"), which Decisions 10 to 14 record; and then
  the recommended ruling on what a decision record may settle ("accept the recommended
  ruling, update the ADRs and design"), which Decision 12 records.
- **Amended by:** [ADR 0051](0051-stack-agnostic-engine.md) (4 December 2026): Decision 4, and
  the manifest facts of Decisions 5 and 6.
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
    :159-162, :245-254 and :258; [09-configuration.md](../contracts/09-configuration.md):186-190 and
    :216-221; 18-plan.md:101-102 and invariants 4 and 18 (design.md:140, :154) as read below.
    The preset contract itself is [F0003](../features/F0003-Toolchain.md) §3.2.
  - Decision 5, for Plan: 10-toolchain-presets.md:229-230 and :234; 18-plan.md:318-319;
    design.md:247.
  - Decision 6: 18-plan.md:86, :91, :105-107 and :111-112; 09-configuration.md:169-172,
    :177-180 and :230; [11-path-validation.md](../contracts/11-path-validation.md):20;
    10-toolchain-presets.md:258 and :262-263; the reading of
    [12-model-boundary.md](../contracts/12-model-boundary.md):182; it extends
    [26-security.md](../contracts/26-security.md):8-15 and sets aside :19's source-control
    roots; ADR 0049 Decision 3 when Phase 6 builds it.
  - Decision 9, for Plan: 18-plan.md:85-92, :95, :125 and :141-144; design.md:247 and :721;
    ADR 0049 Decision 4 when Phase 4 builds it, and Decision 3 when Phase 6 does.
  - Decision 10: 18-plan.md:167, :177-179, :284, :312, :317, :319, :320-321 and :357;
    design.md:90 and :248; ADR 0049 Decision 4 when Phase 4 builds it, and Decision 3 when
    Phase 6 does.
  - Decision 11: 18-plan.md:175-176, :285-289, :292-299 and :316; design.md:89;
    [21-validation.md](../contracts/21-validation.md):59 and :64;
    [13-05](../contracts/actions/13-05-artifacts-rendering-traceability.md):582;
    [07-domain-representations.md](../contracts/07-domain-representations.md):168.
  - Decision 12: 18-plan.md:151-160, :172, :173, :174, :183-185, :192-193, :313 and :314;
    [09-configuration.md](../contracts/09-configuration.md):346 for Plan; ADR 0049 Decision
    3's approach when Phase 6 builds it; and the readings of invariant 20 (design.md:156),
    design.md:253 and :258 and 18-plan.md:187-191 that it states.
  - Decision 13: Decision 6's "No file body"; the readings of 12-model-boundary.md:182 and of
    [ADR 0011](0011-provider-owned-request-limits.md):18-21 and :138-140; it extends
    26-security.md:8-15 to file text.
  - Decision 14: 18-plan.md:25 and :321 for Plan; it fixes which of :305-328 the first build
    has.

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
   review. Artifact applicability (18-plan.md:288) is settled with PD16 (Decision 11).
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
       validator;
     - **one project ID** for the project root, fixed by the engine;
     - **path patterns** are `exact` and `glob` only (10-toolchain-presets.md:111, :312-313);
       `regex` waits for its own ADR, since it needs a library;
     - **portability:** every name is checked against the strictest common target rules
       (10-toolchain-presets.md:316; 11-path-validation.md:30): Windows reserved device names,
       disallowed characters, trailing dots and spaces, and case-fold collisions, on every
       host, with no host detection;
     - **name transforms:** the engine's stack-neutral, versioned transforms start with
       kebab-case over ASCII; a name source with a non-ASCII letter yields no candidate rather
       than a transliteration (ADR 0007). Each preset placement names the transform it uses;
     - **commands:** a preset declares each command's ID, its role, its argument vector, the
       project root as its working directory and what it writes. Timeouts, sandbox, network
       and effect limits come with Implement, before any command runs
       (10-toolchain-presets.md:214-226);
     - **command roles** are the engine's fixed, stack-neutral list, and the engine asks for a
       command by role, never by tool: `install`, `add-dependency`, `validate-package`,
       `build`, `typecheck`, `lint`, `test`, `test-file` and `regenerate`. Package management
       is a role set every stack fills (ADR 0051 Decision 3). A role that runs the application
       waits for a case that needs it.

     **Decided 4 December 2026** (user: "yes" to these first-form rules, and "yes, fix the
     command roles").
   - **Excluded folders.** A preset also declares the folders discovery never opens
     (Decision 6), as a list of project-relative folder paths, each validated as a kind's
     `root` is and matched by whole segments in any letter case, by the case-fold key the
     engine's own roots are compared by (11-path-validation.md:20; `project_path.zig`,
     `locked`). A path is no naming rule. Spec's token scan reads every naming rule of a
     selected preset, and a naming rule matches a basename at any depth, so a rule for a
     folder would make its name a file-name token in every story that uses the word, and
     would prune a source folder of that name. The cost: no entry names
     every folder of one name, as the design's own exclusions do (10-toolchain-presets.md:278
     and :304). A folder that no path lists, nested in a kind root, is walked. Its files
     of a declared kind join the registry as ordinary source, so the derived clause on
     generated files in Decision 6 doesn't hold there, and a large one blocks on the walk's
     limit with its reason. F0003 §3.2 gains the list when Phase 3 builds it.

     **Decided 5 December 2026** (user: "yes to folder paths"), in place of the list of
     naming-rule IDs recorded earlier that day; and (user: "yes to ignoring letter case") in
     place of the exact comparison a kind's root takes, under which a folder that differs
     from an entry only in letter case would be walked. An entry so excludes every
     letter-case spelling of its path.
   - *(Derived:)* the list is the first form of the deny rules 10-toolchain-presets.md:258
     has a preset declare, and it governs discovery's descent. An entry is a bare path, so a
     prune record names its preset and path where 18-plan.md:101-102 has a rule ID.
   - **Open:** what refuses a path a plan proposes under an excluded folder (PLAN01 §9
     Phase 6).
   - *(Derived:)* the first form keeps §10's own rules where it states them: a path a plan
     proposes declares its kind and an existing file takes the matching kind of highest
     `inferencePriority` (10-toolchain-presets.md:314); each rule matches under its declared
     case (11-path-validation.md:25-26); a command's executable is the preset's literal, its
     values whole arguments and its mutability §10.4's (10-toolchain-presets.md:216-220), with
     only the install and add roles changing dependencies (:224, :228, :265-267). A kind's rules and a placement's kind come from
     its preset or one it extends, since presets compose (:27), and a placement has the prefix
     and suffix a transform's handling names (:161). `kebab-case@1` reads "non-ASCII letter"
     through the engine's lexical classifier: non-ASCII punctuation, spaces, controls and
     format characters split words as ASCII ones do, and any other non-ASCII character
     (a letter, mark, digit or symbol) leaves no stem.
   - **Open: the placeholder grammar.** §10.4 makes each supplied value a whole argument
     (10-toolchain-presets.md:216), so a stack whose package manager takes a package and its
     version in one argument, as npm's `name@version` or pip's `name==version` do, can't fill
     `add-dependency`, which ADR 0051 Decision 3 says every stack fills. It is decided before
     Implement runs a command; the development cases' preset fills no `add-dependency` until
     then.
   - **Invariant reading.** An option, name-source and candidate ID together are invariant
     18's planning-stage `ProjectPathCandidate` reference (design.md:154).
   - `valid_toolchain` gains a third reader (F0003:37-39, :341-342).
5. **Plan runs no process (PD14).** Plan has no sandbox, process port or probe, and doesn't run
   `ProbeCommandCapabilityAction` (10-toolchain-presets.md:229-230, :234).
   - A command is available when a selected preset declares it and the manifest facts back it.
     "Available" at 18-plan.md:318-319 and design.md:247 means that, and Implement proves a
     command runs (20-implement.md:32). The availability of parsers and import resolvers
     (18-plan.md:89-90, :95) stays PD19's.

     **Amended 4 December 2026** (ADR 0051; user: "yes" to PLAN01 PD14's recommendation): the
     engine has no manifest reader named for a stack, and nothing checks a manifest before
     Implement. At Plan a command is available when a selected preset declares it, and
     Implement proves it by running it.
   - *(Derived:)* the registry of available commands that Tasks' check reads (19-tasks.md:149;
     21-validation.md:80) is the commands the selected presets declare.
   - The cost: a declared tool that isn't installed, or a declared command the project doesn't
     define, such as a script its manifest lacks, reaches the model and both approvals before
     it fails at Implement's gate.
6. **Files the model sees (PD15).** The request carries the complete typed file registry of the
   selected project's source and test roots: file IDs, normalized paths and kinds. The model
   selects files by ID. ADR 0049 Decision 3's answer gains that selection when Phase 6 builds it.
   - **Roots.** Source and test roots only (18-plan.md:86); protected, generated and dependency
     roots are pruned before descent. No term matching picks files (18-plan.md:91).
     *(Derived:)* with generated roots pruned, Plan grants no `generated_existing` read
     (18-plan.md:105-107, :111-112; 09-configuration.md:177-180; 11-path-validation.md:20;
     10-toolchain-presets.md:262-263).

     **Decided 5 December 2026** (user: "yes to all recommendations"): the roots walked are
     the selected kinds' roots, each folder opened once, in place of "source and test roots
     only" above. The configuration names no source directory (09-configuration.md §9.1):
     "all the necessary information regarding src paths is contained in the toolChainPreset
     yaml" (user, the same day). A kind carries no source or test mark, so a kind a preset
     roots elsewhere, such as at `docs`, is walked too. The folders pruned are those a
     selected preset excludes (Decision 4). *(Derived:)* the engine's own roots are pruned
     too, as the deny rules the engine holds itself (10-toolchain-presets.md:258).

     **Decided 5 December 2026** (user: "yes to all recommendations"): for Plan the engine
     names no source-control folder, since that would name a target project's tool (ADR
     0051:59). The source-control locations of 10-toolchain-presets.md:258,
     09-configuration.md:169-172 and 26-security.md:19 are set aside for Plan;
     10-toolchain-presets.md:224 is Implement's and stands. A repository's folder at the
     project root is not walked unless a preset roots a kind at or inside it, since no kind
     root can be the project root, and one nested in a kind root is excluded by a preset's
     path, as any folder is. The cost: a nested repository that no preset lists is walked,
     and its files of a declared kind are registered as source; and nothing refuses a preset
     that roots a kind at or inside a repository's folder, whose files are then registered
     and where a placement can build a path. *(Derived:)* otherwise a plan reaches no such
     folder at the project root: it selects files from the registry and builds new paths
     from placements, and both lie under kind roots.
   - **No file body** goes into any request, and no manifest fact either, since nothing reads a
     manifest before Implement (Decision 5). 12-model-boundary.md:182's "raw whole-repository
     listings" doesn't cover this registry, which is typed and limited to those roots. §26's untrusted-data rule, which
     covers model and reference content ([26-security.md](../contracts/26-security.md):8-15),
     is extended to the paths and names sent.

     **Amended 5 December 2026** by Decision 13: the contents of the files a plan selects
     reach the request that writes the contracts. Until that is built, no file body goes
     into any request.
   - **Discovery rules.** A symlink is never followed; it and a file of no kind are recorded as
     rejections and left out (18-plan.md:103-104). Discovery's limits are engine constants, as
     principle capture's are ([13-01](../contracts/actions/13-01-bootstrap-configuration.md):454),
     so 09-configuration.md:230's configured limit doesn't apply. A registry over the 1,024
     bound blocks with its reason (12-model-boundary.md:155), and a provider size failure
     follows the workflow's outcome transitions (09-configuration.md:344).

     **Decided 5 December 2026** (user: "yes to all recommendations"): two limits. The 1,024
     bound is on file records, by the choice set's constant. The walk has its own: 8,192
     entries, counting every entry it meets, depth 16 and five seconds. A walk over any of
     them blocks with its reason, as a registry over its bound does. No run measured 8,192.
     File IDs come from one allocator, which takes the prior registry once Plan's state
     holds one (Decision 3; 18-plan.md:113-114). *(Derived:)* entries and time are counted
     across every root walked, and depth within each. A kind root that doesn't exist yet
     gives no entry and is no failure, since a project may have no source.

     **Decided 5 December 2026** (user: "yes to all recommendations"): discovery extends the
     scan and validator that principle capture and reference ingestion share, and adds no
     second walk (18-plan.md:97). The scan takes the folders not to open as data. In
     discovery a name not every target accepts is that entry's rejection, where it ends the
     scan today; a limit names which of entries, depth and time was passed; and a case-fold
     collision names both paths. Principle capture and reference ingestion still reject the
     whole tree. The change is to code Spec runs, so it is built under PLAN01 §9's Spec
     guard.

     **Decided 5 December 2026** (user: "yes to both"): a root spelled differently on disk is
     found by listing the folder that holds it and comparing names ignoring letter case, and a
     match that differs only in case is recorded as a root rejection with its own reason, on
     every host, like a linked root. Two selected roots that differ only in case block the run,
     naming both, in place of the merge that walked one spelling. Two entries in a kind root
     that are the same physical file, as hard links are, are each recorded as a rejection, and
     the walk goes on; principle capture and reference ingestion still reject such a tree.
     *(Derived:)*
     - The comparison is by case-fold key over NFC names: a name in another Unicode form is the
       same name, in a preset and on disk alike, and only letter case makes a variant. A
       folder holding a root is checked as the root is.
     - A kind root inside another's is checked where the walk meets it: an entry there spelled
       differently, or spelled alike and no folder, is rejected and not opened, as at a root
       the walk starts from.
     - Two roots that spell a folder they share differently block, as `Lib/a` and `lib` do,
       since the user's reason, a case-fold collision in the toolchain, holds for every such
       pair.
     - Two entries on disk that both spell a root, or a folder holding it, are a case-fold
       collision the walk meets, and block as any does.
     - Entries that are one physical file or folder are refused across roots too, and folders
       as files, so no plan reaches one by two paths.
     - Each folder listed to find a root is listed once per walk, and its entries count toward
       the walk's limits.
     - The registry records each path in NFC, the name found on disk included.
7. **Graph steps, and the log before the gate (PD11).** Decided 4 December 2026 (user: "yes" to
   PLAN01's recommendation). Plan's setup and checks are graph steps, each deterministic
   sequence one stage action ([ADR 0031](0031-stage-actions.md)), as `prepare-toolchain` is, and
   Plan reads its toolchain through that same step. The gate, reconciliation and clarification
   work are YAML subgraphs, as Spec's are: the gate is the `input-gate` subgraph. The feature
   log activates after the stage that reads Plan's inputs and before the gate judges them, so a
   refused entry is logged: the gate becomes its own action after logging. That amends [ADR 0049](0049-plan-first-slice.md)
   Decision 2's single inputs stage, and keeps its rule that the gate precedes every model
   request. It also amends 10-toolchain-presets.md:129-131 and :234,
   09-configuration.md:365-367 and [26-security.md](../contracts/26-security.md):104-105 for
   Plan.
8. **The renderer version (PD13).** Decided 4 December 2026 (user: "yes" to PLAN01's
   recommendation). The renderer version is built with approval (Decision 2), as a new Plan
   state version. Until then a `spec.md` the build's codec can't parse ends the Plan run
   `blocked` (ADR 0049 Decision 2).
9. **Phase 3's facts (PD12, PD15).** Decided 5 December 2026 (user: "yes to all
   recommendations"). The repository facts Plan builds are the selected presets' commands, by
   role, and their file kinds and roots, each derived from the captured toolchain and from no
   second source. Phase 4 renders the plan's technical context from them, and the model cites
   their IDs when Phase 6 builds it; ADR 0049 Decisions 3 and 4 gain them then. For Plan's
   first form these are the only repository facts built: of §18.2's list (18-plan.md:85-92)
   and design.md:247's and :721's, no manifest, dependency or entry-point fact is built
   (Decisions 5 and 6).
   - *(Derived:)* the availability of parsers and import resolvers stays PD19's (Decision 5),
     so no fact records it. The principle text a request carries is ADR 0049 Decision 7's,
     unchanged (18-plan.md:93-94). No missing-prerequisite fact (18-plan.md:95) is built: a
     role no selected preset fills has no command fact.
   - **No gate policy yet.** A fact stores no gate policy (18-plan.md:125) until the Tasks
     gate, its first reader (18-plan.md:141-144), is built; [ADR 0034](0034-spec-quality-gate.md)
     holds Tasks. Plan's state gains the policy as a new state version then, and a rerun
     regenerates the state, since nothing migrates one (AGENTS.md "Root-cause and change
     rules"). **Open:** which fact values Plan's state holds until then, where Decision 3
     names the gate-sensitive ones (PLAN01 §9 Phase 5).
10. **The plan is records and selections, not prose (PD18).** Decided 5 December 2026 (user:
    "accept the proposal, update the ADRs and design", on PLAN01 §6's next form). The model
    writes records, and selections of them by ID, and restates no requirement:

    | Plan content | What it is | The model writes | A later stage reads it as |
    | --- | --- | --- | --- |
    | Files | The registry and placements of Decisions 4 and 6 | Selections | A task's read and write set, the surface no task may leave and what may run in parallel ([19-tasks.md](../contracts/19-tasks.md):142, :179-180) |
    | Contracts | Decision 11 | The record | A contract obligation (19-tasks.md:27); what a check's task and its code task both build against |
    | Data model | Decision 11 | Each entity's fields | A data or state obligation (19-tasks.md:26) |
    | Decisions | Decision 12 | The record | A research prerequisite (19-tasks.md:28), and one of Implement's "relevant plan decisions" ([20-implement.md](../contracts/20-implement.md):65) |
    | Coverage | A requirement or behaviour row selects the contracts, decisions and entities that meet it | Selections by ID, no prose | A coverage entry (19-tasks.md:33) |
    | Checks | A scenario row names its test file, its command, the contract it calls, the state it starts from and the result it expects; an expected result that is exact text names the record that states it, as a contract's result does | Selections by ID, and those two values | A quickstart scenario (19-tasks.md:29), and a check's task paired with the code task that makes it pass (:160) |
    | Requirement text | A plan view cites a specification record by its ID and prints none | Nothing | The specification, not the plan |

    - **Why.** A later stage can't fill a gap the plan leaves. Tasks selects the files the
      plan identified, and a task that needs another is invalid and sends the work back to
      Plan (19-tasks.md:55, :147, :179). Implement can't create a path, a command or a design
      choice (20-implement.md:38-39, :87-88), and generates code one file operation at a
      time (:101). Tasks reads the plan's records, never `plan.md` (Decision 3). §19 and §20
      are proposed and unbuilt.
    - **The views** print the technical context (Decision 9), the files, the contracts, the
      decisions, the coverage and the checks, and the data model when the specification has
      an entity, in the files named below.
    - *(Derived:)* which records have a row doesn't change. A requirement or behaviour record
      has a coverage row and a scenario record a check, by the record's role, as ADR 0049
      Decision 3 has a design and a verification. ADR 0049 sets that rule for the slice
      (18-plan.md:320-321); this keeps it for the Plan built after it.
    - **What it replaces,** when Phases 4 and 6 build it: the approach, the design and
      verification texts and the printed specification records of ADR 0049 Decisions 3 and 4,
      which hold for the built slice until then; the separate coverage and quickstart units
      of 18-plan.md:177-178; and the unstated number of scenarios in :317, which becomes one
      check for each scenario record.
    - **The cost.** A reviewer reads `plan.md` beside `spec.md`. One answer holds more, or a
      run makes more requests, each carrying every principle chunk (ADR 0049 Decision 7).
    - **Decided 5 December 2026** (user: "accept the recommendations, update the ADRs and
      design"), closing four items this decision had left open:
      - **A coverage row selects at least one contract, decision or entity,** whatever its
        record's kind, so a record that prohibits a behaviour can be met by a decision alone.
      - **The minimal-change hypothesis and the task-generation approach of §18.3 are not
        built** (18-plan.md:167, :179, :312 and :357; design.md:248's "minimal change
        choice"). The file selection shows what a change touches, and Tasks works from the
        records.
      - **The views are §18.5's files, each fact in one:** `plan.md` holds the technical
        context, the files, the contracts and the coverage; `research.md` the decisions;
        `quickstart.md` the checks; `data-model.md` the entities. That set of views amends
        neither §18.5 nor design.md:89.
      - **A manual check is admitted only where no selected preset declares a `test-file`
        command;** every other check is automated, as the Checks row has it. The engine
        computes the rule from the presets. It narrows 18-plan.md:319, which requires a
        fallback where automation is unsupported, the "automated/manual" of :284 and :317 and
        the manual verification of design.md:90, and it drops :319's prerequisite-decision
        branch. *(Derived:)* a scenario that needs the application run, a role Decision 4
        defers, is checked by a test that calls the entry. The cost: a scenario a test file
        can't prove, such as the visual token of :322, has no admitted check, and waits for
        the first case that has one.
    - **Open:**
      - what a run does with a scenario a test file can't prove, under a preset that
        declares a `test-file` command;
      - how a check on a file that a later task creates fails first (19-tasks.md:160, :165),
        which Tasks design owns;
      - what a later request shows of the records an earlier one wrote, which its rows
        select by ID, where [12-model-boundary.md](../contracts/12-model-boundary.md):182
        sends no earlier model prose.
11. **Contracts and the data model (PD16).** Decided 5 December 2026 (user: "accept the
    proposal, update the ADRs and design"). The
    model proposes no disposition for either (18-plan.md:285-289); the engine computes what
    a plan holds.
    - **Contracts are in every plan.** One record for each operation the feature adds,
      changes or uses from existing code (Decision 13), marked by which, the output a user
      sees included: the file that owns it, by ID; what it is given; its named results; what
      it reads or writes beyond those; and the specification records each result meets, at
      least one (Decision 12). A result that is exact text names the record that states it.
      The record is the closed
      contract body of
      [07-domain-representations.md](../contracts/07-domain-representations.md):162-164, and
      holds no signature in a stack's language (ADR 0051).
    - **The data model is required exactly when the specification has an entity,** which the
      engine computes from `spec.md`'s entity section. The model writes each entity's fields.
      The cost: a feature whose state isn't a business entity gets none.
    - **A field, an input and a result are a name and its meaning, with no type** (decided 5
      December 2026; user: "accept the recommendations, update the ADRs and design"). A type
      is a stack's language (ADR 0051) or a new engine vocabulary that no stage reads.
    - **An interface description in its own format,** such as an OpenAPI document, is no
      engine view. It is a file of a kind a selected preset declares: the plan lists it by
      file ID with the contracts it states, a task writes it, and the preset's commands check
      it or generate from it (Decision 4's `lint` and `regenerate` roles). Whether a plan has
      one is computed from the selected presets' kinds. So the registered format, schema
      validator and view registry of 18-plan.md:292-299 and :316 are not built.
      *(Derived:)* this reads an interface format as a target's tool, for which ADR 0051:63-64
      gives the engine no reader or check. It is built with the first case that has such an
      interface; none has one.
    - **The cost.** A contract's text is the model's, and nothing checks that a result's
      wording matches the records it cites.
    - **Amends** 18-plan.md:175-176, :285-289, :292-299 and :316, design.md:89,
      21-validation.md:59 and :64, the contract view registry
      ([13-05](../contracts/actions/13-05-artifacts-rendering-traceability.md):582) and the
      contract disposition of 07-domain-representations.md:168. Decision 1's applicability
      question is settled here.
12. **Decision records (PD9).** Decided 5 December 2026 (user: "accept the proposal, update
    the ADRs and design"). §18's research
    unit (18-plan.md:172) takes the place of the slice's approach. Each choice the
    specification and the principles leave to the plan is one record: the decision, its
    reason with the fact or principle it rests on, the alternative rejected, and the
    contracts, files and scenarios it applies to.
    - **A choice the specification and the principles leave open is the plan's to make, as a
      decision record.** The plan commits to it, with its reason and the alternative it
      rejects. The user sees it in `research.md` and can overrule it at plan review (Decision
      2). *(Derived:)* until approval is built, the user overrules it by stating the choice
      in `spec.md` or a principle and running Plan again.

      **Amended 5 December 2026** (user: "accept the recommendations, update the ADRs and
      design"): this replaces the form decided earlier that day, under which a choice a user
      would see that neither the specification nor a principle supports ended the run
      `blocked`. Each route weighed to a publishing run after such a block broke a recorded
      rule or changed the case's story, and the rubric scorer had faulted plans for not
      committing to a format, not for choosing one (PLAN01 PD9). *(Derived:)* it amends
      18-plan.md:183-185 and :192-193 for a choice the authorities leave open: the plan
      chooses it in a record a reviewer sees, never silently. The cost: the model makes the
      choice.
    - **What a decision record may settle** (decided 5 December 2026; user: "accept the
      recommended ruling, update the ADRs and design"). The amendment above met invariants
      20 and 22 (design.md:156, :158) without naming them, and said neither what separates a
      choice left open from a gap nor who applies the test. The ruling:
      - **Only how a record the specification states is realised:** a format, a
        representation, a structure. That is the research unit's work on a slot Plan owns
        (18-plan.md:172, :313), and the choice the Plan rubric permits
        (`test/e2e/plan/rubric.json:26`).
      - **Never what the feature does.** Anything that needs a behaviour, a condition, a
        message, a limit, a datum or an error case that no specification record or principle
        states is a gap Spec owns. The run ends `blocked` for Spec rework (PLAN01 PD13), as
        invariant 22 has it.
      - **The engine holds the line by structure,** with no reading of prose: every contract
        result and every check's expected result names at least one specification record it
        meets (Decisions 10 and 11), so a result that meets none has no place in a plan.
        Whether a choice is one of how stays the model's classification, which the user
        reviews and adjudication scores.
      - **Invariant reading.** For a design decision Plan owns, the plan's decision record is
        the resolution invariant 20 asks for, where the specification and the principles
        permit the choice. Invariant 22 is untouched. *(Derived:)* design.md:253 and :258 and
        18-plan.md:187-191 keep their rule for a slot whose support is a supplied authority;
        a choice of how has no candidate authority to reconcile.
      - **Open:** what a result names that only a principle requires, where this rule asks
        for a specification record (PLAN01 PD8).
    - **What blocks.** A need the supplied authorities can't meet ends the run `blocked`
      with its reason, as PLAN01 PD5 decides: a gap Spec owns (above), a dependency the
      project doesn't have, and evidence no supplied source holds (18-plan.md:156-157).
    - **No registry adapter and no dependency proposal is built** (decided 5 December 2026;
      user: "accept the recommendations, update the ADRs and design"). No built or decided
      step adds a dependency a plan proposes. It amends 18-plan.md:151-160, :173 and :314,
      as PLAN01 PD9 had recommended for its first slice.
    - **A decision's typed links are fact IDs** (the same decision). A principle is named in
      the reason's text, since the request carries the principle files as text with no path
      and no number (ADR 0049 Decision 7). For Plan, it amends the citations of
      18-plan.md:174 and :313 and
      [09-configuration.md](../contracts/09-configuration.md):346, as ADR 0049's slice does.
13. **The contents of the files a plan selects (PD19).** Decided 5 December 2026 (user:
    "accept the proposal, update the ADRs and design"). It amends Decision 6's "No file body".
    - **First, a case with code.** Loan-renewal's project holds code that predates its story
      and, as AGENTS.md "Testing expectations" holds case principle files to, states none of
      its requirements: a loan module with an identifier, a due date and whether the loan is
      active, a lookup by identifier, and its unit test. The conflict case maps the same
      project, and hello-world's project gets no code, so every change is run on a project
      with code and on one without (decided 5 December 2026; user: "accept the
      recommendations, update the ADRs and design"). The cases map their projects with the
      preset (PLAN01 §9 Phases 6 and 8). *(Derived:)* that changes loan-renewal's and the
      conflict case's Plan input, so their sets start a new baseline.
    - **The both-cases rule** (the same decision, as recommended). AGENTS.md decides a
      contract change on both development cases. Both are run on each build: loan-renewal
      shows this change's effect, and hello-world that nothing else changed.
    - **Then the contents.** After the request in which the model selects the files a change
      touches, the engine sends those files' exact text to the request that writes the
      contracts. The model records each operation of a selected file that the feature uses
      or changes as a contract record marked by which (Decision 11), and designs against
      it. *(Derived:)* the selected files'
      text is no "raw whole-repository listing" (12-model-boundary.md:182): the model selects
      them by ID from the typed registry.
    - **Limits.** The read limits are principle capture's: 1 MiB for a file and 8 MiB for the
      selected files together (`src/domain/principle_registry.zig:8-9`; the same decision, as
      recommended). A selection over either ends the run `blocked` with its reason, and
      nothing is cut. The total is read as a read limit, which
      [ADR 0011](0011-provider-owned-request-limits.md):138-140 leaves its own
      responsibility, and not as the ceiling on a model call that :18-21 bars: it bounds
      what the engine reads at the model's selection of up to 1,024 files. A provider size
      failure follows the workflow's outcome transitions, as it does for the registry
      (Decision 6).
    - **File text is untrusted data.** §26's rule (26-security.md:8-15) extends to it, as
      Decision 6 extends it to the paths and names sent (PLAN01 PD20).
    - **What it doesn't give.** The model picks the files from paths alone, a second request
      for more isn't built ([12-model-boundary.md](../contracts/12-model-boundary.md):297),
      and no file that depends on a selected one is shown. A preset-declared read-only
      command that emits exports and the import graph stays PLAN01 PD19's later supplier; it
      would amend Decisions 4 and 5.
14. **Plan's checks (PD12).** Decided 5 December 2026 (user: "accept the recommendations,
    update the ADRs and design"). §18.6 is the complete list of Plan's checks, and PLAN01 §9
    Phase 4 builds those whose inputs exist under Decisions 10 to 12.
    - **The obligations** are the records Decision 10 gives a row. The wider ledger of
      18-plan.md:321 is not Plan's to check; it stays Tasks' (19-tasks.md:20-33).
      *(Derived:)* so Plan's gate doesn't build that ledger either (18-plan.md:25).
    - **Built:** the feature, date and specification link (18-plan.md:305); required fields
      and what a plan holds (:306); fact, file and command IDs that resolve (:307, :308,
      :310, :318); paths through the candidate chain, with no foreign absolute path (:309's
      path half, :311); a decision record's fields and fact links (:313; its
      external-evidence flag comes with the block, PLAN01 §9 Phase 7); entity integrity
      (:315); complete checks (:317,
      :319, under Decision 10's manual-check rule); a coverage row for each requirement or
      behaviour record and a check for each scenario record (:320); exact text named by the
      record that states it (:322); every artifact under the feature directory and no project
      file changed (:324, :325); each view equal to its rendering (:327).
    - **Left out, each with its owner:** minimal-change claims (:312; Decision 10), the
      content checks :309 registers for Implement (Decision 4; with Plan's state, PLAN01 §9
      Phase 5), dependency proposals (:314; Decision 12), registered contract formats (:316;
      Decision 11), visual tokens (:322; no case has one), reconciliation outcomes and open
      `PNN` forms (:323 and :328, whose `SNN` half is the built gate; PLAN01 §9 Phase 7) and
      progress status (:326; Phase 5).
    - PLAN01 PD12's other recommendations, on seeds, slots and a model's need, are not
      decided here.

## Consequences

- **Where each lands** and what stays open: [PLAN01](../../fixes/PLAN01.md) §9. Decision 1 adds
  no step.
- **Quality.** Nothing here is shown to change plan quality. A judged live set on the full path
  is the evidence.
- **Decisions 10 to 14 are not built.** PLAN01 §6, PD19 and §9 hold the set they are compared
  against and, for the record form, the decision records and the file contents, what is
  expected and the results that would reject them. Decision 14, the views, the manual-check
  rule and the record shapes are reasoned from the contracts and have no measure of their own.
