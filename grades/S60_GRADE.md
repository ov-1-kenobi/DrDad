# Story S60 - `dad motion-check` in full (tunable minimum, every argument, five exit codes, clean-up) : report card

**Current grade: A**  (as of 2026-11-30, iteration 2)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-11-30        | A     | initial grade of the completed story (T60.1-T60.4); no cap (grade cap: none, 0 blocked closes, 0 open findings) |
| 2    | 2026-11-30        | A     | suggestions 1 (RESULT line and exit code only after every output is written, held by 'S60 AC5 (exit 4, after the capture)') and 2 (`$null -eq $r`) applied by dev-agent during story close (uncommitted); citations re-resolved; grade unchanged, no cap |

## Assessment (this iteration)
Evidence (close-unit, 2026-11-30): tests exit 0, 544 ran; closes blocked for failing tests: 0; build-failure blocks: 0; open findings naming S60: 0; grade cap: none

Note: the evidence line above is from the story close. It does not cover the new case 'S60 AC5 (exit 4, after the capture)' or the working-tree edits to motion-check.ps1. I did not see either of them run (no shell).

Sources read: docs/STORIES.md:1864-1892 (S60), docs/TASKS.md:1364-1442 (T60.1-T60.4), motion-check.ps1 (the whole script, 1-660, re-read in this iteration), test-kit.ps1:18307-18347, 18528-18591, 18703-18922, docs/RECIPES.md:162-167, CHANGELOG.md:25-26. No docs/archive/TASKS-S60.md exists (the tasks are still in docs/TASKS.md).

- Correctness: matches C8 as S60 states it.
  - Parameters: exactly the eight plain-string names, with no `[CmdletBinding()]` (motion-check.ps1:17-26). The reason is documented: under `-File` a binding error would exit 1, which reads as STATIC (motion-check.ps1:8-10).
  - Schedule: the cycle is base-200 / base / base+200, timed from one request to the next (motion-check.ps1:536-551). The reduced-motion frames come after a 300 ms wait and are `-IntervalMs` apart (motion-check.ps1:553-565). Times are measured from frame 1's request (motion-check.ps1:567-568).
  - Rule: the number of pairs needed lives in ONE function, `Get-MotionPairsNeeded` (motion-check.ps1:51). The comparison uses the unrounded score (motion-check.ps1:582-584).
  - STYLE.md: ONE reader, `Read-MotionStyle`, applies C8's two patterns one line at a time, anchored at the start of the line (motion-check.ps1:220-253). The minimum is parsed with the invariant culture, and a value below 0.05 gives a warning (motion-check.ps1:373-384). Each "not declared" case has its own note (motion-check.ps1:385-399).
  - Exit codes are set explicitly on every path:
    - exit 2 at motion-check.ps1:346-370 and 531;
    - exit 3 at motion-check.ps1:410, 437 and 467;
    - exit 4 through the catch, which raises any code below 2 to 4 (motion-check.ps1:625-627).
  - The result is now decided first and printed later (iteration 2). The word and the exit code are decided at motion-check.ps1:593-596. `$script:exitCode` stays 4 while the frames, contact sheet and summary.json are written (motion-check.ps1:598-619). Only then is `RESULT:` printed and the real code set (motion-check.ps1:620-622). So a failure during the writes ends 4 without a result word, as C8 requires.
  - `errorText` is read on the ONE `Page.navigate` (motion-check.ps1:175-177). The clean-up in `finally` runs on every path (motion-check.ps1:642-659).
- Acceptance: covered.
  - AC1: `S60 AC1` (test-kit.ps1:18448).
  - AC2: `S60 AC2` plus its exit-2 half (test-kit.ps1:18479, 18499).
  - AC3: `S60 AC3` (test-kit.ps1:18528-18591). It also pins the bare `- Kind:` line and the commented minimum.
  - AC4: test-kit.ps1:18307-18347, 18616 and 18648.
  - AC5: test-kit.ps1:18703-18759. This now includes the new case 'S60 AC5 (exit 4, after the capture)' (test-kit.ps1:18743-18759). It puts a directory named summary.json in `-Out`, so the write fails after the scores. It checks that the run reached the scores (test-kit.ps1:18753) and then that the output holds no MOVING / STATIC (test-kit.ps1:18754) and no contact-sheet line (test-kit.ps1:18755). I did not see this case fail against the old ordering, which CLAUDE.md's retro rule asks for. The dev report should show that (see Suggestion 6).
  - AC6: test-kit.ps1:18349, 18386 and 18411.
  - AC7: test-kit.ps1:18592 and 18670.
  - AC8: test-kit.ps1:18761-18807.
  - AC9: test-kit.ps1:18824-18883.
  - AC10: test-kit.ps1:18427.
  - AC11: test-kit.ps1:18885-18895 and 18897-18922.
  - The frame-size mismatch (exit 4) is held by code review only, as the story's Dev notes allow. I read it: `Compare` returns null on a size mismatch (motion-check.ps1:73-78), and the script throws (motion-check.ps1:575, now `if ($null -eq $r)`). The throw becomes exit 4. CHANGELOG.md:26 says so.
