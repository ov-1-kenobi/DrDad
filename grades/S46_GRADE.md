# Story S46 - Catch-all - outliers of the 0.60.0 / 0.61.0 work, and what is still to do : report card

**Current grade: B**  (as of 2026-12-05, iteration 2)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-12-04        | B     | initial grade of the 35-task catch-all; no cap from evidence; held at B for the evidence-file gap on the roll-up task and the story text that stops at T46.18 |
| 2    | 2026-12-05        | B     | T46.36-T46.40 added after the close: clean code, 19 new cases, and iter-1 suggestion 1 fixed (T46.38). No cap from evidence. Still held at B: the evidence file is from 2026-12-04 and covers none of the five tasks, and the story text still stops at T46.18 |

## Assessment (this iteration)
Evidence (close-unit, 2026-12-04): tests exit 0, 120 ran; closes blocked for failing tests: 0; build-failure blocks: 0; open findings naming S46: 0; grade cap: none

Note on the evidence: it was written at the story close of 2026-12-04. Its `## Task commits` section ends at
T46.34 (grades/S46_EVIDENCE.md:251) and does not list T46.36-T46.40. The "120 ran" therefore says nothing about
the five new tasks. Per task, the commits come from docs/STATUS.md:14-18 (90c7a89 T46.36, 5a04925 T46.37,
6ab5677 T46.38, 693518d T46.39) and from git HEAD~1 (19efda6 T46.40). I did not see the suite run: I have no
shell, and the caller said a full run is in progress. The cases below were read, not run.

Scope read: docs/TASKS.md:983-1050 (the T46.36-T46.40 bodies), docs/STORIES.md:1508-1520, scan-secrets.ps1:108-172,
package-kit.ps1:33-34, install-hooks.ps1:121, scan-secrets.cmd:6, close-unit.ps1:337-353, verify-lib.ps1:48-66,
doc-stats.ps1:505-536, global/commands/design.md:119-121, global/commands/audit.md:78-81, docs/GUIDE.md:108,
README.md:222, uninstall.ps1:144-159. Cases: test-kit.ps1:3472-3582 (T46.36 (a)-(f), T46.37),
test-kit.ps1:9882-9978 (T46.39 (a)-(g), T46.40 (a)-(c)) and test-kit.ps1:15068-15094 (T46.38 (a)/(b)).

- Correctness:
  - T46.36: `-Strict` is in the param block (scan-secrets.ps1:32). An unreadable file prints FAIL in red with no
    `-Quiet` gate (scan-secrets.ps1:164). With no findings the script exits 1 before the clean line
    (scan-secrets.ps1:169), and with findings it exits 1 as before. A vanished file stays a NOTE
    (scan-secrets.ps1:119,128,161).
  - package-kit passes `-Strict` and has the new ABORTED text (package-kit.ps1:33-34). The hook line stays
    `-Staged -Quiet` (install-hooks.ps1:121).
  - T46.37: the clause is at global/commands/design.md:120, wrapped inside step 4a.
  - T46.38: `$tid -ceq $Id` picks the new wording, and every other no-commit task keeps `no commit found`
    (close-unit.ps1:343-346). At a story-level close `$Id` is the story id, which `-Skip 1` drops, as the task specified.
  - T46.39: the Node pattern is first in the list (verify-lib.ps1:57). Its prefix is anchored to the line and
    excludes ASCII letters and digits, the existing last-match loop is kept (verify-lib.ps1:60-61), and a
    comment names the T67.3 source (verify-lib.ps1:53-55).
  - T46.40: `$goalName` is set at the point where the section is selected (doc-stats.ps1:510-513) and used in
    the three findings (doc-stats.ps1:520,528,535). The selection itself is unchanged.
