# Story S86 - `dad run-summary` counts SUBAGENT tokens (R40, C4e) : report card

**Current grade: A-**  (as of 2026-12-16, iteration 1)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-12-16        | A-    | initial implementation (T86.1 39dfa1d, T86.2 at this close); no cap - minus for unverifiable seed evidence, a stale C4e status line and two thin edges |

## Assessment (this iteration)
Evidence (close-unit, 2026-12-16): tests exit 0, 37 ran; closes blocked for failing tests: 0; build-failure blocks: 0; open findings naming S86: 0; grade cap: none

Sources read: grades/S86_EVIDENCE.md (task commit 39dfa1d touched dad-run-summary.ps1 +105/-, test-kit.ps1 +104; T86.2 not yet committed at that close), docs/STORIES.md:2397-2413, docs/TASKS.md:2317-2359, docs/DESIGN.md:2100-2164 (C4e), dad-run-summary.ps1:202-308, test-kit.ps1:16074, 16213, 16278, 16309, 16405-16567, 29845, docs/GUIDE.md:487-492, CHANGELOG.md:21-22.

- Correctness: matches C4e. File set is built only inside the `Test-Path $tp -PathType Leaf` branch (dad-run-summary.ps1:263-272), so a missing M reads no subagent file; `Get-ChildItem -Filter "agent-*.jsonl" -File` with no `-Recurse` (dad-run-summary.ps1:271) excludes `.meta.json` and `nested\`. One `$best` table across all files with per-field MAX (dad-run-summary.ps1:205-243); the window and every skip rule are applied per entry in every file (dad-run-summary.ps1:217-237). Main opens unwrapped (C4a error line stands), subagent opens are counted when they fail (dad-run-summary.ps1:212-213). Source text and the by-source line are the pinned C4e strings (dad-run-summary.ps1:280-289), the by-source line only when `SubN -gt 0`.
- Acceptance:
  - AC1 covered: "T86.1 S86 AC1 (C4e worked example)" (test-kit.ps1:16428-16437, exact `-ceq` on the by-source line, meta and nested 9999 entries would break the totals); "T86.1 S86 AC1 (one id in two files)" (test-kit.ps1:16439-16450); plus "T86.2 S86 AC1 (synthetic)" (test-kit.ps1:16557-16567).
  - AC2 covered: "T86.1 S86 AC2 (no subagents folder)" incl. the empty-folder variant (test-kit.ps1:16452-16465); "T86.1 S86 AC2 (missing main)" (test-kit.ps1:16467-16477).
  - AC3 covered: "T86.1 S86 AC3 (unreadable subagent file)" via FileShare None (test-kit.ps1:16479-16490); "T86.1 S86 AC3 (window)" (test-kit.ps1:16492-16501, msg_old at now-2h vs `Start1h`, test-kit.ps1:16074). The two drift cases were not touched; only the three source-text regexes were widened (test-kit.ps1:16213, 16278, 16309) as T86.1 Do 5 prescribes.
  - AC4 covered: "T86.2 S86 AC4 [e2e]" runs both verbs through `dad.cmd` (test-kit.ps1:16503-16541), asserts msg_old IS journaled but outside the window and msg_meta / msg_nested are not, and compares sums to run-summary's numbers.
  - Seeds (S86 Dev notes; TASKS T86.1 Do 8, T86.2 Do 6): NOT verifiable from the repo - the dev/qa reports that would show each case failing against its seed are not persisted; I could not confirm them.
- Design: no scope creep - no per-agent breakdown, stamps `$MeasuredClaudeCodeVersion` untouched, `spend-log.ps1` unchanged (absent from the 39dfa1d stat). T85.3's stale parenthetical was removed (test-kit.ps1:29845). docs/DESIGN.md:2102 still reads "Status: PROPOSED ... Not yet implemented" for C4e, which is now false (same pattern as S85's open question (e) on C14).
- Quality: readable, follows surrounding idioms (StreamReader kept, `ToString("N0", $inv)`). Nits: dad-run-summary.ps1:242 is effectively dead because main is always read first (files list at :207-208), so an id first stored from main already has source `main`; an IOException raised MID-READ of a subagent file (after open succeeds) escapes the inner `try/finally` at :215-245 to the outer catch at :308 and turns the whole tokens line into `not available (error: ...)` rather than counting the file as unreadable. The all-files-unreadable edge (note says "no subagents folder" while the folder exists) is already logged as a default-taken open question (docs/TASKS.md:2359) and has no case.
- Hygiene: GUIDE bullet updated (docs/GUIDE.md:489-492), CHANGELOG S86 paragraph in 0.66.1 in-progress (CHANGELOG.md:21-22), pinned by "T86.2 S86 docs" (test-kit.ps1:16543-16555). No C# change, so the Story test at close is the right gate per CLAUDE.md.
- Verification mode: no AC touches real machine state - every case writes its fixture to a `New-RsFixture` / `New-Sandbox` sandbox or a `dadkit_s86_<guid>` temp folder and removes it in `finally`; run-summary is read-only and the e2e spend-log writes only to the sandbox project's `_tmp\spend`. Live-sandboxed, per the close evidence (37 ran, exit 0).

## Suggestions (prioritized; tag each so the team knows who acts)
1. [human] docs/DESIGN.md:2102 still marks C4e "PROPOSED ... Not yet implemented"; DESIGN is LOCKED, so flipping it to implemented needs a `/change` (could ride with S85 open question (e) for C14). Also confirm the default taken in docs/TASKS.md:2359 (all subagent files unreadable -> note plus unreadable count).
2. [dev] dad-run-summary.ps1:215-245 - wrap the read loop of a SUBAGENT file so an IOException after open counts it in `$subUnreadable` (and drops its partial entries or keeps them, decided explicitly) instead of failing the whole tokens line via :308; add a case. Also add `$x.By` assertions to the AC3 window and unreadable cases (test-kit.ps1:16488, 16499) so the by-source split is pinned there too.
3. [mechanical] dad-run-summary.ps1:242 - the `if ($src -eq "main") { $p[4] = "main" }` reassign never changes state given main-first ordering; either drop it or reword the comment to say it is a guard for the ordering at :207-208.
4. [human] Seed evidence: S86 Dev notes require every new Test-Case to be shown failing against a seed; no persisted report proves it. Decide whether qa reports (or a one-line seed log in the task) should be kept so a grader can verify this rule.
