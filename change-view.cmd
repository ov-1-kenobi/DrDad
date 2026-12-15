@echo off
REM change-view.cmd - print a change proposal and the design text it replaces (read-only).
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0change-view.ps1" %*
