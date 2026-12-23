# Story S79 - Local on Basalt (`install.ps1 -LocalBasalt`, `use-model` on the recorded server, Local doctor invariants, teardown) : report card

**Current grade: A-**  (as of 2026-12-18, iteration 1)

## Grade history
| Iter | Date (YYYY-MM-DD) | Grade | Delta (one line: what changed since last) |
|------|-------------------|-------|--------------------------------------------|
| 1    | 2026-12-18        | A-    | initial implementation (T79.1-T79.14); no cap; minus for a stale README paragraph and use-model accepting a not-downloaded Basalt alias |

## Assessment (this iteration)
Evidence (close-unit, 2026-12-18): tests exit 0, 60 ran; closes blocked for failing tests: 0; build-failure blocks: 0; open findings naming S79: 0; grade cap: none

Task commits per `grades/S79_EVIDENCE.md` `## Task commits`: e7e9dce (T79.1), bfdd6c5 (T79.2), 8649c48 (T79.3), 4744e81 (T79.4), fbd3c76 (T79.5), eb4e6a8 (T79.6), 314fee7 (T79.7), 9c87201 (T79.8), 493341a (T79.9), a875c38 (T79.10), ff349ab (T79.11), 0ba8382 (T79.12), b4b311a (T79.14); T79.13 was the closing commit (6360068).

- Correctness: the switch, selection rules, refusal, Basalt env writes, use-model, doctor I2-I5 and teardown all do what the Behavior says.
  - `install.ps1:34-43`: `-LocalBasalt` maps to `-Local -Server Basalt` (not a fourth mode). It refuses `-Cloud`, `-Hybrid` and `-Server Ollama` with exit 1 before anything is written.
  - `install.ps1:69-76`: the readiness check runs before any write. It prints the `Get-BasaltRefusalLine` line and exits 1, with no fallback to Ollama.
  - Config comes first: `install.ps1:280-282` writes the generated config, and `install.ps1:376` writes settings.json after it.
  - `install.ps1:349-357`: the Local + Basalt env writes. The base URL and both model values are the served name `qwen4`. The dummy token stays the template's. `DRDAD_BASALT_PACK` is written only with `-BasaltPack`.
  - `install.ps1:358-373`: the recorded server is kept on a Cloud or no-server install. `-Server Ollama` drops `DRDAD_LOCAL_SERVER` and removes the generated config, per the owner's recorded answer.
  - `install.ps1:567`: prints the mode line.
- Acceptance: AC1-AC9 and AC12 are covered by code and named cases. AC10, AC11 and AC13 are [human] ACs with dated records. AC10 has a gap (see Suggestion 3).
  - AC1: `T79.2 S79 AC1 (install)` (test-kit.ps1:12609) and `T79.2 S79 AC1 (same)` (:12636).
  - AC2/AC4: the three `T79.1` cases (:12549, :12567, :12582).
  - AC3: four `T79.3` cases (:12736-:12799).
  - AC5: `T79.2 S79 AC5 (idempotent)` (:12655) and `(crash rule)` (:12671).
  - AC6: seven `T79.4` cases (:12860-:12968) and two `T79.5` listing cases (:12998, :13015).
  - AC7: five `T79.6` cases (:15246-:15311).
  - AC8: three `T79.7` cases (:15403-:15440).
  - AC9: `T79.13 S79 AC9 (documents)` (:15495). The CHANGELOG has `### S79 - Local on Basalt` at CHANGELOG.md:9.
  - AC12: `T79.5 S79 AC12 (absent pack)` (:13039). The lineup case is EXTENDED, not duplicated: test-kit.ps1:3252 asserts rebel is no default on any server.
  - AC10 gap: README.md:426 states that the T79.8 record (`docs/measurements/basalt-local-20261217.md`) used a plain `install.ps1`, "so it measures sub-agents on Basalt, not the `-LocalBasalt` wiring". AC10 asks for "a real `-LocalBasalt` install".
