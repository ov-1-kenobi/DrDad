# Archived tasks - story S41
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T41.1 - close-unit runs CLAUDE.md's optional `Fast test:` on every task close   (Story S41)
- **Goal:** source-scan and other cheap tests fail at the task that breaks them.
- **Touches:** `close-unit.ps1`, `templates/generic/CLAUDE.md`, `templates/dotnet/PROFILE.md`, `upgrade-project.ps1`.
- **Acceptance:** `0.60.0 #12: ...` passes.
- **Depends on:** none
- **Refs:** commit daf7c49; review issue 12.

### [x] T41.2 - qa-agent / dev-agent prompts: list existing tests first, add only uncovered ones, one fixtures folder   (Story S41)
- **Goal:** no mirrored test suites; shared helpers.
- **Touches:** `global/agents/qa-agent.md`, `global/agents/dev-agent.md`.
- **Acceptance:** `0.61.0 #13: ...` passes.
- **Depends on:** none
- **Refs:** commit a8f0894; review issue 13, option A.

