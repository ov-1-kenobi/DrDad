# DrDad - Design Research Document, Agentic Development

**DrDad reference guide.** The public front door is [../README.md](../README.md); this is the full manual.
DrDad is pre-1.0; the README's status section says candidly what that means.
Check your install any time with `dad-doctor.cmd`.

*Claude Code driven by a design document: on Anthropic's models by default (Cloud), with your GPU added as a
co-processor (Hybrid), or with the loop on your own GPU and no connection (Local). The design document is the
contract and every mode aligns to it. Start with **DrDad**; add **BMAD on top** when you need the full agile pipeline.*

Run the real Claude Code agentic loop **inside VS Code**. Cloud (the default) drives it with Anthropic's
models and needs your Anthropic login and a connection in every session; Hybrid is Cloud plus the
`local_generate` tool on your GPU; Local drives it with your local models via Ollama - no Anthropic account,
no API key, no internet after first setup. The loop is
**design-doc-driven**: `/design` writes the spec into self-contained stories -> lock it ->
`/spec` / `/build` implement it (on a Local install, fully on your RTX 5080).

## Architecture (deliberately minimal)

- **Claude Code engine** (Node - unavoidable, it's the harness) talks to **Anthropic** for the model in Cloud
  (the default) and Hybrid, and to **Ollama** in Local.
- **Native tools** cover files, shell, **git**, and code search - no MCP needed for those.
- **One C# MCP server** (`local-tools/`) adds the only things not built in: datasheet RAG,
  URL ingest, web search, and the sensor tools `describe_image`, `detect_objects` and `transcribe_audio`.
  You can open it in Visual Studio and tweak it.
- That's it. **No extra Node MCP servers.** The one Python piece is `transcribe.py`, which `transcribe_audio`
  runs through `uv` (the other tools need no Python). (We dropped filesystem/git/memory/
  sequential-thinking - they duplicated native features.)

## Install (any Windows machine)

1. Copy this whole folder anywhere on the target machine.
2. Run the installer (internet on) - either way:
   ```
   double-click  install.cmd          (Explorer-friendly launcher)
   or:  powershell -ExecutionPolicy Bypass -File .\install.ps1
   ```
   On a machine with no earlier install, no flag installs Cloud (the default); add `-Hybrid` or `-Local` for
   the other modes. A no-flag re-run keeps an installed Hybrid or Local mode; `-Cloud` switches back.
   **Hybrid on Basalt:** `-Hybrid -Server Basalt -BasaltDir <folder>` points `local_generate` at Basalt. It is never
   chosen automatically; the agent loop stays Cloud and Ollama keeps embeddings and vision. The owner starts Basalt,
   not the kit: run the printed command (`Set-Location "<dir>"; .\bin\basalt.exe serve --config "<config>"
   --fit-max-tokens`). Loaded and idle it holds about 12 GiB of the card (record: `cuda0=12.0GiB`).
   The draft is still a draft: a reply is prefixed `[LOCAL DRAFT ...]` and is read and verified before use. Measured only on
   Basalt v0.7.3 and the RTX 5080 16 GB (`docs/measurements/basalt-hybrid-20261214.md`): 275.6 tokens/s on one
   short reply; the config file's `fit-max-tokens` alone and a config outside the Basalt folder with an absolute
   pack path worked. UNMEASURED: the key set to false for contrast, a long session near 65536 tokens, vision on
   Basalt, the official NVFP4 pack, `max-running` above 1, the thinking level through Claude Code, any other
   version or card.
   It detects its own location, so the folder can live anywhere. It does everything: builds the
   C# server, installs the Claude Code engine + VS Code extension, installs
   the global commands/agents and `settings.json` (**paths auto-fixed** to wherever the folder is),
   and - on a Local install - builds the 64K-context model; a Local or Hybrid install also tunes Ollama.
   It checks prerequisites first and warns about anything missing.
   **OpenCode (opt-in harness):** `install.ps1 -OpenCode` ADDS OpenCode as an additional agent CLI; combine it with any
   mode. It writes OpenCode's command and agent files (generated from `global\commands` and `global\agents`) and the
   gate plugin into OpenCode's user-level folder and leaves the Claude Code wiring untouched. A project opts in with
   `new-project -OpenCode` or `upgrade-project -OpenCode`; `DAD_HOME` must be set where OpenCode is started. A plain
   `uninstall` removes the generated files again. It was measured only against OpenCode v2.6.7 on Windows 11, and
   parity is partial: README.md's harness table and the list under it say what is and is not at parity. One
   end-to-end run under the real OpenCode is on record (2026-12-24, one model: `docs/measurements/opencode-e2e-20261224.md`). It is not a default.
3. **Local and Hybrid installs: restart Ollama** (quit from the system tray, reopen) so the tuning (and, on Local, `qwen4-35b-a3b-cc`) is live.
4. Scaffold a project (stack-agnostic): `new-project.cmd` (or `/scaffold`) -> open in VS Code -> `/design`
   (picks `docs/DESIGN.md` or `docs/TEDD.md`; stack decided FIRST, then requirements/epics/contracts) -> lock -> `/spec` `/build`.

On a Local install you can unplug the internet after step 2 - everything from here is local. A Cloud install
(the default) or a Hybrid one needs your Anthropic login and a connection in every session.
`install.ps1` is safe to re-run.

## Install once, use everywhere (folder lifecycle)

- This folder is the kit's **permanent home** - put it somewhere stable (e.g. `C:\src\DrDad`).
  It holds the built `local-tools.exe`, the `templates/`, and `apikey.cmd`.
- Run `install.ps1` **once**. It installs the commands/agents/`settings.json` into `%USERPROFILE%\.claude\`
  (global) and points them at this folder. After that, `/scaffold` `/design` `/spec` `/proto` `/build` `/assets`
  work in **every** project - no per-project install.
- **Per project:** run `new-project.cmd` (or `/scaffold`) - **stack-agnostic** DrDad init. The design doc
  (DESIGN.md vs TEDD.md) and the stack are decided in `/design` - the stack FIRST. (Use this, not `/init`.)
- **Don't move or delete this folder** - the global config and every project's `.mcp.json` reference
  it by absolute path. If you must move it, re-run `install.ps1` from the new location.
- **Re-run `install.ps1` only when** you move the folder, or change the global commands/agents/settings
  or rebuild the C# server. Editing a project's own `CLAUDE.md`/`docs` never needs a re-install.

## Files

| File | Role |
|------|------|
| `settings.json` | **The Local-shaped install template**, not a record of your install. Its `env` block carries `ANTHROPIC_BASE_URL` = `http://localhost:11434` (Ollama) and the model `devstral-cc`. `install.ps1` reads it, rewrites the hook paths and writes the result to `%USERPROFILE%\.claude\settings.json`: for Cloud and Hybrid it first removes `ANTHROPIC_BASE_URL`, `ANTHROPIC_AUTH_TOKEN` and `ANTHROPIC_API_KEY` and sets `ANTHROPIC_MODEL` and `ANTHROPIC_SMALL_FAST_MODEL` to the cloud ids from `models.json`; for Hybrid it also adds `LOCALTOOLS_HYBRID=1`; for Local it writes the template as it stands. Everything else in the template (hooks, permissions, the four `DISABLE_TELEMETRY`-style switches) is installed in every mode. The extension reads the installed file automatically. |
| `models.json` | **Single source of truth for models**: alias, `-cc` variant name, upstream tag, role, approx VRAM, which get auto-pulled, which is default, and the `num_ctx` every variant needs (Ollama defaults to ~4K and breaks the agent loop). Add a model = one JSON entry. |
| `sync-models.ps1` / `.cmd` | Reconciles Ollama with `models.json`: pulls bases, **generates** each `-cc` Modelfile, builds the variants, prints a table (`-Report` to look without changing, `-All` to pull the big optional ones, `-Only <alias>`). |
| `dad-doctor.ps1` / `.cmd` | **Readiness check** (`brew doctor` style): prerequisites, Ollama + every declared model, the built server + its MCP tool list, the global install, and - with `-ProjectDir` - a project's wiring/index/git/hook. Read-only; prints the fix commands. The one switch that writes is `dad doctor -PrunePermissions`: it lists the allow rules in the project's `.claude\settings.local.json` that are too broad (a wildcard straight after a shell, `curl` or a delete command, or a `Read` of a whole drive) or one-off (any `Bash(...)` rule that is more than one command name followed by a wildcard), asks at the console, keeps a timestamped backup and removes them; it changes nothing when input is not a console, because pruning is the owner's call. |
| `use-model.ps1` | One-command model switch: `dev` `coder` `oss` `fast` `quality` `gemma` `rebel`. Restart Claude Code after. |
| `use-fast.cmd` / `use-quality.cmd` | Double-click switches to the fast / quality model. |
| `use-model.cmd` | Batch wrapper: `use-model.cmd fast \| quality \| <model-name>`. |
| `reindex.cmd` | Rebuild a project's RAG index from the CLI / a scheduled task: `reindex.cmd <docsDir>`. |
| `upgrade-project.ps1` / `.cmd` | **Retrofit an existing project** to the current kit: adds missing docs (STATUS/RECIPES), git safety net, refreshes CLAUDE.md's kit-owned sections (your Stack/Build/test preserved; kit sections are rewritten on every upgrade, so keep project rules under a heading of your own - dropped lines are copied to `_tmp\upgrade-discarded-<stamp>.md`). Run after kit updates. |
| `test-kit.ps1` / `.cmd` | **The kit's own test suite** - it *is* the validation gate: per task run the cases a change touches with `-Only <regex>` (it matches case names), the project's `Story test:` at a story close, and the full suite at the end of an epic or major run and before a release. No Ollama/GPU/network needed. Also runs in CI (`.github/workflows/kit-ci.yml`). |
| `scan-secrets.ps1` / `.cmd` | **Credential scanner.** Blocks secrets from reaching git or the plaintext RAG index. Never prints the matched value - only file:line, pattern name, and a fingerprint. |
| `install-hooks.ps1` | Installs the project's `pre-commit` hook: it runs `scan-secrets -Staged`, then `dad-status-guard.ps1 -Staged`, and a refusal from either aborts the commit. Called by scaffold + upgrade; re-runnable. |
| `dad-status-guard.ps1` / `.cmd` | **The status guard** - keeps `close-unit` the only writer of a story's DONE marker: it compares `STORIES.md` with `HEAD` and refuses (exit 1, one `block` line in `grades\gates-log.jsonl`) when a story heading turned to `Status: DONE` by any other hand. The pre-commit hook runs it on the staged file and `close-unit` runs it on the working tree at the start of a close; a human who means to mark a story by hand sets `DAD_ALLOW_STATUS_EDIT=1` for that one commit, and the guard fails open on its own defects. |
| `dad.cmd` | **The single entry point.** `dad doc-stats -Findings`, `dad close-unit -Id T1.1 ...`, `dad doctor`. A `.cmd`, so it behaves identically from Git Bash, cmd and PowerShell - the model never picks a shell dialect for a kit operation. One entry point also means ONE allow-list entry (`Bash(dad:*)`) instead of one per script, and a permission prompt per call is what makes agents stall. `dad` with no args lists the subcommands. |
| `dad-guard.ps1` / `.cmd` | **The stop guard** - a Claude Code `Stop` hook (wired by `install.ps1`) that refuses to let a turn end with uncommitted code nothing has built or tested. The only gate here the model cannot decline to invoke. `-Check` to test it, `-Ack` to override. |
| `dad-loopguard.ps1` / `.cmd` | **The loop guard** - a `PreToolUse` hook that blocks the 4th CONSECUTIVE identical shell command, and rejects `2>nul` outright. A subagent once ran one `dir ... 2>nul` **920 times** and had to be killed by hand: `2>nul` is cmd.exe syntax, so under Bash it writes stderr to a file named `nul` and the model gets no error to learn from. Its `tools:` list did not even include Bash - so tool restriction is not a guard; a hook is. `-Check` to self-test. |
| `dad-watch.ps1` / `.cmd` | **The watchdog** - `dad watch` in a SECOND terminal. Nothing can interrupt a spiralling subagent (hooks do not fire there, the tools list does not restrain it, and the orchestrator is SUSPENDED while a Task runs), so this does not try: a spiral writes NOTHING, so it watches file mtimes and gets loud after 3 idle minutes. Turns hours lost into minutes lost. Never writes to the project. |
| `docs-find.ps1` / `.cmd` | **The corpus, from the shell.** Same indexed docs as the `search_datasheets` MCP tool - which nine graded runs called ZERO times while calling shell commands constantly. Works even when the MCP server is not connected, and falls back to a literal scan if Ollama is down. |
| `recover-lost.ps1` / `.cmd` | **Puts back what a rewrite dropped.** Diffs NAMED UNITS (tests, methods, functions, headings) against the ratchet baseline, separates genuinely-lost from merely-MOVED, and `-Restore`s the vanished ones while keeping whatever the change added - a whole-file revert would discard the good half. Recovered content lands commented, to reconcile. |
| `ratchet.ps1` / `.cmd` | **Refuses a shrinking verification surface.** Every other gate asks "is X OK now?", which is satisfied by DELETING X. This records tests, contracts, requirements, backlog totals, sources, grade-card bytes and CLAUDE.md's Build/Test commands on each clean close, and blocks the next close if any fell. `-AcceptShrink -Reason "<who approved it, when, why>"` on close-unit records a deliberate removal; since 0.60.0 the flag without a reason is refused. |
| `grade-trends.ps1` / `.cmd` | **The computed half of a retrospective**: grade direction over time, units that needed rework, stub cards, and recurring themes across every grade card. `/retro` turns these into at most three proposed convention changes; you approve them. `dad grade-trends -RecordRetro -Note "..."` is the last step of `/retro`: it appends the date and the number of stories DONE to `grades\retro-log.md`. `close-unit` asks this script at every story roll-up and refuses the roll-up when the same suggestion recurs on three or more grade cards and five stories have closed since the last line in that log. |
| `dad-gates-smoke.ps1` / `dad-gates-log.ps1` / `dad-run-summary.ps1` / `spend-log.ps1` / `spend-lib.ps1` | **Gate evidence** - prove the gates fire, query the gate-decision log, report what a run cost, and journal token counts (`dad spend-log`). See "Gate evidence" under the build-and-test loop. |
| `source-stats.ps1` / `.cmd` | **Citation-integrity gate** for `/research`: do the design doc's `[Snnn]` citations resolve to sources that exist and were tiered? FAILs on a claim resting on nothing. Verifies traceability, not truth. Where the ledger has the `tiered` column (the last column of `docs/SOURCES.md`, holding `human <date>` or `legacy`), a primary/secondary tier with no stamp is a FAIL and a `legacy` one a WARN. `source-stats -LockCheck` answers one question - may the design be LOCKED? - and exits 1 while a source the design cites has no ledger row, no primary/secondary tier, or (where the ledger has the column) a tier nobody stamped; `/design` runs it before it offers LOCKED. |
| `source-tier.ps1` / `.cmd` | **The human sets a source's tier.** `dad source-tier <ids> primary\|secondary` (ranges such as `S10-S20` work) shows the sources, asks at the console, and writes the tier plus `human <date>` into that row's `tiered` cell; it refuses when input is not a console, so this command cannot stamp a tier from an agent's shell. `-List` shows the sources that still wait: unknown, or tiered without a stamp, and prints a typeable `dad source-tier ... secondary` line. |
| `data-stats.ps1` / `.cmd` | **Dataset integrity gate** - the counterpart to `source-stats`. Declare each dataset in `docs/DATASETS.md` (file, key, min rows, columns with type/required/range) and this checks the real `.csv`/`.tsv`/`.json` against it: missing file, missing or undeclared column, empty required value, wrong type, out-of-range or out-of-set value, short row count, duplicate keys. A column that vanishes or a unit that changes from kg to lb is otherwise invisible - the code still compiles and the tests still pass. Checks SHAPE, not truth. |
| `api-surface.ps1` / `.cmd` | **The signature registry.** Reflects over the project's built assemblies AND its NuGet packages, writing exact public signatures to `.claude/API-SURFACE.md` (since 0.60.0: outside `docs/`, not indexed, not committed; test projects are skipped) - regenerated after every successful build, so it cannot drift. `-Lookup <Type>` answers one question. A build failure prints the relevant signatures automatically. |
| `close-unit.ps1` | **Deterministic unit close-out** used by `/build` and `/spec`: ticks the task in TASKS.md, rolls the parent story up to DONE when all its tasks are `[x]`, reindexes, commits, and verifies. Non-zero exit = not closed. Mechanical bookkeeping is scripted because models skip prose checklists. On every task close that does not complete its story it also runs the optional `Fast test:` line of the project's CLAUDE.md (a quick subset, such as the source-scan tests) and refuses the close when that fails or runs zero tests; the close that completes a story, and the story-level close, run the optional `Story test:` line instead (`{story}` and `{n}` are substituted; a quick subset of the suite) or, when the file has none, the full `Test:` command; `-Full` runs the full `Test:` at that close in any case, and the output says which one ran. When a story turns DONE it writes the close evidence file `grades\<story>_EVIDENCE.md`: one line stating what the story's tests did, how many closes of its units were blocked for failing tests or a failing build, how many open findings name it, and a grade cap (B when closes were blocked for failing tests, findings are open, or the findings could not be read). The story-level close (`-RequireGrade`) then refuses a grade card that does not quote that line unchanged or that grades above the cap. Since 0.64.3 a late close - a task, or a story-level re-close, of a story that is already DONE - appends a dated `## Late close` block to that evidence file (the test result and the task commits since the last block), so a re-grade reads what changed; the grader reads those blocks too. Since 0.64.0 it also refuses to close a task whose heading carries `[feel]` until the owner's console sign-off (`-FeelReviewed -FeelNote`) or an exemption with a reason in `grades/feel-exempt.txt` - see "Motion and feel" under the build-and-test loop; `feel-lib.ps1` holds the tag test and the exemption reader. |
| `motion-check.ps1` / `.cmd` | **Does the page MOVE?** `dad motion-check <url-or-html-file> [-ProjectDir <dir>] [-Frames 4] [-IntervalMs 1500] [-SettleMs 1000] [-Selector <css>] [-Out <dir>] [-Browser auto\|edge\|chrome\|<path.exe>]` loads the page ONCE in a headless Edge or Chrome, captures `-Frames` frames over time from that single load, scores each consecutive pair by the share of changed pixels and says MOVING or STATIC against the minimum (0.05% unless the `## Motion` section of the project's `docs/STYLE.md` holds a `- Motion check minimum: <n>%` line); then it emulates `prefers-reduced-motion: reduce` on the same page, captures two more frames and reports `stops` or `still moves`, which never changes the exit code. It writes the frames, `contact-sheet.png` and `summary.json` to `<project>\_tmp\motion-check\<timestamp>\`, or to `-Out`; `-Selector` clips every frame to the first matching element. Exit 0 MOVING (or STATIC while STYLE.md declares no motion), 1 STATIC where STYLE.md declares motion, 2 a bad call, 3 no browser found or it did not start, 4 any other failure - the page must be reachable, so start the app first; 3 and 4 are never a pass. At the start of every run it stops the browsers an earlier, killed run left behind (matched by its own `dad-motion-` profile name, never a browser you started), so do not run two at once. It judges whether the page moves, not whether the motion is the right kind. See "Motion and feel" under the build-and-test loop. |
| `dashboard.ps1` | **A status page.** `dad dashboard [-ProjectDir <dir>]` writes `_site\dash.html`, a computed status page, regenerated and committed by every close. |
| `archive-tasks.ps1` / `.cmd` | **Stops TASKS.md from only growing.** Moves the bodies of ticked tasks whose story is DONE to `docs\archive\TASKS-<story>.md` and leaves each heading where it is with a one-line `archived:` pointer, so no count changes and nothing is deleted. `close-unit` runs it at the story-level close; `dad archive-tasks -AllDone` is the one-time catch-up for an older project (add `-DryRun` to see what would move and change nothing). |
| `proto-check.ps1` / `.cmd` | **The one check a `/proto` pass ends on**: `dad proto-check -Title "<topic>"` runs CLAUDE.md's `Build:` command, then `Fast test:` when the file has that line (else `Test:`), and on green commits the pass as `proto: <topic>`. A red build, red tests or zero tests reported means no commit and exit 1; with no test line it runs the build only and says nothing was tested. Its last line is the result: green (`proto-check OK`) = the build and the tests ran; yellow (`proto-check YELLOW`) = the tests exited clean with no test count, or the project has no test command; it still commits and says so; red (`proto-check RED`) = nothing committed. Not a unit close: it ticks nothing and writes no story marker. `verify-lib.ps1` holds the three functions it shares with `close-unit.ps1` (read the command, run it, count the tests). |
| `voice.py` / `voice.cmd` | **Push-to-talk voice loop** (optional): mic -> faster-whisper (GPU STT) -> headless `claude -p --continue` -> Windows TTS. Run from your project folder; needs `uv` (winget install astral-sh.uv). First run downloads deps + the whisper model; offline after. |
| `transcribe.py` | Speech-to-text helper used by the `transcribe_audio` MCP tool (also standalone: `uv run transcribe.py <audio>`). Needs `uv`. |
| `ollama-tuning.ps1` | Ollama **server** speed settings (flash attention, KV-cache quant, keep-alive). Restart Ollama after. |
| `apikey.cmd` | Fallback key helper (NOT wired by default - `ANTHROPIC_AUTH_TOKEN` alone skips login; wiring both triggers an auth warning). |
| `install.ps1` | **The one-shot installer.** Detects its own location, builds everything, installs commands/agents/settings with paths auto-fixed, tunes Ollama. Re-runnable. |
| `install.cmd` | Double-click launcher for `install.ps1` (runs it with execution policy bypassed). |
| `uninstall.ps1` | Reverse the install: removes the kit's commands/agents, restores `settings.json` from `.bak`. `-Full` also removes the `-cc` model variants + `OLLAMA_*` tuning env vars; with `-ClaudeDir <dir>` (a sandbox run) `-Full` skips both (printed `SKIP (sandbox)`) unless `-OllamaCommand ollama -EnvTarget User` is passed; each flag lifts its own skip (`-OllamaCommand` brings back the model removal, `-EnvTarget` the `OLLAMA_*` unsets). |
| `uninstall.cmd` | Double-click launcher for `uninstall.ps1` (pass `-Full` for the deep clean). |
| `new-project.ps1` / `.cmd` | **Deterministic, stack-agnostic scaffolder** - `new-project.cmd <general|experience> [projectDir]` lays down a generic CLAUDE.md + wired `.mcp.json` + `docs/` (no model, no platform choice). `/scaffold` runs this. |
| `CHEATSHEET.md` | One-page reference: models, modes, tools, switching, the pipeline. |
| `.mcp.json` | Registers the single `local-tools` C# server. `install.ps1` fixes the paths for you. |
| `local-tools/` | **The C# MCP server** - RAG + ingest_url + web_search + describe_image + detect_objects + transcribe_audio. Open it in Visual Studio to tweak. See its own README. |
| `SUBAGENTS.md` | How subagents work + how they're invoked (a key context-window mitigation). |
| `global/` | Source for the global slash commands + agents (installed by `install.ps1`). |
| `templates/` | The generic scaffold base + **stack profiles** (`dotnet`, `web`, `avalonia`, `python`, `embedded`, `unity`) that `/design` applies late, + `_common` (shared `.mcp.json`, `DESIGN.md`/`TEDD.md`). See `templates/README.md`. |

## How it works (one line)

The extension is the same engine as the CLI and reads the same installed `settings.json` - so its
`env` block alone decides where the loop goes: on a Local install it points the whole thing at
`localhost:11434` (Ollama); on a Cloud or Hybrid install that redirect is absent and Claude Code uses its
normal Anthropic login.

## Prerequisites (any Windows machine)

`install.cmd` **checks** for these and warns, but does NOT install them - set them up first.
(Windows 10/11. The scripts are Windows-only; the C# server itself is cross-platform .NET.)

The list below is written for a Local install. The Node, VS Code and .NET SDK entries apply in every mode;
Ollama is required for Local and for Hybrid (`local_generate`) and optional for Cloud: without it
`search_datasheets`, indexing and `describe_image` fail, and `dad docs-find` falls back to a literal scan.
The main-model pull and the model-size note apply to Local only. Cloud and Hybrid also need your Anthropic
login.

- **Ollama** (0.40.22 or newer for Qwen4: the version the measurement ran on; 0.40.21 is the first release announcing it; `dad doctor` WARNs on older and the kit never updates Ollama). Pull your main model: `ollama pull qwen4:35b-a3b-q4_K_M`.
  A Local install pulls `devstral`, the smaller `qwen3:14b`, `nomic-embed-text`, and `gemma3:4b` for you.
  - **Match the model to the machine.** Qwen4 is 35B / 3B-active (about 36 GB loaded). On a 16 GB card
    about two thirds of it runs from system RAM with GPU offload - slower than a GPU-resident model (measured 67.7-73.8 tokens/s on 2026-12-14, RTX 5080). On a lighter box, make the
    **14B the primary** (`use-fast.cmd`) or point that entry in `models.json` at a smaller model.
- **Node** - Claude Code engine + extension.
- **VS Code** - with the `code` CLI on PATH, so install can add the extension.
- **.NET 8+ SDK** - only for the RAG tools (the C# server). The core Claude-Code-on-Ollama loop works
  without it; you'd just lose `search_datasheets` / `ingest_url` / `web_search`.

Internet is needed *during* install (model pulls, NuGet, npm, the extension). After that only a Local install
works without a connection: Cloud and Hybrid send the agent loop to Anthropic in every session, and
`web_search`, `ingest_url`, `/research` and security-agent need the internet in any mode when they are used.

### Quick install of the prerequisites (native Windows, via winget)
```
winget install Ollama.Ollama
winget install OpenJS.NodeJS.LTS
winget install Microsoft.VisualStudioCode      # enable "Add to PATH" so `code` works
winget install Microsoft.DotNet.SDK.8          # only if you want the RAG tools
npm install -g @anthropic-ai/claude-code        # Claude Code engine (install.cmd also runs this)
```
(Or download each from its vendor site.) Then `ollama pull qwen4:35b-a3b-q4_K_M` and run `install.cmd`.

### Run it native on Windows - not WSL2 (for this stack)
You may have heard "Claude Code runs better on WSL2." That was true in 2024-early-2025; as of 2026
**native Windows is first-class and the recommended install**, and Ollama's GPU throughput is within ~5%
between native Windows and WSL2 (effectively identical). For *this* stack, native Windows is clearly right:
- The kit is **Windows-native** - PowerShell/`.cmd` installer, a Windows `.exe` RAG server, config in
  `%USERPROFILE%\.claude`. Claude Code inside WSL2 reads a *Linux* `~/.claude` and can't run any of it
  without a full Linux port.
- Your targets - **.NET and Unity** - are Windows-native.
- WSL2 would force WSL->Windows networking to reach Ollama, and Windows-resident project files would go
  through the slow `/mnt/c` bridge.
- Keep **Ollama as the native Windows app**: it auto-detects the GPU via your NVIDIA driver - keep that
  driver current for the 5080 and verify with `ollama ps` (it shows the GPU/CPU split).

WSL2 only pays off if your work is Linux-centric *and* your project files live inside the WSL filesystem.

## Versioning + releasing

- `VERSION` is the single source of truth; `CHANGELOG.md`'s top entry must match it (the test suite
  enforces this). Semver: breaking layout/command changes bump minor while below 1.0.
- **Projects are stamped.** `/scaffold` and `upgrade-project` write `.dad-kit-version` into the project, so
  `dad-doctor.cmd -ProjectDir <path>` tells you when a project has fallen behind the kit - the exact
  condition that makes local models improvise against stale conventions.
- **Cutting a release:**
  ```
  test-kit.cmd                                  # must be 0 failed
  # CHANGELOG: the FIRST story of a release bumps VERSION + the README banner and opens
  #   "## <version> - in progress" at the top of CHANGELOG.md; each story close adds its paragraph;
  #   the release replaces "in progress" with the date.
  git add -A && git commit -m "release: v<x.y.z>"
  git tag -a v<x.y.z> -m "DrDad v<x.y.z>"
  git remote add origin <your repo url>         # first time only
  git push -u origin main --tags                # CI runs test-kit.ps1 on windows-latest
  ```
  Then create the GitHub release from the tag and attach the zip that `package-kit` builds
  (`package-kit.cmd -OutDir <dir>` -> `DrDad-v<x.y.z>.zip`; it leaves out build output, `_tempReference/`, the
  RAG index and `.git`, and refuses to ship when `scan-secrets` finds anything) so a new machine can
  copy-and-`install.cmd`. The full runbook is `docs/PUBLISHING.md`.

**What 0.66.0 is for (R65).** 0.66.0 is measured first and wired second: a newer local model, a second local model server (Basalt) and a third harness are each measured on the owner's machine before any of them is wired in. Basalt is opt-in and used only by name; no default moves in this release; and a phase may end in a recorded "no", which is a result, not a failure. The Basalt record is `docs/measurements/basalt-20261214.md`.

**Local on Basalt.** `install.ps1 -LocalBasalt -BasaltDir <folder>` is "Local on Basalt"; plain `-Local` is Ollama. Nothing picks Basalt for you. The owner starts Basalt, never the kit: run the printed command, `Set-Location "<dir>"; .\bin\basalt.exe serve --config "<config>" --fit-max-tokens`. The window is 65536 tokens; Claude Code assumes 1M for an unknown model name and will not compact before it, so a long session meets the window first (measured 2026-12-16, `docs/measurements/basalt-local-fishtank-20261216.md`: five automatic compactions at or after the window, and 22 requests Basalt refused as too long - it never truncates; the session still finished). The thinking level through Claude Code is the server's default and the kit sets none (UNMEASURED). R34 (b) stands: Local is the weakest backend, on Basalt as on Ollama. Measured warm speed on the fixed prompt, RTX 5080 16 GB: Basalt 328-367 t/s (pack `Qwen4-35B-A3B-STQ-3.000bpw-16GB.basalt`) against Ollama 68-74 t/s (`qwen4:35b-a3b-q4_K_M`). Quality between them was NOT measured, and nothing here claims it. Kit sub-agents carried one task (T3.7) and one story (S3) to close on Basalt, graded A (`docs/measurements/basalt-local-20261217.md`, confirmed by the owner 2026-12-18); that install was a plain `install.ps1`, so it measures sub-agents on Basalt, not the `-LocalBasalt` wiring. A Basalt started without `--vision` cannot read images: the sub-agent image reads failed with `API Error: 400`, and `install.ps1 -LocalBasalt` and `dad doctor` now print a vision hint saying so; the kit does not add `--vision`, and working vision on Basalt is UNMEASURED.

**The standard and unlocked model.** Two aliases: `quality` (the standard model, the Qwen4 build) and `rebel` (the unlocked one). Switch with `dad use-model <alias>`. `rebel` is a third-party abliterated upload with reduced refusals; the kit makes no quality claim for it; it is opt-in, never a default, and no agent is mapped to it. Its purpose, in the owner's words: "offline work on the owner's own lab hardware - old PCs and drives whose passwords are lost". Basalt serves it as `qwen4-rebel` beside `quality`; Ollama serves it too (`qwen4-35b-a3b-rebel-cc`).
## Coexistence: what this changes on your machine (and how to share it)

The kit deliberately avoids shadowing anything Claude Code owns, but it *is* invasive in one place. Know
this before you install it on a machine you use for other work:

| What it changes | Scope | Reversible by |
|---|---|---|
| `%USERPROFILE%\.claude\settings.json` - replaced by the kit's settings (hooks, permissions, model ids) in every mode; **a Local install also redirects Claude Code to Ollama** | **GLOBAL - every project on the machine** | `uninstall.cmd` (restores `settings.json.bak`) |
| `%USERPROFILE%\.claude\commands\*.md`, `agents\*.md` | GLOBAL - the 20 commands / 19 agents appear everywhere | `uninstall.cmd` |
| `OLLAMA_FLASH_ATTENTION` / `KV_CACHE_TYPE` / `KEEP_ALIVE` User env vars | machine | `uninstall.cmd -Full` |
| Ollama `-cc` model variants | machine | `uninstall.cmd -Full` |
| Per project: `CLAUDE.md`, `.mcp.json`, `docs/`, `.gitignore`, `.git/hooks/pre-commit` | that project | delete / `git` |

**The one to think about (Local installs only):** because a Local install sets `ANTHROPIC_BASE_URL` globally,
*every* Claude Code session on that machine goes to local Ollama - including projects that have nothing to do
with DrDad. (A Cloud or Hybrid install removes `ANTHROPIC_BASE_URL`, so there is no redirect.) That is the
point on a dedicated Local-mode box, but if you also want to use cloud Claude there, scope it instead: move the
`env` block into a **project-level** `.claude/settings.json` inside your DrDad projects and remove it from the
global file. Claude Code reads project settings over global ones, so DrDad projects go local while everything
else stays normal.

**No name collisions** (the test suite enforces this):
- None of the 20 commands match a Claude Code built-in - important because a colliding custom command is
  **silently shadowed** (it simply never loads).
- No agent name matches a built-in agent type (`Explore`, `Plan`, `general-purpose`, ...). Ours all carry an
  `-agent` suffix; `taskmap-agent` is deliberately distinct from the built-in `Plan`.
- MCP tools are namespaced by the protocol (`mcp__local-tools__*`), so they cannot collide.
- **BMAD** namespaces its commands under `/bmad-*`, so BMAD and DrDad can be installed side by side.

**Intentional divergences**, so they don't surprise anyone:
- The kit tells agents to use `local-tools`' `web_search` / `ingest_url` instead of built-in
  `WebSearch`/`WebFetch` - the built-ins require Anthropic and don't work against Ollama, which is what a
  Local install runs the loop on.
- Model variants use a `-cc` suffix (`devstral-cc`); upstream tags use `:` (`devstral`), so they never clash.
- Secret allowlisting accepts the standard markers (`pragma: allowlist secret`, `gitleaks:allow`,
  `trufflehog:ignore`, `nosec`) as well as `DAD-ALLOW-SECRET`.
- `install-hooks.ps1` refuses to touch a project that already uses **husky**, **pre-commit**, or
  **lefthook**, and prints the one line to add to that tool's own config instead.
- The doc layout (`DESIGN`/`STORIES`/`TASKS`/`STATUS` + `grades/`) is DrDad's own convention, not an
  industry standard - each project's `CLAUDE.md` explains it, which is what makes a project self-describing
  to a developer (or model) who has never seen the kit.

## Per-project corpora (the convention)

The C# server is **built once** (shared exe). Each project gets its **own** document corpus
and its own index, simply by giving the project its own `.mcp.json`:

```
<shared>  DrDad\local-tools\bin\Release\net8.0\local-tools.exe   <- built once

MyUnityGame\
  .mcp.json          <- from templates\_common\ (LOCALTOOLS_DOCS_DIR keeps the placeholder)
  docs\              <- this project's corpus (TEDD, design notes)
    .index\          <- auto-created, regenerable (gitignore it)
  CLAUDE.md          <- templates\generic\CLAUDE.md + the unity PROFILE.md fragment (added by /design)
  (commands + agents are GLOBAL, not per-project)

SensorRig\
  .mcp.json          <- same file, same placeholder
  docs\              <- datasheets only
```

A game search never sees datasheet noise and vice versa - they're separate corpora with
separate indexes. **Per new project:** run `new-project.cmd` (or `/scaffold`); it lays down the base
`CLAUDE.md` (`templates\generic\CLAUDE.md`), the wired `.mcp.json` and `docs\`. `/design` later copies the
chosen stack's `templates\<stack>\PROFILE.md` fragment into `CLAUDE.md` (see `templates\README.md`). You do
not edit `LOCALTOOLS_DOCS_DIR`: when it holds the placeholder, the server falls back to the project's own
`<cwd>\docs` (S20). Drop docs in `docs\`, run `index_datasheets`. (Or set `LOCALTOOLS_AUTO_REINDEX` to `1` in that
project's `.mcp.json` so the index refreshes itself whenever the docs change - opt-in, per project.)

## The context-window strategy

A local model has a small window (64K) vs cloud Claude. Three layers fight that, in order
of leverage:
1. **local-tools RAG** - search a 300-page PDF for the 2KB you need instead of loading it all.
2. **Subagents** - delegate lookups/exploration to a separate context that returns a summary
   (see `SUBAGENTS.md`). Claude Code uses live grep/read search, **not** a code index, so for
   small embedded projects you rarely need to index code - references are the pressure.
3. **CLAUDE.md** - small, stable, always-relevant facts (board, pins, commands), loaded as
   plain text each session. Keep it short; large/growing knowledge goes in the RAG instead.

## Online <-> offline: search the web, keep it forever

`ingest_url` and `web_search` work **only with internet**. Link first: when you know the source, give
`ingest_url` the link; use `web_search` only when you need to find one. With no search provider
(the default) `web_search` answers `no search provider configured - give a link to ingest_url`; set the
environment variable `EXA_API_KEY` to turn on Exa search (the NAME only - never put its value in a file).

```
online:   web_search  -> (only if needed) find the right datasheet/app-note URL
          ingest_url  -> fetched text saved to <docs>\sources\ (with # Source: and Fetched: lines) and re-indexed
offline:  search_datasheets -> that content is now searchable forever, no internet
```

PDFs you drop in + pages you ingest all end up in one unified, searchable index.

## The build-and-test loop

`/scaffold <general|experience>` lays down the project and creates the design doc (`docs/DESIGN.md` for
general software, `docs/TEDD.md` for an experience) as `Status: DRAFT`. Then grow and implement it:
- `/design` - **design-first**: shape DESIGN (stack FIRST, then requirements, epics), no stories, no code.
- `/stories` - manage the story backlog in `docs/STORIES.md` (expand epics into stories, normalize, migrate).
- `/taskmap` - shard `STORIES.md` into `docs/TASKS.md`: bite-sized tasks + dependencies, reindexed - so `/spec`/`/build` pull one tight task at a time.
- `/spec` - implement the LOCKED design faithfully (works a task/story); gaps become questions.
- `/build` - orchestrate dev -> qa per task, then grade + hygiene per story, with the close-out scripted (`close-unit`); requirements-agent runs only when there is no task map; gated on DESIGN LOCKED.
- `/proto` - the lightweight alt to /design+/stories: co-design the DRAFT design doc, one dated decision at a time, and prototype as you go.

**Small job? Use `/proto`.** For a script, a one-file tool, a spike, or a change that fits in one sitting,
the pipeline below costs more than the work. `/proto` proposes 2-3 options, waits for your choice, writes
each decision, dated, into the DRAFT design doc, and prototypes it minimally so you can run it. What it
gives up: the locked contract, the task map and the per-unit grade. Switch to `/design` when the job grows
past one sitting, or when someone else (a person or another agent) has to build against the contract.
A `/proto` pass that changed code ends with `dad proto-check` (build, test, commit on green; a red check
commits nothing), and for a command-line tool it starts by asking about its conventions (`--help`, exit
codes, stdout/stderr, argument style).

The design is split by lifecycle: **DESIGN.md/TEDD.md** (contract - requirements/epics/stack, the only lockable doc) | **STORIES.md** (backlog) | **TASKS.md** (task map).
Lock/unlock: `/design` and `/proto` flip DESIGN `Status:` DRAFT <-> LOCKED **on your confirmation**. STORIES/TASKS stay editable even while DESIGN is LOCKED; never `/spec` a DRAFT DESIGN.
Changing a LOCKED design: `/change <summary>` writes a proposal, `docs/changes/<name>/proposal.md` (the design
stays LOCKED; `/build` goes on meanwhile). `dad change-impact <name>` validates it and writes its `Base:` lines
and its Impact block (the ids affected, the stories and tasks that cite them, the DONE work to review).
`dad change-apply <name>` is the OWNER's: run at a console, it applies the proposal, re-locks, archives it and
makes one commit - all or nothing. It refuses to run from an agent's shell, there is no flag to skip its
question, and it is refused while anything under `docs/changes` is staged in git. `docs/changes/` holds the
active proposals; an applied one moves to `docs/changes/archive/`. `dad change-view <name>` prints the
proposal and, for each MODIFIED or REMOVED item, the design text it replaces - read-only, no prompt;
`dad change-apply` stays the only writer.
`dad doc-stats -Findings` reports a `[change]` line in four cases: an active proposal names an id the design lacks, an active proposal's `Base:` is stale, an applied change has a DONE story still undecided, or an applied change has an ADDED id no story cites. `/change follow-up <name>` is the answer to the last two: it reads the archived proposal's Impact block, hands the ADDED ids to `/stories`, asks the owner for each DONE story "rework task, or no rework and why" (a rework is a `/taskmap` task whose `Refs:` line contains `change <name>`; a no-rework line with the owner's reason goes under `## Follow-up` in the archived proposal), and makes one commit. `close-unit` prints a WARN - never a refusal - when the unit it closes cites an id an active proposal modifies or removes.
Pipeline: `/scaffold` (DRAFT DESIGN) -> `/design` -> `/stories` -> (optional) `/taskmap` -> lock DESIGN -> `/spec` or `/build`.
Epics and versioning (S73): a scaffolded project has E0 (Foundation: repository, build and test commands, the test harness, secrets by name, configuration, logging and error baseline, version file and changelog) and E1 (MVP) before its other epics. `architect-agent` lays them out in `/design` step 4, and step 4c drafts the `## Versioning` section of the design - Scheme, Version file, A bump means, Bumped when - which you choose; it is required before lock (`doc-stats` WARNs on a LOCKED design without it; nothing refuses the lock). `/scaffold` writes `VERSION` `0.1.0` and a `CHANGELOG.md` with `## Unreleased` (an existing file is never overwritten) and creates no epic. `/stories` refuses to expand a feature epic while `## Epics` lacks E0 or E1: it writes nothing, names the missing one and sends you to `/design`. `dad doc-stats -Findings` WARNs, and never blocks, on a LOCKED design with no or an unfilled `## Versioning`, on no E0 or no E1 once there are stories, on a story tagged to an epic `## Epics` lacks, and on a story of a later epic DONE while E0 is still open. A project with numbered epics adopts the rule forward only: its epics are never renumbered, and a `- E1-equivalent: E<n>` line in `## Epics` names the epic that is its MVP. This kit's own LOCKED design has no `## Versioning` section, so that one WARN shows on the kit itself (accepted by the owner); it has no `## Epics` section, so the E0 and E1 checks stay silent.
Release review (S74): the design header carries `Release review: REQUIRED | NOT-REQUIRED (<why>) | DONE <YYYY-MM-DD>` and the design has an empty `## Release decisions` section (in TEDD it sits between `## Experience vision` and `## Requirements`). `/design` step 2d runs after the security review and the visual contract: it suggests a value from the project kind (NOT-REQUIRED for a local-only script, an unpublished library or a throwaway proof of concept, with the reason in the header; REQUIRED for a web app, a service, a published package or anything someone else installs) and waits for your answer. On REQUIRED you name the deployment target - a platform, a host, a registry - and `/design` spawns `deploy-agent` (online). It pins CURRENT (under about six months old) CI/CD, release, versioning and artifact guidance for your stack and target as one line per decision under `## Release decisions`, each citing a dated `[Snnn]` source in `docs/SOURCES.md`, and returns three things: the decisions, a boilerplate list (the files the target needs, which step 4 passes to `architect-agent` for its E0 proposal) and a research list (questions and documents the corpus lacks; nothing on it is fetched until you approve). It never chooses the target or the CI platform and writes no pipeline file; secrets, credentials, permissions and the pinning of third-party actions or images belong to `security-agent`, and it cites that agent's `## Security decisions` entry or asks you. If it cannot search it says so and stops - no review from memory. It does not flip the header: you approve and `/design` sets `DONE <date>`. `dad doc-stats -Findings` WARNs on `Release review: REQUIRED` and on DONE with no `## Release decisions` section or no `[S<n>]` citation in it; it prints nothing for NOT-REQUIRED or a design with no such header (an older project, this kit's own design), and it NEVER blocks `/build`, unlike the security review. The kit's own design has no `Release review:` header, so nothing prints on the kit.
Project page (S75): `/site` (the 19th command; no agent) reads `site/PROMPT.md` - `new-project` copies it into a scaffolded project and `dad upgrade-project` adds it when missing and never overwrites one; when it is missing `/site` names `dad upgrade-project` and stops. It writes a DRAFT `site/index.html` and `site/README.md` from the project's own documents and `docs/STYLE.md`, runs the prompt's browser checks, `dad site-check` and `dad motion-check`, and never commits; `/site check` runs only the two checks and changes nothing. `dad site-check [path]` (default `site/index.html`) applies eight mechanical rules: ASCII only; LF line endings; one file; no resource leaves the page; an `@media print` block; a `Written against:` line; reduced motion (every animation or transition sits inside the `prefers-reduced-motion: no-preference` block, a value of exactly `none` passes anywhere); and a motion control (the `motion-off` class and a MOTION control). Exit 0 all pass, 1 a rule fails, 2 no file. `dad doc-stats -Findings` prints one `[site]` line when the page's `Written against:` version differs from `VERSION` (run `/site`) and nothing otherwise; nothing regenerates the page and `close-unit` is unchanged. The look is the owner's, and no check scores it: `dad site-check` does not score the look or the motion, and `dad motion-check` only says whether the page moves.
First-time-use scenarios (S76): The scenario file `docs/ux/<name>.ftux.md` is prose plus numbered steps `<n>. <verb> <arguments>` in twelve verbs (`open`, `click`, `type`, `press`, `wait`, `resize`, `reduced-motion`, `expect`, `expect-not`, `shot`, `motion`, `ask`), with optional `Unit:` and `Url:` lines first. `/ftux <unit id>` drafts or extends it for one unit and shows it with `dad ux-run <name> -List`; the agents `playtest-agent` and `ux-agent` return the scenario text and `/build` saves it. `dad ux-run <scenario>` (a path, or a bare name resolved to `docs/ux/<name>.ftux.md`) runs it: at a console it lists the steps and reads a selection, opens a visible browser, shows each step's prose and reads one typed line for each `ask`; with input or output redirected, or with `-Headless`, it runs headless and every `ask` is recorded UNANSWERED. `-List` prints the steps and starts no browser. The evidence goes to `grades/ux/<unit>/<yyyymmdd-hhmmss>/` (`run.jsonl`, `answers.md`, `summary.md`, the shots and motion folders). Exit codes: 0 ok, 1 a step failed, 2 a bad call or a scenario parse error, 3 no browser could be started, 4 the browser started but left no evidence. No result, flag or exit code of `ux-run` is a feel sign-off: it only prints the `close-unit ... -FeelReviewed` line, and the person types it at a console after looking. (S76 adds the dad ux-run verb and /ftux, the 20th command; no agent.)
Tip: `/design` and `/stories` on `use-model.cmd oss`; `use-quality.cmd` (in Local: Qwen4, 36 GB, partly offloaded; speed measured, quality not) as an option (not a recommendation); `use-model.cmd dev` (in Local: Devstral) for fast `/proto` and iteration.

The commands read the project type from `CLAUDE.md`, so the same loop works for Unity, .NET,
Python, embedded, or anything. It self-loops on auto-testable work; manual/hardware/visual
checks pause for you. See `templates/README.md`.

### Task tags and human gates
Two tags in a task's title, written by `/taskmap`, are read by the gates:
- `[e2e]` - every story gets exactly one task tagged `[e2e]`: the one whose acceptance runs the real entry
  point (the CLI command, the HTTP route, the screen). In a project that has `grades\e2e-exempt.txt`,
  `close-unit` refuses to roll a story up to DONE when none of its tasks carries the tag, unless the story
  is listed in that file (`new-project` creates it empty; `upgrade-project` lists the stories already under
  way).
- `[human]` - marks a task only a human can do (a live smoke test, a hardware check, a decision), so the
  open human gates can be counted and listed.
- `dad doc-stats -HumanGates` prints every open human task as one checklist, marks the ones that are the
  only thing their story is waiting for, and shows the limit below. An open `[feel]` task (below) is on that
  checklist too, and a story whose open tasks are all human or `[feel]` ones counts as waiting for the
  limit. A `[feel]` task the owner exempted in `grades/feel-exempt.txt` is NOT a gate: it is listed apart,
  under "exempt from the feel gate", with its reason.
- `Human-gate WIP limit` - the line `- Human-gate WIP limit: N` in the project's CLAUDE.md. While more than
  N stories are built and waiting only on human tasks, `close-unit` refuses to close the first task of a
  NEW story; tasks of stories already started still close. With no such line, or with `off` in place of
  the number, nothing is enforced. New projects start at 3.
- `[feel]` - a third tag the gates read, since 0.64.0: a task accepted by how it looks and moves.
  `close-unit` refuses to close it until the owner has looked. Since 0.64.2 `/taskmap` writes it on an
  experiential task, and you may type it yourself. It is described in the next section, with the things
  it belongs with.

### Motion and feel: STYLE.md `## Motion`, `dad motion-check` and the `[feel]` gate
How a UI moves is chosen by a person and judged by a person. Two kit runs once built a near-static slideshow
where a person expected drift and depth: the feel had been pinned as a contract, the review looked at single
screenshots, and no human ever judged the motion (the record, with its numbers, is the 0.64.0 entry of
`CHANGELOG.md`). Four things answer that.

- **STYLE.md `## Motion` - you choose the motion.** `docs/STYLE.md`, the project's visual contract, has a
  `## Motion` section: the kind of motion on a `- Kind:` line, then in plain words how depth changes speed,
  blur, size, opacity and haze, what cycling looks like, how an item enters and leaves, and what happens
  under reduced motion. Words a person can picture - no formulas and no timings written as code. `/design`
  step 2c proposes two or three motion directions alongside the palette, recommends one and WAITS for your
  pick, then writes the section (a UI that should not move gets `- Kind: no motion`). `/proto` records a
  dated motion decision there and not in the design doc. STYLE.md is never locked, so the motion is retuned
  at any time without unlocking the design. A project that has no such section simply declares no motion.
- **Contracts pin behaviour, not feel.** architect-agent, which pins the contracts for `/design`, works to
  one rule: a contract pins what must HOLD - behaviour and invariants, such as "reduced motion stops
  movement but keeps photos visible" - and not feel: no animation formula, easing, exact timing or layout
  coordinate, unless the owner asks for exactly that; those values belong in STYLE.md `## Motion`.
  `dad doc-stats -Findings` holds the design to it with a `[feel]` line for each contract of the
  `## Contracts` section that pins an animation parameter - a keyframes rule, an easing function with its
  arguments, an animation or transition with a duration, an offset or drift variable set by a formula -
  naming the contract, the line and the matched text. It is a WARN: it changes no exit code and blocks no
  close and no lock. A contract that carries the owner's line
  `- Feel pinned by the owner <YYYY-MM-DD>: <what was asked>` is listed as `(info)` and not reported.
- **`dad motion-check <url-or-html-file> [-ProjectDir <dir>]` - does the page move?** A single screenshot
  cannot show motion. This loads the page ONCE in a headless Edge or Chrome, captures frames over time from
  that one load, scores each pair of frames by the share of pixels that changed, and prints
  `RESULT: MOVING` or `RESULT: STATIC`; then it switches reduced motion on in the same page and reports
  `stops` or `still moves`. It leaves the frames, a `contact-sheet.png` (every frame side by side, labelled
  with its time, the reduced-motion ones marked REDUCED) and a `summary.json` (the scores, the result, the
  minimum in use and where it came from, the browser) under the project's `_tmp\motion-check\<timestamp>\`,
  and prints the path of the contact sheet. It reads two lines of `## Motion`: the `- Kind:` line, which
  declares motion unless it reads `no motion` or `static` or is still the `<...>` placeholder, and an
  optional `- Motion check minimum: <n>%` (the share of pixels that must change; the default is 0.05%).
  Exit 0 moving (or static where STYLE.md declares no motion), 1 static where STYLE.md declares motion,
  2 a bad call, 3 no browser found or it did not start, 4 any other failure - 3 and 4 are never a pass.
  It answers WHETHER the page moves. Whether it is the right kind of motion is the look a person takes at
  the contact sheet. The other arguments are in the `motion-check.ps1` row of the Files table.
- **The `[feel]` tag and the FEEL GATE.** A task whose heading in `docs/TASKS.md` carries `[feel]` is
  accepted by how it looks and moves, and no test, agent or standing answer can see that. `close-unit`
  refuses to close it with the line beginning `[close-unit] FEEL GATE`: nothing is ticked or committed, and
  the sign-off line to hand to the owner is printed with it. `-SkipVerify` does not skip this gate; only
  the owner's sign-off or the owner's exemption gets a `[feel]` task past it.
  - **The sign-off** is the owner's, typed at a console:
    `dad close-unit -Id <task> -Title "<short title>" -FeelReviewed -FeelNote "<what I saw>"`. It is refused
    with exit 1 on a task without the tag, on a story id, and without a note (`-FeelNote` missing, empty or
    only spaces); and with exit 3, nothing written, when input is not a console - which is what an agent's
    shell, a pipe and an unattended run are. The close that passes writes the paragraph
    `Feel-reviewed: <the note as typed>` into the commit body.
  - **The exemption** is `grades/feel-exempt.txt`, the owner's file: one task id per line with its REQUIRED
    reason after `#`, for example `T12.3   # the heading only names the tag; there is nothing to look at`.
    A line without a reason exempts nothing. An exempt task closes without the sign-off; that close prints
    a WARN naming the id and the reason, and records no feel review.
  - **Limits.** The tag is recognised ANYWHERE in the heading line, in any case, so a heading that merely
    mentions `[feel]` - a task about the tag itself - is gated too; an exemption with a reason is the way
    out. The console check stops piped input, an agent's shell and standing answers; it is a check on
    redirected input, not proof that a person typed the line. Keep double quotes out of the note: the
    commit paragraph drops them today, and a quoted phrase with a space in it can make the commit fail.
  - **The removed tag.** Taking `[feel]` out of a heading does not open the gate, because only the owner removes the tag. A task close whose heading
    in the working `docs/TASKS.md` has lost the `[feel]` that the heading of the same task at `HEAD` carries
    is refused first, with the line `[close-unit] [feel] TAG REMOVED`: exit 1, nothing ticked or committed,
    whatever the flags - `-SkipVerify` and `-FeelReviewed` included - and whether or not input is a console.
    An agent puts the tag back and tells the owner; if you are the owner and meant it, commit the edit
    yourself first (the committed heading then no longer carries the tag). A task that `HEAD` does not hold
    has nothing to compare and is not refused.
  - **What `dad doc-stats` says about the gate.** `-HumanGates` lists an open `[feel]` task and counts it
    against the WIP limit, as above. `dad doc-stats -Findings` adds four `[feel]` lines besides the
    contract one (each a WARN, none changes an exit code): a closed `[feel]` task with no recorded review -
    no commit whose subject begins `<id>: ` holds a `Feel-reviewed:` line - naming the ids and the sign-off
    line to type; the exemptions of `grades/feel-exempt.txt`, on a line of their own, with their reasons and
    the reminder that the file is the owner's; and a tag removed in an earlier commit - a heading that
    carried `[feel]` in an earlier commit of the task map and does not now; and a sign-off whose
    `Feel-host:` line (written beside `Feel-reviewed:` at close) records a hidden or non-interactive window,
    named once per task for the owner to confirm. An exempt task is not reported
    as unreviewed. Since 0.65.0 the owner clears the removed-tag line for ONE task id by writing
    `ACK-REMOVED T12.3   # reason` in `grades/feel-exempt.txt` (the reason is required; no wildcard; an ack
    for an id that was not removed is ignored). The ack is not an exemption: it is not on the exemptions
    line and `close-unit` for that id behaves as before. No kit script writes the file.
  - **How a `[feel]` unit is tagged** (since 0.64.2). taskmap-agent, which `/taskmap` runs, tags a task
    `[feel]` when its acceptance is experiential - motion, animation, "looks like", depth, mood - in any
    project kind, general or experience, and a story whose Goal is experiential gets at least one. The tag
    stands after `T<id> - `, beside `[e2e]` or `[human]`. A re-run over an existing task map tags OPEN
    tasks only and never a ticked one, and the report names every tag it added by task id. The agent
    never removes a tag and never writes `grades/feel-exempt.txt`, which are the owner's.
  - **How `/build` builds a `[feel]` unit** (since 0.64.2). ui-agent builds it, as it builds a `[ui]` task.
    `/build` then runs `dad motion-check` on the running surface and gives ux-agent the contact sheet and
    `summary.json` beside the screenshot, so the review reads the motion over time and its P1 and P2 go
    back to ui-agent. The acceptance of qa-agent runs `dad motion-check` as the end-to-end check of the
    motion. playtest-agent is spawned in any project kind, with no `docs/TEDD.md` needed, and draws the
    look-and-feel protocol from STYLE.md `## Motion`: what to watch for, for how long, at what window sizes.
  - **Where `/build` stops.** `/build` hands the owner the protocol, the path of the contact sheet and the
    COMPLETE sign-off line - `dad close-unit -Id <unit id> -Title "<short title>" -FeelReviewed -FeelNote
    "<what I saw>"`, with `-UxReviewed` added where the UX pass ran - and then stops on that unit and
    never runs `close-unit` for it, with the flag or without. The owner types the line in a terminal, or
    says what is wrong and those words go back to ui-agent. A standing answer such as "take your
    recommended option" never satisfies the gate, because it is given to a model and a model's input is
    not a console. A run that ends with open `[feel]` tasks lists them in its end-of-scope report, each
    with its sign-off line, and every exempt id with its reason.
  - **UNVERIFIED.** Exit 3 or 4 of `dad motion-check` means the frames could not be captured: the motion
    is UNVERIFIED, which is not a failed test and the build goes on, but it is never a pass. `/build`
    passes the word and the tool's message to the owner with the protocol. Exit 1 (STYLE.md says the
    surface moves and it is static) is a P1 from ux-agent and qa-agent fails the acceptance back to the builder, and exit 2 is a wrong
    call to correct and run again. No exit code closes or waives the gate, 0 included: the unit stays open
    until the console sign-off. When ux-agent reports the motion UNVERIFIED on a unit that is not tagged,
    `/build` adds `[feel]` to the heading itself and says in its output that it did and why.

### Gate evidence: did the gates fire, and what did the run cost?
Three read-mostly tools answer "were we actually protected?" with computed evidence, not narration:
- `dad gates-smoke` - deliberately PROVOKES each real gate (loop guard, ratchet/close-unit, the stop guard)
  and reports INTERCEPTED, SILENT-FAIL (the violation got through - named), or SKIP (with a reason). A gate's
  file existing is not proof it fires; this is.
- `dad gates-log -Query` - the gate-decision log. close-unit, the ratchet, both guards and the secret scanner
  append one JSON line per decision to `grades\gates-log.jsonl` (committed; reasons redacted and truncated).
  Filter with `-Gate`, `-Decision allow|block`, `-Since`, `-Last`, or `-Count`. Logging fails open: it never
  becomes a reason a gate misbehaves.
- `dad run-summary` - wall-clock, files touched, findings, gate interventions and tokens for a run, every
  figure tagged `(source: ...)`. `/build` and `/audit` print it at the end of a scope; pass `-SinceCommit` /
  `-StartTime` for an exact window, otherwise it falls back to the session pointer and says so. The tokens
  figure includes the subagents' messages (read from `<session>\subagents\agent-*.jsonl` beside the transcript,
  deduped by message id); a second `tokens by source:` line splits main from subagents, and `(no subagents
  folder: main transcript only)` in the source means only the main session was counted.
- `dad spend-log` - the single writer verb for the spend journal: it appends this session's cloud token COUNTS
  (by model and agent) to `_tmp\spend\spend-raw.jsonl`, a SCRATCH file swept with `_tmp`; `local_generate`
  calls (by server) are appended to the same file by the server. At every close `close-unit` rolls the journal
  up into one line per unit (and one per story) in the COMMITTED `grades\spend-summary.jsonl`, with an
  ESTIMATED cost from `grades\spend-prices.json`, which ships with every price `null` for the owner to fill
  (USD per million tokens; local compute counts as $0). No file holds prompt or reply text; a report on them
  is a later story.

## Migrating an existing project to the layered docs

Older projects kept everything (requirements + stories) in one `docs/DESIGN.md`. The kit now splits that into
**DESIGN.md** (contract: requirements/epics/stack), **STORIES.md** (story backlog), and **TASKS.md** (task
map). To move an existing project over - the design doc no longer has to hold the stories, which is what made
a local model loop when editing it:

1. **Reinstall** so you have the new commands/agents/templates: `install.cmd`.
2. **Lift the stories out:** `use-model.cmd oss` (new session), then `/stories migrate` - it moves each story
   from `DESIGN.md`/`TEDD.md` into `docs/STORIES.md` (tagging it to an epic) one at a time, and removes it
   from the design doc. What remains in DESIGN is the contract: goal, requirements, epics, architecture.
3. **(Optional) build the task map:** `/taskmap` shards `STORIES.md` into `docs/TASKS.md`.
4. **Refresh CLAUDE.md + missing pieces deterministically:** run `upgrade-project.cmd <projectDir>` - it
   adds `docs/STATUS.md` + `docs/RECIPES.md` if missing, git-inits with a baseline commit if needed, and
   refreshes CLAUDE.md's kit-owned sections (Modes/flow, Design docs, Proven recipes, Secrets,
   Web/grounding, Hybrid, Working agreement) while PRESERVING your Stack / Build / test / Placeholder /
   Human-in-loop. Kit sections are rewritten on every upgrade, so put your own project rules under a
   heading of your own (for example `## Project rules`); a line the refresh would drop is named in a WARN
   and copied to `_tmp\upgrade-discarded-<stamp>.md` first (a story close sweeps `_tmp` once a file is an
   hour old - move the lines out at once). Do this
   after every kit update - a stale CLAUDE.md is why local models improvise (root STATUS files, missed
   conventions). One line IS added to your Human-in-loop section when the project has none: the upgrade
   adds `- Human-gate WIP limit: 10`, so `close-unit` refuses to start a new story while more than 10 wait
   only on a task a human must do - change the number, or write `- Human-gate WIP limit: off` to decline;
   a line that is already there is never changed (new projects start at 3).

