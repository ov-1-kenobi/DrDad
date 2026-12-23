@echo off
rem OpenCode marker test (S80, R68): steps 4 to 10 of docs\measurements\opencode-marker.md in ONE go.
rem The OWNER runs this at a console; an agent and the suite never do. Read it before you run it.
rem
rem Usage: run-marker.cmd <scratch> <ollama tag> <marker> [-Force]
rem   <scratch>     the folder prepared in steps 2 and 3 (it holds project\, config\)
rem   <ollama tag>  a model served by Ollama on this machine, e.g. qwen3.8-27b-cc:latest
rem   <marker>      a fresh marker for THIS run, e.g. MK-20270105-C1
rem   -Force        replace a record of the same day (handed to check-marker.ps1)
rem Results: <scratch>\capture\ (marker-log.jsonl, run-output.json, opencode-version.txt, models.txt);
rem          the record is written by check-marker.ps1 under the kit's docs\measurements\.
setlocal
set "MKSCRATCH=%~1"
set "MKMODEL=%~2"
set "MKMARKER=%~3"
set "MKFORCE=%~4"
set "MKHERE=%~dp0"
if "%MKMARKER%"=="" echo Usage: run-marker.cmd ^<scratch^> ^<ollama tag^> ^<marker^> [-Force] & exit /b 2
if not exist "%MKSCRATCH%\project\opencode.json" echo STOP: %MKSCRATCH%\project\opencode.json is missing - do steps 2 and 3 of the procedure first & exit /b 2
if not exist "%MKSCRATCH%\config" echo STOP: %MKSCRATCH%\config is missing - do step 2 of the procedure first & exit /b 2

rem For this window's script only: the scratch config folder, and the plugin's log inside the capture folder.
set "XDG_CONFIG_HOME=%MKSCRATCH%\config"
set "OPENCODE_MARKER_LOG=%MKSCRATCH%\capture\marker-log.jsonl"
rem OpenCode loads the sub-agent and the plugin from the folder it is started in.
cd /d "%MKSCRATCH%\project"
if errorlevel 1 echo STOP: cannot change into %MKSCRATCH%\project & exit /b 2
echo Folder : %CD%
echo Config : %XDG_CONFIG_HOME%
echo Marker : %MKMARKER%
echo Model  : ollama/%MKMODEL%

rem Files of an earlier attempt are moved aside, never mixed into this run and never deleted.
if not exist "%MKSCRATCH%\capture\earlier" mkdir "%MKSCRATCH%\capture\earlier"
set "MKSTAMP=%RANDOM%%RANDOM%"
if exist "%MKSCRATCH%\capture\marker-log.jsonl" move /y "%MKSCRATCH%\capture\marker-log.jsonl" "%MKSCRATCH%\capture\earlier\marker-log-%MKSTAMP%.jsonl" >nul
if exist "%MKSCRATCH%\capture\run-output.json" move /y "%MKSCRATCH%\capture\run-output.json" "%MKSCRATCH%\capture\earlier\run-output-%MKSTAMP%.json" >nul

rem The prompt is rebuilt from the tracked fixture with the marker put in (one line, single quotes kept).
powershell -NoProfile -Command "(Get-Content -Raw '%MKHERE%prompt.txt').Trim().Replace('{MARKER}','%MKMARKER%') | Set-Content -Encoding ascii -NoNewline '%MKSCRATCH%\prompt.txt'"
if errorlevel 1 echo STOP: could not write %MKSCRATCH%\prompt.txt & exit /b 2
set /p MKPROMPT=<"%MKSCRATCH%\prompt.txt"

echo.
echo [1/3] opencode models ...
call opencode models > "%MKSCRATCH%\capture\models.txt" 2>&1
findstr /l /c:"ollama/%MKMODEL%" "%MKSCRATCH%\capture\models.txt" >nul
if errorlevel 1 echo STOP: opencode models does not list ollama/%MKMODEL% - see %MKSCRATCH%\capture\models.txt & exit /b 1
echo       ollama/%MKMODEL% is listed.

echo [2/3] opencode run ... (prints nothing while it works; a few minutes)
call opencode run --standalone --format json --auto -m ollama/%MKMODEL% "%MKPROMPT%" > "%MKSCRATCH%\capture\run-output.json"
if not exist "%MKSCRATCH%\capture\marker-log.jsonl" echo STOP: the plugin wrote no log, so the project was not loaded - see %MKSCRATCH%\capture\run-output.json & exit /b 1
call opencode --version > "%MKSCRATCH%\capture\opencode-version.txt"
set "MKVERSION="
for /f "usebackq tokens=1,2" %%a in ("%MKSCRATCH%\capture\opencode-version.txt") do if "%%b"=="" (set "MKVERSION=%%a") else (set "MKVERSION=%%b")
if not defined MKVERSION set "MKVERSION=unknown"

echo [3/3] check-marker.ps1 ...
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%MKHERE%check-marker.ps1" -Log "%MKSCRATCH%\capture\marker-log.jsonl" -RunOutput "%MKSCRATCH%\capture\run-output.json" -Marker %MKMARKER% -OpenCodeVersion %MKVERSION% -Model %MKMODEL% -Provider ollama %MKFORCE%
exit /b %errorlevel%
