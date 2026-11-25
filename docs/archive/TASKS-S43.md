# Archived tasks - story S43
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T43.1 - human-gate WIP limit: doc-stats count and checklist, close-unit refusal for a new story   (Story S43)
- **Goal:** finished stories waiting on the human stop new stories from starting, at the human's number.
- **Touches:** `doc-stats.ps1`, `close-unit.ps1`, `templates/generic/CLAUDE.md`, `global/commands/build.md`, `upgrade-project.ps1`.
- **Acceptance:** `0.61.0 #7: ...` passes.
- **Depends on:** none
- **Refs:** commit c9ed856; review issue 7, option B.

### [x] T43.2 - `/design` step 4a, the `Serves:` line and `## Deferred`; doc-stats checks the quote against the Goal   (Story S43)
- **Goal:** scope growth is a recorded human decision.
- **Touches:** `global/commands/design.md`, `templates/_common/docs/DESIGN.md`, `doc-stats.ps1`.
- **Acceptance:** `0.61.0 #8: ...` passes.
- **Depends on:** none
- **Refs:** commit 3cfa8af; review issue 8, option B.

### [x] T43.3 - one `[e2e]` task per story: taskmap rule, close-unit roll-up refusal, `grades\e2e-exempt.txt`   (Story S43)
- **Goal:** a story is reachable through the real entry point before it is DONE.
- **Touches:** `global/agents/taskmap-agent.md`, `close-unit.ps1`, `doc-stats.ps1`, `new-project.ps1`, `upgrade-project.ps1`, `templates/_common/docs/TASKS.md`.
- **Acceptance:** `0.61.0 #9: ...` passes.
- **Depends on:** none
- **Refs:** commit b442187; review issue 9, option A.

