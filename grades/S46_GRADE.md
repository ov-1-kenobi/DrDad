# Story S46 - Catch-all - outliers of the 0.60.0 / 0.61.0 work, and what is still to do : report card

**Current grade: B**  (as of 2026-12-05, iteration 3)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-12-04        | B     | initial grade of the 35-task catch-all; no cap from evidence; held at B for the evidence-file gap on the roll-up task and the story text that stops at T46.18 |
| 2    | 2026-12-05        | B     | T46.36-T46.40 added after the close: clean code, 19 new cases, and iter-1 suggestion 1 fixed (T46.38). No cap from evidence. Still held at B: the evidence file is from 2026-12-04 and covers none of the five tasks, and the story text still stops at T46.18 |
| 3    | 2026-12-05        | B     | T46.41-T46.43 landed: iter-2 suggestion 1 fixed (late-close blocks), iter-2 suggestion 3 fixed (GUIDE wording), harness hang and CI fixes. No cap from evidence. Held at B: a late TASK close that is not the story's last open task records "no Test command in CLAUDE.md - tests NOT run" although the Fast test ran (seen live for T46.41 and T46.42), and the story text still stops at T46.18 |

## Assessment (this iteration)
Evidence (close-unit, 2026-12-04): tests exit 0, 120 ran; closes blocked for failing tests: 0; build-failure blocks: 0; open findings naming S46: 0; grade cap: none

Late-close blocks read (grades/S46_EVIDENCE.md:259-355):
- T46.41 at grades/S46_EVIDENCE.md:261 and T46.42 at grades/S46_EVIDENCE.md:325 both say "no Test command in CLAUDE.md - tests NOT run".
- T46.43 at grades/S46_EVIDENCE.md:344 says "tests exit 0, 149 ran" (the Story test, because T46.43 was the last open task).

So for T46.41 and T46.42 the evidence file shows NO test result. CLAUDE.md does have a `Test:` and a `Fast test:` line, and close-unit refuses a task close on a failing Fast test (close-unit.ps1:884-902), so both must have passed it. But the file does not record that, and the line it writes is false. I have no shell and did not see any suite run. The cases below were read, not run.

Scope read:
- Specs: docs/TASKS.md:1004-1060 (T46.41-T46.43) and docs/STORIES.md:1508-1520.
- Code: close-unit.ps1:278-334 (`Get-CommitEvidenceLines`, `Add-LateEvidenceBlock`), close-unit.ps1:342-414 (`Write-StoryEvidence`), close-unit.ps1:875-944 (Fast/Story test), close-unit.ps1:1128-1146 (late-close detection) and close-unit.ps1:1250-1279 (step 2a and the late path).
- Other files: motion-check.ps1:501-504,558 and docs/GUIDE.md:108.
- Cases: test-kit.ps1:1037-1068 (shell-neutral) and test-kit.ps1:15175-15276 (T46.41 (a)-(f)). Located but not read in full: test-kit.ps1:13624 (T46.43 free-locks), test-kit.ps1:20470-20481 (T46.43 (a)/(b)) and test-kit.ps1:23909 (S67 AC8).

- Correctness:
  - T46.41 is mostly right.
    - Late detection runs before the tick, and an already-[x] task is excluded (close-unit.ps1:1136,1143).
    - The block is appended, never rewritten, and adds no `Evidence (close-unit` line (close-unit.ps1:331-332).
    - Shas are de-duplicated against the whole file (close-unit.ps1:323).
    - The commit-line helper is shared with the roll-up writer (close-unit.ps1:287,407).
    - `$origEvidence` is set on the late path, so a refusal restores the file (close-unit.ps1:1272). A failure WARNs (close-unit.ps1:1278).
  - DEFECT in T46.41: the late test line reuses step 2a's `$tcmd`/`$count` (close-unit.ps1:1269-1271). These are set only when `$predictedStory` is set (close-unit.ps1:914-930). A late task that is NOT the story's last open task runs only the Fast test (`$fcount`, close-unit.ps1:885), so it falls through to the "no Test command" text. That breaks the spec, which says "at a task close `<count>` is the Fast test count this close ran" (docs/TASKS.md:1012).
  - T46.42: every `cmd /c` call has `<NUL` before its redirects, with the dated reason comment (test-kit.ps1:1048-1063). The exit assertions are unchanged.
  - T46.43: motion-check emulates `no-preference` before navigation (motion-check.ps1:501-504) and `reduce` only for the reduced frames (motion-check.ps1:558). The C8 as-built line is filed as an open question (docs/TASKS.md:1357), and DESIGN.md is not edited, as instructed.
