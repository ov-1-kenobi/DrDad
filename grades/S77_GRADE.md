# Story S77 - Release 0.66.0 opens and Phase 0 of the reach work closes : report card

**Current grade: A-**  (as of 2026-12-14, iteration 1)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-12-14        | A-    | initial implementation (T77.1-T77.6); no grade cap; minus for a known [reach] false positive and a missing Story-test time |

## Assessment (this iteration)
Evidence (close-unit, 2026-12-14): tests exit 0, 38 ran; closes blocked for failing tests: 0; build-failure blocks: 0; open findings naming S77: 0; grade cap: none

Task commits (from `grades/S77_EVIDENCE.md:10-47`): c143d4d T77.1, 8e100f7 T77.2, 4c04230 T77.3, 5c3788b T77.4, dbbf1c0 T77.5; T77.6 committed as 214608c after the evidence was written. Story: `docs/STORIES.md:2187-2207`; tasks: `docs/TASKS.md:1493-1575`.

- Correctness: every Behavior bullet is implemented as written. Release open: `VERSION:1` reads `0.66.0`, banner `README.md:3`, `CHANGELOG.md:5` `## 0.66.0 - in progress` directly above the dated `CHANGELOG.md:10` `## 0.65.0 - 2026-12-13`. Hint: `source-tier.ps1:97` prints `dad source-tier S012,S015,S020-S031 secondary`. The id parser was pulled into `Resolve-IdList` (`source-tier.ps1:63-77`) and the CLI path uses it (`source-tier.ps1:102-103`). Measured on: `docs/SOURCES.md:350-354`, placed before `## Open questions` (`docs/SOURCES.md:356`) as T77.3 asked. `[reach]` block: `doc-stats.ps1:895-912`, guarded on R65 in the design (`doc-stats.ps1:901`), splits stories by heading (`doc-stats.ps1:902`), outputs one line per story (`doc-stats.ps1:909`), WARN only, wrapped in try. Documents: the identical paragraph appears at `README.md:369`, `docs/GUIDE.md:198` and `CHEATSHEET.md:25`.
- Acceptance: all 6 ACs covered.
  - AC1: no new case by design (`docs/TASKS.md:1501`). It relies on the existing `VERSION is semver` / `version banner matches` cases. I checked the CHANGELOG order by reading the file, since no case asserts it.
  - AC2: `test-kit.ps1:12124-12167`, a `Get-LedgerTierGaps` helper plus the cases "T77.4 S77 AC2 (kit ledger)" and "T77.4 S77 AC2 (fixture)". The fixture case covers an untiered row, an unstamped row, a short row and out-of-range rows. It also asserts Found > 0, which handles the gaps in the range.
  - AC3: `test-kit.ps1:12169-12205`, four "T77.5 S77 AC3" cases that match the AC's four clauses one-for-one, including `C4a` and an `R660` / `R70` word-boundary check.
  - AC4: `test-kit.ps1:12110-12122`, which scopes its assertions to the section body.
  - AC5: `test-kit.ps1:12065-12108`. The hint case runs the real script with `-List` on a sandbox. The example-form case loads `Resolve-IdList` and `Set-LedgerTier` through the AST instead of running the CLI. It is equivalent because the CLI calls the same function (`source-tier.ps1:102`), and it also checks that the bracket form is still refused.
  - AC6: `test-kit.ps1:12207-12219`.
- Design: matches R65 (a), (f), (g) and (h) and the Data/interfaces list. No scope creep: no R66-R69 wiring and no default changed. The contract-id regex `\bC\d+[a-z]?\b` (`doc-stats.ps1:908`) follows the `C<n>` form the Dev notes asked for.
- Quality: small, readable blocks that follow the idioms of the surrounding code (`$reach*` variable prefix like `$ux*`/`$feel*`, try/catch silent like the neighbouring blocks). Weak points:
  - (a) The `[reach]` check counts any R66-R69 mention anywhere in a story block, including Out of scope. `CHANGELOG.md:8` records one known false positive on the kit, for S81.
  - (b) The contract match accepts any `C<n>` token, not only contracts pinned in DESIGN, so a stray `C1` satisfies it.
  - (c) The AC6 overclaim guard (`test-kit.ps1:12216-12217`) is a short phrase blacklist and catches only those exact wordings.
- Hygiene: ASCII/LF prose. The CHANGELOG S77 paragraph exists, but it says "the run's time was not recorded" (`CHANGELOG.md:8`), even though T77.6 step 3 asked for the Story test's count AND time (`docs/TASKS.md:1570`). `git status` shows `CHANGELOG.md` modified and uncommitted at grading time.
- Seeded-failure evidence (CLAUDE.md retro of 2026-11-28): the seeds are specified per task (`docs/TASKS.md:1515,1527,1541,1557,1572`). The dev/qa reports showing each seed failing are not in the repo, so I could not confirm them by reading.
- Verification mode: no AC changes real machine state. AC2 runs `source-stats.ps1` read-only on the kit. AC3 and AC5 use `New-Sandbox` fixtures, and only the AST-loaded functions touch an in-memory ledger. Code-review verified 2026-12-14. I did not run anything (I have no shell); the close evidence above is the test record.

## Suggestions (prioritized; tag each so the team knows who acts)
1. [dev] Narrow the `[reach]` match at `doc-stats.ps1:906` so that an R66-R69 mention inside a story's `- **Out of scope:**` bullet does not count. This clears the S81 false positive recorded at `CHANGELOG.md:8`. Add a "T77.5"-style case with a story whose only R69 is in Out of scope, and show it failing against today's regex first.
2. [dev] Consider limiting the contract-id match at `doc-stats.ps1:908` to ids that appear as `### C<n>:` headings in the design's `## Contracts`, reusing the `$pinnedIds` collection already built near `doc-stats.ps1:406`. Today any `C<n>` token silences the WARN. Add a fixture case where the story cites `C99`, which is not pinned.
3. [mechanical] Fill in the Story test's run time in the S77 CHANGELOG paragraph (`CHANGELOG.md:8`) from the roll-up log, as T77.6 step 3 required, and commit the outstanding `CHANGELOG.md` change.
4. [human] Decide whether the S81 false positive is acceptable as a standing WARN through 0.66.0 or should be fixed (suggestion 1) before S78-S82 are built. While it stays, the line trains readers to ignore `[reach]`.
5. [human] Confirm that the dev/qa reports for T77.2-T77.6 showed each seeded defect failing. The repo does not hold that evidence, so this card cannot confirm it.
