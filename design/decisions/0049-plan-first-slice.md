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
  0049"): a row for each captured principle file, which Decisions 3 and 4 record, and every
  principle chunk in every Plan request, which Decision 7 records.
- **Amends:**
  - [18-plan.md](../contracts/18-plan.md) §18.1 for the first slice only, as PLAN01 PD4 lists:
    the inputs, the entry gate, no reference, no `reference-context.md`, no comparison with a
    stored specification. Its §18.6 coverage rules (:320-321) too: each covered record has one
    coverage entry, a design or a verification by its role (Decision 3).
  - [18-plan.md](../contracts/18-plan.md) §18.3's principle-consideration unit (:174) and
    [09-configuration.md](../contracts/09-configuration.md) item 8's principle compliance (:346),
    for the first slice only: one row for each captured principle file, without the exact
    citations those clauses name (Decision 3).
  - [ADR 0015](0015-specification-principle-review.md):18-19 and
    [09-configuration.md](../contracts/09-configuration.md):360-362, which name the Specify
    records request as the one request that carries the principles: the Plan request carries
    them too (Decision 7), and shows the model no path (Decision 3).
  - [ADR 0031](0031-stage-actions.md): steps shared by two stages (Decision 6).
  - [§13](../design.md#13-action-catalogue): the six Plan actions, entered in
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
   - the specification has no record a plan covers, or more than 1,024 (one choice set).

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
   record by its position among the covered records, never by path or ID, and an `exact_members`
   restriction makes a missing, repeated or foreign number a rejected answer. A covered record
   is an acceptance criterion, edge case, functional requirement, business rule, user-visible
   outcome or prohibited behaviour. Assumptions, non-goals and entities state no behaviour. The
   request shows the title's value and the story as `spec.md` prints them, as it shows each
   record.

   **Amended 3 December 2026** (user: "action the above recommendations", on the split of the
   row by the record's role and the printed title and story, which
   [PLAN01](../../fixes/PLAN01.md) PD18 records): this replaces a design and a verification for
   every record.

   **Amended 3 December 2026** (user: "accept PD8 and amend ADR 0049", on PLAN01 PD8): the
   answer also holds one row for each principle file the registry captured, numbered on from the
   last covered record in the registry's order, and held by the records' `exact_members`
   mechanism (derived choice 8 says how). The request shows each file's text, never its path. The model writes how the feature meets that
   file and how a reviewer will check it, or why the file doesn't apply. The file stays the one
   authority for its rules: the plan records the feature's answer to it, never its text. The
   toolchain layer is no principle file and has no row, and a project with no principle file
   answers for its records alone. The records and the files together are at most one choice
   set; more ends the run `failed` before any model request, because the request isn't built
   (derived choice 8). This first form cites no chunk or line of a file.
4. **Rendering.** The engine renders `plan.md`: the approach, a design section and a
   verification section. Each covered record appears once, in the section of what is written
   for it, exactly as the specification prints it, source lines included, followed by the
   model's text, which is escaped, one paragraph per line. Records keep document order within a
   section, and a section no record belongs to isn't written. Identical input renders identical
   bytes.

   **Amended 3 December 2026** (PD8): a principle section follows the record sections. Each
   principle file appears once, in the registry's order, as its path under the principles root
   in inline code followed by the model's text, escaped as above; the file's own text isn't printed. A project with no
   principle file has no principle section.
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
   carrier module as the Spec records request (`specification_principles`), so the architecture
   rule on who builds a principle-carrying request lists two builders. **Amended 3 December
   2026** (PD8): the Spec request carries them unnumbered (`carry`), so no record can cite one;
   the Plan request numbers each with its row (`carryNumbered`). Every Plan model request, in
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
   taken as Spec's output, including one the user has since edited (PD4). The gate is the
   definition's first step today, ahead of the feature log's activation; PLAN01 PD11 holds
   whether the log should activate before it.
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
8. **One answer set.** The records and the principle files share one `exact_members` choice,
   records first. A second set for the files would bind an empty member set when a project holds
   no file, which the schema layer rejects. The 1,024-member bound is the sum, so only the
   request builder can check it: the gate runs before the registry is captured and counts the
   records alone. A project whose files would overflow the set ends the run `failed` at
   `build-plan-input`, with `InvalidPlan`, before any model call. An answer with a missing,
   repeated or foreign number ends `failed` too, once the request's bounded retries are spent; a
   blank text in an otherwise complete answer ends `invalid`.
9. **A principle file that changes during the run isn't rechecked.** The rows answer for the
   registry the run captured. The writer's recheck stays the clarification inputs and `spec.md`
   (Decision 5) and a plan keeps no state, so a principle file edited between capture and
   publication goes unnoticed until the next run recaptures (PD4).

## Consequences

- **Quality.** Nothing in this ADR says anything about plan quality. A live Plan set, judged by
  rubrics against the previous build, is the only evidence of that.
- **Spec guard.** A request-projection freeze taken before the slice equals one taken after: the
  slice doesn't change Spec's model input.
- **Not built.** Plan state and staleness after publication, discovery and repository facts,
  policy descriptors, `PNN` forms and their pause, model review, approval and
  `plan_review_pending`, the Tasks gate (the first-slice table in PLAN01 §9 lists them with
  their decisions), Plan run measures, and the exact citations and justified deviations a
  principle row would carry (18-plan.md:174; 09-configuration.md:346). The
  [Plan E2E harness](../harness/e2e.md#live-plan-e2e-test), its rubric, its adjudication and its
  calibration panel are built.
- **Revisited on evidence.** Whether a form's reason for asking should reach the model, and
  whether the audit view's resolution text should, are for a live Plan set to argue.
