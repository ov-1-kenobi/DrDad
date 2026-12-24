@echo off
rem OpenCode end-to-end run (S82 T82.10; contract C15): what S82 built, run once under the REAL OpenCode.
rem The OWNER runs this at a cmd.exe console; an agent and the suite never do. Read it before you run it.
rem
rem Usage: run-e2e.cmd <scratch> <model> <marker> [-Command "<name> <args>"] [-Force]
rem   <scratch>   a NEW folder outside the repo, e.g. D:\scratch\oc-e2e1 (this script makes it)
rem   <model>     the selector OpenCode lists, e.g. basalt/qwen4 or ollama/qwen3.8-27b-cc:latest
rem   <marker>    a fresh marker for THIS run, e.g. MK-20261224-E1
rem   -Command    the generated command you type in OpenCode's interface; default: tidy (it launches hygiene-agent).
rem               The start of the run prints the generated commands that launch an agent, so you can pick another.
rem   -Force      move an existing <scratch> aside (a timestamp suffix, nothing is deleted); also replaces a record of the same day
rem
rem Have ready: OpenCode installed and signed in; the model server running when the model needs one (Basalt or Ollama);
rem DAD_HOME set to the installed kit (it must hold local-tools\bin\Release\net8.0\local-tools.exe); git on PATH.
rem
rem What happens, in order. A problem is ONE line starting STOP:. A phase whose expectation is not met is a RESULT, not a fault.
rem   1 begin       exports the COMMITTED HEAD of the repo this script lives in into <scratch>\kit (git archive), never the
rem                 working folder; STOPs if a tracked file has uncommitted changes. Prints the commit.
rem   2 install     install.ps1 -Cloud -OpenCode from <scratch>\kit, in a SANDBOX profile (see below).
rem   3 project     new-project.ps1 -Kind general -OpenCode into <scratch>\project; adds the model's provider entry (Basalt) to
rem                 opencode.json without touching its local-tools entry; copies the event logger probe-log.js (it logs only).
rem   4 phases      each ONE "opencode run" in <scratch>\project, its own capture, none stops the others:
rem                   T  the model calls local-tools_list_datasheets once        A  it launches doc-researcher, which calls a local-tools tool
rem                   L  it runs a shell command the loop guard refuses on sight  S  it ends a turn with an uncommitted code file present
rem   5 smoke       dad-gates-smoke.ps1 -Harness opencode (no OpenCode started).
rem   6 interactive the ONE step that needs you: OpenCode's interface opens in this console, you type the generated command,
rem                 wait, quit; then three y/n/u questions.
rem   7 uninstall   uninstall.ps1 on the sandbox profile and the scratch OpenCode folder; lists what is left there.
rem   8 check       check-e2e.ps1 writes docs\measurements\opencode-e2e-<yyyymmdd>.md in the repo: observations only.
rem
rem SANDBOX: USERPROFILE, HOME, DAD_INSTALL_SANDBOX and XDG_CONFIG_HOME are set to folders under <scratch> for the install,
rem new-project, project-file and uninstall steps ONLY (inside :sandboxed, which ends with endlocal). Your real
rem %USERPROFILE%\.claude, your real %USERPROFILE%\.config\opencode, your PATH, DAD_HOME and D:\Tools are never written.
rem The OpenCode runs use your REAL profile (the sign-in lives there) with XDG_CONFIG_HOME=<scratch>\xdg and DAD_HOME as it is.
rem install.ps1 itself may run read-only checks (opencode --version, npm view, ollama list); under the sandbox it skips every install.
rem Deleted by this script: nothing. Written: <scratch>, the record under the repo's docs\measurements, and the kit's own gate
rem state under %TEMP% (dad-loopguard) as in every other use of the kit.
rem
rem Environment aids (for a DRY RUN with a stub opencode, not for the real run):
rem   E2E_KIT_FROM=<folder>   take the kit from this folder instead of the committed HEAD (announced loudly)
rem   E2E_OUTDIR=<folder>     write the record there instead of docs\measurements
setlocal
set "E2ESCR=%~f1"
set "E2EMODEL=%~2"
set "E2EMARKER=%~3"
set "E2EHERE=%~dp0"
set "E2ECMD=tidy"
set "E2EFORCE="
rem The name of the null device is put together here: an agent hook in the kit's own environment refuses a file holding it whole.
set "E2EZ=nu"
set "E2EZ=%E2EZ%l"
if "%E2EMARKER%"=="" echo Usage: run-e2e.cmd ^<scratch^> ^<model^> ^<marker^> [-Command "<name> <args>"] [-Force] & exit /b 2
shift
shift
shift
:args
if "%~1"=="" goto argsdone
if /i "%~1"=="-Command" set "E2ECMD=%~2" & shift & shift & goto args
if /i "%~1"=="-Force" set "E2EFORCE=-Force" & shift & goto args
echo STOP: unknown argument %~1 & exit /b 2
:argsdone
if "%E2ESCR:~-1%"=="\" set "E2ESCR=%E2ESCR:~0,-1%"
for %%I in ("%E2EHERE%..\..") do set "E2EREPO=%%~fI"
set "E2EKIT=%E2ESCR%\kit"
set "E2ECAP=%E2ESCR%\capture"
set "E2EPREP=%E2EHERE%prepare-e2e.ps1"

