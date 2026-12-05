# Project contract

This file binds every coding agent in this repository. Tool-specific files, such as
`CLAUDE.md`, may add to it; they never restate, relax or outrank it.

## Purpose

SDDE is a deterministic, single-executable Zig engine that loads, validates and runs
closed declarative workflows from the configured `paths.workflows` root.

- The initial suite, `specify -> plan -> tasks -> implement`, is four workflow
  definitions, not a fixed registry. Projects never supply code or capabilities.
- The engine is tech-stack agnostic, always. The toolchain is the generic facade through which it works with, and runs commands on, a project's stack ([ADR 0051](design/decisions/0051-stack-agnostic-engine.md)).
- Every LLM response is untrusted candidate data. Deterministic code, closed schemas, validators, validated
  publication, evidence and explicit human approvals own workflow authority.

## Repository role

This repository develops the engine, which will later run specify, plan, tasks,
implement, drift and audit against target projects. A request to build, fix, test
or document the engine never authorizes running it. Running it needs a named target
project and workflow.

## Commands

Use Zig **0.16.0** exactly ([.zigversion](.zigversion)). Build and test only
through `build.zig` steps; `zig build --help` lists them.

| Purpose | Command |
| --- | --- |
| Format and AST check | `zig build lint` |
| Unit tests | `zig build test` |
| Layer and authority boundaries | `zig build test-architecture` |
| One owning boundary | `zig build test-<area>` |
| Offline integration scenarios | `zig build test-integration` |
| Packaged executable in a clean directory | `zig build smoke` |
| Complete offline verification | `zig build verify` |
| Apply an adjudication record to a retained run | `zig build adjudicate-spec`, `zig build adjudicate-plan` |

None of these makes a model call. These do, or run the engine, and each run needs
explicit user approval naming the case or target project: `zig build run`,
`e2e-spec`, `e2e-plan`, `e2e-call`, `evaluate-spec`, `provider-compatibility`, `baseline`, the
matching `scripts/*.sh` launchers and any `zig-out/bin/` binary. Never read, print,
source, copy or edit `.env.e2e`; the launchers load it.

## Repository map

- `src/` layers (domain, ports, actions, application, adapters, composition) are
  enforced by `src/architecture_test.zig`
  ([29-package-structure.md](design/contracts/29-package-structure.md)).
- `test/integration/` and `test/harness/`: offline scenarios and the E2E harness.
  `test/e2e/`: live cases.
- `design/contracts/`: detail for each design section. `design/decisions/`: ADRs.
  `design/features/`: proposed feature designs. `design/schemas/`: configuration,
  provider, preset and workflow-definition JSON Schemas.
- `design/harness/`: the E2E harness, evaluator and R8 acceptance contracts.
- `design/workflows/`: the Spec workflow definition with its prompts, schemas and
  context files, which E2E cases install into a target's `paths.workflows` root.

## Current project state

- [design/design.md](design/design.md) is **Proposed design**; keep that status
  until the user accepts or amends it. Cross-cutting ADRs: [0001](design/decisions/0001-zig-engine.md) native Zig,
  [0003](design/decisions/0003-generic-workflow-engine.md) generic engine,
  [0009](design/decisions/0009-atomic-workflow-execution.md) atomic execution,
  [0010](design/decisions/0010-explicit-feature-directory.md) feature directory,
  [0011](design/decisions/0011-provider-owned-request-limits.md) provider-owned
  limits, [0051](design/decisions/0051-stack-agnostic-engine.md) stack-agnostic engine.
- [ADR 0034](design/decisions/0034-spec-quality-gate.md): the user actioned Plan
  ([ADR 0050](design/decisions/0050-plan-design-decisions.md)); no Tasks or Implement work
  until the user actions it. If asked to start either, report the gate.
