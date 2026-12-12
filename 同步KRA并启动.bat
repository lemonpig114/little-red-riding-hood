@echo off
setlocal
chcp 65001 >nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\launch_godot.ps1" -Mode export
set "result=%errorlevel%"
pause
exit /b %result%
