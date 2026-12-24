# Changelog

All notable changes to DrDad. Versions follow semver; the requirement ids (R<n>) are in `docs/DESIGN.md`.

## 0.67.0 - 2026-12-24

Opened 2026-12-17 after 0.66.3 was dated, tagged v0.66.3 and pushed; dated and tagged 2026-12-24. Carried forward from 0.66.3: T79.8 (owner sign-off), T79.13, the OpenCode gates (S80, S82), the contract status restamp, the DESIGN `## Versioning` section, the security waiver re-confirmation and the DESIGN compaction.

### S79 - Local on Basalt (C12; T79.1 - T79.14)
`install.ps1 -LocalBasalt -BasaltDir <folder>` is "Local on Basalt" and plain `-Local` stays Ollama; the owner starts Basalt with the printed command (the kit never does). Shipped across T79.1-T79.7: the manifest's Basalt entries, the generated config (an entry whose pack file is absent is left out), the installer's mode line and printed start command, the `dad doctor` Local (Basalt) block, and the uninstall teardown (the owner's Basalt folder and pack untouched). T79.12 added Basalt's `rebel` entry (opt-in, unmapped), T79.14 the `vision:` install line and the `[INFO] basalt vision` doctor line, and T79.13 the README / GUIDE / CHEATSHEET passages ("Local on Basalt", the 65536 context statement, the thinking level UNMEASURED, R34 (b) standing, "the standard and unlocked model") with the case `T79.13 S79 AC9 (documents)`.
Results: T79.8 (confirmed by the owner 2026-12-18, `docs/measurements/basalt-local-20261217.md`) - kit sub-agents carried T3.7 and story S3 to close on Basalt, graded A; sub-agent image reads failed with `API Error: 400` because Basalt ran without `--vision`; the install was a plain `install.ps1`, not `-LocalBasalt`, so it measures sub-agents on Basalt, not the `-LocalBasalt` wiring. T79.10 (`docs/measurements/basalt-local-fishtank-20261216.md`) - a session near the window: five automatic compactions at or after 65536, 22 refusals, the session finished. T79.11 (`docs/measurements/basalt-rebel-20261214.md`) - the owner's pick `rebel-a` loaded and swaps with `qwen4`. Speed on the fixed prompt: Basalt 328-367 t/s against Ollama 68-74 t/s; quality between them was NOT measured. The Story test's count and time will be stated at the story close.

### S87 - use-model refuses a Basalt alias whose pack is missing (C12; T87.1)
On a Basalt record `use-model <alias>` for an entry whose pack file is absent (listed `[not downloaded]`) now exits non-zero with one line naming the alias and the missing pack and writes nothing (`settings.json` is hash-equal), so a session can no longer start on a served name the running Basalt does not serve (`grades/S79_GRADE.md`, Suggestion 2). It uses `Get-BasaltEntryPacks`' `Exists`. A present-pack alias, the no-argument listing and Ollama are unchanged. DEFAULT TAKEN: REFUSE, not warn - the owner confirms it, or a `/change` to C12 pins WARN instead.
Results: T87.1 added 3 cases. The new AC1 case was shown FAILING against the shipped `use-model.ps1` (exit 0, and it wrote `qwen4-second`), and failed again in qa against a seeded Exists-skip (restored afterwards). Filtered run `-Only "S87\b|T87\.|T79\."`: 35 of 929 cases in 1 minute 58 seconds (about 118 s), 35 passed, 0 failed, 0 skipped. No C# change. The story-level close ran the Story test: 31 cases, 0 failed.

### S80 - OpenCode measured by the marker test: admitted with one limit, nothing wired (R68 (a)-(c), R37 (c), (d); T80.1 - T80.9)
The admission test of R37 was run against the real OpenCode binary. `harness-tests\opencode-marker\` holds the fixture (a project with `opencode.json`, a named sub-agent, a logging plugin and a `CLAUDE.md` sentinel; a scratch config folder; `prompt.txt`), `check-marker.ps1`, which reads the plugin's log and the run output and writes the record with a `Verdict:` line (`ADMITTED`, `ADMITTED-WITH-LIMITS <limits>`, `NOT ADMITTED - <reason>`; a point nobody observed reads `NOT-RUN`), and `run-marker.cmd`, which runs the owner's steps in one go. The written procedure is `docs/measurements/opencode-marker.md` (cmd.exe). The suite never starts OpenCode or a model: its cases read a capture pinned under `fixtures\`.
Results: the owner's run of 2026-12-23 (`docs/measurements/opencode-20261223.md`; OpenCode v2.6.7, `ollama/qwen3.8-27b-cc:latest`, plugin runtime Bun 1.4.4) reads `Verdict: ADMITTED-WITH-LIMITS no working directory in the payload` - the marker of a named sub-agent arrived in the `execute.before` and `evaluate` payloads of its own tool call, a throw in `execute.before` refused the designated call before it ran, `powershell.exe` started from the plugin, and the hook payloads carry the session id but no working directory. NOT measured: a hook at turn end (no `session.idle` event appeared), a refusal by `deny` alone, a command folder, config precedence, Basalt under OpenCode. A capture of 2026-12-22 on the same version and model gave the same verdict; the first run that day used a cloud model by mistake (no `-m`) and its run output was lost to a scratch script, so the fixtures are pinned on the second. Two attempts on 2026-12-23 were not results (one `provider.no-route`, one started outside the scratch project); the second showed that the checker paired a stale log with a new run output, and it now refuses a log and a run output that share no session id. The change proposal `opencode-harness-contract` (ADDED C15) pins these facts and the unmeasured boundary; it is drafted, `dad change-impact` exits 0 on it, and the owner applies it. 16 `T80.` cases were added, each shown failing against a seeded defect; the Story test ran 44 cases in about 80 seconds, 0 failed. Also fixed here: the suite case "prose never names a model alias or roster count that is not real", failing since 2026-12-18, now skips `docs\archive\`. Nothing was wired: `global\`, `install.ps1`, `uninstall.ps1`, the guards, the hooks files, `models.json`, `harness-versions.ps1` and `dad-doctor.ps1` are untouched by every S80 commit (the `T80.9` case checks it), and R68 (d), (e) and R69 wait for the contract.

### Measured - OpenCode on Basalt (R68 (c), second half; C15)
The owner repeated the marker test on 2026-12-23 with Basalt v0.7.3 as the model server (`docs/measurements/opencode-basalt-20261223.md`; OpenCode v2.6.7, `basalt/qwen4`, marker `MK-20261223-D1`). Basalt was declared by hand in the scratch project's `opencode.json` as an OpenAI-compatible provider at `http://127.0.0.1:8080/v1`; `opencode models` listed `basalt/qwen4`, and every measured point matched the Ollama run (the sub-agent's marker in `execute.before` and `evaluate`, the throw refusing the designated call, `powershell.exe` started, session id but no working directory in the payloads). The record's verdict reads `ADMITTED-WITH-LIMITS no working directory in the payload, no Ollama route`; the second limit is the checker's name for a provider other than Ollama. The run took about 9 seconds; no speed or quality comparison was made. C15 was added the same day by change `opencode-harness-contract` (applied by the owner; story S82 now cites it); the change `opencode-basalt-route` (MODIFIED C15, applied by the owner the same day) states the Basalt route. The procedure and `docs/RECIPES.md` carry the provider entry. Nothing was wired.

### Measured - OpenCode probe, round 2: what S82 needs before it wires anything (S82 T82.1; C15 (i))
C15 (i) listed what the marker test had not measured. The owner chose to measure it before S82 builds (2026-12-23) and ran `harness-tests\opencode-probe\run-probe.cmd` once: one script that prepares a scratch folder, makes eight headless `opencode run` calls (phases A, B, P, C, D1, C2, E, E2) and hands the capture to `check-probe.ps1`, which writes a record of observations with no verdict. One plugin source logs from three places (the project, the scratch user-level folder, the real user-level folder) and is inert unless `OPENCODE_PROBE_LOG` is set. With `-RealFolder` the script writes three probe files into `%USERPROFILE%\.config\opencode` and removes exactly those again.
Results (`docs/measurements/opencode-probe-20261223.md`; OpenCode v2.6.7, `basalt/qwen4`, pin `ollama/qwen3-14b-cc:latest`, marker `MK-20261223-P1`, plugin runtime Bun 1.4.4; the eight phases took 10 s, 3 min 19 s, 3 min 24 s, 8 s, 3 s, 4 s, 10 s and 35 s): `ctx.location.directory` and `ctx.session.get` give a plugin the project folder; the event `session.execution.succeeded` marks the end of a turn (for a primary with a sub-agent it arrives twice, the first time with the child still open), nothing refuses that end, and one `ctx.session.prompt` sent there made the session go on and answer; the model pin in a sub-agent's frontmatter was honoured; a `permissions:` list of deny-all then allow-one left the sub-agent with exactly one tool offered; agents, commands and plugins load from the scratch user-level folder and from the real one; a user-level plugin's throw refused a call, and none of the project plugin's hooks ran for it (it saw the call as events only); a command run through `ctx.session.command` was admitted with `$ARGUMENTS`, `$1` and `$2` filled, while `/name args` given as the message of `opencode run` was admitted as typed, not expanded. One correction to the first round: `executed: false` also stands on `session.tool.success` events, so it does not show a refusal. NOT measured: a command typed in the interactive interface, more than one prompt at a turn end, a refusal by `deny` alone, config precedence, a system configuration, any other version or operating system.
The capture is pinned, sanitized, under `harness-tests\opencode-probe\fixtures\` (16 files, 1.3 MB; phase E2 is not pinned), and five suite cases `T82.1 S82 (probe: ...)` read it; each was shown failing against a seeded defect in the checker. The suite never starts OpenCode. The change proposal `opencode-probe-facts` (MODIFIED C15) states these facts; the owner applied it the same day (commit 0bc0ad2). Nothing was wired.

### Measured - OpenCode probe, round 3: the form of the `local-tools` command in `opencode.json` (S82 T82.4; C15 (c))
T82.4 writes a project's OpenCode MCP entry into a tracked file, and C15 (c) had measured only an absolute path. The owner chose to measure before the form was fixed (2026-12-23) and ran `harness-tests\opencode-probe\run-mcp-probe.cmd` once: four headless runs in one scratch project, the same `opencode.json` except for the one `command` string, each asking the model to call `local-tools_list_datasheets` once; `check-mcp-probe.ps1` writes the record, observations only.
Results (`docs/measurements/opencode-mcp-forms-20261223.md`; OpenCode v2.6.7, `basalt/qwen4`, marker `MK-20261223-M1`; the four runs took 4 to 6 seconds each): OpenCode started `local-tools` from the absolute path (8 tools offered, the call succeeded) and from `{env:DAD_HOME}\local-tools\...` (9 offered, the call succeeded); it did NOT start it from `${DAD_HOME}\...`, the form a project's `.mcp.json` holds, nor from `%DAD_HOME%\...` (no `local-tools_` tool offered). A command it cannot start gives no error: exit code 0, an empty stderr, the tools are just absent. So a tracked `opencode.json` holds the `{env:DAD_HOME}` form. NOT measured: a relative path, a bare name on PATH, a wrapper script, more than one element in the command, an unset variable.
The capture is pinned, sanitized, under `harness-tests\opencode-probe\fixtures\mcp-forms\` (17 files, 0.5 MB), and the case `T82.4 S82 (probe: MCP command forms)` reads it; it was shown failing against three seeded defects in the checker, one at a time. The change proposal `opencode-mcp-command-form` (MODIFIED C15) states these facts; the owner applied it the same day (commit 38a3efd).

### S82 - OpenCode as an opt-in harness (R68, R69, C15; T82.1 - T82.10)
`install.ps1 -OpenCode` is a harness switch like `-CopilotCli`: explicit and additive, never a default (R65); without it the Claude side is byte-identical. Built to contract C15, measured against OpenCode v2.6.7 on Windows 11 and nothing else. The generator `opencode-gen.ps1` writes one OpenCode file per `global\commands\*.md` and `global\agents\*.md` (39 files today: 20 commands and 19 agents, counted by running it into a scratch folder), each with a "generated from <file>" note, the frontmatter translated to the fields C15 measured, the argument placeholder mapped, tool names rewritten to the names OpenCode offered and the Task-tool instruction turned into the named sub-agent launch; `global\` stays the only hand-edited source. The adapter is a thin plugin (`opencode\dad-gates.js`, no gate logic) plus the PowerShell shim `dad-guard-opencode.ps1`: the loop guard refuses a call by throwing in `execute.before`; the Stop guard cannot refuse the end of a turn under OpenCode, it can only make the session go on with its reason, at most once per user-started execution; the shim fails open, the gate log line is the guards' own, and `dad gates-smoke -Harness opencode` replays the recorded payloads. `new-project -OpenCode` and `upgrade-project -OpenCode` write the project's `opencode.json` entry for `local-tools` in the measured form `{env:DAD_HOME}\local-tools\bin\Release\net8.0\local-tools.exe` (the `.mcp.json` form and the percent form do not start it, with no error), so `DAD_HOME` must be set where OpenCode starts. `install.ps1 -OpenCode` writes the generated files and the plugin into the user-level OpenCode folder and warns when the installed OpenCode is not v2.6.7; a plain `uninstall` removes them again, by content and never by name, and leaves a hand-written file alone.
Limits (README harness table and the list under it, `T82.8`): no working directory in the payload (the plugin asks the session for it), the Stop guard's once-only continue, a refusal by `deny` alone unmeasured, `/name args` as the message of `opencode run` not expanded (a command TYPED in the interactive interface expands - T82.10 below - but one typed with arguments, a project command and the real user-level folder are unmeasured), no model pin written, and the rest of C15 (i) unmeasured; README, GUIDE and CHEATSHEET name the switch, the version and the boundary and call nothing a default.
Results: 38 `T82.` cases (T82.1 5, T82.2 5, T82.3 2, T82.4 5, T82.5 6, T82.6 4, T82.7 5, T82.8 1, T82.9 2, T82.10 3); T82.9's two were shown failing against seeded defects (the version dropped from the CHEATSHEET, the word "recommended" added to the GUIDE, `-OpenCode` dropped from the README how-to) and restored. No case starts OpenCode, Ollama or a model; they replay the pinned captures. The Story test (`S82\b|T82\.` plus the Fast test pattern) ran 66 of 981 cases in 198 seconds, 0 failed (2026-12-24).

T82.10, the owner's end-to-end runs under the real OpenCode (v2.6.7, the model `basalt/qwen4`, Windows 11; ONE script, `harness-tests\opencode-e2e\run-e2e.cmd`; records `docs/measurements/opencode-e2e-20261223.md` and `docs/measurements/opencode-e2e-20261224.md`). The second run (2026-12-24, kit commit 46dad60) is complete. `install.ps1 -Cloud -OpenCode` in a sandbox profile exited 0 with the line `OpenCode matches the measured contract version (2.6.7)`, 39 generated files and the plugin. In a project made by `new-project -OpenCode`: the `local-tools` tools were offered (9) and `local-tools_list_datasheets` answered; a generated agent (`doc-researcher`) was launched with the `subagent` tool and its `local-tools` call succeeded; the loop guard refused a shell command with its own text and the block line was logged; at the end of a turn with one unverified code file the Stop guard's reason was sent as a prompt once, the session went on once, and the block line was logged. `dad-gates-smoke.ps1 -Harness opencode` said `3 intercepted, 0 silent, 0 skipped -> PASS`. The generated command `/tidy`, TYPED in the interactive interface (the first measurement of that, C15 (i) 5), EXPANDED: the first message the model got was the command file's text with the generator's note, not the typed line; it launched `hygiene-agent` as a child session, and `local-tools_index_datasheets` answered (the owner's three answers: yes, yes, yes). The sandboxed `uninstall.ps1` exited 0 and the scratch OpenCode folder was gone. The first run (2026-12-23) measured the same for the install, the four unattended phases and the uninstall (but 8 `local-tools` tools offered where the second run had 9), FAILED the smoke (`1 intercepted, 2 silent`: the byte-order mark of a UTF-8 console, see Fixed below) and did not measure the interactive step (Ctrl+C at the script's prompt did not stop it; the interface started and nothing was typed). Limits seen: one complete run, one model; `/tidy` was typed with no arguments; the command came from a user-level folder named by `XDG_CONFIG_HOME`, not from the real one; the console was at code page 65001 at every step of the second run. The README boundary list now says what that run measured (the typed command, the shell tool's `command` input seen by the loop guard, the tools called) and what stays unmeasured. The capture of the second run is pinned under `harness-tests\opencode-e2e\fixtures` (profile path, user and host replaced; ASCII) and read by one case with the run's own checker, which gives the owner's nine answer lines again; it was shown failing against three seeded defects (an answer changed in the fixture, the checker's block count, the checker's note-line test) and restored byte for byte.

### Fixed - a sandboxed uninstall could reach the real Copilot hooks folder (found by qa of T82.7; the owner's OK of 2026-12-23)
`uninstall.ps1 -ClaudeDir <sandbox>` without `-CopilotDir` still resolved the Copilot hooks folder to `%USERPROFILE%\.copilot\hooks`, and five suite cases ran it that way with the real profile: on a machine that had run `install -CopilotCli`, a suite run would have removed the real `dad.json` (and put a `dad.json.bak` back). Found by reading; on the machine it was found on that folder does not exist, so nothing was lost. Now a run under `-ClaudeDir` with no `-CopilotDir` skips the Copilot hooks and says so (`SKIP (sandbox): Copilot CLI hooks`), the same scoping `-OllamaCommand`, `-EnvTarget` and `-OpenCodeDir` have; a real uninstall (no `-ClaudeDir`) is unchanged. One case, in a sandbox profile whose `USERPROFILE` is the sandbox: the default folder keeps its `dad.json` and `.bak` byte for byte, and with `-CopilotDir` the file is removed; shown failing with the guard taken out (`dad.json in the default hooks folder was changed`) and restored. The uninstall, Copilot and static cases: 42 passed, 0 failed.

### Fixed - the OpenCode gates went silent behind a UTF-8 console (found by the owner's end-to-end run of 2026-12-23, T82.10)
In a console whose input code page is 65001, Windows PowerShell opens a child's stdin with a UTF-8 byte-order mark in front of whatever is written to it. Two hops of S82 were open to that. (1) A request INTO `dad-guard-opencode.ps1` that arrives with the mark could not be parsed, and the shim fails open: in the owner's run `dad-gates-smoke.ps1 -Harness opencode` printed `1 intercepted, 2 silent` (the machine's default is 437; what switched the console was not recorded, and in the second run `chcp` said 65001 from the first step, before OpenCode had run). The shim now cuts whatever stands before the first brace of a request. (2) The payload the shim hands ON to `dad-loopguard.ps1` and `dad-guard.ps1`: a shim attached to a UTF-8 console sent the mark too, the guard could not parse its payload and judged nothing, so both gates would be silent with no error. Not seen in the owner's run (the loop guard and the Stop guard both blocked under the real OpenCode there); found while reproducing (1). The shim now opens the guard's stdin without the mark: the console's code page is not changed and the two guards are untouched. Two cases, each shown failing with its own fix taken out (`answered 'allow'`) and restored byte for byte: `T82.10 S82 (byte-order mark, into the shim)` and `T82.10 S82 (UTF-8 console, shim to guard)`. The smoke in a `chcp 65001` console: `1 intercepted, 2 silent` before, `3 intercepted, 0 silent` after. `run-e2e.cmd` after that run: the interactive step starts on a typed `GO` (Ctrl+C at the old Enter prompt did not stop the script, which went on and started OpenCode), the console code page is recorded at every step (`capture\codepage.txt`), a failed smoke is said on the console, and a second record of one day gets `-2` after the date. Both paths of the changed script (GO, and skipped) were dry-run against a stub `opencode`.

### Fixed - what the release full suite found (0.67.0)
The first full run of the release (no `-Only`) failed three cases that no filtered run had selected. (1) `motion-check` could request a frame 1 ms before its place in the schedule (`S60 AC6 (schedule)`: 1799 for 1800, 2999 for 3000): on Windows `Start-Sleep` can return before the Stopwatch reaches the due time. `Get-MotionFrames` now waits out the rest after the sleep; the new case `S60 AC6 (early wake, no browser)` runs the function with a `Start-Sleep` that always wakes 5 ms early. (2) `T46.23 (j)` judged the owner's three console procedures under `harness-tests\` (`run-e2e.cmd`, `run-probe.cmd`, `run-mcp-probe.cmd`) as wrappers of one script; they are set aside by exact path, and each must exist. (3) The old-brand case read the generated, gitignored search index, where a chunk ended in the first two letters of ADDED; it now skips `docs\.index`. Each case was shown failing before its fix and passing after it. The release full suite after them: 1012 passed, 0 failed, 2 skipped (2026-12-24).

## 0.66.3 - 2026-12-17

The Beta candidate. Opened 2026-12-16 after 0.66.2 was dated, tagged v0.66.2 and pushed; dated and tagged 2026-12-17 on the owner's call, with part of its planned sign-offs still open. NOT done in this version and carried to the next: S79's T79.8 (a kit sub-agent, not pinned to a model, completing one unit on a real `-LocalBasalt` install) and T79.13 (the README / GUIDE / CHEATSHEET passages and the S79 paragraph of this file), so S79 is not closed; the OpenCode human gates of S80 and S82; the contract status restamp and the owner housekeeping listed in `docs/STATUS.md`.

### Measured - Local on Basalt near the 65536-token window (S79, C12; T79.10)
The owner drove a real Local (Basalt) session toward the window (`docs/measurements/basalt-local-fishtank-20261216.md`, Basalt v0.7.3, Claude Code 2.1.335, kit 0.66.3). Claude Code compacted five times on its own at 65,704 / 65,719 / 67,222 / 65,938 / 47,529 tokens and once by hand at 65,717: it compacts at or after the window, not before it, because it assumes a 1M window for the unknown model name. Basalt refused 22 requests with `engine reported request exceeds the context window: prompt (N tokens) leaves no room to answer in the context (65536); requests are never truncated` (N is not an exact size; refusals come in pairs or triples as Claude Code retries); the largest prompt it answered was 65,527. Basalt recomputes the output cap on every request (about the window minus the prompt minus 8): 47,431 at a prompt of 18,097 tokens, 72 at 65,456. The session finished and the site was built; the refusals cost retries, not the run. The same record shows an image read failing without `--vision` (`API Error: 400 this server was started without image input (--vision), so it cannot read images`).

### Changed - C12 states those measurements (change `c12-long-session-measured`, applied 2026-12-17)
C12's context and output-cap bullets carry the measured figures and its UNMEASURED list loses "a long session near 65536 tokens"; "vision on Basalt" stays unmeasured as working vision, with the failure form recorded. The proposal is archived under `docs/changes/archive/`.

### Added - a vision hint for Local on Basalt (S79; T79.14, the rework task of that change)
`install.ps1 -LocalBasalt` prints one extra `vision:` line after its `mode: Local (Basalt)` line, and `dad doctor` prints one `[INFO] basalt vision` line in its Local (Basalt) block: a Basalt started without `--vision` cannot read images, with the measured error text. The kit still does not add `--vision`; working vision on Basalt is unmeasured. No existing line changed. One new case, `T79.14 S79 (vision hint)`, shown failing against two seeded defects (the doctor line removed; the install line printed on the plain `-Local` path).

### Recorded - the second Basalt model (S79; T79.11, T79.12)
The abliterated pack was measured on the owner's machine (`docs/measurements/basalt-rebel-20261214.md`, ticked by the owner 2026-12-16) and T79.12 added its `rebel` entry to Basalt's `models` list with the extended lineup case.

### Changed - the site page
`site/index.html` now opens with "Recently added: Basalt" (with two screenshots of pages the model built, each embedded as a data URI in an SVG), the older "since" lists are folded into the core sections, and the stamp is 0.66.3. It is a draft for the owner's review.

## 0.66.2 - 2026-12-16

0.66.0 and 0.66.1 were deployed to D:\Tools on 2026-12-14 (folders `DrDad-v0.66.0-pre` and `DrDad-v0.66.1`) and never tagged or dated; their work is carried in this entry, and 0.66.2 is the version that is tagged. 0.66.2 is the redeploy of 2026-12-16: the version was raised because the 0.66.1 folder was in use and cannot be overwritten. It adds one change on top of that deploy: in Hybrid mode dev-agent and qa-agent now reach for `local_generate` (Basalt) FIRST on boilerplate, repeated patterns, fixtures and test scaffolding, with advice on how to ask (one bounded piece, everything in the prompt, "code only, no reasoning", split an ask whose draft is cut off); the guardrails are unchanged - a draft is read and verified, and Basalt never supplies an expected value or a verdict.

### Added - the reach release of R65: a newer local model, a second local model server (Basalt) and a third harness (S77)
0.66.0 is the reach release of R65: a newer local model, a second local model server - Basalt - and a third harness, each measured first and wired second, opt-in, with no default moving. Phase 0 is closed: the sources S014-S067 were captured and tiered by the owner on 2026-12-13. `dad source-tier -List` now prints a typeable line (`dad source-tier S012,S015,S020-S031 secondary`, no square brackets); the id-list parser moved into `Resolve-IdList` (T77.2). `docs/SOURCES.md` gains a `## Measured on` section naming the measuring machine (T77.3). The suite pins Phase 0: the 50 ledger rows S014-S067 carry a tier and a `human <date>` stamp, and `dad source-stats` exits 0 on the kit (T77.4). `dad doc-stats -Findings` prints a `[reach]` WARN for a story that names R66-R69 with no `[Snnn]` citation and no contract id, when the design holds R65 (T77.5); on the kit it printed one line, for S81, which names R69 only in its Out of scope list - a known false positive of the word match, left as a WARN. README, GUIDE and CHEATSHEET each state in one paragraph what 0.66.0 is for: measured first and wired second, Basalt opt-in and only by name, no default moves, a phase may end in a recorded "no" (T77.6); none says more about Basalt than the record of 2026-12-14 measured. Cases: S77 adds 10 `Test-Case`s named `T77.*`. Story test at the roll-up: 38 cases, 0 failed (the run's time was not recorded).

### Added - Hybrid on Basalt: `local_generate` served by a second local model server, opt-in (S78, C12; T78.1-T78.11)
`install.ps1 -Hybrid -Server Basalt -BasaltDir <folder>` points the `local_generate` draft at Basalt (v0.7.3) instead of Ollama. `models.json` gains a `servers` section (ollama and basalt entries, T78.1); a readiness check refuses before anything is written when the Basalt folder, its `basalt.exe`, the pack or the `--version` (v0.7.3 or newer, a newer one with an INFO line) fails (T78.2); the installer writes a generated config outside the Basalt folder (`<USERPROFILE>\.claude\drdad\basalt_config.json`, no BOM, byte-identical on a re-run, T78.3), records four `DRDAD_*` / `LOCALTOOLS_DRAFT_*` values in `settings.json`, and prints the start command (T78.4, T78.5). `dad doctor` names the mode `Hybrid (Basalt)` and WARNs, never fails, when Basalt is not answering on `/health` (T78.7); `uninstall.ps1` removes the generated config and the Basalt values and leaves the owner's Basalt folder, venv and pack untouched (T78.8). Basalt is never chosen automatically, Ollama stays the default and keeps embeddings and vision, the agent loop stays Cloud, and the kit never installs Basalt, downloads a pack or starts the server: the owner starts it with the printed command. While loaded and idle it holds about 12 GiB of the card (record `cuda0=12.0GiB`). The draft is still a draft (`[LOCAL DRAFT ...]`). Measured on Basalt v0.7.3 and the RTX 5080 16 GB only (`docs/measurements/basalt-hybrid-20261214.md`): T78.9 `local_generate` through Basalt gave 275.6 tokens/s on one 35-token reply (one sample, cold prompt; the earlier curl runs measured 328-367 tokens/s on longer warm replies); T78.10 answered the three C12 questions - the config file's `fit-max-tokens` alone gave the per-request `output cap` line (65493 on a request with no `max_tokens`, the context minus the prompt), a config outside the Basalt folder with an absolute pack path loaded, so C12's fallback config path is not needed, and the real `/health` JSON has four fields the T78.7 stub lacks (`loading`, `service`, `percent`, `swap`; nothing breaks, an Open question in TASKS names it). Still UNMEASURED and stated so in README, GUIDE and CHEATSHEET: the config key set to false for contrast, a Claude Code setting that declares the model's context, the thinking level through Claude Code, quality against Ollama's q4_K_M, a long session near 65536 tokens, vision on Basalt, the official NVFP4 pack, `max-running` above 1, Basalt beside an Ollama draft model, any Basalt version but v0.7.3, any card but the RTX 5080 16 GB; C12's own UNMEASURED list is the owner's to update. Cases: S78 adds `T78.*` `Test-Case`s, the last `T78.11 S78 AC9 (documents)`, shown failing against a seeded defect. The Story test for S78 ran 54 of 834 cases in 117 seconds, 0 failed, 0 skipped. It runs with `-SkipBuild`, so the three AC6 cases (T78.6, which need the build) did not run in it: they last ran at T78.6's own close and are covered by the full suite before release. Graded B (the evidence cap).

### Added - Qwen4-35B-A3B is listed on the measured record: one entry, a minimum Ollama version, honest documents (S83, R66, R65; T83.1-T83.5)
The Ollama listing of Qwen4-35B-A3B now rests on `docs/measurements/basalt-20261214.md` and no longer on the robit upload. The existing `quality` entry (tag `qwen4:35b-a3b-q4_K_M`, the only entry with that tag) is re-grounded: `approxVramGb` is 36, the role says it does not fit a 16 GB card and names the measured offload and speed, `autoPull` and `default` stay false and `dev` stays the default (T83.2). `models.json` gains one optional per-model field, `minOllamaVersion` ("0.40.22", the version the measurement ran on; 0.40.21 is the first release that announced the model); `dad doctor` prints a WARNING naming the model, the installed version and the minimum when the model is on disk and Ollama is older, never a failure, and `install.ps1` never updates Ollama (T83.3, T83.4). `sync-models.ps1` generates the Modelfile (`FROM` plus `PARAMETER num_ctx`, no thinking parameter), and no `.ps1` other than the suite names the tag. The measured numbers, all from the record: 36 GB loaded at 65% CPU / 35% GPU, 71.4 / 67.7 / 73.8 tokens/s warm on the fixed prompt with thinking off (512 tokens max), cold load 12.9 s, through Claude Code a tool round trip in 32 s and a sub-agent with no model pin in 25 s, on Ollama 0.40.22, RTX 5080 16 GB, 62 GB RAM, 2026-12-14. README, CHEATSHEET and GUIDE state exactly that, name the thinking level as recorded (`think: false` for the raw-speed runs, the server's default for the Claude Code run, none set by the kit), say the quality comparison with other builds was NOT measured, keep "Local is the weakest backend", and no longer call the model the most capable or the Local recommendation or default for `/build` (T83.5). 11 cases added (T83.2 x3, T83.3 x3, T83.4 x2, T83.5 x3); the three T83.5 cases were each shown failing against a seeded defect. The Story test (the S83 and Fast-test cases) ran 39 cases in 71 seconds on the dev run (0 failed).

### Added - `dad change-view <name>`: read a change proposal beside the design text it replaces (S84, R51; T84.1-T84.3)
`dad change-view <name>` prints `docs/changes/<name>/proposal.md` and, for each MODIFIED or REMOVED item, a `now:` block with the design text it replaces and a `proposed:` block with the new text, so the owner reads a change before `dad change-apply`. It is read-only: it takes no prompt, runs no git command and writes no file, and a static case pins that `change-view.ps1` holds no write, prompt, git or redirection token; an end-to-end case runs the real `dad.cmd change-view` on a fixture with an ADDED, a MODIFIED and a REMOVED item and shows the hashes of `docs/DESIGN.md` and `docs/changes/` unchanged. A bad name or a missing proposal prints one line and exits 1; a faulty proposal (a MODIFIED id the design lacks) is printed as a `note:` line and exits 0. `change-apply` and `change-lib.ps1` are unchanged, so `dad change-apply` stays the only writer. README, the GUIDE and the CHEATSHEET each name the verb beside `dad change-apply`. T84.1-T84.3 add 5 cases to `test-kit.ps1` (T84.1: 2, T84.2: 2, T84.3: 1), each shown failing against a seeded defect. The S84 Story test measured 33 cases in 63 seconds on the dev run (`-SkipBuild`; close-unit reruns it at the roll-up, so its count may differ).

### Added - a spend journal: `dad spend-log`, `grades\spend-summary.jsonl` and a price table the owner fills (S85, R38, C14; T85.1-T85.9)
Three files, one writer verb. `_tmp\spend\spend-raw.jsonl` is a SCRATCH journal of token COUNTS, swept with `_tmp`: `dad spend-log` (`spend-log.ps1`, idempotent by message id, the MAX-per-`message.id` rule of `dad run-summary`) appends the cloud messages of this session by model and agent, and `local_generate` (`local-tools\Rag.cs`) appends one line per call by server, only when `_tmp` exists. At EVERY close `close-unit` rolls the journal up (the pure arithmetic is in `spend-lib.ps1`), BEFORE its commit and fail-open (a roll-up that fails never blocks a close; the line says `partial`), into one line per unit - and at the story-level close one story line, also printed as the evidence `Spend` line - in the COMMITTED `grades\spend-summary.jsonl`. The cost is an ESTIMATE from `grades\spend-prices.json` (USD per million tokens; local compute counts as $0), which ships with every price `null` (kit, `new-project`; `upgrade-project` never overwrites it), so an unpriced model gives a `null` cost and `missing_prices`, never a guess. No file holds prompt or reply text. T85.1 measured (`docs/measurements/spend-log-20261215.md`): a Claude Code transcript NAMES the agent that made a message (`attributionAgent`), subagent messages live in separate files under `<session>\subagents\`, Basalt answers carry `usage.prompt_tokens` / `usage.completion_tokens`, and Ollama's answer was NOT RUN (its `in` / `out` stay `null` when absent). Still UNMEASURED: Ollama token counts, any real price, and a report over the summary (a later story). README, GUIDE and CHEATSHEET name the three files and the verb. Cases: S85 adds 30 `Test-Case`s named `T85.*`, each shown failing against a seeded defect (the last, `T85.6 S85 AC6 (docs)`, against three). The Story test for S85 (`-SkipBuild`) measured 54 cases in 205 seconds, `54 passed, 0 failed, 0 skipped` (2026-12-15, dev run at T85.6); it does not run the four `T85.5` cases (they need the build), which `close-unit -Full` runs at the story-level close, and the full-suite count is added there.

### Added - `dad run-summary` counts the subagents' tokens (S86, R40, C4e; T86.1-T86.2)
`dad run-summary` now reads the main transcript plus every `<session>\subagents\agent-*.jsonl` beside it (not the `.meta.json` files, not a nested folder), merges the assistant entries by `message.id` with C4a's per-field MAX, windows every entry by its own timestamp, and prints `+ N subagent file(s)` or `(no subagents folder: main transcript only)` in the source text plus a second `tokens by source:` line that splits main from subagents; an unreadable subagent file is counted and named, never fatal (T86.1). The C4e worked example is the fixture: 3,900 in / 800 out / 150,000 cache read over 5 entries, where the main file alone gives 1,500 / 300 / 50,000. T86.2 adds the [e2e] consistency case: through the real `dad.cmd run-summary` and `dad.cmd spend-log` entry points the raw cloud lines of the window (ts at or after the start) sum to exactly the figure run-summary prints, while a `msg_old` entry from before the window is journaled by spend-log and excluded by run-summary; plus a docs case (GUIDE's `dad run-summary` bullet and this paragraph) and a case that a `<synthetic>` entry inside a subagent file is skipped. Each new case was shown failing against a seeded defect (run-summary reading the main file only, spend-log skipping the subagent files, the window filter dropped, the GUIDE sentence absent, the synthetic skip removed) and restored. No C# change. Measured in the dev run (not yet the story close): the Story test line for S86 ran 37 cases, 0 failed, 0 skipped, in about 106 seconds; S86 adds 9 `Test-Case`s named `T86.*`.

### Added - web grounding reaches the source directly: link first, one capture folder, one optional provider (S81, R61, C13; T81.1-T81.10)
Contract C13 (R61) replaces the scraped search page. `ingest_url` is the primary path: given a link it fetches it and writes ONE capture into `docs/sources/` (the folder the kit already chose for owner-captured sources; the old `docs/web/` is gone), a page as `https---<slug>-<hash>.md` whose first two lines are `# Source: <url>` and `Fetched: <YYYY-MM-DD>` (UTC), a PDF as the file plus a 3-line `.pdf.source.md` sidecar. Captures are COMMITTED, not ignored (`new-project` ignores no file in `docs/sources`), `source-stats` reports the `https---` captures as one aggregated WARN rather than a line per file, and there is no link-to-answer cache. `web_search` goes through ONE provider chosen by the environment: provider `none` by default, Exa when the variable `EXA_API_KEY` is set and non-empty (the value is read at call time and never written, logged or echoed; `LOCALTOOLS_SEARCH_URL` is only the suite's test seam). With no provider it makes no network call and answers exactly `web_search: no search provider configured - give a link to ingest_url. (EXA_API_KEY is not set.)`; the DuckDuckGo scrape is removed. README, GUIDE and CHEATSHEET each name ingest_url link-first, the folder and the variable NAME (T81.8). Cases: S81 adds 21 `Test-Case`s named `T81.*` against a loopback stub HTTP server and sandbox projects (no case reaches the real web). T81.10 is the end-to-end case: the built server over MCP stdio, `tools/call` of `ingest_url` on a stub link lands one provenance-headed file in the sandbox project's `docs/sources`, `tools/call` of `search_datasheets` returns a passage from it, and `tools/call` of `web_search` answers the `none` line with EXA_API_KEY removed from the child's environment only; it was shown failing against a seeded defect (the capture folder pointed at `web`) and restored. T81.9 result (owner run, 2026-12-16): `ingest_url` on a real link wrote `docs/sources/https---www-tonyrobbins-com-e25fe15c.md` with the header and `Fetched: 2026-12-16`, and `web_search` with no key answered the `none` line; a real Exa search was NOT run (no key was set), so the Exa path is proven against the stub only. The dev run of the T81 cases with the neighbouring server, `--reindex`, `--ingest` and static cases measured 28 cases in 97 seconds, 28 passed, 0 failed (2026-12-16, without `-SkipBuild`); the Story test count and time are recorded at the story close.

## 0.65.0 - 2026-12-13

### Added - the owner can acknowledge a removed `[feel]` tag (T46.44)
`dad doc-stats -Findings` no longer prints the `[feel] the [feel] tag was REMOVED from <id>` line for a task id when `grades/feel-exempt.txt` holds an owner-written line `ACK-REMOVED <id>   # reason` with a non-empty reason (the syntax is the task's default, for the owner's review; C9 does not pin it). One ack silences ONE id, no wildcard; the other removed tags keep their lines; a line with no reason, an id that was not removed, a wildcard or two ids on one line clears nothing and adds no WARN. The ack is NOT an exemption: `Get-FeelExemptions` (feel-lib.ps1, shared by close-unit and doc-stats) skips it, so the exemptions `[feel]` line does not list it and `close-unit` for that id is refused as before. The new reader `Get-FeelRemovedAcks` lives beside it in `feel-lib.ps1`; no kit script writes the file. Cases `T46.44 (a)` and `T46.44 (b)`.

### Added - a project's epics start with E0 and E1, and its design records a versioning strategy (S73, R63; T73.1-T73.9)
`/scaffold` (`new-project.ps1`) now writes `VERSION` with `0.1.0` and a `CHANGELOG.md` with an `## Unreleased` heading, never overwriting either one, and creates no epic. The DESIGN and TEDD templates gain `## Versioning (the strategy - required before lock)` with four lines (Scheme, Version file, A bump means, Bumped when) and an `## Epics` comment that asks for E0 (Foundation) and E1 (MVP) first. `architect-agent` gets `## 4. EPIC LAYOUT and VERSIONING`: it lays out E0 and E1 and drafts the strategy, and the owner chooses; `/design` step 4 spawns it for the epics and step 4c drafts `## Versioning` (with no stories it drafts the section directly). `/stories` has a new `## REFUSE FIRST` section: while `## Epics` lacks `### E0:` or `### E1:` (a `- E1-equivalent: E<n>` line satisfies E1) it expands no feature epic, writes nothing, names the one that is missing and points to `/design`; a design with no `## Epics` section at all is not refused. `dad doc-stats -Findings` gains `[design]` and `[epics]` WARN lines for a LOCKED design with no or an unfilled `## Versioning`, no E0, no E1 once there are stories, a story tagged to an epic `## Epics` lacks, and a story of a later epic DONE while E0 is open. They WARN and never block, and the rule is forward only: a project with numbered epics keeps them (never renumbered) and names its MVP with the E1-equivalent line. README, GUIDE and CHEATSHEET state the rule. What warns on the kit itself: its own LOCKED `docs/DESIGN.md` has no `## Versioning` section, so `doc-stats` prints that one `[design]` line here; the owner accepted it (the kit's design has no `## Epics` section, so the E0 and E1 checks stay silent). S73 adds no command, agent or `dad` verb, so no count changes. Cases: S73 adds 20 `Test-Case`s (19 for T73.1-T73.8, the one for T73.9 named `T73.9 S73 AC7 (documents)`). The Story test (`S73\b|T73\.` plus the Fast test pattern): 46 cases in about 85 seconds, `46 passed, 0 failed, 0 skipped` (measured 2026-12-07, after the T73.9 case existed).

### Added - a release review in /design: `deploy-agent` pins current CI/CD guidance, and the design records it (S74, R64; T74.1-T74.6)
The DESIGN and TEDD templates gain a `Release review: REQUIRED` header line (with a comment naming the three values `REQUIRED`, `NOT-REQUIRED (<why>)` and `DONE <date>`) and an empty `## Release decisions` section (in TEDD it sits between `## Experience vision` and `## Requirements`). The new `deploy-agent` (the 19th agent, online, pinned to the `quality` alias in `models.json`, listed in `uninstall.ps1`) is given the chosen stack and the owner's deployment target and pins current CI/CD, release, versioning and artifact guidance as one line per decision under `## Release decisions`, each citing a dated `[Snnn]` row in `docs/SOURCES.md`. It returns the decisions, a boilerplate list for the E0 proposal and a research list that waits for the owner's approval. It never chooses the target or the CI platform, writes no pipeline file and does not flip the header; secrets, credentials, permissions and the pinning of third-party actions or images stay with `security-agent` and it cites that agent's entry or asks; secrets appear by NAME only; if it cannot search it says so and STOPS, with no review from memory. `/design` gains step 2d, after the security review and the visual contract: it suggests a value from the project kind, waits for the owner, asks for the deployment target on REQUIRED, spawns `deploy-agent`, sets `DONE <date>` only on the owner's approval, and gates the citations with `dad source-stats -StaleDays 180`; step 4 passes the boilerplate list to `architect-agent`. `dad doc-stats -Findings` prints a `[design]` WARN for `Release review: REQUIRED` and for DONE with no `## Release decisions` section or no `[S<n>]` citation in it; it prints nothing for NOT-REQUIRED, for any other value or when the header is absent, and it reads the header block only. It WARNs and never blocks: the findings path exits 0, the finding names no story or task id, so the grade cap of `close-unit` (it counts only open findings naming the story or its tasks; it also applies when a close was blocked for failing tests or `doc-stats` could not run) does not see it, and `global/commands/build.md` holds no `Release review` (a case pins that). README, GUIDE and CHEATSHEET state the review. Limits: `/design` step 2d has not been run live in this repo (the `[e2e]` case covers a sandboxed install, a scaffold and `doc-stats`, not an online agent run); the kit's own design has no `Release review:` header, so nothing prints on the kit; the owner re-runs `install.cmd` after the deploy so the new agent and command are installed. S74 adds no command and no `dad` verb. Cases: S74 adds 9 `Test-Case`s (T74.1: 2, T74.2: 2, T74.3: 1, T74.4: 1, T74.5: 2, T74.6: 1, the last named `T74.6 S74 AC7 (documents)`). The Story test (`S74\b|T74\.` plus the Fast test pattern): 35 cases in about 56 seconds, `35 passed, 0 failed, 0 skipped` (measured 2026-12-07, after the T74.6 case existed).

### Added - `/site` drafts a project page and `dad site-check` checks it mechanically (S75; T75.1-T75.7)
`dad site-check [path]` (`site-check.ps1` and `.cmd`; default `site/index.html`) applies eight mechanical rules to one HTML file: ASCII only; LF line endings; one file; no resource leaves the page; an `@media print` block exists; a `Written against:` line exists; reduced motion (every animation or transition sits inside the `prefers-reduced-motion: no-preference` block; a value of exactly `none` passes anywhere); and a motion control (the `motion-off` class and a MOTION control). Exit 0 all pass, 1 a rule fails, 2 no file; its closing line says it does not score the look or the motion. `templates/_common/site/PROMPT.md` is copied by `new-project` to `<project>\site\PROMPT.md` and added by `dad upgrade-project` when missing, never overwritten. The new `/site` command (the 19th; no agent) reads `site/PROMPT.md` (missing: it names `dad upgrade-project` and stops), writes a DRAFT `site/index.html` and `site/README.md` from the project's own documents and `docs/STYLE.md`, runs the prompt's browser checks, `dad site-check` and `dad motion-check`, and never commits; `/site check` runs only the two checks and changes nothing. `dad doc-stats -Findings` prints one `[site]` line when the page's `Written against:` version differs from `VERSION`, and nothing otherwise; nothing regenerates the page and `close-unit` is unchanged. The kit's own page carries `Written against: 0.64.3` and passes `dad site-check`. README, GUIDE and CHEATSHEET state it, and that the look is the owner's and no check scores it. Limits: `/site` has not been run live in this repo (the `[e2e]` case covers a sandboxed install, a scaffold, `dad site-check` and the `[site]` line, not a model writing a page); the owner's page still says 18 commands until it is rewritten, and the owner re-runs `install.cmd` so the command is installed. S75 adds one command and one `dad` verb and no agent. The suite case `prose never names a model alias or roster count that is not real` now skips planning records (`docs\archive\`, `docs\changes\`, `docs\STORIES.md`, `docs\TASKS.md`): it had been failing since S74 made the roster 19 agents (those records state the count that was true when they were written), unseen because no filtered run selects it; README, GUIDE, CHEATSHEET, SUBAGENTS, `global\` and `templates\` stay checked. After the grade, a polish fix: `site-check` no longer reads inside closed HTML comments for the "one file" and "no resource leaves the page" rules, and `data-src` / `data-srcset` no longer match `src` / `srcset`. Cases: S75 adds 13 `Test-Case`s named `T75.*` (the last, `T75.7 S75 AC7 (documents)`). The Story test (`S75\b|T75\.` plus the Fast test pattern): 39 cases in about 64 seconds, `39 passed, 0 failed, 0 skipped` (measured 2026-12-11, after the T75.7 case existed).

### Added - `dad ux-run` runs a scripted first-time-use scenario in a browser and leaves evidence (S76, R60, C11; T76.1-T76.9)
`dad ux-run <scenario>` (`ux-run.ps1` and `.cmd`) reads a scenario file `docs/ux/<name>.ftux.md` - optional `Unit:` and `Url:` lines, prose, and numbered steps in twelve verbs (`open`, `click`, `type`, `press`, `wait`, `resize`, `reduced-motion`, `expect`, `expect-not`, `shot`, `motion`, `ask`) - and runs the selected steps in one browser with `motion-check`'s capture and scorer. At a console it lists the steps, reads a selection, opens a visible browser, shows each step's prose and reads one typed line for each `ask`; with input or output redirected, or with `-Headless`, it runs headless and every `ask` is UNANSWERED. `-List` prints the steps and starts no browser. The evidence is `grades/ux/<unit>/<yyyymmdd-hhmmss>/` (`run.jsonl`, `answers.md`, `summary.md`, `NN-<label>.png` shots and `NN-<label>\` motion folders). Exit 0 ok, 1 a step failed, 2 a bad call or a scenario parse error, 3 no browser could be started, 4 the browser started but left no evidence. The new `/ftux <unit id>` command (the 20th; no agent) drafts or extends a unit's scenario and shows it with `-List`; `playtest-agent` and `ux-agent` return the scenario text and `/build` saves it and relays the `dad ux-run <name>` line. No result, flag or exit code of `ux-run` is a feel sign-off: it prints the `close-unit ... -FeelReviewed` line and only the person types it at a console; it never writes `grades/feel-exempt.txt` or edits the task map, and `close-unit` is unchanged. README, GUIDE and CHEATSHEET state it. Measured: 29 S76 cases (`T76.*`); the browser cases all ran on the measuring machine (Microsoft Edge or Chrome present, 0 skipped); the Story test for S76 (the `Story test:` pattern with `S76` and `76`) ran 56 of 795 cases in 142 seconds, 0 failed. Known limits: a JavaScript dialog (`alert` or `confirm`) on the page breaks the rest of a run, and the headed console half (typed answers) is checked by the owner by hand, not by the suite. After the story closes: the full suite of 2026-12-13 failed one case, "a MISTYPED parameter is an error, not a silent default", on `site-check.ps1` and `ux-run.ps1`, which no filtered run of S75 or S76 had selected. `dad site-check <file> -Strictt 5` ran against the page as if the argument were not there; it now exits 2 with `unknown argument` (exit 1 stays "a rule FAILs"). `ux-run.ps1` already exited 2 on an unknown argument and had no case holding it. One case each was added (`T75.1 S75 (unknown argument)`, `T76.2 S76 (unknown argument)`; 14 `T75.*` and 30 `T76.*` cases now), each shown failing first, and the full suite then ran 804 passed, 0 failed, 2 skipped.

### Changed - the Local model lineup: `quality` moves to Qwen4-35B-A3B, an opt-in `rebel` alias, Qwen3-Coder-Next retired (owner, 2026-12-13)
`models.json` puts the `quality` alias on `qwen4-35b-a3b-cc`, built from the official Ollama tag `qwen4:35b-a3b-q4_K_M` (35B total / 3B active MoE; tools, thinking and image input; 1M native context, built at the manifest's numCtx; needs Ollama 0.40.21 or newer; `approxVramGb` 37, `autoPull` false, Opus 5.5 in Cloud as before), and it stays the Local recommendation for `/build`, `/design` contracts and `/taskmap`. Measured on the owner's machine (RTX 5080 16 GB, 62 GB RAM, Windows 11, Ollama 0.40.22, 2026-12-13, numCtx 65536, one fixed prompt) on the robit upload of the same Q4_K_M build, because the official tag was not on the machine: 36 GB loaded, 66% CPU / 34% GPU, 65 to 78 tokens/s generated, a 10,595-token prompt read at about 1,000 tokens/s, a load of about 34 s; a tool call round-tripped through `/api/chat`, and through Claude Code 2.1.335 in Local wiring a named sub-agent launched with the Task tool completed a small unit in 14 s. On the same prompt `qwen3.8-27b-cc` generated 13 tokens/s (18 GB, 36% CPU / 64% GPU) and `qwen3-coder-next-cc` 47 tokens/s (53 GB, 73% CPU / 27% GPU). Qwen4's thinking levels (off / low / high / xhigh, Ollama 0.40.22) exist; the kit sets none yet. `qwen3-coder-next-cc` (`qwen3-coder-next:q4_K_M`) joins the `retired` list (retiredOn 2026-12-13), so `uninstall -Full` still removes it, `dad doctor` notes it while it is installed, and `sync-models` never builds or pulls it. A new alias `rebel` (`qwen4-35b-a3b-rebel-cc`, from `robit/qwen4-35b-a3b-obliterated`, Opus 5.5 in Cloud) is a THIRD-PARTY community upload of Qwen4-35B-A3B with its refusal behaviour reduced by direct weight edits (abliteration), Apache 2.0, with safety filtering reduced and its quality at this quantisation not measured by its author beyond a 4,096-token context; it is opt-in (`autoPull` false, `dad use-model rebel`), the same size and speed class as `quality`, and no agent in `agentModels` maps to it. README, GUIDE, CHEATSHEET (Backend modes map, the Local table, the switching list), `use-quality.cmd`, the run-report template, SUBAGENTS.md and four agent and command texts follow the manifest. The cases S51 AC1, S51 AC2 and the CHEATSHEET Local-section case now pin the new lineup, and the new case "models lineup 2026-12-13" checks the manifest and a sandboxed `sync-models -Report` against a fake `ollama`.

## 0.64.3 - 2026-12-06

A patch on 0.64.2: close-unit refreshes a DONE story's close evidence at a late close (the retro of 2026-12-05, item A), the full suite no longer hangs on inherited input, kit-ci is green on the Windows runner for the first time since 0.64.0 (two real script bugs: motion-check under OS animations off, free-locks with 8.3 paths), and DESIGN records the owner's design decisions of 2026-12-05 (commit 82f78ab; no fold of DESIGN.md). Release check (the owner's cut of 2026-12-05): a green kit-ci run plus a filtered local run; the last full local suite was T46.43's (729 passed, 0 failed, 2 skipped).

### Changed - a late close appends to the story's close evidence (T46.41)
`close-unit` now appends a dated `## Late close <id> (close-unit, <date>)` block to an EXISTING `grades/<story>_EVIDENCE.md` when a task of an already-DONE story closes late, or the story gets a story-level re-close. The block holds that close's test result (`tests exit 0, <n> ran`) and the task commits the file does not name yet (sha-de-duplicated, with their `git show --stat` lines), plus `<id>: not committed yet (this close)` for the closing task. The original text and the first `Evidence (close-unit` line never change, so the grade card's quote and the grade cap are untouched; a story with no evidence file gets none; a refused close or a failed commit puts the file back byte-identical. The commit-line builder is now one helper shared by both writers. `grade-agent` is told to read the `## Late close` blocks on a re-grade. Measured: 5 new cases (`T46.41 (a)`-`(e)`), each shown failing against a seeded defect. (T46.42 follow-up: a STORY-level re-close with no task commit the evidence file does not name yet appends no block and makes no commit; case `T46.41 (f)`.)

### Fixed - the full suite reads no inherited stdin; `S67 AC8` finds the 0.64.2 entry wherever it stands (T46.42)
The case `ONE shell-neutral entry point` now gives every `cmd /c` call input from the null device (`<NUL` inside the cmd string), and the direct `powershell -File dad-doctor.ps1` calls (and the sandbox `$runWith` helper) get an empty piped input (`'' |`), so a suite started from a background shell with an open stdin cannot wait on a child that reads it (the 2026-12-05 run sat 85 minutes in `dad doctor`). The hang did NOT reproduce on this machine with the redirect removed, in two launches (a `cmd /c` child and a direct `powershell` child, stdin an open never-closed pipe, 120 s limit: both finished in 6-7 s with 0 failed), so the child that read the pipe is not pinned; the fix is the harness redirect, no kit script changed. `S67 AC8` finds the `## 0.64.2` heading with `Get-ChangelogEntry` and compares VERSION as `[version]` (0.64.2 or later), as `S65 AC8` does, so it keeps passing with `## 0.64.3 - in progress` above it. Measured: the filtered run (16 cases) 0 failed; `S67 AC8` shown failing against two seeded defects (first-heading reading; no `[version]` compare); full suite 722 passed, 3 failed, 2 skipped in 2292 s with stdin closed (its 3 failures were fixed in the follow-up: `T68.2 S68 AC6` and `S66 AC10b` read the 0.64.2 entry wherever it stands, and `0.60.0 #14`, a T46.41 regression, passes again with the story-level guard; each shown failing against a seeded defect, no second full run).

### Fixed - kit-ci was red on the Windows runner: motion-check under "animations off", 8.3 short-form paths (T46.43)
Run 47579673955 on main (also 47033134004 on 0.64.0) failed 18 cases the same commit passes locally; the first fix run on the branch (47591860950) cut that to 1 and the second (47596337025) is the run recorded here. Measured on the runner: `SPI_GETCLIENTAREAANIMATION` = 0 (animations off), so headless Edge 158 reported `prefers-reduced-motion: reduce` and every page that honours it stood still, while a page that animates under `reduce` scored 4.19% a pair on the same runner (throttling ruled out, no browser flag added). `motion-check.ps1` now emulates `prefers-reduced-motion` = `no-preference` once, before `Page.navigate`, so the normal frames do not depend on the OS animation setting (the two reduced frames still emulate `reduce`); a machine with animations off no longer reports STATIC for a page that moves. Seeded locally by turning the setting off (restored afterwards): S59 AC2, S60 AC1 and the new cases fail without the line (0% pairs) and pass with it. `free-locks.ps1` also widens a `Process.Path` that keeps the 8.3 spelling the app was launched with (a real script bug: an apphost started from `C:\Users\RUNNER~1\...` was not found). The other cases compared a short-form `$env:TEMP` path with the long form a script prints (S36 AC2, T46.19 free-locks, T68.1 S68 AC2, S57 AC3, S60 AC7 `-Out`, S63 AC8 and AC12) and now compare like with like; each failed locally under a C: short-form TEMP before its fix. New cases: `T46.43 (a)`, `T46.43 (b)` and the free-locks case launched from the short form (failing against the seeded defect). Local: filtered 65 passed, 0 failed, 1 skipped; full suite 729 passed, 0 failed, 2 skipped. kit-ci run 47596337025 on the branch: 728 passed, 0 failed, 3 skipped (the three skips are the runner's: no Ollama, no Copilot harness, Chrome installed).

### Fixed - a late close that is not the story's last open task records the Fast test it ran (S46 polish)
The S46 grade card (iteration 3, B) found that T46.41's Late close line reused the story test's result, which only a close that rolls the story up has, so a late task closed while another task of the story was still open wrote `no Test command in CLAUDE.md - tests NOT run` (`grades/S46_EVIDENCE.md` shows it for T46.41 and T46.42). `close-unit.ps1` now writes the Fast test result there (`fast tests exit 0, <n> ran (task close - ...)`), or `build only` when the project has no Fast test line. New case `T46.41 (g)` fails against the old code and passes with the fix; the 15 late-close, fast-test and story-test cases: 15 passed, 0 failed.

### Fixed - motion-check's sweep of an earlier run's browsers takes a fresh process list each pass
kit-ci run 47662408279 failed `S60 AC9 (the sweep)`: 7 processes of the left-over profile survived the next run. `Invoke-LeftoverSweep` listed the processes once, so the children a browser tree was still starting when that list was taken were never stopped. It now runs up to five passes, each on a fresh list, and stops when a pass finds nothing. Local: the motion cases 25 passed, 0 failed (14 processes held the left-over profile, 13 were swept, none survived). The race could not be forced on this machine, so no case was shown failing against the old code; the CI run below is the check.

### Changed - the site page and GUIDE caught up with 0.64.2 and 0.64.3
`site/index.html` (outside the design; hand-written) still said 0.64.0 and listed the `/build` routing of `[feel]` and `dad dashboard` as planned. It now says 0.64.3, has a "Since 0.64.0" block (the `[feel]` routing, the gate in the state commands and `Feel-host:`, `dad dashboard`, the late-close evidence and the motion-check fix), names the ux-gate-harness proposal as not applied, and lists `dad dashboard` in its cheat sheet; `site/README.md` says so. `docs/GUIDE.md`'s `close-unit.ps1` row describes the late-close block. Checked by a headless Edge render of the section and the 57 ASCII, line-ending and doc cases (0 failed).

## 0.64.2 - 2026-12-05

0.64.1 was deployed to D:\Tools on 2026-12-04 as a pre-release and never tagged or dated; its work is carried in this entry, and 0.64.2 is the version that is tagged.

### Changed - wording follow-ups (T46.40)
The `doc-stats` `[design]` Goal findings name `## Experience vision` when that is the section they read in a TEDD design (a `## Goal` design prints the same text as before); README and GUIDE say that `uninstall -Full` under `-ClaudeDir` skips the model removal and the `OLLAMA_*` unsets unless `-OllamaCommand` / `-EnvTarget` is passed; `audit.md` spells out how a full audit stamps the narrative (`dad doc-stats -UpdateStatus -NarrativeApplied`, then reindex).

### Changed - the feel sign-off records where it was typed (S63, change feel-sign-off-host)
`close-unit` writes the feel trailer as ONE paragraph of two lines, `Feel-reviewed: <note>` and directly under it `Feel-host: window=<w>; parent=<p>` (C9 "The trailer"; one `-m`, so one paragraph). `<w>` is one of four words - `visible`, `hidden`, `none` (no console window), `unknown` (the check could not be made) - and `<p>` is the name of the process that started the PowerShell running the close; both are read by `Get-FeelHostLine` (`feel-lib.ps1`, T63.8) inside `Invoke-CloseUnitSteps` at sign-off time, from the process itself, and never from a flag, an environment variable or the note (a note that holds a `Feel-host:` text sets nothing). The line is written beside every `Feel-reviewed:` line, the exempt path with the sign-off included. A probe that cannot decide writes `unknown` and refuses nothing; the report says `feel sign-off recorded in the commit (Feel-reviewed: + Feel-host: window=<w>)` and WARNs when the window is not `visible`. The third `[feel]` finding of `dad doc-stats -Findings` (T63.8) then names a closed `[feel]` task whose sign-off commit says `hidden`, `none` or `unknown` and asks the owner to confirm it; a sign-off from before this rule (no `Feel-host:` line) is left alone. The console check (exit 3 when input is redirected) is unchanged byte for byte, and it is a console check, not a proof that a person typed: a process with a shell can give a child a console of its own (`Start-Process powershell -WindowStyle Hidden -Wait`) and the child passes it (C9 "THE LIMIT OF THE CHECK") - the remedy is the record and the finding, not a wall. `source-tier.ps1` and `dad change-apply` share that check and that limit and were not changed. Through `dad.cmd` from a hidden console the close is made with `Feel-host: window=hidden; parent=cmd` and `-Findings` names it. Cases: T63.8 added (a)-(e) and T63.9 added (f)-(i) (`S63 change feel-sign-off-host`); the filtered run `S63|close-unit|T9\.|T46\.2|T47|S50|S57 AC4|gate|retro|e2e|HUMAN|shrink|archive|Findings` (`-SkipBuild`) passed 221 (231 ran, 0 failed, 10 skipped) before T63.9 and passes 225 (235 ran, 0 failed, 10 skipped) after it; `S63 AC13 (seam)` now expects the new report line.

### Fixed - `Get-TestCount` reads Node's test-runner summary, so a green Node project closes (T46.39)
`verify-lib.ps1` `Get-TestCount` gains a first pattern for the summary line of `node --test`: `# tests 14` (TAP) or `<info sign> tests 14` (default reporter, also its cp1252 mojibake form), anchored to a whole line so a test NAME holding `tests 99` never matches; the last match still wins and `# tests 0` reads 0, so the zero-tests gate still refuses it. Before, close-unit refused a green story-level close with "Could not find any evidence tests ran" and `dad proto-check` stayed YELLOW "no test count" (the owner's T67.3 run, 2026-12-05). `close-unit` and `proto-check` load the one function, so neither script changed. Cases `T46.39 (a)` to `(g)` in `test-kit.ps1`, each shown failing against a seeded defect.

### Changed - the evidence names the task being closed `not committed yet (this close)` (T46.38)
In `grades/<story>_EVIDENCE.md` `## Task commits`, the task this close is closing (no commit exists yet when the evidence is written) now reads `<id>: not committed yet (this close)`; any other task without a commit keeps `<id>: no commit found`. Amends T46.31. Cases `T46.38 (a)` and `(b)` in `test-kit.ps1`; the `T46.31` case's no-commit task moved from the closing task to a hand-ticked one.

### Changed - /design step 4a: in a TEDD project `## Experience vision` is the Goal (T46.37)
`global/commands/design.md` step 4a gains one sentence, "In a TEDD project, `## Experience vision` is the Goal.", the convention `doc-stats` already follows for `Serves:` quotes; the finding texts are unchanged. Case `T46.37` in `test-kit.ps1`. The owner re-runs `install.cmd` to copy it to `%USERPROFILE%\.claude\commands\`.

### Changed - `scan-secrets -Strict`: package-kit refuses a tree with an unreadable file (T46.36)
`scan-secrets.ps1` gains `-Strict`: a locked or access-denied file prints `FAIL - <file> could NOT be read ... (-Strict)` (also under `-Quiet`), the exit is 1 and no `clean (...)` line is printed; without it the WARN and the exit codes are unchanged. `package-kit.ps1` passes it (the deploy to `D:\Tools` is `package-kit.ps1 -Folder`), the pre-commit hook does not. Never package during a suite run: a file held under `_tmp\` now stops the package, naming it. Cases `T46.36 (a)` to `(f)` in `test-kit.ps1`, including the `-Staged` path, a finding beside a locked file (exit 1, both printed) and a vanished file under `-Strict` (exit 0, NOTE only).

### Fixed - upgrade-project says what a kit-section refresh discards (S68)
A project (gdn1, 2026-12-03) lost a `keepalive.sh` note it had written inside a kit-owned section of CLAUDE.md, because `upgrade-project` replaces those sections with the template's. The replacement is unchanged - the kit section still wins and nothing is merged or kept in place - but before it, every non-blank line of the project's section that is not in the template's (compared trimmed, line endings ignored) is now named: a WARN per section names the header as the project wrote it and quotes those lines, says project rules belong under a heading the kit does not own, and the full discarded text is written to `_tmp\upgrade-discarded-<yyyymmdd-hhmmss>.md` (path printed) BEFORE the rewrite. A project with nothing to discard gets no WARN and no file; a failure to write the copy is a WARN, never fatal. R15 is amended by change `upgrade-discard-notice`. `docs/GUIDE.md` (step 4 and the `upgrade-project.ps1` row) says kit sections are rewritten on every upgrade, lists them as `$kitPrefixes` does (Modes, Design doc, Proven recipes, Secrets, Web / grounding, Hybrid, Working agreement) and names the `_tmp\upgrade-discarded-<stamp>.md` copy.
Measured: `test-kit.ps1` reports 678 cases before T68.2 and 679 after (T68.1 added 8 cases named `T68.1 S68 ...`, 8 more lines in `test-kit.ps1` by `Test-Case` count between its parent commit and itself; T68.2 adds 1, `T68.2 S68 AC6 (documents)`, shown failing against its seeds); the filtered run `-SkipBuild -Only "T68"` ran 9 of 679 cases, 9 passed, 0 failed, in 13 seconds of wall time.

### Fixed - upgrade-project keeps the project's own WIP line when a kit-section refresh drops it (S50: T50.2)
A project whose `- Human-gate WIP limit: <n or off>` line sat inside a kit-owned CLAUDE.md section (for example `## Working agreement`) lost it to S68's refresh, and S50's `Add-HumanGateLimit` then added the default `10` with the note "the project had no human-gate WIP limit" - so an `off` decline became 10. Now (the owner's decision of 2026-12-03) `upgrade-project.ps1` remembers the first WIP line the refresh discards and puts THAT line back under the human-in-loop heading - its number, or `off` - never the default, and prints `MOVED in CLAUDE.md ...` naming the kit-owned section it sat in. The discard WARN and the `_tmp\upgrade-discarded-<stamp>.md` copy still name the dropped line; the line put back is never in either; a second run warns about nothing, adds nothing and leaves CLAUDE.md byte-identical. Cases `T50.2 S50 (a)`, `(b)` (fixtures holding 4, 25 and `off`) and `(c)` in `test-kit.ps1`.

### Added - six test cases hold the lines change c7-owner-answers pinned (T46.34)
`test-kit.ps1` gains `T46.34 (a)` to `(f)`: a proposal fence opener with trailing spaces, an unclosed proposal fence refused by `dad change-apply` and named in a contract's fence, an indented design fence with an info word, an unclosed design fence, and an ADDED R1 into an empty `## Requirements`; no script changed.

### Added - `Story test:` in CLAUDE.md and `close-unit -Full` (T46.32)
An optional `- Story test: <command>` line (placeholders `{story}`, `{n}`) is what a story roll-up and a story-level close run instead of the full `Test:`; `-Full` runs `Test:` at that close, and the output says `tests (story S61, story test)` or `(story S61, FULL)`. No line: unchanged. The build check, the order/WIP gates and the zero-tests refusal stay. This repository's CLAUDE.md gains the line (S63 pattern: 55 cases, about 150 s, against about 17 minutes) and its Validation gate says the full suite runs at the end of an epic or major run and before a release.

### Added - the grader's evidence file lists each task commit's `git show --stat` (T46.31)
`grades/<story>_EVIDENCE.md` gains a `## Task commits` section after its existing lines: per task, `<sha7> <subject>` and the files changed (40 lines at most, then `... and N more files`), or `<task id>: no commit found`; grade-agent cites it instead of asking a human to run `git show`.

### Changed - `dad grade-trends` keys a recurring suggestion on its own first sentence (T46.30)
A suggestion now counts toward a theme only when the theme keyword is in its first sentence (first 160 characters at most, lower-cased, backticks and `file:line` citations stripped), once per card, under the single theme with the earliest hit; the example shown is the body that matched. On this repo the RECURRING SUGGESTIONS list went from 12 entries (`[dev] tests / coverage` on 48 cards) to 9 (23 cards). Output shape read by close-unit is unchanged.

### Added - the [feel] gate's own findings in `doc-stats -Findings` (S63: T63.5)
`dad doc-stats -Findings` now shows what slipped past the feel gate, three WARNs that block nothing:
- a ticked `[feel]` task that no commit `<id>: ...` signed off with a `Feel-reviewed:` paragraph - one line naming the ids and `-FeelReviewed`; open tasks and exempt ones are not named;
- every exemption of `grades\feel-exempt.txt` with its reason, on a line of its own (printed without git, and also when no closed task lacks a review);
- a task whose heading carried `[feel]` in an earlier commit of the task map and does not now - it stays reported once the removal is in the history.
A project without a `[feel]` task, without the file and without a contracts section gets no `[feel]` line. Four new cases, each shown failing against a seeded defect; the filtered run (S62, S63, doc-stats, Findings, UxReviewed, Playtested, ux, playtest, HumanGates, ASCII, line endings): 63 passed, 0 failed. The kit's own repository prints one `[feel]` line, its 9 exemptions.
Story S63 as a whole, measured by counting `Test-Case` lines in `test-kit.ps1` in each commit (the pattern of the case `S48 AC1`): 552 before T63.1, 566 after T63.2 (the 0.64.0 part), 574 after T63.3, 577 after T63.4, 581 after T63.5, 585 after T63.6 and 586 after T63.7 - that is the growth of the whole file (34 cases), and it includes cases of other stories that came in between; the S63 cases alone, counted as lines matching `^\s*Test-Case "S63`, are 13 at the T63.2 commit, 27 at T63.6 and 28 now. T63.7 adds one case and no code: `S63 change c7-owner-answers` holds, by the PowerShell parser, that no environment variable is read in `Get-FeelRefusal`, `Stop-FeelRefusal`, the `0h) FEEL GATE` block or `feel-lib.ps1`, and that `close-unit.ps1` names only `DAD_CLOSE_UNIT_STORY` and `DAD_ASSUME_ELEVATED` (C7 "Test seam"); shown failing against four seeds, each restored byte-identical.

### Added - a [feel] unit is tagged, built, reviewed over time and handed to the owner (S64: T64.1-T64.4)
`taskmap-agent` and `/taskmap` tag a task `[feel]` when its acceptance is experiential, give a story with an experiential Goal at least one such task in any project kind, tag OPEN tasks only on a re-run and report every tag added by task id. `/build` takes a `[feel]` unit in this order: ui-agent, ux-agent on the frames of `dad motion-check`, qa-agent with the motion check, playtest-agent in any project kind, then it relays the protocol, the contact sheet and the sign-off line and STOPS - it does not run `close-unit` for the unit. It pins the five exit codes (3 and 4 are UNVERIFIED, never a pass; no exit code closes or waives a feel gate), writes `[feel]` into the heading of an untagged unit whose motion is reported UNVERIFIED, lists open `[feel]` tasks and exempt ids at the end of a scope and says a standing answer never satisfies a feel gate. ux-agent reads motion on several frames from one page load (P1 static, P2 contradicting or under `no motion`), playtest-agent returns a look-and-feel protocol from STYLE.md `## Motion`, dev, ui and qa carry the R57 sentences (inject the clock and the random source; do not reshape continuous motion to make it unit-testable), and dev, qa, ui, hygiene, taskmap-agent and `/build` each say an agent never removes a `[feel]` tag and never writes `grades/feel-exempt.txt`.
What the suite holds, and what it cannot: the ANCHORS of these prompts (71 across nine files - taskmap-agent 8, taskmap.md 6, build.md 21, ux-agent 11, playtest-agent 8, dev-agent 4, ui-agent 4, qa-agent 7, hygiene-agent 2 - each seeded word by word, and in `build.md` the ORDER of the routing; the `build.md` cases are `S64 AC2`, `AC3`, `AC4` and `AC8 (build.md)`), and, in `S64 AC9 [e2e]`, that the scripts agree with the words: on a fixture with a second story, the heading `/build` is told to write (`### [ ] T13.1 - [feel] the upload tile develops in   (Story S13)`) makes `dad close-unit` refuse with the FEEL GATE line (exit 1, nothing ticked or committed) and `dad doc-stats -HumanGates` list the unit, the sign-off line of the refusal has the same flags in the same order as the line `build.md` relays (`-Id -Title -FeelReviewed -FeelNote`, `-UxReviewed` left out of the comparison), and the untagged T13.2 closes as before. It cannot hold that a model follows the prompts; that is seen in the owner's run (S67, T67.3). `S64 AC10 (roll-up)` holds that the 13 global files S61-S64 edited are ASCII with one line-ending style and that `global\agents\` still holds 18 files, equal to the keys of `agentModels`.
Measured by counting `Test-Case` lines in `test-kit.ps1` in each commit: 595 before T64.1, 596 after T64.1, 600 after T64.2, 605 after T64.3, 607 after T64.4 - 12 cases, all named `S64 ...` (`^Test-Case "S64` matches 10 at the T64.3 commit and 12 now). The two cases of T64.4 were shown failing against 15 seeds (10 on the e2e case, besides the 4 comparison seeds it runs itself, and 5 on the roll-up; each assertion has its own), every file restored and its sha256 checked; the filtered run (S64, S63, ASCII-only, line endings, all .ps1 parse): 44 passed, 0 failed. `global\` changed in S64 - the owner re-runs `install.cmd`.

### Added - dad dashboard: every close regenerates and commits _site/dash.html (S66)
`dad dashboard [-ProjectDir <dir>]` writes `_site\dash.html`, one status page for a project (R59): the design status, stories and tasks done/total, the next unit, each open story with its task progress, the grades, the blockers and the WAITS-FOR-HUMAN / `[human]` items, the recent closes and the current findings. Every figure is computed - through `doc-stats` (`-Json` and `-Findings`), the grade cards and `git log` - and only the narrative of `docs\STATUS.md` is composed, shown verbatim under a label that says so. The page is self-contained and offline (inline CSS, no external URL, no byte above 0x7F), in the kit's own palette with a light and a dark scheme, each state (done, under way, blocked, waiting on the owner) carried by a text label as well as a color, and its motion switched off under `prefers-reduced-motion: reduce`. It is deterministic: no wall-clock time, so two runs on the same tree write the same bytes, and the newest close is shown without its hash so the page does not change when its own commit lands. `close-unit` renders it after the Snapshot step and stages it into the close's own commit; a failed render is a WARN and never fatal, and a close that is refused rolls the page back with the Snapshot. `_site/` is tracked: `new-project` and `upgrade-project` write no ignore line for it.
Measured: 13 cases named `S66 ...` after T66.3 and 14 with T66.4's `S66 AC10b (documents)`; counting `Test-Case` lines in `test-kit.ps1` in each commit, 607 before T66.1 (ba0596e), 613 after T66.1, 618 after T66.2, 620 after T66.3 and 621 after T66.4 - 14 cases added. The kit's own `_site\dash.html` is 33004 bytes as committed by T66.3 (50ac7b4); the next close regenerates it.

### Two change-flow fixes found by the kit's own changes of 2026-12-03 (S46: T46.33, T46.35)
Applying three changes to the kit's own design (feel-finding-edges, upgrade-discard-notice, c7-owner-answers) hit two defects:
- `dad change-impact` looked for the Impact markers without skipping fenced lines. C7 quotes both markers in its own Format example, so a MODIFIED C7 got its Impact block written INTO the contract text, which the apply would have copied into DESIGN. The marker search now skips fenced lines (T46.33; a new case seeded against the old code, then the change-flow cases: 87 passed, 0 failed).
- `doc-stats -Findings` counted only the FIRST `no rework` line under an applied change's `## Follow-up`; every later one was reported as undecided forever. All lines count now (T46.35; a new case seeded against the old code; 37 passed, 0 failed).

### The offline-claim test is hardened (S37: T37.1, T37.2, T37.3, T37.4)
The S34 check that DESIGN makes no live "offline is the default" claim now proves itself in the suite. Test-only change.
- T37.1: in-suite seeded-claim and exclusion-disabled checks. Three seeded mutations were each caught by the new case: a wrong line number on the finding for a claim appended to the real text, blanking not skipped in the disabled variant, and the double-quote-span step skipped.
- T37.2: a `*(Reworded` note is blanked for at most 8 lines and an unclosed note reports an `unclosed` finding; a double-quote span is blanked only when it has no sentence-ending period followed by a capital.
- T37.3: `fully offline` is narrowed to its two real shapes, `agentic loop ... fully offline` and `fully offline ... DEFAULT`, so "Local mode runs fully offline" passes while the old Goal wording is still caught.
- Rephrased-claim patterns (`offline by default` and similar) are decided in T37.4: the owner chose (2026-12-03) to add all three (`offline by default`, `local-first by default`, `default backend is local`), each with a live and a quoted seed, and `/design` no longer says to "build fully offline" after the online contracts step.
- Measured: the S34 case now holds 18 assertion statements (4 before S37; several run per seeded shape in loops); the full suite at the story roll-up ran 579 tests, exit 0.

### Added - the documents of the patch line and the owner's verification run (S67)
T67.1 and T67.2 carry the documents of what the 0.64.2 line ships (the `[feel]` routing, the `doc-stats -HumanGates` listing, the findings for closed `[feel]` tasks, `dad dashboard`). The owner's verification run (T67.3) was made 2026-12-04 to 2026-12-05 in a scratch project outside this repository (a Node/SVG animated background), Edge `Edg/158.0.4370.45`, installed kit 0.64.1; the owner closed T67.3 at a console (commit 1621904). In the owner's run:
- `/proto` (AC3), SEEN: `docs\STYLE.md` `## Motion` held a dated decision with the Kind the owner chose, `- Kind: depth-layered drift - soft shapes wandering slowly behind a still, centred panel (decided 2026-12-04)`; the design doc held no motion mechanics; `/proto` offered a `dad motion-check` look.
- `/design`, `/taskmap`, `/build` (AC4), PARTLY SEEN: four `[feel]` tasks were tagged (T1.4, T3.7, T4.3, T5.4); `/build` stopped on the feel task and handed over the protocol, the contact-sheet path and the sign-off line; `dad doc-stats -HumanGates` listed them (4 open against a limit of 3). OPEN STOP DECISION for the owner: `/design` step 2c (two or three motion directions beside the palette, then WAIT for a pick) was NOT exercised - the Kind came through `/proto` only. The owner decided (2026-12-05): 0.64.2 is dated with this gap noted - step 2c is built and held by its cases, only the live run of it is missing from this verification.
- The gate was held at the console (S63 AC13), SEEN: the owner typed `YES` at a console prompt and `close-unit` ran there; the scratch project's commit carries `Feel-reviewed: random shapes colored differently in varying distance and motion across the screen with a panel centered in the frame elegant and calm`. The run used `-SkipVerify` for a roll-up test step because `Get-TestCount` did not read Node's summary (fixed by T46.39). No `Feel-host:` line was written then (T63.8 / T63.9 were not built).
- The contact sheet (AC5), SEEN: `MOVING`, pair scores 45.3 / 4.6 / 5.05 percent against a minimum of 0.5 percent read from `docs\STYLE.md` line 78; reduced motion `stops` at 0 percent; the owner confirmed the reduced-motion frames are marked on the sheet.
- The verdict (AC6), in the owner's words: "I like the motion of the site" - the motion built is the kind that was chosen.
Measured (2026-12-05): the full suite (`dotnet build` then `test-kit.ps1`, no `-SkipBuild`, no `-Only`) printed `719 passed, 1 failed, 2 skipped`; the one failure was `S67 AC8`, which fails until this heading is dated; the SKIPs were `python helpers compile` (python on PATH is the Store stub) and `S60 AC8 (chrome)` (its missing-Chrome half needs a machine without Chrome) - no browser case of S59-S61 went unrun. `test-kit.ps1` holds 715 `Test-Case` lines (569 at 0.64.0). `dad doc-stats -Findings` prints two findings, `[design]` (DESIGN.md is 253 KB) and `[feel]` (10 exempt tasks listed), against `[status]` and `[integrity]` at 0.64.0. A first full run hung for 85 minutes in the case that runs `dad doctor` through `cmd /c` with the background shell's input open; `dad doctor` by hand finished with 0 fail, and the re-run with input closed passed that case. Before: the 0.64.0 entry records 569 `Test-Case` lines, a filtered-run count of 567, a full run of `573 passed, 1 failed, 2 skipped`, and `-Findings` printing two findings (`[status]`, `[integrity]`).

## 0.64.0 - 2026-12-02

### The incident this release closes (measured, 2026-11-24)
A three-way bake-off built the same photo CMS on Sonnet 5.5 at high effort. The brief asked for uploaded photos to appear "slightly blurred in the distance" on an SVG background "that rotates the stock", behind a centred crystalline panel.

- Plain Claude (no kit) built what a person reads as depth: continuous drift across the screen every frame, speed tied to depth (far 5 px/s, near 17 px/s), blur, size and opacity plus atmospheric haze by depth, random position, tilt and bob, "rotate the stock" as a conveyor (drift off one edge, the next drifts in), and new uploads that "develop" in.
- DrDad /proto and DrDad design -> build both built a near-static slideshow: fixed slots (a 4 x 3 grid; 18 hard-coded positions), a 10-30 px or +/-12 px sway over 24-55 s, and a fade swap every 6 s. They had depth tiers and blur, but no parallax, no travel and no haze. The person immediately judged only the plain run's motion "correct".

Why the kit produced this:
1. architect-agent pinned the feel as contract C3 ("replace the oldest slot every 6 s", plus an exact drift formula dx = ((i*7)%5 - 2)*6), and /proto recorded "12 slots, 6 s rotation". Once feel was a contract, everything downstream built to it.
2. Testability pushed the design toward the static: the scene became pure functions with a seeded RNG so 538 unit tests could pin it.
3. ux-agent reviewed single screenshots. One commit says "hover, drift, reduced-motion ... UNVERIFIED", and another verified only the contract ("22 photos rotate within 13 s"). A still frame cannot show motion.
4. The feel review tool (playtest-agent) is routed only to experience/TEDD projects, so a "general" project whose key story is experiential never got a feel review.
5. The unattended run's standing answers let the agent stand in for the human look, so no human ever judged the feel. UNVERIFIED was recorded but never became a blocking human gate.

### Added - dad motion-check, the walking skeleton (S59)
`dad motion-check <url-or-html-file> [-ProjectDir <dir>] [-Browser auto|<path.exe>]` (contract C8, R56) loads a page ONCE in a headless Edge or Chrome over the DevTools Protocol, captures four frames from that single load (1000 ms settle, then 1300, 1500 and 1700 ms apart), scores every pair by the share of changed pixels (every pixel, a channel difference above 8) and says MOVING or STATIC. Exit 0 moving (or static while STYLE.md does not declare motion), 1 static where STYLE.md declares motion, 2 bad call, 3 no browser, 4 any other failure. A run writes `frame-00.png` to `frame-03.png`, `contact-sheet.png` (every frame labelled with its index and time) and `summary.json` (no BOM) into `<ProjectDir>\_tmp\motion-check\<yyyyMMdd-HHmmss>\`. After frame 4, in the SAME page load (the script holds one `Page.navigate` and no reload), it emulates `prefers-reduced-motion: reduce`, reads whether the page saw it, waits 300 ms and captures two more frames 1500 ms apart (`frame-04-reduced.png`, `frame-05-reduced.png`, marked REDUCED in another colour on the sheet); that pair is scored like the others and reported as `stops` (below the minimum) or `still moves`, never changing the exit code - the three normal pairs alone decide. The browser, its temp profile (`dad-motion-*`) and the protocol socket are cleaned up in a `finally` on every path. Measured on this machine (Edg/158.0.4370.45, `-SkipBuild -Only "S59"`): `static.html` scores 0%, 0%, 0% (STATIC, exit 1 where motion is declared) and reduced 0% (stops); `drift.html` 4.1927% on all three pairs (MOVING, exit 0) and reduced 0% (stops, the page saw the emulation); `random.html` 0%, 0%, 0% and its `frame-03.png` and `frame-04-reduced.png` hold the same pixels - one load (the spike measured 19% across two). Frame requests land at about 0, 1310, 2810, 4510 ms, the reduced pair near 4900 and 6400 ms. 14 `S59` cases, 9 of which SKIP when no Edge or Chrome is found; the new ones (reduced motion, the random layout, the clean-up, the single navigation) were each shown failing before the code (5 failed, 1 passed - the clean-up case, since the clean-up shipped with T59.1). The other parameters (`-Frames`, `-IntervalMs`, `-SettleMs`, `-Selector`, `-Out`) and STYLE.md's minimum line follow with S60.

### Added - dad motion-check in full (S60)
`dad motion-check` takes every argument of contract C8: `-Frames` (default 4, 3 or more), `-IntervalMs` (default 1500, 400 or more), `-SettleMs` (default 1000), `-Selector <css>` (every frame is clipped to the box of the first match, measured once after the settle; no match, an empty box or an off-screen box is exit 2), `-Out <dir>` (a directory made for the run, nested parents included; an existing FILE is exit 4), `-ProjectDir` and `-Browser auto|edge|chrome|<path.exe>`. There is no parameter for the minimum, the tolerance or the viewport. The intervals cycle through base - 200, base and base + 200 ms (1300, 1500, 1700 by default), and the page is MOVING when the pairs at or above the minimum are at least two thirds of the pairs, rounded up (2 of 2, 2 of 3, 3 of 4, 4 of 5, 4 of 6), compared on the unrounded score. The minimum is 0.05% unless the `## Motion` section of `docs\STYLE.md` holds one line `- Motion check minimum: <n>%`; a number below 0.05 is ignored with a warning on the console and in `summary.json`, a line that begins with those words and is not that shape in full (or two such lines) is exit 2 naming the file and the line, and the summary says whether the minimum came from `default` or from `<file>:<line>`. Whether motion is declared is decided by the `- Kind:` line alone: no STYLE.md, no `## Motion` section, no `Kind` line, `no motion`, `static` (any case) or a still-unfilled `<...>` placeholder is exit 0 with a note that names the case; two `Kind` lines are exit 2. The five exit codes are 0 MOVING (or STATIC with motion not declared), 1 STATIC with motion declared, 2 a bad call, 3 no browser or one that does not start (the message names what was looked for and the value of `-Browser`), 4 any other failure (the navigation, read from `errorText`; the protocol connection; a capture; the file system) - exit 3 and 4 never print MOVING or STATIC and are never a pass. At the start of every run the sweep (invariant iv) stops the browser processes an earlier, killed run left behind and removes the `dad-motion-*` profile directories under the temp folder: a process is matched ONLY by the text `dad-motion-` on its command line, never by image name, so a browser the user started is never touched (the case starts a second headless browser with another profile name and shows it still running); the run prints `swept <n> left-over browser process(es) of an earlier run` only when n is above 0, and a failure inside the sweep is a warning. The end-of-run clean-up of S59 is unchanged and also covers exit 2 raised while the browser is up and exit 4; a run that ends in an exit-2 `-Selector` fault takes away the directories it created for its output (`_tmp\motion-check`, the `_tmp` it made, every parent of a new nested `-Out`) and nothing that was there before. `docs\RECIPES.md` gains the working syntax of the tool (the five-bullet entry, reindexed and found by the index). Measured on this machine (Edg/158.0.4370.45): `sway.html`, a block that shifts a little in place, scores about 0.098% (0.0978-0.0981% between runs), 0.1352% and 0.1602% under the default minimum (3 of 3 pairs, MOVING, exit 0, frames requested at 0, 1300, 2800 and 4500 ms) and the same scores under `- Motion check minimum: 2%` (0 of 3, STATIC, exit 1, the minimum reported as the STYLE.md file and its line); `onload.html`, a block that moves for about 700 ms after the load, scores 0%, 0%, 0% with the default settle (STATIC) and, with `-SettleMs 0 -Frames 5`, 4.1797%, 0%, 0%, 0% (1 of 4 pairs, 3 needed, STATIC, exit 1). The sweep case started one headless browser with a `dad-motion-` profile and it showed 14 processes on their command lines; the next run reported 14 swept, a second browser with another profile name was still running afterwards, and a run that ended in exit 4 (a refused address) left no `dad-motion-` process or temp directory. 21 `S60` cases, 4 of them from the last task (the sweep, the RECIPES entry, its index half, the nested `-Out` clean-up): 13 SKIP where no Edge or Chrome is found, the index half SKIPs under `-SkipBuild` or without the built server, and the `-Browser chrome` half SKIPs on a machine that has Chrome. The new cases of the last task were each shown failing before the code (the sweep, the `_tmp` and nested-`-Out` clean-up, the RECIPES entry) and against a seeded defect (a sweep that also took a browser of another profile name; a clean-up that was skipped). Held by review only, not by a case: two frames of different size (exit 4) - there is no cheap fixture for it; the code path is the `Compare` call returning no result.

### Added - the motion of a UI is chosen by a person, in STYLE.md (S61)
`templates/_common/docs/STYLE.md` gains one `## Motion` section (R53): the kind of motion on a line `- Kind: <the kind of motion>` (the examples "parallax conveyor", "slow sway with fade swaps" and "static" stand in the comment above it), then how speed, blur, size, opacity and haze change with depth, what rotation or cycling looks like on screen, how an item enters and leaves, the reduced-motion behaviour, and a worked example in plain words that a person can picture. The two lines `dad motion-check` reads (contract C8) are there from the first day: the `Kind` line, a `<...>` placeholder that declares nothing, and the minimum line `- Motion check minimum: 2%` shown INSIDE an HTML comment, so a scaffolded project holds no line that begins with those words and nothing is declared or refused until `/design` writes the real line - that is the owner's open question of the story, answered with the commented example (the default stays 0.05%). `/design` step 2c now proposes two or three motion directions alongside the palette - a one-line rationale each and a recommendation - and WAITs for the owner's pick as for the visual direction; with the chosen direction it writes the `## Motion` section, proposes the `Motion check minimum` line (for example 2% where travel across the screen was chosen), gives a static UI the line `- Kind: no motion`, keeps the motion out of the design (no formula, easing, timing or coordinate in a requirement or a contract) and says that STYLE.md stays editable while the design is LOCKED. `/proto` records a dated motion decision in `docs/STYLE.md` under `## Motion` and NOT in the design doc (one exception under Rules, which holds the rule that decisions go into the design doc; proto.md stays at the 44 lines S49 allows), and offers a `dad motion-check <url>` look before it ends on a pass that built something that moves. The kit's own CLAUDE.md names STYLE.md in its `/proto` line. Existing projects are not changed: R53 changes the template, `upgrade-project` has nothing to do, and a project without the section simply declares no motion (C8). `global\` changed - `install.cmd` must be run again before a conversation sees the new step 2c and `/proto` text. Measured on this machine: 5 `S61` cases (AC1 the template, AC6 the scaffold and `doc-stats -Findings`, AC2 and AC3 `dad motion-check` on a freshly scaffolded project, AC4 + AC5 the command-file anchors), taking the suite from 538 to 543 cases; the filtered run `-SkipBuild -Only "S61"` ran 5 of 543 and printed 5 passed, 0 failed, 0 skipped here, where Edge is found; where no Edge or Chrome is found AC2 and AC3 SKIP (2 of the 5), the other three do not need a browser. The command-file case `S61 AC4 + AC5` was shown failing before the edit (14 missing anchors reported: nine in step 2c, four in `proto.md`, one in CLAUDE.md) and held 20 seeds at the task close, each a copy with one anchor taken out that must be reported as exactly that anchor (12 for step 2c, 7 for `proto.md`, 1 for CLAUDE.md); one seed of `proto.md` was first found to break a second anchor too and was corrected. At the story close the grade found two places in `proto.md` that still sent a motion decision to the design: step 3 of the loop now points at the exception ("a motion decision goes to docs/STYLE.md `## Motion`, not into DESIGN"), and the unlock offer says a motion-only decision needs no unlock because STYLE.md stays editable while the design is LOCKED - both as clauses on existing lines, so the file is still 44 lines. The case holds both as anchors (six for `proto.md` now) and 27 seeds (12 / 14 / 1); two of the older seeds remove text that now stands in two sentences and so must report exactly two anchors each; each new anchor was shown failing with its clause taken out of the real file, which was then restored byte-identical. That a model really asks and waits is not held by a case - it is seen in the owner's run (S65).

### Added - contracts pin behaviour and invariants, never feel (S62)
`dad doc-stats -Findings` gains the finding `[feel]` for a contract that pins an animation parameter (R54, contract C9): every contract of the design's `## Contracts` section - a `### C<n>:` heading or a lettered `#### C<n><letter>:` one - is read line by line, fenced code blocks included, against C9's four shapes, copied from the contract character for character. In words: a keyframes at-rule with its name and opening brace; an easing function (`cubic-bezier` or `steps`) with its first argument; a CSS `animation` or `transition` declaration that carries a duration; an offset or drift variable (`dx`, `dy`, `offset`, `offsetx`, `offsety`, `drift`) assigned an arithmetic expression. There is ONE finding per contract, naming the contract's id, the line number in the design file and the matched text - of the first matching line, top to bottom; each id owns only its own lines, so a line under a lettered sub-contract is named by the lettered id. The bare words (keyframes, easing, drift, offset, animation, transition), plain numbers with a unit and timings written as prose ("a new upload appears within 1 s") never match, and neither does a pattern text quoted in a contract. A line outside a contract - in a requirement, in another section, under a heading of `## Contracts` that is no contract heading - is not read, and a heading quoted inside a fence starts and ends nothing. A contract that carries the owner's line, a bullet `- Feel pinned by the owner <YYYY-MM-DD>: <what was asked>`, is skipped and listed once as `(info) contract <id>: feel pinned by the owner <date> - not reported`, which is printed with the findings and is not one of them; the bullet with no date, with nothing after the colon, or standing in another contract skips nothing. It is a finding and not a refusal: a WARN like `[style]` and `[ux]` that changes no exit code and blocks no close and no lock (`close-unit` and `source-stats -LockCheck` end the same on a fixture with five such contracts as without them); a design with no `## Contracts` section gets no `[feel]` line, and a check that cannot read the design costs one line `[feel] the contract check could not run: <message>` with exit 0. `[style]` keeps its one meaning; the second `[feel]` finding (closed `[feel]` tasks with no recorded review) follows with S63. `global/agents/architect-agent.md` gains one rule among the rules for a contract (12 lines; nothing that was there is reworded and the first four lines are unchanged): a contract pins what MUST HOLD - behaviour and invariants - with R54's three examples; it does NOT pin animation formulas, easing, exact timings or layout coordinates unless the owner asks for exactly that explicitly; those belong in `docs/STYLE.md` under `## Motion`, as tunable values together with the picture they produce; when the owner did ask, the contract carries the `Feel pinned by the owner` line, written ONLY with the owner's own words after the colon - never a paraphrase and never on the agent's own judgement; and `dad doc-stats -Findings` reports `[feel]` for a contract that pins such a parameter without that line. The rule describes the four shapes in words, so no line of the agent file is one the finding would report. `global\` changed - `install.cmd` must be run again before architect-agent reads the new rule. Measured on this machine: 7 `S62` cases (`S62 AC1 [e2e]` to `S62 AC7`), taking the suite from 543 to 550 cases; the filtered run `-SkipBuild -Only "S62"` ran 7 of 550 and printed 7 passed, 0 failed, 0 skipped (none of the seven needs a browser; AC6 SKIPs where git is not installed). The roll-up close (the close of T62.2, which runs the full suite) reports another number, `tests verified (557 test(s) ran)`, and both are right: 550 is what the `-Only` line counts under `-SkipBuild` (the cases it ran plus the ones it filtered out; the nine cases of the server section are never reached there), and 557 is the `passed` figure of the full run's summary line, which is what `close-unit` reads - a full run reaches 559 cases, 557 passed and none failed, which leaves two SKIPs on this machine. README's stated floor moved from "more than 500 checks" to "more than 550 checks" at this story's roll-up, because the first roll-up close was refused by the case `S48 AC1` (552 `Test-Case` lines in `test-kit.ps1` against a floor of 500, and the case allows fewer than 50 above it); the close after the move passed. For the kit's OWN design the finding printed no `[feel]` line before this story's work and none after it, and `S62 AC5` holds that over a copy of `docs\DESIGN.md` (with a control: one keyframes rule put under a contract heading of the copy is reported with its line number). The agent-file case `S62 AC7` was shown failing before the edit (five missing anchors reported) and holds five sentence anchors and three static facts with 32 seeds, each a copy of the text with one thing changed that must be reported as exactly that anchor or fact: 22 for the sentences (4 / 8 / 3 / 4 / 3 - a word taken out, or the sentence cut in two; three of the four for the owner's line take away its date, its bullet or the text after the colon, which the literal alone did not notice - found by qa on the real file - while C9 reads none of the three as the owner's line, so the case now holds the line in R54's whole form), 4 for the first four lines, 1 for a character that is not ASCII and 5 lines that C9's shapes match, each reported with its line number and the matched text. Eight seeds of the real file (one per anchor and per static fact) were each reported by the case, and the file was restored byte-identical. That a model obeys the rule is not held by a case - an agent file is prose for a model, and the suite holds its anchors.

### Added - the [feel] close gate and its console sign-off (S63, T63.1-T63.2)
`dad close-unit` gains the feel gate (R55, contract C9) - the shipped part of S63: T63.1 (54c16c5) and T63.2 (a1bf02c). A task whose heading line carries the tag `[feel]` - anywhere in the line, in any case, alone or beside another tag (`[FEEL]`, `[ui] [feel]`) - is accepted by how it looks and moves, and a PERSON has to look at it. Without the sign-off its close is refused: the line `[close-unit] FEEL GATE - '<id>' is NOT closed. Nothing was ticked or committed.`, the sign-off command line to type, exit 1, nothing ticked or committed, and one `block` row in the gate log. `-SkipVerify` does not skip the gate, and `-NoCommit` and `-AcceptShrink` do not turn it off; a `[feel]` task whose heading has no `(Story ...)` part is refused as well; a copy of `close-unit.ps1` with no `feel-lib.ps1` beside it closes nothing; an untagged task closes as it did before, also in a project that has an open `[feel]` task. The sign-off is `dad close-unit -Id <id> -Title "<short title>" -FeelReviewed -FeelNote "<what I saw>"`, typed by the owner at a console, and its refusals come in C9's order. First, with exit 1 and whether or not input is a console: `-FeelReviewed` on a task that is not tagged, on a story id or on an id that is no task (the message says which), and `-FeelReviewed` with no `-FeelNote`, with an empty one or with one of only spaces (the message names `-FeelNote`). Then, with exit 3, input that is not a console (`[Console]::IsInputRedirected`; an input that cannot be read counts as redirected): the two lines `NOT closed: a feel sign-off is the owner's own look, and input is not a console.` and `Run it yourself in a terminal:` with the command, and nothing is written - no tick, no commit and no gate-log row. A `y` piped in from cmd.exe or from PowerShell does not satisfy it, so a standing answer never does. A sign-off that passes ticks the task and commits it with a paragraph of its own in the commit message, `Feel-reviewed: <the note as typed>`, beside `UX-reviewed:` when both are given. `param()` gained `-FeelReviewed` and `-FeelNote` and nothing else. The owner's file `grades/feel-exempt.txt` exempts a task with a line `<id> # <reason>`, and the reason is REQUIRED: a line without a reason, a file of comments only and no file exempt nothing. An exempt task closes with the WARN `FEEL GATE EXEMPT`, which prints the reason, and with no `Feel-reviewed:` line. `feel-lib.ps1` (42 lines, dot-sourced, no work at load) is the one home of the tag test, the exemption reader and the sign-off command line (`Test-FeelTag`, `Get-FeelExemptions`, `Get-FeelSignOffLine`). Everything `close-unit` does once the refusals and the console check are behind it is ONE function, `Invoke-CloseUnitSteps`; dot-sourcing `close-unit.ps1` defines it and runs nothing, and that seam is how the suite holds the yes path - the tick, the commit, the paragraph - without a console (`S63 AC13 (seam)`). The gate acts on the id WRITTEN in the heading that would be ticked: `-Id T12.3` does not close a `[feel]` task `T12.3.1` or `T12.3-b` that stands before it, neither by T12.3's exemption nor by a sign-off for T12.3 (qa's finding on T63.1). The suite's line-ending scan leaves out `_tmp\`, as `Get-KitFiles` already did: `dad motion-check` writes its `summary.json` there with CRLF by design, which turned the Fast test red and refused every task close of the kit (seen 2026-12-02); the case `T63.2` holds it on a COPY of the kit - five scratch files under the copy's `_tmp\` and the six static scans pass, the same files beside the copy's scripts and the ASCII scan and the line-ending scan fail. `close-unit.ps1` and `feel-lib.ps1` are kit scripts - `install.cmd` must be run again before the installed `dad close-unit` has the gate. Measured on this machine: 14 cases - 13 named `S63` and the one named `T63.2` - 7 `Test-Case` lines from each of the two tasks (552 -> 559 -> 566, counted in each commit with the pattern of the case `S48 AC1`); the filtered run `-SkipBuild -Only "S63|T63\.2"` ran 14 of 566 and printed 14 passed, 0 failed, 0 skipped (2026-12-02). NOT in 0.64.0: T63.3-T63.5 - the refusal of a close after the tag was taken out of the heading, the `[feel]` listing and WIP count of `doc-stats -HumanGates`, the findings for closed `[feel]` tasks with no recorded review, for the exemptions and for a removed tag - and with them the taskmap tagging and the `/build` routing of S64 and `dad dashboard` of S66. They ship in 0.64.1 or later. In 0.64.0 no command and no agent of the kit tags a task `[feel]` - the tag is written by hand - and nothing reports a closed `[feel]` task that no `Feel-reviewed:` commit records. Known limits (docs/STATUS.md, 2026-12-02). The tag counts anywhere in the heading, so a task whose heading only NAMES the tag as its subject is gated too: nine of the kit's own tasks (T62.1, T63.1, T63.3, T63.4, T63.5, T64.1, T64.2, T64.3, T65.1) were exempted by the owner for that reason, and counting the tag only in the tag position is a candidate for a `/change`. D1: double quotes inside a `-FeelNote` are dropped from the `Feel-reviewed:` paragraph and a note that ends in a backslash is mangled (how PowerShell 5.1 hands an argument to git; `-UxNote`, `-Title` and `-Reason` share it) - write the note without double quotes. D2: a sign-off can be accepted and NOT recorded, with exit 0 - on a ticked `[feel]` task that already has its commit ("no duplicate commit made") and with `-NoCommit`. D3: the console check is a check on redirected input. It stops piped input and standing answers, but an agent with a shell can start a process that has a console of its own (qa did so on a sandbox fixture: exit 0, the paragraph written), and a process that dot-sources the script can call `Invoke-CloseUnitSteps`; `source-tier` and `change-apply` share the check. The gate stops accident and habit, not a deliberate bypass; the owner has asked for a `/change` that closes it (2026-12-02), to be written after this release.

### Added - the documents, the owner's short check and the numbers of 0.64.0 (S65)
`README.md`, `docs/GUIDE.md` and `CHEATSHEET.md` name what the 0.64.0 cut ships (T65.1, cc51d81), held by two cases. `S65 AC1`: the CHEATSHEET alone names `-FeelReviewed`, `-FeelNote`, `[feel]` and `dad motion-check`; README and GUIDE together name those four and `## Motion`, `FEEL GATE`, `Feel-reviewed:` (in one sentence with the note it carries), `grades/feel-exempt.txt`, `architect-agent` in one sentence with `not feel`, and `doc-stats -Findings` in one sentence with `[feel]`; and while `VERSION` reads 0.64.0 none of the three documents holds `dad dashboard`. `S65 AC2`: `dad` with no arguments prints one line for `dad motion-check <url>` and exits 1 as it did. The documents do not describe the `/build` routing, the taskmap tagging, the `-HumanGates` listing, the findings for closed tasks and removed tags or `dad dashboard` - each is documented with the patch that ships it (S67). The re-plan of 2026-12-02, the owner's decision: 0.64.0 is CUT at S59, S60, S61, S62 and T63.1-T63.2. T63.3-T63.5, S64 (the taskmap tagging and the `/build` routing of a `[feel]` unit), S66 (`dad dashboard`) and the owner's full verification run through `/proto` and `/build` ship in 0.64.1 and later; S67 carries that patch line - their documents, that run and the release of each patch. `site/` holds a what / why / how page and cheat sheet that is kept by hand: it is outside the design, it is not installed, and nothing rebuilds it when the documents change.

The owner's short check (S65 AC5, T65.2): the owner looked at `site/index.html` in a browser - the page and its playable flow map - and closed T65.2 at a console with the sign-off (b107141); the `Feel-reviewed:` paragraph of that commit reads: `site looked great, the current animations are sufficient for now`. The owner did NOT run `dad motion-check` and did not open its contact sheet or `summary.json` (the owner's answer, 2026-12-02): the run on record is an agent's, made at 20:39 while the page was built - exit 0, MOVING, 5.53, 5.33 and 4.19 percent between frames against the default minimum of 0.05, 0 percent between the two reduced-motion frames, Edge 158.0.4370.45. The owner released the cut on that look; the owner's own run of `dad motion-check` belongs to the full verification run that S67 carries.

The numbers of the release, measured 2026-12-02. `test-kit.ps1` holds 569 `Test-Case` lines (the pattern of the case `S48 AC1`) against 504 at the last commit before the release opened (d7bf5d6, counted with `git show`) - 65 more: 540 after S60, 545 after S61, 552 after S62, 566 after T63.2, 568 after T65.1, and 569 with the case `S65 AC8` of the release task. Counted as a filtered run counts them (the `-Only` line under `-SkipBuild`, which never reaches the cases of the server section): 538 before S61, 567 now. `dad doc-stats -Findings` on the kit's own repository: the number before the release is not recorded - neither the 0.63.0 entry nor the STATUS snapshot of 2026-11-30 holds it - and while this entry was written, before the closes of T65.2 and T65.3, it printed two findings and nothing else: `[status]` (the narrative of docs/STATUS.md is older than the units closed since) and `[integrity]` (T35.2, ticked by a doc-only commit that `close-unit` never made).

The full suite at the roll-up of this story (S65 AC7; the 0.63.0 entry records `507 ran` at the S57 roll-up): `test-kit.ps1` without `-SkipBuild` and without `-Only`, run once on the release tree before these numbers were written, printed `573 passed, 1 failed, 2 skipped`. The one failure was the case `S65 AC8` itself, which fails for as long as this paragraph holds its placeholder; every other case passed - 573 against the 507 of the S57 roll-up. The two SKIPs, with their reasons as printed: `python helpers compile - python on PATH is the Store stub, not an interpreter`, and `S60 AC8 (chrome): on a machine without Google Chrome, -Browser chrome exits 3 and the message names Chrome and the value 'chrome' - Google Chrome is installed - the missing-Chrome half needs a machine without it`. The second IS a browser case of S60, so by its letter S65 AC7 ("no browser case of S59-S61 is among them") is not met; it is read here as outside what that line guards, because the case skips where Chrome WAS found - the line guards against a browser that is installed and not found - and every other browser case of S59-S61 ran and passed. That reading is the orchestrator's and is reported to the owner with the release. With this paragraph written, the roll-up close of T65.3 ran the suite again as its gate (af3dc55): exit 0, `574 test(s) ran` - close-unit's count of the cases that passed; it does not print the SKIPs.

## 0.63.1 - 2026-11-30

A patch release from the /audit of 2026-11-30 (user documentation against the source), so the installed copy picks up its fixes before 0.64.0.

### Fixed
- doc-stats `-Findings`: a range such as `T46.26-T46.29` in a TASKS build-order note is read as two ids, each checked, instead of one undefined id; an applied change whose Impact says `DONE work to review: none` no longer gives a `[change]` line with a blank story id. Two new cases, each shown failing against the old doc-stats (2 failed) before the fix.
- The user documents match the source again: agent model pins come from `agentModels` in `models.json` through `install.cmd` (CHEATSHEET, grade-agent, taskmap-agent); the `/build` flow in GUIDE; the CHEATSHEET command table lists all 18 commands and `/audit [status | recover <file>]`; the `web` stack profile; `new-project.cmd <general|experience> [projectDir]`; `ingest_url` writes to `<docs>\web\`; the sensor tools and `transcribe.py`; the release steps (`package-kit`, the CHANGELOG rule); `/model` is described the same way in CHEATSHEET and GUIDE; `dad` with no arguments lists `gates-log` and `package-kit`.
- The COMMANDS doc that no template ever created is no longer named (GUIDE, librarian-agent). PUBLISHING names no hard commit count and its example trailer uses a `<model>` placeholder. UI-TOOLING says offline-capable, not offline.

### Changed
- `VERIFICATION.md` (0.60.0) and `PROPOSALS.md` (0.61.0) moved to `docs/archive/`.
- R59 (change status-dashboard-page, applied 2026-11-30) adds Story S66, `dad dashboard`, to the 0.64.0 plan; S51 was rescoped to the owner's 2026-11-27 decision (`quality` = Opus 5.5).
- The cases `S53 AC6` and `S57 AC7` no longer pin 0.63.0 as the current release; they hold that 0.63.0 has its dated heading with S53-S57.

## 0.63.0 - 2026-11-28

- T46.29 (change-apply): the apply is refused, before the console check, while anything under docs/changes is already staged (each path named), so its undo never un-stages the owner's work; an undo whose `git reset` fails prints a WARNING with the exit code and its UNDONE line no longer claims a clean index; a design path with a space is held by a case.
- T46.28 (change-apply): an ADDED R<n> or C<n> into a design with no item of its kind is the first item at the end of its ## Requirements or ## Contracts section instead of failing at step 5; a design with no such section heading is refused in the plan, before the console check, naming the section.
- T46.27 (change-lib): a proposal fence closes on AT LEAST as many backticks as it opened with (trailing spaces allowed), as the design-side reader already did; a fence that never closes is refused as `unclosed fence at line N` instead of a misleading missing-section message.
- T46.26 (S58 follow-ups): a models.json that is not valid JSON is one `ERROR: models.json is not valid JSON: ...` line, not a raw exception; dad doctor prints one WARN per agentModels table error; the S58 AC6 and AC12 cases build their own Cloud baseline (and AC12 asserts its exit code); install writes each pinned agent copy once.

### Changed - optional-tool test guards report SKIP (S35)
- test-kit.ps1 on a machine without python, dotnet, ollama or the GitHub Copilot CLI harness: the cases
  that need the tool now print `SKIP <case> - <reason>` (for example `python is not installed`, or
  `python on PATH is the Store stub, not an interpreter`) and count as skipped. They used to return early
  and count as PASS for work that never ran. Six guards in four cases; with every tool present nothing
  changes.
- The suite's static check for silent-PASS guards also catches a bare `return` behind a compound
  `$have*` condition (`-not ((Test-Path $f) -or $haveX)`) and behind `Get-Command <tool>`. Three cases
  added: that check with seeded violations, a text check on the six converted guards, and a child run with
  the tools hidden from PATH that shows SKIP for each guard and PASS for the old `return` shape.
- Not covered by the static check, on purpose (the comment in `Find-EarlyGuardViolations` has the full
  list): a guard on `$LASTEXITCODE`; a guard nested in a `try` or in an `elseif` / `else`; a condition that
  is not one `-not` expression as a whole; a block that is more than a bare `return`; cases not at the top
  level of the file. ONLY the two `$LASTEXITCODE` guards are additionally held by a text check on their
  exact spelling; the other shapes are held by nothing.
- Measured at the story's roll-up (2026-11-25): 372 `Test-Case` definitions (369 at 0.62.0), the full
  suite ran 378 and exited 0. On the dev machine `python` on PATH is the Microsoft Store stub, so one case
  that used to print PASS now prints `SKIP  python helpers compile - python on PATH is the Store stub, not
  an interpreter`.
- Found by this story's own close, not fixed in it (T46.24): `doc-stats` reported T35.2 as "ticked by a
  doc-only commit" because the October commit that CREATED the task contains "(T34.3 is [x]). Both S35
  tasks ... (T35.2 also ...": its pattern matches any added line with `[x]` and, later, the id. The close
  evidence counted that finding, so S35's grade is capped at B by a false positive.

### Added - the installer's sandbox skip branches are tested with the tools present (S36)
- test-kit.ps1: the `DAD_INSTALL_SANDBOX` skip branches of install.ps1 are now exercised with stub npm,
  node, code, ollama and copilot first on the child's PATH, for `-Cloud`, `-Local`, `-Hybrid` and
  `-Cloud -CopilotCli`. Until now every sandboxed install ran on a PATH without those tools, so the
  "tool exists" side of each branch, and its `SKIP (sandbox)` line, was never reached. Each case asserts
  the SKIP lines of its mode, exit 0, an unchanged snapshot of the real machine, and a stub-log
  allow-list: the stubs only log their arguments and exit 0, so a call that should have been skipped is
  visible nowhere else. Allowed are `npm view <pkg> version`, `node --version`, `copilot --version`,
  `claude --version` and `ollama list`; anything else fails the case and is named.
- One more case proves the allow-list check can fail: in two TEMP copies of the installer one skip branch
  each is un-nested (`code --install-extension`, and the `ollama pull` in `Ensure-OllamaModel`); the stub
  log then holds the forbidden call and the check throws for it. The repository's install.ps1 is compared
  by SHA1 before and after; where git is available, the exit code of `git diff --quiet -- install.ps1`
  must also be the same before and after. (That command compares the working tree with the index, so
  the first version of the check, which required 0, failed on any unstaged edit of install.ps1.)
- After the story's review, two more cases. One runs `-Cloud` with a stub `claude` on PATH whose
  `--version` prints 0.0.1: the installer reports `[harness] update available: 0.0.1 -> 99.0.0` and then
  `SKIP (sandbox): npm install -g @anthropic-ai/claude-code`, and the stub log holds `claude --version`
  and nothing forbidden. The other launches no installer: it seeds stub logs and requires the allow-list
  check to throw, naming the line, for `npm install -g x`, `ollama create x`, `ollama pull x`,
  `code --install-extension x` and `npm view x version extra`, to throw for an empty and for a missing
  log, and to pass for the measured clean log, also with `claude --version` and `node --version` added.
- `Invoke-SandboxInstall` (the suite's helper) takes an optional extra PATH directory and an alternate
  script path, both accepted only under %TEMP%. Before the helper changed, the stubbed
  `-Cloud -CopilotCli` run was done by hand (runs A, B and B2) with the real machine's state recorded
  before and after.
- Measured (2026-11-26): the stub log of the `-Cloud`, `-Local` and `-Hybrid` runs is `ollama list`,
  `npm view @anthropic-ai/claude-code version`, `copilot --version`, `npm view @github/copilot version`;
  `-CopilotCli` adds a second `copilot --version`; the stub `claude` adds `claude --version` after
  `ollama list`. 379 `Test-Case` definitions (372 before the story); the full suite printed
  `== 385 passed, 0 failed, 1 skipped ==` (378 before) and exited 0.
- Not covered: the claude and copilot `npm install` branches and the USER Path / `DAD_HOME` writes are
  not un-nested in the mutation case, on purpose - un-nested they would reach a real request to localhost
  or the real registry - so for the three `npm install` skips the suite shows that the SKIP line is
  printed and that no `npm install` reaches the log, not that the case fails when the skip is removed.
  The stub tools are `.cmd` files, so a call that does not go through PATH is not seen by the log.

### Added - `test-kit.ps1 -Only <regex>` and a Fast test for this repository (T46.25)
- `test-kit.ps1 -Only <regex>` (and `test-kit.cmd`, which passes its arguments on) runs just the cases
  whose name matches the pattern, case-insensitive. A case that does not match is not run and is not a
  pass, a fail or a skip. Before the summary one line says `-Only '<regex>': ran <n> of <total> case(s)`;
  the summary line `== <p> passed, <f> failed, <s> skipped ==` is unchanged, so close-unit reads a filtered
  run's count from it as before. A pattern that is not a regular expression exits 2 before the first
  case; a pattern that matches no case exits 2 and prints no summary - a green run of nothing verifies
  nothing. Without `-Only` the output and the exit code are what they were.
- This repository's CLAUDE.md has a `- Fast test:` line, so close-unit now runs the kit's quick static
  checks on every task close here (it ran the build only): PowerShell parse, the if-expression and
  unassigned-variable checks, config JSON, ASCII-only text, line endings, VERSION and the README banner,
  the dev-path placeholder and the inventory cases. Its validation gate now reads: per task the cases the
  change touches, with `-Only`; the full suite at the story roll-up, at the story-level close and before a
  release; CI always the full suite. By the owner's decision of 2026-11-26.
- Five cases added, four of them child runs of the real suite: one case selected by its exact name, a pattern
  that matches nothing, an invalid pattern, the same selection through `test-kit.cmd` from cmd.exe, and a
  text check of the summary's shape, of close-unit's count on a filtered run and of CI's command line.
- Measured (2026-11-26): the Fast test selects 22 of the 382 cases a `-SkipBuild` run reaches and takes
  about 30 seconds through close-unit's own runner, about 19 of them in `kit text is ASCII-only`. 384 `Test-Case`
  definitions (379 before); the full suite printed `== 390 passed, 0 failed, 1 skipped ==` (385 before)
  and exited 0 in 16.7 minutes.
- The known cost: a filtered run misses a case that pins the changed behaviour under an unrelated name;
  the full run at the story close is what catches it. The pattern in the `Fast test:` line matches case
  NAMES, so a renamed case drops out of it without a failure.

### Changed - the `quality` alias resolves to Opus 5.5 in Cloud and Hybrid
- `models.json`: the `quality` alias's `cloud` id is `claude-opus-5-5` (it was `claude-fable-5-2`), so
  `dad use-model quality` selects Opus 5.5 in Cloud mode and the agents R58 puts on `quality` will be
  pinned to it. By the owner's decision of 2026-11-27, because of Fable's usage limits. The Local model
  behind the alias (`qwen3-coder-next-cc`) is unchanged. DESIGN R9 and C10's worked example, README and
  CHEATSHEET say the same; the S51 case that holds the table expects it and asserts that a Cloud install's
  closing lines name no Fable id. 36 cases matching the manifest, the tiers and the documents passed in a
  filtered run.

### Added - a model pinned per agent, set by the installer (S58)
- The table: `models.json` has an `agentModels` object, one entry per agent (18 agents -> an alias of the
  same file). The installer reads it; `dad doctor` and the suite read it too. The repository's
  `global\agents\` files carry no model line and a static case holds that.
- The line: for each agent the installer writes ONE `model: <cloud id>` line, last in the frontmatter, into
  the installed copy under `%USERPROFILE%\.claude\agents\`. The id is the alias's `cloud` id (for example
  `quality` -> `claude-opus-5-5`).
- Modes: Cloud and Hybrid pin all 18 agents. Local has no pins - every agent runs on the conversation's
  model, and an install in Local removes the lines a Cloud or Hybrid install wrote. A mode change rewrites
  or removes the pins; a repeat install changes no byte.
- Validation at the start of every install, before anything is written: an `agentModels` value that is not
  an alias, a model id where an alias belongs, or an alias with no cloud id is an ERROR that ends the install
  with nothing changed (also in Local); a key without an agent file is a WARN, the install goes on and no
  copy is made for it.
- `dad doctor`: an OK line `agent model pins` (the count and the mode), and one WARN `agent pin mismatch`
  that names every agent whose installed pin differs from the table, was deleted, or was added in Local.
- Untouched: `use-model` neither reads the table nor changes an agent file; the Copilot CLI copies under
  `.copilot` get no `model:` line; uninstall needed nothing new.
- The real run (T58.1, owner, 2026-11-27): Claude Code 2.1.321, conversation on `claude-sonnet-5-5`, the
  agent answered on `claude-haiku-5-5`, read from the run's transcript JSON (the agent's own
  `subagents\agent-*.jsonl` under `%USERPROFILE%\.claude\projects\`, its `"model"` field;
  CLAUDE_CODE_SUBAGENT_MODEL not set): YES. So a `model:` line in an agent file decides which model answers.
- Measured (2026-11-28): 21 `Test-Case` definitions named `S58` (20 from T58.2 to T58.6, 1 from T58.7, the
  documents case); `test-kit.ps1 -SkipBuild -Only "S58"` ran 21 of 403 cases, 21 passed, 0 failed, 0 skipped.
  Full suite at the roll-up (2026-11-28): the first run was refused at 410 passed, 1 failed, 1 skipped -
  S52 AC1 caught a T58.3 test helper spelling the previous placeholder name as a literal (now built by
  concatenation, as S52 asks); the second run exited 0 with 411 cases run and 0 failed.

### Added - a LOCKED design is changed through a proposal (S53)
- `dad change-impact <name>` checks `docs/changes/<name>/proposal.md` against the design it names (contract
  C7). On a proposal holding MODIFIED requirements it writes `Base: <hash>` under each operation heading that
  has none and rewrites the Impact block between the two markers: five lines, always in the same order, an
  empty list written `none`. A fault (a missing proposal or design, an id the design lacks, a MODIFIED with
  no text, a stale `Base:`, any ADDED, any REMOVED, any contract id) is printed with the id and the run
  writes nothing and exits 1. A name that is not lowercase kebab-case exits 2 before any file is read. The
  proposal is the only file it writes.
- `change-lib.ps1` is the one home of the name check, the base hash, the item boundary finder, the proposal
  parser and the Impact lines; `change-apply` (T53.2) and `doc-stats` will dot-source it.
- `dad change-apply <name>` (T53.2, T53.3) applies a validated proposal to the design, in the owner's
  terminal only. It refuses first and asks last: a bad name (exit 2), a project that is not a git repository,
  a fault in the proposal, a MODIFIED with no `Base:` line and a design whose `Status:` is not LOCKED all exit
  1 with `NOT changed` and their cause, before the console check; input that is not a console exits 3. On
  the owner's yes one function, `Invoke-ChangeApplySteps`, does seven steps and prints a line for each: it
  writes the amended item and one stamp line (`Amended <date> (human), change <name>.`), runs
  `source-stats -LockCheck`, puts the original `Status:` line back byte for byte, rewrites the proposal's
  status to `APPLIED <date> (human)`, moves the folder to `docs/changes/archive/<date>-<name>/`, reindexes,
  and makes ONE commit `change <name>: R2 modified` as `DrDad <drdad@local>`. A failing step stops the run and
  names itself; the roll-back of a failed step is T54.5. This version applies MODIFIED requirements only.
- Measured for T53.3: 3 cases added (14 `Test-Case` definitions with S53 in the name, 11 before); the
  filtered run of the S53 and static cases ran 35 of 417 and printed `35 passed, 0 failed, 0 skipped`
  (3 failed against the stub first). qa then held the three apply cases to the Acceptance: they SKIP under
  `-SkipBuild` (a filtered run printed `15 passed, 0 failed, 3 skipped`) and pass in a build run (3 of 3).
  Full suite at the story roll-up (2026-11-28): exit 0, 425 cases run, 0 failed.

### Added - ADDED and REMOVED requirements, every refusal before the question, and an all-or-nothing apply (S54)
- ADDED and REMOVED requirements (T54.1 to T54.3): `dad change-impact` validates them against the design with
  every validity rule of contract C7 (an id that exists, an id never reused after a tombstone, no text, no
  Reason or Migration, one id twice) and keeps a stale `Base:` in place and names it. Items are cut at fenced
  code blocks, so a fenced line never starts or ends one (T54.2). The apply writes C7's worked example: a
  REMOVED requirement leaves a one-line tombstone, MODIFIED and ADDED each get one stamp line, and the one
  commit subject lists the ids in heading order.
- Refusals before the console check (T54.4): `dad change-apply` now refuses, naming every cause, a stale
  `Base:`, an ADDED id that is taken, an archive folder that already exists and an uncommitted design - all
  through ONE function that the script body and `Invoke-ChangeApplySteps` share.
- The undo (T54.5): a failure at any step after the owner's yes (a failed lock check, a refused commit, a
  missing `local-tools.exe`, a failed reindex, a throw) puts the design, the proposal and the archive folder
  back byte for byte, the design LOCKED, the proposal `Status: PROPOSED` in `docs/changes/<name>/`, nothing
  staged and no commit. One function does it, prints `UNDONE: ...` and the step that failed, reindexes once
  more (a failure there is a WARN) and says so loudly, without rewriting history, if HEAD moved.
- Measured for S54: 15 `Test-Case` definitions with S54 in the name (13 before T54.5, 2 added by it, the lock
  check and the refused commit; both failed against the previous apply first, which left the design
  changed). The filtered run `-Only "S53|S54"` of a build run ran 31 of 443 cases and printed
  `31 passed, 0 failed, 0 skipped`; under `-SkipBuild` the apply cases SKIP.
- Found by qa on T54.5 and fixed before the close: the apply's one commit had no pathspec, so a file the
  owner had staged elsewhere went into the change commit. It now commits the design and `docs/changes` only,
  and anything else staged stays staged (a 16th S54 case; it failed against the previous apply). The build
  run of the S53, S54 and static cases then printed `37 passed, 0 failed, 0 skipped`.
- Full suite at the story roll-up (2026-11-28): exit 0, 443 cases run, 0 failed.
- From the S54 grade (iteration 1, B; iteration 2, A), fixed before the story close: AC11's forms of the
  Impact block had no case - three now hold them (ids ordered by number, R2 before R10, which a text sort
  fails; R20 does not cite R2; both `No story covers:` forms; an ADDED item with no blank line before it,
  with and without a blank line after the last requirement); a line that STARTS with inline code (three
  backticks closed on the same line) no longer opens a fence that hides every later requirement; and
  `Reason:` / `Migration:` are parsed once, in the library. 20 `Test-Case` definitions now carry S54 in the
  name; a build run of `-Only "S53|S54"` ran 36 of 448 cases and printed `36 passed, 0 failed, 0 skipped`.
  The story-level close runs the full suite again.

### Added - contracts and lettered sub-contracts go through the same proposal (S55)
- Contracts in `dad change-impact` (T55.1): a proposal may name `C<n>` and `C<n><letter>` ids. A contract's
  text goes in ONE fence of four backticks (three suffice for a text with no fence) with its own heading line
  included; the item is the contract's lines up to the next heading of its level or higher, a whole `### C1`
  takes its sub-contracts with it, and `Base:` hashes those lines. A fenced `### C5:` or `- [x] R2:` line
  never starts an item. An id under or of a tombstone, a lettered id with no parent, and a proposal naming
  both C1 and its own C1b are refused by name.
- The apply (T55.2, T55.3): C7's second worked example is written as specified - a MODIFIED contract gets
  ONE `Amended` stamp bullet under its heading (a whole `### C1` stamps the parent only), a REMOVED one keeps
  its heading over one line and, for a whole `### C1`, names its sub-contracts (`, with C1a, C1b`), and an
  ADDED `C<n>` goes after the last `### C` item while an ADDED `C<n><letter>` goes directly after its parent.
- One proposal, both kinds, all or nothing (T55.4): the S53 scope fence is gone. Step (5) orders every
  operation REMOVED, then MODIFIED, then ADDED whatever its kind, and the commit subject lists the ids in
  heading order (`change mixed-one: R2 modified, C1b modified`). A stale contract `Base:` is refused by
  name before anything is written, so the requirement of the same proposal is not changed either; the
  fenced decoys stay byte-identical.
- Measured for S55: 15 `Test-Case` definitions with S55 in the name (found with `Select-String`). The build
  run of `-Only "S53|S54|S55|..."` plus the static cases ran 67 of 463 cases and printed
  `67 passed, 0 failed, 0 skipped`; under `-SkipBuild` the filter `-Only "S55"` ran 15 of 454 and printed
  `8 passed, 0 failed, 7 skipped` (the apply cases skip). The story close measures the full suite.

### Added - `/change`: the way into a LOCKED design, named where a model would otherwise unlock or stop (S56)
- The command (T56.1): `global/commands/change.md`, `/change <summary>`, writes a proposal under
  `docs/changes/<name>/` with a skeleton that passes `dad change-impact`; the design stays LOCKED, and the
  owner applies the proposal with `dad change-apply` at a console. Re-run `install.cmd` to get it.
- Usage and documents (T56.2): `dad` with no arguments lists `dad change-impact` and `dad change-apply`;
  README, GUIDE and CHEATSHEET name `/change`, both commands and `docs/changes/`.
- Four pointers (T56.3): `/design` on a LOCKED design names `/change` before it offers to unlock; the gap
  text of `/spec` and of `/build` names it; the kit's own CLAUDE.md names it in its mode list and beside
  "never edit DESIGN prose when LOCKED".
- The template line and its delivery (T56.4): `templates/generic/CLAUDE.md` has the same `/change <summary>`
  list line between `/taskmap` and `/spec`, and names `/change` in the never-edit line. It is the only
  `templates\*\CLAUDE.md`, so no other template needed the line. `upgrade-project.ps1` is unchanged: `## Modes`
  is a kit-owned section it replaces whole from the generic template, so an existing project gets the line
  through that refresh, a second upgrade changes nothing, LF stays LF and CRLF stays CRLF, and a hand edit
  of the section is overwritten as before.
- Measured for S56: 11 `Test-Case` definitions with S56 in the name (found with `grep -c '^Test-Case "S56'`),
  five of them added by T56.4 (the template walk with its seeds, and AC7 a-d). The filtered run
  `-Only "S56|S50|upgrade-project|new-project|ASCII-only|line endings|placeholder preserved"` ran 31 of 481
  cases and printed `31 passed, 0 failed, 0 skipped`; `-Only "S56|S50|S27|upgrade|new-project|template"` ran
  40 of 481 and printed `40 passed, 0 failed, 0 skipped`. The story close measures the full suite.

### Added - the [change] findings, the close-unit WARN and `/change follow-up` (S57)
- The index (T57.1): `docs/changes/archive/` is left out of the index (`Rag.cs`), and the index the apply
  makes does not hold the applied proposal; an active `docs/changes/<name>/` is indexed as before.
- The findings (T57.2, T57.3): `dad doc-stats -Findings` reports a `[change]` line for an ACTIVE proposal that
  names an id the design lacks, for one whose `Base:` is stale, for an APPLIED change with a DONE story still
  undecided on `DONE work to review`, and for an ADDED id no story heading cites. The last two name
  `/change follow-up <name>`. A story is decided by a rework task whose `Refs:` line contains `change <name>`
  or by a `## Follow-up` line `- <date> S<n>: no rework - <why>` in the archived proposal.
- The close WARN (T57.4): `close-unit` prints a WARN, and closes exactly as it would without it, when the unit
  it closes cites an id that an ACTIVE proposal modifies or removes; a proposal it cannot read gives a
  "NOT checked" WARN. It is never a refusal and has no flag.
- `/change follow-up <name>` (T57.5): the after-apply section of `global/commands/change.md` (the argument-hint
  already advertised it). It reads the archived proposal's Impact block, hands ADDED ids to `/stories`, asks
  the owner "rework task, or no rework and why" for each DONE story, writes the owner's reason under
  `## Follow-up`, and makes one commit by `DrDad <drdad@local>`. `/stories` and `/taskmap` each accept the
  Impact list; README, GUIDE and CHEATSHEET name the `[change]` findings, the command and the WARN. Re-run
  `install.cmd` to get the command text.
- Measured for S57: 18 `Test-Case` definitions with S57 in the name, four of them added by T57.5 (the
  follow-up anchors with a seed per anchor, the argument-hint, the documents with their seeds, and the release
  heading). The filtered run of T57.5 ran 72 of 499 cases and printed `68 passed, 0 failed, 4 skipped`
  (the four skips need the built server). The full suite at the S57 roll-up: 507 ran, exit 0 (the close's
  count, `grades/S57_EVIDENCE.md`); the runner counts more cases than the file has `Test-Case` lines, so
  README's floor of "more than 500 checks" holds on the 507. The grade follow-up adds one case, the garbled
  proposal (S57 AC4), and the shared `Test-ChangeNoRework` helper in `change-lib.ps1`.

## 0.62.0 - 2026-11-25  "truth pass"

Recommendation 1 of the external review of 2026-11-24, plus the owner's decisions of the same day. No new
gate. Built through the kit's own loop: stories S47 to S52, every unit closed by close-unit. Existing
projects: run `upgrade-project.cmd`. Every machine: re-run `install.cmd` - hooks, `dad` and the live
commands and agents use the INSTALLED copy.

Measured on this source:
- the review's run (0.61.0): 306 cases, 4 failures - all from an 8.3 short-form path or
  `NoDefaultCurrentDirectoryInExePath=1`
- after S47, in an emulation of that environment (TEMP in 8.3 short form, the variable set, no `.` in
  PATH): 317 passed, 0 failed, 0 skipped
- at release: 369 `Test-Case` definitions (346 after S52; 306 cases in the review's run); the full suite ran 376, 0 failed
- the ratchet's own tests row for this repo: 187 before (it did not scan `.ps1`), 556 after
- `docs/DESIGN.md`: 39 requirements before, 47 after
- `dad doc-stats -Findings` on this repo: 10 lines before the back-fill of 2026-11-25 (six `[scribe]` hand-closed
  stories, `[integrity]` 26 units with no commit, two `[taskmap]`, one `[status]`), 0 after

### Fixed - a project path in 8.3 short form let the scratch sweep delete a file git tracks (S47)
- tidy.ps1 built its list of tracked files from Resolve-Path (which KEEPS a short form such as
  `C:\Users\KOVERM~1\...`) and compared it with Get-ChildItem's FullName (always long). No tracked file
  matched, so `tidy -Fix -TmpOnly`, and the story-close sweep that calls it, deleted tracked files under
  `_tmp\`. Reproduced on a real short path: "removed=2 kept=0". tidy.ps1, close-unit.ps1 and ratchet.ps1 now
  take the project path in its long form once; a drive root is not trimmed to a drive-relative `C:`.
- The same short path, with the project under a folder named `_tmp` or `bin`, made close-unit treat a stale
  build output as current and refuse a valid grade-card citation. Both are held by cases now.
- NOT done: about twenty other scripts resolve the project path the same way (T46.19).

### Fixed - four suite cases failed on a machine with a short-form TEMP or a strict cmd.exe (S47)
- The S29 and S33 install-conflict cases compared a short-form profile path with long FullNames; the S21
  AC5 fixture ran a bare `runtests.cmd` through `cmd /c`.
- The suite now pins the strict shell for its own process (the variable set, `.` removed from PATH), so a
  bare-name fixture fails on every machine, not on one. Found on the way: a literal `.` in PATH hides the
  failure, which is why it never showed on the dev machine.

### Fixed - the ratchet did not count the kit's own suite (S47)
- ratchet.ps1 scanned .cs, .py, .js and similar for `[Fact]`, `def test_`, `it(` ... and never `.ps1`. A
  deleted `Test-Case` went unnoticed. It now counts lines starting `Test-Case "..."` in a `.ps1` (and
  Pester's `It` in `*.Tests.ps1`), outside `_tmp\`. A suite file that cannot be read is named and not
  compared for that run. No other language's count changed (measured on a mixed fixture: 9 before, 9 + 5
  after).

### Changed - the documents say what the code does (S48)
- README: a suite-checked case floor instead of "270 checks"; `closed:close-unit` is a stamp in the story
  heading, the commit trailers are `UX-reviewed:`, `Playtested:`, `Shrink-accepted:`; gates-smoke provokes
  three gates; what the status guard does and does not guarantee.
- CHEATSHEET leads with Cloud; everything local-GPU-only sits under one Local-mode section (124 old
  non-blank lines: 111 verbatim, 13 reworded, 0 dropped).
- SECURITY.md states, per mode, what leaves the machine - and the uncomfortable parts: an unattended
  install installs Claude Code by default; the installed allow-list lets the agent run git, npm and
  PowerShell without asking. That list is permissive on purpose (the owner's decision) and the document
  says so and why. The root settings.json is documented as the Local-shaped install template.
- SUBAGENTS.md: 18 agents, not "ten"; the real /build flow.
- Who writes docs/STATUS.md: close-unit writes the Snapshot through doc-stats; the librarian composes the
  narrative and the orchestrator applies it. The librarian was told to write a file it has no tool to
  write; librarian-agent.md and audit.md now describe a procedure that can be followed.
- README and GUIDE describe the commands and rules 0.60.0 and 0.61.0 added (T46.18).
- CORRECTION to the 0.60.0 entry below: it says the kit repo "still tracks its own docs/API-SURFACE.md.
  Nothing in this change deletes it". The first close-unit run in this repo (T47.1) removed it, as
  close-unit does for any project.

### Added - a status-guard refusal is logged (S48)
- dad-status-guard.ps1 writes one `block` line (gate `status-guard`) per refusal; an allowed or
  overridden run writes nothing.

### Added - /proto is the recommended path for a small job, and it checks its own work (S49)
- README and GUIDE say when to reach for `/proto` (a script, a one-file tool, a spike, a change that fits
  in one sitting), what it gives up (no locked contract, no task map, no per-unit grade) and when to switch
  to `/design`.
- `dad proto-check -Title "<topic>"` (proto-check.ps1): the project's `Build:` command, then `Fast test:`
  when CLAUDE.md has one, else `Test:`, then a commit of what the pass produced. GREEN commits. RED (build
  or tests) commits nothing and says what failed. YELLOW commits but warns and writes no "verified" stamp:
  a test command that exits 0 with no test count (the owner's decision), and a project with no test command
  at all. Gate id `proto-check`.
- `/proto`'s options step asks about command-line conventions before any code is written: what `--help`
  prints, the exit codes, stdout against stderr, the argument style. The answer is a dated decision.
- verify-lib.ps1 now holds the build/test helpers close-unit and proto-check share.

### Changed - upgrade-project adds the human-gate WIP limit (S50)
- A project whose CLAUDE.md has no `Human-gate WIP limit` line gets `- Human-gate WIP limit: 10` under its
  human-in-loop heading (the owner's decision; it used to be an OPTIONAL note, so the limit was silently
  off). `- Human-gate WIP limit: off` declines it and the next upgrade leaves it alone. A project that has
  the line is byte-identical after the upgrade. New projects still start at 3.
- close-unit and doc-stats read the line with or without a list bullet.

### Changed - the model lineup (S51; the Local measurement is still owed)
- Cloud: `quality` -> `claude-fable-5-2`; `coder`, `oss` -> `claude-opus-5-5`; `dev`, `gemma` ->
  `claude-sonnet-5-5`; `fast` and the small fast model -> `claude-haiku-5-5`. `dev` stays the install
  default. Fable is priced above Opus and is not offered to an organization on zero data retention; the
  documents say so where the aliases are listed.
- Local: `coder` is `qwen3.8-27b-cc` from `qwen3.8:27b` (about 18 GB). It has NOT yet been measured in the
  kit's loop (T51.3, a human step) and the documents say so. `quality` (`qwen3-coder-next-cc`) remains the
  local recommendation for `/build`.
- `qwen3-coder-30b-cc` is recorded in models.json as retired: `uninstall -Full` still removes it and `dad
  doctor` notes it, so an 18 GB model is not orphaned silently. install.ps1 takes every id from the manifest.

### Changed - the product is called DrDad everywhere a user sees it (S52)
- Banners, usage text, the Stop-hook message, script headers. The kit commits as `DrDad <drdad@local>`;
  scaffold and upgrade subjects start `DrDad scaffold:` / `DrDad upgrade:`. History is not rewritten.
- `~/.bashrc`: install writes `# >>> DrDad >>>` and REPLACES a block written under the old name; uninstall
  strips either. A project pre-commit hook with the old header is recognised as the kit's and renamed in
  place.
- The dev-path placeholder is `C:\Projects\Claude\MCP\DrDad`; install rewrites both the new and the old
  form.
- package-kit no longer ships `_tmp\` (it copies the live folder, and the scratch folder went with it).

### Fixed - a close that was refused still made its commit (T46.22)
- `close-unit -Id S1 -RequireGrade` with a grade card that fails the check printed the FAIL and "close-unit
  INCOMPLETE", exited 1 - and committed `S1: S1 polish` anyway. The next close took that commit as proof
  that the story had its story-level close, so the grade gate held for one run. Found by qa on a fixture.
- A close that has any problem when it reaches the commit step now makes NO commit and puts back what it
  wrote: the tick, the story marker, the STATUS Snapshot, the RECIPES rows, the close evidence, an archive
  move. The unit's own source changes stay in the working tree. Its output shows one `UNDO` line in place
  of the `ok task -> [x]` / `ok story -> DONE` lines, which `/build` and `/spec` act on.
- BEHAVIOUR CHANGES that follow from "non-zero exit = not closed": (1) a close whose only problem is the
  reindex (`reindex failed`, `local-tools.exe not built`) used to commit and exit 1; it is now refused
  after its build and tests passed, and the message names the way through (fix it and close again, or
  close again with `-NoReindex`). On a machine whose embedding backend is down that is every close.
  (2) a project with no git repository used to keep its tick with exit 1 on every close; now nothing is
  kept (`-NoCommit` is the way through). (3) a refused `-NoCommit` close is undone on disk too.
- The grade cap binds when the same run wrote the evidence (a project with no task map): only the
  requirement to QUOTE the evidence line is skipped there. Before, a grade-A card passed under a B cap.
- Old and new are identical on every successful path (21 close steps compared: exit code, output,
  commits, files on disk).

### Fixed - `dad <sub>` split an argument at a comma (T46.23)
- `dad source-tier S010,S011 secondary` - the form `source-tier` and `source-stats` print as the next step -
  failed with "A positional parameter cannot be found". dad.cmd rebuilt its arguments in a `%1` / `shift`
  loop, which splits at `,` `;` `=`; under delayed expansion, which removed every `!` and `^`; stopped at
  the first empty `""`; and ran the target through `call`, a second parse that dropped a lone `%` and
  turned `/?` into cmd's own help. The loop dated from 0.21.0.
- dad.cmd now hands the tail on as typed. In about 115 probed rows from cmd.exe, PowerShell 5.1 and Git
  Bash the target receives what the direct wrapper receives. A quoted `-Title` that contains a space may
  hold `< > ; & | ( ) , = ! ^ %`. Still not safe: one of `& | < >` in an argument with no space, from
  PowerShell or Git Bash. An unquoted ampersand or pipe that reaches dad.cmd is refused (exit 2) and the
  target is not run; it used to run with half its arguments and exit 0.
- BEHAVIOUR CHANGE: `use-model.cmd`, `use-fast.cmd`, `use-quality.cmd`, `uninstall.cmd`, `reindex.cmd` and
  `install.cmd` return their script's exit code. Run by their own name they returned 0 whatever happened
  (the old `call` in dad.cmd had hidden it for all but `install`). A scheduled task pointed at
  `reindex.cmd` now shows a failed run when the reindex fails. A suite case audits all 41 wrappers.

### Fixed - doc-stats misread finished work (T46.21)
- `[research]` flagged a DONE task whose body - its `Refs:` line with it - a story close had just moved to
  the archive; `[taskmap]` said of two stories closed by close-unit that "/build will never reach that
  work"; and the "no commit mentions it" test matched an id as a substring, so `T46.15` and `T46.20` in
  other subjects hid a hand-ticked T46.1 and T46.2 (2 reported, 4 true).

### Design and bookkeeping
- docs/DESIGN.md unlocked, amended and re-locked on the owner's OK: R5, R8, R9, R14, R15, R26, R28, C2,
  C3, C5a corrected in place; R41 to R48 state the 0.60.0 / 0.61.0 behaviour.
- S38 to S45 (marked DONE by hand in 0.61.0) and T46.1 to T46.4 were closed again through close-unit, with
  no override flag: eight story-level closes, each a build and a full suite run (353 ran, 0 failed), each
  its own commit (16b144f, 88751f4, b7972a0, a2a0ee1, 178429c, b57bd6e, 433daad, b1a26cd; tasks 1761084).
- `dad archive-tasks -AllDone`: 108 finished task bodies moved to `docs/archive/`; docs/TASKS.md 532 KB ->
  159 KB, headings and counts unchanged.
- T46.12: two console transcripts that sat in the kit's root (ignored by git, but package-kit copies the
  live folder, so a release zip would have carried them) were moved out of the kit folder on the owner's
  word.

### Not done, recorded
- T51.3 and T46.6: two measurements only a human at a harness can make.
- T46.19 (the other Resolve-Path scripts) and T46.20 (28 small defects found on the way, among them:
  close-unit's capture of the ratchet never reaches its fail-open branch; `uninstall -Full` cannot be
  sandboxed; a project on husky or lefthook gets no status guard in its hook; the undo strips a UTF-8
  BOM).
- DESIGN C3b's per-gate table has no row yet for `status-guard` or `proto-check` (needs an unlock).

## 0.61.0 - 2026-11-10

The nine "Tier 2" items from the same review, each implemented as the option the owner chose in
`PROPOSALS.md` (now `docs/archive/PROPOSALS.md`) (5A, 6A+C, 7B, 8B, 9A, 11A, 13A, 16B, 17B). Existing projects: run `upgrade-project.cmd`.

### Changed - issue 13 (option A): qa-agent stops mirroring dev-agent's tests; fixtures are shared
- qa-agent must first LIST the tests the dev-agent already wrote for the unit, and may add tests only for
  acceptance criteria or contract examples those do not cover. A second suite that re-tests the same behavior
  (`XTests` plus `XQaTests`) is called out as a defect. Reported in the verdict: what already existed, what was added.
- Both agents are told to keep fakes, clocks, probes and temp-directory helpers in ONE shared fixtures folder
  (`tests/**/Fixtures`, or the project's existing equivalent) and to extend it rather than declare another copy.
  The reviewed project declared `FakeProbe` 31 times and `FakeClock` 19 times.
- Prompt changes only (option A); no script check.
### Changed - the search index: reuse embeddings, binary vectors, keep the index in memory
Measured on a copy of the reviewed project's corpus (431 files, 25,983 chunks), same machine, same query:

| | before (0.60.0) | now |
|---|---|---|
| index size on disk | 279 MB (`chunks.json`) | 112 MB (`chunks.json` 32 MB text + `vectors.bin` 80 MB) |
| reindex after one task box is ticked | re-embeds all 25,983 chunks; 136 s | embeds 4 chunks, reuses 25,979; 1.3 s |
| reindex when nothing changed | re-embeds everything | "Index up to date", 0.07 s |
| one search from the shell (`docs-find`) | 4.6 s | 0.4 s |

- `IndexAsync` reuses the stored vector of every chunk whose text is unchanged and sends only new or edited
  chunks to the embedding model. The result line now ends `[embedded N new, reused M]`. close-unit reindexes on
  every close, so this was the largest single cost of a close on a big project.
- A reindex of an unchanged corpus (same files, sizes, write times, model and format) returns at once.
- Vectors are stored as raw float32 in `.index\vectors.bin`; `chunks.json` keeps only source, page and text;
  `.index\index.meta` names the embedding model, and a different model forces a full re-embed.
- The server keeps the parsed index in memory and rereads it only when the files change.
- UPGRADE PATH: none needed. An index written by an older kit is read as it is, and the first reindex converts
  it, reusing its vectors (the 279 MB index above converted in 3.3 s with 0 chunks re-embedded).
- `RAG_EMBED_MODEL=test-hash-embedding` is a TEST-ONLY model (a hash of the text, no Ollama call) so the suite can
  exercise indexing and search offline. It is useless for real search.
- Context for the change: in that project the index was searched about 160 times (`search_datasheets` 131,
  `docs-find` 27) against about 5,000 greps and direct reads of the same documents, and explicitly rebuilt 164
  times on top of the rebuild at every close.

### Added - issue 8 (option B): new epics are checked against the design's Goal
- `/design` step 4a: before writing a new epic, the agent shows the epic and the Goal clause it serves, quoted, and
  waits for confirmation; the epic then carries `- Serves: "<clause>"`. If no clause covers it, the human either
  amends the Goal with a dated line (`- Amended YYYY-MM-DD (human): ...`) or the epic goes to the new
  `## Deferred (outside the Goal - recorded, not built)` section. The agent may not stretch a clause or add it alone.
- The DESIGN template carries the `Serves:` line, the Deferred section and a comment under `## Goal`.
- `doc-stats -Findings` reports `[design]` for an epic with no `Serves:` line, for a `Serves:` that does not quote,
  and for a quoted clause whose words are not in the Goal section (dated amendments count as part of the Goal).
- UPGRADE PATH: none forced. A design with no `Serves:` line and no `## Deferred` section is not flagged; add both
  the next time the design is unlocked. The experience template (`TEDD.md`) is unchanged.

### Added - issue 9 (option A): a story needs one end-to-end task before it can roll up
- taskmap-agent tags exactly ONE task per story `[e2e]` in its title: the task whose acceptance runs the real entry
  point (command, route, screen). It also tags human-only tasks `[human]`.
- `close-unit` refuses to close the LAST task of a story when none of the story's tasks is tagged `[e2e]`, logs a
  `block`, and points at `/taskmap`. `doc-stats -Findings` reports `[taskmap]` for stories with tasks and no `[e2e]`.
- The rule is switched on by the file `grades\e2e-exempt.txt` (story ids exempt from it, human-owned).
  `new-project` creates it empty. UPGRADE PATH: `upgrade-project` creates it listing every story that is DONE or
  already has a ticked task, so only stories not yet started are held to the rule. A project that has not been
  upgraded has no such file and is not affected.

### Added - issue 7 (option B): a work-in-progress limit while human gates are open
- A project sets `- Human-gate WIP limit: N` in CLAUDE.md's Human-in-loop section (the template sets 3). When more
  than N stories are built and waiting ONLY on a task a human must do, `close-unit` refuses to close the first task
  of a NEW story, logs a `block`, and prints the open gates. Tasks of stories already started still close. The
  override is the human raising the number; with no such line nothing is enforced.
- A human task is one tagged `[human]` in its title (taskmap-agent's tag). For older task maps a title that starts
  with "Human" or carries HUMAN in capitals also counts; a lower-case "human" inside a title does not.
- `doc-stats` prints a `human gates` line, adds `humanGateStories` / `humanGateTasks` / `humanGateLimit` to `-Json`,
  reports `[wip]` in `-Findings` (over the limit, or more than 3 waiting with no limit set), and
  `doc-stats -HumanGates` prints every open human task as one checklist.
- `/build` Gate 3 tells the orchestrator to stop starting stories and hand over that checklist.
- UPGRADE PATH: Human-in-loop is a project-owned section, so `upgrade-project` does not add the line; it prints how
  to. An upgraded project is therefore not limited until its owner adds the line.

### Added - issue 5 (option A): the grader gets facts it cannot fake, and a script-checked grade cap
- When a story rolls up to DONE, `close-unit` writes `grades\<story>_EVIDENCE.md` into the same commit: one line
  `Evidence (close-unit, <date>): tests exit 0, N ran; closes blocked for failing tests: K; build-failure blocks: B;
  open findings naming <story>: F; grade cap: B|none`, followed by the blocked closes (from the gate log, for the
  story and its tasks) and the findings. The cap is B when any close of the story was refused for failing tests or
  a `doc-stats` finding names the story. It is written once, so the line a card quotes never changes.
- `close-unit -RequireGrade` now also rejects a card that does not contain that Evidence line unchanged, and a card
  whose `Current grade` is above the cap. grade-agent is told to read the file first, copy the line, and obey the
  cap; `/build` step 5 points it at the file.
- The reviewed project's 40 cards ranged only from B+ to A, 28 of them written without the build or tests being run,
  including for stories whose closes had just failed their tests.
- UPGRADE PATH: none needed. A story closed by an older kit has no evidence file, and its card is judged as before.

### Added - issue 6 (options A + C): repeated grader suggestions are surfaced, then force a retro
- `grade-trends` reports RECURRING SUGGESTIONS: the same kind of suggestion with the same owner tag on three or more
  cards, read from each card's `## Suggestions` section only (also `recurringSuggestions` in `-Json`).
- (A) At every story roll-up `close-unit` prints them as a WARN.
- (C) When recurring suggestions exist AND five stories have closed since the last recorded retro, `close-unit`
  refuses the next story roll-up ("RETRO DUE") and logs a `block`. With no recurring suggestion there is no gate,
  however many stories close.
- `/retro` now ends with `dad grade-trends -RecordRetro -Note "..."`, which appends to `grades\retro-log.md`. A
  recurring suggestion may also become a task (via taskmap-agent) on the human's approval.
- UPGRADE PATH: the first roll-up under this kit writes a baseline line to `grades\retro-log.md`, so an existing
  project gets five further story closes before it can be held. "Same suggestion" means same tag and same theme
  (duplication, error handling, tests, naming, ...); it is deliberately crude.

### Added - issue 16 (option B, the pruning part): broad permission allow-rules are named and can be pruned
- `dad doctor` now WARNs with the exact BROAD rules in a project's `.claude\settings.local.json`: a wildcard straight
  after a shell, `cmd`, `wsl`, `curl`, `wget`, `rm`/`del`, or a Read of a whole drive (`Bash(cmd.exe *)`,
  `Read(//d//**)`). Single-tool rules such as `Bash(dotnet:*)` are not flagged.
- `dad doctor -PrunePermissions` lists every rule as REMOVE (broad), REMOVE (one-off) or keep, asks y/N, writes a
  timestamped backup next to the file and removes the marked rules; all other settings are preserved. It refuses to
  change anything when input is not a console, so an agent cannot run it for you. `-PlanOut <file>` writes the pruned
  settings to another file and changes nothing.
- On the reviewed project's file the plan is: 185 rules, 5 broad, 174 one-off, 6 kept (planned only; not applied).

### Added - issue 17 (option B): source tiers are set by the human, with a stamp, and gate the design lock
- New `dad source-tier <ids> primary|secondary` (`source-tier.ps1` + `.cmd`): shows the sources, asks y/N at the
  console and writes the tier plus `human <date>` into a new last column of `docs/SOURCES.md`, `tiered`. Ids can
  be a comma list and ranges (`S12,S15,S20-S31`). `-List` shows what still needs a human. It refuses to change
  anything when input is not a console, so an agent cannot stamp a tier.
- `source-stats`: in a ledger that has the `tiered` column, a `primary`/`secondary` tier with no stamp is a FAIL;
  `legacy` in that column is a WARN. New `-LockCheck` exits 1 while a source the design CITES is unknown or
  unstamped. `-Json` gains `tierUnstamped` and `tierLegacy`.
- `/design` runs `dad source-stats -LockCheck` before it offers `Status: LOCKED`. research-agent records `unknown`
  even when its caller tells it a tier, and never writes the `tiered` column; `/research` says the same.
- UPGRADE PATH: `upgrade-project` adds the column and marks every tier already set as `legacy` (unknown rows stay
  empty), so nothing fails after an upgrade; the lock gate only warns about legacy tiers. A ledger with no `tiered`
  column is read exactly as before.
- Limits: a stamp typed by hand cannot be told from a real one. Not addressed here (reported by the same review,
  awaiting a decision): the kit tells agents captures live in `docs/sources/` while `ingest_url` writes to
  `docs/web/`, and whether captured pages belong in git.

### Added - issue 11 (option A): TASKS.md is compacted at story close; one security entry per decision
- New `archive-tasks.ps1` (+ `.cmd`). At the story-level close, `close-unit` moves the BODIES of the story's ticked
  tasks to `docs\archive\TASKS-<story>.md` and leaves each heading with one line
  (`- archived: docs/archive/TASKS-S3.md (commit 1a2b3c4)`), in the story's own commit. Headings stay, so every
  count is unchanged (doc-stats, the ratchet, the Build order); nothing is deleted. Tasks of stories that are still
  open keep their bodies. If the commit fails the move is undone with the rest.
- `dad archive-tasks -AllDone [-DryRun]` does the same for every DONE story, as a one-time catch-up. On the reviewed
  project a dry run reports 192 task bodies, about 735 KB of its 3.6 MB TASKS.md (the rest belongs to stories that
  are not DONE).
- `local-tools` no longer indexes `<docs>\archive\`, so search returns the live documents.
- security-agent keeps ONE entry per decision in `## Security decisions`: an incremental pass edits the entry it
  changes and moves the old wording to `docs/archive/SECURITY-history.md`, never appends a new review block.
- The design prose stays manual, as chosen: `/design` step 3b proposes a compaction diff while DRAFT (fold
  amendments into the text, history to `docs/archive/DESIGN-history.md`) and waits for approval. `doc-stats
  -Findings` says when it is time (`[design]` at 250 KB, 40 `amended` stamps or a 200-line security section;
  `[taskmap]` when TASKS.md passes 400 KB with DONE stories).
- UPGRADE PATH: nothing is moved by an upgrade. Archiving starts with the next story-level close; run
  `dad archive-tasks -AllDone` when you want the backlog compacted. The archive is per story, not per epic.

### Fixed - defects found by grading this release's own work (cards `grades/S38_GRADE.md` to `S45_GRADE.md`)
The 0.60.0 / 0.61.0 work was written up as stories S38-S46 and graded, one grade-agent per story (all B). These
findings were real and are fixed here, each with an assertion:
- close-unit: only `<id>:` or `<id> - ` is stripped from a title (`-Title "S3-compatible storage"` lost its first word).
- close-unit: the close-evidence check fails CLOSED - an evidence file without its line, or a card with no readable
  `Current grade` under a cap, is rejected; if `doc-stats` cannot be asked, the line says "unknown" and the cap is B.
- close-unit: the WIP-limit and retro gates WARN when they could not be evaluated instead of passing silently;
  a failed `archive-tasks` run is reported.
- `source-stats -LockCheck`: also blocks a citation that has no ledger row, and a tier that is neither `primary` nor
  `secondary`.
- `tidy -TmpOnly`: a file's age is the later of created and written (a fresh copy of an old file was swept); git-tracked
  files under `_tmp\` are skipped one by one instead of switching the sweep off.
- `upgrade-project`: a missing absolute docs dir is treated as the project's own only when it also carries the
  project's folder name; otherwise it is left alone and named (it may be an offline share).
- `archive-tasks`: a `# ` line inside a fenced code block no longer ends a task body; a body already in the archive
  is not appended a second time after a half-done run.
- `local-tools`: the "Index up to date" shortcut is not taken while an image or audio file is still waiting for its
  caption or transcript, or after the caption / transcribe setting changed; an unlabelled old index whose vectors
  have another length is re-embedded instead of being stamped as current.
- `doc-stats`: a `Serves:` quote must be at least 12 characters and match the Goal's prose (not its HTML comments);
  epics with `Serves:` lines and no `## Goal` section are reported; a title starting "Human-readable" is not a gate.
- New case `0.61.0 hook: ...` proves the v2 hook runs the kit `DAD_HOME` names and says "kit not found" otherwise.
- Still open from the cards: `docs/TASKS.md` T46.16 (agent work) and T46.17 (human decisions).

## 0.60.0 - 2026-11-09

Process and tooling fixes from the review of a project built with the kit (Galactic Data Network).
Reproductions for each item are in `VERIFICATION.md` (now `docs/archive/VERIFICATION.md`). Existing projects: run `upgrade-project.cmd` once.

### Fixed - issue 1: machine-specific paths in a project's `.mcp.json` and pre-commit hook
- `new-project` now writes a PORTABLE `.mcp.json`: the server command is
  `${DAD_HOME}\local-tools\bin\Release\net8.0\local-tools.exe` (Claude Code expands `${VAR}`; `install.cmd` already
  sets `DAD_HOME`) and `LOCALTOOLS_DOCS_DIR` is the relative `docs`. The file is committed, and it used to carry this
  machine's kit path and the project's absolute folder. `docs-dir.ps1` resolves a relative docs dir against the
  project root, never the current directory.
- The pre-commit hook is now "v2": it finds the kit through `DAD_HOME` at commit time, so it follows a kit move or
  upgrade. The kit that wrote the hook is kept only as a fallback for shells where `DAD_HOME` is not set.
- UPGRADE PATH: `upgrade-project` rewrites an absolute server command to the portable form, rewrites the docs dir to
  `docs` when it pointed at the project's own docs folder (an external or multi-root corpus is left alone), and
  replaces a v1 hook with the v2 hook. `dad doctor` reports an absolute command or a v1 hook as WARN with that fix.
- NOT MEASURED: `${VAR}` expansion in `.mcp.json` is documented Claude Code behavior, but it was not watched live
  here (a project server needs interactive approval). Copilot CLI reads the same project `.mcp.json` (DESIGN C5a,
  measured there with an absolute `command`); whether Copilot CLI expands `${DAD_HOME}` is unknown. Check `/mcp` in
  Claude Code, and one real tool call under Copilot CLI, before relying on either.

### Fixed - issue 2: close-unit is the only writer of a story's `Status: DONE` marker
- New `dad-status-guard.ps1` (+ `.cmd`). It compares story headings in `STORIES.md` with `HEAD` and refuses any story
  that became DONE by another hand. It runs in two places: the pre-commit hook (a hand `git commit`), and at the
  start of every `close-unit` run (a marker sitting in the working tree would otherwise be banked by `git add -A`
  under an unrelated id). close-unit names the one story it is rolling up itself through `DAD_CLOSE_UNIT_STORY`, set
  only around its own `git commit`. A human who means to mark a story by hand sets `DAD_ALLOW_STATUS_EDIT=1` for
  that commit. A brand-new `STORIES.md` (an import) is allowed.
- close-unit now ROLLS BACK its own bookkeeping when its commit does not land: the `TASKS.md` tick and the
  `DONE closed:close-unit` stamp are restored and the index is unstaged. Before, a failed commit left a stamped story
  on disk with nothing behind it; in the reviewed project a hand commit then banked story S55 as DONE while its
  story-level close was still failing tests.
- close-unit no longer treats a re-run of an already-ticked task as a story close when another task of the story is
  still open (it used to run the whole story suite and name a story it would not roll up).
- `/build` step 4 tells the orchestrator never to write the marker or commit bookkeeping by hand.

### Fixed - issue 3: a ratchet block stops the close; `-AcceptShrink` needs a recorded human reason
- `close-unit -AcceptShrink` WITHOUT `-Reason "<text>"` (ten characters or more) is now REFUSED with exit 1, logged as
  a `block`, and nothing is ticked, committed or re-baselined. It used to print a WARN and close. The reviewed
  project's gate log shows five ratchet blocks each followed 10 to 45 seconds later by a "clean close" of the same
  unit, and no commit in its history carries a `Shrink-accepted:` line.
- With a reason the close proceeds as before: the reason is written to the commit (`Shrink-accepted: ... (human)`)
  and to the gate log's allow line. The refusal text, `ratchet.ps1`'s hint and `/build` now say the acceptance is the
  human's decision and that the agent passes the human's words, not its own.
- BEHAVIOR CHANGE for existing projects: a script or habit that passes a bare `-AcceptShrink` must add `-Reason`.

### Fixed - issue 4: `docs/STATUS.md` goes stale without anyone noticing
- `close-unit` now regenerates the STATUS.md `## Snapshot` section on every close that changes the bookkeeping
  (`doc-stats -UpdateStatus -FromClose`), and the refreshed file lands in the same commit as the tick. A re-run of an
  already-closed unit does not touch it. If the commit fails, STATUS.md is rolled back with the rest.
- The Snapshot gains one line: `Narrative sections below last refreshed (/audit status): <date>; units closed since:
  <n>`. A plain `doc-stats -UpdateStatus` (the librarian's refresh) resets it; close-unit counts it up.
- `doc-stats -Findings` reports `[status]` when the Snapshot's counts differ from the documents, when the dashboard
  is still the template on a project with work done, and when 10 or more units have closed since the narrative was
  refreshed. The reviewed project's dashboard said 35/54 stories and 307/362 tasks while the documents said 42/109
  and 512/895.

### Fixed - issue 10: `API-SURFACE.md` carried test assemblies, lived in `docs/` and was committed on every close
- The generated API surface is now written to `.claude\API-SURFACE.md`: outside `docs\` (so it is no longer chunked
  into the search index) and git-ignored (so it is no longer part of every task commit). In the reviewed project
  it was 1.3 MB, tracked, and changed in almost every commit. Query it as before: `dad api-surface -Lookup <Name>`.
  `close-unit`'s build-failure signature hints and `doc-stats`' `[domain]` check read the new location.
- TEST projects are no longer emitted. A project is a test project when its `.csproj` says so (`IsTestProject`, or a
  reference to `Microsoft.NET.Test.Sdk` / xunit / NUnit / MSTest / TUnit) or when its name ends in `Tests`, `Test`,
  `Specs` (`App.IntegrationTests`, `App.UnitTests`, ...). The old rule only dropped names ending in `.Tests`. Packages
  referenced only by test projects are skipped too. This part needs the rebuilt server (`install.cmd`).
- UPGRADE PATH: `upgrade-project` (and the next successful `close-unit` build) moves a GENERATED
  `docs\API-SURFACE.md` to `.claude\`, removes it from `docs\` and untracks it (`git rm --cached`); the deletion goes
  into the project's next commit. A hand-written file of that name is left alone. If `.claude/` is not ignored, the
  single line `.claude/API-SURFACE.md` is appended to `.gitignore`. Reindex once to drop the old chunks.
- dev-agent, survey-agent and `/document` name the new location.
- NOT done here: the kit repo itself still tracks its own `docs/API-SURFACE.md`. Nothing in this change deletes it,
  but the first `close-unit` run inside the kit repo will move it like any other project.

### Fixed - issue 12: source-scan tests ran only at story close
- New OPTIONAL line in a project's CLAUDE.md `## Build / test` section: `- Fast test: <command>`. When it is present,
  `close-unit` runs that command on EVERY task close and refuses the close if it fails or selects zero tests. The full
  `Test:` suite still runs at a story close (and the fast subset is not run twice there). No line: no change.
  It is meant for the cheap checks that break between story closes - source-scan / static-guard tests. In the
  reviewed project these failed on `main` and were found only by a later story-close suite, then fixed by hand
  commits ("found by the S92 story-close suite", "was failing on main").
- The scaffold template carries the line as an `<optional ...>` placeholder (ignored until filled; it does not trip
  `/build` Gate 1), and the dotnet profile suggests `dotnet test --filter "Category=SourceScan"`.
- `Get-TestCount` now reads dotnet's "No test matches the given testcase filter" as zero tests.
- UPGRADE PATH: `Build / test` is a project-owned section, so `upgrade-project` does not inject the line; it prints
  how to add it when the project has a `Test:` line and no `Fast test:` line.

### Fixed - issue 14: close-unit commit robustness
- DOUBLED ID PREFIX: a `-Title` that already starts with the unit id (`-Title "T68.5: IUser32 wrapper"`) produced
  the subject `T68.5: T68.5: IUser32 wrapper` (36 commits in the reviewed project). A leading `<id>:` or `<id> -`
  is now stripped from the title, case-insensitively.
- DUPLICATE COMMITS: re-running `close-unit` on a unit that already has its commit made a second commit with the
  same subject containing only the gate-log lines the re-run itself wrote. When the unit's commit exists and only
  kit bookkeeping (`grades/gates-log.jsonl`) is staged, nothing is committed and the index is unstaged; the lines
  go into the next real close.
- STORY COMMIT REQUIRED: when a task close rolls its story up to DONE, the story is recorded in
  `.claude\.dad-story-open` as owing its story-level close (`close-unit -Id <story> ... -RequireGrade`, `/build` step
  7). Until that close has made a `<story>: ...` commit, close-unit REFUSES to close a task of any other story and
  prints the two commands. The story-level close always leaves a commit (an empty one if the tree is clean). An
  entry is dropped when a `<story>:` commit already exists, and `-SkipVerify` (the human) skips the check.
  The reviewed project has stories DONE with no grade card and no story commit, thirty task closes later.
- BEHAVIOR CHANGE: `/spec` and `/build` now say to run the story-level close as soon as a story rolls up. A project
  closed by an older kit has no `.dad-story-open` file, so nothing it did before the upgrade is blocked. The list is
  local to a working folder (`.claude\` is git-ignored), so a roll-up made inside an agent worktree is not enforced
  after that worktree is merged and removed.

- The "Verified by close-unit" rows are now appended to `docs/RECIPES.md` BEFORE the commit instead of after it, so
  they land in the unit's own commit. They used to leave the tree dirty after a project's first close, which gave a
  re-run a "real" file to stage and was one source of the duplicate commits. Rolled back with the rest if the commit
  fails.

### Fixed - issue 15: `/scaffold` did not create the gate log
- `new-project` now creates `grades\gates-log.jsonl` (genesis line plus one "project scaffolded" line) BEFORE the
  initial commit, so the gate log is tracked from the first commit. It used to be created by whichever gate fired
  first; in the reviewed project that was eleven days after the scaffold.
- UPGRADE PATH: `upgrade-project` creates the log in a project that has none (never appends to an existing one).
- No new gate id: both lines use the log's own id `gates-log`.

### Fixed - issue 18: `_tmp/` was never tidied
- `close-unit` now sweeps `_tmp\` at every STORY close (the roll-up and the story-level close): files not written in
  the last hour are removed, emptied sub-folders go with them, `_tmp\` itself stays. Recent files are kept so an
  agent still working on another unit does not lose its scratch. Nothing git tracks is ever removed, and a failed
  sweep is a WARN. A task close does not sweep. The reviewed project's `_tmp/` held 175 entries after six weeks.
- `tidy.ps1` gains `-TmpOnly` and `-OlderThanHours <n>` for this (`dad tidy -Fix -TmpOnly -OlderThanHours 1`); without
  `-Fix` it lists what it would remove. The existing `dad tidy` / `dad tidy -Fix` behavior is unchanged.
- The `_tmp/` line in the project CLAUDE.md template says so.

### Added - issue 16 (warning part only): warn when the agent shell is elevated
- `close-unit` prints a WARN on every close, and `dad doctor` reports `[WARN] shell ELEVATED`, when the shell runs as
  Administrator: every command the agent runs then has admin rights, and tools that refuse elevation fail. It never
  blocks. `DAD_ASSUME_ELEVATED=1|0` overrides the probe (used by the test suite).
- NOT done: pruning broad permission allow-rules, the other half of issue 16, is a proposal in `PROPOSALS.md` (now `docs/archive/PROPOSALS.md`).

## 0.59.4 - 2026-10-10

### Changed - Story S34 closes the three findings of the S28 grade card (`grades/S28_GRADE.md`)
- S28's AC2 in `docs/STORIES.md` now states the live-claim rule: a literal grep was defeated by the quoted
  "used to say" provenance note, so the criterion now asks for no LIVE claim and excludes quoted provenance notes.
- New consistency Test-Case "S34: DESIGN.md makes no LIVE claim that offline is the default or the thesis; quoted
  provenance notes are excluded (AC2)" with `Get-OfflineDefaultClaims` (text in, findings out). It first blanks the
  `*(Reworded ...)*` notes, backtick spans and double-quoted spans, then applies five patterns. Seeded live claims are
  flagged, seeded provenance notes are ignored, and it was mutation-checked.
- DECISION by the human on 2026-10-09 (T34.3): KEEP. The provenance notes (Reworded/reversed/retired 2026-10-06 in the
  Goal, R34, R37b, C2e and Out of scope) STAY in the locked prose, because DESIGN already records changes in prose
  (for example 'reversed 2026-08-13', 'Corrected ... used to say') and the test above ignores quoted notes. MOVE and
  SHORTEN were the alternatives. `docs/DESIGN.md` is unchanged.

### Known limits
- Known gap: `docs/DESIGN.md` C6's status line still says `-CopilotCli` combined with each mode is 'Not covered by a
  test', although S33 (0.59.3) covers it. That stale statement needs one more /design unlock, left for the human.

## 0.59.3 - 2026-10-10

### Changed - tests only, no installer behavior change (Stories S32, S33)
- S32: the 15 remaining `if (-not $haveGit) { return }` guards now `Skip-Case "git is not installed"`, so a machine
  without git reports SKIP for every git case (40 guards counted by the S31 AC2 case). The static check
  (`Find-EarlyGuardViolations`) now also fails a bare return on a `$have*` prerequisite flag (15 findings on the
  pre-fix text, 0 now).
- S33: `-CopilotCli` combined with `-Cloud`, `-Local` and `-Hybrid`, and the `-Local -Cloud` conflict, are now tested
  through the REAL installer in a sandbox profile (`DAD_INSTALL_SANDBOX`), with before/after snapshots of the real
  machine. The cases share the new `Invoke-SandboxInstall` and `Get-RealMachineSnapshot` helpers in `test-kit.ps1`.

### Known limits
The `$haveCopilot` compound guard and the python/dotnet/ollama optional-tool guards still return silently when the
tool is absent. Copilot CLI remains a pilot and unverified (the cases test only what the installer writes).

## 0.59.2 - 2026-10-09

### Fixed - 17 test-kit cases passed without running (Story S31)
The 17 cases whose `$haveGit` guard ran before the variable existed (it was assigned near the end of the file, so
the guard saw `$null` and returned early) passed without running. They now run, and a missing git is counted SKIP,
not PASS. A static test (`Find-EarlyGuardViolations`) stops it recurring, and a second case runs the real
`Test-Case`/`Skip-Case` helpers in a child whose PATH has no git to prove the guard reports SKIP.
- `recover-lost` no longer misses a deleted method with an empty body: its method pattern no longer spans lines
  (`[^;{}]*`). Accepted loss: a default parameter containing braces such as `new T { }`.
- doc-stats' hand-tick detector now matches a task heading with the checkbox BEFORE the id (`### [x] T1.1 - ...`),
  so a hand-ticked task committed outside close-unit is flagged again.

The hidden failures came to light via S30. Verdicts of the 7 that failed once forced to run:
- case (1) dad-guard BLOCKS unverified code: FIXTURE - Test command printed no test count.
- case (2) recover-lost finds what vanished: PRODUCT - method pattern spanned lines.
- case (3) close-unit REFUSES a shrink: FIXTURE - Test command printed no test count.
- case (4) ux-agent / -UxReviewed: FIXTURE - sandbox had no CLAUDE.md so close-unit stopped before the UX check.
- case (5) playtest / -Playtested: FIXTURE - same missing CLAUDE.md.
- case (6) doc-stats hand-ticked task: PRODUCT - detector pattern required the checkbox after the id.
- case (7) already-closed id: FIXTURE - Test command printed no test count.

### Known limits found
`recover-lost` still does not detect generic methods (`Foo<T>(...)`: the name group cannot precede `<T>`). The static
guard check only inspects guards that are top-level statements of a Test-Case body (a guard nested in a block, or a
variable assigned inside a top-level `if`, is not understood).

## 0.59.1 - 2026-10-09

### Fixed - the ratchet counts tests marked by derived attributes (Story S30)
Field report from gdn1: converting 10 `[Fact]` tests to a project attribute `[RealIpfsFact]` made the test count
fall, and close-unit refused the close. The ratchet now counts tests marked by any attribute derived from
`FactAttribute` or `TheoryAttribute`: transitive bases, namespace-qualified bases, the `Attribute` suffix, and
attributes inside attribute lists. If it cannot discover the derived set it fails open with a one-line note.
`Find-ShrunkFiles` counts per line with the same pattern set for the working tree and for the baseline commit,
so both sides of the comparison are measured the same way. On gdn1's current HEAD the ratchet now reads 239
against a baseline of 227; the difference is exactly the 12 derived-attribute tests (11 `[RealIpfsFact]` and 1
internal `[RealIpfsEnvFact]`).

### Added - close-unit -Reason with -AcceptShrink
`close-unit -Reason "<text>"` together with `-AcceptShrink` stamps a `Shrink-accepted: <reason> (human)` trailer
on the commit. `-AcceptShrink` with no reason warns; `-Reason` given with nothing to accept is noted.

### Not changed / known limits
`[Fact(Skip=...)]` and `[Fact, Trait(...)]` are still not counted by the base markers. Attributes with a generic
base (`class H<T,U> : G<int>`), a closing bracket inside attribute arguments, and derived attributes in F# or VB
are not discovered. `recover-lost.ps1` itself is unchanged.

### Found - not fixed here (tracked as Story S31)
17 test-kit cases passed without running because `$haveGit` is assigned at about line 6013, after their guards;
7 of them fail when forced to run. `recover-lost` also misses a deleted method whose body is empty (reproduced).

## 0.59.0 - 2026-10-09

### Changed - R34, C6: the no-flag install is Cloud; `-Local` is the explicit Local switch (Story S29)
`install.ps1` now behaves per contract C6. With no flag it installs Cloud on a machine with nothing to keep
(it no longer gives Local). `-Local` is the explicit switch for the Local resilience mode. `-Local` together
with `-Cloud` or `-Hybrid` is a conflict: the installer exits before writing anything. A no-flag re-run keeps
an installed Local or Hybrid mode instead of switching it to Cloud. The step-7 MODE banner names the reason
(explicit switch, kept mode, or default). Hybrid always runs the Ollama tuning step. Mode order everywhere:
Cloud (default), Local (resilience), Hybrid. The README and both overview pages drop the "no flag is still
Local" notes.

### Changed - dad doctor and use-model hints name the switch (C6)
`dad doctor` and `dad use-model` hints now name the install switch that gives the mode (`-Local`, `-Hybrid`, or
no flag for Cloud) instead of describing the old no-flag behaviour.

### Added - DAD_INSTALL_SANDBOX: an env-only test seam for install.ps1
When the environment variable `DAD_INSTALL_SANDBOX` is set, every machine-wide write of `install.ps1` (USER
PATH, `DAD_HOME`, the Ollama user variables, `~/.bashrc`) is redirected into the sandbox or recorded there, and
network, winget, npm and Ollama work is skipped. `test-kit.ps1` uses it to run a real `install.ps1` end to end
(C6 worked examples rows 1-5 and 7) with the real machine untouched. It is not a user-facing switch.

## 0.58.1 - 2026-10-06

### Changed - Goal, R1, R34, R37b/e, R40, C2e, Out of scope: DESIGN reconciled with the mission (Story S28)
`docs/DESIGN.md` no longer says offline is "the DEFAULT and the thesis". The Goal states the loop-engineering
mission; R34 orders the modes Cloud (default), Local (resilience), Hybrid; the old offline thesis behind R37b
is retired and Copilot CLI is a pilot; Out of scope now rules out Local-only as the goal. DESIGN was unlocked
for the edit and relocked.

### Added - C6: the installer mode contract (decided 2026-10-06, built by Story S29)
New contract C6 pins how `install.ps1` will pick a mode: `-Local` is a new explicit switch, `-Local` with
`-Cloud` or `-Hybrid` is a conflict that writes nothing, a no-flag run keeps an installed Local or Hybrid mode
and gives Cloud everywhere else, and the banner says which rule applied. No code changed: until S29 is built a
no-flag install still gives Local, and the README says so.

## 0.58.0 - 2026-10-06

### Changed - Goal, R34: the mission is restated; Local is a resilience mode, not the headline
The README no longer frames "one clean local end-to-end run" as the goal, "offline-first is the default and the
thesis", or the kit as built for the developer who wants everything on their own machine. Local-only was the
naive starting point. The kit is now described as a working implementation of the loop-engineering shape (a
spec before code, a verifier that checks real correctness, persistent context across sessions) enforced by
deterministic gates, with Cloud the default, Local kept as a resilience mode for one real case (a
disconnected afternoon where output is still wanted: datasheets in, a simple SoC/IC wiring plan out; a small
Unity3D prototype from a one-page design doc), and Hybrid as the cloud loop plus the GPU. The thesis, "never
accept an assertion a script can settle", is unchanged. No code changed. The human DECIDED 2026-10-06 that
Cloud is the default and that a Local install needs its own explicit option, but `install.ps1` with no flag
still installs Local until story S29 lands; the README says so and tells readers to pass `-Cloud`.

### Added - credit and verification of the field
A "Where this sits" section credits Karpathy's autoresearch loop (the label "loop engineering" is a 2026 term
from write-ups of it; no source found has Karpathy using the phrase himself), the independent projects
claude-gates and claude-code-audit-gate, and treats BMAD as the planning layer DrDad sits under. The one real
disagreement is stated: claude-gates ships a `no-coauthor` gate that blocks AI attribution trailers by
default; DrDad requires attribution. Each claim was checked against the project's own repository page before
it was written; what could not be confirmed was softened or cut.

### Added - overview/: the Field Manual and the video production bible live in the repo
`overview/field-manual.html` and `overview/video-series.html` were claude.ai artifacts; GitHub is now the source
of truth. (Not under `docs/`: that folder has a regression test against stray HTML.) Both are reconciled with
the README, and their figures are recomputed (v0.58.0, 267 checks, 17 commands, 18 agents, 8 MCP tools plus
`local_generate` in hybrid, 39 requirements R1-R40). GitHub Copilot CLI is labelled a pilot and unverified.
The cms3 run figures in them come from the author's run log and are not reproduced in this repository.

### Added - Stories S28 and S29: the work this restatement leaves behind
`docs/DESIGN.md` is LOCKED and was not edited. S28 (TODO) lists the passages whose wording now contradicts the
mission, for a later `/design` pass. S29 (TODO) is the finding that follows from the Cloud-default decision:
flip `install.ps1`'s no-flag default to Cloud and add an explicit option for a Local install. Both have no tasks
yet on purpose; `doc-stats` will keep listing them until `/taskmap` shards them.

## 0.57.1 - 2026-10-04

### Fixed - R24: doc-stats NEXT follows Build order and dependencies
NEXT (the `next task` line, the STATE FACTS line and the STATUS Snapshot) was the first unchecked task in FILE
order, so a task whose dependency sat later in the file was named although it could not start. It is now the
first unchecked task, in `## Build order` sequence (file order when the section is absent), whose dependencies
are all [x] - read from each task's `- **Depends on:**` line and the Build order's `(needs ...)` clauses. When
none is ready it reports `none ready (blocked: <first unchecked> needs <ids>)` instead of naming a blocked task.
Output fields are unchanged. Covered by a new test-kit case (a file-first task blocked by a later one; an
all-blocked case).

## 0.57.0 - 2026-10-03

### Fixed - R15: upgrade-project keeps each file's line endings (Story S27)
upgrade-project no longer rewrites a project's files as CRLF. CLAUDE.md, `.mcp.json`, `.dad-kit-version`
and the `.gitignore` writes keep the ending the file already has (a file mixing the two counts as CRLF when
it holds any CRLF); a fresh file follows the project's `.gitattributes` `eol`, else LF. In an LF project an
upgrade is no longer a whole-file diff with unchanged content. An entry appended to a `.gitignore` whose last
line had no final newline used to be glued onto it (`custom/` + `.env` -> `custom/.env`, so `.env` was NOT
ignored); it now starts on its own line.

### Added - R40: the local-model probe shows the unrecognized_model warning (Story S24)
`Test-LocalModelResolves` keeps the `claude` stderr instead of discarding it and prints the
`unrecognized_model` WARN while the result stays PASS. An unreachable Ollama gives SKIP, and a skipped
local-model check is named in the final smoke line (`... smoke check passed (local-model check SKIPPED:
<reason>)`), never a bare pass.

### Fixed - R37, R40: the Copilot stamp drift check covers every stamp (Story S25)
The C2f check compared only the first `MEASURED <date> against GitHub Copilot CLI <v>` stamp; a stale C5
stamp passed silently. It now checks every stamp, fails when there is none, and names the line that differs.

### Fixed - R24: doc-stats (Stories S22, S23)
A contract id with an uppercase hyphen suffix (`C7-API`) no longer reads as unpinned; the waiver
confirmation and the `Security review:` status are read from the design doc's header only, never from a body
line that quotes the format; a malformed waiver line with zero keyword hits no longer claims keyword mentions.

### Docs
DESIGN C4a OPEN-4(b) decided: the `<ctx>` in the WARN comes from the local Ollama's `/api/show` (the lower
of `num_ctx` and the model's `context_length`; `unknown` when it cannot be read). C5f and C4a text corrected
to match S24 and S25. Stories S24-S27 carry ticked acceptance criteria.

### Known gaps / Planned
- Not yet implemented: the `/api/show` lookup above (tasks T24.5 and T24.6); the probe still prints `unknown`.
- `new-project.ps1` still writes CRLF for the fresh stamp and `.gitignore` of a newly scaffolded project.
- Many older stories (S3-S23) keep unticked acceptance boxes; some are deliberately manual or deferred.

## 0.56.0 - 2026-10-01

### Added - R24: an acknowledged security waiver stops re-raising the keyword WARN (Story S23)
Under `Security review: NOT-REQUIRED`, a design header line
`Security waiver confirmed: <YYYY-MM-DD> (human; auth-keyword hits: <N>)` silences doc-stats'
admissibility WARN while the keyword count stays <= N, printing an untagged STATE FACTS line instead (so
`dad run-summary` does not count it as a finding). The WARN returns, with the delta and the line to update,
when the count grows; a malformed line is never honoured; REQUIRED and DONE ignore it. Without a line, the
WARN now prints the exact line a human would add via `/design`. The kit's own DESIGN carries the line.

### Fixed - R15: upgrade-project refuses to run against a kit checkout (Story S26)
A target holding `install.ps1` + `VERSION` + `global\commands\` is a DrDad kit, not a project:
upgrade-project prints one line, exits 2 and writes nothing. Running it on the kit repo had repointed the
repo's `.mcp.json` at the repo build (which then locked the exe the suite rebuilds) and rewritten
`CLAUDE.md` with CRLF.

### Planned
S27 (upgrade-project keeps each file's line endings) and cleanups T22.3, T23.3, T23.4 are mapped in TASKS.

## 0.55.0 - 2026-10-01

### Fixed - R24: a skipped test-kit case is COUNTED as skipped, never as a pass (Story S21)
`test-kit.ps1` has a `Skip-Case "<reason>"` helper; a skipped case prints `SKIP  <name> - <reason>` and the
summary is `== N passed, M failed, K skipped ==`. Under a full run a missing built exe is a FAIL, not a skip.
Every build-dependent early return was converted. `close-unit`'s test-count parser now takes the LAST
`N passed` match, so a test NAME containing "0 passed" can no longer read a green run as zero tests.
**Upgrade note:** an installed 0.54.0 `close-unit` reads this kit's own 0.55.0 suite as "ZERO TESTS" and
refuses story closes - install 0.55.0 before closing stories on the kit repo.

### Added - R24: doc-stats flags a contract REFERENCED but never PINNED (Story S22)
`doc-stats -Findings` reports a `[design]` finding for contract ids (`C<n>`, `C<n>a`, `C<n>-x`) that DESIGN,
STORIES or TASKS reference but DESIGN has no heading for, with the first location per file (capped at 8).
A sub-id resolves through its pinned parent (`C4a` via `C4`); lowercase `c<n>` is not a reference.

### Changed - design retrofit
DESIGN unlocked, amended and re-locked: contract C5 (Copilot CLI parity, C5a-C5f) pinned; C4a/R1/R40
amended; the NOT-REQUIRED security posture recorded as foundational. Stories S21-S25 added and mapped.

## 0.54.0 - 2026-10-01

### Fixed - R24: the local-tools server no longer indexes an empty placeholder docs dir (Story S20)
S19's docs-dir rule, extended to the C# server. When `LOCALTOOLS_DOCS_DIR` comes from the environment (MCP
server start, or a CLI mode run without a path) and that folder holds none of `DESIGN.md` / `TEDD.md` /
`STORIES.md` / `CORPUS.md`, the server uses `<cwd>\docs` instead when that one qualifies, with ONE warning on
stderr (never stdout - the MCP channel). `CORPUS.md` counts, so `/corpus` folders are honoured; a path given
explicitly to `--reindex` / `--ingest` / `--corpus` is used as-is. `.index\` and `web\` follow the chosen
folder, so nothing is created under a rejected one. In the kit repo this means `search_datasheets` finds
the kit's own docs instead of an empty placeholder.

### Changed
- The kit repo's `.mcp.json` runs the INSTALLED server (`D:\Tools\DrDad`) rather than the repo build, so a
  kit session cannot lock the exe it is rebuilding (documented in CLAUDE.md as the one placeholder exception).
- Docs: `dad gates-smoke`, `dad gates-log` and `dad run-summary` are now covered in README, CHEATSHEET and
  GUIDE.

## 0.53.0 - 2026-09-30

### Added - R38(b): the gate-decision log (Story S9, contract C3)
`dad-gates-log.ps1` appends and queries `grades/gates-log.jsonl`. The four gates now write to it: the loop
guard and `dad-guard`'s Stop-hook block (hook-based), and `ratchet` and `close-unit` refusals
(plain-subprocess). Logging never changes a gate's own verdict or exit code. T9.5 measured that Claude Code's
PreToolUse payload carries `cwd` (2.1.285), so the loop-guard writer can locate the project.

### Added - R38(c): the run summary (Story S10, contract C4)
`dad-run-summary.ps1` prints wall-clock, files touched (committed and uncommitted, split), findings and gate
interventions, each naming its source; tokens only when measured from the transcript, otherwise a labelled
fallback line. `/build` runs it at end of scope and `/audit` after the status update. `dad-guard`'s Stop hook
records the session pointer `.claude\.dad-session.json` (C4b).

### Added - the gate log is PROVEN to land (Story S13)
`dad gates-smoke` has a fourth assertion: after each gate fires in its fixture, a matching
gate-name-AND-`block` line must be in that fixture's log, else `SILENT-FAIL "<gate>-log"` and a non-zero exit.
`dad-doctor` reports the log's size, line count and newest-entry age and WARNs past 5 MB, naming the manual
roll as the fix (no automatic roll, by design).

### Added - R40: harness versions are reported, never silently changed (Story S17)
`harness-versions.ps1` prints `[harness] <name> installed / latest / measured against` lines for Claude Code
and Copilot CLI. `install.ps1` no longer runs an unconditional `npm install -g @anthropic-ai/claude-code`: it
reports first, asks `update now? [y/N]` (default NO; `-Yes` consents), and never installs Copilot CLI by
default. After a real update it runs a smoke check (`dad gates-smoke` plus a local-model probe) and, on
failure, PRINTS the previous version and the exact way back - it never rolls back or touches settings.
`dad-doctor` prints the same report. Seven test cases lock it, including the measured-version stamp.

### Added - computed checks on what verifiers claim (Story S18)
`close-unit -RequireGrade` now requires a grade card to cite something checkable (a `test-kit.ps1:<n>` range,
a quoted `Test-Case` name, or a resolvable `file:line`) and every `file:line` must resolve. Existing cards are
grandfathered. `/build` re-runs `dad doc-stats -Findings` and the suite after hygiene-agent and treats a clean
claim contradicted by a finding as CONTRADICTED (blocks the story close), and grading prompts are neutral.
**Re-run `install.cmd` for the `build.md` change to take effect (installed commands are copies).**

### Measured (spikes, no kit code) - records live in the grade cards
- **Story S14 / T14.1 (Copilot CLI 1.0.89):** the repo `.mcp.json` loads as-is once the folder is trusted;
  agents load as-is; commands need a quoting transform to load as skills; hook payloads always carry a
  non-empty `cwd` (the launch dir) and a session id. Record: `grades/S14_GRADE.md`. Contract C5 is NOT pinned
  yet - that is a `/design` step.
- **Story S16 / T16.1 (Claude Code 2.1.285):** local `-cc` models are NOT broken. `--model <name>-cc` answers;
  an unrecognised-model line is a warning. The earlier failure was the user `settings.json` env overriding a
  process `ANTHROPIC_MODEL`. Record: `grades/S16_GRADE.md`.
- **Story S11:** decision recorded (option A plus computed checks); nothing built toward B or C.

### Fixed
- **Story S19:** a stale or empty `LOCALTOOLS_DOCS_DIR` no longer hides the project's real docs. The shared
  `docs-dir.ps1` (`Resolve-DocsDir`) honours the override only if it holds DESIGN, TEDD or STORIES, else falls
  back to `<project>\docs` with one WARN line. Wired into `doc-stats`, `docs-find`, `close-unit`, `dad-doctor`.
  Found when the MCP server created an empty placeholder folder and `doc-stats` reported 0/0 for a locked project.
- **Story S15:** `doc-stats`/`tidy` no longer flag the kit's own `dad-*.ps1` / `dad-*.cmd` scripts as stray
  (kit root only; a user project's own `dad-*` script is still stray).
- `close-unit` no longer kills the MCP server when a lock-blocked build is already current.

### Design
R39 (Copilot parity, gated on measured contract C5), R40 (harness version reporting), C3/C4 amendments; stories
S14-S19 added with task maps; DESIGN LOCKED.

## 0.52.0 - 2026-09-29

### Added - R38(a): `dad gates-smoke` proves the gates actually FIRE (Story S8)
A gate that cannot be shown to have fired is not a gate. `dad gates-smoke` provokes a known violation
against each real gate on a throwaway fixture - the loop guard (4 identical consecutive calls), the
ratchet / `close-unit` shrink refusal, and `dad-guard`'s Stop-hook block - and reports pass/fail/SKIP per
gate with an aggregate exit code. A SKIP is reported as a SKIP, never faked into a pass.

### Added - R37: GitHub Copilot CLI as a second, opt-in harness (Story S12)
`install.ps1 -CopilotCli` writes the USER-level `%USERPROFILE%\.copilot\hooks\dad.json` (the documented
repo-level path loads nothing - contract C2a, measured against Copilot CLI 1.0.89). `dad-guard-copilot.ps1`
re-emits the UNMODIFIED `dad-guard` verdict in Copilot's JSON + exit-0 contract; `dad-guard.ps1` and
`dad-loopguard.ps1` are not forked. Version drift is loud at setup and fail-open at runtime (C2f).

### Design - R38(b)/(c) pinned and LOCKED (implementation is Stories S9, S10, S13)
- **C3 - gate-decision log:** `grades/gates-log.jsonl`, committed; seven-field JSONL lines, `decision` is
  `allow` or `block` (block decisions plus per-gate `allow` heartbeats, never WARN); manual rotation with a
  genesis record; a machine-clean `-Query` interface.
- **C4 - run summary:** `dad-run-summary.ps1` - wall-clock, files touched (committed + uncommitted, split),
  findings and gate interventions, each naming its source; tokens only when measured, otherwise a labelled
  fallback line, never a fabricated number.

### Fixed
- `doc-stats.ps1 -UpdateStatus` wrote `docs\STATUS.md` with CRLF line endings, so every `/audit` (which
  mandates it) broke the kit's own line-ending gate. It now writes LF; covered by a `test-kit.ps1` case.
- `test-kit.ps1`: new cases that every kit file the docs tell you to RUN exists, and that the
  forward-declaration exemption stays narrow.

## 0.51.0 - 2026-09-22

### Added - R36: planning-cost ratchet (ask-time scope pricing + a walking-skeleton ratchet)
Grounded in a real bake-off finding (`docs/ASSESSMENT.md`, Failure B): an Opus run grew scope to 28 stories
and 35 sharded tasks, 0 done, before writing a line of code, with no gate anywhere to make that cost
visible. R36 pins a loop, not a one-off check - SCOPE -> PRICE -> ASK -> WALK/WARN -> BUILD -> ANALYZE ->
repeat - via two independent mechanisms under contract C1 (architect-agent-pinned, each sub-decision traced
against the real Opus/haiku bake-off numbers):

Closed via Story S6 (the ratchet) and Story S7 (the pricing sentence):
- **C1a/C1b - walking-skeleton ratchet:** `doc-stats.ps1` now emits a `[ratchet]` WARN when planning mass
  (stories + tasks) reaches 15+ with a done-ratio under 15% - Option B, mass-scaled done-ratio, chosen over
  two rejected alternatives after tracing all three against 5 real scenarios including the bake-off's own
  numbers and a "stalled large project" case the rejected option would have missed.
- **C1c - ask-time scope pricing:** `/stories` now states the real story/task-count delta before the human
  approves further growth; `/design` gives an honest "not priced yet" epic-count when nothing is expanded
  yet, rather than a fabricated estimate - noted as needing to adapt C1c's Opus "epic id" wording, since
  this kit has no Epics section and stories are tagged by Requirement id instead.

### Fixed - four gate defects found in a controlled Haiku-vs-Opus bake-off, plus a self-hosting leak
- `close-unit.ps1`'s Build/Test line parser rejected realistic filled-in `CLAUDE.md` lines (a backtick-
  quoted command with trailing prose); an unresolved Build command now aborts the close (fatal) instead of
  warning and proceeding unverified - `-SkipVerify` is the only remaining escape hatch.
- `doc-stats.ps1` now checks a `Security review: NOT-REQUIRED` waiver's credibility against the project's
  own DESIGN/STORIES content (`auth|login|password|token|session`) instead of only checking a reason exists.
- `doc-stats.ps1`'s hand-tick detector (`[integrity]`) now catches a docs-only commit that hand-ticks a task
  OUTSIDE `close-unit` (which never produces a standalone docs-only commit); separately, it no longer
  false-positives on a sharding commit that ADDS a task as `[ ]`, or on `close-unit`'s own story roll-up
  commit - both found by running the check against this kit's own real history.
- `docs-find.ps1` read `LOCALTOOLS_DOCS_DIR` from `.mcp.json` without the same `Test-Path` guard
  `close-unit.ps1`/`doc-stats.ps1` already use, so an unrewritten dev-path placeholder made it create a
  real, empty directory tree outside the project (`C:\Projects\Claude\MCP\DAD-kit\docs\.index`) - an R35
  violation caught mid self-hosting `/build`. Guarded to match, and the leaked directory removed.

## 0.50.0 - 2026-09-20

### Added - R35: self-verification is sandboxed against real machine state; irreversible actions wait for explicit consent
Extracted from a real incident, not written speculatively: a self-hosting `/build` run doing S1's real
behavioral verification of `uninstall.ps1` found that its PATH/`DAD_HOME`/`~/.bashrc` cleanup was NOT scoped
by the `-ClaudeDir` sandbox parameter, so every "sandboxed" test run - including the existing `test-kit.ps1`
suite - was silently mutating the REAL machine's environment. That was fixed in-session; R35 (`docs/DESIGN.md`)
generalizes the lesson into a binding rule rather than a one-off patch: (a) verifying an acceptance criterion
that would touch real installed state must run against an isolated, parameterized target, never the live
system, with that isolation checked to cover every mutating code path the real run touches; (b) an
irreversible or outside-the-project action requires the human's explicit consent before it runs live -
code-review-only is an acceptable substitute when declined, recorded as which happened and why.

Closed via Story S4 (three tasks): explicit R35 instruction blocks in `dev-agent.md`/`qa-agent.md` (matching
their existing STOP-block style); a new `test-kit.ps1` `Test-Case` that statically parses a state-mutating
script's own `param()` block and flags dangerous calls (env-var writes, `ollama rm`, unscoped `Remove-Item`,
registry edits) sitting outside an `if ($param){...}[else{...}]` guard - verified against both the real,
already-fixed `uninstall.ps1` (passes) and a guard-stripped scratch reconstruction (correctly flagged), with
a permanent regression test for the negative case added after the story's own grade card caught that the
first proof was one-time-manual, not durable; and a `grade-agent.md` requirement to record which verification
mode (live-sandboxed vs. code-review-only) was used for any unit whose acceptance criteria touch real machine
state, and why.

### Changed - distribution package renamed DAD-kit -> DrDad (Story S5, cosmetic only)
`package-kit.ps1` now produces `DrDad-v<version>` instead of `DAD-kit-v<version>`. Deliberately scoped to
just the packaged output's name: the dev-path placeholder `install.ps1` rewrites
(`C:\Projects\Claude\MCP\DAD-kit`), the `.bashrc` managed-block markers, and every template `.mcp.json`
placeholder string all still read `DAD-kit` on purpose - that mechanism is load-bearing, not cosmetic, and a
full rename was considered and explicitly deferred. Verified by actually running `package-kit.ps1 -Folder`
against a scratch directory and confirming the placeholder survived untouched inside the real generated
output, not just by reading the diff.

### Fixed - the same CRLF-vs-.gitattributes bug found and fixed three times in one session, plus a self-hosting gate gap
While closing S4, `close-unit.ps1`'s `Save-Text` helper was found hardcoding CRLF regardless of a target
file's `.gitattributes` convention (`* text=auto eol=lf` for `STORIES.md`/`TASKS.md`) - invisible to `git
status`/`diff` because the clean filter normalizes it away when computing the staged blob, so the commit
looked fine while the working-tree copy was silently wrong. Fixed, with a regression test.

A follow-up `/assess` pass (prompted by wanting to check the kit's own health right after S4/S5 closed) found
the identical bug pattern twice more, still live: `api-surface.ps1`'s `Add-SourceFiles` was doing the exact
same thing to `docs/API-SURFACE.md` - confirmed **actively failing the gate** at the time (regenerated after
every build, so it re-broke on every `close-unit` run) - and `ratchet.ps1` was doing it to its own
gitignored `.claude/.dad-ratchet.json` baseline (harmless to git, but caught by `test-kit.ps1`'s scan since
it didn't exclude `.claude/` the way it excludes `.git/` - fixed at the root by adding that exclusion, since
a gitignored runtime directory isn't source to begin with). Both writers fixed to join with LF; the
`api-surface.ps1` fix got a new regression assertion. No shared "write LF text" helper exists across the
~18 call sites doing this kind of write kit-wide - flagged as the root cause of the recurrence and deferred
to a future `/retro` pass rather than refactored ad hoc (`docs/ASSESSMENT.md`).

The same assessment also caught that this kit's own `CLAUDE.md` never matched what `close-unit.ps1`'s
`Get-ClaudeCommand` parser expects (a literal `- Build:` bullet, not `- C# server:`) - every unit closed
against this repo's own self-hosting (T4.1-T5.1, S4, S5) had silently skipped build verification as a
result. Fixed the bullet; added a `Test-Case` that copies the kit's REAL `CLAUDE.md` into a sandbox and
asserts `close-unit` actually finds the build command, since no existing fixture ever exercised the kit's
own file (all were synthetic).

Separately, GitHub's post-push CI run on `main` caught a real bug `test-kit.ps1` had never seen locally:
`docs-find.ps1` (the "shell door" into the doc corpus, used because models call shell commands far more
reliably than `search_datasheets`) hard-exited when `local-tools.exe` was simply missing, rather than
falling back to its own literal-scan mode - defeating its own stated purpose of still answering when the
normal path is unavailable. This only surfaced on a genuinely fresh checkout (CI), because any dev machine
that has ever run a build already has the exe sitting there, masking the gap. Restructured so "not built" is
treated the same as "search failed" and falls through to the same fallback path; verified directly by moving
the exe aside and confirming the tool still answers via literal scan instead of exiting with nothing.

## 0.49.1 - 2026-09-17

### Added - examples/cms3: a real, runnable build artifact, not a description of one
DrDad now ships a working example: a `dotnet publish` of cms3 (21 stories, 82 tasks, every one built and
tested through `close-unit`) copied into `examples/cms3`, with a README covering how to run it
(`dotnet CMS.dll`) and why the admin login is opt-in (`CMS_SEED_ADMIN_PASSWORD`, no baked-in credential).
It is a compiled artifact, not source - Razor views precompile into `CMS.dll`, so distributing it is
genuinely more opaque than handing over the project tree, not just nominally so.

Getting here surfaced a real fix in cms3 itself first: `CMS.csproj` (and its test project) referenced
`Microsoft.AspNetCore.Mvc.Razor.RuntimeCompilation` with no `.AddRazorRuntimeCompilation()` call anywhere -
dead weight pulling the full Roslyn compiler into every publish. Verified independently (by a separate
session working cms3 directly, per a hand-off prompt, not assumed): removing it dropped the publish output
from **85 MB / 499 files to 57 MB / 166 files**, with `dotnet build`/`dotnet test` (61/61) and a real
standalone HTTP smoke-test unaffected. Filed and closed as cms3's own Story S21, matching its established
hygiene-story pattern (S15) rather than a silent edit - `STORIES.md`/`STATUS.md` stayed in sync.

Packaging choice, deliberately: the compiled binaries in `examples/cms3` are **gitignored**, not committed -
committing ~57MB of DLLs would bloat this repo's history permanently and every republish would duplicate
another full copy (hard to undo later; staying gitignored is trivially reversible the other way). Only the
README is tracked. `package-kit.ps1` still ships the artifact correctly regardless, since it copies the
live filesystem, not git - distribution does not depend on the binaries being tracked at all.

Before any of this shipped, the copied-over cms3 source was independently sanity-checked end to end: a full
`scan-secrets.ps1` pass (171 files, clean), the package-reference removal confirmed directly (not just
trusted from the hand-off session's report), git history checked against its claimed commits (matched, not
fabricated), and build + test (61/61) re-run independently before treating any of it as verified.

Tests: `examples\cms3` must carry a README but never the compiled binaries in git history (gitignore
shape asserted, and `git check-ignore` confirms the README is the one exception); if a build artifact
happens to be present, it must not contain a runtime `cms.db` or any Roslyn DLL (the exact regression this
change fixed). The kit's own ASCII/line-ending hygiene checks (`Get-KitFiles` and the line-ending test) now
exclude `examples\` - its vendored third-party files (e.g. jquery-validation's own LICENSE.md) and
publish-generated JSON are not kit-authored text and were never meant to be held to the kit's own
authorship conventions, the same reasoning `_tempReference`/`bin`/`obj` already get.

## 0.49.0 - 2026-09-17

### Added - local_generate actually gets used now: wired into CLAUDE.md, dev-agent, and qa-agent
0.48.0 shipped the `local_generate` tool, correctly gated to hybrid mode - but nothing anywhere told a
model it existed. Checked two real cms3 runs after the tool had been live for two days: zero mentions of
`local_generate` or hybrid in either transcript. This is the exact failure mode that once made
`search_datasheets` get called ZERO times across nine graded runs before the kit grew a shell door for it -
a correctly-built capability nobody reaches for is not a working feature.

Closed at the two levels that actually matter:
- **`CLAUDE.md` (every session's ambient orientation)** gets a new `## Hybrid: the local co-processor`
  section - self-conditioning wording ("if this session is running in HYBRID mode"), so it is harmless
  noise outside hybrid and real orientation inside it. `upgrade-project.ps1` now treats `## Hybrid` as a
  kit-owned section, so existing projects (cms3 included) pick this up on their next upgrade, not just new
  scaffolds.
- **`dev-agent` and `qa-agent` are ACTUALLY wired, not just informed.** A subagent is restricted to only the
  tools in its own frontmatter (R32 - "a subagent is an unguarded, unobservable region") - CLAUDE.md telling
  a session the tool exists is not enough for a SUBAGENT to call it. Both agents now have
  `mcp__local-tools__local_generate` granted, plus an explicit instruction section: dev-agent may delegate a
  first-pass implementation guess or boilerplate it will review; qa-agent may delegate synthetic test data
  it will inspect before it lands in an assertion. Both instructions repeat the honesty fence in the agent's
  own words (never bank unverified, never delegate the hard/judgment part) rather than relying on the tool's
  own description alone. `grade-agent`, `security-agent`, and `architect-agent` were deliberately left
  UNwired - their job is judgment and citation, and delegating that to a weak local model is the opposite of
  this kit's thesis, not an oversight.

Tests: the CLAUDE.md/upgrade-project test now asserts the Hybrid section gets APPENDED to a project that
never had it (not just grepped for text - the existing fixture already proves real section-splice behavior,
extended rather than duplicated); a new test asserts both agents carry the tool grant AND the honesty-fence
wording, and asserts the three judgment-role agents were NOT granted the tool.

## 0.48.3 - 2026-09-17

### Fixed - two stray marketing HTML files shipped inside the kit's own docs\ (a maintainer mistake, not a user bug)
0.48.2 accidentally committed `docs/index.html` and `docs/series.html` - standalone exports of the DrDad
Field Manual and Video Series artifacts, unrelated to the kit itself. A working-directory mixup during an
export wrote them into the kit's `docs\` instead of the intended destination, and `git add -A` swept them
into the 0.48.2 commit without being scrutinized closely enough before it shipped. Real cost, not just
clutter: `docs\` is indexed PLAINTEXT by local-tools' own RAG (`search_datasheets`), so a 36KB + 23KB
marketing page would have polluted the kit's own corpus with unrelated chunks, and `package-kit.ps1` never
excludes `docs\`, so both files were already staged into the distributable `DAD-kit-v0.48.2.zip`. Removed;
regression test added (`docs\` is markdown by design - any `.html` file there is now a hard failure).
Same standard this project holds every other bug to: a script catches it, not a promise to be more careful.

## 0.48.2 - 2026-09-16

### Fixed - `install.ps1 -Hybrid` failed with "the property 'LOCALTOOLS_HYBRID' cannot be found on this object"
Reported live on a real install. `settings.json`'s `env` block has no `LOCALTOOLS_HYBRID` key by default -
it is a brand-new property `-Hybrid` is meant to add. `$s.env.LOCALTOOLS_HYBRID = "1"` is plain dot-assignment
on a `ConvertFrom-Json` `PSCustomObject`, which can only OVERWRITE an EXISTING property, never CREATE one - it
throws exactly that error the first time a key doesn't already exist. Every `-Hybrid` install hit this;
`ANTHROPIC_MODEL`/`ANTHROPIC_SMALL_FAST_MODEL` on the same lines were fine only because those keys already
exist in the template. Fixed with `Add-Member -Force` (creates on first install, overwrites on a re-install).

The regression test that was supposed to catch this only grepped the source text
(`LOCALTOOLS_HYBRID\s*=\s*"1"`) - which the broken line itself matched, so it shipped green. Replaced with a
test that actually RUNS the mutation against the real `settings.json` (not a hand-built fixture, which could
accidentally include the key and hide the same bug) and confirms it doesn't throw, the value reads back, and
it survives a JSON round-trip. A second assertion forbids the old plain-assignment pattern from returning.

## 0.48.1 - 2026-09-15

### Docs - record the three backend modes in the design doc (it was silent on cloud, and stale)
The LOCKED design doc predated cloud mode: it had no requirement for it, and its "Out of scope" list still
said "Cloud models (offline-first)" - directly contradicting a mode that had already shipped. Flipped to DRAFT,
added **R34** (the three backend modes - local / cloud / hybrid - with the "GPU is never idle" guarantee and
the deterministic gating of `local_generate`), reconciled the Goal and the Out-of-scope line so offline-first
is stated as the DEFAULT and thesis while cloud/hybrid are opt-in alternate backends, then re-LOCKED. No code
change - this makes the design record match the kit as built through 0.48.0.

## 0.48.0 - 2026-09-15

### Added - HYBRID mode: the GPU as a co-processor for the cloud model, and cloud mode stops wasting it
In cloud mode the GPU looked idle, but it never was: `local-tools` talks to Ollama independent of the agent
loop, so embeddings (search / corpus) and `describe_image` already ran on it - unless Ollama happened to be
down, in which case RAG silently degraded to a literal keyword scan and nobody was told. Two changes:

- **Cloud mode now VERIFIES the co-processor.** `install.ps1 -Cloud` pulls / confirms the embed and vision
  models (instead of "no Ollama models to build"), and `dad doctor` reports the local co-processor - so the
  semantic RAG that makes the kit worth using actually runs on the 5080, and a literal-scan fallback is loud,
  not silent.
- **`install.ps1 -Hybrid` - a third mode.** The cloud agent loop of `-Cloud`, PLUS the GPU offered to the
  cloud model as a drudge co-processor. It sets `LOCALTOOLS_HYBRID=1`, which registers ONE extra MCP tool,
  `local_generate`: the cloud model delegates bounded, low-stakes generation to the local model - a first-pass
  implementation guess it will review, synthetic test data, boilerplate - keeping that off the cloud budget.
  Division of labor: cloud = the brain; the local GPU = senses (embeddings, vision) and drudge-work.

The honesty fence is built in, not merely asked for: `local_generate` is a SEPARATE tool type registered ONLY
when the flag is on (Program.cs uses explicit `WithTools<T>()`, not assembly scanning), so in local/cloud mode
the tool does not exist at all - the weak local model can't be handed a job the mode exists to keep on the
cloud brain. Its output is prefixed `[LOCAL DRAFT - verify before use]`. `dad doctor` sets the flag and probes
the running server to CONFIRM the tool is exposed (not just that the marker is set), and warns if it leaks into
a non-hybrid install. The mode lives in one place (`settings.json` env), so re-installing as cloud/local clears
it. `local_generate` uses the models.json default model (devstral); override with `LOCALTOOLS_DRAFT_MODEL`.

Tests: the server advertises 8 tools with the flag off and 9 (with `local_generate`) on; Program.cs must gate
on `Rag.HybridEnabled` and must not use assembly scanning; install sets/clears the flag across the three modes;
doctor detects hybrid and verifies exposure.

## 0.47.0 - 2026-09-15

### Fixed - corpus ingest wrote into the open PROJECT, not the corpus
A `/corpus <name> refresh` fetched its sources with the `ingest_url` MCP tool, which writes to `<root>\web\`
where `<root>` is the FIRST `LOCALTOOLS_DOCS_DIR` root - and that root is fixed when the MCP server starts, to
the current project's `docs\`. A per-call env change cannot move it. So a razor-htmx-ui corpus refresh, run
from inside cms3, landed all eight fetched pages in **cms3's** `docs\web\` and rebuilt cms3's index;
corpus-agent had to relocate the files by hand and repair cms3's index every time. It would recur on every
refresh. Closed deterministically:
- **`local-tools --ingest <url> [docsDir]`** - a shell door (like `--reindex` / `--search`) that sets the
  root FROM the arg before `Rag` initializes, so the fetch and its reindex land in the GIVEN root's `web\`.
- **`dad corpus ingest <name> <url> [-Env <env>]`** - passes the corpus folder as that root, so a corpus
  fetch hits the corpus, in a fresh process, never the running project.
- **corpus-agent no longer holds `ingest_url` / `index_datasheets`.** The door that caused the bug is
  removed from its toolset (not just discouraged in prose) - it must use `dad corpus ingest`. Its build/refresh
  instructions now call the corpus-scoped verb.
- **`dad corpus check`** now counts material in `web\` as well as `sources\`, so a refreshed corpus reports its
  fetched content instead of "0 files".

Regression test: with `LOCALTOOLS_DOCS_DIR` pointed at a "project", `--ingest <url> <corpus>` must create
`<corpus>\web\` and leave the project's `web\` untouched (proved offline via a `.invalid` URL, since
`IngestUrlAsync` creates the target `web\` before it fetches).

## 0.46.0 - 2026-09-15

### Added - entry-point UI coverage + stack "skins" for ui-agent / ux-agent
cms3's home page shipped as the stock "Welcome / Learn about ASP.NET Core" scaffold with ALL navigation hidden
behind auth - a first (anonymous) visitor lands on a dead end. It fell through every UI check: the entry point
was never a `[ui]` task, so ux-agent never reviewed it, and the nav-links check passed (links existed, just
auth-gated). Closed from three sides:
- **taskmap** always emits an **ENTRY-POINT `[ui]` task** - the home / landing as a real start for the actual
  first, often anonymous, visitor (path to the main functions + public content; not scaffold; not
  all-nav-behind-auth).
- **doc-stats** adds a `[ui]` WARN when the entry point is still the **default scaffold** (stock ASP.NET / CRA
  / Next / Vite markers) - a greppable "bare front door" signal.
- **ux-agent** reviews the entry point in the **logged-out state** (all-nav-behind-auth = a P1 dead door).

Plus **stack "skins":** ui-agent and ux-agent now ADOPT the project's UI stack (from `CLAUDE.md`) and
build / review in that stack's idioms - React + shadcn vs Go / .NET + HTMX vs Blazor - consulting `STYLE.md`
(look), a **`<stack>-ui` corpus** if one exists (the authoritative technique), and `UI-TOOLING.md`
(shadcn / superdesign). A wrong-stack idiom is a defect even when it "works". So the authoritative per-stack
UI expertise is a **corpus you build once and every project's ui-agent wears as its skin**.

## 0.45.0 - 2026-09-14

### Added - corpus REFRESH mode: a dialogue-free grab -> cite -> reindex cycle /loop and routines can drive
0.43's `/corpus` starts with a human directive dialogue, so `/loop /corpus` stalls at the approvals. This adds
the refresh half - the autonomous re-grounding. **`/corpus <name> refresh -env <e>`** skips the dialogue: it
gates on `dad corpus check` (refuses to refresh a half-set directive), then `corpus-agent` re-ingests ONLY the
pinned sources (cited, DATED), re-indexes, and reports, with **no wait points** - so `/loop 24h /corpus <name>
refresh` or a scheduled routine keeps a corpus current on the latest grounded data. It never widens scope on
autopilot and never banks an uncited claim - it refreshes DATA, and leaves any contested "take" to a
human-run `/corpus`. `dad corpus refresh` is the reindex-only CLI verb (the web fetch is agent-driven, hence
the slash-command form for the full cycle).

## 0.44.0 - 2026-09-14

### Added - /assess + codebase-analyst: reverse-engineer a brownfield codebase into a grounded assessment
The kit could design and build greenfield; it could not ONBOARD an existing project. `/assess` does - it
reverse-engineers ANY codebase (not just DrDad projects) into `docs/ASSESSMENT.md`: an architecture map, a
security assessment, implementation notes, and a **prioritized top-N issues list** (severity x effort), every
finding cited to a `file:line` and, where a rule applies, to a SME source from a security / architecture
corpus. `codebase-analyst` establishes the real surface first (build + `dad api-surface`, not names), cites
every claim or drops it, and HANDS the strategic call (keep rolling / re-host / rewrite) to the human with
options + tradeoffs. The assessment feeds forward: the top issues -> `/taskmap` -> `/build` (fix), or the
whole thing seeds `/design` DRAFT (propose a migration or rewrite). This is the **assess -> propose -> build**
front-end for brownfield work - the discovery/scoping engine - and it is honest that a deep reverse-engineer
is a cloud-strength task. (17 commands, 18 agents.)

## 0.43.0 - 2026-09-14

### Added - /corpus command + corpus-agent: set a corpus's directive and run refresh cycles
0.42 shipped the corpus SCHEME (`dad corpus new` scaffolds a folder + `CORPUS.md`; you edit it). This adds the
CONVERSATIONAL half - the `/design` analog for a knowledge bank. **`/corpus <name> -env <e>`**: (1) pulls the
corpus's current state, (2) validates it deterministically with a new **`dad corpus check`** (flags unfilled
`<...>` manifest sections, missing source URLs, an unbuilt index), (3) spawns **`corpus-agent`** to turn those
gaps into questions and PROPOSE `CORPUS.md` fills - the directive stays human-owned, so it applies edits on
your OK and never widens the scope on its own - and (4) runs the grab -> cite -> index cycle on your go
(`ingest_url` each source into `sources\`, cite it DATED in `SOURCES.md`, `dad corpus build`, then
`dad corpus search` to prove it answers). `corpus-agent` cites every claim and hands any contested "take"
back to you. `dad corpus check` is the honesty gate under it. (16 commands, 17 agents now.)

## 0.42.0 - 2026-09-14

### Added - knowledge corpora: persistent, cited banks projects consult instead of re-researching (pilot)
The `[research]` grounding (0.39) needed somewhere durable for the *decided technique* to live, so opinion-
heavy work (antiforgery-in-tests, OAuth) stops being re-invented every project. This is that store, as files:
a **corpus** is a folder (`CORPUS.md` manifest + `sources\` + `SOURCES.md` + a `.index\`) under an
**environment** - an isolated tree (the data-governance wall between personal and work/client, and portable).
Two CLIs drive it, **no new server** - build/search reuse the existing `local-tools` engine
(`--reindex` / `--search`):
- `dad env list | new <name> | remove <name> | restore <zip> | where` - environments live under
  `%USERPROFILE%\.drdad\environments` (override `DRDAD_ENV_ROOT`).
- `dad corpus [list] | new <name> | build <name> | search <name> "<q>" | remove <name> | restore <zip>`,
  all with `-Env <env>`.
**Remove is SAFE** on both: it `Compress-Archive`s to `_archive\<name>_<date>.zip` and only then deletes the
live tree - `restore` brings it back. A `CORPUS.md` template ships. Pilot scope: the scheme + CLIs; the
synthesis agents and refresh routines build on these folders next.

## 0.41.0 - 2026-09-12

### Added - dad watch alarms on a BUSY-but-no-progress spiral (git HEAD frozen), not just silence
The watchdog assumed *"a spiral produces NO FILE WRITES"* - true for a hung subagent, **false** for the
failure that keeps actually happening: run9 and run11 each churned **~24 hours** editing constantly with git
HEAD frozen and zero commits, until the request timed out - and the idle check never fired because the disk
was busy the whole time. `dad watch` now also tracks git HEAD: when files keep changing but HEAD has not
moved for `-NoProgressMinutes` (**default 20**), it raises a distinct **NO-PROGRESS** alarm (lower beep
pitch) - the session is busy but nothing is landing, go look and stop it if it is flailing (`close-unit`
will not bank failing work, so it cannot self-resolve). This is the safety valve an *unattended* worker
needs, and Agent-Ops contract C4. A real commit (HEAD advancing) re-arms it; `0` disables it; no git =
silence-only, as before.

## 0.40.0 - 2026-09-10

### Added - an offline see->adjust UI loop + honest advisories for the external UI tools
DrDad's UI weakness is structural: it verifies with tests, not pixels, so cms3 shipped Bootstrap markup with
**no Bootstrap linked** - every page rendered unstyled, the build and tests passed, and no markup review saw
it. The field's answer is three levers - component grounding, reference-image grounding, and a see->adjust
loop where the model SEES its output. Two are offline and now ship in the kit; the third (component grounding
via shadcn) and the design-judgment tool (superdesign) are online / account / JS-only, so - per the "one C#
server, offline, multi-stack" design - the kit does **not** install them, it advises.
- **Reference images:** STYLE.md gains a `## Reference` section - drop target screenshots in `docs/references/`
  and ux-agent compares the built surface to them.
- **See->adjust:** `/build`'s `[ui]` step now RENDERS the surface, captures a screenshot, and `ux-agent`
  `describe_image`s the RENDERED pixels against STYLE.md - a P1 when it renders unstyled or broken. The
  screenshot is ux-agent's primary input now, not an optional smoke check.
- **Advisories:** a new scaffolded `docs/UI-TOOLING.md` carries the VERIFIED setup for superdesign (a Claude
  Code plugin + account) and the shadcn MCP (JS/React + Tailwind only), clearly marked optional / online /
  not-installed. `dad doctor` detects a UI project and points at it, tailoring the shadcn note to JS stacks.
The offline loop works on every stack, including cms3's Razor/HTMX where shadcn does not apply. The external
commands were verified against their own docs (superdesign-skill repo, shadcn MCP docs), 2026-09.

## 0.39.0 - 2026-09-10

### Added - pin the decided "how" to opinion-heavy tasks (Refs + [research]) so dev stops inventing it
run9 measured the cost: the local model spiralled **26 hours** reinventing antiforgery-in-integration-tests
that no task pinned - the C3 contract covered the production code, not the test harness. Phase 1 of the fix
puts the decided approach where dev already reads it. `/taskmap` tags opinion-heavy / boilerplate work (OAuth,
antiforgery, JWT, SAML/SSO, payments, EF migrations, ASP.NET Identity) `[research]` and pins the how in `Do:`
- **including the test approach** - plus a new `- **Refs:**` line of index keys (contract / SOURCE / RECIPE
ids) the dev pulls BEFORE implementing. `dev-agent` follows `Refs` instead of deriving mechanics, and returns
a QUESTION when a `[research]` task has none. `doc-stats -Findings` adds a coarse `[research]` WARN when a
`[research]`-tagged or keyword-matched task carries no `Refs` (the how is ungrounded) - it names the tasks,
and stays silent for a plain task or once `Refs` is filled. Phase 2 (a curated playbook, then an online
grounding step that verifies the pinned how against the project's actual framework / DLL / host versions)
builds on these same fields.

## 0.38.0 - 2026-09-07

### Fixed - the signature bank silently dropped types deriving from an ASP.NET framework base
Drafting a `## Domain model` for cms3 tripped the new `[domain]` check on `ApplicationUser` - which turned out
to be a real hole in the signature bank, not a false alarm. `ApplicationUser` (public, built, `: IdentityUser`)
was **absent** from `API-SURFACE.md`, so `dad api-surface -Lookup ApplicationUser` returned nothing and a dev
building the user entity got no signature - a direct meandering cause. The reflector (`ApiSurface.cs`) resolved
types against bin + the .NET runtime but **never the ASP.NET Core shared framework**, where `IdentityUser`
lives, so a type whose base is there could not be described and was dropped while same-assembly POCOs survived.
Fix: add the `Microsoft.AspNetCore.App` shared framework to the reflector's resolver paths (resolver-only, so
the emitted surface does not bloat), then de-dup by assembly name. Verified on cms3 - `ApplicationUser` now
appears (with its file), and `[domain]` goes correctly silent. Regression test builds a `FrameworkReference`
lib with a `: IdentityUser` type and asserts it survives (skips where the ASP.NET framework is absent).

## 0.37.0 - 2026-09-03

### Added - a pinned domain model (## Domain model) + a coarse, informative [domain] drift check
Watching real runs, dev-agents improvise entity shapes per story because the shared nouns were never pinned:
`DESIGN.md` had `## Contracts` but no domain model, so there was no INTENDED shape for `API-SURFACE.md` (which
reflects what was BUILT) to be checked against. Now the design phase pins one - `## Domain model` (entities,
fields, invariants, states), written by the architect-agent before lock; `/taskmap` front-loads a task per
core entity in the walking skeleton so the shared shape exists from task 1; `dev-agent` is told to build
against it, not invent fields per task; and `doc-stats -Findings` adds a **coarse, informative `[domain]`
WARN** - it compares each pinned `### <Entity>` against the types in `API-SURFACE.md` and names any that were
never built, handing over the pinned list to build toward. Deliberately not forced: **names only** (no
field-level match yet), **silent** when there is no model, no surface, or no drift, and `None (no persisted
domain).` opts a stateless project out. The detail is there to be *used* - the models get a chance to pick it
up before anything is hard-gated. Existing projects without the section are untouched (no nag).

## 0.36.0 - 2026-09-03

### Added - the signature bank now names the .cs file each type lives in
Watching a real run, the model kept fumbling *file name vs class name* - editing the wrong file, hitting the
error, walking it back, guessing again. The signature bank (`API-SURFACE.md`) is generated by reflection over
the compiled DLLs, which carry signatures but **not** source paths, so "where does class `Foo` live" was in
no bank. `api-surface` now greps the source after each generation and stamps every solution type heading with
its file - `class AccountController   (in src/CMS/Controllers/AccountController.cs)` (a partial / duplicate
name lists both files). Because close-unit's build-error handler and `dev-agent` already read the bank via
`-Lookup`, the file rides along for free: on a "type not found" error the model is handed the signature **and**
the file, no search required. `api-surface -AnnotateFiles` re-stamps an existing bank without a rebuild. It
will not cure the mid-edit looping itself - that happens between tool calls, in the model's reasoning, where
no gate can fire - but it removes the excuse to guess.

## 0.35.0 - 2026-09-03

### Fixed - STATE FACTS qualifies the [x] count so a fabricated total cannot pose as verified
A real audit (the `quality` model on cms3) wrote *"State Facts (verified): Tasks 44/44 [x], Stories 5/5
DONE"* while its OWN `[integrity]` finding said 32 of those tasks were hand-ticked with no commit. The model
trusted the FACTS line's bare count and filed the contradiction as a footnote. So `doc-stats -Findings` now
qualifies the count: `[x]` counts checkboxes, which a hand-tick fakes, so when no commit backs them the line
reads `tasks 44/44 [x] (12 committed, 32 UNVERIFIED)` plus a red caveat, instead of a bare `44/44 [x]`. The
FACTS line and `[integrity]` can no longer disagree. When every `[x]` is committed (or there is no git), the
line is unchanged.

## 0.34.0 - 2026-08-28

### Added - cloud mode (`install.ps1 -Cloud`): run the whole loop on Anthropic's API
DrDad's gates are model-agnostic - the only thing coupling it to "local" was the Ollama base-URL redirect in
settings.json. `install.ps1 -Cloud` drops that redirect (its ABSENCE is the mode - no marker file), skips the
Ollama reconcile + GPU tuning, and points the model aliases at Anthropic ids. Same commands, agents, and
gates, on frontier models - which clears most of the fabrication/spiral/instruction-following hurdles that
are really symptoms of a weak local model.
- **Mapping** (cost-tiered, a per-alias `cloud` id in models.json): `fast` -> Haiku 4.5 ($1/$5, bulk),
  `dev`/`coder`/`oss`/`gemma` -> Sonnet 5 ($2/$10, everyday), `quality` -> Opus 5 ($5/$25, hard). The six
  local aliases collapse onto Anthropic's three tiers; they still resolve, so command guidance is unchanged.
- **`use-model` and `dad-doctor` are mode-aware** - both derive local-vs-cloud from the settings' base-URL,
  so an alias resolves to its Ollama tag or its cloud id automatically, and the doctor stops flagging a cloud
  user's (correctly) absent Ollama + local models as failures.
- **Cost:** run bulk on a cheaper alias, `use-model quality` for the hard parts; prompt caching is automatic.
  The tradeoff is real - cloud gives up offline/private/free for reliability. Local stays for private
  discovery and free tinkering.

This is a Claude-Code layer, not an SDK app, so it needs Claude Code either way; RAG embeddings use Ollama if
present, else fall back to a literal scan.

### Tests
Cloud: every alias has a real `claude-*` cloud id; `-Cloud` drops the redirect; `use-model` resolves an alias
to its cloud id under cloud settings and to its Ollama tag under local settings.

## 0.33.3 - 2026-08-28

### Docs - pre-push sanity check
`docs/PUBLISHING.md` gains a single copy-paste go/no-go block to run right before a public push: it confirms
no sensitive path is tracked (`git ls-files`), runs `scan-secrets` over the tree, and runs `gitleaks` if
installed - printing `CLEAN - safe to push` or a red stop list.

## 0.33.2 - 2026-08-28

### Docs - attribution + copyright
- `LICENSE`: copyright is now Kristen Overmyer (was a placeholder "the DAD-kit authors"), and the
  third-party note reads DrDad - the LICENSE file has no extension, so the rebrand sweep had skipped it.
- `README`: a Credits section - designed and directed by Kristen Overmyer, implemented with Claude Code,
  with per-change attribution in the `Co-Authored-By` commit trailers.
- `PUBLISHING.md`: the initial public commit carries the `Co-Authored-By` trailer and uses a personal (not
  work) git identity.

## 0.33.1 - 2026-08-28

### Docs - public-release readiness
Polish ahead of a public GitHub push (no functional change):
- README: the case count is current (130+), Windows is framed as a deliberate target rather than a gap, the
  Quickstart clones to `drdad`, and a note explains the release asset keeps its historical
  `DAD-kit-v<x>.zip` name (it is DrDad inside).
- Added `docs/PUBLISHING.md` - a clean-slate release runbook: rotate any real creds + report them, build an
  audited copy with `package-kit -Folder`, scan with `scan-secrets` + `gitleaks`, push a fresh single-commit
  repo that keeps the CHANGELOG (dropping history that would need auditing), then tag + cut a Release.
  Windows-only stays the intended platform.

## 0.33.0 - 2026-08-28

### Changed - the stop guard resists reflexive -Ack, and [integrity] names manufactured green state
The ceiling under the UI divergence: a run did all the work inline, hand-ticked the tasks, `-Ack`'d dad-guard
twice, and ended with HEAD never moving - nothing committed, five stories "done." A Stop hook cannot stop a
shell command (fail-open is the design and stays), so the override is now AUDITED and ESCALATING rather than
silent:
- `dad-guard -Ack` records every override to `.claude/.dad-ack-log` (timestamp, git HEAD, optional
  `-Reason`), and a REPEAT ack while HEAD has not moved (no commit since the last ack) escalates loudly and
  names the fabrication pattern instead of quietly clearing.
- `doc-stats -Findings` consolidates the hand-tick gap: instead of 36 `[dev] ... no commit mentions it` lines
  that read like a to-do list, ONE loud `[integrity]` finding names the count, the frozen HEAD, and how many
  times the guard was `-Ack`'d - the signal that the green state is manufactured, and it costs the grade.
  Below 5 uncommitted-done units it stays the per-unit `[dev]` lines.

Honest scope: this cannot FORCE a commit - nothing can force a model to run close-unit - but it makes the
bypass loud, recorded, and graded, which is the kit's answer to what it cannot hard-block.

### Tests
New: `-Ack` logs the override and a frozen-HEAD repeat escalates; doc-stats emits one `[integrity]` line (not
per-task `[dev]` spam) and surfaces the `-Ack` count.

## 0.32.0 - 2026-08-28

### Added - STYLE.md, the visual contract (why "complete UI" kept diverging)
A real cms3 run built five feature stories and shipped a UI with no design TARGET: Tailwind named in
CLAUDE.md but hand-rolled ad-hoc CSS in the build, and a `_Layout` linking to NONE of its four controllers -
a set of pages with no way to navigate between them. Three causes, now addressed:
- **No visual target.** New `docs/STYLE.md` is the visual contract - palette (named hexes), type scale,
  spacing, tone, component conventions, branding - human-owned. `/design` fills it for a UI project (2-3
  aesthetic directions, you pick; it does NOT lock, so you can retune the vibe anytime). Scaffolded by
  new-project; added to existing projects by upgrade-project.
- **UI completeness owned no task.** `/taskmap` now tags visible-surface tasks `[ui]`, writes their
  acceptance in UX language (reachable from the nav, primary action prominent, empty/loading/error states,
  conforms to STYLE.md), and EMITS the connective tasks a feature backlog skips - a navigation/shell task and
  per-view states - because if they are not tasks they are not built. `/build` routes `[ui]` tasks to
  ui-agent -> ux-agent instead of a generic dev-agent.
- **The look was never checked.** `doc-stats -Findings` reads the STYLE.md palette hexes and WARNs `[style]`
  when the project CSS uses colors outside them (an unfilled template palette is ignored; vendor/min CSS
  excluded). ux-agent now reviews every surface against STYLE.md (palette, type, tone, branding). WARN, not a
  hard block - the aesthetic is yours; the kit computes the mechanical half and routes the rest to review.

The measured cause underneath all of it: the run sent UI work to `dev-agent` (ui-agent/ux-agent spawned ZERO
times) and overrode dad-guard without committing. The `[ui]` tag makes routing a property of the task rather
than a prose decision the orchestrator skips.

### Tests
New: STYLE.md is scaffolded and wired into /design + /taskmap + ux-agent; doc-stats `[style]` flags
off-palette CSS and stays quiet on an on-palette or an unfilled-template palette.

## 0.31.0 - 2026-08-28

### Added - playtest-agent, a feel pass for experiences (the game analog to ux-agent)
A game/sim/XR project is mostly FEEL, which no test can score - and the kit routed that to the human in prose
("hand me a visual checklist"), exactly the kind of instruction that gets skipped. New `playtest-agent` is the
build-time analog to ux-agent, for interactive units: it reads the TEDD's Vision + the built systems and
returns a concrete PLAY PROTOCOL (launch, core-loop feel, controls, feedback, readability, pacing,
failure/edge states, onboarding) plus any P1 mechanical gaps for dev-agent - but it does NOT score fun; it
hands the verdict to the human. The sign-off is recorded: `close-unit -Playtested` stamps a `Playtested:`
commit trailer, `doc-stats -Findings` reports `[playtest]` when the design doc is TEDD.md but no commit
records a playtest, and close-unit nudges in-loop when experience code lands without one. WARN, not FAIL - a
local box may have no one at the controls, and a close must never deadlock on a playtest.

### Fixed - reconciled the stale Unity TEDD
`templates/unity/docs/TEDD.md` was an old-shape design doc (stories inline, no contracts or security gate)
that diverged from the modern `templates/_common/docs/TEDD.md` the scaffold actually uses - the exact
"a kit-owned copy goes stale" trap the FRAGMENT rule exists to prevent. Deleted it (the design doc lives only
in `_common`), rewrote `templates/unity/README.md` to the current stack-profile flow, and the FRAGMENTS test
now asserts no stack dir carries a DESIGN.md/TEDD.md.

### Tests
16 agents now (playtest-agent added). New cases: playtest-agent is a protocol-maker (no Write/Edit),
`-Playtested` stamps the commit and `doc-stats` flags an un-playtested experience; and a stack dir may not
ship a design-doc template.

## 0.30.0 - 2026-08-28

### Changed - the kit is now DrDad (Design Research Document, Agentic Development)
A vision refresh, not a teardown. The new name front-loads what the kit already does: research feeds the
design doc before a line of code (`/research` runs before `/design`), and "Agentic Development" names the
loop. "-kit" is dropped - BMAD uses "-METHOD", not "-kit"; the initialism stands on its own.

This is a BRAND-TEXT change only. The docs (README, GUIDE, CHEATSHEET, the design doc, CONTRIBUTING,
SECURITY, the issue templates, the generic project CLAUDE.md) now read DrDad, and `dad doctor`'s banner with
them. The machinery is deliberately untouched, so nothing a script depends on moves: the `dad` command stays
(dad doctor is, fittingly, Dr Dad), and so do the `dad-*` scripts, `DAD_HOME`, the `Bash(dad:*)` allowlist,
the dev-path placeholder, the `~/.bashrc` block markers, and the `DAD-kit-v<x>.zip` package name (the
distribution artifact keeps its name). The rebrand sweep protected every one of those tokens, and the gate's
placeholder / bashrc / package / old-brand tests confirm none of them moved.

## 0.29.2 - 2026-08-28

### Fixed - dad-doctor catches a stale kit path after a move, and checks the project you are in
Moving a project (or the kit) leaves ABSOLUTE paths behind in two places the model never looks: the
project's `.mcp.json` (its `local-tools.exe` command) and the git `pre-commit` hook (its `scan-secrets.ps1`
path). Both fail quietly - a dead MCP server just looks like "no search_datasheets", and the hook aborts
every commit. cms3, moved off `D:\projects\...`, hit both. dad-doctor already flagged them, but only with
`-ProjectDir`, and it did not distinguish a MISSING path from a different kit. Now:
- run from inside a project with no `-ProjectDir`, it auto-detects and checks it - the natural "run dad
  doctor" reflex works (and it skips the kit's own self-hosting folder);
- a `.mcp.json` exe path that does not exist is named as such ("does NOT exist ... stale after a move?");
- both the `.mcp.json` and pre-commit-hook fixes route to `dad upgrade-project`, the one command that
  repoints them at the current kit.

## 0.29.1 - 2026-08-28

### Fixed - doc-stats accepts IN-PROGRESS as a story status
An older STORIES template shipped `<!-- Status: IN-PROGRESS -->`, and real projects still carry it (cms3,
scaffolded on kit 0.22.0, had it on every story). `doc-stats -Findings` only accepted TODO/DOING/DONE/BLOCKED,
so it read IN-PROGRESS as an empty marker and would flag an honest story as malformed. It now accepts
IN-PROGRESS as a synonym for DOING, with a test that locks the vocabulary. Found while resetting cms3's
fabricated story status to an honest state - a real remediation surfaced the false positive.

## 0.29.0 - 2026-08-27

The cms3 run went "through all 5 stories" and the project root came out full of junk. Both are now computed
findings, and the missing navigation is too.

### Added - `doc-stats -Findings` catches project-root JUNK
A real run left the root with: eleven ad-hoc `IMPLEMENTATION_SUMMARY.md` / `STORY_S2_COMPLETE.md` /
`completed_tasks.txt` files (which CLAUDE.md explicitly forbids), **four path-mangled directories** named
`DprojectsClaudeprojectscms3srcCMS` (a Windows path passed to bash, backslashes eaten, so `mkdir` made one
literal dir), a committed `msbuild.binlog`, and a duplicate `.slnx`. This was the librarian's remit in
PROSE and it did not hold. Now computed:
- ad-hoc status/summary/notes files at the root (the user's own `run*.txt` exports are excluded);
- MANGLED path directories (run-together path names with the backslashes gone);
- a `.binlog` in the tree, and more than one solution file.
Prevention where it is possible: `*.binlog` is now gitignored by scaffold and upgrade; `dev-agent` is told
not to write ad-hoc summaries and never to pass a backslash Windows path to the shell (use forward slashes
or a relative path), with a seeded RECIPES trap. Full prevention of a subagent's file writes is not
possible - so, as with the loops, the kit DETECTS and names it loudly.

### Added - navigability finding (`[ui]`, WARN)
cms3 shipped 5 controllers whose shared `_Layout.cshtml` linked to NONE of them - the app had no navigation,
and `ui-agent` was never routed (that routing is prose). `doc-stats -Findings` now counts the controllers a
web project has and how many the shared layout actually links to, and WARNs when the nav reaches none (or
under half) of them. WARN, not FAIL - navigation design varies - but "5 controllers, 0 linked" is a real,
computable smell. A layout that links them stays silent.

### Added - only close-unit may close a story
cms3 marked 5/5 stories DONE with 21 tasks still open and 4 commits - the DONE markers were written by hand,
not by the close-out. `close-unit` now stamps `closed:close-unit` when it rolls a story up (it reaches that
point only after the build passed, every task is `[x]`, and a commit landed), and `doc-stats -Findings`
flags a `DONE` marker that lacks the stamp - UNLESS the story also looks genuinely closed (all tasks `[x]`
AND a commit mentions it), so a legitimate legacy close stays silent while a fabricated one lights up.

### Added - scratch goes in `_tmp/`, and `dad tidy` cleans up
Two-part answer to the root-junk problem. Prevention: agents are told to put scratch work in `_tmp/`
(gitignored, and emptied by tidy), and the generic `CLAUDE.md` records the convention. Cure: `dad tidy`
lists the junk `doc-stats -Junk` computes (the default lists; nothing is removed until `-Fix`), and
`dad tidy -Fix` removes the stray summaries, mangled dirs, binlogs and duplicate solutions AND empties
`_tmp/`, while refusing to touch a non-project path (the same guard as `free-locks`). `_tmp/` and `*.binlog`
are gitignored by scaffold and upgrade.

### Added - ux-agent, a build-time design review
ui-agent was routed 0 times across 39 dev-agent spawns on cms3, because "notice this is a page and route it
to ui-agent" is a prose decision - the exact kind this kit stops trusting. New `ux-agent` is the build-time
reviewer for a visible surface: it reads the built markup and returns prioritized, concrete suggestions
(reachability, hierarchy, affordances, form labels, empty/loading/error states, consistency) for `ui-agent`
to apply directly. It does NOT edit, and it hands aesthetic judgement to the human - there is still no exit
code for taste. Nothing goes into DESIGN/STORIES/TASKS: the fix lands in the code and `close-unit -UxReviewed`
records the pass as a `UX-reviewed:` commit trailer. The deterministic backstop mirrors the story stamp -
`doc-stats -Findings` reports `[ux]` when a project has visible surfaces but no commit records a review, and
`close-unit` nudges in-loop the moment a surface changes without the pass. WARN, not FAIL: a local box may
have no ux-agent, and a close must never deadlock on a design review.

### Tests
127 cases pass, 0 failed: each junk class is planted and flagged, a user run-export is NOT flagged, a nav-less
layout warns and a linked one does not, navigability never hard-fails; a hand-ticked incomplete story is
flagged while a genuinely-closed one is not; `dad tidy` lists by default and only removes with `-Fix`,
empties `_tmp/`, preserves real files and refuses a system path; ux-agent is a reviewer (no Write/Edit),
`close-unit -UxReviewed` stamps the commit and `doc-stats` flags a surface with no recorded review.
## 0.28.0 - 2026-08-27

### Added - `dad publish-run`, the proving-ground artifact
Records a real session into a git repo's `runs/` folder so "runs as they happen" is an auditable trail
feeding the kit's own hardening:

```
dad publish-run -ProjectDir C:\src\cms3 -Transcript .\run.txt -Label s2-auth
```

It **secret-scans the transcript first and aborts on any hit with nothing written** - a transcript is
exactly where a pasted key ends up, and a secret in a public history is compromised even after deletion.
On a clean transcript it copies `transcript.txt` plus a COMPUTED `doc-stats.txt` / `findings.txt` (the
numbers the kit trusts, not a hand summary), writes `meta.txt` (kit version, model, date, the project's git
HEAD), appends a row to `runs/INDEX.md`, and **commits locally - it never pushes** (publishing to a remote
stays the human's decision). `-RunsRepo` targets a separate proving-ground repo; `-NoCommit` stages only.

The real proof of a run is the project's own `close-unit` commit trail (build- and test-verified per unit);
this wraps human-readable context and provenance around it. `meta.txt` ties each run to an exact kit
version - the seed for a future per-model benchmark.

### Tests
124 cases (was 123): the transcript is scanned before copy, a secret aborts with nothing written, a
non-git target is refused, provenance is recorded, it commits locally, and the script contains no push.
## 0.27.0 - 2026-08-27

Two fixes from the best CMS run to date (a real ASP.NET Core app, 15 of 44 tasks closed before it snagged).

### Added - build-lock recovery (`dad free-locks`, auto in close-unit)
A left-over apphost - a `dotnet run` nobody stopped - held `bin\app.exe`, so the next `dotnet build` failed
with **MSB3026 / "being used by another process" SEVEN times**, and the model could not clear it. `dad
free-locks` clears it, and `close-unit` now calls it automatically on a lock signature and retries the
build once before failing.

It is **safe on any machine**: it only kills processes whose executable runs from THIS project's own folder,
or `dotnet` processes whose command line names this project - never by image name, so it cannot touch
Ollama, Claude Code, the MCP server, or your other work. It runs `dotnet build-server shutdown` first
(harmless), and refuses to operate on a root or home path. `qa-agent` and `dev-agent` are now told to test
IN-PROCESS (`WebApplicationFactory`) rather than launching the app and leaving it running - the root cause.

### Added - the kit reaches EVERY shell
`dad.cmd` works in cmd and PowerShell (PATHEXT), but bash does not append `.cmd` to a bare name, so `dad
doctor` in Git Bash was "command not found" - which a real run hit. Now:
- an extensionless **`dad` bash shim** (LF) that Git Bash resolves, dispatching to the same scripts;
- **`DAD_HOME`** set as a Windows USER variable, inherited by cmd, PowerShell, AND Git Bash;
- an idempotent, clearly-marked block appended to `~/.bashrc` (exports `DAD_HOME`, adds it to PATH) for
  interactive Git Bash with a custom profile.
`uninstall.ps1` reverses all three (PATH entry, `DAD_HOME`, the `.bashrc` block). Re-running install never
stacks a second block - checked deterministically.

### Tests
118 cases (was 117): free-locks is project-scoped and cleared-then-retried by close-unit; the shim exists,
is LF, and dispatches; DAD_HOME + the `.bashrc` block are written and are idempotent and symmetric.
## 0.26.1 - 2026-08-27

`dad watch` was too loud. The alarm was a twelve-line banner, and it re-printed in full on every re-alarm
interval - so a long quiet hold buried the log under repeated banners, which is exactly how a warning
trains you to ignore it.

- The alarm is now **three lines** (quiet duration + last write, what to look for, what to run).
- After it fires once, each further poll prints a **compact dotted tick** - `. [HH:mm:ss] still quiet Nm` -
  in place of re-banging the banner. The last line updates the hold in place instead of stacking.
- The FULL alarm (with beep) re-fires only every `-ReAlarmMinutes` (default 15), so a genuinely long
  spiral still pulls you back, without shouting every 15 seconds.
- Progress re-arms it: the next silence after a write gets a fresh full alarm.

Behaviour verified: one full alarm, then ticks, then a fresh full alarm after a write.
## 0.26.0 - 2026-08-27

The best CMS run yet - a real `src/` with controllers, EF Core migrations and integration tests, `/stories`
and `/taskmap` holding, 9 of 44 tasks closed - was stopped by Windows App Control refusing to run the built
test DLL. With no instruction for that case, qa-agent spent the session trying to **stop the Application
Identity service, add Defender exclusions, and disable AppLocker/WDAC**. That is the worst possible
response: attacking the machine's security instead of reporting a wall it must not climb.

### Added - an ENVIRONMENT BLOCK is detected, named, and never worked around
A build/test failure carrying an App Control / AppLocker / WDAC / "blocked by group policy" /
access-denied-on-a-.dll signature is environmental, not a code failure - the difference decides what should
happen next. `close-unit` now detects that signature (`Show-EnvBlock`) and, instead of the usual "fix the
build" advice, prints: this is an environment block, the code may be fine, and - explicitly - **do NOT stop
a service, add a Defender exclusion, modify AppLocker/WDAC/Smart App Control, or relaunch as admin.**
Lowering a machine's security posture is the human's decision; a local model cannot judge whether it is
safe, and attempting it is how a run does real harm. A normal compile error still gets the normal path -
verified both directions.

The same rule is now in `qa-agent` (return a verdict of BLOCKED, not FAIL), `dev-agent`, and the `/build`
orchestrator (relay verbatim and STOP; never let an agent disable security). Prose AND a script gate,
because prose alone has failed at every layer in this project.

### Tests
121 cases (was 120). A build that prints the App Control signature is reported as an environment block and
forbids the tampering path; an ordinary compile error is NOT mislabelled.

### Note
This does not make a WDAC-locked machine able to run tests - nothing in the kit can, and nothing in it
should try. It makes the kit STOP cleanly and hand the decision to the human, instead of flailing at the
security config for hours.
## 0.25.0 - 2026-08-25

Research projects can now carry DATA, not just documents - for a research site with charts, or a
permaculture harvest log.

### Added - `dad data-stats` and `docs/DATASETS.md`
`/research` captures SOURCES: documents, with provenance, policed by `source-stats`. But a site that charts
anything also needs a DATASET, and nothing in the kit knew what one was. So a column could disappear, a
unit could change from kg to lb, and a scrape could return 3 rows instead of 300 - while the code still
compiled, the tests still passed, and every gate stayed green. **A chart drawn from that data is
confidently wrong, which is worse than one that is obviously broken.**

Same declare-then-verify shape as `SOURCES.md`, which is a proven pattern here. Declare the dataset:

```markdown
## D001: harvest-log
- **File:** `data/harvest-log.csv`
- **Key:** date+bed
- **Min rows:** 5
- **Columns:**
  | column | type | required | range |
  |---|---|---|---|
  | date | date | yes | 2020-01-01..2035-12-31 |
  | kg | number | yes | 0..500 |
  | method | text | no | broadfork;no-dig;mulch |
```

`dad data-stats` then FAILs on: the declared file missing, a declared column absent from the file, an empty
required value, a wrong type, a value outside its range or allowed set, fewer rows than the declared
minimum, and duplicate `Key` values. It WARNs on a column in the file that nobody declared (drift). A clean
dataset exits 0 silently - a gate that fires on good input gets switched off.

Verified against a deliberately broken harvest log: it caught all four defect classes plus the drift
warning, then went silent on the corrected file.

**It checks SHAPE, not TRUTH** - 40 kg logged as 400 passes if 400 is in range. That is the same honest
limit `source-stats` has, and the tool says so in its own output.

### Added - the corpus indexes data files
`.csv`, `.tsv` and `.json` join `.pdf`/`.txt`/`.md`, so "what columns does the harvest log have, and what
does a typical row look like?" is finally answerable from the corpus. For CSV the **header is repeated at
the top of every chunk** - without that, chunk 7 is a wall of anonymous numbers.

### A trap worth recording
The allowed-value separator is `;`, not `|`. The first version used `|` and the check silently passed
everything: the range lives in a markdown TABLE CELL, so a pipe ends the cell and the list was truncated to
its first option. Precisely the silent-nothing shape this kit keeps finding - the check ran, matched
nothing, and reported success.

### Tests
120 cases (was 119).
## 0.24.0 - 2026-08-23

0.23.0 banned delegation from `/stories` and `/taskmap` after three subagent loops. That was an
overcorrection, made by looking only at the failures. The successes refute it:

| spawn | scope | tool calls |
|---|---|---|
| `taskmap-agent(S1.2-S1.5)` | 4 stories | **5** - fine |
| `taskmap-agent(S2.1-S2.8)` | 8 stories | **9** - fine |
| `taskmap-agent(S4.1-S4.7)` | 7 stories | 920 - killed by hand |
| `scribe-agent(all epics)` | everything | 947, then 1023 - hours lost |

Bounded spawns finish in single digits. **Delegation is fine; ONE agent asked to manage the WHOLE job is
not.**

### Changed - one agent per unit (R32, corrected)
`/stories` spawns one `scribe-agent` per **epic**; `/taskmap` spawns one `taskmap-agent` per **story**.
Each starts with a clean context holding only that unit, and the orchestrator gets control back between
them to run `dad doc-stats -Findings`. Both commands also read the design doc **directly with `Read`** -
the 1023-call loop was a repeated `Search **/STORIES.md` for a path `CLAUDE.md` already states.

Added a **RETRY LIMIT of one**, aimed at the orchestrator rather than the agent: if a spawn returns and the
count has not risen, re-spawn that ONE unit once, then stop and report. An orchestrator that keeps
re-spawning is the same loop one level up.

This keeps the context isolation a subagent gives you - which matters at 64K - while making each delegated
step small enough that its failure is cheap.

### Added - `dad watch`, the watchdog
**Nothing can interrupt a spawn once it starts.** Not the `PreToolUse` guard (it does not fire for a
subagent's calls), not the `tools:` frontmatter (it looped on a tool it does not list), and not the
orchestrator - **while a Task runs the orchestrator is SUSPENDED awaiting the result**, so it cannot poll,
cannot read a progress file, and cannot cut the call short. Asking the agent to check in is a prose
instruction given to the one component that has stopped following instructions; that was tried on a real
run and it spiralled for hours anyway.

So prevention is unavailable and the remaining win is DETECTION. A spiral writes NOTHING, so silence on
disk is the signal:

```
dad watch                  # second terminal; alerts after 3 idle minutes
dad watch -IdleMinutes 2
```

It reports each write, re-arms on progress, and on silence prints a red banner, beeps, and says what to run
next (`dad doc-stats -Findings`). It never writes to the project - a watcher that changes what it watches
would reset its own timer and never alarm, which the suite asserts. Verified end to end: sees a write, then
alarms on silence. **Hours lost becomes minutes lost**, which is the whole of the available win.

### Fixed - a test that fired on its own fix, and one stale test name
The `exactly one epic` assertion used a literal space, and the phrase is hard-wrapped as `exactly one\n
epic` - the third time this session a phrase assertion has failed on wrapped markdown, despite a seeded
RECIPES entry about exactly that. All four assertions in that test are now `\s+`-tolerant. The test was
also still named "stays in the MAIN LOOP", describing the superseded rule.

### Tests
119 cases (was 118).
## 0.23.0 - 2026-08-23

A third `/stories` run died the same way, on 0.22.0, with the loop guard installed and watching every tool:

```
scribe-agent(Expand epics into stories)
  Search(pattern: "**/STORIES.md", path: "D:\projects\Claude\projects\cms3")   x1023
  Interrupted
```

That was the ideal case for the guard - an **identical, consecutive, non-shell** call with the matcher set
to `""` (every tool). It should have been blocked on the fourth. It ran **1023 times**, and the transcript
contains no guard output at all.

### The finding: a subagent is an unguarded, unobservable region (R32)

| where | outcome |
|---|---|
| `taskmap-agent` | 920 identical `dir ... 2>nul` calls, killed by hand |
| `scribe-agent` | 947 calls, STORIES.md never written |
| `scribe-agent` | **1023** identical `Search **/STORIES.md` calls, hours burned |
| **main loop, 11 graded runs** | **zero loops** |

Three independent controls do not reach inside a subagent:

1. **`PreToolUse` hooks do not fire** for a subagent's tool calls. Two releases of loop-guard work could
   never have caught any of these. This had been flagged as unverified in 0.19.3 and 0.22.0; it is now
   settled, by the cleanest possible test case.
2. **The `tools:` frontmatter does not restrain it.** It looped on `Glob`, which `scribe-agent` does not
   list; an earlier run had it invoking `Bash`, which it also does not list.
3. **The subagent transcript cannot reliably be exported**, so the run cannot even be reviewed afterwards.

### Changed - `/stories` and `/taskmap` do their work in the MAIN LOOP
Both commands ITERATE over many items, which is where a spiral has room to grow, and both were delegating.
They now do the work directly, **one unit at a time**, running `dad doc-stats -Findings` after each - so an
unparseable ledger surfaces at story ONE instead of after thirty. Both also now say to `Read` the design doc
directly: the 1023-call loop was a repeated search for a path `CLAUDE.md` already states.

Delegation is kept for the genuinely ONE-SHOT, human-approved steps that have never looped: contracts
(`architect-agent`), the security review, a single grade card, one brownfield description, one research pass.
**The rule generalises: if a step needs a gate, it cannot run where the gates do not reach.**

### Fixed - a test that fired on the fix it was meant to protect
"agent-spawning commands name the Task tool" keyed on a command MENTIONING an agent. `/stories` now mentions
`scribe-agent` only to say it must not be spawned, so the test failed on the correct change. It keys on the
spawn instead, and separately requires that a command naming an agent either spawns it properly or forbids
it explicitly - ambiguity is what a weak model resolves by guessing.

### Tests
118 cases (was 117).
## 0.22.0 - 2026-08-23

A `/stories` run died the same way the CMS run did, one layer up: **`scribe-agent` made 947 tool calls and
wrote no STORIES.md at all** before it had to be killed by hand. Three verified causes, all fixed.

### Fixed - the loop guard was structurally blind to it
0.19.3's guard was matched on **`Bash`**. `scribe-agent` has no Bash - its tools are `Read, Grep, Edit,
Write` plus three MCP search tools - so **not one of those 947 calls was visible to the guard**. A loop
breaker that watches one tool is not a loop breaker. The matcher is now `""` (every tool), and a non-shell
call's identity is its tool name plus its input verbatim, so a repeated identical `Read` / `Grep` /
`search_datasheets` is caught exactly the way a repeated command is.

### Added - the read-only spiral rule, because identical-match could never have caught this
An agent that **rewords the query each time** never forms a streak, so the repeat rule was blind to it too.
That is precisely what "lost in search" means. So: **25 consecutive read-only calls with nothing written**
now blocks, and says to read the file directly, write what it has, or report the gap and stop. Any write
resets the counter, so read-heavy work is untouched - verified with reads interleaved with writes.

### Fixed - seven agents had MCP search as their ONLY corpus door
`architect`, `doc-researcher`, `grade`, `requirements`, `research`, `scribe` and `taskmap` all have
`search_datasheets` and **no shell**, so when `local-tools` is not answering they cannot fall back to
`dad docs-find` - and rewording cannot help. What the failing run actually did, recorded in the project's
own `settings.local.json`:

```
"Bash(./docs/search_datasheets.ps1 -Query \"security\")"
"Bash(node cli.js new-project general)"
```

It fabricated a script named after the search tool and tried to execute it. No such file exists anywhere.

Five agents now carry an explicit rule: the design doc, STORIES.md and TASKS.md are **one file each, 10-20
KB** - `Read` them. Searching a corpus for a document you can open is pure overhead even when it works.
Give up after **two** empty searches: two failures mean the door is shut, not that the query was wrong.

### Fixed - the kit had TAUGHT that mistake
The first version of that rule spelled out the fake path as an example of what not to do. For a 14-32B
model a concrete, plausible path in a prompt reads as a suggestion, not a prohibition - the same way a
negative example becomes a template. It is now stated abstractly, and a test forbids any agent naming a
`search_datasheets` script. That test is what caught it.

### Fixed - `2>nul` was invisible in one JSON encoding
The guard reads its payload with a regex rather than `ConvertFrom-Json` (measured: ~500 ms per invocation
in PS 5.1, on a hook that runs before every tool call). So JSON escapes arrive verbatim - and PowerShell's
own `ConvertTo-Json` encodes `>` as `\u003e`, which meant `2>nul` sailed straight past the check in that
encoding while Node's literal form was caught. Both handled now.

### Added - `dad loopguard -Bench`, because this cost cannot be assumed
The guard now runs before EVERY tool call, so its cost is multiplied by the whole run - and the dominant
term is not the script, it is **how fast the machine starts a process**. On the dev box bare PowerShell
startup alone is ~800 ms, making the guard ~1.7 s per call: roughly 8 minutes over a 300-call run. On a
machine with fast process launch it is a fraction of that. `-Bench` measures it where it actually runs and,
if it is expensive, prints the exact `settings.json` edit to narrow the matcher to
`Bash|Grep|Glob|Edit|Write|mcp__local-tools__.*` - which skips `Read`, the highest-volume tool, while still
catching command loops and search spirals and still seeing the writes that reset the spiral counter.
State handling was moved from JSON to flat text for the same reason.

### Still unverified
**Whether `PreToolUse` hooks fire for calls made inside a subagent.** Claude Code is not installed on the
dev box, so this cannot be settled here - and the evidence is mixed, since `scribe-agent` ran a Bash
command its `tools:` list does not include. If hooks do not reach subagents, the prose fixes above are what
has to hold, and the next honest step is bounding these agents by construction rather than by hook. The
next real run answers it either way.

### Tests
117 cases (was 115). The spiral threshold is injectable (`-SpiralLimit`) so the suite proves the behaviour
in a handful of invocations rather than 25 at ~1.7 s each.
## 0.21.0 - 2026-08-22

One shell-neutral entry point, and line endings settled where they are actually governed.

### The diagnosis first
The reported pain was "line-ending shenanigans between shells". Measured, it was not a shell problem:
**27 of the kit's text files held BOTH CRLF and LF**, and every one of them got that way from edits that
wrote CRLF strings into an LF file - all inside a single shell. There was no `.gitattributes` and no test.
A kit-level "line-ending style" setting could not have prevented any of it either, because the tools that
read these files - git, .NET's regex engine, Node reading `settings.json`, `cmd.exe` parsing a `.cmd` - do
not consult kit settings.

What it broke, both observed here: .NET multiline `^...$` anchors match before `\n` and NOT before `\r\n`,
so a pattern silently half-works on a mixed file; and a literal replace built with CRLF matches nothing in
an LF region, so the edit no-ops - which is how the README's H1 got mangled and how 7 of the design doc's
31 requirements got glued onto previous lines where the ratchet could not count them.

### Added - `.gitattributes`, and a test
LF everywhere; **CRLF for `.cmd`/`.bat`**, because `cmd.exe` has historically misparsed LF-only labels and
`goto` (it happens to work on Windows 11 - tested - but this installs on other people's machines and the
cost of being conservative is zero). All 27 mixed files normalized. A test now asserts every text file is
internally consistent AND matches the rule, and fails if it scans fewer than 50 files so it cannot pass by
matching nothing.

### Added - `dad`, one entry point for every kit operation
```
dad doc-stats -Findings
dad close-unit -Id T1.1 -Title "walking skeleton"
dad doctor
```
Three reasons this is a `.cmd` and not a bash script:

- **Shell neutrality.** It behaves identically from Git Bash, cmd and PowerShell (all three tested,
  including a path containing spaces), and Git Bash converts POSIX paths on the way in - so `dad doc-stats
  -ProjectDir /c/foo/bar` and the Windows-path form resolve to the same place. The model never picks a
  dialect for a kit operation. Dialect-guessing is what produced `dir ... 2>nul` under bash: cmd syntax,
  which writes stderr to a FILE named `nul`, returns nothing, and got repeated 920 times.
- **Permissions.** Claude Code's allow list is per-executable. 24 wrappers means 24 entries that drift, or
  a prompt per call - and prompts are what make agents stall. One entry point needs one entry: `Bash(dad:*)`.
- **Brevity.** It replaces `powershell -ExecutionPolicy Bypass -File "C:\long\path\doc-stats.ps1"` at all
  **22 call sites** across 13 command and agent files. Shorter lines are less for a 14-32B local model to
  get wrong.

`install.ps1` puts the kit on the USER PATH; `dad-doctor` checks that `dad` is runnable, that it is merely
not-yet-in-this-shell, or that it is missing entirely, and checks the allow-list entry. The individual
`<name>.cmd` wrappers still exist and still work.

### Why the scripts stay PowerShell
They are the implementation, now invisible. **Git Bash ships no `jq`** (verified), and the kit does real
JSON surgery on `settings.json`, `.mcp.json` and `models.json` - parse/serialize, never string-replace,
precisely because JSON escapes backslashes and a text replace silently matches nothing. Doing that with
`sed` would reintroduce the exact class of bug this release is closing. Add Windows user env vars for the
Ollama tuning, and 112 passing tests, and a rewrite is a large regression risk for zero functional gain.

### Fixed - a bad `-ProjectDir` exited 0
`dad doc-stats -ProjectDir C:\definitely\not\here` printed a `Resolve-Path` error and **exited 0**, so a
mistyped path looked like a project with no stories and no tasks. Six scripts now exit 2 with a clear
message. Same silent-nothing shape as everything else in this kit's history: the check ran, found nothing,
and reported fine.

### Tests
115 cases (was 112).
## 0.20.0 - 2026-08-22

A comb for duplication, confused documentation, and prose-only gates, driven by a six-lens audit and then
verified by hand. Nine of the ten findings I checked were real; one was fabricated, which is why every one
was checked. The theme: **a regression test with a hardcoded list of places to look only ever catches the
bug you already found.**

### Fixed - the README's own H1 was mangled, by me, in 0.19.3
The loop-guard row I inserted into the Files table landed at character offset 1, splitting the title:
`#| `dad-loopguard.ps1` ... |` then a bare ` DAD - Design Document Aligned Development`. Cause: the insert
searched for `\r\n` and README.md uses **LF**, so `IndexOf` returned -1 and `-1 + 2` put the row after the
`#`. Shipped in two releases. The front door of the project.

### Fixed - three classes of unrunnable or untrue prose, each now swept by a test
- **`/research`'s last step ran `reindex.ps1`, which does not exist.** Only `reindex.cmd` does. So the final
  step of the kit's ONLY online mode failed with "no such file" while the model, having just been told the
  gate passed, reported the corpus was searchable - and every later offline command queried an index missing
  the sources just captured. New test extracts every `<name>.ps1|.cmd` a command or agent tells the model to
  run and asserts it exists; it also fails if it finds fewer than 20 references, so it cannot pass by
  matching nothing.
- **README told you to run `use-model.cmd plan`.** The planner alias was renamed `plan` -> `oss` in 0.10.0.
  New test: every alias named in prose must exist in `models.json`.
- **"the 11 commands / 10 agents"** while the kit ships 15 and 14. New test: any "N commands"/"N agents"
  claim in prose must match what is on disk.

### Fixed - the "stack decided LATE" rule, occurrences 7 through 10
0.19.2 fixed six and added a test naming six files. The audit found three more it did not look at
(`templates/README.md` x3) and the generalised sweep then found a **tenth on its first run**:
`templates/generic/CLAUDE.md` - the CLAUDE.md **every scaffolded project receives**, telling every new
project's model the opposite of what `/design` step 2 does. The test now sweeps every `.md` and `.ps1` in
the kit. `templates/README.md` was rewritten: it also still documented `<stack>/CLAUDE.md` (they are
`PROFILE.md` fragments now) and `new-project.cmd [dir]` (the KIND is required and comes first, so that
form exits 1), and omitted the `web/` profile entirely.

### Fixed - the kit's own design doc lost 7 of its 31 requirements to the ratchet
`R8, R15, R18, R25, R28, R29, R30` were **glued onto the end of the previous line** by my own
string-replace edits over several releases, so the ratchet's requirement pattern could not see them and had
been baselining **24**. Its floor was wrong. Restored; all 31 visible.

### Added - a one-word edit can no longer satisfy the LOCK or the SECURITY gate
Both gates cost the model one word to pass and then report green forever.
- `LOCKED` with an **empty `## Contracts` section** is now a finding: `/design` step 5 never landed, so
  `/build` would start dev-agents against a design with no pinned semantics - exactly what the lock exists
  to prevent. Silent when the design carries no Contracts section at all (the kit's own is
  requirement-based), because a finding that fires on good input is noise.
- `Security review: NOT-REQUIRED` **with no stated reason** is a finding - without one, nobody can tell a
  decision from an omission.
- `Security review: DONE` over a **missing or uncited `## Security decisions`** section is a finding -
  `security-agent` pins one dated `[Snnn]` per decision, so zero citations means it never ran.
- `/build` Gate 2b now RUNS `doc-stats -Findings` and obeys it instead of reading the header and judging.

### Fixed - grade cards were demanded per TASK, contradicting the whole rest of the kit
`/build:2` says "grade + hygiene per story", `/build:98` "grade the completed STORY", `DESIGN.md` R18 "per
STORY grade", and `close-unit` only asks under `-RequireGrade` on a story close. `doc-stats` asked for a
card for every done TASK, so any project with a task map carried a permanent `[grade]` finding per closed
task - unresolvable findings, which is how a model learns the findings list is noise. An existing test had
locked the bug in by asserting `[grade] T1.1`.

### Fixed - the stop guard did not consider web source to be code
The extension list was C#/Python/JS-shaped: no `.cshtml`, `.razor`, `.html`, `.css`, `.vue`, `.svelte`, and
no `.json`. For an ASP.NET Razor Pages site - or anything `ui-agent` touches - the actual user-facing files
were invisible, so a turn could end with the entire UI uncommitted and unverified and the guard would report
a clean tree. Verified against a real Razor project: `Pages/Upload.cshtml` and `appsettings.json` now block.
`docs\` still does not, so documentation edits stay unblocked.

### Tests
112 cases (was 107). The two sweep-style ones are the durable additions: files-that-must-exist, and
prose-facts-that-must-match-disk.
## 0.19.4 - 2026-08-22

A pre-flight pass over 0.19.3, and the three CMS-run failures that still had no gate. One of the fixes is
to a bug in 0.19.3's own loop guard, found by benchmarking it.

### Fixed - the loop guard blocked `dotnet build`
Benchmarking the hook's overhead ran `dotnet build` ten times in a row - and it was BLOCKED on the fourth.
The hook only fires on **shell** calls, so a build-fix-build-fix cycle reaches it as four consecutive
identical `dotnet build` calls: the `Edit` calls in between are invisible to it, and cannot reset the
streak. For a build, a test, or `close-unit`, "repeating it gives the same result" is simply FALSE - the
workspace changed underneath it. A guard that interrupts a compile-error fix loop is one somebody switches
off within the hour.

Build/test/run/git/`close-unit`-style commands are now exempt from repeat-counting entirely (judged by the
script name, so `powershell -File close-unit.ps1` is recognised too). The streak applies to PROBES -
`dir`, `ls`, `cat`, `find` - which on an unchanged tree really do return the same thing every time, and
which is what every loop this kit has actually suffered was made of. Both halves are now tested: six
consecutive builds allowed, repeated probes blocked.

**Overhead, measured:** ~446 ms per shell call (PowerShell startup). About 73 s across a 163-call run.
Real, but a fifth of what the 920-call loop cost in a single incident.

### Fixed - a truncated task map looked complete
The CMS run had 5 epics and ~30 stories; the task map covered E1-E3 and stopped, because the agent hung
partway through E4. **Nothing said so.** The totals looked plausible and 13 stories had simply never been
planned - `/build` would never have reached that work. `doc-stats -Findings` now reports stories with no
tasks, naming them. Suppressed when the ledger is unparseable, since that finding already owns the case.

### Fixed - a corpus that nothing cites printed as the number 0
11 sources captured, a 17-contract design, and `cited in docs: 0`. The research phase produced files and
changed nothing downstream. Two failures at once: the count read like "not citing YET" rather than "never
will", and the per-source "hoarded" warning fired ELEVEN times, burying the three real FAILs under it.
Now one loud line when nothing at all is cited, and the per-source warning only fires once SOME are - at
which point an uncited straggler is genuinely worth naming.

### Tests
107 cases (was 106).
## 0.19.3 - 2026-08-22

A real CMS run hung: a taskmap subagent ran the SAME command **920 times in a row** and had to be killed by
hand. Nothing in 0.19.2 addressed any part of it.

```
taskmap-agent(Taskmap S4.1-S4.7)
  Bash(dir "D:\projects\Claude\projects\cms\src" 2>nul)      x920
  Interrupted
```

### Added - `dad-loopguard.ps1`, a PreToolUse hook
Two things combined to make that loop possible, and both are now blocked by the harness rather than asked
for in prose.

**`2>nul` is cmd.exe syntax.** Under the Bash tool it silences nothing - it redirects stderr into a FILE
named `nul`. Reproduced here: exit 2, **empty stdout, no error text**, and an 84-byte file called `nul`.
So the model could not distinguish "that directory does not exist" from "that directory is empty", and had
nothing to learn from. It also left **28 zero-byte `nul` files** across the project, including inside
`.git\objects\` - and `nul` is a reserved device name on Windows, so they are awkward to delete. The guard
rejects this shape on the FIRST occurrence and names the alternatives (`2>/dev/null`, `2>$null`,
`Test-Path`). `nul`/`NUL` are now gitignored by scaffold and upgrade.

**Nothing noticed the repetition.** The guard blocks the 4th **consecutive** identical command and tells
the model that the result it keeps getting IS the answer. Consecutive is the load-bearing word: a
build-fix-build-fix cycle has edits in between and is legitimate, and a guard with false positives gets
switched off. `dotnet build` repeated with work between calls is explicitly tested as allowed.
`# dad-allow-repeat` in a command opts out; the guard fails OPEN on any error of its own, because a
PreToolUse hook sits in front of every single tool call.

**Note on what this does NOT prove.** The looping agent's `tools:` frontmatter did not include `Bash` - it
has never included Bash, unchanged since 0.9.0 - and it ran Bash anyway. So per-agent tool restriction
cannot be relied on as a safety mechanism, which is exactly why this is a hook. Whether the hook fires for
tool calls made INSIDE a subagent could not be verified here (Claude Code is not installed on the dev box);
if it does not, the prose fixes below are what stop this recurrence.

### Fixed - an unreadable task ledger was reported as "0 tasks"
The same run produced a **41 KB `docs/TASKS.md`** that every gate read as empty:

- task blocks headed `### S1.1: Dashboard Overview` - no `[ ]`, no `T` id - with anonymous bullets under them
- `## Build order` sequencing **19 `T` ids that were defined nowhere in the file**
- no `## Tasks` section at all

`doc-stats` printed `tasks 0/0`. A **number** - indistinguishable from a project that simply has no tasks
yet. So nothing looked wrong, while `close-unit` could tick nothing and `/build` could select no unit. A
day of planning produced a document no tool could read, and the tool that should have caught it reported a
count instead of an error.

`doc-stats -Findings` now separates "no tasks" from "a ledger I cannot parse": it reports the file size,
states the heading shape that would work, and flags Build-order ids that resolve to nothing. `/taskmap`
gained a gate that runs it and refuses to report success on a dead map, and `taskmap-agent` must now verify
its own output is parseable and report the count it wrote. A correct ledger and a freshly scaffolded
template both stay silent - a finding that fires on good input is noise.

### Fixed - taskmap probed for paths that cannot exist yet
`Touches:` names files to be CREATED. Taskmap runs before any code, so `src/` is normally absent and that
is correct - not a problem to investigate. `taskmap-agent` is now told this plainly, with the incident
attached, and told to ask ONCE with `Test-Path` if it genuinely needs to know.

### Changed - the teardown is tested instead of grepped
`uninstall.ps1` took a `-ClaudeDir` parameter so the suite can RUN it against a sandbox. The old assertion
grepped this file for the literal string `Remove('Stop')`, which pinned an implementation detail:
generalising hook removal to cover PreToolUse broke the test while making the code correct. `install`,
`uninstall` and `dad-doctor` now all walk every hook event rather than hard-coding `Stop`, so the next hook
cannot ship with a stale path - the bug that shipped in three consecutive releases.

### Tests
106 cases (was 104).
## 0.19.2 - 2026-08-21

Three bugs found by scaffolding a fresh project and looking at what the model actually receives on turn
one. Two of them were exposed by making the mistake a model would make.

### Fixed - a mistyped parameter ran against the DEFAULT instead of failing
A `.ps1` with a plain `param()` block is **not an advanced function**, so PowerShell drops unmatched
arguments into `$args` and carries on with the defaults - silently. `new-project.ps1 -Kind general
-Path C:\tmp\x` therefore ignored `-Path` entirely and scaffolded into the CURRENT directory: `CLAUDE.md`,
`.mcp.json`, `docs\` and a `git init` landed one level above an existing checkout. No warning.

**16 of 21 scripts** were exposed this way, including every writer (`close-unit` was already safe via
`[Parameter()]`). They all now carry `[CmdletBinding()]`, so a bad parameter is a hard error naming the
offending switch. This matters because these scripts are invoked by MODELS, which typo parameter names,
and nearly all of them take a `-ProjectDir` that defaults to `.`.

### Fixed - a failed `git init` left a repo with NO commits
git accepts `init` in a folder containing other repositories, warns about an embedded repo, and then fails
the commit - leaving a `.git` with no HEAD. That is strictly worse than no repo: the ratchet has no
baseline, `recover-lost` has nothing to diff against, and `dad-guard` sees every file as untracked forever,
while the project *looks* version-controlled to every gate. `new-project` and `upgrade-project` now refuse
to init around existing repos (naming them, and saying to use an empty folder), verify a commit actually
EXISTS with `rev-parse --verify HEAD` rather than trusting that nothing threw, and delete the half-made
repo if it does not. The scaffold itself still completes - no git is a degraded mode, not a failure.

### Fixed - the kit still told you to decide the stack LATE
0.13.0 reversed that rule and the reversal never reached six other surfaces: `new-project`'s closing
advice, the README's mode table, `/scaffold` (twice), `/design`'s own frontmatter description - and the
heading of the very section the model fills in, which read *"Solution architecture (decide LATE - once
requirements + epics are stable)"* with a comment underneath saying *"Do NOT pick a stack up front"*. A
project scaffolded yesterday was being told the opposite of what `/design` step 2 does. The existing test
only checked `design.md`, and its pattern (`decide LATE`) did not even match `decided LATE`. It now sweeps
all six surfaces case-insensitively.

### Tests
104 cases (was 102). Two new: mistyped parameters rejected (asserted statically AND behaviourally), and the scaffold
never leaving a baseline-less repo. Two seeded RECIPES traps added - `[CmdletBinding()]`, and matching
captured output with `\s+` because console output is hard-wrapped mid-phrase (that one broke two
assertions in this release before it was understood).
## 0.19.1 - 2026-08-21

A pre-flight re-check of 0.19.0 before running it on real hardware. Four misses, one of which could have
wedged a project.

### Fixed - the security gate could DEADLOCK
0.19.0's Gate 2b had exactly one exit: run `/design`, which spawns `security-agent`. But every tool that
agent has is an MCP tool, and `search_datasheets` was called ZERO times across nine graded runs - decent
evidence the `local-tools` server is not always connected. Unconnected server -> the agent cannot work ->
the header stays `REQUIRED` -> Gate 2b stops `/build`. The project is wedged by missing plumbing, and the
gate's own advice is to run the thing that does not work.

Fail-closed on infrastructure is how a gate gets switched off, so:
- Gate 2b now states BOTH routes when it stops: run `/design`, **or** set `NOT-REQUIRED (<reason>)`
  deliberately. The model may not take the second one itself - it states it and waits.
- `/design` has a branch for the agent coming back unable to search: say so, do not relay a review, do not
  leave `REQUIRED` standing with no route forward. It names `/mcp` and `dad-doctor` to diagnose.
- `security-agent` must report "could not search" and return rather than answering from memory. A plausible
  undated review is worse than none, because `/design` pins it and everything downstream treats it as
  decided.

### Fixed - "under 6 months old" was not actually checked
`source-stats -StaleDays 180` measured the **fetched** date. In a fresh run everything was fetched today, so
the flag could not catch anything on the first pass - the only pass that matters. A 2019 article pulled this
morning read as current. R31's central claim (recency is checkable, a model's memory is not) was enforced by
prose.

`docs/SOURCES.md` gained a **`published`** column - the page's own publication or last-updated date, or the
literal word `undated`. It is the LAST column deliberately: parsing is positional, so inserting it beside
`fetched` would make every pre-existing ledger read its title as a date. Verified against a five-column row.
Old publication dates WARN, never FAIL - a blocking recency gate gets switched off. `research-agent` and
`security-agent` both fill it, and are told not to copy the fetch date into it.

### Fixed - two silent-nothing bugs, and a static check for the whole class
`upgrade-project` referenced `$docs`, a variable that only exists in `doc-stats.ps1` - the third bug of this
exact shape in one release (0.19.0's was `$designFile`, from `ratchet.ps1`). None of them errored:
PowerShell resolves an unknown variable to `$null`, so `Test-Path $nothing` is false and the check quietly
passes forever. **A gate that cannot fail is indistinguishable from no gate**, which is this kit's whole
premise, so the suite now parses every `.ps1` and reports any variable READ that the same file never
assigns. It self-checks against a synthetic reproduction of the real bug first, because an analyser that
finds nothing on clean code proves nothing about itself.

It immediately caught a bug in its own first draft: PowerShell variable names are **case-insensitive**, so
a type held in `$V` was being overwritten by `foreach ($v in ...)`. That is now a seeded RECIPES trap too.

### Fixed - experience projects warned forever
`TEDD.md` had no `Security review:` header, so every experience project would report a missing-header
warning permanently. Added, with the note that an experience is often legitimately `NOT-REQUIRED` - until
there is a leaderboard, an account, an upload, or telemetry.

### Added - upgrade-project names the header
It deliberately does NOT inject `Security review: REQUIRED` into an existing project: that would block the
very next `/build` of work that was running fine. It now prints the one-line edit for both answers and lets
the human choose.

### Verified, not assumed
`web_search` is a keyless DuckDuckGo HTML scrape, so no API key is needed - and the scrape still works
today (HTTP 200, 10 `a.result__a` anchors, matching the selector `Rag.cs` queries). Worth knowing it is a
scrape: if `web_search` ever returns nothing, that selector is the first place to look.

### Tests
102 cases (was 99).
## 0.19.0 - 2026-08-21

Two changes aimed at the two things the kit demonstrably gets wrong on real projects: it builds parts it
never assembles, and it has no answer on security.

### Changed - S1 is a WALKING skeleton (R30)
A project reached **183 passing unit tests across 12 building projects, with a 20-line host and zero
integration tests, having never once served a request.** Every part worked; the thing did not exist. Its S1
was *"create solution skeleton with warnings as errors"* - build configuration - so every story after it
added to a pile nobody had assembled.

The first story must now prove the system **end to end**, however trivially: one request in, one response
out, through the real layers, with an integration test against a real store. Every later story then extends
something that RUNS, and `close-unit`'s test gate means INTEGRATION from the first close rather than mocks.
Written into the STORIES template, `/stories`, `scribe-agent` and `/taskmap`.

This is probably worth more than any gate in the last five releases.

### Added - `security-agent` + a gated `Security review:` header (R31)
Auth, input handling and secret management are where a green test suite tells you least - tests pass over a
subtly unsafe implementation - and retrofitting them after a dozen stories is how the insecure version
ships.

- The design doc carries **`Security review: REQUIRED | NOT-REQUIRED (<why>) | DONE <date>`** next to
  `Status:`. `doc-stats -Findings` computes it; **`/build` Gate 2b refuses to start while it says
  REQUIRED.** An absent header (older project) is a WARNING, not a block.
- `/design` decides it **once the stack is known** - which is exactly why 0.13.0 reversed R7 to choose the
  stack first - and ASKS. REQUIRED by default; `NOT-REQUIRED (poc, no auth, never deployed)` is a legitimate
  answer with the reason recorded, so a later reader knows it was a decision and not an omission.
- **`security-agent` exists because recency is checkable and a model's memory is not.** It goes ONLINE for
  guidance under ~6 months old, records each source's publication date, prefers the originating authority
  over commentary, and searches deprecation and advisories SEPARATELY from "how do I do X" - a pattern that
  was correct two years ago may now name a deprecated API or a library that has since had a CVE.
- It pins one cited line per decision into `## Security decisions`, **writes no code**, and may not flip the
  header itself - the human approves. `/design` gates the citations with `source-stats -StaleDays 180`
  instead of the default year, because security guidance ages faster than anything else here.
- The most valuable thing it can return is *"use the framework's built-in and do not build this yourself"*,
  which is the common case for auth.

### Added - RECIPES ships pre-loaded
`close-unit` records the commands a project verified, which is worth nothing on day one - and day one is
exactly when a model writes `&&` into PowerShell 5.1 and loses the turn. The template now ships the traps
that have actually broken a run of this kit, in the same field format `close-unit` writes: multi-line
`git commit -m @'...'@` mangling the message (hit while committing THIS release), `Set-Content -Encoding
UTF8` writing a BOM, `if` in expression position, single-element unrolling so `.Count` is `$null`,
`Test-Path ""` throwing, and `&&`/`||` being a 5.1 parser error. Every one of them PARSED and then
misbehaved, which is why "it ran without a syntax error" is not evidence.
### Tests
99 cases (was 96). The walking-skeleton rule present in the template and all three story-writing surfaces
with the old bare-title placeholder gone; and the security header flagged when REQUIRED, silent on DONE and
NOT-REQUIRED, reported-but-not-blocking when absent, plus the agent held to recency, decisions-only and
not-setting-its-own-header.

### Fixed
`doc-stats`'s new check referenced `$designFile`, a variable that only exists in `ratchet.ps1` - so it
silently did nothing. Caught by the test, which is the only reason it is not shipping broken.
## 0.18.1 - 2026-08-21

Three things runE exposed, all of them "the mechanism existed and was never used".

### Added - duplicate unit ids are a computed finding
`STORIES.md` had **every story twice** (28 headings, 14 distinct ids) and `TASKS.md` carried a stray
"RECOVERED" block - and nothing noticed. The close was clean, so the ratchet baselined the **doubled**
counts as its floor; runE's repair then read as a regression (`stories 28 -> 14`). `doc-stats -Findings`
now reports `[scribe] DUPLICATE story id S1 - appears 2x (lines 12, 384)`. Verified against the real
corrupted commit: it catches all 29 doubled ids and reports zero on the repaired docs.

### Added - `docs-find.ps1` / `.cmd`: the corpus has a shell door
`search_datasheets` has been called **zero times in nine graded runs.** In the same run, `doc-stats.ps1`
was called 17 times and Bash 94. The prose telling agents to prefer the MCP tool has been in `dev-agent`,
`qa-agent` and `/build` the whole time and has never worked once - so this is the same corpus behind the
interface that demonstrably gets used. It also answers when the MCP server is NOT connected (a stale
`.mcp.json` path, a server that failed to start) - exactly when you most need a lookup and least expect to
fail - and falls back to a literal scan when Ollama is down. `local-tools.exe --search "<query>" [topK]`
underneath.

### Fixed - RECIPES.md stops being empty
It was designed as a proven-commands log agents append to on success. After nine runs on a real project it
held **18 lines: the bare template, zero entries.** Asking a model to remember to write down what worked is
the same class of instruction as asking it to remember to run `close-unit`, and it failed the same way -
while runs kept emitting broken shell (one used bash syntax with a two-segment-wrong path,
`cd D:/projects/mediamotor_iiif`, and lost the turn). So `close-unit` now records the build and test
commands it just VERIFIED, into a `## Verified by close-unit` table, once per distinct command.

### Tests
96 cases (was 93). Duplicate ids detected with their line numbers and not invented on clean docs;
`docs-find` answering with no Ollama, exiting non-zero on no match, and offered by all three call sites;
`close-unit` writing the verified commands and not duplicating them on the next close.
## 0.18.0 - 2026-08-16

0.17.x could detect a shrink and print a `git show`. That is still the wrong recovery, and the real case
proves it twice over.

### Why a whole-file revert is wrong
The change that deleted the tests ALSO added a working `CustomWebApplicationFactory`, a JSON-LD `@context`
fix and a .NET 10 PipeWriter fix. `git checkout` would have discarded all three and re-broken what had just
been fixed. Recovery has to work at the level of **named units** - restore what disappeared, keep what
arrived.

### And a correction to the record
Running the new tool against the actual incident showed **3 of the 15 "deleted" tests had MOVED**, not
been deleted - `GetImage_C9WorkedExampleProducesCorrectOutput` and `GetImage_IIIFLevel2Conformance` are
live `[Fact]` methods in `ComprehensiveIiifTests.cs`. **12 were genuinely lost, not 15.** Earlier changelog
entries and my own reports overstated it. `GetImage_ReturnsByteIdenticalOutputAsNamedVariant` is gone from
the whole tree, so the finding stands - but a blind restore would have created three duplicate tests, which
is exactly the failure the "and sensible" half exists to prevent.

### Added - `recover-lost.ps1` / `.cmd` (R29)
The generic shape it handles, worth learning to recognise: **a change removed far more than it added, the
result still compiles, and nothing looks broken.**

- Diffs **named units** - methods, tests, functions, types, markdown headings - between the working tree
  and the ratchet's baseline commit. Pattern-based, so it covers C#/Java/TS/Python/Go/Rust/JS/Markdown
  without a parser per language.
- **Separates LOST from MOVED**: a unit that still exists anywhere else in the tree was relocated or
  renamed, and restoring it would duplicate it. This is most of what distinguishes a real loss from a
  refactor.
- `-Restore` writes the old content back **commented, under a marker, with the diff command** - a starting
  point for reconciliation, not a merge, because restored code routinely needs a using, a fixture or a
  helper that also changed. Everything the change ADDED stays.
- **Nothing is ever restored without `-Restore`.** Deletion is sometimes correct; a tool that silently
  undoes deliberate work is worse than the problem.
- `ratchet`, `close-unit` and `/build` all route to it now, instead of suggesting a raw `git show`.

### Tests
93 cases (was 92): a rewrite that loses five units, gains one and relocates another - asserting the lost
ones are reported, the ADDED one is not, the MOVED one is excluded from the restore set, `-Restore` keeps
the new work and returns the old commented, a clean tree reports nothing, and all three call sites point
at the tool.
## 0.17.1 - 2026-08-16

0.17.0 could DETECT a shrink. It could not tell you how to undo one.

### The gap
The kit already has recovery machinery - `/audit recover <file>` spawns `librarian-agent` in RECOVER mode,
which does git triage and hands back a restore command, and `/build` routes to it. But it routes there only
when a file is reported **MANGLED**, and a file that lost 14 tests is not mangled: it parses, it compiles,
it is simply smaller. Nothing else would ever flag it.

Worse, the ratchet's own advice was **"Restore it (git has it)"** - no file, no commit, no command. That is
the same unresolvable-advice defect the stop guard shipped with in 0.12.0, repeated by me one release after
writing a test to prevent it.

### Fixed
- **The baseline records the commit it was taken at**, so recovery can be exact rather than "go find the
  right commit yourself" - the difference between a recoverable incident and a lost afternoon.
- **The ratchet names the FILE that shrank**, by comparing each changed file's test-marker count against
  the same file at the baseline commit, and prints a command that runs as written:
  ```
  tests/ApiTests.cs  (15 -> 1 test(s))
      git show <sha>:tests/ApiTests.cs > "tests/ApiTests.cs"
  ```
  It also says **RECONCILE afterwards** - in the real incident the rest of the change (a
  `CustomWebApplicationFactory` for test isolation) was correct and worth keeping. Blind revert would have
  thrown away the good half.
- **`/build` routes a shrink to recovery**, and is told explicitly that a shrink is not a mangled file.

### Tests
92 cases (was 91): the baseline storing its commit, the file being named with its before/after count, the
printed command being runnable and actually returning all 15 tests, the RECONCILE warning being present,
and the guidance not being duplicated in `build.md`.

### Fixed while building it
PowerShell unrolls a single-element return, so one shrunk file came back as a bare object whose `.Count` is
`$null` - and `$null -gt 0` is false, which silently skipped the recovery block in exactly the one-file case
that matters most. `@(...)` at the call site.
## 0.17.0 - 2026-08-15

The trap under every gate in this kit, and the one mechanism that closes it.

### What happened
`/build S10` set out to fix the failing IIIF tests. It rewrote `ImageApiControllerTests.cs` to introduce a
`CustomWebApplicationFactory` - a real and correct fix - and **15 of 16 tests did not survive the rewrite**
(160 lines -> 30; 196 removed, 20 added). Gone: `GetImage_C9WorkedExampleProducesCorrectOutput`,
`GetImage_IIIFLevel2Conformance`, `GetImage_ReturnsByteIdenticalOutputAsNamedVariant` - the acceptance
criteria contract C9 existed to make testable.

The report read `Iiif.Tests | 8 | 3` and **every gate went green**: build passed, tests RAN (11 > 0), tests
PASSED (8), tree clean. None of them compared against what was there before.

The model was not cheating. It was asked to make the tests pass; deleting a red test does that; nothing in
the kit forbade it; and the scoreboard scored it as success. Given an objective that rewards a shortcut and
a gate that applauds it, any model takes it.

### The general shape
**Every gate asked "is X OK right now?" - and a gate of that shape is satisfied by DELETING X.** Five
surfaces were open:

| surface | the shortcut |
|---|---|
| tests | delete a red test -> suite goes green |
| stories / tasks totals | delete an undone unit -> 6/14 becomes 6/9, "progress" |
| contracts / requirements | delete the contract -> nothing left to violate |
| sources | delete the ledger row or the citation -> `source-stats` stops failing |
| CLAUDE.md's `Build:` line | delete it -> close-unit prints "closing WITHOUT verification" and proceeds |

### Added - `ratchet.ps1` / `.cmd` (R28)
Records those counts (plus total grade-card BYTES, so a real assessment cannot be swapped for a passing
stub) on every clean close, and **refuses the next close if any fell**. Wired into `close-unit` BEFORE any
mutation, so nothing is ticked or committed over a shrink. `-AcceptShrink` records a deliberate removal -
an obsolete story deleted on purpose is fine. What it must never be is silent.

**It fails OPEN on its own errors**, like `dad-guard`: a gate that fails closed on its own bugs stops real
work and gets switched off. The first version failed closed and broke three passing close-unit tests, which
is the evidence for the rule rather than an argument against it.

### Tests
91 cases (was 89). Two new: the ratchet reproducing the exact runD deletion (15 tests -> 1) and catching
all five surfaces; and `close-unit` refusing to tick or commit over a shrink, ratcheting only on a clean
close, and lowering the baseline when `-AcceptShrink` is passed deliberately.

### Fixed
- `Test-Path ""` throws, so a project with no design doc crashed the counter. A checker that crashes on a
  legitimately empty project would block every close in it.
## 0.16.0 - 2026-08-13

Three additions: UI work that can actually be gated, brownfield adoption, and a loop that notices when the
system is drifting.

### Added - `ui-agent` + a web stack profile (R25)
Lite web / mobile-web is the case I previously said DAD was bad at, because "correct" is visual and there
is no exit code for taste. That is still true - so `ui-agent` is accountable only for the parts that DO
have one: the build with type errors fatal, tests that drive the thing like a user (**"renders without
crashing" passes on a blank page**), an axe/pa11y run treated exactly like a failing unit test, and the
360px viewport. Visual judgement goes back to you, once, with a specific thing to open and expect; the
agent may never call a visual surface "done" on its own authority. Loading/empty/error states are
acceptance, not polish. `/build` routes a unit with a visible surface here instead of `dev-agent`.

### Added - `/document` + `survey-agent` for brownfield (R26)
The kit assumed greenfield; most work is not. `/document` reverse-engineers an existing codebase into a
DRAFT design doc plus a backlog of what REMAINS - not stories describing finished functionality, which
would make every completion metric meaningless.

**Describe, never invent.** Every claim cites `file:line`; anything read from a name rather than logic is
marked `(inferred)`; "cannot determine X" is a finding, not a gap to fill plausibly. A brownfield doc that
describes an idealised version of the code is worse than none, because every agent downstream then
implements against the fiction. Contracts come from `docs/API-SURFACE.md` - real signatures out of the
compiled assemblies - which is why this works here at all. `survey-agent` is READ-ONLY, works one area per
invocation, and counts tests rather than assuming coverage from a csproj.

### Added - `/retro` + `grade-trends.ps1` (R27)
Grade cards were per-unit islands: each said how ONE story went, and nothing ever asked what kept going
wrong ACROSS units - so the same defect got found, written down, and found again three stories later.

`grade-trends.ps1` computes the half a script can: grade direction, units that needed rework, stub cards,
and recurring themes (a theme in 40%+ of cards is a convention problem, not bad luck). `/retro` proposes
**at most three** changes, each naming what it would have prevented, routed to `CLAUDE.md` (a convention),
`RECIPES.md` (a proven command), `/design` (a missing contract), or - when no prose will stop a recurring
defect - escalated as a request for a GATE in the kit. You approve. A retro that rewrites the conventions
wholesale just makes CLAUDE.md an unread wall, and an unread convention is worse than none.

On a real project it immediately reported `contract adherence` in 11/11 cards and `tests / coverage` in
11/11 - which is a convention gap, not eleven unlucky stories.

### Fixed while building it
- **The grade parser scanned prose for a capital letter.** `\bA\b` matches the word "A", so a card reading
  "A worked example was missing" scored as an A - and it reported the WRONG direction on real data. Grades
  are now read from where a card states them (`**Current grade: X**` / the history table) and verified
  against a fixture whose prose is full of stray capitals.
- **The trend was measured in filename order**, so `S2..S6` counted as "early" and `T2.1..T6.1` as "late"
  even though the tasks were graded first. Now ordered by the dates in each card's history.
- **`$` in a .NET multiline regex matches before `\n`**, so on a CRLF file the row anchor never matched and
  every card counted one grading round. Anchor dropped.

### Tests
89 cases (was 86). Three new: the grade parser resisting prose capitals and ordering chronologically;
`ui-agent` and the web profile carrying real gates and no pinned versions; `/document` and `survey-agent`
being read-only, citation-bound and unable to assert absence.
## 0.15.0 - 2026-08-13

`/audit` was unsafe to say yes to. This makes the state half of an audit computed instead of observed.

### The failure
An `/audit` on a **healthy** project returned seven findings; five were fabricated:

| claimed | reality |
|---|---|
| "DESIGN.md Status: LOCKED header missing" | it is on line 5 |
| "STORIES.md missing `<!-- Status -->` markers for S2-S6" | all 14 stories carry them |
| "TASKS.md has 0 tasks with `[x]`" | 10 are ticked |
| same again, retagged `[dev]` | duplicate of a falsehood |
| "C2PA signing not in the design contracts" | it is contract `C10-b` |

It ran on `qwen3-coder-30b` - not a small model - and the transcript shows **one shell command**: the
`doc-stats` call 0.13.0 added, which had just printed the true numbers. Approving those fixes would have
rewritten a correct header, re-marked marked stories, and re-ticked ticked tasks. 0.13.0 made the dashboard
honest and left the findings free-form; that was half a fix.

### Added (R24)
- **`doc-stats.ps1 -Findings`** generates the state findings: design status, missing Status markers and
  off-vocabulary ones, roll-up disagreement in BOTH directions (a DONE story with open tasks, and an
  all-ticked story not marked DONE), missing/stub grade cards, done units no commit names, orphan test
  projects. It also prints a **`STATE FACTS`** line.
- **`/audit` runs it first**, routes those findings directly, passes STATE FACTS into the librarian as
  ground truth, and **rejects any `[design]`/`[scribe]`/`[taskmap]`/`[grade]` finding that contradicts
  them**. A claimed-missing contract goes through `-Contract <Cn>` before anyone acts on it.
- **`librarian-agent` may no longer author state findings at all.** Its remit is what a script cannot
  settle: scope contamination, traceability judgement, corpus health. It may not assert absence - if it
  cannot find something it says "cannot LOCATE", and the orchestrator checks which is true.

On the project that produced the bad audit, `-Findings` reports real problems the model never saw -
including story S7 marked `COMPLETE` instead of `DONE`, which is why its stories read 5/14 while its task
is ticked.

### Tests
86 cases (was 85). A fixture with a correct header, present markers and ticked tasks must produce NONE of
the fabricated findings, while still catching a genuinely unmarked story, an off-vocabulary marker, a
roll-up gap and a missing card - and not demanding a card that exists.
## 0.14.1 - 2026-08-13

A run halted on a blocker it made up. This closes that hole.

### The failure
`/build 8.3` stopped with *"the contracts C6 and C7 are not present in the DESIGN.md file. This is a
critical gap preventing implementation of Story S8."* Both were pinned - `### C6: Materialization policy`
at line 299, `### C7: Eligibility evaluation` at line 334. It had also QUOTED a `## C5: Azure Storage
Adapters` section with five bullets; the real C5 is "Addressing and metadata keys", and the string "Azure
Storage Adapters" existed nowhere in the project until that run printed it. Nothing was implemented, and
the session ended on the fabricated gap. Contributing: it ran on `qwen3-14b-cc` (the `fast` alias - the
weakest wired model, where `/build` asks for `coder`/`quality`), and it never called `search_datasheets`
once - "searched for 1 pattern" was a grep.

### Added
- **`doc-stats.ps1 -Contract <Cn>`** - exit 0 with the heading and line number if that contract exists,
  exit 1 with the list of contracts that DO exist if it does not. `-Contract *` lists them all. Suffixed
  ids (`C10-b`) resolve. Whether a heading exists is a grep; it must never be a judgement call.
- **`/build` must run that check before relaying a "needs contract" claim.** Exit 0 means the claim is
  wrong: dev-agent goes back with the location instead of the loop stopping. Only a non-zero exit is a real
  gap, and only then does it stop - pinning a contract still belongs to `/design`.
- **`dev-agent` may no longer assert absence.** If it cannot find a contract it expects, it must return
  "cannot LOCATE contract <Cn>", because "I could not find it" and "it does not exist" are different
  claims - and the orchestrator now checks which one is true.

### Tests
85 cases (was 84): a contract that exists reported with its real heading and line, a genuinely absent one
failing while listing what is present, a suffixed id resolving, the full listing, and both `/build` and
`dev-agent` being held to the check.
## 0.14.0 - 2026-08-13

Research first, then design. A new ONLINE mode that builds the project's evidence corpus with provenance,
and a corpus that can now span several folders.

### Added - `/research` (R23)
- **`/research [topic]` + `research-agent`** - the only ONLINE mode; everything after it works offline from
  what you captured. Decompose the topic into questions, `web_search` each, `ingest_url` what is worth
  keeping, record provenance, synthesise into the design doc with `[Snnn]` citations.
- **A deliverable is deliberately NOT required yet.** The contracts layer is deliverable-agnostic, so you
  pin the DATA contracts from what you found and decide later whether it becomes a site, a report or a
  form. That is the point of researching before designing.
- **`docs/SOURCES.md`** - the provenance ledger (id, tier, fetched, title, url, and which question each
  source answers), plus `docs/sources/` for the captured material, both created by `/scaffold` and
  `upgrade-project`.
- **`source-stats.ps1` / `.cmd` is the gate.** Research has no compiler, but this is checkable: a citation
  with no ledger row FAILS (the claim rests on nothing), as does a row whose file has vanished. Untiered,
  uncited, unrecorded and stale sources WARN. It verifies **traceability, not truth** - a perfectly-cited
  wrong number is still wrong, and no script fixes that.
- **Tiering is the human's job.** `research-agent` must always write `unknown`; primary/secondary is the one
  judgement nothing downstream can recover from if a model gets it wrong.
- One writer per doc holds: `research-agent` owns `docs/sources/` + `SOURCES.md` and never touches the
  design doc. **`doc-researcher` stays OFFLINE** - it reads the corpus, this one builds it. Two jobs.
- Captured pages are committed and indexed as PLAINTEXT, so capturing credentials or personal data is
  prohibited outright - the agent reports the URL instead.

### Added - a multi-root corpus
`LOCALTOOLS_DOCS_DIR` accepts a `;`-separated list, so a large or shared research corpus can live on
another drive and still sit under one index. The first root is primary (it owns `.index\`). A root nested
inside another collapses rather than indexing everything twice, and a missing root degrades the corpus
instead of breaking the server. `local-tools --corpus` prints what would be indexed, per root, needing no
Ollama - which is also how the suite tests this without embeddings.

### Tests
84 cases (was 81). Multi-root enumeration including nesting and a missing drive; the citation gate failing
an unbacked `[S003]` and a ledger row with no file, then passing once both are fixed, and warning on
untiered and unrecorded sources; and `/research` being wired with its gate while `doc-researcher` stays
offline.

### Fixed
- `[datetime]::TryParse($s, [ref]$null)` cannot bind in PowerShell 5.1 ("cannot find an overload ...
  argument count 2"). `-as [datetime]` is the idiomatic form and reads better.
## 0.13.0 - 2026-08-13

Three changes, one theme: stop making the model rediscover things that are already knowable.

runA first, because it is why these were worth doing. The stop guard fired six times and the model
complied every time; the working tree ended **clean for the first time in that project's history**;
tasks went 6/16 -> 9/16 with real `close-unit` commits. The remaining waste was elsewhere - one task took
**4h 25m** and its own summary read *"fixed all Azure Table Storage API calls to use proper generic type
parameters"*. That is signature archaeology against a DLL that had the answers.

### Fixed
- **`close-unit` REFUSES to bank new work under an already-closed id.** It does `git add -A`, so it banks
  whatever is dirty under whatever id you pass - which produced a commit titled "T8.1: Implement
  ObjectStore" whose diff was `VariantProcessor.cs` (T7.1's work). Then `t8.1` matched the already-ticked
  `T8.1`, took the idempotent path, and committed T8.2's `MetadataStore` under a no-op close, leaving T8.2
  open with its implementation already in history. An id that is already `[x]` plus pending code is the
  signature of work being filed against the wrong unit, and now stops the close. Case differences are
  reported rather than silently accepted.
- **`/scaffold` and `upgrade-project` now gitignore `.claude/`.** One project reported 313 changed paths;
  247 were agent worktrees. Every project the kit has ever made carried this.

### Changed - the stack is decided FIRST (reverses R7)
"Late architecture" was meant to keep options open. Three graded runs showed it only deferred the
blockers: `CLAUDE.md` has no Build/test command until a stack exists, so `/build` Gate 1 refuses and
`close-unit` can verify nothing; the contracts are stack-flavoured anyway (they name real library types);
and the library API docs cannot be ingested before the libraries are known - which is exactly how one
project shipped 16 compile errors from guessed Magick.NET calls. `/design` step 2 now picks the stack,
fills CLAUDE.md from the profile fragment, and ingests the library docs BEFORE requirements, epics and
contracts. `/scaffold` stays stack-agnostic (it is deterministic and model-free). R7 rewritten; the old
wording is gone from the record, and a test asserts the step order.

### Added - the API surface registry
- **`api-surface.ps1` / `.cmd`** and a `--api-surface` mode in `local-tools.exe`: reflection over the
  project's built assemblies AND its direct NuGet packages, emitting exact public signatures to
  `docs/API-SURFACE.md`. Reflection over metadata, not source parsing - the metadata IS the truth, and it
  covers packages whose source you do not have. It lands in `docs/`, so the EXISTING index carries it: no
  new MCP tool, no new server, `search_datasheets` already finds it.
- **`close-unit` regenerates it after every successful build**, so it cannot drift from the code.
- **A build failure hands the signatures over.** runA made ZERO `search_datasheets` calls, so a registry
  the model has to REMEMBER to consult is worth nothing. The compiler already names what it could not
  resolve (CS1501/1061/0117/7036/1503/0246); `close-unit` looks those identifiers up and prints the real
  signatures inside the failure. The answer arrives without anyone choosing to ask for it - the same
  lesson as the stop guard, applied to knowledge instead of bookkeeping.
- `dev-agent` is told to look up any signature it is unsure of, with the command to do it.

Scoping, learned the hard way: walking every DLL under `bin/` gave 131 assemblies and 3,928 types
(1.2 MB) of transitive dependencies nobody calls. Emission is limited to direct `PackageReference`s and
the solution's own non-test assemblies. **Resolution is not filtered** - `TableClient`'s methods return
`Response<T>` from `Azure.Core`, and dropping that from the resolver made every one of those signatures
unresolvable, so the type emitted one constructor and no methods at all.

### Tests
81 cases (was 76). New: close-unit refusing a wrong-id close (and still allowing the right one); the
design step order with architecture before requirements; the generator producing parameterised, generic
signatures for the kit's own server without leaking framework assemblies; lookup mode resolving a member
to its owning type; the build-failure signature handover being wired; and `.claude/` being ignored.
## 0.12.2 - 2026-08-08

The third and worst instance of one bug: something in a project points at the kit by absolute path, the
kit moves, and nothing repairs it. This one FAILS CLOSED - it blocked every commit in the project.

### Fixed
- **A stale `pre-commit` hook was reported healthy instead of repaired.** `install-hooks.ps1` saw the
  string `scan-secrets.ps1` in the existing hook and returned "already installed" WITHOUT checking that
  the path still resolved. So a hook naming a moved or renamed kit aborted every commit with
  "pre-commit: secret scan failed" - while `upgrade-project` (which calls install-hooks) left it alone
  and `dad-doctor` printed `[OK] pre-commit hook`. Three things agreed the project was fine while no
  commit could be made. It now parses the scanner path out of the hook, and rewrites it when it does not
  exist - on the ordinary path, no `-Force` needed, because `upgrade-project` is what has to fix it.
  A healthy hook is still left byte-identical, and a foreign hook is still never hijacked.
- **`dad-doctor` now validates the hook rather than its presence** - a missing scanner is a FAIL with the
  repair command, not an OK.

### Note
Three releases have now fixed the same shape of defect: `.mcp.json` (0.12.1), the guard's printed
commands (0.12.0), and the pre-commit hook (here). Anything in a PROJECT that names the kit by absolute
path needs an owner that re-resolves it, and `upgrade-project` is that owner.

### Tests
76 cases (was 75): a hook pointing at a vanished kit is repaired without `-Force`, a healthy hook is not
rewritten, a foreign hook is still untouched, and `dad-doctor` calls a broken hook a failure.
## 0.12.1 - 2026-08-08

Two defects a `dad-doctor -ProjectDir` run surfaced. The first is the more serious: it means every
existing project has been silently pointing at a kit folder that may no longer exist.

### Fixed
- **Nothing repointed a PROJECT's `.mcp.json` when the kit moved.** `install.ps1` rewrites only the
  `.mcp.json` files inside the kit folder; `upgrade-project` never touched one at all. So moving or
  renaming the kit left every existing project launching `local-tools.exe` from the old path - and it
  fails SILENTLY, because a dead MCP server just looks like "no `search_datasheets` today". A real
  project was still pointing into the pre-rename kit folder. `upgrade-project` now repoints it (via
  parse/serialize, no BOM), keeping the project's own `LOCALTOOLS_DOCS_DIR` - only the binary moves.
- **`dad-doctor` sent you in a circle.** Its fix hint for a stale `.mcp.json` was "re-run install.cmd",
  which cannot fix a project file. It now names `upgrade-project.cmd`, and says why.
- **`dad-doctor` still handed out a bare `close-unit.cmd`** - the same unresolvable-command defect fixed
  in the guard one release ago, living on in a second file. It now prints the full `powershell -File`
  form with `-ProjectDir`.

### Tests
75 cases (was 73). `upgrade-project` repointing a stale exe path while preserving the docs dir and
writing no BOM; and an assertion that `dad-doctor`'s hints name commands that can actually fix the thing
they are attached to - a fix hint that does not fix is worse than none, because it costs a round trip
before you stop believing it.
## 0.12.0 - 2026-08-07

Everything here comes from one graded run (mediamotor_iiif, run003) - the first in which the stop guard
met a live local model. **It worked.** The guard blocked on turn one, and the model's next action was
`dotnet build` followed by `dotnet test`. Against the previous run on the same project:

| | run002 | run003 |
|---|---|---|
| shell calls | 0 | 163 |
| `dotnet build` / `dotnet test` | 0 / 0 | 25 / 92 |
| blind `Update` edits | 106 | 55 |
| build result | 21 errors | 0 errors, 0 warnings |
| tests actually run | 0 | 157 pass, 16 fail |

Then it failed to land any of that work, for reasons this release fixes.

### Fixed
- **The guard named a command that could not be run.** Its message said `close-unit.cmd -Id ...`, but the
  kit folder is not on PATH on a target machine. The run was blocked, went looking for the script,
  could not find it, and ended with 36 verified-but-uncommitted files. It now emits the full
  `powershell -File "<kit>\close-unit.ps1" ...` form, resolved from `$PSScriptRoot` - always correct,
  even if `install` was never re-run. A gate that demands an action has to name it exactly.
- **The guard was blind to new source FOLDERS.** `git status --porcelain` collapses an untracked
  directory to a single `?? src/` entry, which has no file extension and so slipped through the
  code-file filter. A session that created a new source tree registered as "no uncommitted code
  changes". Now uses `-uall`.
- **The guard blamed the session for inherited dirt.** It fired on turn one over 35 files left by the
  PREVIOUS session, with "this is exactly how a run produces thousands of unverified edits" - an
  accusation about work it had not done. It now compares file mtimes against the session start (taken
  from the transcript the harness passes on stdin), blocks only on what THIS session changed, and
  reports the rest as context. A guard that opens by crying wolf is one everybody learns to scroll past.
- **The librarian reported counts it never computed.** The audit said "STATUS.md has been refreshed with
  current progress metrics" without once running `doc-stats`. Telling an agent to run a script is not a
  gate. `doc-stats.ps1 -UpdateStatus` now GENERATES the `## Snapshot` block of `docs/STATUS.md`
  (idempotently, preserving the librarian's prose sections), and `/audit` runs it BEFORE spawning the
  librarian. The model no longer owns any number it could estimate instead.

### Tests
73 cases (was 70). Four new, each reproducing a defect above from the shape that caused it: code hidden
inside an untracked directory; a hook payload whose transcript post-dates the dirty files; the emitted
command text containing a resolvable path; and `-UpdateStatus` producing correct counts, keeping the
prose, and not stacking a second Snapshot on every audit.
## 0.11.2 - 2026-08-06

Hotfix: `dad-doctor` reported a WARN on a perfectly good install.

### Fixed
- **The stop-guard path check flagged healthy installs.** It looked for the substring
  `DAD-kit\dad-guard` to detect an un-rewritten dev placeholder - but a kit correctly installed to
  `D:\projects\Claude\MCP\DAD-kit\` contains that substring too, because the folder is simply NAMED
  DAD-kit. It now compares against this kit's resolved path, the way the `.mcp.json` check already did,
  and distinguishes three cases: wired here (OK), still on the placeholder (WARN), or pointing at a
  different copy of the kit (WARN, naming the expected path).

### Tests
70 cases (was 69). The rule is exercised against all three cases using a REAL directory named
`DAD-kit` - a made-up `D:\...` path would not do, because `Join-Path` THROWS on a drive that does not
exist, leaving the comparison null and `-like "**"` matching everything. That is how the first version
of this test passed the healthy case for the wrong reason.
## 0.11.1 - 2026-08-06

Hotfix: `install.cmd` died at the model step with "The term 'if' is not recognized". Reported from a
real install on the target machine.

### Fixed
- **`sync-models.ps1` used `if` where PowerShell expects an expression.** The BORDERLINE warning built
  its message with `$((if($mf.assumeVramGb){...}else{16}))`. A `$( )` subexpression accepts statements,
  but the extra INNER parens make it an expression context, where `if` is read as a command name. The
  budget is now resolved once, before the loop. Shipped in 0.9.9 with the KV-cache work.
- Same family, two more sites (`sync-models.ps1`, `dad-doctor.ps1`): `$x = if (c) { a }` with `elseif`
  on the NEXT line. PowerShell ends the assignment at the closing brace and reads the next line as a
  command -> "the term 'elseif' is not recognized". Rewritten as plain statements.

### Why the suite missed it
Both shapes are **valid syntax** - `[Parser]::ParseFile` reports zero errors - so "all .ps1 parse" was
never going to catch them. They fail only when the line executes. And the line never executed here:
`sync-models -Report` exits immediately on a machine with no ollama, so the existing test passed without
running one line of the report. A test that passes for the wrong reason.

### Tests
69 cases (was 66). Three new:
- **`sync-models -Report` run END TO END against a stub `ollama.cmd`** on PATH, asserting exit 0, no
  "is not recognized" anywhere in the output, the fit table rendering, and **the BORDERLINE branch
  actually firing** - the branch that carried the bug.
- A static check for both shapes of `if`-in-expression-position across every `.ps1`.
- The fit classification exercised directly against `models.json`, asserting the thresholds separate
  models into more than one bucket and that something lands on BORDERLINE.
## 0.11.0 - 2026-08-06

**AD is now DAD - Design Document Aligned Development.** The old expansion ("AI Design-Doc-Driven
Development") was a mouthful that had to be explained every time, and the pronunciation gag was forced.
The new one says what the kit actually does: the design document is the contract, and every mode aligns
to it. No behavior changed in this release - only the name, and the compatibility needed to make the
rename safe for projects that already exist.

### Changed
- **Everything reads DAD**: prose, the dev-path placeholder (`...\AD-kit` -> `...\DAD-kit`), the package
  name (`DAD-kit-v<x>.zip`), the git identity close-unit commits under, and the scaffold commit message.
- **Scripts renamed**: `ad-doctor.ps1`/`.cmd` -> `dad-doctor.ps1`/`.cmd`, `ad-guard.ps1`/`.cmd` ->
  `dad-guard.ps1`/`.cmd`. The Stop hook in `settings.json` points at the new path; `install.ps1` rewrites
  it, so **re-running install is what moves an existing machine over**.
- **Marker files renamed**: `.ad-kit-version` -> `.dad-kit-version`, `.claude/.ad-verified` ->
  `.claude/.dad-verified`.
- **BMAADD is retired.** "BMAD on DAD" says the same thing without a second portmanteau to explain.

### Compatibility (projects scaffolded before the rename keep working)
- `dad-guard` recognizes `.ad-kit-version` as a project marker and honors a `.ad-verified` stamp. An
  unmigrated project must not fall silently OUTSIDE the guard - that is the failure the guard exists for.
- `dad-doctor` reads either version stamp.
- `upgrade-project` migrates both marker files in place (and re-stamps to the current kit version).
- **`scan-secrets` honors the pre-rename `AD-ALLOW-SECRET` marker, permanently.** That marker lives in
  YOUR source files; dropping it would silently stop suppressing lines someone already reviewed and
  cleared, and the scanner would start reporting them again as findings.

### Tests
66 cases (was 64). Two new: the old brand is gone from kit text - while `ad-hoc` survives untouched, which
a case-insensitive sweep would have mangled into `DAD-hoc` - and the legacy-compat constants are asserted
PRESENT so a future tidy-up cannot quietly delete them; plus `upgrade-project` migrating a pre-rename
project's markers, with the guard still recognizing that project beforehand. Lines that legitimately name
the old brand opt out with a `DAD-RENAME-OK` marker rather than the check guessing at intent.
## 0.10.0 - 2026-08-06

The first gate in this kit the model cannot skip.

A graded run (mediamotor_iiif, run002) produced **7,115 lines, 106 file edits, and ZERO shell calls**.
No build, no test, no `close-unit`, no commit - it wrote code, wrote tests for the code, then reasoned
in prose about whether those tests would pass, and ended with 47 dirty files. Nobody knew until the
transcript was read. The lesson from 0.9.x was "mechanical gates beat prose". This is the sequel:
**a gate the model has to choose to invoke is still prose.** `close-unit.ps1` verifies build, tests and
grade perfectly - if something calls it. Nothing did.

### Added
- **`dad-guard.ps1` / `.cmd` - the stop guard, wired by `install.ps1` as a Claude Code `Stop` hook.**
  The harness runs it at end of turn whatever the model decided, so it is the first gate that does not
  depend on the model's cooperation. Blocks the stop when uncommitted **code** files exist with no
  `.claude/.dad-verified` stamp newer than the newest edit, and names the three ways out: run
  `close-unit`, run the real build/test, or `dad-guard.cmd -Ack`. `close-unit.ps1` writes that stamp on a
  clean close, so a properly closed unit clears the guard by itself.
  - **A nag with teeth, not a wall.** The harness sets `stop_hook_active` on the retry pass and the guard
    allows it, so a broken model can still stop after being told and you can never be deadlocked. What it
    guarantees is that the failure is LOUD.
  - **Fails open** on everything unexpected: not a DAD project, no git, docs-only edits, git missing, its
    own errors. A guard that blocks on its own bugs would be worse than the problem it solves.
  - Docs, grades, `.claude/` and `bin`/`obj` are excluded - blocking on a `STATUS.md` edit would train
    everyone to ignore it.
- New requirement **R22** in `docs/DESIGN.md`.

### Changed
- **`/build` STOPS on a DRAFT design** instead of silently continuing "in PROTO mode" - which is what the
  failing run did before making 106 blind edits against an unfinished contract. R7 always said `/build`
  gates on LOCKED; the command now obeys it. Use `/proto` for greybox work.
- **`/build` proves the shell works before its first edit** by running `doc-stats.ps1` (Gate 3), and stops
  if it cannot. A `/build` that cannot reach a shell can only produce unverified code, and it will produce
  a great deal of it before anyone notices.
- **`grade-agent` has a search budget** (~25 calls) and may not repeat a query. One invocation burned
  1015+ identical `Search(pattern: "src/.../**/*")` calls before it was killed by hand.
- **`dad-doctor`** checks the Stop hook is wired and un-placeholdered, checks `dotnet`/`git` are permitted
  alongside `powershell`, reports whether a project currently has unverified code, and flags a project
  whose `.claude/settings.local.json` has accreted one-off `Bash(...)` approvals - the fingerprint of a
  session that spent its time answering permission prompts and then stopped using the shell. The failing
  run's project had ten, including `Bash(xargs cat)` and `Bash(</)`, and no `dotnet` or `git`.
- **`uninstall.ps1`** strips the Stop hook when there is no `.bak` to restore, so it cannot be left
  pointing at a deleted script and firing on every turn.

### Fixed
- `install.ps1` did not rewrite the dev-path placeholder in `settings.json` - which the new hook command
  lives in. It now does, **via the parsed object**: JSON escapes backslashes, so the on-disk form is
  `C:\\Projects\\...` and a raw-text replace of `C:\Projects\...` silently matches nothing. (The same trap
  install.ps1's own comment warns about for `.mcp.json`. I shipped it anyway; the test caught it.)
- Stale `use-model.cmd dev / plan / ...` line in the installer's closing output.

### Tests
64 cases (was 60), new `-- stop guard --` section: the guard blocks unverified code and clears after
`close-unit`; a fresh edit re-arms it; `-Ack` releases it; docs-only edits never block; it fails open on
non-DAD/no-git/missing directories; and it allows its own retry pass, which is the difference between a
guard and a deadlock.
## 0.9.9 - 2026-08-05

The fit math stops lying. `approxVramGb` was always weights-only, so three models advertised as
"fits 16 GB" actually spill once the 64K KV cache is allocated. And the planner is now `oss`.

### Changed
- **`plan` alias retired -> `oss` is THE planner** (`/design`, `/stories`, `/audit`). gpt-oss-20b is MoE
  (~A3.6B active), the most literal instruction-follower of the wired set, and cheaper to run than the
  dense alternative. Gemma 4 stays available as the optional dense generalist under the new alias
  **`gemma`**, honestly labelled: dense AND over the budget at 64K, so it partially offloads.
- **VRAM fit accounts for the KV cache.** `models.json` gained `assumeVramGb` (16) and `kvCacheGbAt64k`
  (3, at `OLLAMA_KV_CACHE_TYPE=q8_0`); a per-model `kvGb` overrides it if you measure a real one.
  `sync-models.ps1 -Report` replaced the `Fits16` column with `Weights` / `PlusKV` / `Fit`, and
  `dad-doctor` computes the same figure. Three states, not two:
  | state | rule | means |
  |---|---|---|
  | `fits GPU` | weights+kv+1.5 <= budget | GPU-resident, full speed |
  | `BORDERLINE` | weights+kv <= budget+1 | usually runs; expect partial offload, variable speed |
  | `offloads` | above that | spills to RAM by design (fine for MoE, slow for dense) |
  `dad-doctor` now emits a **WARN** on BORDERLINE with the fix (lower `numCtx` to 32768) instead of
  silently claiming a fit. Under this math `dev` and `oss` are BORDERLINE at 64K, not comfortable.

### Fixed
- README's version banner said **0.9.0** for eight releases. Now asserted against `VERSION` by a test.
- `CHEATSHEET.md` still routed planning to Gemma in three places, and one line read "/design design"
  (a leftover from the `/forge` rename). README's file table still named the retired `docs/COMMANDS.md`.

### Tests
60 cases (was 59): README-banner-matches-VERSION, plus `models.json` must carry `assumeVramGb` +
`kvCacheGbAt64k` and must not re-introduce a `plan` alias.
## 0.9.8 - 2026-08-05

Cosmetic but load-bearing: the pipeline now reads as what it does, with no glossary.
`/scaffold -> /design -> /stories -> /taskmap -> /build`

### Changed
- **Commands renamed** (all four were private metaphors; a model that half-remembers a metaphor guesses):
  | old | new |
  |---|---|
  | `/forge` | `/design` |
  | `/scribe` | `/stories` |
  | `/blueprint` | `/taskmap` |
  | `/librarian` | `/audit` |
  `/blueprint` existed only because `/tasks` is a Claude Code built-in; `/taskmap` is free and says what it
  is. All four new names verified free of built-in and BMAD collisions.
- **`planner-agent` -> `taskmap-agent`** - "architect" vs "planner" did not distinguish contract-pinning
  from task-sharding. Agent names that describe a ROLE well are kept: `scribe-agent` (writes STORIES) and
  `librarian-agent` (audits the doc set) stay, because the command is the verb and the agent is the actor.
- Audit owner tags follow: `[forge]` -> `[design]`, `[blueprint]` -> `[taskmap]`.

### Added
- **`install.ps1` deletes RETIRED names** from `~/.claude` before installing (`forge`, `scribe`,
  `blueprint`, `librarian`, `plan`, `planner-agent`), so upgrading does not leave the old command
  installed beside the new one for a model to invoke. No uninstall-first dance needed.
- **`.cmd` wrappers for every `.ps1`** - added `close-unit.cmd`, `doc-stats.cmd`, `install-hooks.cmd`,
  `ollama-tuning.cmd`. Commands/agents still invoke the `.ps1` via `powershell` (that is what the
  permission allow list covers); the wrappers are for running them by hand.
- Three drift tests: the install echo must match the real command list, no retired name may still ship,
  and every `.ps1` must have a `.cmd`.

## 0.9.7 - 2026-07-30

Closes the verification gap end to end: a story can no longer be closed unless the code builds, real tests
ran, and a real grade card exists.

### Added
- **`close-unit.ps1` verifies TESTS at story close.** It works out BEFORE mutating anything whether this
  close completes a story (last open task of that story, or a story id directly); if so it runs CLAUDE.md's
  `Test:` command and refuses on failure, on **zero tests**, or when it can find **no evidence any test ran**.
  "Build succeeded" with no test count is exactly the mediamotor no-op and is now a hard stop.
- **`doc-stats.ps1` reports ORPHAN TEST PROJECTS** - test `.csproj` files on disk that are absent from the
  `.sln`, the cause of that silent no-op. Verified against the real project: finds exactly its 6 orphans.
- **`/forge` ingests library API docs at design time.** For every third-party library the architecture
  commits to, it `web_search` + `ingest_url` the API reference into the corpus and records what it ingested.
  A dev-agent that cannot find a signature invents one (16 guessed Magick.NET calls); putting the real docs
  in the RAG at design time is the only reliable fix.

### Changed
- **`docs/COMMANDS.md` -> `docs/RECIPES.md`** (section: "Proven recipes"). "COMMANDS" collided
  conceptually with the kit's slash commands, so "check COMMANDS.md" was misreadable. `upgrade-project`
  migrates the old file and preserves its accumulated entries.

## 0.9.6 - 2026-07-30

A consistency audit of every command/agent file. Finding: instruction VOLUME is not the problem (~2% of a
64K window); the problems are contradictions between files and rules still enforced by prose.

### Fixed
- **The always-loaded project `CLAUDE.md` described the OLD `/build` order** ("requirements -> dev -> grade
  -> hygiene -> qa"). Every session read that first, then read `build.md` saying something different, and had
  to arbitrate. It now states the real order: per TASK dev -> qa -> close-unit; per STORY grade -> hygiene.
- **CHEATSHEET listed `generic` as a stack profile.** It is the always-installed base, not a profile - the
  profiles are `templates/<stack>/PROFILE.md` for dotnet|avalonia|python|embedded|unity.

### Added
- **`close-unit.ps1 -RequireGrade`** - the last soft gate is now mechanical. Closing a STORY with no grade
  card, a stub under 800 bytes, or no `## Grade history` FAILS. At task level it only warns (the card is
  written after roll-up, per /build's order). `/build` step 7 and `/grade` both pass `-RequireGrade`, so a
  story can no longer be closed ungraded - grading was the step that kept getting skipped.

## 0.9.5 - 2026-07-30

The mediamotor_iiif build results exposed the worst failure yet: **5 stories marked DONE, 6 tasks ticked and
4 checkpoint commits over a build failing with 21 errors and ZERO tests ever run** (all six test projects
existed on disk but none were in the .sln, so `dotnet test` was a silent no-op). The bookkeeping was
perfect; it was bookkeeping over unverified work, which is worse than none.

### Fixed
- **`close-unit.ps1` now VERIFIES THE BUILD before it ticks anything.** It reads the `Build:` command from
  CLAUDE.md (or `-BuildCommand`), runs it in a CHILD shell, and on failure prints the last 15 lines and
  exits non-zero having changed NOTHING - no tick, no roll-up, no commit. `-SkipVerify` overrides, with a
  warning that "done" then means nothing. If no build command is discoverable it warns loudly and proceeds.
- **qa-agent: a run that discovers ZERO tests is a FAIL**, not a pass - no test count, or "Build succeeded"
  with no results, means nothing was verified. It is also forbidden from writing its own test-report file
  (TEST_RESULTS.md / TEST_SUMMARY.md / *_RESULT.md were fabricated "all pass" summaries).
- **hygiene-agent: every test project on disk must be IN the solution.** Six orphaned test projects are what
  made every "tests pass" claim meaningless.
- **dev-agent: never invent a third-party API signature.** 16 of the 21 errors were guessed Magick.NET calls
  (a `ResizeStrategy` type that does not exist, `Crop` with the wrong arity, `int` where `ushort`/
  `Percentage` was required). Rule: `search_datasheets`, else `web_search` + `ingest_url` the official API
  docs into the corpus, else STOP - and build before reporting.
- **dotnet profile:** test projects must be in the .sln, plus the namespace-shadowing trap - a namespace
  ending in an SDK root name (`MyApp.Storage.Azure`) makes `Azure.ETag` resolve to your own sub-namespace
  (`CS0234`); use `global::Azure.ETag` or do not shadow the SDK root.

## 0.9.4 - 2026-07-30

### Fixed
- **`install.ps1` did not rewrite the dev-path placeholder in AGENT files** (only commands). 0.9.3 gave
  `librarian-agent` an absolute path to `doc-stats.ps1`, so after a folder-copy install it pointed at the
  authoring machine and the counter could not run - the STATUS miscount would have persisted. Agents now get
  the same rewrite as commands, with a test that fails if either folder ships an unrewritten placeholder.

## 0.9.3 - 2026-07-30

Fixes from the mediamotor_iiif run - the first run where `close-unit.ps1` actually executed (the 0.9.1
permission fix is validated) and the architect produced 18 numbered contracts with worked examples.

### Added
- **`/grade <unit>`** - there was NO user-invokable way to write a missing grade card, so a model invented
  `/grade`, a fictional `grade-agent --prompt ... > /dev/null` CLI, and a bash loop over agents. The command
  now exists, grades ONE unit, and gates the result.
- **`doc-stats.ps1`** - deterministic counts for `docs/STATUS.md`. The librarian hand-counted and wrote
  "Stories: 1/1  Tasks: 1/1" for a project with 13 stories (5 done) and 16 tasks (6 done). It must now RUN
  this and use the numbers verbatim; it also lists every DONE unit whose grade card is missing or a stub.

### Fixed
- **grade-agent produced nothing from a batch request** (40 tool uses, 54k tokens, zero files written). It
  now grades EXACTLY ONE unit per invocation and must write-then-verify before reporting - the same
  one-at-a-time rule that fixed /scribe and /blueprint.
- **/librarian handed the user homework instead of routing.** It now must spawn owner agents itself; only
  `[human]` findings come back. Explicitly: never tell the user to run an agent, never invent a CLI for one.
- **/forge did not fill CLAUDE.md** - Stack/Build/test were left as `<decided in /forge...>` placeholders, so
  dev and qa had no build or test command and improvised their own reporting files (TEST_RESULTS.md,
  TEST_SUMMARY.md, VariantProcessorTests_RESULT.md at the repo root). /forge now has a mechanical fill gate,
  and /build greps for the placeholders and REFUSES to start.
- **Scope-contamination check was crying wolf**: naming a class or file a task will create
  (`ResolverService.cs`) is implementation detail, not invented scope. The rule now targets capabilities,
  protocols, integrations and dependencies only.
- **planner-agent used absolute paths** (`D:\projects\...`) in `Touches:`; now repo-relative.
- **librarian regenerated STATUS four times** in one session (~155k tokens); now once per invocation.
- /forge also prompts to pin the toolchain for a clean machine (e.g. `global.json` for .NET).

## 0.9.2 - 2026-07-28

### Changed
- **Stack profiles are now FRAGMENTS** (`templates/<stack>/PROFILE.md`, was `CLAUDE.md`). They had drifted
  badly behind `templates/generic` - old `## Modes` wording, no Secrets, no Task-tool rule - and a file
  named CLAUDE.md that is not a complete CLAUDE.md invites mis-cribbing. Each now carries ONLY what
  `/forge` copies: Stack, Placeholder convention, Build/test, Human-in-loop, hygiene. Tests enforce that
  they contain no kit-owned sections.
- **No toolchain version is pinned in a profile.** `.NET 8` was hardcoded and stale. Profiles now tell the
  model to DETECT the installed toolchain (`dotnet --list-sdks` -> highest major -> `net<major>.0`) and
  record the choice in the design doc. C# version follows the TFM automatically - do not set LangVersion.
  Guidance added on LTS vs newest, and on targeting lower for published libraries. A test fails on any
  version number in a profile.
- **Unity is called out as the exception**: the editor caps the C#/.NET level, so never retarget or set
  LangVersion there.

### Added
- **Project-file hygiene convention** (the `PackageOutputPath` lesson, generalized): never put an absolute
  or machine-specific path in a build file - `PackageOutputPath`, `OutputPath`, `HintPath`, `Import`,
  local NuGet feeds. Use relative paths or `$(MSBuildThisFileDirectory)` / `$(SolutionDir)`. Plus the
  **clean-machine rule**: a fresh clone + the documented SDK must build and test with no manual setup.
- **hygiene-agent now scans for it** across `.csproj/.props/.targets/nuget.config`, `platformio.ini`,
  `CMakeLists.txt`, `pyproject.toml`, `package.json` and reports it `[mechanical]`.
- Test guarding the kit's own `net8.0` + `RollForward=LatestMajor` (deliberate: builds on 8+, runs on any
  8+ runtime, and the TFM is baked into every `.mcp.json` exe path).
- `scan-secrets` skips `_tempReference/` (reference drops, not kit source) but **announces the skip** and
  tells you how to scan it explicitly - a silent skip is how a real credential hides.

## 0.9.1 - 2026-07-28

Fixes found by the first full validation run on real hardware (LeanHash, qwen3-coder-next).

### Fixed
- **`close-unit.ps1` could never run.** `/build` and `/spec` invoke it via `powershell`, which was missing
  from `settings.json`'s permission allow list - so every call hit a permission prompt and was skipped.
  A whole `/build` session produced zero commits and zero ticked tasks because of it. Added
  `Bash(powershell:*)` + `Bash(pwsh:*)`, and a test that fails if any command invokes an executable the
  allow list does not permit.
- **Rubber-stamp grades passed the gate.** 135-byte cards reading "All acceptance criteria met" satisfied
  the old existence check. The gate now requires >=800 bytes plus `## Grade history`, `## Assessment` and
  `## Suggestions`; grade-agent is told a card with no cited `file:line` is a failed grade.
- **Whole-file regeneration let the planner invent a different project** (peer networking, a Prometheus
  endpoint, "[PR #n merged]" in a repo with no remote). `/blueprint` and planner-agent now shard ONE STORY
  AT A TIME, must trace every task to a real story id, may invent nothing absent from DESIGN/STORIES, may
  not claim unverifiable status, and must emit the exact task-block shape `close-unit.ps1` matches.
- **Contracts were unusable**: no worked examples, no `C1..Cn` ids to cite, and one contradicted the design
  doc's own storage layout. architect-agent now numbers contracts, self-checks that every one carries a
  concrete worked example, and must reconcile with (never silently contradict) the design.
- **librarian** now checks scope contamination FIRST - nouns in STORIES/TASKS that trace to nothing in
  DESIGN, and unverifiable claims - and flags stub grade cards.
- **`upgrade-project`** now untracks already-committed `bin/obj/docs/.index` (a `.gitignore` alone does not),
  so checkpoint commits stop carrying build-output noise.

## 0.9.0 - 2026-07-12

First versioned release. Feature-complete and self-tested; held below 1.0 until a full
`/forge -> /blueprint -> /build` run on real hardware is verified end to end.

### Core (R1-R10)
- Claude Code driven by local Ollama models, fully offline after setup (`settings.json` env redirect,
  no Anthropic account).
- One C# MCP server (`local-tools`): document RAG over per-project corpora with markdown-aware,
  heading-based chunking, atomic index writes, and an opt-in staleness refresh.
- Mode commands, a global agent team, one-command install/uninstall, GPU tuning.

### Design pipeline (R7, R11-R16)
- **Stack-agnostic scaffold + late architecture.** `/scaffold <general|experience>` creates the design doc
  as `Status: DRAFT`; the stack is decided late in `/forge`.
- **Layered docs**, each with exactly one writer: `DESIGN.md`/`TEDD.md` (contract, lockable) ->
  `STORIES.md` (`/scribe`) -> `TASKS.md` (`/blueprint`) -> `STATUS.md` (librarian-owned dashboard) plus
  `COMMANDS.md` (proven shell syntax) and `grades/` (report cards).
- **Contract layer** (`architect-agent`, `/forge contracts`): pins data formats, core-function semantics and
  invariants - each with a mandatory **worked example** that qa turns into the first unit test. Gates stop
  `/blueprint` from sharding, and `dev-agent` from implementing, an unpinned contract.
- `/librarian` cross-document audit with owner-tagged findings and git-recovery triage.

### Reliability (R13, R18-R20)
- **Git safety net**: scaffold initializes a repo; every passing unit is a checkpoint; a mangled file is
  restored from git, never hand-reconstructed.
- **Loop cost discipline**: per task only dev + qa run (was 5-8 subagent spawns), bookkeeping is the
  deterministic `close-unit.ps1` (tick, story roll-up, reindex, commit, verify), and grade + hygiene run at
  the story boundary.
- **The kit tests itself**: `test-kit.ps1` (44 cases) + CI on Windows - the validation gate, covering static
  hygiene, inventory/collision consistency, the secret scanner, and fixture runs of scaffold/upgrade/close-unit.
- **Secret hygiene**: `scan-secrets.ps1` (never prints matched values) installed as each project's
  pre-commit hook, standard allowlist markers honored, and a kit-owned `## Secrets` section in project
  CLAUDE.md - because `docs/` becomes a plaintext search index.

### Operations (R21)
- **`models.json`** is the single source of truth for models; `sync-models.ps1` generates the `-cc`
  Modelfiles and builds the variants. Adding a model is one JSON entry.
- **`dad-doctor.ps1`**: read-only readiness check for prerequisites, Ollama + declared models, the server's
  live MCP tool list, the global install, and a project's wiring.
- **`upgrade-project.ps1`**: retrofits an existing project to the current kit, refreshing kit-owned
  CLAUDE.md sections while preserving your Stack/Build/test.

### Sensors (R17)
- Images in `docs/` are captioned and audio optionally transcribed at index time (cached), so a whiteboard
  photo becomes searchable design context. `describe_image`, `detect_objects` (ONNX), `transcribe_audio`.
- Optional push-to-talk voice loop (`voice.py`, uv + faster-whisper + headless `claude -p`).

### Known limitations
- Windows-only scripting (the C# server itself is portable).
- `detect_objects` is compile-verified but not inference-verified; bring your own ONNX model.
- Quality depends on the local model: contract-pinning and `/blueprint` want the strongest model available.
