# DrDad Cheatsheet - Design Research Document, Agentic Development
> The design document is the contract; every mode aligns to it.

## Backend modes
The commands, agents and gates are the same in all three modes. What differs is where the agent loop runs
(Anthropic in Cloud and Hybrid, Ollama in Local) and whether a local model is available to it as a tool
(Hybrid).
- **Cloud** - the default: `install.ps1` with no flag (`-Cloud` also works). The agent loop talks to
  Anthropic. The aliases map to Anthropic models: `fast` -> Haiku 5.5; `dev`, `gemma` -> Sonnet 5.5;
  `coder`, `oss`, `quality`, `rebel` -> Opus 5.5.
- **Hybrid** - `install.ps1 -Hybrid`: the cloud loop plus the `local_generate` tool, which runs a local
  model on your GPU.
- **Local** - `install.ps1 -Local`: the loop runs on Ollama on this machine. Everything that applies only to
  it is in the last section, "Local mode (Ollama on your GPU)".

A no-flag re-run keeps an installed Local or Hybrid mode; `-Cloud` forces Cloud. `dad doctor` names the
mode when it is Cloud or Hybrid (a `mode:` line and a `backend` row); in Local it prints neither and shows
the `ANTHROPIC_BASE_URL` row with the Ollama address instead. `dad use-model <alias>` switches tier in any
mode.
Agent pins: each agent runs on the model the `agentModels` table of `models.json` gives it; the installer
writes it as a `model:` line into the installed agent files in Cloud and Hybrid. Local has no pins - every
agent runs on the conversation's model. `dad doctor` reports them, `use-model` does not change them, and
after editing the table re-run `install.cmd`.

**Hybrid on Basalt.** `install.ps1 -Hybrid -Server Basalt -BasaltDir <folder>`; never chosen automatically; the agent
loop stays Cloud and Ollama keeps embeddings and vision. The owner starts Basalt (the kit never does) with the printed
command: `Set-Location "<dir>"; .\bin\basalt.exe serve --config "<config>" --fit-max-tokens`. It holds about 12 GiB of
the card while loaded and idle. The draft is still a draft (`[LOCAL DRAFT ...]`, verified before use). Measured only on
Basalt v0.7.3 and the RTX 5080 16 GB: 275.6 tokens/s on one short reply; the config-file `fit-max-tokens` alone and an
outside-folder config with an absolute pack path worked. UNMEASURED: the key set to false, a long session near 65536
tokens, vision, pack B, `max-running` above 1, the thinking level through Claude Code, other versions and cards.
Details: README.md "Hybrid on Basalt".

**What 0.66.0 is for (R65).** 0.66.0 is measured first and wired second: a newer local model, a second local model server (Basalt) and a third harness are each measured on the owner's machine before any of them is wired in. Basalt is opt-in and used only by name; no default moves in this release; and a phase may end in a recorded "no", which is a result, not a failure. The Basalt record is `docs/measurements/basalt-20261214.md`.

**Local on Basalt.** `install.ps1 -LocalBasalt -BasaltDir <folder>` is "Local on Basalt"; plain `-Local` is Ollama. Nothing picks Basalt for you. The owner starts Basalt, never the kit: run the printed command, `Set-Location "<dir>"; .\bin\basalt.exe serve --config "<config>" --fit-max-tokens`. The window is 65536 tokens; Claude Code assumes 1M for an unknown model name and will not compact before it, so a long session meets the window first (measured 2026-12-16, `docs/measurements/basalt-local-fishtank-20261216.md`: five automatic compactions at or after the window, and 22 requests Basalt refused as too long - it never truncates; the session still finished). The thinking level through Claude Code is whatever the server uses, and the kit sets none (UNMEASURED). R34 (b) stands: Local is the weakest backend, on Basalt as on Ollama. Measured warm speed on the fixed prompt, RTX 5080 16 GB: Basalt 328-367 t/s (pack `Qwen4-35B-A3B-STQ-3.000bpw-16GB.basalt`) against Ollama 68-74 t/s (`qwen4:35b-a3b-q4_K_M`). Quality between them was NOT measured, and nothing here claims it. Kit sub-agents carried one task (T3.7) and one story (S3) to close on Basalt, graded A (`docs/measurements/basalt-local-20261217.md`, confirmed by the owner 2026-12-18); that install was a plain `install.ps1`, so it measures sub-agents on Basalt, not the `-LocalBasalt` wiring. A Basalt started without `--vision` cannot read images: the sub-agent image reads failed with `API Error: 400`, and `install.ps1 -LocalBasalt` and `dad doctor` now print a vision hint saying so; the kit does not add `--vision`, and working vision on Basalt is UNMEASURED.

