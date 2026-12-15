@echo off
REM dad.cmd - THE single entry point for every DrDad operation.
REM
REM   dad                       list the subcommands
REM   dad doc-stats -Findings   run doc-stats
REM   dad close-unit -Id T1.1 -Title "walking skeleton"
REM   dad doctor                same as dad-doctor
REM
REM WHY ONE ENTRY POINT:
REM  1. SHELL NEUTRALITY. This is a .cmd, so it runs identically from Git Bash, cmd and PowerShell, and
REM     Git Bash converts POSIX paths to Windows paths on the way in. The model never has to know which
REM     shell it is in, and never writes shell-specific syntax for a kit operation. Mixing shell dialects
REM     is how one run emitted `dir ... 2>nul` (cmd syntax under bash), got an EMPTY result with no error
REM     because bash wrote stderr to a file named nul, and repeated it 920 times.
REM  2. PERMISSIONS. Claude Code's allow list is per-executable. With 24 separate wrappers the model
REM     either gets a permission prompt per script - and prompts are what make agents stall and start
REM     improvising - or the allow list needs 24 entries that drift. One entry point needs one entry:
REM     Bash(dad:*).
REM  3. BREVITY. It replaces `powershell -ExecutionPolicy Bypass -File "C:\long\path\doc-stats.ps1"`.
REM     Shorter command lines are less for a 14-32B local model to get wrong.
REM
REM The individual <name>.cmd wrappers still exist and still work; this dispatches to them.

setlocal EnableExtensions DisableDelayedExpansion
set "KIT=%~dp0"
if "%KIT:~-1%"=="\" set "KIT=%KIT:~0,-1%"

set "SUB=%~1"
if "%SUB%"=="" goto :usage
if /i "%SUB%"=="-h" goto :usage
if /i "%SUB%"=="--help" goto :usage
if /i "%SUB%"=="help" goto :usage

REM Accept both `dad doctor` and `dad dad-doctor`; the kit's own scripts are named dad-*.
set "TARGET=%KIT%\%SUB%.cmd"
if exist "%TARGET%" goto :run
set "TARGET=%KIT%\dad-%SUB%.cmd"
if exist "%TARGET%" goto :run

echo dad: unknown subcommand '%SUB%'
echo.
goto :usage

:run
REM Hand the target everything after the subcommand EXACTLY as it was typed - the raw tail of the command
REM line, which is what the target wrapper forwards when it is run by its own name.
REM Until T46.23 a shift loop rebuilt the tail one numbered parameter at a time, and cmd.exe splits an
REM unquoted parameter at a comma, a semicolon and an equals sign: `dad source-tier S010,S011 secondary`,
REM the form source-tier and source-stats print as the next step, reached the script as three arguments.
REM The loop also stopped at the first empty "" argument, and it ran with delayed expansion on, which
REM removed every exclamation mark and caret an argument held.
REM  1. The tail is captured with delayed expansion OFF and with NO quotes around the assignment, so what
REM     the caller quoted is still inside quotes when cmd parses that line.
REM  2. A marker is appended to the capture. An ampersand or a pipe that reaches this script OUTSIDE
REM     quotes makes cmd end the assignment there and run the rest as a command of its own, and then the
REM     marker is not at the end of what was captured. That is refused: the target is not run with half
REM     of its arguments.
REM  3. Delayed expansion is on only for the lines that take the marker and the subcommand off again; what
REM     they produce is not parsed a second time. The text searched for is the first parameter as typed,
REM     and only a name that resolved to an existing wrapper gets this far.
REM  4. The target is run WITHOUT call, after delayed expansion is off again. call parses its line a
REM     second time (a quoted caret arrives doubled, a lone percent sign disappears). Without call, control
REM     does not come back here, so this script cannot pass an exit code on: the caller gets the exit code
REM     of the LAST command the target wrapper runs. A wrapper that runs anything after its script line
REM     (echo, pause, endlocal) has to keep the script's code and end with exit /b of it, or a failure
REM     comes back as 0 - T46.23 (j) in test-kit.ps1 holds every wrapper in this folder to that.
REM     The line after the hand-off is reached only when the target could not be started at all.
set "ARGS="
set ARGS=%* #dad-end#
setlocal EnableDelayedExpansion
if not "!ARGS:~-10!"==" #dad-end#" goto :split
set "ARGS=!ARGS:~0,-10!"
set "ARGS=!ARGS:*%1=!"
endlocal & "%TARGET%" %ARGS%
exit /b 1

:split
echo dad: cmd.exe cut the arguments at an ampersand or a pipe that was not inside double quotes, and ran
echo      what followed it as a command of its own. '%SUB%' was NOT run. Put that argument in double quotes.
exit /b 2

