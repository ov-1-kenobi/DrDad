# Archived tasks - story S39
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T39.1 - dad-status-guard: a story may become DONE only through close-unit; roll back bookkeeping when the commit fails   (Story S39)
- **Goal:** a hand-written or left-over DONE marker cannot be committed, by close-unit or by hand.
- **Touches:** `dad-status-guard.ps1` (+ `.cmd`), `close-unit.ps1`, `install-hooks.ps1`, `global/commands/build.md`.
- **Acceptance:** the four `0.60.0 #2: ...` cases pass.
- **Depends on:** T38.1
- **Refs:** commit 6565b0f; review issue 2.

### [x] T39.2 - close-unit: `-AcceptShrink` needs `-Reason`; the reason is recorded in the commit and the gate log   (Story S39)
- **Goal:** a ratchet block cannot be cleared by re-running with a bare switch.
- **Touches:** `close-unit.ps1`, `ratchet.ps1`, `global/commands/build.md`.
- **Acceptance:** `0.60.0 #3: ...` passes; `S30 AC6` and `T9.3 (b)` updated to the new behavior.
- **Depends on:** none
- **Refs:** commit 7eef38b; review issue 3.

### [x] T39.3 - close-unit commits: no doubled id prefix, no duplicate re-run commit, story commit required   (Story S39)
- **Goal:** one commit per unit, named once; a rolled-up story gets its own story-level close before other stories continue.
- **Touches:** `close-unit.ps1`, `global/commands/spec.md`, `global/commands/build.md`.
- **Acceptance:** the two `0.60.0 #14: ...` cases pass.
- **Depends on:** T39.1
- **Refs:** commit 12c3180; review issue 14.

