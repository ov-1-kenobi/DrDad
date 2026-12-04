# Story S44 - Refactor - the working documents stay small, and a source's tier says who set it : report card

**Current grade: A-**  (as of 2026-12-04, iteration 2)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-11-10        | B     | initial implementation (commits e4ad399, 79f6f4a), graded by code review only |
| 2    | 2026-12-04        | A-    | T46.16 re-grade (commit 21253bd, by reading code and test cases; nothing was run): both lock-gate holes and the doc-stats and stamping-writer test gaps are closed with cases; the archive-tasks fence and half-done fixes are in code with no case I could find; [human] items 9-11 and the source-tier docs path stay open, so not A |

## Assessment - Iteration 2 (2026-12-04, T46.16 acceptance)

Method: read-only. I had no shell, so I did not run the suite or any case; every verdict below is from reading
the code and the Test-Case bodies. Line numbers are those of the current tree; the iteration-1 text below
cites the 2026-11-10 tree and its lines no longer resolve.

- HOLE 1 (cited id with no ledger row): fixed. `source-stats.ps1:217` builds `$noRow` from `$cited.Keys`, and
  `source-stats.ps1:218-223` prints DO NOT LOCK and exits 1. Case: `0.61.0 #17: only a human-stamped tier counts; ...`
  (`test-kit.ps1:15463`), assertion at `test-kit.ps1:15498` (a citation with no ledger row is blocked).
- HOLE 2 (invented tier such as `primary-ish`): fixed. `source-stats.ps1:216` now blocks any cited tier that is not
  primary/secondary; the WARN branch stays at `source-stats.ps1:152`. Same case, assertions at
  `test-kit.ps1:15501-15503`. I could not seed a defect to prove the case can fail.
- close-unit ignoring the archive child's exit code: fixed. `close-unit.ps1:1213` warns on a non-zero
  `$LASTEXITCODE` with the command to re-run. No case found for the warning itself.
- Half-done archive run: fixed in code. `archive-tasks.ps1:89-94` skips a body the archive already holds and only
  stubs TASKS.md. No case found that interrupts between the two writes.
- Archive left on disk when the close does not land: covered by `close-unit.ps1:1052-1053` (restore or remove the
  archive file) and the cases `T46.16 (S39): a close whose commit does not land puts STATUS.md, the close evidence and the task archive back too ...`
  (`test-kit.ps1:12086`), `T46.22 (f)` (`test-kit.ps1:14747`) and `T46.22 (h)` (`test-kit.ps1:14831`).
- doc-stats size findings: executed now. `T46.16 (S44): doc-stats says when the design ... or TASKS.md ... is too large`
  (`test-kit.ps1:12318`; 410 KB assertion at `test-kit.ps1:12352`) against `doc-stats.ps1:541-545`.
- Stamping writer: moved into `Set-LedgerTier` (`source-tier.ps1:44`), called at `source-tier.ps1:119`, with the
  `IsInputRedirected` refusal still the only command-line entry (`source-tier.ps1:108`). Case:
  `T46.16 (S44): source-tier's stamping writer (Set-LedgerTier) sets the tier and 'human <date>' ...` (`test-kit.ps1:12360`).
- Fence-aware body end: fixed in code, `archive-tasks.ps1:75-80` tracks `$inFence`. I found no case with a `#` line
  inside a fence, so this one is unproven by a test.
- Summary wording: `source-stats.ps1:255` now reads "a citation, a source file or a tier does not hold up".
- Step 3b order: `global/commands/design.md:110` sits between step 3 (line 107) and step 4 (line 117).
- Still open: `source-tier.ps1:32` still hard-codes `docs\SOURCES.md` (minor; no reason recorded).

Why A- and not A: every critical [dev] suggestion (1, 2, 3, 4, 6) is resolved, so the grade may rise. It stops
short of A because suggestion 5 and the half-done half of 3 rest on code alone, `source-tier.ps1:32` is open,
and [human] items 9-11 are not all decided (below).

### Iteration 1 - unchanged

