@echo off
rem Double-click or run: smartrecruit-lab.bat [all|infra|release|status]
set "STEP=%~1"
if "%STEP%"=="" set "STEP=all"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0smartrecruit-lab.ps1" -Step %STEP%
pause
