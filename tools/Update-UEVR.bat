@echo off
setlocal
chcp 65001 >nul
set "PYTHONUTF8=1"
cd /d "%~dp0"
echo Executando o atualizador local. O jogo e o UEVR serao fechados se necessario.
python -B -u update_profile.py --branch gesture-platform
set "UPDATE_EXIT=%ERRORLEVEL%"
if "%UPDATE_EXIT%"=="0" (echo Atualizador concluido com sucesso.) else (echo ERRO: A atualizacao falhou. Confira a mensagem acima.)
pause
exit /b %UPDATE_EXIT%
