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
  disk or by two presets, and of entries that are one physical file (Decision 6).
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

## Consequences

- **Where each lands** and what stays open: [PLAN01](../../fixes/PLAN01.md) §9. Decision 1 adds
  no step.
- **Quality.** Nothing here is shown to change plan quality. A judged live set on the full path
  is the evidence.
