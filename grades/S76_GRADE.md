# Story S76 - `dad ux-run` and `/ftux` (scripted FTUX scenario, evidence in grades/ux/) : report card

**Current grade: B**  (as of 2026-12-13, iteration 1)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-12-13        | B     | initial implementation; capped at B: 1 close blocked for failing tests (T76.5 fast tests, 2026-12-11) and 1 open finding (T76.6 listed in grades/feel-exempt.txt) |

## Assessment (this iteration)
Evidence (close-unit, 2026-12-13): tests exit 0, 56 ran; closes blocked for failing tests: 1; build-failure blocks: 0; open findings naming S76: 1; grade cap: B

Sources read: docs/STORIES.md:2157-2185 (story), docs/DESIGN.md:3261-3341 (C11), ux-run.ps1:1-1055 (whole file),
motion-check.ps1 function list (motion-check.ps1:30-502), feel-lib.ps1:60 and feel-lib.ps1:113, doc-stats.ps1:859-894,
global/commands/ftux.md:1-55, global/commands/build.md:110 and global/commands/build.md:155,
global/agents/playtest-agent.md:43, global/agents/ux-agent.md:76, the T76 case names at test-kit.ps1:10853-11951,
docs/TASKS.md:1402-1609 (task headings and S76 open questions), CHANGELOG.md:19-20, grades/S76_EVIDENCE.md.
Task commits per the evidence file: 3373e4b (T76.1), 0b09203 (T76.2), 51e64eb (T76.3), 57db93a (T76.4),
9ab54e8 (T76.5), 28e52c2 (T76.6), 2713553 (T76.7), aa420ea (T76.8); T76.9 committed at the close.

- Correctness: matches C11 closely. Twelve verbs in one list (ux-run.ps1:68) with per-verb argument rules
  (ux-run.ps1:127-188); gap / repeat / unknown verb are parse errors (ux-run.ps1:256-271) and exit 2 before any
  browser or folder (ux-run.ps1:849-854); -List exits 0 before the dot-source (ux-run.ps1:865-868); one session,
  file order (ux-run.ps1:986-1012); FAIL goes on and sets exit 1, MOVING/STATIC/UNVERIFIED/UNANSWERED do not
  (ux-run.ps1:1017-1019); exit 3 on no browser leaves no folder because the folder is made after the start
  (ux-run.ps1:933-959); sign-off is printed, never run (ux-run.ps1:962, ux-run.ps1:1051).
- Acceptance: all 11 ACs have code and a named case. AC1 -> test-kit.ps1:11017, test-kit.ps1:11040; AC2 ->
  test-kit.ps1:11419; AC3 -> test-kit.ps1:11235, test-kit.ps1:11472; AC4 -> test-kit.ps1:11279; AC5 ->
  test-kit.ps1:11622, test-kit.ps1:11684; AC6 -> test-kit.ps1:10853-10928 plus test-kit.ps1:11512; AC7 ->
  test-kit.ps1:11312; AC8 -> test-kit.ps1:11723, test-kit.ps1:11738 (doc-stats.ps1:863-894); AC9 ->
  test-kit.ps1:11863, test-kit.ps1:11900; AC10 -> test-kit.ps1:11783, test-kit.ps1:11821; AC11 -> test-kit.ps1:11951.
  Gap: AC6's "existing motion-check cases pass unchanged" is not in the Story test pattern (S59/S60/S61 cases are
  not named S76); it rests on T76.1's own filtered run (docs/TASKS.md:1414), which I cannot see.
- Design: one CDP client - ux-run.ps1 dot-sources motion-check.ps1 (ux-run.ps1:927) behind its guard
  (motion-check.ps1:502) and calls Invoke-Cdp / Get-MotionFrames / Measure-MotionPairs / Write-ContactSheet /
  Write-Summary rather than copying them (ux-run.ps1:649-731). Ux-host line derived from Get-FeelHostLine
  (ux-run.ps1:967). No change to how a [feel] gate closes. Silent C11 points defaulted and logged in
  docs/TASKS.md:1603-1607 (quit = exit 0, re-run = new run, "scenario for the surface" = names the task id).
  Stale contract text: docs/DESIGN.md:3263 still says C11 is "PROPOSED ... Not yet implemented".
