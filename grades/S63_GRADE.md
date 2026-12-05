# Story S63 - A `[feel]` task closes only on the owner's console sign-off : report card

**Current grade: B**  (as of 2026-12-05, iteration 2)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-12-03        | B     | initial grade of T63.1-T63.7; capped at B: 0 closes blocked for failing tests, but 1 open finding names S63 (the kit's own feel-exempt.txt, whose last entry is broken across two lines) |
| 2    | 2026-12-05        | B     | adds T63.8 (host probe + finding 3) and T63.9 (Feel-host: under Feel-reviewed:) for change feel-sign-off-host; both match C9 and are well tested; still capped at B: the same open finding (grades/feel-exempt.txt:10-11 still split), plus a known LF-in-note gap in finding 3 |

## Assessment (this iteration)
Evidence (close-unit, 2026-12-03): tests exit 0, 591 ran; closes blocked for failing tests: 0; build-failure blocks: 0; open findings naming S63: 1; grade cap: B

Note: the evidence file dates from the story close of 2026-12-03 (commit de30471). The T63.8/T63.9 closes came later and were not part of that run. I did not see their test runs. What I have for them is the CHANGELOG's measured numbers (CHANGELOG.md:13) and the gates log: grades/gates-log.jsonl:1139 shows "clean close: T63.8" and grades/gates-log.jsonl:1142 shows "clean close: T63.9".

Iteration 1's assessment of T63.1-T63.7 still holds; this iteration does not re-check it. What follows covers the new work.

- Correctness (T63.8, the probe and finding 3): matches C9 "The trailer" and finding 3 of the applied proposal (docs/changes/archive/2026-12-04-feel-sign-off-host/proposal.md:72-84, :186-194).
  - feel-lib.ps1:51-59 `Get-FeelHostWindow` returns `none`, `visible` or `hidden` from GetConsoleWindow and IsWindowVisible. The P/Invoke type is compiled on first call, so nothing runs at load.
  - feel-lib.ps1:63-67 `Get-FeelHostParent` reads the parent only, not the grandparent.
  - feel-lib.ps1:73-86 `Format-FeelHostLine` is the one place the line is spelled. It checks the window word ordinally against the four words, strips characters below 0x20, path and extension, and gives `unknown` when the result is empty. It always returns ONE line.
  - feel-lib.ps1:91-97 `Get-FeelHostLine` takes no parameters, never throws, and gives `unknown` when a probe fails.
  - feel-lib.ps1:131-140 `Get-FeelCommitLog` gains `Hash` and leaves Subject and Body unchanged.
  - feel-lib.ps1:159-169 `Get-FeelHostFinding` skips commits without a host line and returns the newest non-visible commit, once per task.
  - doc-stats.ps1:1044-1054 walks `$feelClosed`, which is correct: not `$feelMissing`. Its UNKNOWN and HIDDEN/NON-INTERACTIVE texts never say "forged". The block comment at doc-stats.ps1:1011-1020 now says THREE findings.
- Correctness (T63.9, the writer): close-unit.ps1:1372 writes ONE `-m` holding `Feel-reviewed: <note>` LF `Get-FeelHostLine`.
  - The probe is called with no argument, inside `Invoke-CloseUnitSteps`, so after the console check.
  - The exempt path with `-FeelReviewed` reaches the same line (comment at close-unit.ps1:1369-1370; case (i)).
  - close-unit.ps1:1415-1419 reports the window word and WARNs when it is not `visible`. Nothing is refused.
  - The param comment at close-unit.ps1:44 is updated. The console check is untouched, which case (h) holds through the parser.
- Acceptance: T63.8's and T63.9's acceptance are each covered by named cases in test-kit.ps1:23006-23322.
  - `S63 change feel-sign-off-host (a)` (test-kit.ps1:23006): line format, single line, no-parameter AST, both probes failing.
  - `(b)` (:23046): real hidden / none / cmd-parent probes.
  - `(c)` (:23085), `(d)` (:23112), `(e)` (:23128): finding 3 against C9 worked example case e, unknown, and the five leave-alone cases.
  - `(f)` (:23190): two consecutive lines in one paragraph; UX-reviewed: as its own paragraph; a note holding the `Feel-host:` text cannot set the line.
  - `(g) [e2e]` (:23236): a hidden console through dad.cmd is closed, then reported.
  - `(h)` (:23272): exit 3 unchanged; exactly one `Get-FeelHostLine` call, no argument, inside `Invoke-CloseUnitSteps`.
  - `(i)` (:23309): the exempt path.
  - Gaps, both logged by qa in docs/TASKS.md:1437-1438:
    - The `$warns` line at close-unit.ps1:1418 has no case.
    - Case (f)'s note-forgery check uses a note WITHOUT a LF, so it does not cover the LF forgery described under Design.
- Design: matches C9 as amended, with one weakness in finding 3 that C9 does not forbid.
  - The note goes in as typed (close-unit.ps1:1372). A `-FeelNote` holding LF + `Feel-host: window=visible; parent=x` therefore puts a forged host line ABOVE the probe's line.
  - `Get-FeelHostFinding` takes the FIRST match (feel-lib.ps1:163), so it would read `visible` and hide a hidden sign-off from finding 3.
  - C9's "carries no newline taken from any input" pins the host line, not the note, so this is not a contract divergence. It does weaken invariant (vii)'s purpose.
  - docs/TASKS.md:1437 attributes the first-line read to `Get-FeelCommitLog (feel-lib.ps1 ~154)`. It is actually `Get-FeelHostFinding` at feel-lib.ps1:163.
  - Scope: T63.8/T63.9 touched only what they listed. source-tier.ps1 and change-apply were left alone as C9 "Out of scope" says.
- Owner closes, what they show:
  - T63.8 is tagged only because its heading quotes `[feel]` (docs/TASKS.md:1256), so it needed a real sign-off: refused at grades/gates-log.jsonl:1119, closed at :1139.
  - T63.9's heading has no bracketed tag (docs/TASKS.md:1284). Its `-FeelReviewed` close was correctly refused with "IS FOR A [feel] TASK" (grades/gates-log.jsonl:1140), then it closed plainly.
  - Both are more evidence for iteration 1's suggestion 2: tagging is driven by quoting.
- Quality: clear comments that cite C9; PS 5.1-safe; ASCII.
  - Iteration 1's duplications remain: the top-level/relative-path block at feel-lib.ps1:108-113 and in `Get-FeelEverTaggedIds`.
  - New, minor: the `Subject.StartsWith($Id + ': ', OrdinalIgnoreCase)` test is now copied in three functions (feel-lib.ps1:148, :161, and finding 1's caller).
- Hygiene:
  - CHANGELOG paragraph present with measured numbers (CHANGELOG.md:12-13): 221 to 225 PASS on the filtered pattern.
  - The open finding is unchanged: grades/feel-exempt.txt:10-11 still splits T63.6's entry, so line 11 is silently ignored and the reason is truncated.
  - docs/STATUS.md:28-38 and docs/TASKS.md:1436 and :1441 are stale. They still say T63.8/T63.9 are UNTICKED and that Q13 is unmeasured, although both tasks closed and commit f190537's subject says Q13 resolved to window=visible. I did not read that commit's body.
- Verification mode (the ACs create git repos and commits and start hidden processes):
  - T63.8 (a)-(e) and T63.9 (f)-(i): live in a sandbox, by the suite, in `New-FeelGateFixture` projects under %TEMP% (New-Sandbox / Remove-Sandbox in every case). I did not see these runs; the basis is CHANGELOG.md:13 and the gates log above. I did not run the suite (a full run was in progress in this tree).
  - S63 AC13, the owner's console yes path: no longer only the seam. The owner's console close of T63.8 (grades/gates-log.jsonl:1139) is a real sign-off. I could not read its commit body, so I cannot confirm here which Feel-host: line it recorded.

## Suggestions (prioritized; tag each so the team knows who acts)
1. [human] Join grades/feel-exempt.txt:10-11 back into one line (T63.6's entry). It is still the open finding that caps this story at B. The file is the owner's; no agent may write it (C9 invariant vi).
2. [human] Decide on the LF-in-note gap (docs/TASKS.md:1437). The options are:
   - (b) refuse or flatten CR/LF in `-FeelNote`. This needs a C9 line through `/change`.
   - (c) have `Get-FeelHostFinding` (feel-lib.ps1:163) read the LAST `Feel-host:` line, or the line directly after the `Feel-reviewed:` line. That is code-only; the dev-agent would add a case (f2) with a LF note and seed it.
   - Default (a), accept, matches C9's "a record, not a wall". But a one-line reader fix is cheap, and it closes a hole in the very record that is the remedy.
3. [dev] Add a case for the `$warns` line at close-unit.ps1:1418: case (g) already captures close-unit's output in g-out.txt (test-kit.ps1:23241-23246), so assert there that it names T12.3 and `hidden`. Seed it by removing the WARN.
4. [mechanical] Refresh the derived and stale text: docs/STATUS.md:28-38 (T63.8/T63.9 are closed; Q13 is answered) via `/audit status`. In docs/TASKS.md:1436 and :1441, mark items (1) and (6) resolved, and correct the function name in item (2) (`Get-FeelHostFinding`, feel-lib.ps1:163).
5. [human] Iteration 1's suggestion 2 again: should a tag inside a backtick code span count? T63.8 needed a console sign-off only because its heading QUOTES `[feel]` (docs/TASKS.md:1256), while T63.9, which does the same kind of work, did not.
6. [dev] Still open from iteration 1: fold the duplicated path and subject-prefix logic in feel-lib.ps1 (:108-113, :148, :161) into helpers, and re-run the S63 cases with seeds.
