# Story S40 - Refactor - the dashboard and the scratch folder keep themselves current : report card

**Current grade: A-**  (as of 2026-12-04, iteration 2)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-11-10        | B     | initial implementation (commits 782acb4, 5e3f0ae, ab4f9c9 per the story's Dev notes) |
| 2    | 2026-12-04        | A-    | T46.16 re-grade: all five [dev] items fixed with cases and the [mechanical] `}if ($Json)` slip is gone; the STORIES.md wording item and the [human] hand-close decision stay open |

## Assessment (this iteration)

### Iteration 2 (2026-12-04) - re-check of the iteration-1 suggestions for T46.16

How this was graded: by READING the code and the Test-Cases only. I have no shell and could NOT run any
case named below; I do not claim they pass. There is still **no close evidence file**
(`grades/S40_EVIDENCE.md` does not exist), so there is no Evidence line to quote and no grade cap from one.
The line numbers below are those of the tree at commit 21253bd; the iteration-1 numbers have moved.

- Correctness: the two caveats of iteration 1 are wording only and still stand (see suggestion 7). The
  behaviours themselves are unchanged and the quality weak points (a)-(d) are closed:
  - (a) age by the later of CreationTime and LastWriteTime: `D:\projects\DrDad\tidy.ps1:64-68`. The
    case `0.60.0 #18: a STORY close sweeps old scratch out of _tmp\ ...` (test-kit.ps1:12983) now creates
    `just-copied.bak` with an old write time and asserts it survives (test-kit.ps1:12993, 13001).
  - (b) one tracked file no longer disables the sweep: tracked files are skipped one by one
    (`D:\projects\DrDad\tidy.ps1:49-68`) and the line "N file(s) under _tmp/ are tracked by git and were
    left alone" is printed (`D:\projects\DrDad\tidy.ps1:82-84`). Same case, tracked a.txt kept and
    untracked b.txt swept (test-kit.ps1:13019-13023). Close-unit's report line parses the tmp-sweep output
    (`D:\projects\DrDad\close-unit.ps1:1479`).
  - (c) elevation warning on refusals: `Write-ElevationWarn` is now a function
    (`D:\projects\DrDad\close-unit.ps1:520-532`), called at the start of the close
    (`D:\projects\DrDad\close-unit.ps1:553`) and from `Stop-FeelRefusal`
    (`D:\projects\DrDad\close-unit.ps1:535`), once only (`$script:elevWarned`). The old call site at
    `D:\projects\DrDad\close-unit.ps1:1494` is a no-op safety net. Case
    `T46.16 (S40): a close that is REFUSED still warns when the shell is elevated (and says nothing when it is not)`
    (test-kit.ps1:12214) refuses a story close over a red suite and asserts exactly one warning, then none
    when not elevated; the sibling case `T46.16 (S40): the top-level feel refusal (-FeelReviewed without
    -FeelNote, Stop-FeelRefusal) warns once ...` (test-kit.ps1:21510) covers the feel path. Not traced by me:
    every one of the 18 `exit` statements; the two cases cover the test-failure and the feel refusals.
  - (d) Snapshot regex anchored: `D:\projects\DrDad\doc-stats.ps1:675-681` reads only the `## Snapshot`
    block (up to the next `## ` heading) for both the counts and the narrative line
    (`D:\projects\DrDad\doc-stats.ps1:693`).
  - (e) the duplicated five-line elevation probe in `dad-doctor.ps1` is NOT merged; it was not a numbered
    suggestion and I leave it as a cosmetic note.
  - (f) `}if ($Json)` is gone: `D:\projects\DrDad\doc-stats.ps1:1313` has `if ($Json)` on its own line and a
    search for `}if (` in doc-stats.ps1 finds nothing.
- Acceptance: the AC1 gap is closed by `T46.16 (S40): doc-stats [status] - a template dashboard on a
  project with work done is flagged; the ten-close line holds at 10 (9 is quiet); only the '## Snapshot'
  block is read` (test-kit.ps1:12176): positive "no generated Snapshot" (test-kit.ps1:12190), prose counts
  outside the block do not satisfy it (test-kit.ps1:12195), prose above a current Snapshot does not make it
  stale (test-kit.ps1:12202), and the 9 / 10 boundary (test-kit.ps1:12204-12210). The AC2 note that the
  story-level close path (`-Id S1`) does not exercise the sweep was not a numbered suggestion and is
  unchanged. AC3 unchanged.
- Verification mode (iteration 2): code-review only; the cases run in `New-Sandbox` fixtures
  (`DAD_ASSUME_ELEVATED` restored in a `finally`, test-kit.ps1:12230). Task T46.16's own record says the new
  cases were shown failing against a seeded defect; I did not see that either.
- Why A-, not A: every [dev] item is resolved, but the story is still a hand close with no evidence file
  and no run of the cases by me, one [mechanical] wording item is open, and the [human] decision is open.

### Iteration 1 - unchanged

How this story was closed: implemented directly from a review's issue list and marked DONE by hand at
the owner's request, NOT through close-unit. There is no close evidence file (`grades/S40_EVIDENCE.md`
does not exist). This grade is code review only: I read the source and the test bodies, I did not run or
see run any build or test. The orchestrator reports the last full suite run on this branch as 309 passed,
2 failed, with those two fixed and re-checked individually and a final full run still pending - so the
suite is NOT confirmed green for this story. The story header also still reads `R: pending, see T46.5`.

