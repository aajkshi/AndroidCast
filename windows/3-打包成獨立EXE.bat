@echo off
chcp 65001 >nul
cd /d "%~dp0"
echo ============================================
echo   打包獨立版 Windows EXE（內嵌 adb + scrcpy）
echo   作者：阿樂 (aajkshi@gmail.com)
echo ============================================
if not exist "bin\scrcpy.exe" (
  echo 偵測到尚未下載核心工具，先自動下載...
  powershell -ExecutionPolicy Bypass -File "%~dp0setup-windows-deps.ps1"
)
if not exist "node_modules" (
  call npm install
)
call npm run build:win
echo.
echo ✅ 打包完成！請查看 dist-win 資料夾中的 AndroidCast.exe
pause
