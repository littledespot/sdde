# Live Spec E2E test

The checked-in [greeting](../../test/e2e/wf-001-hello-world/node-vitest/workflow.case.json),
[loan-renewal](../../test/e2e/wf-002-loan-renewal/workflow.case.json) and
[loan-renewal-conflict](../../test/e2e/wf-003-loan-renewal-conflict/workflow.case.json)
cases have separate sources and rubrics and share one engine configuration and provider
catalogue. To run one live case from the repository root:

1. Review the case's explicit generation selection. The shipped cases select
   `anthropic` / `claude-haiku-5-5` in every slot
   ([ADR 0029](../decisions/0029-bedrock-model-families.md)), with native JSON Schema
   output and low reasoning for Spec generation and repair. Their `.sddtoolkit.json` sets
   `temperature` `0.1` and `temperatureRunawayRetry` `1`, which the Anthropic binding
   does not send ([ADR 0039](../decisions/0039-configured-temperatures-and-runaway-resend.md)).
   Set the credential under [Environment setup](#environment-setup).
2. Obtain explicit user approval for this run ([Launcher behavior](#launcher-behavior)).
3. Run the launcher with an explicitly selected case:

   ```sh
   ./scripts/e2e-spec.sh --case test/e2e/wf-001-hello-world/node-vitest/workflow.case.json
   ```

   The equivalent direct build command is:

   ```sh
   zig build e2e-spec -- --case test/e2e/wf-001-hello-world/node-vitest/workflow.case.json
   ```

4. Inspect the [retained results](#retained-results). The harness makes no judge call;
   `/evaluate-e2e <run>` adjudicates the published specification against the case rubric
   ([Rubric assessment](#rubric-assessment)).

### Launcher behavior

These rules apply to every live harness command (`e2e-spec`, `e2e-plan`, `e2e-call` and
`provider-compatibility`) and to its `scripts/*.sh` launcher.

- A live invocation makes billed API calls; there is no mock mode. Each needs its own
  explicit user approval naming it ([AGENTS.md](../../AGENTS.md#testing-expectations)).
  Configuration, credentials, `--live`, an earlier approval and approval to implement or
  test a command offline never authorize one.
- Selectors are explicit repository-relative paths (`--case <path>`, `--run <path>`).
  There is no default case and no latest-run selection.
- The shared [live-test cost policy](../../test/harness/model_cost_policy.zig) permits
  only the named tuples in
  [ADR 0029](../decisions/0029-bedrock-model-families.md#live-test-cost-policy), each for
  its named uses. Preflight checks every configured generation slot, or a diagnostic's
  effective binding, before reading credentials or starting the workflow. Any other
  provider, model or alias rejects; no target is substituted.
- `--help`, building and offline verification make no provider calls, and building or
  testing the harness never opts into a live run. [§28](../contracts/28-testing.md)
  disables model connections in automated tests and smoke subprocesses and keeps live
  steps out of every test and verification step's dependencies.
- The scripts require the pinned Zig compiler and locate the checkout from their own
  path. For a live invocation each loads the checkout's optional `.env.e2e`; `--help`
  does not source it. The file replaces values for the names it exports, including a
  stale exported value; if it is absent, the script uses caller-injected variables.
- A direct `zig build` command or executable uses the caller's environment, for example
  after `. ./.env.e2e`. No executable loads an environment file.
- Captured and returned bodies are untrusted diagnostic data, never workflow authority.

## Test one captured call

`e2e-call` is a development diagnostic. It sends one captured generation call from an
explicitly supplied prior E2E run with an explicit registered model and reasoning effort;
`e2e-spec` remains the generation and publication path. Its approval also names the
repeat count ([§28.8](../contracts/28-testing.md#288-model-conformance-comparisons)).

```sh
./scripts/e2e-call.sh \
  --run 'zig-out/e2e-spec/<UTC-date-time>-<unique-id>' \
  --workflow spec-generation \
  --call 1 \
  --model openai.gpt-oss-20b-1:0 \
  --reasoning-effort low \
  --repeats 3
```

`zig build e2e-call -- ...` takes the same arguments.

- `--run` names an actual retained run directory.
- `--workflow` is the captured workflow ID; the supplied Spec definition uses
  `spec-generation`.
- `--call` is the positive physical call ordinal in the selected run, not a YAML step
  number.
- `--reasoning-effort none` explicitly omits reasoning effort; other values must be
  supported by the selected model.
- All five selectors are required. `--repeats` is an optional positive count and
  defaults to `1`.
- `--edit <file>` optionally names a repository-relative closed JSON file,
  `{"content":[...],"schema":"..."}` in the captured `context.json` content shape, that
  every repeat sends instead of the captured content and schema: the debugger's modified
  replay ([ADR 0019](../decisions/0019-single-request-debugger.md)), validated by the
  same canonical schema compiler and provider serializer before any call. Provider, model
  and settings stay as selected; the report records the edit file's SHA-256.

The selected run must retain its project/configuration, generation context and
request, and a complete current-format debug/trace request capture. Missing,
ambiguous, redacted or inconsistent captures reject before dispatch. Current
workflow sources cannot replace missing historical request data. The captured call's
provider family selects the credential ([Environment setup](#environment-setup));
evaluator settings are not required.

The selected model must resolve through the selected run's retained provider
catalogue and the current registered model-binding contracts. The diagnostic
creates an ephemeral in-memory binding: it inherits the captured provider and takes
the selected model's configuration from the catalogue (Bedrock: Region, family,
maximum output and deadline; Anthropic: maximum output and deadline). Captured
inference controls are preserved. Unsupported combinations reject before
dispatch; no model or control silently falls back. The effective binding passes the
cost policy before the credential is read. A retained catalogue must satisfy the
current catalogue contract, including `requestTimeoutMs`
([ADR 0030](../decisions/0030-engine-owned-model-request.md#request-deadline)).
Captures with incompatible temperature controls reject; the command does not rewrite
those controls or add catalogue entries. The capture and its configuration remain
unchanged. Browser exact and modified replay keep their own model/settings
restrictions (ADR 0019).

The launcher reuses the canonical encoder and decoder of the captured provider's
family: Bedrock Converse or the Anthropic Messages API. For Bedrock the catalogue
entry's compiled family ([ADR 0029](../decisions/0029-bedrock-model-families.md)) fixes
the provider-specific `additionalModelRequestFields`; supported common controls use
`inferenceConfig`. Complete engine validation still applies. No model-name prefix
selects a serializer or grants a capability.

Each dispatched repeat makes exactly one provider request. There are no automatic
retries, repairs, upstream nodes, workflow continuation, publication or evaluator
calls. Repeats are independent diagnostics against the selected captured request, or
its `--edit` replacement. Transport failure, cancellation or storage failure stops the
remaining repeats; the report records the completed count and incomplete result. A
failed exchange is never retried to fill that count.

Each invocation retains dated `report.json` (`call-diagnostic-report/v3`) and
`report.md` beneath `zig-out/e2e-call/<UTC-date-time>-<unique-id>/`, with immutable
debugger request and available response records linked to the source call. Reports
expose protocol and schema inspection, provider outcomes and actual usage, and each
trial's response structure, read by the [run measures](#run-measures)' owner: records
by kind, the entities decision, an extraction outcome and its claims by category, and
fragments objects. Structure counts closed kinds, never prose. Semantic validation and
rubric quality assessment are **not assessed**. A schema-valid response does not
establish workflow success, publication, semantic correctness or complete E2E
acceptance. Compare every requested repeat, including failed exchanges.

## Test one fresh provider exchange

`provider-compatibility` prepares the first model request of an explicitly
selected case through the production configuration, workflow compilation, request
preparation, authorization, provider and capture owners. It needs no prior E2E run or
debugger capture. The first request depends on the selected workflow; the supplied
Spec case normally starts with reference extraction. The command measures the
provider boundary, not record-generation quality.

```sh
zig build provider-compatibility -- --case <case> --live
./scripts/provider-compatibility.sh --case <case> --live
```

`--live` is the explicit dispatch opt-in. Only `TEST_AWS_BEARER_TOKEN_BEDROCK` is
needed for the selected model; no judge credential or evaluation request is used.

Configuration preflight requires complete `trace` or `debug` capture and checks
every configured slot against the cost policy and the frozen GPT-OSS-20B binding
before credential access. Production preparation validates the catalogue and
selected request; the send boundary independently checks the frozen binding/settings
before transport. The allowed binding is
`aws-bedrock / openai.gpt-oss-20b-1:0 / ap-southeast-2`, with native JSON Schema,
low reasoning and the configured temperature `0.1` (`1` on a runaway re-send). Each
request sends the catalogue's recorded model maximum and no smaller allowance
([ADR 0011](../decisions/0011-provider-owned-request-limits.md#model-maximum-output)).
The frozen-protocol fixture configuration selects exactly these slot controls and
passes preflight; the shipped case configuration selects Claude and does not. A
drifted slot control rejects with `FrozenBindingRejected`. Any supplied reasoning
remains separately captured diagnostic data. No historical request is retargeted and
no alternative model is substituted.

The transport permits **at most one physical inference send**. The attempt is
charged at the send boundary, so a transport failure does not permit a replacement
request. After that exchange the runner stops through a typed cancellation,
preserving any original rejection; another dispatch is rejected before transport.
Supplied usage from the observed exchange is retained before the stop.
Cancellation, missing usage, malformed output and provider failures remain explicit
outcomes. There are no retries, repairs, rubric calls, workflow artifact publication
or workflow completion. Production workflow outcome and provider-compatibility
status are reported separately. Before any invocation/step executes, typed compiled
output/replacement keys and side-effect policy are checked for publication
capability. A publication-capable child stops at `publication_prohibited`, even
before the first exchange.

Each invocation retains `report.json` (`provider-compatibility-report/v4`) and
`report.md` beneath `zig-out/provider-compatibility/<UTC-date-time>-<unique-id>/`.
The report links available immutable request/response captures and records the
revision, exact model/settings, request/response identity and bytes, protocol and
schema checks, stop reason, actual usage, physical sends and any provider-supplied
reasoning.

- Unknown actual consumption is `total_actual_tokens: null` with
  `usage_complete: false`; `total_accounted_tokens` separately preserves native
  accounting.
- The report distinguishes `compatible`, `incompatible`, `inconclusive`,
  `input_invalid` and `harness_error`; missing evidence cannot produce a compatibility
  pass. HTTP rejection alone is inconclusive because credentials or service
  availability may be responsible.
- Read-only inspection reconstructs the canonical request and joins exact
  request/response bytes and native identities with the trace's closed transport
  outcome and production accounting metadata. The transport outcome owns HTTP
  status/request ID when the native prompt archive has no HTTP status.
- Request and response SHA-256 values retained from the trusted transport observation
  bind external readback to the observed bytes and reject substitutions. These are
  diagnostic byte identities, not engine state or predecessor authority.
- Bodies retained from interrupted or uncertain delivery remain inconclusive without
  candidate validation or invented usage. Reasoning signatures/redacted blocks remain
  opaque and never become source or workflow authority.
- Semantic quality and useful publication are not assessed. A compatible first
  exchange qualifies only that observed request/settings; it does not qualify every
  workflow request shape or establish complete E2E acceptance.

## Environment setup

1. From the repository root, create the optional local credential file:

   ```sh
   cp -n .env.e2e.example .env.e2e
   chmod 600 .env.e2e
   ```

2. Fill [.env.e2e.example](../../.env.e2e.example)'s declared values in the
   Git-ignored `.env.e2e`. Never put credentials in tracked configuration or
   command arguments.
3. Set the key of each provider family the selected slots, or the captured call, use:
   `TEST_AWS_BEARER_TOKEN_BEDROCK` for `aws-bedrock`, `TEST_ANTHROPIC_API_KEY` for
   `anthropic` (`test/harness/environment.zig`,
   [ADR 0028](../decisions/0028-anthropic-messages-provider.md)). No other family's key
   and no production variable stands in. E2E reads no `TEST_EVALUATION_*` selection;
   those variables configure only the standalone
   [supplied-spec evaluator](evaluator.md#run).
4. For direct build commands, load the file in the invoking shell:

   ```sh
   . ./.env.e2e
   zig build e2e-spec -- --help
   ```

- Already-running processes retain their original environment; CI may inject the
  variables directly.
- The production executable neither loads the file nor consumes `TEST_` variables.

## Execution and quality assessment

For a first-call HTTP 403 with an API-key authentication message, inspect the
retained `response.json` and correct the selected family's key in the credential
source above. Authentication/authorization failures are terminal; JSON correction
cannot repair credentials. No model answer means no evidence yet about schema
conformance.

- The harness captures the case's declared inputs and copies them into one new, isolated
  project (a case's second leg starts from a copy of its first leg's project instead).
- It shares `composition/root.zig.Runtime` with the CLI for adapter construction,
  bindings and cleanup, then runs one ordinary invocation through production bootstrap,
  provider catalogue validation, request preparation, authorization, HTTPS transport, YAML
  transitions, deterministic validators and publication.
- Generation uses the model slots the case's `.sddtoolkit.json` selects.
- The harness supplies a validated credential snapshot to the shared runtime. The CLI
  supplies its environment, read only after model-binding validation. The runtime owns
  snapshot cleanup; neither path copies test credentials into production variables.
- Fixture checks and evidence tracing wrap the existing invocation bindings. The harness
  does not construct a second production runtime or choose model responses or graph edges.
- In-process checks and packaged CLI smoke checks retain their separate entry boundaries.
- The selected case supplies the workflow, feature and reference selectors. A Spec case
  exercises Specify; Plan, Tasks and Implement need their own workflow cases.
- The copied resources are declared test inputs, not production source-tree fallbacks.
  The engine and adjudication read the same captured reference.
- After successful generation, the harness reads the specification actually published by
  that invocation and retains those exact bytes, with the captured sources and rubric,
  as `evaluation_inputs` in `report.json` for adjudication ([R8](acceptance.md)).
- The case rubric must declare an acceptance threshold. A rubric without one could
  never be accepted, so the run stops before generation with `threshold_unconfigured`
  and `ACCEPTANCE_THRESHOLD_UNCONFIGURED`.

- Generation sends the model's documented maximum output from its catalogue entry
  (16,384 for GPT-OSS-20B, as Bedrock `inferenceConfig.maxTokens`, and 128,000 for
  Claude Haiku 5.5), never a smaller allowance. Provider-owned response limits still
  apply, and every provider stop is logged with its reason
  ([ADR 0011](../decisions/0011-provider-owned-request-limits.md#model-maximum-output)).
- The engine accounts every inference, including correction, once against one
  execution budget. Provider reasoning counts toward output usage; the engine accounts
  actual reported tokens separately from provider quotas.
- Bedrock generation, diagnostics and the standalone evaluator share the Converse
  codec. Native JSON Schema is the only response mode. GPT-OSS-20B's `gpt-oss` family
  ([ADR 0029](../decisions/0029-bedrock-model-families.md)) sends the selected reasoning
  effort and the configured temperature. Registration does not establish live
  compatibility or semantic quality.
- Every generation call uses the engine's short [universal JSON framing
  instruction](../decisions/0014-universal-response-format-guidance.md), which the
  serializer emits once, including retries; workflow templates retain only
  task-specific guidance. The actual emitted instruction is retained in each call's
  `request.json`. Closed schemas and strict response validation remain independent of
  whether the model follows that instruction.

## Case and publication contract

- The closed `spec-e2e-case/v6` declares workflow/feature/reference selection,
  configuration, explicit file mappings, empty directories, both expected artifact
  kinds (`specification` and `clarification_state`), `expected_outcome`, `answers` and
  `evaluation_case`. It carries no judge configuration.
- `expected_outcome` is `publication`, `clarification` or
  `clarification_then_publication`. `answers` is empty except for a case that expects
  `clarification_then_publication`, which declares exactly one answer: the key of the
  option the user chooses on the form its first leg raises that offers it.
- A case that answers a form runs two legs in one launch, each its own run directory
  and report:
  - The first leg is an ordinary run that must end `needs_user` (its report expects
    `clarification`) with exactly one open selection form that offers the answer's key.
    It may hold other open forms, which the answer leaves as the first leg left them.
  - The second leg starts only then, from a copy of the first's retained project with
    that form closed (its key in the answer region and `requestedStatus: closed`)
    written over it. It is an ordinary run that must publish (its report expects
    `publication` and names the first in `continued_from`). The first leg's project
    stays unchanged evidence.
  - The second leg's project therefore holds the first leg's engine run beside the one
    it added, and every reader of the second leg takes only the run it added. A
    `continued_from` that names no run directory, names the run itself or names a first
    leg not beside it is an error, never an empty set.
  - The answer is the user's input, written by the launcher as the user would, and
    running the second leg is the act of accepting it under the invoking account
    ([ADR 0025](../decisions/0025-clarification-answer-authentication.md)). It is no
    model output and no scripted provider response.
  - A first leg that paused on no single form that offers the key ends the launch with
    its report `answer_unavailable` and a diagnostic: an unmet criterion, reported with
    no retry, no rewording and no form chosen beyond the one that offers the key.
    `NO_CLARIFICATION_STATE`: the first leg published no clarification state.
    `ANSWER_FORM_COUNT`: no form is open, or more than one open selection offers the
    key, so the harness makes no choice among them. `ANSWER_NOT_OFFERED`: forms are
    open and no open selection offers the key.
  - The other open forms are no guarantee that the second leg publishes: the engine
    closes the form of a conflict an applied answer dropped (ADR 0025), and a form it
    leaves open pauses the second leg, which is then reported as that leg's own result.
  - One approval covers both legs of one launch, and a launch counts as one attempted
    workload, judged on its last leg. [R8](acceptance.md#accepted-policy) owns each
    leg's acceptance.
- The evaluation case names source documents and a rubric. Every selected reference
  must map exactly once to an evaluation source.
- Unknown or duplicate fields, unsafe paths, symlinks, destination collisions and
  pre-seeded feature output reject.
- Scripted provider responses and expected specifications are not case inputs.

- The harness requires an `ok` workflow outcome, runner-observed publication and both
  readable, nonempty artifacts: the specification and the clarification state. A missing
  artifact is named by its kind.
- Each file must match the bytes prepared for that publication. A stale file, partial
  publication or in-memory candidate cannot satisfy the check. This checks artifact
  identity, not semantic quality.
- Only the engine's registered writer publishes output; the harness never exports or
  renders candidates to manufacture a specification.
- A run the user's own `cancel` ended publishes the clarification state only, beside its
  forms ([ADR 0025](../decisions/0025-clarification-answer-authentication.md)).
  The oracle reports it as `workflow_cancelled` and inspects no publication, as for any
  cancelled run.
- A failed run that publishes a failed incomplete specification
  ([ADR 0041](../decisions/0041-failed-run-incomplete-publication.md)) still fails the
  case. The report records the published incomplete set as `incomplete_publication`
  (the artifacts written: `specification`), beside its failed step and diagnostic, and
  the run retains its bytes in `project/` for inspection. Like ADR 0017's pending view,
  it is not scored. The member stays null until ADR 0041 is implemented (SPEC01 E0).

### Rubric assessment

- The rubric assesses semantic quality, and only [R8](acceptance.md) adjudication of the
  retained report has acceptance effect.
- A readable poor specification is retained unchanged after the engine's own gates
  accept it. There is no harness semantic prefilter or retry-until-good loop.
- Scores do not resolve clarifications or authorize publication.
- Mechanical validation of a judgment is not proof that its semantic assessment is
  correct; the Hello World rubric is an uncalibrated draft
  ([evaluator](evaluator.md#initial-rubric-and-calibration)).
- The [`/evaluate-e2e`](../../.claude/skills/evaluate-e2e/SKILL.md) Claude Code skill
  reads a retained run, scores the captured specification against its rubric with line
  citations, and traces each defect to the generation call, prompt and engine stage
  that produced it, writing under the Git-ignored `evaluations/` directory. Its rubric
  scores become the run's adjudication record; its causal attributions stay
  hypotheses backed by cited evidence, not proof.

## Retained results

```text
zig-out/e2e-spec/<UTC-date-time>-<unique-id>/
  case.json       # exact selected workflow case
  inputs.json     # captured configuration/resources/source/rubric
  report.json     # generation result and captured adjudication inputs
  report.md
  events.jsonl    # ordered production step outcomes and diagnostics
  build-inputs.json # allowlisted build sources and reconstruction status
  evidence/
    generation/call-000001/
      context.json       # request origin, attempt, prompt/input and schema
      request.json       # serialized provider request body
      response.json      # received provider response body, including invalid data
      model_output.txt   # complete final text when the provider exposes one
      outcome.json       # transport result and response metadata
  project/
    ...declared inputs and actual engine output...
```

- The timestamp uses `YYYY-MM-DDTHH-MM-SSZ`; the unique suffix separates concurrent
  runs.
- Output paths come from validated project configuration.
- Reports are reserved before API calls.
- Captured inputs and the isolated project are retained on failure; input capture
  failures can leave only the case and failure report.
- Known test credentials are redacted from captured bodies; authorization headers and
  environment maps are excluded.
- Evidence files are created exclusively with owner-only access and flushed as each
  exchange is observed.
- Every attempt gets its own directory; a retry cannot overwrite the rejected response.
- No response file is invented when the transport did not return a body, and no
  final-text file is invented for an unavailable or rejected provider result.
- Interruption, incomplete network reads, allocation failure or a failed evidence write
  can leave incomplete artifacts.
- Evidence write failures fail the E2E run; they cannot produce a successful quality
  result.
- Normal engine feature logging retains its separate configured capture and redaction
  policy.
- Reports preserve execution identity, engine outcome, selected generation models by
  slot, accounted usage, publication checks and separate provider/model rejections.
- Source changes during execution fail the run without modifying retained inputs.
- The terminal prints the development acceptance result explicitly. Exit status and the
  typed acceptance decision are [R8](acceptance.md#deterministic-mechanics)'s.

- For malformed model JSON, the shared engine decoder retains the native parser reason
  and available byte offset, line and column.
- The same diagnostic reaches the workflow's protocol retry, `events.jsonl`, both
  reports and terminal output.
- When the runner exhausts a configured retry limit, those outputs also retain
  `retry_error`: the owning operation instance, configured retry limit and completed
  execution count, and for a `request-model` step the stage that reached the limit
  (`stage`, null for any other step; ADR 0030). The step event carries the same member.
- The original JSON/schema diagnostic remains separate, so the response defect and the
  reason continuation stopped are both visible.
- Offsets are zero-based; lines and columns are one-based.
- These are parser cursor positions, not inferred field names.
- The terminal links to the retained model text and event stream.

- Schema failures retain `schema_error.reason` and `schema_error.path`, an escaped JSON
  Pointer (for example `/statements/0/content/kind`), in the same event, report and
  terminal outputs.
- The engine's validator supplies this diagnostic; the harness does not infer or
  revalidate it.
- Protocol corrections carry what
  [§22.6](../contracts/22-repair.md#226-unparseable-output) specifies.

- Source-selection failures retain their scope, candidate revision, claim/citation
  indices, rejected selection, admissible range and producing request/attempt.
- `candidate_model_call`, `candidate_model_step` and `candidate_model_output` join that
  origin to the captured call, even after the request has been released. They can
  differ from `last_model_*`.
- Repair preserves untouched siblings' origins.
- The event stream and terminal consume the engine diagnostic; they do not infer the
  cause or reparse the response.
- Unknown, missing and reversed selections use the existing atomic replacement path;
  stale source authority cannot enter it.

- Reconciliation failures retain their partition, affected record/collection, rule,
  observed/expected constraint, revision and origin.
- Specification failures retain the native field/record failure before repair
  authorization.
- Both reach the same `candidate_error` projection
  ([below](#candidate-validation-and-atomic-repair)).
- Authorizers consume retained native rejections, check owner/revision/origin/old-value
  association and never rediscover domain rules.
- Reconciliation repairs use the shared atomic authorization and full revalidation path.

- Step events place actual-call identity, output and token usage in `exchange`, and
  rejected-candidate identity/output in `candidate_source`. A candidate can come from an
  older call. Missing, ambiguous or foreign joins fail evidence capture.
- Reports retain `terminal_step` and the typed `terminal_rejection` independently of
  `last_model_*`; unavailable output text is stated explicitly. A `terminal_rejection` of
  kind `authority` names its closed `reason`
  ([§6](../contracts/06-pipeline-nodes.md#runner-rejection-reasons)); no other kind carries
  one, and the typed decode rejects any other pairing.
- `first_cause` keeps the rejection a later one replaced, whole, read from the runner
  beside `last_operation_rejection`; it is null for a lone failure. Its closed type has
  no capture-failure kind, so a report that names one does not decode
  ([§27](../contracts/27-observability.md#complete-execution-evidence)). It pairs
  `reason` with the kind `authority` as `terminal_rejection` does, and carries an
  `exhaustion` member exactly when its kind is `retry_limit`: the operation instance,
  retry limit, completed executions, reason, defect and stage that `retry_error` gives a
  terminal exhaustion. The step event of a rejected step carries it beside its
  `rejection`.
- These are opt-in harness diagnostics. Production metadata logging does not gain raw
  prompts, source text or candidate values.

Reports embed the development harness's build-time source digest, Git revision,
modified-source flag, Zig version, target and build mode. The digest covers build,
engine, harness, test, design and script inputs, including untracked source files;
`build-inputs.json` retains those UTF-8 bytes, tracked status, permissions and deleted
paths. Credential paths are excluded before reading. Known run credentials are
redacted before storage. Unavailable, excluded, non-UTF-8 or redacted inputs make
the bundle explicitly incomplete; `report.build.reconstruction` distinguishes that
from a captured snapshot or a snapshot not saved. Declared dependencies remain
identified by `build.zig.zon`; their downloads and the compiler/toolchain must still
be available to rebuild. Git runs only in the development provenance build step.
These bytes are development evidence, never workflow authority or recovery state.
The snapshot permits source reconstruction when complete, not a guarantee of an
identical binary or future provider response. Exact request replay remains a
separate byte-equality check and rejects redacted parents.

Harness reports and captured inputs use ordinary typed JSON serialization, including
fractional temperatures, rubric thresholds and scores. They are diagnostic
projections; the engine's integer-only canonical state contract does not apply.
The saver renders both report views before writing, preserves exclusive creation
and durable writes, and releases its intermediate buffers. A report-file failure
leaves the workflow status and cause unchanged: the CLI prints the workflow result,
separately reports the finalization error and potentially incomplete files, and exits
unsuccessfully even if generation succeeded. It does not retry writes or rerun the
workflow to repair reporting.

`token_accounting` (the single total budget and aggregate actual usage, overshoots
included), `retry_settings` and `attempts` project the executed graph and native
accounting.

- Each attempt records `resends`, the attempt number it re-sends, when it is a runaway
  re-send ([ADR 0039](../decisions/0039-configured-temperatures-and-runaway-resend.md)),
  so runaways and re-sends are counted separately.
- Each attempt's request `purpose` and `owner_kind` are read from its native request
  identity, so stage costs can be measured. A composed request's identity carries its
  base packet's purpose and owner, so these match the baseline trace's receipts, and
  baseline acquisition rejects a report whose attempt and receipt differ.
- `model_calls` counts reconciled inference operations, including proven
  non-delivery; `not_sent_operations` identifies that subset. Captured exchanges
  separately count physical sends. Missing receipts are permitted only for explicit
  non-delivery or captured-evidence failure, never to invent paid usage. Per-call usage
  survives budget rejection before candidate text projection.
- `exchange_evidence` links retained response bytes and distinguishes absent
  responses, budget stops, other missing text and capture failure. Known transport
  phases/causes remain separate from delivery and retry policy; unknown causes stay
  unknown. Recognized provider failures survive request release.
- `last_protocol_rejection` keeps its own call/request/attempt when a later exchange
  fails for another reason. A `request-model` step makes every attempt of its request
  inside one step, so the harness reads each attempt's rejection from recorded history
  ([data contract](../contracts/model-request-operations.md)): a request that was
  corrected or re-sent and then admitted still reports the earlier rejection, with its
  own call and receipt.
- `last_provider_rejection` independently retains provider content diagnostics after
  request retirement; `provider_origin` is independent of the latest exchange's
  identity. Failures before a physical call cannot inherit an earlier exchange's call
  or origin. Events include `provider_content_diagnostic` directly.
- None of these projections creates another counter.

Operation failures retain their closed native error names through bindings, runner,
CLI, telemetry and reports. Allocation failure crosses that boundary by value without
allocating a diagnostic or applying a failed delta. Expected domain rejections keep
their existing typed outcomes and may carry a native cause; that evidence cannot
accompany success. Omission-authorization rejection additionally retains the reviewed
revision, outstanding candidate-defect requirements and review origin. A review
origin is not attributed as the producer of the generation defect.

`first_native_rejection` identifies the earliest captured native rejection and event
sequence, not a proven initial semantic cause. Where a later failure replaced a
rejection within the step, the `runner` evidence it names is that `first_cause`, not
the terminal rejection (an exhaustion's facts stay in `first_cause`). `corrections`
project accepted native repair permits, target keys, revisions and actual
invalidation/rebuild links. `repairs` lists every repair merge a step of the run
retained, once for each authorization and in the order first seen, so a merge that a
later merge or unit replaced is still listed; a repair attempt that ends without a
merge isn't listed, so the list isn't a count of repair attempts. `outstanding_work`
lists invalidated data keys not rebuilt, with the event that invalidated each; it may
include intentionally retired transport data and does not independently determine
workflow completion. Rejected deltas create no applied-effect evidence. Each fresh
invocation starts a new projection; earlier recovered errors remain historical.

`admission_audit` records admitted extraction, reconciliation, specification,
source-review questions and source-validated clarification projections with their
native subject, field policy, canonical value and original source bytes. Its closed
`Producer` distinguishes a model call, a proven native projection and unavailable
provenance. A model producer retains its exact request/attempt origin and must join
its physical receipt. A reused summary retains the native `carried_from` identity,
validation digest and an exact earlier child-check link; an unknown model parent
cannot be relabelled as native. Refreshed clarification questions retain their
native clarification ID, state identity/revisions and state digest. That is the
current source-aware native readback operation, not an invented historical model
origin. Missing model origins, missing physical receipts and missing native parents
remain explicitly unavailable.

The audit reruns the shared composition and source-aware wire-syntax checks; it
supplies no semantic judgment or workflow authority. The baseline's primary
`admission_escape` rate uses `invoked_native_workloads`: workloads with a retained
native report or physical receipt, including native failures before the first send.
Never-invoked setup failures and budget-stopped trials are excluded and counted
separately. Missing or incomplete audits on invoked workloads count as unknown;
measured and unknown coverage stay explicit. Known native projections can support
measured zero without manufacturing model calls. This diagnostic denominator is
separate from the comparison scorecard's dispatched-arm convention.

The secondary `distinct_observed_producers` diagnostic counts known model origins
and native projection identities. Repeated retained or assembled observations of
the same subject/value/producer do not inflate it. Downstream sends and actual usage
cover exchanges after the first observed escaped admission in the workflow:
chronological exposure, not causal cost. Unknown usage stays unknown. The baseline
scorer verifies these facts independently of assessor labels and keeps
`representation_admission` failure attribution separate from native paid-resource
stages.

The current closed formats are `spec-e2e-case/v6`, `spec-e2e-report/v28`,
`e2e-step-event/v8`, `baseline-freeze/v3`, `baseline-acquisition/v17`,
`baseline-score/v9`, `baseline-budget-feasibility/v2`, the evaluator packets'
`baseline-assessment-inputs/v2` and `provider-compatibility-report/v4`; assessor
documents use numeric schema `3`. The report decodes the engine's closed rejection
vocabularies as they stand, among them ADR 0048's `no_title_heading` and
`conflicting_title_headings`, ADR 0038's `scenario_coverage` unit defect and
`equal_items` schema rejection, ADR 0036's `disagreeing_items` schema rejection and the
admission audit's field member `edge_given` (ADR 0038 Decision 7); it embeds no model
evaluation. Current readers reject superseded versions and fields: retained runs and
captures of an earlier version stay immutable evidence, readable only by the build that
made them. Feasibility evidence retains the single total budget and aggregate actual
usage.

### Reliability assessment

- For reliability assessment, repeat the same selected case using `scripts/e2e-spec.sh
  --case <workflow.case.json>` with a fixed engine build, captured case/workflow inputs,
  model settings and rubric.
- Retain every run and compare completion rate, first-pass and post-repair acceptance,
  typed failure categories, criterion scores, threshold results, and total usage
  including failed attempts.
- Report runs that are published but not yet adjudicated separately.
- Different cases/models need separate results before aggregation.
- Finding-type accuracy is the share of review findings whose type matches a frozen,
  source-based label. A real defect reported with the wrong type is a harmful
  diagnosis.
- Mechanical tests establish contracts; repeated live completion and acceptable
  published output are separate evidence.
- A few successful runs do not establish reliability across unimplemented workflows or
  unseen inputs.

### Run measures

`zig build e2e-measures -- --run <run> [--run ...] --out <dir> [--set <file>]` reads
retained runs offline, without the engine or a model call. It writes
`<dir>/<run>/measures.json` (`e2e-measures/v2`) and, with `--set`, one
`e2e-measures-set/v2` summary, never overwriting a file. `--out` and `--set` must lie
under `evaluations/`, and neither may equal, contain or lie inside a `--run` directory.
A missing report, call output or feature event log leaves its measures empty. A
record that can't be read or trusted makes the run `unmeasurable`, naming which kind
(`unreadable`, `configuration`, `report`, `call_evidence`, `feature_log` or
`ambiguous_feature_log`); the run still counts as attempted, and nothing else is
measured from it. A run without a readable `case.json` can't be attributed
to a case, and an operational failure of the measurement itself (cancellation,
exhausted resources or an unexpected system error) isn't a property of the run; either
stops the command. Every run is measured and summarized before anything is written, so
a stop leaves no partial output.

- From `report.json`: outcome, terminal step, diagnostic and publication (`native`
  when the outcome is `ok` and the publication check passed, `incomplete` when the
  report marks ADR 0041's incomplete publication, otherwise `none`); sends and proven
  non-deliveries; actual tokens; protocol corrections (later attempts that aren't
  runaway re-sends); re-sends; the admission escape; repair merges (the report's
  `repairs`, [above](#retained-results)); and each stage's sends, input, output and
  total tokens and shares, from each sent attempt's request purpose and owner through
  the baseline scorer's stage classification and accumulation. Only the `schema`
  member is read first. A missing report, or one of an earlier `spec-e2e-report`
  version, is recorded as `unavailable`, and the run still counts as attempted. A
  current-version report that doesn't decode, or any other version, makes the run
  unmeasurable.
- From the retained project's `.sddtoolkit.json`: the configured `logs.level`, read by
  the engine's configuration decoder, as `log_threshold`.
- From call evidence: each call's response structure, read by the production envelope
  parser with its call and origin. A call whose output is missing or unreadable is kept
  without a structure, so a request's last attempt is always known. A `records`
  response gives its array length and its records by `content.kind`; an `entities`
  response its `disposition` and entity count; a `claims` response its claims by
  `category`; a `no_feature_claim` response its outcome. Every response gives its
  `{"fragments":[...]}` objects, read by the typed-text wire's owner, and those that
  insert no reference. Kinds, categories and dispositions are the engine's closed
  enums; an unknown one counts apart. No prose is read.
- From the feature event log: runaways (`model.provider_stopped` for the output
  limit), re-sends, normalized responses, admission rejections by code
  (`model.protocol_failed`, `model.schema_failed`), validation failures by code, and
  latency, the monotonic span of the event records. Each segment must be the feature
  log format's own: its heading, a segment header, event records with consecutive
  sequences and, once closed, its trailer, every row complete and of the current
  schema, stream and column versions. Any other row, such as a last row cut off
  mid-write, makes the run unmeasurable. Runaways, re-sends and normalized responses
  are logged at every level (§26.5); the other counts and the latency hold only events
  the run's `log_threshold` kept.
- The set summary gives each case's minimum, median and maximum of each measure, and
  pools event counts with their opportunities: native publications per attempted run,
  with the attempts whose outcome is unknown counted beside it in `unmeasurable` and
  `report_unavailable`; corrections, re-sends, runaways and admission rejections per
  send; escaped values per admitted value; and changed repairs per repair. From the
  response structures it pools, using each request's last attempt in a run: runs whose
  records hold each record kind, over runs with records; runs whose entities decision is
  `required`, over runs with a known decision; and claims of each category, over claims.
  Over every attempt it pools `no_feature_claim` responses per extraction response and
  responses holding a literal-only fragments object per response. Each stage
  has its own sends and actual-token spreads: every measured run gives each stage a
  sends value, zero included, and a stage of unknown usage gives no token value. A
  case's measured runs must share one log threshold, which the summary records: the
  counts that depend on it compare only at one level, so a case of mixed thresholds
  stops the command, naming the case and both levels.
- An incomplete publication is never a publication; it is measured once ADR 0041 writes
  its marker. A marker on a run that isn't failed or blocked, or an empty or repeated
  artifact set, makes the run unmeasurable, as does an attempt whose usage total isn't
  its input plus output.

## Candidate validation and atomic repair

Repair packets and responses follow
[§22.4](../contracts/22-repair.md#224-repair-request-and-response).

- `candidate_error` records the native validator's structured diagnostic independently
  of JSON/schema errors and independently of whether the model request has already been
  released.
- For classification rejection it contains the chunk scope, revision, affected field,
  and all missing, duplicate, unknown and forbidden candidate IDs.
- Terminal output, `report.json`, `report.md` and `events.jsonl` project the same
  retained evidence.
- Successful repairs clear current rejection data; earlier step events remain available.
- Correlation follows the [shared diagnostic attribution contract](../contracts/27-observability.md).
  An assembled-candidate rejection retains its diagnostic without a fictitious model-call
  link. Required response provenance still needs one exact captured association. The last
  exchange and its per-call text-capture status remain separate from candidate attribution.
- Model-assisted repairs use the normal live provider path, and each attempt retains
  its evidence like generation. The harness neither invents classifications nor rewrites
  responses.
- A repaired candidate must pass native validation before publication, and only the
  published output can receive a rubric grade.

## Request projection

A change that must leave model input unchanged is proved offline by a byte diff of two
request-projection freezes, not by a live run.

- The offline Spec scenarios record every request the fake provider receives, at the
  provider port, as its `model_request_description` without `version`,
  `workflow_version` and `request_step`, which refactors change by design, and without
  `agreements` and `listings`, the admission rules recorded for replay (ADR 0036 Decision 7,
  ADR 0046 Decision 7), which are no model input. Member order and number spelling stay the description's own.
- `SDDE_REQUEST_PROJECTION=<dir> zig build test-integration` writes
  `<dir>/<group>/<scenario name>/call-NNNN.json`, one file per invocation in provider-call
  order within each scenario, grouped by scenario case so groups never overwrite each
  other's scenarios, and `<dir>/manifest.json`, the group, scenario and call counts of
  the whole directory. A scenario's name says what it exercises (a range and its member,
  such as `reconciliation-cycle` or `fault-repair-missing_answer-persistent`, or a range
  and its offset, such as `summary-02`), so adding a scenario shifts only the later
  members of its own offset range. A name is one to 80 lowercase letters, digits, hyphens
  or underscores, and doesn't start with a hyphen. Two scenarios of one group never share
  one: the second would overwrite the first, so the sink rejects it at the scenario's
  first call. Freezes taken before the names key their directories `scenario-NNN` by
  position and aren't comparable with later ones. Unset, projections stay in memory.
  Set to an empty value or a directory that can't be created or opened, each recording
  scenario panics, naming the value, and the run fails.
- A freeze needs a fresh run. `-Dreuse-test-runs` passes the test process only `PATH`
  and `HOME`, so a reused or fresh opt-in run writes no freeze.
- Take each freeze in a new directory, such as
  `evaluations/request-projection/<commit>/`: one on the base commit, one on the
  change. Both must contain `manifest.json`; then `diff -r <base> <change>` printing
  nothing is the proof. A missing manifest means the freeze didn't run.
- Call order keys each file because request ordinals restart for each unit. A change
  that only reorders requests therefore still shows as a diff.
- The projection is an observation and is never asserted against expected content.
  These scenarios count reference state namespaces rather than drawing them at random,
  so repeated freezes of one tree are byte-identical.

## Verification

- `zig build test-integration --summary all` runs fixed offline harness and launcher
  cases, including argument forwarding, publication identity, evidence capture and
  failure reports. It also exercises fresh production configuration/request/
  authorization through the real runtime with a fake first exchange, covering unrelated
  domains, cancellation, uncertain transport failure, capture failure, missing usage,
  malformed responses, noncandidate stops and exact request/response/accounting
  identity checks.
- `zig build test-e2e-call --summary all` checks captured-call selection, diagnostic
  bindings, dispatch and report behavior offline with fake transport;
  `zig build test-e2e-call-launcher --summary all` checks argument forwarding,
  checkout discovery and environment handling with fake Zig.
- `zig build test-provider-compatibility --summary all` checks fresh-request
  argument/preflight rules, one-send and publication guards, classification,
  partial/error capture and report finalization offline;
  `zig build test-provider-compatibility-launcher --summary all` checks explicit
  argument forwarding, environment handling and failure exit status with fake Zig.
- `zig build build-e2e-call` and `zig build build-provider-compatibility` build without
  provider calls. With live model connections compiled out,
  `zig build smoke-e2e-harness --summary all` checks the standalone executable's startup
  and mandatory case selection in a clean directory without credentials,
  `zig build smoke-e2e-call --summary all` its startup and required selectors, and
  `zig build smoke-provider-compatibility --summary all` its standalone startup.
- The evaluator's and adjudicator's offline checks are listed in
  [evaluator.md](evaluator.md#implementation-and-verification) and
  [acceptance.md](acceptance.md#offline-verification).
- `zig build verify --summary all` includes mechanical tests, lint, architecture and
  native packaging checks. It launches no live command.
- These results establish integration and harness behavior, not prompt quality. Unit,
  repair-contract and fake-provider integration tests, and reports based on scripted
  generation or golden comparison, are not live E2E evidence. Only a live
  `zig build e2e-spec -- --case ...` run's retained results establish what happened in
  that execution. `provider-compatibility --live` is a separately approved compatibility
  diagnostic, not a verification dependency, workflow publication test or rubric-quality
  measurement; `evaluate-spec --live` grades a supplied file and does not establish
  engine generation.

## Live Plan E2E test

`./scripts/e2e-plan.sh --case <plan.case.json>` (or `zig build e2e-plan -- --case <path>`) runs
the Plan workflow ([ADR 0049](../decisions/0049-plan-first-slice.md)) once, live, over a project
that holds a published specification. It is a live step under the
[launcher rules](#launcher-behavior): each run needs explicit user approval. `/live-e2e --plan
<case>... [--repeat <n>]` is that approval for the runs it names and for `/evaluate-plan-e2e` on
each unless `--no-evaluate` is given; any other launch needs its own.

- **Case.** A [`plan-e2e-case/v2`](../../test/harness/e2e/plan_case.zig) names the feature, the
  configuration, the directories to create, the files to copy and the evaluation case its plan is
  judged under, as a Spec case does. The files install the Plan definition and its resources, the
  principles, and the feature's `spec.md` and any `clarify/` forms under the specs root. The stored
  cases ([greeting](../../test/e2e/wf-001-hello-world/node-vitest/plan.case.json),
  [loan renewal](../../test/e2e/wf-002-loan-renewal/plan.case.json) and
  [conflict](../../test/e2e/wf-003-loan-renewal-conflict/plan.case.json)) start from the corrected
  specifications stored beside each Spec case. A case names no reference or answer, and its project
  may not seed `plan.md` or the workflow state.
- **Run.** The harness shares the Spec harness's run directory, evidence store, trace, cost policy
  and key handling. The engine runs through the production composition with
  `plan-generation --feature <feature>`. One UTC-dated run is retained under `zig-out/e2e-plan`.
- **Oracle.** A run that ends `ok` is `generated` only when `plan.md` is on disk exactly as the
  engine confirmed it published. A run that ends another way has its own status for `invalid`,
  `blocked` and `cancelled`, and `workflow_failed` for the rest.
- **Report.** `plan-e2e-report/v2` keeps the Spec report's outcome, call, token, rejection and
  diagnostic members under the same types, names the published plan, and holds the exact inputs a
  judge is given: the evaluation case, its [rubric](../../test/e2e/plan/rubric.json), its sources
  (the specification the plan was made from, any answered question and the principles) and the plan.
  The judgment contract names the document it judges `specification`: here it is the plan.
- **Acceptance.** The command never accepts a plan and always exits nonzero. Acceptance comes only
  from a `plan-adjudication-record/v1` that `/evaluate-plan-e2e` writes and `zig build adjudicate-plan`
  applies offline to the retained report, as R8 requires for Spec
  ([acceptance.md](acceptance.md)). It accepts a run that completed, published a plan the oracle
  confirmed, was judged on exactly that plan under the models it used, and whose judgment passes the
  rubric's threshold and critical minimums. The adjudication is the shared adjudicator over Plan's
  report kind, and its result goes to a new directory under `evaluations/`; the run directory is
  never changed.
- **Calibration.** `/evaluate-plan-e2e --panel` scores a stored panel of plans, faithful ones and
  ones with one planted defect, to show whether the skill tells them apart and whether it scores a
  plan the same way twice. The panel is a `grader-calibration-panel/v1`, `plan.panel.json` beside
  the Plan case of each development case, bound by SHA-256 to the rubric, the evaluation case's
  sources and each specimen (`plan_case.zig` fails when one changes). The skill scores each specimen
  twice, blind, and reports each label's agreement and the difference between the two scores. It is
  not grader qualification: a Plan evaluation case declares no `grading_qualification`, so only the
  skill names the panel, and no adjudication reads it.
- **Not built.** Run measures for Plan.

## Case toolchain presets

Every E2E case, Spec or Plan, inherits its toolchain presets from `design/toolchainPresets/`: its
file mappings install the presets it uses from there into the case's preset root, and its
`toolchain.yaml` selects them. A case adds a preset of its own only as a special case, one that
extends the presets it inherits. A preset installs only once it passes the current contract
([10-toolchain-presets.md §10.9](../contracts/10-toolchain-presets.md#109-design-presets)).
