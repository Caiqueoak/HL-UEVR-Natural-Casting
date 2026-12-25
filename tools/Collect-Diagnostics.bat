@echo off
setlocal
rem In the profile ZIP the collector is in tools; in the repository it is beside this file.
set "COLLECTOR=%~dp0tools\Collect-NaturalCastingDiagnostics.ps1"
if not exist "%COLLECTOR%" set "COLLECTOR=%~dp0Collect-NaturalCastingDiagnostics.ps1"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%COLLECTOR%" %*
set "COLLECT_EXIT=%ERRORLEVEL%"
pause
exit /b %COLLECT_EXIT%