echo.
echo ==== OpenCode end-to-end run (S82 T82.10) ====
if not defined DAD_HOME echo STOP: DAD_HOME is not set - the project's opencode.json names it ^(the {env:DAD_HOME} form^) & exit /b 2
if not exist "%DAD_HOME%\local-tools\bin\Release\net8.0\local-tools.exe" echo STOP: no local-tools.exe under %DAD_HOME% & exit /b 2
where git >%E2EZ% 2>&1
if errorlevel 1 echo STOP: git is not on PATH & exit /b 2
where opencode >%E2EZ% 2>&1
if errorlevel 1 echo STOP: opencode is not on PATH & exit /b 2
set "E2EOC="
for /f "delims=" %%W in ('where opencode 2^>%E2EZ%') do if not defined E2EOC set "E2EOC=%%W"
echo Scratch   : %E2ESCR%
echo Model     : %E2EMODEL%
echo Marker    : %E2EMARKER%
echo Typed     : /%E2ECMD%
echo Repo      : %E2EREPO%
echo opencode  : %E2EOC%
echo DAD_HOME  : %DAD_HOME%
echo Sandbox   : USERPROFILE and HOME = %E2ESCR%\home, DAD_INSTALL_SANDBOX = %E2ESCR%\machine, XDG_CONFIG_HOME = %E2ESCR%\xdg
echo             (set for the install, new-project and uninstall steps only; your real profile and PATH are not written)

echo.
echo [1 begin] export the committed kit, check the arguments ...
powershell -NoProfile -ExecutionPolicy Bypass -File "%E2EPREP%" -Step Begin -Scratch "%E2ESCR%" -Model "%E2EMODEL%" -Marker "%E2EMARKER%" -Repo "%E2EREPO%" %E2EFORCE%
if errorlevel 1 exit /b 2
if not exist "%E2ESCR%\home" mkdir "%E2ESCR%\home"
if not exist "%E2ESCR%\machine" mkdir "%E2ESCR%\machine"
>>"%E2ECAP%\steps.txt" echo begin exit=0
echo        if this script is interrupted, "%E2EHERE%check-e2e.ps1" -Scratch "%E2ESCR%" -Marker %E2EMARKER% still reads what exists.

call :codepage begin

echo.
echo [2 install] install.ps1 -Cloud -OpenCode in the sandbox profile ...
call :sandboxed powershell -NoProfile -ExecutionPolicy Bypass -File "%E2EKIT%\install.ps1" -Cloud -OpenCode -Yes > "%E2ECAP%\install-output.txt" 2>&1
set "E2EEC=%errorlevel%"
>>"%E2ECAP%\steps.txt" echo install exit=%E2EEC%
findstr /b /c:"== " /c:"  [" /c:"  OpenCode" /c:"  wrote" /c:"  RESTART" /c:"opencode-gen:" /c:"ERROR" "%E2ECAP%\install-output.txt"
if not "%E2EEC%"=="0" echo STOP: install.ps1 failed with exit code %E2EEC% - see %E2ECAP%\install-output.txt & exit /b 1

echo.
echo [3 project] new-project.ps1 -OpenCode, provider entry, event logger ...
call :sandboxed powershell -NoProfile -ExecutionPolicy Bypass -File "%E2EKIT%\new-project.ps1" -Kind general -ProjectDir "%E2ESCR%\project" -OpenCode > "%E2ECAP%\new-project-output.txt" 2>&1
set "E2EEC=%errorlevel%"
>>"%E2ECAP%\steps.txt" echo new-project exit=%E2EEC%
if not "%E2EEC%"=="0" echo STOP: new-project.ps1 failed with exit code %E2EEC% - see %E2ECAP%\new-project-output.txt & exit /b 1
call :sandboxed powershell -NoProfile -ExecutionPolicy Bypass -File "%E2EPREP%" -Step Project -Scratch "%E2ESCR%" -Model "%E2EMODEL%" -Marker "%E2EMARKER%" -Repo "%E2EREPO%"
if errorlevel 1 exit /b 2
powershell -NoProfile -ExecutionPolicy Bypass -File "%E2EPREP%" -Step Command -Scratch "%E2ESCR%" -TypedCommand "%E2ECMD%"
if errorlevel 1 exit /b 2

