# Fix records

- [SPEC02](SPEC02.md) holds open Spec work, the rules for measured phases, standing decisions and user
  decisions not yet recorded in an ADR. Each item names the published-output defect it targets, its
  owner, status, next step and one-line evidence; a decision recorded in an ADR is cited, not
  restated. It keeps SPEC01's section numbers.
- [Z_SPEC01](Z_SPEC01.md) holds implemented Spec items. Move an item there when it is
  implemented; its open parts and keep decision stay in SPEC02.
- [SPEC01](SPEC01.md) is closed: it points to SPEC02 and Z_SPEC01, and stays only while links to it
  remain.
- [ENGINE01](ENGINE01.md) holds the analysis of model input size, token spend and repair value, with
  its decisions and open items; [JSON](JSON.md) holds the findings and decisions on model JSON output
  on the Claude and Bedrock routes.
- [PLAN01](PLAN01.md) holds the Plan workflow intent, its feasibility assessment, the
  decisions Plan needs and its rollout phases; [TASKS01](TASKS01.md) holds the Tasks workflow
  intent. Both point to their owners.
- Delete closed or reverted work; git history keeps it. No other files in `fixes/`.
- Nothing in these files grants approval or establishes live acceptance.
