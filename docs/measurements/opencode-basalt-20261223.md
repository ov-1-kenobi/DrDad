# OpenCode marker test - the record (R68, S80)

Verdict: ADMITTED-WITH-LIMITS no working directory in the payload, no Ollama route

## Run

- Date: 2026-12-23 (the day check-marker.ps1 wrote this record)
- Machine: One NVIDIA RTX 5080 16 GB, 62 GB system memory, Windows 11.
- OpenCode version: v2.6.7
- Model: qwen4
- Provider: basalt
- Marker: MK-20261223-D1
- Config folder read: D:\scratch\oc-marker4-basalt\config\opencode
- Command folder read: NOT-RUN
- Agent folder read: D:\scratch\oc-marker4-basalt\project\.opencode\agents
- CLAUDE.md read: yes (text match: the sentinel line is in the run output)
- MCP tool names seen: local-tools_search_datasheets (names of the form <server>_<tool>)
- Tool names seen in hook payloads: local-tools_search_datasheets, subagent
- Sub-agent launched: yes (agent marker-agent)
- Sub-agent depth: 1 (the child session has the primary session as its parent; deeper levels are not looked for)

## Points (each answered with what was observed; NOT-RUN where the log shows nothing)

- sub-agent hook fires: yes
- turn-end block: NOT-RUN
- payload session id: yes
- payload working directory: no
- what the throw did: execute.before-throw; executed False
- plugin runtime: Bun 1.4.4
- powershell.exe start: yes
- config path read: D:\scratch\oc-marker4-basalt\config\opencode
- deny-only refusal: NOT-RUN (no call in the capture is refused by deny in evaluate alone; the log cannot show it)

## Limits

- no working directory in the payload
- no Ollama route

## Event types seen in the log

- agent.updated
- artifact.updated
- command.updated
- experimental.job.updated
- integration.updated
- mcp.resources.changed
- mcp.status.changed
- model.updated
- plugin.updated
- provider.updated
- reference.updated
- session.created
- session.execution.started
- session.execution.succeeded
- session.inbox.delivered
- session.inbox.enqueued
- session.instructions.updated
- session.reasoning.delta
- session.reasoning.ended
- session.reasoning.started
- session.renamed
- session.step.ended
- session.step.first-token
- session.step.started
- session.step.streamed
- session.text.delta
- session.text.ended
- session.text.started
- session.tool.called
- session.tool.failed
- session.tool.input.ended
- session.tool.input.started
- session.tool.progress
- session.tool.success
- session.usage.updated
- skill.updated
- websearch.updated

## Run output line types seen

- background_wait
- step_finish
- step_start
- text
- tool_use
