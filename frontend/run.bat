@echo off
rem Obraz+ launcher. ASCII only on purpose: Cyrillic/UTF-8 in .bat files
rem makes cmd.exe misparse the script and close the window instantly.
setlocal
title Obraz+
cd /d "%~dp0"

set "APP=%~dp0obraz_app"
set "WEB=%APP%\build\web\index.html"
set "FLUTTER="
if exist "C:\dev\flutter\bin\flutter.bat" set "FLUTTER=C:\dev\flutter\bin\flutter.bat"
if not defined FLUTTER for /f "delims=" %%F in ('where flutter.bat 2^>nul') do if not defined FLUTTER set "FLUTTER=%%F"

set "CHOICE=%~1"
if not "%CHOICE%"=="" goto dispatch

echo.
echo   Obraz+ launcher
echo   ===============
echo   1  View the app in the browser (no Flutter needed)
if defined FLUTTER (
echo   2  Run with Flutter in Chrome
echo   3  Run with Flutter in Chrome, background removal fails ^(error screen^)
echo   4  Run with Flutter in Edge
echo   5  Rebuild the web version
) else (
echo      [Flutter not found - options 2-5 need it: https://docs.flutter.dev/get-started/install]
)
echo   0  Exit
echo.
set /p "CHOICE=Choose [1]: "
if "%CHOICE%"=="" set "CHOICE=1"

:dispatch
if "%CHOICE%"=="0" goto :eof
if "%CHOICE%"=="1" goto view
if "%CHOICE%"=="2" goto flutter
if "%CHOICE%"=="3" goto flutter
if "%CHOICE%"=="4" goto flutter
if "%CHOICE%"=="5" goto flutter
echo Unknown option: %CHOICE%
goto done

:view
if not exist "%WEB%" (
  echo Web build not found: %WEB%
  echo Copy the whole obraz_app\build\web folder, or rebuild it with option 5.
  goto done
)
echo Starting local server... the browser will open by itself.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0serve.ps1"
goto done

:flutter
if not defined FLUTTER (
  echo Flutter is not installed. Use option 1, or install Flutter:
  echo https://docs.flutter.dev/get-started/install
  goto done
)
cd /d "%APP%"
echo Getting dependencies...
call "%FLUTTER%" pub get
if errorlevel 1 goto done
echo.
echo While running: r = hot reload, R = restart, q = quit.
echo.
if "%CHOICE%"=="2" call "%FLUTTER%" run -d chrome
if "%CHOICE%"=="3" call "%FLUTTER%" run -d chrome --dart-define=MOCK_FAIL_BG=true
if "%CHOICE%"=="4" call "%FLUTTER%" run -d edge
if "%CHOICE%"=="5" call "%FLUTTER%" build web --release --no-web-resources-cdn
goto done

:done
echo.
pause