## Assessment (original, written 2026-11-10)

How this story was closed: implemented directly from a review's issue list and marked DONE by hand at the
owner's request, NOT through close-unit. There is no close evidence file (`grades/S44_EVIDENCE.md` does not
exist). I did not run and did not see the suite run; the orchestrator reports the last full run on this
branch as 309 passed, 2 failed, with the two fixed and re-checked individually and a final full run still
pending. Nothing below claims the suite is green. Everything here is from reading the files cited.

- Correctness: the three behaviors are implemented and match the story's Goal, with two holes in the lock
  gate (below).
  - Archive: `archive-tasks.ps1:70` only touches a `[x]` task whose `(Story Sx)` is both a target and marked
    DONE (`archive-tasks.ps1:45`); the heading stays and gets a pointer line (`archive-tasks.ps1:87`,
    `archive-tasks.ps1:88`); the body is appended to `docs\archive\TASKS-<story>.md`
    (`archive-tasks.ps1:108`); an already-stubbed task is skipped, which is what makes a second pass move
    nothing (`archive-tasks.ps1:78`); `-DryRun` exits before any write (`archive-tasks.ps1:95`).
  - Story-level close only: `close-unit.ps1:897` requires `-not $closedTask -and $storyClosed` and no
    problems; a failed commit restores or removes the archive file (`close-unit.ps1:1098`) alongside the
    TASKS.md restore (`close-unit.ps1:1093`).
  - Corpus: `local-tools/Rag.cs:369` drops `<root>\archive\` by prefix, so a nested `notes\archive\` stays.
  - Tiers: `source-stats.ps1:141` FAILs a primary/secondary tier with no `human <date>` stamp when the
    header has the column (`source-stats.ps1:71`); `legacy` is collected (`source-stats.ps1:140`) and
    reported as one WARN (`source-stats.ps1:188`); `-LockCheck` is at `source-stats.ps1:196`;
    `source-tier.ps1:87` refuses with exit 3 when input is redirected, before any write
    (`source-tier.ps1:112` is the only write); `upgrade-project.ps1:231` marks set tiers `legacy` and leaves
    unknown rows empty.
  - HOLE 1: `source-stats.ps1:196` builds the block list from `$rows.Keys` only. A citation with NO ledger
    row is a FAIL in the normal run (`source-stats.ps1:120`) but is not in `$bad`, so `-LockCheck` prints
    "OK to lock" and exits 0 (`source-stats.ps1:200`). `global/commands/design.md:136` tells /design to run
    only `-LockCheck` before offering LOCKED, so a design citing a source that does not exist can be offered
    for lock.
  - HOLE 2: a tier value that is not primary/secondary/unknown (for example `primary-ish`) takes the
    WARN-only branch at `source-stats.ps1:135`, never reaches the stamp check at `source-stats.ps1:136`,
    and is not in the lock block list at `source-stats.ps1:196`. An unassessed source passes the lock gate
    by misspelling its tier.
- Acceptance: covered, with gaps noted.
  - AC1: `0.61.0 #11: the story-level close archives the story's task BODIES (headings and every count stay); open stories are untouched; the archive is not indexed`
    at `test-kit.ps1:9907`. It asserts no archive at the roll-up (`test-kit.ps1:9919`), the stub plus commit
    pointer (`test-kit.ps1:9927`), unchanged doc-stats counts (`test-kit.ps1:9935`), the archive in the story
    commit (`test-kit.ps1:9936`), the ratchet (`test-kit.ps1:9939`) and the second pass (`test-kit.ps1:9942`).
    "Verbatim" is asserted by counting a repeated phrase (`test-kit.ps1:9929`), not by comparing the body.
  - AC2: `0.61.0 #11: local-tools does not index docs\archive\ (the live documents are what search returns)`
    at `test-kit.ps1:9956`; nested folder kept (`test-kit.ps1:9967`), archive absent (`test-kit.ps1:9968`).
    Skipped under `-SkipBuild` (`test-kit.ps1:9957`).
  - AC3: `0.61.0 #17: only a human-stamped tier counts; an unstamped tier FAILS source-stats; -LockCheck blocks on cited unknown/unstamped sources; upgrade marks old tiers 'legacy'`
    at `test-kit.ps1:9836`; unstamped FAIL (`test-kit.ps1:9857`), legacy WARN (`test-kit.ps1:9859`), lock
    block (`test-kit.ps1:9865`), no change without a console (`test-kit.ps1:9874`), upgraded ledger passes
    (`test-kit.ps1:9898`). Neither hole above has a case.
  - Behavior with no behavioral test: the stamping writer (`source-tier.ps1:96` to `source-tier.ps1:112`) is
    never executed - `test-kit.ps1:9877` hand-writes the rows "as source-tier writes them" (the story's Dev
    notes say so openly). The two doc-stats findings (`doc-stats.ps1:487`, `doc-stats.ps1:494`) have no case
    I could find (one grep of test-kit.ps1 for their message text returned nothing). The security-agent and
    /design 3b behaviors are prompt text, held only by string matches (`test-kit.ps1:9952`,
    `test-kit.ps1:9953`).
