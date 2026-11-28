@echo off
REM change-apply.cmd - apply a validated change proposal to the LOCKED design (console only; the owner's decision).
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0change-apply.ps1" %*
