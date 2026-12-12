@echo off
chcp 65001 >nul
setlocal
title Образ+

set "FLUTTER=C:\dev\flutter\bin\flutter.bat"
set "APP=%~dp0obraz_app"

if not exist "%FLUTTER%" (
  where flutter >nul 2>nul && (set "FLUTTER=flutter") || (
    echo Flutter не найден: ни в C:\dev\flutter, ни в PATH.
    echo Установи Flutter: https://docs.flutter.dev/get-started/install
    pause
    exit /b 1
  )
)

cd /d "%APP%" || (echo Не найдена папка %APP% & pause & exit /b 1)

set "CHOICE=%~1"
if not "%CHOICE%"=="" goto run

echo.
echo   Образ+ - запуск
echo   ---------------
echo   1  Chrome
echo   2  Chrome, с ошибкой удаления фона (проверить экран ошибки)
echo   3  Edge
echo   4  Собрать веб-версию в obraz_app\build\web
echo   0  Выход
echo.
set /p "CHOICE=Выбери [1]: "
if "%CHOICE%"=="" set "CHOICE=1"

:run
if "%CHOICE%"=="0" exit /b 0

echo.
echo Подтягиваю зависимости...
call "%FLUTTER%" pub get >nul || (echo Ошибка flutter pub get & pause & exit /b 1)

echo.
echo В терминале: r - перезагрузить, R - перезапустить, q - выйти.
echo.

if "%CHOICE%"=="1" call "%FLUTTER%" run -d chrome & goto end
if "%CHOICE%"=="2" call "%FLUTTER%" run -d chrome --dart-define=MOCK_FAIL_BG=true & goto end
if "%CHOICE%"=="3" call "%FLUTTER%" run -d edge & goto end
if "%CHOICE%"=="4" call "%FLUTTER%" build web --release & echo. & echo Готово: %APP%\build\web & goto end

echo Нет такого пункта: %CHOICE%

:end
echo.
pause
