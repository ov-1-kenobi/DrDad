# Story S80 - Phase 3 is measured: R37's marker test run against OpenCode, recorded with a verdict, handed to the owner as a /change : report card

**Current grade: A**  (as of 2026-12-23, iteration 1)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-12-23        | A     | initial implementation (T80.1 - T80.9); no cap (grade cap: none); two small checker nits |

## Assessment (this iteration)

Evidence (close-unit, 2026-12-23): tests exit 0, 44 ran; closes blocked for failing tests: 0; build-failure blocks: 0; open findings naming S80: 0; grade cap: none

Task commits (from `grades/S80_EVIDENCE.md` `## Task commits`): babb207 (T80.1 fixture), bf0efc3 (T80.2 owner capture), b8b8473 (T80.3 parser + fixtures), 8d0b158 (T80.4 verdict), efa7162 (T80.5 record), bf9e4ca (T80.6 procedure), acf43dc (T80.7 live run, run-marker.cmd, same-run refusal), c2d2f32 (T80.8 proposal); T80.9 was committed by the close itself. No commit in the list touches `global\`, `install.ps1`, `uninstall.ps1`, the guards, hooks, `models.json`, `harness-versions.ps1` or `dad-doctor.ps1`.

- Correctness: the fixture, the checker, the procedure, the record and the hand-off all do what `docs/STORIES.md:2272` to `docs/STORIES.md:2276` describe. The plugin logs `execute.before` (`harness-tests/opencode-marker/project/.opencode/plugins/marker-log.js:65`), `evaluate` with `deny` (`harness-tests/opencode-marker/project/.opencode/plugins/marker-log.js:75`), every event (`harness-tests/opencode-marker/project/.opencode/plugins/marker-log.js:88`), the runtime and a `powershell.exe` start. The verdict logic is in `harness-tests/opencode-marker/check-marker.ps1:237` to `:283`. It puts the marker in a refusing hook of the CHILD session, and it requires the designated call to read refused in the log (`harness-tests/opencode-marker/check-marker.ps1:182`: refused_by, no evaluate/after, `session.tool.failed` with executed=false) before it will admit. This is stricter than the AC wording and it is correct.
- Acceptance: covered.
  - AC1: `T80.3 S80 AC1 (child hook|lifecycle only|absent)` and `T80.4 S80 AC1 (admitted)` (`test-kit.ps1:15744`). These include a not-refused variant and a decoy-child variant.
  - AC2: `T80.4 S80 AC2 (limits)` (`test-kit.ps1:15778`, one variant per missing point plus all four in a fixed order) and `T80.4 S80 AC2 (NOT-RUN)` (`test-kit.ps1:15801`).
  - AC3: `T80.5 S80 AC3 (bytes)` and `T80.5 S80 AC3 (secrets)`. The writer uses UTF8 without a BOM and LF (`harness-tests/opencode-marker/check-marker.ps1:405`, `:370`), and it scrubs host, user and profile values (`harness-tests/opencode-marker/check-marker.ps1:285`).
  - AC4: the record `docs/measurements/opencode-20261223.md:3` carries `Verdict: ADMITTED-WITH-LIMITS no working directory in the payload` and names the machine, v2.6.7, model, provider and marker. Every point is answered. `Command folder read: NOT-RUN` (`docs/measurements/opencode-20261223.md:14`) is honest, because the fixture holds no command. The procedure file sits beside it, and `T80.7 S80 AC4 (same run)` (`test-kit.ps1:16004`) pins the stale-log refusal (`harness-tests/opencode-marker/check-marker.ps1:385`).
  - AC5: `docs/changes/opencode-harness-contract/proposal.md:7` cites the record. The change-impact block is present and the Status is PROPOSED, so it is not applied.
  - AC6: `T80.9 S80 AC6 (unchanged)` (`test-kit.ps1:16069`) checks the real history and also a seeded fixture repo.
- Design: no scope creep. The turn-end point reads `NOT-RUN` and is not counted as a limit (`docs/measurements/opencode-20261223.md:25`). That follows the owner-confirmed default (`docs/TASKS.md:2032`), and the proposal states it as unmeasured boundary item 1 (`docs/changes/opencode-harness-contract/proposal.md:83`). So the `dad-guard.ps1` wiring is correctly NOT licensed by C15. Nothing edits `docs/DESIGN.md`.
- Quality: the parsing sits in pure functions, and the script body is skipped when the file is dot-sourced (`harness-tests/opencode-marker/check-marker.ps1:373`). Every error path gives one line and exit 2. An existing record is never overwritten without `-Force` (`harness-tests/opencode-marker/check-marker.ps1:389`). Two nits are listed below.
- Hygiene: the checker sits under `harness-tests\`, which is outside the inventory cases' reach. The CHANGELOG paragraph is present with measured numbers (`CHANGELOG.md:19`; it says 16 `T80.` cases, and a grep finds 16 Test-Case lines in `test-kit.ps1:15588` to `test-kit.ps1:16069`). RECIPES was updated in acf43dc.
- Verification mode:
  - AC4 (live OpenCode run, owner's machine, scratch `XDG_CONFIG_HOME`): this was an owner-run, live-sandboxed act (scratch `D:\scratch\oc-marker3\config\opencode`, `docs/measurements/opencode-20261223.md:13`). Which config folder was read is INDIRECT evidence, the model's own reasoning text, as the proposal says. No agent ran it.
  - AC1-AC3 and AC6: fixture-only suite cases. Nothing touches real machine state.
  - I did not see the suite run. I rely on the close evidence line above.

## Suggestions (prioritized; tag each so the team knows who acts)
1. [dev] `harness-tests/opencode-marker/check-marker.ps1:159` and `harness-tests/opencode-marker/check-marker.ps1:200` guard with `$refuseText.Length -gt 5`. That is always true, because `$refuseText` is `$Marker + '-REFUSE'` (7+ chars). With an empty marker through the dot-sourced API, any `-REFUSE` text then marks a call as designated. The script entry refuses an empty `-Marker` (`harness-tests/opencode-marker/check-marker.ps1:381`), so the guard should be `$Marker.Length -gt 0`. A Test-Case for it would be needed, shown failing against the old guard.
2. [dev] `harness-tests/opencode-marker/run-marker.cmd:61` never passes `-ConfigDirRead`, `-CommandDirRead` or `-AgentDirRead`. A record written by the one-go script therefore reads `NOT-RUN` for those three, and the owner must re-run the checker with `-Force` to fill them. Either accept them as optional arguments, or print a closing line that gives the exact re-run command.
3. [human] The suite fixtures pin the 2026-12-22 capture (marker `MK-20261222-B1`). The raw log of the 2026-12-23 run that the record and C15 cite is not in the repo. Decide whether to keep that log under `harness-tests/opencode-marker/fixtures/` as the evidence of record, or whether the 12-22 pin (same version, same verdict) is enough.
4. [mechanical] `harness-tests/opencode-marker/check-marker.ps1:314` classifies any tool name with an underscore as an MCP tool (`^[^_]+_.+`). A comment saying that this matches the `<server>_<tool>` shape seen on v2.6.7 only would keep the record field from being over-trusted later.
