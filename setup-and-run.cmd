@echo off
rem ============================================================================
rem  JARVIS one-shot setup + run (Windows)
rem
rem  Does the whole backend+frontend bring-up in one command:
rem    - finds a working Python (JARVIS_PYTHON override, else py -3, else python)
rem    - creates ./venv and installs requirements.txt (the "No ./venv" fix)
rem    - creates .env from .env.example if missing
rem    - pins your local Ollama model so JARVIS can use it
rem    - installs the UI deps if needed
rem    - launches the desktop app
rem
rem  Usage (from the repo root, in a normal terminal):
rem      setup-and-run.cmd            -> hybrid: cloud (Groq) first, local fallback
rem      setup-and-run.cmd local      -> LOCAL ONLY: comments out cloud API keys in
rem                                      .env so your Ollama model is the brain
rem ============================================================================
setlocal enableextensions
title JARVIS setup + run
cd /d "%~dp0"

set "LOCAL_ONLY="
if /i "%~1"=="local" set "LOCAL_ONLY=1"

echo === JARVIS one-shot setup ===

rem --- 1) pick a Python interpreter ------------------------------------------
set "PYEXE="
if defined JARVIS_PYTHON set "PYEXE=%JARVIS_PYTHON%"
if not defined PYEXE ( where py >nul 2>&1 && set "PYEXE=py -3" )
if not defined PYEXE ( where python >nul 2>&1 && set "PYEXE=python" )
if not defined PYEXE (
  echo [X] No Python found. Install Python 3.12 from https://python.org
  echo     ^(tick "Add python.exe to PATH"^), reopen this terminal, and re-run.
  pause & exit /b 1
)
echo [i] Python: %PYEXE%
%PYEXE% --version
if errorlevel 1 (
  echo [X] That Python is broken ^(e.g. a dead uv/Store shim^). Reinstall Python 3.12
  echo     from python.org, or set JARVIS_PYTHON to a working python.exe, then re-run.
  pause & exit /b 1
)

rem --- 2) venv + python deps -------------------------------------------------
if not exist "venv\Scripts\python.exe" (
  echo [i] Creating virtual environment ...
  %PYEXE% -m venv venv || ( echo [X] venv creation failed. & pause & exit /b 1 )
)
echo [i] Installing Python dependencies ^(first run can take several minutes^) ...
call "venv\Scripts\python.exe" -m pip install --upgrade pip >nul 2>&1
call "venv\Scripts\python.exe" -m pip install -r requirements.txt || ( echo [X] pip install failed. & pause & exit /b 1 )

rem --- 3) .env --------------------------------------------------------------
if not exist ".env" (
  echo [i] Creating .env from .env.example
  copy /y ".env.example" ".env" >nul
)

rem pin the local model if nothing is pinned yet
findstr /b /c:"OLLAMA_MODEL=" ".env" >nul 2>&1
if errorlevel 1 (
  echo.>> ".env"
  echo OLLAMA_MODEL=qwen2.5-coder:7b>> ".env"
  echo [i] Pinned local model OLLAMA_MODEL=qwen2.5-coder:7b ^(edit .env to change^)
)

if defined LOCAL_ONLY (
  echo [i] LOCAL-ONLY mode: commenting out cloud API keys in .env so Ollama is the brain ...
  powershell -NoProfile -Command ^
    "$p='.env'; $t=Get-Content $p; $t = $t | ForEach-Object { if ($_ -match '^(GROQ_API_KEY|ANTHROPIC_API_KEY|CLAUDE_API_KEY|OPENAI_API_KEY)=') { '# (local-only) ' + $_ } else { $_ } }; Set-Content $p $t"
  echo [i] Done. Re-run without 'local' and uncomment those lines to restore cloud.
)

rem --- 4) ollama sanity ------------------------------------------------------
where ollama >nul 2>&1
if errorlevel 1 (
  echo [!] 'ollama' is not on PATH - the local model cannot run until Ollama is
  echo     installed and running ^(https://ollama.com^). Cloud brain will be used instead.
) else (
  echo [i] Installed Ollama models:
  ollama list
)

rem --- 5) UI deps -----------------------------------------------------------
if not exist "node_modules" (
  echo [i] Installing UI dependencies ...
  call npm install || ( echo [X] npm install failed. & pause & exit /b 1 )
)

rem --- 6) launch ------------------------------------------------------------
echo [i] Launching JARVIS ^(Ctrl+C to stop^) ...
call npm run desktop:dev

endlocal
