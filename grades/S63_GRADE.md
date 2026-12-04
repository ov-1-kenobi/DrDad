# Story S63 - A `[feel]` task closes only on the owner's console sign-off : report card

**Current grade: B**  (as of 2026-12-03, iteration 1)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-12-03        | B     | initial grade of T63.1-T63.7; capped at B: 0 closes blocked for failing tests, but 1 open finding names S63 (the kit's own feel-exempt.txt, whose last entry is broken across two lines) |

## Assessment (this iteration)
Evidence (close-unit, 2026-12-03): tests exit 0, 591 ran; closes blocked for failing tests: 0; build-failure blocks: 0; open findings naming S63: 1; grade cap: B

- Correctness: the FEEL GATE, the sign-off, the removed-tag refusal, the exemption, the human-gate listing and the three findings all do what Behavior and C9 say. The order is C9's: refusals first, then the console check, then the one seam function.
  - `close-unit.ps1:1445-1467`: `Get-FeelRefusal` runs, then the `[Console]::IsInputRedirected` check (exit 3, nothing written, no gate-log row), then `Invoke-CloseUnitSteps` as the last statement.
  - `close-unit.ps1:504-536`: the seam re-runs the refusals and then the 0h FEEL GATE block, which stands outside every `-SkipVerify` block, so `-SkipVerify` cannot skip it.
- Acceptance: AC1-AC12 are covered in code and by named cases in `test-kit.ps1:19861-20951`. AC13 is the owner's console run and moved to S67 by the 2026-12-02 rescope. Its trailer half is held through the seam by `S63 AC13 (seam): the yes path ticks, commits and writes the paragraph ...` (`test-kit.ps1:20488`). Per AC:
  - AC1/AC2: refusal text at `close-unit.ps1:527-534`. Cases `S63 AC1 [e2e]` (`test-kit.ps1:20082`, through dad.cmd) and `S63 AC2` (`:20104`).
  - AC3: console check at `close-unit.ps1:1452-1464`. Case `S63 AC3` (`:20294`) covers both the cmd.exe and the PowerShell pipe, and checks the param() list with the parser. The params themselves are at `close-unit.ps1:43-44`.
  - AC4/AC5: `close-unit.ps1:455-483`. Cases `:20406` and `:20453`, exit 1 and not 3 when input is piped.
  - AC6: the TAG REMOVED cause comes first, at `close-unit.ps1:442-453`, and calls `Get-CommittedTaskHeading` (`feel-lib.ps1:49-67`). Cases `:20684`, `:20709`, `:20734`.
  - AC7: the reader at `feel-lib.ps1:19-34` requires a reason. The WARN is at `close-unit.ps1:521-522`. Case `:20120`.
  - AC8/AC9: `Test-HumanTask` (`doc-stats.ps1:93-97`) is used for both the listing and the limit. The exempt lines are at `doc-stats.ps1:1234-1240`. Cases `:20751` and `:20791`.
  - AC10/AC11: `doc-stats.ps1:961-997` with `Get-FeelCommitLog`, `Test-FeelReviewRecorded` and `Get-FeelEverTaggedIds` (`feel-lib.ps1:72-121`). Cases `:20862`, `:20900`, `:20929`.
  - AC12: `:20822`, `:20951`, plus the full suite (591 cases, exit 0).
- Design: matches C9. T63.6 brings the contract finding in line with the amended C9 (`doc-stats.ps1:866`, `:946`), and T63.7 adds the env-var case for C7 "Test seam" (`test-kit.ps1:20352`).
  - Scope addition, justified: the "ANOTHER TASK'S HEADING" refusal (`close-unit.ps1:464-474`), which came from qa finding F1 on T63.1. It is not in C9 but closes a real hole: `-Id T12.3` would otherwise tick the heading of `T12.3.1`. A case holds it (`test-kit.ps1:20600`).
  - Known deviation, documented: AC3's literal "reads no environment variable between the console check and the tick". T63.2 Context explains why the literal cannot hold. T63.7 holds the intent through an AST case that allows only two env names.
- Quality: the comments and refusal messages are clear, PS 5.1-safe and ASCII. There are three small duplications:
  - The resolve-top-level-then-relative-path block is copied in `feel-lib.ps1:53-58` and `feel-lib.ps1:103-108`.
  - The `[human]` regex now appears a third time, inline at `doc-stats.ps1:1234`, although T63.4 asked for one test.
  - doc-stats looks up exemptions two ways: `$feelExempt.Contains` at `doc-stats.ps1:974`, and the linear `Get-FeelExemptKey` at `doc-stats.ps1:88-91`. Both are case-insensitive, because `[ordered]@{}` is, so they agree today.
- Hygiene: `feel-lib.ps1` is a library with no work at load. The CHANGELOG has the S63 paragraphs (`CHANGELOG.md:7-12`, `:55-56`). The open finding is in the kit's own `grades/feel-exempt.txt`:
  - Lines 10-11 split T63.6's entry in two. The reason is cut to "kit task that builds or documents the feel gate - its", and line 11 has no `#`, so the reader skips it without a word.
  - T63.1's Context said "this repository gets NO grades/feel-exempt.txt". The file exists because the tag recogniser matches the kit's own headings that quote `` `[feel]` `` as their subject.
- Verification mode (the ACs create git repos, commits and files):
  - AC1-AC12: tested live in a sandbox by the suite against `New-FeelGateFixture` projects under `%TEMP%` (via `-ProjectDir`), per the task Safety notes. I did not see them run. The basis is the close evidence: tests exit 0, 591 ran.
  - AC13: not run live. The owner's console sign-off is deferred to S67's verification run. Only the seam case covers the trailer.

## Suggestions (prioritized; tag each so the team knows who acts)
1. [human] Fix `grades/feel-exempt.txt:10-11`: join T63.6's entry back onto one line. As it stands, the reason is truncated and line 11 is silently ignored. This is the open finding that caps the grade. The file is the owner's and no agent may write it (C9, S64 ban).
2. [human] Decide whether `Test-FeelTag` (`feel-lib.ps1:9-11`, `(?i)\[feel\]` anywhere in the heading) should ignore a tag inside a backtick code span. C9 says "anywhere", so the code conforms. The cost: every kit task that documents the gate needs an exemption, and the list keeps growing (T64.x, T65.1 are already in it). A change would go through `/change` on C9.
3. [dev] Remove the duplication. Move the top-level/relative-path logic (`feel-lib.ps1:53-58` and `:103-108`) into one helper. Reuse the human half of `Test-HumanTask` instead of the inline regex at `doc-stats.ps1:1234`. Use one exemption lookup in doc-stats (`:974` vs `:88-91`). These change behaviour, so seed the S63 AC8/AC10/AC11 cases.
4. [human] AC13 (the console yes path, with `-UxReviewed` on the same line) is still unrun by a person. Make sure S67's verification run covers it before 0.64.1 ships.
