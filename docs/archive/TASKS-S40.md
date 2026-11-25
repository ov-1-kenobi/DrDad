# Archived tasks - story S40
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T40.1 - STATUS.md Snapshot regenerated on every close; `[status]` staleness finding   (Story S40)
- **Goal:** the dashboard's counts are always those of the commit they sit in.
- **Touches:** `close-unit.ps1`, `doc-stats.ps1`, `templates/_common/docs/STATUS.md`.
- **Acceptance:** `0.60.0 #4: ...` passes.
- **Depends on:** none
- **Refs:** commit 782acb4; review issue 4.

### [x] T40.2 - a story close sweeps `_tmp\` files older than an hour (`tidy -TmpOnly -OlderThanHours`)   (Story S40)
- **Goal:** scratch does not accumulate; an agent still working keeps its files.
- **Touches:** `tidy.ps1`, `close-unit.ps1`, the `_tmp/` line in the CLAUDE.md template.
- **Acceptance:** `0.60.0 #18: ...` passes.
- **Depends on:** none
- **Refs:** commit 5e3f0ae; review issue 18.

### [x] T40.3 - close-unit and dad doctor WARN when the shell is elevated   (Story S40)
- **Goal:** an Administrator agent shell is visible on every close.
- **Touches:** `close-unit.ps1`, `dad-doctor.ps1`.
- **Acceptance:** `0.60.0 #16 (warning part): ...` passes.
- **Depends on:** none
- **Refs:** commit ab4f9c9; review issue 16 (warning half).

