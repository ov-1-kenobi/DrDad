# Story S87 - use-model <alias> on Basalt refuses an alias whose pack file is missing : report card

**Current grade: A-**  (as of 2026-12-18, iteration 1)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-12-18        | A-    | initial implementation (T87.1 code + 3 cases, T87.2 CHANGELOG); no cap; minus for an unfilled Story-test number in CHANGELOG and an untested DRDAD_BASALT_PACK path |

## Assessment (this iteration)
Evidence (close-unit, 2026-12-18): tests exit 0, 31 ran; closes blocked for failing tests: 0; build-failure blocks: 0; open findings naming S87: 0; grade cap: none

Task commits (from grades/S87_EVIDENCE.md): 0d8704b T87.1 touched `use-model.ps1` (+8) and `test-kit.ps1` (+58) plus docs/STATUS.md, docs/STORIES.md, docs/TASKS.md, grades logs; T87.2 (`CHANGELOG.md`) was committed at this close (9f6239f).

- Correctness: `use-model.ps1:89-95` - after the alias is confirmed served (`:83-88`), it looks the entry up in `Get-BasaltEntryPacks` (`install-mode.ps1:192-199`) with the same `DRDAD_BASALT_PACK` override the listing uses (`use-model.ps1:90` mirrors `:47`), and on `Exists` false prints ONE red line naming the alias and `PackPath` and `exit 1` BEFORE the write at `:97-99`. Follows the Dev note exactly (no separate Test-Path; `Exists` is the only check). Present-pack aliases fall through to the unchanged write / health check (`:96-118`).
- Acceptance:
  - AC1 covered: `T87.1 S87 AC1 [e2e] (absent pack refused)` (`test-kit.ps1:13072-13093`) checks non-zero exit, alias name, pack-file name, the words `not downloaded`, exactly one line, and SHA1 of settings.json unchanged - for TWO aliases (`second` and `rebel`). The FAILING-first rule is recorded in `CHANGELOG.md:15` (exit 0 + wrote `qwen4-second` against shipped code; re-failed in qa against a seeded Exists-skip).
  - AC2 covered: `T87.1 S87 AC2 (present pack as today)` (`test-kit.ps1:13095-13113`) - `quality` writes `qwen4` with a healthy stub, then creating `models\absent-rebel.basalt` lets `second` write `qwen4-second`. The T79 cases are in the filtered run (35 of 929, 0 failed per `CHANGELOG.md:15`).
  - AC3 covered: `T87.1 S87 AC3 (listing unchanged)` (`test-kit.ps1:13115-13127`) asserts the exact `  second -> qwen4-second  Fixture second model [not downloaded]` line; the listing branch `use-model.ps1:37-75` is untouched.
- Design: matches C12's "every model name the kit writes for a Basalt selection is a name the server serves". REFUSE vs WARN is a recorded default, not a pinned contract rule (docs/TASKS.md:2315, docs/STORIES.md:2429) - see [human] suggestion. No scope creep; Ollama path (`:121-146`) untouched; no C# change.
- Quality: small, commented (`:16`, `:89`), consistent with surrounding idiom (red Write-Host + "Nothing was changed." + exit 1, as `:86`). Minor duplication: the `$pk` derivation appears at both `:47` and `:90`. The `$pe` null case (alias in `$bs.models` but absent from the pack list) silently falls through - unreachable today since both enumerate `$bs.models`.
- Hygiene: ASCII, header comment updated (`use-model.ps1:16`), CHANGELOG `### S87` block in the open 0.67.0 section (`CHANGELOG.md:13-15`); but `CHANGELOG.md:15` still says "The Story test's count and time will be stated at the story close" - the close ran 31 cases and the line was not filled in.
- Verification mode: AC1/AC2 touch `settings.json` under `%USERPROFILE%\.claude`. Live-sandboxed: every case runs inside `New-Sandbox` with `Invoke-SandboxInstall` and `Invoke-T794UseModel` pointing at the sandbox home (`$e.H`), and a stub Basalt health endpoint on a free port - no real settings.json or real Basalt touched (code-review of the harness calls at `test-kit.ps1:13073-13079`; I did not run it myself).

## Suggestions (prioritized; tag each so the team knows who acts)
1. [mechanical] `CHANGELOG.md:15`: replace "The Story test's count and time will be stated at the story close" with the close's measured Story test (31 cases, exit 0, per grades/S87_EVIDENCE.md; add the time if the close log has it) - the CLAUDE.md working agreement wants measured numbers in the paragraph.
2. [dev] Add a case for the default alias whose `DRDAD_BASALT_PACK` override points at a missing file: `use-model.ps1:90` passes `$pk` into `Get-BasaltEntryPacks`, which swaps the pack for the default entry (`install-mode.ps1:195`), but no T87.1 case exercises that branch - a regression dropping `$pk` at `:90` would pass all three cases.
3. [human] Confirm REFUSE (the default taken, docs/TASKS.md:2315) or pin it via `/change` to C12, including the refusal wording `use-model: '<alias>' is not downloaded - its pack file is missing: <path>. Nothing was changed.` Optionally decide whether the line should also list the aliases that ARE downloaded, mirroring C12's "error naming the aliases it does serve" (`use-model.ps1:86`).
4. [mechanical] Optional tidy: hoist the duplicated `$pk` derivation (`use-model.ps1:47` and `:90`) to once after `:32`.