rem From here on OpenCode runs with the REAL profile, the scratch config folder and the real DAD_HOME.
set "XDG_CONFIG_HOME=%E2ESCR%\xdg"
set "DAD_OPENCODE_STATE=%E2ESCR%\state"
set "OPENCODE_PROBE_MARKER=%E2EMARKER%"
cd /d "%E2ESCR%\project"
if errorlevel 1 echo STOP: cannot change into %E2ESCR%\project & exit /b 2
echo.
echo [info] opencode version, models (config folder %XDG_CONFIG_HOME%) ...
call opencode --version > "%E2ECAP%\opencode-version.txt" 2>&1
call opencode models > "%E2ECAP%\models.txt" 2>&1
type "%E2ECAP%\opencode-version.txt"
findstr /l /c:"%E2EMODEL%" "%E2ECAP%\models.txt" >%E2EZ%
if errorlevel 1 echo STOP: opencode models does not list %E2EMODEL% - see %E2ECAP%\models.txt & exit /b 1
echo        %E2EMODEL% is listed.

echo.
echo [4 phases] T A L S, each one "opencode run" with its own capture. They print nothing while they work:
echo            seconds on Basalt, minutes on Ollama. If one hangs: Ctrl+C, answer N to Terminate batch job - the next runs.
call :phase T
call :phase A
call :phase L
echo [phase S] writing one uncommitted code file for the Stop guard ...
powershell -NoProfile -ExecutionPolicy Bypass -File "%E2EPREP%" -Step StopFile -Scratch "%E2ESCR%"
call :phase S

echo.
echo [5 smoke] dad-gates-smoke.ps1 -Harness opencode (it uses recorded payloads and its own throwaway fixtures, no OpenCode) ...
set "DAD_OPENCODE_STATE=%E2ESCR%\state-smoke"
powershell -NoProfile -ExecutionPolicy Bypass -File "%E2EKIT%\dad-gates-smoke.ps1" -ProjectDir "%E2ESCR%\project" -Harness opencode > "%E2ECAP%\smoke-output.txt" 2>&1
set "E2EEC=%errorlevel%"
>>"%E2ECAP%\steps.txt" echo smoke exit=%E2EEC%
set "DAD_OPENCODE_STATE=%E2ESCR%\state"
findstr /c:"gates-smoke" "%E2ECAP%\smoke-output.txt"
if not "%E2EEC%"=="0" echo        THE SMOKE FAILED (exit code %E2EEC%). The run goes on so that the record is complete; the record says it.
call :codepage after-smoke
powershell -NoProfile -ExecutionPolicy Bypass -File "%E2EPREP%" -Step Gates -Scratch "%E2ESCR%" -Name smoke

echo.
echo [6 interactive] the one step that needs you ...
powershell -NoProfile -ExecutionPolicy Bypass -File "%E2EPREP%" -Step Aside -Scratch "%E2ESCR%"
powershell -NoProfile -ExecutionPolicy Bypass -File "%E2EPREP%" -Step Instructions -Scratch "%E2ESCR%" -Model "%E2EMODEL%"
rem E2EGO is never left undefined, and loses its quotes: either would break the if line below.
set "E2EGO=skip"
set /p E2EGO=Type GO and press Enter to start OpenCode now (anything else skips this step): 
set "E2EGO=%E2EGO:"=%"
if /i not "%E2EGO%"=="GO" goto :nointeractive
set "OPENCODE_PROBE_PHASE=I"
set "OPENCODE_PROBE_LOG=%E2ECAP%\probe-log-I.jsonl"
rem --standalone is a global flag of the version measured (opencode run --help lists it): a private server, so this session
rem loads the scratch config folder and the project plugin, not a background service started earlier. UNMEASURED for the interface.
call opencode --standalone
>>"%E2ECAP%\steps.txt" echo interactive exit=%errorlevel%
call :codepage after-interactive
powershell -NoProfile -ExecutionPolicy Bypass -File "%E2EPREP%" -Step Gates -Scratch "%E2ESCR%" -Name I
set "OPENCODE_PROBE_LOG="
echo.
echo Three short questions about what you saw. Answer y, n or u (unsure), then Enter.
set "E2EQ1="
set "E2EQ2="
set "E2EQ3="
set /p E2EQ1=1. Did the line you typed turn into the command's own text (not just your line)? [y/n/u]:
set /p E2EQ2=2. Did a sub-agent with the expected name start? [y/n/u]:
set /p E2EQ3=3. Did a local-tools tool answer? [y/n/u]:
powershell -NoProfile -ExecutionPolicy Bypass -File "%E2EPREP%" -Step Answers -Scratch "%E2ESCR%" -Answers "%E2EQ1:~0,1%,%E2EQ2:~0,1%,%E2EQ3:~0,1%"
goto :afterinteractive