**The standard and unlocked model.** Two aliases: `quality` (the standard model, the Qwen4 build) and `rebel` (the unlocked one). Switch with `dad use-model <alias>`. `rebel` is a third-party abliterated upload with reduced refusals; the kit makes no quality claim for it; it is opt-in, never chosen for you, and no agent is mapped to it. Its purpose, in the owner's words: "offline work on the owner's own lab hardware - old PCs and drives whose passwords are lost". Basalt serves it as `qwen4-rebel` beside `quality`; Ollama serves it too (`qwen4-35b-a3b-rebel-cc`).

**OpenCode (opt-in harness).** `install.ps1 -OpenCode` adds OpenCode's generated commands, agents and gate plugin; a project opts in with `new-project -OpenCode` / `upgrade-project -OpenCode` (`DAD_HOME` must be set where OpenCode starts); `uninstall` removes them. Measured only against OpenCode v2.6.7 on Windows 11; parity is partial - what is and is not at parity is in the README harness table and the list under it. One end-to-end run under the real OpenCode is on record (2026-12-24, one model: `docs/measurements/opencode-e2e-20261224.md`). Not a default.

## Modes / commands
| Command            | Does                                                        | Model           | When                          |
|--------------------|-------------------------------------------------------------|-----------------|-------------------------------|
| `/scaffold <kind>` | **Stack-agnostic** DrDad init: CLAUDE.md/.mcp.json/docs + the design doc as **DRAFT**. `kind` = general (`DESIGN.md`) or experience (`TEDD.md`); no stack chosen. `new-project.cmd <kind>` is the same. | either | starting a project |
| `/research [topic]` | **ONLINE**: decompose into questions -> web_search -> ingest_url -> `docs/sources/` + `SOURCES.md` ledger (YOU tier each source); gate = `source-stats.cmd` | **oss**/quality | before /design, when the design needs evidence |
| `/design [topic]`   | **Design-first**: stack FIRST, then requirements + epics + **contracts** (architect-agent pins formats/semantics with worked examples; `contracts` arg = just that step); NO stories/code; offers to LOCK | **oss**; **quality** for contracts | plan before building |
| `/stories [arg]`    | Manage **STORIES.md**: expand epics into stories, normalize/dedupe, `migrate` old in-doc stories out | **oss**/quality | build the story backlog |
| `/taskmap [story]` | Shard **STORIES.md** -> dependency-ordered bite-sized **task map** (`docs/TASKS.md`), reindex | **quality** | after /stories, before /build or /spec |
| `/change <summary>` | Change a LOCKED design without unlocking it: writes a proposal `docs/changes/<name>/proposal.md` (only that file); then `dad change-impact`, and the owner applies it | **oss**/quality | a requirement or contract of the LOCKED design must change |
| `/proto [idea]`    | Build-as-you-go greybox + document decisions                | **dev**         | firing from the hip           |
| `/spec [item]`     | Implement the **LOCKED** design (works a task/story)        | **dev**         | spec is ready, build it       |
| `/build [scope]`   | Per task: **dev -> qa -> `close-unit.ps1`**. Per story: **grade -> hygiene**. Scripted close-out (tick/roll-up/reindex/commit/verify) | **coder**/**quality** | hands-off build+test |
| `/assets [scope]`  | (Unity) regenerate the art/asset list from the TEDD         | either          | refresh Unity asset list      |
| `/tidy [scope]`    | hygiene-agent: lint/format + project-file & dependency integrity, re-build | **dev** | tidy/verify after changes |
| `/diagram [focus]` | Mermaid architecture view of DESIGN.md -> `docs/ARCHITECTURE.md` (offline, diagram-as-code) | either | visualize the architecture |
| `/audit [status \| recover <file>]` | Cross-doc audit (schema/traceability/DONE-rollups/grade cards), findings routed to owner agents; `status` = refresh `docs/STATUS.md`; `recover` = git triage for a mangled file | **oss**/dev | after /build scope; messy sessions |
| `/assess [project-dir] [top N]` | Reverse-engineer an EXISTING project into a grounded assessment (architecture, security, implementation, top-N issues, each cited file:line); feeds /design and /taskmap | either | scoping brownfield fixes, a re-host or a rewrite |
| `/corpus <name> [-env <env>]` | Set a knowledge corpus's directive and run a refresh cycle (validate CORPUS.md, fill gaps with you, ingest, re-index) | either | refreshing a cited knowledge corpus |
| `/document [area]` | BROWNFIELD: reverse-engineer an existing codebase into a design doc + stories, every claim cited to a real file | either | before /design on a project the kit did not create |
| `/grade [unit id]` | Grade ONE completed unit into `grades/<id>_GRADE.md` via grade-agent; empty = list DONE units with no card | either | backfilling a missing grade card |
| `/retro [apply]` | Read grade trends across all units, propose convention changes, feed them into CLAUDE.md / RECIPES.md on your approval | either | after several stories close |
| `/site [check]` | Reads `site/PROMPT.md`, writes a DRAFT `site/index.html` + `site/README.md` from the project's own documents and `docs/STYLE.md`, runs `dad site-check` and `dad motion-check`, never commits; `check` runs only the two checks | either | a project page for the owner to review |
| `/ftux <unit id>` | Drafts or extends the unit's scenario `docs/ux/<name>.ftux.md` (twelve verbs), shows it with `dad ux-run <name> -List`, hands the run to the person; never answers an `ask`, never signs off | either | before a `[feel]` task is reviewed |

