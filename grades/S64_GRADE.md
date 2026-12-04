# Story S64 - A `[feel]` unit is tagged, built, reviewed over time and handed to the owner : report card

**Current grade: B**  (as of 2026-12-03, iteration 1)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-12-03        | B     | initial implementation; capped at B: 1 open finding names S64 (T64.1-T64.3 exempt via grades/feel-exempt.txt); 0 closes blocked for failing tests |

## Assessment (this iteration)
Evidence (close-unit, 2026-12-03): tests exit 0, 38 ran; closes blocked for failing tests: 0; build-failure blocks: 0; open findings naming S64: 1; grade cap: B

The cap comes from the open `[feel]` finding: T64.1, T64.2 and T64.3 are listed in the owner's `grades/feel-exempt.txt` ("kit task that builds or documents the feel gate"). The exemption is the owner's call and looks right, because these tasks only edit prompts and have nothing to look at. Under the rule it still caps the grade at B. The code reads at A- quality.

- Correctness: the prose does what the Goal asks. The `[feel]` route in `global/commands/build.md` runs in the order C9 pins: ui-agent (`global/commands/build.md:82`), then ux-agent on the motion-check frames (`:99`), then qa-agent with `dad motion-check` (`:141`), then playtest-agent in ANY project kind (`:151-152`), then the sign-off relay and STOP (`:174-175`).
- Acceptance, AC by AC (all covered):
  - AC1: `global/agents/taskmap-agent.md:57-65` and `global/commands/taskmap.md:37-41` (the five words, the experiential-Goal rule, the heading example, open tasks only, the report by id).
  - AC2: `global/commands/build.md:82,99,141,151,174-175`.
  - AC3: `global/commands/build.md:100-109` (the five codes, P1 beside 1, "run again" beside 2, UNVERIFIED beside 3/4, "never a pass" at `:106`, no exit code closes or waives the gate at `:107`, /build self-tags at `:109`).
  - AC4: `global/commands/build.md:222` (End of scope) and `:176` (standing answer).
  - AC5: `global/agents/ux-agent.md:62-72`.
  - AC6: `global/agents/playtest-agent.md:3` (description now names both uses) and `:37-40`.
  - AC7: `global/agents/dev-agent.md:125-127`, `global/agents/ui-agent.md:69-71`, `global/agents/qa-agent.md:111-116`.
  - AC8: `global/agents/dev-agent.md:130-131`, `global/agents/qa-agent.md:119-120`, `global/agents/ui-agent.md:74-75`, `global/agents/hygiene-agent.md:55-56`, `global/agents/taskmap-agent.md:64-65`, `global/commands/build.md:223-224`.
  - AC9: test `S64 AC9 [e2e]` at `test-kit.ps1:21798-21854`. It tags T13.1 exactly as build.md says to, asserts the FEEL GATE refusal and no state change (`:21827-21829`), asserts the `-HumanGates` listing (`:21832`), and compares the refusal's sign-off line with build.md's flag by flag (`:21834-21838`). It also runs four in-case seeds (`:21840-21847`) and checks that the untagged T13.2 still closes (`:21849-21852`).
  - AC10: `S64 AC10 (frontmatter)` at `test-kit.ps1:21746` and `S64 AC10 (roll-up)` at `test-kit.ps1:21856`.
- Design: matches C8/C9. No pinned contract is changed: the scripts are untouched and only the prompts point at them. No scope creep. `-Playtested` and the experience playtest are kept (`global/commands/build.md:142-150`, `:169-173`), as C9 invariant v requires.
- Quality: edits are small and placed in the step they belong to, as the Dev notes ask. The anchor helper `Get-FeelPromptProblems` (`test-kit.ps1:21399`) is shared by the cases rather than copied. One readability issue: the new `[feel]` paragraph of step 2b (`global/commands/build.md:99-109`) now sits directly above the "If it reports a file got MANGLED" bullets (`:110`). Those bullets refer to the builder agent, but after the insert "it" reads as ux-agent or the motion-check tool.
- Hygiene: three issues.
  - `CHANGELOG.md` covers S64 twice under `## 0.64.1 - in progress`: a T64.2 paragraph (`CHANGELOG.md:7-8`) and the story paragraph (`CHANGELOG.md:27-30`), which repeats almost all of it.
  - The story paragraph says the model-follows-prompts check "is seen in the owner's run (S65)" (`CHANGELOG.md:29`). The 2026-12-02 rescope moved that run to S67 (`docs/STORIES.md:1969`, `:1998`).
  - The evidence file's `## Task commits` says "T64.4: no commit found", but HEAD is `5500dc7 T64.4: routing meets the feel gate end to end`. The evidence appears to be written before the closing task's own commit exists.
- Verification mode: none of the ACs touches real machine state. AC1-AC8 and AC10 are anchor checks on files in the repo. AC9 runs `dad close-unit` and `dad doc-stats` inside `New-Sandbox` / `New-FeelGateFixture` (`test-kit.ps1:21800-21802`): live-sandboxed, and the sandbox is removed in `finally`. Re-running `install.cmd` after the `global\` edits is left to the owner (`CHANGELOG.md:30`) and was not verified here. Whether a real `/build` run stops and hands over the line is outside the suite by design (Dev notes) and belongs to S67's owner run. I did not run the suite myself and rely on the evidence line above.

## Suggestions (prioritized; tag each so the team knows who acts)
1. [mechanical] `CHANGELOG.md:29`: change "seen in the owner's run (S65)" to "(S67)" to match the 2026-12-02 rescope (`docs/STORIES.md:1969`). The story's Dev notes at `docs/STORIES.md:1994` have the same stale S65 pointer, but STORIES prose is the scribe's to change.
2. [mechanical] `CHANGELOG.md:7-8`: fold the per-task T64.2 paragraph into the S64 story paragraph at `CHANGELOG.md:27-30` (or delete it), so 0.64.1 describes S64 once.
3. [dev] `global/commands/build.md:109-110`: put a short lead-in before the MANGLED / SHRANK / "needs contract" bullets, for example "If the builder (dev-agent or ui-agent) reports...". After the `[feel]` insert, "it" there is ambiguous. Prose only; no anchor case depends on that line.
4. [dev] Fix the evidence generator (T46.31's `## Task commits` in close-unit) so the task whose close rolls the story up is listed with its commit. Today the last task of every story shows "no commit found" (here T64.4 vs `5500dc7`). Add a Test-Case and show it failing first.
5. [human] Keep or drop the T64.1-T64.3 exemptions in `grades/feel-exempt.txt`. They are what caps this story at B, and they look justified (prompt-only tasks). The file is the owner's; no agent may touch it.
