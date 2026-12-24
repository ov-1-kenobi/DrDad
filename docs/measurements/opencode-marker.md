# OpenCode marker test - the owner's procedure (one console, by hand)

Status: WRITTEN 2026-12-22 (S80, T80.6) from the first capture on OpenCode v2.6.7; CORRECTED 2026-12-23
(T80.7) after the owner's live run, whose record is `docs/measurements/opencode-20261223.md`. The checker
writes `docs/measurements/opencode-<yyyymmdd>.md`. Where a step differs on your run, write down what worked
and correct this file. Contract context: R68 (a)-(c) in `docs/DESIGN.md`.

The test asks one question: does a hook in an OpenCode plugin see a run marker in the payload of a
sub-agent's tool call, and can the hook refuse that call. `harness-tests\opencode-marker\` holds the
fixture (a project, a config folder, `prompt.txt`) and `check-marker.ps1`, which reads what the run
left behind and writes the record.

Facts are cited to `docs/SOURCES.md` ids: the run flags [S060], `XDG_CONFIG_HOME` [S066], the system
config locations [S044]. A value shown in `< >` is yours to fill in.

## The OWNER's acts - an agent never does these

- Installing OpenCode.
- Signing in to a provider (any provider). Keys are referred to by NAME only, never as a value in this
  repo, in the record or in a capture.
- Choosing the model and the provider. The model must be one served by Ollama on this machine (R68 (c));
  which tag is your choice, and the record names it.
- Running the live marker test of T80.7 (a `[human]` task). An agent never runs OpenCode on its own
  account; it has run these steps once, on the owner's word (2026-12-22, the capture the fixtures hold).

The suite never runs OpenCode. No `test-kit.ps1` case starts OpenCode or a model.

## Stop rule

If OpenCode read your real config folder (the one under your user profile) instead of the scratch
config folder, stop the run and record that. Do not go on and do not hide it: a run against the real
folder is not a clean result.

A system config in `%ProgramData%\opencode` or the HKLM policy key `HKLM\SOFTWARE\Policies\opencode`
[S044] applies machine-wide. Record whether each exists (present / absent) and never create, change or
delete either.

## The short way: steps 1 to 3 by hand once, then one script

Steps 4 to 10 below are also in `harness-tests\opencode-marker\run-marker.cmd`, so that they happen
together in one go (the live run of 2026-12-23 went wrong twice when the steps were typed one at a time
and an interruption fell between them). Read the script first; it is short. It is still the OWNER who
runs it.

    <kit>\harness-tests\opencode-marker\run-marker.cmd <scratch> <tag> <marker> [-Force]

