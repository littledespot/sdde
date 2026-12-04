# ADR 0049: The first Plan slice

- **Status:** Accepted
- **Date:** 2026-12-02
- **Decision authority:** The user directed the slice to be built ("fully implement the above, do
  not run any e2e tests") and accepted this ADR on 2 December 2026 ("action the following
  suggestions"), which took the three recommendations put to the user: the form text in derived
  choice 1, the audit view in derived choice 1, and the shared steps in Decision 6. Its inputs
  are the user's decisions of 29 and 30 November 2026 in [PLAN01](../../fixes/PLAN01.md) PD3, PD4
  and PD5. On 3 December 2026 the user decided that Plan always runs after Spec and that its gate
  is a preflight, which Decision 2 records, and took PLAN01 PD18's split of the row by the
  record's role and the printed title and story ("action the above recommendations"), which
  Decision 3 records. On the same day the user accepted PLAN01 PD8 ("accept PD8 and amend ADR
  0049"): every principle chunk in every Plan request, which Decision 7 records, and a row for
  each captured principle file, which the user then removed ("remove the principle rows from the
  plan"; Decision 3). After the live Plan sets found a text of the wrong kind in a record's
  slot, the user decided the answer's rows are typed by role ("implement the typed answer rows
  by role"), which Decision 3 and derived choice 8 record. Live Plan sets then showed a
  backslash before each backtick of a model's code span, and the user decided the span prints
  as inline code ("amend ADR 0049 Decision 4 for the code spans"), which Decision 4 records.
- **Amended by:** [ADR 0050](0050-plan-design-decisions.md) Decision 7: Plan reads its toolchain
  first, and the gate of Decision 2 is its own action after the feature log activates.
- **Amends:**
  - [18-plan.md](../contracts/18-plan.md) §18.1 for the first slice only, as PLAN01 PD4 lists:
    the inputs, the entry gate, no reference, no `reference-context.md`, no comparison with a
    stored specification. Its §18.6 coverage rules (:320-321) too: each covered record has one
    coverage entry, a design or a verification by its role (Decision 3).
  - [ADR 0015](0015-specification-principle-review.md):18-19 and
    [09-configuration.md](../contracts/09-configuration.md):360-362, which name the Specify
    records request as the one request that carries the principles: the Plan request carries
    them too, unnumbered and with no path, as Spec's does (Decision 7).
  - [23-rendering.md](../contracts/23-rendering.md) §23.1 (:110-111), which makes passive and
    exact segments the inline code of a view: a Plan view's model text also holds the inline
    code spans that the shared scan finds in it, as display only (Decision 4).
  - [ADR 0031](0031-stage-actions.md): steps shared by two stages (Decision 6).
  - [§13](../design.md#13-action-catalogue): the Plan actions, entered in
    [13.2](../contracts/actions/13-02-invocation-stage-gates.md) and
    [13.5](../contracts/actions/13-05-artifacts-rendering-traceability.md).
  - The architecture rule on which request builders carry the principle files, and
    [18-plan.md](../contracts/18-plan.md):128-129 and :152, whose principle selection becomes
    every captured chunk for every Plan request (Decision 7).

  The overall design remains **Proposed design**. [ADR 0034](0034-spec-quality-gate.md) is
  unchanged and its gate isn't declared passed.

## Context

[PLAN01](../../fixes/PLAN01.md) found that the engine could run a Plan workflow without new
engine machinery: the feature steps, the codec, the model-request path and the output writer
exist. The user asked for the smallest end-to-end path first, so that a live Plan set can show
whether a plan built this way is any good. The slice is the path, not Plan.

## Decision

1. **Invocation.** `plan-generation --feature <directory>` and nothing else. The invocation
   takes no reference argument, because Plan reads no reference.
2. **Inputs and gate** (PD4). One stage action reads the published `spec.md`, as exact bytes,
   and the feature's clarification inputs. The run ends `blocked`, before any model call, with
   a typed cause when:
   - `spec.md` is missing, doesn't parse, or has a record with no ID;
   - a form of the specification's questions requests `open`, a deferral included, or can't be
     read as a form;
   - the specification has no record a plan covers, or more than 1,024 to design or more than
     1,024 to verify (one choice set for each list of the answer, Decision 3).

   **Amended 3 December 2026** (user: "plan will always run after spec workflow"; "if a spec is
   incomplete or has unanswered spec clarification is must stop and not execute, this must be a
   preflight and now waste tokens"):
   - **Spec first.** Plan runs only after Spec, in the feature directory Spec published to, and
     this gate is its predecessor gate.
   - **Preflight.** An incomplete specification, or a Spec question with no answer, ends the run
     `blocked` before any model request, so it spends no tokens. No step that makes a model
     request may come before this gate, in this definition or a later Plan one (derived choices
     6 and 7 say what the gate checks and what it counts).
3. **One request.** One `request-model` step. The model writes an approach and one text for each
   covered record: a design for a requirement or a behaviour, a verification for a scenario.
   The record's role in the specification codec (`Kind.role`) decides which, never the model, so
   a statement and the scenario written for it no longer each get both. The request names a
   record by its position among the records of its list, never by path or ID, and an `exact_members`
   restriction makes a missing, repeated or foreign number a rejected answer. A covered record
   is an acceptance criterion, edge case, functional requirement, business rule, user-visible
   outcome or prohibited behaviour. Assumptions, non-goals and entities state no behaviour. The
   request shows the title's value and the story as `spec.md` prints them, as it shows each
   record.

   **Amended 3 December 2026** (user: "action the above recommendations", on the split of the
   row by the record's role and the printed title and story, which
   [PLAN01](../../fixes/PLAN01.md) PD18 records): this replaces a design and a verification for
   every record.

   **Amended 3 December 2026** (user: "implement the typed answer rows by role", on the
   pairing and wrong-kind texts the live Plan sets found, [PLAN01](../../fixes/PLAN01.md) §9): the
   answer is an approach and two lists, `designs` and `verifications`, and the request offers
   the records to design and the records to verify under the same names. Each list numbers its
   items from one, in document order, so the kind of a text is the name of the list it is in,
   and a record carries no mark of its own. A text written for a record of the other kind is a
   row in the wrong list: a missing row in one and a foreign or extra row in the other. This
   replaces one list of rows numbered across the records.

   **Amended 3 December 2026** (user: "remove the principle rows from the plan", because the
   principle files are already in the principles folder, their one authority, and no stage reads
   a row for one; [PLAN01](../../fixes/PLAN01.md) PD8): the answer holds no row for a principle
   file, and the model is given the files as context (Decision 7). This removes the row that
   PLAN01 PD8 added.
4. **Rendering.** The engine renders `plan.md`: the approach, a design section and a
   verification section. Each covered record appears once, in the section of what is written
   for it, exactly as the specification prints it, source lines included, followed by the
   model's text, printed as the amendment below states, one paragraph per line. Records keep
   document order within a section, and a section no record belongs to isn't written. Identical
   input renders identical bytes.

   **Amended 3 December 2026** (user: "amend ADR 0049 Decision 4 for the code spans", on the
   backslash that printed before each backtick of a model's code span in 3 of 6 plans of a live
   Plan set, [PLAN01](../../fixes/PLAN01.md) §9): a line of the model's text ends at a carriage
   return, a line feed or both, as Markdown reads a line, and is printed by the two rules that
   [ADR 0017](0017-incomplete-specification-publication.md) sets for a claim's reading in the
   incomplete `spec.md`, without that view's NFC step. Each inline code span in the line, as the
   shared code-span scan finds it (`markdown_code_spans.pieces`), is written as an engine code
   span of its interior bytes, and every other byte goes through the §23.1 escape table. A
   backtick that no equal run closes is text and is escaped. The scan reads Markdown's own syntax
   and judges no meaning, as [ADR 0036](0036-source-quoted-claims.md) Decision 6 holds of its
   backtick rule. The model's text is plain text (derived choice 5), so a span is display only:
   it carries no identity, is no exact copy, binds nothing and is never a link. This replaces
   Decision 4's first form, which escaped every byte of the model's text, a backtick included.
5. **Publication.** The generic output writer publishes `plan.md`. Its read precondition is the
   clarification inputs and the exact `spec.md` bytes the gate read, rechecked before the
   writer writes, before each file and just before each replace, and a `plan.md` output that
   names no specification is no output. The recheck and the replace aren't atomic, as they
   aren't for the clarification inputs. The policy profile is `core.plan-output@1`.
6. **Shared steps** (amends ADR 0031). The feature-selection steps of the Spec and Plan
   stages (normalize, validate, inspect, resolve paths) have one owner,
   `domain/feature_selection_steps.zig`, and each stage keeps a pass-through wrapper so its own
   file still lists every step. ADR 0031's rule that a step using a port lives in the stage's own
   file holds for every other step.
7. **Principles.** The Plan request carries the project's principle files through the same
   carrier module and the same `carry` as the Spec records request (`specification_principles`),
   each as its text and no path, so the architecture rule on who builds a principle-carrying
   request lists two builders. **Amended 3 December 2026** (PD8): every Plan model request, in
   this definition and a later Plan one, carries every chunk of every captured principle file
   while a run's requests stay well within its token budget (PD8); a narrower binding is decided
   only on a measured set. This replaces the principle selection of
   18-plan.md:128-129 and :152.

### Derived choices

1. **Forms are text.** Plan reads no register, so it can't check a form's engine-owned regions
   or that its answer is an allowed one. A closed form goes to the request as three values,
   found by the form template's own headings and markers (`clarification_form.answered`): the
   question, the options the answer chose among (none for a free-text answer) and the answer
   given. The options go too, because a `select_one` answer is an option key that means nothing
   without them. The engine's headings, its reason for asking and its instruction line don't
   go, and a closed form that holds no question or no non-empty answer, or whose answer region is not one marked region that ends the form, ends the run `blocked`. A form
   edited after Spec accepted it reaches the model as edited (PD4's trade-off). A cancelled
   form, and the audit view Spec writes for a record the engine resolved by authority, hold no
   answer and are left out: the specification already reflects the outcome.
2. **Only `S` forms gate.** A `P` or `T` form is ignored by the gate, and still fails the
   writer's recheck if it changes.
3. **The clarification state is carried, not read.** No plan decision rests on
   `clarifications.json`, but the writer rechecks it and every form, so an unreadable or oversize
   state file, or a form-shaped entry that is oversize or not a regular file, ends the run
   `failed`.
4. **Order of causes.** The gate parses `spec.md` before it looks at a form. A paused Spec's
   incomplete view doesn't parse, so it ends `blocked` as `specification_invalid`, and
   `clarification_open` fires on a complete `spec.md` beside an open form, as a hand edit or an
   orphan leaves. An open `S` form that no record names blocks Plan until it is deleted.
5. **Plain text fields.** The model writes bounded strings, so the per-owner text-field
   enum of SPEC01 C23 isn't built for Plan.
6. **The gate checks what Spec published, not that Spec ran.** It reads `spec.md` and the `S`
   forms and never Spec's state, which PD4 keeps Plan from reading. A `spec.md` that parses is
   taken as Spec's output, including one the user has since edited (PD4). The gate runs after
   the feature log activates and before any model request (ADR 0050 Decision 7).
7. **What the gate counts.**
   - **Incomplete.** The view a paused Spec publishes carries a status line under its title
     that the codec rejects, so the gate refuses it as `specification_invalid` (derived choice
     4). The rule doesn't rest on that parse error: an incomplete view that parsed would still
     have to block. The gate has no completeness check of its own today, so the code meets the
     rule through that parse failure alone.
   - **Unanswered.** A question whose form requests `open`, a deferral included, or is closed
     with no answer (derived choice 1). A cancelled question and one the engine resolved hold no
     answer and are not unanswered: the user's words don't say they are, and the specification
     already reflects the outcome. A first answer to a paused run that Spec hasn't accepted yet
     leaves the paused run's incomplete `spec.md` in place until Spec runs again, so it blocks as
     an incomplete specification.
8. **One choice for each list.** Each list of the answer has its own `exact_members` choice over
   its own numbers, so each list is bounded by one choice set (1,024) on its own, and a choice
   says what kind a text is by the list it binds. The gate counts the records of each role,
   so more than 1,024 to design, or to verify, ends the run `blocked` as `too_many_records`.
   A list nothing belongs to (a specification of only scenarios or only requirements) binds
   nothing and admits only `[]` (ADR 0046): its choice has no members and no `exact_members`
   rule, as the disposition request's empty assignment has. An answer with a missing, repeated
   or foreign number in any list, or a list the request doesn't offer, ends `failed` once the
   request's bounded retries are spent; a blank text in an otherwise complete answer ends
   `invalid`.

## Consequences

- **Quality.** Nothing in this ADR says anything about plan quality. A live Plan set, judged by
  rubrics against the previous build, is the only evidence of that.
- **Spec guard.** A request-projection freeze taken before the slice equals one taken after: the
  slice doesn't change Spec's model input.
- **Not built.** Plan state and staleness after publication, discovery and repository facts,
  preset-declared stack rules, `PNN` forms and their pause, model review, approval and
  `plan_review_pending`, the Tasks gate (the first-slice table in PLAN01 §9 lists them with
  their decisions), Plan run measures, and §18.3's principle-consideration unit
  (18-plan.md:174; 09-configuration.md:346). The
  [Plan E2E harness](../harness/e2e.md#live-plan-e2e-test), its rubric, its adjudication and its
  calibration panel are built.
- **Revisited on evidence.** Whether a form's reason for asking should reach the model, and
  whether the audit view's resolution text should, are for a live Plan set to argue.
