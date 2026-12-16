@echo off
chcp 65001 >nul
cd /d "%~dp0"
set /p "engine="<godot_path.txt
start "" "%engine%" --path godot_project --windowed --resolution 1280x720 res://indoor_demo/demo.tscn
