@echo off
REM opencode-gen.cmd - generate OpenCode command and agent files from the global commands and agents (S82, T82.2)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0opencode-gen.ps1" %*
