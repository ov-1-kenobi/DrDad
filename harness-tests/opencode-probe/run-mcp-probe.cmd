@echo off
rem OpenCode probe, round 3 (S82 T82.4; contract C15 (c)): the FORM of the local-tools command in opencode.json.
rem The OWNER runs this at a console; an agent and the suite never do. Read it before you run it.
rem
rem Usage: run-mcp-probe.cmd <scratch> <model> <marker> [-Force]
rem   <scratch>  a NEW folder outside the repo, e.g. D:\scratch\oc-probe2 (this script prepares it)
rem   <model>    the selector OpenCode lists, e.g. basalt/qwen4 or ollama/qwen3.8-27b-cc:latest
rem   <marker>   a fresh marker for THIS run, e.g. MK-20261224-M1
rem   -Force     replace a record of the same day (handed to check-mcp-probe.ps1)
rem
rem Four runs, each ONE "opencode run" in the scratch project with a different opencode.json:
rem   absolute   the real path of the installed local-tools.exe (the only form measured so far)
rem   dollar     the path written with a dollar sign and braces around DAD_HOME (what a project's .mcp.json holds)
rem   env        the path written with braces and the prefix env: before DAD_HOME
rem   percent    the path written with percent signs around DAD_HOME
rem Each run asks the model to call local-tools_list_datasheets once. The plugin logs which tools the model
rem was offered and what OpenCode said about the MCP server. A form OpenCode cannot start is a RESULT, not a
rem fault of this script. If a run hangs, Ctrl+C it and answer N to "Terminate batch job"; the next form runs.
rem Written: <scratch> and the record under the kit's docs\measurements\. The real user-level config folder
rem is not used (XDG_CONFIG_HOME points at <scratch>\config for this script only).
setlocal
set "PBSCRATCH=%~f1"
set "PBMODEL=%~2"
set "PBMARKER=%~3"
set "PBHERE=%~dp0"
set "PBFORCE="
if "%PBMARKER%"=="" echo Usage: run-mcp-probe.cmd ^<scratch^> ^<model^> ^<marker^> [-Force] & exit /b 2
if /i "%~4"=="-Force" set "PBFORCE=-Force"
if not "%~4"=="" if not defined PBFORCE echo STOP: unknown argument %~4 & exit /b 2
if not defined DAD_HOME echo STOP: DAD_HOME is not set - three of the four forms name it & exit /b 2
if not exist "%DAD_HOME%\local-tools\bin\Release\net8.0\local-tools.exe" echo STOP: no local-tools.exe under %DAD_HOME% & exit /b 2
where opencode >nul
if errorlevel 1 echo STOP: opencode is not on PATH & exit /b 2

echo [prepare]
powershell -NoProfile -ExecutionPolicy Bypass -File "%PBHERE%prepare-probe.ps1" -Scratch "%PBSCRATCH%" -Model "%PBMODEL%" -Marker "%PBMARKER%"
if errorlevel 1 exit /b 2

rem For this script only: the scratch config folder, and the marker.
set "XDG_CONFIG_HOME=%PBSCRATCH%\config"
set "OPENCODE_PROBE_MARKER=%PBMARKER%"
set "PBCAP=%PBSCRATCH%\capture"
rem OpenCode loads opencode.json and the plugin from the folder it is started in.
cd /d "%PBSCRATCH%\project"
if errorlevel 1 echo STOP: cannot change into %PBSCRATCH%\project & exit /b 2
echo Folder   : %CD%
echo Config   : %XDG_CONFIG_HOME%
echo Marker   : %PBMARKER%
echo Model    : %PBMODEL%
echo DAD_HOME : %DAD_HOME%

echo.
echo [info] version, models ...
call opencode --version > "%PBCAP%\opencode-version.txt" 2>&1
call opencode models > "%PBCAP%\models.txt" 2>&1
findstr /l /c:"%PBMODEL%" "%PBCAP%\models.txt" >nul
if errorlevel 1 echo STOP: opencode models does not list %PBMODEL% - see %PBCAP%\models.txt & exit /b 1
echo        %PBMODEL% is listed.

echo.
echo Each form prints nothing while it works.
call :form absolute
call :form dollar
call :form env
call :form percent

echo.
echo [check] check-mcp-probe.ps1 ...
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%PBHERE%check-mcp-probe.ps1" -Capture "%PBCAP%" -Marker "%PBMARKER%" -Model "%PBMODEL%" %PBFORCE%
exit /b %errorlevel%

:form
rem %1 = the form name; prepare-probe.ps1 writes the project's opencode.json in that form and the prompt.
powershell -NoProfile -ExecutionPolicy Bypass -File "%PBHERE%prepare-probe.ps1" -McpForm %~1 -Scratch "%PBSCRATCH%" -Model "%PBMODEL%" -Marker "%PBMARKER%"
if errorlevel 1 echo [form %~1] not prepared - skipped & exit /b 0
set "OPENCODE_PROBE_PHASE=M-%~1"
set "OPENCODE_PROBE_LOG=%PBCAP%\probe-log-M-%~1.jsonl"
set "PBTEXT="
set /p PBTEXT=<"%PBSCRATCH%\prompts\M.txt"
if not defined PBTEXT echo [form %~1] no prompt file - skipped & exit /b 0
echo [form %~1] %TIME% ...
call opencode run --standalone --format json --auto -m %PBMODEL% "%PBTEXT%" > "%PBCAP%\run-output-M-%~1.jsonl" 2> "%PBCAP%\run-stderr-M-%~1.txt"
echo            %TIME% exit code %errorlevel%
exit /b 0
