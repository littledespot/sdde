# F0003 — Toolchain

**Status:** Proposed feature design

**Implementation:** Capture, parsing, inheritance, composition and safety
validation are connected through [registered workflow bindings](../../src/application/toolchain_workflow_runner.zig).
The closed project/preset contracts and bounds are defined below. Full target
repository discovery and file/command authorization remain separate work.

**Amended by [ADR 0051](../decisions/0051-stack-agnostic-engine.md)** (4 December 2026): the
engine is tech-stack agnostic and the toolchain is its facade to a stack. A preset declares its
stack's naming rules, file kinds, placements and commands, and the engine's policies name only
its own files. Not built: the stages that read the file kinds, placements and commands
([PLAN01](../../fixes/PLAN01.md) §9 Phases 3 and 6).

**Classification:** Core, read-only mechanical toolchain provider

**Execution:** Selected-workflow setup under ADR 0003, not fixed startup.
Configuration/root/workflow loading and provider preparation remain kernel work.

**Scope:** SDDE engine development. This document does not authorize running
SDDE against a target project.

**Governing authority:** [Engine design](../design.md), especially Sections
1, 3-6, 9-11, 13.9, 15, 26-28, and 30-31; [F0001 —
SDDToolKitConfigService](F0001-SDDToolKitConfigService.md); [F0002 —
LogService](F0002-LogService.md); [F0004 — BootstrapRootRegistryService](F0004-BootstrapRootRegistryService.md);
and the [configuration paths](../contracts/09-configuration.md#91-required-configuration-shape).
The [`_structure.yaml`](../toolchainPresets/_structure.yaml) file is source material
([§10.9](../contracts/10-toolchain-presets.md#109-design-presets)); it is not promoted to runtime authority.

---

## 1. Responsibility

F0003 has one responsibility: publish the current invocation's immutable
post-composition safety-valid toolchain object (`valid_toolchain`) to its three declared
consumers, `compile-naming-policy`, `prepare-reference-tokens` and Plan's `prepare-repository`
([ADR 0050](../decisions/0050-plan-design-decisions.md) Decision 4).

- That object is derived from the complete registry beneath `paths.toolchainPreset` and
  the exact project layer at `<paths.principles>/toolchain.yaml`, which selects exact
  packages from that registry.
- Nothing consumer-visible is published until the project layer, complete preset
  registry, inheritance closure, deterministic composition, and effective merged policy
  have all passed their owning validators.

- F0003 names the resulting nominal value `ValidToolchain`: the canonical immutable
  post-inheritance, post-composition, safety-valid result, not a wrapper around raw YAML or
  another projection of the same authority. [§3.4](#34-safety-and-publication) owns its
  construction, ownership and borrowing.
- The engine's registered policies carry the naming rules for its own files, and each
  selected preset carries its stack's; the separate `compile-naming-policy` operation
  normalizes both ([§3.5](#35-registered-lexical-naming-rules);
  [F0100 §3.6](F0100-SpecWorkflow.md#36-shared-naming-policy-and-path-token-grammar)). Full
  environment/file-kind authorization and repository discovery remain separate work.

### Workflow bindings

The single operation registry exposes two toolchain operations, each with `ok` and `failed`
transitions and no parameters: the
[stage action](../decisions/0031-stage-actions.md) `prepare-toolchain`, which writes
`valid_toolchain`, and `compile-naming-policy`, which writes `compiled_naming_policy`. The
[13.1 catalogue](../contracts/actions/13-01-bootstrap-configuration.md#toolchain) owns their
ports, the stage's internal step order, outcomes and cancellation; no other toolchain operation
ID or intermediate key exists.

- Composition binds each source port to its exact F0004 root capability after startup,
  before invocation; roots are not copied into workflow data or supplied by YAML.
- The source ports derive `toolchain-read` and the parser port `toolchain-parser`; the
  registered `core.toolchain@1` profile allows those two capabilities only.

## 2. Path authority and the requested upstream service

F0004's `BootstrapRootRegistryService` is the sole upstream path authority. F0003 reads only
through two typed registry capabilities:

| Source | Location authority |
| --- | --- |
| Project toolchain layer | The exact no-follow child `toolchain.yaml`, resolved by the filesystem adapter only through F0004's typed `projectPrinciples()` capability. |
| Preset registry | F0004's exact typed `toolchainPresetRegistry()` capability. |

Decoded path strings are information, not filesystem authority. F0003 receives no F0001
configuration, derives no capability from a decoded path string, rereads no configuration and
creates no other path authority. It never accepts a caller path, absolute path, alternate
filename, environment override, ancestor/descendant search result, `paths.templates`
substitute, source-tree example, or packaged fallback.

## 3. Closed loading and publication contract

### 3.1 Package layout and limits

- The project document is exactly `<paths.principles>/toolchain.yaml`.
- The preset registry contains only direct regular-file children ending in
  `.toolchain-preset.yaml`; directories, links, special nodes, alternate suffixes, and
  more than 256 entries reject the complete registry.
- Each document is at most 1 MiB, the captured total is at most 16 MiB, nesting is at
  most 16, a document parses into at most 4,096 YAML events and 4,096 tokens with scalars of
  at most 4,096 bytes, and a document contains at most 32 package references, 256 naming
  rules, 64 file kinds, 64 placements, 64 commands and 64 excluded folders, each command of
  at most 32 arguments.

All files are YAML 1.2, one document, without aliases or custom tags. Duplicate
keys, unknown fields, placeholders, nulls, booleans, numbers other than `inferencePriority`,
implicit objects, and wrong node kinds fail closed. Runtime validation implements the same
closed contracts that
[`project-toolchain-v2.schema.json`](../schemas/project-toolchain-v2.schema.json) and
[`toolchain-preset-v4.schema.json`](../schemas/toolchain-preset-v4.schema.json)
document; runtime code does not load those schema files. An earlier version is rejected.

### 3.2 Exact schemas

The project document has exactly two required fields, and names no rule of its own:

```yaml
schema: project-toolchain/v2
presets: [zig@0.16.0]
```

A preset package has exactly nine required fields:

```yaml
schema: toolchain-preset/v4
package: zig@0.16.0
layer: language
extends: []
naming:
  - id: zig.source
    kind: extension
    value: .zig
    case: sensitive
  - id: zig.test
    kind: glob
    value: "*_test.zig"
    case: sensitive
  - id: zig.manifest
    kind: manifest
    value: build.zig.zon
    case: sensitive
files:
  - id: zig.module
    root: src
    include: [zig.source]
    exclude: [zig.test]
    intents: [read, create, update]
    inferencePriority: 10
placements:
  - id: zig.new-module
    kind: zig.module
    directory: src
    transform: kebab-case@1
    prefix: ""
    suffix: .zig
commands:
  - id: zig.build
    role: build
    argv: [zig, build]
    mutability: workspaceWrite
  - id: zig.test
    role: test
    argv: [zig, build, test]
    mutability: workspaceWrite
excludedFolders:
  - src/generated
```

Each preset in `design/toolchainPresets/` that is in this contract uses this layout: one field per
line, with short lists written inline.

- `package` and every `presets`/`extends` item is an exact
  `<package-id>@<MAJOR.MINOR.PATCH>` reference.
- Package IDs are lowercase ASCII segments separated by `.` or `-`; versions are
  canonical decimal triples with no range, prefix, prerelease, build suffix, alias, or
  `latest`.
- `layer` is one of `language`, `runtime`, `framework`, `build`, `test`, or
  `environment`.
- `naming` is the stack's lexical naming rules, each exactly `{id, kind, value, case}`;
  `kind` is `extension`, `exact`, `glob` or `manifest`, and `case` is `sensitive` or
  `insensitive`. An empty list is explicit. A preset may not declare `reserved`, which
  names the engine's own files ([§3.5](#35-registered-lexical-naming-rules)).
- `files` is the stack's file kinds, each exactly `{id, root, include, exclude, intents,
  inferencePriority}`: the files under the project-relative `root`, by whole segments, whose
  basename meets one of the naming rules in `include` and none in `exclude`, each under its
  declared case sensitivity. `intents` holds `read` and any of `create`, `update` and
  `delete`. A path a plan proposes declares its kind and meets that kind alone, so another
  kind that matches is no ambiguity; an existing file belongs to the matching kind of highest
  `inferencePriority`, an integer from 0 to 65535 (10-toolchain-presets.md §10.8). Two kinds
  whose roots are equal or nested may not share a priority.
- `placements` is where new files of a kind go, each exactly `{id, kind, directory,
  transform, prefix, suffix}`: `<directory>/<prefix><stem><suffix>`, the stem made of a name
  source by one of the engine's versioned transforms (`kebab-case@1`), the prefix possibly
  empty (10-toolchain-presets.md:161). The kind may be created and its root holds the
  directory. A placement's path is checked as a proposal of its kind.
- A kind names rules, and a placement names a kind, of its own preset or of one it extends,
  directly or not, since presets compose (10-toolchain-presets.md:27). Every installed preset's
  references resolve when the registry is read, selected or not.
- `commands` fills the engine's fixed roles, each exactly `{id, role, argv, mutability}`.
  `role` is `install`, `add-dependency`, `validate-package`, `build`, `typecheck`, `lint`,
  `test`, `test-file` or `regenerate`; `argv` runs from the project root without a shell, its
  first argument is the executable, never a placeholder, and the role's placeholders
  (`{file}`, `{package}`, `{version}`) are each a whole later argument, all present
  (10-toolchain-presets.md:216, :218). `mutability` is §10.4's `readOnly`, `workspaceWrite`
  or `dependencyMutation` (:220): `install` and `add-dependency` change dependencies and no
  other role may, since a validation command cannot alias them (:228) and a build or generator
  writes only declared ephemeral or generated outputs (:224, :265-267; 20-implement.md:235-238);
  whether another role writes at all, such as a checker's cache, is the preset's to declare. A
  preset, and a selected toolchain, fills each role at most once.
- `excludedFolders` is the project-relative folders Plan's discovery never opens, each a path
  under the same portable rules as a kind's `root`, listed once, and matched by whole segments
  in any letter case ([ADR 0050](../decisions/0050-plan-design-decisions.md) Decisions 4 and
  6). It is no naming rule, so Spec's token scan never reads it. An empty list is explicit.
- Every path is checked against the strictest rules of every target: no reserved device name,
  disallowed character, trailing dot or space, or `.`/`..` segment, on any host. A project
  path in one of the engine's roots, in any letter case, is refused (11-path-validation.md
  step 6).
- Lists of references contain no duplicates; each kind, placement and command ID is unique
  across the selected toolchain.

### 3.3 Inheritance and merge

- The complete preset registry validates before project selection.
- Package identity comes only from `package`, never the filename.
- Each identity occurs once.
- Every dependency resolves exactly, dependency cycles fail, and one closure cannot
  contain two versions of the same package ID.
- Dependencies are ordered before dependants; otherwise packages use fixed layer order
  followed by bytewise package-reference order.

- Composition keeps each resolved preset's naming rules, file kinds, placements and commands,
  in resolved package order, under its package reference. A preset that declares none still
  appears.
- Rules are never merged: a rule ID that two sources declare rejects
  ([§3.4](#34-safety-and-publication)). There is no recursive map merge, replacement,
  removal, override, subtraction, or implicit precedence rule.

### 3.4 Safety and publication

- The composition root supplies the immutable registry of the engine's own policies, which
  name only its files and are applied to every toolchain. No registered policy carries a
  stack fact, and a project selects none (ADR 0051).
- The safety gate validates every engine policy and every selected preset's rules, and
  rejects a duplicate policy ID, a rule ID declared twice across them, or a preset's
  `reserved` rule. It then checks the selected presets' kinds, placements and commands as a
  whole (§3.2), their references resolving among the selected presets alone.
- Package documents cannot define an executable implementation or a safety exception.
  They declare their stack's naming rules, file kinds, placements and commands (§3.2).

Only the safety gate constructs `ValidToolchain`. It owns the immutable compiled
policy descriptors; it contains no raw YAML, source path, mutable map,
unvalidated rule set, or pre-safety candidate.

- Captured bytes, decoded values, schema-valid layers, registry candidates, preset bytes and
  merged pre-safety candidates are private, distinctly typed function-local values of the
  `prepare-toolchain` stage action. None is pipeline data, authority or published, and none can
  stand in for `ValidToolchain`; there is no consumer exception.
- The runner's envelope owns the sealed value. The three declared consumers borrow it as
  `valid_toolchain`, a `*const ValidToolchain`, with no wrapper, facade, service, registry,
  generic or string-key `query()`, field lookup, raw-document accessor, cache, copied
  projection, reread or second authority.
- Reading it performs no filesystem read, parse, merge, validation, or allocation, and repeated
  reads return the same value. A borrowed value cannot outlive its envelope value; the runner
  releases it once on every terminal branch through the shared value lifecycle.
- The project `toolchain.yaml` supplies only its exact direct preset bindings; project-layer
  validation alone makes no safety claim.
- Publication of validated authority remains with the complete owning workflow under ADR
  0009, outside this read-only boundary.

Authority-change routing, environment compilation and downstream invalidation
belong to their declared workflow operations and policy owners. F0003 does not
hide these responsibilities behind an accessor.

### 3.5 Registered lexical naming rules

- Every engine policy and every selected preset has a required `naming` collection; an
  empty collection is explicit.
- Each rule has an ID unique across the whole toolchain, a kind, a value and a case policy.
- Supported kinds are compound `extension`, `exact`, basename `glob`, `manifest` and
  `reserved`; only the engine's policies declare `reserved`.
- The native glob subset supports `*`, `?` and ASCII character classes/ranges, with
  whole-token matching; separators, globstar, braces, negation and regex fallback are
  rejected.
- Matching uses Unicode scalars after NFC and the declared case folding.

- Every installed preset's rules validate when the registry is read, selected or not, and
  none may take an engine rule's ID, so selection never changes whether the registry is
  valid. Safety then validates the selected set and owns immutable copies of its rules.
- Bounds are 256 rules per policy or preset, 128 bytes per rule ID and 255 bytes per value.
- The compiler preserves complete engine-then-preset rule order and provenance, including
  explicitly empty presets, and binds the result to the exact execution-local
  `ValidToolchain` identity.
- The reference token stage alone rejects stale, omitted, additional or altered rules.
  No later stage re-checks the policy against the toolchain, because nothing replaces
  or invalidates `valid_toolchain` after it is produced.

- A preset supplies its stack's naming rules as closed data; the project document selects
  presets and supplies none.
- Engine filenames reuse their owning artifact and configuration constants.
- No second policy registry, runtime fallback, filesystem grant or persisted naming
  state is introduced.
- RE2 rules and full environment/repository-bound policy compilation are not implemented
  by this lexical increment.

## 4. Read-only and logging boundary

- F0003 uses F0002 LogService as its only logging mechanism.
- Because F0002 is not a general logger, F0003 receives no logger or sink
  capability; the runner reports F0003 nodes through the selected compiled workflow's
  validated shortcode and the existing registered `action.*` lifecycle facts.

- Read-only means F0003 has no create, update, rename, delete, install, migrate,
  process, command, model, network, transaction, state-transition, or project write
  capability.
- It does not mutate `toolchain.yaml`, a preset package, the effective result, shared
  workflow state, or configuration.
- It has no reload, watch, caller-selected cache, compatibility projection,
  command-template resolver, or default-test-command helper.

Before a current feature-log binding exists, bootstrap uses its typed
non-logging diagnostic path; no competing global or direct logger is
permitted. A requirement for a persisted pre-binding record would need a
separate approved F0002 contract.

- Toolchain or preset bodies, raw commands, and operational paths are never log
  payloads.
- F0002 owns filtering, redaction, persistence, and failure behavior; its logging write
  is not a source mutation by F0003.
- A logging failure follows F0002's existing fail-closed outcome and cannot be converted
  into successful safety-valid toolchain publication.

## 5. Detailed `_structure.yaml` review

[§10.9](../contracts/10-toolchain-presets.md#109-design-presets) owns `design/toolchainPresets/`,
the presets E2E cases inherit once each is rewritten in §3.2's contract; F0003 never reads that
folder, as a default or a fallback, and never upgrades an earlier-shape preset. Package documents
admit the closed naming, file-kind, placement and command shapes of §3.2, the first form of
[§10.3–§10.4](../contracts/10-toolchain-presets.md#103-file-kind-policies) (ADR 0050 Decision
4); §10's richer fields need their own contract before becoming runtime authority.

## 6. Acceptance criteria

1. F0003 has exactly one responsibility: publish one immutable `ValidToolchain` as
   `valid_toolchain`, borrowed by its three declared consumers from the envelope. The
   bounded loading steps remain separate functions of the stage action and expose no consumer
   query.
2. F0001 remains the only `.sddtoolkit.json` reader, and the path-policy owner
   remains the only owner that turns its raw path strings into capabilities.
   F0003 receives those capabilities only through F0004's
   `projectPrinciples()` and `toolchainPresetRegistry()` accessors.
3. Selected toolchain operations read only exact `<paths.principles>/toolchain.yaml` and direct
   children of the `paths.toolchainPreset` registry. Neither uses an alternate,
   template, source, packaged, ancestor, descendant, or current-directory
   fallback.
4. The project layer parses into an owned raw value and then validates into a closed
   owned Zig layer.

   - The complete preset registry passes its separate typed validation before
     inheritance is resolved.
   - The two JSON Schema files document those same closed YAML shapes but are not
     runtime inputs.
   - Raw and schema-valid results are function-local intermediates of the stage action and
     cannot construct `ValidToolchain`.
5. Every inherited preset identity/version resolves exactly once; missing,
   duplicate, conflicting-version, ranged/latest, and cyclic closures
   fail closed.
6. Only deterministic contract-declared merge behavior is used, and the merged
   result cannot reach a consumer before post-composition safety validation.
7. Only post-composition safety validation can construct the canonical
   `ValidToolchain`, and consumers get only a borrowed `*const ValidToolchain`;
   raw bytes, decoded values, source paths, layer/registry states, mutable maps,
   and partial/pre-safety candidates are not queryable.
8. F0003 cannot write source/config/preset/project/state data, execute a
   command, call a model, use the network, mutate shared state, or expose a
   reload/watch/compatibility API.
9. Every F0003 log uses F0002's active feature binding and
   existing action lifecycle facts; it cannot select log content or a sink,
   and pre-binding work uses no competing logger.
10. Source examples are never searched or used as runtime authority or
    fallback. If a legacy-shaped document is installed beneath the configured
    registry and encountered by selected setup, it rejects rather than upgrades it.
11. Equal complete validated inputs and equal prior authority produce a
    direct-equal `ValidToolchain`; any failure before its safety gate publishes
    no partial authority.
12. The packaged executable requires no SDDE source tree, design examples,
    development cache, or Zig toolchain at runtime.
13. Workflows without toolchain operations do not read toolchain documents,
    including when another installed workflow references those operations.

## 7. Verification

Implementation tests cover the owning boundaries:

- path authority: the exact principles root and no-follow
  file, plus rejection of missing, escaping, aliased, linked, special-node,
  alternate, source-example, template, and packaged-fallback cases; the later
  preset registry separately covers its exact configured root;
- typed decoding and boundary confinement: accepted project documents plus
  malformed YAML, duplicate/unknown/missing/wrong-kind fields, unresolved
  placeholders, `_structure.yaml`, and unrelated representative legacy
  documents; raw/schema-valid candidates pass only between the stage action's internal
  functions and cannot construct `ValidToolchain` or enter the pipeline;
- preset-registry work: accepted packages, a `/v1` document, unresolved assets, legacy
  documents, an invalid unselected package, an unselected preset with an invalid rule or an
  engine rule's ID, and a preset `reserved` rule;
- inheritance: multiple unrelated valid compositions and rejected missing,
  duplicate, conflicting-version, ranged/latest, and cyclic
  representatives;
- composition: stable dependency/layer/reference ordering of each selected preset's naming
  rules, no rule from an unselected preset, and rejection of a rule ID two selected presets
  declare;
- validated value: only safety-gate evidence can construct `ValidToolchain`;
  repeated envelope reads return the same borrowed value without I/O or
  allocation, and no generic or pre-safety accessor exists;
- read-only ownership: filesystem/process/model/network/state spies proving
  source reads only, one post-composition safety-valid published view, no
  published value on every earlier or failed branch, no reload or mutation path, and
  cleanup on every outcome;
- logging: the selected compiled workflow's registry-validated shortcode on
  existing F0002 action lifecycle events after binding, the typed non-logging
  diagnostic before binding, no
  F0003-selected message/path/body or competing logger, and fail-closed
  logging error; and
- packaging: clean native-executable bootstrap with only target-owned runtime
  configuration, project toolchain layer, and installed preset registry.
