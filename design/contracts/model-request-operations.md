# Model-request operation contracts

The stage contracts of one model request.
[ADR 0030](../decisions/0030-engine-owned-model-request.md) owns the `request-model` step, its
one stage list and order, and what stays in YAML; request identity and retained inputs are
[ADR 0012](../decisions/0012-workflow-owned-model-request.md)'s.

Each section below is one fixed **stage** of the `request-model` step: a native binding the
registry holds under that step's entry, which the capability-free kernel orchestrator runs
through a runner-owned child binding. No stage is YAML-selectable, and a definition that names a
stage's action ID as an operation fails to compile. Each section names its stage (the dashed
`Stage` name its events carry) and its action. Each stage's inputs, transitions, ownership,
rejection, cleanup, token accounting and evidence retention are its section's rules.
Preparation (`prepare-request`) is the [§13.4](actions/13-04-model.md) `prepare-model-request`
action's. The request-phase check (`check-phase`) decides whether the request lifecycle
advances, which it does on the initial attempt only. The runaway check and re-send
(`check-runaway`, `build-runaway-resend`) follow
[ADR 0039](../decisions/0039-configured-temperatures-and-runaway-resend.md); protocol
correction (`build-protocol-retry`) is [§22.6](22-repair.md#226-unparseable-output)'s.
Correction and closure stay distinct stages. Retirement (release) stays an explicit YAML step.

## The `request-model` step's data contract

This is the one statement of what the step requires, leaves and drops; other documents point here.
The owner in code is `src/domain/model_request_kernel.zig`.

- **Requires** the request-identity ledger. **Optional**: `model_input_packet`, `json_composition`.
- **Replaces** the request-identity ledger with the successor the stages publish.
- **Produces and leaves current** the four records a step outside the kernel reads:
  `prepared_model_request`, `accounted_model_attempt`, `terminal_provider_operation` and
  `model_payload_schema_result`. With the ledger, these are the five kept keys.
- **Outcomes**: `ok`, `invalid`, `failed`, `cancelled`, each mapped by the workflow.
- **Per-outcome rule.** The runner ends every step with the same engine-owned invalidation of the
  internal keys that are present, whatever the outcome, and the kept keys the stages had
  published by then stay current on every outcome (a request that stops before a stage
  publishes a kept key has none). The internal keys are `assigned_model_request`, `validated_model_request`,
  `assigned_provider_operation`, `invoked_provider_operation`, `provider_authorization_result`,
  `provider_invocation_result`, `provider_invocation_validation_result` and
  `model_envelope_result`. They exist only between stages; no YAML step can require one.
- **Evidence retention.** `provider_authorization_result`, `model_envelope_result`,
  `provider_invocation_result` and `model_payload_schema_result` are recorded-retention keys, like
  `provider_invocation_validation_result`. Ending the step drops the first three from the current
  envelope, and a correction replaces the payload result; the E2E harness reads every attempt's
  evidence from the recorded history, so a corrected or re-sent request that ends `ok` still reports
  each earlier provider stop, protocol rejection or schema rejection with its own call and origin.
- **Retry limit.** `retry-limit` is a required parameter of the step, which declares no deadline;
  `0` permits only the initial attempt and its runaway re-send. At most 3 retries, so four
  attempts, each of which may also take its one runaway re-send (up to eight provider calls, see
  Allowance): a request that does not pass in four attempts will most likely fail. The
  operation's descriptor, the parameter's range and the attempt-accounting stage's descriptor each
  declare this one maximum (`maximum_retry_limit` in the owner above), the registry admits the
  kernel entry only with it, and the compiler rejects a larger `retry-limit`.
- **Allowance.** The step counts once toward the step ceiling. Its stages are bounded by
  2 x (1 + `retry-limit`) provider calls: each attempt, correction or not, plus its one runaway
  re-send ([ADR 0039](../decisions/0039-configured-temperatures-and-runaway-resend.md)), which
  attempt accounting reserves with its own count, one per attempt, outside `retry-limit`. The
  attempt-accounting stage refuses the entry past that bound as a retry exhaustion that names the
  stage. Separately, every `request-model` step's retry authority, including each attempt's
  re-send, counts in the compiled retry-derived execution allowance: the finite ceiling
  [§6.3](06-pipeline-nodes.md) item 7 asks of a cycle through the step. An ordinary-scope request
  that a workflow revisits for another stage run, unit owner, model operation or purpose starts a
  new request assignment, which restarts the attempt count, so across such visits only that
  allowance, native iteration and the workflow token budget bound it; a revisit under the same
  assignment continues its count and ends at the retry limit.
- **Events.** Every event of a stage names the stage (its dashed `Stage` name in `step_id`). The
  step's own start and end events name none, except that a failed end names the stage that ended
  the request. Retry exhaustion names the step and the stage.

## Accounting integration

The attempt-accounting stage (`advance-attempt`, action `advance-model-attempt-accounting`)
consumes the prepared request. Its registered contract declares the step's `retry-limit` and its
accounting permission, which the compiler retains; YAML never authors it.

- The runner supplies read-only ledger snapshots and initial/retry classification,
  validates the proposed transition, and publishes sealed `accounted_model_attempt`
  evidence from the applied record together with the envelope delta.
- The runner owns retry counts, in the counting scopes of
  [§22.7](22-repair.md#227-repair-retry-limit-and-escalation). Retry authority names the
  `request-model` step, not this stage or the request origin. Request ordinals never become a
  second retry counter or reset history.
- This stage is the sole attempt limit on the correction path. The protocol-retry builder
  only prepares a corrected request from retained original inputs and the latest rejection;
  exhaustion is the terminal rejection [§22.6](22-repair.md#226-unparseable-output) describes.
- Consumers retain the original request and must invalidate consumed attempt evidence
  before a YAML retry revisits the `request-model` step.
- Foreign or stale evidence and a second initial attempt cannot reset an existing
  request's accounting.
- The attempt and provider-operation ledgers share the request's fresh execution
  identity and have one cleanup owner; they are destroyed with the execution.
- Rejected deltas publish neither accounting changes nor attempt evidence.
- No provider call, lifecycle advancement, lease preparation or token charge is hidden
  in this stage.

## Operation assignment integration

- The parameter-free assignment stage (`assign-operation`, action `assign-provider-operation`)
  consumes the same prepared request and applied attempt; the existing lifecycle action proposes
  one inference assignment.
- The runner validates the exact retained request/attempt/binding/input association and
  current revisions, then publishes the immutable ledger successor and sealed
  `assigned_provider_operation` evidence, which retains the operation and request owners,
  from the applied canonical record with the envelope delta.
- Rejected deltas publish neither; consuming evidence does not remove an open operation.
- No authorization preparation, API call, retry, token charge or persistence is
  implicit; later lifecycle phases are the stages below.

## Authorization preparation integration

- The authorization stage (`prepare-authorization`) uses the existing
  `prepare-provider-operation-authorization` action and runner-private lease table. It takes
  no parameters, and a `request-model` step that declares `timeout-ms` fails compilation. The
  deadline is the bound catalogue entry's required `requestTimeoutMs`
  ([§9](09-configuration.md)); the runner binds it to the exact retained request,
  attempt, assignment, model and input, and to every provider operation of that
  request, including protocol corrections.
- The runner derives one absolute monotonic deadline, allocates the existing private
  lease slot and validates exact result correlation before publication.
- The separately policy-permitted `provider-authorization` port can prepare only from
  preloaded state, without I/O, refresh or a model call.
- Its sealed result retains only an opaque lease reference or closed
  failure/cancellation facts.
- The runner validates publication and consumers, releases rejected/expired leases and
  destroys remaining capabilities at execution cleanup.
- No additional ledger, persisted handoff, implicit retry or token charge is introduced.

## Request invocation-state integration

- The request invocation-state stage (`advance-request`) is the
  `advance-model-request-lifecycle` action with the fixed `transition: invoked` the kernel
  supplies. It runs only when the request-phase check routes to it.
- The existing action creates the immutable `assigned -> invoked` successor; only
  validated runner publication makes it current.
- Request-ledger replacements are checked at their shared boundary: assignment and
  lifecycle changes cannot impersonate each other, skip revisions or change another
  request.
- The runner retains the exact applied snapshot while all
  request/binding/resource/attempt/lease references stay unchanged.
- Prepared authorization is required and rechecked; cancellation or rejected publication
  leaves the prior ledger current.
- The provider operation stays assigned and no API call, token charge, new limit or
  persistence occurs. Request terminalization and the provider call are later stages.

## Provider-operation invocation-state integration

- The provider-operation invocation-state stage (`advance-operation`) is the
  `advance-provider-operation-lifecycle` action with the fixed `transition: invoked`, for one
  assigned operation under an already-invoked request.
- The runner supplies the existing prepared lease's original deadline, checks the exact
  transition and authorization before publication, then publishes sealed
  invoked-operation evidence and invalidates assignment evidence together.
- The evidence references the canonical invocation and retains its owners.
- Failed, expired, cancelled, foreign, stale, duplicate or deadline-altered inputs
  reject without publication.
- The lease is not consumed here; the inference stage performs the call. Observed
  completion and pre-call termination are later stages.
- No additional capability, timeout, retry, token charge, persistence or recovery
  mechanism is introduced.

## Inference integration

- The inference stage (`invoke-model`, action `invoke-model`) consumes the same request,
  applied attempt, invoked operation and single-use lease without selection parameters.
- It performs one interface call and retains its untrusted observation or cancellation.
- The runner uses the shared association/usage validator and existing token ledger,
  accounting before result publication, cancellation or deadline rejection.
- Allocation for bookkeeping is done before the call, without token reservation or a
  size limit.
- Typed budget rejections reach the workflow caller and CLI; no YAML edge can bypass
  them.
- Complete, stopped, failed and cancelled results stay distinct.
- Decoding, terminalization and retries are not hidden inside invocation.
- Native composition requires an explicitly bound provider; fake implementations remain
  test-only.

## Observation validation integration

- The observation-validation stage (`validate-observation`, action
  `validate-provider-invocation-observation`) is parameter-free and pure.
- It consumes the retained raw result and exact request/attempt/invocation inputs; the
  runner supplies the current call association without an authorization lease or
  operational capability.
- The existing validator alone proves association, usage consistency and UTF-8 safety.
- The result retains the existing immutable request and response values, keeping
  borrowed evidence valid without copying content.
- Complete, stopped, provider-failed, rejected and cancelled results stay distinct.
- Only complete evidence exposes decoder input.
- No token reconciliation, decoding, schema validation, retry or terminalization is
  implicit.

## Response admission: decoding and payload-schema validation

The response-admission stage (`admit-response`, action `admit-model-response`) decodes and
schema-validates in one parameter-free pure binding; there is no separate decode or schema
stage. It consumes the current request ledger, prepared request and sealed observation. The
decoder (`model_envelope.decode`) and the schema validator (`model_payload_schema.validate`) are
domain functions that only this stage calls.

- **Decoding.** Only the complete branch of the sealed observation is parsed, once, through the
  existing decoder, which retains the source value with the owned tree. Syntax rejection, after
  the sole [§22.6](22-repair.md#226-unparseable-output) prefix normalization, returns typed
  `InvalidModelEnvelope` as `invalid`. Stops, failures, observation rejection and cancellation
  are forwarded unchanged without parsing.
- **Schema validation.** The existing validator alone checks that exact decoded candidate
  against its original retained selected schema. The owned result retains the source,
  publishing schema-valid evidence or a closed schema rejection; non-decoded protocol, provider
  and cancellation facts pass through unchanged. Consumers cannot substitute a schema or reuse
  foreign evidence. Schema validity stays distinct from semantic correctness and commit
  authority.
- **Outputs.** Shared result owners publish the existing envelope and payload keys together;
  payload evidence retains the exact envelope and original observation. The shared
  registered/compiled contract permits exactly this output pair with the decoder prerequisites
  and existing pure-response restrictions; other response operations retain their
  single-output contracts. The stage has one delta-application/cancellation boundary: failure
  before publication releases both values, and current-authority dependencies remain required.
- **Distinct outcomes.** Syntax/schema diagnostics and non-complete outcomes remain distinct,
  with two exceptions that admit with no candidate. A provider `output_limit`
  stop is mapped here, not by the decoder: a first runaway (valid usage, on an attempt that is
  not a re-send) admits as `invalid`, and a runaway on a re-send admits as `failed` with
  `RunawayRepeated`
  ([ADR 0039](../decisions/0039-configured-temperatures-and-runaway-resend.md)). The approved
  missing-final-answer case admits as `invalid` only when sealed observation evidence
  establishes `missing_final_text`, valid association and known usage; it takes the same
  protocol correction ([§22.6](22-repair.md#226-unparseable-output)).
- No new identity, schema selection, byte limit, copying of content, provider call, retry,
  accounting, token charge, lifecycle transition, semantic authority or runtime coordinator is
  introduced. Correction and closure are the next stages of the same step.

## Provider-operation completion integration

- The completion stage (`complete-operation`) is a parameter-free binding of the existing
  lifecycle action (`complete-provider-operation`).
- It requires the prepared request, current request ledger, applied attempt, invoked
  operation and validated observation result.
- Complete output, provider stops and failures supply their exact terminal facts;
  cancellation without delivery evidence retains `accepted_or_unknown`.
- Rejected observation evidence cannot authorize completion.
- No workflow value can assert an outcome or delivery disposition.

- The runner checks the exact proposed fact and outcome, then publishes a sealed view of
  the canonical terminal record and invalidates invocation evidence in one application.
- It reuses the existing ledger and lease cleanup; response owners and token accounting
  do not change.
- Stops/failures stay `failed` and cancellation stays `cancelled`; provider completion
  proves no payload, logical request or workflow success.
- Completion precedes decoding, whose dependencies retain the original evidence.
- A runtime/budget rejection abandons execution without inserting a hidden completion
  step.

## Pre-call operation termination integration

- The pre-call termination stage (`terminate-operation`) is a parameter-free binding of the
  existing provider lifecycle action (`terminate-provider-operation`), reached when
  authorization preparation fails or is cancelled.
- It consumes the request ledger, prepared request, applied attempt, assigned operation
  and retained authorization result.
- A failure becomes `preparation_failed` with unchanged facts; cancellation becomes
  `cancelled(not_sent)`.
- The existing authorization validator owns failure association, delivery and retry
  consistency.
- Prepared authorization is rejected.

- The runner shares terminal publication with observed completion, using an exact
  assigned or invoked source.
- It validates the source, proposed terminal fact and outcome before publishing the
  successor and sealed terminal evidence together with assignment invalidation.
- Missing/foreign/stale/duplicate evidence and forged deltas reject without mutation.
- Consumers may retain authorization facts against exactly one current lifecycle phase,
  including terminal, without a clock for non-prepared outcomes; prepared lease checks
  are unchanged.

- The original result and request/attempt remain intact.
- Existing lease cleanup destroys backing once; no provider call, token charge, retry,
  persistence or logical-request transition is introduced by this stage.
- Request closure is the pre-call closure stage below.
- Runtime cancellation abandons execution without a hidden stage.

## Logical-request closure integration

- The closure stage (`close-request`, action `complete-model-request`) is a parameter-free
  binding of `AdvanceModelRequestLifecycleAction`.
- It requires the current request ledger, prepared request, applied attempt, canonical
  terminal provider-operation evidence and retained payload-schema result.
- Every associated provider operation must be terminal before the runner can publish one
  direct `invoked -> terminal` request ledger successor.
- Response owners and actual-token accounting remain unchanged.

- Schema-valid evidence closes this request as `accepted` with `ok`; this accepts only a
  candidate, not semantics, user approval, commit or workflow success.
- Protocol/schema rejection closes as `failed` with `invalid`; provider stops or
  failures close as `failed` with `failed`; cancellation stays `cancelled`. An
  `output_limit` stop first admits as `invalid` and takes its one re-send through the
  runaway check and re-send stages
  ([ADR 0039](../decisions/0039-configured-temperatures-and-runaway-resend.md)); only a
  runaway on the re-send closes as `failed`.
- The original detailed evidence is retained.
- Closing invalid content does not assert retry exhaustion; correction exhaustion is the
  runner's terminal rejection ([§22.6](22-repair.md#226-unparseable-output)).
- Unsupported terminal reasons cannot be supplied as parameters.

- Missing, foreign, stale, duplicate, open-operation or forged reason/outcome evidence
  cannot replace the ledger.
- The runner independently validates the successor and retains the exact published
  snapshot, without a second ledger, capability, call, lease renewal, token charge or
  persistence.
- Pure closure needs no remaining token budget or unexpired provider deadline; runtime
  cancellation still abandons execution without inserting a hidden closure stage.

## Pre-call logical-request closure integration

- The pre-call closure stage (`terminate-request`, action `terminate-model-request`) is a
  parameter-free binding of `AdvanceModelRequestLifecycleAction`.
- It requires the current request ledger, prepared request, applied attempt, terminal
  operation and retained authorization result.
- The existing authorization validator checks exact identity and matching terminal
  facts.
- Failure closes an assigned request as `not_invoked_authorization_failure` or an
  invoked request as `failed`; cancellation closes either as `cancelled`.
- Its outcomes are `failed` or `cancelled`; prepared authorization cannot authorize
  closure.

- Every associated operation must be terminal.
- The shared runner replacement validator rejects missing, foreign, stale, duplicate,
  inconsistent or forged evidence before publishing the direct request-ledger successor.
- Original evidence ownership, lease cleanup and token accounting are unchanged.
- No response, capability, live lease, clock, provider call, retry or persistence is
  added.
- Runtime abandonment never inserts this stage or infers workflow success.
