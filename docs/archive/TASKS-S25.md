# Archived tasks - story S25
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T25.1 - test-kit: Copilot stamp check over EVERY stamp, factored into a function; the real-repo C2f case uses it   (Story S25)
- **Goal:** the C2f drift case compares EVERY `MEASURED <date> against GitHub Copilot CLI <v>` stamp in `docs/DESIGN.md` with install.ps1's `$CopilotMeasuredVersion`, through one small function that fixture cases (T25.2) can call.
- **Touches:** `test-kit.ps1` only - the case `"the measured Copilot version cannot drift between DESIGN's C2 and install.ps1 (C2f)"` (lines 1562-1590 as of this map; anchor by name) and one new function defined directly ABOVE it. NOT `docs/DESIGN.md`, NOT `install.ps1`, NOT `dad-doctor.ps1`.
- **Do:**
  1. Above the case add `function Get-CopilotStampProblems([string]$Text, [string]$Constant, [string]$Label = "DESIGN.md")` returning a string array of problems (empty = all good):
     - `$ms = [regex]::Matches($Text, 'MEASURED\s+\d{4}-\d{2}-\d{2}\s+against\s+GitHub\s+Copilot\s+CLI\s+([0-9][0-9.]*)')` - the EXISTING regex from line 1574, byte-identical, but `Matches` not `Match` (it already ignores the `against Claude Code` stamp in C4a).
     - zero matches -> return one problem `"$Label carries no 'MEASURED <date> against GitHub Copilot CLI <version>' stamp"` (never pass vacuously).
     - for each match: `$v = $m.Groups[1].Value.TrimEnd('.')` (a stamp ending a sentence would otherwise capture the period); `$line = ([regex]::Matches($Text.Substring(0, $m.Index), "`n")).Count + 1`; if `$v -ne $Constant` add `"${Label}:$line stamped $v != $Constant"`.
  2. In the case keep lines 1568-1571 (reading the constant) unchanged; replace lines 1573-1578 (single `Match`, its Assert, the equality Assert) with: read `docs\DESIGN.md` `-Raw`; `$probs = @(Get-CopilotStampProblems $design $constant)`; `Assert ($probs.Count -eq 0) ("Copilot MEASURED stamp(s) disagree with install.ps1's `$CopilotMeasuredVersion (C2f/C5f: ONE constant for C2 and C5) - re-measure, then update the constant AND every stamp: " + ($probs -join '; '))`.
  3. Unchanged: the dad-doctor read-not-copy assertions (lines 1580-1583) and the guards loop (1585-1589); the case name; the comment (append one line: C5f extends the check to every stamp).
  4. ASCII only, PowerShell 5.1.
