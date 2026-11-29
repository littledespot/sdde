# 16. Reference ingestion and normalization

Part of the [proposed design](../design.md#16-reference-ingestion-and-normalization), as amended by the
[accepted ADRs](../design.md#32-accepted-and-deferred-implementation-choices).

“Reference requirements in any format” is implemented as an extensible reader system, not as a promise to interpret arbitrary bytes. The invariant is that no reference is silently ignored.

### 16.1 Reader contract

[View the Reference reader contract sample](../code.md#reference-reader-contract).

Initial readers should cover:

- plain text and Markdown;
- JSON, YAML, XML, CSV, and other tabular data;
- source code and stylesheet formats;
- PDF;
- common office documents;
- raster images through deterministic OCR/layout decoders where installed;
- a declared opaque-binary adapter only when a purpose-built extractor exists.

- Encrypted, corrupted, unsupported, oversized, unreadable, or budget-terminated inputs produce
  explicit diagnostics.
- Traversal is capability-bounded by entry count, depth, time, and memory before decoding;
  readers are sandbox-bounded by source and decoded bytes, time, memory, blocks, pages, cells,
  and archive depth/count/expansion when an archive reader is enabled.
- Source and decoded byte totals also have corpus ceilings.
- The engine enforces each corpus ceiling with a revisioned reservation/debit ledger, so
  parallel readers cannot each observe the same remaining allowance.
- A decoder receives at most the lesser of its per-file limit and its committed ledger
  reservation and must terminate at that boundary.
- Adapters must terminate before a hard bound is exceeded; post-run telemetry validators are
  defense in depth, not the primary resource boundary.
- The built reader is the native `markdown_source_v1` reader, which keeps lossless UTF-8
  source ranges, not a semantic Markdown AST. Not built: the other readers and the probe/rank
  reader selection below. Its inventory, capture and decoding enforce 1,024 entries, depth 16,
  1 MiB per source, 8 MiB each for the source and decoded corpus, 1,024 blocks per file,
  16 KiB per block and 5-second phase checks. A block normally breaks at 64 lines and never
  splits a Unicode scalar, a CRLF or an eligible exact-value span (§16.3); such a span may
  defer the break but cannot exceed the block byte ceiling. These are source-reader limits,
  not model request-size estimates.

- Enumeration records every encountered regular file, hidden entry, and symlink before policy
  filtering.
- No configuration member enables symlink following (the closed configuration has no such
  member, §9.1): a symlink receives an explicit non-followed, blocked classification and its
  target is never traversed. Following reference symlinks is deliberately unsupported until
  a separate version defines containment, loop, depth, deduplication and accounting
  semantics.
- For an included regular file, the engine opens one no-follow descriptor, validates its
  metadata, reserves its reported length, and captures the bytes into a write-once state blob
  through that same descriptor.
- A changed identity/length, short/long read, special-file transition, or reservation overrun
  blocks the entry and requires fresh inventory; MIME sniffing, reader probing, decoding, source
  mapping, and citation validation consume only that immutable blob and never reopen the
  reference path, which closes the inventory/read time-of-check-to-time-of-use boundary without
  hashes.

- `ReferenceEntry` is a status-discriminated union: decoded/empty entries require media type,
  exact decoder version, blocks, and diagnostics; a decoded entry has at least one fully
  accounted block and an empty entry has none plus positive empty-file evidence.
- Excluded entries have no blocks, require an exclusion record, and forbid a fabricated decoder;
  unsupported and failed entries likewise have no decoded blocks and record only what was
  actually detected/attempted.
- Readability/source-size/source-capture/reader-selection/decode-budget rejection creates a
  `blocked` entry with the exact phase; a reader-rank tie is therefore representable and cannot
  vanish into manifest diagnostics alone.
- Corpus/traversal failures create manifest blocking diagnostics and prevent snapshot commit.
- In v1, an exclusion record contains only an exact compiled configuration-policy
  rule/reason/evidence binding with `actor: policy`; a preactivation user-acceptance event is
  not representable, so the user must update reviewed project policy and rerun.
- Any exclusion without that durable policy acceptance blocks `allEntriesAccountedFor`;
  blocked/unsupported/failed entries block under the default hardened policy.
- “Best effort and silently continue” is prohibited.

- Reader selection is deterministic and version-pinned.
- Configuration names exact `readerId@version` descriptors.
- Each descriptor declares a per-media-type integer rank, an integer probe threshold in
  `0..1000`, a bounded stable priority, and role `primary` or `fallback`; probe adapters must
  return an integer in the same domain.
- For the sniffed media type, below-threshold primary candidates are removed and the unique
  highest `(probeScore, mediaTypeRankForDetectedType, priority)` tuple wins.
- Fallback readers are considered only when no primary candidate qualifies, then use the same
  selection rule.
- A tie is `REF_READER_AMBIGUOUS`, not an ID-based arbitrary selection.
- Deterministic OCR may produce text and regions.
- Any multimodal or vision-model interpretation is not a reader: it must pass through the normal
  context/guidance/request/`InvokeModelAction`/closed-schema/citation/repair chain, with
  citations bound to image regions.

### 16.2 Stable ordering and provenance

- Enumeration retains no durable authority to later reopen a raw entry and does not claim an
  order.
- A reference path must decode as valid UTF-8 and normalize to an NFC workspace-relative path.
- Before sorting, the engine rejects any two entries whose normalized paths are identical or
  equivalent under the compiled active-host-plus-target portability policy; host enumeration
  order never resolves a collision.
- Collision-free files are sorted once by normalized Unicode-scalar relative path, then receive
  only run-local `ReferencePreactivationSession` source IDs for bounded capture/decoder joins.
- Decoded block proposals likewise receive provisional block IDs.
- These values are noncanonical, never model-visible, and never persisted.

- After preflight succeeds for the validated feature directory, the engine allocates the
  execution-local candidate `referenceStateId`, builds the canonical `ReferenceIdLedger`, assigns state-global
  source/block IDs in the same stable order, clones provisional blobs into the reference state's
  write-once namespace, materializes canonical source/decoded budget ledgers, and validates the
  total one-to-one `ReferencePreactivationIdentityMap`.
- These identities, blobs and ledgers remain private candidates until complete workflow
  publication or the explicit clarification persistence exception. No durable reservation
  precedes a model call ([ADR 0009](../decisions/0009-atomic-workflow-execution.md)).
- Only canonicalized blocks then receive chunks and source maps and may enter a model request.
- Each extracted claim must cite one or more real source locations.
- The citation validator resolves `(referenceStateId, sourceId, blockId, location)`, requires
  the location to lie inside the exact `ReferenceChunk` supplied to the call, and derives any
  exact scalar, such as an extractor-owned token citation's, only from the canonical captured
  blob and source map.

- The complete manifest, closed source/decoded budget ledgers, captured source blobs,
  decoded/accounted block bytes, identified chunks, source maps, unique `SourceCitation` ledger,
  typed extraction/reconciliation claim ledger, and `ReferenceContextIR` are persisted as one
  feature-scoped `ReferenceSnapshot` before `specified`.
- The snapshot records only reference-derived facts: every claim has one
  retained/superseded/duplicate/conflicting reconciliation disposition, with valid
  block/chunk/related-claim joins. The one exception is the claims an applied user answer kept
  (`answer_retained`, [ADR 0025](../decisions/0025-clarification-answer-authentication.md)): each is a
  retained model claim standing alone in a signal of its own, checked on load.
- It never stores a mapping to the current editable specification.

- Every citation ID must resolve uniquely to the same `referenceStateId` and a manifest
  source/location; every claim, signal, token, conflict, and provenance citation join is
  validated before commit and again on load.
- Every rendered context item is a `ReferenceSignal<T>` carrying its `signalId`, exact claim
  IDs, citation IDs, and typed content; open questions and preserved tokens use the same join.
- An unresolved conflict's clarification subject names its requirement kind, slot and unit kind
  and a source selector derived from the snapshot's citations, not stored in it: the normalized
  relative path and exact lines of each source its claims cite. No hash, wording, contract
  version or snapshot-local ID enters it. Each option's key names the
  lines one claim cites, and its label is that claim's quotation
  ([ADR 0025](../decisions/0025-clarification-answer-authentication.md), "The clarification
  subject" and "The answer to a conflict").
- Thus restart validation and targeted correction never rely on a global source list, digest, or
  prose similarity.

- Specification attribution is a separate versioned `SpecificationProvenanceState
  {provenanceStateId, revision, featureRequestStateId, referenceStateId, acknowledgementStateId,
  entries, claimDispositions}` because every specification is reference-backed and editable
  records can change without mutating the immutable snapshot.
- `entries` bind current specification record keys and canonical content identities to their
  origin.
- Reference-derived origins resolve against the required snapshot and derived feature-brief
  origins against the exact persisted `FeatureRequestState`; user-authored origins resolve an
  authenticated `SpecificationAcknowledgement` in the bound acknowledgement-state revision whose
  feature, record key, and canonical content identity all match.
- `claimDispositions` is a total current-specification projection: it contains exactly one entry
  for every claim in the referenced snapshot, and a `mapped_to_spec` entry may name only record
  keys present in the same provenance revision.
- A spec edit rebuilds this projection in the next provenance revision, so deleted or re-keyed
  records cannot leave stale mappings.
- Complete Specify and Plan outputs persist the normalized specification, reference-derived
  feature request, ID ledger, acknowledgement state, provenance state, and relevant
  reference/plan state together.
- Every `ImmutableContentHandle` is a capability to a write-once, snapshot-owned blob in engine
  state; restart validation reads that blob rather than mutable original reference files.
- Immutability comes from owned canonical state and access control; this provenance is not
  fingerprinting, and no content hash is stored or compared across stages.

### 16.3 Structured facts and exact tokens

- A model extraction claim is a category and a set of engine-issued source-line IDs; admission
  permits only the chunk's citable (non-blank) lines
  ([ADR 0036](../decisions/0036-source-quoted-claims.md)).
- The engine quotes each claim's cited lines as written. A run of cited lines, including uncited
  blank lines inside it, becomes one canonical citation range; it contributes the source's own
  bytes, Markdown included, trimmed only at its two ends and never where an end is a fenced code
  line, and separate runs are joined by a line holding `…` (ADR 0036 Decision 2).
- A claim that spans several top-level list items becomes one claim per item, and its cited
  lines outside every item become one claim per gap between items, each with the proposal's
  category (ADR 0036 Decision 3, [ADR 0038](../decisions/0038-record-claims-and-scenario-coverage.md)
  Decision 4).
- A quoted claim with the same category and cited lines as an earlier claim of its chunk,
  omission-repair insertions included, is that claim: the first is kept before claim IDs are
  assigned, and the raw response is unchanged (ADR 0036 Decision 3).
- Response admission rejects an initial extraction answer in which two claims cite a common line
  under different categories (`disagreeing_items`), and the existing bounded protocol correction
  resubmits it; an omission-repair insertion is not compared (ADR 0036 Decision 7).
- IDs are local to the immutable request's source/chunk scope.
- Each selectable unit preserves one original line, including its line ending, or the remaining
  line fragment at a chunk boundary.
- The engine derives exact bytes and all coordinates from captured source data; models supply
  neither quotations nor coordinates.
- Exact-token citations retain their finer extractor-owned spans.
- Canonical citation IDs are assigned only after validation.
- [ADR 0020](../decisions/0020-derived-exact-reference-lineage.md) governs only
  post-ledger typed-content exact selections, not these pre-ledger source ranges,
  token candidates or reconciliation token/citation identities.
- This shared source-selection contract applies to every workflow using reference evidence; it
  grants no semantic approval, file permission, or execution authority.

Where a parser can decide mechanically, the engine extracts facts before involving the LLM:

- JSON/YAML/XML key/value leaves;
- CSV headers/cells;
- CSS selectors/declarations and exact values;
- manifest dependencies/scripts;
- code declarations/imports;
- document headings/tables;
- explicit numeric values, units, and color literals where a format adapter defines them.

- Ordinary structured facts are supplied as evidence to the chunk's typed claim proposals,
  through which the LLM may classify their meaning as `business`, `design`, `technical`,
  `validation`, `implementation_assumption`, `open_question` or `scope_guard` claims, or
  return `no_feature_claim` for the chunk.
- Separately, only extractor facts whose closed descriptor marks them preservation-eligible
  exact values become `StructuredTokenCandidate`s.
- For those candidates the model supplies a semantic `PreservedTokenKind` for
  preservation. It may choose irrelevant only when the candidate's complete captured bytes do
  not appear in a literal run of a `business` or `scope_guard` claim's quoted text from the same
  chunk ([ADR 0024](../decisions/0024-native-exact-token-authority.md); ADR 0036 Decision 5).
  The comparison uses the already validated canonical quoted text, keeps byte distinctions and
  never crosses a passive or source insertion; classification repair and stored readback
  enforce the same predicate. A forced candidate's kind cannot remove its exact eligibility or
  its mandatory behavioral exact duty. The model never returns bytes, citations, token IDs or
  obligation IDs. Existing kind-specific checks remain.
- Exact source values stay as tagged raw-source scalars.
- Dedicated actions assign/build a preserved token and deterministic preserved-token claim.
- Downstream coverage validators require its derived obligation ID in planning and task records,
  and renderers emit the exact scalar sequence through deterministic Markdown escaping without
  Unicode normalization.

- The shared [extractor registry](../../src/domain/structured_tokens.zig) registers
  `markdown_inline_code_v1`, `markdown_fenced_code_v1` and
  `markdown_link_destination_v1`: raw inline interiors, fenced bodies and explicit
  inline-link destinations. A fenced body has no blank lines at its edges, because a
  blank line cannot be cited ([ADR 0036](../decisions/0036-source-quoted-claims.md)
  Decisions 1 and 5), and an all-blank body creates no candidate. Ordinary prose or
  quotation marks do not create candidates.
- Equal-length backtick runs delimit an inline interior; escaped or unmatched delimiters and
  code-block or HTML regions create no inline-code span. The source reader and the
  extractors share one bounded source-range parser.
- That parser does not claim a complete Markdown AST. Opaque
  code/HTML interiors do not create nested link candidates; ambiguous overlapping
  markup cannot mint overlapping identities. Other source syntax remains captured evidence.
- Candidates retain source coordinates, whitespace and line endings rather than
  Markdown-rendered or Unicode-normalized values. Syntax identifies form, not meaning:
  a fenced block may be required exact output or illustrative `code_sample`.
- Existing claim/citation joins revalidate extractor identity and exact source spans
  for live assembly and persisted readback, without a separate token registry.
- Eligibility is not relevance, semantic approval or an operational capability.
- The model classifies candidates whose relevance is not forced by the admitted
  chunk outcome; ADR 0022 constructs the forced cases and empty collections.
- Source partitioning must keep each exact span citable within its chunk or fail explicitly; it
  must never silently omit or truncate an eligible value.

### 16.4 Semantic extraction flow

This sequence is normative; an orchestrator must require the typed evidence from every named phase before advancing:

1. Resolve/contain the root and prove it is a readable directory. Build one noncanonical `ReferencePreactivationSession`, provisional source/decoded byte ledgers, and traversal capability; enumerate a bounded unordered inventory without following symlinks. No canonical reference, feature-request, source, block, blob, budget-reservation, or citation identity exists yet.
2. Validate entry count/depth/time/memory telemetry; validate every raw path as UTF-8/NFC/no-follow contained; reject host/target collisions; sort the collision-free set; then assign provisional source IDs from the session.
3. Classify every entry. Accept only configuration-backed exclusion candidates; for each included regular file open one no-follow descriptor, validate metadata/per-file size, reserve provisional source-corpus bytes, capture exactly once into a private immutable provisional blob, and commit the actual debit. A capture failure releases the reservation and creates a provisional blocked branch; only captured blobs proceed. Verify the closed provisional source ledger and aggregate ceiling.
4. Sniff and probe each provisional blob, select one exact reader, reserve the lesser of per-file decoded ceiling and provisional corpus remainder, bind that reservation into the sandbox budget, and decode to block proposals. Assign provisional block IDs and validate time/memory/decoded-byte/block/page/cell limits. Close every success/empty/failed/unsupported/blocked branch and the provisional decoded ledger, then validate total branch coverage and mandatory-corpus policy. No provisional identity is serialized, logged as canonical, or sent to a model.
5. Validate the selected target and keep the complete reference candidate inside the current execution. No reference-ID transaction, journal scan or recovered-feature prerequisite precedes canonicalization.
6. For each `ReferenceChunk`, use the configured [ADR 0016 composition](../decisions/0016-configured-json-response-composition.md#5-first-use-extraction): claims/outcome with citations, then dependent token classifications (native when forced under ADR 0022), then prompt-free native assembly. Keep source/token evidence in both requests where required. Validate the complete extraction proposal, every captured-blob/source-map/chunk-bounded citation, and exactly one preserve/irrelevant classification per supplied token candidate. The engine quotes claim wording from the cited lines (ADR 0036), then assigns/builds canonical citation/token/claim records only after validation; a preserved token deterministically produces a claim. Repair only the invalid `no_feature_claim` reason or classification unit; citations are bounded at admission and never repaired.
7. Record exactly one claims/positive-`no_feature_claim`/blocked outcome for every identified chunk. Positive empty is forbidden when any model or preserved-token claim exists. Validate the expected chunk set is complete, then derive each block's final status from all chunks; neither one successful chunk nor a file-level status can hide an unprocessed range. Only then build a decoded-entry candidate.
8. Merge identified claims into a per-document claim set. A compact reconciliation item retains the existing typed claim payload, claim ID, block/chunk IDs, canonical source citations and preserved-token references—not an ID without meaning. Reconciliation does not invent modality or subject/object identities absent from the extraction contract.
9. Reconcile bounded groups hierarchically: within document, across the documents in the selected reference directory, then across compact group summaries. The selected directory is the related-document set; no inferred affinity or filename priority applies. The workflow explicitly supplies `group-size` (at least two). Group in stable source/claim order, then in preceding-summary order; recursively group global summaries until one global partition remains. The bound counts immediate claims/summaries, not model bytes or tokens. Every summary retains total original claim membership, payloads needed to decide conflict, and citations. Empty accounted corpora have an explicit empty global partition, not fabricated claims.
10. Under [ADR 0022](../decisions/0022-native-reference-phase-handoffs.md), as amended by [ADR 0024](../decisions/0024-native-exact-token-authority.md), validate dispositions before requesting signals, and signals before requesting conflict explanations, which are not requested when no conflict group exists: the empty answer is the only admissible one, so the engine constructs it with no provider origin (ADR 0022 "Forced conflicts answer"). Native code supplies preserved-token retained/direct-duplicate entries by exact bytes and earliest original claim ordinal, so every distinct byte sequence is retained; source and semantic kind do not change byte equality, and every original identity, citation and obligation survives. Models dispose only extracted semantic claims. Token IDs are not model disposition subjects, relationship targets or conflict members. Each phase receives native validated prerequisite facts, bound to the exact current assignment. Models select semantic conflict groups once; native code expands reciprocal edges without transitive closure. Models explain conflicts through native group handles, without copying membership, one explanation and one conflict kind for each declared group (response admission binds the group IDs as exact members and corrects a repeat or an omission with the whole assignment; ADR 0022 "Conflict groups"). Native code adds mandatory singleton projections for every preserved-token occurrence, including duplicates. Summary semantic response order precedes native token statements in partition claim order; model local keys and token metadata are absent. Response admission binds one disposition to every assigned semantic claim and corrects an omitted or repeated one with the whole assignment ([ADR 0046](../decisions/0046-complete-dispositions-at-admission.md)); response admission also rejects a conflict group that lists a claim the response disposes other than `conflicting` and corrects it with the whole assignment (ADR 0046 Decision 7; a `conflicting` claim in no group stays a later block); full closed-proposal validation still requires authorized IDs, total dispositions, matching signal content and valid conflict joins, and a gap reaching it is an engine failure, not a repair target.
11. Build/validate the canonical claim ledger; assign engine conflict/signal IDs; and build canonical `SourceConflict`/`ReferenceSignal` records. Before anything reads them, apply each accepted conflict answer as the answered reconciliation ([`apply-clarification-answers`](actions/13-03-references.md#applyclarificationanswersaction-apply-clarification-answers), [ADR 0025](../decisions/0025-clarification-answer-authentication.md)), then validate reconciliation completeness. Current-spec claim dispositions refer to open-question signals by `signalId`.
12. Build the manifest from the ordered inventory and exactly one final entry variant per source; validate that every inventory entry and decoded block has a final accounting state, both budget ledgers are closed, every source map is complete, and every passive/claim/context join resolves. Assemble and fully validate the immutable `ReferenceSnapshot` candidate before deciding its next branch.
13. If source review establishes genuine behavior-changing source conflicts that remain unresolved, deterministically create or reuse exactly one conflict-bound `SNN` for every unique clarification subject (§16.2), render each conflict as a select-one form with one option per claim, keyed by the claim's cited lines and labelled with its quotation ([13.5](actions/13-05-artifacts-rendering-traceability.md#buildrequiredauthorityclarificationneedsaction-build-required-authority-clarification-needs)), and use one `SpecificationClarificationPauseEntries` variant to validate and publish under §§23.2 and 25 the conflict-bearing snapshot, current authorities, complete clarification-set transition, complete controlled-form set, reference view, and `spec_clarification_pending` state. Snapshot-local conflict/claim/citation IDs are binding data, not clarification subject identity or option keys. No completed feature brief or specification authority is persisted; ADR 0017 additionally publishes the validated incomplete `spec.md` projection alongside the pending state. A closed authenticated response is accepted in memory, applied only to the conflict of the same subject in a fully and independently recaptured successor reconciliation (step 11, §16.5), and published only with the run's own publication (ADR 0025); full accounting, set reconciliation, and snapshot validation run again. Otherwise generate/validate the specification, rebuild the current `SpecificationProvenanceState.claimDispositions`, and persist bootstrap-authority/request/passive-literal-registry/acknowledgement/reference/provenance/spec/views/workflow state with the complete successful Specify output.

`README.md` is flagged as an organizer for presentation, but its claims remain peer authoritative. A conflict with a sibling is treated like any other authoritative conflict.

**Summary coverage:** a summary's statement
membership union must equal its complete partition membership. Each statement still
selects a nonempty, unique subset of authorized claims and passes the existing
category, citation, exact-token and lineage checks. Combined, split and overlapping
statements are valid representations; repetition across statements is not itself
competing authority. Partition membership and disposition cardinality retain their
separate exact-set rules.

Only after every statement validates may the native summary projection collapse
exact duplicates through the shared typed-content equivalence owner. Equivalence
requires the same claim membership and equivalent validated content, preserving
source evidence and obligations. Keep the first equivalent occurrence in response
order, retain the original-to-surviving occurrence mapping and producer origins,
and allocate canonical identities from the normalized projection. The raw response,
candidate, stable repair occurrences, old values, revisions and retry accounting
remain unchanged. Invalid entries, different source occurrences and merely similar
or paraphrased text cannot disappear through normalization. Admission, history and
repaired candidates enforce the same coverage rule. This neither adds a
summary semantic reviewer nor proves supported meaning from coverage alone; it
authorizes no new coupled repair or continuation outcome.

**Summary carry-forward:** before requesting
a non-final summary, the workflow explicitly checks whether its nonempty partition
contains one current validated child with unchanged claim membership. Resolve that
child from canonical execution history and verify its projection, source evidence
and text-validation dependencies against current inputs. A stale or altered child
fails; it must not fall back to model summarization. Empty partitions, leaf
partitions and partitions with multiple children retain their model path; final
global reconciliation retains its semantic phase gates, a conflicts phase with no
group excepted.

For an eligible child, construct the parent's candidate natively and use the same
summary validation, identity allocation and construction actions. Recheck typed
content and exact tokens, preserve statement order, memberships and child lineage,
and allocate the parent's own canonical identities. The child's original producer
and repair provenance remain in history; the native parent records the child link
without a fabricated provider origin or inherited repair receipt. This is reuse of
validated content, not semantic approval or an additional persisted authority.

Conflict classification must distinguish incompatible source requirements from
compatible overlap, repetition, or different business/technical classifications.
Its existing summary must explain the incompatible meanings and cite their claims;
concatenating the claims is not an explanation. Reciprocal IDs, coverage and valid
JSON prove structural consistency, not semantic incompatibility. Source review must
check the classification against captured evidence before treating it as a missing
user decision; it must not assume the earlier model's conflict label is correct.

Source-preservation review may identify an established-source candidate omission.
Before generation, §22 permits repair
only when captured evidence identifies a unique defective producer and minimal safe
target. Repair extraction loss in extraction; repair reconciliation loss in
reconciliation. Preserve unrelated raw units, rebuild all dependent identities and
projections, and repeat full validation and support review. Diagnostic eligibility
and mixed finding selection follow [§12.8.1](12-model-boundary.md#1281-clarification-admission-and-candidate-failure-precedence).
Retain unlocalized findings while attempting other authorized targets; unresolved
candidate failures cannot be published as user questions. Only admitted missing
source decisions enter clarification.

#### False-conflict repair boundary

The existing omission-repair owner may replace one native-bound conflict group: the selected conflict record, its
group and the disposition entries of the claims no other record holds (its released claims), the one exception to
§22.1/§22.3's single-record boundary. A claim another record also holds keeps its disposition and its other relation;
native code re-derives its relations from the records that stand, and finds the replaced record by its claims, not by
a position. A record whose every claim another holds, a record nested inside a larger one included, releases none
and authorizes no repair
([ADR 0022](../decisions/0022-native-reference-phase-handoffs.md), amended 27 November 2026). Reconciliation labels
are candidate assertions, so authority projection records them as candidate defects. Source review establishes a genuine
gap, or native attribution localizes lost meaning to the record (loss location `reconciliation_conflict`); a positive
finding alone cannot clear an unresolved conflict record. A signal or conflict subject is offered no `candidate_invalid`
([§12](12-model-boundary.md#source-invalid-content-finding)), so a record the review dismisses is dismissed through the
finding that authorizes this repair.

Authorization requires exact claim/citation/source joins, current old values,
producing origins, candidate revision and source/policy dependencies. Reject a replacement
that names a claim outside the selected record, decides a claim another record holds or
names a group without a released claim; never widen it to the whole
result. Replacement retains that membership and cannot introduce external links;
response admission binds each group claim once, so an incomplete answer takes the
repair request's protocol correction ([ADR 0046](../decisions/0046-complete-dispositions-at-admission.md)).
Reusing existing mutation owners preserves unrelated records and their provenance.
The existing runner invalidates and rebuilds dependent signals, conflicts,
identities, coverage and support before publication; missing signals use the
`reference-signals` repair owner ([ADR 0033](../decisions/0033-generic-repair-operations.md)).
No new model call type, continuation policy or retry budget applies.

ADR 0022 retires signals that depend on changed dispositions, retaining unrelated
accepted groups, and retires dependent authored associations after signal
membership or meaning changes. Coupled conflict repairs select semantic groups once inside the authorized
membership; native code rebuilds reciprocal edges and explanation memberships.
YAML requests pending phases and repeats full validation.

The original claim set supplies a stable retry identity across conflict-ID renewal.
Retain that native witness with the candidate and review, not as persisted authority.
Only complete rebuilt validation and current positive evidence for the claims the repair decided again can
establish progress, so a claim another record holds, or that a later answer supersedes, never makes a finished
repair look unfinished; unchanged false conflicts remain recurring failures. Genuine
source conflicts remain actionable clarifications. Unsafe attribution fails as a
candidate defect; repair cannot invent source precedence or force a positive verdict.

### 16.5 Human correction without editing generated views

`reference-context.md` remains read-only, but its semantic extraction is correctable. A user submits discriminated `ReferenceFeedback` through the API/CLI against the current `referenceStateId`; each intent admits exactly one compatible block, chunk, claim, or token target. `ValidateReferenceFeedbackTargetAction` proves the complete discriminated join before any change.

- `reextract_block` loads the snapshot-owned block bytes, reproduces its chunking under the recorded workflow-operation/chunker contract (or diagnoses an unavailable version), assigns the new snapshot's chunk IDs, and uses the same configured extraction composition per reproduced chunk with bounded feedback. It requires exactly one complete assembled outcome per chunk and rederives the block status; no block-shaped model call exists.
- `add_claim` uses the existing selected-unit request/merge boundary only for the named chunk. Its output is exactly one `ReferenceClaimProposal` with chunk-bounded citations; it does not invoke whole-chunk composition or replace unrelated claims/classifications. Normal citation/claim validation, ID assignment, canonical build, reconciliation, and accounting apply. Generic feedback is never parsed into a canonical claim by an action.
- `correct_claim_classification` copies the existing canonical claim content/citations into the user-selected closed `newClaimKind`; `remove_claim` tombstones only the named existing claim. Neither intent invokes a model or accepts replacement prose.
- `correct_token` takes no model-authored replacement value: its required `replacementCitationId` must resolve to one exact scalar in the current snapshot, and the builder copies those captured bytes.

These feedback operations are not implemented; ADR 0016 defines their composition
compatibility. Persisted re-extraction must reject unavailable exact extraction
contracts under §12.7.

- A later correction conflict resolution may use the authenticated reference-feedback API; an
  initial behavior-changing conflict always uses its controlled `SNN` form.
- A form response is accepted in memory before refresh and published only with the run's own
  publication ([ADR 0025](../decisions/0025-clarification-answer-authentication.md), ADR 0009).
- The engine then reruns the selected workflow's target-context bootstrap, full no-follow
  preactivation/canonical ingestion of the compulsory selected directory, extraction, and
  reconciliation; it never resolves from retained old blobs alone.
- It builds the complete prior conflict-clarification subject set `P` from latest active
  registry revisions bound to the prior reference state and the complete current unresolved
  behavior-conflict subject set `C` from the fully validated fresh snapshot; on initial
  ingestion, `P` is the validated explicit empty set with an absent prior-state pointer.
- Both sets use the clarification subject of §16.2 as their key, are canonically sorted, and
  reject duplicate keys before reconciliation.

- `ReconcileReferenceConflictSubjectSetsAction` performs an exact merge join and nothing else.
- Equal keys form `P ∩ C`; unmatched prior keys form `P ∖ C`; unmatched current keys form `C ∖
  P`.
- A prior key is never paired with an unequal current key, even when each difference set has one
  member.
- A usable response in `P ∩ C` is compared only with that equal-key current conflict: its option
  applies when one current claim offers the same key and label, and only as
  [ADR 0025](../decisions/0025-clarification-answer-authentication.md) "What it applies to"
  allows (every claim a model claim of one kind, the kept claim in no other conflict, and a
  superseded claim's other conflicts as that section limits them), through the answered
  reconciliation (§16.4 step 11). An option no current claim offers that way, or an answer
  outside that limit, applies nothing, and the form stays protected and unused.
- An unprotected unanswered/stale equal-key entry refreshes the same `SNN`.
- If the required subject's protected user answer is stale, the shared Section 23.2 protection
  gate blocks before the set transition; it neither reopens the form nor allocates a second ID.

- Every `P ∖ C` entry has exhaustive absence proof: retain an existing user closure unchanged,
  or build the deterministic obsolete-subject authority resolution for an unprotected record.
  Built so far is only the closure of an open form whose conflict an applied answer dropped
  (`resolved_by_authority`,
  [13.5](actions/13-05-artifacts-rendering-traceability.md#refreshclarificationsaction-refresh-clarifications));
  any other prior subject absent from the run is retained, never inferred resolved (ADR 0025).
- Neither branch names a replacement subject.
- Every `C ∖ P` entry independently performs the global exact-key clarification lookup: an
  unprotected historical key reuses that ID, a protected user closure invokes the Section 23.2
  blocking rule, and exact absence permits a new `SNN` allocation.
- Allocation and resolution IDs are threaded in canonical key order through one prospective
  ledger that remains execution-private until the complete set transition, registry, views,
  reference snapshot, and workflow revision commit.
- If any builder or validator fails first, the whole candidate and prospective ledger are
  discarded; because no ID/path/form/log/diagnostic/model/adapter boundary observed the
  candidate, the unchanged durable ledger may deterministically reselect the same next ordinal.
- `BuildReferenceConflictClarificationSetTransitionAction` then assembles the complete
  intersection continuations, all obsolete closures, and all introduced openings.
- Its validator proves the partition coverage again and proves that, after applying the
  equal-key answers, the open subject-key set and open/submittable form-view key projection
  are each exactly the still-unresolved current conflict-key set.
- Closed historical views remain available for audit but are discriminated read-only views with
  `editableRegions: []`.

- When the expected open-key set is nonempty, prepare the complete clarification registry,
  controlled forms, current supporting reference authority and pending state under §23.2.
- Validate exact subject coverage and all protected-input preconditions before writing.
- An empty open-key set exposes no submittable form; retain historical closed forms and continue
  regenerating Specify in memory.
- Neither branch publishes an intermediate reference revision as a stage checkpoint.

- Exact subject equality is the only continuity rule.
- Hashes, wording similarity, list position, first match, singleton set cardinality or old blobs
  cannot reconcile different subjects.
- A race or stale authority invalidates the candidate; do not apply its answer or rewrite a
  protected form.
- No separate durable retirement or recovery transaction is introduced.

- A correction builds a new immutable reference candidate with owned captured bytes and valid
  provenance, never dangling prior handles or a reopened original path.
- Revalidate claim dispositions, citations, exact tokens, chunk/block/source accounting,
  conflicts, source maps and the complete snapshot.
- Clear or invalidate affected downstream authority through §24.5 and regenerate the feature
  brief, specification and provenance from the new snapshot.
- Keep these candidates private until complete Specify publication (§25), unless a genuine
  knowledge gap requires the explicit clarification output.
- Previously published project code is preserved.

Bootstrap changes with `earliestOwner: specify` and
`dominantImpact: reference_ingestion` use the same flow. Retain all classified
invalidation and logging-transition obligations; no candidate bootstrap handle
is persisted as a continuation. A failed write may leave already-replaced files,
but cannot establish new successful completion or bypass protection.

- Initial content grounded through the engine-held feature brief receives `origin:
  reference_derived_feature_brief`, the engine-assigned request ID, and the exact claim/citation
  union from the mandatory snapshot; it never pretends to be an independent user request.
- A later user-authored spec record that lacks reference support requires an authenticated
  acknowledgement event.
- The engine assigns the acknowledgement ID and persists the actor/authentication context,
  feature ID, fixed/allocated record key, exact `BusinessContentIdentity`, intent, and time in
  the next `SpecificationAcknowledgementState`.
- Only after its validator resolves that event may `BuildUserAuthoredProvenanceAction` record
  `origin: user_authored`; a caller cannot fabricate an acknowledgement scalar, claim, or
  citation.
- Project policy decides whether such records are allowed or whether re-attribution to a real
  snapshot claim/citation is mandatory.
