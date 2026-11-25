# Archived tasks - story S44
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T44.1 - archive-tasks at the story-level close; `docs\archive\` not indexed; security entries replaced, not appended   (Story S44)
- **Goal:** TASKS.md and the security section stop growing with superseded text.
- **Touches:** `archive-tasks.ps1` (+ `.cmd`), `close-unit.ps1`, `local-tools/Rag.cs`, `doc-stats.ps1`, `global/agents/security-agent.md`, `global/commands/design.md`.
- **Acceptance:** the two `0.61.0 #11: ...` cases pass.
- **Depends on:** T39.3, T45.1
- **Refs:** commit e4ad399; review issue 11, option A.

### [x] T44.2 - `dad source-tier`, the `tiered` column, source-stats FAIL and `-LockCheck`, upgrade marks `legacy`   (Story S44)
- **Goal:** only a tier a human stamped counts, and a design cannot be locked on sources nobody assessed.
- **Touches:** `source-tier.ps1` (+ `.cmd`), `source-stats.ps1`, `upgrade-project.ps1`, `templates/_common/docs/SOURCES.md`, research-agent / `/research` / `/design` text.
- **Acceptance:** `0.61.0 #17: ...` passes.
- **Depends on:** none
- **Refs:** commit 79f6f4a; review issue 17, option B.

