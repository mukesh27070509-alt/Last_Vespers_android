@echo off
setlocal
echo Building The Last Vespers Android APK...
if not exist "build" mkdir "build"

where godot >nul 2>nul
if %errorlevel%==0 (
    godot --headless --export-debug "Android" "build/TheLastVespers.apk"
    goto :done
)
where godot3 >nul 2>nul
if %errorlevel%==0 (
    godot3 --headless --export-debug "Android" "build/TheLastVespers.apk"
    goto :done
)

echo.
echo [!] Godot 3.5 was not found on your PATH.
echo     Open this folder in Godot 3.5, then click:
echo     Project -^> Export -^> Android -^> Export Project -^> Save as build/TheLastVespers.apk
exit /b 1

:done
if exist "build\TheLastVespers.apk" (
    echo.
    echo [OK] APK exported to build\TheLastVespers.apk
) else (
    echo.
    echo [!] Export did not finish. Install Android Export Templates in Godot 3.5:
    echo     Editor -^> Manage Export Templates -^> Download and Install
)
pause
