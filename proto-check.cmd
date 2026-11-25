@echo off
REM proto-check.cmd - the one check a /proto pass ends on: run CLAUDE.md's Build command, then its
REM Fast test (else Test) command, and on green commit the pass as "proto: <topic>". Red = no commit.
REM NOT a unit close: nothing is ticked, no story marker, no evidence file. Non-zero exit = NOT committed.
REM   proto-check.cmd -Title "csv export spike"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0proto-check.ps1" %*
