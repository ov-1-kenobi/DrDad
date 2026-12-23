# Change: opencode-harness-contract
Status: APPLIED 2026-12-23 (human)
Design: docs/DESIGN.md
Created: 2026-12-23

## Why
The owner's marker test of 2026-12-23 (S80, R68 (a)-(c)) admitted OpenCode v2.6.7 with one limit: `docs/measurements/opencode-20261223.md` reads `Verdict: ADMITTED-WITH-LIMITS no working directory in the payload`. R37 (c), (d) and R65 (f) ask that a measurement enters the LOCKED design as a contract before any story builds on it, so this change pins the measured facts, the limit, and the boundary of what was NOT measured. It wires nothing.

## What changes

### ADDED C15
````
### C15: R68 OpenCode harness admission - the marker test's measured facts, the one limit, the unmeasured boundary
- **Status: MEASURED 2026-12-23 against OpenCode v2.6.7 on Windows 11 (change `opencode-harness-contract`).**
  The record's verdict is `ADMITTED-WITH-LIMITS no working directory in the payload`. Per R37 (c) every fact
  below is a measurement against that binary, not vendor documentation. **Version stamp: these facts are
  true OF OpenCode v2.6.7.** A reader on any later version runs the procedure again before trusting them.
  **This contract wires nothing:** R68 (d), R68 (e) and R69 are built by later stories, on these facts only.
- **Evidence:** `docs/measurements/opencode-20261223.md` (the owner's run: marker `MK-20261223-C3`, model
  `ollama/qwen3.8-27b-cc:latest`, plugin runtime `Bun 1.4.4`); the procedure
  `docs/measurements/opencode-marker.md`; the capture of 2026-12-22 pinned under
  `harness-tests\opencode-marker\fixtures\` (marker `MK-20261222-B1`, the same version and model, the same
  shape and the same verdict). The machine is R65 (h)'s.
- **Enforced by `test-kit.ps1`** over the pinned capture - no case starts OpenCode or a model: the `T80.3`
  cases (the marker in the child session's refusing hook; lifecycle only; absent), the `T80.4` cases (the
  verdict, each limit, `NOT-RUN`), the `T80.5` cases (the record), and `T80.7 S80 AC4 (same run)`.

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
- **(c) The MCP declaration and the tool names.** `local-tools` was declared in `opencode.json` as below
  and was reachable; its tools appear as `<server>_<tool>`, e.g. `local-tools_search_datasheets`.
  ```
  { "mcp": { "servers": { "local-tools": { "type": "local",
      "command": ["<kit>\\local-tools\\bin\\Release\\net8.0\\local-tools.exe"],
      "environment": { "LOCALTOOLS_DOCS_DIR": "docs" },
      "codemode": false } } } }
  ```
  Only this shape was measured (`codemode: false`, one server, a one-element `command`).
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
- **(f) Refusing a call.** A `throw` inside the `execute.before` hook stopped the designated call before it
  ran: the event `session.tool.failed` has `executed: false` and the thrown message, the sub-agent received
  that message as the tool's error and did not retry, and there is no `evaluate` and no `execute.after`
  line for that call. The first call of the same sub-agent, not refused, ran.
- **(g) The limit: no working directory in a hook payload.** Every hook payload carries the session id
  (`sessionID`); NONE carries a working directory. The directory appears only in events, as
  `location.directory` (and `data.location.directory` on `session.created`). The gate log of R38 (b) needs
  both, so an adapter must take the directory from somewhere other than the hook payload, and from where
  is NOT measured: the story that builds the adapter measures that first and says so (R37 (c)).
- **(h) No person at the keyboard, and the Ollama route (R68 (a), (c)).**
  `opencode run --standalone --format json --auto -m ollama/<tag> "<prompt>"` ran to the end unattended
  and printed JSON LINES (`step_start`, `tool_use`, `text`, `step_finish`, `background_wait`). OpenCode
  listed Ollama's models on its own (`opencode models` shows `ollama/<tag>`), and the hooks fired with the
  Ollama-served model. Without `-m` a run used a cloud default model (2026-12-22). `test-kit.ps1` never
  starts OpenCode; its cases read the pinned capture.
- **(i) The UNMEASURED boundary - no story may rely on any of these (R37 (c), R65 (f)).** Each is measured
  with the procedure, and pinned by a change to this contract, before a story builds on it:
  1. A hook when a turn ENDS, and a refusal there. No `session.idle` event and no turn-end hook appeared
     in any run; the record reads `turn-end block: NOT-RUN`. `dad-guard.ps1` is a turn-end gate, so R68 (d)
     cannot wire it on this contract alone; the hook measured here is the one a per-tool-call gate
     (`dad-loopguard.ps1`) needs.
  2. A refusal by `effect = "deny"` in `evaluate` alone (the throw came first; `deny-only refusal: NOT-RUN`).
  3. Where an adapter obtains the working directory ((g)).
  4. The precedence between the user-level and the project-level configuration, and between `AGENTS.md`
     and `CLAUDE.md` in one project.
  5. A COMMAND folder and the command file format (the fixture holds no command; `Command folder read:
     NOT-RUN`), and user-level agents or plugins.
  6. Sub-agents that launch sub-agents (nesting).
  7. A system configuration in `%ProgramData%\opencode` or under `HKLM\SOFTWARE\Policies\opencode` (both
     absent on the machine), and the real user-level folder with `XDG_CONFIG_HOME` unset.
  8. Basalt as the model server under OpenCode (R68 (c)'s second half).
  9. Any OpenCode version other than v2.6.7, and any operating system other than Windows 11.
- **(j) Not in this contract.** The `harnesses.json` manifest of R68 (e), the `install.ps1` switch, the
  plugin adapter, teardown in `uninstall.ps1` (R37 (e)) and R69's generated files are not created or shaped
  here.
````

## Impact
<!-- change-impact:begin - written by dad change-impact; do not edit -->
Affected ids: C15 (added)
Stories citing them: none
Tasks citing them: none
DONE work to review: none
No story covers: C15
<!-- change-impact:end -->