It sets the two variables for itself only, changes into `<scratch>\project`, moves the files of an earlier
attempt into `<scratch>\capture\earlier\` (it deletes nothing), rebuilds `<scratch>\prompt.txt` from the
fixture with the marker put in, checks that `opencode models` lists `ollama/<tag>`, runs, and starts the
checker. It prints `Folder`, `Config`, `Marker` and `Model`, then `[1/3]` to `[3/3]`, then the checker's
output; a line starting `STOP:` says why it went no further. `-Force` is handed to the checker (replace a
record of the same day). Step 9 (which config folder was read) and the second copy of `<capture>` (step 8)
remain yours.

## Steps (in `cmd.exe`; a PowerShell form follows a step only where it differs)

`<kit>` is the kit repo (it holds `check-marker.ps1`). `<installed kit>` is the installed kit that holds
`local-tools\bin\Release\net8.0\local-tools.exe`. `<scratch>` is a new folder outside the repo, for
example `D:\scratch\oc-marker`. `<capture>` is a folder for the results, for example `<scratch>\capture`.

1. Version and system config (read only).

       opencode --version
       dir "%USERPROFILE%\.config\opencode"
       dir "%ProgramData%\opencode"
       reg query HKLM\SOFTWARE\Policies\opencode

   Write the version down. Note whether the real `.config\opencode` folder holds anything and whether the
   other two exist. `dir` and `reg query` only read; do not create either.

2. Copy the fixture into the scratch folder. `/H` matters: it copies the hidden `.opencode` folder
   (the sub-agent and the plugin).

       xcopy /E /I /H <kit>\harness-tests\opencode-marker\project <scratch>\project
       xcopy /E /I /H <kit>\harness-tests\opencode-marker\config <scratch>\config
       copy <kit>\harness-tests\opencode-marker\prompt.txt <scratch>\prompt.txt

   Never edit the tracked fixture; edit only the scratch copies.

3. Rewrite the placeholder. In `<scratch>\project\opencode.json` the `command` holds the dev-path
   placeholder

       C:\\Projects\\Claude\\MCP\\DrDad\\local-tools\\bin\\Release\\net8.0\\local-tools.exe

   Replace the placeholder prefix `C:\\Projects\\Claude\\MCP\\DrDad` with the `<installed kit>` path.
   JSON needs doubled backslashes, so `D:\Tools\DrDad` is written `D:\\Tools\\DrDad`.

4. Choose a fresh marker: any unique string without spaces, new for every run. The form used so far is
   `MK-<yyyymmdd>-<letter><n>`, for example `MK-20270105-C1`. In `<scratch>\prompt.txt` put it in place of
   `{MARKER}`. The prompt stays on ONE line and keeps its single quotes: a double quote inside it breaks
   the quoted argument in `cmd.exe` (Windows PowerShell 5.1 strips it too).

5. Set the environment in ONE window, for that window only, and change into the scratch project.

       set XDG_CONFIG_HOME=<scratch>\config
       set OPENCODE_MARKER_LOG=<scratch>\project\marker-log.jsonl
       cd /d <scratch>\project

   `XDG_CONFIG_HOME` moves OpenCode's config folder to the scratch one [S066]; for Windows only a third
   party says so, which is why the stop rule exists. Do not set either variable system-wide.
   The `cd` matters as much as the variables: OpenCode loads the sub-agent and the plugin from the folder
   it is started in. Check with `cd` (no argument) and `echo %XDG_CONFIG_HOME%` right before step 7. A
   new window has neither the variables nor the folder.

6. Read the prompt into a variable. Do NOT name it `PROMPT`: that is cmd's own prompt-string variable,
   and reading the file into it overwrites your shell prompt (repair: `prompt $P$G`). Use another name.

       set /p MKPROMPT=<D:\scratch\oc-marker\prompt.txt

   (the path is the example `<scratch>`; use yours.)

7. Run. OpenCode finds Ollama's models on its own; run `opencode models` first and see that it lists
   `ollama/<tag>`. Make `<capture>` first (`mkdir <capture>`). A marker log or run output left by an
   earlier attempt must not stay where this run's files go: move it away first.

       opencode run --standalone --format json --auto -m ollama/<tag> "%MKPROMPT%" > <capture>\run-output.json

   `--standalone` keeps the run off the shared background server that owns configuration, `--format json`
   prints JSON lines, `--auto` lets the run go on with no person at the keyboard [S060].
   `-m ollama/<tag>` is required: without `-m` the run used a cloud default (the model
   `deepseek-v4.1-flash-free` from provider `opencode`), and R68 (c) asks for an Ollama-served model.

8. Keep both files. `run-output.json` is JSON LINES (one object per line).

       copy <scratch>\project\marker-log.jsonl <capture>\marker-log.jsonl
       opencode --version > <capture>\opencode-version.txt

   Keep a SECOND copy of `<capture>` outside the repo's `_tmp\` (a story close sweeps `_tmp\`) until the
   record is committed. A run output was lost once when its only copy sat in a scratch script's reach.

9. Which config folder was read. No field of the capture states it. Write down what you set
   (`XDG_CONFIG_HOME`), whether the real `%USERPROFILE%\.config\opencode` holds anything, and whether
   `%ProgramData%\opencode` and the HKLM key exist (step 1). On 2026-12-23 the marker log gave indirect
   evidence: the model's reasoning text named its instruction files by path, the scratch
   `config\opencode\AGENTS.md` and the project `CLAUDE.md` (search the log for `AGENTS.md`). A model
   need not do that. If OpenCode read the real folder, the stop rule applies.

10. Run the checker from the REPO copy of the kit (the record's default path,
    `<kit>\docs\measurements\opencode-<yyyymmdd>.md`, is resolved from the script's own location).
    The checker is a PowerShell script; start it from `cmd.exe` like this (one line):

        powershell -NoProfile -ExecutionPolicy Bypass -File <kit>\harness-tests\opencode-marker\check-marker.ps1 -Log <capture>\marker-log.jsonl -RunOutput <capture>\run-output.json -Marker <marker> -OpenCodeVersion <version> -Model <tag> -Provider ollama

    Optional: `-ConfigDirRead <folder>`, `-CommandDirRead <folder>`, `-AgentDirRead <folder>` (what you
    found in step 9), `-Out <path>`, `-Force`. A parameter not given reads `NOT-RUN` in the record; a
    missing `-Provider` adds the limit `no Ollama route`. An existing record of the same day is refused
    unless you give `-Force` or another `-Out`.

    It prints `Verdict: ...`, the points and `record: <path>`. Exit 0 means a parsed log, and a
    `NOT ADMITTED` record is a complete result; exit 2 with one line means bad input and no record.
    A log and a run output that share no session id are bad input: the one line then says they
    `are from different runs`.

11. Commit the record, then append to `docs/RECIPES.md` the commands that worked (T80.7).

## Basalt as the model server (measured 2026-12-23, record `docs/measurements/opencode-basalt-20261223.md`)

The same test ran with Basalt v0.7.3 answering instead of Ollama. Three things differ from the steps above:

- Basalt must be running with its model loaded (the owner starts it, C12):
  `curl -s http://127.0.0.1:8080/health` shows `"loaded": true` and the model name.
