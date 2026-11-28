# Story S54 - ADDED and REMOVED requirements, every validity rule of R50 and every refusal of R51 - the apply is all or nothing : report card

**Current grade: A**  (as of 2026-11-28, iteration 2)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-11-28        | B     | initial implementation (T54.1-T54.5); no grade cap; held at B because AC11 has no task and no suite case |
| 2    | 2026-11-28        | A     | AC11 now pinned by 3 cases; fence opener fixed + case; Reason/Migration parsed once; duplicate-id guard documented; no cap. Fixes are uncommitted and the evidence run predates them |

## Assessment (this iteration)
Evidence (close-unit, 2026-11-28): tests exit 0, 443 ran; closes blocked for failing tests: 0; build-failure blocks: 0; open findings naming S54: 0; grade cap: none

I did not run the suite and could not run `git diff` (I have no shell). I compared the current files with the line numbers in iteration 1. The evidence line above comes from the close-unit run, which happened BEFORE the uncommitted iteration-2 changes. No run I have seen covers those changes, so the 4 new cases are not yet proven green. The grade is A on the code as read. It assumes `-Only "S54"` passes; see suggestion 1.

What I read: `docs/STORIES.md:1713` (AC11), `change-lib.ps1:1-130,236-325`, `change-apply.ps1:68-202`, `test-kit.ps1:15745-15855,15965-16040`, `CHANGELOG.md:156-181`, and the list of S54 `Test-Case` lines (20 of them).

- Correctness: Goal and Behavior are met, as in iteration 1. One iteration-1 latent bug is fixed. A line such as ```` ```x``` text ```` no longer opens a fence. The opener regex is now `^\s*(`{3,})[^`]*$`, with a CommonMark comment, at `change-lib.ps1:36-37`.
- Acceptance: AC1-AC11 are all covered. The AC11 gap is closed:
  - `test-kit.ps1:15968` builds the R2/R3/R10/R20 fixture.
  - `test-kit.ps1:15970-15984` puts the headings in the order R10, R3, R2 and asserts all five exact lines (`test-kit.ps1:15980`). A lexical sort, which would give R10 first, now fails this case. The case also checks that S2 `(R20)` is not listed for R2. That protects the whole-word match at `change-lib.ps1:280` and the id-key sort at `change-lib.ps1:262-273`.
  - `test-kit.ps1:15986-16008`: when a story cites R4 the result is `No story covers: none`. With two ADDED ids R7 and R8, and only R7 cited, only `R8` is listed (`test-kit.ps1:16006`).
  - `test-kit.ps1:16010-16038` runs the ADDED insertion both with and without a trailing blank line. It asserts the new item directly follows R20, then the stamp, then one blank line, then `## Contracts` (`test-kit.ps1:16030-16032`).
  - The fence fix has its own case at `test-kit.ps1:15759-15768`.
  - Small residual: in the AC11 fixture no task cites anything (`test-kit.ps1:15976`). This matches the AC as written (`Tasks citing them: none`), but nothing pins the order of task entries.
- Design: matches C7, as in iteration 1. Item boundaries are at `change-lib.ps1:48-67` and the base hash at `change-lib.ps1:15-24`. The single refusal function is called before the console check and again at the seam (`change-apply.ps1:108-111`). The new changes add no scope creep.
- Quality: the iteration-1 smells are resolved.
  - Reason and Migration are parsed only once, at `change-lib.ps1:111-118`. They are carried through the plan at `change-lib.ps1:254`, and the tombstone uses them at `change-apply.ps1:195-196`. This now honours the library's "never a second copy" header (`change-lib.ps1:3-5`).
  - The duplicate-id cause is kept, with a comment saying why. It is now skipped when the plan's own fault has already fired (`change-apply.ps1:77-80`).
  - Still open: `change-apply.ps1:156` resets all of `docs/changes` during an undo.
- Hygiene: the CHANGELOG paragraph is stale. `CHANGELOG.md:173` and `CHANGELOG.md:179` say S54 has 15 and then 16 cases, and `CHANGELOG.md:175,180` give the run counts from that time. The suite now has 20 S54 `Test-Case` lines. The 4 new ones are at `test-kit.ps1:15759`, `test-kit.ps1:15970`, `test-kit.ps1:15986` and `test-kit.ps1:16010`. All iteration-2 changes are uncommitted.
- Verification mode: unchanged from iteration 1. Every case runs on `New-ChangeFixture` inside `New-Sandbox`.
  - AC11 (apply): Code-review verified 2026-11-28, not live-run by me. It sets `RAG_EMBED_MODEL` only inside the case and restores it in `finally` (`test-kit.ps1:16015-16035`). It touches only the sandbox's fixture git.
  - AC4 (g) and AC5: Code-review verified 2026-11-28, not live-run by me. They touch only the fixture's `.git`, as in iteration 1.

## Suggestions (prioritized; tag each so the team knows who acts)
1. [dev] Run `powershell -NoProfile -ExecutionPolicy Bypass -File .\test-kit.ps1 -Only "S54"` on a build run, not `-SkipBuild`, because the apply cases skip without a build. Then commit the iteration-2 changes. No run I have seen covers the 4 new cases or the `change-lib.ps1:37` / `change-apply.ps1:196` edits. If any of them fail, the grade drops.
2. [dev] Update the S54 CHANGELOG paragraph (`CHANGELOG.md:173-181`) with the new measured numbers: 20 S54 cases (4 added after grading: AC11 x3 and the inline-code fence), and the counts from the new filtered run. This needs a real run, so it is not a hygiene-only edit.
3. [dev] Low priority, carried over from iteration 1: the undo's `git reset -q -- <design> docs/changes` at `change-apply.ps1:156` also unstages anything else the owner had staged under `docs/changes`. That contradicts the "staged stays staged" rule that `test-kit.ps1:15825-15847` pins on the success path. Reset only the paths the apply itself staged, and add a failure-path variant of that case.
4. [mechanical] Optional: in the AC11 fixture, give `T2.1` a `**Refs:** R3, R2` line (`test-kit.ps1:15976`). That would also pin the order of task entries. It only works if the expected lines are changed to match, so treat it as [dev] if the owner wants it.
5. [human] Carried over: C7's status bullet still says "Not yet implemented." (`docs/DESIGN.md:1949`), although S53 and S54 are done. DESIGN is LOCKED, so only `/design` can change it. Decide whether to amend it now or at the end of S57.
6. [human] The AC checkboxes in `docs/STORIES.md:1713` (AC11 and its siblings) are still `- [ ]` on a story that is closed. Decide whether close-unit or the scribe should tick them.

Resolved since iteration 1 (old numbering):
- #1: AC11 cases added at `test-kit.ps1:15970`, `test-kit.ps1:15986` and `test-kit.ps1:16010`.
- #2: parsing is done once (`change-lib.ps1:254`, `change-apply.ps1:195-196`), and the guard has a comment (`change-apply.ps1:77-80`).
- #3: the fence opener is fixed at `change-lib.ps1:37`, with a case at `test-kit.ps1:15759`.
