# SPEC02 — Open Spec work

The fix record for open work and user decisions not yet recorded in an ADR ([convention](README.md)). It succeeds SPEC01 and
keeps SPEC01's section numbers, so a citation of "SPEC01 §N" resolves to §N here (§8). Each phase needs the user's approval before
its changes, and every live run needs its own approval. **Decision** marks a question only the user settles; a recommendation is
not a decision. Decisions marked 15 November 2026 took their recommended best option (user: "update the best options
recommendations", then "yes"). Implemented items are in [Z_SPEC01](Z_SPEC01.md); closed and reverted work, superseded
measurements and earlier references are in git history (`fixes/FIX06.md` before 9 November 2026; earlier items at `39fd9ff` and
`0f3e4d2`).

## 1. Gate status and output quality

**Gate (ADR 0034): the user's to declare.** The HEAD set of 9 November 2026, the first set on a committed, unmodified build
(`a3d083e`, source `5fb59f67…`, 3 runs per case, none retried), published 6 of 6, and `adjudicate-spec` accepted every run with
no lost or weakened requirement ([Z_SPEC01](Z_SPEC01.md) Next 6). The user judged it enough stability evidence for now (9
November 2026: "three per case is enough for now"). ADR 0034 leaves actioning Plan to the user, who actioned it on 3 December
2026 without declaring the gate passed ([ADR 0050](../design/decisions/0050-plan-design-decisions.md)). The gate is
re-run on the build after E1–E4 land, as one closing set after the output-track changes (§3) are each kept or reverted (decided
14 November 2026: "the above recommendations are approved"), so the evidence comes from the build Plan work would start from
(ADR 0034 "The gate"). The closing set and the paragraph set ran on 16 November 2026, each 6 of 6 published and passed with no
lost or weakened requirement ([Z_SPEC01](Z_SPEC01.md) "Closing set", "Claim wording as one paragraph"). The Q14-check set that
day (build `904ba482…`, `build.source.modified: true`) published 6 of 6 and passed 5, with one critical failure, a weakened "may
renew" ([Z_SPEC01](Z_SPEC01.md) "An exact copy in a criterion"). The gate stays the user's to declare.

**Reference** for quality phases (§2 rule 7): Q23's set (`2026-11-17T23-4*` to `23-58-08Z` and
`2026-11-18T05-3*`, 6 runs per case, `anthropic` `claude-haiku-5-5`, build `26982bb`, source `0a61828b…`), the
last kept state ([Z_SPEC01](Z_SPEC01.md) "Q23"), re-scored on `evaluate-e2e` `69c55877…` (21 November 2026, §2
rule 5; the counts of the older revisions are replaced). Accuracy defect counts, content basis, as lost /
weakened / unsupported addition / contradiction:

| Case | Publications | Pass | Defects | Advisory score, mean (range) |
| --- | --- | --- | --- | --- |
| Hello-world | 5 of 6 | 5 of 6 | 0 / 0 / 0 / 0 | 96.4 (92.9–100.0) |
| Loan-renewal | 5 of 6 | 5 of 6 | 0 / 0 / 0 / 0 | 98.6 (96.4–100.0) |