- Acceptance: every AC of the five tasks has a case, and several go beyond the spec:
  - T46.36: (a)-(d) as specified (test-kit.ps1:3472-3537), plus (e) a finding together with a lock and (f) a
    vanished file under -Strict (test-kit.ps1:3539-3571).
  - T46.37: one case that cuts step 4a out of the file (test-kit.ps1:3573-3582).
  - T46.38: (a) and (b) on the close-unit fixture (test-kit.ps1:15068-15094). T46.31's no-commit assertion now
    uses the hand-ticked T1.3 (test-kit.ps1:15061), as AC (c) foresaw.
  - T46.39: (a)-(e) as specified, plus (f) for the line-end anchor and (g) for the cp437 mojibake
    (test-kit.ps1:9920-9933).
  - T46.40: (a) covers the TEDD, the Goal and the neither case (test-kit.ps1:9935-9961); (b) and (c) are text
    checks (test-kit.ps1:9963-9978).
  - Seeded-failure proof is required by the validation gate. I could not confirm it from what I read (it lives in
    the dev/qa reports, not on disk). The CHANGELOG entries are present (CHANGELOG.md:9-25).
- Design: no contract divergence. None of the five tasks edits DESIGN.md. T46.38 amends T46.31 as recorded in
  docs/TASKS.md:1019. No scope creep: T46.37 left the finding texts to T46.40, as planned in docs/TASKS.md:1002.
- Quality: idiomatic PS 5.1 (no ternaries). Locks are disposed in `finally` and env seams are cleaned
  (test-kit.ps1:3570). Non-ASCII fixtures are built with `[char]0x...` (test-kit.ps1:9896-9897,9929), so the
  file stays ASCII. The silent `catch { }` from iteration 1 around the Task commits section was deliberately
  kept by T46.38 (docs/TASKS.md:1020).
- Hygiene: each task has its own commit and a CHANGELOG line. Two gaps:
  - The story text still describes "T46.5 to T46.18" (docs/STORIES.md:1511,1519) while the story now runs to T46.40.
  - The evidence file was not refreshed for tasks closed after the story was DONE, so a re-grade has no close
    evidence for them.
- Verification mode (ACs touching machine state):
  - T46.36: live-sandboxed. Locked files under `New-Sandbox` and a throwaway git repo under %TEMP%
    (test-kit.ps1:3514-3536). The real package-kit / D:\Tools deploy was code-review-only (package-kit.ps1:33), by design.
  - T46.40 (b): documents uninstall behaviour but does not run uninstall. Code-review-only, checked against
    uninstall.ps1:144-159.
  - Iteration-1 [human] items (T46.2 -PrunePermissions mode, T46.17 questions 4-6, R45 and the `Story test:`
    line): one search of docs/ found no recorded answer. They are carried forward below.

## Suggestions (prioritized; tag each so the team knows who acts)
1. [dev] Closing a task of an already-DONE story leaves grades/S46_EVIDENCE.md stale: it still ends at T46.34
   (grades/S46_EVIDENCE.md:251) and its "120 ran" predates T46.36-T46.40. Make close-unit rewrite the story's
   evidence, or append a dated block with the new task commits and that close's test count, when it closes a
   task whose story is already DONE. Add a case on the T46.31/T46.38 fixture and show it failing first.
2. [human] Docs/STORIES.md:1511,1519 still say "T46.5 to T46.18" / "T46.7-T46.18", but S46 has now absorbed
   T46.19-T46.40 (feature work in change-lib, close-unit, verify-lib and scan-secrets). Decide whether to (a)
   have scribe-agent append a dated note listing T46.19-T46.40 or (b) start a new story for follow-ups. This
   repeats iteration-1 suggestion 4, and the drift has grown.
3. [mechanical] Docs/GUIDE.md:108 and README.md:222 say both skips apply "unless `-OllamaCommand ollama
   -EnvTarget User` is also passed". uninstall.ps1:144-145 gates each one separately: `-OllamaCommand` alone
   brings back the model removal, and `-EnvTarget` alone brings back the env unsets. Reword as "unless
   `-OllamaCommand` (models) / `-EnvTarget` (env vars) is passed". Keep the backticked full form so
   test-kit.ps1:9966 still matches, or update that regex in the same commit.
4. [dev] close-unit.ps1 Task commits block: the silent `catch { }` is still there (iteration-1 suggestion 2,
   which T46.38 deliberately kept). Write one `(unavailable: <message>)` line instead, so the grader can tell
   an error apart from an old kit.
5. [human] Carried from iteration 1, still unanswered in docs/: T46.17 questions (4)-(6); whether T46.2's
   `-PrunePermissions` AC was verified live-sandboxed or by code review; and whether R45 needs a `/change` to
   name the `Story test:` line.
