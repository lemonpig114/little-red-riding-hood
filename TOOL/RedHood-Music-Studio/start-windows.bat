@echo off
setlocal
cd /d "%~dp0"
where py >nul 2>nul
if not errorlevel 1 (
  py -3 --version >nul 2>nul
  if not errorlevel 1 (
    set "PYTHONUTF8=1"
    py -3 studio.py
    if errorlevel 1 pause
    exit /b
  )
)
where python >nul 2>nul
if not errorlevel 1 (
  set "PYTHONUTF8=1"
  python studio.py
  if errorlevel 1 pause
  exit /b
)
echo Python 3.9+ is required. See README.md.
pause
