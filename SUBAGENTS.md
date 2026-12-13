# Subagents - your biggest context-window multiplier

A subagent is a *separate* Claude Code instance the main agent spawns to do a focused
job. It has its **own context window**, does its work, and returns only a short summary.
So it can read 10 files or search a datasheet 20 times and hand back 200 tokens - your
main session's context stays clean. In Local mode, where a local model's window is 64K, this is
the single most effective mitigation; in Cloud and Hybrid the main session runs on an Anthropic
model with a larger window, and delegating still keeps it lean.

## Two ways to use them

### 1. Built-in agents (no setup) - just ask
In the Claude Code panel, phrase the task so it delegates:
- "Use a subagent to find every place GPIO is configured and summarize the pin usage."
- "Explore the repo with a subagent and report the build/test setup, don't dump files."

Built-in types include **Explore** (read-only search), **general-purpose** (multi-step
research), and **Plan** (design a plan). The main agent picks one and only the summary
comes back.

### 2. Custom agents (reusable, scoped) - define once
Markdown files with YAML frontmatter + a system prompt, in `%USERPROFILE%\.claude\agents\`
(global) or `.claude/agents/` (per-project). **This kit installs 19 globally** via
`install.ps1` (source in `global/agents/`):

- `architect-agent` - hunts underspecified contracts in the design and pins each one, with a worked
  example, into DESIGN after a human-approved decision. Via /design.
- `codebase-analyst` - reverse-engineers an existing codebase into a cited assessment (architecture map,
  security assessment, top issues) in docs/ASSESSMENT.md. Via /assess.
- `corpus-agent` - builds and refreshes one knowledge corpus from its CORPUS.md directive. Via /corpus.
- `dev-agent` - implements one self-contained story in the project's language/stack.
- `deploy-agent` - for the chosen stack and the owner's deployment target, finds the current CI/CD, release,
  versioning and environment guidance and pins it as cited decisions in the design doc. Online. Via /design.
- `doc-researcher` - looks up exact facts in the project's indexed docs. Use before implementing.
- `grade-agent` - grades a completed story against its intent and the project's standards and writes the
  report card; does not edit code.
- `hygiene-agent` - runs the formatter/linter, keeps project files in sync with the files on disk, and
  checks that dependencies are declared, restored and used.
- `librarian-agent` - audits cross-document consistency and returns findings tagged with who fixes them;
  composes the narrative of docs/STATUS.md for the orchestrator to apply (close-unit writes its Snapshot);
  triages git recovery for a mangled file. Via /audit.
- `playtest-agent` - for one just-built interactive unit in an experience project, produces a playtest
  protocol; the verdict is the human's.
- `qa-agent` - verifies one implemented requirement against its acceptance test; reports PASS/FAIL.
- `requirements-agent` - fleshes the next story into one self-contained unit for the dev-agent; used when
  there is no task map (or in PROTO mode).
- `research-agent` - answers one research question from the web and captures the sources, with
  provenance, into docs/sources/ and docs/SOURCES.md. Online. Via /research.
- `scribe-agent` - manages STORIES.md: expands DESIGN epics into stories, normalizes, migrates. Via /stories.
- `security-agent` - for the chosen stack, finds the current conventions, libraries and security guidance
  and pins them as cited decisions in the design doc. Online. Via /design.
- `survey-agent` - surveys one area of an existing codebase and returns what it does, every claim cited to
  file:line. Read-only. Via /document.
- `taskmap-agent` - decomposes STORIES.md into a dependency-ordered map of small, self-contained tasks and
  writes docs/TASKS.md. Via /taskmap.
- `ui-agent` - implements one unit of user interface (web / mobile-web) and verifies it by behaviour and
  accessibility; used instead of dev-agent for units with a visible surface.
- `ux-agent` - reviews one just-built visible surface for usability and returns prioritized suggestions
  for ui-agent to apply; does not edit.

Example shape:

```markdown
---
name: doc-researcher
description: Cited lookups from the indexed docs (TEDD/datasheets). Use before implementing.
tools: Read, Grep, mcp__local-tools__search_datasheets, mcp__local-tools__list_datasheets
---
System prompt goes here...
```

- `name` - how you invoke it ("use the doc-researcher"). Under the hood every custom agent is launched via
  the **Task tool** with `subagent_type` = this name. Agents are NOT skills - a model that calls the Skill
  tool with an agent name gets "Unknown skill" (smaller local models make this mistake; the kit's commands
  now say the tool explicitly).
- `description` - when the main agent should reach for it automatically.
- `tools` - *optional* allow-list. Omit to inherit all tools. MCP tools are named
  `mcp__<server>__<tool>`; our server is `local-tools`, so e.g. `mcp__local-tools__search_datasheets`.
- `model` - *optional*. Pins this agent to a model. In Local the value is an Ollama tag (e.g.
  `model: qwen3-14b-cc`) and the name passes straight through to the Ollama endpoint. In Cloud and Hybrid
  the loop runs on Anthropic and the kit's aliases resolve to Anthropic models (`CHEATSHEET.md`, "Backend
  modes"), so the `-cc` tags and the caveat that follows are Local only. Local caveat on 16 GB of VRAM:
  mixing a big model (Qwen4) with a small one across agents makes Ollama swap models in/out each hand-off -
  see "Per-agent models" in `docs/GUIDE.md`. Often simpler to switch the whole session with `use-model.ps1`.

### 3. Orchestrated (the `/build` command)
The orchestrator is the **main session**, not a nested agent (subagents don't call each other).
`/build` tells it to relay, per task: dev-agent (for a `[ui]` task, ui-agent in its place, then ux-agent)
-> qa-agent -> `close-unit`; per story: grade-agent -> hygiene-agent -> `close-unit -RequireGrade`. requirements-agent
runs only when the project has no task map.

## Why this matters for your build loop

Pattern that keeps context lean while building:
1. Main agent owns the requirements + the code it's writing.
2. It delegates **lookups** ("what's the spec for X?") to `doc-researcher`, which burns *its*
   context searching the docs and returns just the answer.
3. It delegates **exploration** ("where is the init code?") to Explore.

The main agent stays focused on writing and testing, not on holding 300 pages of doc.

## Index discipline (every agent follows this)

The `local-tools` server keeps a searchable index of the project's docs (`<docs>/.index/chunks.json`),
and `search_datasheets` reads it fresh from disk on every call. Two rules the agents bake in:

1. **Read via the index.** Prefer `search_datasheets` / the `doc-researcher` over reading whole docs -
   it returns just the relevant passage and keeps each agent's small context window lean.
2. **Reindex after you change docs.** Any agent/command that writes to the docs corpus (a design doc,
   TEDD, ASSETS, ingested page) reindexes right after - `index_datasheets` (in-session, no path) or
   `reindex.cmd <docsDir>` (CLI) - so the NEXT agent's search sees the update, not a stale copy.
   `/design`, `/proto`, `/build`, `/assets`, `/taskmap`, `/stories`, the taskmap-agent, the scribe-agent, the requirements-agent, and the dev-agent all do this;
   read-only agents (`doc-researcher`, `qa-agent`, `grade-agent`) and the code-only `hygiene-agent` just
   search (`grade-agent` writes only its `grades/<id>_GRADE.md` report card, which lives outside `docs/`).
   (`ingest_url` reindexes itself; `LOCALTOOLS_AUTO_REINDEX=1` also auto-refreshes on staleness.)
