# 10. Development-environment presets

Part of the [proposed design](../design.md#10-development-environment-presets), as amended by the
[accepted ADRs](../design.md#32-accepted-and-deferred-implementation-choices).

- The runtime preset root is exactly `<projectRoot>/<paths.toolchainPreset>`, resolved directly
  from the root `.sddtoolkit.json`.
- It is the sole validated package registry from which the exact
  `<paths.principles>/toolchain.yaml` project layer may inherit.
- [§10.9](#109-design-presets) owns the status of `design/toolchainPresets/`, the presets E2E
  cases inherit; runtime bootstrap never loads them from there.
- The `prepare-toolchain` stage inventories the configured root completely and rejects the whole
  registry for any entry outside [F0003 §3.1](../features/F0003-Toolchain.md#31-package-layout-and-limits)'s
  layout; it ignores no entry. Selection resolves only exact preset ID/version references after
  every candidate validates. No filename alone creates preset identity.
- Proposed (not built): a YAML/JSON candidate that is not a closed preset produces a stable
  inventory diagnostic; platform metadata is ignored only through a locked engine rule. The
  implemented contract instead rejects the whole registry
  ([F0003 §3.1](../features/F0003-Toolchain.md#31-package-layout-and-limits)).

**Current authoring boundary:** [F0003 §3](../features/F0003-Toolchain.md#3-closed-loading-and-publication-contract) documents the implemented closed package/project shapes: a preset declares its stack's naming rules, file kinds, placements and commands, the first form of §10.3–§10.4, and the engine's policies name only its own files.
The richer policy concepts below are proposed design, not additional currently accepted YAML fields.
[ADR 0051](../decisions/0051-stack-agnostic-engine.md) rules that, once built, they too live in the preset documents as closed data, and the engine holds no stack's rules.
It supersedes every clause below that has the engine register or name a stack's own reader, adapter, extractor, check, build model or tool (§10.2, §10.4, §10.5, §10.7, §10.8);
in their place the engine reaches a stack only through the data and commands the toolchain declares, in one shape for every stack, package management included (the stages that read them are not built).

The contract can compose presets (§10.1), but the design presets do not: each stack is one preset, managed on its own (§10.9).

### 10.1 Preset identity and composition

[View the Preset identity and composition sample](../code.md#preset-identity-and-composition).

- [F0003 §3.2–§3.3](../features/F0003-Toolchain.md#32-exact-schemas) owns the preset and project
  YAML 1.2 contracts (documented by
  [toolchain-preset-v4.schema.json](../schemas/toolchain-preset-v4.schema.json) and
  [project-toolchain-v2.schema.json](../schemas/project-toolchain-v2.schema.json), which runtime
  code does not load): exact `MAJOR.MINOR.PATCH` package references with no range or implicit
  `latest`, the closed `layer` enum, and an acyclic closure holding each identity once with no
  conflicting versions.
- Project-specific inheritance and overrides belong only to the separately typed project
  toolchain layer and are not a package kind.
- Layer-order constraints and every field's merge operator are schema-defined, so list position
  cannot silently change policy meaning.

- Preset-registry validation is independent of project selection: it proves the installed
  package/asset registry and every package-declared reference are internally closed without
  consulting environments or `toolchain.yaml`.
- Project-layer schema, inheritance, and operand validation then prove only exact direct
  bindings and typed override declarations.
- The engine must first compile those declarations with the ordered preset closure into a merged
  candidate and only then validate the effective merged result against compiler-locked safety
  policy.
- No environment policy, path pattern, command, capability, or effect consumer may receive the
  candidate before that post-composition safety gate succeeds.

- Complete-registry validation is deliberate in v1.
- The configured preset root is one installed authority registry, so a malformed or unresolved
  unselected package blocks bootstrap instead of being silently quarantined.
- Partial registries and package-quarantine semantics are outside v1 and require a separate
  versioned design; selection never changes whether the installed registry itself is valid.

### 10.2 Project discovery

A preset must support multiple manifests and project roots rather than the sample's single `package.configFiles.manifest` field. Manifest semantics vary too much for generic keys such as `sourceDirectoriesKey`, `structureType`, and `directoryTransformer` (`design/toolchainPresets/_structure.yaml:11-16`). Use registered, non-executable adapters:

- `npm-package-json`
- `npm-workspaces`
- `maven-pom`
- `gradle-project`
- `msbuild-project`
- `dotnet-solution`

[View the Project discovery policy sample](../code.md#project-discovery-policy).

- Each discovered project receives a `projectId`, canonical root, manifest adapter, language
  set, and compiled file-kind policies.
- Every v1 `ProjectPathCandidate` must name one engine-supplied `projectId`; omission is a
  schema error.
- The engine then proves that the path is contained by that project's environment/root and is
  not claimed by an equal-specificity conflicting owner.
- Equal ownership matches are a blocking `PRESET_SELECTION_AMBIGUOUS` diagnostic, not an LLM
  choice.

For a monorepo, environment resolution uses the longest matching configured root. An equal-length match is invalid configuration. A cross-environment task declares separate paths/operations for each environment.

### 10.3 File-kind policies

The sample has general source patterns and physical policies only for config and style (`design/toolchainPresets/_structure.yaml:31-40,86-96`). Filename validation needs an extensible role-aware map:

[View the File-kind policies sample](../code.md#file-kind-policies).

At minimum, the schema must support these kinds where relevant:

- source module;
- component/view/screen;
- hook/helper;
- state/schema/type;
- unit, integration, and end-to-end test;
- style;
- asset/resource;
- config;
- project/solution manifest;
- contract/interface artifact;
- migration;
- documentation;
- generated output.

Every policy-bearing path expression uses the closed `PathPattern` type; bare strings are invalid. Every pattern declares:

- a base domain: workspace, environment, project, source root, or command working directory;
- `patternType`: `glob`, `regex`, or exact;
- `target`: basename or path relative to the declared base;
- case sensitivity.

Every pattern matches its complete declared target; partial matching is not configurable. Planning-intent and runtime-capability applicability belongs to the containing file-kind, discovery, command-effect, generated, or forbidden rule and cannot be overridden by an individual pattern.

- Exact, regex and glob matching follow the versioned `path-pattern/v1` grammar in
  [§10.8](#108-normative-matching-and-platform-semantics); adapters may not substitute
  host-library glob semantics.
- A terminal `/**` matches the named directory itself plus every descendant, so `dist/**`,
  `coverage/**`, and `.cache/**` explicitly match their root directory as well as their
  contents.

- `base: source_root` is a post-discovery compiled form and requires an exact `sourceRootId`
  from the discovered project registry; it forbids an implicit nearest root.
- A reusable raw preset instead declares `SourceRootPathPatternTemplate {templateRuleId,
  sourceRootSelectorId, ...}` where the selector is a closed semantic role, not a path.
- Preset merge retains these templates.
- After manifests/projects identify roots, dedicated actions resolve every selector, materialize
  one bound pattern per matched root, and build/validate the final environment policy; a
  missing, ambiguous-for-singleton, extra, or unresolved binding blocks bootstrap.
- The bound instance rule identity is the tuple `(templateRuleId, sourceRootId)`, rendered
  unambiguously for diagnostics, so generic Java/Maven/Gradle/.NET presets never predict
  repository-specific IDs.

- All non-source-root bases forbid `sourceRootId`.
- `base: command_cwd` is valid only while compiling a particular command descriptor and resolves
  from that descriptor's separately validated owning-project `cwd` evidence; it is never
  ambient.
- Workspace/environment/project bases likewise resolve from explicit compiled identities.
- Before matching, the base-binding validator resolves exactly one contained root; a
  missing/stale/ambiguous module root or absent command binding is an environment diagnostic.
- Java package-directory, Maven/Gradle resource/test placement, and MSBuild project-relative
  rules consume that resolved root ID, and `PathGuidance` preserves it inside each applicable
  pattern.

- After project discovery and source-root binding, the engine compiles a finite
  `PathIntentOptionRegistry`.
- Each preset-declared option rule has a stable `optionRuleId`; its compiled model-visible
  `pathIntentOptionId` is the typed tuple of that rule ID, exact project ID, and any bound
  source-root IDs, never an array ordinal, display label, or content hash.
- Each option binds that ID to an exact environment, file kind, semantic role, applicable
  template IDs, and capability ceiling.
- A planning model selects the option ID; it cannot independently combine a permissive file kind
  with an unrelated semantic role or template.
- The validator also proves that every requested capability is a subset of the selected option's
  ceiling.

- Every path template names a compiler-owned, versioned `nameTransformId`.
- The transform consumes one engine-registered semantic name source and normatively defines its
  tokenization, normalization, case conversion, prefix/suffix handling, extension handling,
  invalid/empty result behavior, and fixed test vectors.
- It may not delegate those choices to a host-library default.
- Unknown transforms reject preset compilation.
- Exact fixed basenames such as `Dockerfile` are template literals and do not pass through a
  semantic transform.

- Candidate enumeration is complete and deterministic for one validated intent: templates are
  ordered by stable template ID, candidate paths are normalized and ordered by Unicode-scalar
  repository-relative path, duplicates are removed by canonical path equality, and only fully
  path-valid absent targets receive `pathCandidateId`s.
- The compiler-owned candidate-count ceiling is applied before any candidate registry is
  exposed.
- A missing/invalid template or unresolved root is an environment diagnostic; zero valid
  candidates for an otherwise valid semantic intent produces `PATH_CANDIDATE_UNAVAILABLE` owned
  by planning; exceeding the ceiling produces `PATH_CANDIDATE_LIMIT_EXCEEDED` and blocks the
  unit.
- Neither outcome enables raw fallback or invents a collision suffix.

- Every `PathPattern` carries an explicit stable `ruleId`, unique across the compiled
  environment policy.
- Each nonempty file-kind extension set likewise declares its own globally unique
  `extensionRuleId`; it is not synthesized from the kind name.
- IDs are versioned preset data, not derived from array position, display text, or a content
  hash; diagnostics, initial guidance, and repair authorization all cite the same ID and typed
  value.
- For a containing `{includes[], excludes[]}` set, empty `includes` means include by default,
  otherwise any include match is sufficient; any exclude match rejects and always wins.
- The final result is `(includes.empty || anyIncludeMatch) && !anyExcludeMatch`.
- Individual match actions emit rule evidence, and a set-level action alone emits the
  authorization result—an orchestrator never computes these booleans.

- The containing file-kind rule declares `namingEnforcement` for supported `create` and `update`
  intents.
- `strict` applies all basename and compound-extension rules.
- `existing_compatible`, normally used for legacy `update`, requires containment, existence,
  compatible kind, allowed extension, and unchanged canonical path but does not reapply
  create-only basename conventions.
- `read` and `delete` never consult this map: they always require an already registered,
  unchanged canonical path with compatible kind/extension; delete additionally requires its
  independent capability and global gate.
- The project `toolchain.yaml` layer may set update to `strict` for an explicit migration
  policy.
- There is no validator guess based on whether a filename looks old.

### 10.4 Structured commands

Raw command strings in `_structure.yaml` are shell-dependent and unsafe to template (`design/toolchainPresets/_structure.yaml:20-30,46-48,60-62,73-75,99-100`). Commands must be structured, capability-based values:

[View the Structured commands sample](../code.md#structured-commands).

Rules:

- commands execute without a shell;
- every placeholder is declared, typed, and provided by the engine;
- values are individual argv elements and are never string-interpolated into a shell command;
- working directory must be within the owning project;
- executable resolution follows an engine allowlist;
- time, output, environment, filesystem, and network limits are explicit;
- mutability is declared as `readOnly`, `workspaceWrite`, or `dependencyMutation`;
- every mutating command declares `effects.authorizedWrites` and disposable `effects.ephemeralWrites`; both are compiled path policies, not free-form model values;
- command write policies are ceilings: the persistent promotable set is exactly the task-approved write-file IDs whose resolved paths also match the command's authorized-write policy, never the union of those sets; each entry also carries engine-derived allowed delta kinds (`create`, `modify`, `delete`) from file capabilities and global policy, with delete separately gated;
- persistent and ephemeral effect languages must be disjoint. Preset compilation proves their intersection empty after compiling exact/glob/RE2 rules; an unprovable or nonempty intersection rejects the command. Runtime also rejects any delta that matches both classes—there is no precedence rule;
- ephemeral effect rules may target only preset-declared generated/cache/private-temp roots and may never overlap source, manifest/lockfile, VCS, engine, workflow, principles, toolchain-preset, or reference roots;
- a command delta has only three valid variants: persistent regular-file, ephemeral regular-file, or ephemeral structural-directory. A structural-directory create/delete must match an ephemeral rule (including its explicitly matched root), be contained below a validated ephemeral root, and is always disposable. It can never carry a `fileId`, satisfy a planned file operation, or enter promotion. Symlinks, hard-link aliases, devices, sockets, FIFOs, directory changes in the persistent class, and all other node types are rejected;
- the entire command process tree runs inside a required OS/container sandbox whose filesystem and network boundaries are enforceable by the adapter; child scripts cannot escape by spawning a shell or another executable;
- package-add commands distinguish package name, version, project, and dependency scope;
- validation commands cannot alias an install/add operation;
- the engine verifies that an npm script, Maven goal, Gradle task, or .NET target is available before exposing the command ID to the LLM;
- an unsupported capability is disabled with a reason rather than populated with a fake command.

The LLM may select from allowed command IDs supplied in context. It never returns executable text.

Bootstrap wires each descriptor through `ValidateCommandWorkingDirectoryAction`, `ResolveCommandExecutableAction`, `ValidateCommandPlaceholderContractAction`, `ValidateCommandMutabilityAliasAction`, persistent/ephemeral pattern compilation, effect-disjointness and ephemeral-root validation, sandbox and in-flight quota-capability validation, and only then `ProbeCommandCapabilityAction`. `AssembleCommandRegistryAction` requires every one of those evidence keys for a descriptor; a capability probe alone cannot expose a command.

### 10.5 AST and parser policy

The sample's extension-to-string AST maps do not identify parser versions, query captures, resolution rules, or missing-resource behavior (`design/toolchainPresets/_structure.yaml:102-106`). Use explicit parser descriptors:

[View the AST and parser policy sample](../code.md#ast-and-parser-policy).

- Preset loading verifies parser availability, grammar compatibility, query-resource
  containment, query compilation, and required captures.
- Every file kind that permits model `create`, `patch`, or `replace` also declares
  `contentReferencePolicy`: registered import/resource/link/path-literal extractors, a resolver,
  and a conservative fallback scanner for every body range the structured extractors do not
  claim.
- Bootstrap disables those write capabilities unless coverage is complete.
- After each proposed operation is applied in its savepoint, the engine extracts and resolves
  typed references, scans all remaining text ranges, and rejects unresolved path-like tokens.
- This includes Markdown, documentation, templates, stylesheets, configuration, and other
  non-AST formats; copy operations remain governed by their immutable-source policy.
- If a parser, query, resolver, or fallback scanner is unavailable, the preset fails at
  bootstrap; the LLM is not asked to compensate.

### 10.6 Generated and forbidden paths

Every compiled environment policy includes immutable deny rules for source-control and engine internals, and the deny rules its presets declare for their stack's dependency caches, build output and generated source; the engine names no stack's directories (ADR 0051):

[View the Generated and forbidden paths sample](../code.md#generated-and-forbidden-paths).

- A generated path can be a read-only input only when repository discovery and the preset
  produce an engine-issued `generated_existing` file ID.
- It is never accepted from a model path string.
- Regeneration requires a specific task, a preset-declared generator command, and declared
  ephemeral/generated effect policy; those command bytes are diff-gated and are not hand-edited
  or promoted as arbitrary model source.
- Hand-editing compiled output is rejected.

### 10.7 Environment-specific expectations

#### React

- Declare JavaScript or TypeScript, Node, React, and the build and test tools in the stack's one preset (§10.9).
- Represent components, hooks, state, styles, assets, and tests as distinct file kinds.
- Typical PascalCase `.tsx`, `useXxx.ts[x]`, and colocated `*.test.tsx` conventions are defaults only when the selected project preset declares them; React itself does not mandate them.
- Validate JSX/TSX syntax, aliases, import resolution, package declarations, and configured test placement.
- Exclude build/cache paths such as `dist`, `.next`, and coverage output according to the build and test tools the preset declares.

#### Node

- Declare JavaScript or TypeScript, ESM or CommonJS, and the package manager and test runner in the stack's one preset (§10.9).
- Detect `package.json`, its `type`, TypeScript configuration, scripts, and lockfiles.
- Do not require compilation for runtime JavaScript.
- Permit `.js`, `.mjs`, `.cjs`, or `.ts` only when the resolved variant allows them.
- Multiple unresolved lockfiles are a configuration ambiguity, not a model decision.

#### Java

- Declare Java/JVM and Maven or Gradle in the stack's one preset (§10.9).
- Discover modules from `pom.xml`, `settings.gradle*`, and `build.gradle*`.
- Model `src/main/java`, `src/test/java`, and resource roots per module.
- Deterministically require a public top-level type to match its `.java` basename and its package declaration to match the source-root-relative directory when the preset enables those rules.
- Provide project-configurable `*Test.java`/`*Tests.java` policies.
- Treat `target/`, `build/`, and generated sources as non-writable by default.

#### .NET

- Declare C#/.NET and MSBuild/dotnet in the stack's one preset (§10.9).
- Discover `.sln`, `.slnx`, `.csproj`, central package files, and project references.
- Associate every proposed source or test file with exactly one project.
- Provide typed `dotnet build`, `dotnet test`, and `dotnet add <project> package <package>` command definitions.
- Treat PascalCase and `*Tests.cs` as project policies, not universal language laws.
- Exclude `bin/` and `obj/`.
- Validate project ownership, references, and namespace/folder conventions when configured.

### 10.8 Normative matching and platform semantics

Preset compilation uses one portable matching contract:

- Persistent and policy paths are NFC-normalized, repository-relative POSIX paths with `/` separators. Matching is performed on Unicode scalar values after normalization.
- `exact` means full target equality. `regex` uses the RE2-compatible grammar, is implicitly anchored to the entire declared target, and must declare case sensitivity. Unsupported constructs fail preset compilation.
- `glob` uses `/` as the only separator: `*` matches zero or more non-`/` characters, `?` one non-`/` character, `[...]` one class character, and a complete segment `**` zero or more path segments. Brace expansion, extglobs, escaping by platform shell, and partial substring matching are not supported.
- Each path proposal explicitly declares a kind, and validators apply that kind's rules. Overlap with another kind is therefore not ambiguity. When the engine must infer a kind for an existing repository file, the highest unique `inferencePriority` wins; equal-priority matching kinds fail preset compilation for the relevant root/operation domain.
- File-kind policies explicitly declare planning intents (`read`, `create`, `update`, `delete`) and the narrower runtime capabilities (`read`, `create`, `patch`, `replace`, `copy_destination`, `delete`). Read-only repository context uses `read`; a write capability is never inferred from read permission. `update` does not imply whole-file `replace`, and `create`/`update` do not imply copy-destination permission.
- The environment declares target filesystems. The compiled cross-platform policy rejects Windows reserved device basenames, disallowed characters, trailing dots/spaces, and target-specific segment/path length violations when Windows is a target. It also checks normalization and case-fold collisions for every configured target, even when the engine host is more permissive.
- Maven and Gradle adapters evaluate effective module source/resource/test/generated-source sets through registered build-model adapters; directory-name heuristics alone are insufficient. MSBuild adapters evaluate SDK defaults plus explicit `Compile`, `Content`, `None`, `EmbeddedResource`, `Remove`, `Include`, and project-reference ownership rules. An unevaluable dynamic build model blocks path authorization or requires an explicit project `toolchain.yaml` rule.

- Plan-time validation is lexical and repository-structural.
- Content-dependent rules such as Java public-type/basename, Java package/directory, or
  configured namespace/declaration checks run only when source bytes or an explicit typed
  declaration proposal is available, and are mandatory again against the parsed generated source
  during implementation.
- The engine never claims to prove a content-dependent rule from a filename alone.

### 10.9 Design presets

- `design/toolchainPresets/` holds the toolchain presets, and every E2E case inherits the ones
  it uses ([e2e.md](../harness/e2e.md#case-toolchain-presets)). Runtime bootstrap never loads
  that folder and has no packaged-preset fallback: the engine reads presets only beneath a
  project's `paths.toolchainPreset` ([§9](09-configuration.md):138).
- A preset there is installable only once it passes the current closed contract (F0003 §3).
  Each file still in the earlier `_structure.yaml` shape is rewritten in that contract before a
  case inherits it; the table below records what each remaining rewrite must settle. A case
  installs a file under the `<package-id>.toolchain-preset.yaml` name its preset root requires.
- Each stack is one preset, managed on its own (user, 5 December 2026: "merge into
  node-vitest.yaml, each stack will be managed independently"). *(Derived:)* it declares its
  language, runtime, package manager and test runner together and extends no other design
  preset, and a rule two stacks share is written in each. The rule binds the design presets: a
  case's own preset that extends the ones it inherits, e2e.md's special case, stands.
- In the current contract: `node-vitest.yaml`.
- `_structure.yaml` is a useful checklist of framework identity, package, build, test, path,
  quality and AST concerns. It is a seed, not a v1 schema: requiredness exists only in comments,
  every `<!-- IMPLEMENT -->` marker is a valid YAML string, and it defines no unknown-field,
  duplicate-key, conditional, supported-version or per-field merge policy; `version: "1.0"`
  carries no package identity, exact version, layer, project-binding, dependency or override
  contract; it nests language under build; and §10.2–§10.5 record its discovery, path, command
  and AST gaps.
- The presets in the earlier shape are inconsistent with one another, not a union to accept.
  They add undeclared `protection`, `test.runner` and
  `build.language.name`, alternate grammar values between scalars and untagged objects, use
  brace globs outside the §10.8 grammar, contain shell redirection, glob expansion, nested
  quoting and unproven `npx` behaviour, declare E2E locations without commands, and include
  package-add commands that do not prove manifest mutation.
- A preset and the project `toolchain.yaml` layer must pass their respective closed, versioned
  contracts; unresolved placeholders and missing mandatory values are rejected in both
  mechanical lanes. This placeholder rule does **not** apply to semantic Markdown principle
  bodies.
- A preset in the earlier shape lacks the current `schema`, `package`, `layer`, `extends`,
  `naming`, `files`, `placements` and `commands` fields; the richer `apiVersion`/`metadata`
  illustration in sample 15 is also proposed policy notation, not an alternative accepted YAML
  shape. Installed beneath a project's registry, it fails the closed contract like any other
  document (`InvalidToolchain`,
  [13.1](actions/13-01-bootstrap-configuration.md#preparetoolchainaction-prepare-toolchain)); the engine never
  upgrades it and has no migration reader, conversion, aliasing or fallback.
- Proposed (not built): bootstrap rejects these earlier shapes with the distinct
  `PRESET_LEGACY_SCHEMA_UNSUPPORTED`. The implemented contract instead reports
  `InvalidToolchain` ([13.1](actions/13-01-bootstrap-configuration.md#preparetoolchainaction-prepare-toolchain)).

What each earlier-shape preset's rewrite must settle:

| Preset | Useful seed layers | Findings for the rewrite |
| --- | --- | --- |
| `react-vite.yaml` | JavaScript/TypeScript language + Node runtime/package manager + React framework + Vite build + Vitest test | Replace `npx`/raw commands and redirects; define package-manager ownership, exact parser/query packages, brace-glob semantics, effects, E2E command availability, and role-specific filenames. |
| `vue-vite.yaml` | Vue framework + JavaScript/TypeScript language + Node/npm + Vite build + Vitest test | Replace `npx`/raw commands and redirects; fully identify the Vue SFC parser and import-query coverage; define effects, package-manager ownership, E2E command availability, and role-specific filenames. |
| `node-jest.yaml` | JavaScript/TypeScript + Node + npm + Jest | Replace raw `npx`, placeholders, redirects, and detached `flags`; type lockfile ownership, scripts, command effects, parser/query versions, and content-reference coverage. |
| `node-pnpm-jest.yaml` | JavaScript/TypeScript + Node + pnpm + Jest | Same as Node/Jest; retain exclusive pnpm command/lockfile ownership and validate every command capability explicitly. |
| `node-express.yaml` | Express framework identity overlay | An overlay extends another preset, so it becomes a whole stack of its own (above), declared with the Express framework; which Node stack it builds on is decided before the rewrite. Migrate the legacy `framework` marker to an exact framework identity and dependency detector. |
| `java-maven.yaml` | Java/JVM + Maven | Keep dependency addition explicitly unsupported until a manifest mutation adapter is selected; replace redirects/raw Maven text, fully identify the Java parser, and validate integration-goal semantics and module roots. |
| `java-gradle.yaml` | Java/JVM + Gradle | Keep dependency addition explicitly unsupported until a manifest mutation adapter is selected; type wrapper execution/tasks/effects and fully identify Java parser/source-root coverage. |
| `dotnet.yaml` | C# + .NET + MSBuild/dotnet test | Resolve each `*.csproj` to a project adapter rather than a raw manifest glob; type project-scoped package addition and dependency scope; replace redirects; declare missing E2E command as disabled; fully identify the C# parser. |
| `python-poetry.yaml` | Python + Poetry + pytest | Replace shell glob compilation and redirects; type Poetry-environment commands, manifest/lock mutation, scopes, executable capabilities, parser identity, and generated/cache roots. |
| `python-pytest.yaml` | Python + pip/requirements + pytest | `pip install` does not by itself update `requirements.txt`; migration must select a manifest mutation adapter or disable add/addDev. Replace shell glob/redirection and type every command/effect. |
| `php.yaml` | PHP + Composer + PHPUnit | Replace redirects/raw commands; type Composer plugin/script/network policy, manifest/lock effects, installed tool capabilities, and PHP parser identity. |
| `wordpress.yaml` | PHP/Composer base + WordPress framework + CSS | Replace the example `wp-content/` source root with discovered roots/file kinds; account separately for PHP/CSS parsers and vendor outputs; type lint arguments. |
