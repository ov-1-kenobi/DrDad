# Archived tasks - story S42
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T42.1 - close evidence file at roll-up; `-RequireGrade` checks the quoted line and the grade cap   (Story S42)
- **Goal:** the grader sees the test history of the story, and cannot grade above B over it.
- **Touches:** `close-unit.ps1`, `global/agents/grade-agent.md`, `global/commands/build.md`.
- **Acceptance:** `0.61.0 #5: ...` passes.
- **Depends on:** T39.3
- **Refs:** commit dabcd2e; review issue 5, option A.

### [x] T42.2 - grade-trends recurring suggestions; close-unit WARN at roll-up and the retro gate; `-RecordRetro`   (Story S42)
- **Goal:** a suggestion repeated on three cards is surfaced, and five closes without a retro stop the sixth.
- **Touches:** `grade-trends.ps1`, `close-unit.ps1`, `global/commands/retro.md`.
- **Acceptance:** `0.61.0 #6: ...` passes.
- **Depends on:** T42.1
- **Refs:** commit 004828c; review issue 6, options A+C.