Link-derived `unsupported_addition`, counted apart ([Z_SPEC01](Z_SPEC01.md) T7): 1 in hello-world (1 false link in
29 records) and none in loan-renewal (1 `partial` link in 55). Advisory scores are scored against the case rubrics
(`evaluations/e2e/<run>/evaluation.json`); scorer judgment moves one by about ±3.6, and keep decisions use the
accuracy counts (§2 rule 6). **Ruled** 22 November 2026 (user: "update documenation with recommendation for
decisions 1 and 2"): a Given that states a precondition the source doesn't, however generic ("installed and
available to run", "with a known existing due date"), is a minor `unsupported_addition`, as the revision before
`69c55877…` counted it (3 in the hello-world reference); `evaluate-e2e` SKILL.md states it. Reason: Q26 was decided
on these Givens being defects, and a revision that doesn't count them can't measure Q26's class. The ruling decides a
score in 3 of the 5 publications of Q14's set (hello-world run 1 and both loan-renewal runs) without changing a pass,
and adds a minor `unsupported_addition` to each of the three loan-renewal publications of Q26's set. The table above
stays `69c55877…`'s. The reference for the Q26 follow-up's set, Q26's three sets and the two later ones, is scored on
`2b3fb8de…` ([Z_SPEC01](Z_SPEC01.md) "Q26 follow-up set"): hello-world 99.2% mean over Q26's nine runs, loan-renewal
94.5%, with 13 content-basis unsupported additions in Q26's nine loan-renewal runs, all generic Givens, and no lost,
weakened or contradicting requirement in any run of either case.

**Provider drift** (22 November 2026; [Z_SPEC01](Z_SPEC01.md) "Q26 follow-up set", signals screen): replayed unchanged,
set B's `06-52-17Z` signals request returned the earlier runs' four signals in 3 of 10 trials and three or two in the
rest, and none of the follow-up set's 8 loan-renewal runs returned four, so a new loan-renewal set may not share the
inputs of the reference runs above. **Screened** 23 November 2026 (user: "action the preconditions for stage 5";
[Z_SPEC01](Z_SPEC01.md) "E7 stage 5 precondition"): 8 of 10 trials returned other than the four signals `[1,4]`, `[2]`,
`[3]`, `[5]`, so the drift persists by the test recommended on 23 November. **Decided** 23 November 2026 (user: "update
documents with recommendations"): decide the schema change at the call level, as the earlier screens did (the records call,
captured schema against the changed one, 10 concurrent replays per arm and case, with its own approval), and judge the rule
6 set on the accuracy counts, reporting the signals grouping each run drew. The set ran first, then the call-level screen
([Z_SPEC01](Z_SPEC01.md) "E7 stage 5 screen"), which settled the schema change.

**Retained runs:** `zig-out/e2e-spec/` holds the runs of 28 and 29 November 2026 (`2026-11-28T00-01-26Z` to
`2026-11-29T23-02-42Z`). The 29 November reports carry `spec-e2e-report/v28`, the one schema the current build decodes
(`report_schema` in `test/harness/e2e/contracts.zig:241`); the 28 November reports carry `v27`. Set B of 22 November 2026 and
the Q26 follow-up's set ([Z_SPEC01](Z_SPEC01.md) "Q26 follow-up set") are gone from it; their evaluations and measures stay
under `evaluations/`, and those runs' v25 reports (§2 rule 12) were the earlier-version, unavailable case the measures tool
records (`measures_cli.zig:171-172`, e2e.md "Retained results"). No harness code removes old runs.
The drift screen's `e2e-call` names no report schema (nothing in `test/harness/call` matches `spec-e2e-report`), so it is
likely unaffected (not run).

## 2. Rules for measured phases

AGENTS.md ("Model output, prompts and evidence", "Anti-overfitting rule", "Validation")
governs; these add what the phases need.

1. **One change set per measured build.** Changes that rule 10 proves leave every
   development-case request byte-identical may share the build. A change set that isn't kept
   is reverted in full, never patched on top. Recorded exceptions: D16.2 amended the D12.1 +
   Q16 change set after its set failed the publication guard (user, 2 November 2026:
   "approved"); §3 Next items 6 and 8, both request changes, were committed together and
   measured as one set (user, 9 November 2026: "apply recommendations").
2. **Owner first, offline first:** `/preflight`; regression and negative tests at the owning
   boundary, compared with owners rather than copied English; `zig build verify`;
   `contract-reviewer`. Cover unrelated members of the class (both development cases plus an
   offline unrelated-domain fixture).
3. **Build.** Measurement uses a committed, unmodified build (`build.source.modified` false),
   kept with no standing deviation (decided 1 November 2026). A set's runs share one
   `build.source.source_sha256`. `fixes/`, `.claude/` and `evaluations/` aren't
   build-provenance roots (`build/provenance.zig:21`). Recorded exception: ADR 0047 and D12.3
   were kept on adjudicated runs from uncommitted trees (user, 7 November 2026: "approved",
   after being told they were direction only); the HEAD set (§1) is ADR 0047's committed-build
   set (ADR 0047:113).
4. **Measurement set:** three runs of each development case (decided 2 November 2026), each
   approved, extended under rule 6 to at most eight per case. Every attempt counts. Nothing is
   tuned on the reserved qualification features.
   - **Screening** (decided 3 November 2026, H6.1): before a set, each call kind whose request
     the change alters (the rule 10 projection names them) is screened with paired replays of a
     retained request from each case, `e2e-call --repeats` as captured and with `--edit`
     (design/harness/e2e.md:66-95), about ten per arm, on the captured run's model and
     reasoning effort. A screen measures only the structural counts of [Z_SPEC01](Z_SPEC01.md)
     T6, so it can't measure a prose-only change; it decides nothing, and each replay batch
     needs approval. Its as-captured arm is a call-level control allowed for screens only: a
     set adds no control run on the comparison point's build (decided 1 November 2026).
5. **Evaluation and measures:** `zig build e2e-measures` and `/evaluate-e2e` for every run.
   - Defect classes are those of the evaluate-e2e skill (§2), counted over native publications
     beside the publication rate per case.
   - Each repair is graded helpful, neutral, harmful or no progress.
   - Brittleness counts: T5.
   - **One evaluator version per comparison** (decided 3 November 2026, H6.3): a set and its
     reference are scored on one evaluate-e2e revision. When the skill has changed, the
     reference is re-scored first from its numbered copies under `evaluations/e2e/` (rubric
     scores and defect classes; the link check and defect origins need the run directory), with
     link-derived `unsupported_addition` counted apart ([Z_SPEC01](Z_SPEC01.md) T7).
6. **Keep or revert** (the default recommendation; the user decides).
   - **Before the set,** record:
     - targets: accuracy defect classes (lost source requirement, weakened obligation,
       unsupported addition, contradiction), as counts of `content`-basis defects per
       publication with unit, opportunity and direction; cost is reported, never a target. A
       hygiene phase's own class may be its target;
     - guards: lost source requirement and the publication rate per case;
     - watch items, each with the effect size that would make it block: each accuracy class
       the change doesn't target, a critical criterion below its minimum, harmful repair;
     - the run maximum.
   - **Improvement:** the pooled target count improves under a one-sided conditional binomial
     test at p ≤ 0.10, and doesn't worsen in either case that shows the class.
   - **Guards** (amended 3 November 2026, H6.2): any rise in lost source requirement per
     publication blocks a keep; the publication rate per case doesn't fall; and no class absent
     from the reference appears with an `established` trace to the changed owner. A watch item
     blocks only when it crosses the effect size recorded before the set. Hygiene phases (such as
     Q4's retry and Q7 D7.5) are kept on guards alone plus their **Keep if** measures.
   - **Sampling:** look after three runs per case, then extend by two or three with approval;
     never sample until a preferred answer emerges.
   - **Evidence floor:** fewer than about ten events across both states, or undecided at the
     maximum, is "not enough evidence". A target absent from both states of a case is "benefit
     not demonstrated".
   - The aggregate percentage decides no keep (user, 3 November 2026: keep decisions use the
     accuracy defect counts); a run's adjudication pass or fail decides only its own
     acceptance. Say "kept", never "accepted".
7. **Reference** (amended 3 November 2026, H6.4): for a measure one call kind produces, every
   publication whose request for that call is byte-identical to the comparison point's, kept or
   not; for whole-run measures, the last kept measured state (§1).
8. **Reporting:** AGENTS.md's five evidence statements, separately.
9. **Model limitations:** AGENTS.md owns the rule and its exceptions; §9 adds no caps that
   discard output.
10. **Engine-track proof** (§5): offline, on the scripted integration matrix.
    - Compare against a request projection retaken on the commit before the item lands
      (design/harness/e2e.md "Request projection").
    - The behaviour reproduces the freeze its ADR defines, or the ADR 0030 step traces and
      summaries, with expected differences stated before landing.
    - Every accounted request's projection is byte-identical.
    - One live run of each case; the item lands only between sets.
11. **Evaluation protocol:** the [protocol](../test/calibration/semantic-simplicity/README.md)
    owns its 24-feature panel; measurement sets use the two development cases and aren't
    protocol experiments.
12. **Report versions:** `adjudicate-spec` decodes `report.json` strictly, so adding, removing
    or renaming a closed member needs a report version. Runs before the closing set stay
    unadjudicated unless the user adjudicates them (decided 1 November 2026; no members-only
    decoder). Adjudicate a set before the next closed-member change lands, and advance the
    version with it. **Breach found 9 November 2026:** the entity lever removed the
    `business_meaning` entity field from the report's `admission_audit` subjects (ADR 0038
    Decision 6) without a new version, so the six `2026-11-08T00-3*` to `00-4*` reports no
    longer decode and `adjudicate-spec` rejects any record for them (`InvalidAdjudication`,
    naming no member). Their `1d66d882…` adjudications stand; their `3c74781e…` re-scores
    ([Z_SPEC01](Z_SPEC01.md) T7) stay unapplied. The twelve `05-5*` and `09-2*` runs are adjudicated under
    `3c74781e…`.

**Boundary gates** for contract changes (from FIX01 §5, git `b2f10a3`). Offline tests prove
native mechanics only; negatives that turn on meaning are judged in live sets against
human-reviewed labels, never by native code or a new judge.

| Boundary | Positive evidence | Negative evidence | Applies to |
| --- | --- | --- | --- |
| Summary representation | Combined, split, overlapping expressions; complete membership; stable identities | Missing or foreign IDs, altered categories, false support, changed exact values | Any summary representation change |
| Normalization | Idempotence; same-evidence duplicates collapse; raw and provenance kept | Different occurrences, distinct obligations, paraphrases, destructive truncation | Any normalization change |
| Native carry-forward | Empty, non-final, final, one/many-child routing; complete lineage | Stale or forged child content, changed evidence, fabricated origin | Any summary change |
| Repair | Exact target and dependencies, protected siblings, progress, full final validation | Stale authorization, widened scope, reset allowance, invalid survivor | Q14 b3, E4 |
| Exact-value representation | Occurrences from exact bytes in bound fields survive repair and readback | False matches, ambiguous occurrences, unbound fields, changed obligations | Any exact-value change |
| Whole workflow | Real publication of the expected outcome, complete required review, H1 adjudication | Early stop reported honestly; no golden outputs or advisory analysis as acceptance | Every set |

## 3. Priorities

Ranked by expected reduction of published-output defects (AGENTS.md). Tracks: **Q** quality
phases (model input or published output change, each measured), **E** engine (no model-input
change except E7), **T** tests, **C** code-review findings (§10; unscheduled unless an item says
otherwise), **N** the 3 December 2026 analysis (§7). "Gap" means between measurement sets. Each screen
batch and live set needs its own approval (AGENTS.md).

**Output track:** Q26's follow-up (§4 Q26, decided 22 November 2026) was built, screened, run to eight per case and reverted
([Z_SPEC01](Z_SPEC01.md) "Q26 follow-up set"). Nothing awaits a set; the 30 November presence rule awaits the user's keep or
revert (§4 Q26). Of the analysis items, N2 (decided, unbuilt) changes repair requests and N3 is a decided screen, not run (§7.2).

**Engine track, in gaps:** E7 stages 6b and 8 (decided 22 and 23 November 2026; stage 2 dropped with the response-ID
citation and stage 3 folded into stage 4, §5 E7), in order; stages 4, 5, 5b, 6a and 7 are built, and stage 5's set, which changes
development-case request bytes, ran on 23 November 2026 as a rule 6 hygiene set and is **kept** (24 November 2026, user: "keep
stage 5"). E0 is on hold. The analysis items N1 and N4 (decided, unbuilt) are offline (§7.2).
**Tests:** T4.
**Adjudication:** the evaluate-e2e skill for every set.

**Open problems without an item.**

- **Repair requests without step guidance:** seven repair sites take their task only from the
  three-line `repair.prompt.md` (`spec.workflow.yaml` steps `text-repair` in `extract-references`,
  the extraction repair in `validate-extraction`, `request` in `repair-reconciliation-candidate`,
  `repair` in `generate-unit`, `repair` in `generate-scenarios`, `request` in `repair-source-extraction`
  and `request` in `repair-source-candidate`), and the two reconciliation repairs among them
  (`repair-reconciliation-candidate` and `repair-source-candidate`) bind no context.
  Binding definitions (Q2) wasn't kept; counted as a brittleness measure (T5).
- **A behaviour claim extraction labels non-business:** the composed story quotes only `business`
  claims, so such a claim is in no story, and coverage passes it on context signals alone
  (`specification_coverage.zig:64-75`). One run shows the omission (`2026-11-22T06-54-55Z`, whose story drops
  "A loan may be renewed only once." because extraction labelled it `design`), but its FR and criterion state the limit, so
  no content-basis defect was filed. Reopen as an item, with its own measured
  class, when a scored run traces a content-basis defect to it, or to a behaviour claim that no
  requirement statement names. Q21, which proposed obligation-bearing claims for the second case, was
  closed 21 November 2026 (user: "update the documentation with the above recommendations"): since ADR
  0047 the story quotes every business claim and selects every group holding one (ADR 0047 Decision 1;
  `specification_story.zig`, `resolveGroups` in `specification_source_binding.zig`), so coverage maps any
  unnamed business claim through `primary_user_story` whatever the group count, the claim is printed in
  `spec.md`, and the evaluator rules a story-quoted requirement preserved (SKILL.md §2). 61 evaluations from 17 to 21
  November 2026 show one `lost_source_requirement` (`2026-11-18T06-53-25Z-966d…`, an upstream `superseded`
  disposition that no Q21 option reaches). The limit stays recorded in ADR 0038:430-437.

## 4. Quality phases (Q)

### Q14. Scenarios bound to their claims

**Kept 15 November 2026** (record: [Z_SPEC01](Z_SPEC01.md) Q14 b4). Open parts only:

- **Restated edge cases** from the records call recur (loan-renewal EC-001 and EC-002 repeat AC-005) and
  cost `organization` only. The 13 November edge-case amendment (ADR 0038 Decision 7) is built and **kept**
  (user, 21 November 2026), its benefit not demonstrated: no edge case was written in the six runs of the 20
  November set before it or in the six of Q14's re-measure set (21 November 2026, build `c22fa1f`, modified), so a
  later set can show a benefit only if the records call writes edge cases (§2 rule 6; evidence floor about ten).
  **Ruled** 21 November 2026 (user: "update the documentation with rhe recommendations"): the engine-printed
  first part of an edge case's `GIVEN` line, the copied criterion Given, isn't `restatement`; `evaluate-e2e`
  SKILL.md states it. For a criterion with no Given the line is the edge case's own given alone (Q26).
- **Late block, shown once** (`2026-11-15T07-50-08Z-f971…`, a Q17 run): the records call put claim 4
  ("A loan may be renewed only once.") only in an edge case, so no behaviour statement names it, it gets
  no slot and no criterion, and linking stops with `edge_case_without_criterion` (ADR 0038 Decisions 3
  and 7: `scenario_slots.zig:70`, `scenario_link.zig:25-53`). It covers any behaviour claim that only an
  edge case names, not only a scope-only claim. 1 of 5 loan-renewal records calls that carried principles
  and 0 of 16 earlier (no rate).

### Q26. A Given only where the source states one

**Kept 22 November 2026** (user: "keep Q26, benefit not demonstrated"; records: [Z_SPEC01](Z_SPEC01.md) "Q26", "Q26
follow-up" (reverted), "Q26 follow-up set", "Two sets on the batch of 22 November 2026, and the keep" and "Q26 sets two, three and
six, and the presence rule"). Open parts only:

- **Retained repeats:** whether the field rule's "Write nonblank prose" (`text_field_policy.zig` `selectedGuidance`, before the
  30 November 2026 change), read beside the criterion's `given` entry, causes the Givens that repeat their When or fill a
  placeholder is unsettled (evaluator: `prompt_conflict`, `likely`, with `model_noncompliance` the other reading). The
  per-field policy (`ac_given`, `edge_given`) is already keyed apart. A prompt or contract change is decided on both
  development cases with repeated runs (AGENTS.md). Across five sets, 7 events (6 Givens repeating their When, 1 placeholder
  Given) in 120 criteria, below the evidence floor; a sixth set (29 November 2026) had the placeholder in all 3 criteria of one
  hello-world run.
  **Built 30 November 2026** (user: "implement above suggestion"; contract:
  [text-field-composition.md](../design/contracts/text-field-composition.md) "Presence follows the selected schema"): the
  criterion's `given`, which the scenarios schema leaves optional, reads "Where you write this field, write nonblank prose…",
  and every required field's rule is byte-identical. **Set run** (`2026-11-29T22-54-00Z` to `23-02-42Z`, build source
  `d243758f…`, 3 launches per case, the conflict case two legs): 8 published and passed, 92.86% to 100%; the third conflict
  launch ended `workflow_invalid` at `repair-source` before any scenarios request. **Placeholder Given:** 0 of 9 hello-world
  criteria (3 of 9 in the sixth set). **Generic Givens** persist (hello-world 6 of 9 in one run set drawn from one
  byte-identical request; a Given on 25 of 25 loan-renewal and conflict criteria, 7 with a due-date precondition).
  **Guards:** no lost source requirement, no weakened obligation filed, no Given the source states dropped. Benefit not
  demonstrated: the placeholder did not recur in 3 runs where the sixth set had it once (below the evidence floor),
  hello-world wrote more generic Givens than the sixth set from one byte-identical request, and loan-renewal is unchanged, as
  expected because the rule never addressed generic preconditions. The set's figures and the second, third and sixth sets are in
  [Z_SPEC01](Z_SPEC01.md) "Q26 sets two, three and six, and the presence rule". Keep or revert is the user's call.
- **Edge case live:** no run has written an edge case, so the edge case's `GIVEN` line for a Given-less criterion is
  unexercised live (Q14's edge-case bullet); the scripted scenario drives it offline.
- **Links prompt:** `links.prompt.md:2` says "its given and when cover that situation", and a criterion may have no Given.
  A reword was built with the follow-up and reverted with it, unmeasured: no development run has a link request.
- **Generic Givens** ("…with an existing due date"; 3, 5 and 5 of 15 loan-renewal criteria in Q26's three sets, 5 and 6
  of 15 in the two later ones) are a minor `unsupported_addition` under §1's ruling (22 November 2026). The removed
  presupposition sentence did not remove them, and no open change targets them; later sets count them.

## 5. Engine track (E)

Each item: `/preflight`, offline tests, the rule 10 proof, `zig build verify`, one live run
per case (DE2–DE4, in [Z_SPEC01](Z_SPEC01.md), asked whether offline evidence replaces it),
landing between sets and under rule 12.

### E0. Failed and blocked runs publish validated content (B10, ADR 0041)

On hold since 30 October 2026 (ADR 0041:3-4). Nothing under `src/` names `failure-output`,
`spec_incomplete` or `run.incomplete_published`. To resume: implement ADR 0041 Decisions 1–8,
taking the next `specification-state` version (v30, since E7 stage 4 took v29); align the measures
(`test/harness/e2e/measures.zig:207`, test `:739-742`; e2e.md:652-653), design.md:202,
24-workflow-state.md:88-93, F0100 §5.5 and `test/harness/e2e/contracts.zig:209-212` with
Decision 7.1 (an `invalid` run stays `invalid` and may publish), and F0100 §5.5 with Decision
7.8 (the title precedes the status line); add a test that a pre-E0 v16 report still decodes;
flip every scenario asserting no publication after an eligible failure (the `spec.md`
`FileNotFound` assertions after a failed or blocked run in `test/integration/workflow_tests.zig`;
`test/harness/integration/tests.zig:1759`, a budget stop), including ADR 0047's
`no_story_requirements` and `story_not_admissible` blocks, which no scenario covers; register
`run.incomplete_published` through `adrRequired` (`src/domain/log_event_registry.zig:99-105`,
test `:162-168`). If ADR 0041 is withdrawn, v16's `incomplete_publication` (e2e.md:359-364)
and the measures' `incomplete` value become dead code needing a report version.
Budget-stopped runs publish nothing while it is on hold (none since D13.1).

### E7. Clarification answer recovery (R2, ADR 0025)

**Stages 1, 4 and 5 built 22 and 23 November 2026** ([Z_SPEC01](Z_SPEC01.md)): an invalid closed form ends the run `blocked`
before any model call, with one typed reason per form; a valid closed form or `cancel` is authenticated, recorded as a
response with its evidence, and published with the run; a `defer` is ignored; a clarification's subject is the
engine-derived source selector, not a per-run ordinal or a model-picked record family (ADR 0025, the clarification
subject; `clarification-state/v4`). The model still names the record family, which the engine validates and never reads for
identity (ADR 0025 Decision 6), so the request projection equals the frozen baseline; the live set and the call-level screen
are in [Z_SPEC01](Z_SPEC01.md) ("E7 stage 5", "Live set", "E7 stage 5 screen"). Limits it
accepts (ADR 0025, "Limits this accepts"): a subject is stable only while the claims, citations and signal grouping are,
and ten replays of one signals request returned three groupings, so a records or signal need can name another subject on a
rerun of the same sources. The second limit, two needs of one stage whose cited lines coincide being one subject that the
refresh rejects with `InvalidClarificationInput` (the run ending `failed`, not `blocked`, on every rerun of those sources),
is closed by stage 5b ([Z_SPEC01](Z_SPEC01.md) "E7 stage 5b"). No run has shown either. **Decided** 23 November 2026 (user: "update documents with
recommendations"): for the collision, the authority builder consolidates needs of one subject (§12.7 allows it for one
engine-built subject), built as stage 5b, not a new blocked reason; for the drift, keep the selector until stage 7's
clarification-expected case shows whether an answered subject matches on a rerun, since an engine-owned selector cannot name
a multi-claim signal. What is left: provenance rejects nonempty
response-ID sets (`specification_provenance.zig:93`, `specification_support_evidence.zig:171`); resolved needs are empty
(`src/actions/clarification/build_resolved_clarification_needs.zig`); passive literal origins are source-only
(`passive_literals.zig:16`), so answer text can't get ADR 0025's response-owned origin; generation consumes only the answer
to a reference conflict (stage 6a), so every other accepted answer is unused and a re-raised need for its subject ends
`blocked` with `ProtectedClarification` (`clarification_refresh.zig:107-108`). Stages 4, 5, 5b and 6a show no benefit before
stage 7's case (likely, not run). Complete the
[§17.4 lifecycle](../design/contracts/17-specify.md#174-specification-clarification-behavior) under ADR 0025. §10 C8 adds
record-lifecycle gaps; C49's clarification subject is built ([Z_SPEC01](Z_SPEC01.md) "C49 and C6 route", "E7 stage 5").

Stages 5b (one need for one subject, 23 November 2026) and 6a (the answer to a reference conflict, 24 November 2026; ADR 0025
Decision 8) are built, offline, with no model request change; their records are in [Z_SPEC01](Z_SPEC01.md) "E7 stage 5b" and
"E7 stage 6a".

Remaining stages, each landable alone (offline unless stated); stage 2, response-ID admission from a resolved set, is
dropped with the response-ID citation (ADR 0025 Decision 7): 6b answers to every other gap and the answer-derived literals,
which have no consumer until an answer contains path-shaped text or generation is to use a text answer (request bytes change
only for runs that have responses); 8 live runs (the conflict case's live sets are recorded in ENGINE01 §13). Stage 7, the
harness two-leg flow, is built ([Z_SPEC01](Z_SPEC01.md) "E7 stage 7").

**Decided** 22 and 23 November 2026 (user: "update the documentation with the recommendations", "action recommendations");
the stage 4, 5, 6a and 7 decisions are built and recorded in Z_SPEC01, and the ones below are unbuilt. Each design amendment below
lands with its stage's code, in ADR 0025 and the contracts it names:

- **Answer-derived literals** (stage 6b, deferred 24 November 2026; moved from stage 4; decided 23 November 2026, user: "action recommendations").
  ADR 0025:65-71 scans path-shaped answer text at acceptance, but nothing consumes answer-derived literals until
  generation uses answers, and no clarification code reads passive literals. Re-derived each run from the published
  response, the sole durable owner of the submitted bytes (ADR 0025:94-96, §23.2). Four points stay open until stage 6
  has its consumer: whether the occurrences are persisted (a passive occurrence's `Origin` is in the reference snapshot,
  `reference_snapshot.zig:16-17`, validated at `specification_state.zig:131`, so persisting them changes the state
  shape), how an origin resolves to trusted bytes, the order of their IDs, and who owns the scan. Stage 6 also amends
  07-domain-representations.md:44-45 (the closed minting list) and F0100 §3.7 (answers out of scope).
- **Proof regime and defect class.** Rule 10 for stage 6 (development-case runs have no responses, so their requests stay
  byte-identical). The measure is the clarification-expected case's complete-publication rate, zero without E7; guards: the
  chosen bullet kept (`lost_source_requirement`), the other absent (`contradiction`), and no invented resolution
  (`unsupported_addition`). The development cases raise no clarification, so they have no defect class here (decided 23
  November 2026; stage 5's set was judged a rule 6 hygiene set and kept, [Z_SPEC01](Z_SPEC01.md) "E7 stage 5").

**Not decided here:** the gate re-run after E7 is the user's (ADR 0034 "The gate"). Of the E7 stages, only stage 5's set changes development-case requests.

## 6. Test track (T)

### T4. Architecture rules and replay (A5)

`architecture_test.zig` still pins many named files by substring. Built: every `expectAbsent` reads code only
(comments are masked by the tokenizer; text that isn't Zig is judged as is), imports are read from tokens, the layer
rules for orchestrators, runners and `domain/` and `ports/` are import rules, the logging pins (ADR 0032:331-343,
ADR 0026) are contract-shape rules (walks over non-test `src`, an allowlist of the surviving `*_child_bindings.zig`,
the routine-caller table), and every test file must be reachable from a build root. Open: the remaining per-file pins
that stand for an ADR rule (ADR 0030:482-486, 0031:371-387, 0033:366-369, 0011:187-188) become contract-shape rules one
at a time, each keeping its rejected fixture, since none may be loosened and a file-name pin has no graph equivalent
without a per-file allowlist. No planned change removes the files they pin. Prefer replaying retained captures over
extending `spec_generation_responses.zig`.

### T5. Brittleness counts

Definitions and decisions: [Z_SPEC01](Z_SPEC01.md) T5. The `code-heuristics` report names
them by `report.json` member: T5.1 `tests_copying_model_text`, T5.2 `schema_name_branches`,
T5.3 `repeated_instructions`, T5.5 `model_or_case_branches`, T5.6 `model_text_outside_owner`;
T5.4 isn't in it. Each change set that a phase reports on
retakes them on its committed build: `zig build code-heuristics -- --freeze <dir>` with the
freeze rule 10 takes on that build, and T5.4 by hand from `spec.workflow.yaml` (a `slot: repair`
step whose prompt no non-repair step binds). Last taken 22 November 2026 on the tree after the Q26 follow-up's edge-case
entry was reverted (modified; freeze `evaluations/request-projection/q26-reverted-after`): T5.1 11, T5.2 0 (tests 69),
T5.3 8 at 17 sites, T5.4 7, T5.5 0 and T5.6 15 in 4 files, equal to the counts on the build of Q26's set (`ea69a53`,
modified; freeze `evaluations/request-projection/q26-after`). Earlier counts are in [Z_SPEC01](Z_SPEC01.md) T5.
**Due:** with the next change set that a phase reports on. T5.4's seven sites are the ones under "Repair requests without
step guidance" (§3); `repair` in `generate-scenarios` (`spec.workflow.yaml:745`) is the seventh, and when it joined isn't
recorded.

## 7. Analysis of 3 December 2026 (N1 to N7)

Open work from a read-only analysis of the Spec workflow (user: "perform detailed analysis on spec workflow: output
quality, brittleness, duplicate authority"), recorded at the user's instruction ("update documentation with the
recommendations"). **Nothing here is decided or approved except where an item says Decided or Ruled** (N1 to N7, 3 December
2026). A recommendation is not a decision. Each open item needs `/preflight`, its phase approval and, for a replay batch or a live
set, its own approval. Measured phases follow §2 and are not restated. Generic Givens stay with §4 Q26.

**Evidence and its limits.** The workflow assets and the tree match the last measured build (`diff -r` of
`design/workflows/` against the retained run's `.sddtoolkit/workflows/` was empty). Run figures are one-off reads of the
retained reports, evaluations and requests under `zig-out/e2e-spec/` (78 runs, 28 and 29 November 2026) and
`evaluations/e2e/`, so they are indicative and decide no keep (§10). Three read-only code audits supplied the
code readings; a claim marked **(audit)** was not rechecked, and a claim marked **(read)** comes from code and was not
executed.

### 7.1 Baseline

- **29 November sets** (builds `47a3d4e2…` and `d243758f…`, both `modified`): 17 publications (6 hello-world, 6
  loan-renewal, 5 conflict second legs). Every evaluation meets the 80% threshold with no critical failure, scoring 92.86%
  to 100%. Lost, weakened and contradicting requirement: 0, 0, 0.
- **Defects filed on those 17:** `unsupported_addition` 13 on the content basis (all generic Givens: 6 hello-world, 7 loan
  or conflict) and 7 more on the link basis; `restatement` 4; `ambiguity` 4; `placeholder` 3 (1 filler Given, 2 heading
  annotations); `rendering_artefact` 2.
- **Conflict case, last four builds:** 11 launches, 9 published and 2 ended `invalid` at `repair-source`
  (`2026-11-28T21-15-32Z`, `2026-11-29T22-55-48Z`), each from a review that returned `inconclusive` for a false conflict group
  ([Z_SPEC01](Z_SPEC01.md) "Q26 sets two, three and six, and the presence rule" records the second).
- Every defect of the accuracy classes arises in the stage no check reads: nothing compares generated record text with the
  source (F0100:1041, ADR 0023). The recorded limit stands.

### 7.2 Recommendations

#### N1. Coverage counts fields the published document does not print (decided, not built)

**Defect class:** a lost scope-guard requirement or exact value, with coverage passing. **Evidence (read).** The document is
built from the title, the story, the records and the entity section only
(`specification_projection.zig:240`). Coverage counts the brief's `description` and `primary_goal` and the entity basis as
places a claim is stated (`specification_coverage.zig:106`).
- A `scope_guard` claim needs a mapping (`:68`, `:78`), the story quotes `business` claims only (`specification_story.zig:34`),
  and a group holds one category, so a scope group no record names can be mapped by an unprinted field and appear nowhere in
  `spec.md`.
- A mandatory exact value's copy duty is met by the description (`text_field_policy.zig:54`, `specification_coverage.zig:97`),
  while the story's printed copy never counts (`text_field_policy.zig:57`).
- The contract says display omission removes no obligation (17-specify.md:566); ADR 0038:330-336 records the limit for a
  narrative field that selects a group.
- Entity records map every claim of the groups they select (`specification_generation.zig:149-151`,
  `specification_source_binding.zig:186-188`, `specification_coverage.zig:58-59`) and print a name, a related-statements line and
  a Source line, not the claim's text. The first recommendation had not weighed this path.

**Not shown:** no retained run, and neither development case holds a `scope_guard` claim.

**Decided** 3 December 2026 (user: "update documentation with recommendations for N1, N2 and N3"): coverage maps a claim only
through the story and the statement records that state it. The brief's `description` and `primary_goal`, the entity basis and
the entity records map none. This widens the first recommendation by the entity records: leaving them would fix three unprinted
mappings and keep the fourth. A scope or business claim that no story quote or statement record states then blocks
(`missing_business_mapping`) instead of dropping, a rejection coverage already treats as terminal
(`specification_coverage.zig:29-30`); a business claim stays covered through the story. Against it: the block comes after every
model call, and the rate of unnamed scope groups is unmeasured. **Not built.** ADR 0038:330-336, 17-specify.md:530 and ADR
0048:69 say a narrative field that selects a group maps its claims; they are amended with the code, and the wording of the tests
at `specification_generation_test.zig:1041` and `:11730` follows. The story case at `:11738-11741` still holds. Owner:
`specification_coverage.zig` (`singletons`, `exactTargets`, the records loop). **Proof (§2 rule 10):** offline, accepted and
rejected fixtures (a scope claim named only by the brief, by the entity basis, by an entity record and by a statement record; an
exact value typed only in the description), the request projection byte-identical, `zig build verify`. The description's
`obligation_bearing` role (`text_field_policy.zig:54`, text-field-composition.md:68) then has no coverage effect; changing it
alters the brief request and is not taken here. **Not taken with it:** printing the brief (its text is a model paraphrase,
weaker than the source: `2026-11-29T22-54-49Z` reads "A borrower can renew") and deleting the brief call (see §7.3).

#### N2. The foreign-value repair names no value (decided, not built)

**Defect class:** repair-induced harm and `RepairNoProgress`. **Evidence.** The repair rule is "Remove an exact value that
belongs to another requirement" (`typed_text.zig:155`). Its request carries `first_node: 1`, an index into the engine's parse,
beside a `current_value` that is one plain string, so the value is never named (`2026-11-28T11-05-32Z` call 13). The same
request sends `exact_texts: []` beside "Type required exact values verbatim", and the scenarios repair binds the generation
context file where its write step binds the scenarios one (`spec.workflow.yaml:791`, `:757`). That repair returned the
rejected bytes and ended the run `RepairNoProgress`; ENGINE01.md:289-290 records two earlier ones and 2 harmful repairs in 23
graded. 20 of 21 repair runs since 16 November repaired this class (ENGINE01.md:294-296).

**Decided** 3 December 2026 (user: "update documentation with recommendations for N1, N2 and N3"): at the shared contract, a
text-issue repair packet names the text the issue's span covers in the current value, as a typed fact, for every reason that
carries a span (not `foreign_exact` alone); a reason with no span names none.

**Not taken:** binding the scenarios context file to the scenarios repair, which the first recommendation included.
17-specify.md:311-313 says native repair is one operation for every unit, so the scenarios step's repair keeps the generation
text, and no retained evidence shows that guidance causing a rejection. The first recommendation had not weighed that clause.

**Not built.** Owners: `typed_text.zig` `Issue` and `specification_repair.zig:81-83` (`Rule`). Contracts amended with the code:
22-repair.md §22.4 and the repair-bound bullet of ADR 0038 Decision 3. **Proof:** offline tests for a span-bearing reason (the
foreign value is named), a span-free reason and an unrelated-domain fixture; the request-projection diff limited to repair
requests; then a paired replay (§2 rule 4) of a retained repair call. The captures are current: every call of
`2026-11-28T11-05-32Z` (13) and `2026-11-29T21-57-51Z` (16) writes `model-request-debug/v23` (v22 captures are refused,
ENGINE01.md:1075-1079). Decision value: the share of replays returning unchanged bytes, and harmful rewrites. Repairs are rare
in the development cases, so a set may reach only "not enough evidence" (§2 rule 6). Each replay batch needs its own
approval.

#### N3. Request wording is published as requirement text (decided: screen first, not run)

**Defect class:** minor `unsupported_addition` with a false link. **Evidence.** Three of the 25 retained hello-world
publications state it in FR-001: "typing the exact value `Hello, World!` verbatim as plain text output"
(`2026-11-28T22-20-38Z`) and "…, as plain text output" (`2026-11-28T02-23-32Z`, `02-28-06Z`); none of the six of 29 November.
Two request sentences could have caused it, and both are in the request: the engine's field rule "as plain text. Type
required exact values verbatim" (`text_field_policy.zig:106`) and the case's principle lines "Present required output as plain
text" and "Use plain text output" (`user-interface.md` lines 17 and 31, carried by the records call). ENGINE01.md:530 records
principle leakage as 0, which these three runs contradict if the principle is the cause. Evaluators filed it as
`model_noncompliance`, `prompt_conflict` and `engine_vocabulary_leak`.

**Decided** 3 December 2026 (user: "update documentation with recommendations for N1, N2 and N3"): no change now; one paired
replay is the next step. Subject: `2026-11-28T22-20-38Z` call 8, the hello-world records call (claude-haiku-5-5, effort `low`).
Its capture is current (`model-request-debug/v23`, all 9 calls) and complete, and its request holds all ten candidate sentences:
eight field rules ending "as plain text. Type required exact values verbatim" and the two principle lines. Arms, ten trials
each (30 calls): as captured; the principle files removed; the field rule's "as plain text" removed. The edit files go under
`evaluations/replay-screen/`, as earlier screens did. An arm is an experiment, not a proposal (ENGINE01 §10 item 6 keeps the
principle files).

Decision value: if the as-captured arm shows none in ten, the screen cannot separate the owners and nothing changes. The owner
is the field rule (`text_field_policy.zig`, also stated by `generation.context.json:2`) if the third arm stops it, and the
principle file if the second does; in that case check whether the two lines anticipate the story's output (AGENTS.md "Testing
expectations"). A prompt or rule change is decided on both development cases with repeated runs. **Not run:** the batch is
billed and needs an approval that names the run, call, model, effort and repeat count (e2e.md "Test one captured call").

#### N4. The heading annotations are template placeholders (decided, not built)

**Authority conflict.** F0100 §5.1 prints `_(mandatory)_` and `_(include if feature involves data)_` in the heading tree
(F0100:863, :873, :887) and the renderer contract fixes it (23-rendering.md:21-22). F0100:896 says template generation
guidelines are not specification content, and its acceptance item 8 says `spec.md` contains no template placeholder
(F0100:1259). Every published specification carries them (`specification_markdown.zig:7`, `:9`, `specification.zig:56`);
scorers filed them as `placeholder` in 2 of 17 and left them unfiled in the other 15, so `organization` moves by 3.6% on
identical bytes. A local reading is unsafe: the evaluator's ruling is policy and the heading tree is design.

**Decided** 3 December 2026 (user: "update documentation with recommendations for N4, N5 and N6"): the two annotations are
template placeholders under F0100 acceptance item 8, and the renderer stops printing them. `2026-11-29T22-54-49Z`'s evaluation
(R1) had not weighed F0100:896 and :1259. **Not built.** F0100 §5.1 and 23-rendering.md:21-22 are amended with the code, as
earlier stages did (ENGINE01 §10 item 15). Inventory read on 3 December 2026:
- renderer: `specification_markdown.zig:7`, `:9` and `specification.zig:56` (`Kind.heading`);
- tests: `specification_contract_test.zig:176`, `:472-473`, `:484`, `:513-514`;
- Plan consumers hold the headings as test and fixture data: `src/domain/plan_inputs.zig:179`, `src/domain/plan_request.zig:95`,
  `src/test_fixtures/plan_inputs.zig:5` and the three `test/e2e/*/plan/spec.md`. `plan_request.zig` has uncommitted changes on
  3 December 2026, so the order of landing with that Plan work is the user's (ADR 0034 leaves Plan to the user);
- design: F0100 §5.1 (:863, :873, :887) and 23-rendering.md:21-22.

A published specification of an earlier build then fails readback and is regenerated (no dual reader, AGENTS.md). **Proof:**
engine track (§2 rule 10): offline, request projection byte-identical, `zig build verify`, one live run of each case, landing
between sets. The `placeholder` filings of the annotations should stop.

#### N5. A Then that restates its trigger (ruled)

**Evidence.** In the 29 November publications 6 of 6 hello-world specs hold "When The application is started. Then The
application starts successfully." and 5 of 6 loan-renewal specs hold a criterion whose Then restates the borrower's ability
("The borrower is able to renew…"). Scorers filed 2 of those 11 as `ambiguity` (`22-56-54Z`, `22-54-49Z`). The sources state
only an ability or a startup, so a result in the Then would be an invention.

**Ruled** 3 December 2026 (user: "update documentation with recommendations for N4, N5 and N6"): a Then that restates its
When or Given isn't `ambiguity` or `restatement` when the source line its criterion cites states no observable result, because
the other reading scores the model for not inventing one (an invented result is an `unsupported_addition`). A cited line that
states a result the Then omits, and an ability restated with less force, keep their classes. Stated in
`.claude/skills/evaluate-e2e/SKILL.md` §2, the last bullet of the first ruling list. The skill's hash changes, so a comparison
re-scores its reference first from the numbered copies (§2 rule 5); the 17 evaluations of 29 November were scored under
the earlier text and are not re-scored. By the ruling the two filings (`22-56-54Z`, `22-54-49Z`) would not be made: each
evaluation records that its cited line states no observable result.

#### N6. ADR 0038 Decision 3 and the scenarios request (decided, amended)

**Authority conflict.** ADR 0038 said, before the amendment below (at :68-70 and :84-86), that the request offers each slot the
exact values of its own claim. The scenarios
packet narrows its exact list by the slot's claim IDs (`scenario_request.zig:99-101`, `:108`, `:122`), and an exact value is a
claim of its own, so a slot whose claim states a value is offered none: `2026-11-29T22-54-49Z` call 12 (requirement 2, "display
`Loan renewed!`") and `22-54-00Z` call 9 (requirement 1, "display `Hello, World!`") send `exact_texts: []`. Validation
compares by bytes (`exact_token_obligation.claimHolds`), so the offer and the rule are two relations for what a claim holds.
**Effect: none shown.** The criteria carry the values (`22-54-49Z` AC-004, `22-54-00Z` AC-001), and the call that failed on a
foreign value already sent an empty list correctly (`2026-11-28T11-05-32Z` call 12), so the mismatch is not shown to drive the
foreign-value rejections.

**Decided** 3 December 2026 (user: "update documentation with recommendations for N4, N5 and N6"): the ADR is amended to match
the code. ADR 0038 now says the request narrows the exact values it lists to the slot's own claims, so a slot whose text states
a value is offered none and the model types it from the source text (the offer sentence at :68-70 and the exact-copy bullet at
:84-94; the header's authority range runs to 3 December 2026). Code, tests and requests are unchanged and no measured set is
needed. Offering the values instead would be a measured request change with no defect it is shown to remove; against the
amendment, an offered value might change the model's behaviour, unmeasured.

#### N7. Conflict-case completion (decided; owned by ENGINE01)

No new item. **Decided** 3 December 2026 (user: "update documentation with recommendations for N7"): the order changes from
the one I first gave. ENGINE01 §10 item 15 owns change 9 (ADR 0046 Decision 8) and proposals 4 and 5, and §12 now orders them:
proposal 4 first, with change 9 and proposal 5 waiting for the stop each targets. The first recommendation kept change 9 ahead of
proposal 4. Evidence it had not weighed, recorded in ENGINE01 §13 ("Conflict case since change 8"): on builds that carry change
8, 15 first-leg launches ended 12 published, 1 paused and 2 `invalid` at `repair-source` on an `inconclusive` verdict for the
false group (the verdict proposal 4 would stop offering), and none `blocked` on the mismatch change 9 targets. The counts
that were audit-only in the first recommendation are recounted there (30 retained corrections: 22 `disagreeing_items`, 6
`group_member_not_conflicting`, 1 `duplicate_member`, 1 `string_length`). Proposal 4 needs `/preflight` and the proof-route
ruling that A and T1 had (ENGINE01 §10 item 13); neither is assumed.

### 7.3 Considered, not recommended

Each fails AGENTS.md's Need test (no run shows it and no pending work needs it), is decided, or is owned elsewhere.

| Finding | Evidence | Status |
| --- | --- | --- |
| A retired claim grouped with a retained one loses its group | `reference_reconciliation_validation.zig:139` against `specification_source_binding.zig:150` | Decided 19 November 2026, a model limitation ([Z_SPEC01](Z_SPEC01.md) Q24) |
| Uncited source lines have no accounting; review is opt-in | `validate_reference_extraction_accounting.zig`, `config.zig:68` | Designed (ADR 0023) |
| A review-found extraction loss is repairable only for a one-chunk source with no token candidates | `source_omission_binding.zig:66-78` (read) | Latent; both development cases set the check false |
| Chunks break at 64 lines whatever the structure; a citation cannot cross a chunk | `markdown_reference.zig:56` | Latent; no case exceeds 64 lines |
| The exact-value duty keys on the model's category | `exact_token_obligation.zig:35-36` | Category rule recorded in §3 |
| Signal groups may overlap; generation assumes disjoint | `reference_reconciliation_validation.zig:232`, `specification_session.zig:740-741` (audit) | Latent; observed groupings are disjoint |
| The entity repair says "all siblings" for a one-record response | `specification_repair.zig:135-136` (read) | Latent; no retained run |
| YAML merge limits 64 and 128 may be unreachable: one defect key gets two repair sends | `workflow_retry.zig:17-19`, `:182` (read) | Verify with a scripted scenario; decided to keep both numbers (`repair_owner.zig:122-126`) |
| `records.prompt.md:9-11` says one record names a requirement; the engine lets several requirements name one claim | `specification_session.zig:432-438` | A prompt change is a measured phase with no defect shown |
| A brief that returns `clarification` or `inconclusive` ends a run over text nothing prints | `spec.workflow.yaml:660` (audit) | Reopen if a run stops at the brief; deleting it is a request change |
| `extraction_failed` has no producer, so `spec.workflow.yaml:393` `blocked` is unreachable | `reference_extraction.zig:41` | Tech debt, no pending work |
| The 2,000 limit is counted in code points at admission and bytes natively | `model_payload_schema.zig:294`, `specification_support_evidence.zig:210` | No run shows it |
| `agreement`, `members` and `listed` rules are enforced but never shown | `model_schema_projection.zig` (audit) | ADR 0046 Decision 8, N7 |
| Near-identical code: `reference_extraction_repair_workflow` and `reference_text_repair_workflow`, `model_request_completion_workflow` and `model_request_termination_workflow` | `zig-out/code-heuristics/report.md`, groups 2 and 3 | Shared ownership to review per the report |
| Source lines print for three of nine record families | `specification.zig:69`, 23-rendering.md:141 | No pending work needs more; withdrawn from the first summary |
| Contracts cite SPEC01 item IDs | e.g. 17-specify.md:329 | They resolve (§8); withdrawn |

### 7.4 Ordinary model answers that end a run

| Answer | Run ends | Owner or status |
| --- | --- | --- |
| Review returns `inconclusive` or `supported` for a false conflict group | `invalid` at `repair-source` (3 runs) | N7 |
| A unit repair returns the rejected bytes | `failed`, `RepairNoProgress` (3 runs) | N2 |
| A retired claim grouped with a retained one | `blocked` (2 runs) | Q24, decided |
| A claim only an edge case names | `blocked` (1 run) | §4 Q14 |
| A repeated ID in `claim_ids` or `signal_ids` | `invalid` | ADR 0038:358-362, decided |
| Equal record content naming different claims | `blocked` (audit) | None; no run |
| Records write no functional requirement | `invalid`, `check_specification_generation_progress.zig:11` | None; no run |
| Any coverage rejection | `blocked` after every model call, `spec.workflow.yaml:843` | By design; N1 adds a case |
| Two sources with different level-1 headings | `blocked` | ADR 0048, by design |

Brittleness counts are unchanged since 22 November (§6 T5), and the tool reads guidance, protocol and schema parts
only. It does not see the per-field rule sent 8 times in one records request or the repair sentences in `typed_text.zig:152-163`.

### 7.5 Order

N5 and N6 are recorded and need no build. N1 and N4 are decided and unbuilt: N1 is offline and changes no request; N4 is
offline and changes `spec.md` bytes and the Plan fixtures that carry the headings. N2 is decided and unbuilt; it changes repair
requests and is its own measured change set (§2 rule 1). N3 is a decided screen, not run. N7 is decided and ordered in ENGINE01 §12.

## 8. Backlog

SPEC02 keeps SPEC01's section numbers, so a citation of "SPEC01 §N" is §N here. §7, which SPEC01 never had, holds the 3
December 2026 analysis. §8–§10 keep their numbers so citations elsewhere still resolve.

### Standing decisions of closed items

Closed 22 November 2026 with nothing left to build (user: "update documenation with recommendation for decisions 3
4, 5, 6"). These decisions still bind:

- **Q2b:** the statement, signal and conflict coverage inserts and the token classifications stay out of scope
  unless harm appears.
- **Q8 D8.1** (3 November 2026): ADR 0036 Decision 3 and ADR 0038 Decision 4 (the list-item split) stay as they are.
- **C4** (20 November 2026): the feature log's `model.completed` gains no cause field (the E2E report's
  `last_provider_rejection` and the CLI carry it), and result-schema and composition rejections get no cause per
  profile section (F0005 §9).
- **C15:** the clean path's validator re-runs, the codec's second parse and the registry's binding re-check stay. Each
  costs time only, and removing one needs an ADR 0022 amendment, value-decode parity or a sealed `ValidatedGraphs`
  first.
- **C19 and C25:** no import-acyclicity rule for `domain/`, which would be new authority; C19's shrink-only list and
  C25's rank pin stay.
- **C20** (21 November 2026): `DataKey` stays one closed enum; a key with no producer, consumer or schema is deleted
  when found.
- **C31** (21 November 2026): the engine-config reader gains no re-stat, identity or path re-binding (F0008:75
  requires them of the provider reader only).
- **C38** (20 November 2026): `/verify` judges a pass by its exit status and the `--summary line` count; no
  injectable emergency sink.
- **C47** (20 November 2026): the per-scenario step trace, the calibration reports and `source_loss_calibration.zig`'s
  live-trial slot stay.
- **C50** (closed as by design, user, 22 November 2026): a workflow definition can route past the configured preservation
  review. `check-source-preservation-policy` routes `ok` to `preservation-requirements` and `more` to `generate`
  (`spec.workflow.yaml:98-100`); routing both to `generate` is rejected, since the review step becomes unreachable, but swapping
  them compiles and boots ready. A harness test asserting `boot != .ready` failed and was not kept. An outcome association
  cannot enforce it, because the policy step's `ok` is decided by configuration and opens no subject. Kept as designed: the
  project authors both its workflow definition and its validation config, so it can already skip the review with
  `sourcePreservationCheck: false`, and a swapped definition is its own authoring error, as in C36. A workflow-owned
  predecessor gate before `generate` (AGENTS.md) would need a new production gate, since C30 keeps the mechanism with none, and is
  not built.

### Retired SPEC01 IDs cited elsewhere

"SPEC01 <ID>" citations resolve in [Z_SPEC01](Z_SPEC01.md) for an implemented item, including C22, C41, C42, C45 and C49 (their
built records moved on 3 December 2026), and in this record for an open item or a standing decision (C50 above). Items removed on
20 November 2026 as not affecting the Spec workflow's completion, tech debt or simplicity (Q4, Q7, Q17,
E1, E2, E5, E15, T2, H1–H5, R1, R6, C9, C11–C14, C16, C17, C48 and the wider-scope list) are in git
history. Items closed on 22 November 2026 with nothing left to build (Q2b, Q8, Q13, T3, C4, C15, C19–C21, C25, C28,
C30, C31, C36–C39 and C47) and the emptied §8 "Design–code conflicts" list are in git history and, where built, in
Z_SPEC01; their standing decisions are above.

## 9. Guardrails

The user's standing constraints beyond AGENTS.md:

- No model change or comparison (the user's call).
- The workflow never modifies principle files (1 November 2026; design.md §3.3 invariant 33).
- No caps that discard output, and no larger token budget: a budget failure is fixed at its
  cause, such as review cost or runaways (30 October 2026). No local token ceilings, no
  truncated required evidence, no claim that a larger budget fixes reliability.
- These single-run prompt sentences stay until a defect is traced to one (D5.1, 3 November
  2026; the former Q5, git `0f3e4d2`):
  - `extraction.context.json` `claims`: "Separate independent behavior, implementation and
    verification facts."; the second sentence of `business`, `technical` and `validation`;
  - `support.prompt.md:8-9`: ", including compatible requirements labelled conflicting" and
    "Empty claims or conflict labels do not establish a source gap."; `:22`: "A defective
    candidate is not a source gap.";
  - `records.prompt.md:7-8`: "Do not relabel positive requirements as assumptions or
    non-goals";
  - `packet-guidance.json`: "Displayed values alone do not establish entities, and an explicit
    declaration of absence is unnecessary." (`entities`).
- Never batch or group source-review subjects (30 October 2026); this binds the remaining
  pre-generation source review.
- Measures and replays use the owning steps (`zig build e2e-measures`, `e2e-call`), never
  one-off scripts, loops or new tracking files (29 October 2026).
- Don't narrow the entity-name exception without a decision (B6; `text_field_policy.zig:57`,
  `:65-70`; the composed story shares its incidental role since ADR 0047).
- Runaways stay a reported measure (ADR 0039).

## 10. Code review of the Spec workflow (C)

Read-only review completed on 11 November 2026 (user: "review the current spec workflow source code, do complete end 2 end
analysis, do not guess"): all production files under `src/` as they stood then, read in seven areas, and `spec.workflow.yaml` with
its 24 resources, re-checked against the tree on 14 November 2026. Tests and the harness were measured, not read in full, and
`src/debugger/` (web assets) wasn't reviewed. Its run figures were counted by one-off reads, which §9 reserves for the owning
steps, so none may serve §2 rules 5–7 (decided 15 November 2026: `e2e-measures` owns none of them).

- **Status:** an item is unscheduled unless it records a decision, and each item needs its phase approval
  (§2). An item that names no defect class targets no published-output defect: it reports a fact
  or asks a Decision, and proposes no change (AGENTS.md: cost is reported, never the reason for
  a change). An item that changes a model request is a Q phase with a named class. **D** marks a
  cost that an accepted ADR or a contract requires, so removing it is a **Decision**.

### 10.1 Failures first

**C8. Clarification records (adds to E7).** Built in part: an accepted answer closes its record, prior subjects are
retained and any open record gives `needs_user` (stage 4), and authority subjects name the kind, the unit's kind and the source
text ([Z_SPEC01](Z_SPEC01.md) "E7 stage 4", "E7 stage 5"). Open: a rerun with an open record still makes every model call,
because open records are first checked at `check-output-clarifications` (in `publish-specification`), after generation.

### 10.3 Coupling

**C23. The model boundary carries Spec names.** The 32-tag `text_field_policy.Field` is part of
the generic field binding (`model_text_field.zig:5-7`, `model_text_wire.zig`, `typed_text.zig`,
`model_text_composition.zig`, `atomic_repair.zig:281`); ADR 0038's statement rule is wired through
generic admission (`model_payload_schema.zig:4`). `Field` is JSON-stringified and decoded by name
(`atomic_repair.zig:73-79`, :101-107), so a replacement must serialise as the same name and compare by value:
one enum per owner, with the generic modules parameterised on it. That touches about 13 Spec domain files, 13
tests and the harness, and amends text-field-composition.md:55 ("one closed native field registry"). **Deferred**
21 November 2026 (user: "update the documentation with rhe recommendations"): it pays off only when a second
workflow adds its own text fields, so build it with Plan's first text field, not before.

### 10.6 Tests and harness

**C41, C42 and C45: what stays open** (built 22 November 2026; records: [Z_SPEC01](Z_SPEC01.md) "C41" and "C42 and C45").
- **C41:** the `.?` unwraps and `std.debug.assert` in `spec_generation_driver.zig`, and the `std.debug.panic` sites in the
  `Recorder` of `request_projection.zig`, which wraps the provider on every matrix call, still abort; both are outside the
  driver-hook item.
- **C42** (decided 22 November 2026: `Runtime` only): the matrix does not use `invoke.run`, since its frozen projection embeds
  the fake provider's identity and the driver's fault shapes live in fake-provider hooks. It overrides the provider bootstrap and
  runtime, so the production provider path and the Bedrock slot are covered only by the development-case tests in
  `test/harness/integration/tests.zig`, and a wiring drift that only a fault path reads in that provider wiring still passes.
- **C45:** still typed are the brief scenarios' `attempts == 3` (limit-following on the persistent runs, a scripted fault count
  on the others, so it needs the scenario's repetition), the scripted-fault counts of `repeated_provenance_fault` and the
  non-exhausted loss runs (a fault count plus one, not the limit), and the limit literals in
  `test/harness/integration/tests.zig` (~:1032-1054, ~:2374, ~:2386), where no driver exists.