- **Acceptance:** `.\test-kit.ps1 -SkipBuild` shows the case on a PASS line against the real `docs/DESIGN.md` (two stamps today, C2 ~line 682 and C5 ~line 1310, both 1.0.89 = the constant at install.ps1:32); C5f worked example: temporarily changing the C5 stamp in a COPY of the text to `1.0.95` (do NOT edit `docs/DESIGN.md` - T25.2 does this as a fixture) yields exactly one problem, `DESIGN.md:<line of the C5 stamp, ~1310 today> stamped 1.0.95 != 1.0.89` (the line is computed, so it follows any DESIGN edit).
- **Depends on:** T24.3 (sequenced: both edit `test-kit.ps1`)
- **Refs:** Story S25 (Behavior, Dev notes, AC4); `docs/DESIGN.md` C2f, C5f (DECIDED 2026-10-01, OPEN-3 = A) and its worked example; install.ps1:32; test-kit.ps1:1562-1590.
- **Context:** `$CopilotMeasuredVersion = "1.0.89"` (install.ps1:32) covers C2 AND C5 (C5f): the constant may not move until every Copilot stamp moves with it. Today the case uses `[regex]::Match`, so it checks only the FIRST stamp (C2's) and a stale C5 stamp passes silently. The prose lines in C5f that quote `MEASURED <date> against GitHub Copilot CLI <v>` do not match the regex (`<date>` is not digits), so they are not stamps.

### [x] T25.2 - test-kit fixture cases for S25 (AC1-AC3) + full suite   (Story S25)
- **Goal:** `test-kit.ps1` proves the every-stamp check passes with two matching stamps, fails naming the SECOND stamp's line when it mismatches, and fails on zero stamps.
- **Touches:** `test-kit.ps1` (one new `Test-Case` directly after the C2f case `"the measured Copilot version cannot drift between DESIGN's C2 and install.ps1 (C2f)"`; that case stays as T25.1 left it).
- **Do:**
  1. Name: `"S25: the Copilot stamp check covers EVERY MEASURED stamp, not just the first (AC1-AC3)"`. No sandbox needed: fixtures are in-memory strings built from line arrays joined with "`n", so line numbers are exact. Call T25.1's `Get-CopilotStampProblems` with constant `1.0.95`.
  2. AC1: line 1 `# Design`, line 2 `### C2: x`, line 3 `- **Status: MEASURED 2026-09-29 against GitHub Copilot CLI 1.0.95 on Windows.**`, line 4 ``, line 5 `### C5: y`, line 6 `  MEASURED 2026-09-30 against GitHub Copilot CLI 1.0.95` -> 0 problems.
  3. AC2 (C5f worked example): the same with line 6 at `1.0.89` -> exactly 1 problem, equal to `DESIGN.md:6 stamped 1.0.89 != 1.0.95` (the first stamp, line 3, is not named).
  4. AC3: the same text with both stamp lines replaced by prose without `MEASURED <digits-date>` -> exactly 1 problem containing `carries no`.
  5. Also: a text holding only `MEASURED 2026-09-30 against Claude Code 2.1.285` -> the zero-stamps problem (the Claude Code stamp is not a Copilot stamp).
  6. AC5: run `dotnet build local-tools\local-tools.csproj -c Release`, then the full `powershell -NoProfile -ExecutionPolicy Bypass -File .\test-kit.ps1` -> `0 failed`.
- **Acceptance:** the full `.\test-kit.ps1` prints `0 failed` and the new case name appears on a PASS line; temporarily changing T25.1's `Matches` loop back to a single `[regex]::Match` makes the AC2 assertion fail (verify, then restore).
- **Depends on:** T25.1
- **Refs:** Story S25 (AC1-AC5); `docs/DESIGN.md` C5f worked example (C2 bumped to 1.0.95, C5 left at 1.0.89 -> FAIL naming C5's stamp); test-kit.ps1 C2f case (~1562).
- **Context:** pattern: `Test-Case "name" { ... Assert <bool> "message" }`, `$kit` = kit root. Assert on the exact problem string with `-eq` (no regex metacharacter trouble). The function counts lines by "`n", so fixtures joined with "`n" or "`r`n" give the same numbers. ASCII only; needs no network, no files outside memory.

### [x] T25.3 - S25 cleanup: assert a sentence-ending Copilot stamp (version then a period) gives 0 problems   (Story S25)
- **Goal:** the S25 Test-Case proves the `TrimEnd('.')` in `Get-CopilotStampProblems`: a stamp whose version ends a sentence (`... against GitHub Copilot CLI 1.0.95.`) with constant `1.0.95` yields 0 problems.
- **Touches:** `test-kit.ps1` only - the existing Test-Case `"S25: the Copilot stamp check covers EVERY MEASURED stamp, not just the first (AC1-AC3)"` (anchor by name; locate by content, not line number), one new assertion added at the end of its body (after the Claude Code stamp assertion, before the closing `}`). NOT `Get-CopilotStampProblems` itself, NOT the C2f case, NOT the existing AC1/AC2/AC3/Claude-Code assertions, NOT `docs/`.
- **Do:**
  1. At the end of the S25 case body add a comment (a stamp ending a sentence captures the trailing period; `TrimEnd('.')` must drop it) and: `$p5 = @(Get-CopilotStampProblems 'Verified: MEASURED 2026-09-30 against GitHub Copilot CLI 1.0.95.' $c)`; `Assert ($p5.Count -eq 0) ("a stamp ending a sentence ('... CLI 1.0.95.') must match constant 1.0.95, got: [" + ($p5 -join '; ') + "]")`. `$c` is the case's existing `"1.0.95"`. Single-quoted fixture string, so `$`-free text needs no escaping.
  2. Mutation check: temporarily change `$v = $m.Groups[1].Value.TrimEnd('.')` in `Get-CopilotStampProblems` to `$v = $m.Groups[1].Value`, run `powershell -NoProfile -ExecutionPolicy Bypass -File .\test-kit.ps1 -SkipBuild`, confirm the S25 case FAILS on the new assertion (problem `DESIGN.md:1 stamped 1.0.95. != 1.0.95`), then RESTORE the `TrimEnd('.')` exactly.
  3. Run `dotnet build local-tools\local-tools.csproj -c Release`, then the full `powershell -NoProfile -ExecutionPolicy Bypass -File .\test-kit.ps1`.
- **Acceptance:** the full `.\test-kit.ps1` prints `0 failed` and the existing case `"S25: the Copilot stamp check covers EVERY MEASURED stamp, not just the first (AC1-AC3)"` is still on a PASS line (its AC1/AC2/AC3/Claude-Code assertions unchanged); mutation: removing `TrimEnd('.')` makes the new assertion fail - verify, then restore.
- **Depends on:** T25.2 (sequenced last in the Build order, after T24.4: shares `test-kit.ps1`)
- **Refs:** Story S25 (Behavior, Dev notes); grades/S25_GRADE.md suggestion 3 [dev] (human-approved as a cleanup task 2026-10-03); T25.1 Do step 1 (the `TrimEnd('.')` rationale); `docs/DESIGN.md` C5f; test-kit.ps1 `function Get-CopilotStampProblems` and the S25 Test-Case named above.
- **Context:** the stamp regex `MEASURED\s+\d{4}-\d{2}-\d{2}\s+against\s+GitHub\s+Copilot\s+CLI\s+([0-9][0-9.]*)` captures `1.0.95.` when the version ends a sentence; `Get-CopilotStampProblems` trims it with `$m.Groups[1].Value.TrimEnd('.')` before comparing to the constant, but no fixture exercised that (every existing fixture's version is followed by a space or end of string). Problem strings have the shape `"${Label}:$line stamped $v != $Constant"` (Label defaults to `DESIGN.md`). This task does NOT reopen Story S25 (see the Build order note): S25 stays DONE. Test pattern: `Test-Case "name" { ... Assert <bool> "message" }`. ASCII only, PowerShell 5.1; no network, no files.