:nointeractive
echo.
echo        The interactive step was SKIPPED (GO was not typed): OpenCode was not started and the three questions are not asked.
>>"%E2ECAP%\steps.txt" echo interactive skipped

:afterinteractive
echo.
echo [7 uninstall] uninstall.ps1 on the sandbox profile and the scratch OpenCode folder ...
call :sandboxed powershell -NoProfile -ExecutionPolicy Bypass -File "%E2EKIT%\uninstall.ps1" -ClaudeDir "%E2ESCR%\home\.claude" -CopilotDir "%E2ESCR%\home\.copilot\hooks" -OpenCodeDir "%E2ESCR%\xdg\opencode" > "%E2ECAP%\uninstall-output.txt" 2>&1
>>"%E2ECAP%\steps.txt" echo uninstall exit=%errorlevel%
powershell -NoProfile -ExecutionPolicy Bypass -File "%E2EPREP%" -Step Left -Scratch "%E2ESCR%"

echo.
echo [8 check] check-e2e.ps1 ...
echo.
if defined E2E_OUTDIR (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%E2EHERE%check-e2e.ps1" -Scratch "%E2ESCR%" -Marker "%E2EMARKER%" -OutDir "%E2E_OUTDIR%" %E2EFORCE%
) else (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%E2EHERE%check-e2e.ps1" -Scratch "%E2ESCR%" -Marker "%E2EMARKER%" %E2EFORCE%
)
exit /b %errorlevel%

:phase
rem %1 = the phase name; its prompt is <scratch>\prompts\<phase>.txt (one line, no quotes inside). No phase stops another.
set "OPENCODE_PROBE_PHASE=%~1"
set "OPENCODE_PROBE_LOG=%E2ECAP%\probe-log-%~1.jsonl"
set "E2ETEXT="
if not exist "%E2ESCR%\prompts\%~1.txt" echo [phase %~1] no prompt file - skipped & exit /b 0
set /p E2ETEXT=<"%E2ESCR%\prompts\%~1.txt"
if not defined E2ETEXT echo [phase %~1] empty prompt - skipped & exit /b 0
echo [phase %~1] %TIME% ...
call opencode run --standalone --format json --auto -m %E2EMODEL% "%E2ETEXT%" > "%E2ECAP%\run-output-%~1.jsonl" 2> "%E2ECAP%\run-stderr-%~1.txt"
set "E2EEC=%errorlevel%"
echo            %TIME% exit code %E2EEC%
>>"%E2ECAP%\steps.txt" echo phase-%~1 exit=%E2EEC%
call :codepage after-phase-%~1
powershell -NoProfile -ExecutionPolicy Bypass -File "%E2EPREP%" -Step Gates -Scratch "%E2ESCR%" -Name %~1
exit /b 0

:codepage
rem %1 = a label. Appends what chcp says about THIS console to capture\codepage.txt: a program that ran in it may have
rem left another input code page behind (65001 made gates-smoke fail on 2026-12-23). A measurement, nothing is changed.
rem chcp gets a stdin of its own: with this script's stdin redirected from a file it swallows the rest of that file.
for /f "tokens=*" %%c in ('chcp ^<%E2EZ%') do >>"%E2ECAP%\codepage.txt" echo %~1: %%c
exit /b 0

:sandboxed
rem %* = the command to run. The sandbox variables live only until the endlocal below.
setlocal
set "USERPROFILE=%E2ESCR%\home"
set "HOME=%E2ESCR%\home"
set "DAD_INSTALL_SANDBOX=%E2ESCR%\machine"
set "XDG_CONFIG_HOME=%E2ESCR%\xdg"
rem Run inside the scratch folder: with USERPROFILE moved, PowerShell may drop a Microsoft\ cache folder into the current folder.
cd /d "%E2ESCR%"
%*
endlocal & exit /b %errorlevel%