- Design: stays inside the story's Data / interfaces list; no pinned contract was identified for this story
  (DESIGN.md does not yet state the 0.61.0 behaviors - that is open task T46.5, so there was no locked text
  to check against). One breadth note: `local-tools/Rag.cs:369` applies to EVERY configured root, not only
  the project's docs folder, so a top-level `archive\` in an extra reference root is silently unindexed too.
- Quality: readable, heavily commented with the WHY, PS 5.1-safe idioms, BOM-less writes
  (`archive-tasks.ps1:99`, `source-tier.ps1:112`), `[CmdletBinding()]` on both new scripts. Defects:
  - `close-unit.ps1:903` discards stderr and never checks the child's exit code; the `catch` at
    `close-unit.ps1:909` only sees parent-side exceptions, so an archive-tasks failure is silent.
  - `archive-tasks.ps1:108` appends the archive BEFORE `archive-tasks.ps1:110` rewrites TASKS.md; a failure
    between the two leaves bodies in both files and the next run appends them a second time.
  - `archive-tasks.ps1:76` ends a body at any line starting with 1-3 `#` and a space, including a `# comment`
    line inside a fenced code block; the rest of that body stays in TASKS.md under the stub (no loss, but
    the task is split and not "verbatim").
  - `source-stats.ps1:228` still says "the design doc cites sources that are not there" when the only FAIL
    is an unstamped tier.
  - `source-tier.ps1:32` hard-codes `docs\SOURCES.md` while `archive-tasks.ps1:35` uses `Resolve-DocsDir`.
  - Not traced: `close-unit.ps1:897` archives before the commit and the undo at `close-unit.ps1:1098` sits
    inside the commit-failed branch only. I did not read every step between them, so I cannot say whether a
    problem raised after the archive but before a commit attempt leaves the archive on disk.
- Hygiene: both `.cmd` wrappers exist and are asserted (`test-kit.ps1:9840`, `test-kit.ps1:9949`); `dad.cmd:69`
  and `dad.cmd:70` list the two commands; the template header has the column
  (`templates/_common/docs/SOURCES.md:30`); research text forbids agents writing the column
  (`global/agents/research-agent.md:40`, `global/commands/research.md:25`). In
  `global/commands/design.md:96` step "3b" sits AFTER step 4 (`global/commands/design.md:94`) and before 4a
  (`global/commands/design.md:103`). The story heading still reads "R: pending, see T46.5".
- Verification mode:
  - AC1: code-review verified 2026-11-10, not live-run by me. The test case is sandboxed (`New-Sandbox`
    fixture and a throwaway git repo, `test-kit.ps1:9909`); I did not see it execute.
  - AC2: code-review verified 2026-11-10, not live-run by me. The case runs the built exe against a sandbox
    docs folder (`test-kit.ps1:9966`); I did not see it execute.
  - AC3: code-review verified 2026-11-10, not live-run by me. Sandboxed ledgers only; the real stamping path
    (a human answering y) is not exercised by anything, by design.
  - No close evidence file exists for this story.

