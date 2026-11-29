# 23. Rendering and editability strategy

Part of the [proposed design](../design.md#23-rendering-and-editability-strategy), as amended by the
[accepted ADRs](../design.md#32-accepted-and-deferred-implementation-choices).

- The engine, not the LLM, renders persistent artifacts.
- `spec.md` is the only freely editable stage artifact.
- Clarification documents under `clarify/` are controlled input forms: the engine owns their
  filename, identity, question, schema, and revision fields, while the user may change only
  `requestedStatus` and the answer block.
- Every plan/task/reference artifact remains a read-only review/progress view backed by
  canonical state.
- This prevents display edits from changing execution while still giving the user an explicit
  file-based answer channel.

Renderers own:

- fixed mandatory headings and relative order of applicable optional sections;
- front matter/header fields;
- dates and engine-known links;
- `AC/UO/EC/FR/BR/AS/NG/PB/EN-*` specification and `TNNN` task identifiers;
- the exact F0100 §5.1 heading tree, including `### Acceptance Criteria`
  beneath `## User Scenarios & Testing _(mandatory)_`, and compact title-case
  `Given`, `When`, `Then` labels in that order for every `AC-*` record, the `Given` label
  only where the criterion holds a Given;
- checkboxes and phase/gate status;
- Markdown table columns and escaping;
- code fences around structured contracts where applicable;
- repo-relative path formatting;
- passive filename/path/URI rendering as inert inline-code text;
- deterministic ordering;
- exact preserved token values;
- clarification filenames and immutable question/schema/revision regions, while preserving only the two declared user-editable fields;
- completion summaries derived from state.

- Renderers have no ambient registry access.
- Each render/validation action receives the canonical wrapper named by the view plus its exact
  `FileRegistryState`, bound `PassiveLiteralRegistryState`, required bound `ReferenceSnapshot`,
  exact `WorkflowArtifactRegistry`, and recorded `RendererContract`.
- `SemanticText` file/source/passive nodes resolve only through those authorities.
- `GeneratedView.stateBinding` records the relevant
  plan/file/reference/passive/workflow-artifact registry identities so restart validation cannot
  accidentally render against a newer global registry.

### 23.1 Canonical byte contract

- Every canonical-state serializer and generated-view renderer executes under an exact
  `rendererContractVersion`, stored in canonical workflow state and in each `GeneratedView`
  binding. Not built: Spec state and views record no renderer version
  (`specification_state.zig:8-24`); this section's version rules remain the target
  (PLAN01 PD13).
- `renderer/v1` requires strict UTF-8 with no BOM, NFC-normalized ordinary textual scalars, LF
  line endings, no trailing spaces introduced by the renderer, and exactly one final newline.
- Tagged `RawSourceScalar`/verbatim values are the underlying text exception: their validated
  UTF-8 scalar sequence bypasses NFC and is emitted through the versioned deterministic
  Markdown/JSON escape function without altering the represented value.
- Under [ADR 0020](../decisions/0020-derived-exact-reference-lineage.md),
  an engine-derived canonical `exact_copy` segment emits such a scalar only after its preserved-token
  claim handle resolves to the current captured occurrence, token, citation
  and exact bytes; it never carries inline model bytes.
- Native model-response recognition precedes NFC and rendering. It records an
  unambiguous raw-byte occurrence from the current request scope; formatting and
  escaped Markdown cannot create one. Ordinary prose normalizes only after those
  exact spans have become canonical segments. Field roles and lineage remain
  shared with admission, coverage, repair and stored validation.
- Opaque copied file bytes are not rendered or Unicode-normalized; their immutable blob contract
  remains byte-exact.

- Canonical JSON additionally sorts object keys by Unicode scalar value, preserves array order
  only where the domain schema declares it meaningful, uses the domain's stable sort key
  everywhere else, applies one fixed JSON string-escape table, emits lowercase
  `true`/`false`/`null`, and emits integers in base 10 with no leading plus or zeroes.
- Policy-bearing decimal values are represented as schema-normalized decimal strings; binary
  floating-point spellings are forbidden in canonical state.
- Markdown uses one closed escape table for business text, a deterministic fence
  length/language rule, fixed blank-line rules, and renderer-owned path/link formatting.
  The table escapes with a backslash only the bytes Markdown reads as markup: `\`, backtick,
  `*`, `_`, `~`, `[`, `]`, `<`, `>` and `&`; as the first text of a block line, also `#`,
  `-`, `+` and the `.` or `)` after a leading digit run; and, for the values of `spec.md`
  only, a comma that ends a value, so an acceptance-criterion clause never reads as joined by
  ", ", and a run of `#` that ends the title after a space, which Markdown reads as the
  heading's closing sequence. Line breaks and tabs are the entities `&#10;`, `&#13;` and
  `&#9;`. All other punctuation is written as it is, so business text reads as written (user,
  8 November 2026). Readback accepts a backslash before any ASCII punctuation, not only
  before the bytes the renderer escapes; text that escapes more reads back to the same value
  and re-renders differently, which publication's byte comparison rejects. The same table
  renders `spec.md`, the incomplete `spec.md` and `reference-context.md`. No renderer revision
  exists to change ([ADR 0036](../decisions/0036-source-quoted-claims.md) Decision 6): a rerun
  regenerates the views.
- A passive literal is emitted as non-link inline code: the delimiter is one backtick longer
  than the longest contiguous run in the value and the fixed CommonMark padding rule is applied.
- The renderer never emits it as a Markdown link, autolink, HTML anchor, or clickable local
  path.
- These rules define bytes, not merely equivalent text.

- Validation regenerates with the version recorded by the state/view and compares exact bytes.
- A fresh invocation must use the recorded renderer contract; it must never substitute the
  host's newest renderer implicitly.
- If the recorded version is unavailable, validation blocks with `RENDERER_VERSION_UNAVAILABLE`.
- A deliberate renderer migration includes new canonical/view revisions in the complete
  validated output and requires renewed plan/task review whenever review-visible bytes change.
- No digest or fingerprint is stored or compared.

- `spec.md` is reparsed and normalized at the plan boundary; its IR must pass the full
  specification gate.
- The parser first captures each semantic field's exact UTF-8 bytes and record key.
- Exact-copy segments retain the captured occurrence's claim identity within
  the ordered business value under ADR 0020.
  Editable-view comparison uses the current canonical segment projection and compares exact
  source bytes; formatting or a matching substring cannot create a new binding. A changed exact
  segment requires the existing acknowledgement/provenance path or an exact-copy diagnostic.
- This editable-view boundary is distinct from current native model-response
  recognition. A user edit, matching displayed value or request log cannot create
  a new exact binding merely by borrowing model-request eligibility.
- Ordinary segments are NFC-normalized prose; explicit passive and exact segments are inert
  inline code. Adjacent display spans may share a fence while their canonical identities remain
  separate. An exact segment that the field's literal text wraps directly in one balanced pair
  from the exact-value boundary owner's closed wrapper table, with no punctuation between the
  segment and the pair, gets no fence: the pair already delimits it, and it renders as escaped text
  ([ADR 0036](../decisions/0036-source-quoted-claims.md) Decision 6), including a segment
  that ends in the owner's terminal punctuation. Its segment and lineage are unchanged.
  Code samples render as deterministic fenced blocks in reference context and are excluded
  from business-specification exact-copy choices.
- A known span resolves by exact `(kind, NFC bytes)` against the registry bound by the
  specification.
- A new user-written filename/path/URI cannot become a model repair or operational path: it
  requires a new engine-assigned passive ID and occurrence tied to the same authenticated
  specification acknowledgement, and the registry/acknowledgement/provenance/spec revisions
  commit together.
- A rejected or failed allocation is retired.

- A user may edit semantic fields and add, remove, or reorder semantic records, but engine-owned
  headings, status/checklist fields, acceptance-criterion labels/order, and existing ID syntax
  remain protected by validation.
- Each acceptance criterion must remain an explicit compact `Given`/`When`/`Then` triplet,
  or the `When`/`Then` pair of a criterion that holds no Given
  ([ADR 0038](../decisions/0038-record-claims-and-scenario-coverage.md) Decision 3;
  [F0100 §5.3](../features/F0100-SpecWorkflow.md#53-acceptance-criterion-rendering)); the pair
  prints no `Given` label and no empty Given, and a `Given` label with no text, a `Then`
  before a `When`, free-form or partially labeled criteria do not normalize into authority.
- The renderer joins a clause to the next label with ", " unless the clause already ends in
  terminal punctuation, when a single space joins them, so no clause's own bytes change.
  Terminal punctuation is the closed policy of the
  [exact-value boundary owner](../../src/domain/exact_value_boundary.zig), shared with
  exact-value recognition; readback accepts only the separator the renderer derives.
- Surviving IDs stay attached to their records; an un-ID'd new record receives the next
  monotonic ID; deleted IDs are not reused.
- A duplicate, malformed, or reassigned ID blocks with targeted guidance.
- Formatting is normalized by deterministic rendering, and that normalized spec plus exact
  passive-registry binding is staged with plan-input state so a crash cannot record a different
  planning input.

- Each acceptance-criterion, functional-requirement and entity record shows one engine-rendered
  source line: the files and merged line ranges its claims cite, from the same trace as
  `reference-context.md`'s requirement sources (grammar: F0100 §5.6). It is a display, never
  provenance: readback compares it with the line the projection derives and never mints a
  binding or a passive literal. A record that cites no source line shows none. No other
  reference citation is rendered into `spec.md`.
- Each entity record also shows one engine-rendered related-statements line between its
  name and its source line: the IDs of the functional requirements, business rules,
  user-visible outcomes and prohibited behaviours that share one of the entity's source
  groups, in document order, joined by `, `
  ([ADR 0038](../decisions/0038-record-claims-and-scenario-coverage.md) Decision 6). It is
  derived from the groups the entity selected and is no model text. Like the source line
  it is a display, never provenance: readback compares it with the line the projection
  derives. An entity that shares a group with no such statement shows none.
- Each edge case is printed as the Given/When/Then scenario of the acceptance criterion it
  links to, in three lines labelled `- **GIVEN**`, `- **WHEN**` and `- **THEN**` and no other
  label ([ADR 0038](../decisions/0038-record-claims-and-scenario-coverage.md) Decision 7).
  `GIVEN` is the criterion's Given, the separator above (derived from the criterion's Given,
  applied between the two texts), then the edge case's own given, so no text's bytes change;
  for a criterion with no Given it is the edge case's own given alone, with no separator;
  `WHEN` and `THEN` are the criterion's When and Then. The copied parts are the criterion's
  own display, exact-value spans included. The link is the criterion's ID, held in the stored
  record (§24), and a candidate only when the criterion is of the edge case's records batch
  and shares a claim with it. Like the source line, the copied parts are a display, never
  provenance, and the edge case's own given is its only content. Readback takes the own
  given as the text after the copied Given and the separator, and the first earlier criterion
  whose When and Then equal the lines and whose Given and separator begin the `GIVEN` line is
  the copy. A criterion with no Given is the copy, and the whole line the own given, only when
  no criterion that holds a Given is; either choice re-renders the same line. Lines whose When
  and Then no criterion holds (an edited When or Then), a `GIVEN` line that begins with no
  copying criterion's Given, and a `CONDITION` or `EXPECTED OUTCOME` line reject. A copy edited into
  another criterion's own text still reads back, yet it re-renders differently from the
  projection, so publication's byte comparison rejects it. Every edge case shows its three
  lines.
- On reparse, the engine joins the persisted `SpecificationProvenanceState` only when the
  fixed/allocated record key and `BusinessContentIdentity` still equal the entry: ordered
  literal segment bytes plus self-contained passive `(ID, kind, bytes)` identities for
  normalized content, or exact token ID plus exact UTF-8 bytes for source-copy content.
- The containing state's exact registry validator must resolve every passive tuple, but adding
  an unrelated literal in a later registry revision does not change an existing record identity.
- Fixed singleton keys come from their protected structural slots; all repeatable records carry
  their rendered ID label.
- A changed or new record loses inherited provenance and must be re-attributed from the
  persisted `ReferenceSnapshot`, explicitly marked user-authored through a validated
  acknowledgement, or blocked when reference support is mandatory; the next
  passive-registry/provenance/acknowledgement revisions are committed with the normalized
  spec/plan input.
- An edit after downstream canonical state exists is caught at the next gate by typed comparison
  with the specification stored in `PlanState`
  ([§24.3](24-workflow-state.md#243-gate-behavior)).

- `reference-context.md`, `plan.md`, `research.md`, `data-model.md`, contract views,
  `quickstart.md`, and `tasks.md` are never parsed as authoritative execution input.
- Completed `reference-context.md` renders each generated record ID with its effective
  claim-to-citation occurrence links from validated canonical lineage. Each citation
  retains its captured reference-state identity, source ID, block and span. The view adds
  no selection or stored authority. Original requirement IDs appear only when captured as
  validated source associations, never inferred from headings or claim ordinals. Pending
  views have no generated-record links or source lines.
- The engine loads their canonical IR, renders the expected bytes, and checks the view for exact
  equality.
- A modified generated view produces `GENERATED_VIEW_MODIFIED`; the engine may regenerate the
  view from canonical state, but never imports the edit.
- Review feedback is submitted through the review API/CLI and targeted to IR units.

Golden tests ensure byte-stable output for the same canonical IR. Where supported, generated views may also be marked read-only at the filesystem level, but permissions are only a usability guard; canonical-state authority is the security/correctness boundary.

- Because plan and task Markdown are projections, copying only those files does not preserve
  executable workflow state.
- Portability uses an explicit export/import bundle containing schema-versioned canonical
  reference/plan/task state, approvals when policy permits, and their views; the bundle contains
  no hashes.
- A repository may version-control `<paths.workflows>/features/<featureId>/` under an explicit
  policy.
- CI or a clone without canonical state may validate/display `spec.md`, but cannot execute
  plan/tasks from Markdown alone.

### 23.2 Workflow reruns and protected clarification files

- When any workflow is run again, it MUST completely overwrite all its existing registered
  replaceable output files at the same engine-owned paths with the newly validated output.
- Clarification forms the user has resolved (closed) MUST NOT be overwritten.
- Clarification forms the user has not resolved MUST be completely overwritten from current
  validated clarification state at the same registered paths, retaining their stable subject
  IDs.
- This is the shared engine rule for every workflow execution, including unrelated registered
  workflows; no workflow may opt out.
- Existing output files must not cause an append, merge with old output, skip, filename suffix,
  output-exists failure, or separate overwrite approval.
- Specify therefore overwrites `spec.md` and `reference-context.md`, including prior user edits
  to `spec.md`; it does not delete and recreate the feature directory.
- Validation and predecessor/review gates still apply before commit. A failed,
  blocked or invalid execution publishes nothing
  ([§12.8.1](12-model-boundary.md#1281-clarification-admission-and-candidate-failure-precedence)),
  and a clarification pause publishes ADR 0017's validated incomplete projection, never as a
  completed specification ([§25.2](25-publication.md#252-abandonment-and-reruns)).

- Unresolved-form replacement includes the complete question/schema/revision projection and
  controlled editable regions; an unsubmitted draft answer is not protected from replacement.
- Prepare questions under [§12.7](12-model-boundary.md#127-workflow-defined-model-operations)
  through the existing question/reason fields. The renderer formats prepared context;
  it never classifies source support, policy conflicts or answer equivalence. Its
  controlled-region template remains shared with parsing and protected-history readback.
- An unchanged subject or question is not permission to retain the old form.
- Reusing a clarification means retaining its identity and canonical history, not preserving
  unresolved file bytes.
- Reconcile current inputs first, render all writable forms for the owning workflow's complete
  clarification view set, and completely replace them through the clarification persistence
  exception, including when the execution ends in `needs_user`.
- An authority-resolved or cancelled audit form remains writable under its existing lifecycle;
  only user-closed forms have byte-preservation protection.

- User-closed clarification files under `clarify/` are protected inputs/history, not replaceable
  outputs.
- A controlled user-close submission establishes file protection independently of answer
  acceptance or current applicability.
- Before rendering or writing, capture and validate the registered forms and consume applicable
  validated answers.
- Preserve each user-closed file byte-for-byte, including its question, status, answer, and
  original revision fields.
- Accepting a valid close records the response and canonical lifecycle without rewriting the
  submitted file; canonical answer normalization never changes those file bytes.
- Pending, stale, or invalid close submissions are not permission to regenerate the form:
  reject/block without overwriting them.
- A regular file in `clarify/` whose name is not form-shaped is left alone (approved by the user
  on 15 November 2026, as ADR 0026 does for log folders): it is never opened, counted, changed or
  deleted, so a file browser's `.DS_Store` does not fail a run. A name is form-shaped when it is
  the stage letter `S`, `P` or `T`, two digits and `.md`, matched ignoring ASCII case, so `s01.md`,
  `S01.MD` and `S00.md` are form-shaped and fail like any other unrecognized form. A directory, a
  symlink and every other kind of entry still fail whatever its name. The cost: a misnamed answer
  such as `S1.md` or `S01.md.bak` is ignored, a name that only a Unicode case fold ties to a form's
  is ignored by the capture and refused by the writer when it would replace that form, and the
  number of ignored files is not bounded.
- Malformed or unrecognized form-shaped files also block rather than being removed during
  output replacement. A form that verifiably holds no submission (`requestedStatus: open`, with an
  answer region that is empty or does not begin `defer: `; `clarification_form.holding`) is neither
  malformed nor protected (approved by the user on 20 November 2026). When a record names it, the
  rerun overwrites it whether or not it matches the registry (ADR 0009), which is how a publication
  that failed after its forms is replaced. When no record names it, or there is no registry, the
  rerun leaves it in place and ignores it, and a later close of it stops every run, because no record
  can take its submission.

- Complete clarification view sets include retained user-closed forms; every unprotected member
  is rendered and completely overwritten on rerun.
- Validators distinguish a retained closed submission's original binding from the current
  registry revision and check it against its recorded accepted response, which is the sole
  durable owner of the exact bounded submitted form bytes and original binding.
- The view references that response; it introduces no second byte authority or fingerprint.
- A changed or missing protected file blocks; it is not silently recreated.
- Revalidate retained-file preconditions at commit so a concurrent user close cannot be
  overwritten.

- If a current required subject can no longer use its protected answer, preserve the file and
  response and block for explicit user direction.
- If the subject is no longer required, retain its user closure as history without reopening it.
- An open form of a conflict that an applied user answer dropped is closed by the engine as `resolved_by_authority` and
  rendered as its audit view, which is replaceable; a user closure is never closed this way
  ([ADR 0025](../decisions/0025-clarification-answer-authentication.md)).
- A rerun cannot automatically reopen it, replace its question, or allocate a duplicate ID to
  evade protection.
- Clarification refreshes retain their existing same-ID rules; they never make unresolved-form
  replacement optional.

- Replacement covers only the selected workflow's registered replaceable outputs.
- References, principles/configuration, application code, other workflows' outputs,
  selected-feature bindings, record identities, approvals, and immutable history retain their
  own authorization/lifecycle rules.
- Section 25 owns whole-workflow atomic output, abandonment, and a failed or interrupted
  publication.
