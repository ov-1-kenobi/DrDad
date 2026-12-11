@echo off
REM site-check.cmd - the page's mechanical rules (R62); exit 0 all pass, 1 a rule fails, 2 no file.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0site-check.ps1" %*
