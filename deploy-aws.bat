@echo off
rem Deploys SmartRecruit to an AWS Academy Learner Lab: asks for the keys, then does everything.
rem Run it again at each lab session: finished steps are skipped or repeated safely.
rem Options: -CheckOnly   -Build docker^|github   -SkipDemo   -Yes
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "scripts\setup-aws.ps1" %*
set "RC=%ERRORLEVEL%"
echo.
pause
exit /b %RC%
