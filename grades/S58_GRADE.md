# Story S58 - A model is pinned per agent from ONE table in models.json : report card

**Current grade: B**  (as of 2026-11-28, iteration 1)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-11-28        | B     | initial implementation; capped at B: 1 story close blocked for failing tests (S52 AC1 caught a literal old placeholder in a T58.3 helper, fixed before the second close) |

## Assessment (this iteration)
Evidence (close-unit, 2026-11-28): tests exit 0, 411 ran; closes blocked for failing tests: 1; build-failure blocks: 0; open findings naming S58: 0; grade cap: B

I did not run anything myself (no shell). For test results I am relying on the close evidence above and on CHANGELOG.md:126-130.

- Correctness: matches C10. install.ps1:43-50 runs `Get-AgentModelPlan` before the sandbox, settings, hooks or agent files are touched, and an error exits 1 in every mode. install.ps1:229-240 pins after the copy loop (install.ps1:226-228) and reads `$mode`, not `$Cloud` (install.ps1:236), as the Dev notes ask. An agent missing from the table, or any agent in Local, goes through `Set-AgentModelLine $txt ""`, which takes out a stale pin, so AC8's Cloud->Local case works by design. `Set-AgentModelLine` (install-mode.ps1:77-92) splits on lines and keeps their endings, removes every frontmatter line that starts with `model:`, puts the new line last in the frontmatter with the ending of the line before it, and does not touch the body. `Get-AgentModelPlan` (install-mode.ps1:54-73) returns an ERROR for an alias with no models entry, which also covers a model id given as an alias, and for a missing or empty `cloud`. A key with no file gives a WARN.
- Acceptance: covered.
  - AC2: models.json:24-44 holds R58's table exactly: 5 quality, 5 oss, 7 dev, and fast for doc-researcher. The case "S58 AC2" (test-kit.ps1:14648-14679) holds the table literally.
  - AC3 and AC4: test-kit.ps1:14681-14720, with seeded drift.
  - AC5-AC7: the shared helper `Assert-S58Install` (test-kit.ps1:14750-14792) checks exactly one `model:` line, that it is directly above the closing `---` and below `tools:`, no BOM, ASCII, and that the file equals the unpinned text once the line is taken out. The ids are read from the manifest.
  - AC8, AC9 and AC10: one case on one profile (test-kit.ps1:14867-14905). It includes the no-switch install read back from the `MODE:` line.
  - AC11 (a)-(e), plus a Local table-error case: test-kit.ps1:14938-15055. `Assert-S58Refused` also proves the install never reached step 6 and that settings.json did not change.
  - AC12: test-kit.ps1:14907-14934.
  - AC13: test-kit.ps1:15093-15125 (Cloud 18, Local 0, a changed pin, a deleted pin, a pin added in Local).
  - AC14: test-kit.ps1:15126-15144 and test-kit.ps1:4003. The documents are at README.md:260, docs/GUIDE.md:410 and CHEATSHEET.md:20.
  - AC1: the owner's real run is recorded at CHANGELOG.md:122-125 (Claude Code 2.1.321, conversation on sonnet, the agent answered on haiku, read from the subagent jsonl).
  - The ACs are still `[ ]` at docs/STORIES.md:1806-1819 even though the header says DONE.
- Design: matches the C10 Format, Invariants and Worked example. No scope creep: use-model and uninstall are unchanged, and that is proven by test-kit.ps1:15126-15149. The doctor check (dad-doctor.ps1:425-451) only reads, and it gives one OK summary line plus one WARN with "re-run install.cmd". Doc drift: docs/DESIGN.md:2675 still says C10 is "Not yet implemented".
- Quality: readable and follows the kit's idioms (Write-NoBom, a no-BOM UTF8Encoding, functions-only dot-source). Minor issues:
  - The odd name `$pid2` (install.ps1:235), chosen to avoid the automatic `$PID`.
  - A dead field `SameKitAgents = $null` (test-kit.ps1:14983).
  - Every pinned agent copy is written twice (install.ps1:227, then install.ps1:238). This is harmless, and idempotence holds on the final bytes.
  - dad-doctor shows only the first table error (dad-doctor.ps1:432).
  - Two cases depend on case order through script variables: AC6 uses `$script:S58CloudIds` (test-kit.ps1:14808) and AC12 uses `$script:S58CloudHashes` (test-kit.ps1:14923). Both fall back to a weaker or rebuilt check when run alone.
- Hygiene: the CHANGELOG paragraph is under 0.63.0 with measured numbers (CHANGELOG.md:104-130). models.json has no BOM (AC2 case). No new files outside the declared Data/interfaces.
- Verification mode:
  - AC5-AC13 (they write an installed Claude Code profile): verified live and sandboxed by the suite through `Invoke-SandboxInstall` and `DAD_INSTALL_SANDBOX` into a sandbox home under %TEMP%. The doctor and use-model runs set the child's USERPROFILE to the sandbox home (test-kit.ps1:15138-15140). I code-reviewed this on 2026-11-28 and did not re-run it: I have no shell, and the passing run is close-unit's, per the Evidence line.
  - AC1 (a real Claude Code session): verified live by the owner on 2026-11-27, per CHANGELOG.md:122-125. The record does not say whether the hand-pinned agent file was a scratch project's copy or the real profile's (the Dev notes at docs/STORIES.md:1820 leave that to the owner).

## Suggestions (prioritized; tag each so the team knows who acts)
1. [human] docs/STORIES.md:1820 leaves an OPEN QUESTION: should a table error end the install with a non-zero exit, and should the table be checked in Local too? The code answers yes to both (install.ps1:43-50), and the case "S58: a table error ends a -Local install too" (test-kit.ps1:15052-15055) holds that answer. Confirm it and record the decision, and flip C10's "Not yet implemented" status at docs/DESIGN.md:2675 (DESIGN is the locked contract, so this is the owner's call). Also state where AC1's pinned file lived (scratch project or real profile).
2. [dev] A malformed models.json makes `ConvertFrom-Json` throw inside `Get-AgentModelPlan` (install-mode.ps1:56). Under `$ErrorActionPreference = "Stop"` the install dies with a raw exception instead of an `ERROR:` line that names models.json. Wrap the parse and return it in `.Errors`. Separately, dad-doctor.ps1:432 should list every table error, not only `[0]`.
3. [dev] Remove the case-order coupling. AC6 (test-kit.ps1:14808) and AC12 (test-kit.ps1:14923) silently skip or rebuild their cross-mode comparison when the earlier case did not run. In the AC12 fallback, the plain `-Cloud` install's exit code is ignored (test-kit.ps1:14929). Assert that exit code, and have AC6 always build its own Cloud baseline.
4. [mechanical] Rename `$pid2` to `$pinId` (install.ps1:235-237). Drop the unused `SameKitAgents = $null` field (test-kit.ps1:14983). Tick the AC boxes at docs/STORIES.md:1806-1819 if the backlog convention ticks them for DONE stories.
5. [dev] (optional) Compute the pinned text before the single `Write-NoBom` at install.ps1:227. Each pinned agent copy would then be written once instead of being rewritten at install.ps1:238.
