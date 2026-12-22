@echo off
chcp 65001 >nul
setlocal
cd /d "%~dp0"
if exist "E:\GameDev\Tools\Godot\Godot_v4.7.2-stable_win64.exe" (
    start "" "E:\GameDev\Tools\Godot\Godot_v4.7.2-stable_win64.exe" --path .
    exit /b 0
)
where godot >nul 2>nul
if %errorlevel%==0 (
    start "" godot --path .
    exit /b 0
)
echo 请使用 Godot 4.7.2 打开本目录下的 project.godot 运行《牧月纸镇 · 自由折纸工坊》。
pause
