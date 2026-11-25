# Archived tasks - story S18
<!-- Task bodies moved out of docs/TASKS.md by archive-tasks.ps1 when the story closed. The task HEADINGS
     (and their [x]) are still in TASKS.md; this file is the record of what each task asked for. Not indexed. -->

### [x] T18.1 - close-unit -RequireGrade: computed citation check on the grade card   (Story S18)
- **Goal:** a grade card that cites nothing checkable FAILS `close-unit -RequireGrade`; a card citing a real test name or `test-kit.ps1` line range, with every `file:line` resolvable, passes.
- **Touches:** `close-unit.ps1` (function `Test-GradeCard`, ~line 197-204; caller at ~line 502-508 needs no change); `test-kit.ps1` (fixture cards at ~line 4463 in "close-unit refuses a STORY close when tests run zero tests" and ~line 4534 in "close-unit -RequireGrade refuses a story with no real grade card").
- **Do:** In `Test-GradeCard`, after the existing size and `## Grade history` checks (keep them unchanged), read the card text and add two computed checks, returning a one-line problem string like the existing ones:
  1. CITES SOMETHING: the card must contain at least one of (a) a `test-kit.ps1:<n>` or `test-kit.ps1:<n>-<m>` reference, or (b) a backtick- or double-quote-quoted name that exactly equals the name of a `Test-Case "<name>"` in the project's `test-kit.ps1`, or (c) a `file:line` citation that passes check 2 (any file). If none: `grade card cites no test name, test-kit.ps1 line range or resolvable file:line`.
  2. EVERY `file:line` RESOLVES: match `([\w./\\-]+\.(ps1|cmd|md|cs|json|py|ts|js|yml|yaml|csproj|sln)):(\d+)(?:-(\d+))?`. Resolve the path relative to `$proj` (forward or back slashes); if not found there, accept a UNIQUE file of that name found under `$proj` excluding `.git`, `_tmp`, `bin`, `obj`, `node_modules`; else FAIL `grade card cites missing file <path>`. Line count = number of lines in the file; the largest cited number (n, or m of a range) must be <= line count, else FAIL `grade card cites <path>:<n> but the file has <count> lines`. Report the first failure only.
  3. Deterministic, cheap, no quality judgement, no network. If the project has no `test-kit.ps1`, skip (a) and (b) only.
  4. GRANDFATHER DECISION (state it in a comment above the function): the check runs only inside `close-unit -RequireGrade` at the moment a story is closed. It never rescans `grades\`, so the existing cards `S1_GRADE.md` to `S12_GRADE.md` are grandfathered and need NO backfill; `doc-stats` is unchanged (it only checks a card exists). A re-grade of an old story does go through the new check.
  5. The two existing test fixtures use a card whose body is `'detail. ' * 120` and would now FAIL: add one resolvable citation to each, e.g. append `` `close-unit.ps1:1` `` to the Assessment text (kit file, line 1 exists). Do not weaken the check.
- **Acceptance:** with a sandbox project, a >=800 byte card with the three headings but no citation exits non-zero from `close-unit -Id S1 -RequireGrade` with the message above; the same card plus `close-unit.ps1:1` (file present in sandbox) exits 0; the two edited fixtures still pass. Informational: running the check function over `grades\S1..S12` is not required to pass.
- **Depends on:** none
- **Refs:** Story S18 (Behavior 1, AC1, AC2, AC4, Dev notes); Story S11 Decision (2026-09-30); `docs/DESIGN.md` R24, R32.
- **Context:** current `Test-GradeCard` only checks existence, `>=800` bytes and `## Grade history`. `$proj` is the project dir variable in close-unit.ps1. `-RequireGrade` turns the returned string into a blocking `$problems` entry; without it it is only a warning. `build.md` step 5's gate names `## Assessment` and `## Suggestions` too, but close-unit does not check them today - leave that as is. ASCII only.

