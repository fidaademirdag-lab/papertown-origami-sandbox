@echo off
chcp 65001 >nul
setlocal
cd /d "%~dp0"
set "GODOT_EXE="
set "GODOT_CONSOLE="
if defined GODOT_BIN if exist "%GODOT_BIN%" set "GODOT_EXE=%GODOT_BIN%"
if not defined GODOT_EXE if exist "E:\Godot\4.7.2\Godot_v4.7.2-stable_win64.exe" (
    set "GODOT_EXE=E:\Godot\4.7.2\Godot_v4.7.2-stable_win64.exe"
    set "GODOT_CONSOLE=E:\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe"
)
if not defined GODOT_EXE if exist "E:\GameDev\Tools\Godot\Godot_v4.7.2-stable_win64.exe" (
    set "GODOT_EXE=E:\GameDev\Tools\Godot\Godot_v4.7.2-stable_win64.exe"
    set "GODOT_CONSOLE=E:\GameDev\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe"
)
if not defined GODOT_EXE (
    for /f "delims=" %%I in ('where godot 2^>nul') do if not defined GODOT_EXE set "GODOT_EXE=%%I"
)
if not defined GODOT_EXE goto :fail
if not exist ".godot\global_script_class_cache.cfg" if defined GODOT_CONSOLE if exist "%GODOT_CONSOLE%" (
    "%GODOT_CONSOLE%" --headless --path . --import
    if errorlevel 1 goto :fail
)
if /I "%~1"=="--check" if defined GODOT_CONSOLE if exist "%GODOT_CONSOLE%" (
    "%GODOT_CONSOLE%" --headless --path . --quit-after 15 -- --cottage
    exit /b %errorlevel%
)
start "" "%GODOT_EXE%" --path . -- --cottage
exit /b 0
:fail
echo 请使用 Godot 4.7.2 打开本目录下的 project.godot（附带参数 -- --cottage）运行矮屋说明书与折纸台试玩。
if /I not "%~1"=="--check" pause
exit /b 1
