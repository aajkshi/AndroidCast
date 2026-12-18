$ErrorActionPreference = "Stop"

$Version = "v3.1"
$ZipName = "scrcpy-win64-$Version.zip"
$Url = "https://github.com/Genymobile/scrcpy/releases/download/$Version/$ZipName"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$BinDir = Join-Path $ScriptDir "bin"
$TmpZip = Join-Path $env:TEMP $ZipName
$TmpExtract = Join-Path $env:TEMP "scrcpy_extract_$Version"

Write-Host ">>> 正在下載官方 Windows 版 scrcpy（內含 adb.exe）：$Url" -ForegroundColor Cyan
Invoke-WebRequest -Uri $Url -OutFile $TmpZip

if (Test-Path $TmpExtract) { Remove-Item -Recurse -Force $TmpExtract }
Expand-Archive -Path $TmpZip -DestinationPath $TmpExtract -Force

$InnerDir = Get-ChildItem -Path $TmpExtract -Directory | Select-Object -First 1
if (-not (Test-Path $BinDir)) { New-Item -ItemType Directory -Path $BinDir | Out-Null }

Copy-Item -Path (Join-Path $InnerDir.FullName "*") -Destination $BinDir -Recurse -Force
Remove-Item -Force $TmpZip -ErrorAction SilentlyContinue
Remove-Item -Recurse -Force $TmpExtract -ErrorAction SilentlyContinue

Write-Host ""
Write-Host "✅ Windows 核心元件安裝完成！（已放置於 $BinDir）" -ForegroundColor Green
& (Join-Path $BinDir "adb.exe") version | Select-Object -First 1
& (Join-Path $BinDir "scrcpy.exe") --version | Select-Object -First 1
