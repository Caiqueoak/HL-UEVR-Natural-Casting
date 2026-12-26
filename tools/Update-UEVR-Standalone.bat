@echo off
setlocal EnableExtensions
chcp 65001 >nul
set "PYTHONUTF8=1"
title Hogwarts Legacy VR - Atualizador
set "REPO=Caiqueoak/HL-UEVR-Natural-Casting"
set "BRANCH=gesture-platform"
set "NO_PAUSE="
set "STAGE_CREATED="
if /i "%~1"=="--no-pause" set "NO_PAUSE=1"

echo [1/3] Verificando Python e GitHub CLI...
where gh >nul 2>&1
if errorlevel 1 (
    echo ERRO: GitHub CLI e necessario. https://cli.github.com/
    goto :error
)
gh auth status --hostname github.com >nul 2>&1
if errorlevel 1 (
    echo ERRO: Execute gh auth login para entrar no GitHub.
    goto :error
)
where python >nul 2>&1
if errorlevel 1 (
    echo ERRO: Python 3.11 ou superior e necessario. https://www.python.org/downloads/
    goto :error
)

echo [2/3] Buscando o atualizador em %REPO%, %BRANCH%...
set "REV="
for /f "delims=" %%S in ('gh api repos/%REPO%/branches/%BRANCH% --jq ".commit.sha"') do set "REV=%%S"
if not defined REV goto :error
echo Revisao %REV%
set "STAGE=%TEMP%\HL-UEVR-Updater-%RANDOM%-%RANDOM%"
mkdir "%STAGE%" || goto :error
set "STAGE_CREATED=1"

rem Download every Python module from the same commit, including new dependencies.
gh api "repos/%REPO%/contents/tools?ref=%REV%" --jq ".[].name" > "%STAGE%\tools.txt"
if errorlevel 1 goto :error
for /f "usebackq delims=" %%F in ("%STAGE%\tools.txt") do (
    if /i "%%~xF"==".py" (
        echo   Baixando %%F...
        gh api -H "Accept: application/vnd.github.raw+json" "repos/%REPO%/contents/tools/%%F?ref=%REV%" > "%STAGE%\%%F"
        if errorlevel 1 goto :error
    )
)
if not exist "%STAGE%\update_profile.py" goto :error

echo [3/3] Executando o atualizador...
echo O jogo e o UEVR serao fechados automaticamente se for necessario instalar.
echo.
python -B -u "%STAGE%\update_profile.py" --branch "%BRANCH%"
set "UPDATE_EXIT=%ERRORLEVEL%"
call :cleanup
echo.
if "%UPDATE_EXIT%"=="0" (
    echo Atualizador concluido com sucesso.
) else (
    echo ERRO: A atualizacao falhou. Confira a etapa e a mensagem acima.
)
if not defined NO_PAUSE pause
exit /b %UPDATE_EXIT%

:error
call :cleanup
echo.
echo ERRO: Nao foi possivel preparar o atualizador. Confira a mensagem acima.
if not defined NO_PAUSE pause
exit /b 1

:cleanup
if defined STAGE_CREATED if exist "%STAGE%\" (
    del /q "%STAGE%\*.py" "%STAGE%\tools.txt" >nul 2>&1
    rmdir "%STAGE%" >nul 2>&1
)
exit /b 0
