# F0100 — SpecWorkflow

**Status:** Proposed feature design

**Amended by:** [ADR 0011](../decisions/0011-provider-owned-request-limits.md) (one
configured token budget covers all model work);
[ADR 0015](../decisions/0015-specification-principle-review.md) (principle capture and
shared question preparation; Spec runs no principle assessment);
[ADR 0016](../decisions/0016-configured-json-response-composition.md) (prompt-free native
assembly of configured extraction and reconciliation response parts; packet purpose text
is a workflow resource); [ADR 0020](../decisions/0020-derived-exact-reference-lineage.md),
[ADR 0022](../decisions/0022-native-reference-phase-handoffs.md) and
[ADR 0024](../decisions/0024-native-exact-token-authority.md) (exact lineage,
reconciliation phases and token authority);
[ADR 0023](../decisions/0023-advisory-post-generation-review.md) (source review runs only
before generation); [ADR 0030](../decisions/0030-engine-owned-model-request.md) (the
engine-owned `request-model` step); [ADR 0033](../decisions/0033-generic-repair-operations.md)
(four generic repair operations);
[ADR 0047](../decisions/0047-engine-composed-primary-story.md) (the engine composes the
primary story); and ADRs [0013](../decisions/0013-workflow-input-reuse.md),
[0017](../decisions/0017-incomplete-specification-publication.md),
[0025](../decisions/0025-clarification-answer-authentication.md),
[0036](../decisions/0036-source-quoted-claims.md),
[0038](../decisions/0038-record-claims-and-scenario-coverage.md),
[0039](../decisions/0039-configured-temperatures-and-runaway-resend.md),
[0043](../decisions/0043-model-facing-exact-text-names.md),
[0046](../decisions/0046-complete-dispositions-at-admission.md) and
[0048](../decisions/0048-engine-derived-specification-title.md). The
[§32 index](../design.md#32-accepted-and-deferred-implementation-choices) lists every
decision; [Implementation status](#implementation-status) records what is built.

**Transport:** `spec.workflow.yaml` uses F0005's generic YAML 1.2
workflow-definition boundary; F0100 adds no reader or Specify-specific media
rule.

**Classification:** Initial SDD workflow definition

**Scope:** SDDE engine development. This feature defines declarative topology
and the business-facing `spec.md` projection. It defines no executable code or
model capability.

**Governing authority:** [Engine design](../design.md), especially Sections 1,
3-7, 12-14, 17, and 21-25; accepted [ADR
0003](../decisions/0003-generic-workflow-engine.md); accepted [ADR 0005 —
workflow-defined operations](../decisions/0005-workflow-defined-operations.md);
and the closed
workflow-definition field and graph shape in [F0005](F0005-WorkflowDefinitionRegistryService.md).
F0005 owns YAML discovery, decoding, schema validation, and compilation.

---

## 1. Responsibility

- `spec.workflow.yaml` is one ordinary definition beneath `paths.workflows`.
- It declares the `specify` workflow's identity and graph topology using registered
  `PipelineNode` contracts.
- The generic workflow engine selects it by validated content-derived `WorkflowId` and
  follows its compiled typed transitions through runner-owned bindings; it contains no
  `specify` name branch.

- YAML-selected registered operations in the selected graph build and validate
  `SpecificationIR`, render and reparse `spec.md`, render `reference-context.md`, and
  publish the complete validated workflow output under Design §25.
- The generic workflow engine performs none of that Specify-specific work.
- The YAML explicitly selects every operation, model slot, prompt/schema resource, and
  outcome transition.
- It contains no raw operational output path, command, adapter, capability, or
  executable payload.

## 2. Closed YAML shape

The definition uses [F0005's closed root, step and subgraph contracts](F0005-WorkflowDefinitionRegistryService.md#32-root-shape)
(§§3.2–3.4: root fields, `use`/`call`, `with` scalars, outcome keys and terminals, and `more`
targeting another step). Its content-owned `id` is `spec-generation` in the supplied
implementation; the complete initial-suite proposal names it `specify`.

- [F0005 §7](F0005-WorkflowDefinitionRegistryService.md#compilation-checks) owns the
  compiler's graph rejections, and
  [§6.3](../contracts/06-pipeline-nodes.md#63-reordering-and-composition-rules) owns the
  finite guard every retry or repair cycle needs.

## 3. Structural outline

The [supplied workflow](../workflows/spec.workflow.yaml) is the executable source
for operation IDs, resources, nested subgraphs and outcome mappings. It composes
toolchain/input preparation, principle and packet-guidance capture, reference
ingestion, feature-log activation, reference extraction and reconciliation,
pre-generation source review, generation, repair, clarification and registered
publication.

Sections 3.1–3.13 describe those boundaries; [§4](#4-required-logical-coverage)
retains the complete proposed scope.

### 3.1 Explicit feature directory and reference preflight

[§17.1](../contracts/17-specify.md#171-inputs) owns the CLI and API inputs, the
[ADR 0010](../decisions/0010-explicit-feature-directory.md) feature-directory identity and the
reference-selector policy, and [§17.2](../contracts/17-specify.md#172-deterministic-preflight)
owns preflight. The registered invocation is `specify-invocation`
([13.2](../contracts/actions/13-02-invocation-stage-gates.md#specify_invocation_runnerinvocation-specify-invocation)).

The [ADR 0031](../decisions/0031-stage-actions.md) stage action `prepare-inputs`
([13.2](../contracts/actions/13-02-invocation-stage-gates.md#prepareinputsaction-prepare-inputs)
owns its internal steps) runs after `prepare-toolchain` and before
`capture-principle-registry`.

- Inspection alone carries `reference-read`; it rechecks root identity, follows no
  symlinks, requires a readable directory, and grants no write capability.
- Reference inspection does not read or reconcile the corpus.

The feature steps reuse shared path policy and the runner/value envelope. Feature inspection carries only `feature-read`;
`core.directory-read@1` permits feature/reference inspection. Absent targets are
accepted without creation; archive targets, aliases and symlinks reject.

Specify follows [ADR 0009](../decisions/0009-atomic-workflow-execution.md): each
execution starts at `start`, with no transaction/checkpoint/recovery prerequisite.
Reruns replace outputs and protect user-closed forms under
[§23.2](../contracts/23-rendering.md#232-workflow-reruns-and-protected-clarification-files)
(§5.5).

### 3.2 Read-only artifact and clarification inputs

The shared artifact-path owner resolves the selected feature's registered paths under
[§24.1](../contracts/24-workflow-state.md#241-workflow-state); a derived path grants no write
permission.

The `prepare-inputs` stage resolves the paths and captures and validates the clarification
inputs. Its binding carries `feature-input-read`; `core.feature-input-read@1` explicitly
permits that capability alongside feature/reference inspection; the inspection-only
`core.directory-read@1` does not. The `prepare-actor-evidence` stage, which runs after feature logging
activates, captures and validates the actor-evidence registry the same way
([ADR 0025](../decisions/0025-clarification-answer-authentication.md)). The executable test definition is
[`reference-preflight.workflow.yaml`](../../src/test_fixtures/reference-preflight.workflow.yaml),
not the complete Specify workflow.

- The single native persisted schema is
  [`clarification_inputs.State`](../../src/domain/clarification_inputs.zig): strict JSON
  tagged `clarification-state/v4`, bound to the selected feature, with registry/record
  revisions, stage ID counters, stable source-derived subjects, authority bindings, bounded answer
  schemas and recorded responses, each of which joins an entry of the actor-evidence registry.
- Reference authority uses the real reference state identity; other authorities use the
  shared canonical kind/ordinal/revision contract.
- A response owns its original form bytes and revision binding.
- No second persisted byte copy or compatibility reader exists.
- The [canonical form renderer](../../src/domain/clarification_form.zig) owns all
  Markdown except `requestedStatus` and the answer region.

- Clarification capture reads only this state file and the registered `SNN.md`, `PNN.md`
  and `TNN.md` forms: at most 297 forms of 16 KiB each and 8 MiB of state. The
  actor-evidence registry is a separate capture of one file of at most 2 MiB.
- Clarification capture does not create directories or read generated views, unrelated
  features or `workflow.json` (which `captureState` reads, §3.12).
- Missing state with no forms represents fresh inputs.
- A regular file in `clarify/` whose name is not form-shaped is not read and does not fail the
  run ([§23.2](../contracts/23-rendering.md)).
- A form that verifiably holds no submission does not fail the run, whether or not it matches
  the registry and whether or not a registry exists
  ([§23.2](../contracts/23-rendering.md)). Any other orphan, malformed, unknown, stale, changed
  or missing protected form fails without modifying anything, and a record without its form
  fails.
- Recorded closures use their original revision binding and must match the response's
  exact saved bytes.

The result distinguishes new submissions from recorded responses and retains
closed bytes unchanged. Structural validation is not actor authentication or
current-authority/applicability validation. §3.12 implements refresh, rendering and
write-time protection; no stage completion is inferred.

Accepting submitted answers requires the trusted authentication mechanism that
[ADR 0025](../decisions/0025-clarification-answer-authentication.md) selects: the
operating-system account that runs the engine, with the run that reads valid closed
forms as the act of acceptance. Merely editing a form or loading an actor/evidence ID is
not authentication. User-close file protection applies even when acceptance is blocked.

### 3.3 Read-only Markdown ingestion

The physical source boundary is the first five steps of the `prepare-reference-evidence`
stage action ([13.3](../contracts/actions/13-03-references.md#preparereferenceevidenceaction-prepare-reference-evidence)
owns the steps and their order; none is registered or placed in YAML).
[§16.1](../contracts/16-reference-ingestion.md#161-reader-contract) owns entry accounting, the
built `markdown_source_v1` reader and its limits.

### 3.4 Citable reference inputs

The evidence stage's last three steps, `assignIdentities`, `buildChunks` and
`validateChunks` ([13.3](../contracts/actions/13-03-references.md#preparereferenceevidenceaction-prepare-reference-evidence)
steps 6–8), extend that boundary; [§16.2](../contracts/16-reference-ingestion.md#162-stable-ordering-and-provenance)
owns the ordering, execution-local identities and citation joins.

- The [reference identity owner](../../src/domain/reference_identity.zig) supplies the
  same state/chunk types used by model-request owners.
- Only the evidence stage has `reference-identity`, explicitly allowed by the selected
  policy (`core.specification-output@1` for Specify, `core.reference-ingestion@1` for the
  fixture), and only its `assignIdentities` step draws on it.
- There is no persisted ID counter, reservation, hash or journal.
- Chunks reference captured source ranges instead of owning a second body.
- Locations use zero-based byte offsets, one-based Unicode-scalar line/column
  coordinates, exclusive ends and CRLF as one newline.
- [§16.3](../contracts/16-reference-ingestion.md#163-structured-facts-and-exact-tokens) owns
  quotation: models supply no quotation or coordinate, and the engine derives exact bytes from
  the cited range ([ADR 0036](../decisions/0036-source-quoted-claims.md)).

The test fixture [`reference-ingestion.workflow.yaml`](../../src/test_fixtures/reference-ingestion.workflow.yaml)
ends at validated chunk preparation; the Specify YAML composes the same operations.

### 3.5 Extraction-candidate accounting

These operations, together with §3.8's preservation operations, keep extraction
explicit in the selected YAML:

| Operation | Contract |
| --- | --- |
| `parse-reference-extraction-results` | Engine-scoped raw observations → closed parsed candidates. |
| `validate-reference-extraction-text` | Parsed candidates, citable inputs and source-backed literal registry → text-validated candidates whose claim wording is quoted from their cited lines (§3.7, ADR 0036). |
| `validate-reference-claims` | Citable inputs and prepared claims → validated canonical citations; an invalid selection is a failure. Exact-token citations retain §3.4 validation. |
| `assign-reference-claim-identities` | Validated candidates → state-local claim/citation ordinals; no model-selected IDs. |
| `build-reference-extraction-ledger` | Assigned identities → in-memory claims, citations and chunk outcomes; binds preserved tokens to their assigned citation IDs. |
| `validate-reference-extraction-accounting` | Citable inputs, preserved-token assignments and ledger → exact total chunk/claim/citation/token coverage, with explicit `ok` or `blocked`; malformed coverage fails. |

- The current lossless-Markdown candidate body is exactly one JSON object: `{kind:
  claims, claims: [...], token_classifications: [...]}` or `{kind: no_feature_claim,
  reason: ReferenceSemanticText, token_classifications: [...]}`.
- These are shape descriptions, not literal JSON examples.
- [§16.3](../contracts/16-reference-ingestion.md#163-structured-facts-and-exact-tokens) owns
  the claim shape (a `category` and a `citations` set of source-line IDs), citable-line
  admission, the `disagreeing_items` correction, quotation from the cited lines, the
  list-item split and the categories ([ADR 0036](../decisions/0036-source-quoted-claims.md),
  [ADR 0038](../decisions/0038-record-claims-and-scenario-coverage.md)).
- `business` and `scope_guard` claims are quoted as `BusinessText`; other categories as
  `ReferenceSemanticText`.
- Text validation establishes syntax and permitted references, **not accepted meaning or
  requirements**.
- Unknown/duplicate fields, unsupported kinds, forged IDs, missing fields and legacy raw
  strings are rejected.
- Each supplied exact-value candidate needs one classification (§3.8).

- State/chunk scope and `blocked: extraction_failed` are engine observations, never
  model body fields.
- Every supplied chunk needs exactly one claims, positive `no_feature_claim`, or
  engine-blocked result.
- Positive empty requires no model or preserved-token claims; `claims: []` is valid only
  when preservation produces at least one deterministic claim.
- Missing/duplicate/foreign chunks fail; any blocked chunk makes total accounting
  blocked, even when other chunks contain claims.
- `source_blocks_v1` has one chunk per block, so exact chunk coverage also proves block
  coverage.
- Claim/citation IDs start at one in each fresh reference state and follow
  chunk/claim/citation order; response arrival order cannot change them.
- No ID counters or ledgers are persisted.

- These candidates require the later reconciliation and required-authority validation; the
  extraction validator alone does not establish semantic support.
- [§16.3](../contracts/16-reference-ingestion.md#163-structured-facts-and-exact-tokens) lists
  the registered exact-value extractors; §3.11 describes model/resource/gate
  integration.
- Native values own their data and retain only execution-local predecessors; they impose
  no model-call byte ceiling.

### 3.6 Shared naming-policy and path-token grammar

The shared `BusinessText` / `ReferenceSemanticText` and passive-literal
contracts follow Design §7.1. Source discovery uses §11's `SupersetPathTokenGrammar`,
compiled from resolved naming/extension rules, reserved/manifest names and reference
basenames. It does not classify ordinary prose as an operational reference.

The registered operation `compile-naming-policy`
([13.1](../contracts/actions/13-01-bootstrap-configuration.md#compilenamingpolicyaction-compile-naming-policy))
compiles the naming policy, and
the `buildGrammar` step of `prepare-reference-tokens`
([13.3](../contracts/actions/13-03-references.md#preparereferencetokensaction-prepare-reference-tokens))
builds the grammar from it; the passive-literal extraction scans each source block with the
grammar.

- [F0003 §3.5](F0003-Toolchain.md#35-registered-lexical-naming-rules) owns the
  registered rule contract.
- Grammar construction includes every selected rule and captured reference basename,
  with exact toolchain, feature and reference bindings; omitted, altered or stale inputs
  fail.
- The shared lexer detects path/drive/UNC/URI forms, encoded separators/dots and
  policy/reference filename tokens.
- Unicode punctuation separates lexemes while path/URI punctuation stays internal.
- Matches retain end-exclusive byte spans into the owned original text; NFC/case folding
  never changes those offsets.
- No unit allowlist narrows scanning.
- Exact registered/reference names containing spaces or punctuation are also detected in
  full; directory tokens ending in a separator remain path-shaped.

- `ok` means scanning succeeded, **not** that matched text is valid or any path is
  authorized.
- The YAML registry remains generic.
- `core.reference-ingestion@1` permits the existing toolchain read/parser operations so
  selected YAML can compose these prerequisites; unused operations perform no reads.
- Tests compose the existing toolchain and ingestion fixtures, without a required extra
  user workflow, model calls or artifact writes.

- This is the native registered-rule lexical slice, not the full proposed
  environment/repository-bound grammar: RE2 rules and repository discovery remain
  unimplemented.
- Source examples cannot supply missing runtime authority.
- Scanning alone does not validate text or permit specification publication; §3.7 owns
  the implemented text gate.

### 3.7 Typed reference text and source-backed display literals

The `scanLiterals`, `assignLiterals` and `validateLiterals` steps of the
`prepare-reference-tokens` stage
([13.3](../contracts/actions/13-03-references.md#preparereferencetokensaction-prepare-reference-tokens)
steps 2–4) prepare the execution-local literal registry, `reference_passive_literals`.

- Models and workflow data resources cannot register literals.
- The initial registry is an immutable in-memory reference candidate, not a persisted
  `PassiveLiteralRegistryState`; authenticated edits/answers and append-only persisted
  revisions remain outside this read-only increment.

The canonical native JSON text shapes are closed (the model-facing wire is a plain
string or a `{"fragments":[...]}` object, §7.1):

```json
{"segments":[{"literal":{"value":"Display "}},{"passive":{"passive_literal_id":{"ordinal":1}}}]}
```

`BusinessText` uses prose, passive and exact-copy segments under §7.1. Extraction
and reconciliation narrow away exact-copy segments until their evidence authority
exists; preserved-token claims/signals retain their existing separate representation.
`ReferenceSemanticText` uses `nodes` with literal/passive references and additionally permits
`{"source":{"source_id":{"ordinal":1}}}`. Neither permits a project-file
node. A passive node contains only its ID, never model-provided display bytes.

- `validate-reference-extraction-text` normalizes adjacent literal runs to NFC and
  rejects empty/control-invalid text. Punctuation does not infer a reference.
- Passive IDs require an occurrence inside the exact chunk, or that chunk's source
  manifest name; source IDs must identify that same source.
- Unknown, stale and cross-unit references fail.
- Claim text and no-feature-claim reasons share this gate.
- Citation validation and total accounting remain separate responsibilities.

Canonical text has no raw-string form or dual reader. Text validation grants no
file/network access, output write, clarification change or completion transition.

### 3.8 Exact-value preservation

[§16.3](../contracts/16-reference-ingestion.md#163-structured-facts-and-exact-tokens) owns the
registered extractors, candidate form, the classification rules and
[ADR 0024](../decisions/0024-native-exact-token-authority.md)'s forced preservation. The
`extractFacts` and `assignCandidates` steps of `prepare-reference-tokens`
([13.3](../contracts/actions/13-03-references.md#preparereferencetokensaction-prepare-reference-tokens)
steps 5–6) produce transient `(source_id, extractor_id, ordinal)` candidates, with
source/extractor-local ordinals.

| Operation | Contract |
| --- | --- |
| `validate-token-classifications` | Current candidates and text-validated responses → complete chunk-local token classifications, or typed rejection. Engine-blocked chunks retain blocked candidate dispositions. |
| `assign-preserved-token-identities` | Validated decisions → state-local token ordinals in source order; irrelevant/blocked candidates allocate none. |
| `build-preserved-token-claims` | Token assignments → prepared deterministic claims alongside unchanged model claims, before common citation validation, claim-ID assignment and ledger construction. |

- The closed model classification is a `preserve` (its `token_candidate_id` and kind) or an
  `irrelevant` candidate ID, under ADR 0006 and the workflow's
  [extraction schema](../workflows/spec/extraction.schema.json); the preserved token's
  classification remains a separate domain field.
- Unknown, duplicate, omitted, stale and cross-chunk candidates fail.
- An empty classification collection is valid only for a response whose chunk has no
  candidates, and `no_feature_claim` may classify candidates irrelevant but cannot preserve
  any; [13.3](../contracts/actions/13-03-references.md#constructforcedtokenclassificationsaction-construct-forced-token-classifications)
  constructs those forced cases.

- The reference-ingestion policy permits a distinct `invalid` terminal outcome.
- The validator publishes `invalid` with the chunk scope, candidate revision,
  `token_classifications` field and all missing, duplicate, unknown or forbidden
  candidate IDs.
- Invalid source authority remains a failure.
- A repair authorization selects that chunk's classification collection. Citations are
  bounded at admission and are never repaired (ADR 0036).
- The model cannot change claim meaning, source bytes, other chunks or the target.
- The selected replacement schema reuses the extraction schema's
  `classification_replacement` definition.
- After compare-and-swap merge, the shared classification validation runs again before
  token and claim construction and full ledger checks.
- The text-validated candidate and selection result use captured retention, like
  specification repair: descendants retain candidate evidence while current
  source/policy generations remain in their authority lineage.
- Retiring an old repair slot cannot invalidate its retained evidence, and changing
  source authority still blocks later gates.
- This is an in-memory candidate repair, not a source correction.

- Each preserved value produces one claim through the ordinary claim/citation pipeline.
- The final ledger binds its exact scalar to its citation ID and derives the downstream
  obligation identity from the token identity.
- Final accounting checks one-to-one preservation and unchanged bytes, kind, source,
  citation and obligation joins.
- Eligibility and relevance are not semantic proof, and token values grant no file,
  path, command or network authority.

### 3.9 Reference-reconciliation boundary

[§16.4](../contracts/16-reference-ingestion.md#164-semantic-extraction-flow) steps 8–9 own
the reconciliation input and partition contract, including `group-size`. Blocked extraction
cannot enter reconciliation.

All operations are pure and individually registered in the generic YAML registry:

| Responsibility | Operations |
| --- | --- |
| Inputs and grouping | `build-reference-reconciliation-items`, `partition-reference-reconciliation-items` (explicit `group-size`; the supplied definition uses 8), `assign-reference-reconciliation-partitions`, `validate-reference-reconciliation-partitions` |
| Each partition | `build-reference-reconciliation-input`; select summary reuse or semantic processing |
| Summary reuse | `check-reference-summary-reuse`, `reuse-reference-reconciliation-summary`; otherwise summary collection and parsing |
| Non-final summaries | `validate-reference-reconciliation-summary`, `assign-reference-summary-identities`, `build-reference-reconciliation-summary` |
| Global phases | Build and collect dispositions, signals and conflicts assignments; `check-reference-reconciliation-phase`; the disposition, signal and conflict validators |
| Identified result | `assign-reference-reconciliation-identities`, `build-reference-reconciliation-records`, `apply-clarification-answers` (the user's choice among the claims of a conflict, [ADR 0025](../decisions/0025-clarification-answer-authentication.md)), `validate-reference-reconciliation-completeness` |

- The engine selects the current partition's summary or named phase schema.
- [§16.4](../contracts/16-reference-ingestion.md#164-semantic-extraction-flow) owns
  summary carry-forward, statement coverage, duplicate projection and carried-summary
  lineage.
- Native summary iteration uses the shared finite-iteration contract
  ([§6.3](../contracts/06-pipeline-nodes.md#63-reordering-and-composition-rules) item 8,
  [ADR 0022](../decisions/0022-native-reference-phase-handoffs.md)): partition
  validation initializes the non-final partition count, and summary construction
  advances the current cursor. Reuse has no retry parameter.
- A summary proposal contains only semantic `statements`, with selected `claim_ids`
  and typed model `content`. Native code appends each exact-token statement.
- The engine constructs canonical `member_claim_ids` from that partition and
  `member_summary_ids` from its validated child summaries; neither membership field is
  accepted in a model response.
- Summary IDs are allocated only after validation; partition planning contains local
  group links, not future canonical summary IDs.
- Statement IDs follow surviving semantic response order, then native token claim
  order. Stable repair occurrences and retry accounting stay bound to the raw
  candidate independently of this normalized projection.
- Accepted summaries retain their lineage in immutable execution-local history;
  advancing clears the consumed candidate keys rather than retaining stale parallel
  candidates.

[§16.4](../contracts/16-reference-ingestion.md#164-semantic-extraction-flow) step 10 owns
the global phase order and native phase facts
([ADR 0022](../decisions/0022-native-reference-phase-handoffs.md)): dependent requests
receive native phase facts, not JSON prerequisites. Native phase facts bind state,
partition, revision and exact accepted content.

- Exactly one disposition per original claim.

  - The nested `disposition.kind` selects `retained` with an empty struct payload,
    `duplicate` with one `target_claim_id`, `superseded` with nonempty
    `related_claim_ids`, or `conflicting` with an empty payload.
  - Related IDs must be current, unique and non-self.
  - Duplicate/supersession edges are acyclic and terminate at retained claims; conflict
    relationships are symmetric and must be represented by conflicts.
- Signal responses contain typed model content. Native code constructs eligible
  exact-token signals from accepted dispositions; no claim-list echo is accepted.

  - Kind, claim and token joins must agree.
  - One shared constructor derives canonical citations from selected claims in supplied
    order, retaining the first occurrence of each citation ID.
  - Every retained claim is covered.
  - Preserved-token dispositions are native under §16.4 step 10
    ([ADR 0024](../decisions/0024-native-exact-token-authority.md)); models dispose only
    `content.model` claims, and semantic conflicts remain model-assisted.
  - Different exact scalars cannot be declared duplicates.
- Conflict explanations follow §16.4 step 10: an accepted native `group_id`, a closed
  conflict kind and typed `summary` for each declared group. Native code attaches
  membership and unresolved status.

  - Overlapping conflicts retain all relationship coverage; a second conflict record over one
    claim set fails, whatever its kind.
  - Conflicting claims cannot be projected as resolved signals.
  - No source-precedence authority is registered, so a conflict response's
    model-proposed precedence or resolution is rejected; the user's choice among a
    conflict's claims applies only through `apply-clarification-answers` after
    reconciliation validation
    ([ADR 0025](../decisions/0025-clarification-answer-authentication.md), the answer to a
    conflict).

- Signals and conflicts never echo aggregate citation IDs.
- Their canonical records retain the complete engine-derived union.
- Initial packets include concise guidance projected from native constraint identities
  alongside current claim/evidence facts; protocol corrections retain that same input.
- Schema and native validation reject old or mixed response fields.
- Summary and global candidate rejections enter the shared atomic contract before
  history append or reference acceptance.
- Native authorizers select one field, a missing member, or an exactly redundant entry.
  Dispositions are the exception: response admission binds and corrects them under §16.4
  step 10 ([ADR 0046](../decisions/0046-complete-dispositions-at-admission.md)), so
  disposition repair only replaces one disposition.
- Related claims, partition/history membership and text/evidence facts remain read
  dependencies.
- Every merge repeats summary validation or all global validators; changed
  upstream facts retire dependent signals and authored associations and rebuild
  through the same gates.
- Proven redundant deletions and determined token insertions require no model
  confirmation.
- Non-equivalent competing entries remain blocked; a repaired conflict
  representation remains unresolved.
- Disposition replacement derives fixed-sibling choices through the canonical relationship
  checker and binds them in existing authorizations; unresolved choices retain normal
  constraints. Native automatic selection is not authorized.

- The same content-kind predicate validates proposals and supplies retained repair
  choices.
- Mixed claim kinds cannot receive a content-only assignment; an eligible selection can
  be repaired first, followed by an existing missing-member insertion when needed.
- Empty signal selections block before a model call.
- Every member must still be accounted for before acceptance.
- Redundancy uses validated, normalized text together with identical claim evidence and
  obligations; adjacent literal segmentation alone does not create a competing claim.
  The approved [§22.3 amendment](../contracts/22-repair.md#223-repair-authorization)
  also permits removing a misbound extra projection when its content and all selected
  claims independently survive in a fully valid remaining collection. It never
  reassigns evidence or discards novel content.
- Exact authorization/CAS comparisons remain byte-exact native comparisons.

- All text uses §3.7's shared validator with the explicit contributing-claim scope set;
  cross-source scope never becomes corpus-wide permission.
- Models cannot supply canonical signal, conflict or statement IDs, scalar replacements,
  paths or completion status.
- The final validator checks hierarchy and record joins and returns `blocked` whenever
  unresolved conflicts exist, otherwise `ok`.
- This is candidate accounting, not semantic proof or permission to publish.

### 3.10 Shared required-authority boundary

This implements Design §12.8 through one shared native contract, not a
specification-quality oracle. `src/domain/required_authority.zig` owns the
closed requiredness/ownership policies, current support checks and outcomes.
`specification_authority.zig` contributes the schema-derived Specify projection.

- The source-readiness projection includes the description, primary goal, acceptance
  criteria, functional requirements, scenario coverage and evidence-backed entity decision,
  but not the engine-derived primary story or display name (ADRs 0047 Decision 5 and 0048);
  every accounted reference signal/conflict; and each exact-preservation
  obligation.
- Which seeds a pass projects follows
  [ADR 0023](../decisions/0023-advisory-post-generation-review.md) "Readiness projection by
  pass": a first pass over a reconciliation that holds a conflict record projects those
  records and their forced gaps alone, so one conflict has one decision, owned by the
  conflict record's subject and answered by its `select_one` form (ADR 0025 subject rule).
  A dependent pass, the review that validates a pending source repair
  ([§22](../contracts/22-repair.md), pre-generation omission progress), and a
  reconciliation without a conflict project every seed, so feature-requirement forms can
  recur beside a conflict's form; after a conflict-group repair the dependent pass projects
  the conflict records and the signals holding the decided claims. A resolved conflict
  leaves a complete, generation-ready reconciliation, which gets no readiness review unless
  a source repair is pending, whose dependent review still runs (§22).
- The opt-in source-preservation projection
  ([ADR 0023](../decisions/0023-advisory-post-generation-review.md)) holds one
  obligation per captured source.
- Optional collections add no minimum record count.
- The gate rebuilds this projection to reject omitted/invented entries.
- Signals retain claim/citation/token lineage. Reconciliation conflict labels are
  candidate assertions until assessed under §12.8.1; neither membership nor a
  citation supplies semantic support or independently authorizes a user question.

| Registered YAML operation | Responsibility |
| --- | --- |
| `build-specification-authority-requirements` | Project native reference facts into the shared source-readiness requirements. |
| `apply-specification-support` | Project an admitted review into shared authority inputs after collection/repair. |
| `build-required-authority-ledger` | Validate and canonically order registered requirements/current inputs. |
| `build-required-authority-observations` | Derive each requirement's observation (inspected authorities and evidence IDs) from the ledger. |
| `reconcile-required-authorities` | Account for every supplied evidence member and derive one resolution or gap per requirement. |
| `validate-required-authority-reconciliation` | Rebuild against current inputs and issue accepted/rejected gate evidence. |
| `retire-required-authority-projection` | Invalidate the source-review projection keys before generation (`retire-source-review`). |

- Observations contain only requirement references, the complete inspected authority set
  and supplied evidence IDs.
- Native evidence keeps current authority identities, scoped candidate revisions,
  provenance and whether its finding is deterministic or model-assisted.
- The model cannot mint evidence, choose ownership, remove requirements or set workflow
  success.
- Only direct identity/revision equality collapses equivalent candidates, retaining all
  member evidence.
- Entity non-applicability requires supported `no_business_data` evidence; exceptions
  are permitted only by the shared registered exact-scope policy and current
  authenticated authority, not by an arbitrary flag.

- The shared owner mapping routes business/reference gaps to spec, design/policy gaps to
  plan and decomposition gaps to tasks.
- Downstream detection produces explicit upstream rework; unknown ownership/policy
  blocks.
- Structural accounting errors block instead of entering model repair.
- `build-required-authority-clarification-needs` converts validated gaps to the
  existing clarification lifecycle, retaining structural subjects and earliest owners.

- `validate-required-authority-reconciliation` rebuilds the result from the current input,
  observation and result generations and writes `required_authority_gate`; no other
  operation writes that key.
- The existing runner also checks source lineage, so refreshing a reference, candidate
  or support source requires explicit projection/reconciliation/validation again.
- The outcome ledger holds a rejected authority result pending: no path routed onward by YAML
  ends `ok`, and a definition that skips validation leaves its step unreachable.
- There is no persisted authority ledger, new prompt, fingerprint or recovery mechanism.

`zig build test-required-authority` covers scripted outcomes, unrelated kinds, all
Specify record families, missing/foreign/duplicate/stale support, permitted and
prohibited dispositions, scoped exceptions, source preservation and YAML routing
of a rejected result.

### Support findings and scoped correction

- Review collection and repair preserve the original authority-input projection;
  `apply-specification-support` advances it only after admission.
- Model values contain one `kind`-discriminated finding (§12.7) with source IDs and
  detail, and no `provenance`. Native policy derives fixed applicability. Only
  unresolved entity applicability permits `not_applicable`. Initial and missing-finding
  requests select the permitted schema; other response fields reject.
- Review tasks describe source meaning and candidate support instead of exposing
  native kind/unit/slot tuples. The evidence-admission owner also supplies request
  constraints: positive claim minimums, eligible/exact claim sets, permitted source
  IDs from the captured corpus and current candidate provenance. Source and claim
  namespaces remain distinct; permitted empty/source-only evidence is unchanged.
  Typed diagnostics distinguish missing, disallowed, incomplete and
  candidate-inconsistent selections. Selection corrections receive the failing
  rule once; initial/insertion requests retain all permitted decision constraints.
  No citation is chosen automatically.
- Review findings retain concise detail, canonical claim/citation/source associations
  and candidate revision. Findings and their request/attempt origins are
  execution-local; specification state persists no review evidence
  ([§24.1](../contracts/24-workflow-state.md#241-workflow-state)).
- Rejected reviews retain an ordered diagnostic collection: foreign/duplicate
  associations in response order, then missing and invalid findings in requirement
  order. Each entry retains its subject, response index where present, revision and
  origin. Independent detail and evidence defects remain visible together.
  The first diagnostic selects one repair target; authorization rechecks the whole
  collection. Observers/reports retain it unchanged, while correction guidance
  contains only the selected rule. Merge rebuilds the collection through full
  validation; remaining defects still block admission.
- Original source text, extraction outcomes and token decisions with source coordinates
  let review detect discarded or misclassified evidence. These projections use the
  common evidence owner and do not grant model output authority.
- `candidate_omission` describes established meaning lost in extraction or
  reconciliation. Source review requires its explicit `missing_obligation`, supported
  by its source selection and distinct from diagnostic detail, under
  [§22.1](../contracts/22-repair.md). Comparison, correction, revision checks and
  repair consume the same bound statement without native semantic rewriting.
  Non-omission findings forbid this field.
  Native missing-family obligations remain invalid even after a positive
  review. Genuine source gaps route under §12.8.1 only after candidate/interpretation
  defects are resolved. `inconclusive` findings grant no question or repair authority.
- Malformed review repair changes one authorized detail or evidence selection,
  inserts a missing finding or deletes an identical duplicate. It cannot change an
  existing substantive verdict or repair a forbidden applicability decision.
  Current inputs, old value and revision are checked before dispatch and merge.
  A preservation comparison's missing, repeated or foreign member is instead a
  response-admission defect, corrected by protocol correction of the complete
  response (ADR 0023).
- Mechanical coverage defects have no independently supported repair target and
  block (§5.7); a review finding cannot authorize an edit to generated content.
- Before generation, upstream repair attributes loss to an extraction chunk, token classification,
  reconciliation signal, disposition or conflict. Native owners check the exact
  producer/claim/source joins; attribution remains model-assisted. Source review
  retains `loss` under the same admission checks; it does not grant
  positive-content provenance. The runner
  renews explicitly replaced dependencies under §12.8 and requires complete
  rebuilding. Semantic progress still needs a stable subject join; regenerated
  ordinals alone cannot resolve the original omission.
- Selected detail repair receives the shared native text rule and explains the
  retained finding. Negative detail must be nonblank; positive detail may be empty.
  The same rule validates initial findings, insertion and replacement.

### 3.11 Native reference/model execution

Registered operations build immutable domain packets and collect bodies
accepted by the existing provider-observation, envelope and result-schema
validators:

- `initialize-reference-extraction`, `check-reference-extraction-progress`,
  `build-reference-extraction-model-input`,
  `construct-forced-token-classifications`, `collect-reference-extraction-result`,
  `build-reference-extraction-results`. An admitted no-feature outcome or absence
  of token candidates forces a native classification collection without a model
  call or fabricated origin. Outcome-changing repair retires obsolete choices.
- `build-reference-reconciliation-model-input`,
  `check-reference-reconciliation-purpose`,
  `collect-reference-reconciliation-result` for summaries, and the native phase
  assignment builders and collectors for global reconciliation.
  `check-reference-summary-reuse` and `reuse-reference-reconciliation-summary`
  provide the explicit native summary path described in §3.9.

- Each extraction packet contains the complete captured chunk as lossless `source_lines`
  with request-local IDs, scoped passive choices and token candidates.
- Reconciliation packets retain all partition claim/summary membership and exact-token
  references.
- Collection reads only schema-admitted phase candidates or summary assemblies
  and checks their immutable packet scope; models cannot select another chunk or partition. Reconciliation
  records retain each collection's producer in the existing `Source.fields`; field
  repairs override only their target. Mixed-origin roots have no single producer.
  Retry identity includes the unchanged collection producers, so rebuilding an
  assignment cannot alias an earlier candidate's repair scope.
- Existing domain validators still own interpretation/accounting.

- Under [ADR 0030](../decisions/0030-engine-owned-model-request.md) each model request is
  one `request-model` step, followed by its consumers, any `retain-json-part` step and its
  `release-model-request` or `release-model-transport` step. The engine runs ADR 0030's
  fixed request stages; the workflow sees only the step's outcome and the request keys the
  release step retires. No step declares a deadline; each model's catalogue entry carries
  `requestTimeoutMs` ([ADR 0030](../decisions/0030-engine-owned-model-request.md#request-deadline)).
- Every call site, including pre-generation source review's request and repair call
  sites, keeps its own retry counter. Repair routes use the release subgraph and compact
  outcome maps within the compiler's 1,024-step ceiling
  ([§14.1](../contracts/14-orchestration.md#141-model-operation-composition),
  [§22.7](../contracts/22-repair.md#227-repair-retry-limit-and-escalation)).
- Extraction parts derive from one complete extraction schema; a reconciliation summary
  is a plain request over the reconciliation schema's `summary` definition. Under
  [ADR 0022](../decisions/0022-native-reference-phase-handoffs.md) each global phase is a
  separate request, a conflicts phase with no group excepted (§16.4 step 10). Part schemas validate
  before retention; complete assembly undergoes relationship, signal, conflict and
  coverage validation. Native repair revalidates the complete candidate without
  reassembling provider JSON. Composition adds no retry allowance or token budget.

- `request-model` (its preparation stage) accepts either a native `model_input_packet` or the
  declared static input resource, never both.
- The packet supplies an engine-owned unit and purpose key, not a prompt, result schema
  or provider selection; purpose text comes from the workflow's packet guidance
  (`capture-packet-guidance`; ADR 0016 packet-guidance amendment).
- Initial generation, source review and authorized atomic repair have native
  producers.
- A new logical request gets an initial attempt; it does not reset the YAML operation's
  execution/retry ceiling.
- `more` exposes bounded collection progress without reusing failure outcomes.

- The ordinary [Specify definition](../workflows/spec.workflow.yaml) connects
  these operations, workflow-owned resources and the shared required-authority review.
- [13.4](../contracts/actions/13-04-model.md#releasemodelrequestaction-release-model-request-and-releasemodeltransportaction-release-model-transport)
  owns the `release-model-request` and `release-model-transport` steps.
- Native captured evidence keeps its current domain-source lineage, not the replaceable
  transport slot; source changes and mixed-generation joins still reject.
- The request ledger is runner-validated execution control, not business authority.
- All storage is execution-local.

- The response-level protocol correction that
  [§22.6](../contracts/22-repair.md#226-unparseable-output) defines runs inside the
  `request-model` step (ADR 0030), keeping the original unit and provider binding and
  using the step's optional `protocol-prompt`.
- [§22.6–§22.7](../contracts/22-repair.md#227-repair-retry-limit-and-escalation) own
  correction accounting and exhaustion.

- Workflow schemas and the shared `model_candidate_json.zig` decoder use ADR 0006's
  closed `kind` alternatives, including nested typed values.
- Empty, mixed or incomplete alternatives reject at payload validation, before request
  closure, and take the existing bounded protocol-correction path.
- Independently authored wire cases cover selected schemas and native decoding; integer
  spelling uses the payload validator's exact arithmetic.
- Native and persisted JSON keep their own shapes; there is no legacy model reader or
  schema-profile extension.

- Summary, disposition, signal and conflict validators return checked values or native
  rejections with the unit, rule, observed/expected constraint, revision and producing
  origin.
- Invalid corpus/history/context and operational errors remain failures.
- Extraction text retains its native lexical cause and location before text
  acceptance. Only a `no_feature_claim` reason is model text; quoted claim text that
  fails is an engine defect (ADR 0036).
- A successful reason repair must still pass classification and constructed-claim
  accounting.
- Engine-derived corruption does not trigger a model call.

- Repair authorizers consume retained rejections and verify current association, exact
  old values and immutable dependency snapshots.
- They do not repeat candidate validation traversal.
- Canonical validation still runs after merge.
- Repair updates only the replaced field's producing origin, even when replacement bytes
  are unchanged.
- Specification candidates record byte-change status separately from revision and
  acceptance.
- The existing native diagnostic projection carries text, reconciliation, specification
  and coverage failures through console/events/reports; no separate logger or
  report-side validator is added.

- `test-reference-model-input` checks packets, exact values, scope membership and
  allocation failures; `test-model-request-workflow` checks native packet transport
  through the fake provider and rejects packet substitution/schema rejection.

### 3.12 Clarification refresh and registered publication

- The definition converts validated authority gaps with
  `build-required-authority-clarification-needs` and generation needs with
  `build-specification-clarification-need`. Both reuse `refresh-clarifications`,
  `render-clarification-forms`, `build-reference-snapshot`,
  `build-incomplete-specification`, `render-incomplete-specification`,
  `prepare-incomplete-specification-output`, `publish-workflow-output` and
  `check-clarification-progress`.
- The shared refresh retains subject IDs and replaces open forms and drafts under
  [§23.2](../contracts/23-rendering.md#232-workflow-reruns-and-protected-clarification-files).

- Preparation joins the complete rendered form set to validated registry state, retains
  protected bytes and serializes canonical JSON.
- The writer has only a `feature-output-write` capability and registered destinations,
  never model paths.
- It rechecks the complete captured clarification input set before replacement, uses
  no-follow file access, rejects hard links, truncates shorter output and verifies
  written bytes.
- [§23.2](../contracts/23-rendering.md#232-workflow-reruns-and-protected-clarification-files)
  and [§25.1](../contracts/25-publication.md#251-one-execution-one-output-boundary) own
  user-closed form protection and the absence of transaction or recovery machinery.

- The YAML's successful content branch projects the assembled, coverage-validated typed
  content through the existing Markdown codec and reparses it.
- It then refreshes the clarification registry through the shared refresh operation,
  renders the forms, builds the reference snapshot and specification state, renders
  `reference-context.md` from that snapshot, and prepares all five registered outputs (the
  specification, the reference context, the clarification state, the actor-evidence
  registry and the workflow state) before the writer runs.
- Write order follows [§24.1](../contracts/24-workflow-state.md#241-workflow-state). A run
  that ends `cancelled` on the user's own `cancel` writes only the forms, the actor-evidence
  registry and the clarification state
  ([13.5](../contracts/actions/13-05-artifacts-rendering-traceability.md#preparecancelledclarificationoutputaction-prepare-cancelled-clarification-output)).

- Specify captures the current principle registry and runs no principle assessment
  ([ADR 0015](../decisions/0015-specification-principle-review.md)); only the records
  generation request carries the files, as context ([17-specify.md](../contracts/17-specify.md)).
  [§24](../contracts/24-workflow-state.md) owns the `principle_registry` state field.
  Specify creates no Plan form or obligation.
- [§24.1](../contracts/24-workflow-state.md#241-workflow-state) owns the native closed,
  versioned `specification-state` contract and what its `specified` and
  `spec_clarification_pending` variants hold.
- The `captureState` and `parseState` steps of `prepare-inputs` validate this singleton
  before generation; reruns reuse only the canonical record-ID counters and the prior
  principle registry's identities, increment the publication revision and regenerate the
  candidate from current inputs.
- Malformed or foreign state blocks before model calls. Missing, changed or unavailable
  extraction authority rejects with `REFERENCE_EXTRACTION_CONTRACT_UNAVAILABLE`; the
  current validated workflow registry is the only contract resolver.
- Generated Markdown is not imported as authority.
- Specification request owners use the same lossless `FeatureId` directory contract for
  generation, review and repair.

- Publication checks exact captured workflow-state bytes as well as clarification
  inputs; stale captures reject.
- Write failure, reruns and the pending publication's lack of completion authority
  follow [§25](../contracts/25-publication.md#252-abandonment-and-reruns).

### 3.13 Actionable questions

[§12.7](../contracts/12-model-boundary.md#127-workflow-defined-model-operations)
owns shared question preparation. Reuse model/evidence contracts and existing
clarification builders; no workflow-local loader or summary call. Open forms gate later
stages under [§24.2](../contracts/24-workflow-state.md#242-stage-transition-state-machine).
Answer authentication is separate
([ADR 0025](../decisions/0025-clarification-answer-authentication.md), §3.2).

## 4. Required logical coverage

The compiled registered contracts collectively cover:

1. validate the explicit feature directory and independent reference selector under Section 3.1;
2. validate the selected directory, required existing state and reference corpus without an ownership registry or cross-feature scan;
3. ingest and reconcile the complete supported reference corpus;
4. generate a reference-grounded feature brief and the typed units mapped in
   Section 5;
5. send missing, unsupported, ambiguous, or conflicting specification
   authority to the persistent `SNN` clarification registry, publishing only the
   validated incomplete `spec.md` of ADR 0017, never a partial completed `SpecificationIR`;
6. atomically repair only engine-authorized invalid candidate units, then rerun
   impacted and complete validation;
7. assign engine-owned record IDs and build and validate the complete
   `SpecificationIR`;
8. render the exact Section 5 hierarchy and `reference-context.md`, reparse
   `spec.md`, and compare normalized IR; and
9. validate the complete artifact/state set, publish it under Design §25, and enter
   `specified` only after every required write succeeds.

Exact grouping into definition-visible steps follows the registered operation
contracts; this feature does not invent their IDs.

## 5. `spec.md` projection contract

### 5.1 Ownership and hierarchy

The layout follows the predecessor toolkit's business specification template,
which is source material, not a runtime template dependency.

`spec.md` is a business-facing renderer projection, never a model-authored
Markdown response. To preserve the existing fixed `displayName` field and a
valid heading tree, the renderer emits the display name as the document H1,
then applicable sections in this exact relative order:

```markdown
# Feature Specification: <display name>

## User Scenarios & Testing _(mandatory)_

### Primary User Story

### Acceptance Criteria

### User-Visible Outcomes

### Edge Cases

## Requirements _(mandatory)_

### Functional Requirements

### Business Rules

### Assumptions & Scope Boundaries

#### Assumptions

#### Explicit Non-Goals

#### Prohibited Behaviors

### Key Entities _(include if feature involves data)_
```

- The angle-bracketed display-name token above documents the renderer slot; it is not
  emitted literally.
- `User Scenarios & Testing` and `Requirements` are always present.
- Primary User Story, Acceptance Criteria and Functional Requirements are mandatory.
- Other record families appear only when they contain supported content.
- The scope parent appears only when at least one of its children is present.
- `Key Entities` additionally requires the validated business-data applicability
  decision.

- The original template's execution flow and generation guidelines are workflow
  instructions, not specification content.
- Review checklist and execution status are represented by actual validation evidence
  and workflow state; this view never invents checked boxes.
- Branch, creation date, draft status and original command metadata are not fields in
  the current content contract and are not fabricated or inferred from the feature
  title.
- The feature directory remains the identity; the title is the sources' level-1 heading (ADR 0048).

### 5.2 Typed content mapping

| Section | Native content field / record kind | Purpose |
| --- | --- | --- |
| Document H1 | `display_name` | The sources' level-1 heading as written, taken natively ([ADR 0048](../decisions/0048-engine-derived-specification-title.md)). |
| Primary User Story | `primary_user_story` | The source's business claims, quoted in source order and joined natively ([ADR 0047](../decisions/0047-engine-composed-primary-story.md)). |
| Acceptance Criteria | `acceptance_criterion` / `AC-*` | Testable initial state, action, and expected outcome. |
| User-Visible Outcomes | `user_visible_outcome` / `UO-*` | Results, validation, confirmation, or terminal responses a user can directly observe. |
| Edge Cases | `edge_case` / `EC-*` | Boundary/error situation as one added circumstance, printed as a Given/When/Then scenario of the acceptance criterion it links to ([ADR 0038](../decisions/0038-record-claims-and-scenario-coverage.md) Decision 7). |
| Functional Requirements | `functional_requirement` / `FR-*` | Required system or user capability in business terms. |
| Business Rules | `business_rule` / `BR-*` | Constraint, validation rule, or policy controlling behavior. |
| Assumptions | `assumption` / `AS-*` | Supported assumption that keeps the feature bounded. |
| Explicit Non-Goals | `non_goal` / `NG-*` | Supported adjacent behavior deliberately outside scope. |
| Prohibited Behaviors | `prohibited_behavior` / `PB-*` | Behavior the feature must not perform. |
| Key Entities | `entities` applicability plus `entity` / `EN-*` | Business data concepts named by the source, with the statements the engine relates to each, without implementation detail. |

The engine assigns and preserves record IDs; the model supplies neither IDs nor
Markdown. The historical template's unnumbered example bullets do not permit
anonymous persisted records.

### 5.3 Acceptance-criterion rendering

The renderer restores the original compact acceptance-criterion form while
retaining separate typed values and engine-assigned identities:

```markdown
### Acceptance Criteria

- **AC-001**: **Given** <precondition>, **When** <action>, **Then** <observable outcome>
- **AC-002**: **When** <action>, **Then** <observable outcome>
```

A criterion holds a `given` only where its sources state a starting situation for the
requirement ([ADR 0038](../decisions/0038-record-claims-and-scenario-coverage.md) Decision 3);
one with none renders the second form, `**When**` then `**Then**`, and no empty `Given`.
The labels, casing, separators and order are canonical. Missing, duplicate,
reordered or foreign labels reject, and so does a `Given` label with no text; label-shaped
bytes inside exact Markdown code spans remain inert content. Multiline exact values retain
the shared continuation encoding.

### 5.4 Empty and conditional collections

The hierarchy does not authorize invented filler:

- `primaryUserStory` and every contract-required record must be supported by current
  reference or resolved clarification authority; `displayName` is the sources' heading (ADR 0048);
- acceptance criteria and functional requirements each require supported
  records before successful publication; their headings remain mandatory;
- other empty collections render no heading, bullet, placeholder or synthetic
  `None` entry; an empty scope group is omitted with its children;
- if required content is absent, the workflow takes the clarification path in
  Section 5.5 rather than rendering an empty successful specification; and
- `Key Entities` is omitted only from a validated `not_applicable` decision. An
  empty `entities` collection alone cannot prove that the feature involves no
  business data.

The approved native contract requires `entities.disposition` as `required` or
`not_applicable`, plus an attributed business-text `basis`. That is a candidate
decision: the shared authority gate must validate its support. Parsing a missing
entity section captures only `omitted`, never a supported non-applicability fact.

### 5.5 Incomplete specification and controlled clarifications

`spec.md` never contains `[CLARIFICATION]`, `[CLAFIFICATION]`,
`[NEEDS CLARIFICATION: ...]`, `TBD`, unresolved template instructions, or an
inline clarification question. Every bracketed phrase in the historical
template is authoring metasyntax and is never emitted or accepted as authority.

When required specification knowledge is missing, ambiguous, unsupported, or
conflicting, the engine:

1. returns the typed `clarification_needed` operation outcome;
2. allocates or reuses the engine-owned `SNN` identity;
3. renders the controlled form only beneath `<featureDir>/clarify/SNN.md`;
4. validates and publishes the clarification registry, form, required current
   authorities, and `spec_clarification_pending` workflow state under §§23.2 and 25;
5. publishes a visibly incomplete `spec.md` with retained cited business content
   and links to every open `SNN`, then returns `needs_user`. This is the distinct
   pending projection in [ADR 0017](../decisions/0017-incomplete-specification-publication.md),
   not a partial completed `SpecificationIR`; and
6. in a later run, after a current authenticated answer is accepted (held in memory and
   published only with that run's own publication,
   [ADR 0025](../decisions/0025-clarification-answer-authentication.md)) or an authority
   resolution applies, regenerates every specification unit before validation and
   rendering.

What a failed, blocked or invalid run publishes follows
[§23.2](../contracts/23-rendering.md#232-workflow-reruns-and-protected-clarification-files).

- Reruns replace these outputs and unresolved forms, including on a `needs_user`
  publication, and retain user-closed forms under
  [Design §23.2](../contracts/23-rendering.md#232-workflow-reruns-and-protected-clarification-files).

- There is no committed `Open Questions` section in `spec.md`.
- Specification-owned unknowns use the clarification lifecycle above; reference-context
  questions remain in their separate sidecar authority.
- Specification content/IR samples have no question collection or `OQ-*` identity
  prefix; `clarification_needed` is an operation result, not a specification content
  unit.

### 5.6 Native content and view contract

Native shapes and ID syntax are owned by [specification.zig](../../src/domain/specification.zig); the
mechanical codec is [specification_markdown.zig](../../src/domain/specification_markdown.zig).

- Simple records use `- **FR-001**: <text>` with the applicable prefix.
- Edge cases use `**EC-001**`, then `- **GIVEN** <text>`, `- **WHEN** <text>` and
  `- **THEN** <text>`, and no other label;
  [§23.1](../contracts/23-rendering.md#231-canonical-byte-contract) owns what each line copies
  from the linked acceptance criterion and where the edge case's own given goes.
- Entities use `**EN-001**`, then `- **NAME** <text>` and, where §23.1 derives any,
  `- **RELATED STATEMENTS** <IDs>`, the IDs joined with `, `.
- Source lines (§23): after an acceptance criterion or functional requirement, a blank line
  and `  - Source: <files>`; as an entity's last line, `- Source: <files>`. `<files>` lists
  each cited file in corpus order as inline code followed by ` line N` or ` lines A–B, C`
  (ascending, merged where ranges overlap or touch), joined with `; `. The line is present
  only when the record cites a source line. The blank line keeps it apart from the
  two-space code continuation lines of the field above it.
- IDs have a positive ordinal, padded to at least three digits, without
  surplus leading zeroes. New editable records may use the kind label without
  an ordinal, such as `**AC**` or `- **FR**: <text>`; they require engine
  allocation before canonical rendering. Existing malformed/duplicate IDs reject.
- `MUST`/`MUST NOT` remain semantic text. There is no second `modality` field
  or renderer-inserted requirement wording.
- Title/story, the entity decision, acceptance criteria and functional
  requirements are required. Other record families have no minimum population.
  Schema presence never proves support, completeness or testability.
- Acceptance criteria, functional requirements and scenario coverage are mandatory
  obligations; the source-readiness projection includes them except in a first pass over a
  reconciliation that holds a conflict (§3.10).

  - Generation that completes without a mandatory record family ends `invalid`
    (`check-specification-generation-progress`, and `check-scenario-generation-progress` for
    the criterion family); no model evidence supplies it.
  - Natively, ADR 0038's one-statement-record rule applies to each records response, and a
    second request per group writes one criterion for each claim a surviving behaviour
    statement names on the batch the native deletes leave ([ADR 0038](../decisions/0038-record-claims-and-scenario-coverage.md)
    Decisions 2, 3 and 5). No model compares the generated candidate with its sources; the
    human who reviews `spec.md` judges scenario meaning (ADR 0023).
  - Missing behavior cannot be satisfied by citation presence or a title.
  - Canonical-state parsing rejects missing mandatory families through the same
    specification required-family contract.

- Native proposals contain `records` with one closed content-kind variant and
  provenance per record, and the entity decision/basis. The engine composes the
  attributed story (ADR 0047) and takes the title from the sources (ADR 0048).
- They contain no generated IDs, paths, questions or completion fields.
- Ordinary business values use the existing typed-text shape; canonical exact copies
  are engine-derived occurrence handles (ADR 0020), never a second copy of source bytes.

- The view codec receives already projected text and separated, non-overlapping exact
  inline-code spans (adjacent delimiter runs cannot preserve two identities); it escapes
  the bytes §23.1's closed table names and literal control whitespace, uses deterministic
  backtick delimiters/padding, LF structural lines and one final newline.
- Code continuation lines have two structural indentation spaces, removed on parse.
- Record order is section order, preserving order within each family.
- The shared Markdown scanner owns code-span recognition.
- Parsing captures text, spans and shown source lines, not NFC normalization, provenance,
  applicability, semantic adequacy or stage success.

### 5.7 Generation, coverage and repair

- The native generation candidate is a closed content/clarification/inconclusive union.
- [§17.3](../contracts/17-specify.md#173-llm-work) owns the content units (the feature
  brief, the engine-composed story, feature-wide entities and source-group record batches),
  each record's claim selection ([ADR 0038](../decisions/0038-record-claims-and-scenario-coverage.md)),
  the `record_kind` rule for record clarifications, the four configured task types,
  `compose-specification-story`, the `generate-scenarios` and `link-scenarios` subgraphs,
  draft-first sequencing and the absence of post-generation review
  ([ADR 0023](../decisions/0023-advisory-post-generation-review.md)).
- Native validation normalizes typed text, checks closed record variants, identical
  normalized records and covered restatements (ADR 0038 Decision 5), and keeps questions outside
  specification content.

- The model's `kind` selects `brief`, `entities`, `records`, `clarification` or
  `inconclusive`, with that variant's fields directly, without the IR's `content`
  wrapper. No model response carries the story (ADR 0047).
- Repair uses the same compact codec, and its expected-value guidance uses the response
  wire shape.
- Under ADR 0006 and §7.1, model business values are plain strings or a closed
  `{"fragments":[...]}` object with explicit passive references; ordinal IDs are
  integers; there are no model exact-copy objects (ADR 0020). Selected value repairs
  use a closed `value` envelope. Native types, field targets and persisted provenance
  remain unchanged; no literal matching chooses citations or passive authority.
- Existing provenance, repair and gate validators remain the owners of meaning and
  authority.

- Initial generation selects source-group handles (`signal_ids`), claim IDs from the
  batch's group for non-entity records (ADR 0038), or authorized clarification-response
  IDs; fixed field/record repairs return content only (ADR 0020). Neither returns
  citation unions or provenance. Not built: response-ID authority; provenance rejects a
  nonempty response-ID set and no record cites a response (§17.5).
- Distinct model and canonical types share business fields.
- The provenance owner requires retained current claims and constructs their stable
  unique citation union through the same reference constructor.
- Its shared `eligibleClaim` predicate supplies initial/repair choices, native provenance
  validation and coverage; missing disposition accounts are ineligible.
- Canonical revalidation compares the stored union against current evidence, rejecting
  tampering rather than replacing it.
- Canonical exact copies are derived occurrence handles, never replacement display bytes.
- Arbitrary loaded clarification-response IDs are rejected; applicable-answer
  integration is [ADR 0025](../decisions/0025-clarification-answer-authentication.md).
- Engine code allocates monotonic per-family record IDs; no model identity, completion,
  approval or artifact-path field is accepted.

- The task types reuse the same generation operations and generic model path. The record
  schema defines each content variant once under one collection envelope.
- Every retained business claim maps to native content keys; non-spec context remains in
  identified reference signals.
- Every original kind-specific or native appearance exact duty has an
  obligation-bearing exact-copy target. A validated retained representative may
  witness its equal-byte originals without adding authored support. A weaker
  representative kind cannot erase another original's duty.
- Coverage is mechanical accounting, not semantic proof.
- `check-specification-source-readiness` is §17.3's native readiness check.

- An invalid mechanically repairable candidate authorizes one independent value in
  stable diagnostic order.
- Record-field locations are closed native targets.
- Exact evidence-equivalent duplicates can be deleted, while competing records remain
  blocked. Restatements of the primary user story follow
  [ADR 0038](../decisions/0038-record-claims-and-scenario-coverage.md) Decision 5 and
  [ADR 0047](../decisions/0047-engine-composed-primary-story.md); records whose claims a
  requirement or an earlier record in the batch already names follow
  [ADR 0038](../decisions/0038-record-claims-and-scenario-coverage.md) Decision 5
  ([§17.3](../contracts/17-specify.md#173-llm-work)). Closed variant/schema correction handles malformed record shapes; there
  is no whole-record kind replacement. Entity membership repair follows
  [§22.3](../contracts/22-repair.md#223-repair-authorization).
  One whole-record target remains bounded across field-level failures of that
  replacement; successful siblings and full coverage remain.
- The engine retains owner, revision, old value, source choices and policy facts;
  the model returns only the authorized value or record shape. Value repairs
  receive the unchanged provenance.
- Under ADR 0020, native raw-byte recognition derives each exact-copy segment from a
  current request-eligible preserved-token occurrence with contextual delimiters.
  Model text contains no exact-copy selection. Native lineage combines unchanged
  explicit claims with valid handles in the owning field or shared record.
- Value repair fixes the explicit selection and effective claim/citation sets
  from its original authorized unit. It cannot gain evidence on retry.
- It never reconstructs business meaning or automatically converts an exact copy to
  prose.
- Existing membership repairs retain their separate authority and selected schemas.
  There is no parallel repair schema resource.
- Merge preserves siblings, increments revision and repeats unit validation.
- Session-owned conditional entity membership is checked during unit admission,
  completed-unit replacement and assembly. Candidate diagnostics retain the fixed
  applicability decision, entity count and first conflicting record; they are not
  collapsed into an assembly operation failure. Initial and repair record shapes
  select definitions from the same generation schema.
- Assembly revalidates all units and projects canonical
  section order before assigning IDs and validating coverage. The retained
  candidate order, occurrence identities and field origins do not change; repairs
  target records by that order. Record assignment receives each edge-case link as
  positions in its own input, checks it against the candidate rule readback uses, and
  stores the IDs it allocates.
- All repair consumers use the same `atomic_repair.Contract`, which implements the
  authorization, response and merge rules of
  [§22.3–§22.5](../contracts/22-repair.md#223-repair-authorization); its immutable
  authorization IDs also bind the repair owner.
- Native domain actions select and apply their typed units.
- Generation, reference and source-omission repairs use the shared repair prompt through
  `request-model`; source-review repairs reuse the support prompt through the same step.
- Request release occurs before shared model/automatic reconciliation and specification
  merge routes.
- Deterministic repair loops have explicit runner-owned execution bounds.

- Native dependency capture is independent of request serialization.
- `typed_text` owns the complete text-policy/source projection, the reconciliation
  context owns flattened summary lineage, and specification provenance supplies the
  shared read facts consumed by generation and specification repair.
- Capabilities are not serialized.
- Grammar-name or history changes reject an old authorization before dispatch/merge,
  even when the model packet would look unchanged.
- Extraction classification guidance retains the frozen chunk outcome and permitted
  decisions from its validator.

- Text repair retains the shared validator's reason, inclusive node range and rejected
  passive ID or exact claim handle. Ordinary prose punctuation is not a path defect.
- Reconciliation and specification retain this issue as extraction already did; the same
  issue and description reach the authorized packet and provider request.
- The selected rejected value and permitted source/passive choices remain in that
  packet.
- Invalid source or policy bindings remain operational failures.
- JSON decoding preserves literal bytes: ordinary quotes, extra backslashes and actual
  paths are checked by the same text/lexer rules.

- The shared merge contract records authorization, owner, operation, before/after
  revision, exact value change and optional producing origin.
- All existing repair consumers retain these execution-local facts with the merged
  candidate.
- A native observer copies them into the existing E2E events and reports; it neither
  parses model text nor decides progress.
- The E2E report lists every merge its steps retained, once for each authorization. A repair
  attempt that ends without a merge isn't listed, so the list is not a total repair count or
  proof of validation acceptance.
- Protocol corrections remain separate provider attempts.

- §17.3 owns records exclusivity (rejected at admission as `shared_member`, whose
  correction [§22.6](../contracts/22-repair.md#226-unparseable-output) names) and scenario
  slots, whose uncovered claim is a `scenario_coverage` engine defect that takes no repair
  ([ADR 0038](../decisions/0038-record-claims-and-scenario-coverage.md) Decision 3);
  [§17.5](../contracts/17-specify.md#175-deterministic-specification-validation) maps only
  the claims each record names.
- Coverage rejections retain the missing claim/token obligation and block with
  `no_independent_supported_target`: filling an aggregate gap would invent meaning or
  change another owning association, so no destination family, invented statement or
  coverage-ledger edit is substituted.
- Shared authority classification separates supported candidate omissions from source
  gaps.
- Review eligibility includes each nonconflicting signal/token's canonical members,
  including superseded claims. Generated business provenance still requires retained
  claims. Cycle and permutation regressions exercise the complete publication path.
- JSON/schema protocol retry remains separate from semantic repair.
- Each repair route is bounded by an explicit YAML `retry-limit` on its repair request or
  merge ([ADR 0033](../decisions/0033-generic-repair-operations.md)'s table of variant
  maxima); exhaustion fails.
- Under [ADR 0033](../decisions/0033-generic-repair-operations.md) (implemented), the Spec
  definition's repair routes use four generic operations: `authorize-repair`,
  `build-repair-input`, `parse-repair` and `merge-repair`, specified in
  [13-04](../contracts/actions/13-04-model.md#generic-repair-operations).
  - Each takes the route's closed `owner`, and the owner rules stay in their domain
    modules.
  - Each route keeps its own steps, retry counter and ceiling.
- Only the workflow's cumulative actual token budget limits model tokens.
- No missing knowledge is replaced with a default or treated as deterministic proof.

`test-specification-generation` and configured-root fake-provider tests cover these
paths and negative cases. Reruns regenerate views using the persisted record-ID counters.

## 6. Acceptance criteria

1. The complete initial-suite `spec.workflow.yaml` is discovered, decoded, validated,
   compiled, selected, and executed through the same generic YAML workflow-definition
   path as every other definition, with proposed suite ID `specify`. The current
   implementation's `spec-generation` ID does not change generic selection semantics.
2. Every invocation, operation, parameter, resource, policy, outcome, gate, and capability
   reference resolves exactly through an engine registry.
3. The graph is fully reachable, terminal-reachable, data-compatible,
   outcome-complete, and policy-bounded; every cycle has a compiler-validated
   finite monotonic guard.
4. YAML explicitly selects model slots and bounded prompt/schema/example
   resources through compiled aliases. No YAML value selects a raw operational
   artifact path, command, implementation, adapter, capability, provider, model,
   or executable payload, and no packaged resource is substituted implicitly.
5. YAML-selected registered operations—not the generic workflow engine or a
   workflow-name branch—own Specify content, validation, rendering,
   publication, and state work; no workflow operation is inaccessible from the
   definition.
6. A model returns typed candidate content only; the engine owns IDs, paths,
   headings, validation, rendering, repair scope, persistence, and completion.
7. Completed `spec.md` renders the Section 5.1 hierarchy, omits empty optional sections,
   retains mandatory parent/content sections and validates conditional entities.
   Empty mandatory content cannot reach publication or pass state load.
8. `spec.md` contains no template placeholder, inline clarification marker, or
   unresolved specification question; all such needs use `clarify/SNN.md` and
   terminal `needs_user` with a validated incomplete specification linking those forms.
   Completed-spec structure/authority checks remain mandatory for `specified`.
9. `needs_user`, `invalid`, `blocked`, `failed`, and `cancelled` cannot be
   relabelled as `ok`.
10. Success requires a committed valid specification, complete reference
    accounting, valid `reference-context.md`, no open `SNN`, and workflow state
    `specified`, with a valid captured principle registry (ADR 0015; no principle
    assessment runs). A provider `output_limit` stop is first re-sent once
    ([ADR 0039](../decisions/0039-configured-temperatures-and-runaway-resend.md)).
11. Adding any other correctly configured workflow YAML composed only from
    registered generic operations requires no workflow-name branch, hidden
    operation, or engine rebuild.
12. The supplied directory identifies the feature; reference changes do not select
    another directory or require an ownership lookup. A Specify rerun MUST completely
    overwrite its registered output files and unresolved clarification forms, including
    open answer drafts, at the same IDs/paths under Design Section 23.2, without
    skipping, renaming or separate overwrite approval. It MUST NOT overwrite
    user-resolved clarification files; they remain byte-identical through generation,
    reference refresh, failed/cancelled runs and commit; applicable validated answers
    are reused and no duplicate question bypasses that protection.

## 7. Verification

- `zig build test-reference-reconciliation` covers hierarchical/recursive grouping,
  exact original membership, all claim kinds, preserved tokens, closed proposals,
  invalid/acyclic relationships, overlapping blocking conflicts, scoped text, canonical
  record joins and allocation/lifetime failures;
- `zig build test-structured-tokens` covers inline-code eligibility, exact
  Unicode/whitespace, multiline and size-boundary citations, closed and total
  classifications, source/identity forgery, preserved-claim conservation and
  allocation failures;
- `zig build test-reference-ingestion test-reference-evidence test-reference-extraction` covers source
  accounting, deterministic identity mappings, complete chunks, Unicode/CRLF,
  exact quotations, foreign scopes, closed extraction bodies, irrelevant
  classifications of every registered extractor against the extraction schema, engine IDs,
  total chunk/claim/citation joins, blocked results and allocation/ownership
  failures;
- `zig build test-path-tokens` covers closed naming rules, selected-policy
  coverage, NFC/case folding, original-byte spans, stale bindings, ownership
  and allocation failures;
- `zig build test-typed-text test-reference-extraction` covers exact passive
  origins, deduplication, stale/cross-chunk IDs, closed node shapes, legacy-string
  rejection, split-token bypasses and allocation cleanup. Native YAML tests
  prove the text gate cannot be skipped and preserve closed clarification bytes
  on accepted and rejected candidates;
- `zig build verify` also exercises these operations through the native YAML path and
  the clean-environment packaged executable: the generic YAML gates and native YAML
  dependencies, rejection of missing prerequisites and invalid group sizes, rejection
  before continuation, cancellation, renamed YAML without artifact writes, protected
  user-closed clarification bytes, and the packaged read-only ingestion and candidate
  extraction path;
- closed YAML fixtures reject missing, unknown, duplicate, and wrong-kind
  fields and every prohibited operational value;
- compiler tests cover exact reference resolution, complete outcomes, graph
  closure, typed data flow, preserved gates, and capability limits;
- fake-model tests cover valid generation, `SNN` clarification, atomic repair
  and exhaustion, malformed output, and failure propagation;
- renderer/parser fixtures cover applicable heading order, omitted/empty optional
  groups, compact criteria with exact-code delimiters, missing mandatory groups,
  zero-record collections without filler, data-required entities, validated
  non-data omission, and render/parse equality;
- negative fixtures reject malformed/reordered record IDs, invalid acceptance
  triplets, an unresolved typed clarification at success and readback outside the
  closed grammar (no placeholder scan,
  [§21.1](../contracts/21-validation.md#211-cross-stage-validators));
- golden tests prove byte-stable `spec.md`, mandatory sidecar generation, and
  complete validated publication before `specified`, including failure at each
  write without new successful completion; and
- rerun tests prove all registered replaceable outputs and unresolved forms are
  completely overwritten at the same paths without append, merge, skipping, renaming, or
  separate overwrite approval. They cover unchanged questions, open answer drafts,
  shorter replacements with no retained trailing bytes, and stable subject IDs, while
  preserving pending and accepted user-closed forms, including when another question is
  opened; stale/invalid submissions and changed answer applicability block without
  rewriting, and a user close concurrent with commit cannot be lost.

## Implementation status

- Implemented through ordinary YAML: §§3.1–3.13, including feature-log activation,
  model-connected extraction and reconciliation, generation/validation/repair, the
  shared required-authority validation, the native content schema and Markdown codec, and
  registered publication of either completed output or the ADR 0017 incomplete
  specification with its clarification forms and pending state.
- Not implemented: generation's use of every clarification answer but a reference
  conflict's and the response-owned passive literals
  ([ADR 0025](../decisions/0025-clarification-answer-authentication.md),
  [SPEC01 E7](../../fixes/SPEC01.md#e7-clarification-answer-recovery-r2-adr-0025)),
  additional reference formats and the multi-reader probe/rank registry, and the
  reference-feedback API (§16.5).
- Offline verification does not establish live E2E acceptance; the
  [harness](../harness/e2e.md) captures the exact published specification for
  separate adjudication by `/evaluate-e2e` ([R8](../harness/acceptance.md)), and
  [SPEC01](../../fixes/SPEC01.md) tracks open work.
