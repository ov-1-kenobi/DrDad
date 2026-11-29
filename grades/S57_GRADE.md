# Story S57 - An applied change becomes work and an unapplied one stays visible ([change] findings, close-unit WARN, /change follow-up, archive not indexed) : report card

**Current grade: A-**  (as of 2026-11-28, iteration 1)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-11-28        | A-    | initial implementation (T57.1-T57.5); no cap in the close evidence; minus for a test name that overclaims and an incomplete CHANGELOG measurement |

## Assessment (this iteration)
Evidence (close-unit, 2026-11-28): tests exit 0, 507 ran; closes blocked for failing tests: 0; build-failure blocks: 0; open findings naming S57: 0; grade cap: none

- Correctness: R52's four conditions, the WARN-never-refuse rule and the C7 archive exclusion are all implemented as specified (details below).
  Acceptance: AC1-AC8 covered, with a named case for each. The gaps are small (Suggestions 1, 2).
  Design: matches R52 / C7 and the Dev notes. The parsing lives in `change-lib.ps1` and `doc-stats.ps1` dot-sources it. No scope creep.
- Quality: small, commented blocks, each in try/catch so it degrades to one line. PS 5.1 idioms. The one duplicated recogniser is noted in Suggestion 3.
  Hygiene: the CHANGELOG entry, VERSION and banner are in place. The S57 paragraph does not carry the full-suite numbers (Suggestion 4).

Per AC, what I read:
- AC5 (index): `local-tools/Rag.cs:370-373` adds the `changes\archive\` exclusion beside the 0.61.0 `archive\` rule, with a comment in the same style. The active `changes\<name>\` still passes. Cases: `S57 AC5 (reindex)` at `test-kit.ps1:15528` and `S57 AC5 (the apply's own index)` at `test-kit.ps1:15557`.
- AC1/AC2 (active proposal): `doc-stats.ps1:114` dot-sources the library. The block at `doc-stats.ps1:947-965` skips `archive`, checks `Test-ChangeName`, and picks `Kind` `missing-id` / `stale` from `Get-ChangePlan`. The Kind fields were added at `change-lib.ps1:401` and `change-lib.ps1:409` while the old sentences were kept. Cases: `test-kit.ps1:15589` (AC1), `test-kit.ps1:15617` (AC2) and `test-kit.ps1:15643` (a stray file directly under archive). The no-copy rule is pinned by the case at `test-kit.ps1:15769-15773`.
- AC3/AC8 (applied change): `doc-stats.ps1:966-1006`.
  - It requires `Status: APPLIED` (line 981).
  - A story is decided in three ways: a rework task in TASKS.md, a rework task in that story's own `docs/archive/TASKS-S<n>.md` (lines 984-988), or the exact Follow-up shape after the end marker (lines 990-991).
  - The helpers are `change-lib.ps1:432-469`. `Test-ChangeReworkTask` uses `(?![A-Za-z0-9-])`, so `change export-json-2` does not match. `Get-ChangeFollowUpLines` starts at `MarkerEnd + 1`.
  - The AC8 heading check uses whole tokens (`doc-stats.ps1:998-1000`).
  - The AC3 case at `test-kit.ps1:15674-15728` runs all 9 variants that the story names: 3 that clear the line, 6 that must not. It also checks that the archived proposal stays byte-identical. The AC8 case is at `test-kit.ps1:15730-15753` (R40 does not clear R4). `test-kit.ps1:15755` checks that an active proposal gets neither finding.
- AC4 (close-unit WARN): `close-unit.ps1:891-942`.
  - It reads `$origTasks` / `$origStories`, the text from before the tick (`close-unit.ps1:818-821`).
  - A task close cites its `Refs:` line plus its parent story's heading. A story close cites its heading.
  - Ids are matched as whole tokens (line 921). Only MODIFIED and REMOVED operations count.
  - Hits go to `$warns` only. Nothing is added to `$problems` and there is no flag.
  - `Assert-CuWarnLikeControl` (`test-kit.ps1:15809-15835`) compares exit code, commit count, commit subject and the tick against a control fixture. Cases are at `test-kit.ps1:15837`, `:15844`, `:15853`, `:15862` (ADD-only, archived, and R20/R2a/R30 tokens) and `:15908`.
- AC6: `global/commands/change.md:97-115` holds every anchor. `global/commands/stories.md:87` and `global/commands/taskmap.md:15` each add one sentence. Cases are at `test-kit.ps1:17612`, `:17632` and `:17648`.
- AC7: `CHANGELOG.md:5` reads `## 0.63.0 - 2026-11-28`, and the S53-S57 paragraphs are present (S57 at `CHANGELOG.md:236`). Case at `test-kit.ps1:17667`.

Verification mode:
- AC5: code-review only by me (I have no shell). The cases reindex fixture docs under `New-Sandbox`, never this repo's docs. The close evidence says the full suite ran green with the built server. A real machine is touched only by the manual `install.cmd` re-run that T57.1 step 5 names. I cannot tell whether it has been done (Suggestion 5).
- AC4: code-review only by me. The cases run `close-unit.ps1` only on `New-CuChangeFixture` sandboxes (`test-kit.ps1:15779`), never with this repo as `-ProjectDir`.

## Suggestions (prioritized; tag each so the team knows who acts)
1. [dev] The case `S57 AC4 (unreadable proposal)` (`test-kit.ps1:15908-15921`) does not test what its name says. It removes `change-lib.ps1` from a copy of the kit, which fires the outer catch at `close-unit.ps1:941`. It never feeds in a malformed proposal, so the per-proposal catch at `close-unit.ps1:938` is never exercised. If `Read-ChangeProposal` returns faults on a malformed file instead of throwing, a broken proposal that cites R2 may give no WARN at all, silently. Add a case with a garbled `proposal.md` and decide whether `$prop.Faults` should also raise the NOT-checked WARN. Or rename the case to "library missing".
2. [dev] The AC4 fixture proposal (`test-kit.ps1:15790`) has an empty Impact block. T57.4 asked for "C7's example after a change-impact run". Run `dad.cmd change-impact export-json` in `New-CuChangeFixture`, or say in its comment why the empty block is enough. As it stands, the WARN is never tested against a proposal that carries a real `Base:` and Impact block.
3. [mechanical] The "no rework" line shape is built in `doc-stats.ps1:990` while the other recognisers live in `change-lib.ps1:432-469`. Move it into `change-lib.ps1` as a `Test-ChangeNoRework($lines, $sid)` helper, so that all C7 shapes sit in one file (the S57 Dev notes' "no second copy that can drift").
4. [mechanical] The S57 paragraph at `CHANGELOG.md:253-257` ends "The story close measures the full suite" but never records the result. It also says 501 definitions where the close ran 507. Add the measured full run (507 ran, exit 0, per `grades/S57_EVIDENCE.md`) and wrap line 256 to the file's width. CLAUDE.md "Working agreement" asks for the story's measured numbers.
5. [human] `local-tools/Rag.cs` and `global/commands/*.md` changed, so `install.cmd` has to be re-run before `dad` and kit sessions see the new index rule and the follow-up section (T57.1 step 5, T57.5 step 6). Please confirm it has been run. Until it is, the installed server still indexes `docs/changes/archive/`.
6. [mechanical] Cosmetic: the WARN block is labelled `# --- 1a)` (`close-unit.ps1:891`) but sits after section `2) story roll-up`. Either renumber it or move it to just after the tick. The behaviour is correct either way, because it reads `$origTasks`.
