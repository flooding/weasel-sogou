@echo off
setlocal EnableExtensions
rem ============================================================
rem  Edit Weasel/Rime custom phrases (custom_phrase.txt), then
rem  redeploy and restart WeaselServer automatically.
rem  Line format: phrase<TAB>code<TAB>weight
rem ============================================================

start /wait notepad.exe "%~dp0custom_phrase.txt"

set "WD="
if exist "%~dp0..\WeaselDeployer.exe" set "WD=%~dp0.."
if not defined WD for /f "tokens=2,*" %%A in ('reg query "HKLM\SOFTWARE\WOW6432Node\Rime\Weasel" /v WeaselRoot 2^>nul ^| find /i "WeaselRoot"') do set "WD=%%B"
if not defined WD for /f "tokens=2,*" %%A in ('reg query "HKLM\SOFTWARE\Rime\Weasel" /v WeaselRoot 2^>nul ^| find /i "WeaselRoot"') do set "WD=%%B"
if not defined WD if exist "D:\Program Files\Rime\weasel-0.18.0\WeaselDeployer.exe" set "WD=D:\Program Files\Rime\weasel-0.18.0"
if not defined WD if exist "C:\Program Files\Rime\weasel-0.18.0\WeaselDeployer.exe" set "WD=C:\Program Files\Rime\weasel-0.18.0"
if not defined WD if exist "C:\Program Files (x86)\Rime\weasel-0.18.0\WeaselDeployer.exe" set "WD=C:\Program Files (x86)\Rime\weasel-0.18.0"
if not defined WD (
  echo [ERROR] WeaselDeployer.exe not found.
  pause
  exit /b 1
)

pushd "%WD%"
echo Deploying, please wait...
WeaselDeployer.exe /deploy
taskkill /f /im WeaselServer.exe >nul 2>nul
start "" WeaselServer.exe
popd
echo Done. You can test the new phrase now.
timeout /t 3 >nul
