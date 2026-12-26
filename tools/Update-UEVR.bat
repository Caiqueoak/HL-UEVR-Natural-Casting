@echo off
setlocal
chcp 65001 >nul
set "PYTHONUTF8=1"
cd /d "%~dp0"
echo Running the local updater. The game and UEVR will be closed if needed.
python -B -u update_profile.py --branch gesture-platform
set "UPDATE_EXIT=%ERRORLEVEL%"
if "%UPDATE_EXIT%"=="0" (echo Update finished.) else (echo ERROR: The update failed. See the message above.)
pause
exit /b %UPDATE_EXIT%
