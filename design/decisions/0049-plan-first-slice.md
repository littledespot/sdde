# ADR 0049: The first Plan slice

- **Status:** Accepted
- **Date:** 2026-12-02
- **Decision authority:** The user directed the slice to be built ("fully implement the above, do
  not run any e2e tests") and accepted this ADR on 2 December 2026 ("action the following
  suggestions"), which took the three recommendations put to the user: the form text in derived
  choice 1, the audit view in derived choice 1, and the shared steps in Decision 6. Its inputs
  are the user's decisions of 29 and 30 November 2026 in [PLAN01](../../fixes/PLAN01.md) PD3, PD4
  and PD5.
- **Amends:**
  - [18-plan.md](../contracts/18-plan.md) §18.1 for the first slice only, as PLAN01 PD4 lists:
    the inputs, the entry gate, no reference, no `reference-context.md`, no comparison with a
    stored specification.
  - [ADR 0031](0031-stage-actions.md): steps shared by two stages (Decision 6).
  - [§13](../design.md#13-action-catalogue): the six Plan actions, entered in
    [13.2](../contracts/actions/13-02-invocation-stage-gates.md) and
    [13.5](../contracts/actions/13-05-artifacts-rendering-traceability.md).
  - The architecture rule on which request builders carry the principle files (Decision 7).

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
3. **One request.** One `request-model` step. The model writes an approach and one design and
   one verification for each covered record. It names a record by its position among the
   covered records, never by path or ID, and an `exact_members` restriction makes a missing,
   repeated or foreign number a rejected answer. A covered record is an acceptance criterion,
   edge case, functional requirement, business rule, user-visible outcome or prohibited
   behaviour. Assumptions, non-goals and entities state no behaviour.
4. **Rendering.** The engine renders `plan.md`. Each covered record appears exactly as the
   specification prints it, source lines included, and the model's text is escaped, one
   paragraph per line. Identical input renders identical bytes.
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
   carrier as the Spec records request (`specification_principles.carry`), so the architecture
   rule on who builds a principle-carrying request lists two builders.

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

## Consequences

- **Quality.** Nothing in this ADR says anything about plan quality. A live Plan set, judged by
  rubrics against the previous build, is the only evidence of that.
- **Spec guard.** A request-projection freeze taken before the slice equals one taken after: the
  slice doesn't change Spec's model input.
- **Not built.** Plan state and staleness after publication, discovery and repository facts,
  policy descriptors, `PNN` forms and their pause, model review, approval and
  `plan_review_pending`, the Tasks gate (the first-slice table in PLAN01 §9 lists them with
  their decisions), and Plan rubrics, an adjudication record and Plan support in `/evaluate-e2e`.
  The [Plan E2E harness](../harness/e2e.md#live-plan-e2e-test) is built and has run offline only.
- **Revisited on evidence.** Whether a form's reason for asking should reach the model, and
  whether the audit view's resolution text should, are for a live Plan set to argue.
