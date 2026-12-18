@echo off
chcp 65001 >nul
cd /d "%~dp0"
if not exist "node_modules" (
  echo 首次啟動，正在安裝 Electron 執行環境...
  call npm install
)
echo 正在啟動 AndroidCast for Windows...
call npm start