### [x] T18.2 - build.md: post-hygiene doc-stats re-check + neutral grading prompts   (Story S18)
- **Goal:** `/build` re-runs `dad doc-stats -Findings` after hygiene-agent and treats a clean claim contradicted by a `[hygiene]`/`[integrity]` finding as CONTRADICTED and blocking; grading prompts are neutral; step 5 tells graders the card is computed-checked.
- **Touches:** `global\commands\build.md` (per-STORY steps 5-7, ~lines 148-162; small insertions only).
- **Do:**
  1. Step 5: append a sentence: the gate now also requires the card to cite at least one test name or `test-kit.ps1` line range and every `file:line` to resolve (close-unit `-RequireGrade` enforces it); a card that cites nothing checkable is sent back.
  2. Step 5 (new "Neutral prompt" sentence, also stated as a convention): give grade-agent ONLY the story id and evidence pointers (STORIES.md section, TASKS.md, `grades/` card path, the test command). Do NOT pass your own list of suspected defects or known issues - it biases the grade.
  3. Step 6: after hygiene-agent returns, run `dad doc-stats -Findings` and the project's test command yourself and compare. If hygiene reported the project clean but a `[hygiene]` or `[integrity]` finding is present (or the suite fails), relay the disagreement as `CONTRADICTED` with the finding text; a CONTRADICTED report BLOCKS the story close (step 7) until resolved (fix, or a human-approved explanation).
  4. Keep the file ASCII and keep all other steps unchanged.
  5. Do NOT run `install.cmd`. In your completion report tell the human: installed global commands are copies, so `install.cmd` must be re-run for the change to take effect.
- **Acceptance:** `Select-String global\commands\build.md` finds `doc-stats -Findings` inside steps 5-7 text, the word `CONTRADICTED` next to `blocks`/`BLOCKS`, and `Neutral prompt` (or `neutral`); the file has no non-ASCII bytes.
- **Depends on:** T15.1 (the `Get-ProjectJunk` false positive must be fixed before a `[hygiene]` finding may block a close)
- **Refs:** Story S18 (Behavior 2 and 3, AC3); Story S11 Decision (failures 2 and 3: S10 hygiene reported clean while `doc-stats` flagged two files; graders biased by known-issue lists); `docs/DESIGN.md` R24, R32.
- **Context:** current step 5 text: "grade-agent -> grade the completed STORY. It writes `grades/<story id>_GRADE.md` ... Gate ... at least 800 bytes ... `## Grade history`, `## Assessment`, `## Suggestions`". Step 6: "hygiene-agent (give it the story id) -> applies the card's `[mechanical]` items ... then rebuilds." Step 7 runs `dad close-unit -Id <story id> -Title "<story> polish" -RequireGrade`. `doc-stats -Findings` emits tagged findings; there are 9 `[hygiene]`/`[integrity]` mentions in `doc-stats.ps1`. Do not edit grade-agent.md or hygiene-agent.md.

### [x] T18.3 - test-kit cases for S18 (AC1-AC4)   (Story S18)
- **Goal:** `test-kit.ps1` proves the citation gate and that the build.md text landed.
- **Touches:** `test-kit.ps1` (new `Test-Case` blocks immediately after `"close-unit -RequireGrade refuses a story with no real grade card"`, ~line 4540).
- **Do:** Copy that test's sandbox shape (`New-Sandbox`, git init, `Remove-Sandbox`, `if (-not $haveGit) { return }`, `-SkipVerify -NoReindex -RequireGrade`). Cases:
  1. AC1: stub-with-headings card (>=800 bytes, `## Grade history`/`## Assessment`/`## Suggestions`, no citation) -> exit non-zero and story not DONE; then a card citing `` `close-unit.ps1:1` `` after copying a small `close-unit.ps1` stub into the sandbox project root -> exit 0 and DONE. Add a variant citing an exact existing `Test-Case "<name>"` in a sandbox `test-kit.ps1` -> exit 0.
  2. AC2: card citing `close-unit.ps1:99999` -> non-zero; card citing `nosuchfile.ps1:3` -> non-zero.
  3. AC3: read `global\commands\build.md` raw and assert it contains `doc-stats -Findings`, `CONTRADICTED`, and the neutral-prompt sentence (assert on the literal phrases T18.2 wrote).
  4. AC4: run the full suite `.\test-kit.ps1` and confirm `0 failed`.
- **Acceptance:** `.\test-kit.ps1` prints `0 failed` and the new case names appear in its output; reverting T18.1's check makes the AC1/AC2 cases fail (verify, then restore).
- **Depends on:** T18.1, T18.2
- **Refs:** Story S18 (AC1-AC4); CLAUDE.md "Add a Test-Case for any bug".
- **Context:** existing pattern: `Test-Case "name" { ... Assert <bool> "message" }`, `$kit` = kit root, `$cu = Join-Path $kit "close-unit.ps1"`. Suite must run without network and without touching the real `%USERPROFILE%\.claude`. ASCII only.

