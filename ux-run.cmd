@echo off
REM ux-run.cmd - run an FTUX scenario in a browser and leave evidence in grades\ux; exit 0 ok, 1 a step failed, 2 bad call, 3 no browser, 4 failed.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0ux-run.ps1" %*
