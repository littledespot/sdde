# Z_SPEC01 — Implemented SPEC01 items

Implemented SPEC01 items ([convention](README.md)): what each changed, its owner, its keep
decision and any rule a later change must follow. Measurements, run-by-run evidence and
earlier versions of these records are in git history. Earlier completed SPEC01 work (Q1, Q2,
Q3, Q4's first attempt, Q6, D7.1, D11.1/.2/.4/.5, DE6, T1, T5's measures) is
`fixes/Z_FIX06.md` at git `194e29a`; Q10b D10.2, reverted in full with D13.1 (ADR 0023:25-28),
is there at git `388438e`.

## Q2b D2.3. Dispositions complete at response admission (ADR 0046)

**Committed in `194e29a`; kept 1 November 2026** (user: "apply best recommendations"). ADR 0046
records the decision and mechanism: admission rejects a dispositions answer that omits or
repeats an assigned claim (`missing_member`, `duplicate_member`) under the request's retry
limit; the request the model receives is unchanged. Defect class: lost source requirement
(hello-world's UTC claim, lost when the dispositions insert repair answered `duplicate`).
Evidence: `evaluations/d23-12/measures-set.json` (12 of 12 published; the correction never
fired, so "not enough evidence"). Open follow-ups: SPEC01 Q2b.

## Q13 D13.1. Post-generation reviews removed

**Committed in `2b3dc8b`** (user, 1 November 2026: "apply best recommendations"). The
decision and what it removed are ADR 0023's removal amendment (0023:25-42).

## Q7 D7.4. No engine code span where the text already delimits an exact value

**Committed in `340261e`; its terminal-punctuation exception withdrawn 16 November 2026** (user,
1 November 2026: "implement Q7 D7.4."; 16 November 2026: "yes as per recommendations"; ADR 0036
Decision 6 records the authority). D7.4 is not a punctuation rule (AGENTS.md "Prose heuristic").
`delimitedByText` (`specification_projection.zig`) gives an exact copy no code span when only
literal text touches it and that text is directly one balanced pair from the closed wrapper
table (`exact_value_boundary.zig`), whatever the copy ends in; passive values keep their span
(23-rendering.md §23.1). The exception for a copy ending in terminal punctuation left every
development-case value doubled (4 of 6 closing-set runs), so it was withdrawn: the model's bytes
show whether the final punctuation belongs to the value. No request carries the projection's
spans, so a request freeze before and after is byte-identical. No scripted scenario quotes an
exact copy (SPEC01 T3).

## Q7 D7.2. ADR 0045 withdrawn

**Docs only, 3 November 2026** (user: "apply recommendations"; ADR 0036 records it): ADR 0036
Decision 6 stays; ADR 0045, accepted but on hold and never implemented, is withdrawn and its
file deleted (git `388438e` keeps it).

## Q13. Inline source lines

**Committed in `6e543e6`** with the D12.1 + D16.2 change set (Q13 changes no request). User
decisions, 1 November 2026: "the claims associate with the AC, FR and EN should be placed after
each AC, FR and EN"; file and lines only, one line per item, with the source file and merged
line ranges computed from the item's claims and their citations; several files join with "; ".
- **Change:** each AC, FR and EN record in `spec.md` shows those lines (23-rendering.md §23.1,
  F0100 §5.6). The live projection and the reference-context snapshot share one trace
  (`traceRequirements`, `specification_projection.zig`); `source_coordinates.lines` turns a
  citation span into its lines, and `specification_markdown.zig` renders and parses the line.
  An AC or FR line follows a blank line, because a two-space line directly under a field
  continues that field.
- The lines reduce no scored defect class; they make each record's links visible to the human
  reviewer (SPEC01 H1). Proof limit: SPEC01 T3.

## Q13 D13.6. A non-existent integer ID is corrected with the rejected value and the allowed set

**Implemented 14 November 2026.** Decided 1 November 2026 (user: "the review repair should check that the
claim exists, if the claim supplied by the LLM does not exist then is should attempt to get the LLM to repair
with guidance on the error"); approved 12 November 2026 (user: "yes, update documentation, do not make any
code changes": 22-repair.md §22.6 amended); code go-ahead 14 November 2026 (user: "recommendation
accepted"). Implementation and mechanical checks only; semantic benefit not demonstrated (it has never fired
live, so no set can measure it). Defect class named: none scored (run completion).
- **Change:** an `enum_mismatch` on an integer enumeration (every claim, signal, line, group and link ID a
  model supplies) is corrected with guidance ending `"rejected":N,"allowed":[...]` beside the existing
  locator. A string enumeration and every other reason keep their correction, and the explanation text is
  unchanged. One `rejected` per correction, the first out-of-set value; `allowed` is the whole set, never
  truncated.
- **Owners and rule:** `Diagnostic.rejected` (`model_schema_diagnostic.zig`; part of `eql`, copied with the
  value) is captured at admission by `validateValue` (`model_payload_schema.zig`, the integer-enumeration
  arm). `allowedIntegers` (`model_schema_projection.zig`) returns the compiled node's own set, borrowed, in
  schema order, keyed on node kind and never on a field name or producer. `model_protocol_retry.build` emits
  both and refuses any other pairing (`ModelRequestAssociationInvalid`). A moved ID changes the diagnostic's
  identity, so it resets the repeated-correction notice (22-repair.md §22.6).
- **No persisted contract changes, no version:** reports copy only a diagnostic's reason and path, so the
  report, step event, baseline, call-diagnostic, provider-compatibility, request-debug, replay and
  prompt-column contracts and the event registry are unchanged, and the retained v19 runs stay readable. The
  request debugger records a correction as opaque content and needs nothing.
- **Request projection** (§2.10): `evaluations/request-projection/d136-before` (the e5-final tree's) and
  `d136-final`, 1,635 files each. The manifest and the 135 first requests are byte-identical. Eight
  corrections differ, exactly the scripted integer-choice corrections (scenario 058 calls 0009 and 0010, 061
  call 0004, 062/0006, 063/0007, 064/0007, 082/0008, 083/0008), each only by the appended `rejected` and
  `allowed` members; a read-only script checked each value and set against the request's own rejected
  response and schema. The step trace is identical to `e5-final`.
- **Tests:** `model_payload_schema_test.zig`: admission captures the integer a response gave (`3.0` and `-1e0`
  forms too) and only for an integer enumeration's mismatch; `eql` differs on it and `copy` keeps it; every
  correction is checked against the schema's own `enum` at its pointer and the response's own value, and the
  fields are absent for a string enumeration, a type mismatch, an integer range, an array length, an unknown
  variant and a duplicate or missing member; schemas with different sets give different lists; a retry that
  takes the first allowed value is admitted; the pairing guard. `checkCorrection` runs the real correction on
  a signal row, a citation-line row and the `claim_ids:[999]` row of the real generation schemas
  (`specification_generation_test.zig`) and admits a corrected body. The Spec driver asserts every scripted
  `enum_mismatch` correction, and the main integration matrix proves at least one ran (`choice_corrections`).

## Q12 D12.1. Records requests receive no unpublished drafts

**Committed in `6e543e6`; kept with D16.2 on 2 November 2026** as part of the D12.1 + Q16
change set (user: "keep D12.1 + D16.2"; not kept alone, user: "the above recommendations are
approved"). Only the entities unit receives an earlier draft (the brief); records authoring and
repair packets receive neither the brief nor the entity decision (`specification_session.zig`;
17-specify.md §17.3). Effect: FR equal to an unpublished draft fell from 9 of 18 publications
to 0 of 15 (p = 0.004); alone, it raised unsupported addition and restatement
(`evaluations/d121-measures-set.json`).

## Q12 D12.2. Generated fields take obligation strength from one owner

**Committed in `388438e`; kept 3 November 2026** (user: "apply recommendations") under
AGENTS.md's one owner per instruction, although its Keep if wasn't met as written.
`generation.context.json`'s `business_value`, bound to every generation and specification-unit
repair request, owns "preserve source-backed conditions, obligations and obligation strength.";
the record purposes and `records.prompt.md` carry no copy. Story weakening fell 8 of 15 → 1 of
9 (p = 0.093); the story's remaining modes motivated ADR 0047.

## Q16 D16.1 and D16.2. Requirements own their claims (with D12.1)

**Committed with D16.2 in `6e543e6`; kept 2 November 2026** (user: "keep D12.1 + D16.2"),
D16.2 amending D16.1 after its set failed the publication guard (SPEC01 §2 rule 1's recorded
exception). ADR 0038 (Decisions 2, 3 and 5) records the rule: requirements own
their claims; a partly taken statement is `shared_member`, a wholly taken one a native
`repeated_statement` delete; FR, BR, UO and PB need a scenario. Versions:
`model-request-debug/v16`, `spec-e2e-report/v14`, `baseline-acquisition/v11`. Evidence:
`evaluations/q16-measures-set.json`, `evaluations/d162-measures-set.json` (Keep if not met:
restatement 4 → 3, "not enough evidence"). The native delete first fired on 3 November; the
report then listed only some deletes (fixed: T8 below).

## Q19 D19.2. The engine composes the story (ADR 0047)

**Committed in `f6ef0f6`; kept 7 November 2026** with D12.3 (SPEC01 §2 rule 3's recorded
exception): no story defect in the 12 adjudicated runs since, against 7 in the D12.2 reference's
9 publications. ADR 0047 records the decision and mechanism (`compose-specification-story`,
`src/domain/specification_story.zig`; no story model call; `no_story_requirements` and
`story_not_admissible` block). The story prompt, the generation schema's story variant, the
`authoring-guidance` corpus and the old authoring-associations `scorecard.json` are deleted
(user: "YES"). Motivation: before ADR 0047, 26 of 30 weakenings since 29 October were in the
story.

## Q12 D12.3. The story leaves pre-generation source review

**Implemented 7 November 2026** (user: "apply recommendations", then "yes, advance both"; ADR
0047 Decision 5); kept with ADR 0047 (SPEC01 §2 rule 3). Not yet exercised live: no run since
ADR 0047 has reached source review. `specification_authority.projectRecords` no longer seeds the
story; the story's required-authority policy, slot, clarification question and packet-guidance
purpose are deleted. Defect: `2026-11-02T09-15-31Z` ended `workflow_invalid` when readiness
filed the story purpose as a `candidate_omission`. **Q12 closed 7 November 2026.** Not
recommended: a typed obligation-strength field (07-domain-representations.md:142 forbids a
duplicate modality field; making it matter needs a word check or engine-rendered modal text).

## Q8 D8.3. One piece of evidence is one claim

**Implemented 7 November 2026** (user: "i accept recommendation", then "implement D8.3",
accepting the preflight's resolutions a–f; then "fix the issues", making an insertion that adds
no claim an unchanged merge). The rule is ADR 0036 Decisions 3 and 4 (16-reference-ingestion.md
§16.3; the 13-03 action text). Owner: `reference_extraction_text.appendDistinct`, used by
extraction text validation and `reference_extraction_repair.Omission.merge`; the merge reports
`changed = false` when its insertion adds no claim. Defect: `2026-11-07T06-11-33Z-6897…`'s five
identical extraction claims, which the story repeated five times. Every offline request is
byte-identical, so the proof is the accepted and rejected owner tests. Semantic benefit is not demonstrated: no
live run since has duplicated an extraction claim.

## Bare-value `reference_only` correction

**Implemented 7 November 2026** (user: "fix the bare-message failure"); **kept 12 November
2026** (user: "yes", to recording it kept). No set could measure it: it has fired once live (8 November,
`2026-11-07T20-44-15Z-9273…`, uncommitted tree), changing nothing, since all three records attempts returned the
same bare outcomes and the run exhausted its retries, so the keep rests on the mechanism. Native recognition makes text that is exactly a source value one
exact-value node, so a prose-required field holding only it rejects as `reference_only` (ADR
0036:156-158). The field registry's explanation (`text_field_policy.referenceOnly`) is derived
from the exact-copy role: where recognition runs it says an exact source value or supplied
display reference may appear within the prose but cannot be the whole text; elsewhere it names
only the reference (text-field-composition.md amended). No new reason, `Issue` member or report
version; correction text only (D4.1 extension). The sent correction bytes are pinned only at the
owner, since no scenario reaches this correction.

## E10. Alias, string kind, dead code, principles section, stale comments and start rule

**Implemented 8 November 2026** (user: "implement E10", "remove dead code", "apply best
recommendation", "implement then"). No published-output defect class (contract violations in
the closed decoders, dead code and stale text). No request, report member or state change
beyond those named.
- **Alias:** `parseOutcome` (`validate_workflow_definition_schema.zig`) matches a closed
  spelling table, so `needs_user` and `end.needs_user` reject as
  `WorkflowDefinitionSchemaInvalid`; fixtures author `needs-user`. `end.more` is rejected by the
  compiler, which `smoke.zig` pins (14-orchestration.md:93-94).
- **String kind:** a `[]const u8` member never decodes from an array of byte values. The engine
  decoders use `strict_json`: `decodeAuthored` for a document a user writes (a member with a
  default may be omitted, a present member keeps its wire kind, a defaulted optional is absent
  or a value and never `null`) in `engine_config_decode.zig`; `decode`, which requires every
  member, for `llm_provider_document_decode.zig` and the clarification-state parser. So
  `reasoningEffort` is a string when present and `null` rejects (F0001; ADR 0039:84-86 is the
  precedent). An architecture rule (`architecture_test.zig`) forbids a typed `std.json` decode
  in the action, adapter, application and composition layers. The harness and build tools that
  read their own reports were not swept.
- **Dead code:** the principle-citation validator and the principle registry's selection and
  guidance functions, with their tests. 22-repair.md's principle-citation diagnostics sentence
  is removed (SPEC01 §8 "Design–code conflicts").
- **Principles section removed** (user: "if it unused and brings no value then remove it"): the
  `principles` configuration section, `principle_policy.zig` and the category fields;
  `specification-state` moved to v22, and a `principles` member rejects as unknown. Amended:
  ADRs 0015, 0023 and 0041, 09-configuration.md §9.4, F0001, the schema, the example config and
  the dependent contracts. **Consequence:** the tools that decode a retained run's copied config
  with the closed decoder (`e2e-measures`, `e2e-call` and the baseline tools) no longer read
  runs whose configs carry the section; their evaluations and measures under `evaluations/`
  stay. `adjudicate-spec` decodes no config.
- **Text:** stale comments and the `/evaluate-e2e` start rule in `cli.zig`, `report.zig` and
  `acceptance.zig` match AGENTS.md "Testing expectations"; "The harness makes no judge call." is
  pinned and kept.

## Repeated statement text is not judged

**Implemented 8 November 2026** (user: "yes as per recommendation"); **kept 14 November 2026**
(user: "the above recommendations are approved"); offline only, no request, report or state version. The
keep rests on the mechanism, the offline proof and the native deletes that ran in the HEAD set (thirteen), the
Q22 set (nine) and the Q14 b3 set (ten), all helpful, with no guard failing; the original failure hasn't
recurred, so a benefit on the target defect isn't demonstrated. Defect class: run completion (a loan-renewal run exhausting the
records retry limit on `reference_only` for a bare outcome that repeated another record's
value). `statement_ownership.zig` is the one rule for which statement a batch deletes; payload
admission (`shared_member`), the session's delete, the records validator (`inspectRecords`,
`repeated_statement`) and the composition check use it. A record whose value can't be
identified is never deleted and holds no value for another; requirements, the only holder of an
exact value, and partly taken, untaken or unnamed records stay judged. ADR 0038 Decision 5 and
its consequences, text-field-composition.md, 22-repair.md,
12-model-boundary.md, 17-specify.md and F0100 record it. Proof: accepted and rejected cases at
the rule, admission, composition check, validator, replay and a scripted run, and a parity test
that every exemption at the wire is a validator delete.

## H1. Adjudication and `spec-e2e-report/v15`

- **Decided 3 November 2026** (user: "yes", to "should the evaluator's rubric scores decide acceptance instead of
  your record?"): the `/evaluate-e2e` skill writes each published run's `spec-adjudication-record/v1` from its
  rubric scores and applies it with `zig build adjudicate-spec` (AGENTS.md "Testing expectations"; ADR 0034 and
  design/harness/acceptance.md amended). Only the user triggers or approves the skill (AGENTS.md states the
  rule).
- **Decided 3 November 2026** (user: "YES", "YES approved"): a run's first adjudication under a skill version
  counts (R8, design/harness/acceptance.md).
- **Adjudicated 3 November 2026** (user-triggered `/evaluate-e2e`, skill `af394020…`): the D12.2
  set's publications and the first six ADR 0047 runs (`evaluations/e2e/<run>/`,
  `evaluations/adjudications/`). `2026-11-02T09-15-27Z-d2ee…`'s applied decision reads
  `admission_evidence_invalid`, from a harness bug since fixed, while its record scores `critical_failed`.
  **It stands** (decided 20 November 2026, user: "update the documentations with the above
  recommendations"):
  - the first record under a skill version counts and no later one under that version is applied
    (design/harness/acceptance.md:87-90);
  - the run directory is gone, and only the build that made it reads its v14 report (e2e.md:583-585);
  - the run fails either way, and it is in no reference set.
- **v15, implemented 7 November 2026** (user: "implement items 1 and 2"): `spec-e2e-report/v15`
  and `baseline-acquisition/v12` carry ADR 0047's source-catalogue reasons and `issue`, the
  publication reason `adjudication_required`, and an admission audit that accepts no story
  subject. Retained v12–v14 runs stay readable only by the build that made them. The
  supplied-spec evaluator's decision (`evaluation-report/v8`) and the baseline's
  useful-completion state (`baseline-score/v4`) keep their own `human_adjudication_required`.

## T7. One evaluator version per comparison

**Rule:** a keep or revert is decided only on a reference scored in the same evaluator version
(SPEC01 §2 rule 5). Skills `af394020…`, `0b552067…`, `1d66d882…`, `3c74781e…` and `185b9bc6…`
count as one evaluator:
- `0b552067…` and `1d66d882…` changed no scoring rule (user, 7 November 2026: "approved"; 8
  November 2026: "recommendations accepted for 1 to 6", which also treats the one divergence,
  a missing refusal scenario scored in `728d…` but not `fa03…`, as evaluator variance);
- `3c74781e…` added the title ruling (SPEC01 §7 H1; decided 8 November 2026, user: "recommendations
  accepted for 1 to 6"), a new scoring rule; the reference was re-scored under it on 9 November 2026
  (`evaluations/e2e/<run>/`), no title in it drops a value, and its re-score records stay unapplied
  (`adjudication-record.3c74781e-unapplied.json`, SPEC01 §2 rule 12);
- `185b9bc6…` (user, 9 November 2026: "Once, same evaluator, no re-score") files a defect in an
  edge case's linked Then once, on the criterion (ADR 0038 Decision 7); no reference run has an
  outcome link.

**`43c04100…` follows `3fe52a92…`** (user, 20 November 2026: "R3: YES", on the advisory R3 of the
`2026-11-20T07-4*` and `07-5*` evaluations): a requirement's designed shape (its story quote, its one
record and its one bound criterion) isn't `restatement`. Those evaluations scored that shape as
restatement in loan-renewal (`organization` 3 in all three runs) and not in hello-world (4 in all three).
The ruling changes only `organization`, never an accuracy class, so the accuracy counts that decide keeps
(SPEC01 §2 rule 6) read the same under both versions and no reference is re-scored; `organization`
isn't compared across the change. The six evaluations and their applied records stand.

**`8b7e48b1…` follows `2b3fb8de…`** (user, 29 November 2026: "implement the recommendations", on the
recommendation to declare it the same evaluator, which also gave the divergence reading and the re-score trigger below): the skill's section 2 scoring runs in a fresh-context, Read-only
`rubric-scorer` agent, one run per scored document, and the session no longer scores. No scoring rule changed, except
that "Text published identically in two runs gets the same defects and scores in both" became "Score text from its
content alone, so identical text earns identical scores", which a scorer that sees one document can apply. As with
`0b552067…` and `1d66d882…`, a divergence is evaluator variance, and no reference is re-scored. The effect of the
scorer's context on scores wasn't measured. An accuracy-count class that moves, in the first set scored under
`8b7e48b1…`, in a case the change under test doesn't target, is the signal to re-score the reference.

**`8bfc3cd3…` follows `fece255e…`** (user, 29 November 2026: "implement the above recommendations", on the recommendation
to write the story-quoted ruling into the skill and re-score the three runs it named; a scoring-rule change, so not a
same-evaluator declaration). `fece255e…` is HEAD's file and differs from `8b7e48b1…` only in two section 6 lines
(reversing those two hunks on HEAD's file gives the file at `c6fd193`, which hashes to `8b7e48b1…`, so the scoring steps
are byte-identical). SKILL.md §2 states the new ruling; its authority is the Q21 closure (SPEC01 §3) and ADR 0047 Decision
1, and coverage maps a story quote (`specification_coverage.zig:104-108`). Filing the story-only shape as a minor
`ambiguity` against `clarity-testability` and `organization` follows the evaluator's 22 and 23 November practice, not an
earlier user ruling. The ruling had stood only in SPEC01 §3, so the isolated scorer couldn't apply it. **The re-score
trigger fired:** scored under `fece255e…`, both 22 November hello-world runs whose records call named one claim
(`09-04-25Z`, `09-06-47Z`) filed two `lost_source_requirement` each, where their `2b3fb8de…` evaluations filed none (89.29%
and 85.71% became 82.14% each), and the committed-build run `2026-11-28T22-20-38Z` had filed the same two (75.0%,
`threshold_failed`). Under `8bfc3cd3…` all three score 89.29% and pass, with lost 0 and two story-only `ambiguity` each (the
evening run also keeps its wording `ambiguity`, the "typing" echo). The evening run's new adjudication,
`evaluations/adjudications/adjudication-ed604f7e…`, supersedes the one under `8b7e48b1…` (acceptance.md:95-96); the earlier
directory is kept as evidence. The other eight runs of the evening set filed no `lost_source_requirement`; they were not
re-scored and keep their `8b7e48b1…` scores. The reference's records are `adjudication-record.8bfc3cd3-unapplied.json`
(their run directories are gone), beside `adjudication-record.fece255e-unapplied.json`, which keeps the pre-ruling scores as
the divergence evidence. **Cost, disclosed in the recommendation:** the story-only shape no longer reaches the accuracy
counts or the SPEC01 §2 rule 6 guard. Its signal is an `ambiguity` defect charged to `clarity-testability` and
`organization` for a requirement stated only in the story (the `ambiguity` count also holds wording ambiguities), and
those two scores. No measure reports records-call claims offered against named (`measures.zig` has no such field); the
deterministic check is R1 of that evening evaluation, a Decision not built. Recommended: record the shape as a rule 6 watch
item, with its effect size, before a set that includes hello-world.

**Readings made rules, 3 November 2026** (user: "YES"; in SKILL.md §2): a link defect costs
nothing beyond its content defect; a repeat that gives a requirement's value states it, one that
gives none is a summary; a weaker restatement in a checkable outcome also costs
`clarity-testability`; several minor additions stay minor; repeating the source's own wording,
or an outcome without its verb, isn't weakening. `e2e-assistant-evaluation/v4` records
`skill_sha256` and gives each defect a `basis` (`link` or `content`).

## T3. A duplicate record is deleted in the scripted matrix

**Implemented 8 November 2026** (user: "implement then"); test-only. The scripted records fault
`.duplicate_record` (`spec_generation_driver.zig`) repeats the first functional requirement
exactly; the run publishes with no correction, and no batch keeps two records of equal content
(`workflow_tests.zig`, beside D16.2's `shared_statement` scenario). Open parts: SPEC01 T3.

## T3. The story restatement and the reference-text repair route in the scripted matrix (built 19 November 2026)

**Decided** 19 November 2026 (user: "implement next item", then "implement T3"); test-only. ADR 0038 Decision 5's `restatement`
rule had unit coverage only. Two scenarios, `story-restatement-business_rule` and `-non_goal`, follow
`split-claim-once` in the `scenario_stops` group (`workflow_tests.zig`, so no earlier scenario changes its name). The scripted records
generator's `story_restatement` option (`spec_generation_responses.zig`) leaves the first group's first story-quoted
claim without a functional requirement and offers, in order, a record of that kind holding the admitted story's own
text (read from the session, not written out) and an outcome naming the claim. Both runs publish with the restating
record gone, the outcome and the other claim's requirement kept, no repair request, and the driver's counter
(`story_restatements`) showing the record was offered. **Why differential:** the baseline generator gives every record
the group's whole claim selection and every claim a requirement, so ADR 0038 Decision 5 deletes a story-equal record as
well, and the end state is the same whichever rule fires. The rule's name is read nowhere outside the domain. Here no
requirement names the claim, so Decision 5 would keep the first record that names it and delete the later outcome, and
the published batch tells the two rules apart; the first batch keeps per-record claims for that (`own_claims`). The runs
use the equal-criteria sources with `.chosen` edge cases, which pair the claims into groups of two. **Proof:** with
`restatement` disabled each run fails at `story-restatement-kept-record` (a record of the restating kind survived),
checked once for each kind, while no earlier scenario noticed. A freeze beside one without the two runs differed only
in their two directories and `manifest.json`; every other request was byte-identical. **Not covered:** the rule's other
single-statement kinds (`assumption`, `prohibited_behavior`) and a restatement whose evidence the story doesn't cover
(unit tests only).

**The reference-text repair route** (`authorize-text-repair` to `text-repair-release` in `extract-references`) had unit
coverage only: the reference-ingestion fixture's rejected reasons (`unbound`, `unknown_literal`) end `.invalid` before
it. The scenario `text-repair-reason`, last in the `scenario_stops` group, gives the feature a notes source and a
stories source, and the notes source must sort first because the generator's first chunk is the first source in path
order. The scripted generator's `defective_reason` option answers that chunk with a no-feature-claim reason holding a
control character, which response admission accepts and the text validation rejects as an invalid scalar. The route
runs and its one repair request is answered with a valid reason, the extraction validates again and the run publishes.
In this fixture a reason naming a path is accepted, and an unknown passive literal never reaches the validation:
admission corrects it first. **Proof:** with the merge no longer applying the repaired reason
(`reference_extraction_text_repair.zig`), the scenario fails (retry limit at the repair's request, the candidate still
rejected as an invalid scalar) and no other integration test does. Making the route unreachable in the shipped workflow
fails the load of every test that runs it, so the workflow compiler already guards the wiring. A freeze beside one
without the scenario differed only in its directory and `manifest.json`.

## T2. Tests compare with the owner of model-facing text, not a copy (built 19 November 2026)

**Decided** 19 November 2026 (user: "implement E1 then T2"). The tests and fixtures that copied model-facing English
or checked its absence now derive the text from the code or resource that sends it, so a wording change at the owner
fails no test and a wrong wiring still does. About 25 of the record's 32 lines were real prose copies in seven files;
the rest were identifiers or structure. Owners: the retry module's `repetition_notice` and
`missing_final_text_explanation` (`model_protocol_retry.zig`; the notice was an inline format string); `Diagnostic.explanation()`
for schema and decoder rejections; `Constraint.descriptionFor(scope)` and `description()` for packet rules
(`reference_reconciliation_diagnostic.zig`); `selectedGuidance` and `guidance` for field guidance
(`text_field_policy.zig`); `ValueChoices.correction` (`specification_provenance.zig`); the shipped packet guidance through
`test_fixtures/packet_guidance.zig`; and `insertion_requirement` and `correction_requirement` for an entity-membership
repair (`specification_repair.zig`). **Production edits:** the two retry constants and the two repair requirements, each
the old literal moved into a `pub const` its consumer now reads, nothing else.

**Deleted, not replaced:** the phrase pins "identical response" (the rule is that the notice doesn't claim byte identity,
which an absent phrase can't enforce; the notice's count of 1 on a confirmed repetition and 0 otherwise is the guard that
remains), "same projection kind" and "native code" (the test `no rule text the model reads carries engine vocabulary`
already bars "native" and "projection kind" in every rule text), "Assess policy compliance" (named nowhere in the
repository), and the phrase checks on `protocol.prompt.md` (the test compares the prompt with the one the correction carries).
"Together, the statements must cover every assigned claim ID" and
"Every retained claim must appear" narrowed to the owner's full sentence, which no longer detects a reworded leak. A check
that an explanation names the guidance objects it sends the model to (`exclusive.`, `equal.`, `agreement.`) replaced the
per-reason word list.

**Renamed:** dumps r35, r36, r37, r40, r41 and fix002 to what they hold (`summary-protocol-request`,
`global-protocol-failure` and `-recovery`, `alternating-missing-recovery`, `brief-request`, `false-conflict-questions`
and `-recovery`); the tests, comments and fixture headers named R21, R22, R35, R36, R42, R46, D1 and Q17; and the
matching `build/test_run_inputs.zig` entries, whose orphans (`d1-review`, `r42-recovery`, `r43-recovery`,
`principle-citation-*`, `chunk13-admission-`, `chunk18-stack-request-*`) went. **Proof:** a freeze beside one taken before
the first edits printed nothing under `diff -r`, manifest included; a freeze after the repair constants carries both
requirements in the same scenarios and calls as the retained `q22-final` (four insertions, two corrections). With the
repair constants swapped, the identity-label guidance branches equal, or an explanation that no longer names
`exclusive.`, the three assertions that replaced a deleted pin fail, and no other test does. The `contract-reviewer`
found no blocker and four minor defects, all fixed: three assertions weakened without an owner-derived substitute and
five copies or pins the sweep missed. **Not done:** the harness-facing reason in `request_debugger_test.zig`, which no
model reads. **Leftovers built 20 November 2026:** the 18 measurement dumps are gone: the driver's `measurement_prefix`
and the writer it fed (`spec_generation_driver.zig`), the 11 assignments in `workflow_tests.zig`, and the matching
entries of `build/test_run_inputs.zig` (a listed location that no test names is dead weight in the reuse key). Nothing
read them: no source, script or design file named them, and the request-projection freeze is a different writer. The
step trace (`workflow-step-trace/v1`) stays: it is the structural-equivalence record the records above name. The copies
under 25 characters were swept with a scratchpad scan over every string literal of one or two runs in the test sources
and fixtures, against the corpus the detector uses (the freeze's guidance, protocol prompt and schema strings, and the
workflow assets). None of what matched is model-facing prose: it is YAML and JSON syntax (`steps:`,
`use: request-model`, `"const":"business"`), JSON pointers, schema member names (`maxItems`) and arbitrary container
values (`source meaning`), so nothing changed. The scan is by literal, not by meaning: a short copy split across
literals is not seen. **Proof:** the integration suite and the freeze run pass without the dumps, and `code-heuristics`
reproduces the 19 November T5 counts. **T5 retaken 19 November 2026** (table under
E5): T5.1 `tests_copying_model_text` 19 to 10, all single-word absence literals. The retry notice is now an exact span of
the freeze's guidance, and T5.6 `model_text_outside_owner` counts 15 in 4 files against 12, two of them the retry
module's constants: a measurement effect, not new model text.

## T5. Brittleness counts

**Committed in `93476e7`.** `zig build code-heuristics -- --freeze <dir>` writes them to the
`brittleness` member of `code-heuristics/v2` (`build/code_heuristics/brittleness.zig`). Latest
counts: the table under E5 below (19 November 2026, after T2); when they are due: SPEC01 T5.
- **Definitions** (approved 1 November 2026; exact matches only):
  - A is every `.md` and JSON string value under `design/workflows/`, whitespace-collapsed.
  - M is production literals outside tests, of 3+ whitespace-separated runs, whose decoded
    bytes occur in a freeze's `guidance` content parts, `protocol_prompt` or `schema` (the
    schema's decoded strings included), and whose collapsed bytes A lacks.
  - Literal roles are syntactic: a direct argument of `eql`, `startsWith` or `endsWith`; a
    direct argument of `indexOf`, `lastIndexOf` or `indexOfPos`, which is an absence
    assertion when compared `== null`; or the `.bytes` value of a `DefinitionId`
    initializer. An initializer is a typed declaration, a `return` from a function
    returning `DefinitionId`, `DefinitionId.parse` or `DefinitionId{…}`, or an anonymous
    `.{ .bytes = … }` argument at a position where a function of that name takes a
    `DefinitionId`. A value chosen by a `switch` inside it counts as its value.
- **User decisions, 1 November 2026:**
  - The freeze is read strictly by `request_projection.Projection` and `Manifest`, without
    a version check, because the freeze has none.
  - M reads only `guidance` parts, as decoded values; `src/test_fixtures/` isn't
    production.
  - M takes T5.1's 3-run minimum. Without it, about 80 JSON-schema keywords count.
  - T5.1 counts an absence assertion only when A or M holds its literal.
  - T5.4 is counted by hand, because the compiled Spec graph needs the composition root's
    native assembly.
- **Limits:** a comparison through a helper isn't a direct operand
  (`reference_reconciliation_stage.zig:87` compares `definition(stage)`). A name routed
  through a local before `.{ .bytes = name }` isn't counted
  (`reference_reconciliation_repair.zig:324-327`, `specification_repair.zig:267-269`).
  Argument positions match functions by name only. Short absence literals match A by
  substring (`"id"`, `"$defs"`). The "native code" diagnostic texts reach requests only in
  `user` parts, so they aren't in M.

## T6. Structural counts in the measures

**Committed in `f6ef0f6`** (SPEC01 §2 rule 4, H6.1; widened 3 November 2026, user: "Yes, count
them"). `measures.structure` (`test/harness/e2e/measures.zig`) reads each response through the
production envelope parser and counts records by kind, the entities `disposition` and entity
count, a `claims` response's claims by `category` or `no_feature_claim`, and every
`{"fragments":[...]}` object, with those inserting no reference apart; wire names come from
their owning types, and an unknown kind or category counts apart. Run measures keep every call
(`e2e-measures/v2`); the set summary (`e2e-measures-set/v2`) pools each request's last attempt;
`e2e-call` trials record the same structure (`call-diagnostic-report/v3`). Baseline:
`evaluations/t6-baseline/`.

## E6. Producerless rejection reported as a harness error

**Committed in `dac4c4c`.** A `no_feature_claim` chunk that a source-omission repair turned into
a claim had, by rule, no `preserve` classification origin, which the shared `attribution()`
mapped to `missing_response` (`harness_error` `MissingProviderEvidence`). The validator names
the rule (`producerless`, missing entries only) and `attribution()` gives `candidate`
(contract 27); a lost origin on a duplicate, unknown or forbidden entry still rejects. Open
parts: SPEC01 E6.

## E6. Lock failures report their own code

**Implemented 8 November 2026** (user: "recommendations accepted for 1 to 6"). No
published-output defect class (a wrong failure code in the feature log); no request, report or
state change. `acquire_feature_log_stream_lock.zig` fails with `LogLockTimeout` only for
`LockUnavailable` and with `LogSinkFailure` for every other sink error (an exhaustive switch in
`Action.execute`), and its `stop` gives each one's log code, `LOG_LOCK_TIMEOUT` or
`LOG_SINK_FAILURE` (13-09-logging.md; codes in F0002 §6.4); the feature log runner and the retention runner call
it. The cancellation half is the next entry.

## E6. Cancellation under the feature log is the run's cancellation (built 19 November 2026)

**Decided** 8 November 2026 (user: "recommendations accepted for 1 to 6"); **approved** 19 November 2026
(user: "yes, and implement E6"), with the amendments to ADR 0032, ADR 0026, contract 27, §14.9 and §14.10,
13-09 and F0002. **Defect class:** a terminal state reported as another (AGENTS.md "Keep failed, blocked,
cancelled and completed distinct"). No published-output defect class: nothing supplies a cancellation status in
production (SPEC01 §10 C28), so the outcome is proven only by fixtures, and no quality benefit is claimed.
**Built:** the feature-log sink port carries `Cancelled` (`operation_error.zig`), the log outcome and a new
`Stop` carry `cancelled` beside `blocked` (`feature_log_stream.zig`), and a cancellation under the lock, while a
segment is read, appended, closed or pruned, or while the sink's directories are opened ends the run `cancelled`.
It has no `LOG_*` code, emits no emergency line and releases its lock. A cancellation during segment creation or
rotation is reported as one too, but see "Not done" for the torn segment it can leave.
- **Adapters:** one owner of the mapping per boundary replaces the `SinkFailure` sites that wrapped an Io call:
  `feature_log_file.sinkFault` and `flushFault` (about 26 calls), `feature_log_directory.storageFault` (about 6),
  and `log_output` for the console mirror write. About 11 validation `SinkFailure`s stay. Recovery no longer
  reports a cancellation as `CorruptStream`, and a read the reader gave up on shows its cancellation in
  `reader.err`. The five filesystem adapters, the sink's activation, the historical stream and `requireExactName`
  in `directory_access.zig` (a directory open's `realPathFile`) map it.
- **Actions:** the seven sink actions and the console action pass `Cancelled` on, each with an exhaustive `switch`
  over the sink's closed error set, so a new sink error forces a decision.
- **Application:** child-binding results split so only the steps that touch the sink can be `cancelled`
  (`SinkOutcome`); the orchestrator and the retention, finalization and policy-transition coordinators carry it;
  the event capture returns a `Stop`, and `Rejection.logStop` is the one place a stop becomes a `logging` or
  `cancelled` rejection (about 21 pipeline-runner sites). The model-exchange capture holds one typed `stopped`
  state, a capture failure or a cancellation, and a cancelled prompt capture ends the call `cancelled`.
- **Stale stream state:** a cancellation can land after a row's or trailer's bytes were written (a flush, the
  console mirror), leaving the file ahead of the runner's cached stream state; finalization then failed its size
  check and the run ended `blocked`. A cancelled persist or close now drops that state (`Runner.dropped`), the next
  persist recovers it from the bytes, and finalization recovers a dropped stream under its lock before closing it,
  as after a crash (`feature_log_runner.zig`, ADR 0032 "Cancellation mapping"). Production finalizes once, so what
  matters there is the recovery of a stream a cancelled persist dropped; that a cancelled close drops its state too
  is the runner's own contract for a caller that closes again.
- **Every stream is closed:** finalization closes the prompt stream even when the event stream's close stopped,
  and reports the first stop; an activation whose prompt prepare stops closes the event stream it opened, since
  that run is never finalized. Both apply to a failure as to a cancellation.
- **Decided with it:** a cancelled log step emits no emergency line; finalization still runs after it. In
  finalization a cancellation never replaces a logging failure and a later logging failure replaces an earlier
  cancellation; when finalization's own log step is cancelled, a rejection the run already had is replaced by
  `cancelled` and kept as its first cause, a run already cancelled stays as it was, and a capture failure stays
  whole. A lock that cannot be released after a cancelled step is a logging failure of its own; retention keeps its
  first stop.
- **Proof:** a request-projection freeze after the change is byte-identical to one taken before it
  (`diff -r` empty, manifest included; 145 scenarios, 1,969 calls); `zig build test-integration` 134 of 134;
  26 new tests (2100 to 2126 repository tests) with a new `src/test_fixtures/cancelling_io.zig`, a real
  filesystem `Io` that cancels the nth call of one operation class. Through the real adapter it drives the lock,
  recovery, segment creation, append, flush, close (by flush, stat and write), the run-history scan, retention, the
  console mirror and the sink's directory check, and for an activation every directory open, create, `realPathFile`,
  access, read and stat (each ends activation `cancelled`, never blocked), and every durable flush of a run through
  to its finish (each ends `cancelled`). Segment rotation is driven only through a fake sink. Each mapping and
  state rule above fails a test when removed: the shared mapping, the recovery and reader-cause mappings, the
  `realPathFile` mapping, the dropped state of each stream, the finalization recovery, the runner's `stopped`, the
  orchestrator's release on a cancelled append, `Rejection.logStop`, and the runner's capture-cancel check.
- **Not done:** a cancellation that lands
  between creating a segment and writing its header leaves a torn segment, which recovery refuses
  (`feature_log_recovery.zig` rejects an empty or header-less current segment), so that run's finalization fails and
  it ends `blocked` as it did before this change. **Decided no** (user, 19 November 2026: "apply recommendation"):
  current-run recovery doesn't rewrite a torn last segment; ADR 0032 "Cancellation mapping" records the limit. A
  non-cancel failure after a row's bytes were written (a flush fault; a console fault since "C3 console failure")
  leaves the same stale cache, and its run ends `blocked` anyway. A stream's cache is a `?StreamState` beside the `dropped` set, not one
  per-stream value. Hand-written `Canceled` mappings outside the sink boundary stay as they were
  (`feature_log_history.zig`), as do the `else =>` arms over closed sets in `feature_logging_runtime.zig` that this
  change didn't add and the inferred error set of the run-history scan. A cancelled request capture is accounted
  like any cancelled provider call. The scope was wider than the record's estimate of about 35 sites and 9
  consumers, one contract throughout.

### Cancellation outside logging

Built 19 November 2026 (user: "yes", to amending ADR 0031's runtime-status rule so that an operation's own
`Cancelled` ends the run `cancelled` while the runtime still reports active).

- **Defect:** the filesystem and system adapters a stage reads or publishes through reported a cancelled `std.Io`
  call as their port's ordinary fault (`FeatureInputUnavailable`, `InvalidToolchainSource`, `OutputWriteFailed`
  and the like), and the runner ended such a run `operation_failed` unless the runtime had itself stopped.
- **Change:** `Cancelled` is in the error set of each read port (feature input and workflow state, feature
  directory, reference directory, reference corpus, principle, toolchain authority and reference state identity)
  and of the workflow output port. Each adapter maps a cancellation at its `Io` calls and keeps every other fault as it was,
  by a local helper over `directory_access.isCancellation` (the random draw tests its own closed `Io` error set).
  `directory_inventory.zig` and `file_access.zig` carry
  it for the adapters above them, `prepare_toolchain.zig` converts a source's `InvalidToolchainSource` to
  `InvalidToolchain` and a `Cancelled` to `Cancelled`, and the runner reports an operation's `Cancelled` as a
  cancelled run (`workflow_pipeline_runner.zig`, after the runtime-stop check; ADR 0031 "Cancellation").
- **Found by the sweep:** a std file reader that is not given the file's size stats the file itself and swallows a
  cancelled stat, so the read succeeded and the cancellation was lost. Every reader that already holds the observed
  size now passes it (`File.Reader.initSize` in `file_access.zig`, `toolchain_authority_source.zig`, and the log
  readers in `feature_log_recovery.zig` and `feature_log_retention_store.zig`, which E6 had left with the same gap).
  Startup configuration readers run before any runtime exists and are not part of this.
- **Proof:** `cancelling_io.sweep` cancels each call of one operation class in turn on a real directory and requires
  `Cancelled` from the cancelled attempt and success from the rest. `src/adapter_cancellation_test.zig` sweeps the
  feature directory inspector, the feature input and workflow-state readers, the reference inspector, enumerator and
  capturer, the principle reader, the toolchain readers and the random draw (the `Io` fixture gained `stat_file` and
  `random_secure`); `workflow_output.zig` sweeps a full publication (open, create, access, stat, read, truncate,
  write and sync); `feature_log_layout_test.zig` now sweeps file opens, stats and reads of activation as well; the
  runner test covers an operation's `Cancelled` under an active, cancelled and deadline-exhausted runtime; the
  toolchain stage test covers each source step. 2126 to 2135 repository tests. Breaking each adapter's mapping, the
  toolchain conversion or the runner rule, and restoring the log recovery's unseeded reader, each failed a named test.
- **Not done:** a cancelled write in the publication leaves what a failed write leaves (the adapter's header: no
  journal, no rollback): the files already replaced stay, and a file created for the write stays, possibly empty. The
  workflow state is the last file written, so its bytes are on disk only if its write completed before the
  cancellation landed (a cancelled sync or verification read leaves them). The run ends `cancelled`. The sweep
  asserts the returned error, not the disk.
- **Open, found in review:** the adapters' helpers take the failed call's error as `anyerror`, as the `catch return
  error.X` they replaced did, so an allocation failure under a publication recheck is reported as `OutputChanged`
  or the port's fault (`principle_source.zig` passes it through); a failing-allocator case and a shared mapper over
  the closed `Io` error sets would close it. The stages that only propagate a port's `Cancelled` (`prepare_inputs`,
  `prepare_reference_evidence`) have no test of a port-originated cancellation, only of the runtime stop. The
  harness oracle (`test/harness/e2e/oracle.zig`) reports a `Cancelled` from `file_access.capture` as an unreadable
  artefact; nothing in the harness cancels.

## Next 6. An entity is a name and its groups (ADR 0038 Decision 6)

**Implemented 8 November 2026** (user: "Entity lever … is yes and approved", then "yes to all
decisions"); **kept 9 November 2026**, with Next 8, on the HEAD set (user: "approved" to the keep
rule). Defect class: entity-field defects, a meaning or relationship that restated a requirement
and lost, weakened or added to it (5 in the 6 reference runs). ADR 0038 Decision 6 records the
mechanism and versions; the engine renders the statements that share a group (§23.1).
- **Keep rule** (9 November 2026): lost requirements per loan-renewal publication no higher than
  the reference's 3 over 3 publications, and all six runs publish.
- **Result** (HEAD set, SPEC01 §1): loan-renewal lost 0, all six runs published and passed,
  entity-field defects 0; thirteen native repeated-statement deletes, all graded helpful. The
  no-data entity in hello-world (`invented_or_restating_entity`, a minor scope defect the lever
  doesn't target) was in 2 of 3.

## Next 7. The renderer escapes only the bytes Markdown reads as markup

**Implemented 8 November 2026; kept 9 November 2026** (user: "apply recommendations"). Defect
class: `rendering_artefact`, a backslash before ordinary punctuation (`renewed\.`,
`Hello\, World\!`). The owner is `literal`/`escape` in `src/domain/specification_markdown.zig`
(:370, :375) and §23.1's closed table. No request changes. Kept on guards and mechanism, like a
hygiene phase (SPEC01 §2 rule 6): the artefact was in all 6 reference runs and none of the 12
later runs (p = 0.062, under the evidence floor); the change is deterministic.

## Next 8. An edge case's outcome is the Then of a linked criterion (ADR 0038 Decision 7)

**Implemented 8 November 2026** (user: "go", after "apply recommendations" and "recommendations
accepted for 1 to 6"); **kept 9 November 2026** with Next 6 on the HEAD set: loan-renewal lost
requirements 0 against 3 in the reference, 3 of 3 pass. Defect class: `lost_source_requirement`
and `weakened_obligation` in an edge case's free-text outcome (EC-001's outcome dropped "calendar",
"existing" or the new due date, failing `successful-renewal` in 4 of the 6 loan-renewal runs before 8
November and 2 of the 3 that day). ADR 0038 Decision 7 records the
design, candidate rule and versions. Owners: `scenario_link.zig` (candidates, links,
stored-link check), `scenario_link_request.zig` (the closed request and its admission), the
`link-scenarios` subgraph of `spec.workflow.yaml` (on `links.prompt.md` and
`links.schema.json`) and `assemble`, which resolves the links. Its limit is open in SPEC01 §3
Next item 8; E11 removed its identity prediction.

## E14. Forced irrelevance for every extractor

**Implemented 9 November 2026** (user: "implement 1. E14", then "go"). Defect class: successful
completion, and unsupported exact values. The extraction schema's `irrelevant` variant admitted
only `markdown_inline_code_v1`, so a `no_feature_claim` chunk holding a fenced-code or
link-destination candidate failed its run when `construct-forced-token-classifications`
retained its forced classifications (`InvalidAssembledCandidate`), and a model answering
`claims` could only preserve such a candidate. Owner: `extraction.schema.json`, whose one
`$defs/extractor_id` now serves both `token_candidate_id` and the flat `irrelevant` variant
(F0100 §3.8's shape; ADR 0006 allows no `$ref` siblings). Test: `reference_extraction_test.zig`
"irrelevant classifications satisfy the extraction schema for every registered extractor"
(three unrelated-domain sources covering the extractor registry, the forced wire and a `claims`
answer through the real composition, an unknown extractor rejected, and ADR 0024's rule that a
wholly quoted value of any extractor cannot be irrelevant); it fails on the old schema. It
changes model input only by the `irrelevant` variant's extractor list (108 of the scripted
matrix's 1,656 requests). **Kept 10 November 2026** (user: "keep E14") on its set
`2026-11-09T19-51-5*`: 6 of 6 published and passed, no lost source requirement, no token
classified `irrelevant`; its target can't occur in the development cases (benefit not
demonstrated).

## E11. One owner for record identity

**Implemented 10 November 2026** (user: "implement E11, and yes delete recordIndex and
associated test"). Defect class: a latent wrong edge-case outcome. `assemble` predicted each
linked record's ID from its records-unit position (`positionId`) while `assign` allocated IDs in
its own merged order, and neither `assign` nor readback could tell a wrong candidate from the
right one. Now `specification_identity.assign` takes each link as indexes into the records it
receives, checks it with `scenario_link.candidate` (the rule readback uses) and stores the IDs it
allocates; `assemble` carries each records-unit record's position through its merge and sort.
`positionId`, `outcomeIds` and `recordIndex` (no production caller) are deleted, with
17-specify.md §17.3 and F0100 §5.7 amended to say repair targets records by candidate index.
Test: `specification_generation_test.zig` "record assignment resolves edge-case links to the IDs
it allocates and refuses any other link" (room booking, an advanced prior ledger, two batches;
a missing, duplicate, out-of-range, non-edge-case and cross-batch link each rejected), and the
two-batch `assemble` test rejects a link past the records unit and a cross-batch one. Requests
and published bytes are unchanged. Live runs (user-approved, 10 November 2026):
`2026-11-09T20-29-51Z` hello-world and `20-29-52Z` loan-renewal published and passed
adjudication (92.86% each; accuracy 0/0/0/0 and 0/0/1/0, the known AC-001 recording clause);
loan-renewal's EC-001 linked natively to AC-001, its sole candidate.

## C1. An empty exact-member answer is corrected, not a crash (ADR 0046)

**Implemented 11 November 2026** (user: "implement C1"). Defect class: successful completion.
`validateValue` (`model_payload_schema.zig`) began its repeat scan with `for (1..count)`, which
panics on an empty array, so an array with a member set and no `minItems` aborted the process
before its missing-member check. Every answer bound by `withDispositionChoices` reached it
(native member count; `semantic_dispositions` states no minimum): the dispositions request,
its repairs and the source-omission conflict-group repair (`reference_reconciliation_repair.zig`
`:334`, `:753`; ADR 0046 Decision 3), and a replay of any of them (`request_replay.zig:211`). A
model answer `{"claim_dispositions":[],"conflict_groups":[]}` would have ended the run with a
panic. The scan now starts at index 0, so an empty array is rejected as `missing_member` at the
array, naming the first assigned member (ADR 0046:54-56), and takes the bounded correction
(:58-60). Owner: `model_payload_schema.zig`. Tests, both of which crashed on the old code: in
`model_payload_schema_test.zig`, a generic schema without `minItems` rejects `[]` and a
one-item omission as `missing_member` naming member 2, with their corrections, and admits the
complete set; in `reference_model_input_test.zig`, the dispositions restriction on the real
reconciliation schema rejects the empty answer in both fixture domains, naming the first
semantic claim. No request builder changes; the only new model input is ADR 0046's existing
correction, sent where an empty answer used to abort. §2 rule 10's request-projection diff
wasn't taken. No schema, report or log version changes, and no keep decision is needed.
**Rule:** a member or coverage check must handle an empty array.

## Q22. Engine-derived title (ADR 0048)

**Implemented 11 November 2026** (user: option B1 "approved", then "yes level-1 headings block
run"); **kept 11 November 2026** (user: "yes mark Q22 as kept"). Defect class: lost source
requirement and restatement through the model-written title (4 of 54 loan-renewal and 21 of 55
hello-world evaluations since 2 November). ADR 0048 records the decisions, derived choices and
versions. Owners: `markdown_code_spans.levelOneHeading` (heading classification),
`specification_title.zig` (derivation and the readback check) and
`specification_session.initialize`, which takes the title or blocks with `no_title_heading` or
`conflicting_title_headings`. No screen ran (user: "yes as per recommendation"): every retained
capture was `model-request-debug/v16`, which the build refuses.
- **Set** (`2026-11-11T10-14-3*`; revision `35e7937`, `build.source.modified` true, one source
  `e8a54c98…`; 3 runs per case, none retried; skill `3fe52a92…`): 6 of 6 published and passed.
  Content-basis counts, lost / weakened / unsupported / contradiction: hello-world 0 / 0 / 0 / 0
  and loan-renewal 0 / 0 / 3 / 0, all three AC-001's recording clause from a records request that
  hashes as before Q22. All six H1s are the sources' headings, the nine native deletes were all
  helpful, and title restatement fell to 0 of 3 hello-world (reference 3 of 3). The target was
  0 in both states ("benefit not demonstrated"), so the keep rests on the mechanism and the
  guards. Measures: `evaluations/q22-measures-set.json`.
- **Evaluator version:** the reference counts (SPEC01 §1) were scored under `185b9bc6…`, which
  T7 doesn't count with `3fe52a92…`, and weren't re-scored first (SPEC01 §2 rule 5). A re-score
  can't reverse the keep: the set has no lost, weakened or contradiction defect; each of its
  three additions is an AC-001 Then byte-identical to one in the reference, which the skill
  scores the same; and on the target the set holds 0.

## Q14 b3. A scenario gap takes an engine-bound criterion insert (ADR 0038 Decision 3)

**Implemented 12 November 2026** (user: "B3 is approved, implement"); **kept 12 November
2026** (user: "keep B3"). Defect class: lost source requirement, a behaviour claim no scenario
tests, reached when the whole-response correction answered a scenario gap by adding the
claim to an unrelated criterion or exhausted the records retries (SPEC01 Q14). ADR 0038
Decision 3 records the decision, its derived choices and the versions. **D14.1:** b3, not b2 (decided 1
November 2026); b2, that the scenarios naming a claim must together contain every exact value its quoted text
requires, misses claim 4 and business-rule-only cases. b3 was held until lost source requirement recurs
(re-decided 3 November 2026), a condition since met, and held again with b4 not started (8 November 2026);
it was released on 12 November 2026.
- **Owners:** `specification_session.scenarioCoverageIssue` (after the duplicate,
  restatement and repeated-statement checks, on the batch their deletes leave);
  `specification_candidate.GroupPolicy.scenario`, a fixed record beside entity membership;
  and `specification_repair` (authorize, packet with the `provenance` context and the
  claim's exact values, parse, merge, retry validation). Admission keeps only
  `shared_member`: the result-schema rule records the exclusive and owning kinds, and the
  `uncovered_member` reason and its correction are gone. `model-request-debug/v18`,
  `spec-e2e-report/v17`.
- **Tests:** in `specification_generation_test.zig`, the session reports the uncovered claim
  after the native delete, needs none for a scope-only claim, authorizes the insert at the end
  of the batch with the claim and group fixed, selects the criterion definition, refuses an
  edge case or other claims, validates the merged batch and refuses the stale rejection; six
  claims of one requirement take six inserts within the bound frozen at the first, which
  `targetBound` sizes with a criterion per claim a statement names (contract review, 12
  November 2026); the
  admission, result-schema and replay tests admit an uncovered response; the scripted matrix
  publishes uncovered batches, one or every, and a re-sent runaway, each with its inserts and
  no correction. Request projection `q22-final` to `q14b3-after`: 1,450 of 1,633 requests
  unchanged, 179 records requests differ only in their recorded rule, and the 4 changed
  requests of the three uncovered scenarios became repair-slot inserts (one call added).
- **Set** (`2026-11-11T20-47-36Z` to `-41Z`; revision `666e0c30`, `build.source.modified` true;
  3 runs per case, none retried; skill `3fe52a92…`, the Q22 evaluator; reference the Q22 set):
  6 of 6 published and passed, 9 calls each, no correction, re-send, runaway or admission
  rejection. Content-basis counts, lost / weakened / unsupported / contradiction: hello-world
  0 / 0 / 0 / 0 and loan-renewal 0 / 0 / 3 / 0 (AC-001's recording clause), the Q22 set's
  counts; `-38Z`, `-39Z` and `-40Z` publish records byte-identical to a Q22 run. The 10 native
  deletes of the loan-renewal runs were all helpful. No `scenario_coverage` event fired, so no
  insert ran live; the target was 0 in both states ("benefit not demonstrated"), so the keep
  rests on the mechanism, the offline tests and the guards (lost source requirement 0 in both
  cases, publication 3 of 3 each, exhausted 0). Median tokens 12,712 and 16,342 against the Q22
  set's 12,796 and 16,290. Measures: `evaluations/q14b3-measures-set.json`.
- **Not covered by a test or a live run:** replacing an inserted criterion, and exhaustion of
  the insert's repair bound.
- **Rule:** an inserted record's association is the engine's; the model writes content only.

## E2. `prepare-toolchain` is one stage action (ADR 0031)

**Implemented 12 November 2026** (user: "yes" confirming DE2, ADR 0031's derived choices 1–3 and 6–8
(:268-290), then "approved" to the preflight, including the ADR 0031 status edit). The first stage conversion, as the proof of the pattern. No
behaviour, model request, report, log or state version changes, so no published-output defect
class is named and no semantic benefit is claimed (ADR 0031:250-252); no live run (choice 7).
- **Owners:** `src/actions/toolchain/prepare_toolchain.zig` (the closed `Step` enum, the
  `Diagnostic` slot, `Action.execute` sequencing nine `steps.*` functions with a `NodeRuntime`
  check between them, and one `NodeContract`: requires nothing, produces `valid_toolchain`,
  `filesystem_read`); one binding, `toolchain_workflow_runner.PrepareToolchain`; the composition
  root's one registry entry. A step that reaches a port takes only that port; `validateSafety`
  alone yields the `safety.Owner`, allocated from the retained allocator while every
  intermediate lives in the binding's scratch arena. The failure representation of each step is
  unchanged (`InvalidToolchain`), except that the parser must now return exactly one document per
  capture: a short or long result rejects at `parse_documents`, where it used to shrink the
  registry silently and an empty one failed as `OperationExecutionFailed` (user: "yes", 12
  November 2026, contract review).
- **Runner:** `StepInput.runtime` carries the runner's `NodeRuntime` (always active for a
  binding invoked outside the runner), and a non-model operation that fails after the runtime
  stopped reports that stop (`cancelled`, `deadline_exhausted`), as the checks before and after
  the invocation do, so a cancelled stage reports what the nine separate nodes did. An
  allocation failure stays itself and a model call keeps its own reconciled status (contract
  review, 12 November 2026).
- **Removed:** the nine actions, nine bindings, eight stage-internal `DataKey`s and their
  schemas, the Specify subgraph, and the fixture's eight extra steps.
- **Failing step in the event** (ADR 0031:200-201; user: "yes", 12 November 2026): the runner
  lends each step invocation a slot (`StepInput.stage_step`, `pipeline.StageStepSlot`), the
  binding writes the failing step's name before returning its unchanged error, and the failed
  action's event records it as `step_id`, a new optional field of `action.failed` only (the
  registry rejects it elsewhere). The event heading gains a column, so **`event-columns/v2`
  becomes `event-columns/v3`** (38 columns, `step_id` after `rule_id`; F0002, 26-security,
  design.md updated; no migration, as F0002 requires). The measures harness reads the current
  heading only, so a feature log written before this change is rejected by it; the saved
  `measures.json` of earlier runs are unaffected. The prompt stream is unchanged
  (`prompt-columns/v3`).
- **Stale pointers** to ADR 0031 as not yet implemented in design.md, ADR 0003, ADR 0005 and ADR
  0016 now name `prepare-toolchain` as the first stage action (user: "yes").
- **Evidence (offline):** request projection before and after across the integration matrix is
  byte-identical (`diff -rq` empty; both equal `q14b3-after`), 122 of 122 integration
  scenarios pass, and the unit suite covers each function with fake ports, the stage edge (every
  failing step reported, cancellation between each pair of steps, allocation failure in each
  step and in the owner, cleanup) and the architecture rules with rejected fixtures.
- **Live set** (user: "perform 3 e2e live runs and evaluations per test case"; run directories
  `2026-11-12T00-18-16Z` to `-20Z`; revision `be2966ce`, `build.source.modified` true; 3 runs per
  case; skill `3fe52a92…`; reference the b3 and Q22 sets): not required by choice 7, taken after
  the event-field change. Two earlier launch rounds produced no result (a launch without the
  environment loader, then a provider `AccessDeniedException`, "Authentication failed: Please
  make sure your API Key is valid.", on a first request byte-identical to a working run's), so
  their directories are unusable evidence. 6 of 6 published and passed, 9 calls each, no correction, re-send, runaway
  or admission rejection. Content-basis counts, lost / weakened / unsupported / contradiction:
  hello-world 0 / 0 / 0 / 0 and loan-renewal 0 / 0 / 2 / 0 (AC-001's recording clause in two of
  three runs; the third has none), against 0 / 0 / 0 / 0 and 0 / 0 / 3 / 0 before. Hello-world:
  each run has an entity (3 of 3, against 1 of 3 in both earlier sets), costing one scope point,
  and the quote-mark artefact is absent (organization 4). The 17 native deletes of the
  loan-renewal runs (7, 7, 6) were all helpful, including an assumption, a non-goal and a
  prohibited behavior the source does not state. No `scenario_coverage` event fired, so no insert
  ran live. Median tokens 12,768 and 16,500 against the b3 set's 12,712 and 16,342. The new
  `event-columns/v3` logs were written and read by the measures harness; no run failed an
  action, so no `step_id` was recorded live.
- **Measures (ADR 0031:355-357), before then after:**

  | Measure | Before | After |
  | --- | --- | --- |
  | Toolchain YAML in `spec.workflow.yaml` | 30-line subgraph, 9 steps (file 1,104 lines) | 1 step (file 1,074 lines) |
  | Toolchain fixture | 17 lines, 9 steps | 9 lines, 1 step |
  | Registry entries (`entry(` lines) | 166 | 158 |
  | `DataKey` members | 194 | 186 |
  | Toolchain action files | 9 (107 lines) | 1 (130 lines), beside `compile_naming_policy` |
  | Binding and values files | 136 and 19 lines | 35 and 10 lines |
  | Files a new pure toolchain step touches | 8 (action, binding, values, `DataKey`, composition, YAML, fixture, 13-01) | 2 code files (the stage and its test) and the 13-01 entry |
- **Rule:** the internal steps of a stage are functions, so a project cannot recompose them and
  a concept change lands in the stage's file.

## E2b. `prepare-inputs` is the second stage action (ADR 0031)

**Implemented 12 November 2026** (user: "yes" to starting it, after the preflight). The 13-step
`inputs` subgraph of the Specify workflow is one stage action. No behaviour, model request, report,
log or state version changes, so no published-output defect class is named and no semantic benefit
is claimed; offline evidence stands in for a live run (choice 7), and the E2c live set ran this
stage too. **Kept 12 November 2026** (user: "Keeping the changes"). The ADR 0031 status line and
the design pointers name it the
second stage action (user: "yes", 12 November 2026).
- **Owners:** `src/actions/specify/prepare_inputs.zig` (the closed 13-member `Step` enum, the
  `Diagnostic` slot, `Action.execute` sequencing 13 `steps.*` functions with a `NodeRuntime`
  check between them; requires `specify_invocation`, produces the eight edge keys,
  `filesystem_read`); one binding, `input_preparation_workflow.PrepareInputs`; the composition
  root's one registry entry. Each port step takes only its own port, and its port aliases are
  named `*_port` so the architecture rule sees them. The prior specification state and the bytes
  it was parsed from use the retained allocator and the binding's owner; every other value is
  allocated in scratch space and copied into the delta.
- **Removed:** the 13 actions, their 13 bindings and `reference_workflow_runner.zig`, six
  stage-internal `DataKey`s, the 13-step subgraph, and the `feature-input-preflight` fixture (the
  `reference-preflight` fixture is now the single stage step). The failure representation of each
  step is unchanged.
- **Test wiring:** hand-built assemblies in the integration tests now bind the workflow-state
  reader on the stage, as the composition root does.
- **Evidence (offline):** request projection across the integration matrix is byte-identical to
  `q14b3-after` (`diff -rq` empty); 122 of 122 integration scenarios; the unit suite adds nine
  stage-edge and binding tests (every failing step named, cancellation between each pair, allocation
  failure in scratch and retained space, exact produced keys, slot behaviour) and the architecture
  suite four rules with rejected fixtures; `zig build verify` passes (169 of 169 steps, 2,041
  tests).
- **Measures, before then after:**

  | Measure | Before | After |
  | --- | --- | --- |
  | Input-preparation YAML in `spec.workflow.yaml` | 42-line subgraph, 13 steps (file 1,074 lines) | 1 step (file 1,032 lines) |
  | Registry entries (`entry(` lines) | 158 | 148 |
  | `DataKey` members | 186 | 180 |
  | Input-preparation action files | 13 | 1 |
  | Fixtures | `feature-input-preflight` plus the preflight steps in two others | one step in `reference-preflight`, one in `reference-ingestion` |

## E2c. `prepare-reference-evidence` and `prepare-reference-tokens` are the third and fourth stage actions (ADR 0031)

**Implemented 12 November 2026** (user: "apply best recommendations" to the open decisions for
the 15-step `prepare-references` subgraph). Both answers were my recommendation: `compile-naming-policy`
stays a separate step, and identity assignment keeps one port of its own. The first makes the
subgraph two stages with the naming step between them, since the grammar step needs its output.
No behaviour, model request, report, log or state version changes, so no published-output defect
class is named and no semantic benefit is claimed; offline evidence stands in for a live run
(choice 7), and a live set was taken anyway (below). **Kept 12 November 2026** (user: "Keeping the
changes", covering this entry and E2b). The ADR 0031 status
line, its one-port rule and the design pointers name all four stage actions (user: "action the
best practice recommendations", 12 November 2026).
- **Owners:**
  - `src/actions/reference/prepare_reference_evidence.zig`: eight steps (inventory, validate
    inventory, capture, decode, validate accounting, assign identities, build chunks, validate
    chunks); requires `reference_directory` and `feature_directory`, produces
    `citable_reference_inputs`, `filesystem_read`.
  - `src/actions/reference/prepare_reference_tokens.zig`: six steps (build grammar, scan
    literals, assign literals, validate literals, extract facts, assign candidates); requires
    `compiled_naming_policy`, `valid_toolchain` and `citable_reference_inputs`, produces
    `path_token_grammar`, `reference_passive_literals` and `structured_token_candidates`, `none`.
  - Two bindings (`reference_evidence_preparation_workflow`, `reference_token_preparation_workflow`)
    and two registry entries. Each stage has a closed `Step` enum, a `Diagnostic` slot and a
    `NodeRuntime` check between steps.
- **Port rule:** the user's earlier "yes" (12 November 2026) counts the Unicode text services
  (normalizer, case folder, lexical classifier), all types of one port module, as one port family.
  The architecture rule counts every `*_port` type in a step's parameters as one port, except that
  the text services' alias (`text_port`) counts once in all; no other module is exempt, with
  rejected fixtures for two types of `corpus_port`, `source_port` and `parser_port`. The `execute`
  rule now rejects the whole words `Input` and `StepInput` (so `operations.Input` is caught and the
  token stage's `evidence.Inputs` is not). The identity source stays one port in
  `assignIdentities`, the only step that draws entropy.
- **Removed:** the 14 actions, their bindings and schemas (`reference_ingestion_workflow.zig`
  whole, and the stage-internal parts of the evidence, path-token, passive-literal and
  structured-token binding files), ten stage-internal `DataKey`s, the 48-line subgraph, and the
  two redundant composed test fixtures (`reference_text_workflow.zig`,
  `reference_tokens_workflow.zig`): the stage always produces what each of them ended at, so the
  one `prepared` composition serves all callers. The failure representation of each step is
  unchanged. `compile-naming-policy` runs as its own step in the Specify graph instead of inside
  the subgraph.
- **Tests:** the per-step tests in the ingestion, evidence, path-token, typed-text and
  structured-token test files call the step functions. The compiler test for reference ingestion
  drops the mid-chain `core.noop` substitutions, which tested a chain that no longer exists, and
  keeps the capability, parameter and dataflow rejections against the stage.
- **Evidence (offline):** request projection across the integration matrix is byte-identical to
  `q14b3-after` (`diff -rq` empty); 122 of 122 integration scenarios; a new test file covers each
  stage edge with fake ports (each reachable failing step named, cancellation between each pair,
  allocation failure in scratch space, the exact produced keys, slot behaviour); the chunk
  validation and the literal and token steps can fail at the edge only by allocation, since their
  derived inputs cannot be forged there, and their rejections stay tested as functions.
  `zig build verify` passes (169 of 169 steps, 2,059 tests).
- **Live set** (user: "run 3 e2e run per test case, once done perform an evaluation on each"; run
  directories `2026-11-12T03-04-19Z` to `-23Z`; revision `a120c188`, `build.source.modified` true;
  3 runs per case; skill `3fe52a92…`; compared with the E2 set): not required by choice 7, taken
  because the preparation stages run against real adapters and the `compile-naming-policy` step
  now precedes feature-log activation. In all six runs `references`, `naming` and `tokens`
  completed `ok`, in that order, before any model call. 5 of 6 published and passed adjudication;
  the sixth, loan-renewal, ended `workflow_failed` (`RetryLimitExhausted` at the scenario-link
  choice request `g26-g14-g4-link-choose-request-account`, after three answers with reasoning and
  no text; a model limitation in the generation phase, long after the stages, so counted as an
  attempted workload and not repaired). Content-basis counts, lost / weakened / unsupported /
  contradiction: hello-world 0 / 0 / 0 / 0 in 3 of 3 runs and loan-renewal 0 / 0 / 0 / 0 and
  0 / 0 / 1 / 0 (AC-001's recording clause, one of two published runs), against 0 / 0 / 0 / 0 and
  0 / 0 / 2 / 0 in the E2 set. Aggregates 96.43% for four runs and 100% for one. Hello-world: one
  of three runs added an entity (3 of 3 in the E2 set) and two of three show the quote-mark
  artefact (none in the E2 set), each costing one point. One hello-world run took one protocol
  correction (10 calls); every other published run took 9 calls and none a re-send or runaway.
  Median tokens 12,783 for hello-world and 16,206 and 16,477 for the two published loan-renewal
  runs (the failed run used 17,916), against 12,768 and 16,500 in the E2 set. Every native delete
  in the published runs (one each) was helpful. Evaluations: `evaluations/e2e/<run>/`.
- **Measures, before then after:**

  | Measure | Before | After |
  | --- | --- | --- |
  | Reference preparation YAML in `spec.workflow.yaml` | 48-line subgraph, 15 steps (file 1,032 lines) | 3 steps in the main graph (file 994 lines) |
  | Registry entries (`entry(` lines) | 148 | 136 |
  | `DataKey` members | 180 | 170 |
  | Reference preparation action files | 14 | 2 |
  | Composed test fixtures | 3 variants plus the ingestion fixture | one `prepared` composition plus the ingestion fixture |
- **Rule:** the Unicode text services are one port family for ADR 0031's one-port rule; any other
  step that mixes two port modules is rejected.

## E3. Startup and provider bootstrap are ADR 0032 engine routines

**Implemented 12 November 2026** (user: "apply recommendations and implement", after DE3, which the
user confirmed with "yes" on 12 November 2026: ADR 0032's derived choices 1–8 (:231-248), including offline
evidence). One change covers all three sequences: provider-config, provider bootstrap after selection, and startup
before selection. No behaviour changes: public error codes, the cancel-versus-fail mapping, the
services built, the absence of a lock, and nothing registered or selectable are as before. No
published-output defect class is named and no semantic benefit is claimed; offline evidence
stands in for a live run (DE3), and no live set was taken. **Kept 14 November 2026** (user: "yes", to
keeping E3 for its reduced brittleness; no outcome improvement is claimed). ADR 0032's status
is "partly implemented" and the design pointers say so; feature logging stays unconverted.
- **Owners:**
  - `src/application/startup_routine.zig`: 29 steps in a closed `Step` enum, a routine-owned
    `Diagnostic` slot, a `Ports` set no step receives, `code(step)` for the public code of each
    step, and a `NodeRuntime` check before the first step and after each. Its steps take one port
    each (`config_locator`, `root_inspector`, the workflow `Enumerator` and `Capturer`, the
    definition `Parser`, the result-schema `Compiler`); the path limits and the registered
    operation contracts are values. `validateWorkflowInventory` returns `ValidatedInventory` and
    `validateWorkflowOperations` returns `ValidatedOperations`, which the later steps require.
    The composition root builds the ports and the services from the routine's validated owners
    (`runInProjectWithRegistry`); the `Outcome` type lives in `bootstrap_services.zig`.
  - `src/application/model_provider_bootstrap_routine.zig`: 7 steps, one port (the provider
    document locator); `not_required` makes no port call. Reached through the runner-owned
    `model_provider_bootstrap_binding.zig`.
  - Moved logic, with its tests: `engine_config_decode`, `bootstrap_root_derivation`,
    `workflow_authority_inventory_build`, `workflow_resource_binding`,
    `workflow_definition_schema`, `workflow_graph_compilation`, `workflow_graph_validation`,
    `llm_provider_document_decode`, `llm_provider_registry_build` and
    `provider_requirement_derivation` (all `src/domain/`).
- **Removed:** 14 sequencing files (the startup orchestrator, runners, execution state and child
  bindings; the provider-config and provider-bootstrap orchestrators, runners, child bindings
  and service), 29 startup and provider actions, 27 `DataKey`s (5 provider, 22 startup; 142
  remain), and the 11 spy-child tests. `validate-workflow-operation-registry` stays: the workflow
  selection runner still uses it.
- **Rules:** the architecture test enforces ADR 0032:291-303 for the two routines: imports only
  `std`, domain and port modules, no `std.Io`, no `anyopaque`, an entry that only passes port
  fields on, no step that takes the port set, two ports or an erased parameter, and only
  `src/composition/`, tests and the provider-bootstrap binding (for its own routine) import a
  routine, with startup importing no log, lock or transaction module; every `*_routine.zig`
  under `src/application/` is discovered and held to the routine rules; each rule has rejected
  fixtures.
- **Tests:** `src/startup_routine_test.zig` runs the routine against fake ports: port order, each
  reachable failing step with its code and step, cancellation from a port, cancellation and
  deadline at every check (one more check than there are steps), an allocation-failure sweep
  that must leak nothing and report a step whose code matches, the distinct validated types, and
  the moved step tests. `bootstrap_root_registry_test.zig` carries the registry validator's tests.
- **Evidence (offline):** request projection across the integration matrix is byte-identical to
  `q14b3-after` (`diff -rq` empty); integration scenarios pass; `zig build verify` passes (169 of
  169 steps, 2,060 tests); lint and the architecture tests pass.
- **Measures, before then after:**

  | Measure | Before | After |
  | --- | --- | --- |
  | Sequencing files and lines (startup and provider sequences) | 14 files, 2,157 lines | 2 routine files, 810 lines (594 and 216) |
  | `anyopaque` lines in the converted sequences | 130 | 2 (the provider-bootstrap binding's; none in either routine; 105 in all of `src/application/`) |
  | Startup `DataKey`s | 42 | 15 |
  | Spy-child tests | 11 | 0 |
  | Files to add one startup step | an action, its runner field and invoke function, a vtable slot, the orchestrator call, the dispatcher function, a spy-table entry, composition wiring | the routine (enum member, step, entry call, `code` arm) and its test; composition only for a new port |

  The routine files do not hold the moved logic: the domain modules above total about 2,400
  lines, so total lines fall less than the sequencing lines do. The last row is read from the
  structure, not measured by a counted change.
- **Open:** feature logging (ADR 0032:152-172); the remaining `anyopaque` lines are the
  feature-logging, workflow-engine, workflow-pipeline and Specify-invocation bindings.

## E8. Spec request builders select result definitions through closed enums

**Implemented 12 November 2026** (user: "implement E8"); **kept 14 November 2026** (user: "yes", to keeping E8
for its reduced brittleness; no outcome improvement is claimed). No request, model-facing
text or behaviour changes, so no published-output defect class is named and no semantic benefit is
claimed; the request projection across the integration matrix is byte-identical to `q14b3-after`.
- **Owner:** `src/domain/specification_result_definitions.zig`: one closed enum per Spec schema
  resource (`Extraction`, `Reconciliation`, `Generation`, `Links`, `Support`), each with `id()`
  (the generic `DefinitionId`) and `parse()` (a request's selected definition back to its member).
  ADR 0013's selection clause records the rule.
- **Changed:** the 19 raw-string sites the code-heuristics report listed (the extraction and text
  repairs, the reconciliation assignments and repairs, the specification session, the support
  review and its repair, the record repair and the scenario link), the two computed names of C34
  (`@tagName(stage) ++ "_assignment"`, `"repair_{s}"`, now explicit switches that reject every
  kind without a definition) and a site the report had missed (`specification_support.zig:256`,
  found by the new architecture rule). The scripted fixtures (`spec_generation_driver.zig`,
  `spec_generation_responses.zig`, `source_loss_calibration.zig`) branch on `parse()` instead of
  string equality, so a renamed definition fails to compile instead of turning a check off (C41).
- **Rules:** an architecture test fails when production code under `src/domain`, `application`,
  `actions` or `composition` spells a definition by a string literal in a `DefinitionId` or
  `.definition` initializer, by a literal or computed positional argument to a packet constructor,
  by an enum tag or format (`.{ .bytes = @tagName(…)`, `_assignment"`, `"repair_{s}"`) or by a
  `definition` constant, with rejected fixtures for each shape; it reads text, so it guards those
  shapes and the enums are what make a rename a compile error. It also requires the generic schema,
  composition, packet, repair and handoff owners and the ports to import no Spec enum.
  `specification_result_definitions_test.zig` compiles each shipped schema with the production
  compiler and requires every enum member to be a selectable definition, no name shared by two
  enums, the `parse()` round trip and a rejected cross-schema member.
- **Review:** the contract-reviewer found no blocker. Its two major findings are fixed: a surviving
  computed name (`@tagName(input.purpose)` for a reconciliation base packet; the global purpose
  names no schema definition, so that packet now carries none) and a guard that caught one of four
  old patterns. Its minor findings are fixed too: one exhaustive content-to-definition function,
  a typed support-detail member instead of a string comparison, the doc wording, the cross-enum
  disjointness test and the generic-owner import check.
- **Measures:** raw-string schema-name branches in production 19 to 0 (tests 89 to 69; the rest are
  schema-file tests that take definition names as data).
- **Not done, decided 14 November 2026** (user: "recommendation accepted"): a generic compile-time rule, so E8
  is closed. The check stays at request preparation (ADR 0012:68, ADR 0013:81, 12-model-boundary.md), and ADR
  0013's shipped-schema test is the load-time check; a target project's own schema copy that lacks a member
  still fails at preparation, after earlier calls. If a rule is wanted later, declare the definitions on the
  packet-building operations, not as a list on the request step, which invariant 29 and the scalar-only
  parameter schema forbid.
- **Found, left:** `source_loss_calibration.zig:351` compares a request's definition with
  `assignment_findings`, which no schema declares, so its early return always runs and the code
  after it never does.

## E1. One engine-owned step per model request (ADR 0030)

**Implemented 13 November 2026** (user: "yes action Step 4", "finalise step 5 and implement step 6";
DE1, DE1b, DE1c, DE1d, DE1e). Every model request of the Spec workflow and the packaging fixture is
one `request-model` step; the stages are native bindings of that step's registry entry, no workflow can
select one, and the explicit lifecycle (26 registry entries, the wrapper subgraphs, the retirement
operations and the five detailed actions) is deleted. **Defect class named:** none. The change reduces
brittleness (a mis-wired lifecycle, which only a run failure revealed, cannot be authored) and claims no
semantic benefit; the request projection is byte-identical to the one taken before E1, so what each
request sends is unchanged. **Kept 13 November 2026** (user: "for outcomes have improve out brittleness
has been reduce E1 should be kept"): kept for the reduced brittleness; no outcome improvement is claimed
(see the live set below: no regression, no demonstrated benefit).
- **Execution ceiling counts the step's allowance** (decided 14 November 2026, user: "recommendation
  accepted"; implemented 14 November 2026, user: "yes - implement E1's execution-ceiling change with offline
  evidence only, with no live run"). `calculateExecutionLimit` (`workflow_compilation.zig`) no longer skips a
  step that carries request stages: its retry authority counts like any other, and its re-send term is keyed
  on that structural marker instead of the attempt-accounting capability the kernel step does not carry, so a
  `request-model` step contributes `kernel.attemptAllowance` (2 × (1 + limit)) for every request key, as the
  accounting step it replaced did. `guardsCycle` stays `retry_authority != null`, the arithmetic stays checked
  (null is `WorkflowGraphCompileInvalid` at both callers) and §6.3 item 7 is not amended
  (`model-request-operations.md` "Allowance" states it and no longer calls the change pending). The ceiling's
  size follows the native key populations (the population bullet below states their bound and the resulting
  values), and the workflow token budget remains the stop that ends a runaway cycle. Revisits under one assignment (the same stage run,
  unit owner, model operation and purpose) continue its count and end at the retry limit; only a revisit for
  another of those restarts it. The accepted premise (a revisit always starts a new assignment) held for the
  Spec's per-unit loops (scenario 060's source-review loop visits one `request-model` step 8 times under
  retry-limit 2) but not for a same-assignment re-ask, which the new cycle test showed. Tests (+10 unit
  tests): the formula for a kernel step at limits 0 and 2, beside a repair-scope step, a step without stages
  getting no re-send, and the checked arithmetic's bound on the pure function (its current form is in the
  population bullet below); the compiled ceiling of the kernel graph; a real-kernel cycle that completes beyond the old ceiling and fails on
  the old formula; the step's own retry limit ending the next visit; the token budget ending the same cycle; a
  ceiling capped at 1, 2 and 3 (one execution spent per step, and a step it cannot cover refused before it
  runs, with no provider call when that step is the request); a recorded old ceiling rejected by `validate`;
  and a ceiling that cannot be computed refused by the compiler alone (validation off) and by validation alone,
  so neither caller masks the other (retired when the populations were bounded: a ceiling that cannot be
  computed is no longer reachable, see the population bullet below). Evidence:
  `evaluations/request-projection/ceiling-before` and `ceiling-final` are byte-identical, and so is the step
  trace with `evaluations/step-trace/e5-final`; no persisted contract carries the ceiling, so no version
  moved; `zig build verify --summary all` passes (the latest total is in the retry-limit bullet below). Offline
  evidence only; no scored defect; semantic benefit not applicable.
- **Retry-limit maximum of the `request-model` step is 3** (decided 14 November 2026, user: "retry number
  must be low, if it's not able to pass with less than 4 times then it will more than likely fail", and, asked
  whether the maximum should be 3, "should be a max of 3"; implemented 14 November 2026, offline evidence
  only). The operation's declared maximum was `maxInt(u32)`, so a workflow could declare four billion
  retries, up to 2 × (1 + 4,294,967,295) provider calls for one request, and the compiled ceiling then
  counted that allowance. **Owner and value:** `maximum_retry_limit` in `src/domain/model_request_kernel.zig`,
  3, one named constant that carries the reason (at most 3 retries, so four attempts, each of which may also
  take its one runaway re-send, up to eight provider calls: a request that does not pass in four attempts will
  most likely fail). The operation's `retry_limit` descriptor, the `retry-limit`
  parameter's range and the attempt-accounting stage's descriptor (`Advance.contract`, which the operation's
  parameter list copies) take that constant, never a second literal. `kernel.validContract` pins the
  operation's descriptor to it, and `validRequestKernel` (the registry port) pins the parameter's range and,
  newly, the accounting stage's `retry_limit.maximum`, so the registry refuses a kernel entry that declares
  more. A `retry-limit` above 3 is `WorkflowGraphCompileInvalid` at compile (the parameter's range, then the
  retry authority against the descriptor); the runner rechecks a compiled kernel step against the registered
  contract and refuses one past the maximum as `step_contract_mismatch`. No compiled value of the Spec
  changes: its `request-model` limits are 1 or 2, and the 64 and 128 are repair-scope merge counts that keep
  their owners' maxima. **Defect class named:** none; the change bounds what a workflow may
  declare and claims no output benefit (no request byte moves). Tests (+2 unit tests): limits 0 to 3 compile,
  each with its closed forms (the authority, the accounting stage's equal authority, the allowance
  2 × (1 + limit) and the ceiling `steps × (1 + allowance × keys)`), and 4, 5, 128 and the old maximum are
  `WorkflowGraphCompileInvalid`; the runner refuses a hand-retimed kernel step (and its accounting stage) at 4,
  with no provider call, and runs one at 3. The registry admission test gains four widened-declaration cases
  (operation maximum, parameter range on the operation, stage maximum, stage range). The ceiling's overflow
  pins moved off the `request-model` step, which can no longer declare a wide limit (their final form is in
  the population bullet below). **Mutations**, each run on `zig build test-model-request-workflow`, killed and
  reverted: validation drops its whole ceiling recheck (the recorded-ceiling tamper test and a domain
  validation test); an extra decrement on the kernel path (the
  one-execution-spend test); the operation's maximum back at `maxInt(u32)` (229 of 543 tests, since the
  registry refuses the kernel entry); `kernel.validContract`'s pin loosened (registry admission test); the
  stage-maximum pin loosened (registry admission test); the runner's within-maximum recheck dropped (the new
  runner test). Evidence: `SDDE_REQUEST_PROJECTION=.zig-cache/retrymax-final zig build test-integration` is
  byte-identical to `evaluations/request-projection/ceiling-final`, and the step trace to
  `evaluations/step-trace/e5-final`; no new evidence directory; no live run. `zig build verify --summary all`
  passes (147 of 147 steps, 2,203 tests; `zig build test` 2,073 unit tests, 2,071 before).
- **Native key populations are 128** (decided 15 November 2026, user: the compiled ceiling is "too large, it's
  not viable"; told the fix is a real bound on the two populations, and asked what a repair merge is, then:
  "128 should be the max"; implemented 15 November 2026, offline evidence only). `maximum_repair_keys` and
  `maximum_request_assignments` (`workflow_retry.zig`) were both `maxInt(u32)`, so the Spec's compiled ceiling
  was 930,624,923,546,241 for 231 steps. **Owner and value:** `maximum_population` in `workflow_retry.zig`,
  128, one named constant that carries the reason (a run that needs more than 128 repair keys or
  request-assignment counters, one for each compiled step and request assignment, is treated as a runaway
  whatever its token budget); the two names stay, one per population, and both take it. The retry state's
  runtime checks are unchanged and now bite: a new key or counter past 128 is `InvalidRepairProgress`, and
  one already counted continues. The first wording of the reason said the workflow token budget ends a
  realistic run long before; an independent review showed that false for native repairs (no model call, so
  no budget spend) and for a budget set higher (ADR 0011), and the unit unstated, so the constant's comment
  and 22-repair.md now state the unit and drop the claim. A large source (many chunks or review subjects)
  can count more than the 32 the largest scripted scenario (084) does, and a run past 128 fails as the
  shared `retry_admission` or `repair_transition` reason, which did not name the population (named
  since: the E5 entry below). The four repair bindings declared `maxInt(u32)` for their `retry-limit`, but
  nothing read that value: each variant carries its owner's own maximum (128, 1, 1, 64, 2 in
  `repair_owner.retryMaximum`), so nothing changed there; the next entry deletes them. **Effect:** the Spec's compiled ceiling is 27,735,015 (231 steps, `231 × (1 + 128 × 938)`,
  where 938 is the sum of `limit + 1` over its repair-scope steps plus four times that over its request
  steps), down from 930,624,923,546,241; `kernel_yaml` is 4,611 at limit 2 and 6,147 at limit 3. The
  largest scripted scenario (084) counts 32 of the 128 request assignments and the largest repair key set
  is 3 (read from the retained step trace). No request byte or trace line moves. **Defect class named:**
  none; the change bounds runaway state and claims no output benefit. A ceiling that cannot be computed is
  no longer reachable: the widest ceiling any graph can have (1,024 steps, each a request step at limit
  `maxInt(u32)`) is about 2.3e18, below the 1.8e19 of a 64-bit `usize`, so the null branches at the
  compiler and at `validate` guard only a change to a bound. Tests (+1 unit test, 2,073 to 2,074): two
  tests at the owner pin both populations to 128, accept the 128th key and assignment and refuse the 129th
  as `InvalidRepairProgress` while a counted key and assignment continue; the compiler-alone and
  validation-alone overflow tests and their repair-scope merge entry's overflow bound are retired, and one
  test compiles and validates that entry at its widest limit against the closed form; the maximum-graph
  test and the definition test assert the widest limit's ceiling exactly instead of null; the pure-function
  test finds, with checked arithmetic of its own, the largest step count whose ceiling fits (2,896, more
  than the 1,024 a graph can have) and pins exactness at it and null one step past it. **Mutations**, each killed and
  reverted except two: a population back at `maxInt(u32)` (each of the two, on `zig build
  test-workflow-repair-retry`); one population at 127 and the other unchanged; each runtime check off by
  one; the final checked product saturating instead of returning null (the pure-function test); validation
  dropping its ceiling recheck (two tests) and an extra decrement on the kernel path (the
  one-execution-spend test), both as before. Validation accepting a null ceiling and the compiler
  saturating one now survive, which is the unreachable branch above: their two caller tests could only
  fail on that branch and were retired rather than faked. Evidence:
  `SDDE_REQUEST_PROJECTION=.zig-cache/pop128-final zig build test-integration` is byte-identical to
  `evaluations/request-projection/ceiling-final`, and the step trace to `evaluations/step-trace/e5-final`
  (no scripted scenario hit `InvalidRepairProgress`); no new evidence directory; no live run.
  `zig build verify --summary all` passes (147 of 147 steps, 2,204 tests). Review: a finding that the
  deferred-parent check (`deferred.items.len >= maximum_repair_keys`) is untested was not actioned,
  because that check cannot fire: deferred parents, the active key and a new key are distinct entries,
  and entries are capped at 128.
- **Repair merge bindings state no retry rule** (decided 15 November 2026, user: "yes delete"; implemented
  15 November 2026, offline evidence only). Each of the four repair merge bindings (specification unit,
  specification support, reference reconciliation, source omission) declared a `retry-limit` parameter and
  a retry descriptor with a maximum of `maxInt(u32)`, and `variantOf` (`repair_workflow.zig`) overwrote
  both with the owner's maximum, so the literal was a second, wrong statement of what
  `repair_owner.retryMaximum` owns. **Owner and rule:** `variantOf` builds a merge's `retry-limit`
  parameter (an integer from 0 to the owner's maximum) and its repair-scope retry descriptor from
  `retryMaximum` alone, for the merge operation only, and no binding declares either. Deleted with them,
  because nothing else used them: the variant builder's own-parameter support, the `entry()` branch in
  `native_workflow_operations.zig` that read a binding's `retry_limit`, and the `std` import of
  `repair_workflow.zig`. No variant, maximum, scope or check changes (`validRepair` allows only `repair`
  for both merge roles); no request byte moves; no persisted contract. **Defect class named:** none. Tests:
  none added; the frozen-variant test pins each variant's retry presence, scope, maximum and parameters
  against `retryMaximum`, and the architecture test now pins that no owner binding names a retry rule and
  that the generic file has 13 imports (14 before). A test fixture lost its never-cleared `validate_graphs`
  flag. Review (mutations on scratch copies): a non-merge operation taking a maximum fails 4 tests, the
  support merge losing its limit 1, a wrong scope 8; the pin is a substring match, so a renamed declaration
  would pass it. Evidence: `SDDE_REQUEST_PROJECTION=.zig-cache/b4s1-verify zig build test-integration` is
  byte-identical to `evaluations/request-projection/ceiling-final`, and the step trace to
  `evaluations/step-trace/e5-final` (the tree included Q14 b4's unwired S1 contracts); no new evidence
  directory; no live run. `zig build verify --summary all` passes (147 of 147 steps, 2,215 tests, 11 of them
  S1's).
- **Live set, 13 November 2026** (DE1f: one set, three runs per development case; build `42fe246e`,
  modified, `spec-e2e-report/v18`): all six runs published and passed adjudication under their case
  rubrics. hello-world 96.43%, 92.86%, 96.43% (no accuracy defect; quote marks around a code span in all
  three, an entity on a no-data feature in one); loan-renewal 96.43%, 92.86%, 96.43% (accuracy defects: one
  minor `unsupported_addition` each in two runs: an overdue-style edge-case condition the source does not
  state, and "records the loan as renewed"). Every run made 9 sends with no correction, re-send or
  runaway; tokens 12,667 to 12,762 (hello-world) and 16,562 to 16,636 (loan-renewal), inside the ranges of
  the two earlier sets on the pre-E1 build (12.7k to 13.1k and 16.2k to 16.8k, apart from an invalid run
  and a 23k run). Each loan-renewal run had one helpful duplicate-delete repair. The earlier sets each had
  one non-passing loan-renewal run (20-10 invalid, 20-18 failed on two critical criteria), this set had
  none; with three runs per case that difference is inside run-to-run variation and E1 changes no request
  byte, so it is reported as no regression, not as a benefit. The model-output artifact was written for
  every call and the per-stage measures read correctly under the kernel. No run took a correction or a
  re-send, so the restored per-attempt rejection evidence is proved offline only. Evaluations:
  `evaluations/e2e/2026-11-13T08-05-*`; adjudications in `evaluations/adjudications/`.
- **Measures** (before, from the preflight and the retained 12 November run's installed YAML; after, the
  final tree):
  - Spec workflow YAML: 994 lines, 166 `use:` and 66 `call:` entries; the request lifecycle was six
    subgraphs (`model-request-body` and five wrappers) reached from 17 request sites. After: 883 lines,
    164 `use:` and 44 `call:` entries, one `request-model` step at each of the 17 sites, no request
    subgraph.
  - Registry: 30 entries (26 of them lifecycle operations) to 8 (ledger initialization, the four
    JSON-composition operations, `release-model-request`, `release-model-transport`, `request-model`);
    the 17 stages are held only by `request-model`.
  - Production code deleted: the actions `assign_model_request_id`, `validate_model_request_binding`,
    `build_model_request`, `decode_model_envelope`, `validate_model_payload_schema` and
    `retire_model_request`, `retire_model_input`, `retire_model_transport` (8 files); the wrappers
    `Assign`, `Validate`, `Build`, `Decode` and the payload `Validate`; the `request_decode` association
    variant; `validateRunawayRoutes` and its two calls; the `payload_schema_requires` branch of
    `workflow_model_invocation`; `selectionForPacket` and `publish` in `model_request_workflow.zig`; the
    wrapper-collapse code of `workflow_step_trace.zig` (the trace keys a step by its whole call path).
    `model_transport.Retirement` keeps `rejected_attempt` and the two releases.
    New: `model_request_stage`, `model_request_kernel` (domain), `model_request_orchestrator` and
    `model_request_child_bindings` (application): the orchestrator has no `anyopaque`, no count and no
    port.
  - Tests: `model_request_workflow_test.zig` 196 lifecycle tests to 177 kept (36 ported, 13 re-driven,
    128 unchanged on the stage seam) plus 32 `request-model` and extraction-evidence tests, 209 in all;
    `model_request_orchestrator_test.zig` 12 spy tests. The unit suite runs 1,975 tests on the final
    tree (1,996 before step 5: 10 deleted here, two step-trace tests and one architecture test merged
    or removed, one rejection test added; then nine YAML-shape tests deleted after the step 5 review).
- **Stage seam:** the test registries (`loadEntries`) bind each stage's own context as a selectable
  step, plus two test-owned releases (`test.release-seam-request`, `test.release-seam-transport`) that
  retire every request key a hand-composed chain of stages leaves current, as `retire-model-*` did. A
  production registry offers none of them, and `request-model: a workflow cannot select a request stage
  or an operation of the removed lifecycle` proves it for every stage ID and every removed ID.
- **Pins:** no runner text-order pin was removed: a stage runs through the same step body
  (`executeBound`) as any step, so each pin on it still holds and now covers every stage. The pins that
  named deleted code were replaced: the pure-action pins on `build_model_request`,
  `decode_model_envelope` and `validate_model_payload_schema` now pin the domain functions they wrapped
  (`preparation.build`, `envelope.decode`, `validation.validate`: signature, purity, forbidden
  imports); the identity-ledger pin counts `prepare_model_request` as the one assigning action; the
  decode-binding and payload-binding pins became one pin on the admission binding (and that no
  `Decode` or `Validate` binding exists); the assembly pin asserts `Initialize` and `Prepare` and that
  `Assign`, `Validate` and `Build` are absent. The orchestrator's own pin (`only follows stage
  outcomes, and only the runner runs a stage`) covers the stage order's owner.
- **Decisions** (user, on my recommendations; the ones still open are in SPEC01 E1):
  - **DE1, 12 November 2026** ("yes i accept", on the eight questions the preflight raised): ADR 0030's
    Acceptance list is the full contract; `input` carries over and E8's definition declaration is not added
    to the step; a `request-model` step counts once toward the 1,024-step limit and once toward the
    workflow's execution ceiling, its stages bounded by its own allowance of at most 2 × (1 + `retry-limit`)
    provider calls; ADR 0039's route rule (`validateRunawayRoutes`) is replaced by branch tests on the kernel
    orchestrator, and ADR 0005:80-82 and `06-pipeline-nodes.md:281-282` ("exactly one retry") are amended; the
    test port rule is the mapping below; the proof that gates landing is offline (the request-projection
    pair, the step-trace pair and named integration assertions) and one live set follows on the user's
    go-ahead; the report and step-event versions advance in the change with no compatibility reader
    (SPEC01 §2.12).
  - **DE1b, 13 November 2026** ("yes for all 3 decisions"): a runtime orchestrator with runner-owned child
    bindings and one runner invocation per stage (ADR 0030:136-160), not a compiled stage graph; the non-kept
    request keys are engine-internal in E1; steps 2 and 3 first, reported at the end of step 3. Removing those
    keys from the `DataKey` enum was a follow-up: **decided no** 19 November 2026 (user: "E1 DataKey - NO"). It
    needs a kernel-private store for stage values and an ADR 0030 amendment for about 8 of 143 members, with no
    change to any model request, so the keys stay.
  - **DE1c, 13 November 2026** ("yes, recommendations approved"): the three evidence keys the E2E harness
    reads after a step (`provider_authorization_result`, `model_envelope_result`,
    `provider_invocation_result`) are recorded-retention keys, read through history, and every stage event of
    a kernel step carries its stage name (`action_started`, `action_completed` and `action_invalid` gain the
    optional `step_id` of `action_failed`).
  - **DE1d** ("accept recommendation, and continue implementing") **and DE1e** ("delete the actions and
    cleanup the tests"), 13 November 2026: `release-model-request` and `release-model-transport` stay,
    `Retire` is unchanged and the `retire-model-*` operations go with the old lifecycle, no alias; the five
    detailed request actions no production code calls are deleted, and the test files that used them as
    fixtures are ported onto the stage seam or deleted with a stated reason.
  - **DE1f, 13 November 2026** ("all the decisions are approved"): `model_payload_schema_result` is a fourth
    recorded-retention key; DE1's data-key rule is amended to the implemented one, a kernel step keeps every
    kept key it had published on every outcome and drops the eight internal keys whatever the outcome (stated
    once in `model-request-operations.md`, "The `request-model` step's data contract"); the `action.started`,
    `action.completed` and `action.invalid` log templates are not bumped; one live set, three runs per case,
    after landing.
- **Owners and rules:**
  - `src/domain/model_request_stage.zig` fixes the 17 stages (ADR 0030's 13, with the runaway check, the
    correction, the re-send and the two pre-call terminations each a stage); `model_request_kernel.zig` holds
    the step's contract, the transition table (`next`) and the eight engine-internal keys;
    `model_request_orchestrator.zig` follows only stage outcomes; the runner owns each stage through
    `executeBound` and bounds attempt-accounting entries by 2 × (1 + `retry-limit`) (`KernelAdmission`, proved
    at its seam: no real stage sequence reaches it, since the retry authority and ADR 0039's single re-send
    stop first); `Entry.request_stages` marks the one kernel entry, and `Registry.validate` checks its contract
    against `model_request_kernel.zig`, its capabilities as the exact union of its stages' (`bindRequestKernel`
    derives them from the stage contexts' ports) and its parameters as the preparation stage's plus
    `retry-limit`; `release-model-request` and
    `release-model-transport` retire exactly `model_transport.released_keys`, the kernel's `produces`, stated
    once.
  - A consumer that finds a request's producer goes through `workflow_model.startsRequest` (an architecture
    pin); a kernel step cannot end a workflow with no consumer.
  - An observer reads the evidence keys and `model_payload_schema_result` from recorded history, not from the
    current keys: after a correction the evidence still current when a retry-limit rejection ends the step
    depends on where the request stopped. `Trace.recordStep` observes every attempt of a step before its last
    (`observation.attemptRejection`), so a request admitted after a correction or a re-send still reports its
    protocol rejection, provider stop and capture receipts.
  - Under a baseline experiment a runaway re-send is a harness stop: the frozen binding's temperature is not
    the re-send's (unchanged by E1).
  - A rejection of the step's own closing work names no stage, and no offline run can induce one (that work
    makes no allocation in the proof run). The debugger archive accepts a call's action when it equals its
    caller chain's last operation or, for a `request-model` caller, its inference stage
    (`kernel.callActionBelongsTo`, a reader rule, not a shape).
  - Scripted tests choose each answer in `FakeLLMProvider`'s `before_invoke` and `after_invoke` hooks, the
    seam a kernel step has in place of an `invoke-model` step boundary; the runner's optional
    `request_stage_gate` (consulted before each stage, no capability) stops the provider compatibility probe
    after its one exchange, and only `Trace` sets it.
  - The packaged smoke keeps two denial cases (an operation of the removed lifecycle, a stage id), each
    rejected as an unknown operation; the 13 that passed only because the id is unknown are deleted.
- **Versions (step 6, 13 November 2026; SPEC01 §2.12):** the 20-10 and 20-18 sets were adjudicated before
  this change (DE1 decision 8). Each candidate was judged from its actual writer, and a contract whose
  members and decode rules did not change was not bumped. Advanced, with no compatibility reader:
  `spec-e2e-report` v17 to v18 (`retry_error` is `Exhaustion.Description`, which gained `stage`),
  `e2e-step-event` v2 to v3 (it embeds the same `retry_error`) and `specification-state` v25 to v26 (the
  persisted extraction contract's `parts` are now the `request-model` steps that start each request, with
  that step's operation and parameters; a v25 state is rejected with `InvalidSpecificationState`; ADR 0041,
  on hold, names v26 for its own change and takes v27 when it resumes, SPEC01 E0). Judged unmoved:
  `model-request-debug/v18` and `model-call-evidence/v3` (neither record has a step-action or stage member;
  only the values of `request_step` follow compiled step ids, and Spec's did not change), `request-source/v1`
  (`caller` and `preparation` keep their fields; for a `request-model` step the two name the same step),
  `feature-log/v2` and `event-columns/v3` (no column changed), `baseline-acquisition/v12` (it embeds the
  report, so a retained acquisition holding a v17 report no longer decodes, as after every earlier bump) and
  `action.started/v1`, `action.completed/v1` and `action.invalid/v1` (not bumped, DE1f: the row has the
  `step_id` column, F0002 fixes `message_template_id` as `<event_type>/v1` for every row, and ADR 0031 added
  the same optional member to `action.failed` without a bump; a bump needs a per-event template version and
  an F0002 amendment). Spelling counts: the report version is named on 66 lines in 15 test files, so the bump
  edited all of them (SPEC01 C45 stays open); the other two are named in one writer each.
- **`anyopaque` in the E1 files:** 2 lines, both in `model_request_child_bindings.zig` (the runner-owned
  context and the stage invocation, the same boundary as the other child-binding vtables); none in the
  orchestrator, the kernel contract or the stage list.
- **Final proof (step 7, 13 November 2026).** `zig build verify` passes on the final tree (147 of 147 steps,
  2,100 tests, the unit suite 1,975), as do `test-build-registration` and `test-build-isolation`. The interim
  projection retakes `e1-step4` and `e1-step5` are deleted; `e1-before` and `e1-final` stay as the evidence of
  E1. Request projection: `evaluations/request-projection/e1-final`
  was written by a fresh `test-integration` run on the final tree, and `diff -rq` against `e1-before` is
  empty, so what each request sends is unchanged. Step trace: `evaluations/step-trace/e1-final` was frozen
  from the same run (135 scenarios) and compared with `e1-before` by script, every scenario and every file:
  - `.trace`: 135 of 135 differ only in request-lifecycle lines (a request's stage lines became one
    `request-model` line, `retain-json-part` its own step, `retire-model-*` became `release-model-*`), and
    in 21 of them the retry-exhaustion line gained `:stage=advance-attempt`; every other line, in the same
    order, is identical. No other difference.
  - Summary `.json`: 135 of 135 equal except `steps` (18,016 fewer in all), `trace_sha256` and `files`;
    in 21 the `rejection` text differs only by the `:stage=` suffix; the `files` list differs only in
    `state/workflow.json` in 100 and is identical in 35.
  - Published files: every file a summary lists is byte-identical except `state/workflow.json`, which
    persists the compiled steps, in 100 scenarios (the extraction contract, `specification-state` v26).
  - **Evidence defect in `e1-before`:** it holds four scenarios the current layout cannot produce
    (`reuse_regeneration-127` and `-128`, `source_preservation-126` and `-127`) and 26 `.files`
    directories (20 whole, 6 partly) that no summary lists. They are leftovers of an earlier run's
    numbering: the trace writer never deletes an earlier run's files, and the freeze copied the whole
    directory (the preflight's "402 files" counted them). They are older than the rest of the freeze and
    were left as taken; the 135 current scenarios are the comparison.

### Mapping of the 196 lifecycle tests (DE1 decision 6)

**Provenance.** The original file text is not retained (no version control is read), so the table is
reconstructed from the final file and the changes made while porting. The figures reconcile with the
preflight's: 196 original tests = 177 kept + 19 deleted (the 10 listed below and the 9 marked `deleted`
in the table), and 177 + 32 new = the 209 now in the file. **Dispositions:** *seam* = unchanged, one
stage or a chain of stages driven through the seam registry (a step list lost the removed `validate`
and `build` steps, or `decode`); *port* = the test body changed because the detailed variant it
compared or looped over is gone, an assertion was retargeted to the surviving owner, or its YAML
mutation loop was trimmed; *re-drive* = a cancellation boundary or a release step recomputed for the
shorter chain. The counts are 36 port, 13 re-drive and 128 seam. **YAML-shape class (DE1 decision 6):**
the 20 tests marked `YAML-shape class` in the Note column are the ones whose subject was YAML shape
through the stage seam: parameter, dependency, outcome-mapping or policy mutations of one stage's
declaration, or a forged compiled step. (An earlier reading counted 27; the count could not be
reproduced from the test names, and this table marks each one.) A test whose only subject was YAML
shape is deleted (9: #10, #19, #27, #37, #67, #73, #86, #149, #160), its rows that name a surviving
parameter moved into `request-model: the compiler rejects what the one contract does not allow`. A
test that also asserted a forged compiled contract refused where it runs lost its YAML loop and kept
that half (4 trimmed: #55, #65, #130, #142). A test that asserts a registry contract rule or a forged
compiled step, or a resource binding the kernel carries, stays (7 kept: #2, #24, #31, #46, #78, #153,
#163). No test that asserts a lifecycle outcome, accounting, evidence or cleanup was deleted for being
YAML shape, and no deviation from DE1 decision 6 remains.

| # | Test | Disposition | Note |
| --- | --- | --- | --- |
| 1 | static JSON guidance stays separate from dynamic input and source capture | port | looped over both preparation paths; one now |
| 2 | static context rejects missing resources and conflicting resource kinds before preparation | seam | YAML-shape class, kept: the compiler's resource-kind binding for the `context` parameter, which the kernel carries and no kernel test exercises |
| 3 | protocol corrections retain static context dynamic input and registered controls | seam | |
| 4 | preparation publishes the request, its binding evidence and the selected schema in one delta | port | compared the detailed chain with the combined step; asserts the one path |
| 5 | runner rejects foreign preparation children without accepting the successor | port | renamed; one path |
| 6 | failed preparation selection publishes neither a ledger successor nor partial preparation | port | renamed; one path |
| 7 | post-call accounting preserves native invocation failure and reports its own stale revision | seam | |
| 8 | native domain packets traverse generic fake provider execution without resource or request substitution | port | release asserted on `released_request[_and_input]` |
| 9 | native YAML preparation retains one generic request across distinct steps | port | release call retargeted |
| 10 | compiler rejects missing preparation dependencies and consumer rebinding | deleted | YAML-shape class: parameter and dependency mutations of one stage. Its rows that name a surviving parameter moved into `request-model: the compiler rejects what the one contract does not allow` (missing slot and prompt, slot of the wrong kind, a prompt bound to a result resource, an absent result schema) |
| 11 | one unauthorized slot fails preparation without invoking a consumer | port | one path |
| 12 | each execution has fresh identities and rejects a foreign retained request | port | one path |
| 13 | cancellation at every preparation boundary stops the compiled workflow | re-drive | three boundaries |
| 14 | native preparation releases partial allocations and unapplied deltas | port | one path |
| 15 | retained request consumers still require policy permission and available workflow tokens | seam | |
| 16 | consumer contracts cannot replace retained resources controls or retired size policy | seam | |
| 17 | YAML accounting publishes applied attempt evidence without rebinding or provider work | seam | shorter step list |
| 18 | YAML accounting permits only the declared retries after the initial execution | seam | |
| 19 | accounting schema rejects missing invalid excessive hidden and policy retry parameters | deleted | YAML-shape class. The retry-limit rows (missing, negative, overflow, wrong kind, unknown parameters) moved into the kernel compiler test; the policy row was already there |
| 20 | accounted attempts are isolated and foreign evidence cannot reach a consumer | seam | shorter step list |
| 21 | accounting cancellation and allocation failures retain no partial evidence | re-drive | boundaries 0..3 |
| 22 | new logical requests get initial attempts without resetting the YAML operation bound | seam | |
| 23 | forged accounting transitions and rejected deltas cannot publish attempts | seam | |
| 24 | runner rejects tampered accounting permissions and registry rejects hidden accounting | seam | YAML-shape class, kept: a forged compiled step and a registry contract rule, not YAML parameter shape |
| 25 | runner binds retry authority to the accounting step not the request origin | seam | |
| 26 | YAML assigns the inference operation to the existing attempt without external effects | seam | |
| 27 | assignment rejects missing dependencies and any parameter | deleted | YAML-shape class: a stage has no YAML parameters; the kernel test rejects an unknown parameter of any kind (`kind: inference`, `attempts`, `transition`) |
| 28 | an assigned operation blocks a YAML retry even after its pipeline evidence is consumed | seam | |
| 29 | foreign attempt and assignment evidence never reach an assignment or consumer | seam | |
| 30 | assignment cancellation and allocation failures publish no partial ledger or evidence | re-drive | boundaries 0..4 |
| 31 | assignment registration and compiled graphs reject hidden authority | seam | YAML-shape class, kept: registry contract rules and a forged compiled step |
| 32 | a terminal operation makes retained assignment evidence stale | seam | |
| 33 | forged assignment proposals and rejected deltas cannot publish an operation | seam | |
| 34 | assigned evidence retains its canonical record and request until destroyed | seam | |
| 35 | YAML authorization prepares one private lease for the assigned operation and cleans up | seam | |
| 36 | authorization failure facts and cancellation stay distinct and follow declared outcomes | seam | |
| 37 | authorization takes its deadline from the catalogue and rejects any YAML deadline parameter dependencies and capability permission | deleted | YAML-shape class: only YAML parameter and dependency mutations of one stage. The deadline comes from the catalogue (#40 to #42), and the kernel test rejects `timeout-ms` and `requestTimeoutMs` |
| 38 | duplicate preparation and foreign lease results cannot authorize another operation | seam | |
| 39 | authorization guards expiration overflow unavailable clocks and absent adapters | seam | |
| 40 | authorization binds each slot's catalogue entry deadline so two entries get different deadlines | seam | |
| 41 | authorization fails closed on a zero catalogue deadline the decoder could never admit | seam | |
| 42 | authorization binds the selected entry deadline to every provider operation including protocol corrections | seam | |
| 43 | authorization cancellation and allocation faults release all unpublished capabilities | re-drive | boundaries 0..5 |
| 44 | authorization validates deposited facts and releases backing after mid-preparation cancellation or expiry | seam | |
| 45 | forged authorization results and rejected deltas publish no lease and destroy backing | seam | |
| 46 | authorization compiler and registry reject hidden producers and a forged deadline parameter | seam | YAML-shape class, kept: forged compiled steps and registry contract rules, not YAML parameter shape |
| 47 | YAML pre-call request closure preserves failure and cancellation without provider calls | seam | |
| 48 | pre-call request closure maps both request states and retains immutable owners after cleanup | seam | |
| 49 | YAML pre-call request closure after inference preserves its response and single token charge | seam | |
| 50 | runtime cancellation before pre-call request closure leaves no hidden ledger transition | re-drive | cancel at step 6 |
| 51 | pre-call request closure rejects missing foreign stale duplicate and prepared evidence | seam | |
| 52 | pre-call request closure requires every operation terminal | seam | |
| 53 | pre-call request closure rejects forged successors and cancellation before publication | seam | |
| 54 | pre-call request closure allocation failures release every owner and deposited capability | seam | |
| 55 | pre-call request closure rejects YAML assertions missing prerequisites and forged projections | port | YAML-shape class, trimmed: the YAML mutation loop is deleted; what remains is `pre-call request closure refuses a forged compiled contract where it runs` |
| 56 | YAML pre-call termination preserves authorization failure and cancellation | seam | |
| 57 | pre-call termination rejects prepared missing duplicate and stale evidence without mutation | seam | |
| 58 | pre-call termination rejects foreign inputs and invalid authorization facts | seam | |
| 59 | pre-call termination and terminal-result consumers require no clock or provider deadline | seam | |
| 60 | authorization result consumers require exactly one current lifecycle phase and prepared leases still need a clock | seam | |
| 61 | pre-call termination releases deposited backing once and retains evidence after runner cleanup | seam | |
| 62 | runtime cancellation abandons authorization without hidden pre-call termination | seam | |
| 63 | pre-call termination rejects forged deltas and cancellation before publication | seam | |
| 64 | pre-call termination allocation failures release every owner without calls or token usage | seam | |
| 65 | pre-call termination rejects YAML assertions missing prerequisites and forged compiled contracts | port | YAML-shape class, trimmed: the YAML mutation loop is deleted; what remains is `pre-call termination refuses a forged compiled contract where it runs` |
| 66 | YAML advances the logical request once while preserving its request attempt operation and lease | seam | |
| 67 | request lifecycle YAML rejects hidden transitions retry rebinding and absent authorization | deleted | YAML-shape class: `transition` and other parameters of one stage, which the kernel fixes; an unknown parameter is rejected by the kernel test, and absent authorization is #68 |
| 68 | failed cancelled expired and foreign authorization cannot advance a logical request | seam | |
| 69 | stale request-ledger snapshots cannot reset invocation or reach later consumers | seam | |
| 70 | forged lifecycle successors and rejected deltas never publish request invocation | seam | |
| 71 | request lifecycle cancellation allocation faults and compiler tampering fail closed | re-drive | boundaries 0..6 |
| 72 | YAML provider invocation publishes canonical evidence with the original lease deadline | seam | |
| 73 | provider invocation YAML rejects missing unknown hidden and replacement parameters | deleted | YAML-shape class: the `transition` parameter and others of one stage, which the kernel fixes; an unknown parameter is rejected by the kernel test, and the missing authorization is #74 |
| 74 | provider invocation requires an invoked request and rejects failed cancelled expired and foreign leases | seam | |
| 75 | provider invocation rejects forged transitions and deltas without publishing state or evidence | seam | |
| 76 | invoked evidence cannot cross executions or outlive its canonical status | seam | |
| 77 | provider invocation cancellation allocation failures and retained evidence clean up exactly once | re-drive | boundaries 0..7 |
| 78 | provider invocation accounting permission and exact compiled profile cannot be hidden or weakened | seam | YAML-shape class, kept: registry contract rules and a forged compiled step |
| 79 | provider invocation rechecks cancellation and lease deadline after allocating candidate evidence | seam | |
| 80 | native YAML invokes one model call and retains unparsed output and actual usage | seam | |
| 81 | YAML invocation preserves every stopped outcome and charges its actual usage | seam | |
| 82 | runner logs every provider-applied stop with its exact reason and stops on log failure | seam | |
| 83 | YAML invocation preserves failures and blocks further calls when usage is unavailable | seam | |
| 84 | YAML invocation accounts exact budget exhaustion and overshoot before blocking subsequent calls | seam | |
| 85 | YAML invocation cancellation stays distinct without fabricated usage | seam | |
| 86 | YAML call rejects missing dependencies controls and policy permission | deleted | YAML-shape class: the stage takes no parameters, and the policy-permission rows are in the kernel test (a policy without the model-provider capability) |
| 87 | workflow result retains the exact budget rejection and does not follow a YAML failure edge | seam | |
| 88 | YAML call guards cancellation expiry and absent adapters before effects | seam | |
| 89 | post-call cancellation deadlines malformed associations and usage fail without replay | seam | |
| 90 | rejected invocation deltas retain actual usage without publishing candidate data | seam | |
| 91 | YAML invocation owners and token usage are isolated between executions | seam | |
| 92 | YAML invocation allocation failures release pending responses and consumed or unused leases | seam | |
| 93 | response admission preserves selected requests captured authority and serialized request sizes | port | compared the detailed and combined chains and wrote a wire dump nothing read; asserts the one chain |
| 94 | response admission permits only the exact pure output pair | port | the foreign-parameter variant names the preparation parameters |
| 95 | response admission rejects missing and foreign observation authority without partial publication | seam | |
| 96 | outcome projection rejects replayed sealed admission outputs from a prior attempt | port | was decode, validate and admit modes; admit only |
| 97 | stale sealed protocol correction cannot authorize a later rejected attempt | port | one path |
| 98 | compiler rejects failed request closure routed through unrelated success | seam | |
| 99 | unrelated successful operation cannot discard a prohibiting workflow outcome | seam | |
| 100 | runner preserves failed native closure when compiled control flow is forged | seam | |
| 101 | runner rejects an unrelated filesystem write before invoking its binding | seam | |
| 102 | runner rejects an unrelated model call before provider invocation | seam | |
| 103 | bounded protocol assignments continue many valid units and stop repeated or alternating failures | re-drive | seam release; `decode` assertion removed |
| 104 | native repair progress permits independent requests while retaining the global token budget | re-drive | seam release |
| 105 | dependent reviews retain parent allowances through initial protocol correction and global accounting | re-drive | seam release |
| 106 | protocol retries retain only latest repeated or alternating decoder rejection until local exhaustion | port | one path |
| 107 | selected review nesting and sibling loss retain correction scope through recovery or exhaustion | port | one path; the decode-only assertion removed |
| 108 | protocol repetition requires the current correction association and same typed rejection | seam | |
| 109 | correction handoff releases copied rejection context at every allocation failure | port | step list and re-send index recomputed; decode-only expectation removed |
| 110 | metadata and diagnostic echoes exhaust protocol retries without acceptance or extra accounting | seam | |
| 111 | a first runaway is re-sent once, even at retry-limit 0, and its admitted response closes the request | seam | |
| 112 | every runaway re-send is logged before it is sent, and a logging rejection prevents it | seam | |
| 113 | a re-send refused before it is sent is not logged as re-sent | seam | |
| 114 | the runner refuses a second re-send of one attempt | seam | |
| 115 | a re-send keeps the full prepared identity of the attempt it repeats | seam | |
| 116 | a first runaway is not logged as a missing final answer, and a missing final answer still is | seam | |
| 117 | a runaway on the re-send fails a required request with its typed diagnostic | seam | |
| 118 | a re-sent response passes the same admission and its rejection takes a correction at the configured temperature | seam | |
| 119 | a protocol correction that runs away is re-sent once with its correction intact | seam | |
| 120 | protocol retry budget overshoot charges the response before decoding and blocks another call | seam | |
| 121 | corrected protocol responses pass schema validation before request closure | port | one path |
| 122 | YAML request closure accepts only the schema-valid candidate and preserves content rejection | port | one path |
| 123 | YAML request closure preserves provider stops failures cancellation and invalid UTF8 | seam | |
| 124 | request closure rejects every missing input stale ledger and duplicate closure without mutation | seam | |
| 125 | request closure rejects foreign payload terminal attempt and request evidence | seam | |
| 126 | request closure refuses an additional assigned or invoked operation despite terminal evidence | seam | |
| 127 | request closure needs no live lease deadline or remaining token budget and retains ownership | seam | |
| 128 | request closure rejects forged successors suppressed outcomes and cancelled publication | seam | |
| 129 | request closure releases owned ledgers and responses on allocation failure for every outcome | seam | |
| 130 | request closure YAML rejects missing evidence hidden reasons and forged compiled contracts | port | YAML-shape class, trimmed: the YAML mutation loop is deleted; what remains is `request closure refuses a forged compiled contract where it runs` |
| 131 | YAML provider completion closes only the operation independently of payload validity | seam | |
| 132 | YAML provider completion preserves stopped failed cancelled and unsafe response facts | seam | |
| 133 | YAML completion needs no live lease and works at exact token exhaustion | seam | |
| 134 | YAML completion releases unused authorization after provider-side cancellation exactly once | seam | |
| 135 | YAML completion rejects duplicate stale and missing evidence without altering the ledger | seam | |
| 136 | YAML completion rejects foreign observation and invocation evidence | seam | |
| 137 | terminal evidence cannot authorize a consumer in another execution | seam | |
| 138 | YAML completion evidence and response owners survive runner cleanup | seam | |
| 139 | YAML completion rejects unvalidated response associations without inventing a terminal result | seam | |
| 140 | YAML completion rejects fabricated terminal facts suppressed failures and cancelled publication | seam | |
| 141 | YAML completion releases all retained owners on every allocation failure and terminal branch | seam | |
| 142 | completion YAML rejects missing observations and outcome delivery or selection overrides | port | YAML-shape class, trimmed: the YAML mutation loop is deleted; what remains is `provider completion refuses a forged compiled contract where it runs` |
| 143 | runner logs normalization once with call provenance and stops on log failure | port | one path |
| 144 | approved repeated and partial field prefixes avoid protocol correction | port | one path |
| 145 | normalization never bypasses schema rejection or the protocol retry allowance | port | one path |
| 146 | YAML payload validation uses each exact compiled schema and retains the same candidate | port | one path |
| 147 | YAML payload validation preserves protocol provider cancellation and observation rejection | port | one path |
| 148 | YAML schema evidence retains the tree request and response after all upstream cleanup | port | one path |
| 149 | YAML payload validation rejects missing evidence and hidden schema or retry overrides | deleted | YAML-shape class: the admission stage takes no parameters; an unknown parameter is rejected by the kernel test, and missing evidence is #95 |
| 150 | YAML payload validation allocation failures release retained candidates on every outcome | port | one path |
| 151 | YAML payload validation remains available at the token budget without another charge | port | one path |
| 152 | YAML payload publication rejection and cancellation release evidence without consuming the candidate | port | the spy wraps the admission binding only |
| 153 | compiled payload validation cannot bypass its candidate or add effects | port | one path; YAML-shape class, kept: a forged compiled step |
| 154 | YAML validates a complete observation without decoding or charging tokens twice | seam | |
| 155 | YAML observation validation preserves every stop and provider failure without another charge | seam | |
| 156 | YAML observation validation retains provider cancellation without fabricating evidence | seam | |
| 157 | YAML observation validation rejects unsafe UTF-8 after accounting its reported usage | seam | |
| 158 | YAML observation consumers reject cross-execution results and stale invoked evidence | port | the next stage is the admission step |
| 159 | validated observation owns its request and response after source values and runner cleanup | seam | |
| 160 | observation YAML rejects missing inputs hidden operations and parameter overrides | deleted | YAML-shape class: the stage takes no parameters; an unknown parameter is rejected by the kernel test, and missing inputs are #95 and #158 |
| 161 | observation validation releases all references on every allocation failure | seam | |
| 162 | rejected validation deltas and runtime cancellation release evidence without changing usage | seam | |
| 163 | compiled observation validation cannot hide its dependencies or add a capability | seam | YAML-shape class, kept: a forged compiled step |
| 164 | configured parts keep admitted siblings through protocol recovery and exhaustion with exact accounting | re-drive | seam release |
| 165 | registered non-Spec typed consumer composes references and enforces its own eligibility | re-drive | seam release |
| 166 | composition application handoffs release retained parts and requests at every allocation failure | re-drive | seam release |
| 167 | production request capture failure records non-delivery and response capture failure retains usage | seam | |
| 168 | production source snapshot capture failure preserves its cause and unsent accounting | seam | |
| 169 | production capture accepts an authorized repair packet without a single producing call | seam | |
| 170 | production capture attributes inference bodies to the existing request ledger | seam | |
| 171 | production Bedrock composition executes inference validation and request closure from YAML | seam | |
| 172 | production Bedrock YAML records budget overshoot and blocks another call | seam | |
| 173 | production Bedrock missing credentials follow explicit pre-call termination without effects | seam | |
| 174 | ADR 0039: a repeated runaway is captured in full at debug before its failure, and only its events survive higher levels | seam | |
| 175 | production missing-answer observation retains usage and can close without correction | seam | |
| 176 | missing answers share protocol allowance through mixed failure and successful recovery | port | one path; the decode-only assertion removed |
| 177 | packet result selection binds one immutable named schema and fails before invocation when absent | seam | |
| 178 | retained semantic assignments require complete current packet request binding and accepted origin | seam | |
| 179 | retained semantic assignments preserve the actual accepted correction attempt | seam | |
| 180 | a request binds native exclusions to the one canonical schema | port | was "detailed and consolidated requests bind native exclusions to the same canonical schema"; one path |
| 181 | protocol correction retains the selected integer choice and assembly requirements and rejects a value outside it | seam | renamed by C27 (E4 below); it rejects a value outside a one-value choice instead of an echoed handle |
| 182 | protocol correction retains summary and signal guidance selection bounds categories and evidence | seam | |
| 183 | composition protocol corrections keep complete assignment and grouped defects through recovery or exhaustion | port | one path |
| 184 | retained semantic selections bind native exact scope independently of unchanged input bytes | seam | |
| 185 | a packet request shares the global budget and overshoot fails the run | seam | |
| 186 | global exhaustion and unknown usage block a packet request before sending | seam | |

**Deleted with the decode, payload-validation and runaway-route stages (10), each with the test that covers its intent:**

| Test | Reason |
| --- | --- |
| YAML decoding retains syntax-only evidence and rejected outcomes with exact accounting | asserted a decode step with no schema; the decode stage is part of admission. The syntax matrix is `model_envelope_test.zig`, the rejection and accounting are #147 and #150 |
| YAML decoder never converts stopped failed cancelled or rejected observations into protocol invalid, except a first runaway for its re-send | #147 runs the same plans through admission |
| decoded YAML candidate keeps its tree and original evidence after all source-value cleanup | #148 |
| YAML decoding rejects absent evidence and parameter or outcome overrides before execution | #149 |
| YAML decoder rejects foreign sealed observations without rebinding or a new provider call | #95 |
| YAML decoder releases parse trees and retained evidence on every allocation failure | #150 |
| YAML decoding releases rejected deltas and cancelled trees without consuming its evidence | #152 |
| compiled decoding contracts cannot bypass evidence or add a provider capability | #153 |
| YAML payload validation rejects foreign decoded and nondecoded evidence without rebinding | the stage no longer takes decoded evidence as input; #95 and #158 cover foreign observation evidence |
| the compiler requires every continuing admission to route a runaway to its one re-send | asserted `validateRunawayRoutes`, deleted by DE1 decision 5; the orchestrator's branch tests (`a runaway takes the re-send, not the correction`, `an invalid response takes one protocol correction and returns to attempt accounting`) and #111 to #119 cover the branches |

## E4. Generic repair operations (ADR 0033)

**Kept 14 November 2026** (user: "yes", to keeping E4 for its reduced brittleness; no outcome improvement is
claimed). The `reference-text` and `specification-support` routes stay registered, and `model_text_wire.zig`
`insertion` keeps recognising and rejecting a model-authored `{"kind":"exact_copy"}`: only its comment changed.

**Built** (steps 1 to 7): the contract-variant mechanism (ADR 0030 "Contract variants": registry admission per
variant, selection before compilation, graph and publication rechecks, the runner's `Entry.contractFor`); the
four generic repair operations with 13 owners and 29 variants (`repair_owner.zig`, `repair_workflow.zig`, each
owner binding's `effects`); the Spec workflow's 32 repair steps run them with `owner`. Only Specify's 13
owners exist; Plan, Tasks and Implement owners wait for the quality gate (ADR 0034). ADR 0033 and its
pointers read implemented, and one specification of the four operations replaces the per-owner entries in
[13-04](../design/contracts/actions/13-04-model.md#generic-repair-operations). Q14 b3 extended the
specification-unit repair route these operations replace, and b4 will remove its insert; E4 is a prerequisite
of neither (SPEC01 Q14). It landed under §2.12, as retained reports carry repair keys; no persisted contract
moved.

**Decisions** (user, on my recommendations):
- **DE4, 13 November 2026** ("yes to all 10 decisions", to the E4 preflight's ten recommendations; E1 was
  kept, so ADR 0033's precondition 1 held):
  1. E4 builds ADR 0030's contract-variant mechanism (registry, compiler, runner) as its own early steps, with
     ADR 0030:428-445 as its test list, in the same landing; E1 built none.
  2. ADR 0033's choices 2-3 are confirmed: the 13 owners, source omission's merges split in two. `owner` is
     checked against native facts, at compilation where the variant's required keys prove it, otherwise by a
     terminal runner rejection with a closed diagnostic. It selects no policy, scope or defect identity.
  3. Choices 4-5 are confirmed (already in 22-repair.md:15-18 and :713-716): a "compiled operation" is the
     compiled step instance; §22.1's "distinct" means authorization categories and owners, not operation IDs.
  4. Choices 7-8 are confirmed: all Specify owners convert in one change on offline evidence; one live set
     follows landing only on the user's go-ahead (ADR 0033 choice 6 is moot).
  5. The no-invention branch is removed from ADR 0033:138-139 and its acceptance list (no owner has it); the
     wider design text followed on 14 November 2026 (SPEC01 §8).
  6. Variant retry maxima equal today's YAML values (128, 1, 1, 64, 2); the text and extraction merges still
     forbid `retry-limit`; native key populations are unchanged.
  7. The dispositions authorizer drops its unreachable `more` and the matching YAML edge (ADR 0046).
  8. The freeze compares defect-key bytes (the repair `Family` type names are not renamed) and the step trace
     prints the owner; repair evidence per scenario is frozen too.
  9. The owner is shown through the step's declared parameters; no new report field and no version bump.
  10. The change edits the accepted ADRs' pointers and stale prose (ADR 0005, 0023, 0031, 0033 "three
     reconciliation authorizers", 0030 "two users"), design.md §22 and §32, and deletes or updates the
     per-owner entries in contracts 13-03 and 13-05.
- **14 November 2026** ("yes", to my recommendations): the `reference-text` and `specification-support`
  routes stay registered (against removing two owners and 8 variants); `model_text_wire.zig` `insertion` keeps
  recognising `{"kind":"exact_copy"}` with no `claim_id` and rejecting it as an encoded insertion, and only
  its stale comment was reworded; one live set (3 runs per case) on this build; E4 is kept; the E5 preflight
  starts.

**Live set, 14 November 2026** (build `dbebf8ce`, modified, `spec-e2e-report/v18`; three runs per
development case): all six runs published (9 sends each, 11 in one); five passed adjudication and one
failed on a critical criterion. hello-world 96.43%, 100%, 96.43% (no accuracy defect; quote marks around a
code span in one, an entity on a no-data feature in another); loan-renewal 96.43% (one minor
`unsupported_addition`, "records the loan as renewed"), 85.71% **failed** (`successful-renewal` 2: AC-001
states "fourteen days" and drops "calendar", a `weakened_obligation` from the records generation, the
recorded 'lossy repeats' model limitation, SPEC01 §3, not a repair defect: the run's one repair inserted
a clean AC-002), 100%. Tokens 12,704 to 12,820 (hello-world) and 16,388 to 19,350 (loan-renewal; 19,350 is
the run with the insert repair and two more sends). Three repairs ran live through the generic operations
(two deletes, one insert, all on the specification-unit route, all helpful); no run took the
`reference-text` or `specification-support` routes. The E1 set passed all six runs and each pre-E1 set had
one non-passing loan-renewal run; at three runs per case none of this is a difference, and E4 changes no
request byte, so it is reported as no regression, not as a benefit. Evaluations:
`evaluations/e2e/2026-11-13T23-47-*`; adjudications in `evaluations/adjudications/`.

**Step 5 implemented 14 November 2026** (user: "yes implement step 5"; DE4, the ten decisions approved).
The 29 per-owner repair operations, their 29 action files and the seven owner bindings' action wrappers
are deleted; the four generic operations (`authorize-repair`, `build-repair-input`, `parse-repair`,
`merge-repair`) hold the owner bindings by value and select one by the step's `owner`. **Defect class
named:** none; the change reduces brittleness (29 registrations, 29 wrappers and 29 contracts to keep in
step with each other) and claims no semantic benefit. The request projection is byte-identical to the one
before E4, so what each request sends is unchanged. **Accepted finding** (user, 14 November 2026, "yes"):
the retained-merge `authorization` digest differs in 9 scenarios of the step trace, because of E9 (below);
every other trace file is identical to step 4's.
- **Where the contract data lives now:** once, in each owner binding's `effects`
  (`repair_owner.Effects`: requires, optional, produces, replaces, invalidates), which the generic
  operation's variants are built from; the outcome, role, association, gates and retry maximum are in
  `repair_workflow.zig` and `repair_owner.zig`. The source-omission rules moved from five action files to
  `src/domain/source_omission_repair.zig`.
- **Measures** (recomputed 14 November 2026 for the review fixes below; two baselines, because step 3
  registered the generic operations beside the 29 per-owner ones):
  - Registered repair operations 29 to 4 (variants 10, 6, 6, 7). Native registry entries (excluding the
    core and request entries): 137 to 112 against the tree before E4 (25 fewer: 29 removed, 4 added), and
    141 to 112 against the end of step 4 (when both sets were registered). The 29 `Assembly` fields and init
    lines are gone; the generic operations hold the owner bindings by value.
  - Data keys are unchanged: the nine repair keys of `pipeline.zig` (`specification_coverage_repair`,
    `specification_support_repair`, `source_omission_repair`, `reference_reconciliation_repair`, the
    authorization and result keys of reference-text and reference-extraction, and
    `specification_repair_authorization`) stay, because the owner bindings the generic operations hold read
    and write the same keys; the change removes registrations, not data flow.
  - Files a new repairable owner touches (a variant, not a new operation): before E4, one `Action` file per
    operation it needed (up to four), one registry entry and one `Assembly` field each, one contract each,
    and the YAML steps; after E4, its owner binding (`effects` and its bound domain functions), one
    `RepairOwner` arm in `repair_owner.zig`, one arm in each generic operation it joins in
    `repair_workflow.zig` (the architecture pin counts the arms), one `frozen` row and the YAML steps. The
    registry, the compiler and the four generic contracts do not change.
  - **Defect class named:** none. ADR 0033 chose structural-only evidence for E4 (an approved deviation
    from AGENTS.md "Model output, prompts and evidence"): it changes no prompt, no admission rule and no
    published-output behaviour, and no live run is claimed for it.
  - Action files 188 to 159 (29 deleted, one per removed operation id; the ids are the list in
    `removed_operations` of `repair_operations_test.zig`); about 1,240 lines of action code replaced by
    `effects` declarations, direct domain calls and one 58-line domain file. Owner binding files 7 to 7
    (each rewritten); `repair_workflow.zig` 272 lines.
  - Spec YAML: 910 lines, 32 repair steps naming an `owner`, unchanged by step 5.
  - Tests: unit suite 2,004 to 2,004 (3 added, 3 removed by C27), then 2,007 after the review fixes (3
    real-facts and property tests added, one test replaced), then 2,012 after the final-review fixes (5 tests
    in `src/repair_routes_test.zig`; two existing owner-mismatch tests now pin the specific error);
    `test-architecture` 195; `test-model-request-workflow` 507; `test-integration` 128 with no failed row.
  - `anyopaque`: none in the generic operations, the owner bindings or the new domain files; none added.
- **Old test or pin to replacement:**

| Before step 5 | After |
| --- | --- |
| step 3's equivalence test, which compared each variant with the registered per-owner contract | `every variant states what the per-owner operation it replaced stated, but for the named differences`: a fixed 29-row table (`frozen`) taken from the 29 old contracts on 14 November 2026, before they were deleted; it asserts requires, optional, produces, replaces, invalidates, side effect, role, association, gates, outcomes (less `unreachableOutcome`), retry scope and maximum, and the selector and `retry-limit` parameter, and that the table has 29 rows each served by its owner |
| run tests that built each per-owner assembly field | `a generic operation runs the selected owner's binding and fails as that binding fails` (all 29 variants; the operation's field is the binding's own type) |
| none | `a workflow that names a removed per-owner repair operation is rejected as an unknown operation, at a step and in a called subgraph` (29 ids at two positions, with a control that compiles `merge-repair` at both) |
| none | `the production registry holds the four generic repair operations with their variants, and none of the 29 they replaced` (the composition root's own registry validates; 10, 6, 6 and 7 variants; no other operation has variants) |
| architecture pin `candidate repairs share authority and expose only native scoped operations` read each action's `Action.contract` | the same pin reads each owner binding's `effects` and asserts the generic operations are capability-free and every variant's side effect is none |
| none | architecture pin `no per-owner repair operation remains: the four generic operations are the only registered repair operations`: four `variantEntry(generic_repair.` and none of the per-owner `entry(` families in the composition; no owner binding imports an action, names `Action.contract` or holds an `action` field; no file under `src/actions` has `repair` in its name |
| packet-guidance pin listing the per-owner repair actions that require `.packet_guidance` | the pin walks the four operations' variants and asserts exactly seven (operation, owner) readers: authorize for specification-unit and specification-support; build-input for reference-reconciliation, source-omission, specification-unit and specification-support; merge for specification-support |
| `reference_reconciliation_test.zig` read the per-owner action contracts | reads `repairs.Authorize(.summary).effects` and `repairs.BuildInput.effects` under the generic ids |
- **E9 (applied), the superseded exact-handle correction:** deleted `ValueChoices.permits`, the `unknown_exact` arm of `ValueChoices.correction`
  (the issue's own description is used, as for every other reason), `typed_text.Issue.rejected_exact` and its
  two assignments (the text validator and `recognizeInspected`), and the assertions that read it
  (`typed_text_test.zig`, `packet_guidance_test.zig`, `specification_generation_test.zig`). Kept: the
  first-node and last-node narrowing in `recognizeInspected`, which is the issue's own located range and
  cannot be shown unreachable. **Effect not foreseen in E9:** an authorization's id is the SHA-256 of the
  JSON of its owner, revision, target, operation, dependencies and rule; a rule embeds the
  `typed_text.Issue` (the specification rule's `text_issue`, the reconciliation rule's rejection), so
  removing the member removes its key from those bytes. In 9 of the 135 step-trace scenarios
  (`spec-generation-existing` 005, 008, 018, 020, 024, 028, 054, 055 and 065) a retained merge's
  `authorization` digest, and the permit digest derived from it, differ from step 4's; no other field of any
  trace, summary, state or `.repairs` file differs. The cause is established by reading the code, not by
  restoring the member. `state/workflow.json` is identical in all 135 scenarios, so the id is not in the persisted state; it is
  in the retained-merge evidence (`.repairs`, and the report's `repairs`), whose schema is unchanged.
  **E9's defect class:** none scored. The only model-facing change is the correction text for an unknown
  exact copy in model prose, which now falls to the issue's own description without the
  `repair_tails.value_choices` tail; no scenario or live run shows that path reached, so its reachability in
  live runs is not established.
- **C27 (applied):** the `.construct` singleton choice was set only in tests (SPEC01 §10 C27, ADR
  0020:26-28). Deleted: `IntegerChoice.singleton` and `constructedValue`, `omitConstructedField` with its
  branch and check in `restrict`, the copy in `model_input_packet`, `constructBound` and `constructFields`
  with their four callers (specification collection, specification repair parse, atomic repair parse, the
  composition retention), and the fixture's `modelWire` and `omitScriptedNativeFields`. Tests: three
  singleton tests deleted (`composition reconstructs native singleton choices while retaining the original
  admitted response`, `native singleton fields reconstruct by bound occurrence without changing raw
  responses`, `explicit native singleton construction omits only determined tagged fields`); the E1 table's
  row 181 is now `protocol correction retains the selected integer choice and assembly requirements and
  rejects a value outside it`, which rejects a value outside a one-value choice instead of an echoed
  handle; the retained F10 to F12 replay (`representation_admission_tests.zig`) restores the captured
  handle in the test itself, so the frozen observations are unchanged. The projection and the trace
  retaken after C27 are byte-identical to those before it. **Left:** `model_text_wire.zig` `insertion`
  still accepts an `exact_copy` object with only its `kind` (its comment names the deleted singleton);
  whether prose holding such an object is still recognised as a wire object is a model-output admission
  decision, so it is not changed here.
- **Versions this step moves:** none (the final measures below). **Remains for step 6:** the docs that still
  describe the 29 operations or the singleton: C13-03 and C13-05 per-owner entries, the "not yet
  implemented" pointers and the three-reconciliation-authorizers prose of ADR 0005, 0023, 0031 and 0033,
  ADR 0030 "two users", design.md §22 and §32, C22, F0005, F0100, and
  `test/calibration/authoring-associations/README.md:139-140` (`constructBound`): done in step 6.

**Final measures and proof (step 7, 14 November 2026).** E4 is a structural change and claims no semantic
benefit; its defect class is none (ADR 0033's structural-only evidence, an approved deviation).
- **Evidence kept:** `evaluations/request-projection/e4-before` and `e4-final`, `evaluations/step-trace/e4-before`
  and `e4-final`; the interim `e4-step3` to `e4-step6a` directories are deleted. `e4-final` was written by a
  fresh `test-integration` run (a new `SDDE_REQUEST_PROJECTION` value forces it) on the final tree; every one of
  the 135 `.repairs` files was rewritten by it. **Projection:** `diff -rq` of `e4-final` against `e4-before` and
  against the step 6a retake is empty. **Trace** (135 scenarios, 817 files): `e4-final` is byte-identical to
  `e4-step6a`; against `e4-before`, by script over every file: 678 identical; 65 `.trace` files that differ
  only in repair-step operation ids (the old id became the generic id with `@owner`, same outcome, every other
  line identical and in order); 65 summaries that differ only in `trace_sha256`; 9 `.repairs` files that
  differ only in the authorization and permit digests (E9, accepted). Nothing else differs, including
  outcomes, retry counts, token totals, defect-key bytes, executions, retained merges and every
  `state/workflow.json`. `<scenario>.repairs` (`workflow-repair-evidence/v1`, a trace-fixture file kind, not a
  persisted engine contract) records each retry-bearing step's limit, scope and executions, its defect keys and
  the retained native merges; it cannot record a merge no final candidate retains or a repair attempt's
  request bytes.
- **Sizes** (`wc -l` on 14 November 2026; the pre-E4 sizes of the mechanism files were not recorded and no
  version control is read, so their line changes are not stated): registered repair operations 29 to 4;
  native registry entries 137 to 112 against the tree before E4 (141 to 112 against the end of step 4);
  action files 188 to 159. Removed: 29 action files (372 lines) and the 29 registrations (about 87
  lines). Rewritten: the seven owner bindings, 779 to 901 lines (they now hold each contract's `effects`
  once). Added production files: `repair_owner.zig` 170, `repair_workflow.zig` 272 and
  `source_omission_repair.zig` 58, 500 lines. Net of the replaced 1,238 lines (372, 779 and 87) and the
  1,401 now (901 and 500): about 163 lines more, before the variant mechanism's edits (`workflow_operation.zig`
  157, `workflow_compilation.zig` 229, `workflow_operation_registry.zig` 464, `workflow_graph_compilation.zig`
  431, `workflow_graph_validation.zig` 527, `workflow_registry.zig` 372 and the runner 1,136 lines now, none
  measured before). E4 reduces registrations, wrappers, contracts and the files a new owner touches; it does
  not reduce lines. Spec YAML 910 lines, 32 repair steps naming an `owner`.
- **Tests:** unit suite 1,975 (end of E1) to 2,012; new files `src/operation_variant_test.zig` (12 tests),
  `src/repair_operations_test.zig` (15 tests) and `src/repair_routes_test.zig` (5 tests), plus two step-trace
  fixture tests, one architecture pin group and the E1 and E9 test edits; `test-architecture` 195,
  `test-model-request-workflow` 507, `test-integration` 128 without a failed row. `anyopaque`: 0 in `repair_workflow.zig`, `repair_owner.zig`
  and `source_omission_repair.zig`; the registry port (2), the runner (6) and `operation_variant_test.zig`
  (2) carry the existing binding-context pointers, not attributed to E4 and not re-measured before it.
- **Versions moved:** none (step 6).
- **Evidence limits, stated plainly:** the `reference-text` and `specification-support` routes (8 variants)
  appear in no scenario of the matrix, so their equivalence to the 29 operations they replaced cannot be
  shown offline. They stand on the contract table (`frozen`), a dispatch test and invoke-level tests over real
  facts in `src/repair_routes_test.zig`, which run each operation through the generic operation and assert
  the outcome, the exact keys of the delta and the value against the domain function: the text route's
  authorize, input, parse (after a real request answered through the stage seam) and merge; the support
  route's four operations over a whole and a focused rejected review (merge `ok` and `more`), merge
  `invalid` and authorize `blocked`. Not covered by such a test: the support authorize `more` (a delete) and support merge `more` through a whole
  review (only a focused candidate yields it).
  The other eleven owners run in the scripted matrix. Owner mismatch is pinned for absent keys and for keys
  that hold another kind of value. `Registry.validate()` runs on every step and now checks 112 entries and 29
  variants; its cost is not measured.

## E5. Rejections say why

**Implemented 14 November 2026** (user: "yes", to the ten DE5 recommendations; steps 1 to 7).
**Kept 14 November 2026** (user: "keep E5, update docs", after the live set below; no outcome improvement is
claimed, and the keep rests on the closed reasons and causes and on unchanged request bytes). **Defect class
named:** none. A rejection names the authority check,
the operation cause and the earlier failure that stopped the run, so a failed run is read from its report, step
event, log and trace instead of from a re-run; no request byte, prompt, admission rule or published output
changes, and no semantic benefit is claimed. ADR 0041's publish rules are as they were: every `authority` reason
publishes nothing.
- **Decisions** (DE5, 14 November 2026, "yes", to the E5 preflight's ten recommendations; E1 to E4 were
  implemented and kept):
  1-4. The unchanged `Rejection` tags, the one closed `AuthorityReason` enum grouped by cause class (about 24
     groups, never per line or caller), the report's closed `reason` member with its version bumps and no
     compatibility reader, and the `OperationExecutionFailed` split are stated under Owners and Versions
     below.
  5. A later failure no longer replaces the first; the report carries the first cause beside the terminal one
     (as `model_capture` already does for a later logging failure, its `subsequent_logging_failure`). A
     rejection formed from the result of a call whose capture failed is not carried: the capture failure is
     the call's one cause (user, 14 November 2026: "4 recommendations are approved", the first of which
     accepts that loss; 27-observability.md states the rule). The harness report carries the first cause in a
     type of its own, with no capture-failure kind and a retry exhaustion's facts, and `first_native_rejection`
     names it (the same approval).
  6. The execution ceiling gets its own reason. The clause that the packaged smoke pins the reason name
     instead of a bare `failed` is dropped (user, 14 November 2026: "4 recommendations are approved"): a case
     that routes a `request-model` step's `failed` to itself cannot be built (it ends at
     `WORKFLOW_GRAPH_COMPILE_INVALID`), so no packaged project reaches an authority rejection, and the CLI is
     pinned by `Rejection.diagnostic()` over every reason and by the packaged pins that already print a runner
     rejection through it (`InvalidToolchain`, `InvalidReferenceAccounting`, `InvalidClarificationInput`,
     `InvalidReferenceSelector`). The decision to count the kernel step's retry authority in the ceiling is a
     separate change (SPEC01 E1).
  7. and 8. (the §22.6 correction location; the evaluator partial-body retention and F0005 §9's
     workflow-definition rejection detail) are separate items; the evaluator partial-body retention was
     built 20 November 2026 ("Evaluator partial bodies"), the workflow-definition rejection detail was built
     20 November 2026 ("Workflow-definition rejection detail"), and the §22.6 correction location is open in
     SPEC01 E5.
  9. Reasons are emitted as upper-cased names under the current token rule; enumerating the closed
     `diagnostic_code` set (F0002's open item) is separate (SPEC01 §8).
  10. The change edits the ADR 0033, 0030 and 0041 pointers and text, contracts 06, 08, 22 and 27,
      `design/harness/e2e.md` and the E5 record.
- **Owners:**
  - `src/domain/workflow_execution.zig`: `AuthorityReason`, one member per cause class, each documented where
    it is defined, is the payload of `Rejection.authority`; a bare `.authority` no longer compiles. The tags,
    `status()` and ADR 0041 are unchanged, and `Rejection.diagnostic()` of an authority rejection is the reason's
    tag name. `FirstCause` is a closed union of every `Rejection` member but `model_capture`, with the same
    payloads, and `FirstCause.replacedBy` is the one rule for what is kept: nothing when either rejection is a
    capture failure or both are the same.
  - The producers are `workflow_pipeline_runner.zig`, `workflow_model_invocation.zig` (`invocation_result`) and
    `model_request_orchestrator.zig` (`kernel_stage_outcome`). A denied lease is told from an unavailable clock,
    and the execution ceiling has its own reason, `step_execution_ceiling`. A reason names the invariant, so every
    site of one invariant raises one reason: a ledger, view or retained request a step cannot read is
    `input_view_unavailable` wherever the runner reads it, a retained request that holds no prepared form is
    `request_state_missing`, the attempt accounting of another stage run than the request's is
    `accounting_transition` at every step that reads it, and an exhaustion the runner cannot name is
    `retry_admission` for a kernel stage as for any step.
  - `error.OperationExecutionFailed` is deleted. Its uses became closed causes in five owner-area sets:
    `src/domain/step_binding_error.zig` (`RequestPreparation`, `ProviderLifecycle`, `StepBinding` and
    `Invocation`) and `repair_owner.Error`; a site whose cause an existing error already names uses that error. The six
    `catch return error.OperationExecutionFailed` sites that discarded `InvalidAtomicRepair` go through
    `repair_owner.mergeTransition` and `validatedMergeTransition`, which return `LastRepairMissing` for a merge
    with no record and the domain's `InvalidAtomicRepair` for a record without its permit. `RepairOwnerMismatch`
    replaces the four generic forms where an owner's binding finds another kind of value at a key it reads and
    where a generic operation does not serve the owner; an absent key stays `MissingRequiredData`, and an absent or
    unparsable `owner` is `RepairOwnerUnresolved`.
  - Two causes were dropped as dead: the runner refuses a step whose retained request has no prepared form
    (`request_state_missing`) or whose authorization was not prepared before a call (`authorization_denied` for a
    failed preparation, `cancelled` for a cancelled one) before any binding runs, so `PreparedRequestMissing` and
    `InvocationAuthorizationNotPrepared` only duplicated those refusals; the bindings state the invariant
    (`prepared().?`, an `unreachable` arm), and runner-level tests pin both refusals (a call step given a failed and
    a cancelled authorization; assign-operation, call and runaway given a retained request that holds no prepared
    form, each with a control that runs). The rule applied, from the contract review and not a user decision: a
    binding asserts an input only behind a runner refusal that a runner-level test pins, and every other check of
    an input stays a typed cause (`step_binding_error.zig` states it). Two sites changed cause: a rejected
    observation at request completion is `ObservationNotValidated` (it was `LifecycleEvidenceForeign`), and a
    reconciliation merge that finds its replacement still pending is `RepairStateMismatch`, as the parse of that
    state is (it was `RepairCandidateMissing`).
  - First cause: `Runner.first_cause` is set in one place, `keepFirstCause` (the earliest replacement wins, and a
    lone failure leaves it unset), from `model_invocation.reconcile` (`Reconciled { rejection, replaced }`), the
    runner's post-call error and candidate paths, `actionEnd` for steps and kernel stages, the retry-exhaustion
    event and the feature-log finalizer (`Finalizer.replaced_fn`, kept by `Runner.finish`). Not sites: a capture
    failure that wins over a reconciled rejection (the capture is the earlier failure), a non-model operation error
    replaced by the runtime's stop (the stop caused it), and a logging failure after an applied outcome (it
    replaces an outcome, not a rejection). A rejection formed from the result of a call whose capture failed is
    not carried: the capture failure is the call's one cause (DE5 5 above; 27-observability.md states the rule).
  - Surfaces: the CLI prints the reason where it printed `failed`; the `run.failed` and action events carry it
    upper-cased under the existing `diagnostic_code` token rule (no new `LOG_*` code, no F0002 or `event-columns`
    change); the step-trace line gains `:first=<tag>:<diagnostic>` only when a first cause was kept, followed by
    a retry exhaustion's counts and stage as the terminal line gives them
    (`workflow-step-trace/v1` stays: an optional suffix of an observation, like `:stage=`). The harness report
    has `TerminalRejection.reason` (the closed `AuthorityReason`, non-null exactly when the kind is `authority`;
    the typed decode rejects a reason on another kind, an authority rejection without one and an unknown reason)
    and `Report.first_cause`, a record of its own (`FirstCause` in `test/harness/e2e/contracts.zig`) read from
    `runner.first_cause` by `observation.capture`: its kind is over the writer's `FirstCause`, so a capture
    failure is unrepresentable and a report that names one does not decode; it pairs `reason` as the terminal
    record does and carries `exhaustion`, what `retry_error` gives a terminal exhaustion, exactly for the kind
    `retry_limit`. The step event carries it for a rejected step and both Markdown views print it, and
    `first_native_rejection` names it (widened to a `TerminalRejection`) in place of the terminal rejection when
    one was kept.
- **Rules** (`architecture_test.zig`): one declaration of the enum and a producer for every member (a reason
  counts as a whole token), none in any production file under `src` but the runner, the request orchestrator and
  the model-invocation reconciliation (a reason named in any `.authority = .<reason>` elsewhere fails, as does any
  other production file that names the reason type, and the scan must reach an application workflow); the enum's
  names are the rows of the 06 table; the old error named nowhere in production, and every cause returned by
  production code (as a whole token, outside comments, string literals and test blocks) except `HarnessFailureStopped`, which only the harness raises (pinned to it); each of the five
  merging bindings calls `repair_owner.mergeTransition(` once
  and the support binding `repair_owner.validatedMergeTransition(` once, so a hand-built transition fails; one
  `FirstCause` definition, one assignment, and the two places that build one. `src/binding_failure_cause_test.zig`
  accounts for every cause exactly once (the evidence limits below).
- **Decided 14 November 2026** (user: "implement the best option"): the shared-helper test (both causes and the
  accepted transition of `mergeTransition` and `validatedMergeTransition`) and the pin that each merging binding
  calls the helper stand in place of a per-owner merge fixture for the four owners without a real-fact fixture
  (extraction, reconciliation, source omission, specification unit): the integration matrix runs their merges, the
  failure path is the same helper code for every owner, and the text and support bindings run through the helper
  with real facts in `repair_routes_test.zig`.
- **Versions.** Advanced: `spec-e2e-report` v18 to v19, `e2e-step-event` v3 to v4, `baseline-acquisition` v12 to
  v13 (`Facts.workflow` embeds the report), `baseline-score` v4 to v5 (`Row.first_native_rejection` embeds
  `TerminalRejection`) and, not named by DE5 3, `provider-compatibility-report` v1 to v2 (its
  `terminal_rejection` is a `TerminalRejection`). Unmoved: `baseline-budget-feasibility/v2`, `baseline-freeze/v3`,
  `baseline-assessment-inputs/v2`, `e2e-measures/v2`, `e2e-measures-set/v2`, `call-diagnostic-report/v3`,
  `spec-adjudication-record/v1`, `spec-adjudication/v3`, `event-columns/v3` and `workflow-step-trace/v1`. There is
  no compatibility reader, so every retained `spec-e2e-report/v18` run (the 20-10, 20-18, E1 and E4 live sets) is
  unreadable by `e2e-measures` ("report unavailable") and rejected by `adjudicate-spec` at stage `report`, and a
  baseline acquisition v12, or a plan naming such a run as feasibility evidence, does not decode; the
  adjudications already applied stand. No skill script, setting or viewer hard-codes a version, and no reader
  exists for a step event or a baseline score, so the writers' tests pin v4 and v5. No artifact of v19, v4, v13 or v5 has been
  written (every retained run is v18), so reshaping `first_cause` into its own record and having
  `first_native_rejection` read it needs no bump. Spellings (C45):
  `spec-e2e-report/v19` on 77 lines in 16 test files, 7 more naming a superseded version in rejection tests, and
  13 for the other four.
- **Evidence (offline; no live run).** Request projection: `evaluations/request-projection/e5-before` (the E4
  tree's, byte-identical to `e4-final`) and `e5-final` (1,635 files, written by a fresh `test-integration` run on
  the final tree): `diff -rq` is empty, so what each request sends is unchanged; the four interim retakes (after
  steps 2 to 5) matched `e5-before` too and are deleted. Step trace: `evaluations/step-trace/e5-before` and
  `e5-final` (135 scenarios, 817 files): every file is identical, by script and by `diff -rq`. The frozen traces
  hold only `rejected:retry_limit:*` rejection lines, so none holds an authority reason, an operation cause or a
  first cause: the identity shows that nothing else moved, not that the new output is right. Unit suite 2,012
  (end of E4) to 2,056; `test-integration` 128 to 130. The new tests: every reason is its own lower-case
  diagnostic with status `failed`, and only `authority` carries one; the cause-set and merge-helper tests; first
  cause pairs (a call error then a stale revision, a refused result that also overshoots the budget, a call error
  then a failing completion event with a persistent sink failure, a step's rejection then its end event, an
  exhausted retry allowance then its event, the finalizer and `Runner.finish`) beside lone-failure assertions
  that no first cause is set; the event test pins each upper-cased code on the action and terminal events; the
  step-trace test pins the reason line and the `:first=` suffix; the harness tests project one rejection of every
  tag and every reason through the real writer and strict reader, reject the three bad pairings, read a real
  runner's first cause into the report and reject the superseded report versions; the first-cause record
  round-trips every kind and rejects a capture failure, a reason or exhaustion facts beside another kind and an
  authority or retry kind without them; the first native rejection names the first cause when one was kept; the
  trace test gives a replaced exhaustion's counts. `zig build verify --summary
  all` on the final tree: 147 of 147 steps, 2,186 tests passed. The review's fixes (reason moves, two dropped
  causes, the fault, guard and cause tests, the pins) and the first-cause record leave the request projection (a
  fresh `test-integration` run) and the step trace (compared in place) identical to `e5-final` (`diff -rq`).
- **Evidence limits, stated plainly.** Every reason has a test that raises it through the runner (for
  `kernel_stage_outcome`, the request orchestrator), and `Rejection.diagnostic()` is pinned over every reason.
  Four of the six reason moves the review asked for (the re-reads of a ledger or view for an accounting
  transition, and of the view for the ledger-replacement check, now `input_view_unavailable`) are definitional:
  by the reviewer's trace an earlier check in the same call reads the same view, so no test reaches them; the
  other two (the attempt accounting of another stage run, and the kernel exhaustion the runner cannot name) are
  pinned. Of the 57 causes, 13 are raised by an executable test through the production check that names them (the
  rows of `src/binding_failure_cause_test.zig` and the runner-level rows `withheld_causes`), 27 are named by a
  test file that mentions them (`asserted_elsewhere`, a naming pin only: it proves the file mentions the cause,
  not that a test asserts it) and 17 are named by no test. The 17 are listed in `not_triggered` of
  `src/binding_failure_cause_test.zig`, which a pin keeps complete: a cause joins a set only with a test or a
  place on that list. The 17 are checks that need state no fixture builds
  (composition and reference owner state, a specification publication, a repair authorization without its
  permit), checks of inputs no producer can build (`RequestOutcomeNotTerminal`, `PayloadCheckInconsistent`,
  `ProviderAuthorizationResultMissing`, `InvocationFailureUnrecorded`) and checks the call chain refuses first
  (`ObservationNotValidated`, `LifecycleRecordMissing`). The first-cause path is proved by pair tests at the reconcile,
  runner and finalizer seams; no scripted scenario produces two failures, so none shows it end to end, and the
  live set's six reports carry `reason` and `first_cause` as null (no authority rejection or replaced failure
  occurred), so a populated one has not been seen. The harness trace keeps one cause,
  `HarnessFailureStopped`, for every failure it retains, so the underlying harness error (an `anyerror`) stays in
  the harness report. The two test glues that finalize (`TestEngineBindings`, the generation `Driver`) call the
  finalizer directly and keep nothing; production goes through `Runner.finish`, pinned in `architecture_test.zig`.
  The producer scan reads source text, so a producer that builds a reason through `@FieldType` and `@enumFromInt`
  would pass it; none exists. The packaged smoke pins no authority reason: no packaged project reaches one, and
  DE5 6's clause was dropped (DE5 6 above).
- **Reported separately** (AGENTS.md "Model output, prompts and evidence"): implementation complete (steps 1 to
  7); mechanical checks passed (above); semantic benefit none claimed and none demonstrated: the live set (below)
  shows no difference from the E4 set at three runs per case, and no scored defect is E5's; brittleness: the one
  name for an operation failure became closed causes and the one `authority` reason became a closed set (counts
  in the table below), a diagnosability gain that no T5 count measures; scope qualified: one live set of six runs,
  some causes named by no test (listed and pinned).
- **Live set, 14 November 2026** (user: "yes perform a live test for E5", scored on "score the run"; build
  `5b7d56e4`, modified, `spec-e2e-report/v19`; three runs per development case): five of six runs published and
  passed adjudication; one loan-renewal run did not publish. hello-world 96.43%, 96.43%, 96.43% (no accuracy
  defect; quote marks around a code span in all three, in one of three in the E4 set); loan-renewal 100% and 96.43%
  (one minor `unsupported_addition`, "records the loan as renewed", as in one E4 run) and one run unpublished:
  `invalid` at `repair-source` after 22 sends and 59,703 tokens, because the disposition call marked claims 4 and 5
  `conflicting` against its instruction and the source review echoed it, ending in `UnlocalizedSourceOmission` (a
  model limitation; the second retained run to end so, the first on 12 November before E1; it counts as an
  attempted workload). Tokens 12,712 to 12,781 (hello-world) and 16,426 to 16,675 (published loan-renewal). Three
  repairs ran, one `delete` each in a hello-world run and both published loan-renewal runs, on the
  specification-unit route, all helpful. E5 changes no prompt, schema, admission rule or repair decision, so this
  is no difference at three runs per case, not a benefit. The new report shape held: `e2e-measures` read all six
  reports and `adjudicate-spec` accepted the five published ones; `reason` and `first_cause` are null in all
  six, as no authority rejection or replaced failure occurred. Evaluations: `evaluations/e2e/2026-11-14T06-58-*`;
  adjudications in `evaluations/adjudications/`.
- **Population refusals named** (decided 15 November 2026, user: "yes", then "update documents"; built with Q14
  b4, offline evidence only): a new repair key or request-assignment counter past 128 is a `PopulationError`
  refusal (`workflow_retry.zig`) that the runner reports as `repair_key_population` or
  `request_assignment_population` (06-pipeline-nodes.md), where both had been the shared `retry_admission` or
  `repair_transition`. The two `AuthorityReason` members moved the report, step-event, baseline and
  provider-compatibility versions with b4's `equal_items` reason (§2 rule 12). Owner tests refuse the 129th member
  of each population; runner tests report each reason.
- **Brittleness counts, E1 to E5 and E8.** "Before" and "Recorded after" are the values the change's own entry
  records; "Now" was measured on 14 November 2026 on the final E5 tree. A cell that says "not recorded" has no
  recorded value.

  | Change | Measure | Before | Recorded after | Now |
  | --- | --- | --- | --- | --- |
  | E1 | Spec YAML lines (`grep -c ""`) | 994 | 883 | 910 |
  | E1 | `use:` lines and `call:` lines in the YAML (`grep -c`) | 166 and 66 | 164 and 44 | 165 and 44 |
  | E1 | Request-lifecycle subgraphs (`model-request-body` references, and `use: request-model` lines) | 6 subgraphs, reached from 17 request sites | none; 17 `request-model` steps | 0 references; 17 steps |
  | E1 | `anyopaque` lines in `model_request_child_bindings.zig` | not recorded | 2 | 2 |
  | E2 | Spec YAML lines | 1,104 | 994 | 910 |
  | E2 | `DataKey` members (`src/domain/pipeline.zig`) | 194 | 170 | 142 |
  | E2 | `entry(` lines in `src/composition/native_workflow_operations.zig` | 166 | 136 | 107 |
  | E3 | Startup and provider-bootstrap sequencing, files and lines | 14 files, 2,157 lines | 2 files, 810 lines | 2 files, 813 lines |
  | E3 | `anyopaque` lines in those sequences' files | 130 | 2 | 2 |
  | E3 | `anyopaque` lines in `src/application/` | not recorded | 105 | 111 |
  | E4 | Registered repair operations (`variantEntry(generic_repair.` lines) | 29 | 4 | 4 |
  | E4 | Action files (`.zig` files under `src/actions`) | 188 | 159 | 159 |
  | E5 | Names for an operation failure, and uses of the old name | 1 name (`OperationExecutionFailed`), 138 uses (40 production files, 3 harness lines) | 57 names; 0 uses of the old name | 57 names; 0 uses of the old name |
  | E5 | `authority` rejection producers, and the reasons they name | 148 sites, no reason | 149 sites, 24 reasons | 149 sites, 24 reasons |
  | E8 | T5.2 raw-string schema-name branches in production (tests) | 19 (89) | 0 (69) | 0 (68) |

  The `code-heuristics` counts, taken with `zig build code-heuristics -- --freeze <dir>` (T5.4 by hand): the 14
  November column with `evaluations/request-projection/e5-final`, the 19 November column with a freeze taken by
  `SDDE_REQUEST_PROJECTION=<dir> zig build test-integration` on the working tree after T2 (a modified build; 145
  scenarios, 1,969 calls; not retained). No retake exists between the columns except E8's T5.2, so no change's share
  of a difference is recorded.

  | Count (report member) | 2 November 2026, `b38628c` (recorded, SPEC01 T5) | 14 November 2026, after E5 | 19 November 2026, after T2 |
  | --- | --- | --- | --- |
  | T5.1 model-facing text in tests (`tests_copying_model_text`) | 19 | 19 | 10 |
  | T5.2 raw-string schema-name branches (`schema_name_branches`) | 20 (tests 88) | 0 (tests 68) | 0 (tests 69) |
  | T5.3 instructions with more than one site (`repeated_instructions`) | 5 at 11 sites | 5 at 11 sites | 8 at 17 sites |
  | T5.4 repair steps whose prompt no non-repair step binds | 6 | 6 | 7 |
  | T5.5 model- or case-specific branches (`model_or_case_branches`) | 0 | 0 | 0 |
  | T5.6 model-facing English outside its owner (`model_text_outside_owner`) | 13 in 4 files | 12 in 4 files | 15 in 4 files |

  **19 November reading.** T5.1 is the count T2 targeted: it fell from 19 to 10, and all ten sites are single-word
  absence literals (`packet`, `repair`, `fragments`, `$defs` three times, `reference`, `principles`,
  `passive_literal_id`, `Judge`), so none is a copied sentence. T2 touched no prompt, schema or `spec.workflow.yaml`,
  so it didn't move T5.3 (of the eight instructions, two sit in `model_schema_diagnostic.zig` and six in
  `design/workflows/spec/`; which three are new isn't recorded) or T5.4 (the seventh site is `repair` in
  `generate-scenarios`, `spec.workflow.yaml:772`); both are the net of the changes since 14 November,
  unattributed. T5.6's 15 sites are `model_controls.zig` 1, `model_protocol_retry.zig` 2,
  `model_schema_diagnostic.zig` 10 and `strict_json.zig` 2. The two in the retry module are T2's constants, and
  the T2 entry expected at most one more. The 14 November breakdown by file isn't recorded, so how many of the
  three extra sites T2 caused isn't established.

  **Method.** The `grep -c` and `wc` counts use the pattern in the row on the file named; the `DataKey` members,
  the `src/actions` files, the `anyopaque` lines, the `.authority = .<reason>` producers and the `error{}` members
  were counted by a short script over the same files and patterns; the T5 counts are the tool's, and T5.4 is the
  `repair-prompt` bindings in `spec.workflow.yaml` (six on 14 November, seven on 19 November), each in a
  `slot: repair` step, with no non-repair step binding it.
  **Reading it.** A later change moves what an earlier one measured, so "Now" minus "Recorded after" is not that
  change's. The YAML's 27 lines between E1's 883 and today's 910 are not attributed in the records (E4 records
  910 after its edits). `anyopaque` lines in `src/application/` rose by 6 since E3: E1 recorded 2 of them (the
  runner-owned child-binding context), and the other 4 are not attributed, because no per-file record exists; the
  files E5 added or rewrote hold none (`step_binding_error.zig`, `workflow_execution.zig`, `repair_owner.zig`,
  `workflow_model_invocation.zig`, `feature_log_activation.zig`, `feature_logging_runtime.zig`), apart from the
  runner's 6 that E4 recorded. T5.1's 19 on 14 November included two architecture pins whose literal is a word that
  also occurs in a prompt (the result-schema authority test, E8's rule, and the generic repair operations test, E4's),
  a recorded limit of the tool (short absence literals match by substring); both are still among the ten of 19
  November (`architecture_test.zig:209`, `:3006`). E5's gain is in payload-free failure names, which no T5 count
  measures.

## Design–code conflicts resolved (14 November 2026)

- **No-invention replacement removed from the design text** (user, applying the four recommendations): no
  Spec route produces it (`src/` has no `invention`), no owner has it (DE4 5), and every site was "Proposed,
  no code"; an unsupported assertion is a typed clarification admitted under §12.8.1 or a failure
  (AGENTS.md "LLM boundary"). 22-repair.md's principle-citation diagnostics sentence belonged to Spec's
  removed principle review, so it went with its "source-line bounds" and "invalid model-proposed citation"
  clauses (user: "only spec for now", "yes trim the clauses"); 09-configuration.md:349 and 18-plan.md:174
  keep the exact-citation rule.
- **Mid-run logging transition** (user, applying the four recommendations): the successor is
  execution-local, with no committed bootstrap authority, durable lineage or pointer commit before the
  switch (ADR 0009); the validator (`validate_feature_log_policy_transition.zig`, 13-09) is its whole
  authority. ADR 0032 records it and 14-orchestration.md §14.10 is rewritten to match.

## Q14 b4. Claim-bound scenarios (kept 15 November 2026)

**Approved** 12 November 2026 (user: "approved decisions 1, 3, 4 and 5", then "Approved five sub-option
picks"); D14.2 decided 14 November ("update the documentation with the recommendation"); **kept** 15
November (user: "yes", on the second set). **Defect class:** lost source requirement: no scenario tested
refusal in 2 loan-renewal publications since ADR 0047 (`2026-11-03T04-13-31Z-fa03…`,
`2026-11-07T01-19-36Z-728d…`). In both, one FR named every claim and the success-only AC-001 cited the
refusal lines; coverage checks links, not meaning, so an AC naming every claim passed it, a first-attempt
route b3's insert left open.

**Built** (ADR 0038 Decisions 2 and 3): after the records, a `generate-scenarios` step makes one request per
group with a slot (one per claim a surviving behaviour statement names); the model writes a criterion per
slot, the engine binds kind, claim and group; the records response carries no criterion; b3's insert repair
is deleted. Four operations: plan, progress check, advance, completion (the only merge). D14.2: items of one
answer that return equal values take one protocol correction naming every item of each equal set (a generic
`distinct` rule on exact-member selections, schema reason `equal_items`, recorded in the request
description, compared as returned). Versions advanced: `model-request-debug` v19, `spec-e2e-report` v20,
`e2e-step-event` v5, `baseline-acquisition` v14, `baseline-score` v6, `provider-compatibility-report` v3,
`exact-value-production-admission` v3. **Offline:** `zig build verify` 147 steps, 2,221 tests; of 1,900
scripted requests, 1,717 are byte-identical to the pre-scenarios-prompt build and the rest are the scenarios
requests.

**Screens** (`zig-out/e2e-call/…00-41-40Z` to `…00-43-04Z`, 10 replays per arm and case): no criterion in
the 20 b4 replays, and the behaviour statements still named all 3 (hello-world) and 5 (loan-renewal)
claims; records requests 18% smaller.

**First set** (`2026-11-15T02-30-17Z-*`, build `9af74ce0…`, modified; skill `3fe52a92…`): 5 of 6 published
(the loan-renewal failure was a pre-generation false conflict, not b4). Hello-world 92.9, 92.9, 89.3
against E5's 96.4 ×3: 7 minor unsupported additions, all from the scenarios call (an invented "installed"
Given in two runs, established); loan-renewal 85.7 (a Given contradicting its When) and 96.4. The guard
(a class absent from the reference with an established trace) was breached: keep blocked. An independent
review of the whole change found no blocker and put the cause in what the request gave the model: a general
context naming fields it lacked, a prompt calling the other requirements "context" (invited borrowing), no
do-not-invent clause. Fixes (the scenarios prompt: task, sources only, no invention; its own
`scenarios.context.json`; the slot array renamed `requirements` without `kind`; contract and comment gaps;
small tidy) changed only the 183 scenarios requests.

**Second set** (`2026-11-15T04-01-*`, build `a349a72a…`, modified; same skill): 6 of 6 published and
passed, no critical failure, 10 sends each. Hello-world 92.9, 89.3, 96.4 (one unsupported addition: the
greeting-then-timestamp order); loan-renewal 92.9, 89.3, 85.7 (no accuracy defect). Lost source requirement
0 in every set, E5 included, so the benefit is **not demonstrated**; kept on the mechanism, the offline
tests and the guards, which held (the guard needs an established trace, and the set's only addition had a
likely one; no scenarios criterion needed a repair). Against E5 the rubric scores run lower (hello-world
mean 92.9 against 96.4, loan-renewal 89.3 against 98.2) from minor ambiguity, restatement and entity
points, and cost is 10 sends against 9 and 3 to 9% more tokens. **Judgement call:** loan-renewal run `91f4`
scored AC-004 "The loan is renewed only once." as a minor ambiguity; read as a weakened limit in a checkable
outcome it is a critical failure for that run. Evaluations: `evaluations/e2e/<run>/`. **Comparator decided**
15 November (user: "action recommendations"): the correction compares as returned, so a plain `given` and the
same text as a one-fragment object still block as `competing_records`; ADR 0038 Decision 3 says so.

Open parts: SPEC01 Q14.

## Q22. Entity applicability and naming (recorded as a model limitation, 15 November 2026)

**Decided** 15 November 2026 (user: "apply recommendation option A", after "record it as a model limitation, or
try one wording change"). **Defect:** `invented_or_restating_entity`, minor: the entities call records an entity
for a feature with no business data (hello-world: "Hello World Application") or names the feature as the entity
(loan-renewal: "Loan Renewal", where "Loan" is right). It costs at most one `proportionate-business-scope` point
and is no b4 call: ADR 0038 Decision 6 owns the shape (a name and its groups), the model decides `required` or
`not_applicable`, and no engine rule can judge applicability or a name (prose heuristic). The guidance already
says an entity is "a business data concept" and the prompt says not to invent entities. **Rate**,
`evaluations/e2e/` since 9 November: hello-world 25 of 47 runs, loan-renewal 3 of about 46; E5 0 of 3 and 0 of 3;
b4's first set 1 of 3 and 0 of 2, its second 3 of 3 and 2 of 3. **Screen** (entities call 8 of three
second-set runs, 10 replays each, `zig-out/e2e-call/2026-11-15T04-49-11Z…`, `…04-52-05Z…`, `…04-52-24Z…`):
hello-world 5 `required` and 5 `not_applicable` on one request; loan-renewal request A 10 of 10 "Loan", request B
8 "Loan" and 2 "Loan Renewal". The second set's 2 of 3 lies within one request's spread, and b4 changes no
entities request. **Why no prompt change:** the contract is coherent, the cost is one point, and two earlier
prompt changes on entity fields (their meaning, since removed) did not help (SPEC01 §3). Reopen if a set shows the
cost above one point.

## Q17. Principles as records-call context (kept 15 November 2026)

**Decided** 1 November 2026 (D17.1, user: principles "should be used for context when executing the spec
workflow"; never modified, ADR 0015:36); watch items 3 November ("Yes, watch items"); screen and set approved
15 November; **kept** 15 November (user: "yes", on the nine-run set). **Defect class:** none scored (no
rubric criterion measures principle consistency), so only the guards could show.

**Built** (`specification_principles.zig`; `build-specification-model-input` requires `principle_registry`):
the records request, and no other (not brief, entities, scenarios, links, support or an atomic repair), carries
each principle file's text as `principles`, in registry order, with no ID, path or citation; no key when the
project has no principle files. The records prompt's closing paragraph calls them "principles, given as
context" and says they add no requirement or condition. Amended: ADR 0015, ADR 0023, 17-specify.md,
09-configuration.md (:337, :354), 13-05, F0100 and PLAN01's capture row. **Offline:** `zig build verify` 147
steps, 2,224 tests; of 1,900 scripted requests, 1,888 are identical and 12 records requests (5 scenarios) gain
the key; three mutants of the carry rule each fail its test; an architecture pin allows only the records
builder to import it; the scripted driver checks every initial request. An independent review found no
blocker; its test, driver, stale-doc and prompt-wording findings were fixed.

**Screen** (`zig-out/e2e-call/2026-11-15T07-46-*`, 10 replays per case, the second set's records call): 18 of 20
completed; both protocol failures were an exact value alone in a record's text (loan-renewal), the
text-composition check; every trial named all assigned claims; no response mentions principles.

**Set** (`2026-11-15T07-50-*` and `08-11-*`, build `08ef5d5d…`, modified; skill `3fe52a92…`): 7 of 9 published
and passed, no critical failure. Hello-world 92.9, 92.9, 89.3 (two minor unsupported additions, the same
greeting-then-timestamp order as the reference); loan-renewal 92.9, 89.3, 100, 92.9 (0 / 0 / 0 / 0). No class is
new; **no content traces to a principle file** in any of the 9 runs (n-gram and vocabulary scans, every
records response read). Cost: +5.5k to +6k tokens a run (+33 to 41%), all in the records call's input.
**Unpublished:** `dc98…` failed at reconciliation after the model declared claims 4 and 5 in conflict (call 4,
before any call carries principles) and the outcome binding returned `InvalidOutcomeAssociation` (SPEC01 C6);
`f971…` blocked at the link plan with `edge_case_without_criterion`: the records call (carrying principles) put
claim 4 only in an edge case, so it had no slot (ADR 0038 Decisions 3 and 7). That block appears in 1 of 5
principle-carrying loan-renewal records calls and 0 of 16 earlier. **Judgement calls:** loan-renewal
`f080…` scored AC-004 "The loan is renewed only once." as a minor ambiguity (renewal-eligibility 3), as run
`91f4` was; read as a weakened limit it is a critical failure; `aa46…` had a protocol correction before the
records call (two objects in one conflicts answer).

**Reported separately:** implementation complete; mechanical checks passed; semantic benefit **not
demonstrated** (the model ignores the principle text, and no criterion scores it); brittleness unchanged;
scope qualified (records call only, guards only). Open parts: SPEC01 Q17, Q14 and C6.

## Q7 D7.5. A plain string where a field offers no inserted reference (built, not kept, 15 November 2026)

**Decided** 3 November 2026 (yes, a conformance fix with no contract amendment: 07-domain-representations.md
"Model-facing text", ADR 0006:302-316, 12-model-boundary.md:183-187, text-field-composition.md:22-23); built,
measured and **reverted** 15 November (user: "apply recommendations", on the recommendation to revert).
**Defect class:** none scored; rendering artefact C (joined fragments) has not been published since ADR 0047
composes the story, so it was conformance only.

**Built** (`walk` in `model_text_field.zig`, with its test): after a request's own exclusions, a text field that
keeps no insertion alternative takes the plain string alone. Of 1,900 scripted requests, 869 were identical,
1,022 differed only in the response schema (3,295 text values collapsed), 8 corrections described the new
shape and 1 scripted case got a `type_mismatch` correction for a fragments object sent to a plain-string
field; `zig build verify` 147 steps, 2,225 tests; an independent review found no blocker.

**Set** (`2026-11-15T09-04-*`, build `51c5afc7…`, modified; skill `3fe52a92…`, evaluated automatically): 5 of 6
published, 4 passed and 1 critical failure. Hello-world 85.7 and 85.7 (0 / 0 / 2 / 0 and 0 / 0 / 3 / 0; one run
ended invalid), loan-renewal 96.4, 89.3 and 82.1 (0 / 0 / 0 / 0, 0 / 0 / 1 / 0 and 0 / 1 / 1 / 0, the last a
critical failure: renewal-eligibility 2). Against Q17's set (hello-world 92.9, 92.9, 89.3; loan-renewal 92.9,
89.3, 100, 92.9; 7 of 9 published, 2 unsupported additions, no weakened obligation). **Rule held:** no fragments
object reached a plain-string field in any of the 6 runs, no `type_mismatch` and no schema rejection; tokens fell
5 to 8%. **Guards did not:** 2 of the 6 first-attempt records calls ended with reasoning only
(`missing_final_text`), against 0 of 42 on seven earlier builds (exact one-sided probability about 0.013, a
post-hoc cut on non-random runs); one such run's correction wrote no `functional_requirement`, so the records
progress check ended it invalid; the other run's correction wrote "A borrower may renew" for "must be able to
renew" and added an order the source doesn't state, and its brief call had a max-tokens runaway (16,384 output
tokens looping on a repeating `signal_ids`, the one re-send succeeded). Unsupported additions rose to 7 over the
published runs. The records requests were byte-identical to Q17's apart from the response schema (4,305 to 2,497
characters), and no evaluator could tie any of it to the schema, so causation is not established. **Judgement
calls:** hello-world `cf8e…` AC-001 "starts successfully and exits without error" as a minor addition (a
material reading is a critical failure); `5566…` FR-001 states only the start while naming claims 1 to 3, the
display and UTC statements having been deleted as repeated.

**Why reverted:** no scored defect class to reduce, a guard hit with a plausible harm signal, and a hygiene gain
only. The tree is back to Q17's state. **Left open:** SPEC01 Q7. A retry needs a reason to expect the model to
behave the same on the smaller schema, or repeated runs showing the reasoning-only responses were chance.

## Q4. Engine vocabulary out of model-visible texts (kept 16 November 2026)

**Decided:** the first attempt was reverted on 31 October 2026 (it removed the second `citations` sentence, and
hello-world's first extraction returned `no_feature_claim` in 5 of 6 runs); D4.1's extension 3 November (the rule
covers native rule and correction texts, and a sentence that says what a field, claim or response contains
stays); the retry's screens and set approved 15 November (user: "1. Approved, 2. No as per recommendation, 3.
update as per recommendation"); **kept** 16 November (user: "keep the changes, and update the documentation"),
over the recommendation to run 3 more loan-renewal runs first. **Defect class:** none published; AGENTS.md
compliance ("prompts carry no engine vocabulary").

**Built:** engine vocabulary reworded in place in `reconciliation-dispositions.prompt.md`,
`extraction-classifications.prompt.md`, `records.prompt.md`, `support-loss.prompt.md`, the support
evidence entry of `packet-guidance.json`, the "native code …" rule texts in
`reference_reconciliation_diagnostic.zig` (and `unique_members`' "projection kind", which the list missed) and
`typed_text.zig:155`; `support.prompt.md`'s sentence "The engine binds claim evidence … never return provenance or
claim IDs" removed, since `support.schema.json` has no such property. Kept on purpose: both `citations`
sentences, the `claim_ids` definition and the "at most one record" sentence (ADR 0038 Decision 5). Of 1,900
scripted requests, 756 are identical and 1,144 differ only by these texts; `zig build verify` 147 steps, 2,225
tests; a test now keeps engine vocabulary out of the rule texts and the summary rule's expected text derives from
its owner. An independent review found no blocker; ADR 0016:159-160 and 12-model-boundary.md:24-25 now say Q4
removed them.

**Screens** (`zig-out/e2e-call/2026-11-15T20-20-*` and `20-23-*`, 10 replays per case and call kind): 120 of 120
completed. Classifications gave the retained decisions in all 20 trials; summary, signals and conflicts kept
their shape; dispositions declared no conflict group in 20 trials (retained call 4: 3 of 12 declared the false
4/5 conflict); records 18 of 20 as retained.

**Set** (`2026-11-15T20-25-*`, build `7c853658…`, modified; skill `3fe52a92…`, evaluated automatically): 6 of 6
published, 5 passed and 1 critical failure; no corrections, rejections, runaways, re-sends or repairs.
Hello-world 89.3, 92.9, 89.3 (0 / 0 / 0 / 0, 0 / 0 / 0 / 0 and 0 / 0 / 1 / 0, the greeting-then-timestamp
order); loan-renewal 92.9, 92.9 and 85.7 (0 / 0 / 0 / 0, 0 / 0 / 0 / 0 and 0 / 1 / 0 / 0). **Vocabulary:**
"native", "engine" and "projection kind" are absent as engine vocabulary from all 60 calls (the only hits are a
heading and substrings in the case's own principle files); Q17's requests held about 10 occurrences each. Call 1
never returned `no_feature_claim`; call 2 matched Q17. Cost unchanged (18.8k and 22.4k to 22.7k tokens). **Not
clean:** loan-renewal `7452…` wrote one bundled FR with "A borrower may renew" for "must be able to renew" (a
weakened obligation; renewal-eligibility 2, a critical failure). All three loan-renewal runs bundled the FR
(list markers kept inline, `&#10;` entities, or the paraphrase), where Q17's four published runs did not; the
same "may renew" bundle appeared on the reverted D7.5 build, which had none of Q4's texts, and the one
differing sentence in the records request (Q4's) is not shown to cause it, so the guard (an established
trace to a changed call) is read as not isolating Q4. Open parts: SPEC01 Q4 and the §3 watch on bundled FRs.

## C6. A blocked repair authorization stays decided though it retires the evidence it judged (16 November 2026)

**Approved** 16 November 2026 (user: "1. yes", on the recommendation to fix it first). **Defect:** successful
completion: a reconciliation authorizer that returned `blocked` also retired its own judged evidence (its
`effects.invalidates`, applied for every outcome, e.g. `validated_reference_dispositions`), and the outcome
binding read the retained decision against the post-delta view, where `retainsCurrentInputs` saw the retired slot
gone and called the decision stale, so the run failed with `InvalidOutcomeAssociation` where it should end
`blocked`. Two real runs: `2026-11-15T02-30-17Z-2fa4…` and `07-50-06Z-dc98…`, both with the model declaring claims 4
and 5 in conflict at call 4. **Fix** (`workflow_outcome_binding.zig`): the `repair_authorize` branch reads the
blocked decision through `decidedView`, the proposed view with each slot the same candidate invalidates put back
from the view before; it names no stage and serves all four registered authorizers. **Test** (in
`reference_reconciliation_repair_workflow.zig`): for each phase (summary, dispositions, signals, conflicts) a
blocked decision that retires its own evidence is accepted, and a decision made against other evidence than the run
holds is still rejected; it fails with `decidedView` disabled, at the check the real runs hit. `zig build verify`
147 steps, 2,226 tests; no model request changes.

## C6 reader. An authorizer that declares blocked names the reader of that decision (20 November 2026)

**Decided** 20 November 2026 (user: "yes", then "yes implement", on a preflight that fixed the scope to the
authorizer's blocked table; the `diagnostic_admission` branch is the next section and `clarification_route` stays
in SPEC01 C6 and C21). **Defect class:** none; a registration-time contract check, so no published-output claim and no model
request changes. **Failure:** a descriptor that registry admission and graph validation admitted could be
refused by the outcome binding at run time. `authorizationBlocked` was a table of four result keys ending in
`else => InvalidOutcomeAssociation`, so an authorizer that declared `blocked` over another key registered,
compiled and failed its first run, indistinguishably from an owner that could not read its decision. No
registered variant took that path. **Change:** `BlockedReader`, a closed enum of the four native owners that
retain a blocked decision, rides on the `repair_authorize` binding and determines its result key.
`validDescriptor`, the one check registry admission and graph validation share, now takes the contract's
outcomes and requires a reader exactly where `blocked` is declared; `variantOf` runs the same check at comptime
(`Variant.validAssociation`), so a registered variant that fails it stops the build; `authorizationBlocked`
switches exhaustively on the reader. The four owners declare their reader beside their `outcomes`. Amends
ADR 0033 (variant facts and acceptance), 13-04 and F0005:660-663. **Tests:** `validDescriptor` over every reader
(accepted: a reader with `blocked`, none without; rejected: each missing, extra, resultless, on another
descriptor kind, and of another result); registry admission refuses a registered authorizer variant that loses,
adds or mismatches its reader and graph validation one that loses it; the reconciliation authorizer's real
blocked decision is refused through `prepare` when its descriptor names no reader and accepted when it does;
each reader's result key equals the key its owner stores the decision under; the architecture test pins that
`variantOf` runs the check. Mutations: removing one owner's reader fails the build; removing the rule fails the
new tests; passing no outcomes at either call site fails the compile and registry tests.

## C6 admission reader. A diagnostic admission names the reader of its evidence (20 November 2026)

**Decided** 20 November 2026 (user: "update the documentations with the above recommendations", then "preflight C6
diagnostic_admission then implement"); the `clarification_route` and request descriptors stay in SPEC01 C6 and C21.
**Defect class:** none; a registration-time contract check, so no published-output claim and no model request
changes. **Failure:** `diagnosticAdmission` tested the evidence key against the support review and returned
`InvalidOutcomeAssociation` for any other, so a `diagnostic_admission` over other evidence registered, compiled
and failed its first run. The two registered ones (`collect-specification-support` and its loss form) read the
support review. **Change:** `AdmissionReader`, a closed enum with one member, the support review, rides on the
binding and determines its evidence key. `validDescriptor` requires it on a `diagnostic_admission` and on no
other descriptor; `diagnosticAdmission` switches exhaustively on it; the two producers declare it. These
contracts are no variants, so no comptime check exists here: registry admission and graph validation reject at
startup. Amends F0005:660-663; 13-04 states no association for these operations, so it is unchanged. **Tests:** `validDescriptor` (accepted: a reader on a diagnostic
admission, none on another descriptor; rejected: each missing, extra, and for other evidence); registry
admission over the same three cases, which replaces the test that recorded the unreadable case; the real sealed
support decision is accepted through `prepare` with its reader and refused without it; the reader's evidence key
equals the key its owner stores the decision under. Mutations: removing the rule fails the two new tests;
defaulting a missing reader in the binding fails the accepted-path test; a producer without its reader fails the
production registry test. Graph validation shares the rule and its call site; no test sends the admission rule
through it.

## C3 console failure. The stream state advances before the console mirror (20 November 2026)

**Decided** 20 November 2026 (user: "update the documentations with the above recommendations"), built the same
day. **Defect class:** none; log completeness after a console failure, not a published-output defect. **Failure:**
`persistEvent` and `persistPrompt` appended a row, wrote the console mirror and only then advanced the stream's
cached state, so a console failure left the row on disk and the state one row behind it: every later append and
the close then failed on the file size, and the segment kept the row without a trailer. **Change** (`feature_log_runner.zig`):
both functions advance the state, assign it and clear the dropped mark straight after the append, before the
console write. The console is only a mirror (ADR 0018); a cancelled console write still drops the state through
`forget` and the next persist recovers it from the bytes (ADR 0032, unchanged). A flush failure stays as it was:
the bytes may or may not be durable, nothing is recovered, and the segment keeps the failed row without a
trailer (the crash shape ADR 0026 keeps whole). No design text states the order, so none changes. **Test**
(`feature_log_runtime_test.zig`, "after a console failure the next append and the close continue the file, and
after a flush failure they leave it as it was"): in the event and the prompt stream, after a console failure the
next row follows the failed one and the stream closes with its trailer; the flush assertions stand. Reverting
the event ordering fails it.

## C4 reference entry path. The CLI names the failing entry (20 November 2026)

**Decided** 20 November 2026 (user: "update the documentations with the above recommendations"); the ADR 0031
amendment it needs approved the same day ("Yes, amend ADR 0031"); built. **Defect class:** none; a diagnosability
change that names no published-output defect. **Change:** `pipeline.StageEntryPath`, a 512-byte bounded copy, joins
`StageStepSlot`. `prepare-reference-evidence` records, in its diagnostic, the display path (the directory's
project-relative path, `/`, the entry's normalized path) of the first entry the capturer or decoder blocked, only
when the returned error is that entry's own reason; its binding copies the value before the scratch arena is
released; the runner keeps it as `last_entry_path` when the stage's own error rejects the step, not when a later
cancellation or log stop replaces it; `Report.reference_entry_path` carries
it; the CLI prints `<Name>: <path>` after the error name. An inventory, accounting, port or identity error names
none, no symlink target is kept, and a path longer than 512 bytes names none. No event, log or E2E report records it,
so the report version is unchanged. Amends ADR 0031 ("Failures and diagnostics"), 13-03 step 5, contract 08 and
27-observability; F0005 criterion 22 is unchanged, because it governs workflow-definition rejections.
**Tests:** every `Failure` tag, the decoder's block and the unnamed faults at the stage, with several entries (a valid
one first, two blocked, a fault of the books first); the slot at the binding; each
failure class's path through the run report in the integration scenarios; the packaged executable's stderr
(`ReferenceUnsupportedMedia: references/Unsupported/.hidden.json`). Dropping the runner's copy fails the integration
scenario and dropping the action's path fails the stage and binding tests.

## Q13 clarification question lines (20 November 2026)

**Decided** (user, 20 November 2026: "make clarification question lines use `source_coordinates.lines`"), built the
same day. **Defect class:** none; a displayed line number that disagreed with `spec.md`'s, in a clarification form no
development case reaches. **Change** (`clarification_preparation.zig`): the excerpt line takes `Source N, line A` for
one line and `Source N, lines A–B` for a run from `source_coordinates.lines`, so a whole line ends at column 1 of the
next without reading as "lines 5–6", and a span that closes before it opens is `InvalidClarificationInput`. No
clause fixes the form's wording, so no design text changes. **Test:** whole line, run, mid-line token and two-line
spans, with the old reading absent, and the invalid span; the existing count of the one-line citation changed to
`Source 1, line 1:`. Printing the raw end line again fails them.

## Upstream rework. A form never carries an earlier owner's gap (16 November 2026)

**Decided** 15 November 2026 (the design wins: §14.14 and invariant 22 send an earlier-owner gap to §24.5's rework
route), **approved to build** 16 November. `required_authority_clarifications.build` turned an
`upstream_rework_required` entry into a form; the gate blocks such a set before `build` runs
(`required_authority.zig:276`) and Spec detects only at `spec`, so only a test reached the branch. **Fix:** the
branch is deleted and `build` rejects it with `InvalidRequiredAuthority`; the test that exercised it
("authority clarification subjects preserve earliest owner …") now detects at `.spec`, where the same two
gaps are `clarification_required` and keep their earliest owners and stable subjects, and gains the rejected
case (the same gaps detected at `.tasks` are rework and build no form), which fails with the old branch
restored. No design edit; ADR 0034 untouched.

## Closing set (16 November 2026)

**Run** after the output track and the two engine items were done ("implement Suggested order: C6, then the
upstream-rework deletion, then the closing set", user, 16 November 2026): `2026-11-15T21-47-*`, 3 runs per case,
none retried, build `ac1c8b80…` (the Q4 build plus C6 and the upstream-rework deletion, neither of which changes a
model request; every report records `build.source.modified: true`), skill `3fe52a92…`, evaluated automatically.
**Result:** 6 of 6 published, 6 of 6 passed, no critical failure; **lost source requirement 0, weakened obligation
0, contradiction 0**, unsupported addition 2 (both minor, in hello-world: AC-003's Given adds "has displayed
`Hello, World!`", the greeting-then-timestamp order). Hello-world 92.9, 89.3, 85.7 (0 / 0 / 0 / 0, 0 / 0 / 1 / 0,
0 / 0 / 1 / 0); loan-renewal 89.3, 92.9, 100 (0 / 0 / 0 / 0 each). Q4's set: hello-world 90.5 and loan-renewal
90.5 with one critical failure (a bundled FR wrote "may renew"); it did not recur. **Defects**, all minor and all
seen before: the Given that already holds the event its When names (hello-world 3 of 3), an entity for a feature with
no business data (1 of 3), the model's quote marks around the engine's code span (4 of 6), AC-001 repeating other
requirements' results (loan-renewal 2 of 3), AC-004 as the bare source sentence (2 of 3), and one bundled FR in 2
of 3 loan-renewal runs (list markers and `&#10;` entities in one; clean prose in another; five FRs in the third).
No step ended `blocked` or `failed`, with 0 runaways, 0 re-sends and 0 repairs; the one correction was a
reasoning-only first answer at extraction (run `863a…`, 11 calls, 5.5% of its tokens). **Not exercised:** C6's
path (no authorizer blocked) and the deleted upstream-rework branch, so both rest on their offline tests.
Cost: hello-world 18.7k to 18.8k tokens, loan-renewal 22.6k to 24.1k. **Judgement calls:** loan-renewal
`e66c…` scored renewal-eligibility 3 on AC-004's text (as `f080` was; a stricter reading fails it), and
hello-world `fdfd…` carries four minor defects in one run. The evidence supports the gate; declaring it stays
the user's (ADR 0034). The paragraph set below replaced it as the reference.

## Claim wording as one paragraph in generation requests (kept 16 November 2026)

**Decided** 16 November 2026 (user: "yes as per recommendations"; the screen, then the set: "yes", "yes approve 6
live runs"); **kept** 16 November (user: "yes", on the recommendation to keep it and the quote-mark change).
**Defect class:** rendering artefact: list markers and `&#10;` in a bundled FR (3 of 3 Q4 and 2 of 3 closing-set
loan-renewal runs bundled; closing-set `e66c…` carried them). **Built** with ADR 0036 Decision 6 (no engine code
span for a copy a balanced pair directly wraps; [Q7 D7.4](#q7-d74-no-engine-code-span-where-the-text-already-delimits-an-exact-value)):
`source_paragraph.zig` reads a claim's cited lines as one paragraph (headings and blank lines dropped, each line's
indent and one list marker removed, lines joined by a space, runs cited apart joined by " … "), `displayCatalogue`
shows it in records, entities and scenarios requests (repair included), and the story composer reuses it.
Extraction, reconciliation, source-review and omission requests keep the stored quote as written. The quote-mark
change moves no request; the paragraph change moves 630 of 1,900 scripted requests, every differing leaf a claim's
wording. `zig build verify` 147 steps, 2,228 tests; an independent review's findings were fixed.

**Screen** (40 replays of retained records call 9, `openai.gpt-oss-20b-1:0`, low reasoning effort, 10 per arm):
loan-renewal 3 of 10 captured replays carried markers or a line break and 3 bundled; the edited 10 carried none and
bundled none. Hello-world bundled 9 and 10 of 10 (its one group has three claims). 39 of 40 had the §22.6 opening
normalized in both arms.

**Set** (`2026-11-16T01-49-*`, 3 runs per case, none retried, build `871192ea…`, revision `c1a20f3`, every report
`build.source.modified: true`; skill `3fe52a92…`, evaluated automatically): 6 of 6 published and passed, no
critical failure; **lost 0, weakened 0, contradiction 0**, unsupported addition 1 (hello-world `c4ec…`, AC-003's
Given "has displayed `Hello, World!`", the greeting-then-timestamp order). Hello-world 92.9, 92.9, 89.3
(0 / 0 / 1 / 0 once); loan-renewal 92.9 in all three (0 / 0 / 0 / 0). Against the closing set: the doubled
delimiter and the model's quote marks around the engine's span (4 of 6) are absent from all six, and the markers
and `&#10;` of `e66c…` did not recur (0 of 6). **Not changed:** loan-renewal still bundled in 2 of 3 runs (one FR
citing claims 1 to 7, one citing 1 to 5; five FRs in the third), as in 2 of 3 closing-set runs, so the screen's
drop in bundling did not reproduce; one agent traced the bundle to the signals call, which returned one signal
grouping all five claims (likely, not established). Hello-world bundled 2 of 3 (claims 1 to 4, and 1 to 3 with the
exact value); the third split the greeting into UO-001. **Not exercised:** the balanced-pair path ran in 1 of 6
runs (`c2fd…` rendered `"Hello, World!"` with no span); the model typed backticks or no quote pair in the other
five, so the rule rests on its offline tests. No record was deleted as a story restatement (every record was an
FR, which ADR 0038 Decision 5 exempts), so that interaction is untested. **Defects**, all minor and seen before: the Given
that already holds its When's event (hello-world 3 of 3), an entity for a feature with no business data (2 of 3),
AC-001 repeating other requirements' results (loan-renewal 3 of 3), AC-004 as the bare source sentence or a Given
that repeats AC-001's (3 of 3). One repair, helpful (`5196…`: both inline exact values classified irrelevant at
extraction, replaced by preserve; extraction requests do not change in this build), and one protocol correction
(`c36f…`, 3,507 tokens, no change). 0 runaways and 0 re-sends. Cost: hello-world 19.0k to 19.2k tokens (closing set
18.7k to 18.8k), loan-renewal 22.8k to 24.6k (22.6k to 24.1k). `reference-context.md` SIG-1 keeps `- ` markers and
`&#10;` in several runs because reconciliation requests show the quote as written (Decision 2); it is a generated
view, not the specification. **Judgement calls:** hello-world `c4ec…` organization 4 relies on ADR 0047's exemption
for a story an FR repeats (3 gives 89.3); loan-renewal `a071…` AC-004's Given/When tension could be a contradiction
(count 1, renewal-eligibility 3, 89.3). Same outcomes either way.

## An exact copy in a criterion must belong to its slot's claim (kept 16 November 2026)

**Decided** 16 November 2026 (user: "2. yes" and "yes" on the Q14 watch item, then "recommendations approved.
implement", which included the repair bound; the set: "approved 3 live run per case"); **kept** 16 November (user:
"yes keep the changes", after "does the change bring value?"). **Defect class:** restatement and a false link: a
criterion repeating another requirement's exact value, its Source then citing a second claim (loan-renewal AC-001, 3
of 3 paragraph-set runs). **Built** ([ADR 0038](../design/decisions/0038-record-claims-and-scenario-coverage.md)
Decision 3): a criterion's exact copy must be a value its one slot claim holds, compared by bytes
(`exact_token_obligation.claimHolds`); another claim's value is the text defect `foreign_exact` (rule `exact_copy`,
field-level value repair); a repair's bound is the claim plus the values it holds, so it may drop the copy or state its
own claim's value, and may not drop a value the criterion held. It applies at admission, repair and stored readback; an
earlier build's state that holds such a copy no longer reads back. No version advanced, and the first scenarios request
is byte-identical (`diff -r` of the freeze). `zig build verify` 147 steps, 2,229 tests; mutation checks on the rule, the
bound's exclusion, the claim-bound bound and readback each fail the new test. **Review:** the first contract review found
that a repair stating the slot's own value would have failed the run on its first repair (the bound was built from the
defective text); fixed before the set, and the second review's findings were minor and addressed.

**Set** (`2026-11-16T07-18-*`, 3 runs per case, none retried, build `904ba482…`, revision `c1a20f3`, every report
`build.source.modified: true`; skill `3fe52a92…`, evaluated automatically; each adjudication's original report equals its
run's): 6 of 6 published, 5 passed and 1 critical failure; **lost 0, weakened 1, unsupported addition 3, contradiction
0**. Hello-world 96.4, 92.9, 89.3 (0 / 0 / 2 / 0, both minor, in the unchanged scenarios call); loan-renewal 100, 96.4
and `c03e…` 89.3, **failed** (renewal-eligibility 2: FR-001 "may renew" for "must be able to renew" and "followed by the
new due date", a partial link). The records request that wrote it is byte-identical to the three paragraph-set runs',
and the check acts only after the scenarios call and never rejected anything there, so the failure is the known model
paraphrase (the "may" limitation, SPEC01 §3), not this build. **The rule fired in 2 of 6 runs:** loan-renewal `3ca7…`
(AC-001's Then held `Loan renewed!`, claim 6's value; the repair replaced the Then with AC-001's own sentence, graded
helpful: the restatement and the partial link are gone) and hello-world `2446…` (AC-003's Given held `Hello, World!`,
requirement 2's value; the repair replaced the Given with its own claim's wording, graded harmful: a new restatement,
organization 3, though the borrowed value, an unsupported addition in a paragraph-set run, is gone). **No false
rejection:** a criterion's own claim's value was accepted in four runs (`Loan renewed!`, `Renewal refused.`,
`Hello, World!`). AC-001's restatement of other requirements' results: 0 of 3 (3 of 3 before), but only one of those
runs had a foreign copy, so most of the drop is sampling. **Not reached:** a restating criterion that holds no exact
value (hello-world AC-002 and AC-003 Givens repeat AC-001's result, 3 of 3; loan-renewal AC-004 borderline). Cost:
hello-world 19.0k to 19.9k tokens (paragraph set 19.0k to 19.2k), loan-renewal 22.6k to 23.8k (22.8k to 24.6k); the two
repairs 996 and 1,174 tokens; 0 runaways, 0 re-sends, 0 protocol corrections. **Judgement calls:** `2446…` D4 as
restatement (organization 3, 89.3) or ambiguity (92.9); its AC-001 "executable" and "exits without error" is borderline
material, which would fail source-grounding at 78.6; `3ca7…`'s repaired AC-001 scored checkable, and a stricter
reading files it and grades the repair harmful; `7843…`'s criteria print "Given X, When Y, Then Z" with the model's
straight quotes around an exact value, a rendering note not filed. One run each is one sample: no reliability claim.

## Q8 D8.4. A line is cited under one category (ADR 0036 Decision 7; kept 18 November 2026)

**Decided** 18 November 2026 (user: "implement At extraction: yes ...", then "Wider rule: yes"; the set:
"Keep-or-revert set: approved"); **kept** 18 November 2026 (user: "recommendations approved", to "Keep D8.4? Yes
means the line-pair correction stays in the engine."). **Defect class:** a blocked run: loan-renewal
`2026-11-17T08-43-22Z-46a7…` filed line 8 as `business` and `scope_guard`, and records authoring blocked as
`competing_records`. **Built:** [ADR 0036](../design/decisions/0036-source-quoted-claims.md) Decision 7.

**Set** (`2026-11-17T21-5*` and `22-0*`, 3 runs per case, none retried, `anthropic` `claude-haiku-5-5`, build
revision `98cb49a`, source `111573…`, every report `build.source.modified: true`; skill `3fe52a92…`; reference the
Haiku set `2026-11-17T08-4*`, hello-world 3 of 3 and loan-renewal 2 of 3 published): hello-world 2 of 3 published,
both passed (96.4, 92.9; 0 / 0 / 0 / 0); loan-renewal 0 of 3. **The rule fired in 2 of 3 loan-renewal runs**, each on
a first answer filing lines 8 and 9 under `business` and `scope_guard`, each corrected at the first retry, none
exhausted (one extra send each). The engine split and merged each corrected answer into the reference's six claims,
so the next request (`22-00-28Z` dispositions, `22-01-46Z` summary) is byte-identical to that of published reference
run `08-44-26Z`. **No failure traces to it:** two loan-renewal runs blocked as `competing_records` because grouping
left the title claim alone and its records call restated claim 2 (SPEC01 Q23); one blocked on coverage because
grouping put a duplicate claim with its target and binding dropped the group ("Q24" below); one hello-world run ended
`invalid` on a repeated `signal_ids` entry (decision C5 holds). The publication guard is breached at face value and
the targets are below the evidence floor (3 events), so §2 rule 6 recommended no keep; the user kept it on the
byte-identical evidence. Evaluations: `evaluations/e2e/<run>/`; adjudications `adjudication-3681e6cd…` and
`adjudication-dda538e2…`.

## Q23. The document title is not a claim (kept 18 November 2026)

**Decided** 18 November 2026 (user: "recommendations approved", to "Delete the headings sentence? Yes means
`# Library Loan Renewal` stops becoming claim 1, and I'd implement it and run the measured set."); **extended** (user:
"perform three more runs per case"); **kept** 18 November 2026 (user: "keep Q23"). **Defect class:** blocked runs and
restatement from a title-only group. In all 12 retained runs before it, extraction filed the level-1 heading as a
`business` claim; where grouping left it alone (5 runs), its records call had no requirement to state and copied a
neighbour (`competing_records` blocks in `2026-11-17T22-01-46Z-c032…` and `22-02-22Z-6ef4…`). **Built:** the sentence
"Include meaningful identity and purpose headings." is deleted from `extraction.context.json` `claims`; the title stays
the engine's (ADR 0048). The screen did not run: `e2e-call` couldn't replay an `anthropic` capture (it can since 19 November 2026, below).

**Set** (`2026-11-17T23-4*` to `23-58-08Z` and `2026-11-18T05-3*`, 6 runs per case, none retried, build revision
`26982bb`, source `0a61828b…`, every report `build.source.modified: true`; skill `3fe52a92…`; reference D8.4's set):
heading claims 1 of 12 (12 of 12 before), title-only groups 1 of 12 (5 of 12), publication 10 of 12 against 2 of 6
(p = 73/729 ≈ 0.100 over 6 failure events, below the evidence floor), `competing_records` 0 against 2, all 10
publications passed. Guards held: no lost source requirement (one judgement call, `23-51-55Z-649d…` FR-002), publication
up in both cases. The watch item crossed: unsupported addition in hello-world 3 against 0 (an "installed" Given from the
scenarios call). §2 rule 6 recommended no keep; the user kept it on the recommendation that the addition traces to the
scenarios call, not the changed file. The two failures: hello-world `05-35-07Z-6629…`, the title claimed once more and
its copied exact value never repaired ("Q25" below); loan-renewal `23-53-26Z-15af…`, "Q24" below. Evaluations:
`evaluations/e2e/<run>/`; adjudications `adjudication-9a537163…`, `-94c42837…`, `-d5bd74b2…`, `-191a07d0…`,
`-d90b773a…`, `-789b37ed…`, `-18c43709…`, `-f82f0460…`, `-2f90bbf5…` and `-0d1e8202…`.

## Q24. A retired claim's meaning (recorded as a model limitation, 19 November 2026)

**Decided** 19 November 2026 (user: "action the above recommendations", after "should I close Q24 as Option 1,
leaving the engine unchanged and recording wrong retirement as a reported model limitation?"). **Defect:** a blocked
run and a lost requirement, both from a retirement (`duplicate` or `superseded`) the model decides in dispositions.
(a) Signal validation admits a group mixing a retained claim with a retired one (`signalEligible`,
`reference_reconciliation_validation.zig:139-147`), but records binding drops it (`reference_support.zig:13-24`,
`specification_source_binding.zig:145-159`), so the retained claim loses its records and coverage blocks with no
repair: `2026-11-17T22-00-28Z-7db6…` and `23-53-26Z-15af…`. (b) Nothing judges that a retired claim's meaning
survives: `2026-11-18T06-53-25Z-966d…` retired line 8 ("A loan may be renewed only once.") as `superseded` by claim
1, which states no limit, and published without it. A retirement kept a claim out of 3 of the 12 loan-renewal runs of
the D8.4, Q23 and Q24 sets. **Tried and reverted** (18 November 2026, user: "do not keep Q24"): a model signal selects
only retained claims. Set `2026-11-18T06-51-49Z` to `06-55-50Z`: 6 of 6 published and 0 blocks of class (a), but
`966d…` published without line 8 and failed adjudication (renewal-eligibility 2); §2 rule 6's guard on lost source
requirement (1 in 6 publications against 0 in 10) blocked a keep. **Why no change:** a records request is assigned
requirements only for retained claims (`specification_session.zig:279-294`, `specification_source_binding.zig:120-127`),
a record may name only retained claims (`specification_provenance.zig:117`), and coverage skips every claim that isn't
retained (`specification_coverage.zig:49-50`), so no admission or binding rule gets a wrongly retired meaning into a
record. The old rule blocks a run only when grouping happens to mix the retired claim in; when grouping omits it, the
line is lost silently. A rule letting a `duplicate` share its target's group would turn the block into a publication
without that claim's wording, and would amend ADR 0022:93-95 and :117-122, ADR 0020:141-146, 17-specify.md:188-189 and
:198, and F0100 §3.9. A prompt change to the dispositions call is a prose patch after one run, and a second
assessment of a retirement is excluded without an accepted exception (AGENTS.md). `/evaluate-e2e` reports each wrong
retirement as `lost_source_requirement`, origin `model_noncompliance`
(`reconciliation-dispositions.prompt.md:1-2`). Reopen if a decision changes what a retirement means for a requirement
(ADR 0022, ADR 0046).

## Q25. A claim cited only by headings (recorded as a model limitation, 19 November 2026)

**Decided** 19 November 2026 (user: "action the above recommendations", after "I'd also keep Q25 as a model
limitation"). **Defect:** a failed or blocked run from a title-only group. Q23 removed the extraction sentence that
asked for heading claims, and heading claims fell from 12 of 12 runs to 1 of 18 (Q23's set 1 of 12, Q24's set 0 of 6).
The one left, `2026-11-18T05-35-07Z-6629…`, filed the level-1 heading as a `business` claim; grouping left it alone,
its records call copied its neighbours' requirement with `Hello, World!`, and the scenarios check rejected the copy
through two repairs (`RepairNoProgress`). **Cause:** the `business` meaning still names "Feature identity"
(`extraction.context.json:6`), and ADR 0036 Decision 3 makes a heading cited with list items a claim of its own, while
the title is the engine's (ADR 0048) and the story skips heading-only quotes (ADR 0047 Decision 1). **Why no change:**
a structural rule rejecting a claim whose cited lines are all headings needs an ADR amending ADR 0036 Decisions 1 to 3
and ADR 0048's rejected test, for one failure in 18 runs. Reopen if heading claims persist in a later set.

## T8, C40 and `e2e-call` for Anthropic captures (built 19 November 2026)

**Decided** 19 November 2026 (user: "implement group 1 with above recommendations"). Measurement and harness only.
Two request-projection freezes under the new names, one taken after C40 and one after the rest of this set, are
byte-identical (6 groups, 142 scenarios, 1,910 calls); none was taken before C40, which only renames directories.

- **T8. Report repairs cover every unit.** `report.json` `repairs` kept only the last merge of each candidate still
  retained at run end, so `e2e-measures` and the evaluation missed earlier merges in a unit and every merge of an
  earlier unit (`2026-11-08T09-23-55Z-149a…`: seven deletes in `events.jsonl`, 7→8 alone in the report). `Trace`
  now accumulates each step's retained merges in `repair_log.Log` (once per authorization, in the order first seen)
  and `invoke.zig` projects them into the report: `spec-e2e-report/v22`. A repair attempt that ends without a merge is
  still not listed, and the step event's `repairs` stays per step. F0100 and e2e.md say so. Proof: `repair_log.zig`'s
  tests (merges a later step replaced are reported once, in order; the final state's merges follow them), and a
  harness integration test that drives `invoke.run` through a scripted Messages transport
  (`test/harness/integration/tests.zig`). Two sources each answer with a reason the text validation rejects, and two
  repair requests follow, both merging the one extraction candidate, so the run's final state keeps only the later
  merge. The finished report lists both. Removing `invoke.zig`'s call to `projectRepairs`, or `Trace.recordStep`'s
  call to `observe`, fails that test and no other. Every retained run is v21 or earlier, so `e2e-measures` marks its
  report `unavailable` and `adjudicate-spec` rejects it; they need the build that made them.
- **C40. A scenario is named, not numbered.** The request-projection freeze keys each scripted scenario by a stable
  name (`base-NN`, `brief-NN`, `source-repair-<tag>` and so on, `runSpecificationWorkflows`), a `Name` of 1 to 80
  characters of `a-z 0-9 - _`, and a name used twice in one sink is rejected at the scenario's first call
  (`request_projection.zig`). The 17 literal-index branches stay. Freezes taken before this change are keyed
  `scenario-NNN` and don't line up with named ones.
- **`e2e-call` replays an `anthropic` capture.** The captured call's provider family selects the test credential
  (`TEST_AWS_BEARER_TOKEN_BEDROCK` or `TEST_ANTHROPIC_API_KEY`) and the production variable the replay adapter reads
  (`cli.zig` `bindCredential`); `diagnostic_binding.zig` admits any keyed family instead of Bedrock alone. The
  `e2e-spec` and `e2e-call` help and the rejection text read the cost policy's list of generation tuples and the
  families' variable names (`model_cost_policy.generation_tuples`, `environment.generation_key_help`), so they no
  longer restate them. Each screen still needs its own live approval. The Q23 screen that "didn't run" can now be
  taken.

## Evaluator partial bodies. The standalone evaluator keeps a failed or interrupted response body (built 20 November 2026)

**Decided** 20 November 2026 (user: "yes ammend evaluator.md", then "implement E5"). Harness only; no engine, model
input or report change, and no published-output defect class: it makes a failed judge call inspectable for the H3
panels.

- **Defect:** the evaluator's `Observation` held a bare `?[]const u8`, set only after a full read or a `.received`
  response. A Bedrock call that reset, ended early or hit its deadline came back as `.failed` with a `ResponseBody`
  prefix the adapter never read, and the OpenAI adapter dropped its buffered bytes when the read failed.
- **Change:** `Observation.response_body` is the engine transport's own `ResponseBody` (`bytes`, `complete`;
  `provider.Body`). `bedrock.zig` carries a received body as complete and a `.failed` body as the transport reported
  it; `http.zig` reads through `drain`, which returns the bytes that arrived and calls them complete only when the
  read ended and the HTTP framing's terminal state did (a write failure is an allocation failure), and resolves an
  incomplete body's error from the framing, then the connection, then an end of stream, as the engine's exchange
  does; `evaluation_trace.zig` writes it as `response.json` and records `response_complete`
  (true, false, or null for no body) in the attempt's `outcome.json`. `evaluator.md` ("Attempts and failures",
  "Reports and origin") says so: the reports retain no body, the evidence files retain the redacted body, and
  `evaluation-report/v8` is unchanged.
- **Proof:** three tests in `test/harness/tests.zig`. The trace test checks a complete, a partial and a bodyless
  observation (completeness true, false and null; a credential removed from the prefix; no response file for no
  body). The Bedrock test runs the production HTTP adapter over the socket fixture with `reset`, `eof` and `deadline`
  faults and requires the first three body bytes, incomplete, the same failure as before, and no payload or usage.
  The OpenAI test drains a real content-length reader over a whole input, the same reader over an input shorter than
  its declared length (the standard reader reports that EOF as an ordinary end, so only the framing state shows a
  prefix) and a reader that fails after nine bytes. Each of the mappings (Bedrock's `.failed` body, `drain`'s read
  failure and framing proof, the trace's completeness) fails a named test when broken. 482 to 485 evaluator tests.
- **Found in review, fixed:** the first `http.zig` wiring unwrapped a null `bodyErr()` (a reset or a deadline-cancelled
  read leaves it null; the engine falls back to the connection's read error) and called a content-length body cut by
  EOF complete.
- **Limits recorded in `evaluator.md`:** a body is retained whenever the adapter returns an observation; where the
  provider port returns only an error (a cancelled Bedrock exchange, an allocation failure) none is. A credential cut
  by the truncation isn't detected, the limit of ADR 0018. `http.zig`'s exchange itself still can't be driven offline
  (the native client is disabled in tests), so `drain` is tested over the standard readers and the error resolution
  that follows it is not.

## Workflow-definition rejection detail (built 20 November 2026)

**Decided** 20 November 2026 (user: "yes", to amending F0005 §9, ADR 0032's diagnostics line and contract 13-01, "and
then implement"). Diagnosability only: no engine behaviour, model input or published-output defect class changes, and
public codes, their `code(step)` mapping and the harness report are unchanged.

- **Defect:** F0005 §9 promised "source ordinal and bounded rule evidence", but every definition owner returned one
  payload-free error and the CLI printed only the family code. A rejected definition did not say which file, section or
  step.
- **Change:** the CLI prints `CODE: <rule>[; <path>][; step=<id>]` for the six workflow-definition families, for example
  `WORKFLOW_GRAPH_COMPILE_INVALID: declared_outcomes; hello.workflow.yaml; step=run`. A closed `Rule`
  (`src/domain/definition_rejection.zig`), one per section or validation stage, is recorded with the definition's source
  ordinal and the step or resource by the owner of the check (`workflow_definition_schema.zig`,
  `workflow_resource_binding.zig`, `workflow_graph_compilation.zig`, `workflow_graph_validation.zig`) into a slot the
  startup routine owns, through an optional `?*Slot` argument; the first rule recorded stays. The routine copies the
  display path from the validated inventory by ordinal before the inventory is released, finds the definition a parse
  failure names by parsing each capture alone, and marks the file of a failed capture. Where an owner has no finer rule
  the failing startup step stands in. The evidence is fixed-size and omitted rather than cut. `Runtime` keeps the
  diagnostic and `Report.bootstrap_detail` carries it to `main.zig`.
- **Proof:** owner tests for each phase (schema sections and the step, resource binding, compile, graph validation), a
  startup-routine test for the file of a failed capture and parse (the parse case with two definitions, either one
  malformed), one for no detail outside the workflow authority and on success, a renderer test, and the nine
  packaged-smoke pins now read the real stderr of the packaged executable. Breaking each of first-rule-wins, the parse
  location, the display path, the subject, the ordinal and a resource-kind step fault's rule fails a named test.
- **Found in review, fixed:** a step fault in a definition that declares a resource was reported as
  `compiled_resources` (the resource kinds are derived from every step first); it now names the step, and a real
  resource failure names the resource. The compile outcome-flow check is `outcome_flow`, not `declared_outcomes`. An
  inventory file no definition declares names that file. The parse location is a one-port function inside `steps`
  (`locateParseFailure`), not a helper beside the routine.
- **Not done:** a rule is one per section or stage, so a data-flow rejection does not name the data key, a compile
  rejection names the check and not which parameter, and `graph_shape` groups several shape checks. A step that came from
  a subgraph is named by its expanded ID. An allocation failure under a stage is reported as that stage's rejection, as
  the public code is. Only some rules have an owner test of their own (`step_operation`, `compiled_resources`,
  `step_contract`, `graph_shape`, `unbounded_cycle`, `outcomes`, `definition_header`, `resources`, `resource_binding`).
  Configuration, root and provider rejections still print their code alone (F0001, F0004 and F0006 make the same
  promise; each is its own item), and so does the harness report.
- **Decided** 20 November 2026 (user: "what is the best option, do not induce brittleness or additional complexity"):
  the evidence argument stays optional (`?*Slot`, `?*Diagnostic`). Production never passes null and about 110 test call
  sites do. Required would make each of them build a throwaway slot, and what it would guard, a production caller
  dropping the evidence, is already caught by the startup-routine test and the nine packaged-smoke pins. No
  architecture pin is added: it would be a per-file text pin (T4).

## Provider failure detail (built 20 November 2026)

**Decided** 20 November 2026 (user: "yes, amend and implement", to carrying a failed model step's typed provider
failure to the run report and the CLI as presentation data beside the rejection, and amending contracts 08 and 27 and
F0006 §8). Diagnosability only: no engine behaviour, model input or published-output defect class changes, and the
runner rejection tags, the feature log, the harness report and its versions are unchanged.

- **Defect:** the provider result held a typed cause, retry class, delivery and transport diagnostic, but a failed model
  call reached the CLI as `failed` alone, so a missing key, HTTP 401, 403 or 429, a DNS failure and a TLS failure read
  alike.
- **Change:** `Report.provider_failure` (`provider_failure_detail.zig`) holds the closed cause, retry class and delivery
  of the last model call, and its transport phase and cause or content diagnostic when it has one. The runner records it
  from each call's validated result (`provider_observation_workflow`), where a rejected body's content diagnostic is
  formed, and from the authorization result of a call that was never sent (a missing key); a call's authorization
  replaces an earlier call's. `main.zig` prints it after an `invalid`, `blocked`, `failed` or `cancelled` outcome, in the
  form contract 08 defines. Every member is an enum name, so no key, header, body, URL or provider text can reach it.
  Contracts 08 and 27 and F0006 §8 say so.
- **Found in review, fixed:** the first build read the raw invocation result, where the content diagnostic does not
  exist, so a rejected body (`invalid_content`, an invalid UTF-8 body) printed no detail; it is read from the validated
  result now. A failed authorization is recorded only once its validation passes, and a successful one clears an earlier
  call's detail.
- **Proof:** a unit test that every cause, delivery and retry class prints its own name and that the transport and content
  parts print only when present; runner tests for a failed call, a rejected body with its content diagnostic, a stopped
  call after a stale detail, a failed authorization plan and a cancelled one (no detail); and the packaged smoke's
  missing-key pin, which reads the real stderr. Keeping an earlier call's detail through a successful authorization, and
  not recording a validated failure, each fail a named test.
- **Open:** SPEC01 §10 C4.

## Leftover forms of a failed publication are replaced (built 20 November 2026)

**Decided** 20 November 2026 (user: "YES as per recommendation", after the scenario showed the rerun rejected). ADR 0009
governs: it outranks F0100, which is a proposed feature design. Class: successful completion, for a run that writes
clarification forms. No model request or published specification changes.

- **Defect:** forms are written before the registry, so a failure between them left forms the registry did not describe,
  and the next run's `validateClarificationForms` rejected them as `InvalidClarificationInput`: the form of a round with no
  registry, and the form of a round a registry revision ahead of its registry. ADR 0009 overwrites unresolved forms on a
  rerun, an unsubmitted draft included, and replaces the whole set without recovery.
- **Change:** `clarification_form.holding` returns a closed `Holding` for a form file, `.unsubmitted` only for a form read
  whole as open with no deferral and `.submission` for everything else; the rule is §23.2's, and the parser shares the
  deferral and trim definitions with it (`isDeferral`, `answer_trim`) and `isClosed` its front-matter scan.
  `validateClarificationForms` pairs each record with its form by ID, no longer needs equal counts, and sets aside an
  `.unsubmitted` form that fails to parse against a record without a recorded response, one that no record names, and any
  when there is no registry. It still fails every other such form and a record without its form. The rerun overwrites a
  set-aside form its record renders; a form no record names stays in place.
- **Found in review, fixed:** the first wording said a form no record names is replaced, but nothing rewrites it and the
  writer has no delete; it stays in place and a later user close of it stops every run (§23.2 now says so). The integration
  scenario passed whether or not the rerun replaced the form, because a skipped form also validates; it now compares the
  form with the canonical rendering for the published registry. The deferral, the trim and the front-matter scan were
  copied between `holding`, `isClosed` and the parser; they have one owner.
- **Proof:** unit tests for `holding` (a draft and an empty answer; a close, a cancellation, a deferral after blank lines, a
  read that isn't a form, invalid UTF-8, a second status line, a wrong schema, unclosed front matter, a repeated answer
  marker, CRLF) and for the step (no registry, a stale form, an extra form, a record without its form, each with a closed
  form that still fails); and the integration scenarios: the registry write fails after the forms with and without a
  registry published before, the rerun replaces the set, and a form the user closed stops the run with the form and the
  registry unchanged; a form no record names survives later rounds byte for byte until the user closes it. Skipping every
  form that fails to parse, ignoring a closed extra form, and reading the answer untrimmed each fail a named test.
- **Not done:** a form the engine would have rendered is not told from one whose engine-owned region the user edited: both
  are set aside when open and undeferred, as ADR 0009:91-93 overwrites every engine-owned region. No diagnostic records that
  a form was set aside. A torn form is not modeled (the writer seam fails before the file is touched).

## Reference ingestion fails with the entry's own reason (built 20 November 2026)

**Decided** by user instruction ("apply recommendations", to the recommendation to build the ingestion reasons).
Diagnosability only; defect class named: none. No model request or published specification changes, and nothing that
failed before passes. ADR 0036:292-294 says a source fails at ingestion with a typed reason, and design.md invariant 11
forbids silently skipping an unsupported or unreadable file.

- **Defect:** `decodeMarkdown` and the capturer record why an entry was blocked (`reference.Failure`), but
  `validateAccounting` collapsed every reason into `InvalidReferenceAccounting`, so a `.json` file in the reference
  directory, a malformed text file and an inconsistency of the books all read alike.
- **Change:** each `Failure` has its own member of `reference.Error` (`ReferenceUnsupportedMedia`, `ReferenceMalformedText`,
  and so on), mapped by one exhaustive `failureError`. `validateAccounting` returns the capturer's reason for an entry it
  blocked, and the decoder's reason for an entry it blocked, which it reads before the debits that decode released and
  before the corpus limits it may have blocked on. `InvalidReferenceAccounting` stays for the books' own faults, an entry
  observed as no file that the capturer nevertheless captured among them. The names are operation-failure names, so the CLI
  prints the name that was `InvalidReferenceAccounting` and the event code follows; 13-03 says so. The report's operation
  codes are a derived enum, which only grows: no member is renamed or removed, so retained reports still decode (SPEC01 §2
  rule 12).
- **Found in review, fixed:** `decoder_failure` had no producer (`decodeMarkdown` set it as an initial value that every
  branch overwrote), so its error was dead closed vocabulary; the member and the sentinel are gone and each entry is built
  in one expression. The observation arms duplicated the capturer's mapping and a test proved a corpus that is a fault of the
  books as if it were a reason; the capturer's block is the reason now. The decoder's reason was read after the corpus-limit
  checks, so an entry the decoder blocked on that limit would have read as the books' fault.
- **Proof:** every `Failure` maps to its own error and none is the books' fault; a decoder-blocked entry of each decoder
  reason, a capturer-blocked entry and each observation kind fail with their reason, and the captured counterpart of an
  observation fails the books; the stage stops at `validate_accounting` with the reason; the integration scenario shows one
  reason for each of seven failure classes through the production adapters (unsupported, disguised and hidden files, malformed
  text, a symlink, an oversized file, an unreadable directory); and the packaged smoke pins `ReferenceUnsupportedMedia`.
- **Not done:** SPEC01 §10 C4 states what is open, the decisions included.

## A passing run is quiet (partly built 20 November 2026)

**Decided** by user instruction ("then C38", after "preflight C7 then implement"). Test hygiene only: no engine
behavior, model input or published output changes (SPEC01 §10 C38).

- **Change:** a case's configuration mirrors every feature-log row to the real stderr, and the harness integration
  tests and the provider-compatibility tests run cases whose rows they read from the feature log. They now materialize the
  case with `console` off (`quiet_project.zig`), leaving the captured sources, which the tests verify against the
  repository, as captured; the two tests that rewrite the config set it in their own edit. A test print of retention bytes
  that asserted nothing is gone.
- **Proof:** `test-integration` writes 0.46 MB of stderr where it wrote 9.9 MB, and the same 138 tests pass.
- **Not done:** the scenario cost table, the baseline acquisition rows and the emergency lines of the layout tests still
  write to stderr, so those steps still print `failed command:` on a pass (SPEC01 §10 C38).

## A regular file in `clarify/` whose name is not form-shaped is left alone (built 20 November 2026)

**Decided** 15 November 2026 (SPEC01 §10 C7: the same exemption the user gave log folders, ADR 0026, with directories,
symlinks and form-shaped names still failing), built on user instruction ("preflight C7 then implement"). Class:
successful completion. The capture rejected every entry of `clarify/` that was not a form, so a `.DS_Store` failed a run
after every model call, and again at the publish step's repeat of the capture.

- **Change:** `Id.classifyName` (`clarification_inputs.zig`) returns a closed `Id.Name`, a form's exact name, a
  form-shaped name, or another name; `captureClarifications` skips a regular file of another name before opening it, and
  fails every other entry. §23.2 owns the rule and its costs; the writer's rechecks reuse the capture and the writer has no
  delete.
- **Found in review, fixed:** the shape of a form's name was encoded three times in the adapter's checks and a predicate;
  it has one classifier now. Tests gained the engine-written names, the extension and ordinal rows, a file nobody can
  read, and an oversized form that still fails.
- **Proof:** the classifier test; an integration test whose strays survive two runs byte for byte with the run
  completing; the failure cases that remain (a directory, a link with a name no form has, the case, extension and
  zero-ordinal aliases, an oversized form); and a stray beside the forms through publication rounds. Skipping a
  non-regular entry too fails two named cases.
- **Not done:** an entry whose type the listing doesn't report fails, as ADR 0026 does. The exemption is `clarify/` only.

## `ToolChainService` deleted (20 November 2026)

**Decided** 20 November 2026 (user approved deleting it, then: "delete ToolChainService from the code"; SPEC01 C27). It
wrapped a `*const ValidToolchain` and returned it; no production code constructed it, and consumers read
`valid_toolchain` from the envelope (F0003). No model request or published output changes.

## C49 and C6 route. Five remedies (built 20 November 2026)

**Decided** 20 November 2026 (user: "update the docs with the above recommendations", then "preflight and
implement"); SPEC01 C49 and C6. Built offline only: no live set ran, and the two Q phases (story reading, records
batch) each need the user's approval for one. Both development sources are plain lists with no fence, table, Setext
heading or open question, so their requests are unchanged. The design text moved with the code (ADR 0036 Decision 2,
ADR 0047 Decision 1, 17-specify.md, F0005 "Execution guards").

- **Story reading** (class: rendering artefact). `source_paragraph.paragraph` skips a line that is `markup` or
  `heading`. `ListLine.markup` marks a code fence's opening and closing line (the fence scan owns them, so an empty
  fence is found too), a table delimiter row (a GFM row of dashes with optional colons between pipes, at least one
  pipe), and a thematic break or Setext underline (`isBlockSeparator`); `heading` also marks the text lines of a
  Setext heading, found by one finder that `levelOneHeading` now shares (it still takes only a level-1 heading, so a
  title is derived as before). `=` and `-` underlines both head the paragraph above them, as CommonMark reads them, so
  a line of text directly above `---` is a heading, the way an ATX heading line is. Segments, claim splitting and
  extraction quotes are unchanged. Proof: structure flags by line for fences (info string, either kind, empty), table
  rows with and without alignment or outer pipes, underlines of both levels, a thematic break, code lines that look
  like structure, a list, and an underline under a list item; the story reading of ten sources, two of them
  reading no words; the title and extraction tests unchanged. A thematic break is dropped too: it carries no words,
  though the decision named only fence delimiters, table separator rows and Setext underlines. YAML front matter
  (`---`, `title: X`, `---`) reads `title: X` as a Setext heading and drops it; neither development source has one.
- **Retry scope** (class: successful completion). A reconciliation repair's permit takes its scope's frozen maximum
  from `Source.ordinary_retry`, which only the ordinary merge writes. The decision said the source-omission merge
  should stop overwriting `last_repair`; it can't, because `last_repair` is also that merge's own runner transition
  (`source_omission_repair_workflow.zig:149`) and the report's repair observation
  (`candidate_repair_observations.zig:16-18`). The extraction permits take a maximum of 1, so the fault is
  reconciliation's alone. Proof: the ordinary merge records its permit; an omission merge from a source that holds one
  leaves it, and the next ordinary permit then has the same scope and maximum; without a held permit a scope gets the
  maximum its proposal gives; a held permit of another scope isn't carried. Disabling the carry fails that block and
  the runner-state test that depends on it.
- **Records batch** (class: successful completion). `bindsContent` is the content rule the validation already applies
  (`activeSignal` in content mode); a batch whose group fails it gets the records variant excluded and no claim choice,
  leaving the clarification and inconclusive outcomes. Proof: both batches at their own request, in two sources. The
  business batch accepts a records answer and the question batch's schema rejects it; each accepts a clarification
  over its own group. Removing the exclusion fails it. A run that ended blocked on such a group now ends
  awaiting clarification; answering is E7, so a rerun asks again.
- **Clarification route** (class: none). `RouteReader` has the two members, the validated specification unit and the
  required-authority result, each naming its evidence key; `validDescriptor` requires one on a clarification route
  and on no other descriptor; the binding switches on it exhaustively. The request descriptors stay as they are. Proof:
  accepted and rejected cases at `validDescriptor` and registry admission, and each reader's key equals the key its
  owner stores under. A route without its reader fails the production registry test.
- **Clock** (class: none). The exchange timer sleeps on `.boot`, the clock the deadline is read on. The test pins both
  owners by source text. On macOS the threaded `Io` has no `clock_nanosleep` and sleeps a relative duration with
  `nanosleep`, which takes no clock, so there the change is not observable; on Linux `.boot` is `CLOCK_BOOTTIME`.
  Counting suspended time on macOS would need the timer to read the clock again after a wake.

## C10. The conflicts request is skipped when its only valid answer is empty (built 20 November 2026)

**Decided** 15 November 2026 (yes, conflicts only; tokens are reported, never the reason), built on user instruction
("preflight and implement C10: skip the conflicts call when the only valid answer is empty. This lands with the ADR 0022
amendment."). **Class:** successful completion, by removing a request whose answer was fixed. No failure had been observed,
so no benefit is demonstrated. Built offline only; no live run was approved.

- **Defect:** with no conflict group, the choice set is empty and the schema owner narrows `conflicts` to `maxItems: 0`,
  yet the request was built, sent, collected and released.
- **Change:** `reference_reconciliation_stage.collect` leaves the phase `complete` when the signals are collected and the
  dispositions declared no conflict group (`conflictsForced`), so the YAML phase check at `check-conflicts` routes to
  `validate-conflicts`, which still runs every validator in order. No operation, step or version was added or advanced:
  an explicit new step would have formed a static cycle through `validate-dispositions` with no retry guard, which the
  graph rejects (`unbounded_cycle`), and the conflicts validator reads the phase from the re-validated signals. The
  conflicts record carries no origin, as native projections have none. The dispositions, signals and summary requests
  are always sent. ADR 0022 states it as the closed "Forced conflicts answer" policy, with 16-reference-ingestion.md
  (step 10 and the carry-forward sentence), 13-03's signals-collection entry and F0100 §3.9 following.
- **Proof:** a stage test over two sources (no group completes the phase and records no conflicts origin; a group leaves
  the phase at signals and builds the request; the dispositions stage is never forced); the stage module also refuses to
  build or collect a conflicts request for a prior with no group (a rejected case in the premature and stale handoff
  test, whose conflicts fixtures now hold a group); each of the 17 reconciliation fault scenarios that reach accounted
  reconciliation asserts a conflicts request exists exactly when a conflict group does, and the source-repair
  `false_conflict` scenario, whose repair removes the only group, asserts its one conflicts request is the first pass's;
  the `misbound_signals` scenario's corrections fall from 2 to 1 and its conflicts-phase fault injection, which no
  scenario can reach, is deleted (no scenario now sends a malformed body to a conflicts request; foreign handles stay
  covered); the global-protocol-sequence test asserts no conflicts origin. Disabling the rule fails the stage test;
  the opposite mutation was not run.
- **Request projection** (`SDDE_REQUEST_PROJECTION`, before and after on the same tree): 145 scenarios; 136 conflicts
  requests removed from 126 of them (manifest calls 1969 to 1833); none other removed; 1826 of the 1833 surviving
  requests are byte-identical to their before counterparts and 7 differ only in a producer's request ordinal inside a
  source-review or source-repair request (a request number falls by one); the 19 scenarios with a conflict group are
  unchanged. Later calls in a changed scenario renumber.
- **Not measured:** the step trace and the live cost. Neither development case's run was repeated, and no accuracy class
  is claimed.

## Q26. A Given only where the source states one (kept 22 November 2026)

**Decided** 20 November 2026 (user: "R1: YES", on the advisory R1 of the `2026-11-20T07-4*` and `07-5*` evaluations);
**kept** 22 November 2026 (user: "keep Q26, benefit not demonstrated"). **Defect class:** unsupported addition and
ambiguity in an acceptance criterion's Given. The scenarios request required a Given even where a requirement states
only a trigger (`minLength` 1 in the response schema, "Write nonblank prose" in the field rule, and "what its own
wording presupposes" in `scenarios.prompt.md`), so the model repeated the trigger or invented a prerequisite. In the
20 November set 5 criteria in 4 of 6 runs repeated one event as Given and When, and all 3 accuracy defects were
unsupported additions in a Given.

**Built:** `given` is an optional property of the scenarios response and of the criterion content (omitted, never
`null` or blank; an edge case's own given stays required). An omitted Given is a value of its own in the schema's
`distinct` rule and the duplicate rule. A criterion without one renders "**When** … **Then** …", and an edge case
linked to it prints its own given alone on its `GIVEN` line. The presupposition sentence is deleted, and the shared
`given` guidance and the criterion family text are amended. `specification/v8` and `specification-state/v28` advance
(ADR 0041 takes v29); `model-request-debug`, `packet-guidance`, the required-authority contract and the report formats
stay. Design text: ADR 0038 Decisions 3 and 7, contracts 12, 17, 21, 22, 23, 24 and 28, F0100, design.md §31.
Request freezes: `evaluations/request-projection/q26-before` (equal to `coupling-final`) and `q26-after`; the differing
requests are the scenarios and records calls, their repairs, and the source-repair and support requests that quote the
family text.

**Screens** (22 November 2026; hello-world `2026-11-21T12-03-05Z` call 9, loan-renewal `2026-11-21T12-02-20Z` call 10;
`claude-haiku-5-5`, low effort, 10 trials per arm, all 40 completed): hello-world 30 of 30 scenarios kept a Given as
captured and 0 of 30 with the Q26 request; loan-renewal 30 of 30 in both arms.

**Set** (`2026-11-21T21-28-43Z` to `21-32-12Z`, three runs per case, none retried, build revision `ea69a53`, source
`83083614…`, every report `build.source.modified: true`; skill `69c55877…`; reference Q14's set, build `c22fa1f`). All
six published natively and were adjudicated as passed: hello-world 100% three times, loan-renewal 96.43%, 100% and
96.43% (mean 97.62%; Q14's set 98.6%). Content-basis lost source requirement, weakened obligation, unsupported addition
and contradiction 0 in every run.

- **Target** (a Given repeating its When): hello-world 0 of 9 criteria, loan-renewal 2 of 15 (the display criterion,
  whose source line 7 states one event; runs 1 and 3); Q14's set 1 of 10 loan-renewal and 0 of 9 hello-world. Three
  events, below the floor of about ten: benefit not demonstrated.
- **Given omitted:** hello-world 9 of 9 criteria, loan-renewal 0 of 15, as the screens showed.
- **Counted apart:** a generic-precondition Given ("…with an existing due date" on the extension criterion):
  hello-world 0 of 9, loan-renewal 3 of 15 (Q14's two published loan runs 5 of 10). Under SPEC01 §1's ruling
  (22 November 2026) each is a minor `unsupported_addition` (3 content-basis in the set; aggregates 92.86%, 96.43%,
  92.86%); the adjudications above were applied before it. The
  removed sentence did not remove it.
- **Guards:** lost source requirement 0; weakened obligation 0; publication 6 of 6 (Q14's set 5 of 6).
- **Watch:** no criterion dropped a Given its source states; the one repair (loan run 2) replaced an AC-002 Then for
  `foreign_exact`, graded helpful, and touched no Given; no run wrote an edge case; a Then repeating its Given 2 of 15,
  reported only; one false link in 33 records.
- **Cause of the retained repeats:** origin `prompt_conflict`, confidence `likely` (the amended `given` guidance beside
  the field rule at `text_field_policy.zig:110`; both reached call 14 of loan runs 1 and 3), with `model_noncompliance`
  the other reading.

Evaluations: `evaluations/e2e/<run>/`; adjudications `adjudication-787066f3…`, `-fd878b2c…`, `-6d4d2e00…`,
`-1bccce67…`, `-037d12a4…` and `-663e6f32…`.

## Q26 follow-up. A Given-less scenario kept; the keyed-apart guidance and the links reword reverted (22 November 2026)

Decided 22 November 2026 (user: "update documenation with recommendation for decisions 3 4, 5, 6"), built on "preflight and
implement", **reverted 22 November 2026** in all but the scenario (user: "action recommendation", on the concurrent screen
in "Q26 follow-up set"). **Defect class aimed at:** an unsupported addition or placeholder in a Given. The records request
told the model that "an acceptance criterion whose sources state no starting situation has none" beside an edge case,
whose `given` the schema requires, because one `given` entry served both families.

- **Built, then reverted.** `packet-guidance/v8` keyed each record text field by family and field, so the edge case's
  `given` text lacked that sentence (every other text byte for byte as in v7), and `links.prompt.md:2` read "its when, and
  its given where it has one, cover that situation". Both are reverted: `packet-guidance/v7` with the one shared `given`
  entry, and the links line as before, so every request equals Q26's (`evaluations/request-projection/q26-reverted-after`
  against `q26-after`: 1833 files identical, the scenario's 23 calls added). ADR 0016 and ADR 0038 are restored to the
  shared-entry wording, and ADR 0038's Decision 7 bullet states why the edge case keeps the sentence. The key derivation,
  its tests and the T5.3 repeated-sentence count (9 at 19) went with it; the retaken counts equal Q26's.
- **Scripted scenario (kept).** `link-without-given` (case `criteria_without_given`, appended after the others so that no earlier
  scenario changes its number) runs the `.chosen` sources and edge cases with `Options.scenarios_without_given`: every
  scenarios answer omits its Given (the fixture refuses it together with `scenario_defect`, whose defect is in a Given).
  It asserts that no criterion holds a Given and none prints a `**Given**` label, that each edge case's `GIVEN` line is
  its own given alone, directly above the `WHEN` line, and that the persisted link and its readback hold with the three
  forgeries rejected. With the omission switched off the case fails.
- **Screens** (22 November 2026; `claude-haiku-5-5`, low effort, 10 trials per arm, all 40 completed; reports
  `zig-out/e2e-call/2026-11-22T08-11-04Z`, `08-11-38Z`, `08-12-03Z` and `08-12-35Z`): the records call of each case,
  hello-world `2026-11-22T06-36-44Z` call 8 and loan-renewal `2026-11-22T06-52-17Z` call 9, as captured and with the
  edge case's `given` entry as v8 states it. The second arm is the captured content and schema with that one sentence
  removed (exactly one occurrence changed; its edit files are under `zig-out/q26-followup-screens/`, which the build
  does not keep, and rebuild from the capture). Every trial was schema-valid. Hello-world wrote 3 functional
  requirements in 8 of 10 trials in each arm; the other 2 wrote 2 as captured and 1 edited. **Claims named** (the
  claim IDs of each response's records): as captured, all 10 hello-world trials named claims 1, 2 and 3; edited, 8 did
  and 2 named only claim 2, one functional requirement for the display requirement, with the start and UTC claims
  unnamed. That is 2 of 10 against 0 of 10, which is within chance at this size (one-sided p about 0.24) and is not
  evidence of harm, but its direction is the guard's (lost source requirement), so the set must show it. Loan-renewal
  wrote one functional requirement and one business rule in all 10 trials of each arm, naming claims 1 and 4 in all 20.
  No trial wrote an edge case. Input tokens fell by the removed sentence
  (16023 to 16002, 16654 to 16633). A screen measures structure and decides nothing (SPEC01 §2 rule 4). The link
  request has no screen: no development run has a link call to replay.
- **Contract reviews.** The build and the revert each had one: no blocker. The revert's review found the kept links reword
  changed the link requests, which SPEC01 §2 rule 1 does not allow for an unkept change set, so it was reverted too, and
  asked that the ADR clauses state the rule once (ADR 0038 Decision 7) and that this record drop the reverted text.
  The scripted fixture refuses `scenario_defect` together with an omitted Given.
- **Checks.** Final tree, after the last code edit: `zig build lint`, `test-architecture` (266 tests), `test-integration`
  (150) and `zig build verify` (146 of 146 steps, 2451 of 2451 tests). T5 retaken on this tree equals Q26's (SPEC01 §5 T5).

## C22 remainder. The model request operations' tables derive from structs (22 November 2026)

Decided 22 November 2026 (user: "update documenation with recommendation for decisions 3 4, 5, 6"), built on "implement C22,
now" so that it shares the Q26 follow-up's build (SPEC01 §2 rule 1). **Defect class:** change amplification, with no
published-output effect. `model_request_operations.zig` kept a count (`8`), seven hand entry rows, a 17-entry `stage_types`
and 17 hand stage rows beside the fields they described, so their agreement was a runtime test.

- **Built.** `Selectable` holds the seven selectable operations in the old row order, and the entry count is its field
  count plus the kernel entry. `Stages` holds one context for each kernel stage, a field named by its `kernel.Stage` tag, so a
  stage without a context or a context without a stage does not compile. `stage_types` and the stage rows derive from it in
  stage order (`kernel.validProjection` requires that order), the entry rows derive from `Selectable` in field order with the
  kernel entry last, and `Assembly` is `{ selectable, stages, request_stages, entries }`. The contexts' initializers are
  still written by hand and the compiler checks them against the fields. Four stage fields took their tag names
  (`prepare` to `prepare_request`, `protocol_retry` to `build_protocol_retry`, `runaway_resend` to `build_runaway_resend`,
  `complete_request` to `close_request`); `model_provider_runtime.zig` and about 180 test references now read
  `stages.<name>`. One selectable operation costs an import alias, a field and its initializer; one stage costs its tag, a
  field and its initializer (before: four or five parallel places each).
- **Tests.** The guard in `test/harness/integration/tests.zig` is stricter than the combined check it replaces: each selectable
  context is registered exactly once in `entries`, bound to that field and absent from `request_stages`; each stage context
  exactly once in `request_stages`, bound to that field, its row's stage named like the field, and absent from `entries`; and the
  rows follow `std.enums.values(Stage)` in order. A new architecture test fixes what the compiler leaves to a person: the
  assembly holds its four members, and no context field returns beside the structs the tables derive from. The
  compile-time rejections (a missing or extra stage context, a field that is not an operation) have no runtime test, and
  a swap of two stage types whose stages share outcomes (`build_protocol_retry` and `build_runaway_resend`) is caught
  only by the behavioural tests, as the old hand rows were. The unrelated member of the class is `Operations`, whose
  table was derived by C22's first part.
- **Contract review.** No blocker and no major finding; the change is behaviour-identical (initializers, entry and
  stage order, row addresses). Two minor findings fixed: the first architecture test restated the compiler's checks and was
  cut to the shape pin, and two sentences of this record named the old path or an exactly-once check the new guard replaces.
- **Request freeze.** The projection of the integration scenarios is byte-identical to
  `evaluations/request-projection/q26-followup-after` (`diff -rq` empty, manifest included; integration 150 of 150), so
  the change shares the coming set's build.
- **Checks.** Final tree: `zig build lint`, `test-architecture` (266 tests), `test-integration` (150) and
  `zig build verify` (146 of 146 steps, 2452 of 2452 tests, one more than the Q26 follow-up's: the shape pin). The
  architecture test was cut after the projection was taken and moves no request byte.
- **One new record family** (the other half of C22's change-amplification trace, moved from SPEC01 §10.3 on 3 December 2026):
  three Zig files the compiler enforces and `Kind.isScopeSection`, now a method with an exhaustive switch; a test requires a
  `record_<kind>` definition and the `record_kind` member for every family but the entity. `packet-guidance.json` was already
  checked at decode. `records.prompt.md:9-13` names the families in prose, which no test can judge.
- **One new operation with one new key** (the traced cost before the change): about 8 production files. In
  `native_workflow_operations.zig` the fields are one struct (`Operations`) and the `entries` rows and their count are derived
  from it ("Refactors that leave request bytes unchanged"), so the operation costs an import alias, a field and its initializer
  there; the YAML, `DataKeys` and schemas are unchanged.

## Q26 follow-up set (22 November 2026)

User: "implement C22, now" (landed first, so the build carries it) and the set from the recommendation list. Three runs of
each development case, none retried, `2026-11-22T08-35-52Z` to `08-39-02Z`, build revision `29807c964f23…`, every report
`build.source.modified: true`, source `62d848af…` for all six, `claude-haiku-5-5` at low effort, skill `2b3fb8de…`. The
reference was re-scored first (below). All six published natively and every adjudication was accepted. The change:
`packet-guidance/v8` (the edge case's `given` entry apart from the criterion's), `links.prompt.md:2`, and C22's
remainder, which moves no request byte.

| Run | Case | Calls | Tokens | Aggregate | Content-basis defects (lost / weakened / unsupported / contradiction) |
| --- | --- | --- | --- | --- | --- |
| `08-35-52Z` | hello-world | 9 | 38,816 | 100% | 0 / 0 / 0 / 0 |
| `08-36-27Z` | loan-renewal | 12 | 66,924 | 89.29% | 0 / 1 / 2 / 0 |
| `08-37-14Z` | hello-world | 9 | 38,831 | 96.43% | 0 / 0 / 0 / 0 |
| `08-37-44Z` | loan-renewal | 11 | 64,700 | 92.86% | 0 / 0 / 3 / 0 |
| `08-38-26Z` | hello-world | 9 | 40,495 | 100% | 0 / 0 / 0 / 0 |
| `08-39-02Z` | loan-renewal | 11 | 64,502 | 89.29% | 0 / 1 / 3 / 0 |

Adjudications `adjudication-f3371a5b…`, `-b84c78b2…`, `-68131f9f…` (hello-world) and `-75c2ec6a…`, `-400978a9…`,
`-b2a2c983…` (loan-renewal). No protocol correction, re-send, runaway or normalization, and no feature-log or evidence
anomaly in any run.

- **Hello-world** (mean 98.81%; reference over Q26's nine runs 99.21%): no Given on 9 of 9 criteria, no edge case. The
  one deduction is run `08-37-14Z`'s doubled label (`**When** When the application is started.`, a minor
  `rendering_artefact`, `organization` 3). The records call named every requirement claim in all three runs; the screen's
  2 of 10 edited-arm trials that named one of three claims did not recur.
- **Loan-renewal** (mean 90.48%; reference 94.45% over Q26's nine runs, 94.05% and 92.86% over the two later sets):
  every criterion carries a Given (15 of 15), none repeats its When, **8 of 15 are generic preconditions** (all 8 are the
  content-basis unsupported additions; 24 of 75 in the 15 earlier runs on this evaluator), none dropped a Given its
  source states, and the one repair (`08-36-27Z`, AC-001's Then, a `foreign_exact` value) was helpful and touched no Given.
  **Weakened obligation: FR-001 reads "can renew" for "must be able to" in `08-36-27Z` and `08-39-02Z`**, filed as
  `weakened_obligation` (`eligibility` 3) as earlier evaluations ruled the same text; none of the 15 earlier loan-renewal
  runs on this evaluator weakened a requirement. Each run also has one `restatement` of AC-001's Then, as Q26's sets did.
- **No edge case** was written in any run, so the edge case's own `given` entry and its `GIVEN` line are still
  unexercised live. No Given-less loan-renewal criterion appeared either.
- **Why 16 calls became 11 to 12.** Not this change. Calls 1 to 4 (extraction, classification, summary, dispositions) are
  byte-identical to the earlier runs'; the signals call's request is byte-identical to `06-52-17Z`'s and `06-53-38Z`'s, and
  its answer grouped the five claims into two signals (`[1,4,5]` and `[2,3]`) in all three runs, where the earlier runs
  had four. The records and scenarios calls run once per group, so each fell from four to two (the whole saving, plus one
  correction send in `06-52-17Z`). **Signals screen** (22 November 2026, `zig-out/e2e-call/2026-11-22T09-01-32Z`): the
  as-captured request of `06-52-17Z` call 6 (`g8-validate-request-signals`, checked equal in content, schema, model and
  effort to `08-36-27Z` call 5), `claude-haiku-5-5`, low effort, 10 trials, all valid. Four signals (`[1,4]`, `[2]`,
  `[3]`, `[5]`, the earlier runs' answer) in 3 of 10 trials, three signals (`[1,4,5]`, `[2]`, `[3]`) in 5 and two
  (`[1,4,5]`, `[2,3]`, the set's answer) in 2. The engine did not change that request, so the grouping the model returns
  for it has shifted since the earlier runs: provider-side drift, confirmed at the call level. It means the loan-renewal runs do not share the reference's inputs below the signals
  call, so a difference in the records call's output (FR-001's wording, the Given counts) can't be attributed to this change
  from three runs. Claims offered and named: call 8 offered `[1,4,5]` and named all three (FR, BR, BR); call 9 offered
  `[2,3]` and named both in every run; no offered claim went unnamed, and no source requirement is lost.
- **Reference re-scored on `2b3fb8de…`** (`evaluations/e2e/<run>/`; each run's earlier `69c55877…` evaluation replaced).
  Q26's three sets, hello-world 100 / 100 / 100, 96.43 / 100 / 100, 100 / 100 / 96.43 (set 3 run 3 now carries three
  generic Givens as unsupported additions); loan-renewal 92.86 / 96.43 / 92.86, 96.43 / 96.43 / 92.86 and 96.43 / 96.43 /
  89.29, from means of 97.62, 98.81 and 97.62. Content-basis unsupported additions in Q26's loan-renewal runs 3, 5 and 5
  (13 of 45 criteria, generic Givens), none lost, weakened or contradicting. Only set 3's hello-world runs were applied as
  new adjudications (their saved original reports were passed to `adjudicate-spec`); the other fifteen re-scores were written as
  `adjudication-record.2b3fb8de-unapplied.json` beside the applied records, as the 9 November re-scores were (SPEC01 §2 rule
  12), because their run directories are gone. Origins and links were carried over from the `69c55877…` evaluations.

**Extension to eight per case** (22 November 2026; user: "apply recommendations", on the screen of the signals call, whose
drift it confirmed). Ten more runs on the same source (`62d848af…` in every report), `09-02-56Z` to `09-08-22Z`, all
published and adjudicated as passed, one protocol correction (`09-04-52Z`, an extraction answer with a sixth claim), no
re-send, runaway, normalization or evidence anomaly.

| Run | Case | Calls | Tokens | Aggregate | Content-basis (lost / weakened / unsupported / contradiction) | Note |
| --- | --- | --- | --- | --- | --- | --- |
| `09-02-56Z` | hello-world | 9 | 40,044 | 96.43% | 0 / 0 / 0 / 0 | three filler Givens, one `placeholder` |
| `09-03-33Z` | loan-renewal | 14 | 86,646 | 89.29% | 0 / 0 / 2 / 0 | groups `[1,4]`, `[2,3]`, `[5]`; one helpful repair |
| `09-04-25Z` | hello-world | 9 | 38,290 | 89.29% | 0 / 0 / 1 / 0 | records call named only claim 2 |
| `09-04-52Z` | loan-renewal | 12 | 68,200 | 92.86% | 0 / 1 / 2 / 0 | `[1,4,5]`, `[2,3]`; FR-001 "can renew" |
| `09-05-33Z` | hello-world | 9 | 38,936 | 96.43% | 0 / 0 / 0 / 0 | one `restatement` |
| `09-06-04Z` | loan-renewal | 13 | 83,339 | 89.29% | 0 / 0 / 1 / 0 | `[1,4,5]`, `[2]`, `[3]` |
| `09-06-47Z` | hello-world | 9 | 38,438 | 85.71% | 0 / 0 / 1 / 0 | records call named only claim 2 |
| `09-07-14Z` | loan-renewal | 11 | 64,798 | 89.29% | 0 / 1 / 3 / 0 | `[1,4,5]`, `[2,3]`; FR-001 "can renew" |
| `09-07-54Z` | hello-world | 9 | 39,785 | 100% | 0 / 0 / 0 / 0 | |
| `09-08-22Z` | loan-renewal | 13 | 84,074 | 92.86% | 0 / 0 / 2 / 0 | `[1,4]`, `[2,3]`, `[5]` |

Adjudications `adjudication-d80af42a…`, `-460d16e1…`, `-88142cb9…`, `-21d33ffa…`, `-d9c5d4bf…` (hello-world) and
`-b3508dcd…`, `-730f845e…`, `-9a482ed4…`, `-a1272e8c…`, `-302129b6…` (loan-renewal).

- **All eight runs per case.** Published 8 of 8 and accepted 8 of 8 in each case. Hello-world: 100, 96.43, 100, 96.43,
  89.29, 96.43, 85.71, 100, mean 95.54% (15 reference runs on this evaluator, 99.29%). Loan-renewal: 89.29, 92.86, 89.29,
  89.29, 92.86, 89.29, 89.29, 92.86, mean 90.63% (94.05%). Content-basis over the 16 runs: lost 0, weakened 4,
  unsupported addition 20 (2 hello-world, 18 loan-renewal), contradiction 0.
- **Hello-world's records call naming one claim.** `09-04-25Z` and `09-06-47Z` wrote one functional requirement, for the
  greeting, and none for startup or UTC; both requirements survive verbatim in the engine-composed story, so the
  evaluator filed no `lost_source_requirement` (ADR 0047 counts a story quote; the run scored `ambiguity` and
  `organization` instead). `09-06-47Z` publishes bytes identical to a 21 November run on a build before Q26's, so the
  failure existed under the old text. Counting the screen, 4 of 18 trials or runs with this change name one claim, against
  0 of 25 without it (the screen's captured arm and the 15 earlier runs), one-sided p about 0.025. The live runs are on
  the drifted model, so they are not a like-for-like control; the screen's two arms are concurrent, and 2 of 10 against
  0 of 10 is within chance by itself.
- **Loan-renewal's FR-001.** "can renew" for "must be able to" in 4 of 8 runs (`08-36-27Z`, `08-39-02Z`, `09-04-52Z`,
  `09-07-14Z`), none in the 15 earlier runs, every one of them with claim 1 in the three-claim group `[1,4,5]` (4 of the 6
  runs with that group; 0 of the 2 with `[1,4]`). The signals request is byte-identical in every run, and the screen of it
  gave 4, 3 and 2 groups in 3, 5 and 2 of 10 trials, so the three-claim group is the drift's, and the earlier build never
  produced it. Whether the wording follows the group or this change is not separable from these runs.
- **Generic Givens** in loan-renewal: 16 of 40 criteria in the 8 runs (8 of 15, 8 of 25), against 24 of 75 before; the 18
  unsupported additions are those 16 and two "followed by" additions in a user-visible outcome. Filler Givens in 1 of 8
  hello-world runs, as Q26's second set had 1 of 3 (the same text, so not new). No criterion
  dropped a Given its source states, no repair touched a Given, and no edge case was written in any of the 16 runs.
- **Cost:** hello-world 38.3k to 40.0k tokens; loan-renewal 64.8k to 86.6k, 11 to 14 calls, against 105k and 16 before
  (the grouping).
- **Concurrent screen** (22 November 2026, user: "action recommendation"; `claude-haiku-5-5`, low effort, 20 trials per
  arm, the four reports `zig-out/e2e-call/2026-11-22T09-24-57Z`, `09-25-37Z`, `09-26-20Z` and `09-27-06Z`): the records call of
  each case as captured (the v8 text) and with the omission sentence put back (the v7 text, built from the capture with
  one occurrence changed; edit files `zig-out/q26-followup-screens/<case>.v7.edit.json`), minutes apart on the same model.
  Hello-world (`09-06-47Z` call 8): claims 1, 2 and 3 named in 15 of 20 as captured and only claim 2 in 5; with the
  sentence, all three in 20 of 20 (Fisher one-sided p about 0.024). Loan-renewal (`09-07-14Z` call 8, claims `[1,4,5]`): the
  functional requirement for claim 1 reads "can renew" in 16 of 20 as captured (and "must be able to" in 4), and with the
  sentence "must be able to" in 15 of the 16 completed and "can renew" in 1; the sentence arm also had 4 of 20 answers
  rejected as `protocol_invalid` (`string_length`, 0 of 20 as captured), which the engine answers with a correction send.
  Both cases move the same way, so removing the sentence from the edge case's text changed what the records call writes.
- **Reverted** (user: "action recommendation"). The keyed-apart guidance (`packet-guidance/v8`) is reverted to the shared
  `given` entry (`packet-guidance/v7`), restoring the omission sentence in the edge case's records-request text, and the
  links reword with it (SPEC01 §2 rule 1: an unkept change set is reverted in full). Kept: the scripted
  `link-without-given` scenario, a test that moves no request byte, and C22's remainder, which is separate. ADR 0016 and
  ADR 0038 are restored to the shared-entry wording, ADR 0038's Decision 7 bullet stating the rule once; F0005,
  `12-model-boundary.md` and PLAN01 say v7 again. Request bytes: the projection of the reverted tree
  (`evaluations/request-projection/q26-reverted-after`) equals `q26-after` on all 1833 files, plus the scenario's 23 calls.
  `q26-followup-after` stays as the evidence of the build the 16 runs and the first screens used.

## Test-track closures (22 November 2026)

Offline; the request projection retaken on the final tree is byte-identical to `q26-after`. User: "implement" on C28's unproven path, C41, C42, C45, C47, C31 and T3.

- **C28.** A real SIGINT raised on a scripted call (`std.posix.raise(.INT)`, `ScriptedWire.interrupt_on_call`) ends the
  harness's `invoke.run` as `.cancelled` / `.workflow_cancelled` with `publication_check == .not_run`, nothing published,
  one `run.cancelled` row and the SIGINT disposition restored, on hello-world (call 1) and loan-renewal (call 3).
  `Interrupt.resetForTest()` (`pub`, still behind `builtin.is_test`) clears the never-reset `requested` flag before and
  after each raise, so later runs in the binary are unaffected. Tests run serially and the scripted transport bypasses the
  HTTP adapter's timer. Not proven: a kernel-delivered Ctrl-C to an arbitrary thread, `Io.Threaded` sleeps retried on EINTR
  under the real adapter, the CLI exit code.
- **C41.** The driver's merge gates are a `merge_routes` table; `isMerge` accepts only a member of it (compile time),
  and `unboundMerge` returns the first (operation, owner) pair the compiled graph does not bind. The `gates_bound` block
  fails the scenario with `GatedRouteNotInGraph`. The check runs at scenario 0 of the existing group: the shipped graph
  binds all four owners, dropping each owner's merge step returns exactly that owner, and renaming every `merge-repair`
  step returns the first.
- **C42.** The hello-world-only production-composition test became both development cases, and two more run through
  `root.Runtime` and `invoke.run` with only the transport scripted: `.repair` alone ends `.ok` with a unit repair and a
  prepared publication, and `.repair` with `.failed_repair` and `.repeated_provenance_fault` (matrix scenario 6) ends
  `.failed` / `.workflow_failed` with `terminal_rejection.kind == .retry_limit`, an `atomic_repair` of a specification unit
  as its last attempt, nothing published and one `run.failed` row. Loan-renewal fits the 125000-token budget with no
  builder change.
- **C45.** `Driver.allowance` reads a request's compiled step from its own identity. The summary, global and disposition
  sequences derive their calls, ordinals and exhaustion counts from it through a plan (`Calls`, `expand`, `expectShape`,
  `checkSequence`), and run again on a definition whose three faulted requests have retry limit 3, so four attempts
  (shipped: limit 2, three attempts); the raised group asserts the driver saw an allowance of 4, so a patch the compiler
  never took fails it. Property tests cover allowances 2 to 4; the rejected case is a shape expanded for another
  allowance, which fails.
- **C47.** `architecture_test.zig` reads every `.zig` file under `src/`, `test/` and `build/` and the root's, takes as
  roots every `.zig` path `build.zig` spells, and fails when a `*_test.zig`, `*_tests.zig` or `tests.zig` is reached by
  none (`unreachableTestFiles`, `buildRoots`). Fixtures: a transitive chain and a non-test helper pass; an orphan, a
  directory `tests.zig`, files a comment or a string merely names, and a second root that imports the orphan. The tree
  has no orphan. The `record-authoring`, `signal-grouping`, `summary-coverage` and `entity-applicability` calibration
  directories (no reader, parent runs gone) were deleted (user: "Delete all four").
- **C31.** Both ledger owners already had allocation-failure sweeps; only the record was stale.
- **T3.** `provider_compatibility_tests.zig` `.prefix_normalized`: the contract's first malformed opening in front of a
  schema-valid candidate is assessed `compatible` with the normalization reported, over both development domains.
  `specification_generation_test.zig` `Fixture.initSources` and a test: a record citing two source files shows each file
  in corpus order, round-trips through the markdown, and a citation of a file outside the corpus is an invalid
  specification. A record must name a group's claims in the group's order, so no reversed-order case exists.

## Refactors that leave request bytes unchanged (22 November 2026)

User: "implement" on C25, C31, C22, C37, Q2b and B7. Each item took a request projection before its first edit and
after its change; all equal `evaluations/request-projection/q26-after`, as does the projection of the final tree
(`diff -rq` empty, integration 144/144). B7 is the exception in kind, not in bytes: a validation addition the user
authorized.

- **C31 ledger owner.** `ledger_owner.zig` is `LedgerOwner(Owner, Payload, reference_exhausted)`: begin, seal, retain
  and release for one chain of owners, each instantiation naming its own exhaustion error. The five builders in
  `model_request_identity.zig` and `model_attempt_accounting.zig` use it; `retainOwner` and `deinitOwner` stay one-line
  delegations. Allocation order, cleanup order (arena, then storage) and retain-last are those of the five blocks it
  replaces, and both allocation-failure sweeps are unchanged. Tests in the module: a chain frees every owner and gives
  the root back once, an exhausted count is refused with the chain's own error and leaks nothing, two instantiations
  report their own errors, and an allocation-failure sweep.
- **C37.** `workflow_retry.Limit` gains `allowance()` (limit + 1, as u64) and `standing(executions)` (exhausted when
  executions reach the allowance). The retry scope (`countAttempt`, `Exhaustion.init`, `Exhaustion.unchanged`), the
  runner, the compiled allowance (null on `usize` overflow, as before) and the attempt accounting
  (`standing(completed_retries +| 1)`, so a saturated count stays exhausted) call it; the kernel's 2x(1 + limit)
  predicate under ADR 0039 takes only its +1 from it. The four sites enforced one rule. A table covers limits 0, 1, 2,
  64, 128 and `maxInt(u32)` against executions around each; accounting has limit-1, widest-limit and saturated cases.
  The fixtures' `Driver.allowance` stays an independent oracle.
- **C25.** `source_omission_authority.zig` holds the repair-authority derivation; `source_omission_repair.zig` holds
  `Authorization`, `Replacement` and `Repair`. `source_omission.zig` imports none of the two repair modules or
  `specification_support.zig`. `architecture_test.zig` pins the direct-import rank of six modules (accepted: lower-ranked
  or unlisted imports and mentions in comments or strings; rejected: a lower rank importing a higher, same-rank
  siblings, an A-B-A pair) and says it does not claim transitive acyclicity.
- **C31 `select`.** One `select` over `Kind` (statement, signal, conflict) and `Part` (selection, text, record) in
  `reference_reconciliation_repair.zig`. A table test (written against the old `select` first) covers nine parts at two
  indices per kind, the three insertion points and 24 rejections.
- **Q2b.** `Collection` is `sequence`, `unique_subset` (`none`, `coverage` or `agree`) or `exact_members` (native or
  stated count, `distinct`); `IntegerChoice` holds only it, `narrowChoice` takes it whole, and the rule-less calls pass
  `bare()`. The pairings the runtime used to reject are not expressible; seven test rows that tested exactly those were
  deleted, every remaining rejection (target, path, `items`, `allowed`, value checks) keeps its rejected test, and the
  wire schema (from `createSchema` over the `Node` tree) is untouched.
- **B7.** Readback re-quotes each stored extraction claim from its stored citations with the Unicode normalizer and
  rejects one that no longer quotes them (`Requote` in `reference_extraction_text.zig`, built on the `Layout.quote` that
  admission uses; called from `reference_snapshot.validateRecords`; preserved tokens skipped). The `Normalizer` port is
  threaded through `specification_state` and `incomplete_specification` and bound by the composition root to the four
  actions that read a state back. `specification-state/v28` is unchanged (user: "Authorize, no version advance"; the
  `foreign_exact` readback rule is the precedent), so an earlier build's state whose claim text predates the current
  quote rules stops reading back with `InvalidSpecificationState`. ADR 0036's Persistence bullet and a clause of
  24-workflow-state.md say so. A stored claim whose cited lines span two top-level list items is rejected too, by the
  `spansItems` rule admission's `quotes` uses (ADR 0038). Tests: accepted a decomposed (non-NFC) source line, a
  two-item list split, fenced code, a `scope_guard` claim, a claim of two runs joined by an ellipsis line and a run
  across a blank line; rejected claims swapped, text cut by a byte, a shifted citation, an extra node and one claim
  over two list items. With the check off the swap test fails. The stored-title and edge-case link readbacks are the
  unchanged members of the class. A stored citation was already bound to its claim's chunk and to the source's bytes:
  `reference_support.snapshot`, which `validateRecords` runs, builds the claim items through
  `reference_claim_items.build`, which validates each stored citation with `source_citations.validate` (source, block,
  span, quoted bytes) and re-checks a preserved token against a fresh extraction. A contract review's finding that
  readback did not bind them was wrong; a test now pins it: a citation retargeted to another source or block, or given
  other quoted bytes, with its span untouched, is rejected, and the test fails when that builder skips the source or
  block binding or a model claim's quoted bytes. No second call to the validator was added, since it would duplicate
  the admission policy; ADR 0036's Persistence bullet and 24-workflow-state.md now say readback validates each stored
  citation, as decided (`specification-state/v28` unchanged).
- **C22.** `Operations` is the struct of the 108 operation fields, declared in the old row order; `Assembly` is
  `{ ops, model_requests, entries, registry }` with `entries` derived by `shapeOf`, `register` and `registered` (an
  `Action` registers as a step, a shell contract as a variant, any other `contract` directly, a type with neither does
  not compile). The 108 hand rows and the literal count are gone, and `ParseInvocation` declares `kind` and
  `outcomes`, which `entry` reads like its other declarations. The 118 registered ids come out in the same order. The
  three architecture pins that named hand rows are typed checks over `Operations` (the four generic repair shells, none of
  the owner repair types, the four scenario-generation types once each), and the guard in
  `test/harness/integration/tests.zig` is smaller (its check of `model_request.Assembly` is the one "C22 remainder" describes).

## C42 and C45. The matrix runs through `Runtime` only, and its typed limits derive from the compiled step (22 November 2026)

User: "implement C42 and C45" (decided 22 November 2026). The request projection of the final tree is byte-identical to
`q26-after`, checked after each stage (integration 146/146).

- **C45.** The scenarios-step exhaustion computes `allowed = driver.allowance(<last accounted op>.id.model_request_id)`
  and asserts `limit.value == allowed - 1` and `completed_executions`, `scenario_calls` and `fault_calls == allowed`; the
  `foreign_content_always` repair exhaustion and the repeated-scenario exhaustion derive their attempts, limit and executions
  the same way. The disposition sequence's `3 + allowed` was replaced by ledger structure (every operation before the last
  `allowed` has attempt 1; the last `allowed` are one request with attempts 1..`allowed`) because the three fixed calls do not
  follow from the limit: the step traces show extract content 1, extract classifications 1 and reconcile summary 1 at both
  the shipped and the raised limit, and the old comment about content's two attempts was false. The `raised_retry_limit`
  group gained the two scenarios-write exhaustion scenarios through a fourth text patch (without it the group failed) and
  asserts the independent literal `allowed == 4`. The fixtures' expected value is always the compiled step's declared
  limit, never the exhaustion it checks.
- **C42.** The five hand copies of `Runtime.init`'s wiring in `test/integration/workflow_tests.zig` are gone:
  `inspectToolchainRun` with its six tests, the two-root feature preflight test, the feature inspection test, the main
  matrix (166 runs in nine tests) and its reboot, and the registry-extension test. Each uses `composition.Runtime.init`
  and `runtime.invocation(...)`, and overrides only public fields: `native.ops.prepare_reference_evidence.action.identities`
  (the counted IDs), `invocation.provider_bootstrap` (the test provider's services) with `invocation.provider_runtime = null`,
  `runner.provider_clock`, `native.model_requests.stages.prepare_authorization.action` and `invoke_model.action`, `Runtime.control`
  and the null credential snapshots. The registry-extension test installs its operations through `Runtime.initWith(..,
  BeforeStartup)`, a declaration behind `if (!builtin.is_test) @compileError`; `init` runs the private `assemble` and
  `startup` in sequence and `initWith` runs the hook between them, so production holds no hook parameter or branch. An
  architecture pin requires the matrix file to name `composition.Runtime` and never `native_workflow_operations` or the
  bind calls, and `runtimeSeamViolation` pins the guard, two callers of each phase, one hook call and no optional hook
  (rejected fixtures for each; a code mention of the assembly module is rejected, a comment or string is not). The
  matrix does not use `invoke.run`, which
  the user decided not to build: its frozen projection embeds the fake provider's identity, so a real provider contract
  would change every byte, and the driver's faults live in fake-provider hooks. No Bedrock slot runs through the production
  composition, and the matrix still overrides the provider bootstrap.
- **Contract review.** No blocker. Fixed: the disposition check keeps the three earlier requests as their own literal
  (they do not follow from the limit, and an engine change that adds or drops one now fails there), the dispositions rows
  of the raised group assert `allowed == 4`, the reboot sets the same provider clock as the first run, an unused import
  went, and the seam pin got its rejected fixtures. Noted, not changed: the driver finalizes through its own finalizer and
  not `runner.finish`, and production builds the provider bootstrap without `control`, so a cancellation boundary count
  excludes it (both pre-date this change).

## C41. A failed check in a scripted step hook fails its scenario (22 November 2026)

User: "implement C41" (decided 22 November 2026). The request projection is byte-identical to `q26-after` (integration
147/147).

All 98 `catch unreachable` and the 3 `std.debug.panic` sites in `spec_generation_driver.zig` are gone. In `beforeInvoke`, a
`void` hook, each became `catch |err| return self.hookFailed(err)`, and `hookFailed` keeps the first failure for `run` to
return. `step` returns an applied outcome, so two helpers record a failure and keep the engine going: `failed(err, result)`
returns the step's own result unchanged, and `failedBefore(err, id)` records the failure and still runs the real step for a
check made before it. A panic's printed message is kept as a `std.debug.print` followed by `failed`. `authorityInputs` now
returns an error union. Every converted check keeps its condition and its place; no scripted answer, order or count changed.
`else => unreachable` in one exhaustive switch, `.?` and `std.debug.assert` stay, since they are not a swallowed error.
An architecture pin requires the driver to contain no `unreachable`, `@panic(` or `std.debug.panic(` in code (it failed on
the unconverted driver first; rejected fixtures for `catch unreachable`, `orelse unreachable`, `else => unreachable`,
`@panic(` and `std.debug.panic(`; a comment mention is accepted, a string mention is not). The last `else => unreachable`
in `beforeInvoke` became `hookFailed(error.UnscriptedRequestOwner)`. A test shows `hookFailed` keeps the first failure
and `failed` returns `.ok`, `.invalid` or `.more` unchanged. Left alone in `test/integration/workflow_tests.zig`: five
`catch unreachable` that are not step hooks (the matrix provider-bootstrap binding, a matrix-body `readCurrent`, a
compile-time shortcode parse and two allocations in a probe-test helper).
A contract review found that nothing exercised `run`'s return of the recorded failure, so three end-to-end cases of
`SpecificationCases` run the single brief scenario with a fault injected into a hook: a step trace on a
`FailingAllocator` (`run` returns `OutOfMemory`), a pre-seeded foreign `brief_references` pointer (`run` returns
`TestUnexpectedResult`), and both (`run` returns the first, `OutOfMemory`). Deleting the return from `run` fails exactly
these, and making first-failure-wins last-failure-wins fails the third. It also found that `afterInvoke` freed the arena
a later call's provider could still read when its hook returned early; `afterInvoke` now clears the plan's content with
the arena, with a test. Not covered, and not claimed: the `.?` unwraps and `std.debug.assert` in the driver still
abort, and the `Recorder` in `request_projection.zig` still `std.debug.panic`s on a sink failure; neither is a driver
step-hook error. A single `try`-based conversion point for the 140-odd identical `hookFailed` lines was declined: it
rewrites every hook site, and the spelling pin guards the pattern.

## E3 feature logging, E6 prior-run crash finalization and E7 Stage 1 (22 November 2026)

User: "preflight and implement" on E6, E3's feature logging and E7 with C8 and C49. The preflight stopped on missing
decisions; the user approved them (E3: all four; E6: all five; E7: Stage 1 only; then `blocked` through the profile
widening). The request projection of the final tree is byte-identical to `q26-after` (integration 146/146), no report,
step-event, debug or state version moved, and no log event or `FailureCode` was added.

- **E3.** Feature logging is five ADR 0032 routines in `src/application/` (`feature_log_persist_routine`,
  `_prepare_`, `_close_`, `_retention_`, `_failure_`), each with a closed `Step` enum, one `run`, acquire, work and release
  in one straight line, and one port per step; their pure steps are `domain/feature_log_stop.zig` (the stop mappings and the
  two release merges), `feature_log_decisions.zig`, `feature_log_rows.zig`, `feature_log_stream.zig` and
  `feature_log_format.zig` `emergencyLine`. `feature_log_runtime_lifecycle.zig` is the only caller; `feature_log_runner.zig`
  holds only the typed state and ports. Deleted: the 26 `src/actions/log/*`, the orchestrator, both coordinators, the
  three `feature_log_*child_bindings.zig`, both runners, `feature_log_actions.zig` and the 20 logging `DataKey`s (they
  appear in no JSON, YAML, report or projection). Routines poll no `NodeRuntime`: cancellation reaches them only as the
  sink's `Cancelled`, so finalization after a cancelled run still closes the streams (ADR 0032 says so). Persist, prepare
  and close let a release failure outrank the earlier stop; retention keeps the prune stop. A golden test pins the exact
  bytes of four segments and the console mirror (rows, rotation in each stream, mirror, close) on the unconverted and the
  converted code, and an emergency-site table pins the writer and reporter sites (the lifecycle, composition's
  `Assembly.fail`, `log_service.zig` and `model_exchange_capture.zig`). T4's logging pins are contract-shape rules (walks
  over non-test `src` for stabilization and for adapter and filesystem authority in `src/application`, an allowlist of
  the four surviving `*_child_bindings.zig`, the routine-caller table); the pins that named deleted files went with them.
  **Evidence:** offline; ADR 0032 makes live evidence unnecessary and the user approved recording that, as for startup
  (`zig build smoke` covers packaged activation).
- **E6.** A sixth routine, `feature_log_prior_finalization_routine` (steps `read_clock`, `acquire`, `check_open`,
  `recover_tail`, `serialize_trailer`, `close_stream`, `verify_closed`, `release`), finalizes one tail per call, and
  composition loops over the tails `Discovery` now returns, after `logs.activate` and before retention and `run.started`
  (§14.10 is rewritten to this order). It recovers the tail to its last complete row and appends one trailer stamped with
  the finalization time, through the sibling adapter `feature_log_historical_tail.zig` (lock, read, recover, close and
  release only; the retention adapter keeps its lock, prune and release pin) and a `TailInspector` port for the two
  under-lock checks. A headerless torn segment is neither finalized, deleted nor blocking, so its run stays whole, and any
  prior open tail is treated as crashed (concurrent same-feature runs are unsupported, ADR 0026). A lock timeout blocks.
  A crashed headered run now prunes after the retention window. The renamed layout tests changed only what pinned
  keep-whole for a headered open tail. Tests: fake-port routine tests, real-filesystem layout tests (both streams, partial
  row, partial trailer, rotated tail, a different policy, a second activation writing nothing, blocking shapes that leave
  bytes unchanged, cancellation at every lock, truncate, trailer and flush call with a retry that closes once).
  ADR 0026, ADR 0032, §14.10, §26.5, 13-02, 13-09 and F0002 are amended. It reduces no published-output defect class: it
  bounds log growth after a crash.
- **E7 Stage 1.** `domain/clarification_form_rejection.zig` holds a closed `Reason` (14 members: `form_missing`,
  `form_without_record`, `form_structure`, `engine_text_changed`, `requested_status_invalid`, `answer_text_invalid`,
  `cancel_reason_missing`, `option_unknown`, `option_duplicate`, `selection_count`, `audit_changed`, `saved_form_changed`,
  `answer_changed`, `status_contradicts_record`), each typing one existing failure site of the form validation, and a
  `FormRejections` list (up to 297 forms). `PrepareInputs` declares `{ok, blocked, failed}` and returns `blocked` with an
  `InvalidClarificationInput` diagnostic when forms are rejected; registry-level failures still end `failed`. `.blocked`
  was added to `core.feature-input-read@1`'s allowed terminals (the user's decision) with `blocked: end.blocked` edges in
  the Spec workflow and the two fixtures. The CLI prints one `S01: reason` line per form; no report member carries them.
  No validation rule was added or removed, and the unsubmitted-draft exemption is unchanged. A harness test on the
  production composition (both development cases) shows a closed form of no record ends `blocked` with zero model calls,
  nothing published and the form byte-unchanged. ADR 0025, §17.4 and 13-02 say the reasons and the outcome are built.
  Stages 2 and later are open (SPEC01 §5 E7); C8 and C49 are untouched.
- **Contract review.** No blocker; nine findings fixed. After a rotation that landed, the persist routine's cached segment
  stayed the old one when the following append stopped, so the close failed its size check; the slot now follows the
  rotation (a test failed first with the old ordinal; cancellation still drops the slot; the deleted runner's behaviour
  could not be read, and only this failure path changed). The flush policy has per-trigger accepted and rejected cases
  and the persist routine asserts the flush it appends. The prior-finalization inspection refuses a tail torn before its
  header row is complete before any write (the truncate path in `feature_log_recovery.zig` cut it to its heading and
  then failed), and the layout test covers an empty file, a heading alone and a heading with a partial header row.
  `audit_changed` and `status_contradicts_record` have rejected cases. Two integration tests that passed on the terminal
  ceiling assert their own rejection step and rule (with the capability check disabled exactly those two fail). Every
  routine has step-level tests and `feature_log_stop.zig` and `feature_log_rows.zig` have their own. Composition's
  `Assembly.fail` is named as the failure routine's second caller, and the routine-import exemption for composition is
  narrowed to `feature_logging_runtime.zig`. ADR 0026 states that a crashed tail that cannot be written blocks every later
  run and that discovery reads each prior segment twice per activation. Stale prose about the deleted orchestrator and
  actions is fixed.

## Two sets on the batch of 22 November 2026, and the keep

**Kept** 22 November 2026: the test-track closures, the refactors that leave request bytes unchanged, E3's feature
logging, E6, E7 Stage 1, C41, C42 and C45 (recorded on the user's instruction, "preflight and implement", on the
recommendation to record the sets and the keep). The projections of those items equal `q26-after` (above); neither set's
tree was projected itself, so the sets test for harm and claim no benefit, since published output is not expected to
change. **Implementation complete:** yes. **Mechanical checks:** the last full `zig build verify` was 146 of 146 steps
and 2449 of 2449 tests. **Brittleness:** reduced structurally (the startup, provider, logging and crash-finalization
routines, the matrix through `Runtime`, typed form rejections); no live run measures it. **Scope:** no run reaches
E7's `blocked` outcome or prior-run finalization, so only offline tests cover them; three runs per case per set.

| Set | Runs | Build (modified) | Source | Hello-world | Loan-renewal |
| --- | --- | --- | --- | --- | --- |
| A | `2026-11-22T03-56-29Z` to `04-01-56Z` | `b8f50364…` | `e539e10f…` | 100, 100, 96.43 | 96.43, 96.43, 89.29 |
| B | `2026-11-22T06-36-44Z` to `06-54-55Z` | `4415163b…` | `deffe138…` | 100, 100, 100 | 92.86, 92.86, 92.86 |

All 12 runs published natively and were adjudicated as passed (skill `2b3fb8de…`, `claude-haiku-5-5`, none retried).
Content-basis lost source requirement, weakened obligation and contradiction were 0 in every run. Set B's adjudications are
`adjudication-3174ad9e…`, `-ed7b0b1a…`, `-c8b696dd…` (hello-world) and `-a716e966…`, `-a86175cc…`, `-4d682e35…`
(loan-renewal); set A's are under `evaluations/e2e/<run>/`.

- **Unsupported addition:** hello-world 0 in both sets. Loan-renewal 1, 2 and 2 in set A and 2, 1 and 3 in set B, each a
  generic-precondition Given ("…with an existing due date", "and its due date is known"), so 5 and 6 of 15 criteria and
  every unsupported addition of either set; each also counts once as a link-basis defect. They cap loan-renewal's
  source-grounding at 3 in every loan-renewal run.
- **Given continuity:** hello-world omitted the Given on 9 of 9 criteria in each set, with no filler; loan-renewal kept
  one on 15 of 15 in each set. One Given repeated its When in each set (A `04-01-56Z` AC-004, B `06-52-17Z` AC-004),
  and none dropped a Given its source states. No run wrote an edge case.
- **Other classes** (organization or clarity only): set A hello-world `restatement` 1 (`04-01-08Z`), loan-renewal
  `restatement` 1 and `ambiguity` 1 (`04-01-56Z`); set B `ambiguity` 1 (`06-52-17Z`) and `restatement` 3 (`06-53-38Z` 1,
  `06-54-55Z` 2).
- **Set B repairs:** two, both graded helpful. `06-53-38Z` replaced AC-002's Then, which carried a foreign
  `Renewal refused.`; `06-54-55Z` replaced AC-001's Then, removing a foreign `Loan renewed!` and keeping the extension.
  Neither touched a Given. One protocol correction (`06-52-17Z`: a duplicate `validation` claim rejected by the schema
  agreement check); re-sends, runaways and normalizations 0. The feature log and evidence showed no anomaly.
- **A claim labelled `design`:** `06-54-55Z`'s story omits "A loan may be renewed only once." because extraction call 1
  labelled that claim `design`; runs `06-52-17Z` and `06-53-38Z` labelled it `business`. FR-003 and AC-004 state the
  limit, so no defect was filed (read as a lost requirement the run would score 89.29%). It is the first scored run to
  show the class at SPEC01 §3 ("A behaviour claim extraction labels non-business"), and that item's reopening condition,
  a content-basis defect traced to it, is not met.
- **Comparison:** both sets were scored on `2b3fb8de…`; Q26's three sets stay on `69c55877…` until the reference is
  re-scored (SPEC01 §2 rule 5), so a difference between them is orientation only.

## E7 stage 4. Authenticated acceptance, the registry and the valid cancel (23 November 2026)

User: "implement stage 4", on the decisions recorded in SPEC01 §5 E7 (22 and 23 November 2026; stage 3 was folded into
this stage). A valid closed form or `cancel` is authenticated, recorded as a response with its evidence, and published
with the run; a `defer` is ignored. Nothing consumes an accepted answer before stage 6, so no published-output defect
class moves: the change is correct recovery plumbing, which no live run has measured.

- **Chain.** The Spec workflow runs `logging`, `actor-evidence`, `authenticate`, then `extract`. `prepare-actor-evidence`
  (stage action, `filesystem_read`: capture, parse, validate the registry against the clarification state) feeds a loop of
  `plan`, `check`, `authenticate-actor`, `advance` over the forms that await an account, one runner-issued lease each,
  then `accept-clarification-responses` (stage action, `none`: bind each form to its captured bytes, record the evidence in
  one registry revision, build the responses, check the join) and `check-clarification-cancellation`. `authenticate-actor`
  is the only action with the new `actor_authentication` side effect and the `actor-authentication` capability, which the
  registry, the graph validator and the runner require together. The runner owns the lease (`actor_authentication_lease`):
  issued before the step, consumed by the port before it reads the account, finalized on every path by a `defer`;
  `authentication_unconsumed` and `authentication_lease_unavailable` are the new authority reasons (06-pipeline-nodes.md).
  The account is `getpwuid_r(getuid())` through `std.c` on Linux, macOS and the BSDs, else `UnsupportedPlatform`; libc was
  already linked (`build.zig:42`, `:51`). The registry is `actor-evidence-registry/v1` at `state/actor-evidence.json`, written
  before the clarification state, with exact-prior preconditions. `clarification-state/v3` requires each response to join
  its entry; `specification-state/v29`, `spec-e2e-case/v4` (fifth artifact) and `spec-e2e-report/v26`.
- **Cancel.** `TerminalOutcome` gained `cancelled`. `check-clarification-cancellation` (`.preserve` on `clarification_inputs`)
  and `prepare-cancelled-clarification-output` (`.preserve` to `prepared_workflow_output`) carry the observation to the
  publisher, so `permitsPublication` admits it and the run ends `cancelled` before any model call, having published the
  forms, the registry and the clarification state and no `spec.md`, reference context or workflow state. The publisher's
  outcomes gained `cancelled`, which forced a `cancelled` edge up every call chain that reaches a publisher (YAML only).
  The runner accepts a `cancelled` finalizer answer only for a cancelled prepared output, and a cancelled log stop no longer
  leaves a cancelled output publishable (`feature_log_stop.keepsOutcome`).
- **Deviations from the record.** `specification-state/v29` adds no member: the recorded "adds the registry revision to the
  clarification binding" was an inference marked to confirm, and the binding already changes with the responses. The cancel
  decision is its own pure check action, not an outcome of the accept stage, because ADR 0031 fixes a stage action's
  association to `independent` and routes no outcome. `actor_observation` is `captured` retention: with the default
  `current`, the second pass's `advance` found the progress dependent on the invalidated first observation and ended in
  `iteration_contract` (a two-form scenario exposed it; a one-form scenario had hidden it). A deferred form no longer ends
  `blocked` (`clarification_refresh.zig`); a cancel not accepted before refresh still does.
- **Records.** ADR 0025 (status, flow, contract, persistence, tests), 0009, 0041 (reservation moves to v30), design.md
  invariant 31, contracts 13-02, 13-05 (the chain is seven operations; the per-step actions are internal), 14, 16, 17, 24,
  25, 28, F0005, F0100, e2e.md and acceptance.md, PLAN01's artifact counts and versions. SPEC01 E7 keeps stages 5 to 8.
  The retained v25 run directories are unreadable by this build's measures tool (SPEC01 §1, "Retained runs").
- **Evidence.** The request projection of the final tree is identical to `q26-reverted-after` (`diff -rq`, integration
  156/156 under `SDDE_REQUEST_PROJECTION`), so rule 10 holds for this stage. `zig build verify` was 146 of 146 steps and
  2494 of 2494 tests; the scenarios run through the production composition with a fake account (the host's name may be
  outside the token syntax): accept and rerun, a cancel beside an answered form (two passes, two leases), four typed account
  failures that end `failed` with nothing published, a run that fails after acceptance and publishes nothing followed by a
  run that accepts again, and the registry writer's preconditions and order. Rule 10's one live run per case ran in the set
  of 23 November 2026 (user: "perform 3 live run and evaluation per test case"): hello-world and loan-renewal, three each,
  all published and accepted, `evaluations/e2e/2026-11-23T02-49-26Z…` to `02-59-26Z…`.
- **Contract review.** No blocker; one major (the registry's writer had no negative tests: four cases added at the adapter
  and `validateShape`, plus a foreign change after the run's own write) and ten minor, fixed: a cancelled log close no longer
  lets a cancelled output publish; the architecture pins that proved less than they said (a tautology, a file list), now a
  walk of every layer for the lease table; the two host-dependent scenarios (they skipped) now inject the account through
  `invoke.Options.authenticator`; a failure test for each accept step and an allocation-failure sweep for both stages;
  `max_leases` reads `max_forms`; the evidence's UTC check is the feature log's; the adapter's `run_id` is cleared on
  `deinit`. Not changed: `State.permitsPublication(.cancelled)` and `validateShape` do not tie `cancelled` to a file set, as
  for `needs_user` (parity); the lease's `table` and `slot` stay public fields. Not verified: the account lookup under glibc
  NSS, static builds and containers with no passwd entry; a Linux cross-compile stops earlier on `std.c.fstat` in
  `file_access.zig` and `file_identity.zig`, files this change did not touch.
- **Reported separately.** Implementation complete: yes. Mechanical checks passed: yes. Semantic benefit: not demonstrated
  (no consumer before stage 6). Brittleness reduced: the account and the evidence are typed and tested, not measured live.
  Scope: the development cases have no responses, so no run reaches the chain's accept or cancel path; offline scenarios
  alone cover them.

## E7 stage 5 precondition: the signals drift screen (23 November 2026)

User: "action the preconditions for stage 5", on SPEC01 §1's decision of 23 November 2026. The retained runs the record
named (`06-52-17Z`, the follow-up set) carry `spec-e2e-case/v3`, which this build rejects (`e2e-call` ended
`InvalidE2ECase`, nothing sent). The screen replayed call 5 (`g8-validate-request-signals`) of loan-renewal run
`2026-11-23T02-52-01Z`, whose `request.json` is byte-identical to `06-52-17Z` call 6 (`diff -q`) and whose captured
model and effort are the same (`claude-haiku-5-5`, low): `zig-out/e2e-call/2026-11-23T06-18-45Z-cb4d08d588019738ab661fddd0ba4abb`,
10 trials, one invocation, no retry, all valid. Four signals (`[1,4]`, `[2]`, `[3]`, `[5]`) in 2 trials (3, 8), three
(`[1,4,5]`, `[2]`, `[3]`) in 5 (1, 2, 4, 7, 9), two (`[1,4,5]`, `[2,3]`) in 3 (5, 6, 10). The 22 November screen
gave 3, 5 and 2. The grouping is not deterministic for this request, and the two screens do not show a shift between
them (10 trials each). Protocol checks only; the semantic quality of the signals was not assessed.

## E7 stage 5. Source-derived clarification subjects (23 November 2026; kept 24 November 2026)

User: "action the preconditions for stage 5", then "approved A, B, D and implement stage 5" on the preflight's decisions A
(the selector), B (what changes with it) and D (the amendments). C, the measure of stage 5's set, and the recommendations the
review raised were approved the next request ("update documents with recommendations"): stage 5's set is a rule 6 hygiene
set, the authority builder will consolidate needs of one subject (SPEC01 stage 5b, unbuilt), and the selector stays until
stage 7's case. The defect class is an invariant breach (design.md §3.3 item 31: a rerun minted another record for the
same gap), not a published-output class: the development cases raise no clarification, so no run has shown it.

- **Change.** `Subject` gains `sources`, the canonical source text a need is about (`SourceSpan`: a source's normalized
  relative path and its exact lines, or the whole source), and the state is `clarification-state/v4` (a v3 state is rejected
  without a reader). `clarification_subject.zig` derives it from the engine's citations for both producers: a records need
  names the lines cited by its bound signal's claims, an authority gap on a signal, a conflict or a token names the lines its
  claims cite, and one on a source names the whole source. The authority requirement names its kind without the contract
  version, and the unit its kind without an ordinal. `record` and `decision` units, which no Spec workflow produces, keep
  their ordinal. The first form also removed the model's `record_kind` (`Need.record_kind`, the `unit_kind` check on a
  clarification and the schema's `record_clarification` definition) so that a clarification was a reason and a question; **that
  part was reverted the same day** after the screen below, and the model still names the family, which the engine validates and
  never reads for identity. ADR 0025 (the clarification subject, Decisions 5 and 6), 17-specify.md, F0100 and 13-05 say so,
  and 24-workflow-state.md says the subject is the selector.
- **Deviation from the approved recommendation** (accepted 23 November 2026, user: "update documents with recommendations").
  `specification-state` is not advanced to v30. The recommendation said "a version advance only, as stage 4 did", but
  `specification_state.zig:20` binds the clarification state by ordinal and revision only, so its contract does not change.
  ADR 0041's reservation of v30 stays.
- **Limits accepted** (ADR 0025, "Limits this accepts"; both found by the contract review, neither shown by a run). The
  subject is the lines, so two needs of one stage whose cited lines coincide (two signals over one line; this entry's first
  example, a sentence and a token, was wrong, since their requirement kinds differ) are one subject: the refresh rejects them with `InvalidClarificationInput`, which
  `clarification_refresh_workflow.zig:60` does not map to `blocked`, so the run ends `failed` on every rerun of those sources.
  Ordinals used to keep them apart. `required_authority_test.zig` pins the coincidence. And a subject is stable only while the
  claims, citations and signal grouping are, which come from the model: the drift screen's three groupings of one request
  show a rerun can name another subject and orphan a protected answer. SPEC01 E7 records the decisions: consolidate the
  collision (stage 5b), keep the selector until stage 7's case.
- **Evidence.** Before the revert, the request projection differed from `q26-reverted-after` in 211 of 1857 requests, each
  only in the records call's response schema (`record_kind` removed from the clarification variant, `required` 4 to 3; two
  also carry it in a rendered guidance block), stated before landing; after it, none differ. `zig build verify` before the
  revert was 146 of 146 steps and 2502 of 2502 tests (2339 in the repository suite, which holds the 273 architecture pins, 156
  in integration and 7 in smaller steps), lint clean (the final run is in "Evidence after the revert" below). New tests: the canonical selector (accepted and
  rejected shapes), its total order, a state at the depth bound that round-trips, a rerun that reuses the ID whatever
  wording and reference state it draws, the pure merge, a records clarification's subject, and the authority subject for a
  signal, a conflict, a token, a source, the feature and a decision.
- **Contract review.** No blocker; two major findings and five minor. Major: the first draft of ADR 0025, 17-specify and F0100
  claimed the subject came "from the sources and nothing else" and was stable "whatever the model drew", though its lines
  depend on model-proposed citations and a model grouping of signals (reworded, and the limit recorded above); and the
  collision ends the run `failed` rather than `blocked` and covers more than a sentence and its token (recorded above;
  decided afterwards: consolidate, stage 5b). Minor, fixed: `merged` validated its own input only by the final check, so a malformed range inside a
  covering one was absorbed (it now refuses an item with a zero or inverted line, tested); `max_subject_spans` and its outcome
  were in no ADR (named in ADR 0025); the records test proved only that some lines were named (it now pins the path and the
  line, and the rejected citations, source and empty set); `merged` had no allocation-failure sweep (added); no `refresh` test
  separated two needs by unit alone (added); `subjectFor` read the unit in two switches (one now); 24-workflow-state.md listed
  v4 among the causes of `specification-state` v29, ADR 0025 said "all four" of five decisions and called the state version
  advance unqualified, and design.md still indexed ADR 0025 as not implemented (all corrected); the ADR's limits now name the
  line shift on a source edit and the §14 citation names §14.14 and §24.3. Not changed: `record` and `decision` units keep
  their ordinal, as approved (B), though no Spec workflow produces them.
- **Live set** (23 November 2026, user: "perform 3 live runs per test case"; `evaluations/e2e/2026-11-23T07-32-15Z…` to
  `07-47-56Z…`; one build, revision `5fdfe883…` modified, source `19167d3a…`). Hello-world and loan-renewal, three each:
  6 of 6 published and accepted, 100, 89.29 and 100% and 92.86, 85.71 and 92.86%, no critical failure. Content-basis accuracy
  defects: lost source requirement 0, weakened obligation 1 (loan-renewal FR-001 "can renew"), unsupported addition 4 (generic
  Givens: one in hello-world, three in loan-renewal), contradiction 1 (loan-renewal FR-003, whose trigger excludes its own
  refusal condition). Hello-world's third run named one of its three claims in its records, filed as a minor `ambiguity`
  under the story-quoted ruling; a stricter reading files two `lost_source_requirement` and the run `critical_failed`. The
  four repairs were all graded helpful, and one protocol correction (an extraction retry) occurred. Signals drawn:
  hello-world one signal in all three runs; loan-renewal `[1,4,5]` and `[2,3]`, then `[1,4]`, `[2]`, `[3]` and `[5]`, then
  `[1,4,5]`, `[2]` and `[3]`, so three groupings in three runs. Calls: hello-world 9 each (38,129 to 40,391 tokens),
  loan-renewal 12, 17 and 15 (66,931 to 105,896). Against the §2 rule 6 guards the set shows no lost source requirement under
  that ruling and a publication rate of 6 of 6, and nothing here attributes a difference from the earlier set to stage 5
  (one set each, on different builds, with the signals drifting). **Kept** 24 November 2026 (user: "keep stage 5").
- **Reported separately.** Implementation complete: yes. Mechanical checks passed: yes. Semantic benefit: not demonstrated
  (nothing consumes an accepted answer before stage 6, and the development cases raise no clarification). Brittleness
  reduced: the model-picked record family, the per-run ordinals and the contract version leave the key, and the subject is
  typed, canonical and tested; its stability against a model's regrouping is not achieved, and no subject was measured live.
  Scope: both producers; the live set above is a hygiene set under SPEC01 §1 and E7.

## E7 stage 5 screen: the records call with and without `record_kind` (23 November 2026)

User: "approved", on the replay of SPEC01 §1. Per case, 10 replays of one records call in each of two arms, the arms started
seconds apart (`08-13-06Z`/`08-13-07Z`, `08-14-56Z`/`08-14-59Z`), `claude-haiku-5-5` at low effort, 40 provider calls, no retry.
Requests: hello-world, call 8 of `2026-11-23T02-49-26Z` (all three claims in one signal); loan-renewal, call 8 of
`2026-11-23T02-59-26Z` (the group of claims 1, 4 and 5). The captured arm sends the request as captured (the schema before stage
5); the changed arm sends it with `--edit` (`zig-out/q26-followup-screens/stage5-<case>.edit.json`), whose schema equals the stage 5
build's. The requests actually sent differ only in `record_kind`, in the output schema and its copy in the system text; messages,
model and limits are equal (first trial of each pair, by text diff). Reports: `zig-out/e2e-call/2026-11-23T08-13-06Z-eb64…` and
`08-13-07Z-dae6…` (hello-world, captured and changed), `08-14-56Z-2281…` and `08-14-59Z-14a3…` (loan-renewal).

- **Hello-world.** Captured: 1 of 10 trials named only the greeting claim (T09); one more (T05) named all three claims in one
  record that states no startup requirement. Changed: 5 of 10 named only the greeting claim (T01, T04, T07, T09, T10).
- **Loan-renewal.** Captured: 9 valid trials with no weakened, missing or contradicting record, and one `protocol_invalid`
  trial (schema-invalid, and it named no claim 4). Changed: 10 valid trials, one with "can renew" for "must be able to" (T03).
  Sentences joined without a separator ("renewed.Renewal") appeared in 4 of 10 captured trials and in none of the changed ones; the
  rule's classes do not include it.
- **Test.** The rule's one-sided exact test, pooled, with p ≤ 0.10 for "clearly worse": p = 0.053 (6 of 20 changed, 1 of 19 captured)
  when the invalid trial is a failed trial left out of the defect counts, and p = 0.118 (6 of 20, 2 of 20) when it is a defect.
  Hello-world alone gives p = 0.070 and loan-renewal alone p = 0.76. How to count the invalid trial was not fixed before the results,
  so the pooled result straddles the threshold. No mechanism by which the removal changes ordinary records answers is shown in
  the code; if the effect is real, constrained decoding over the changed schema is the speculative route.
- **Outcome.** Inconclusive by the rule's threshold, with the direction against the removal in hello-world. **Decided** 23
  November 2026 (user: "no, running more will not change", then "action"): the removal is reverted, with no further batch. The
  schema, `Need.record_kind` and the `unit_kind` check are restored; the engine validates the family and never reads it for the
  subject; ADR 0025 records the exception (Decision 6). The request projection is byte-identical to `q26-reverted-after` again
  (1857 files compared, none differing, manifest present), so the model sees what it saw before stage 5, and the subject work
  (the selector, `clarification-state/v4`, the authority producer) is kept. Stage 5b does not depend on it.
- **Evidence after the revert.** `zig build verify` was 146 of 146 steps and 2502 of 2502 tests (2339 in the repository suite,
  which holds the 273 architecture pins, 156 in integration and 7 in smaller steps), lint clean. The tests restored: the schema test (a clarification may name each family the
  records step authors, never the entity, and no other step's clarification names one), the wire cases, and the two
  `record_kind` sites of the generation tests. The stage 5 records test now also proves that every family names the same
  subject, that the entity and a family on another unit are refused, and that a records clarification with no family is neither
  admitted nor built.

## E7 stage 5b: one need for one subject (23 November 2026)

User: "implement stage 5b" (decided 23 November 2026, "update documents with recommendations"). Offline; no model request
changes.

- **Defect class.** Gaps of one stage whose cited lines coincide have one subject (stage 5; ADR 0025 "Limits this accepts"),
  and the refresh rejects two needs of one stage and subject with `InvalidClarificationInput`
  (`clarification_refresh.zig:94`), which no workflow maps to `blocked`, so the run ended `failed` on every rerun of those
  sources. No retained run showed it; stage 5's tests found it, from two signals over one line.
- **Change.** The authority builder (`required_authority_clarifications.zig`) first builds one `Part` per gap, with the logic it
  had, then `consolidate` makes one need for each stage and subject (`c.sameSubject`), in the order each is first named. The
  need asks each distinct question and gives each distinct reason (exact bytes, the ledger's order, joined by a line feed),
  binds the union of the authorities and cites the union of the evidence. A part that names only sources beside a part that
  cites expands to the citations of those sources, since `prepare` uses citations when any are given and sources
  otherwise; a lone part reduces to the old need. A merged question or reason over `c.max_text_bytes`, authorities over a
  record's bound (`c.max_record_authorities`, which replaces the literal 64 of the state validation) and one canonical record
  at two revisions (`Authority.sameRecord`, extracted from the state validation and the ledger's authority check, which now
  share it) fail `InvalidRequiredAuthority` for every group size; nothing is truncated or dropped. That ends the run
  `blocked`, the builder's existing mapping (`clarification_refresh_workflow.zig:116`), not `failed`. The refresh keeps its
  own check. The records builder is unchanged: it names one need per generation unit, so it cannot collide.
- **Tests.** `required_authority_test.zig`: the real same-line signals fixture (three gaps, two needs; the pair's question and
  reason carry both, the other source's carries its own, one bound authority, two open forms, and a rerun with the evidence
  reordered and reworded keeps both IDs); a pure test over a conflict subject with two spans (another stage and another lines
  stay their own needs; distinct questions, reasons and authorities merge once; the same canonical record at another
  revision, a merged question, a merged reason and authorities over a record's each fail, where each part alone passes); and a
  test that a part naming only a source keeps its quotation beside a citing part. `clarification_inputs_test.zig`:
  `sameRecord` and the record's authority bounds, accepted and rejected.
- **Records.** ADR 0025 (second limit), 14-orchestration.md, 13-05 and §12.7 (its next sentence, that shared citations across
  subjects resolve nothing, stands), SPEC01 (engine track, E7 paragraph).
- **Evidence.** On the final code tree: lint clean; `test-architecture` 273 of 273; `test-required-authority` 353 of 353;
  `test-clarification-inputs` 154 of 154; `test-specification-generation` 487 of 487; `zig build verify` 146 of 146 steps and
  2506 of 2506 tests (the 2502 of the stage 5 revert and the four new tests). The request projection of the tree
  (`SDDE_REQUEST_PROJECTION`, integration 156 of 156) is identical to `q26-reverted-after` (`diff -rq`), so rule 10 holds.
- **Contract review.** No blocker; one major and seven minor. Major: ADR 0025 said an overflow ends the run `failed`, but
  `InvalidRequiredAuthority` maps to `blocked` (reworded; the class is a merged text beyond the bound, which a rerun does
  not clear). Minor, fixed: the ADR's example of a signal and a token sharing a subject (they cannot, their requirement kinds
  differ), and its claim that stage 6 binds the answer to the gaps (now stage 6's open decision); a stale line citation in
  SPEC01; the same-record predicate duplicated in the ledger's authority check (now `Authority.sameRecord`, one owner); a
  branch that applied another rule to a lone part (removed: one rule for every group size, and a seed's authorities are
  already unique, `required_authority.zig:197`); a test named for unit kinds it did not vary (renamed) with no merged-reason
  overflow case (added); `consolidate` doing the grouping and the merge (the merge is now `merged`) and no arena note (added).
- **Not shown.** No live run was made; the development cases raise no clarification, so stage 5b has no effect on a published
  specification. A merged form asks several questions and takes one answer; what that answer decides for each gap is stage
  6's open decision (ADR 0025). A merged text beyond the form's bound ends the run `blocked` on every rerun of those sources,
  which no run has shown: a review detail may be 2000 bytes, so two or three long details over one subject reach it (likely).

## E7 stage 6a: the answer to a conflict (24 November 2026)

User: "implement stage 6", then, after the preflight and a recommendation I corrected twice, "approved A, implement it".
Offline; no model request changes.

- **Defect class.** An accepted answer had no consumer: the form of a conflict took free text, nothing read it, and a rerun
  raised the same need again and ended `blocked` with `ProtectedClarification`, so a conflict could never be closed.
- **Decision history.** The first recommendation (D1 to D6, approved with "continue") had records cite response IDs and
  generation receive the answer. Reading the code showed that a claim is usable only if its disposition is `retained`, that
  contradictory bullets are `conflicting` and sit in no signal, and that records are authored per signal, so an answer needed
  a claim made usable. The second recommendation (D7) made the chosen claim eligible while the others stayed `conflicting`
  and records cite the response; it was withdrawn when the persisted reference snapshot proved unable to hold it:
  `reference_snapshot.zig` `validateRecords` checks dispositions, signals and conflicts against the reconciliation rules, and
  `specification_state.zig` binds the clarification state by ordinal and revision only, so a readback cannot know the
  answers. Option A, approved, applies the answer to the reconciliation. It amends approved D4 (no `Authority` variant, no
  deterministic evidence, no review-loop change), D7, and D2 (no response ID on a record), and drops "response ID cited"
  from stage 7's adjudication.
- **Change.**
  - `clarification_resolution.zig`: the option of each claim of a conflict (a key naming the cited lines, labelled with the
    quotation), the claim a key selects, and the choices of the resolved Specify conflict forms.
  - The authority need builder gives a conflict's gap a select-one form; two conflicts of one subject offer their options
    once each, and a mixture of answer kinds, a relabelled key or more than `max_options` fails.
  - `answered_reconciliation.zig` and `apply-clarification-answers` (a step between `validate` and `check-references`,
    writing `answered_reference_reconciliation_records`, which the completeness check now reads): the chosen claim is
    retained with a signal of its own, the others are superseded by it, the conflict is dropped and the later ones are
    renumbered. The chain is rebuilt in its owner (`RecordAssignments.rebuilt`). A conflict with a preserved-token claim,
    claims of two kinds, or a claim in another conflict is not answered.
  - The runner: `Origin.replaced` and one generalization of the replacement self-input rule, because
    `accept-clarification-responses` replaces two keys in one step and the new `clarification_inputs` recorded the old
    `actor_evidence_registry` as a stale input. A step's prior revision of another key it replaced is exempt only while that
    key still holds what the step wrote. The authentication progress, iteration bookkeeping, is now `execution_control`.
- **Tests.** `clarification_resolution_test.zig`, `answered_reconciliation_test.zig` (the result passes the completeness
  check, the disposition graph, `contentIssue`, `signalCoverage` and `conflictCoverage`; the conflict seed is gone; an answer
  that cannot be applied, and a conflict that shares a claim, leave the conflict; every allocation failure),
  `required_authority_test.zig` (a conflict's need and the merge rules, accepted and rejected) and `pipeline_data_test.zig`
  (a step replacing two keys, and a later change to one making the other stale). Three pins changed deliberately: the
  completeness action's `requires` (`architecture_test.zig`) and the two frozen dependents lists
  (`repair_operations_test.zig`), which now name the new key.
- **Records.** ADR 0025 ("The answer to a conflict", Decision 7, status, limits), 13-03, 13-05, 14-orchestration, 12-model-boundary
  (the self-input bullet), F0005, SPEC01 (stage 6a, stage 7's answer is an option key).
- **Contract review.** One blocker, three major, six minor. Blocker, fixed: `apply` wrote the proposal copy by claim ordinal,
  but the proposal lists the model's dispositions in its own order with the preserved tokens after them, so a token below a
  conflicting claim, or an out-of-order proposal, made the completeness check fail and the run `failed` (it is now found by
  claim; tested with the proposal reversed). Major, fixed: a choice was matched by key only, so a text edited in place under
  the same lines would have been applied to text the user never saw (the stored label must now equal the claim's current
  quotation); and the snapshot's readback validation was claimed, not run (the test now builds the snapshot of the answered
  reconciliation and validates it). Major, decided 24 November 2026 (user: "update documentation with the above 3
  recommendations"; ADR 0025 Decision 8): a conflict whose options cannot be built (two claims citing the same lines, a path
  character a key cannot hold, a key over 128 bytes) now ends `blocked` where it used to pause for a text answer, which is
  accepted; the runner change stands; and the offline scenario that joins run 1, run 2, the gate, generation and publication
  is built (below). Minor, fixed: a key two claims carry selects none; the literal 32 in `selected_options`; the label
  fallback (a claim with no quotation is not an option); the arena requirement in `apply`'s comment; stale SPEC01 lines;
  the superseded "Resolved responses" bullet, deleted; F0100's operation table. Tests added: the three-claim conflict, two
  conflicts with one answered (the other renumbered and still conflicting), the reversed proposal, a stale label.
- **Evidence.** Lint clean; `zig build verify` 146 of 146 steps and 2518 of 2518 tests (the 2506 of stage 5b and twelve new
  tests); the request projection of the final tree (`SDDE_REQUEST_PROJECTION`, integration 156 of 156) is identical to
  `q26-reverted-after`, so rule 10 holds.
- **Scenario.** `test/harness/integration/tests.zig` "a conflict's form is answered by option key, the next run applies the
  choice and publishes, and a rerun reuses it" runs the production composition with a fake account and the scripted
  transport (new option `conflict` in `spec_generation_responses.zig`: a conflict between the first two business claims, the
  source review raising it and no other requirement). Two source files give two claims, since the scripted extraction answers
  one claim per chunk. Run 1 ends `needs_user` with one form offering both claims; the user's key goes into the closed form;
  run 2 authenticates once, applies the choice and publishes, and the specification holds the chosen claim and not the
  superseded one; run 3 reads the published state back and reuses the response with no second observation and no new registry
  entry. It passes through the runner change without a lineage rejection, which the unit test alone did not show.
- **Not shown.** No live run was made. The scenario scripts the model, so it does not show how a model extracts, reconciles
  or reviews a real contradiction, or whether the form's reviewer question suits a selection. A preserved-token claim never
  reaches `apply` in the tests (such a conflict is not answered). The development cases raise no clarification, so none of this changes a published
  specification.
- **Limits.** An answer applies to a conflict only (every other answer stays protected and unused, so a re-raised need
  still ends `blocked`); a conflict with a token claim, a claim in two conflicts or mixed claim kinds is not answered; a
  user who accepts none of the options can only cancel; and no record cites the response.

## E7 stage 7: the harness two-leg flow (24 November 2026)

User: "implement" the offline scenario and stage 7, then "action with recommendations" on stage 7's D1 to D5 (SPEC01 E7, ADR 0025
Decision 8). Offline; no live run was made.

- **Defect class.** The harness could run a case once. A case that pauses on a form could not be answered and continued, so
  the first run that joins the form, the answer, the gate and publication would have been a billed, unanswered one.
- **Change.** `spec-e2e-case/v5` adds a closed `answers` (empty, or exactly one option key for a case that expects
  `clarification_then_publication`); `spec-e2e-report/v27` adds `continued_from` and the status `answer_unavailable`. The CLI
  runs a launch as legs (`cli.zig` `leg`): leg 1 is an ordinary run that expects `clarification`; `answer.zig` `prepare` reads
  its retained project (never writing it) and, only for the one open select-one form that offers the key, renders the closed
  form with the key in its answer region; leg 2 starts from a copy of leg 1's project with that form written over the form
  (`continueProject`), expects `publication`, and names leg 1. Anything else ends the launch with leg 1's report
  (`answer_unavailable` plus a diagnostic code, or the ordinary unexpected outcome). Acceptance changed only to say that a
  leg's report never carries the combined outcome and that `answer_unavailable` fails.
- **The case.** `test/e2e/wf-003-loan-renewal-conflict/`: the loan-renewal stories with the limit bullets "only once" (line 8)
  and "up to twice" (line 9) contradicting each other and the refusal bullet reworded to name neither limit; the answer
  `stories.md.8`; a rubric with a `conflict-resolution` criterion (chosen bullet kept, the other and any invented resolution
  absent, minimum 3) beside the loan-renewal criteria. It is neither a reserved qualification feature nor a tuning target. Its
  grading-qualification members point at the loan-renewal calibration files, since no panel exists for the derivative.
- **The answer is the user's input.** The case's `answers` member is written by the launcher, and running leg 2 is the act of
  accepting it. ADR 0025 makes an answer authority, not a project standard, so AGENTS.md's rule on case principle files
  ("Testing expectations") is untouched. No answer is matched to a form by its wording, and a clarification-expected case that
  raises no form, or more than one, is reported as an unmet criterion with no retry or rewording (design/harness/e2e.md:328-329).
- **Tests.** Closed-case rows (the v4 case rejected; an answer on a case that answers none, a missing `answers`, a combined case
  with none, two, an empty or a malformed key rejected; one accepted), a test that parses the new case and checks its answer
  against its stories, the acceptance cases for each leg, and the conflict scenario now writing the answer through
  `answer.zig` with its rejected cases (a key the form does not offer, a project with no state, no open form after the form is
  resolved, a project entry that is neither a file nor a directory) and its copy, which keeps every entry's permissions (the
  engine reads feature log history only while it is owner-only).
- **Measures of a second leg.** A second leg's copied project holds both engine runs' feature logs, which `e2e-measures`
  rightly treats as ambiguous. A report that names `continued_from` now measures only the engine run the leg added, by dropping
  the owners the named first-leg directory holds, which is the measured run's sibling wherever the pair sits (the review caught
  a first version that looked beside the root); a missing first leg is unreadable, a name that is a path is an invalid report, and a run with two engine runs and no
  `continued_from` stays ambiguous. Tests: the accepted second leg, an orphan and an unnamed run.
- **Records.** e2e.md ("Case and publication contract", the one-project line, the formats), acceptance.md (the outcome, the
  versions), ADR 0025 Decisions 8 and 9, the live-e2e skill (steps 2, 5 and 9; its name example is `hello-world`, since
  `loan-renewal` now matches two cases), SPEC01 E7. The evaluate-e2e skill is unchanged, so its hash and the comparability of its
  evaluations stand: leg 1 is `awaiting_clarification`, which the skill already leaves ungraded, and the answer is counted as
  source in the rubric.
- **Evidence.** Lint and `test-architecture` clean; `zig build verify` 146 of 146 steps and 2521 of 2521 tests, and integration
  158 of 158; `build-e2e-harness` and the harness smoke pass. The request projection of `test-integration` is identical to
  `evaluations/request-projection/q26-reverted-after`.
- **Open.** The approval hook matches a case name by substring, so `/live-e2e loan-renewal` now fails closed as ambiguous; name
  the case path or `loan-renewal-conflict`. The hook is policy and was not changed. A second leg re-captures the case and rubric
  without cross-checking them against the first leg's.
- **Not shown.** No live run, so nothing shows whether a model extracts the two bullets as two claims that each cite their own
  line (the key `stories.md.8` needs the claim of line 8 to cite exactly that line), raises one form for the conflict, or
  carries the answer through to a publication that keeps "only once". Any other result is reported as an unmet criterion.

## Q26 sets two, three and six, and the presence rule (built 30 November 2026)

Moved from SPEC01 §4 Q26 on 3 December 2026. The keep or revert decision on the 30 November build, the unsettled cause of the
retained repeats and the other open parts stay in SPEC01. The first set is in "Q26" above, and the two sets after the follow-up
are in "Two sets on the batch of 22 November 2026, and the keep".

- **Second set** (22 November 2026, build source `7880686f…`, 3 runs per case, all six published and passed, 98.81% for each
  case, on the same request bytes as the first). Hello-world run 1 filled all 3 Givens with "No starting situation is stated in
  the sources." (one minor `placeholder`, the same `prompt_conflict` reading, 96.43%) while runs 2 and 3 omitted every Given.
  Loan-renewal kept a Given on 15 of 15 criteria, 1 repeating its When and 5 generic preconditions (counted apart).
- **Third set** (22 November 2026, build source `4f3793a0…`, the same request bytes; all six published and passed, hello-world
  100%, loan-renewal 97.62%). Hello-world omitted the Given on 6 of 9 criteria with no filler and gave the other 3 a generic
  precondition. Loan-renewal omitted one Given (the first in 45 loan-renewal criteria), repeated a When once and gave 5 of 15 a
  generic precondition, dropped none its source states, and repaired none (its two repairs replaced a Then).
- **Counts.** Across the first three sets, 5 events (4 Givens repeating their When, 1 placeholder Given) in 72 criteria. With the
  two later sets (builds `b8f50364…` and `4415163b…`, neither projected itself: 2 Givens repeating their When and no placeholder
  in 48 criteria, hello-world omitting every Given, 18 of 18, and loan-renewal keeping one on 30 of 30), 7 events (6 Givens
  repeating their When, 1 placeholder Given) in 120 criteria, below the evidence floor.
- **Sixth set** (29 November 2026, build source `47a3d4e2…`, 3 runs per case, all nine published and passed). Hello-world run 1
  filled all 3 Givens with the placeholder (minor `placeholder`, the same `prompt_conflict` reading) and runs 2 and 3 omitted
  every Given.
- **Presence rule** (user: "implement above suggestion", 30 November 2026; contract:
  [text-field-composition.md](../design/contracts/text-field-composition.md) "Presence follows the selected schema"). The rule is
  built from the selected schema's declaration of the property, so the criterion's `given`, which the scenarios schema leaves
  optional, reads "Where you write this field, write nonblank prose…", and every required field's rule is byte-identical
  (`evaluations/request-projection/field-presence-before` against `-after`: 199 of 1853 request files differ, every difference
  the `scenarios[].given` rule; no records request and no edge case's `given`).
- **Set run** (`2026-11-29T22-54-00Z` to `23-02-42Z`, build source `d243758f…` for all nine launches, 3 per case; the conflict
  case is two legs): 8 published and passed, hello-world 96.43%, 92.86%, 96.43%, loan-renewal 92.86%, 96.43%, 92.86%, conflict
  100% and 96.88%. The third conflict launch ended `workflow_invalid` at `repair-source` after 8 calls (`InvalidRequiredAuthority`,
  a source review that returned `inconclusive` for a false conflict group) and made no second leg. It stopped before any
  scenarios request, and only scenarios requests differ from the earlier build.
- **Placeholder Given:** 0 of 9 hello-world criteria (3 of 9 in the sixth set). **Generic Givens:** hello-world run 4 omitted every
  Given and runs 1 and 7 gave all 3 criteria one ("…installed and available to be started", "…available to be started"; 6 of 9, 3
  of 9 in the third set, 0 of 9 in the sixth); the call-9 request is byte-identical across the three runs, so they are one
  request's draws. Loan-renewal and conflict: a Given on 25 of 25 criteria, 7 with a due-date precondition ("existing due date",
  "current due date is known") on the extension and refusal requirements (a reading of the published specifications, not
  adjudicated). The evaluators filed 9 content-basis `unsupported_addition` in the 8 published runs (6 hello-world, 3 loan) and
  reported different filings for the same or near-identical Given between loan-renewal runs 2, 5 and 8 and between conflict runs 6
  and 9.
- **Guards:** no lost source requirement, no weakened obligation filed (one borderline "can renew" in run 2 AC-001's Then, not
  filed), no Given the source states dropped. **Benefit not demonstrated:** the placeholder did not recur in 3 runs where the
  sixth set had it once (below the evidence floor), hello-world wrote more generic Givens than the sixth set from one
  byte-identical request, which drew 3, 0 and 3 Givens, and loan-renewal is unchanged, as expected because the rule never
  addressed generic preconditions.

## Decisions that changed nothing (15 November 2026)

User: "update the best options recommendations", then "yes". Each took the recommended option, from a
read-only check of the code and the accepted ADRs.

- **C5, the three stops stay:** `claims: []` with nothing preserved ends `failed`
  (`validate_reference_claims.zig:28`, ADR 0036:123); a repeated ID in `claim_ids` or `signal_ids` ends
  `invalid` at parse (ADR 0038:136-137); an edge case with no candidate criterion ends `blocked` (ADR
  0038:311-322), judged again on b4's set. Each is a coherent contract no retained run has shown, and a
  correction would be an extra retry for a model contradiction (AGENTS.md).
- **C7:** a non-Markdown file in the reference directory keeps failing ingestion (design.md invariant
  11: skipping can silently lose a requirement); the specs root and feature directory the engine
  creates are owner-only on purpose (ADR 0018:65 names only log directories).
- **C18:** `e2e-measures` stays v2 and owns none of the C9–C17 counts: no count is a target, guard or
  watch item, so none can change a keep decision (SPEC01 §2 rules 5-7). Reopen if C10's call is kept.
- **Link checks** (ADR 0023) stay removed; reopen only if b4's adjudicated set shows semantic link
  defects. The 26 October source review caught 1 of 28 defects, and a reliable finding drives no
  repair unless ADR 0023:51-53 is also amended.

Later that day, user: "update with recommendation", after a read-only check:

- **The request cap stays 128 with b4,** which adds one request assignment for each group with a slot.
  All 24 retained real runs have one records group; a generated run holds 9 assignments (10 with b4), the
  one review-heavy run (`2026-11-14T06-58-13Z-7dea…`) 20, the largest scripted scenario 32 (33 with b4).
  Without source review about 60 groups fit (120 before b4); with it and ten exact values about 30 (45
  before), since review subjects drive large counts: that run's 12 were about 6, one for each group and
  conflict group and two for each exact value. The ceiling `steps × (1 + 128 × S)` was 27.7 million and is
  about 30 to 32 million with b4; widening only `maximum_request_assignments` to 256 would add about 4
  million, so the number is policy, not arithmetic. A run that reaches it is a reported finding (named
  `request_assignment_population`), not a number to adjust; the b4 set reports each
  run's count from `report.json` `retry_settings`.
- **The no-value test deletions are intended** (user, in a unit-test review session: "yes delete the
  high-confidence items"): three startup assertions in `workflow_tests.zig` and the unit test in
  `toolchain_service.zig` compared a getter with itself or repeated a compile-time field check, and
  `architecture_test.zig:2410` keeps the same `!@hasField(BootstrapServices, "toolchain")` pin. Nothing is
  restored; the service was deleted 20 November 2026 (above).

## R-A1. Engine-owned release is not adopted

**Not adopted 14 November 2026** (user: "recommendation accepted"; ADR 0030 decision 4a records it): release stays
an explicit YAML step. Engine-owned release needs compiler-derived lifetimes, which are path-sensitive across
loops and joins; it would amend ADRs 0005, 0012, 0030 and 0033 and invariants 25 and 28; and it has no
published-output benefit. About 54 lines of release steps remain in the Spec YAML (E4 rewrote the repair routes
that hold ten of the release sites).
