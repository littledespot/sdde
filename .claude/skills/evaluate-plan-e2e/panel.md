# Calibration mode: `--panel <plan.evaluation.json> <plan.panel.json>`

Calibration mode checks whether this skill tells good plans from bad ones, and whether it scores
the same plan the same way, before you trust its findings on a run. It is not grader
qualification under [acceptance.md](../../../design/harness/acceptance.md): a Plan evaluation case
declares none, so only this skill is given the panel's path. A panel is bounded calibration
evidence, never a measured accuracy rate, and it is no part of any run's adjudication.

`plan.panel.json` stores each specimen's label next to its hash, and the specimen file names give
away the verdicts. Don't read either before you have scored.

1. Prepare blind copies:

   ```sh
   python3 -I .claude/skills/evaluate-e2e/scripts/prepare.py panel <plan.evaluation.json> evaluations/panels/<case id> <plan.panel.json>
   ```

   The script checks the rubric, source and specimen hashes. It writes numbered sources and
   `blind/specimen-NN.numbered.txt`. It prints no label or path, even on errors. If it reports a
   mismatch or an unreadable input, report that and stop: the panel no longer matches its rubric
   or sources.
2. Score every blind specimen twice, each scoring in its own `rubric-scorer` run (section 2 of
   [SKILL.md](SKILL.md)), so neither shares context with the other or with this session. Scoring
   a plan twice is this mode's one exception to a run for each scored plan; no scoring changes
   another. Give each run the case's rubric path, the blind numbered sources and that one
   specimen, which is the plan: the script has verified the rubric and sources against the
   panel's hashes, so the repository's rubric is the one the panel binds. Apply step 3 of
   section 2 to each result yourself. Don't open `key.json` or `plan.panel.json`
   yet. Record all scores before continuing.
3. Then read `key.json` and the labels. Report, for each specimen, its two scores and the
   difference, whether each scoring agrees with its label as pass or fail, and the confusion
   counts. State the largest difference between the two scores of one specimen, the specimens
   whose two scorings disagree on pass or fail, and every disagreement with a label, plainly.
   Never revise a score after seeing a label, and never edit a label or a specimen to match a
   score: a disagreement shows where this evaluation is unreliable. This skill sets no tolerance
   for the difference between two scores; the user decides what one means.

Write the results to `evaluations/panels/<case id>/panel-results.md`, with the scorer outputs
kept beside it. Write nothing outside `evaluations/`, and no adjudication record.