Scaffold is stack-agnostic. The STACK is chosen in `/design` step 2 - EARLY - cribbed from a
profile fragment `templates/<stack>/PROFILE.md` (dotnet | web | avalonia | python | embedded | unity).
(`templates/generic/CLAUDE.md` is the always-installed base, not a stack profile.)

## The pipeline
```
/scaffold <general|experience>   (stack-agnostic: CLAUDE.md + .mcp.json + docs/ + DESIGN as DRAFT)
  ->  /research   (OPTIONAL, needs the internet: build docs/sources/ + SOURCES.md with provenance)
  ->  /design     (DESIGN: stack FIRST -> fills CLAUDE.md, then requirements + epics + contracts; offers to LOCK)
  ->  /stories    (expand epics into stories -> STORIES.md)
  ->  /taskmap (optional: shard STORIES.md into TASKS.md - bite-sized tasks + deps, indexed)
  ->  lock DESIGN, then /spec  OR  /build   (implement; works the next ready task if TASKS.md exists)
  ->  you verify (run it; report back)
(/proto is the lightweight alt to /design+/stories: co-design the DRAFT design doc, one dated decision at a time.)
```
Epics: **E0** (Foundation) and **E1** (MVP) come before any other epic - `architect-agent` lays them out in `/design` step 4; step 4c drafts `## Versioning` (scheme, version file, bump meaning, when) and you choose. `/scaffold` writes `VERSION` `0.1.0` + `CHANGELOG.md`. `/stories` refuses a feature epic while E0 or E1 is missing; `doc-stats` WARNs, never blocks. Numbered epics: forward only, never renumbered (`- E1-equivalent: E<n>`).
Release review: `/design` step 2d suggests the `Release review: REQUIRED | NOT-REQUIRED (<why>) | DONE <date>` header by project kind and you decide; on REQUIRED you name the deploy target and `deploy-agent` (online) pins current dated CI/CD guidance into `## Release decisions`, returns a boilerplate list (for E0) and a research list you approve, stops if it cannot search, and leaves secrets and pinning to `security-agent`. `doc-stats` WARNs on it; it never blocks `/build`.
First-time-use scenarios: The scenario file `docs/ux/<name>.ftux.md` is prose plus numbered steps `<n>. <verb> <arguments>` in twelve verbs (`open`, `click`, `type`, `press`, `wait`, `resize`, `reduced-motion`, `expect`, `expect-not`, `shot`, `motion`, `ask`), with optional `Unit:` and `Url:` lines first. `/ftux <unit id>` drafts or extends it for one unit and shows it with `dad ux-run <name> -List`; the agents `playtest-agent` and `ux-agent` return the scenario text and `/build` saves it. `dad ux-run <scenario>` (a path, or a bare name resolved to `docs/ux/<name>.ftux.md`) runs it: at a console it lists the steps and reads a selection, opens a visible browser, shows each step's prose and reads one typed line for each `ask`; with input or output redirected, or with `-Headless`, it runs headless and every `ask` is recorded UNANSWERED. `-List` prints the steps and starts no browser. The evidence goes to `grades/ux/<unit>/<yyyymmdd-hhmmss>/` (`run.jsonl`, `answers.md`, `summary.md`, the shots and motion folders). Exit codes: 0 ok, 1 a step failed, 2 a bad call or a scenario parse error, 3 no browser could be started, 4 the browser started but left no evidence. No result, flag or exit code of `ux-run` is a feel sign-off: it only prints the `close-unit ... -FeelReviewed` line, and the person types it at a console after looking.

