@echo off
REM spend-log.cmd - append this session's cloud token counts to _tmp\spend\spend-raw.jsonl (counts only, C14).
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0spend-log.ps1" %*
