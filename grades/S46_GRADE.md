# Story S46 - Catch-all - outliers of the 0.60.0 / 0.61.0 work, and what is still to do : report card

**Current grade: B**  (as of 2026-12-04, iteration 1)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-12-04        | B     | initial grade of the 35-task catch-all; no cap from evidence; held at B for the evidence-file gap on the roll-up task and the story text that stops at T46.18 |

## Assessment (this iteration)
Evidence (close-unit, 2026-12-04): tests exit 0, 120 ran; closes blocked for failing tests: 0; build-failure blocks: 0; open findings naming S46: 0; grade cap: none

Scope read: grades/S46_EVIDENCE.md (whole), docs/STORIES.md:1508-1520, docs/TASKS.md:899-1225 (T46.5-T46.34),
close-unit.ps1:320-359 (evidence writer, T46.31) and close-unit.ps1:818-897 (Fast test / Story test / -Full, T46.32
and the T46.16 S41 decision), doc-stats.ps1:1210 (T46.35), test-kit.ps1:17236 and test-kit.ps1:18850 (case
locations). Not read line by line: the other ~28 tasks' code (T46.7-T46.11, T46.19-T46.30, T46.33, T46.34) -
graded from the task acceptance text plus the per-commit stats in the evidence file. My search budget was cut
short by the loop guard, so I could not read the `clean close:` roll-up text for T46.8 in close-unit.ps1. It is
graded from commit 8abda1c (close-unit.ps1 +8 lines, test-kit.ps1 +28 lines) only.

- Correctness: the pieces I read do what their tasks ask. `Story test:` substitutes `{story}`/`{n}` and is
  replaced by `Test:` under `-Full` (close-unit.ps1:862-867). The zero-test and no-count refusals still apply on
  that path (close-unit.ps1:881-895). The evidence file keeps the `Evidence` line and the cap text ahead of the new
  `## Task commits` section (close-unit.ps1:320-327 before 330-353), writes `<id>: no commit found`
  (close-unit.ps1:341), caps output at 40 files (close-unit.ps1:348-349) and is ASCII-scrubbed (close-unit.ps1:344,348).
  T46.35's unroll is at doc-stats.ps1:1210 and matches the task's Do step 1 exactly.
- Acceptance: AC1/AC2 come from the earlier commits named in the dev notes (docs/STORIES.md:1520). AC3 (T46.5):
  STORIES S47-S49 now cite real R ids (docs/STORIES.md:1527,1548,1581), and the evidence records the DESIGN
  re-lock (afb710b, 289d4e4). AC4 (T46.6): measured by the owner on Claude Code 2.1.321 and Copilot CLI 1.0.119
  (docs/TASKS.md:908). AC5: every task T46.5-T46.35 is `[x]`. The human ones carry a dated decision
  (T46.12 docs/TASKS.md:960, T46.13 :963, T46.17 :1001). One gap: T46.17 asked six questions
  (docs/TASKS.md:1004) and the recorded decision answers (1)-(3) only (docs/TASKS.md:1001). Questions (4)
  `-SkipVerify` skipping the retro gate, (5) `archive\` skipped under every docs root and (6) the `tiered`
  column as an off switch have no answer here (docs/archive/PROPOSALS.md not re-read to check).
- Design: no contract divergence seen. T46.32 adds a new CLAUDE.md line read by close-unit, which R45 did not
  name. The task flagged that a `/change` "may" be needed (docs/TASKS.md:1188), and I saw no record either way.
- Quality: idiomatic PS 5.1, with EAP save/restore around git calls (close-unit.ps1:333-338,345-346). One weak
  spot: the whole `## Task commits` block is wrapped in `catch { }` (close-unit.ps1:353). On failure the section
  vanishes with no note, so the grader cannot tell "no section because of an error" from an old kit.
- Hygiene: evidence attribution is blurred. T46.35's commit 991dc21 touched bookkeeping only. Its fix
  (doc-stats.ps1:1210) and case (test-kit.ps1:17236) landed inside T46.33's commit 7adc1de (doc-stats.ps1 +3,
  test-kit.ps1 +43). T46.16 shows "no commit found" in the evidence even though HEAD is
  `21253bd T46.16: S38-S45 grade card suggestions worked` (see suggestion 1).
- Verification mode (machine-state ACs):
  - AC2 / T46.2 (`dad doctor -PrunePermissions` edits the real Claude settings): cannot tell from what I read
    whether it was run live-sandboxed or only code-reviewed - raised as [human] below.
  - AC4 / T46.6 (harness `.mcp.json` expansion): measured live by the owner at a console in a scratch project
    `D:\projects\ScratchPad\s1203-mcp` (docs/TASKS.md:908) - not sandboxed, and deliberately so (it needs an
    interactive approval).
  - T46.12 (moving root transcripts out of the repo): done by owner decision to a sibling folder
    (docs/TASKS.md:960); a file move, not a test.

## Suggestions (prioritized; tag each so the team knows who acts)
1. [dev] The task that rolls a story up is always listed as "no commit found" in its own evidence. The evidence
   file is written during that close, before close-unit makes that task's commit, so close-unit.ps1:336 cannot see
   it. S46 itself shows this: T46.16 is HEAD (21253bd) yet reads "no commit found" (grades/S46_EVIDENCE.md:99).
   This is inferred from reading, not reproduced. Fix: write that task's line as "<id>: committed by this close"
   (or regenerate the section after the commit). Add a T46.31-style case on a fixture whose LAST task's commit is
   asserted present, shown failing first.
2. [dev] close-unit.ps1:353: replace the silent `catch { }` with one line in the evidence such as
   `## Task commits` + `(unavailable: <exception message>)`. The close still must not fail; the grader should
   just know why the section is empty.
3. [human] T46.17 asked six questions (docs/TASKS.md:1004) and its recorded decision (docs/TASKS.md:1001) answers
   three. Record yes/no for (4) `-SkipVerify` skipping the retro gate and grade cap, (5) `archive\` skipped under
   every docs root, and (6) the `tiered` header as a silent off switch. Confirm them in docs/archive/PROPOSALS.md
   if they are already there.
4. [human] S46's Behavior and AC5 still say "T46.5 to T46.18" / "T46.7-T46.18" (docs/STORIES.md:1511,1519),
   while the story grew to T46.35 (change-lib, change-apply, close-unit, grade-trends, test-kit -Only). Decide
   whether a catch-all may keep absorbing feature work, or whether future work of that size gets its own story.
   If S46 is kept, have scribe-agent append a dated note listing T46.19-T46.35.
5. [human] Say whether T46.2's `-PrunePermissions` AC was verified live-sandboxed (a `-ClaudeDir`-style
   override) or by code review only, and record it as in S1's implementation note.
6. [human] T46.32 added a CLAUDE.md line (`Story test:`) that close-unit parses. The task itself said R45 "may
   need a /change" (docs/TASKS.md:1188). Decide whether R45 gets an amending `/change` so the LOCKED design
   names the line.
7. [mechanical] None found in the code read. The bundled T46.33/T46.35 commit is history and should not be
   rewritten.
