@echo off
REM change-impact.cmd - validate a change proposal and write its Base: lines and Impact block (the proposal is the only file written).
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0change-impact.ps1" %*
