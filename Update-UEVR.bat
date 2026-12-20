@echo off
setlocal
cd /d "%~dp0"
python -B tools\update_profile.py
set "UPDATE_EXIT=%ERRORLEVEL%"
if not "%UPDATE_EXIT%"=="0" echo Update failed. Read the error above before retrying.
pause
exit /b %UPDATE_EXIT%