- Correctness: the three behaviors are implemented as the story describes, with the caveats below.
  - Snapshot per close: `close-unit.ps1:917` computes `$bookkeepingChanged` from the TASKS/STORIES text
    and `close-unit.ps1:923` calls `doc-stats -UpdateStatus -FromClose` only when it is true, so a re-run
    of a closed unit does not rewrite the file. A failed refresh is a WARN (`close-unit.ps1:925`), and a
    failed commit restores the old STATUS.md (`close-unit.ps1:1095`). The counter lives in
    `doc-stats.ps1:986` to `doc-stats.ps1:989` (keeps the date, adds one; starts at "never" / 1) and is
    reset to today / 0 by a plain `-UpdateStatus` (`doc-stats.ps1:985`). The write is LF, no BOM
    (`doc-stats.ps1:1027`).
  - `[status]` findings: no generated Snapshot while work is done (`doc-stats.ps1:618`), counts that
    differ from the documents (`doc-stats.ps1:623`), narrative 10 or more closes old
    (`doc-stats.ps1:627`). All three named in the Behavior are present.
  - Sweep: `close-unit.ps1:1140` gates on `$storyClosed` with no problems and `close-unit.ps1:1144`
    runs `tidy -Fix -TmpOnly -OlderThanHours 1`. `tidy.ps1:55` to `tidy.ps1:57` select files by
    `LastWriteTime`; `tidy.ps1:53` skips the whole sweep if git tracks anything under `_tmp`.
  - Elevation: `close-unit.ps1:1163` and `dad-doctor.ps1:131` probe `IsInRole(Administrator)`; the result
    is only ever a `$warns.Add` (`close-unit.ps1:1166`) or a `Say "WARN"` (`dad-doctor.ps1:134`); a probe
    that throws is treated as not elevated. Neither path can block.
  - Caveat 1 (wording): "story close" in the code means BOTH a task close that rolls its story up
    (`close-unit.ps1:852` sets `$storyClosed`) and the later story-level close (`close-unit.ps1:858`).
    So the last task of a story does sweep. The test agrees with the code (it sweeps on T1.2), but AC2's
    "a task close does not sweep" is only true of a non-final task.
  - Caveat 2 (wording): "units closed since" counts close-unit runs that changed bookkeeping, not units;
    a task close that also rolls up its story adds 1, not 2.
