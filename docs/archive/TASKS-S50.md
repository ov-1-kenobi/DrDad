# Archived tasks - story S50
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T50.1 - [e2e] upgrade-project adds `- Human-gate WIP limit: 10` when the project's CLAUDE.md has no such line   (Story S50)
- **Goal:** story S50 AC1-AC4 in one task: the line is added by default, an existing line (a number or `off`) is never touched, line endings survive, and the documents say so.
- **Touches:** `upgrade-project.ps1`, `README.md`, `docs/GUIDE.md`, `CHEATSHEET.md`, `test-kit.ps1`
- **Do:**
  1. Read `upgrade-project.ps1` from the comment `# 0.61.0 (issue 7): Human-in-loop is YOUR section, so the WIP limit is never injected either.` (about line 435) and the code above it that refreshes kit-owned sections and preserves line endings (S27: Grep `S27` in the script and in `test-kit.ps1`). Read the heading `templates/generic/CLAUDE.md` puts above its `- Human-gate WIP limit: 3` line.
  2. Cases FIRST, next to the existing `0.61.0 #7:` case (Grep it) and the S27 cases, named `S50 AC1: ...`, `S50 AC2: ...`, `S50 AC3: ...`: fixtures for (i) heading present, no line; (ii) no heading; (iii) line present with `3`; (iv) line present with `off`; (v) CRLF file with the heading and no line. Assert as the story's AC1-AC3 say, plus: `doc-stats.ps1 -HumanGates` on fixture (i) after the upgrade prints the limit 10, and on fixture (iv) says nothing is enforced; a second upgrade leaves each file byte-identical. Show the AC1 case FAILING first.
  3. Replace the OPTIONAL note with the injection: add the line under the heading, or append heading and line; write with the file's own line endings and encoding (no BOM); print one line saying what was added, that close-unit will now refuse the first task of a new story while more than 10 stories wait only on a human task, and that `- Human-gate WIP limit: off` (or another number) is yours to set. Keep the `Fast test:` note above it exactly as it is - that one stays optional.
  4. Check that `close-unit.ps1` and `doc-stats.ps1` treat `off` as "no limit" without an error (their regex needs digits; read the two call sites and add a case line if nothing covers a non-numeric value).
  5. Documents: where each of README, GUIDE and CHEATSHEET describes the limit (Grep `Human-gate WIP limit`; add one sentence in the one or two places it is described - do not add a new section): an upgrade adds it at 10 when the project has none; `off` declines.
- **Acceptance:** the three cases pass and AC1 failed before the change; `-Only "S50|0\.61\.0 #7|S27|upgrade-project"` passes with the filtered runner.
- **Depends on:** T48.6
- **Context:** Story S50; the owner's decision of 2026-11-24: "yes, limit 10". New projects keep the template's 3. The limit is read by `Human-gate WIP limit\*{0,2}\s*:\s*(\d+)` in `close-unit.ps1` (about line 483) and `doc-stats.ps1` (about line 266). `upgrade-project.ps1` refuses to run against a kit checkout (S26), so every fixture is a sandbox project under the temp folder. Filtered runner: `powershell -NoProfile -ExecutionPolicy Bypass -File .\_tmp\run-cases.ps1 -Only "<regex on the case name>"`.

