@echo off
chcp 65001 >nul
echo ============================================
echo   AndroidCast for Windows - 安裝核心工具
echo   作者：阿樂 (aajkshi@gmail.com)
echo ============================================
powershell -ExecutionPolicy Bypass -File "%~dp0setup-windows-deps.ps1"
echo.
pause