- Acceptance:
  - AC1 covered by `0.60.0 #4: every close regenerates the STATUS.md Snapshot in its own commit; a re-run does not; doc-stats -Findings flags a stale dashboard`
    at `test-kit.ps1:9077`: counts and NEXT after a close (`test-kit.ps1:9092`), STATUS.md in the HEAD
    commit and tree clean (`test-kit.ps1:9096`), re-run leaves the file byte-identical
    (`test-kit.ps1:9105`), stale counts flagged with both numbers (`test-kit.ps1:9117`), old narrative
    flagged (`test-kit.ps1:9122`). GAP: the "template dashboard on a project with work done" branch
    (`doc-stats.ps1:618`) has no assertion - the test only proves the negative (`test-kit.ps1:9088`),
    and after the first close the Snapshot is always generated. The threshold is exercised at 14 only,
    not at the 9/10 boundary the Behavior names.
  - AC2 covered by `0.60.0 #18: a STORY close sweeps old scratch out of _tmp\ (a task close does not; recent files and git-tracked files stay)`
    at `test-kit.ps1:9367`: non-final task close keeps the files (`test-kit.ps1:9377`), roll-up removes
    old ones and the emptied sub-folder, keeps the recent file and `_tmp` itself (`test-kit.ps1:9380`
    to `test-kit.ps1:9383`), dry run removes nothing (`test-kit.ps1:9396`), tracked file survives
    (`test-kit.ps1:9401`). GAP: the story-level close path (`-Id S1`) is not exercised for the sweep.
  - AC3 covered by `0.60.0 #16 (warning part): close-unit and dad-doctor WARN when the shell is elevated, and stay quiet when it is not`
    at `test-kit.ps1:9405`: exit 0 plus WARN when forced elevated (`test-kit.ps1:9413`,
    `test-kit.ps1:9414`), silence when forced normal (`test-kit.ps1:9420`), dad-doctor both ways
    (`test-kit.ps1:9417`, `test-kit.ps1:9423`). The real `IsInRole` probe is never exercised (both
    branches are forced through `DAD_ASSUME_ELEVATED`), which is reasonable for a suite.
- Design: touches only the files in the story's Data / interfaces line plus the `_tmp/` sentence in
  `templates/generic/CLAUDE.md:100` (named by T40.2). `templates/_common/docs/STATUS.md:6` documents the
  generated Snapshot. No pinned contract is involved; no scope creep seen.
- Quality: readable, each block carries a comment saying why it exists, and every new step is non-fatal
  by construction (try/catch into `$warns`). Weak points: (a) age is judged by `LastWriteTime` alone
  (`tidy.ps1:57`), and `Copy-Item` preserves that timestamp, so a backup copied into `_tmp` minutes ago
  from an old file looks old and is swept; (b) one tracked file under `_tmp` (a `.gitkeep` is enough)
  disables the sweep for good (`tidy.ps1:53`), and close-unit says nothing because it only adds a note
  when `removed` is above zero (`close-unit.ps1:1146`) - the accumulation the story exists to stop comes
  back silently; (c) the elevation warning is added at `close-unit.ps1:1165`, near the end of the
  script, and the file has 18 `exit` statements - I did not read each one, but any refusal that exits
  before that line prints no elevation warning, and a refused close is where "tools that refuse
  elevation fail in ways that look like code bugs" matters most; (d) the Snapshot regex at
  `doc-stats.ps1:614` matches the first `Stories: n/m Tasks: n/m` anywhere in the file, not only inside
  `## Snapshot`; (e) the elevation probe is the same five lines in two scripts (`close-unit.ps1:1159`,
  `dad-doctor.ps1:127`); (f) `doc-stats.ps1:970` has `}if ($Json)` on one line.
- Hygiene: no non-ASCII bytes found in `close-unit.ps1`, `doc-stats.ps1`, `tidy.ps1`, `dad-doctor.ps1`
  (searched). The new `tidy` switches are in its header usage (`tidy.ps1:13`) and the new `doc-stats`
  switch in its header (`doc-stats.ps1:8`). One Test-Case per fixed issue, per CLAUDE.md. No C# was
  changed by this story as far as the task Touches lists say; I did not read `local-tools`.
- Verification mode:
  - AC1: code-review only by me. The test runs in a `New-Sandbox` fixture project, so a live run touches
    no real project; I did not see it run.
  - AC2: code-review only by me. It deletes files, but only under the sandbox fixture's `_tmp`;
    `tidy.ps1:35` to `tidy.ps1:38` also refuse a path that does not look like a project. Not seen run.
  - AC3: code-review only by me. Elevation is simulated with `DAD_ASSUME_ELEVATED` and restored in a
    `finally` (`test-kit.ps1:9424`); no real elevation is needed or changed. Not seen run.

