# Text-field composition

User-approved amendments to §§7.1, 17.3, 22 and ADR 0020 (field composition; native
exact values), as amended by [ADR 0036](../decisions/0036-source-quoted-claims.md)
(source-quoted claims and exact-value code delimiters),
[ADR 0047](../decisions/0047-engine-composed-primary-story.md) (the engine-composed
primary story), [ADR 0048](../decisions/0048-engine-derived-specification-title.md) (the
title is plain text outside this inventory) and the
[ADR 0016](../decisions/0016-configured-json-response-composition.md) packet-guidance
amendment (workflow-owned purposes). ADR 0019 records the debug-description/replay
serialization that retains their native witnesses.

## Native exact values

Current native request-eligible occurrences may contribute exact lineage `E`
beyond unchanged selected support `S`, and complete values use contextual
delimiters. [ADR 0020](../decisions/0020-derived-exact-reference-lineage.md#native-exact-value-recognition)
owns the immutable snapshot/request scope, raw-byte recognition, ambiguity and
repair bounds. There are no model-authored `exact_copy` choices and no ordinary
whole-word matching.

Model text uses prose strings, typing required exact values verbatim; allowed
passive/source references may still use the closed fragments form. No model-facing
type, codec or schema admits `exact_copy`. Native recognition runs before NFC or
other text normalization and constructs canonical exact segments only for current
eligible occurrences in fields whose exact role permits them. Every disjoint
occurrence retains its source identity and raw byte span. Overlap or competing
eligible identities rejects the entire field, without a partial usable result.
Canonical normalization must preserve those bindings: if NFC of unmatched prose
would create an eligible match absent from the raw response, admission rejects a
typed exact-value defect instead of publishing inconsistent canonical authority.

Both outer delimiters must reach actual field edges or pinned Unicode whitespace,
optionally through directly balanced enclosing quote/group wrappers and terminal
prose punctuation before a delimiter. Attached further text remains continuation,
independent of token kind. Opaque run edges beside passive/source references are
not field edges; internal whitespace may still delimit an occurrence. The shared
[boundary owner](../../src/domain/exact_value_boundary.zig) holds the closed
wrapper and terminal policy. Terminal punctuation and negation can remain
semantically ambiguous; matching proves no correct use or fulfillment. Eligibility
proves current occurrence authority, not semantic support, so model prose,
source-group selection and canonical exact lineage remain distinct typed states.

A prohibited field keeps matching bytes as prose without exact lineage. An
obligation-bearing field still requires valid prose composition: recognizing a
whole value cannot turn a reference-only value into behavioral explanation.
Generation, response admission/correction, fixed repair, canonical no-progress
comparison and coverage share the same owner. Repair
recognition precedes canonical comparison, with unchanged old-value, revision,
sibling, `S` and effective-evidence preconditions; a fixed repair scope cannot borrow
eligibility outside its owning unit's fixed `S`+`E` bound.

## Field inventory and insertion roles

One closed native field registry owns composition policy, mechanical issue
explanations and model-facing presentation. Field and record purposes are
workflow-owned packet guidance
([ADR 0016](../decisions/0016-configured-json-response-composition.md)
packet-guidance amendment), which the native builders place. Initial authoring, protocol correction, all repair
routes and collection coverage consume the same policy. A field
has `required | optional` prose and a `prohibited | incidental |
obligation_bearing` role for each insertion kind. Presence of prose is mechanical
evidence only; its adequacy, support and actual use of an inserted value remain
semantic judgments.

| Declared fields | Nonblank prose | Exact-copy role | Passive/source roles |
| --- | --- | --- | --- |
| Brief description; AC When/Then and, where held, Given; visible outcome; edge given; functional requirement, business rule, non-goal, prohibited behavior | Required (an AC Given may be omitted; a held one is nonblank) | Obligation-bearing | Passive incidental; source prohibited |
| Brief goal; entity-applicability basis; assumption; clarification question | Required | Prohibited ([below](#exact-copies-only-where-they-can-carry-an-obligation)) | Passive incidental; source prohibited |
| Primary story: the engine's join of quoted business claims ([ADR 0047](../decisions/0047-engine-composed-primary-story.md)) | Required | Incidental: an exact value may occur, but discharges no exact-copy duty | Passive incidental; source prohibited |
| Entity name | Optional: supplied insertions may express an identity label | Incidental | Passive incidental; source prohibited |
| Extraction and reconciliation business and scope-guard text | Required | Prohibited: preserved-token records carry exact-value identity separately | Passive incidental; source prohibited by their business-text contract |
| Extraction design, technical, validation, implementation-assumption and open-question text; no-feature-claim reason; reconciled versions of those meanings and conflict summary | Required | Prohibited: preserved-token records carry exact-value identity separately | Passive and source incidental |

**Presence follows the selected schema.** The rule a request shows for a field is built
from the selected response schema's declaration of its property, not from the field's
policy. A required property's rule says to write nonblank prose. An optional property's
rule says "Where you write this field, write nonblank prose…" and never says text is
owed, so it can't contradict the schema or the packet guidance that let the property be
omitted (an acceptance criterion's Given, [ADR 0038](../decisions/0038-record-claims-and-scenario-coverage.md)
Decision 3). Presence is the declaration of the leaf's own property: an optional or
nullable container around a required property is not consulted, and an array's items and
the root are present wherever they are written. A leaf that the schema declares in several
places is optional only where every place leaves its own property optional. The identity
label's rule reads the same either way. Whether an optional property is written stays the
model's judgment under the workflow's guidance; a written value is held to the same
composition checks as any other text.

Extraction claim text in these rows is the engine's quote of the claim's cited source
lines, as written, in one literal ([ADR 0036](../decisions/0036-source-quoted-claims.md)); the
same field policies validate it. The no-feature-claim reason is the only
model-written extraction text.

Generated specification fields lose the Markdown code delimiters (equal backtick runs)
directly around a recognised exact value, because the engine delimits exact values itself
(§23).
Where an exact copy is allowed (obligation-bearing or incidental) the value becomes one;
where it is prohibited the value stays text. Removal is checked against every eligible
value; if it would change the recognised values, every delimiter in that text stays. Extraction and reconciliation text keep theirs. Nothing
else in the text changes ([ADR 0036](../decisions/0036-source-quoted-claims.md)
Decision 6).

An incidental occurrence (in an entity name or the composed story) retains its exact
lineage and rendering but cannot satisfy behavioral exact-copy coverage. Coverage credits
only an occurrence in an obligation-bearing field whose composition validated. Display
equality never creates an occurrence outside the current native exact-occurrence scope and
recognition policy. Entity names are the sole field allowed to omit prose, and they and the
story are the only fields with an incidental exact-copy role; no workflow, filename,
provider, model or fixture creates another exception. This is not a fragment-count
restriction: several legitimate identity components retain their normal lineage and
semantic checks, without satisfying behavioral coverage.

## Exact copies only where they can carry an obligation

The descriptive fields of the inventory's second row prohibit exact-copy insertions; prose
remains required, and passive and source roles are as listed.

- **Presentation follows the role.** These fields' projected schemas, guidance and
  offered choices contain no exact-copy insertion. Passive references remain
  permitted, so the native prose-presence check still applies. Where the selected
  contract permits no insertion kind, its schema offers only literal text forms;
  native admission still checks that prose is nonblank, a requirement no schema can
  express. A literal the model types there is ordinary prose: it creates no occurrence,
  lineage or coverage, and display equality never supplies one.
- **Admission.** Admission, protocol correction and every repair route reject an
  exact-copy insertion in these fields as a prohibited insertion, through the same
  owners as other prohibited insertions.

Native wire-type declarations bind each returned text leaf to the registry. The
shared schema owner projects its permitted insertion alternatives for initial
requests, protocol corrections and repairs. Guidance lists only leaves present in
the actual selected schema, including clarification questions when that schema
permits a clarification response. It identifies the fields that may use each
insertion kind; exact-copy catalogues and token-only source-group choices are
offered only when a returned field can use them. Original source evidence remains
available under its separate evidence contract. Model-visible projection does not
change the immutable native packet used for assignment and retention checks.

There is no whole-field raw-literal-to-`exact_copy` coverage reconstruction.
Missing coverage without an independently supported, composition-valid target
returns the existing typed blocked outcome. The engine does not invent prose,
infer occurrences from display equality or add a model assignment to escape it.

## Wire syntax and the source-occurrence exception

The codec's closed string-or-`fragments` form declares model text. Native field
metadata additionally identifies plain-string clarification questions in selected
review/repair responses, without classifying strings by their names or content.
An insertion object, or a complete `fragments` object, written inside its prose is
a protocol error, including across adjacent prose fragments. Ordinary JSON in
unrelated string contracts is unaffected. Recognition uses the closed grammar, not
a keyword or substring ban on braces, JSON or the word `exact_copy`.

The exception is an exact byte occurrence of that complete grammar object in
the current captured original sources. Whitespace and escaping inside the object
are not canonicalized for this comparison. Guidance, derived claims, earlier
model responses, matching display values and sibling candidates do not qualify.
Native request metadata retains the original-source witness across composition,
correction and repair; it is not a provider tool or additional model capability.
Current debug descriptions retain that witness for exact diagnostic replay.
Canonical text normalization preserves the exact bytes of these source-backed
wire-object spans while NFC-normalizing surrounding prose through the existing
normalization owner. Admission and repair comparison use that same normalization;
the exception cannot admit a value that later fails the re-parse of `spec.md` solely
because the engine rewrote its source literal.

Rejection never converts prose into an insertion or changes its bytes. Native
validation enforces the same rules when a canonical value bypasses wire decoding. A prose-required value containing only insertions is a typed
`reference_only` composition issue, rejected and corrected
[as a unit](#composition-defects-are-corrected-as-a-unit) at response admission.
Recognition can make the model's own typed text one exact value, so in a field whose
exact-copy role isn't prohibited the issue's correction names an exact source value as
well as a supplied display reference as what can't be the whole text; other fields admit
a bare value as prose, and their correction names only the reference (SPEC01,
7 November 2026).

Stored clarification state can undergo structural loading before reference
ingestion supplies the current original sources. Its engine-owned questions must
pass the same source-aware policy before refresh, rendering or publication,
including retained records. This does not grant applicability from structural
loading, add persisted source witnesses or permit rewriting protected forms.
User answers retain their separate input contract.

## Composition defects are corrected as a unit

- **Detection at response admission.** The composition rules of this contract
  (required prose, prohibited insertion kinds and wire syntax) are checked when a
  model response is admitted, using the native wire-field bindings that map each
  returned text leaf to its registry field. One rejection reports every violating
  field of that response, each with its concrete pointer and typed reason
  (`reference_only`, prohibited insertion or embedded insertion syntax).
- **A statement the owner deletes is not judged.** In a records response, a defect in the
  text of a statement record that
  [ADR 0038](../decisions/0038-record-claims-and-scenario-coverage.md) Decision 5 deletes
  natively (every claim taken, every exact value held by another record) is not
  reported, whatever its reason: the record never publishes, so no correction is spent
  on it. Admission and the records validator apply one rule, `statement_ownership`, to
  the response's claim lists and the exact values recognized in its text (bookkeeping on
  IDs and exact bytes). A requirement, a record holding the batch's only copy of an exact
  value, a record whose text holds a value that can't be identified (ambiguous,
  unrecognizable, not a valid scalar in a field that can hold an exact copy, or, at
  admission, an explicit insertion), and every defect outside a deleted record's text are
  judged as before; the payload-schema check still judges the whole response.
- **Correction uses the existing protocol-correction owner.** The rejected response
  goes through the same bounded protocol correction as other admission failures. It
  retains the active assignment, schema, eligible catalogue and retry allowance, and
  presents the complete original request with the typed reasons. No new correction
  allowance, route or model call is added; exhausting the existing bound ends in its
  existing typed outcome.
- **Every response type is covered.** Generation units, extraction, reconciliation,
  clarification questions and repair responses all apply the rule at their own
  admission and correct through their own request's protocol-correction bound.
- **Unit repair never receives composition defects.** There is no
  composition-specific repair presentation or parallel path. Repairs for other
  defect kinds, and their `unchanged_repair` exhaustion, are unaffected. A composition
  defect can still arrive when a statement admission exempted (above) loses the holder of
  its exact value to a repair that rewrites that record's text; unit repair refuses it as
  `InvalidSpecificationRepair`.

## Repair and reporting

Other diagnostic kinds keep their structured unit-repair presentation and exact
native old-value, revision and dependency witnesses for compare-and-swap; every
replacement uses the same per-field schema projection and response admission.

After exact active-permit, old-value, revision and dependency checks, canonical
replacement equality identifies no progress for that same defect key. The shared
comparison joins adjacent prose fragments and applies that canonical text
normalization only to declared model-text fields, retaining every insertion's
identity and order. Exact old-value/dependency preconditions remain byte-exact;
progress comparison cannot weaken compare-and-swap or infer semantic equivalence.
The shared runner returns typed exhaustion with reason `unchanged_repair` and the
actual completed count. The exact active permit retains its latest admitted
allowance owner, whether a model-request node or a separately bounded merge node;
exhaustion uses that owner's recorded operation, limit and count. A new
authorization cannot borrow an earlier authorization's admitted attempt. The runner
discards the tentative delta before application: no new candidate revision,
invalidation, semantic review, resolved authority or publication follows. It
preserves charged sends/tokens and makes exhaustion terminal for the current key.
A new target or foreign permit cannot borrow that decision. A changed repair takes
[§22.5](22-repair.md#225-merge-and-revalidation)'s impacted and full validation under its
normal limits and publication gates; no new allowance is granted.

Harness admission-escape reporting, including `first_native_rejection` and the
admission audit, is defined in [the E2E harness](../harness/e2e.md#retained-results).
It reruns these composition and wire owners and grants no workflow authority.

Offline tests must cover the complete field inventory, legitimate in-sentence and
identity insertions, source exceptions, wire syntax, all repair paths,
coverage and unchanged-repair exhaustion. Replay uses retained authentic outputs
as untrusted input to current admission, never as current workflow authority.
Passing proves mechanical enforcement, not semantic quality or useful completion.
