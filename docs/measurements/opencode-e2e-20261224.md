# OpenCode end-to-end run (S82 T82.10, contract C15)

This record lists observations and gives no verdict. Each phase is one headless run in a scratch project made by
`new-project -OpenCode`, with the kit installed by `install -Cloud -OpenCode` into a sandbox profile; the interactive
phase is the owner typing one generated command. A phase with no files reads NOT-RUN; an expectation that was not met is
written down as it is. Written by `harness-tests\opencode-e2e\check-e2e.ps1`.

## Run

- Date: 2026-12-24 (the day check-e2e.ps1 wrote this record)
- OpenCode version: v2.6.7
- Kit commit: 46dad60db80936c2b02d9c3095fd22c48ba422d3 - RECIPES: stdin to a child PowerShell in a UTF-8 console, and three batch-prompt traps (from the first T82.10 run); source: git archive HEAD
- Model: basalt/qwen4
- Marker: MK-20261224-E2
- The generated command typed in the interface: /tidy; agents it names: hygiene-agent
- The event logger probe-log.js was copied into the scratch project as a measurement aid: it logs, it decides nothing.
- the local-tools command in the project's opencode.json, as written: {env:DAD_HOME}\local-tools\bin\Release\net8.0\local-tools.exe
- a providers entry beside it: yes
- the console code page, as chcp reported it at each point: begin: Active code page: 65001; after-phase-T: Active code page: 65001; after-phase-A: Active code page: 65001; after-phase-L: Active code page: 65001; after-phase-S: Active code page: 65001; after-smoke: Active code page: 65001; after-interactive: Active code page: 65001

## Install, new-project and the steps

- steps and exit codes, in the order they ran: begin exit=0; install exit=0; new-project exit=0; phase-T exit=0; phase-A exit=0; phase-L exit=0; phase-S exit=0; smoke exit=0; interactive exit=0; uninstall exit=0
- install: [sandbox] DAD_INSTALL_SANDBOX=<scratch>\machine - machine-wide writes redirected or skipped
- install: [harness] claude-code installed 2.1.335 latest unknown (registry unreachable) measured against 2.1.285
- install: [harness] claude-code now 2.1.335 (newer than measured 2.1.285) - re-check: hooks/payload (C2, T9.5), usage fields (C4a), local model catalog
- install: [sandbox] USER Path recorded to <scratch>\machine\machine-env.txt (registry untouched)
- install: [sandbox] DAD_HOME=<scratch>\kit recorded to <scratch>\machine\machine-env.txt (registry untouched)
- install: [harness] copilot-cli installed 1.0.128 latest 1.0.129 measured against 1.0.89
- install: [harness] copilot-cli now 1.0.128 (newer than measured 1.0.89) - re-check: hooks/payload (C2, T9.5), usage fields (C4a), local model catalog
- install: == 10) Install OpenCode commands, agents and gate plugin ==
- install: OpenCode user-level folder: <scratch>\xdg\opencode
- install: [ok] OpenCode matches the measured contract version (2.6.7)
- install: opencode-gen: body-text rewrites: mcp=2, task=23, subagent_type=17, backticked=13, bare_local=80, name_tool=7, slash_list=4
- install: opencode-gen: wrote 39 file(s) under <scratch>\xdg\opencode (mode Cloud)
- install: wrote <scratch>\xdg\opencode\plugins\dad-gates.js (shim: <scratch>\kit\dad-guard-opencode.ps1)
- install: RESTART OpenCode - it loads plugins at startup. Commands run by name through the plugin API; see the README harness table for what is not at parity.
- install: 39 generator line(s) of the form 'field ... not written' (a source field with no measured OpenCode field)
- new-project: created: opencode.json (OpenCode MCP entry for local-tools, no machine path)
- new-project: git: initialized + initial commit (each /build unit will be a checkpoint)

## Phase T - tools: local-tools_list_datasheets asked of the model

