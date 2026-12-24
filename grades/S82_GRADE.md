# Story S82 - Phase 4: OpenCode parity is GENERATED (commands, agents, MCP entry, gates, stated boundary) : report card

**Current grade: A**  (as of 2026-12-24, iteration 1)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-12-24        | A     | initial grade of the whole story (T82.1-T82.10); no cap (evidence: 0 blocks, 0 open findings) |

## Assessment (this iteration)
Evidence (close-unit, 2026-12-24): tests exit 0, 66 ran; closes blocked for failing tests: 0; build-failure blocks: 0; open findings naming S82: 0; grade cap: none

- Correctness: matches R69 (a)-(f) on C15's measured facts. Details below.
  - Generator: `opencode-gen.ps1:24-34` holds the one C15 (n) tool table, and `opencode-gen.ps1:46-51` throws on an unmapped tool instead of guessing.
  - Body text: `opencode-gen.ps1:65-105` rewrites only tool-name contexts. The Task-tool sentence becomes `subagent` and `subagent_type` becomes `agent` (C15 (d)). `opencode-gen.ps1:108-110` adds the launch-form line.
  - Files: `opencode-gen.ps1:222-245` converts everything before it writes anything, so a failed run leaves no half-written set. The generated note is at `opencode-gen.ps1:154-156`, and the agent frontmatter (deny-all then one allow per tool, no `name:`) at `opencode-gen.ps1:190-203`.
  - Plugin: `opencode/dad-gates.js:61-71` throws on "block" (C15 (f)). `opencode/dad-gates.js:73-101` prompts the session on "continue" (C15 (k)), with no gate rule in the JS.
  - Shim: `dad-guard-opencode.ps1:154-181` and `dad-guard-opencode.ps1:183-235` hold every decision: primary vs child, child still open, asked once.
  - Install is opt-in at `install.ps1:568-645`. Uninstall decides ownership by content at `uninstall.ps1:212-270`, with a sandbox guard at `uninstall.ps1:271-276`.
- Acceptance, per AC:
  - AC1: `test-kit.ps1:16419-16540` and the T82.3 names case at `test-kit.ps1:16543-16599`.
  - AC2: `T82.3 S82 AC2 (launch form)` at `test-kit.ps1:16601-16626`. It checks that agent-name counts are equal and that no Task-tool wording is left.
  - AC3: the T82.4 cases from `test-kit.ps1:16658` on, with the entry shape asserted at `test-kit.ps1:16641-16655`. The `{env:DAD_HOME}` form comes from measurement round 3.
  - AC4: `test-kit.ps1:16883-17075`. This includes `T82.5 S82 AC4 (seeded adapter)` at `test-kit.ps1:16929` as the in-suite seeded failure.
  - AC5: `T82.8 S82 AC5 (boundary)` at `test-kit.ps1:17797`, against the README row at `README.md:280` and C15 at `docs/DESIGN.md:3888`.
  - AC6: `test-kit.ps1:17613-17723` and `test-kit.ps1:17936`.
  - AC7: `T82.6 S82 AC7 (byte-identical)` at `test-kit.ps1:17411-17441` hashes the install from a `git archive` of the pre-S82 commit. It skips (never passes) when that commit is missing.
  - Gap: AC5's "the contract's out-of-scope entry" is read as C15's own (g)/(i)/(k) text, because `docs/DESIGN.md:4141` `## Out of scope` holds no OpenCode bullet (a default taken in T82.8, step 3).
- Design: no fork. `dad-guard.ps1`, `dad-loopguard.ps1`, `close-unit.ps1` and `doc-stats.ps1` are untouched per the T82.5 Touches line. `harnesses.json` was rightly not built (C15 (j)). Unmeasured items (deny-only refusal, nesting, `argument-hint`) are left out, not guessed.
- Two divergences from the task text, both documented and both right:
  - The shim is not copied (`install.ps1:626-628`), because a copy would fail open and silence the gates.
  - The MCP command form is `{env:DAD_HOME}`, measured in round 3 (T82.4 Result).
- Quality: readable, and the code cites C15 sub-items inline.
  - install and uninstall share one ownership rule, kept parallel by hand (`install.ps1:590-600` vs `uninstall.ps1:223-236`). They are copies, not one function.
  - The shim fails open at `dad-guard-opencode.ps1:251-253`. That is consistent with the guards, but it is the failure mode that silenced every gate in T82.10 run 1 (BOM; fixed at `dad-guard-opencode.ps1:245-246`, pinned by `T82.10 S82 (byte-order mark, into the shim)` at `test-kit.ps1:17182`).
- Hygiene: `opencode-gen.cmd` exists, and the plugin keeps the dev-path placeholder (`opencode/dad-gates.js:17`), which `install.ps1:631-635` rewrites and checks. README, GUIDE, CHEATSHEET and CHANGELOG were updated in T82.9.
- Traceability (a gap I could not resolve): in the `## Task commits` list of `grades/S82_EVIDENCE.md`, the T82.4, T82.5 and T82.6 close commits (149377d, 44676f0, 95196f7) show no source files. Their code and cases (new-project/upgrade-project, `dad-guard-opencode.ps1`, `opencode/dad-gates.js`, the install block, about 750 test lines) exist in the tree, so they landed in other commits. I have no shell to confirm which.
- Verification mode (ACs touching real machine state):
  - AC6 (uninstall) and AC7 (install): Behaviorally verified at the close, on a sandbox profile with `XDG_CONFIG_HOME` / `-OpenCodeDir` redirected. `test-kit.ps1:17478` asserts that the real OpenCode folder is unchanged (live-sandboxed).
  - T82.10 e2e: owner-run under real OpenCode v2.6.7 with a scratch `XDG_CONFIG_HOME` (record `docs/measurements/opencode-e2e-20261224.md`, per the T82.10 Result).
  - A real uninstall without `-ClaudeDir` (it writes the user PATH and `DAD_HOME`): code-review-only, deliberately not run (T82.7 Result).

## Suggestions (prioritized; tag each so the team knows who acts)
1. [human] The fourth measurement round (the typed `/tidy` expanded, the named agent launched, T82.10) is not in the contract. C15 (i) 5 at `docs/DESIGN.md:3888` still lists it as unmeasured. Decide whether to file the `/change` that records it, as T82.10 recommends.
2. [human] Settle the AC5 / R69 (e) wording. Either accept C15's (g)/(i)/(k) text as "the out-of-scope entry", or add an OpenCode bullet to `docs/DESIGN.md:4141` through a change.
3. [human] Commit traceability: the T82.4-T82.6 close commits carry no source files (see Assessment). Confirm the code commits are the intended ones, and consider having close-unit warn when a task close commits no file from its Touches list.
4. [dev] State files under `%TEMP%\dad-opencode` are never cleaned (T82.5 Result). Add an age sweep in `dad-guard-opencode.ps1` (near `Get-StatePath`, `dad-guard-opencode.ps1:99`), reusing the 24-hour staleness rule already applied to child state.
5. [dev] Factor the duplicated ownership rule (`install.ps1:590-600`, `uninstall.ps1:223-236`) into one dot-sourced helper, so the two cannot drift. Today only `T82.7 S82 R69 (same rule both ways)` (`test-kit.ps1:17723`) keeps them aligned.
6. [dev] `opencode/dad-gates.js:24` starts a cold `powershell.exe` with `spawnSync` on every tool call, which blocks for up to 120 s (`WAIT_MS`). Measure the per-call latency in a future round and state it in the README boundary, or lower the timeout.
