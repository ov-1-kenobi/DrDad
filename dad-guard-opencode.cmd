@echo off
REM dad-guard-opencode.cmd - the shim between the OpenCode plugin (opencode\dad-gates.js) and the kit guards.
REM It reads one JSON object on stdin and prints one JSON line: allow, block (loop guard) or continue (Stop guard).
REM The guards (dad-loopguard.ps1, dad-guard.ps1) make the decisions and write the gate log; this only translates.
REM   dad-guard-opencode.cmd -Check       would the Stop guard block right now? (passthrough to dad-guard.ps1)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0dad-guard-opencode.ps1" %*