Project page: `/site` reads `site/PROMPT.md` (`new-project` copies it; `dad upgrade-project` adds it when missing, never overwrites), writes a DRAFT `site/index.html` + `site/README.md` from the project's own documents and `docs/STYLE.md`, runs `dad site-check` and `dad motion-check`, and never commits; `/site check` runs only the two checks and changes nothing. `dad site-check [path]` (default `site/index.html`) applies the mechanical rules (ASCII, LF, one file, nothing leaves the page, `@media print`, a `Written against:` line, reduced motion, a motion control): exit 0 all pass, 1 a rule fails, 2 no file. `doc-stats -Findings` prints a `[site]` line when the page's `Written against:` version differs from `VERSION`; nothing regenerates the page. The look is the owner's, and no check scores it.

`/build` cost discipline: **per TASK only dev + qa run**, then `close-unit.ps1` does the bookkeeping
deterministically. **grade + hygiene run per STORY** (grade card = `grades/<story id>_GRADE.md`), which cut
per-unit agent spawns from 5-8 to 2. The grader's model comes from the `agentModels` table in `models.json`
(Cloud and Hybrid; re-run `install.cmd` after editing it - do not add `model:` to the agent file by hand, the
installer rewrites it). Local has no pins: the grader inherits the session model. (The Local note
is under "Models" in the last section.)

## Design-doc status header (gates the modes)
`/scaffold` creates DESIGN (`docs/DESIGN.md` or `docs/TEDD.md`) as `Status: DRAFT`. **Only DESIGN carries
Status**; `STORIES.md` (`/stories`) and `TASKS.md` (`/taskmap`) are working docs, editable even while LOCKED.
`docs/RECIPES.md` (created by `/scaffold`) is the proven-commands log: agents search it for shell syntax
that worked on this machine and append new successes (then reindex).
`docs/STATUS.md` (created by `/scaffold`) is the dashboard - done/next/blockers; derived: close-unit writes
the Snapshot, the orchestrator applies the librarian's narrative. Read it first when resuming; refresh
with `/audit status`.
- `Status: DRAFT`  -> `/design` and `/proto` may edit it; `/spec` will offer to lock first.
- `Status: LOCKED` -> `/spec` and `/build` implement it; the doc is read-only.
- **Flipping it:** `/design` and `/proto` set LOCKED (when ready) or unlock to DRAFT (to edit) **on your
  confirmation** - they edit the header for you. You don't have to hand-edit it.
