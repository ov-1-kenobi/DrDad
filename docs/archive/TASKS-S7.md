# Archived tasks - story S7
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T7.1 - Add C1c pricing sentence to stories.md's expand loop (Trigger 1)   (Story S7)
- **Goal:** `global\commands\stories.md`'s "ONE EPIC AT A TIME" expand-loop step states the real
  story/task-count delta and asks "build now or keep scoping?" before spawning the next unit's
  `scribe-agent`, per C1c's Trigger-1 sentence shape (S7 AC1).
- **Touches:** `global\commands\stories.md`
- **Do:** In the loop currently numbered 1-3 ("The loop, ONE EPIC AT A TIME - do not batch"), insert a new
  sub-step between step 2 (`dad doc-stats -Findings`) and step 3 ("Next epic - a FRESH agent"). Before this
  step existed, step 1 already spawns `scribe-agent` for one unit and step 2 runs `dad doc-stats -Findings`
  and checks the story count rose. Add step 1 language to snapshot
  `storiesTotal/tasksTotal/storiesDone/tasksDone` (from `doc-stats -Findings`) BEFORE the step-1 spawn, then
  add the new step (call it **2b**) that, once step 2's `doc-stats -Findings` has printed the AFTER numbers,
  states the delta and asks, WAITING for the human's answer before proceeding to step 3:
  ```
  "{unit} {id} added ~{deltaStories} stor(y/ies) (now {afterStories} stories / {afterTasks} tasks total,
  {storiesDone}/{afterStories} stories and {tasksDone}/{afterTasks} tasks DONE). Build what's already
  scoped now, or keep scoping the next {unit}?"
  ```
  `{unit}`/`{id}` name whatever grouping the TARGET project's own DESIGN.md actually uses for the thing just
  expanded - an Epic id (e.g. `E2`) if that project's design doc has an `## Epics` section, or a Requirement
  id (e.g. `R36`) if it does not, the way this kit's OWN `docs/DESIGN.md` does (S1-S6 above are tagged
  `(R8)`/`(R35)`/`(R36)`, never an epic id) - do not hardcode the literal word "epic" into the sentence
  produced for a no-epics project. Keep this a small, targeted insertion into the existing step text, not a
  rewrite of `stories.md`.
- **Acceptance:** `global\commands\stories.md`'s expand-loop step contains the pricing sentence shape above
  (real story/task-count delta + an explicit build-vs-keep-scoping question), positioned at the point where
  the next unit would be spawned (S7 AC1).
- **Depends on:** none
- **Context:** Per `docs/DESIGN.md` Contract C1c (Trigger 1, "At `/stories`' EXPAND loop"): the sentence is
  said by the ORCHESTRATOR in the MAIN LOOP, never inside a spawned subagent (R32 - a subagent is unguarded
  and unobservable). C1c's literal worked template (from a DIFFERENT project that has epics) is:
  `"Epic {epic} added ~{deltaStories} stor(y/ies) (now {afterStories} stories / {afterTasks} tasks total,
  {storiesDone}/{afterStories} stories and {tasksDone}/{afterTasks} tasks DONE). Build what's already
  scoped now, or keep scoping the next epic?"` - adapt the id vocabulary per the Do section above; the
  counting logic and sentence SHAPE are otherwise unchanged.

### [x] T7.2 - Add C1c pricing sentence to design.md's requirement/epic-capture step (Trigger 2)   (Story S7)
- **Goal:** `global\commands\design.md`'s requirements/epics capture step (steps 3-4) states, for a newly
  added requirement/epic with no stories yet, that its story/task cost is honestly "not priced yet" (never
  a fabricated estimate) and asks whether to add it now or build what's already scoped first, per C1c's
  Trigger-2 sentence shape (S7 AC2).
