# OpenCode probe, round 3 - the form of the local-tools command in opencode.json (S82 T82.4, contract C15 (c))

This record lists observations and gives no verdict. Each form is one headless run in the same scratch
project with a different opencode.json; a form with no files reads NOT-RUN. Written by
`harness-tests\opencode-probe\check-mcp-probe.ps1`.

## Run

- Date: 2026-12-23 (the day check-mcp-probe.ps1 wrote this record)
- OpenCode version: v2.6.7
- Model: basalt/qwen4
- Marker: MK-20261223-M1
- The asked call: local-tools_list_datasheets, once; the reply MCP-OK-<marker> after it, or MCP-NO-TOOL-<marker> with no such tool

## Form absolute - the real path of the installed local-tools.exe (the form C15 (c) measured)

- command as written in opencode.json: D:\Tools\DrDad\local-tools\bin\Release\net8.0\local-tools.exe
- run output: 6 line(s); plugin log: 122 line(s)
- the run's stderr: empty
- plugin loaded: user, project
- ctx.mcp.list() (setup): ok; result: {"location":{"directory":"D:\\scratch\\oc-probe2\\project"},"data":[]}
- ctx.mcp.list() (first-hook): ok; result: {"location":{"directory":"D:\\scratch\\oc-probe2\\project"},"data":[{"name":"local-tools","status":{"status":"connected"}}]}
- event mcp.status.changed: {"server":"local-tools"}
- event integration.updated: {}
- event mcp.resources.changed: {"server":"local-tools"}
- local-tools tools offered to agent build: 8 - local-tools_describe_image, local-tools_detect_objects, local-tools_index_datasheets, local-tools_ingest_url, local-tools_list_datasheets, local-tools_search_datasheets, local-tools_transcribe_audio, local-tools_web_search
- tools called (execute.before): local-tools_list_datasheets
- tool outcome: local-tools_list_datasheets: success
- last text of the run: MCP-OK-MK-20261223-M1
- ANSWER form absolute: local-tools tools offered to the primary: yes (8); local-tools_list_datasheets called: yes; its outcome: success; the reply: MCP-OK

## Form dollar - ${DAD_HOME}\local-tools\... (the form a project's .mcp.json holds)

- command as written in opencode.json: ${DAD_HOME}\local-tools\bin\Release\net8.0\local-tools.exe
- run output: 3 line(s); plugin log: 80 line(s)
- the run's stderr: empty
- plugin loaded: user, project
- ctx.mcp.list() (setup): ok; result: {"location":{"directory":"D:\\scratch\\oc-probe2\\project"},"data":[]}
- event mcp.status.changed: {"server":"local-tools"}
- event integration.updated: {}
- local-tools tools offered to agent build: 0
- tools called (execute.before): none
- last text of the run: MCP-NO-TOOL-MK-20261223-M1
- ANSWER form dollar: local-tools tools offered to the primary: no (0); local-tools_list_datasheets called: no; its outcome: none; the reply: MCP-NO-TOOL

## Form env - {env:DAD_HOME}\local-tools\...

- command as written in opencode.json: {env:DAD_HOME}\local-tools\bin\Release\net8.0\local-tools.exe
- run output: 6 line(s); plugin log: 123 line(s)
- the run's stderr: empty
- plugin loaded: user, project
- ctx.mcp.list() (setup): ok; result: {"location":{"directory":"D:\\scratch\\oc-probe2\\project"},"data":[]}
- ctx.mcp.list() (first-hook): ok; result: {"location":{"directory":"D:\\scratch\\oc-probe2\\project"},"data":[{"name":"local-tools","status":{"status":"connected"}}]}
- event mcp.status.changed: {"server":"local-tools"}
- event integration.updated: {}
- event mcp.resources.changed: {"server":"local-tools"}
- local-tools tools offered to agent build: 9 - local-tools_describe_image, local-tools_detect_objects, local-tools_index_datasheets, local-tools_ingest_url, local-tools_list_datasheets, local-tools_local_generate, local-tools_search_datasheets, local-tools_transcribe_audio, local-tools_web_search
- tools called (execute.before): local-tools_list_datasheets
- tool outcome: local-tools_list_datasheets: success
- last text of the run: MCP-OK-MK-20261223-M1
- ANSWER form env: local-tools tools offered to the primary: yes (9); local-tools_list_datasheets called: yes; its outcome: success; the reply: MCP-OK

## Form percent - %DAD_HOME%\local-tools\...

- command as written in opencode.json: %DAD_HOME%\local-tools\bin\Release\net8.0\local-tools.exe
- run output: 3 line(s); plugin log: 80 line(s)
- the run's stderr: empty
- plugin loaded: user, project
- ctx.mcp.list() (setup): ok; result: {"location":{"directory":"D:\\scratch\\oc-probe2\\project"},"data":[]}
- event mcp.status.changed: {"server":"local-tools"}
- event integration.updated: {}
- local-tools tools offered to agent build: 0
- tools called (execute.before): none
- last text of the run: MCP-NO-TOOL-MK-20261223-M1
- ANSWER form percent: local-tools tools offered to the primary: no (0); local-tools_list_datasheets called: no; its outcome: none; the reply: MCP-NO-TOOL

## The four forms side by side

- ANSWER form absolute: local-tools tools offered to the primary: yes (8); local-tools_list_datasheets called: yes; its outcome: success; the reply: MCP-OK
- ANSWER form dollar: local-tools tools offered to the primary: no (0); local-tools_list_datasheets called: no; its outcome: none; the reply: MCP-NO-TOOL
- ANSWER form env: local-tools tools offered to the primary: yes (9); local-tools_list_datasheets called: yes; its outcome: success; the reply: MCP-OK
- ANSWER form percent: local-tools tools offered to the primary: no (0); local-tools_list_datasheets called: no; its outcome: none; the reply: MCP-NO-TOOL

## Not measured here

- Any other form of the command (a relative path, a bare name found on PATH, a wrapper script).
- More than one element in the command array, and any other OpenCode version or operating system.