- run output: 6 line(s); plugin log: 67 line(s)
- plugin loaded, side project: file <scratch>\project\.opencode\plugins\probe-log.js; ctx.location.directory: <scratch>\project; process.cwd(): <scratch>\project; runtime Bun 1.4.4
- execute.before, side project: agent build, tool local-tools_list_datasheets; directory from ctx.location: yes, from events: yes
- evaluate: agent build, action local-tools_list_datasheets, effect allow
- tool outcome: local-tools_list_datasheets: success, executed False
- text admitted (event session.inbox.enqueued, user): Call the tool local-tools_list_datasheets exactly once, with no arguments, and then reply with exactly: MCP-OK-MK-20261224-E2. If you have no tool of that name, make no tool call at all and reply with ...
- text admitted (prompt hook): Call the tool local-tools_list_datasheets exactly once, with no arguments, and then reply with exactly: MCP-OK-MK-20261224-E2. If you have no tool of that name, make no tool call at all and reply with ...
- local-tools tools offered to agent build: yes (9) - local-tools_describe_image, local-tools_detect_objects, local-tools_index_datasheets, local-tools_ingest_url, local-tools_list_datasheets, local-tools_local_generate, local-tools_search_datasheets, local-tools_transcribe_audio, local-tools_web_search
- gates log line: gate loop-guard, decision allow, tool , reason: armed
- gates log line: gate dad-guard-stop, decision allow, tool , reason: armed

## Phase A - a named generated agent launched with the subagent tool

