# Story S84 - `dad change-view <name>` prints a change proposal read-only : report card

**Current grade: A**  (as of 2026-12-15, iteration 1)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-12-15        | A     | initial implementation (T84.1-T84.3); no cap (0 blocked closes, 0 open findings) |

## Assessment (this iteration)
Evidence (close-unit, 2026-12-15): tests exit 0, 33 ran; closes blocked for failing tests: 0; build-failure blocks: 0; open findings naming S84: 0; grade cap: none

Task commits (from grades/S84_EVIDENCE.md): d5c7c03 (T84.1: change-view.ps1 +34, change-view.cmd +3, dad.cmd +1, test-kit.ps1 +38), d1cf7c6 (T84.2: change-view.ps1 +19, test-kit.ps1 +45), T84.3 committed at the close (7c53261: docs + CHANGELOG).

- Correctness: change-view.ps1:16-19 refuses a non-kebab name via the shared `Test-ChangeName`; change-view.ps1:21-30 refuses a missing proposal (and a missing -ProjectDir) with one line, exit 1; change-view.ps1:32-33 prints the proposal; change-view.ps1:36-49 prints `OP id / now: / proposed:` per operation from `Get-ChangePlan` (change-lib.ps1:340-431, which only reads - Test-Path / ReadAllText); faults and stale entries print as `note:` lines (change-view.ps1:51-52) and exit 0 (change-view.ps1:53). Matches the Goal and Behavior.
- Acceptance: AC1 - covered by `T84.2 S84 AC1 [e2e]` (test-kit.ps1:29360-29376): through the real `dad.cmd`, stdin from NUL, asserts proposal text, MODIFIED R2 now:/proposed:, REMOVED R3 now:, ADDED R4, and SHA256 of DESIGN.md + every file under docs/changes plus file count plus `git status --porcelain` identical before/after (`Get-ChangeViewState`, test-kit.ps1:29348-29359). AC2 - `T84.1 S84 AC2 (refusals)` (test-kit.ps1:29316-29332): `Export-Json` and `no-such-change` each exit 1, exactly one non-empty line, no R2/R3 design text. AC3 - `T84.1 S84 AC3 (read-only)` (test-kit.ps1:29333-29347): usage names `dad change-view` (dad.cmd:123) and a PSParser token scan bans write/prompt/git/redirection tokens. Extra: `T84.2 S84 (faulty proposal)` (test-kit.ps1:29377-29392) and `T84.3 S84 docs` (test-kit.ps1:29394-29406). No gaps.
- Design: scope held - change-lib.ps1 and change-apply.ps1 not in either task commit's stat; dispatch is the generic `%KIT%\%SUB%.cmd` (dad.cmd:35) via change-view.cmd:3; docs lines at README.md:296, docs/GUIDE.md:334, CHEATSHEET.md:163, CHANGELOG.md:15-16 under the open 0.66.1 section. No pinned contract touched.
- Quality: small, readable, commented script. Two minor points: the operation loop change-view.ps1:37-49 is a near copy of change-apply.ps1:401-407 (forced by "change-lib reused, not changed"), and the two now diverge on purpose (change-view prints REMOVED Reason/Migration and "(none - not in the design)", change-view.ps1:42-47); `$proj` is assigned only inside the `if` at change-view.ps1:23-26 and used at :36 - safe only because :27-30 exits first.
- Hygiene: change-view.cmd wrapper present (Fast test "every .ps1 has a .cmd wrapper"); ASCII; evidence shows the Story test green with 33 cases. Seeded-defect runs are PLANNED in docs/TASKS.md:2286, :2301, :2316; I could not see the dev/qa reports that show them failing - taken on the close record, not verified here.
- Verification mode: the ACs only read a sandbox project (`New-Sandbox` + `New-ChangeFixture`); no real machine state is touched - live-sandboxed by construction, nothing code-review-only.

## Suggestions (prioritized; tag each so the team knows who acts)
1. [dev] Widen the static no-write guard in `T84.1 S84 AC3` (test-kit.ps1:29339-29344): it misses `Export-Csv` / `Export-Clixml` / `Set-ItemProperty` commands and the .NET members `Create`, `CreateText`, `OpenWrite`, `AppendText` and `New-Object System.IO.StreamWriter`. Today's script uses none, so this only hardens the guard against a later edit.
2. [dev] Add a refusal case for a bare `dad change-view` (empty name): change-view.ps1:16 handles it, but no case pins the one-line exit-1 output.
3. [design] When a later story may change change-lib.ps1, move the `now:/proposed:` printer into one shared function used by both change-view.ps1:37-49 and change-apply.ps1:401-407, so the owner sees the same block shape from both verbs (they already differ for REMOVED and for ADDED).
4. [mechanical] Initialise `$proj = $null` beside `$proposal = $null` at change-view.ps1:22 so its use at :36 does not rely on the early exit for safety.
