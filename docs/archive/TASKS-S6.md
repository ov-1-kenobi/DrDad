# Archived tasks - story S6
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T6.1 - Add [ratchet] finding computation to doc-stats.ps1 -Findings   (Story S6)
- **Goal:** `doc-stats.ps1 -Findings` computes and WARNs with a `[ratchet]` finding when planning mass has
  grown far ahead of proven/DONE footprint, per the pinned Option B formula (S6 AC1, AC2, AC3, AC4, AC5).
- **Touches:** `doc-stats.ps1`
- **Do:** In `doc-stats.ps1`'s `-Findings` function, in the same generated-finding code region as the
  existing `[design]`/`[scribe]`/`[taskmap]`/`[integrity]` blocks (per `docs/DESIGN.md` C1b, that region is
  around `doc-stats.ps1:204-663`), add a new block using ONLY the counters already computed earlier in the
  script (per C1a: `storiesTotal = $storyIds.Count`, `storiesDone = $storiesDone.Count`, `tasksTotal =
  $tasks.Count`, `tasksDone = $tasksDone.Count` - confirmed at `doc-stats.ps1:126,152,192-198`; do not add a
  new data source). Declare the two threshold constants named and near the top of this new block (not
  inline magic numbers), matching the convention other WARN thresholds in this file already follow (e.g.
  the `>= 5` uncommitted-done threshold near the `[integrity]` block, `doc-stats.ps1:595`):
  ```
  $ratchetMassFloor = 15
  $ratchetDoneRatioFloor = 0.15
  ```
  Compute `mass = storiesTotal + tasksTotal`, `doneMass = storiesDone + tasksDone`, `doneRatio = doneMass /
  mass` (guard divide-by-zero: if `mass -eq 0`, skip the block entirely - a zero-mass project cannot fire).
  Fire (append via `$f.Add("[ratchet] ...")`, matching the existing `$f.Add("[...")` call convention used
  by the other tags in this file) when `mass -ge $ratchetMassFloor -and $doneRatio -lt
  $ratchetDoneRatioFloor`. Use EXACTLY this pinned message template (read verbatim from `docs/DESIGN.md`
  `## Contracts` `### C1` `#### C1b` - do not paraphrase), with `{storiesTotal}`/`{tasksTotal}`/`{mass}`/
  `{storiesDone}`/`{tasksDone}`/`{doneMass}`/`{doneRatioPct}` substituted (doneRatioPct = doneRatio*100,
  rounded to match the worked examples' "0%"/"6.2%" style):
  ```
  [ratchet] planning mass ({storiesTotal} stories + {tasksTotal} tasks = {mass}) is far ahead of proven
  footprint ({storiesDone} stories + {tasksDone} tasks = {doneMass} done, {doneRatioPct}% of mass) - the
  walking-skeleton ratchet (R36b/C1) fires once mass >= 15 and the done ratio stays under 15%. Build out
  what is already scoped (S1 must close first, per R30) before sharding more, or explicitly re-confirm
  scope growth via /design or /stories now that the cost is visible.
  ```
  This finding is WARN severity only - it must never block `/build`, `close-unit`, or any LOCK gate (C1d's
  invariant), matching how `[research]`/`[style]`/`[ux]` already behave in this file (never `[design]`'s
  LOCK-blocking class).
- **Acceptance:** Against the pinned worked examples in `docs/DESIGN.md` C1a/C1b:
  - `storiesTotal=28, storiesDone=0, tasksTotal=35, tasksDone=0` (the ModelTest/Opus numbers) -> `mass=63,
    doneMass=0, doneRatioPct=0` -> `doc-stats -Findings` prints the `[ratchet]` line with those exact
    numbers substituted into the pinned template (AC1, AC4).
  - `storiesTotal=3, storiesDone=0, tasksTotal=0, tasksDone=0` -> `mass=3 < 15` -> no `[ratchet]` line
    printed (AC2).
  - `storiesTotal=50, storiesDone=10, tasksTotal=80, tasksDone=40` -> `mass=130, doneRatio=38.5% >= 15%` ->
    no `[ratchet]` line printed (AC3).
  - `storiesTotal=50, storiesDone=3, tasksTotal=80, tasksDone=5` -> `mass=130, doneRatio=6.2% < 15%` ->
    `[ratchet]` line DOES print (AC5 - the "stalled large project" case Option A would have missed).
- **Depends on:** none
- **Context:** Formula/tag/message/thresholds are FULLY PINNED in `docs/DESIGN.md`'s `## Contracts` `### C1`
  sub-decisions C1a (formula: Option B, `mass = storiesTotal + tasksTotal`, `doneRatio = (storiesDone +
  tasksDone) / mass`, fire when `mass >= 15 AND doneRatio < 0.15`) and C1b (tag `[ratchet]`, exact message
  template above, WARN severity, lives in the generated-not-authored findings block alongside
  `[design]`/`[scribe]`/`[taskmap]`/`[integrity]`). This is a DIFFERENT mechanism from R28's `ratchet.ps1`
  (that one detects a SHRINKING verification surface; this detects planning mass GROWING faster than proven
  footprint) - do not touch `ratchet.ps1`, this all lives in `doc-stats.ps1`.

### [x] T6.2 - Add test-kit.ps1 Test-Case covering the [ratchet] finding (AC1-AC5)   (Story S6)
- **Goal:** A `Test-Case` in `test-kit.ps1` that mechanically verifies the `[ratchet]` finding fires/stays
  silent at each of the pinned mass/doneRatio combinations, so the full validation gate covers S6's behavior
  end to end (S6 AC6).
- **Touches:** `test-kit.ps1`
- **Do:** Add a new `Test-Case` following the same pattern as the existing `[integrity]`/`[scribe]` finding
  tests in this file (sandbox fixtures - a fixture STORIES.md/TASKS.md pair or equivalent doc-stats inputs
  at each mass/doneRatio combination, then run `doc-stats.ps1 -Findings` against each and assert on the
  `[ratchet]` line's presence/absence and, for the firing cases, its exact wording). Cover all five
  scenarios pinned in `docs/DESIGN.md` C1a's worked-examples table and required by T6.1's Acceptance:
  1. Opus numbers (28/0 stories, 35/0 tasks) -> `[ratchet]` FIRES with the exact pinned message
     substituting `mass=63, doneMass=0, doneRatioPct=0` (AC4 - the regression test for the real incident).
  2. Early small project (3/0 stories, 0/0 tasks) -> mass=3 < 15 -> SILENT, no false positive (AC2).
  3. Healthy large project (50/10 stories, 80/40 tasks) -> mass=130, doneRatio=38.5% -> SILENT (AC3).
  4. Stalled large project (50/3 stories, 80/5 tasks) -> mass=130, doneRatio=6.2% -> FIRES (AC5).
  5. General fire case (any `mass >= 15 AND doneRatio < 0.15` combination distinct from #1/#4, or reuse #1)
     confirming the finding matches the message shape pinned in `docs/DESIGN.md` C1b (AC1).
  Run this against a sandboxed/fixture target, never mutating any real project's STORIES.md/TASKS.md, per
  the R35 sandboxing convention already followed by other `test-kit.ps1` fixture tests in this file.
- **Acceptance:** `test-kit.ps1` contains this new `Test-Case`; running the full validation gate
  (`test-kit.ps1`) prints `0 failed`, with this case passing all five scenarios above (S6 AC6).
- **Depends on:** T6.1
- **Context:** `docs/DESIGN.md` C1a's worked-examples table (Opus incident / early legit project / healthy
  large project / stalled large project rows) is the source of the five scenarios - use those exact numbers,
  do not invent new ones. Existing `[integrity]`/`[scribe]` finding `Test-Case`s in `test-kit.ps1` are the
  structural pattern to mirror (sandbox fixture -> run doc-stats -Findings -> assert on output).

