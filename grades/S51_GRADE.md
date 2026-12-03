# Story S51 - the model guidance is current: three cloud tiers on the newest Claude models, and Qwen3.8 27B behind `coder` : report card

**Current grade: A-**  (as of 2026-12-03, iteration 1)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-12-03        | A-    | initial grade: T51.1-T51.3 closed; no cap (evidence: 0 blocks, 0 findings); minus for stale "open/waits" bookkeeping after T51.3 |

## Assessment (this iteration)
Evidence (close-unit, 2026-12-03): tests exit 0, 576 ran; closes blocked for failing tests: 0; build-failure blocks: 0; open findings naming S51: 0; grade cap: none

- Correctness: matches the Behavior. `models.json:50,60,70,80,90,100` map dev/gemma -> `claude-sonnet-5-5`, coder/oss/quality -> `claude-opus-5-5`, fast -> `claude-haiku-5-5`; `models.json:23` cloudSmallFast `claude-haiku-5-5`; `dev` keeps `default: true` (`models.json:54`). `coder` is `qwen3.8-27b-cc` from `qwen3.8:27b`, 18 GB, autoPull false (`models.json:57-64`). The old model is in `retired` with from/retiredOn/why (`models.json:107-115`). No Fable id anywhere in the manifest.
- Acceptance:
  - AC1: covered. `install.ps1:261-280` takes the cloud ids from the manifest; the two literals that remain (`install.ps1:266`, `:280`) are the current ids, and the tier line is built from the manifest (`install.ps1:269-275`). Held by `S51 AC1: the manifest maps the aliases to the current Claude models, and a Cloud install writes them` (`test-kit.ps1:2741`), which also fails on any install.ps1 literal the manifest does not name (`test-kit.ps1:2760-2763`).
  - AC2: covered. `S51 AC2: no kit file names a superseded model id ...` (`test-kit.ps1:2786`) self-checks its regex against old and current ids (`:2793-2798`) and asserts at least 50 files scanned (`:2839`). My grep for old ids over install/uninstall/doctor/sync/use-model/README/CHEATSHEET/SUBAGENTS/GUIDE found only current ids.
  - AC3: covered. `uninstall.ps1:33-38` `Get-FullRemovalModelNames` unions models + retired and is the single feeder of the -Full removal (`uninstall.ps1:131`); `sync-models.ps1:44-49` never targets a retired name and refuses `-Only <retired>`; `sync-models.ps1:132-136` and `dad-doctor.ps1:212-219` report a still-installed retired model as a NOTE with `ollama rm`. Held by `S51 AC3` (`test-kit.ps1:2844-2949`).
  - AC4: covered. `README.md:306`, `docs/GUIDE.md:321`, `CHEATSHEET.md:164,174,197` name `quality` as the Local /build recommendation; `CHEATSHEET.md:10` maps the tiers. Held by `S51 AC4: the documents describe the model lineup the manifest has` (`test-kit.ps1:3042`) with seeded helper checks (`test-kit.ps1:3067-3077`).
  - AC5 (human): measured 2026-12-03 and recorded in `docs/TASKS.md:1363` (Claude Code 2.1.321, Ollama 0.40.19, well-formed tool calls, numCtx 65536, slow on 16 GB); the "not yet measured" text was replaced (`models.json:61`, `CHEATSHEET.md:176,199`, `docs/GUIDE.md:479`) and `S51 AC3` pins the new wording (`test-kit.ps1:2862`). Caveat: it ran on a per-process recipe (`--setting-sources project,local`) under which `/proto` was "Unknown command"; the real `install -Local` route is recorded as unmeasured (Open questions, `docs/TASKS.md:2062`).
- Design: data shapes follow the manifest-as-single-source convention (CLAUDE.md "Models live in models.json"); the `retired` array plus `_retiredComment` is a clean, append-only extension. No scope creep seen.
- Quality: readable, commented code; the testable seam (`Get-FullRemovalModelNames` lifted by AST in `test-kit.ps1:2869-2873`) avoids running a teardown. Small issue: `CHEATSHEET.md:36` still lists `/build`'s model as `**coder**/**quality**`, putting the slow, partly offloading coder first beside the stated Local recommendation.
- Hygiene: bookkeeping lags the T51.3 close: Story S51 Dev notes (`docs/STORIES.md:1635`) still say "Open: AC5 only (T51.3, waits for the human)", and the T51.3 heading (`docs/TASKS.md:1362`) still carries `[WAITS-FOR-HUMAN]`. (Unticked AC5 box not raised, per CLAUDE.md.)
- Verification mode (machine-state ACs):
  - AC1: Behaviorally verified 2026-12-03 by the suite: a real `install.ps1 -Cloud` through `Invoke-SandboxInstall` with a real-machine snapshot compared before and after (`test-kit.ps1:2766-2774`) (sandboxed; real machine confirmed untouched).
  - AC3 (use-model, sync-models, dad-doctor): Behaviorally verified via USERPROFILE redirected to a %TEMP% sandbox and a fake `ollama.cmd` on a narrowed PATH, refusing to launch if `ollama` resolves elsewhere (`test-kit.ps1:2884-2913`) (sandboxed).
  - AC3 (uninstall -Full): Code-review/function-level only, not live-run. The case calls `Get-FullRemovalModelNames` and does not run `uninstall.ps1 -Full`, because its `ollama rm` and OLLAMA_* unsets are not scoped by `-ClaudeDir` (`test-kit.ps1:2848-2849`). Acceptable, because the case also asserts the function feeds the only `ollama rm` (`test-kit.ps1:2878-2879`).
  - AC5: live on the owner's real machine (by design, a human measurement); see the caveat above.
  - I did not run the suite myself (no shell); the pass is from the close evidence line above.

## Suggestions (prioritized; tag each so the team knows who acts)
1. [dev] Bring the bookkeeping in line with the T51.3 close: in `docs/STORIES.md:1635`, replace "Open: AC5 only (T51.3, waits for the human)" with a pointer to the 2026-12-03 result (`docs/TASKS.md:1363`), and drop `[WAITS-FOR-HUMAN]` from the T51.3 heading at `docs/TASKS.md:1362` (and the marker at `docs/TASKS.md:384` if the sequencing line is meant to stay current).
2. [human] AC5 was measured on a per-process recipe that drops user-level commands (`/proto` was "Unknown command") and leaves Bash unavailable in auto mode. Decide whether that counts as meeting AC5's "completes one `/proto` step", or whether the real `install -Local` / `dad use-model coder` route needs its own measurement (already queued in Open questions, `docs/TASKS.md:2062`).
3. [dev] `CHEATSHEET.md:36`: the `/build` row's model column `**coder**/**quality**` puts coder first, although the documents call `quality` the Local /build recommendation and coder is now measured as slow on 16 GB. Reorder it to `**quality**/coder` or say which mode each applies to. The AC4 claim detector does not catch this because the cell makes no "recommend"/"default" claim.