:usage
echo DrDad - one entry point for every kit operation. Works from Git Bash, cmd and PowerShell.
echo.
echo   Usage: dad ^<subcommand^> [args]
echo.
echo   Project state (read-only, safe to run any time):
echo     dad doc-stats                 the REAL counts - never estimate these
echo     dad doc-stats -Findings       computed state findings (the model must not author these)
echo     dad doc-stats -Contract C6    does contract C6 exist? settles it by grep
echo     dad motion-check ^<url^>       does the page MOVE? frames over time from ONE load; exit 0 moving, 1 static, 2 bad call, 3 no browser, 4 failed
echo     dad ux-run ^<scenario^>         run an FTUX scenario, leave evidence in grades\ux; exit 0 ok, 1 a step failed, 2 bad call, 3 no browser, 4 failed
echo     dad site-check [path]          the page's mechanical rules; exit 0 all pass, 1 a rule fails, 2 no file
echo     dad docs-find "question"      search the indexed corpus from the shell
echo     dad source-stats              citation integrity for /research
echo     dad source-tier S12 primary   YOU set a source's tier (asks at the console; -List shows what waits)
echo     dad archive-tasks -AllDone    move finished task bodies out of TASKS.md (-DryRun first; headings stay)
echo     dad data-stats                dataset integrity: do the files match docs\DATASETS.md?
echo     dad grade-trends              grade direction over time
echo     dad run-summary               wall-clock, files touched, findings, gate interventions, tokens - each with its source
echo     dad spend-log                 append this session's cloud token counts to _tmp\spend\spend-raw.jsonl (counts only)
echo     dad doctor                    readiness check; prints the fix commands
echo     dad dashboard [-ProjectDir ^<dir^>]   write _site\dash.html, the computed status page
echo.
echo   While a long pass runs (SECOND terminal):
echo     dad watch                     alerts when nothing has been written for 3 minutes.
echo                                   Nothing can interrupt a spiralling subagent - this makes the
echo                                   silence loud in minutes instead of hours. -IdleMinutes to tune.
echo.
echo   Closing work out (these VERIFY - they build, test, and commit):
echo     dad close-unit -Id T1.1 -Title "short title"
echo     dad proto-check -Title "topic"   a /proto pass's one check: build, test, commit "proto: topic" on green
echo     dad ratchet                   has the verification surface shrunk?
echo     dad gates-smoke               prove the real gates fire (not just that the files exist)
echo     dad gates-log -Query          read the gate-decision log, grades\gates-log.jsonl (-Gate, -Decision, -Last, -Count)
echo     dad recover-lost              what did a rewrite drop? -Restore puts it back
echo     dad free-locks                clear a build lock a left-over app process holds (MSB3026)
echo     dad tidy [-Fix]              list/clear project-root junk + empty _tmp\ scratch
echo     dad api-surface -Lookup Type  real signatures from the compiled assembly
echo.
echo   Changing a LOCKED design (a proposal; /change writes it):
echo     dad change-impact ^<name^>      validate docs\changes\^<name^>\proposal.md; write its Base: lines and Impact block
echo     dad change-apply ^<name^>       the OWNER runs it at a console: applies the proposal, re-locks, archives, one commit
echo     dad change-view ^<name^>        print docs\changes\^<name^>\proposal.md and the design text it replaces; read-only
echo.
echo   Project lifecycle:
echo     dad new-project general [dir] scaffold (the KIND is required and comes first)
echo     dad upgrade-project [dir]     retrofit an existing project to this kit
echo     dad reindex "<dir>\docs"      rebuild the RAG index
echo     dad publish-run -Transcript ^<f^> -ProjectDir ^<p^>   secret-scan + record a run in runs\ (commits, never pushes)
echo     dad scan-secrets              credential scan
echo.
echo   Knowledge corpora (cited banks projects consult instead of re-researching the web):
echo     dad env                       list knowledge environments (isolated trees under your profile)
echo     dad env new ^<name^>            create one; dad env remove archives to a dated zip (safe)
echo     dad corpus new ^<name^> -Env ^<e^>    scaffold a corpus + its CORPUS.md manifest
echo     dad corpus build ^<name^>       ingest per the manifest, then index
echo     dad corpus search ^<name^> "q"  semantic search of the corpus
echo.
echo   Kit maintenance:
echo     dad test-kit                  the validation gate; must print 0 failed
echo     dad package-kit [-OutDir d]   build the clean release zip (-Folder for an unzipped copy); refuses if scan-secrets finds anything
echo     dad sync-models -Report       reconcile Ollama with models.json
echo     dad use-model dev             switch model, then restart Claude Code
echo.
exit /b 1
