@echo off
chcp 65001 >nul
call "%~dp0导出KRA待审.bat"
exit /b %errorlevel%
