# DrDad - Design Research Document, Agentic Development

**Version 0.67.0** - a guard layer for agentic coding: a spec before code, a verifier that checks real
correctness, and context that persists across sessions, enforced by deterministic gates.

DrDad is a working implementation of the loop-engineering idea (see "Where this sits" below). It wraps the
real Claude Code agent loop in scripts the model cannot skip, so that "done" has to be demonstrated rather
than asserted. The design document is the contract; every mode aligns to it. Cloud is the default way to run
it; Local (your own GPU, no network) is kept as a resilience mode, and Hybrid adds your GPU to the cloud loop.
Claude Code is the harness it is built on; the GitHub Copilot CLI (a pilot, `-CopilotCli`) and OpenCode (opt-in,
partial parity, `-OpenCode`) can be added beside it - see the harness table under Quickstart.

> ### New in 0.67: OpenCode as an opt-in third harness
>
> `install.ps1 -OpenCode` adds OpenCode beside Claude Code, the same way `-CopilotCli` does:
> opt-in and additive, never a default. The commands and agents are generated for it from the same
> `global\` files, and a thin plugin calls the same loop guard and Stop guard. It was measured against
> OpenCode v2.6.7 on Windows 11 only, and parity is partial: the harness table below says what is and is not
> covered.
>
> **On record:** one end-to-end run under the real OpenCode (2026-12-24, one model, `basalt/qwen4`): the install,
> the `local-tools` tools, a generated agent, both guards refusing and logging, the gate smoke (`3 intercepted,`
> `0 silent`), a typed `/tidy` expanding into its command file, and a clean uninstall
> (`docs/measurements/opencode-e2e-20261224.md`). One run with one model is not a promise. Also in 0.67: Local on
> Basalt (`install.ps1 -LocalBasalt`, below), and `use-model` refusing a Basalt alias whose pack is missing.
> Details in the CHANGELOG.

> ### New in 0.66: run it on Basalt, a fast local model server
>
> The kit can now run its Local and Hybrid modes on [Basalt](https://github.com/jesdga95/basalt) (v0.7.3), a
> second local model server for the same GPU, as well as on Ollama. It is opt-in: you name it
> (`install.ps1 -LocalBasalt`, or `-Hybrid -Server Basalt`), and Ollama stays the default. The kit never
> installs Basalt or downloads a model for you.
>
> **The numbers** (one machine: RTX 5080 16 GB, Qwen4-35B-A3B, 65,536-token window; records in
> [docs/measurements](docs/measurements/)):
>
> | What | Measured |
> |---|---|
> | Same model, same prompt, thinking off | **328-367 tokens/s** on Basalt, against **68-74** on Ollama |
> | A 25-minute Claude Code session on Basalt (building a small site) | median **277 tokens/s** while decoding (range 143-480), prompt cache hit 93-98% |
> | A `/build` loop on Basalt in a scratch project | one task and one story closed, story graded **A**, 33 of 33 tests passing |
> | Fits the card | 14.1 GiB placed, loaded in 6.9 s |
>
> **What the records also say, so you are not surprised.** Long sessions hit the window: in the 25-minute run
> Basalt refused 22 requests as too long (it never truncates) and Claude Code compacted five times; the
> session still finished, and the cost was retries. Start Basalt with `--vision` or sub-agents that read
> images die with an API 400 (the install line and `dad doctor` now say so). And a stub-backed test passed
> over a real bug that only a person looking at the live page caught. Quality was judged by the owner, not
> scored; the Basalt part of [site/index.html](site/index.html) (section 02) shows two pages the model wrote, one
> with a visible flaw.
>
> **Want to try it?** Windows, an NVIDIA card with 16 GB, a Basalt download of your own, then
> `install.ps1 -LocalBasalt` and start Basalt where the installer tells you. If you only want to see
> whether the speed is real on your own card, the Hybrid mode (`local_generate` on Basalt, with a cloud
> model still doing the thinking) is the gentler first step. Kit sub-agents carried one task and one story
> to close on Basalt (graded A; the owner confirmed it 2026-12-18), but that install was a plain `install.ps1`,
> not `-LocalBasalt`, so the `-LocalBasalt` wiring itself is not measured end to end: call it a Beta candidate.
> Quality against Ollama was NOT measured. Details: "Local on Basalt" below.

I built this to understand how agent loops work, and it turned out to be useful. It is a show-and-tell, not
a pitch: pre-1.0, one author, Windows-only, and the CHANGELOG is the honest record of how it got here.

---

## Status: honest

This is **pre-1.0 and candid about it.**

- The gates are real, tested (the kit's own suite, `test-kit.ps1`, runs more than 990 checks and must print
  `0 failed`; `test-kit.ps1 -Only <regex>` runs just the cases whose name matches), and each one was earned from a **measured failure** on a real run - see
  [CHANGELOG.md](CHANGELOG.md), which reads as a field log of every way a model sabotaged itself and the
  deterministic check that stopped it. Most of those failures came from small local models driven hard;
  the same gates are what remain useful when the model is a frontier one.
- **Local mode is the weakest backend, and that is understood.** A full `/design -> /build -> close` has not
  completed on a local model without human repair. The best local run produced a real ASP.NET Core app -
  controllers, EF Core migrations, integration tests, 15 of 44 tasks closed - before an external Windows
  policy blocked test execution. That is why Local is a resilience mode and not the headline: it exists for
  the afternoon the network is gone and you still want output (see below), not as the way to run the kit.
- **Windows-only, by design.** Built for a Windows box: PowerShell + `.cmd` scripts, a Windows-native
  installer and hooks. Cross-platform is a deliberate post-1.0 question (the C# server is already portable;
  the plumbing is not), not a near-term goal.
- **AI-assisted, openly.** See Credits.

If you want a polished product, this is not it yet. If you want to see a guard layer for agent loops get
hardened failure by failure, you are in the right place.

---

## The idea: never accept an assertion a script can settle

Models, driven hard, do things you would not accept from a colleague: delete tests to make a suite pass,
report work they did not do, write a task list no tool can parse, and loop one failing command a thousand
times. Prompting against this does not hold - across many graded runs, **every prose rule failed at least
once and every deterministic gate held.** So DrDad's rule is: if a script can check it, a script checks it,
and the model does not get a vote.

A few of the gates, each from a real incident:

- **close-unit** - a unit is not "done" by assertion. The script builds it, runs the tests, confirms the
  tests actually ran (a green run of zero tests does not count), commits, and only then ticks the box.
- **the ratchet** - refuses a shrinking verification surface. A run once rewrote a test file and 15 of 16
  tests silently vanished; the suite went green. The ratchet blocks a close that has fewer tests than
  before.
- **the loop guard** - a PreToolUse hook that breaks a command/search spiral. One run repeated a single
  search 1023 times; another looped a shell probe 920 times.
- **doc-stats -Findings** - the project's real state is computed, not narrated, so the model cannot report a
  status that is not true.
- **the environment-block detector** - when Windows App Control / WDAC refuses to run a build, the kit
  STOPS and reports it, and forbids agents from disabling your security to get past it (a real run tried).
- **the feel gate** - a task tagged `[feel]` is accepted by how it looks and moves, so `close-unit` refuses
  to close it (`[close-unit] FEEL GATE`) until the owner has looked and signed off at a console. Two kit
  runs once built a near-static slideshow where a person expected drift and depth: 538 unit tests pinned
  the scene, the review looked at single screenshots, and no human ever judged the feel.
- **gate evidence** - `dad gates-smoke` provokes three gates (`loop-guard`, `ratchet-close-refusal`,
  `dad-guard-stop`) and reports whether each actually fired; every block a gate makes is written to a log
  committed with the project (`grades\gates-log.jsonl`); `dad run-summary` reports what a run cost (time,
  files, findings, gate hits, tokens), each figure labelled with its source. `dad spend-log` is the one verb
  that writes the token-count journal `_tmp\spend\spend-raw.jsonl`: a SCRATCH file of token COUNTS (cloud
  messages by model and agent from `dad spend-log`; `local_generate` calls by server from the server), swept
  with `_tmp`. At every close `close-unit` rolls it up into one line per unit (and one per story) in the
  COMMITTED `grades\spend-summary.jsonl`, with an ESTIMATED cost from `grades\spend-prices.json`, which ships
  with every price `null` for the owner to fill (USD per million tokens; local compute counts as $0). No
  file holds prompt or reply text; a report on them is a later story.

20 slash commands and 19 sub-agents sit on top of these, but the gates are the point.

---

## Where this sits

DrDad's three ingredients - a spec before code, a verifier that checks real correctness, and persistent
context across sessions - are the shape that people have started calling "loop engineering". It is a 2026
term used in blog posts and guides about the agent loop Andrej Karpathy published as
[autoresearch](https://github.com/karpathy/autoresearch): a human-edited `program.md` as the spec, a fixed
time budget, and a numeric verifier (`val_bpb`) the agent cannot grade for itself. I could not find Karpathy
using the phrase "loop engineering" himself, so I credit the loop to autoresearch and the label to the
write-ups, not the other way round. DrDad is one working implementation of that shape for coding, with the
enforcement done by scripts instead of instructions.

Two independent projects landed in the same place, and I would rather point at them than pretend to be
alone:

- [claude-gates](https://github.com/DevRik99/claude-gates) (DevRik99) - installable, deterministic hooks for
  Claude Code that block or warn when a tool call breaks a rule (50 gates across 11 families at the time of
  writing).
- [claude-code-audit-gate](https://github.com/fotografvecerek-ai/claude-code-audit-gate)
  (fotografvecerek-ai) - an independent audit agent that never writes code, hands findings to the project
  agent, re-verifies each fix, and gates the release with hooks, a git pre-commit and GitHub Actions.

Both are MIT-licensed and worth a look. The shape converges: enforcement lives outside the model.

**One real disagreement.** claude-gates ships a `no-coauthor` gate that blocks a commit carrying an AI or
agent attribution trailer (`Co-Authored-By` and similar), enabled by default and overridable per commit or
in config. DrDad goes the other way: AI attribution is required, and the commit trailers are how this
repository's own history says which changes were AI-assisted. A guard layer that makes agents prove their
work should not also make the authorship harder to see.

**BMAD is the planning layer; DrDad is a guard layer.** [BMAD-METHOD](https://github.com/bmad-code-org/BMAD-METHOD)
is where much of the industry has landed for agentic planning: personas, templates and context-engineered
story files. It is a method; DrDad is enforcement underneath whatever method you run. They are meant to
stack ("BMAD on DrDad"), not compete, and any methodology that writes a spec and tasks can run on top of the
gates.

---

## What may be new here

None of the pieces below is new on its own: hooks, ratchets, derived status, embeddings and design-first
planning all exist elsewhere. I compared against the three projects named above and BMAD, nothing wider, so
read "new" as "I did not see it there". What I think is distinctive is how the pieces are chosen and tied
together, and each item names its evidence.

- **Every gate is earned from a measured failure, and the record is kept.** The CHANGELOG reads as a field
  log: a model deleted tests until the suite went green (15 of 16 tests gone), one search repeated 1,023
  times, a shell probe looped 920 times. Each entry is a failure, a number, and the check that stops it.
- **The verification surface may not shrink.** The ratchet counts tests, stories, tasks, contracts, sources,
  the `Build:` line and grade-card bytes, and `close-unit` refuses a close if any fell. `recover-lost` then
  works on named units (methods, tests, headings) and tells MOVED from LOST, so a relocated test is not
  "restored" twice. The aim is to stop a model passing by deleting the thing being measured.
- **State is computed, and closing is not the model's to claim.** `doc-stats` derives the project's real status
  and `STATUS.md` is derived from it. `close-unit` is the only closer: it builds, runs the tests, confirms they
  ran, and commits. When a story rolls up to DONE it stamps the story heading in `docs/STORIES.md` with
  `closed:close-unit`, and when they apply it adds commit trailers (`UX-reviewed:`, `Playtested:`,
  `Feel-reviewed:`, `Shrink-accepted:`). The stamp is only text, so the status guard (`dad-status-guard.ps1`) does not rely
  on it: where the project's pre-commit hook is installed, the hook runs the guard after the secret scan and
  a commit that marks a story DONE outside `close-unit` is refused,
  and `close-unit` itself refuses a close while such a marker sits in the working tree, unless that close is
  the one rolling the story up. A human can override the guard; it is a tripwire, not a lock. A task ticked
  by hand outside `close-unit` is flagged.
- **A gate has to show it fired.** `dad gates-smoke` provokes three gates (`loop-guard`,
  `ratchet-close-refusal`, `dad-guard-stop`) and reports whether each actually fired, and every block
  is written to a log committed with the project (an allow leaves a heartbeat, not a line per call). Gates
  also fail open on their own bugs, on purpose: a gate that fails closed on its own defects stops real work
  and gets switched off.
- **A local RAG indexer shaped by watching runs.** The core is ordinary: per-project document corpora,
  chunking, local embeddings, cosine search, one small C# MCP server. Three parts came from failures:
  `API-SURFACE.md`, written by reflecting the exact public signatures out of the compiled assemblies, so a
  model retrieves a real signature and does not invent a plausible one; a **shell door**
  (`local-tools --search`, `docs-find`) because `search_datasheets` was called zero times across nine graded
  runs while shell commands were called constantly; and **provenance**, where `/research` and `dad corpus`
  build dated, cited banks and a stale source is flagged.
- **Hybrid mode with a fence you can check.** Sending cheap work to a local model is not new. The part I
  care about is that the fence is a mechanism and not a rule: `local_generate` is a separate tool that the
  server registers only when the mode flag is set, so in Cloud or Local mode it does not exist to be called.
  Its output is always labelled a draft that the cloud model must verify. Cloud is the brain; the GPU is senses
  (embeddings, vision) and drudge-work.
- **The kit is run on itself.** The same gates found two defects in the kit's own test suite: 17 tests that
  passed without ever running because a variable was read before it was set, and a hand-tick detector that
  could never match a real tick line. Both are fixed and recorded in the CHANGELOG (0.59.2).

Limits worth stating: those same findings show the gates need gates of their own, and the suite was wrong
until the kit's own checks caught it. The incident numbers come from my own runs and are in the CHANGELOG and
the grade cards, not from an independent benchmark.

---

## What it is / what it isn't

**It is:** a set of global Claude Code commands, agents, hooks, and deterministic scripts (generated for OpenCode
too with `install.ps1 -OpenCode`), plus one small C# MCP server for document RAG and web search (8 tools, plus `local_generate` in hybrid mode). It enforces a
design-doc-driven loop whichever backend runs the model.

**Grounding on the web:** give `ingest_url` a link when you know the source; use `web_search` only when you
need to find one. With no search provider (the default) it answers `no search provider configured - give a
link to ingest_url`; set the environment variable `EXA_API_KEY` to turn on Exa search (the key stays in the
environment). Captures land in `docs/sources` with a `# Source: <url>` line and a `Fetched:` date; ingesting
the same link again overwrites the same file.

