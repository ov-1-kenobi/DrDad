@echo off
REM motion-check.cmd - does the page MOVE? Frames over time from ONE page load; exit 0 moving, 1 static, 2 bad call, 3 no browser, 4 failed.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0motion-check.ps1" %*
