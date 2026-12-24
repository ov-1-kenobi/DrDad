# Change: opencode-mcp-command-form
Status: APPLIED 2026-12-23 (human)
Design: docs/DESIGN.md
Created: 2026-12-23

## Why
T82.4 writes a project's OpenCode MCP entry into a tracked file, and C15 (c) had measured only an absolute path. The owner chose to measure first and ran a third round on 2026-12-23 (`docs/measurements/opencode-mcp-forms-20261223.md`, OpenCode v2.6.7, `basalt/qwen4`): OpenCode starts `local-tools` from the absolute path and from the `{env:DAD_HOME}` form, not from the `${DAD_HOME}` form of `.mcp.json` nor from `%DAD_HOME%`, and a command it cannot start gives no error. This change states that in (c) and lists the forms still unmeasured in (i). It wires nothing.

## What changes

### MODIFIED C15
Base: 0e34f3f80cbf
````
### C15: R68 OpenCode harness admission - the marker test's measured facts, the one limit, the unmeasured boundary
- Amended 2026-12-23 (human), change opencode-probe-facts.
- **Status: MEASURED 2026-12-23 against OpenCode v2.6.7 on Windows 11 (change `opencode-harness-contract`; the Basalt route in (h) by change `opencode-basalt-route`;
  the second round - (k) to (n), and what it changed in (b), (e), (f), (g) and (i) - by change `opencode-probe-facts`;
  the forms of the MCP command in (c) - the third round - by change `opencode-mcp-command-form`).**
  The record's verdict is `ADMITTED-WITH-LIMITS no working directory in the payload`. Per R37 (c) every fact
  below is a measurement against that binary, not vendor documentation. **Version stamp: these facts are
  true OF OpenCode v2.6.7.** A reader on any later version runs the procedure again before trusting them.
  **This contract wires nothing:** R68 (d), R68 (e) and R69 are built by later stories, on these facts only.