Nothing is lost: `/stories migrate` only relocates stories, and `STORIES.md`/`TASKS.md` are created fresh.

## Optional: more-proactive subagent delegation (A/B test)

**Baseline (as-is - test this first).** The `requirements-agent` / `dev-agent` / `qa-agent` team is
driven by `/build`, which explicitly orchestrates them. In `/design` and `/spec` the main session only
pulls in `doc-researcher` for lookups, and only when it decides to. On a local model, spontaneous
delegation is limited, so **`/build` is the reliable trigger** - run the kit this way to set a baseline.

**The tweak to try later.** Make the agents advertise themselves so the main session reaches for them
on its own (even outside `/build`). It's a one-phrase change to each agent's `description:` frontmatter
- the word **PROACTIVELY** is the documented nudge Claude Code uses to auto-select an agent.

- **Where:** edit the installed files at `%USERPROFILE%\.claude\agents\*.md` (or the source
  `global\agents\*.md`, then re-run `install.cmd` to re-copy them).
- **How (example, `dev-agent.md`):**
  ```
  # before
  description: Implements ONE requirement ... Use after requirements-agent, before qa-agent.
  # after
  description: Implements ONE requirement ... Use PROACTIVELY after requirements-agent, before qa-agent.
  ```
  Do the same for `requirements-agent`, `qa-agent`, `doc-researcher` (e.g. "Use PROACTIVELY before
  writing any code").
- **A/B test:** run a representative feature on the baseline agents (note how often it delegates and the
  result quality); then apply the PROACTIVELY edit, **start a new session**, run a comparable feature,
  and compare. Keep it only if delegation improves without getting noisy. On the local model the gain is
  usually modest - the explicit `/build` path stays the dependable one.

## Switching models

Five roles and one opt-in build, named here by their Local models (full table in `CHEATSHEET.md`, which also lists the optional
`gemma` and, under "Backend modes", the Anthropic model each alias takes in Cloud and Hybrid):
- **`quality` -> `qwen4-35b-a3b-cc`** - Qwen4 35B-A3B MoE. Does not fit a 16 GB card: 36 GB loaded, 65% CPU / 35% GPU; 67.7-73.8 tokens/s warm with thinking off, measured 2026-12-14 on an RTX 5080 16 GB with Ollama 0.40.22 (`docs/measurements/basalt-20261214.md`). Quality was not measured and no full loop is claimed.
- **`rebel` -> `qwen4-35b-a3b-rebel-cc`** - opt-in only: a THIRD-PARTY community upload of Qwen4 35B-A3B with its refusal behaviour reduced by weight edits (abliteration), so safety filtering is reduced. Never pulled automatically; no agent is mapped to it.
- **`dev` -> `devstral-cc`** - Devstral 24B, fits the GPU. Fast iteration coding, `/proto`, quick `/spec`; no CJK.
- **`coder` -> `qwen3.8-27b-cc`** - Qwen3.8 27B: tools, thinking, image input. About 18 GB of weights, so it partly offloads on a 16 GB card. Measured in the kit's loop on 2026-12-03: well-formed tool calls, slow on 16 GB.
- **`oss` -> `gpt-oss-20b-cc`** - MoE (~A3.6B), THE planner: `/design`, `/stories`, `/audit`. Most literal instruction-follower.
- **`fast` -> `qwen3-14b-cc`** - dense 14B, quickest, for light edits.

Switch the whole session, then start a new Claude Code session. Any of these:
```
use-model.cmd dev    (or: coder | oss | fast | quality | gemma | rebel | <any Ollama model>)
double-click  use-fast.cmd  or  use-quality.cmd       (Explorer-friendly)
powershell -File use-model.ps1 dev
```
For interactive Local work use a real `install -Local` (or `use-model`), not a per-process launch with
`--setting-sources project,local`: that recipe drops the user-level slash commands (`/proto` was "Unknown
command" when measured 2026-12-03) and, in auto mode, Bash is refused because the safety classifier gets no
answer from the local backend. Whether either holds on a real Local install is not measured.
(The built-in `/model` is Claude Code's own; the kit has never verified that it lists your Ollama models,
so `use-model` + a new session is the supported route.)

### Per-agent models (advanced)
The kit's own 19 agents are pinned for you in Cloud and Hybrid: each runs on the model the `agentModels`
table of `models.json` gives it (an alias per agent), and the installer writes that as a `model:` line into
the installed agent files. Local has no pins - every agent runs on the conversation's model. `dad doctor`
reports the pins, `use-model` does not change them, and after editing the table you re-run `install.cmd`.

A custom agent can pin its own model via frontmatter: `model: qwen3-14b-cc`. With the direct
Ollama endpoint the name passes straight through, so in principle you could give `doc-researcher`
/ `qa-agent` the fast 14B and `dev-agent` the Qwen4 model. **Caveat for 16 GB:** only one big model
fits at a time, so alternating Qwen4 (about 36 GB) with the 14B every step makes Ollama unload/reload the
big model each cycle - thrash that usually erases the benefit. Per-agent routing pays off when the
models are close in size (e.g. all 14B, or 14B + a tiny model for trivial lookups) or on a bigger
GPU. For now, prefer switching the whole session per mode with `use-model.ps1`.

## Adding a new model (the kit is model-agnostic)

Any Ollama model works. To add one:
1. **Pull it:** `ollama pull <model>` (e.g. `ollama pull devstral`). You can also pull GGUFs straight
   from Hugging Face: `ollama pull hf.co/<repo>`.
**The short way (recommended):** add one entry to `models.json` (alias, name `<x>-cc`, `from`, role,
`approxVramGb`), then run `sync-models.cmd`. It pulls the base if needed, generates the Modelfile with the
right `num_ctx`, builds the variant, and the alias immediately works with `use-model.cmd <alias>`.
Nothing else to edit - install, uninstall, `use-model` and `dad-doctor` all read the manifest.

**The manual way (what sync does for you):**
2. **Bump its context** (Ollama defaults `num_ctx` too low for the agent loop) - make a `-cc` Modelfile:
   ```
   FROM <model>
   PARAMETER num_ctx 65536
   ```
   then `ollama create <model>-cc -f <model>-cc.Modelfile`. (Drop to `32768` if memory is tight.)
3. **Add it to `models.json`** so the alias, uninstall and doctor all know about it.
4. **Switch:** `use-model.cmd <model>-cc` (or your alias) -> start a new Claude Code session.

**Sizing for 16 GB:** a model whose Q4 weights are <= ~15 GB runs fully on the GPU (fast). Bigger ones
offload to system RAM (slower - that's why the 36 GB Qwen4 runs slower than a GPU-resident model). `ollama ps` shows the split.

### Devstral - recommended Western-origin coder (already wired in)
- **Get "Devstral Small 2" (24B)** - it fits your 16 GB GPU (~14 GB at Q4). **NOT** the 123B
  "Devstral Medium / Devstral 2" (won't fit): `ollama pull devstral` (confirm "Small 2" on
  [ollama.com/library/devstral](https://ollama.com/library/devstral)).
- Build the shipped variant: `sync-models.cmd -Only dev` (install.cmd does this automatically).
- Use it: **`use-model.cmd dev`** -> new session. Apache-2.0, agentic-coding-tuned, no CJK drift.
  Good primary for `/spec` and `/build`; A/B it against `quality` (Qwen4) and `fast` (14B).

## Running BMAD on this stack (optional)

[BMAD-METHOD](https://github.com/bmad-code-org/BMAD-METHOD) is an agentic "agile AI team" framework
(Analyst / PM / Architect produce a PRD + Architecture, a Scrum Master shards them into detailed
stories, Dev/QA implement). It targets Claude Code natively and installs into `%USERPROFILE%\.claude\`
- the same place `install.ps1` puts this kit's commands/agents - so it runs offline on this stack,
right alongside the kit. This kit already mirrors its pattern in miniature; BMAD is the full version.

**Install (internet on, once):**
1. From the BMAD repo, run its installer (recent versions: `npx bmad-method install`; some ports use
   `npm run install:bmad`) and **select "Claude Code"** as the platform when prompted. It writes its
   agents/skills into `~/.claude/`. Confirm exact steps in the BMAD README - the project moves fast.
2. Start a new Claude Code session so it picks up the new agents/commands.

**Which model for which phase** (use the switchers):
- **Planning** (PRD + architecture - reasoning-heavy): `use-model.cmd oss` -> `gpt-oss-20b-cc` (MoE reasoner),
  or `use-quality.cmd` -> Qwen4 (36 GB, partly offloaded; speed measured, quality not). Keep projects small, or do heavy planning with
  cloud Claude when you have internet, then continue offline.
- **Implementation** (Dev against BMAD's detailed story files): `use-quality.cmd` -> Qwen4 is an option
  (large, offloaded; speed measured, quality not); `use-model.cmd dev` -> `devstral-cc` for fast iteration on
  well-scoped stories (BMAD embeds context per story, so the dev step often has little to reason about);
  `use-fast.cmd` (14B) for trivial ones.

**BMAD vs this kit's own commands:**
- **POCs / quick work:** the kit's `/proto` `/spec` `/build` - lighter, less ceremony. For a small job,
  start with `/proto` (see "Small job? Use `/proto`." under "The build-and-test loop").
- **Larger structured projects:** BMAD's full PRD -> architecture -> stories pipeline.
- Same machine, same offline stack. BMAD installs under its own agent/command names; if any name
  collides with the kit's (`/scaffold` `/design` `/spec` `/proto` `/build` `/assets`), the last one installed
  wins - rename one side if that happens.

## If it's slow / out of memory (16 GB VRAM)

`ollama-tuning.ps1` sets the three biggest levers (Ollama-server settings, separate from
`settings.json`; restart Ollama to apply):
- `OLLAMA_FLASH_ATTENTION=1` - faster attention, less memory (required for the next one).
- `OLLAMA_KV_CACHE_TYPE=q8_0` - shrinks the context cache so more fits on the GPU. Biggest win.
- `OLLAMA_KEEP_ALIVE=30m` - model stays resident, no reload between turns.

Still tight? Lower `numCtx` in `models.json` to `32768` and re-run `sync-models.cmd`; use a
smaller quant; `ollama ps` shows the GPU/CPU split.

## If a login screen still appears

`ANTHROPIC_AUTH_TOKEN` in the `env` block should prevent it. If a login screen still blocks you, add
`"apiKeyHelper": "<kit>\\apikey.cmd"` to `settings.json` as a fallback (expect a benign "both set"
warning at startup in that configuration).
