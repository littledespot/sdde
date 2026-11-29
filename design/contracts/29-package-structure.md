# 29. Suggested package/module structure

Part of the [proposed design](../design.md#29-suggested-packagemodule-structure), as amended by the
[accepted ADRs](../design.md#32-accepted-and-deferred-implementation-choices).

The logical dependency boundaries map to this Zig source/build layout:

[View the Suggested package structure sample](../code.md#suggested-package-structure).

`src/architecture_test.zig` enforces these import boundaries:

- `src/domain/` and `src/ports/` import nothing from `actions/`, `application/` or
  `adapters/`.
- `src/actions/` imports only `std`, `builtin`, domain and port modules; each file declares
  exactly one `Action` and one `contract`, an ADR 0031 stage action included.
- No `src/application/` module imports an adapter or uses `std.Io`. Orchestrators and
  coordinators (`*_orchestrator.zig`, `*_coordinator.zig`) also import no action or port
  module. [ADR 0032](../decisions/0032-engine-routines.md) engine routines
  (`*_routine.zig`) import only domain and port modules.

- The composition root (`src/composition/`) is the only location that constructs concrete
  adapters and routine ports and binds registered operation implementations; it runs the one
  fixed, nonselectable engine-startup routine.
- The CLI and in-process harness share `composition/root.zig.Runtime`, which owns
  production adapter bindings, bootstrap and provider lifetimes. Each invocation
  borrows that owner and is released before it.
- Fixture checks, trace storage, publication inspection and rubric evaluation stay
  in the harness; execution still follows runner-owned child bindings.
- The [ADR 0019](../decisions/0019-single-request-debugger.md) request debugger is a native
  diagnostic entry point, not a workflow operation or registry entry. Its browser UI lives
  in `src/debugger/`, its domain, port and application modules in the ordinary layers, its
  HTTP server, record store and replay transport in `src/adapters/`, and its assembly in
  `composition/request_debugger.zig`. The executable embeds its browser UI, so debugger
  startup needs no source tree, and it adds no production dependency.

- Zig unit tests may remain beside the owning declarations.
- Cross-module integration and failpoint scenarios, build-graph checks, packaged-executable
  smoke tests and end-to-end tests live under the top-level test tree shown in the sample.
- Runtime workflow definitions, toolchain presets, the project `toolchain.yaml` layer, and
  semantic principles load only from their validated configured roots; the initial SDD workflows
  do not load templates, and the executable never falls back to design examples or the source
  tree.
