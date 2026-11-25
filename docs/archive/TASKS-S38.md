# Archived tasks - story S38
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T38.1 - new-project / upgrade-project: portable `.mcp.json`, v2 `DAD_HOME` pre-commit hook, doctor checks   (Story S38)
- **Goal:** no absolute kit or project path in a committed `.mcp.json`; the hook follows the kit when it moves.
- **Touches:** `new-project.ps1`, `upgrade-project.ps1`, `install-hooks.ps1`, `docs-dir.ps1`, `dad-doctor.ps1`.
- **Acceptance:** `0.60.0 #1: new-project writes a PORTABLE .mcp.json ...` and `0.60.0 #1 upgrade path: ...` pass.
- **Depends on:** none
- **Refs:** commit ddeb376; review issue 1; `VERIFICATION.md` issue 1.

### [x] T38.2 - API surface: skip test projects, write to `.claude\`, never commit; migrate a legacy `docs\` copy   (Story S38)
- **Goal:** the generated API surface is a build product: not indexed, not in git, no test assemblies.
- **Touches:** `api-surface.ps1`, `local-tools/ApiSurface.cs`, `close-unit.ps1`, `doc-stats.ps1`, `upgrade-project.ps1`, dev-agent / survey-agent / `/document` text.
- **Acceptance:** `0.60.0 #10: the API surface skips TEST projects ...` and `0.60.0 #10 upgrade path: ...` pass.
- **Depends on:** none
- **Refs:** commit b635882; review issue 10.

### [x] T38.3 - new-project creates `grades\gates-log.jsonl` in the initial commit; upgrade adds it   (Story S38)
- **Goal:** the gate log exists from the first commit.
- **Touches:** `new-project.ps1`, `upgrade-project.ps1`, `global/commands/scaffold.md`.
- **Acceptance:** `0.60.0 #15: scaffold creates grades\gates-log.jsonl ...` passes.
- **Depends on:** none
- **Refs:** commit cc76ad8; review issue 15.