## Suggestions (prioritized; tag each so the team knows who acts)

Status as of iteration 2 (2026-12-04), numbers as in iteration 1:
- 1 [dev] RESOLVED - `D:\projects\DrDad\tidy.ps1:64-68`; assertion in `0.60.0 #18: ...` (test-kit.ps1:12993, 13001).
- 2 [dev] RESOLVED - per-file skip plus a reported note, `D:\projects\DrDad\tidy.ps1:49-68, 82-84`; same case (test-kit.ps1:13019-13023).
- 3 [dev] RESOLVED - `T46.16 (S40): doc-stats [status] - a template dashboard ...` (test-kit.ps1:12176), incl. the 9 / 10 boundary.
- 4 [dev] RESOLVED - `D:\projects\DrDad\close-unit.ps1:520-556`; `T46.16 (S40): a close that is REFUSED still warns ...` (test-kit.ps1:12214) and the feel-refusal sibling (test-kit.ps1:21510).
- 5 [dev] RESOLVED - `D:\projects\DrDad\doc-stats.ps1:675-681`; same doc-stats case (test-kit.ps1:12176).
- 6 [mechanical] RESOLVED - `D:\projects\DrDad\doc-stats.ps1:1313` (no `}if (` left in the file); no case, a style fix.
- 7 [mechanical] STILL OPEN - `docs/STORIES.md:1426` still says "units closed since" and AC2 (`docs/STORIES.md:1434`) still says "a task close does not sweep". Scribe owns the file; it was not part of T46.16's closed-with-a-reason list either. Wording only.
- 8 [human] STILL OPEN - the hand close with no `grades/S40_EVIDENCE.md` and the `R: pending, see T46.5` marker. Options already recorded in the original item: run `close-unit -Id S40 -RequireGrade` once the suite is green, or accept the hand close as recorded. The owner's 2026-12-03 acceptance of S38's hand close (T46.17) is a precedent, not a decision for S40.

Original list (iteration 1), kept unchanged:
1. [dev] `tidy.ps1:57`: judge age by the later of `CreationTime` and `LastWriteTime`, so a file copied
   into `_tmp` recently (Copy-Item keeps the source's write time) is not swept from under a working
   agent. Add an assertion to the `0.60.0 #18` case with a freshly copied old file.
2. [dev] `tidy.ps1:53` / `close-unit.ps1:1146`: skip only the tracked files (compare against the full
   `git ls-files -- _tmp` list) instead of abandoning the sweep, or at least have close-unit WARN when
   the sweep was skipped because `_tmp` is tracked. Today one `.gitkeep` turns the feature off silently.
3. [dev] `test-kit.ps1:9077`: add the missing positive case for `doc-stats.ps1:618` (template STATUS.md,
   tasks ticked by hand or with `-NoCommit`-style setup, expect `[status] ... no generated Snapshot`),
   and a 9-versus-10 boundary check for `doc-stats.ps1:627`.
4. [dev] `close-unit.ps1:1159`: compute the elevation flag early and print the warning on refusal paths
   too (first confirm which of the early exits bypass line 1165 - I did not trace them all).
5. [dev] `doc-stats.ps1:614`: anchor the count match to the `## Snapshot` block so prose elsewhere in
   STATUS.md cannot satisfy or trip the staleness check.
6. [mechanical] `doc-stats.ps1:970`: put `if ($Json)` on its own line after the closing brace.
7. [mechanical] `docs/STORIES.md` S40 AC2 and the first Behavior bullet: say "a task close that does not
   finish its story does not sweep" and "closes since" rather than "units closed since", to match
   `close-unit.ps1:852` and `doc-stats.ps1:989`. (Wording only; scribe owns the file.)
8. [human] This story was marked DONE by hand with no close evidence file and with the final full suite
   run still pending. Decide whether to run it through `close-unit -Id S40 -RequireGrade` once the suite
   is green, or to accept the hand close as recorded; the `R: pending, see T46.5` marker is also yours.
