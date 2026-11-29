# 15. Bootstrap flow

Part of the [proposed design](../design.md#15-bootstrap-flow), as amended by the
[accepted ADRs](../design.md#32-accepted-and-deferred-implementation-choices).

Bootstrap has a fixed engine-startup portion, conditional provider bootstrap
([ADR 0004](../decisions/0004-model-provider-bootstrap.md)) and workflow-owned setup:

[View the Bootstrap flow sample](../code.md#bootstrap-flow).

- The composition-root-owned startup routine runs before project workflow selection.
- It reads and decodes the exact `.sddtoolkit.json` ([§9](09-configuration.md)), compiles the
  logging policy, validates the seven configured directory roots and the provider-document
  location, totally accounts the workflow root, compiles every discovered definition from
  registered operation contracts, and validates the variable-size workflow registry
  ([13.1](actions/13-01-bootstrap-configuration.md) lists its steps).
- It acquires no feature transaction lock, is not registered as a project workflow, and cannot
  be changed beneath `paths.workflows`.
- Under [ADR 0032](../decisions/0032-engine-routines.md), it is a typed engine routine
  (`src/application/startup_routine.zig`) that the composition root runs.

- After exact selection and before the invocation operation, the fixed provider bootstrap
  derives the selected graph's model-provider requirement and, only when `required`, captures
  and validates the provider catalogue and slot allowlist; `not_required` performs no
  provider-document operation. It is a typed engine routine
  (`src/application/model_provider_bootstrap_routine.zig`) reached through a runner-owned
  binding.
- The YAML-named registered invocation operation then produces the workflow's typed run
  context.
- Only the selected graph decides whether to invoke registered target-context setup nodes. The
  Spec graph, after its workflow arguments validate, runs them in its definition's order
  (`spec.workflow.yaml`): `prepare-toolchain` (§10), `prepare-inputs` (the exact feature target
  and its existing published state) and `capture-principle-registry` (semantic Markdown
  principles, excluding `toolchain.yaml`; §9.4).
- An unrelated workflow does not inherit that feature/toolchain setup unless its validated graph
  references the same registered contracts.
- No model or project-changing node runs before the setup required by its compiled graph
  succeeds, and no project-level transaction storage is required.
- `paths.templates` is reserved but no initial SDD workflow receives a read capability for it.
- A config, workflow-definition, toolchain-layer, preset, reader, parser, project, or command
  ambiguity is an engine/environment problem and does not consume a repair attempt.

Bootstrap uses typed filesystem and process adapters. It evaluates no shell-produced path,
hard-codes no `specs/`, and delegates no state construction to a shell script.