- Acceptance: T46.41 (a)-(e) exist exactly as named, plus an extra (f) for an idempotent re-close (test-kit.ps1:15260-15276). The gap: in (a) and (b), each late task is the story's ONLY open task (test-kit.ps1:15181-15200), so `$predictedStory` is set and no case covers the case that misfires in real use. T46.42 and T46.43 depend on CI and a full-run report (a run id, seeded hangs) that is not on disk. I could not verify the seeded-failure proofs. The commit subject "CI green" for fa4a711 is the only trace of them.
- Design: no contract divergence. motion-check's new normal-frame emulation is a C8 as-built change that is correctly routed to `/design` rather than edited into a LOCKED DESIGN. T46.42 touched close-unit.ps1 (+11, grades/S46_EVIDENCE.md:349) although its spec says not to (docs/TASKS.md:1037). The commit subject names it as a "late-close guard", which matches close-unit.ps1:327-329. That is small scope creep, but justified by case (f).
- Quality: idiomatic PS 5.1 and ASCII; `$ErrorActionPreference` is restored in `finally` blocks (close-unit.ps1:284-285,307-312). Iteration-1/2 suggestion 4 is still open: the silent `catch { }` around Task commits (close-unit.ps1:410).
- Hygiene:
  - Iteration-2 suggestion 3 is fixed: docs/GUIDE.md:108 now says each flag lifts its own skip.
  - Each task has its own commit and a CHANGELOG line where its spec required one.
  - The story text still says "T46.5 to T46.18" (docs/STORIES.md:1511) and "T46.7-T46.18" (docs/STORIES.md:1519), while the story now runs to T46.43.
- Verification mode (ACs touching machine state):
  - T46.41: live-sandboxed. Throwaway git repos come from `New-Sandbox`/`Get-T4641Rolled` (test-kit.ps1:15177-15190).
  - T46.43 group A seed: it asks for the OS animation setting to be toggled (docs/TASKS.md:1048), which is real machine state. From disk I cannot tell whether that was done live and restored, or whether the fixture seed was used instead. Raised as [human] below.
  - T46.42 hang seed (a process tree killed by PID): code-review-only from my side, because the report is not on disk.

## Suggestions (prioritized; tag each so the team knows who acts)
1. [dev] Fix the late-close test line in close-unit.ps1:1269-1271. When `$predictedStory` is not set, build it from the Fast test result: `tests exit 0, $fcount ran`, or `fast tests passed (no test count)` when `$fcount -lt 0`. Today a non-last late task records "no Test command in CLAUDE.md - tests NOT run" (grades/S46_EVIDENCE.md:261,325), which contradicts CLAUDE.md and docs/TASKS.md:1012. Add a `T46.41 (g)` case to test-kit.ps1 near line 15276: add T1.4 and T1.5 together, close T1.4 only, and assert `tests exit 0, \d+ ran` in the T1.4 block. Show it failing against today's code first.
2. [human] docs/STORIES.md:1511,1519 still stop at T46.18, but S46 has absorbed T46.19-T46.43 (feature work in close-unit, change-lib, motion-check, verify-lib and scan-secrets). Decide whether scribe-agent appends a dated note listing them, or whether future follow-ups go to a new story. This is the third iteration this suggestion has been carried.
3. [human] For T46.43's group-A seed and T46.42's hang seed (both touch real machine state: the OS animation setting, and processes killed by PID), confirm from the dev report that the setting was restored and no process was left running. Also confirm the CI run id behind "CI green" (fa4a711), because nothing on disk records it.
4. [dev] close-unit.ps1:410: replace the silent `catch { }` around `## Task commits` with a `(unavailable: <message>)` line (carried from iterations 1-2).
5. [human] Carried, still unanswered in docs/: T46.17 questions (4)-(6); whether T46.2's `-PrunePermissions` AC was verified live-sandboxed; and whether R45 needs a `/change` to name the `Story test:` line.
