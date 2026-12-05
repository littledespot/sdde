# ADR 0051: The engine is tech-stack agnostic; the toolchain is the facade

- **Status:** Accepted. Built for the toolchain documents (4 December 2026, user: "remidiate",
  then "continue with phase 2"); the stages that read file kinds and commands are not built
  (see Consequences).
- **Date:** 2026-12-04
- **Decision authority:** The user, 4 December 2026: "the engine must be tech-stack agnotic,
  ALWAYS. the toolchain is the facade layer that connnect the workflow engine to the
  tech-stack." and "this is absolute!", with "update the relevate documentation to align. do
  not make any code changes"; and, the same day, "all development languages have package
  management." and "the toolchain provide a generic machanism to allow the workflow engine to
  work with and execute commads on the given techstack." Decisions 1 to 3 are that ruling. The
  readings after them are marked *(derived)* and bind no open decision.
- **Amends:**
  - design.md §3.3: adds invariant 34.
  - AGENTS.md "Purpose".
  - [F0003](../features/F0003-Toolchain.md), its header, §1, §3.1 to §3.5, §5 and §7, which
    kept stack rules out of the toolchain documents and put a stack's naming rules on
    engine-registered policies; they now describe the built form. With them, the clauses that
    restate the toolchain format: [13-01](../contracts/actions/13-01-bootstrap-configuration.md)
    `prepare-toolchain` steps 5, 6, 8 and 9; 10-toolchain-presets.md:21-23 and :35-36;
    09-configuration.md:254-256; and 28-testing.md:53-56.
  - [10-toolchain-presets.md](../contracts/10-toolchain-presets.md), wherever it has the engine
    register or name a stack's own reader, adapter, extractor, check, build model or tool:
    §10.2 (:64-71, :75-76), §10.4 (:218, :229), §10.5 (:245), §10.6 (:258, :265), §10.7 where
    it has the engine detect a stack's files (:283, :291, :293, :300) and §10.8 (:317, :320).
  - Where another clause has the engine know a stack's directories, rules or language:
    [09-configuration.md](../contracts/09-configuration.md):171 (dependency caches),
    [21-validation.md](../contracts/21-validation.md):101 and
    [28-testing.md](../contracts/28-testing.md):91-92 and :353-354 (a stack's naming and
    ownership rules), and design.md:247 (repository facts), :854 (criterion 11) and :1128
    (parser libraries).
  - [ADR 0050](0050-plan-design-decisions.md) Decision 4, and the manifest facts of its
    Decisions 5 and 6, whose supplier this decision leaves open.

  The overall design remains **Proposed design**.

## Context

The proposed design already gives the stack to the toolchain: "Preset composition supplies
target-project file, command, discovery, and parser policy" (design.md:336), and every
model-proposed path is checked against the selected preset (design.md:54, :113). What was built
went the other way: the toolchain documents could only select policy IDs compiled into the
engine, and one of those policies was a stack, `project.zig@1`.

## Decision

1. **The engine is tech-stack agnostic, always.** Supporting another stack never changes the
   engine.
2. **The toolchain is the facade between the engine and a stack.** The toolchain is the
   project's `toolchain.yaml` and the presets it selects from the configured preset root.
3. **The toolchain is a generic mechanism.** Through it the engine works with the given stack
   and executes commands on it. Every development language has package management.

Readings *(derived)*:

- **What "the engine" covers.** Its code, registries and schemas, the guidance it owns and the
  workflow definitions shipped with it. None names or assumes a target project's language,
  runtime, framework, package manager, test runner or other tool.
- **One shape for every stack.** The toolchain contract has no part that exists for one stack.
  Each stack fills the same parts with its own values: package management, and the build,
  test, path and other parts §10 proposes.
- **The engine reaches a stack only through the toolchain.** It has no reader, adapter or
  check named for a stack's manifest, build model or tool. Where §10 has one, the toolchain's
  declared data and commands take its place; what reads a manifest the toolchain names is
  under "Undecided".
- **What the toolchain declares.** Every stack fact the engine uses: file kinds, roots, naming
  rules, manifests, commands and parser policy.
- **Toolchain data is closed declarative data, never code.** It parses through closed,
  versioned contracts, and nothing consumes it before the post-composition safety gate
  (10-toolchain-presets.md:53-54). It cannot weaken a compiler-locked path, command,
  capability, sandbox, network, resource, effect or validator rule (09-configuration.md:232),
  and it loads no code ([ADR 0003](0003-generic-workflow-engine.md):122-123). On that reading,
  declaring a stack's rules inside those limits is not supplying a capability, which AGENTS.md
  "Purpose" and F0003 §3.4 forbid a project.
- **What the engine keeps is stack-neutral:** the contracts that toolchain data must satisfy,
  the matching, path-validation and name-transform mechanisms, the command descriptor form
  with its locked limits, and the rules for the engine's own files (`core.safety@1`).
- **No engine-registered policy carries a stack fact.** `project.zig@1` leaves the engine
  registry, and a stack's naming rules come from toolchain data as its other rules do.

## Consequences

- **Built for naming rules** (4 December 2026). Choices made in building it:
  - `project.zig@1` is gone; the engine registry holds only `core.safety@1`, which names the
    engine's own files and applies to every toolchain.
  - Both documents move to version 2 and a `/v1` document is rejected. The project document
    selects presets only. A preset declares `naming`, a list of `{id, kind, value, case}`
    rules, where `kind` is `extension`, `exact`, `glob` or `manifest` (`reserved` stays the
    engine's) and `case` is `sensitive` or `insensitive`.
  - The `policies` selector is deleted from both documents, since no selectable policy
    remains.
  - Every installed preset's rules validate when the registry is read, selected or not, and
    none may take an engine rule's ID, so selection never changes whether the registry is
    valid. A rule ID is unique across the selected toolchain, so two selected presets cannot
    declare one rule ID; rule IDs are not namespaced by preset.
- **Built** the same day ([PLAN01](../../fixes/PLAN01.md) §9 Phase 2; ADR 0050 Decision 4): a
  preset also declares its stack's file kinds, placements and commands (F0003 §3.2), and the
  engine checks and classifies paths and builds candidates without naming a stack. Discovery,
  which reads the kinds and commands, is built (PLAN01 §9 Phase 3, 5 December 2026). **Not
  built:** the model's choices (Phase 6).
- **Manifest facts:** nothing reads a manifest before Implement (ADR 0050 Decision 5, decided
  4 December 2026).
- **Undecided:**
  - which workflows execute toolchain commands, and for what. ADR 0050 Decision 5 has Plan run
    no process;
  - how a stack's source is read for content checks (§10.5; PLAN01 PD19), now that the engine
    names no language.
- **Commands become project-supplied data.** A preset names the commands Implement later runs,
  inside the engine's locked limits and through the shell-disabled adapter
  (10-toolchain-presets.md:214-226). Plan runs no process (ADR 0050 Decision 5).
