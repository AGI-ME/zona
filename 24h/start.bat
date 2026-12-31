@echo off
setlocal
cd /d "%~dp0"
set "G=%~dp0..\Godot_v4.8-stable_win64.exe"
if not exist "%G%" set "G=%~dp0Godot_v4.8-stable_win64.exe"
if not exist "%G%" (
    where godot.exe >nul 2>&1
    if errorlevel 1 (
        echo Install Godot 4.8 or open project.godot in the editor.
        pause
        exit /b 1
    )
    set "G=godot.exe"
)
if not exist ".godot\ready" (
    echo Importing assets. Please wait...
    "%G%" --headless --path . --import
    if errorlevel 1 (
        echo Import failed. Open project.godot in the editor for details.
        pause
        exit /b 1
    )
    if exist ".godot\imported" echo ok>".godot\ready"
)
set "R=mobile"
if exist settings.cfg findstr /r /c:"^quality=[23]" settings.cfg >nul 2>&1 && set "R=forward_plus"
start "" "%G%" --path . --rendering-method %R% --rendering-driver d3d12
