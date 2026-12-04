@echo off
REM dashboard.cmd - write _site\dash.html, the computed, offline status page of a project (R59).
REM   dashboard.cmd                     current folder
REM   dashboard.cmd -ProjectDir C:\src\App
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0dashboard.ps1" %*
