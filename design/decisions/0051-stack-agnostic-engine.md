# ADR 0051: The engine is tech-stack agnostic; the toolchain is the facade

- **Status:** Accepted. Not built (see Consequences).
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
  - [F0003](../features/F0003-Toolchain.md) §3.2, §3.4 (:165-166), §3.5 (:217-218) and §5
    (:258-260), which keep stack rules out of the toolchain documents, and §1 (:51-54) and
    §3.5, whose registered policy descriptors carry a stack's naming rules.
  - [10-toolchain-presets.md](../contracts/10-toolchain-presets.md), wherever it has the engine
    register or name a stack's own reader, adapter, extractor, check, build model or tool:
    §10.2 (:64-71, :75-76), §10.4 (:218, :229), §10.5 (:245), §10.7 where it has the engine
    detect a stack's files (:283, :291, :293, :300) and §10.8 (:317, :320).
  - [ADR 0050](0050-plan-design-decisions.md) Decision 4, and the manifest facts of its
    Decisions 5 and 6, whose supplier this decision leaves open.

  The overall design remains **Proposed design**.

## Context

The proposed design already gives the stack to the toolchain: "Preset composition supplies
target-project file, command, discovery, and parser policy" (design.md:336), and every
model-proposed path is checked against the selected preset (design.md:54, :113). What was built
went the other way. The toolchain documents may only select policy IDs that are compiled into
the engine (F0003:217-218), and one of those policies is a stack
(`src/composition/toolchain_policy_registry.zig:16-19`).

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

- **Not built.** The code is unchanged: the registry still holds `project.zig@1`, the preset and
  project contracts still hold only package references and policy IDs (F0003 §3.2), and F0003
  still describes that implemented form, marked where this decision supersedes it. The contract
  that gives the toolchain documents their stack rules is not written;
  [PLAN01](../../fixes/PLAN01.md) §9 Phase 2 owns it.
- **Undecided:**
  - the fields and version of that contract, and whether the documents keep a `policies`
    selector once no selectable registered policy remains;
  - what supplies a project's manifest facts (dependency names and versions, script names),
    which ADR 0050 Decisions 5 and 6 and PLAN01 Phase 3 rely on. The engine has no manifest
    reader named for a stack. The supplier may be toolchain-declared data read by a
    stack-neutral mechanism, a toolchain-declared command, or nothing before Implement, and
    that is not decided;
  - which workflows execute toolchain commands, and for what. ADR 0050 Decision 5 has Plan run
    no process;
  - how a stack's source is read for content checks (§10.5; PLAN01 PD19), now that the engine
    names no language.
- **Commands become project-supplied data.** A preset names the commands Implement later runs,
  inside the engine's locked limits and through the shell-disabled adapter
  (10-toolchain-presets.md:214-226). Plan runs no process (ADR 0050 Decision 5).