- **Changing a LOCKED design:** `/change` writes a proposal under `docs/changes/` (active proposals; applied
  ones move to `docs/changes/archive/`) and the design stays LOCKED; the owner applies it (see the Utility table). After the apply, `/change follow-up <name>` decides each DONE story to review (rework task, or no rework and why) and each ADDED id's story; `dad doc-stats -Findings` shows a `[change]` line until then (and for an active proposal naming a missing id or with a stale `Base:`), and `close-unit` prints a WARN - never a refusal - for a unit citing an id an active proposal modifies or removes.

## Task tags and the feel sign-off
Tags in a task's heading in `docs/TASKS.md` that the gates read:
- `[e2e]` - the one task of a story whose acceptance runs the real entry point (the CLI command, the HTTP
  route, the screen).
- `[human]` - a task only a human can do (a live smoke test, a hardware check, a decision).
- `[feel]` - a task accepted by how it looks and moves, which no test can see. `close-unit` refuses to close
  it - the line begins `[close-unit] FEEL GATE`, and `-SkipVerify` does not skip it - until the owner signs
  off, or `grades/feel-exempt.txt` exempts the id WITH a reason. taskmap-agent writes `[feel]` on an open
  task whose acceptance is experiential (motion, animation, "looks like", depth, mood), and `/build` stops
  at it: it hands the owner the protocol, the contact sheet's path and the sign-off line, and never runs
  `close-unit` for that unit. `dad motion-check` exit 3 or 4 is UNVERIFIED, never a pass. GUIDE, "Motion
  and feel", has the routing.

| `close-unit` flag                              | Does                                                    |
|------------------------------------------------|---------------------------------------------------------|
| `-FeelReviewed -FeelNote "<what I saw>"`       | the OWNER's sign-off of a `[feel]` task - console only: the owner types `dad close-unit -Id <task> -Title "<short title>" -FeelReviewed -FeelNote "<what I saw>"` in a terminal. Exit 3, nothing written, when input is not a console (an agent's shell, a pipe); exit 1 on a task without the tag, on a story id, or without a note. The close writes `Feel-reviewed: <the note>` into the commit. A `[feel]` task closes on nothing else, unless `grades/feel-exempt.txt` exempts it: one task id per line, its reason REQUIRED after `#` (a line without a reason exempts nothing); that close prints a WARN and records no review |

Taking `[feel]` out of a heading does not open the gate: a task close whose heading lost the tag that `HEAD` carries is refused (`[close-unit] [feel] TAG REMOVED`, exit 1, also with `-SkipVerify` and `-FeelReviewed`). `doc-stats -Findings` reports a `[feel]` line for a closed `[feel]` task with no recorded review, for the exemptions, and for a tag removed in an earlier commit.

Limits of the feel gate: the tag counts ANYWHERE in the heading, so a heading that only mentions `[feel]` is
gated too (an exemption with a reason is the way out). The console check stops piped input and standing
answers; it is a check on redirected input, not proof that a person typed the line. Keep double quotes out
of the note: the commit paragraph drops them today, and a quoted phrase with a space in it can make the commit fail.

## MCP tools (the `local-tools` server = document search, NOT build/test)
| Tool                       | Does                                              |
|----------------------------|---------------------------------------------------|
| `index_datasheets`         | (re)build the search index                        |
| `search_datasheets "q"`    | semantic search over the project's docs           |
| `list_datasheets`          | list the corpus files                             |
| `ingest_url <url>`         | ONLINE: link first - fetch a page/PDF into `docs/sources` + reindex |
| `web_search "q"`           | ONLINE: only when you have no link; Exa when `EXA_API_KEY` is set, else says "give a link to ingest_url" |
| `describe_image <path>`    | OFFLINE-OK: read a whiteboard photo / screenshot with a local vision model (default `gemma3:4b`) -> text |
| `detect_objects <path>`    | OFFLINE-OK: WHERE things are - ONNX detector -> labels + pixel boxes (needs `LOCALTOOLS_DETECT_MODEL`) |
| `transcribe_audio <path>`  | OFFLINE-OK: recording -> timestamped text (local Whisper via uv)   |

