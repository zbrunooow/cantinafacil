@echo off
cd /d "%~dp0"

if not exist ".venv\Scripts\python.exe" (
  echo Criando ambiente virtual...
  python -m venv .venv
  .venv\Scripts\python -m pip install -r app\requirements.txt
)

set CANTINA_USER=cantina
set CANTINA_PASSWORD=12345
set CANTINA_DSN=localhost:1522/FREEPDB1

.venv\Scripts\python app\cantina_cli.py

pause