- Design: matches C12 and the S78 contracts. There is no scope creep: the kit never starts or downloads Basalt, `rebel` is mapped to no agent, and the one added item, T79.14's vision hint, came in through change c12-long-session-measured.
  - Doctor: `dad-doctor.ps1:122` reads back Local (Basalt) as the recorded server plus a base URL. I2 is checked at :313-319, I3 byte-compares the generated config against `Get-BasaltConfigJson` at :323-330, and I4/I5 give WARN, not FAIL, at :343-352.
  - Uninstall: `uninstall.ps1:100-117` takes back the base URL and model values only when they EQUAL Basalt's own values. `uninstall.ps1:169-172` removes only the generated config files, never the Basalt folder.
- Quality: readable and commented with C12/T-ids, and it follows the idioms that install and use-model already have.
  - `use-model.ps1:16-17` uses `CmdletBinding` to reject `-Server`, which is neat. It also means use-model now rejects any unknown switch, which looks intended.
  - Duplication: the start command is built in both `use-model.ps1:95` and `dad-doctor.ps1` around :335.
  - Duplication: the basalt entry lookup is repeated in `use-model.ps1:40` and `:80`.
  - Logic gap (Suggestion 2): `use-model.ps1:82-89` accepts any Basalt `models` alias, including one whose pack is absent (`[not downloaded]`, so left out of the generated config). `use-model rebel` without the Shockem pack writes `qwen4-rebel`, which the running Basalt does not serve.
  - Test strength: the mode-line assertion at test-kit.ps1:12631 compares against the helper `Get-T792ModeLine`. Whether that helper holds C12's literal or rebuilds the format was not checked.
- Hygiene: install-mode.ps1, models.json (rebel entry at models.json:39-43), CHANGELOG and the three docs moved with the code. It is ASCII as far as I read.
  - Stale README text, Basalt section header paragraph: README.md:429 says "(the Hybrid half is built, the Local half is not yet)", and README.md:435 says "only the Hybrid half exists in this release". S79 shipped the Local half, so both now contradict README.md:426.
  - Missing blank line: there is none between README.md:428 and :429, so the two paragraphs render as one.
- Verification mode (these ACs touch real machine state: `%USERPROFILE%\.claude\settings.json`, the generated Basalt config, a Basalt folder):
  - AC1-AC5, AC7, AC8: Behaviorally verified 2026-12-18 by the close-unit Story test (60 cases, exit 0), via a sandbox `USERPROFILE` (`New-Sandbox` / `Invoke-SandboxInstall`, test-kit.ps1:12610-12613) and a stub Basalt folder. The real profile is not touched. I did not run them; this relies on the evidence line.
  - AC6: Behaviorally verified 2026-12-18 the same way. It uses a stub `HttpListener` `/health` on a free port through a scratch manifest, never port 8080 (TASKS T79.4 fixture note).
  - AC8: the stub folder, `.venv` and pack are hash-compared after a sandbox `uninstall.ps1 -ClaudeDir <sandbox>` (test-kit.ps1:15427). The real Basalt folder is not touched.
  - AC10, AC11, AC13: owner-run on the real machine. The records are `docs/measurements/basalt-local-20261217.md`, `basalt-local-fishtank-20261216.md` and `basalt-rebel-20261214.md`. I read none of these records in full, so this is code-review/record-citation only.

## Suggestions (prioritized; tag each so the team knows who acts)
1. [mechanical] README.md:429 and README.md:435: drop "(the Hybrid half is built, the Local half is not yet)" and "only the Hybrid half exists in this release", which S79 made false. Also add the missing blank line between README.md:428 and :429.
2. [dev] `use-model.ps1:82-89`: on Basalt, refuse, or at least WARN about, an alias whose pack is absent. `Get-BasaltEntryPacks` (already used at :48) gives `Exists`. Otherwise `use-model rebel` without the pack writes `qwen4-rebel`, which the generated config does not serve, and the next session fails. Add a T79-style case seeded against the current behaviour.
3. [human] AC10 asked for "a real `-LocalBasalt` install". README.md:426 says the confirmed T79.8 record used a plain `install.ps1`, so the `-LocalBasalt` wiring itself has not been run live on the owner's machine. Decide whether to accept that, or to do one real `-LocalBasalt` install plus a sub-agent unit and record it.
4. [mechanical] Factor the Basalt start-command string, now built in both `use-model.ps1:95` and `dad-doctor.ps1` (around :335), into one `install-mode.ps1` helper. This is a behaviour-preserving dedupe; the T79.4 "not answering" case and the T79.6 I4 case pin the output.