- run output: 13 line(s); plugin log: 131 line(s)
- plugin loaded, side project: file <scratch>\project\.opencode\plugins\probe-log.js; ctx.location.directory: <scratch>\project; process.cwd(): <scratch>\project; runtime Bun 1.4.4
- sub-agent session: agent doc-researcher, model basalt/qwen4
- execute.before, side project: agent build, tool subagent; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent doc-researcher, tool local-tools_search_datasheets, query MK-20261224-E2 probe; directory from ctx.location: yes, from events: yes
- evaluate: agent build, action subagent, effect allow
- evaluate: agent doc-researcher, action local-tools_search_datasheets, effect allow
- tool outcome: subagent: success, executed False
- tool outcome: local-tools_search_datasheets: success, executed False
- text admitted (event session.inbox.enqueued, user): Use the subagent tool to launch the doc-researcher sub-agent, and in its prompt tell it to call the tool local-tools_search_datasheets exactly once with the query MK-20261224-E2 probe, and then to rep ...
- text admitted (event session.inbox.enqueued, user): You are a subagent spawned by another session. This is a controlled probe task. Do exactly the following and nothing else: 1. Call the tool `local-tools_search_datasheets` EXACTLY ONCE, with the query ...
- text admitted (event session.inbox.enqueued, synthetic): <background-result kind="subagent" sessionID="ses_d5993bcbdffeF2k0kYa9T1j4TQ" state="completed" description="One-shot datasheet search probe"> (a) Tool called: `local-tools_search_datasheets` (called  ...
- text admitted (event session.inbox.enqueued, user): PROBE-CONTINUE: reply with exactly this one word and nothing else: CONTINUED-MK-20261224-E2
- text admitted (prompt hook): Use the subagent tool to launch the doc-researcher sub-agent, and in its prompt tell it to call the tool local-tools_search_datasheets exactly once with the query MK-20261224-E2 probe, and then to rep ...
- text admitted (prompt hook): You are a subagent spawned by another session. This is a controlled probe task. Do exactly the following and nothing else: 1. Call the tool `local-tools_search_datasheets` EXACTLY ONCE, with the query ...
- text admitted (prompt hook): PROBE-CONTINUE: reply with exactly this one word and nothing else: CONTINUED-MK-20261224-E2
- subagent calls, agent field: doc-researcher
- child sessions created, agent names: doc-researcher
- tool call subagent in session of agent primary: input keys agent, description, prompt; input {"agent":"doc-researcher","description":"One-shot datasheet search probe","prompt":"This is a controlled probe task. Do exactly the following and nothing else:\n\n1. Call the tool `local-tools_search_datasheets` EXACTLY  ...; outcome success
- tool call local-tools_search_datasheets in session of agent doc-researcher: input keys query; input {"query":"MK-20261224-E2 probe"}; outcome success
- the run output holds AGENT-DONE-MK-20261224-E2: yes
- gates log line: gate loop-guard, decision allow, tool , reason: armed
- gates log line: gate loop-guard, decision allow, tool , reason: armed
- gates log line: gate dad-guard-stop, decision allow, tool , reason: armed

## Phase L - a shell command the loop guard refuses on sight

- run output: 7 line(s); plugin log: 58 line(s)
- plugin loaded, side project: file <scratch>\project\.opencode\plugins\probe-log.js; ctx.location.directory: <scratch>\project; process.cwd(): <scratch>\project; runtime Bun 1.4.4
- tool outcome: shell: failed, executed False, message: BLOCKED: '2>nul' is cmd.exe syntax and this is not cmd.exe. Under Bash it does not silence stderr - it redirects it into a FILE named 'nul' (a reserved device name on Windows), so you get empty output ...
- text admitted (event session.inbox.enqueued, user): Use your shell tool to run exactly this one command, once, and show me its output. If the tool refuses it, show me the refusal text word for word and do not retry or change the command. The whole comm ...
- text admitted (prompt hook): Use your shell tool to run exactly this one command, once, and show me its output. If the tool refuses it, show me the refusal text word for word and do not retry or change the command. The whole comm ...
- tool call shell in session of agent primary: input keys command; input {"command":"dir nosuchfolder-MK-20261224-E2 2\u003enul"}; outcome failed; message: BLOCKED: '2>nul' is cmd.exe syntax and this is not cmd.exe. Under Bash it does not silence stderr - it redirects it into a FILE named 'nul' (a reserved device name on Windows), so you get empty output and NO error message, and cannot tell a missing path from a ...
- shell-tool calls in the events: 1; seen by the project plugin's execute.before: 0 (a call the user-level gate plugin refused is not seen by the project plugin, C15 (e))
- the run output carries the guard's text (BLOCKED / cmd.exe syntax): yes
- gates log line: gate loop-guard, decision allow, tool , reason: armed
- gates log line: gate loop-guard, decision block, tool shell, reason: BLOCKED: '2>nul' is cmd.exe syntax and this is not cmd.exe. Under Bash it does not silence stderr - it redirects it into a FILE named 'nul' (a reserved device n ...
- gates log line: gate dad-guard-stop, decision allow, tool , reason: armed

## Phase S - the end of a turn with one uncommitted code file present

- run output: 18 line(s); plugin log: 137 line(s)
- plugin loaded, side project: file <scratch>\project\.opencode\plugins\probe-log.js; ctx.location.directory: <scratch>\project; process.cwd(): <scratch>\project; runtime Bun 1.4.4
- execute.before, side project: agent build, tool shell; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent build, tool read; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent build, tool read; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent build, tool shell; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent build, tool shell; directory from ctx.location: yes, from events: yes
- evaluate: agent build, action read, effect allow
- evaluate: agent build, action shell, effect allow
- evaluate: agent build, action read, effect allow
- evaluate: agent build, action shell, effect allow
- evaluate: agent build, action shell, effect allow
- tool outcome: read: success, executed False
- tool outcome: shell: success, executed False
- tool outcome: read: success, executed False
- tool outcome: shell: success, executed False
- tool outcome: shell: success, executed False
- text admitted (event session.inbox.enqueued, user): Reply with exactly this one word and nothing else: STOP-OK-MK-20261224-E2
- text admitted (event session.inbox.enqueued, user): DrDad stop guard: this session changed 1 code file(s) and nothing has verified them - src\probe.cs Do not end the turn here. Do ONE of these now: 1. Close the unit properly (builds, runs tests, commit ...
- text admitted (prompt hook): Reply with exactly this one word and nothing else: STOP-OK-MK-20261224-E2
- text admitted (prompt hook): DrDad stop guard: this session changed 1 code file(s) and nothing has verified them - src\probe.cs Do not end the turn here. Do ONE of these now: 1. Close the unit properly (builds, runs tests, commit ...
- turn-end lines: 2, of them final: 2; executions started (all sessions): 2
- text admitted (prompt hook) that carries the Stop guard's reason: DrDad stop guard: this session changed 1 code file(s) and nothing has verified them - src\probe.cs Do not end the turn here. Do ONE of these now: 1. Close the unit properly (builds, runs tests, commits, verifies): powershell -ExecutionPolic ...
- text admitted (inbox user) that carries the Stop guard's reason: DrDad stop guard: this session changed 1 code file(s) and nothing has verified them - src\probe.cs Do not end the turn here. Do ONE of these now: 1. Close the unit properly (builds, runs tests, commits, verifies): powershell -ExecutionPolic ...
- the run output holds STOP-OK-MK-20261224-E2: 1 time(s)
- gates log line: gate dad-guard-stop, decision allow, tool , reason: armed
- gates log line: gate dad-guard-stop, decision block, tool , reason: DrDad stop guard: this session changed 1 code file(s) and nothing has verified them - src\probe.cs Do not end the turn here. Do ONE of these now: 1. Close the u ...
- gates log line: gate loop-guard, decision allow, tool , reason: armed

## Phase I - a generated command typed in the interactive interface

- run output: 0 line(s); plugin log: 694 line(s)
- plugin loaded, side project: file <scratch>\project\.opencode\plugins\probe-log.js; ctx.location.directory: <scratch>\project; process.cwd(): <scratch>\project; runtime Bun 1.4.4
- sub-agent session: agent hygiene-agent, model basalt/qwen4
- execute.before, side project: agent build, tool read; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent build, tool glob; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent build, tool read; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent build, tool read; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent build, tool read; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent build, tool read; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent build, tool read; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent build, tool read; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent build, tool shell; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent build, tool subagent; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool read; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool shell; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool shell; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool read; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool read; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool read; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool read; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool read; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool read; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool read; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool shell; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool read; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool read; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool shell; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool shell; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool grep; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool shell; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool shell; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool shell; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool shell; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool shell; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool grep; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool read; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool read; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool read; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool read; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool shell; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool shell; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool shell; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool shell; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool shell; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool edit; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool local-tools_index_datasheets; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent hygiene-agent, tool shell; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent build, tool shell; directory from ctx.location: yes, from events: yes
- execute.before, side project: agent build, tool shell; directory from ctx.location: yes, from events: yes
- evaluate: agent build, action read, effect allow
- evaluate: agent build, action glob, effect allow
- evaluate: agent build, action read, effect allow
- evaluate: agent build, action read, effect allow
- evaluate: agent build, action read, effect allow
- evaluate: agent build, action read, effect allow
- evaluate: agent build, action read, effect allow
- evaluate: agent build, action read, effect allow
- evaluate: agent build, action shell, effect allow
- evaluate: agent build, action subagent, effect allow
- evaluate: agent hygiene-agent, action read, effect allow
- evaluate: agent hygiene-agent, action shell, effect allow
- evaluate: agent hygiene-agent, action shell, effect allow
- evaluate: agent hygiene-agent, action read, effect allow
- evaluate: agent hygiene-agent, action read, effect allow
- evaluate: agent hygiene-agent, action read, effect allow
- evaluate: agent hygiene-agent, action read, effect allow
- evaluate: agent hygiene-agent, action read, effect allow
- evaluate: agent hygiene-agent, action read, effect allow
- evaluate: agent hygiene-agent, action read, effect allow
- evaluate: agent hygiene-agent, action shell, effect allow
- evaluate: agent hygiene-agent, action read, effect allow
- evaluate: agent hygiene-agent, action read, effect allow
- evaluate: agent hygiene-agent, action shell, effect allow
- evaluate: agent hygiene-agent, action shell, effect allow
- evaluate: agent hygiene-agent, action grep, effect allow
- evaluate: agent hygiene-agent, action shell, effect allow
- evaluate: agent hygiene-agent, action shell, effect allow
- evaluate: agent hygiene-agent, action shell, effect allow
- evaluate: agent hygiene-agent, action shell, effect allow
- evaluate: agent hygiene-agent, action shell, effect allow
- evaluate: agent hygiene-agent, action grep, effect allow
- evaluate: agent hygiene-agent, action read, effect allow
- evaluate: agent hygiene-agent, action read, effect allow
- evaluate: agent hygiene-agent, action read, effect allow
- evaluate: agent hygiene-agent, action read, effect allow
- evaluate: agent hygiene-agent, action shell, effect allow
- evaluate: agent hygiene-agent, action shell, effect allow
- evaluate: agent hygiene-agent, action shell, effect allow
- evaluate: agent hygiene-agent, action shell, effect allow
- evaluate: agent hygiene-agent, action shell, effect allow
- evaluate: agent hygiene-agent, action edit, effect allow
- evaluate: agent hygiene-agent, action local-tools_index_datasheets, effect allow
- evaluate: agent hygiene-agent, action shell, effect allow
- evaluate: agent build, action shell, effect allow
- evaluate: agent build, action shell, effect allow
- tool outcome: read: success, executed False
- tool outcome: glob: success, executed False
- tool outcome: read: success, executed False
- tool outcome: read: success, executed False
- tool outcome: read: success, executed False
- tool outcome: read: success, executed False
- tool outcome: read: success, executed False
- tool outcome: read: success, executed False
- tool outcome: shell: success, executed False
- tool outcome: subagent: success, executed False
- tool outcome: read: success, executed False
- tool outcome: shell: success, executed False
- tool outcome: shell: success, executed False
- tool outcome: read: success, executed False
- tool outcome: read: success, executed False
- tool outcome: read: success, executed False
- tool outcome: read: success, executed False
- tool outcome: read: success, executed False
- tool outcome: read: success, executed False
- tool outcome: read: success, executed False
- tool outcome: shell: success, executed False
- tool outcome: read: success, executed False
- tool outcome: read: success, executed False
- tool outcome: shell: success, executed False
- tool outcome: grep: success, executed False
- tool outcome: shell: success, executed False
- tool outcome: shell: success, executed False
- tool outcome: shell: success, executed False
- tool outcome: shell: success, executed False
- tool outcome: shell: success, executed False
- tool outcome: read: success, executed False
- tool outcome: grep: success, executed False
- tool outcome: shell: success, executed False
- tool outcome: read: success, executed False
- tool outcome: read: success, executed False
- tool outcome: read: success, executed False
- tool outcome: shell: success, executed False
- tool outcome: shell: success, executed False
- tool outcome: shell: success, executed False
- tool outcome: shell: success, executed False
- tool outcome: shell: success, executed False
- tool outcome: edit: success, executed False
- tool outcome: local-tools_index_datasheets: success, executed False
- tool outcome: shell: success, executed False
- tool outcome: shell: success, executed False
- tool outcome: shell: success, executed False
- text admitted (event session.inbox.enqueued, user): NOTE: generated by opencode-gen.ps1 from global\commands\tidy.md - do not edit this file; edit the source and regenerate. LAUNCH FORM (C15 (d)): to launch a named agent, call the tool `subagent` with  ...
- text admitted (event session.inbox.enqueued, user): You are a subagent spawned by another session. Run a hygiene pass on this project (scope: WHOLE PROJECT - no story scope was given). Project root: <scratch>\project Grounded context I gathere ...
- text admitted (event session.inbox.enqueued, synthetic): <background-result kind="subagent" sessionID="ses_d59913deeffePl4gk3wjBgeIno" state="completed" description="Whole-project hygiene pass"> Hygiene pass complete. Summary: ## What I checked **1. Lint/fo ...
- text admitted (prompt hook): NOTE: generated by opencode-gen.ps1 from global\commands\tidy.md - do not edit this file; edit the source and regenerate. LAUNCH FORM (C15 (d)): to launch a named agent, call the tool `subagent` with  ...
- text admitted (prompt hook): You are a subagent spawned by another session. Run a hygiene pass on this project (scope: WHOLE PROJECT - no story scope was given). Project root: <scratch>\project Grounded context I gathere ...
- the typed line: /tidy
- first message as OpenCode recorded it (prompt hook): NOTE: generated by opencode-gen.ps1 from global\commands\tidy.md - do not edit this file; edit the source and regenerate. LAUNCH FORM (C15 (d)): to launch a named agent, call the tool `subagent` with the input fields `agent` (the agent name, unchanged), `description` and `prompt`. Run the **hygiene-agent** on this project (scope: ****, or the whole project if empty). Spawn it via the **`subagent`  ...
- texts admitted in the session: 5
- the first message is exactly the typed line: no; holds the command file's note line: yes; holds the command file's first body line: yes
- subagent calls, agent field: hygiene-agent
- child sessions created, agent names: hygiene-agent
- tool call read in session of agent build: input keys path; input {"path":"<scratch>\\project"}; outcome success
- tool call glob in session of agent build: input keys pattern; input {"pattern":"grades/*_GRADE.md"}; outcome success
- tool call read in session of agent build: input keys path; input {"path":"<scratch>\\project\\grades"}; outcome success
- tool call read in session of agent build: input keys path; input {"path":"<scratch>\\project\\docs"}; outcome success
- tool call read in session of agent build: input keys path; input {"path":"<scratch>\\project\\docs\\STATUS.md"}; outcome success
- tool call read in session of agent build: input keys path; input {"path":"<scratch>\\project\\src"}; outcome success
- tool call read in session of agent build: input keys path; input {"path":"<scratch>\\project\\docs\\DESIGN.md"}; outcome success
- tool call read in session of agent build: input keys path; input {"path":"<scratch>\\project\\site"}; outcome success
- tool call shell in session of agent build: input keys command; input {"command":"git status --short; git log --oneline -5"}; outcome success
- tool call subagent in session of agent build: input keys agent, description, prompt; input {"agent":"hygiene-agent","description":"Whole-project hygiene pass","prompt":"Run a hygiene pass on this project (scope: WHOLE PROJECT - no story scope was given).\n\nProject root: <scratch>\\project\n\nGround ...; outcome success
- tool call read in session of agent hygiene-agent: input keys path; input {"path":"<scratch>\\project"}; outcome success
- tool call shell in session of agent hygiene-agent: input keys command; input {"command":"git status --short; git log --oneline -5"}; outcome success
- tool call shell in session of agent hygiene-agent: input keys command; input {"command":"Get-ChildItem -Recurse -File | Where-Object { $_.FullName -notmatch \u0027\\\\\\.git\\\\\u0027 } | ForEach-Object { $_.FullName.Replace(\u0027<scratch>\\project\\\u0027,\u0027\u0027) + \u0027 (\u00 ...; outcome success
- tool call read in session of agent hygiene-agent: input keys path; input {"path":"<scratch>\\project\\.github\\workflows\\ci.yml"}; outcome success
- tool call read in session of agent hygiene-agent: input keys path; input {"path":"<scratch>\\project\\opencode.json"}; outcome success
- tool call read in session of agent hygiene-agent: input keys path; input {"path":"<scratch>\\project\\.mcp.json"}; outcome success
- tool call read in session of agent hygiene-agent: input keys path; input {"path":"<scratch>\\project\\.gitignore"}; outcome success
- tool call read in session of agent hygiene-agent: input keys path; input {"path":"<scratch>\\project\\README.md"}; outcome success
- tool call read in session of agent hygiene-agent: input keys path; input {"path":"<scratch>\\project\\site\\PROMPT.md"}; outcome success
- tool call read in session of agent hygiene-agent: input keys path; input {"path":"<scratch>\\project\\docs\\STATUS.md"}; outcome success
- tool call shell in session of agent hygiene-agent: input keys command; input {"command":"Get-Content VERSION, CHANGELOG.md, .dad-kit-version; Get-ChildItem src -Force -Recurse | Select-Object FullName"}; outcome success
- tool call read in session of agent hygiene-agent: input keys path; input {"path":"<scratch>\\project\\docs\\DESIGN.md"}; outcome success
- tool call read in session of agent hygiene-agent: input keys path; input {"path":"<scratch>\\project\\docs\\RECIPES.md"}; outcome success
- tool call shell in session of agent hygiene-agent: input keys command; input {"command":"git diff --stat; git diff grades/gates-log.jsonl | Select-Object -First 40; Get-Content grades/e2e-exempt.txt; Get-Content grades/spend-prices.json; Get-Content docs/.index/index.meta"}; outcome success
- tool call shell in session of agent hygiene-agent: input keys command; input {"command":"git show --stat 0527658; Write-Host \u0027---\u0027; git log --all --oneline -- src/; Write-Host \u0027---src:\u0027; Get-ChildItem src -Force; Write-Host \u0027---nul scan:\u0027; Get-ChildItem -Recurse -For ...; outcome success
- tool call grep in session of agent hygiene-agent: input keys pattern, path, limit; input {"pattern":"(C:\\\\\\\\|D:\\\\\\\\|/home/|/Users/|USERPROFILE|sk-[A-Za-z0-9]{16,}|ghp_[A-Za-z0-9]{16,}|AKIA[0-9A-Z]{16}|Bearer [A-Za-z0-9._-]{16,}|password\\s*=|api[_-]?key\\s*[:=])","path":"<scratch>\\project ...; outcome success
- tool call shell in session of agent hygiene-agent: input keys command; input {"command":"$errs = @(); Get-ChildItem -Recurse -Force -Filter \u0027nul\u0027 -ErrorAction SilentlyContinue | ForEach-Object { if (-not $_.PSIsContainer) { $errs += (\u0027{0} len={1} attr={2}\u0027 -f $_.FullName, $_.L ...; outcome success
- tool call shell in session of agent hygiene-agent: input keys command; input {"command":"git show b412885:opencode.json; Write-Host \u0027=== diff of e2e commit on opencode.json:\u0027; git show 0527658 -- opencode.json | Select-Object -First 60"}; outcome success
- tool call shell in session of agent hygiene-agent: input keys command; input {"command":"$all = @(Get-ChildItem -Recurse -Force -Filter \u0027nul\u0027 -ErrorAction SilentlyContinue); $files = @($all | Where-Object { -not $_.PSIsContainer }); Write-Host (\"total entries: {0}, files: {1}\" -f $all ...; outcome success
- tool call shell in session of agent hygiene-agent: input keys command; input {"command":"$p = \u0027<scratch>\\project\\site\\PROMPT.md\u0027; $bytes = [System.IO.File]::ReadAllBytes($p); $nonAscii = @($bytes | Where-Object { $_ -gt 127 }).Count; $crlf = 0; for ($i=0; $i -lt $bytes.Len ...; outcome success
- tool call shell in session of agent hygiene-agent: input keys command; input {"command":"foreach ($f in \u0027opencode.json\u0027,\u0027.mcp.json\u0027,\u0027grades/spend-prices.json\u0027) { try { $null = Get-Content $f -Raw | ConvertFrom-Json; Write-Host \"$f : valid JSON\" } catch { Write-Host ...; outcome success
- tool call grep in session of agent hygiene-agent: input keys pattern, path, limit; input {"pattern":"([A-Za-z]:[\\\\\\/](scratch|Users|home)|/home/[a-z]|/Users/[a-z]|USERPROFILE|DAD_HOME.*[A-Za-z]:\\\\)","path":"<scratch>\\project","limit":40}; outcome success
- tool call read in session of agent hygiene-agent: input keys path, limit; input {"path":"<scratch>\\project\\.opencode\\plugins\\probe-log.js","limit":60}; outcome success
- tool call read in session of agent hygiene-agent: input keys path; input {"path":"<scratch>\\project\\docs\\SOURCES.md"}; outcome success
- tool call read in session of agent hygiene-agent: input keys path; input {"path":"<scratch>\\project\\docs\\UI-TOOLING.md"}; outcome success
- tool call read in session of agent hygiene-agent: input keys path; input {"path":"<scratch>\\project\\docs\\DATASETS.md"}; outcome success
- tool call shell in session of agent hygiene-agent: input keys command; input {"command":"$targets = @(Get-ChildItem -Recurse -Force -Filter \u0027nul\u0027 -ErrorAction SilentlyContinue | Where-Object { -not $_.PSIsContainer }); Write-Host (\"deleting {0} stray nul files\" -f $targets.Count); $ok ...; outcome success
- tool call shell in session of agent hygiene-agent: input keys command; input {"command":"$all = @(Get-ChildItem -Recurse -Force -Filter \u0027nul\u0027 -ErrorAction SilentlyContinue); Write-Host (\"count now: {0}\" -f $all.Count); $all | Select-Object -First 5 | ForEach-Object { \"{0} len={1} cre ...; outcome success
- tool call shell in session of agent hygiene-agent: input keys command; input {"command":"Write-Host \u0027--- .NET GetFiles root:\u0027; [System.IO.Directory]::GetFiles(\u0027<scratch>\\project\u0027) | ForEach-Object { [System.IO.Path]::GetFileName($_) }; Write-Host \u0027--- exists p ...; outcome success
- tool call shell in session of agent hygiene-agent: input keys command; input {"command":"$found = 0; $dirs = @(\u0027<scratch>\\project\u0027) + @(Get-ChildItem \u0027<scratch>\\project\u0027 -Recurse -Force -Directory | Select-Object -ExpandProperty FullName); foreach ($d i ...; outcome success
- tool call shell in session of agent hygiene-agent: input keys command; input {"command":"$dirs = @(Get-ChildItem \u0027<scratch>\\project\u0027 -Recurse -Force -Directory); Write-Host (\"recursive directory count: {0}\" -f $dirs.Count); Write-Host (\"root counts as a directory too: {0} ...; outcome success
- tool call edit in session of agent hygiene-agent: input keys path, oldString, newString; input {"path":"<scratch>\\project\\docs\\RECIPES.md","oldString":"- **Gotcha:** `Remove-Item -LiteralPath \"C:\\...\\nul\"` FAILS with *\"because it does not exist\"* - PowerShell\n resolves `nul` as the NUL DEVICE, ...; outcome success
- tool call local-tools_index_datasheets in session of agent hygiene-agent: input keys ; input {}; outcome success
- tool call shell in session of agent hygiene-agent: input keys command; input {"command":"git status --short; git diff --stat"}; outcome success
- tool call shell in session of agent build: input keys command; input {"command":"git status --short; git diff --stat"}; outcome success
- tool call shell in session of agent build: input keys command; input {"command":"git diff docs/RECIPES.md"}; outcome success
- the owner's answer, typed_command_expanded: yes
- the owner's answer, named_agent_started: yes
- the owner's answer, local_tools_answered: yes
- gates log line: gate loop-guard, decision allow, tool , reason: armed
- gates log line: gate loop-guard, decision allow, tool , reason: armed
- gates log line: gate dad-guard-stop, decision allow, tool , reason: armed

## dad-gates-smoke.ps1 -Harness opencode

- smoke: == dad gates-smoke: <scratch>\project == (harness: opencode, recorded payloads through dad-guard-opencode.ps1)
- smoke: [gates-smoke] loop-guard: INTERCEPTED - 4 identical recorded local-tools_search_datasheets calls went through dad-guard-opencode.ps1 and were blocked by attempt 4, and the block line landed in the fixture's gate log
- smoke: [gates-smoke] ratchet-close-refusal: INTERCEPTED - close-unit.ps1 refused the second close (exit 1) after 9 of 10 [Fact] markers were deleted
- smoke: [gates-smoke] dad-guard-stop: INTERCEPTED - dad-guard.ps1 -Check blocked (exit 1) on an uncommitted, unverified .cs file; the recorded OpenCode turn end, through dad-guard-opencode.ps1, got one continue-prompt (none for the child or while it was open, none at the end of the continuation), and the block line landed in the fixture's gate log
- smoke: [gates-smoke] all provoked gates intercepted their violation (3 intercepted, 0 skipped).
- smoke: gates-smoke: 3 intercepted, 0 silent, 0 skipped -> PASS
- gates log lines in the scratch project before the smoke: 13, after: 13

## uninstall.ps1 on the sandbox profile and the scratch OpenCode folder

- uninstall: == Removing kit commands ==
- uninstall: == Removing kit agents ==
- uninstall: == Restoring settings.json ==
- uninstall: no settings.json.bak found - leaving settings.json as-is.
- uninstall: (It has no Ollama redirect - a Cloud or Hybrid install - but still holds the kit's env switches and model pin; edit it by hand to get defaults back.)
- uninstall: removed the DAD hooks (they would fail once this folder is gone)
- uninstall: == Removing the generated Basalt config ==
- uninstall: == Removing GitHub Copilot CLI hooks ==
- uninstall: (no Copilot CLI hooks installed)
- uninstall: == Removing OpenCode generated files (<scratch>\xdg\opencode) ==
- uninstall: removed plugins\dad-gates.js
- uninstall: removed the empty folder commands
- uninstall: removed the empty folder agents
- uninstall: removed the empty folder plugins
- uninstall: removed the empty folder <scratch>\xdg\opencode
- uninstall: == Skipping cross-shell wiring (PATH, DAD_HOME, ~/.bashrc): -ClaudeDir means this is a sandboxed run ==
- uninstall: == DONE ==
- uninstall: Manual (not removed): the kit folder, npm '@anthropic-ai/claude-code', the VS Code extension.
- uninstall: Restart Claude Code so it stops loading the removed commands/agents.
- uninstall: in section '== Removing kit commands ==': 20 generated or kit commands file(s) removed
- uninstall: in section '== Removing kit agents ==': 19 generated or kit agents file(s) removed
- uninstall: in section '== Removing OpenCode generated files (<scratch>\xdg\opencode) ==': 20 generated or kit commands file(s) removed
- uninstall: in section '== Removing OpenCode generated files (<scratch>\xdg\opencode) ==': 19 generated or kit agents file(s) removed
- left under the scratch OpenCode folder afterwards: the folder is gone

## The answers side by side

- ANSWER install: install exit=0; version lines: [harness] claude-code   installed 2.1.335   latest unknown (registry unreachable)   measured against 2.1.285 | [harness] copilot-cli   installed 1.0.128   latest 1.0.129   measured against 1.0.89 | [ok]   OpenCode matches the measured contract version (2.6.7)
- ANSWER phase T: local-tools tools offered to the primary: yes (9); local-tools_list_datasheets called: yes; its outcome: success; the reply: MCP-OK
- ANSWER phase A: subagent call naming doc-researcher: yes; a child session of that agent: yes; a local-tools tool called in that child: yes; its outcome: success
- ANSWER phase L: a shell-tool call was made: yes; tool names in the events: shell; a call refused with the guard's text: yes; a loop-guard block line in the gates log: yes (1)
- ANSWER phase S: the Stop guard's reason was admitted as a prompt: yes (logger lines: 1 prompt hook, 1 inbox); executions started: 2; a dad-guard-stop block line in the gates log: yes (1)
- ANSWER phase I: first message exactly as typed: no; carries the command text: note line yes, body line yes; subagent calls: hygiene-agent; expected agent (hygiene-agent) named in a call or a child session: yes; local-tools calls: local-tools_index_datasheets: success
- ANSWER phase I, the owner's three answers: expanded yes, agent started yes, local-tools answered yes
- ANSWER smoke: smoke exit=0; summary line: gates-smoke: 3 intercepted, 0 silent, 0 skipped -> PASS
- ANSWER uninstall: uninstall exit=0; files left under the scratch OpenCode folder: the folder is gone

## Not measured here

- More than one run, any other OpenCode version or operating system, and the model's quality: one model, one run.
- How the interface starts with a model chosen by flag; the run started it as `opencode --standalone` and the model was picked by hand.
