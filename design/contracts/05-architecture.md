# 5. Logical architecture

Part of the [proposed design](../design.md#5-logical-architecture), as amended by the
[accepted ADRs](../design.md#32-accepted-and-deferred-implementation-choices).

### 5.1 Layers

1. **Interface adapters** parse CLI/API input and present final reports. They contain no workflow decisions.
2. **Application** contains the pipeline runner and its runner-owned child bindings, the
   generic workflow-engine orchestrator, registered reusable operation orchestrators, and
   [ADR 0032](../decisions/0032-engine-routines.md) engine routines. The engine
   selects one compiled graph and follows its YAML-declared typed transitions
   through runner-owned child bindings. A workflow-visible orchestrator is
   addressable from YAML and cannot hide a workflow-specific graph; all
   orchestrators own ordering and branching only, not domain work.
3. **Actions** perform one use-case operation each: read one resource, invoke one model request, validate one concern, render one artifact, publish authorized workflow output, or execute one configured command. An [ADR 0031](../decisions/0031-stage-actions.md) stage action, such as `prepare-toolchain`, performs one deterministic sequence of internal steps through internal functions that each do one of those things ([§6.1](06-pipeline-nodes.md#61-action-rules)); the [§13 catalogue](../design.md#13-action-catalogue) marks which operations are stage actions.
4. **Domain** contains immutable intermediate representations, identifiers, diagnostics, policies, and result types.
5. **Infrastructure adapters** implement filesystem, model-provider, parser, command-runner, clock, logging, and reader ports.
6. **Workflow/preset/config compilers** validate declarative workflow graphs,
   the project toolchain layer, preset packages, and raw configuration into
   normalized executable graphs and policy. Downstream components use only
   validated registries and compiled results.

### 5.2 Dependency direction

Application and domain code depend on interfaces, never provider implementations. Model-provider clients, the OS filesystem, shell/process API, YAML parser, Markdown parser, AST parser, and logger are adapters behind ports, so actions are unit-testable without network access, repository mutation, or a real compiler.

- Module imports, build configuration and an independent architecture test enforce this
  direction; [§29](29-package-structure.md) states the per-layer import rules.
- Filesystem, process, network/HTTP, C ABI, and provider-client imports are confined to their
  declared adapter modules.
- Domain modules cannot reach those capabilities through a generic context, erased service
  locator, or transitive re-export.

- **Orchestrators** receive runner-owned `ChildNodeBinding` instances resolved from the
  validated compiled graph and the composition root's registered operation implementations,
  never raw child nodes or a `FileSystem`, `LLMProviderInterface`, `CommandRunner`, parser or
  validator port. This makes “orchestrators organize; actions do” mechanically enforceable and
  prevents child execution from bypassing the runner.
- **Engine routines** ([ADR 0032](../decisions/0032-engine-routines.md)) run the fixed engine
  sequences: startup, provider bootstrap and feature logging. A routine is neither a node nor
  an orchestrator; each of its typed steps takes only the port it uses. Its only callers are:
  - the composition root, which constructs every routine's ports and runs startup,
    unconditionally, before workflow selection;
  - a runner-owned child binding that holds the provider-bootstrap routine's ports and runs it
    after exact selection, so orchestrators stay capability-free;
  - the runtime logging lifecycle, which runs the feature-logging routines, and composition's
    `Assembly.fail`, which runs only the failure routine when no lifecycle is active.
- **The composition root** registers concrete generic operation implementations in one registry
  of current operation contracts and binds their pipeline nodes and infrastructure adapters.
  Project definitions cannot change startup or provider bootstrap;
  [invariant 27](../design.md#33-non-negotiable-invariants) and [§15](15-bootstrap.md) own
  their properties.
- **The workflow loader** inventories and parses the definitions beneath `paths.workflows`.
- **The workflow compiler** alone resolves each referenced operation contract by its unversioned
  ID, validates its closed parameters and typed transitions, proves the effective graph and
  capability set are permitted by the selected workflow policy, and produces an immutable
  executable graph.
- **The workflow registry** owns the unique `WorkflowId -> CompiledWorkflowGraph` mapping.
- **The generic workflow-engine orchestrator** follows the selected graph's typed transitions
  through runner-owned child bindings ([§14.0](14-orchestration.md#140-workflowengineorchestrator));
  the runner remains the sole node invocation and delta-application owner.

- A project definition describes graph topology only with registered generic operation
  contracts.
- It explicitly selects each operation, its definition-safe parameters and workflow-owned
  resources, and every outcome transition.
- It cannot supply executable code, select a concrete adapter, provide an operational raw path
  or command, add a capability, bypass runner delta validation, or weaken a referenced
  operation's gate.
- The initial `specify`, `plan`, `tasks`, and `implement` definitions use registered contracts
  whose predecessor gates preserve their required feature order; that order is not a global
  restriction on unrelated workflows.
- No workflow name activates additional engine-owned domain behavior.