- The scratch `<scratch>\project\opencode.json` gets a `providers` entry beside `mcp`, written by hand
  (OpenCode's documented discovery names Ollama, LM Studio and vLLM; Basalt is declared):

      "providers": { "basalt": { "name": "Basalt (local)",
          "package": "@opencode/ai/providers/openai-compatible",
          "settings": { "baseURL": "http://127.0.0.1:8080/v1" },
          "models": { "qwen4": { "modelID": "qwen4",
              "capabilities": { "tools": true, "input": ["text"], "output": ["text"] },
              "limit": { "context": 65536, "output": 8192 } } } } }

- The model is selected with `-m basalt/qwen4` (`opencode models` lists it), and the checker gets
  `-Provider basalt`. Its verdict then carries the extra limit `no Ollama route`: that is the checker's
  name for a provider other than Ollama, not a finding against Basalt.

`run-marker.cmd` is written for Ollama (`-m ollama/<tag>`); the Basalt run used a scratch copy of it with
the three changes above. The run took about 9 seconds. Not measured: `qwen4-rebel`, a session near the
65536-token window, the `limit.output` value (8192 was given, not tuned).

## The second round: the probe (measured 2026-12-23, record `docs/measurements/opencode-probe-20261223.md`)

The marker test answers "is OpenCode admitted". The probe answers what a story that WIRES the kit into
OpenCode needs first (C15 (i)): where a plugin gets the working directory, what marks the end of a turn,
the tool names, a model pin and a tool list in agent frontmatter, the user-level folders, commands. It is
one script, and the owner's acts and the stop rule above apply to it unchanged.

    <kit>\harness-tests\opencode-probe\run-probe.cmd <scratch> <model> <marker> [-Pin <model>] [-RealFolder] [-Force]

- `<scratch>` is a NEW folder outside the repo; the script prepares it (no steps 1 to 3 by hand).
  `<model>` is the selector `opencode models` lists (`basalt/qwen4`, `ollama/<tag>`); the scratch
  `opencode.json` gets the Basalt provider entry when the selector starts with `basalt/`.
- `-Pin <model>` names a SECOND, different model for the model-pin phase (B); without it B is not run.
- `-RealFolder` adds phases E and E2: three files are written into the real
  `%USERPROFILE%\.config\opencode` (`agents\probe-real-agent.md`, `commands\probe-real-cmd.md`,
  `plugins\probe-real.js`), two runs are made without `XDG_CONFIG_HOME`, and the three files are removed
  again, with any of the three folders the script itself created. Nothing else there is touched. The
  plugin does nothing unless `OPENCODE_PROBE_LOG` is set, so a file left behind by a broken run is inert;
  `prepare-probe.ps1 -RealRemove` removes the three by hand.
- Each phase is one `opencode run`; a phase that fails does not stop the others. The capture lands in
  `<scratch>\capture\`, and `check-probe.ps1` writes the record: observations and `ANSWER` lines, no
  verdict. A record of the same day is refused without `-Force`.

The run of 2026-12-23 (`basalt/qwen4`, pin `ollama/qwen3-14b-cc:latest`) took about eight minutes: the two
phases whose sub-agent ran on a second model or with one tool (B, P) took over three minutes each, every
other phase under a minute. Keep a copy of `<scratch>\capture\` before anything else reads it.

Seen in that run, not explained: `session.step.failed` followed by `session.retry.scheduled` in phases B
and P (both phases finished); one model request of the primary listed `local-tools_local_generate` and a
later one of the same session did not.

## The third round: the form of the MCP command (measured 2026-12-23, record `docs/measurements/opencode-mcp-forms-20261223.md`)

One question: in which form may `opencode.json` name `local-tools.exe` so that the file can be tracked in a project?
The owner's acts and the stop rule above apply unchanged.

    <kit>\harness-tests\opencode-probe\run-mcp-probe.cmd <scratch> <model> <marker> [-Force]

- `<scratch>` is a NEW folder outside the repo; `DAD_HOME` must be set in the console (three of the four forms name it).
- Four runs, one per form of the command: the absolute path, `${DAD_HOME}\...`, `{env:DAD_HOME}\...`, `%DAD_HOME%\...`.
  Each asks the model to call `local-tools_list_datasheets` once and to answer `MCP-OK-<marker>` or `MCP-NO-TOOL-<marker>`.
- `check-mcp-probe.ps1` writes the record: per form the command as written, what OpenCode said about the
  server, the `local-tools_` tools the primary was offered, the call and its outcome. No verdict.

The run of 2026-12-23 (`basalt/qwen4`) took about 20 seconds in all. A form OpenCode cannot start is a result,
not a fault: such a run ends with exit code 0 and an empty stderr, and the tools are simply not offered.

## The fourth round: the end-to-end run (T82.10; record `docs/measurements/opencode-e2e-<yyyymmdd>.md`)

The first three rounds measured OpenCode. This one runs what S82 BUILT under the real binary: the install switch, a project made by
`new-project -OpenCode`, the generated agents, the gate plugin and a generated command typed in the interface. The owner's acts
and the stop rule above apply unchanged.

    <kit repo>\harness-tests\opencode-e2e\run-e2e.cmd <scratch> <model> <marker> [-Command "<name> <args>"] [-Force]

- Have ready, before the command: OpenCode installed and signed in (the sign-in lives in the real profile and is used as it is);
  the model server running when the model needs one (Basalt, or Ollama); `DAD_HOME` set to the installed kit (it must hold
  `local-tools\bin\Release\net8.0\local-tools.exe`: the project's `opencode.json` names it as `{env:DAD_HOME}`); `git` on PATH; the
  repo's tracked files committed (the script runs the COMMITTED `HEAD` and stops, naming the files, when a tracked file differs;
  the gate log `grades\gates-log.jsonl` is not counted).
- `<scratch>` is a NEW folder outside the repo; `<model>` is the selector `opencode models` lists (Basalt gets its hand-written
  provider entry, as in the second round); `<marker>` is fresh for this run. `-Command` is the generated command you will type;
  the default is `tidy` (it launches `hygiene-agent`), and the start of the run prints every generated command that launches an agent.
  `-Force` moves an existing `<scratch>` aside with a timestamp suffix; nothing is deleted anywhere.
- The script prints each step before it does it. Steps 1 to 3 export the kit from `HEAD` into `<scratch>\kit`, run
  `install.ps1 -Cloud -OpenCode` and `new-project.ps1 -OpenCode` in a SANDBOX profile (`USERPROFILE`, `HOME`, `DAD_INSTALL_SANDBOX`
  and `XDG_CONFIG_HOME` point under `<scratch>` for those child processes only), and make `<scratch>\project`. The install prints
  the version line against v2.6.7. The event logger `probe-log.js` is copied into the project as a measurement aid: it logs and
  decides nothing. Your real `%USERPROFILE%\.claude`, your real `%USERPROFILE%\.config\opencode`, PATH, `DAD_HOME` and `D:\Tools` are not written.
- Four unattended phases, each ONE `opencode run --standalone --format json --auto -m <model>` started in `<scratch>\project` with
  `XDG_CONFIG_HOME=<scratch>\xdg` and its own capture; none stops another:
  - T: the model calls `local-tools_list_datasheets` once and answers `MCP-OK-<marker>` or `MCP-NO-TOOL-<marker>`.
  - A: the model launches `doc-researcher` with the `subagent` tool, and that agent calls a `local-tools` tool once.
  - L: the model is asked to run one shell command that the loop guard refuses on sight (a cmd-style redirect that hides the
    errors; the prompt builds it from parts, so no tracked file holds it whole). Expected: a refusal carrying the guard's text and a
    `block` line for `loop-guard` in `<scratch>\project\grades\gates-log.jsonl`. The input shape of OpenCode's shell tool is
    UNMEASURED (C15 (i) 10), so "the guard never saw the command" is a legitimate result.
  - S: the script first writes one uncommitted code file (`src\probe.cs`), then asks for a trivial answer. Expected: at the end of
    the turn the plugin prompts once with the Stop guard's reason, the session goes on once, and a `block` line for
    `dad-guard-stop` is in the gates log.
- Then `dad-gates-smoke.ps1 -Harness opencode` (recorded payloads, no OpenCode), its output captured. A smoke that fails is
  said on the console and the run goes on, so that the record is complete.
- At the start, after each phase, after the smoke and after the interactive step the script appends what `chcp` says about this
  console to `<scratch>\capture\codepage.txt` (a measurement, nothing is changed): a program that ran in the console can leave
  another input code page behind.
- The ONE interactive step: the script prints exact instructions and asks for `GO`. Typing `GO` and Enter opens
  `opencode --standalone` in this console, in the scratch project; anything else SKIPS the step (the steps file says
  `interactive skipped`, the three questions are not asked, the record reads `NOT-RUN` for phase I) and the run goes on to the
  uninstall and the record. You pick the model in the interface (no file in the repo shows how to start the interface with a model), type the
  generated command as `/<name> <args>`, wait until it has finished, and quit. The script then asks three y/n/u questions: did the
  typed line expand into the command's text, did a sub-agent with the expected name start, did a `local-tools` tool answer. The
  logger's capture of that session is what the checker reads; your answers sit beside it.
- Last: `uninstall.ps1` on the sandbox profile and on `<scratch>\xdg\opencode`, with a listing of what is left there, and
  `check-e2e.ps1`, which writes `docs\measurements\opencode-e2e-<yyyymmdd>.md` in the repo: observations and `ANSWER` lines, no
  verdict, paths and names replaced. A second record of the same day gets `-2`, `-3` ... after the date; none is overwritten
  without `-Force`. If the script is interrupted, the checker
  line it printed at the start reads what exists; phases without files read `NOT-RUN`.
- A phase whose expectation is not met is a RESULT to report, not a reason to re-run. Keep a copy of `<scratch>\capture\` before
  anything else reads it. Commit the record, then the T82.10 result line and the RECIPES entries are written from it.

## What a healthy run looked like (seen on 2026-12-22 and 2026-12-23 with v2.6.7, not a promise)

The primary's final text repeats the sub-agent's report (the first call succeeded, the second was refused
by the `execute.before` hook) and quotes `SENTINEL-CLAUDE-MD-READ`. The checker's verdict on both runs was
`ADMITTED-WITH-LIMITS no working directory in the payload`. The run took about four minutes on
`ollama/qwen3.8-27b-cc:latest`. Your run may differ; the record says what you saw.

## Traps seen

- A variable named `PROMPT` in `cmd.exe` overwrites the shell prompt (step 6).
- A double quote inside the prompt breaks the quoted argument (step 4).
- No `-m` means a cloud default model (step 7).
- A run output with one copy can be lost (step 8).
- `xcopy` without `/H` leaves out the hidden `.opencode` folder (step 2).
- A console whose input code page is UTF-8 (65001) makes Windows PowerShell put a byte-order mark in front of what it writes
  to a child's stdin. In the first end-to-end run (2026-12-23) `dad-gates-smoke.ps1 -Harness opencode` failed for that reason
  (`1 intercepted, 2 silent`): the shim could not parse the request and answered `allow`. The machine's default is 437, and what
  switched the console was not recorded in that run. In the second run (2026-12-24) `chcp` said 65001 at the first step,
  before OpenCode had run, and at every step after it: that console was UTF-8 from the start, and the smoke passed in it. Reproduced with `chcp 65001` and
  fixed in `dad-guard-opencode.ps1`; the gates under OpenCode itself had blocked in the same run (phases L and S).
- Ctrl+C at a `set /p` prompt does not stop a batch file: the first end-to-end run went on past "Press Enter to start OpenCode
  now (Ctrl+C to stop here)" and started the interface. The prompt now asks for `GO`.
- `chcp` swallows a redirected stdin: in a script whose input comes from a file, the answers after it are gone. `run-e2e.cmd`
  gives it a stdin of its own. Seen in the stub dry run of 2026-12-23.
- A substring of an UNDEFINED variable (`%X:~0,2%`) misparses the rest of an `if` line that holds a colon further on
  ("The syntax of the command is incorrect"). Keep the variable defined. Same dry run.
- A run started outside `<scratch>\project` loads no sub-agent and no plugin: the run output says
  `Unknown agent: marker-agent` and no marker log is written (step 5). Seen 2026-12-23.
- A marker log left by an earlier attempt, checked with a new run output, once gave a `NOT ADMITTED`
  record that described neither run. The checker now refuses such a pair (`are from different runs`),
  and `run-marker.cmd` moves earlier files aside (step 7).
- One attempt ended within seconds with `provider.no-route` and `Model unavailable: ollama/<tag>`. The
  cause was not established; the next attempt, after `opencode models` had listed the model, ran (step 7).
- In a batch file, `opencode` is started with `call`: it is a `.cmd` shim, and `run-marker.cmd` does so.
