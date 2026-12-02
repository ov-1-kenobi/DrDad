# Story S62 - Contracts pin behaviour and invariants, never feel (architect-agent rule + `[feel]` contract finding) : report card

**Current grade: B**  (as of 2026-12-02, iteration 2)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-12-02        | B     | initial implementation (T62.1 3fc861b, T62.2 1d51bd2); capped at B: 1 story close blocked for failing tests |
| 2    | 2026-12-02        | B     | hygiene pass reconciled the case counts in CHANGELOG.md:32 (sugg. 3 APPLIED); the blocked close is attributed to `S48 AC1` (orchestrator's report, consistent with the repo); AC7 citations corrected; still capped at B: 1 close blocked for failing tests |

## Assessment (this iteration)
Evidence (close-unit, 2026-12-02): tests exit 0, 557 ran; closes blocked for failing tests: 1; build-failure blocks: 0; open findings naming S62: 0; grade cap: B

- Code is unchanged since iteration 1; only CHANGELOG.md:32 changed. I re-read every cited file:line. All resolve as the card claims, except the AC7 ranges, which are corrected below.
- Correctness: the `[feel]` block in doc-stats.ps1:826-910 does what docs/STORIES.md:1918-1921 asks. The four shapes at doc-stats.ps1:843-848 are C9's text character for character, and test-kit.ps1:19562-19563 pins that against the file. The section is found outside fences (doc-stats.ps1:853-863) through change-lib's `Get-ChangeFenceMask` (doc-stats.ps1:851), as docs/TASKS.md:1437 asks. Contracts own only their own lines (doc-stats.ps1:870-880). There is one finding per contract, from its first match (doc-stats.ps1:893-904). The owner's dated bullet goes to `$feelInfo` and never to `$f` (doc-stats.ps1:884-892), and is printed DarkGray after the findings (doc-stats.ps1:1134-1135). Errors give one `could not run` line (doc-stats.ps1:908-910). The agent rule at global/agents/architect-agent.md:64-75 covers every R54 point in words only.
- Acceptance: all seven ACs have cases.
  - AC1: test-kit.ps1:19278-19295.
  - AC2: test-kit.ps1:19297-19324.
  - AC3: test-kit.ps1:19326-19369.
  - AC4: test-kit.ps1:19371-19442.
  - AC5: test-kit.ps1:19444-19463 (a copy of the kit's DESIGN plus a seeded C8 control at :19454-19461).
  - AC6: test-kit.ps1:19465-19512 (no-section design at :19497-19501, could-not-run at :19503-19510).
  - AC7: the helper `Get-ArchitectFeelProblems` is at test-kit.ps1:19531-19554 and the case at test-kit.ps1:19556-19646. Iteration 1 cited 19531-19615, which ran from the helper and stopped mid-case. Of the seeds, 22 sentence seeds are at :19586-19609 (loop :19610-19615), 4 front-matter seeds at :19622-19631, 1 ASCII seed at :19635-19636 and 5 shape seeds at :19639-19645. That makes 32, matching CHANGELOG.md:32.
  - Gap (unchanged): AC6's "existing `[style]`/`[ux]`/`[playtest]` cases pass unchanged" is covered only by the full suite at the close. That is acceptable.
- Design: matches R54/C9. The owner-line pattern is at doc-stats.ps1:849 and is pinned again at test-kit.ps1:19565-19566. `[style]` is untouched (doc-stats.ps1:820-824). The fenced owner-line question is still open (suggestion 4).
- Quality: unchanged. The code is clear, PS 5.1-safe and seed-disciplined. The one fragile seam is the `ReadAllLines` call at doc-stats.ps1:850, which the AC6 could-not-run sub-case at test-kit.ps1:19503-19510 relies on (the comment at :19504-19505 says so openly).
- Hygiene: CHANGELOG.md:32 now reconciles the counts. What I checked:
  - 552 `Test-Case` lines: my own count of `^\s*Test-Case\s+["']` in test-kit.ps1 is 552, the same regex `S48 AC1` uses (test-kit.ps1:1796).
  - 557 passed + 2 skipped = 559 reached by a full run. This agrees with the evidence line's "557 ran", which is the passed figure.
  - 550 under `-SkipBuild`: the MCP-server cases sit behind `-not $SkipBuild` (test-kit.ps1:7, :262), so a lower `-SkipBuild` total is structurally right.
  - What I did not count myself: the exact 550 and the "nine" server cases. That needs a run.
  - The same counts are recorded in docs/STATUS.md (Issues & blockers, entries dated 2026-12-02).
- The blocked close: grades/gates-log.jsonl:920 (2026-12-02T16:33:29.853Z, "story S62 not closed: tests failed (exit 1)") matches grades/S62_EVIDENCE.md:11. The next entry for this unit is grades/gates-log.jsonl:923, "clean close: T62.2" at 17:00:35Z. That is commit 1d51bd2, "T62.2: architect-agent pins behaviour and invariants, not feel; S62 CHANGELOG".
  - REPORTED by the orchestrator, not verified by me (neither the gate log nor the evidence names the case): the refused close was T62.2's first roll-up. It printed `== 556 passed, 1 failed, 2 skipped ==`, and the one failure was `S48 AC1` ("README says 'more than 500 checks' but test-kit.ps1 defines 552 cases - 50 or more above the floor").
  - VERIFIED in the repo, and consistent with that report: the case `S48 AC1` at test-kit.ps1:1790-1803 fails when the count is 50 or more above README's floor (:1802). 552 - 500 = 52 would trip it. README.md:20 now says "more than 550 checks", and 552 passes against that floor. CHANGELOG.md:32 and docs/STATUS.md (Issues & blockers, entries dated 2026-12-02) record the same account.
  - So the failure was a README floor in another story's case, not S62 code. The cap of B applies all the same: the evidence counts the refusal, and a cap does not lift on explanation.
- Verification mode: no AC touches real machine state. The fixtures are `New-Sandbox` under %TEMP% (test-kit.ps1:19279, :19445, :19469-19470). AC5 copies the kit's DESIGN (test-kit.ps1:19447-19449), and AC7 only reads global/agents/architect-agent.md (:19557-19558). I graded by code review only. I did not run the suite; I rely on the evidence line above.

## Suggestions (prioritized; tag each so the team knows who acts)
1. [human] RESOLVED (attribution by report). The blocked close was `S48 AC1` (the README floor), per the orchestrator's report of close-unit's output. Its repo side is consistent: test-kit.ps1:1790-1803, README.md:20 now "more than 550 checks", grades/gates-log.jsonl:920 -> :923. Not an S62 defect; the B is process, not code. Follow-up, already in docs/STATUS.md (Issues & blockers, entries dated 2026-12-02): `S48 AC1` trips again near 600 cases, so run `-Only "S48 AC1"` before a roll-up. Optional: have close-unit record the failing case name in the gate log or evidence, so a grader can verify this next time instead of taking it on report.
2. [dev] OPEN. Make AC6's could-not-run sub-case (test-kit.ps1:19503-19510) independent of the `ReadAllLines` vs shared-read difference at doc-stats.ps1:850. Give it a deliberate trigger, for example a directory named DESIGN.md or an injected failure, and say so in the comment. Also tracked at docs/STATUS.md (Issues & blockers, entries dated 2026-12-02).
3. [mechanical] APPLIED (iteration 2). CHANGELOG.md:32 now reconciles the counts: 552 `Test-Case` lines (verified by count), 550 under `-SkipBuild`, 559 reached by a full run, and 557 passed + 2 skipped (557 matches the evidence). It also says the README floor moved because `S48 AC1` refused the first roll-up. Not verified without a run: the exact 550 and the nine server cases.
4. [design] OPEN. The owner has asked for a `/change` proposal (docs/STATUS.md (Issues & blockers, entries dated 2026-12-02), under `## Issues & blockers`). C9 does not say whether a `Feel pinned by the owner` bullet inside a FENCED block pins its contract. Today it does, because fenced lines are contract lines (doc-stats.ps1:880, :885-887), so a quoted example in a fence silently exempts its contract. The proposal should pin "outside a fence only" with a case.
5. [human] OPEN. `install.cmd` must be re-run before architect-agent sees global/agents/architect-agent.md:64-75 (CHANGELOG.md:32 says so). Confirm it has been done.