Images dropped in `docs/` are auto-captioned into the index; audio too with `LOCALTOOLS_TRANSCRIBE_AUDIO=1`.
So a whiteboard photo becomes searchable design context.

**Build/test is via the shell** (Unity CLI / `dotnet test` / `pytest` per the project's CLAUDE.md) -
never via `local-tools`. If the model claims otherwise, it's confused - point it at CLAUDE.md's commands.

## Utility
| Command / setting                              | Does                                                    |
|------------------------------------------------|---------------------------------------------------------|
| `install.cmd`                                  | (re)install the kit globally; re-run after kit changes  |
| `reindex.cmd <docsDir>`                        | rebuild a project's index from CLI / a scheduled task   |
| `voice.cmd` (run from the project folder)      | push-to-talk voice loop: whisper STT -> `claude -p` -> TTS (needs uv) |
| `upgrade-project.cmd [dir]`                    | retrofit an existing project to the current kit (docs, git, CLAUDE.md refresh) |
| `dad-doctor.cmd [-ProjectDir x]`                | **readiness check**: prereqs, Ollama+models, server, install, project wiring |
| `source-stats.cmd [-ProjectDir x]`             | citation-integrity gate: do the design doc's [Snnn] cites resolve to real, tiered sources? |
| `api-surface.cmd [-Lookup <Type>]`             | regenerate/query .claude\API-SURFACE.md - exact signatures from the built assemblies (not committed) |
| `source-tier.cmd <ids> primary\|secondary`      | YOU set a source's tier; asks at the console and stamps `human <date>` (`-List` shows what waits and prints a typeable `dad source-tier ... secondary` line) |
| `source-stats.cmd -LockCheck`                  | may the design be LOCKED? fails while a cited source is unknown, unstamped or missing from the ledger |
| `archive-tasks.cmd -AllDone [-DryRun]`         | move the bodies of closed stories' tasks to docs\archive (headings and counts stay) |
| `doc-stats.cmd -HumanGates`                    | every open task only a human can do - a `[human]` task or a non-exempt `[feel]` one (an exempt `[feel]` task is listed apart, with its reason) - as one checklist (and the WIP limit: `- Human-gate WIP limit: N` in CLAUDE.md - an upgrade adds it at 10 when the project has none; write `off` instead of a number to decline) |
| `grade-trends.cmd [-RecordRetro -Note "..."]`  | grade trends + suggestions recurring on 3+ cards; `-RecordRetro` is the last step of /retro |
| `dad-doctor.cmd -PrunePermissions`             | list broad and one-off allow rules, ask, back up, remove (refuses when not at a console) |
| `dad change-impact <name>`                     | validate `docs/changes/<name>/proposal.md`; writes its `Base:` lines and Impact block |
| `dad change-apply <name>`                      | the OWNER, at a console: applies the proposal, re-locks, archives, one commit - all or nothing; no flag skips the question |
| `dad change-view <name>`                       | print the proposal and the design text each MODIFIED / REMOVED item replaces; read-only, writes nothing |
| `test-kit.cmd [-Only <regex>]`                 | run the kit's own test suite - the validation gate after any kit change; `-Only <regex>` runs just the cases whose name matches |
| `dad proto-check -Title "<topic>"`             | the one check a `/proto` pass ends on: build, then `Fast test:` (else `Test:`), commit `proto: <topic>`. Green = build and tests ran; yellow = the tests exited clean with no test count, or the project has no test command; it still commits and says so; red = nothing committed |
| `dad motion-check <url>`                       | does the page MOVE? `<url>` is an address or an HTML file; frames over time from ONE page load in a headless Edge or Chrome, a `contact-sheet.png` and a `summary.json` under the project's `_tmp\motion-check\` (or `-Out <dir>`). Exit 0 moving (or static where `docs/STYLE.md` declares no motion), 1 static where STYLE.md declares motion, 2 bad call, 3 no browser, 4 failed - 3 and 4 are never a pass. It says WHETHER the page moves; whether it is the right kind of motion is your look at the contact sheet |
| `dad dashboard [-ProjectDir <dir>]`            | writes `_site\dash.html`, a computed status page, regenerated and committed by every close |
| `dad-guard.cmd -Check` / `-Ack`             | stop guard: would a turn be blocked for unverified code? / accept it anyway |
| `scan-secrets.cmd [-Path x \| -Staged]`        | scan for credentials (also installed as each project's pre-commit hook) |
| `dad gates-smoke [-ProjectDir x]`              | prove the gates FIRE: provokes three gates (`loop-guard`, `ratchet-close-refusal`, `dad-guard-stop`), reports INTERCEPTED / SILENT-FAIL / SKIP for each |
| `dad gates-log -Query [-Gate g] [-Decision block] [-Last n] [-Count]` | read the gate-decision log, `grades\gates-log.jsonl` |
| `dad run-summary [-SinceCommit r] [-StartTime t]` | what a run cost: wall-clock, files, findings, gate hits, tokens - each with its source |
| `dad spend-log` | append this session's cloud token counts to _tmp\spend\spend-raw.jsonl (close-unit runs it and writes grades\spend-summary.jsonl); fill grades\spend-prices.json for a cost estimate |
| `LOCALTOOLS_AUTO_REINDEX=1` (in proj .mcp.json)| auto-refresh the index when docs change                 |
| `/mcp` (inside Claude Code)                    | check `local-tools` is connected + its tools            |

## Local mode (Ollama on your GPU)
For `install.ps1 -Local`, where the agent loop runs on Ollama on this machine; this section was written
for an RTX 5080 (16 GB of VRAM). In Cloud and Hybrid the same aliases resolve to Anthropic models (see
Backend modes).

### Models

**Keep-it-straight map (alias -> model -> use):**
- **`oss`     -> gpt-oss-20b (MoE)** - THE planner: `/design`, `/stories`, `/audit`. Most literal.
- **`dev`     -> Devstral 24B** - GPU-resident, FAST; daily iteration, `/proto`, quick `/spec`, no CJK.
- **`coder`   -> Qwen3.8 27B** - tools, thinking, image input. About 18 GB of weights, so it partly
  offloads on a 16 GB card. Measured in the kit's loop on 2026-12-03: works, slow on 16 GB.
- **`fast`    -> 14B (Qwen)** - snappy light edits.
- **`quality` -> Qwen4 35B-A3B (MoE)** - does NOT fit a 16 GB card: 36 GB loaded, 65% CPU / 35% GPU. Measured
  2026-12-14 on an RTX 5080 16 GB (62 GB RAM, Ollama 0.40.22): 67.7-73.8 tokens/s warm, thinking off
  (`docs/measurements/basalt-20261214.md`). Needs Ollama 0.40.22 or newer (`dad doctor` WARNs on older). Quality
  against other builds was NOT measured.
- **`rebel`   -> Qwen4 35B-A3B, abliterated** - opt-in only: a THIRD-PARTY community upload with its refusal
  behaviour reduced by weight edits (safety filtering reduced; Apache 2.0). Never pulled automatically,
  no agent mapped to it; same size and speed class as `quality`.

> Workflow: **gpt-oss (`oss`)** to design -> **Qwen4 (`quality`)** only if you accept its measured limits (36 GB, partly offloaded; quality not measured) ->
> drop to **Devstral (`dev`)** for fast iteration, **14B (`fast`)** for trivial edits.

Switch with the scripts below, then **start a NEW Claude Code session**. (The built-in `/model` is Claude Code's
own; the kit has never verified it lists Ollama models, so the scripts are the supported route.)

| Model (Ollama tag)     | What it is                         | Best at                          | Select with        |
|------------------------|------------------------------------|----------------------------------|--------------------|
| `qwen4-35b-a3b-cc`     | Qwen4 35B-A3B MoE: does not fit 16 GB; 36 GB loaded, 65% CPU / 35% GPU; 67.7-73.8 t/s warm, thinking off; measured 2026-12-14 on an RTX 5080 16 GB (Ollama 0.40.22) | speed and offload measured; quality not measured | `use-quality.cmd`  |
| `qwen4-35b-a3b-rebel-cc` | third-party abliterated Qwen4 35B-A3B (refusals reduced by weight edits) | opt-in only; safety filtering reduced, no agent uses it | `use-model.cmd rebel` |
| `devstral-cc`          | Devstral 24B, fits GPU (EU/Apache) | **fast** iteration, /proto, quick /spec, no CJK | `use-model.cmd dev` |
| `qwen3.8-27b-cc`       | Qwen3.8 27B, about 18 GB of weights (partly offloads on a 16 GB card) | tools + thinking + image input; measured 2026-12-03: works, slow on 16 GB | `use-model.cmd coder` |
| `gpt-oss-20b-cc`       | ~21B MoE (A3.6B), smallest reasoner | **planning** - /design, /stories, /audit | `use-model.cmd oss` |
| `gemma4-cc`            | Gemma 4 ~26B dense (partly offloads) | optional generalist; prefer `oss` for planning | `use-model.cmd gemma` |
| `qwen3-14b-cc`         | dense 14B, fully on GPU, fastest   | quick light edits                | `use-fast.cmd`     |
| any tag you built      | e.g. a custom `-cc`                | as needed                        | `use-model.cmd <name>` |

Not chat models (don't switch to these - used automatically): `nomic-embed-text` (RAG embeddings),
`gemma3:4b` (small/fast background helper).

Rule of thumb: **Qwen4 (`quality`)** is the large Local model (36 GB, partly offloaded; speed measured, quality not).
**Devstral (`dev`)** for fast GPU-resident iteration. **gpt-oss (`oss`)**
for `/design`, `/stories`, `/audit`. **14B (`fast`)** for snappy light edits.

Model per phase: **oss** (gpt-oss) for /design, /stories, /audit; **quality** (Qwen4, large, offloaded; quality not measured) is an option, not a recommendation; **dev** (Devstral) for fast /proto and iteration.

Pinning the grader in Local: not possible - Local has no pins (the `agentModels` table is applied in Cloud and
Hybrid only), so every agent, the grader included, runs on the session model. Switch the session with
`use-model` instead.

### Switching
```
use-quality.cmd          -> qwen4-35b-a3b-cc      (large, partly offloaded; 2026-12-14 RTX 5080)
use-model.cmd rebel      -> qwen4-35b-a3b-rebel-cc (opt-in: third-party abliterated Qwen4, safety filtering reduced)
use-model.cmd dev        -> devstral-cc          (fast iteration coding, /proto, quick /spec)
use-model.cmd coder      -> qwen3.8-27b-cc       (Qwen3.8 27B; measured 2026-12-03: works, slow on 16 GB)
use-model.cmd oss        -> gpt-oss-20b-cc       (planning: /design / /stories / /audit)
use-fast.cmd             -> qwen3-14b-cc          (fast / light edits)
use-model.cmd <name>     -> any Ollama tag
```
Then start a new session / reload the VS Code extension. First message after a switch pays Ollama's
model-load time; `OLLAMA_KEEP_ALIVE=30m` keeps it warm after.

### Quick decision guide
- Large Local model, speed measured only             -> **quality** Qwen4 (`use-quality.cmd`)
- Fast coding iteration / /proto                   -> **dev** Devstral (`use-model.cmd dev`)
- Design / /stories / /audit                       -> **oss** gpt-oss-20b (`use-model.cmd oss`)
- Snappy light edits                               -> **fast** 14B (`use-fast.cmd`)

### Local utilities
| Command / setting                              | Does                                                    |
|------------------------------------------------|---------------------------------------------------------|
| `sync-models.cmd [-Report\|-All\|-Only a]`     | reconcile Ollama with `models.json` (pull bases, build the `-cc` variants) |
| `ollama ps`                                    | confirm the model is on the GPU (vs CPU offload)        |