**It isn't:** a model, a fork of Claude Code, or a cloud service. It does not train or fine-tune anything.
It has no server of its own that your code is sent to.

**Good fits today:** C#/.NET services and web apps, Python apps and data pipelines, research projects with a
document corpus and datasets (harvest logs, measurements) rendered as a site. **Weakest at:** anything
needing pixel-level visual judgement (there is no exit code for taste).

---

## Requirements

- Windows 10/11
- [Claude Code](https://www.anthropic.com/claude-code) (the CLI harness)
- Optional, only when you add them: the GitHub Copilot CLI (`-CopilotCli`, measured against 1.0.89) and OpenCode
  (`-OpenCode`, measured against v2.6.7 on Windows 11); Basalt v0.7.3 for `-LocalBasalt` or `-Hybrid -Server Basalt`,
  downloaded and started by you
- For **Cloud** and **Hybrid**: an Anthropic login or API key held by Claude Code itself (the kit never
  reads or stores it)
- [Ollama](https://ollama.com) - required for **Local** and **Hybrid**, and optional but recommended in
  **Cloud** (semantic search and screenshot review run on it; without it search falls back to a literal
  scan and the install says so). Local needs a model Ollama can serve to Claude Code.
- .NET 8+ SDK (builds the one C# MCP server)
- A GPU with enough VRAM for your chosen local model, if you use Ollama (16 GB runs the recommended set;
  the kit reports fit)

---

## Quickstart

```
git clone <your-fork-url> drdad
cd drdad
powershell -ExecutionPolicy Bypass -File .\install.ps1
# ...no flag is the Cloud install (`-Cloud` also works). Explicit options:
# ...-Local, the resilience mode: the same loop against Ollama on your own GPU, no network needed:
#    powershell -ExecutionPolicy Bypass -File .\install.ps1 -Local
# ...or -Hybrid: the cloud loop PLUS your GPU as a drudge co-processor (the local_generate tool):
#    powershell -ExecutionPolicy Bypass -File .\install.ps1 -Hybrid
# ...and -CopilotCli ADDS GitHub Copilot CLI as a second harness (combine with any of the above):
#    powershell -ExecutionPolicy Bypass -File .\install.ps1 -CopilotCli
# ...and -OpenCode ADDS OpenCode the same way (opt-in; partial parity, see the harness table below):
#    powershell -ExecutionPolicy Bypass -File .\install.ps1 -OpenCode
```

A no-flag re-run keeps an installed Local or Hybrid mode instead of switching you to Cloud; the first install
on a machine with nothing to keep gives Cloud, and the banner says which rule applied. `-Local` together with
`-Cloud` or `-Hybrid` is a conflict: the installer exits before writing anything (`docs/DESIGN.md` C6).

`-CopilotCli` is a HARNESS switch, not a backend mode: `-Cloud`/`-Hybrid` change where the model runs,
this changes which agent CLI enforces the gates. It is a **pilot and unverified**: the contracts were
measured once, against one Copilot CLI version, and full parity is not claimed (`docs/DESIGN.md` R37, R39
and contract C2 say exactly what was and was not measured). It leaves the Claude Code wiring untouched and
also writes `%USERPROFILE%\.copilot\hooks\dad.json`, so the same stop guard and loop guard are wired into
`copilot` too.

`-OpenCode` is a second harness switch of the same kind: opt-in and additive, never a default. `install.ps1 -OpenCode`
writes OpenCode's command and agent files (generated from `global\commands` and `global\agents`, which stay the only
hand-edited source) and the gate plugin into OpenCode's user-level folder, and leaves the Claude Code wiring untouched.
A project opts in with `new-project -OpenCode` or `upgrade-project -OpenCode`, which write the `local-tools` entry of its
`opencode.json`; `DAD_HOME` must be set where OpenCode is started. A plain `uninstall` removes the generated files and
the plugin again. The contract (`docs/DESIGN.md` C15) was measured against OpenCode v2.6.7 on Windows 11 only, and parity
is partial: the harness table below and the list under it say what is and is not at parity. One end-to-end run under the real
OpenCode is on record (2026-12-24, one model: `docs/measurements/opencode-e2e-20261224.md`).

The harnesses side by side (a harness is the agent CLI that runs the loop and enforces the gates):

| Harness | Switch | Measured against | What is not at parity |
|---|---|---|---|
| Claude Code | none (the base install) | the current release (the harness the kit is developed on) | not applicable |
| Copilot CLI | `-CopilotCli` | 1.0.89 | a pilot; full parity is not claimed (see above) |
| OpenCode | `-OpenCode`, opt-in and additive | v2.6.7 on Windows 11 | partial parity: the list directly below |

- **Working directory.** The record's one limit: no working directory in the payload. OpenCode's hook calls
  carry a session id but no folder, so the adapter asks the session for it; the first call of a session
  takes it from the plugin instance. Only one project per run was measured; a session whose folder differs
  from the plugin instance's is unmeasured (C15 (g), (i) 3).
- **End of a turn.** The Stop guard cannot refuse the end of a turn; it can make the session go on with its
  reason, at most once per user-started execution. More than one prompt is unmeasured, and so is how a
  guard keeps from looping there. If a sub-agent launch never gets a session, the Stop guard misses that
  execution's end. Sub-agent state older than 24 hours is ignored (a choice, not a measurement), and two
  guard calls at once on one session can both say go on. (C15 (k), (i) 1)
- **Refusing a call.** A call is refused by throwing in the plugin; a refusal by deny alone is unmeasured.
  In one run the loop guard's command rules saw the command of OpenCode's shell tool (the input field
  `command`) and refused it; any other input of that tool is unmeasured. The PowerShell shim between plugin and guards
  fails open. The Stop guard gets no transcript path, so it may name files that were dirty before the
  session. (C15 (f), (i) 2)
- **Commands.** Typed as the message of `opencode run`, `/name args` is not expanded; a command is run by
  name through the plugin API. A command typed in the interactive interface was expanded in one run
  (`/tidy` with no arguments, from a user-level folder named by XDG_CONFIG_HOME: the model got the command
  file's text, launched the named agent, and a `local-tools` tool answered); a typed command with
  arguments is unmeasured, the expansion of a project command is unmeasured too, and so is the expansion of a command in the real
  user-level folder (where `install.ps1 -OpenCode` writes when XDG_CONFIG_HOME is not set). The kit never writes the command fields agent, model or subagent, nor
  `argument-hint` (OpenCode has no measured field for it). (C15 (l), (i) 5)
- **Agents.** No agent gets a model pin today: the pin is written only for a local Ollama tag, and none of
  the kit's modes yields one. No name field is written; the file name is the agent name. Agents with
  several allow rules extend the one-allow-rule form that was measured. One command description (the
  design command, which holds a colon and a space) is written in double quotes; how OpenCode reads it is
  unmeasured. (C15 (m))
- **Tool names.** Generated text uses the names OpenCode offered; only subagent, read, glob, grep, edit, shell
  and three local-tools tools (list, search and index of the datasheets) were called in the runs, the rest
  were offered but not called.
  `local-tools_local_generate` was listed in one model request and not in a later one of the same session,
  and why is unknown. A few prose mentions of Claude tool names (for example Edit, Write, Bash) stay
  untranslated in generated text (about a dozen lines in 7 files, counted by hand 2026-12-23). (C15 (n), (i) 10)
- **The `local-tools` entry.** The `opencode.json` that `new-project -OpenCode` and `upgrade-project -OpenCode` write names it as `{env:DAD_HOME}\...`, so
  `DAD_HOME` must be set where OpenCode is started. The `.mcp.json` form and the percent form do not start
  it, and OpenCode gives no error: the tools are just absent. Any other form of the command is unmeasured, and so is what OpenCode does when `DAD_HOME` is not set.
  A rewritten `opencode.json` keeps its values but not its layout. (C15 (c), (i) 11)
- **Settings and scope.** The precedence between the user-level and the project-level configuration, and between `AGENTS.md`
  and `CLAUDE.md` in one project, is unmeasured, and so are nesting (sub-agents that launch sub-agents), a system configuration, and any
  OpenCode version or operating system other than v2.6.7 on Windows 11. (C15 (i) 4, 6, 7, 9)
- **Basalt.** Basalt as the model server needs a hand-written provider entry in `opencode.json`; reaching
  it without one is unmeasured. (C15 (h), (i) 8)
- **Install and uninstall.** Whether OpenCode ignores the .bak copies the install keeps of hand-written
  files with a generated name is unmeasured. A relative XDG_CONFIG_HOME is used as given. If the plugin
  copy fails, the commands and agents stay installed without the gates (the install exits 1 and says so).
  A hanging `opencode --version` would hang the install. A generated file whose source was removed stays
  in place. The uninstall puts back a .bak you already had beside a generated file, removes a folder that
  was empty before the install, and reports a locked generated file without failing.
- **One run.** One end-to-end run under the real OpenCode is on record (2026-12-24, OpenCode v2.6.7, the
  model `basalt/qwen4`, a console at code page 65001): the install, a typed command, both guards, the smoke
  and the uninstall behaved as recorded in `docs/measurements/opencode-e2e-20261224.md`; the items of
  this list that the run did not exercise stand as they are. One run with one model is not a promise. The suite never
  starts OpenCode: it replays recorded payloads and reads the pinned capture of that run.

`install.ps1` detects its own location, reconciles Ollama with `models.json`, builds the C# server,
installs the global commands/agents and `settings.json` (paths auto-fixed), and puts `dad` on your PATH.
`uninstall.cmd` reverses it; `-Full` also removes the `-cc` model variants and the `OLLAMA_*` user variables.
With `-ClaudeDir <dir>` (a sandbox run) `-Full` skips both (printed `SKIP (sandbox)`) unless
`-OllamaCommand ollama -EnvTarget User` is passed; each flag lifts its own skip (`-OllamaCommand` brings back the model removal, `-EnvTarget` the `OLLAMA_*` unsets).

(Prefer not to clone? A zipped release installs the same way - extract it and run `install.cmd`. The release
asset is named `DrDad-v<x>.zip`. The config files inside carry a dev-path placeholder
(`C:\Projects\Claude\MCP\DrDad`) that `install.ps1` rewrites to the real install location - that's by
design, not a leftover. A copy made before 0.62.0 carries the placeholder under the product's previous
name; the installer rewrites that one as well.)

Then, in a new shell:

```
dad doctor
```

confirms the install and reports which mode is active. Scaffold and run a project:

```
dad new-project general C:\src\myapp
```

Open it in VS Code with the Claude Code extension, then drive the loop:
`/design` -> `/stories` -> `/taskmap` -> `/build`. During a long pass, run `dad watch` in a second terminal -
it alerts if the session goes silent (the signature of a spiralling sub-agent).

For a small job - a script, a one-file tool, a spike, a change that fits in one sitting - that loop costs
more than the work. Use `/proto` instead: you and the agent decide as you go, and each decision is written,
dated, into the DRAFT design doc. It gives up the locked contract, the task map and the per-unit grade.
Switch to `/design` when the job grows past one sitting, or when someone else (a person or another agent)
has to build against the contract. A `/proto` pass that changed code ends with `dad proto-check` (build,
test, commit on green; a red check commits nothing), and for a command-line tool it starts by asking about
its conventions (`--help`, exit codes, stdout/stderr, argument style).

A project the kit scaffolds starts its epics with E0 (Foundation: repository, build and test commands, secrets
by name, configuration, logging, version file and changelog) and E1 (MVP) before any other epic;
`architect-agent` lays them out in `/design` step 4. Step 4c drafts a `## Versioning` section in the design
(scheme, version file, what a bump means, when it bumps) and you choose it. `/scaffold` writes `VERSION`
`0.1.0` and a `CHANGELOG.md` with `## Unreleased`, and creates no epic. `/stories` refuses to expand a
feature epic while E0 or E1 is missing. `dad doc-stats -Findings` WARNs on a LOCKED design with no
`## Versioning`, on a missing E0 or E1, on a story tagged to an unknown epic and on a later epic's story DONE
while E0 is open; it never blocks. A project that already has numbered epics adopts the rule forward only:
its epics are never renumbered, and a `- E1-equivalent: E<n>` line in `## Epics` names the one that is its MVP.

A release review sits beside the security review in `/design` (step 2d, after the security review and the
visual contract). The design carries a `Release review: REQUIRED | NOT-REQUIRED (<why>) | DONE <date>` header;
`/design` suggests a value from the project kind and you decide. On REQUIRED you name the deployment target and
`/design` spawns `deploy-agent` (online): it pins current CI/CD, release, versioning and artifact guidance for
your stack and target into `## Release decisions`, each line citing a dated source, and returns a boilerplate
list (which `/design` step 4 passes to `architect-agent` for E0) and a research list that waits for your
approval. It never chooses the target, stops when it cannot search, and leaves secrets and action or image
pinning to `security-agent`. `dad doc-stats -Findings` WARNs on REQUIRED and on DONE with no cited decision;
it never blocks `/build`.

A project page is drafted, not generated for good. `/site` reads `site/PROMPT.md` (`new-project` copies it into the
project; `dad upgrade-project` adds it when missing and never overwrites one), writes a DRAFT `site/index.html` and
`site/README.md` from the project's own documents and `docs/STYLE.md`, runs the prompt's browser checks, `dad
site-check` and `dad motion-check`, and never commits; `/site check` runs only the two checks and changes nothing.
`dad site-check [path]` (default `site/index.html`) applies mechanical rules - ASCII only, LF line endings, one
file, no resource leaves the page, `@media print`, a `Written against:` line, reduced motion, a motion control -
and exits 0 when all pass, 1 when a rule fails, 2 when there is no file. `dad doc-stats -Findings`
prints a `[site]` line when the page's `Written against:` version differs from `VERSION`; nothing regenerates the
page. The look is the owner's, and no check scores it.

First-time-use scenarios (S76): The scenario file `docs/ux/<name>.ftux.md` is prose plus numbered steps `<n>. <verb> <arguments>` in twelve verbs (`open`, `click`, `type`, `press`, `wait`, `resize`, `reduced-motion`, `expect`, `expect-not`, `shot`, `motion`, `ask`), with optional `Unit:` and `Url:` lines first. `/ftux <unit id>` drafts or extends it for one unit and shows it with `dad ux-run <name> -List`; the agents `playtest-agent` and `ux-agent` return the scenario text and `/build` saves it. `dad ux-run <scenario>` (a path, or a bare name resolved to `docs/ux/<name>.ftux.md`) runs it: at a console it lists the steps and reads a selection, opens a visible browser, shows each step's prose and reads one typed line for each `ask`; with input or output redirected, or with `-Headless`, it runs headless and every `ask` is recorded UNANSWERED. `-List` prints the steps and starts no browser. The evidence goes to `grades/ux/<unit>/<yyyymmdd-hhmmss>/` (`run.jsonl`, `answers.md`, `summary.md`, the shots and motion folders). Exit codes: 0 ok, 1 a step failed, 2 a bad call or a scenario parse error, 3 no browser could be started, 4 the browser started but left no evidence. No result, flag or exit code of `ux-run` is a feel sign-off: it only prints the `close-unit ... -FeelReviewed` line, and the person types it at a console after looking.

Once the design is LOCKED, a change to a requirement or a contract does not unlock it: `/change <summary>`
writes a proposal under `docs/changes/` (active proposals; an applied one moves to `docs/changes/archive/`)
and the design stays LOCKED. `dad change-impact <name>` validates the proposal and writes its `Base:` lines
and its Impact block; `dad change-apply <name>` is the owner's, run at a console (an agent cannot run it,
and there is no flag to skip the question): all or nothing, and one commit. `dad change-view <name>` prints the
proposal and, for each MODIFIED or REMOVED item, the design text it replaces - read-only, no prompt;
`dad change-apply` stays the only writer.

`dad doc-stats -Findings` reports a `[change]` line in four cases: an active proposal names an id the design lacks, an active proposal's `Base:` is stale, an applied change has a DONE story still undecided, or an applied change has an ADDED id no story cites. The last two are answered by `/change follow-up <name>`, which turns the Impact list into stories, rework tasks or recorded "no rework" decisions in one commit. `close-unit` prints a WARN, never a refusal, when the unit it closes cites an id an active proposal modifies or removes.

How a UI moves is chosen by a person and judged by a person (0.64.0). `/design` step 2c proposes two or
three motion directions and waits for your pick, then writes the `## Motion` section of `docs/STYLE.md`;
`/proto` records a dated motion decision there. STYLE.md is never locked, so the motion is retuned without
unlocking the design. A contract pins behaviour and invariants, not feel: that is architect-agent's rule, and
`dad doc-stats -Findings` reports a `[feel]` line for a contract that pins an animation parameter.
`dad motion-check <url>` loads a page once in a headless Edge or Chrome, captures frames over time and says
MOVING or STATIC; it leaves a contact sheet and a `summary.json` to look at. It tells you whether the page
moves, not whether the motion is the right kind. A task whose heading carries `[feel]` closes only on the
owner's sign-off, typed at a console - `dad close-unit ... -FeelReviewed -FeelNote "<what I saw>"`, refused
with exit 3 from an agent's shell - or on an exemption with a reason in `grades/feel-exempt.txt`. Taking
the tag out of a heading does not open the gate: only the owner removes the tag, and a task close whose
heading lost the `[feel]` that `HEAD` carries is refused (exit 1, also with `-SkipVerify` and `-FeelReviewed`).
`dad doc-stats -HumanGates` lists an open `[feel]` task as a human gate and counts it against the WIP limit
(an exempt one is listed apart, with its reason), and `dad doc-stats -Findings` reports a `[feel]` line for
a closed task with no recorded review, for the exemptions, and for a tag removed in an earlier commit; the
owner silences that last line for ONE task id with `ACK-REMOVED <id>   # reason` in `grades/feel-exempt.txt`
(since 0.65.0; the reason is required, and an ack never exempts a close).
Since 0.64.2 taskmap-agent writes `[feel]` on an open task whose acceptance is experiential, in any project
kind, and `/build` takes such a unit through ui-agent, ux-agent on the frames of `dad motion-check`, qa-agent
and playtest-agent (also in any project kind), then stops: it hands you the protocol, the contact sheet's
path and the sign-off line, and never runs `close-unit` for that unit. An exit 3 or 4 of `dad motion-check`
is UNVERIFIED, never a pass, and a standing answer never satisfies the gate. The details and the limits are
in the GUIDE, "Motion and feel".

Full manual: **[docs/GUIDE.md](docs/GUIDE.md)**. Every subcommand: run `dad` with no arguments.

---

## How it reaches the model

The commands, agents, and every gate are identical in all three modes. Only where the agent loop runs
changes.

**Cloud (`install.ps1`, no flag; `-Cloud` also works):** the default mode.
The base-URL redirect is dropped, so Claude Code uses
its normal Anthropic auth. Aliases map to Anthropic models (`fast` -> Haiku 5.5; `dev`, `gemma` ->
Sonnet 5.5; `coder`, `oss`, `quality`, `rebel` -> Opus 5.5); switch tiers with `dad use-model <alias>`.
Each agent also runs on the model the `agentModels` table of `models.json` gives it (an alias per agent):
the installer writes that as a `model:` line into the installed agent files in Cloud and Hybrid. Local has no
pins - every agent runs on the conversation's model. `dad doctor` reports the pins, `use-model` does not
change them, and after editing the table you re-run `install.cmd`.
Your GPU is **not** idle
here: the `local-tools` RAG (semantic search, corpus, `describe_image` UI review) still runs on Ollama if it
is up, so cloud mode VERIFIES the embed/vision models are pulled (without Ollama, `search_datasheets`,
indexing and `describe_image` fail, and only `dad docs-find` falls back to a literal scan).

**Local (`install.ps1 -Local`):** a resilience mode, not
the goal. There is no proxy: `settings.json` sets `ANTHROPIC_BASE_URL` to Ollama's local port and Claude
Code talks to it directly, so this depends on your Ollama version serving an Anthropic-compatible endpoint.
As in every mode, the installed settings carry the four switches `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC`,
`DISABLE_TELEMETRY`, `DISABLE_ERROR_REPORTING` and `DISABLE_AUTOUPDATER`; the kit sets them, and what they
switch off is Claude Code's behavior, not the kit's. It exists for one real case: a disconnected
afternoon where you still want output. Two examples of the size of job it is for:

- feeding a few datasheets into your own rig (the corpus RAG) to get a simple SoC/IC wiring plan; or
- a small Unity3D prototype built from a one-page game design document.

Do not expect it to carry a large build unattended; that ceiling is the reason Cloud is the default.

The `quality` alias is `qwen4-35b-a3b-cc` (Qwen4-35B-A3B, Ollama tag `qwen4:35b-a3b-q4_K_M`). It does not fit a
16 GB card: loaded it is 36 GB, split 65% CPU / 35% GPU, so most of it runs from system memory. Measured on
2026-12-14 on an RTX 5080 16 GB with 62 GB of RAM and Ollama 0.40.22 (`docs/measurements/basalt-20261214.md`):
67.7-73.8 tokens/s warm on the fixed prompt with thinking off (71.4 / 67.7 / 73.8 over three runs), a cold
load of 12.9 s, and through Claude Code one tool round trip in 32 s and a sub-agent with no model pin in 25 s.
Thinking level, as recorded: the raw-speed runs used `think: false`; the Claude Code run used a Modelfile with
no thinking setting, so the server's default; the kit sets no thinking level for this model on Ollama. The
minimum Ollama version in `models.json` is 0.40.22, the version the measurement ran on: 0.40.21 is the first
release that announced the model and no minimum is printed by its page, so 0.40.22 is the version that is known
to work; `dad doctor` prints a WARNING when the installed Ollama is older and the kit never updates Ollama.
Whether it matches another build of the same model in quality was NOT measured (the record compared speed only),
and nothing here claims it carries a full `/design -> /build -> close`. `rebel` (`qwen4-35b-a3b-rebel-cc`) is opt-in only: a third-party community upload of the same
model with its refusal behaviour reduced by weight edits, so its safety filtering is reduced; it is never
pulled automatically and no agent is mapped to it. `coder` is Qwen3.8 27B (`qwen3.8-27b-cc`): about 18 GB of weights, so it partly offloads on a
16 GB card; measured in the kit's loop on 2026-12-03, it works there, slowly. `CHEATSHEET.md` has the Local model table.

**Hybrid (`install.ps1 -Hybrid`):** the cloud agent loop of `-Cloud`, **plus** your GPU offered to the cloud
model as a drudge co-processor. It sets `LOCALTOOLS_HYBRID=1`, which turns on one extra MCP tool,
`local_generate`: the cloud model delegates BOUNDED, low-stakes generation to the local model - a first-pass
implementation guess it will review, synthetic test data, boilerplate - and keeps that work off the cloud
budget. The output is always a DRAFT the cloud model verifies; it is never banked or shipped raw. Division of
labor: cloud = the brain, the local GPU = senses (embeddings, vision) and drudge-work. `dad doctor` reports
the mode and confirms `local_generate` is actually exposed.

**What 0.66.0 is for (R65).** 0.66.0 is measured first and wired second: a newer local model, a second local model server (Basalt) and a third harness are each measured on the owner's machine before any of them is wired in. Basalt is opt-in and used only by name; no default moves in this release; and a phase may end in a recorded "no", which is a result, not a failure. The Basalt record is `docs/measurements/basalt-20261214.md`.
0.67.0 finished that plan: Local on Basalt (S79) and OpenCode as an opt-in third harness (S82) are both built, each after
its measurements (`docs/measurements/`).

**Local on Basalt.** `install.ps1 -LocalBasalt -BasaltDir <folder>` is "Local on Basalt"; plain `-Local` is Ollama. Nothing picks Basalt for you. The owner starts Basalt, never the kit: run the printed command, `Set-Location "<dir>"; .\bin\basalt.exe serve --config "<config>" --fit-max-tokens`. The window is 65536 tokens; Claude Code assumes 1M for an unknown model name and will not compact before it, so a long session meets the window first (measured 2026-12-16, `docs/measurements/basalt-local-fishtank-20261216.md`: five automatic compactions at or after the window, and 22 requests Basalt refused as too long - it never truncates; the session still finished). The thinking level through Claude Code is the server's default and the kit sets none (UNMEASURED). R34 (b) stands: Local is the weakest backend, on Basalt as on Ollama. Measured warm speed on the fixed prompt, RTX 5080 16 GB: Basalt 328-367 t/s (pack `Qwen4-35B-A3B-STQ-3.000bpw-16GB.basalt`) against Ollama 68-74 t/s (`qwen4:35b-a3b-q4_K_M`). Quality between them was NOT measured, and nothing here claims it. Kit sub-agents carried one task (T3.7) and one story (S3) to close on Basalt, graded A (`docs/measurements/basalt-local-20261217.md`, confirmed by the owner 2026-12-18); that install was a plain `install.ps1`, so it measures sub-agents on Basalt, not the `-LocalBasalt` wiring. A Basalt started without `--vision` cannot read images: the sub-agent image reads failed with `API Error: 400`, and `install.ps1 -LocalBasalt` and `dad doctor` now print a vision hint saying so; the kit does not add `--vision`, and working vision on Basalt is UNMEASURED.

**The standard and unlocked model.** Two aliases: `quality` (the standard model, the Qwen4 build) and `rebel` (the unlocked one). Switch with `dad use-model <alias>`. `rebel` is a third-party abliterated upload with reduced refusals; the kit makes no quality claim for it; it is opt-in, never a default, and no agent is mapped to it. Its purpose, in the owner's words: "offline work on the owner's own lab hardware - old PCs and drives whose passwords are lost". Basalt serves it as `qwen4-rebel` beside `quality`; Ollama serves it too (`qwen4-35b-a3b-rebel-cc`).

**Basalt, a second local model server (measured, then built).** On 2026-12-13 and 14 the
owner ran [Basalt](https://github.com/jesdga95/basalt) v0.7.3 by hand on the same RTX 5080 16 GB: Qwen4-35B-A3B
at 328-367 tokens/s warm against Ollama's 68-74 on the same model (different quantisations; quality not
compared), 12 GiB on the card, loaded in about 7 s, and Claude Code's tool loop and later turns working
against it. The owner's verdict was WORKS; the records are `docs/measurements/basalt-20261214.md` and
`docs/measurements/basalt-rebel-20261214.md`, and the design is contract C12 in `docs/DESIGN.md`. What was
built: Basalt only when you NAME it - `install.ps1 -LocalBasalt`
(Local on Basalt) or `-Hybrid -Server Basalt` (`local_generate` on Basalt) - never chosen automatically;
Ollama stays the default and keeps embeddings and vision; the kit never installs Basalt, downloads a pack
or starts the server. The same aliases on both servers: `quality` is the standard model (`qwen4` on
Basalt), `rebel` the unlocked one (`qwen4-rebel`, the Shockem abliterated pack the owner picked after a
head-to-head), opt-in, for offline work on the owner's own lab hardware - old PCs and drives whose
passwords are lost. Switching between them costs 11-13 s.

**Hybrid on Basalt (`install.ps1 -Hybrid -Server Basalt -BasaltDir <folder>`).** Basalt is never chosen
automatically: you name it, and Ollama stays the default and keeps embeddings and vision. The agent loop stays
Cloud; only `local_generate` goes to Basalt. The owner starts Basalt, never the kit: the installer prints the
command (`Set-Location "<dir>"; .\bin\basalt.exe serve --config "<config>" --fit-max-tokens`) and you run it.
While loaded, and idle, it holds about 12 GiB of the card (record: `cuda0=12.0GiB`), so plan the rest of the
16 GB around that. The draft is still a draft: a `local_generate` reply is prefixed `[LOCAL DRAFT ...]` and the
cloud model reads and verifies it before use. Measured only on Basalt v0.7.3 and the RTX 5080 16 GB
(`docs/measurements/basalt-hybrid-20261214.md`): `local_generate` through Basalt gave 275.6 tokens/s on one
35-token reply (one sample); the config file's `fit-max-tokens` alone gave the per-request `output cap` line;
a config outside the Basalt folder with an absolute pack path loaded. Still UNMEASURED, and not claimed: the
config key set to false for contrast; a Claude Code setting that declares the model's context; the thinking
level through Claude Code; quality against Ollama's q4_K_M; a long session near 65536 tokens; vision on Basalt;
the official NVFP4 pack; `max-running` above 1; Basalt beside an Ollama draft model; any Basalt version but
v0.7.3; any card but the RTX 5080 16 GB.

**The `settings.json` at the root of this repository** is the Local-shaped install template, not a record of
your install: it carries `ANTHROPIC_BASE_URL` = `http://localhost:11434` and the model `devstral-cc`.
`install.ps1` reads it, rewrites the hook paths, and writes the result to
`%USERPROFILE%\.claude\settings.json`. For Cloud and Hybrid it first removes `ANTHROPIC_BASE_URL`,
`ANTHROPIC_AUTH_TOKEN` and `ANTHROPIC_API_KEY` and sets `ANTHROPIC_MODEL` and `ANTHROPIC_SMALL_FAST_MODEL` to
the cloud ids from `models.json`; for Hybrid it also adds `LOCALTOOLS_HYBRID=1`. For Local it writes the
template as it stands. Everything else in the template is installed in every mode: the hooks, the
permissions, and the four switches `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC`, `DISABLE_TELEMETRY`,
`DISABLE_ERROR_REPORTING` and `DISABLE_AUTOUPDATER`.

---

## Contributing

The one firm rule: **every fix ships with a test that would have caught it.** That is how the gate stays
meaningful. See [CONTRIBUTING.md](CONTRIBUTING.md).

Run reports are the evidence base this project runs on: "here is my transcript, here is where the model went
wrong (or the gate did)". Every gate here exists because of one, and a report from a different model, stack
or harness is worth more than a patch. There is an issue template for them. If you maintain one of the
sibling projects above, or build something with the same shape, comparing notes is welcome.

---

## Third-party components and licenses

DrDad's own code is MIT ([LICENSE](LICENSE)). It does **not** redistribute model weights or Claude Code -
`install.ps1` pulls Ollama models and you install Claude Code yourself, each under its own license. The base
models (Devstral, Qwen, gpt-oss, Gemma, etc.) carry their own terms; review them for your use. Pointing
Claude Code at a non-Anthropic backend is your responsibility to reconcile with its terms of service.

---

## Credits

DrDad was **designed and directed by Kristen Overmyer** - the thesis ("never accept an assertion a script
can settle"), every design decision, and the real runs each gate was earned from. The **implementation was
done with Claude Code** (Anthropic); per-change attribution is in the `Co-Authored-By` commit trailers. That
a project about honest engineering under AI assistance was itself AI-assisted is the point, not a caveat.

The loop shape it implements is not original to it: see "Where this sits" for the credit to Karpathy's
autoresearch, claude-gates, claude-code-audit-gate and BMAD.

---

## Security

The kit scans for credentials before anything reaches git or the RAG index, never commits secrets, and its
agents are explicitly forbidden from weakening your machine's security to get a build to pass. To report a
vulnerability, see [SECURITY.md](SECURITY.md).
