# Archived tasks - story S15
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T15.1 - Get-ProjectJunk must not report the kit's own dad-*.ps1 / dad-*.cmd scripts as stray   (Story S15)
- **Goal:** `doc-stats -Findings`' `[hygiene]` ad-hoc-file check and `dad tidy -Fix` stop treating
  `dad-run-summary.ps1` / `dad-run-summary.cmd` (and any future `dad-*` kit script) as stray summary files.
- **Touches:** `doc-stats.ps1` (function `Get-ProjectJunk`, the `$stray` computation, about lines 31-35).
- **Do:** 1. In `Get-ProjectJunk`, after the existing `$stray` filters (the `$strayRx` match and the user
  run-export filter), add one more `Where-Object` that drops any name matching `(?i)^dad-.+\.(ps1|cmd)$`.
  2. Put a comment above it stating the rule: "the kit's own scripts (dad-*.ps1 / dad-*.cmd) ARE the kit,
  never stray; only script extensions are exempt, so dad-notes.md or dad-summary.txt is still junk". 3. Do
  NOT touch `$strayRx`, the mangled-dir, binlog or solution logic, `tidy.ps1`, or the `[hygiene]` message
  text at about line 434. 4. Run `dad doc-stats -Junk` on this repo: `StrayFiles` must be empty.
- **Acceptance:** `powershell -NoProfile -File doc-stats.ps1 -ProjectDir . -Junk` prints `StrayFiles` empty
  on this repo (S15 AC3, first half), and `-Findings` no longer prints `[hygiene] ... ad-hoc status/summary`.
  A root with `IMPLEMENTATION_SUMMARY.md` still lists it (AC2).
- **Depends on:** none
- **Refs:** Story S15 (Behavior, AC1-AC3, Dev notes); R24 (computed checks must be right); Story S11
  Decision item 2 (the false positive that motivated this).
- **Context:** `tidy.ps1` line 38 obtains its list from `doc-stats.ps1 -Junk`, so fixing the shared helper
  fixes both surfaces with no tidy change. The exemption is a name-prefix-plus-extension rule chosen to
  survive new kit scripts (S15 Dev notes) instead of an allow-list of names. Kit text must be ASCII.

### [x] T15.2 - test-kit.ps1 Test-Case: kit scripts not flagged, real junk classes still flagged   (Story S15)
- **Goal:** lock the S15 fix with a regression case covering AC1, AC2 and AC3.
- **Touches:** `test-kit.ps1` (extend the existing junk-class Test-Case near line 3108-3134, the one that
  plants `IMPLEMENTATION_SUMMARY.md`, `STORY_S2_COMPLETE.md`, `completed_tasks.txt`, `msbuild.binlog`,
  `App.sln`/`App.slnx` and the mangled dir; or add a new `Test-Case` beside it using the same
  `New-Sandbox` / `Remove-Sandbox` pattern).
- **Do:** 1. AC1: in a fresh sandbox project with a `docs\DESIGN.md`, create ONLY `dad-run-summary.ps1` and
  `dad-run-summary.cmd` at the root; run `doc-stats.ps1 -ProjectDir $p -Findings` and assert the output does
  NOT match `ad-hoc status/summary file`; run `tidy.ps1 -ProjectDir $p` (dry run) and assert the output does
  NOT match `dad-run-summary` and the two files still exist. 2. AC2: in the existing junk-class case (which
  already asserts `ad-hoc status/summary file` is flagged), also plant `dad-run-summary.ps1` and add an
  assertion that the finding line does not name it while still naming `IMPLEMENTATION_SUMMARY.md`; plus
  plant `dad-notes.md` and assert it IS named (the exemption is script-extensions only). 3. AC3: assert
  `doc-stats.ps1 -ProjectDir $kit -Findings` (the kit repo itself) does not match `ad-hoc status/summary`.
  4. Run the full `.\test-kit.ps1`.
- **Acceptance:** `test-kit.ps1` prints `0 failed` with the new assertions present; temporarily reverting
  T15.1's filter makes the AC1 assertion fail (proving the test bites).
- **Depends on:** T15.1
- **Refs:** Story S15 (AC1, AC2, AC3); CLAUDE.md "Add a Test-Case for any bug you fix here".
- **Context:** existing pattern: `$out = & powershell -NoProfile -ExecutionPolicy Bypass -File $ds
  -ProjectDir $p -Findings 2>&1 | Out-String` then `Assert (<bool>) "message"`; `$kit` is the kit root
  variable and `$ds`/`$tidy` are the script paths, as used at about lines 3011 and 3115. Keep all text
  ASCII. AC3's "this repo" check is only valid once no other real stray file sits at the kit root.