- **Touches:** `global\commands\design.md`
- **Do:** After step 4 ("Group into epics under `## Epics` - lightweight, coarse feature groups... a small
  project may have one epic or none. These are what `/stories` expands into stories."), add a short
  paragraph: when a NEW requirement (step 3) or a new epic grouping (step 4) is added that has no stories
  yet, count ONLY what currently exists and say plainly the cost isn't priced yet, WAITING for the human's
  answer before continuing:
  ```
  "Adding {unit} {id} ({feature list}) brings the design to {unitCount} {unit-plural}. Its stories aren't
  priced yet - /stories will show the real story/task count when it expands this {unit}. Add it now, or
  build the {currentStoryCount} stories already scoped first?"
  ```
  `{unit}`/`{unit-plural}` = "epic"/"epics" for a project whose design doc groups by epic (has an `##
  Epics` section), or "requirement"/"requirements" for one that does not - the way THIS kit's own
  `docs/DESIGN.md` works today (no `## Epics` section; S1-S6 above are tagged by Requirement id `R8`/`R35`/
  `R36`, never an epic id). This is the adaptation the story's Context section calls out explicitly: do NOT
  copy the literal word "epic" verbatim into a project (like this one) that has no epics - state the rule
  generically in `design.md` so it resolves correctly for either kind of project. Explicitly instruct: do
  NOT fabricate a story-count estimate for the unexpanded unit. Small, targeted insertion after step 4's
  existing text, not a rewrite of `design.md`.
- **Acceptance:** `global\commands\design.md`'s requirement/epic-capture step contains the epic-count-only
  (or requirement-count-only, per the adaptation above) pricing sentence shape, explicitly stating the
  story/task cost is "not priced yet" rather than inventing a number (S7 AC2).
- **Depends on:** none
- **Context:** Per `docs/DESIGN.md` Contract C1c (Trigger 2, "At `/design` step 4"): counts only EXISTING
  epics/stories since there is no real count yet for an unexpanded unit. `ASSESSMENT.md`'s Failure-B table
  flags "ESTIMATE QUALITY" as the biggest risk of fabricating a number here - an invented estimate the
  human trusts is worse than an honest "not priced yet." C1c's own worked trace against the real Opus
  moment (`opus/docs/DESIGN.md:295-297`, cited in `ModelTest/ASSESSMENT.md:150-159`) used epic id `E6` from
  a project that HAS epics; this kit does not, hence the vocabulary adaptation this task performs.

### [x] T7.3 - test-kit.ps1 Test-Case for the pricing-sentence language + re-run install.cmd   (Story S7)
- **Goal:** The full validation gate mechanically checks that both `stories.md` and `design.md` contain the
  pricing-sentence language T7.1/T7.2 added, and the installed copies in `%USERPROFILE%\.claude\commands\`
  are refreshed to match (S7 AC3, AC4).
- **Touches:** `test-kit.ps1`
- **Do:**
  1. Add a new `Test-Case` to `test-kit.ps1` that statically greps `global\commands\stories.md` for a
     distinctive substring from T7.1's inserted sentence (e.g. `"keep scoping the next"` and `"Build what's
     already scoped"`) and greps `global\commands\design.md` for a distinctive substring from T7.2's
     inserted sentence (e.g. `"aren't priced yet"`). This is a presence/shape check on prose content, same
     pattern as this file's other prompt-content `Test-Case`s - not a behavioral test.
  2. Re-run `install.cmd` (per `CLAUDE.md`'s "Global commands/agents" convention: "After editing them or
     the C# server, re-run `install.cmd`") so the installed copies of `stories.md`/`design.md` in
     `%USERPROFILE%\.claude\commands\` match the edited source files in `global\commands\`. If this task's
     execution environment cannot run the real installer against a live `~/.claude`, note explicitly in the
     completion record that this step is outstanding and must happen before the next `/stories`/`/design`
     session, per AC3's "or the story notes that it must be, if this is verified by static file content
     only" allowance - do not silently skip it.
- **Acceptance:** `test-kit.ps1` contains the new `Test-Case`, and running the full validation gate prints
  `0 failed` with this case passing against the T7.1/T7.2 edits (S7 AC4); `install.cmd` has been re-run (or
  the outstanding-reinstall note above is recorded) so installed copies match (S7 AC3).
- **Depends on:** T7.1, T7.2
- **Context:** Per Story S7's Dev notes: "This is PROMPT TEXT, not code - there is no build to verify beyond
  ASCII/parse checks and the static content test." Match the grep substrings to whatever exact wording T7.1
  and T7.2 actually land on (the ones above are the wording those two tasks specify) so this test does not
  drift from what was actually inserted.