- Quality: very careful PS 5.1 code - parameters copied to ux* names before the dot-source clobbers them
  (ux-run.ps1:50-63), selectors passed to the page as JSON data not spliced (ux-run.ps1:483-486), ASCII-forcing
  writers (ux-run.ps1:418-439), browser stopped on every path (ux-run.ps1:1039-1054). Comments are long but
  accurate. Minor: the printed sign-off keeps the `<short title>` placeholder (ux-run.ps1:962 passes '' to
  feel-lib.ps1:60) though the task title is in TASKS.md; a page alert/confirm dialog breaks the rest of a run
  (CHANGELOG.md:20 "Known limits"); `-Out` relative resolves against the cwd, not -ProjectDir (ux-run.ps1:915).
- Hygiene: ux-run.cmd wrapper, dad usage line, install echo and uninstall $commands touched per commit stats
  (0b09203, aa420ea); CHANGELOG paragraph present (CHANGELOG.md:19). The T76.5 close was refused once by the
  Fast test (evidence file) before it passed.
- Verification mode:
  - AC10 (dad tidy / story-close sweep): Behaviorally verified 2026-12-13 per the Story test run (56 ran, exit 0)
    in a sandbox project (test-kit.ps1:11783); real grades/ux not touched.
  - AC9 e2e install: verified live-sandboxed - sandboxed install into a temp profile and a new-project sandbox
    (test-kit.ps1:11900).
  - AC5 (close-unit refusal): live-sandboxed in a git sandbox project (test-kit.ps1:11622).
  - Browser processes (AC2/AC3/AC7): real Edge/Chrome launched with a temp dad-motion- profile and swept by
    Invoke-LeftoverSweep (ux-run.ps1:937); CHANGELOG.md:20 says the browser cases ran, 0 skipped.
  - Headed console half (step prompt, visible browser, typed answer): NOT verified by the suite - left to the
    owner's manual check (docs/TASKS.md:1609); I found no record that it was done.

## Suggestions (prioritized; tag each so the team knows who acts)
1. [human] Run the owner's manual check of docs/TASKS.md:1609 (headed `dad ux-run` at a console: prompt, visible
   browser, prose before `ask`, typed answer verbatim in answers.md, printed sign-off) and the `/ftux` hand-over,
   and record the result; until then the interactive half of AC5 / the Selection behaviour is code-review-only.
2. [human] C11 still reads "Status: PROPOSED 2026-12-05 ... Not yet implemented" (docs/DESIGN.md:3263) and R60 is
   unticked (docs/DESIGN.md:1069). DESIGN is LOCKED, so mark C11 implemented through `/change`. Also decide the
   open finding: T76.6 in grades/feel-exempt.txt (the cap source) and the S76 design defaults at
   docs/TASKS.md:1603-1607.
3. [dev] Fill the sign-off title from the task heading in docs/TASKS.md when -Unit / Unit: names a task
   (ux-run.ps1:962 passes '' so the line prints `-Title "<short title>"`), so the printed line is closer to
   typeable; add a case for it.
4. [dev] Handle a JavaScript dialog (Page.javascriptDialogOpening -> dismiss + record a FAIL/note) so an
   alert/confirm does not break the rest of the run (CHANGELOG.md:20 Known limits; step dispatch ux-run.ps1:736-757).
5. [dev] Add the existing motion-check cases (S59|S60|S61|T46\.43) to the evidence of AC6 at the story close, or
   name one regression case `S76 AC6 (motion-check unchanged)`, so the Story test proves AC6 rather than T76.1's
   earlier run (docs/TASKS.md:1414).
6. [dev] Resolve a relative `-Out` against -ProjectDir instead of the cwd (ux-run.ps1:915), or document that it is
   cwd-relative in the usage text (ux-run.ps1:832).