- `design/code.md` samples are illustrative. Diagrams stay `.md` with a `mermaid` fence.
- `design/toolchainPresets/` holds the toolchain presets, which every E2E case must inherit
  ([e2e.md](design/harness/e2e.md#case-toolchain-presets)). `design/templates/` are
  templates: a test uses one only as a copy it has configured. `design/examples/` are
  reference only and never copied. The engine loads none of them at runtime.
- Never silently promote a proposal, example, template or TODO to authority.

## Project authority

Precedence, highest first:

1. Explicit user-approved decisions, including accepted ADRs (indexed in
   [design.md §32](design/design.md)). An accepted ADR amends the sections it names,
   invariants included.
2. Non-negotiable invariants ([design.md §3.3](design/design.md)).
3. The rest of `design/design.md`.
4. The current request's acceptance criteria and scope.
5. `design/code.md`, diagrams, examples and templates.

An implementation request never relaxes an invariant. When the user authorizes a
design change, update the decision and its tests with the code. If sources
conflict, a decision is missing, or the fix needs an unapproved architecture change,
stop and report the missing authority, the affected sections, why a local reading
is unsafe, and the smallest decision that unblocks the work. Never choose a
convenient local interpretation.

An exception to any rule in this file, a special case included, needs an accepted
user decision and an explicit typed policy with a narrow contract, provenance, and
accepted and rejected tests.

## Design-reading routes

For any engine work read the first row, then only the rows for the work area.
Section *N* is detailed in `design/contracts/NN-*.md`; the §13 catalogue is in
`design/contracts/actions/`. Code samples are in `design/code.md`.

| Work area | Design sections |
| --- | --- |
| Any engine implementation | 1-4, 30; applicable items in 31 |
| Pipeline nodes, runtime, orchestrators | 5-7, 14; code samples 1-6, 24 |
| Configuration/principles/presets | 9-11, 15; code samples 14-21, 25 |
| Model routes/context | 12-13.4, 21; code samples 22-23 |
| Reference ingestion | 16; code samples 8, 26 |
| Specify / Plan / Tasks / Implement | 17 / 18 / 19 / 20; code samples 7, 27 / 9-10 / 11 / 12 |
| Diagnostics, validation and repair | 8, 21-22; code samples 13, 28-30 |
| Rendering/editability | 23 |
| State, invalidation, recovery | 24; code samples 31-33 |
| Publication/filesystem | 23.2, 25 |
| Security and command safety | 26 |
| Observability | 27; code sample 34 |
| Testing / Package structure | 28 / 29; code sample 35 |
| E2E harness and acceptance | 28; `design/harness/`; [ADR 0034](design/decisions/0034-spec-quality-gate.md) |

## Work authorization

- Answer, review, explain, diagnose and plan requests are read-only, except that
  E2E run analysis is written under `evaluations/`.
- Build, change, implement and fix requests authorize in-scope local edits and
  non-destructive validation.
- Change the design, accepted ADRs, invariants, agent-instruction files, CI or
  security policy only when the request explicitly includes it.
- Get explicit approval before publishing, writing externally, acting destructively
  or materially expanding scope.
- Git is for checking uncommitted files and rolling them back, nothing else.
  - Check and validate: `git status`, `git diff` (optionally against `HEAD`),
    `git ls-files` and `git show HEAD:<path>`.
  - Roll back: `git restore -- <path>...` on named files, only when the user asks for
    the rollback and only when `git diff` shows that every uncommitted change in those
    paths came from the work being rolled back. Otherwise restore from a recorded
    before-image, never from git: git holds the committed tree, not an earlier
    uncommitted state, and a restore discards the user's own uncommitted changes.
  - No other git command: no staging, commit, branch, tag, stash, reset, clean,
    checkout, merge, rebase, fetch, pull, push, configuration or global option.
  - The user alone manages version control. Never advise on commits or make commit
    state a condition of approved work. A run's recorded build state is reported as a
    fact.
- Preserve existing user changes; make no unrelated edits in a dirty worktree.

## Recommendations

Before you recommend a change, a run or a process step, or choose a change or process
step yourself while acting on a request:

- **Need:** name what it improves (a published-output defect class, an invariant or
  contract breach, tech debt or brittleness) and, unless it repairs an invariant or
  contract breach, which pending work needs it now. If you can't, don't recommend or
  choose it.
- **Authority:** check it against this file, the sources "Project authority" ranks,
  and the rules and decisions in the governing open-work record.
- **Evidence:** state as fact only what the code or recorded evidence shows. Give the
  rest a confidence (likely or speculative) and the evidence against it. Use
  absolutes ("cannot", "nothing", "the only") only for what the code or recorded
  evidence shows.
- **Decision value:** for a run, screen or set, say which result would change the
  decision. Recommend none whose result can't.
- **Stability:** change a recommendation you gave only on evidence you hadn't weighed
  when you gave it (a run, a screen, a review finding, a source you hadn't read), and
  name that evidence. If you find it wrong without new evidence, say it was wrong and
  why, and correct it.

## Before editing

For a code, schema, configuration, test or architecture change, state:

1. The observable outcome and non-goals.
2. The abstraction that owns the behaviour.
3. The governing design sections, invariants and acceptance criteria, cited.
4. Every producer, consumer, transition and sibling implementation, inspected.
5. Effects on persistence, security, packaging or recovery.
6. The causal defect or planned contract change.
7. Expected files, tests, validation and approvals.

A small non-semantic documentation fix needs none of this.

## Root-cause and change rules

- Fix at the lowest abstraction that owns the violated contract, with a regression
  test there. Prefer the smallest architecturally complete change.
- Give each module, type, function, action, orchestrator, adapter and port one
  reason to change. An unplanned second component is scope rework, not a patch.
- Reuse the canonical validator, normalizer, transition, renderer or policy owner.
- Change canonical state or sources, then regenerate projections.
- Parse every external, persisted, configuration and model value through a closed
  schema. Use typed or opaque IDs and capabilities, not raw strings or loose
  booleans; make illegal states unrepresentable where practical.
- Keep side effects behind narrow declared ports.
- Delete superseded code, flags, schemas, tests, fixtures and docs in the same
  change. No compatibility shims, aliases, migrations, dual readers or writers,
  deprecated entry points or fallbacks.
- Create or update a file only if it supports LLM coding: code, tests and the data
  they read; a model-facing workflow asset the engine sends; or the one governing
  record (an ADR, contract clause or open-work record) a coding agent reads when
  generating or deciding on code. State each fact once, in its owner; add no README,
  index, diagram, summary, changelog, status narrative or traceability that only
  documents. Extend an existing file; create one only when no existing file can hold
  it. Delete closed work and superseded evidence instead of keeping history in files.

## Anti-overfitting rule

- Never fix a cross-cutting invariant with a branch for one caller, workflow,
  domain, format, framework, token, filename, fixture, example or model wording. The
  owner is the narrowest shared contract covering the whole failure class.
- Name the violated invariant and inspect everything it governs, including
  validators, repair and recovery paths; change shared contracts across stages.
- Domain components contribute typed facts or evidence to shared mechanisms; they
  never add their own continuation, fallback, clarification or success rules.
- Test the reported example and unrelated members of the same failure class. If the
  owning contract is unclear, ask for the decision.

## Model output, prompts and evidence

- Deterministic code computes only what it can compute reliably: structure, IDs,
  links, schemas and exact source bytes. It never judges the meaning of prose with
  word lists, phrase rules or punctuation heuristics, and no test enumerates model
  phrasing.
- Prompts and model-facing guidance state the task. Each instruction has one owner;
  prompts carry no engine vocabulary, restated engine-enforced rules or case-specific
  wording.
- A model limitation under a coherent contract is a valid result; report it. Never
  work around it with case-, field- or model-specific rules, sampling changes, extra
  retries, a second model or a weaker admission rule. The recorded exceptions are the
  standalone evaluator's one mechanical correction (harness only,
  [evaluator.md](design/harness/evaluator.md#attempts-and-failures)), the §22.6
  normalization of a malformed response opening
  ([ADR 0014](design/decisions/0014-universal-response-format-guidance.md)) and
  [ADR 0039](design/decisions/0039-configured-temperatures-and-runaway-resend.md)'s
  single runaway re-send; report runaways, re-sends and normalizations separately.
- The goal is better published output. Every engine change names the published-output
  defect class it should reduce, and its live runs are judged by scoring the
  published specifications against the case rubrics and comparing them with the
  previous build. Cost is reported, never the reason for a change: no cost-only
  change without that output-quality assessment.
- Never propose a limit that can discard useful output (output tokens, record counts,
  truncation) as a quality fix; prefer checks that detect missing or unsupported
  content.
- Decide a rule, prompt or contract change on both development cases, hello-world
  and loan-renewal, with repeated runs on one build (one recorded source hash); a
  single run never decides it. Never tune on the sixteen reserved qualification features
  ([ADR 0034](design/decisions/0034-spec-quality-gate.md)). Count budget-stopped,
  malformed and exhausted runs as attempted workloads.
- Report separately: implementation complete, mechanical checks passed, semantic
  benefit demonstrated, brittleness reduced, scope qualified. Measure review findings
  by finding-type accuracy, as
  [e2e.md](design/harness/e2e.md#reliability-assessment) defines it.

## Non-negotiable engine boundaries

The full list is [design.md §3.3](design/design.md). The core rules:

### LLM boundary

- A model receives bounded data and guidance, never a filesystem, process, state,
  logging, transaction, completion or open tool capability.
- Its output never chooses a workflow-artifact path; its commands never run; its
  claims (valid, passed, approved, completed) change no state.
- Unsupported assertions become typed clarification or failure, never inventions.
  Model-assisted review is never labelled deterministic proof.

### Actions, orchestrators, and runner

- An action has one verb-object responsibility, receives only the ports it needs,
  never invokes an action or orchestrator, and never picks its successor. A stage
  action is one deterministic sequence of single-responsibility functions, each
  given only its port ([ADR 0031](design/decisions/0031-stage-actions.md)).
- An orchestrator, including the generic workflow engine, coordinates runner-owned
  child bindings, branches only on typed outcomes, and does no I/O, parsing,
  rendering, validation, logging, state or transaction work.
- Only the runner applies node deltas and executes nodes. Capability-free runtimes
  stay capability-free.
- A fixed engine sequence such as startup becomes an engine routine
  ([ADR 0032](design/decisions/0032-engine-routines.md)): typed single-purpose
  functions, each with only its port, callable only by the callers ADR 0032 names.
- Only the composition root builds adapters, binds nodes and assembles startup.
  Projects cannot author or select startup, and it acquires no feature transaction
  lock. Only the compiler builds workflow graphs, from validated definitions and registered
  contracts. Domain code imports no infrastructure.

### Paths and commands

- Validate every model-proposed path before use. Persisted paths are normalized and
  repository-relative, and each maps to exactly one environment, project, file kind
  and operation. Task-graph tasks use approved file IDs.
- Only named configuration or preset command IDs run, as structured descriptors
  through a shell-disabled adapter, with explicit working directory, environment,
  network, resources, timeout and side effects.

### Workflow, repair, and persistence

- Enforce the SDD suite's order through those workflows' own predecessor gates,
  not an engine-wide role list; revalidate predecessors at every gate, bind
  approvals to exact state IDs, and let upstream changes invalidate downstream
  authority.
- Repair only the engine-selected unit, with old-value and revision preconditions,
  then run impacted and full validation. Retry exhaustion fails; it never weakens
  policy.
- Candidate changes stay in memory until authorized. An implementation task
  completes only in
  successful whole-workflow output, after everything validates and every write
  succeeds; nothing is committed or resumed per task.
- Keep failed, blocked, cancelled and completed distinct. Never import generated
  views as authority. Identical input and payload render byte-identical output.

## Prohibited shortcuts

Beyond the rules above, do not introduce:

- unbounded `anytype` or `anyopaque` at domain or trust boundaries, unjustified
  casts, `@constCast`, undefined reads, ignored errors or missing cleanup;
- skipped or focused tests, weakened assertions, or any schema, validator, type,
  lint, architecture rule, test or judge weakened to make a change pass;
- capability bags, service locators, dispatcher callbacks or hidden node execution;
- a success transition that discards a failure;
- concurrency before overlay, lock, resource-conflict and failpoint tests pass.

## Zig implementation expectations

- Change the compiler pin, production dependencies, linking or platform matrix only
  through an accepted ADR.
- Use tagged unions with exhaustive `switch` for every closed variant set.
- Configuration parses into the single unversioned closed contract, rejecting
  unknown fields; other bytes parse into closed contracts with version checks.
- Keep raw, parsed, normalized, validated, approved and committed types separate,
  with distinct wrappers for IDs, paths, approvals, commands, evidence and
  capabilities.
- Make ownership explicit: borrowed slices never outlive owners; `deinit`, `defer`
  and `errdefer` clean up on every path.
- Expected rejections are typed outcomes; operational failures are error unions;
  neither is collapsed into success.
- Filesystem, process, network, C ABI and provider access stay in adapters.

## Testing expectations

- Actions: unit tests with fake ports; stage actions also test each function.
  Orchestrators: spy child-binding tests. Routines: fake-port tests plus each step.
- Contracts: accepted and rejected fixtures, unknown fields and version mismatch.
  Every policy needs accepted and rejected cases; coverage alone proves nothing.
- Never test model output with fixed strings or rows of hand-written malformed
  variants. Test the derivation or rule that can be wrong with a few typed accepted and
  rejected cases.
- E2E case principle files are project standards. They never restate or anticipate a
  story's requirements (values, messages, limits, refusal rules).
- Properties and fault injection: paths, DAGs, transitions, repairs, rendering,
  publication writes, interruption, stale approval and retry exhaustion.
- Unit and integration tests are not E2E evidence, and the harnesses stay separate.
- E2E runs the full production path with the real configured LLM. Nothing scripted
  substitutes; if it cannot finish, report the unmet criteria.
- The E2E harness makes no judge call. Acceptance comes only from a
  `spec-adjudication-record/v1` applied with `zig build adjudicate-spec`, or a
  `plan-adjudication-record/v1` applied with `zig build adjudicate-plan`; the
  `/evaluate-e2e` and `/evaluate-plan-e2e` skills write and apply them, scoring under the
  case rubric and the rules in that skill. Start a skill only when the user triggers it or
  explicitly approves it for named runs, and never write or apply a record outside
  it. Run directories under `zig-out/` are immutable evidence.

## Validation

1. No trailing whitespace or conflict markers in each changed file (a `grep`).
2. Targeted `zig build test-<area>` while iterating.
3. `zig build lint` and `zig build test-architecture`.
4. `zig build verify` on the final tree, after the last edit. It includes the
   integration and packaged-executable smoke tests.

Run all four for every change that needs the "Before editing" analysis, and report
the results. Never report such a change complete while a check fails or has not run.

Never claim a check ran when it did not. If one cannot run, say why, run the
strongest safe substitute and disclose the gap.

## Definition of done

The outcome and acceptance criteria are met; invariants hold; regression and
negative tests exist at the owning boundary; targeted and full checks pass; the
whole diff is reviewed for scope creep, duplicated policy, fallbacks, bypasses and
weakened validation; packaging and generated artifacts are checked when affected;
the governing ADR or contract follows a contract change. The final report names changed
contracts and files, tests, exact commands and results, open uncertainty and
approved deviations.

## Code review rules

| Flag | Safe path |
| --- | --- |
| **Symptom patch:** one caller fixed, owning contract still invalid | Repair the owning abstraction with its regression test |
| **Capability leak:** an orchestrator gains an operation, or an action gains child execution | A single-responsibility action, or an ADR 0032 routine, reached through a runner-owned binding |
| **Policy weakening:** a schema, validator, path rule, gate, repair boundary, test or architecture rule loosened for one case | Keep the policy, or add an exception as "Project authority" requires |
| **Authority bypass:** raw model paths or commands, generated-view authority, stale approvals, completion without evidence | The engine's typed validation, approval and publication flow |
| **Packaged-executable regression:** source-relative, current-directory, dynamic-loading or unpackaged-asset assumptions | Explicit asset and configuration ownership, proven by the clean-directory test |
| **Prose heuristic:** a word, phrase or punctuation rule over model output, or a prompt patched after one run | Report the model limitation, or change a structural contract decided on repeated runs |

## Instruction maintenance

Keep this file short and repository-wide; enforce what you can in types, tests and
CI. Change it only for a durable requirement or a measured repeated failure, state
each rule once, and start a new agent session after editing it.

Instruction files (this file, tool-specific files such as `CLAUDE.md`, agent and skill
definitions, and agent memory) hold durable rules only. They never cite transient
work records, dated history or incident narratives: a work record lives only for the
life of its fix.