- Design: no scope creep found. There is no Playwright and no `--virtual-time-budget`; AC10 pins both statically.
  - The selector goes into the page as a JSON literal and is never spliced in as code (motion-check.ps1:196-199).
  - The sweep matches only by command-line text and skips this process's own ancestry (motion-check.ps1:270-300).
- Quality: good.
  - The comments are dense and explain the reasons.
  - The pixel loop is compiled C# (motion-check.ps1:53-92).
  - `New-TrackedDirectory` removes only the directories this run made (motion-check.ps1:257-263, 524-531).
  - The iteration-1 nits 1 and 2 are fixed. Suggestions 3-5 remain.
- Hygiene: done.
  - The RECIPES entry has the five-bullet shape (docs/RECIPES.md:162-167).
  - The CHANGELOG paragraph carries measured numbers (CHANGELOG.md:25-26).
  - The tasks are ticked [x] (docs/TASKS.md:1364, 1385, 1404, 1426).
  - The close evidence shows the full suite green (544 ran).
  - The suggestion 1/2 edits and the new case are uncommitted in the working tree (git status: motion-check.ps1 and test-kit.ps1 modified).
- Verification mode (ACs that touch real machine state):
  - AC9 (stops processes and deletes `%TEMP%\dad-motion-*`): Behaviorally verified 2026-11-30 by the suite case `S60 AC9 (the sweep)` (test-kit.ps1:18824-18883).
    - It is sandboxed by unique GUID profile names (test-kit.ps1:18828-18829). The browser with the other profile is shown still running (test-kit.ps1:18858-18859), and in `finally` the case stops only its own two profiles (test-kit.ps1:18870-18882). CHANGELOG.md:26 records 14 processes swept.
    - Caveat: the script's own sweep cannot be sandboxed. On a real run it stops ANY process on the machine whose command line holds `dad-motion-` (see Suggestion 4).
  - AC8 (reads the HKLM/HKCU App Paths registry keys): read-only, verified live by the suite (test-kit.ps1:18761-18807). Nothing is written.
  - AC11 (index): verified live on a sandbox COPY of docs/RECIPES.md (test-kit.ps1:18907-18916, the case at test-kit.ps1:18897-18922). The case does not touch the project's real index.
  - I ran nothing myself (no shell). The live status comes from the close evidence and from CHANGELOG.md:26.

## Suggestions (prioritized; tag each so the team knows who acts)
1. [dev] APPLIED (iteration 2, by dev-agent during story close; uncommitted). The RESULT line used to be printed before the outputs were written. Now the result word and exit code are decided at motion-check.ps1:593-596, and `Say ("RESULT: " + $resultWord)` and `$script:exitCode = $runExit` run only after `Write-Summary` (motion-check.ps1:618-622). The new case 'S60 AC5 (exit 4, after the capture)' holds it (test-kit.ps1:18743-18759).
2. [mechanical] APPLIED (iteration 2, by dev-agent during story close; uncommitted). The check is now `if ($null -eq $r)` at motion-check.ps1:575.
3. [dev] `-Frames` and `-IntervalMs` have no upper bound: motion-check.ps1:355-356 accept up to 9 digits. For example, `-Frames 100000` would capture for days and keep every frame in memory (`$pngs`, motion-check.ps1:540-549). C8 pins only the lower bounds, so ask a [human] whether a sane ceiling (exit 2) is wanted rather than inventing one.
4. [human] The sweep matches the bare text `dad-motion-` anywhere on a command line (motion-check.ps1:282), not just `--user-data-dir=...dad-motion-`.
   - This follows C8 invariant iv literally ("matched by the dad-motion- profile name on their command line").
   - The risk: any unrelated process whose arguments contain that text would be force-stopped, for example an editor opened on `dad-motion-notes.txt`.
   - Anchoring the match on `--user-data-dir` would be safer. That narrows a pinned contract, so it is an owner decision and would go through `/change`.
5. [dev] (low) The reduced-motion word `stops` / `still moves` compares against the RAISED minimum when STYLE.md sets one (motion-check.ps1:580). With `Motion check minimum: 2%`, a page that still moves 1% under reduced motion reports `stops`. S59's text ("below the minimum") allows this, but it weakens the accessibility report. Consider comparing against the 0.05% floor instead. If that is adopted, record the choice in C8 via `/change`.
6. [dev] Before the iteration-2 edits are committed, show two things (both [human]-visible):
   - 'S60 AC5 (exit 4, after the capture)' FAILING against the seeded old ordering (RESULT printed before `Write-Summary`), then restored. This is the CLAUDE.md retro rule for new Test-Cases.
   - A full `.\test-kit.ps1` run printing `0 failed`. The close evidence (544 ran) predates both the edits and the new case.
