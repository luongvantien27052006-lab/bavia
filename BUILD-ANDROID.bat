@echo off
chcp 65001 >nul
title Build app Android (.aab)
cd /d "%~dp0"
echo === Lay thu vien ===
call flutter pub get
echo.
echo === Build .aab (vai phut) ===
call flutter build appbundle --release
if errorlevel 1 (echo. & echo LOI: build that bai, gui log cho Claude) else (echo. & echo XONG: build\app\outputs\bundle\release\app-release.aab & explorer /select,"%~dp0build\app\outputs\bundle\release\app-release.aab")
echo.
pause
