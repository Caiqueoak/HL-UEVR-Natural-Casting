@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\Collect-NaturalCastingDiagnostics.ps1" %*
set "COLLECT_EXIT=%ERRORLEVEL%"
pause
exit /b %COLLECT_EXIT%
