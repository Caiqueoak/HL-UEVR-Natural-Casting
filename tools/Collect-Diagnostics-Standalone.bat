@echo off
setlocal EnableExtensions
chcp 65001 >nul
title Hogwarts Legacy VR - Diagnostics
set "REPO=Caiqueoak/HL-UEVR-Natural-Casting"
set "NO_PAUSE="
if /i "%~1"=="--no-pause" set "NO_PAUSE=1"
set "STAGE=%TEMP%\HL-UEVR-Diagnostics-%RANDOM%-%RANDOM%"
mkdir "%STAGE%" || goto :error
set "STAGE_CREATED=1"
echo [1/2] Downloading the official collector from the repository...
powershell.exe -NoProfile -Command "$ErrorActionPreference='Stop'; Invoke-WebRequest -UseBasicParsing 'https://raw.githubusercontent.com/%REPO%/main/tools/Collect-NaturalCastingDiagnostics.ps1' -OutFile (Join-Path $env:STAGE 'Collect-NaturalCastingDiagnostics.ps1')"
if errorlevel 1 goto :error
echo [2/2] Collecting logs, movements and settings...
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%STAGE%\Collect-NaturalCastingDiagnostics.ps1"
set "COLLECT_EXIT=%ERRORLEVEL%"
call :cleanup
if "%COLLECT_EXIT%"=="0" (echo Diagnostics done.) else (echo ERROR: The collector failed.)
if not defined NO_PAUSE pause
exit /b %COLLECT_EXIT%

:error
call :cleanup
echo ERROR: The collector could not be prepared.
if not defined NO_PAUSE pause
exit /b 1

:cleanup
if defined STAGE_CREATED (
    del /q "%STAGE%\Collect-NaturalCastingDiagnostics.ps1" >nul 2>&1
    rmdir "%STAGE%" >nul 2>&1
)
exit /b 0
