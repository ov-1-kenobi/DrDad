@echo off
rem OpenCode probe, round 2 (S82's gate; contract C15 (i)): everything in ONE go.
rem The OWNER runs this at a console; an agent and the suite never do. Read it before you run it.
rem
rem Usage: run-probe.cmd <scratch> <model> <marker> [-Pin <model>] [-RealFolder] [-Force]
rem   <scratch>    a NEW folder outside the repo, e.g. D:\scratch\oc-probe1 (this script prepares it)
rem   <model>      the selector OpenCode lists, e.g. basalt/qwen4 or ollama/qwen3.8-27b-cc:latest
rem   <marker>     a fresh marker for THIS run, e.g. MK-20270105-P1
rem   -Pin <model> a SECOND, different model for the model-pin phase (B), e.g. ollama/qwen3-14b-cc:latest;
rem                without it phase B is not run
rem   -RealFolder  also run phases E and E2: three probe files are written into the REAL user-level folder
rem                %USERPROFILE%\.config\opencode (agents\probe-real-agent.md, commands\probe-real-cmd.md,
rem                plugins\probe-real.js), two runs are made WITHOUT the scratch config folder, and the three
rem                files are removed again. Nothing else in that folder is touched. Without it: not run.
rem   -Force       replace a record of the same day (handed to check-probe.ps1)
rem
rem Phases (each is one "opencode run"; one that fails does not stop the others):
rem   A   directory candidates, the end of a turn and one prompt sent there, the tool names an agent is offered
rem   B   a sub-agent with a model pin in its frontmatter          (only with -Pin)
rem   P   a sub-agent with an allow-list of tools as permission rules
rem   C   a sub-agent and a plugin from the scratch user-level folder; that plugin refuses one call
rem   D1  a project command typed as /probe-cmd; then one user-level command sent by the plugin
rem   C2  a user-level command typed as /probe-user-cmd
rem   E, E2  as C and C2, from the real user-level folder          (only with -RealFolder)
rem Results: <scratch>\capture\ ; the record is written by check-probe.ps1 under the kit's docs\measurements\.
setlocal
set "PBSCRATCH=%~f1"
set "PBMODEL=%~2"
set "PBMARKER=%~3"
set "PBHERE=%~dp0"
set "PBPIN="
set "PBREAL="
set "PBFORCE="
if "%PBMARKER%"=="" echo Usage: run-probe.cmd ^<scratch^> ^<model^> ^<marker^> [-Pin ^<model^>] [-RealFolder] [-Force] & exit /b 2
shift
shift
shift
:args
if "%~1"=="" goto argsdone
if /i "%~1"=="-Pin" set "PBPIN=%~2" & shift & shift & goto args
if /i "%~1"=="-RealFolder" set "PBREAL=1" & shift & goto args
if /i "%~1"=="-Force" set "PBFORCE=-Force" & shift & goto args
echo STOP: unknown argument %~1 & exit /b 2
:argsdone
if not defined DAD_HOME echo STOP: DAD_HOME is not set - the installed kit holds the local-tools.exe this probe declares & exit /b 2
where opencode >nul
if errorlevel 1 echo STOP: opencode is not on PATH & exit /b 2
if /i "%PBPIN%"=="%PBMODEL%" echo STOP: -Pin must name a model other than %PBMODEL% & exit /b 2

echo [prepare]
if defined PBPIN (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%PBHERE%prepare-probe.ps1" -Scratch "%PBSCRATCH%" -Model "%PBMODEL%" -Marker "%PBMARKER%" -Pin "%PBPIN%"
) else (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%PBHERE%prepare-probe.ps1" -Scratch "%PBSCRATCH%" -Model "%PBMODEL%" -Marker "%PBMARKER%"
)
if errorlevel 1 exit /b 2

rem For this script only: the scratch config folder, and the marker the plugin puts into its own prompt.
set "XDG_CONFIG_HOME=%PBSCRATCH%\config"
set "OPENCODE_PROBE_MARKER=%PBMARKER%"
set "PBCAP=%PBSCRATCH%\capture"
rem OpenCode loads agents, commands and plugins from the folder it is started in.
cd /d "%PBSCRATCH%\project"
if errorlevel 1 echo STOP: cannot change into %PBSCRATCH%\project & exit /b 2
echo Folder : %CD%
echo Config : %XDG_CONFIG_HOME%
echo Marker : %PBMARKER%
echo Model  : %PBMODEL%
if defined PBPIN (echo Pin    : %PBPIN%) else (echo Pin    : none - phase B is not run)
if defined PBREAL (echo Real   : phases E and E2 WILL write three files into %USERPROFILE%\.config\opencode and remove them) else (echo Real   : not asked for - phases E and E2 are not run)

echo.
echo [info] version, help texts, models ...
call opencode --version > "%PBCAP%\opencode-version.txt" 2>&1
call opencode --help > "%PBCAP%\opencode-help.txt" 2>&1
call opencode run --help > "%PBCAP%\opencode-run-help.txt" 2>&1
call opencode models > "%PBCAP%\models.txt" 2>&1
findstr /l /c:"%PBMODEL%" "%PBCAP%\models.txt" >nul
if errorlevel 1 echo STOP: opencode models does not list %PBMODEL% - see %PBCAP%\models.txt & exit /b 1
echo        %PBMODEL% is listed.
if not defined PBPIN goto pinchecked
findstr /l /c:"%PBPIN%" "%PBCAP%\models.txt" >nul
if not errorlevel 1 echo        %PBPIN% is listed. & goto pinchecked
echo        %PBPIN% is NOT listed: phase B is not run and its agent file is taken out of the scratch project.
del "%PBSCRATCH%\project\.opencode\agents\probe-pin-agent.md"
set "PBPIN="
:pinchecked

echo.
echo Each phase prints nothing while it works. On Basalt a phase took seconds, on Ollama minutes.
call :phase A
if defined PBPIN call :phase B
call :phase P
call :phase C
call :phase D1
call :phase C2

if not defined PBREAL goto realdone
echo.
echo [real folder] writing three probe files. If you interrupt this script before it says "removing",
echo               delete the three files named below by hand.
powershell -NoProfile -ExecutionPolicy Bypass -File "%PBHERE%prepare-probe.ps1" -RealInstall -Scratch "%PBSCRATCH%"
if errorlevel 1 echo        phases E and E2 are NOT run. & goto realdone
set "XDG_CONFIG_HOME="
call :phase E
call :phase E2
set "XDG_CONFIG_HOME=%PBSCRATCH%\config"
echo [real folder] removing the three probe files ...
powershell -NoProfile -ExecutionPolicy Bypass -File "%PBHERE%prepare-probe.ps1" -RealRemove -Scratch "%PBSCRATCH%"
:realdone

echo.
echo [check] check-probe.ps1 ...
echo.
if defined PBPIN (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%PBHERE%check-probe.ps1" -Capture "%PBCAP%" -Marker "%PBMARKER%" -Model "%PBMODEL%" -Pin "%PBPIN%" %PBFORCE%
) else (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%PBHERE%check-probe.ps1" -Capture "%PBCAP%" -Marker "%PBMARKER%" -Model "%PBMODEL%" %PBFORCE%
)
exit /b %errorlevel%

:phase
rem %1 = the phase name; its prompt is <scratch>\prompts\<phase>.txt (one line, no quotes inside)
set "OPENCODE_PROBE_PHASE=%~1"
set "OPENCODE_PROBE_LOG=%PBCAP%\probe-log-%~1.jsonl"
set "PBTEXT="
set /p PBTEXT=<"%PBSCRATCH%\prompts\%~1.txt"
if not defined PBTEXT echo [phase %~1] no prompt file - skipped & exit /b 0
echo [phase %~1] %TIME% ...
call opencode run --standalone --format json --auto -m %PBMODEL% "%PBTEXT%" > "%PBCAP%\run-output-%~1.jsonl" 2> "%PBCAP%\run-stderr-%~1.txt"
echo            %TIME% exit code %errorlevel%
exit /b 0