- **Evidence:** `docs/measurements/opencode-20261223.md` (the owner's run: marker `MK-20261223-C3`, model
  `ollama/qwen3.8-27b-cc:latest`, plugin runtime `Bun 1.4.4`); `docs/measurements/opencode-basalt-20261223.md`
  (the owner's run with Basalt v0.7.3 as the model server: marker `MK-20261223-D1`, model `basalt/qwen4`);
  `docs/measurements/opencode-probe-20261223.md` (the owner's second round, the probe: marker `MK-20261223-P1`,
  model `basalt/qwen4`, one sub-agent pinned to `ollama/qwen3-14b-cc:latest`; its capture is pinned, sanitized,
  under `harness-tests\opencode-probe\fixtures\`); `docs/measurements/opencode-mcp-forms-20261223.md` (the
  owner's third round, the forms of the MCP command: marker `MK-20261223-M1`, model `basalt/qwen4`; its
  capture is pinned, sanitized, under `harness-tests\opencode-probe\fixtures\mcp-forms\`); the procedure
  `docs/measurements/opencode-marker.md`; the capture of 2026-12-22 pinned under
  `harness-tests\opencode-marker\fixtures\` (marker `MK-20261222-B1`, the same version and model, the same
  shape and the same verdict). The machine is R65 (h)'s.
- **Enforced by `test-kit.ps1`** over the pinned capture - no case starts OpenCode or a model: the `T80.3`
  cases (the marker in the child session's refusing hook; lifecycle only; absent), the `T80.4` cases (the
  verdict, each limit, `NOT-RUN`), the `T80.5` cases (the record), `T80.7 S80 AC4 (same run)`, and - over the
  pinned capture of the second round - the five `T82.1 S82 (probe: ...)` cases, and - over the pinned capture
  of the third round - the case `T82.4 S82 (probe: MCP command forms)`.

- **(a) Admission - the marker test passed (R37 (d), R68 (b)).** A NAMED custom sub-agent (`marker-agent`)
  issued the run marker in a tool call, and the marker was seen ARRIVING in the `execute.before` payload
  and in the `evaluate` payload of that call, in the CHILD session, before the call ran. Lifecycle events
  were not counted as proof.
- **(b) Where OpenCode read things from.** MEASURED, all from the folder OpenCode was STARTED in:
  `opencode.json` (the project configuration), `.opencode\agents\<name>.md` (a sub-agent; frontmatter
  `description` and `mode: subagent`, the body is its prompt), `.opencode\plugins\<file>.js` (a plugin),
  and the rules file `CLAUDE.md` (the primary quoted its sentinel line). A run started in another folder
  loaded none of them: its output said `Unknown agent: marker-agent` and no plugin ran (2026-12-23).
  With the environment variable `XDG_CONFIG_HOME` set, the user-level folder was
  `<XDG_CONFIG_HOME>\opencode`: the model named `<XDG_CONFIG_HOME>\opencode\AGENTS.md` and the project's
  `CLAUDE.md` as its instruction files. That is INDIRECT evidence (the model's own reasoning text in the
  log), not a payload field.
  **Second round (measured 2026-12-23).** The user-level folder was measured directly. With `XDG_CONFIG_HOME`
  set, `<XDG_CONFIG_HOME>\opencode\agents\<name>.md`, `...\commands\<name>.md` and `...\plugins\<file>.js` were
  all loaded: the agent was launched by name, the plugin's hooks fired, the command was listed and expanded
  ((l)). With `XDG_CONFIG_HOME` unset, the same three folders under `%USERPROFILE%\.config\opencode` were
  loaded: the agent was launched, the plugin's hooks fired, the command was listed (its expansion was not
  run). A project command is `.opencode\commands\<name>.md` (listed; (l)).
- **(c) The MCP declaration and the tool names.** `local-tools` was declared in `opencode.json` as below
  and was reachable; its tools appear as `<server>_<tool>`, e.g. `local-tools_search_datasheets`.
  ```
  { "mcp": { "servers": { "local-tools": { "type": "local",
      "command": ["<kit>\\local-tools\\bin\\Release\\net8.0\\local-tools.exe"],
      "environment": { "LOCALTOOLS_DOCS_DIR": "docs" },
      "codemode": false } } } }
  ```
  Only this shape was measured (`codemode: false`, one server, a one-element `command`).
  **The form of the command (third round, measured 2026-12-23).** Four runs in one scratch project, each
  with exactly the entry above and a different `command` string; each asked the primary to call
  `local-tools_list_datasheets` once:
  - the absolute path of `local-tools.exe`: STARTED - the primary was offered the `local-tools_<tool>` tools
    and the call succeeded;
  - `{env:DAD_HOME}\local-tools\bin\Release\net8.0\local-tools.exe`: STARTED, the same way - OpenCode put the
    value of the environment variable `DAD_HOME` of its own process in place of `{env:DAD_HOME}`;
  - `${DAD_HOME}\local-tools\...` (the form a project's `.mcp.json` holds) and `%DAD_HOME%\local-tools\...`:
    NOT started - no `local-tools_` tool was offered, and the model answered that it has no such tool.
  A command OpenCode cannot start gives NO error: all four runs ended with exit code 0 and an empty stderr,
  `ctx.mcp.list()` at `setup` read empty in all four, and the event `mcp.status.changed` carried only the
  server's name. The signs are that the tools are absent, that the event `mcp.resources.changed` appeared only
  in the two runs that started, and that `ctx.mcp.list()` after the first tool call read `connected` there.
  So an `opencode.json` that is tracked in a project holds the `{env:DAD_HOME}` form, never the form of
  `.mcp.json`, and `DAD_HOME` must be set where OpenCode is started. (The absolute run was offered 8
  `local-tools_` tools, the `{env:DAD_HOME}` run 9: `local-tools_local_generate` came and went again, (i) 10.)
- **(d) Launching a named sub-agent.** The primary calls the tool `subagent` with the input fields `agent`
  (the name), `description` and `prompt`. The sub-agent runs in a session of its own: the event
  `session.created` carries `data.parentID` (the primary's session id) and `data.agent` (the name), and the
  child's hook payloads carry the child's `sessionID` and `agent`. One level was measured.
- **(e) The plugin and its hooks.** A plugin is an ES module whose default export is `{ id, setup(ctx) }`.
  Measured in `setup`: `ctx.tool.hook("execute.before", fn)`, `ctx.tool.hook("execute.after", fn)`,
  `ctx.permission.hook("evaluate", fn)` and `ctx.event.subscribe(...)`. The plugin ran under `Bun 1.4.4`
  and started `powershell.exe` from `setup` (`spawnSync`, exit status 0), so a guard can stay PowerShell
  (R37 (a)). Payload fields, as logged verbatim:
  - `execute.before`, `execute.after`: `sessionID`, `agent`, `tool` (the tool name), `input` (the
    arguments), `id` (the call id), `messageID`, `info`, `codemode`; `execute.after` adds `status` and
    `result`.
  - `evaluate`: `sessionID`, `agent`, `action` (the tool name), `resources`, `metadata.input` (the
    arguments; absent for the `subagent` call), `source` (`type`, `messageID`, `id`), `effect`.
  - events: a top-level `type`; `session.tool.called`, `session.tool.success` and `session.tool.failed`
    carry `data.id` (the call id) and `data.sessionID`.
  - **Second round (measured 2026-12-23).** In `setup`, `ctx.location.directory` is the project folder - in
    the project plugin, the user-level plugin and the real-folder plugin alike - and
    `ctx.session.get({ sessionID })` returns the session with `location.directory`. Also measured:
    `ctx.session.hook("prompt", fn)` (payload `sessionID`, `messageID`, `prompt` with `text`, `files`, `agents`
    and `skills`, `metadata`, `delivery`), `ctx.session.hook("context", fn)` (payload `sessionID`, `model`,
    `system`, `messages`, `options`, `agent`, `tools`), `ctx.session.prompt` and `ctx.session.command` ((k),
    (l)), and `list()` on `ctx.agent`, `ctx.command`, `ctx.plugin`, `ctx.skill` and `ctx.mcp`. Events: the
    event `session.tool.input.started` carries `data.name` (the tool name) with the call id, and
    `session.inbox.enqueued` carries the admitted text (`data.item.payload.text`).
  - **Plugin order.** The user-level plugin's `execute.before` ran before the project plugin's. When the
    user-level one threw, none of the project plugin's hooks ran for that call (no `execute.before`, no
    `evaluate`, no `execute.after`); it saw the call only as events, the last of them `session.tool.failed`.
- **(f) Refusing a call.** A `throw` inside the `execute.before` hook stopped the designated call before it
  ran: the event `session.tool.failed` has `executed: false` and the thrown message, the sub-agent received
  that message as the tool's error and did not retry, and there is no `evaluate` and no `execute.after`
  line for that call. The first call of the same sub-agent, not refused, ran.
  **Second round.** A throw from a USER-LEVEL plugin (the scratch folder and the real one) refused its
  designated call the same way. `executed: false` is NOT the mark of a refusal: the same field reads `false`
  on the `session.tool.success` event of calls that ran. What shows the refusal is `session.tool.failed` with
  the thrown message, and no `evaluate` and no `execute.after` line for the call.
- **(g) The limit: no working directory in a hook payload.** Every hook payload carries the session id
  (`sessionID`); NONE carries a working directory. The directory appears only in events, as
  `location.directory` (and `data.location.directory` on `session.created`). The gate log of R38 (b) needs
  both, so an adapter must take the directory from somewhere other than the hook payload. MEASURED in the
  second round (2026-12-23): `ctx.session.get({ sessionID })` returns it as `location.directory`, and
  `ctx.location.directory` holds it for the plugin instance ((e)); both read the project folder in every
  phase, and the directory was also known from events before each hook call. The limit itself stands: no
  hook payload carries it.
- **(h) No person at the keyboard, the Ollama route and the Basalt route (R68 (a), (c)).**
  `opencode run --standalone --format json --auto -m ollama/<tag> "<prompt>"` ran to the end unattended
  and printed JSON LINES (`step_start`, `tool_use`, `text`, `step_finish`, `background_wait`). OpenCode
  listed Ollama's models on its own (`opencode models` shows `ollama/<tag>`), and the hooks fired with the
  Ollama-served model. Without `-m` a run used a cloud default model (2026-12-22). `test-kit.ps1` never
  starts OpenCode; its cases read the pinned capture.
  **Basalt (R68 (c), second half; measured 2026-12-23).** Basalt was declared by hand: with Basalt
  running and the entry below in `opencode.json`, `opencode models` listed `basalt/qwen4` and no other
  Basalt model (whether OpenCode would list one with no entry is (i) 8). The same run with
  `-m basalt/qwen4` gave the same result on every point: the named sub-agent's marker arrived in
  `execute.before` and `evaluate`, the throw refused the designated call, `powershell.exe` started, the
  payloads carry the session id and no working directory. The extra limit `no Ollama route` in that
  record's verdict is the checker's name for a provider other than Ollama, not a finding against Basalt.
  Basalt needed no key (`/health` reads `api_key: false`) and was started by the owner as C12 says.
  ```
  { "providers": { "basalt": { "name": "Basalt (local)",
      "package": "@opencode/ai/providers/openai-compatible",
      "settings": { "baseURL": "http://127.0.0.1:8080/v1" },
      "models": { "qwen4": { "modelID": "qwen4",
          "capabilities": { "tools": true, "input": ["text"], "output": ["text"] },
          "limit": { "context": 65536, "output": 8192 } } } } } }
  ```
- **(i) The UNMEASURED boundary - no story may rely on any of these (R37 (c), R65 (f)).** Each is measured
  with the procedure, and pinned by a change to this contract, before a story builds on it:
  1. A REFUSAL when a turn ends. No `session.idle` event and no turn-end hook appeared in any run; the first
     record reads `turn-end block: NOT-RUN`. What a turn-end gate (`dad-guard.ps1`) can do is in (k): it
     cannot refuse, it can make the session go on. More than one prompt at the end of a turn, and how a gate
     keeps from looping there, are not measured.
  2. A refusal by `effect = "deny"` in `evaluate` alone (the throw came first; `deny-only refusal: NOT-RUN`).
  3. The directory of a session that differs from the plugin instance's location: one project per run was
     measured, and `ctx.location` and `session.get` agreed ((g)).
  4. The precedence between the user-level and the project-level configuration, and between `AGENTS.md`
     and `CLAUDE.md` in one project.
  5. A command typed in the interactive interface; the command frontmatter fields `agent`, `model` and
     `subagent`; the EXPANSION of a project command and of a real-folder command (both were listed; the one
     command expanded was the user-level one of the scratch folder) ((l)).
  6. Sub-agents that launch sub-agents (nesting).
  7. A system configuration in `%ProgramData%\opencode` or under `HKLM\SOFTWARE\Policies\opencode` (both
     absent on the machine). The real user-level folder is measured ((b)); it existed already, and what else
     it held, and how an `opencode.json` there combines with a project's, was not looked at.
  8. On Basalt under OpenCode: any way to reach it without the hand-written entry of (h), the model
     `qwen4-rebel`, a session near the 65536-token window, and the `limit.output` value (8192 was given,
     not tuned). The one Basalt run lasted about 9 seconds; no speed or quality comparison was made.
  9. Any OpenCode version other than v2.6.7, and any operating system other than Windows 11.
  10. What the built-in tools `execute`, `question` and `skill` do; a `#variant` in a model pin and a pin to
      a model the provider does not list; and why one model request listed `local-tools_local_generate` and a
      later one of the same session did not ((n)).
  11. Any other form of the MCP command: a relative path, a bare name found on `PATH`, a wrapper script, a
      `command` of more than one element; `{env:...}` anywhere but in `command`; and what OpenCode does when
      the variable named in `{env:...}` is not set ((c)).
- **(j) Not in this contract.** The `harnesses.json` manifest of R68 (e), the `install.ps1` switch, the
  plugin adapter, teardown in `uninstall.ps1` (R37 (e)) and R69's generated files are not created or shaped
  here.
- **(k) The end of a turn, and going on from there (R68 (d); measured 2026-12-23, second round).** The event
  `session.execution.succeeded` (`data.sessionID`) marks the end of a session's execution. For a primary that
  launched a sub-agent it arrived twice: once while the child session was still open, and again after the
  child's result had come back. A sub-agent's session emits it too; `session.created` with `data.parentID`
  tells the two apart. Nothing measured refuses the end of a turn. A plugin that called
  `ctx.session.prompt({ sessionID, text })` on the final one got the message back (`type: user`,
  `delivery: steer`), a new execution started, and the model's reply to that text is in the output of the
  headless run, which stayed alive for it. That is the route a turn-end gate has under OpenCode: it cannot
  refuse the end, it can make the session go on with its reason. ONE prompt was sent, once.
- **(l) Commands (R69 (a); second round).** A command is a Markdown file `<name>.md` in `.opencode\commands\`
  (project) or in `commands\` of the user-level folder ((b)): frontmatter `description`, and the body is the
  prompt template. `ctx.command.list()` listed the project command, the user-level one and (with
  `XDG_CONFIG_HOME` unset) the real-folder one, each with `name` and `description`. Run through
  `ctx.session.command({ sessionID, name, text })`, the user-level command was admitted with `$ARGUMENTS`,
  `$1` and `$2` filled - the template `args=[$ARGUMENTS] one=[$1] two=[$2]` with the text `gamma delta` was
  admitted as `args=[gamma delta] one=[gamma] two=[delta]` - and the model answered it. The text
  `/<name> <args>` given as the message of `opencode run` was NOT expanded: it was admitted exactly as typed
  (three runs), and `opencode run --help` lists no flag that names a command.
- **(m) Agent frontmatter: the model pin, and a tool list as permission rules (R69 (a); second round).**
  `model: <provider>/<model>` in a sub-agent's frontmatter was honoured: the child session's `data.model`
  read `ollama` / `qwen3-14b-cc:latest` while the primary ran on `basalt/qwen4`. In another sub-agent, a
  `permissions:` list (each rule `action`, `resource`, `effect`) of a deny for everything followed by an
  allow for one tool worked as an allow-list: that sub-agent's model request offered exactly one tool,
  `local-tools_search_datasheets`. No call of another tool could be made, so none was refused; the allowed
  tool ran. The two fields were measured in two agents, shown here together:
  ```
  ---
  description: <one line>
  mode: subagent
  model: ollama/qwen3-14b-cc:latest
  permissions:
    - action: "*"
      resource: "*"
      effect: deny
    - action: local-tools_search_datasheets
      resource: "*"
      effect: allow
  ---
  ```
- **(n) Tool names (R69 (a), (b); second round).** The model request of the primary agent `build`, and of a
  sub-agent with no rules of its own, offered: `edit`, `execute`, `glob`, `grep`, `question`, `read`, `shell`,
  `skill`, `subagent`, `webfetch`, `websearch`, `write`, and the MCP tools as `local-tools_<tool>`
  (`describe_image`, `detect_objects`, `index_datasheets`, `ingest_url`, `list_datasheets`,
  `search_datasheets`, `transcribe_audio`, `web_search`). One request of the primary also listed
  `local-tools_local_generate`. Called in the runs: `subagent`, `read`, `glob`, `shell` and
  `local-tools_search_datasheets`.
````

## Impact
<!-- change-impact:begin - written by dad change-impact; do not edit -->
Affected ids: C15 (modified)
Stories citing them: S82 (open) cites C15
Tasks citing them: none
DONE work to review: none
No story covers: none
<!-- change-impact:end -->