## Suggestions (prioritized; tag each so the team knows who acts)

### Status at iteration 2 (2026-12-04)
1. RESOLVED - `source-stats.ps1:217-223`, case `0.61.0 #17 ...` (`test-kit.ps1:15498`).
2. RESOLVED - `source-stats.ps1:216`, same case (`test-kit.ps1:15503`).
3. RESOLVED in code - `close-unit.ps1:1213` (exit-code warn) and `archive-tasks.ps1:89-94` (no double append); no case for either found.
4. RESOLVED - case `T46.16 (S44): doc-stats says when the design ... is too large` (`test-kit.ps1:12318`).
5. RESOLVED in code - `archive-tasks.ps1:75-80`; no case found.
6. RESOLVED - `Set-LedgerTier` (`source-tier.ps1:44`), case `T46.16 (S44): source-tier's stamping writer ...` (`test-kit.ps1:12360`).
7. RESOLVED - `source-stats.ps1:255`.
8. RESOLVED - `global/commands/design.md:110` now precedes step 4 (`design.md:117`).
9. STILL OPEN [human] - T46.17 item (1) (2026-12-03) accepted S38-S45 as closed by hand; no close evidence exists. Options recorded: stay DONE on code review, or re-close through close-unit after a clean full run.
10. STILL OPEN [human] - `local-tools/Rag.cs:369` skips `archive\` under every root; T46.17 item (5) asks it and I found no recorded decision. Options: intended, or limit to the project docs folder.
11. STILL OPEN [human] - header-switched tier gate; T46.17 item (6) asks it and I found no recorded decision. Option: WARN when the `tiered` column is absent.
Also open (not in the original list): `source-tier.ps1:32` hard-codes `docs\SOURCES.md`.

### Original list (iteration 1, unchanged)
1. [dev] Close HOLE 1: make `-LockCheck` block when a cited id has no ledger row (`source-stats.ps1:196`
   iterates `$rows.Keys` only), and add an assertion for it to the `0.61.0 #17` case.
2. [dev] Close HOLE 2: treat a tier that is not primary/secondary/unknown as unassessed for the lock gate
   (`source-stats.ps1:135`, `source-stats.ps1:196`), with a Test-Case.
3. [dev] `close-unit.ps1:903`: check `$LASTEXITCODE` from archive-tasks and add a warn on non-zero; and make
   `archive-tasks.ps1:108` / `archive-tasks.ps1:110` safe against a half-done run (write TASKS.md first, or
   skip a body the archive already holds).
4. [dev] Add Test-Cases for the two doc-stats findings (`doc-stats.ps1:487`, `doc-stats.ps1:494`) - the
   story's Behavior says "doc-stats says when it is time" and nothing holds it.
5. [dev] `archive-tasks.ps1:76`: do not end a task body on a `#` line inside a fenced code block.
6. [dev] Make the stamping writer testable without weakening the console check: move
   `source-tier.ps1:96` to `source-tier.ps1:111` into a function a test can call on a ledger string, leaving
   the `IsInputRedirected` refusal as the only entry from the command line.
7. [dev] `source-stats.ps1:228`: word the summary so it is true for an unstamped-tier FAIL.
8. [mechanical] `global/commands/design.md:96`: move step 3b above step 4 so the numbering reads in order.
9. [human] No close evidence and a final full suite run still pending: decide whether S44 stays DONE on
   code review alone, or is re-closed through close-unit once the suite has run clean.
10. [human] `local-tools/Rag.cs:369` skips `archive\` under every root, not only the project docs folder.
    Decide whether that is intended for extra reference roots, and record it (T46.5 is where DESIGN gets
    these behaviors).
11. [human] The tier gate is switched on by the ledger header (`source-stats.ps1:71`) and the stamp is plain
    text anyone can type (`source-tier.ps1:18` says so). Decide whether a ledger without the column should
    at least WARN, so removing the column is not a quiet way out.
