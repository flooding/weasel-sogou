@echo off
setlocal EnableExtensions
rem ============================================================
rem  Weasel / Rime personal config restore script
rem  1) Install Weasel first (installer\weasel-0.18.0.2.3c7b5a5-installer.exe)
rem  2) Run this file: it copies rime_user to the Rime user dir
rem     and runs WeaselDeployer /deploy
rem ============================================================
set "SRC=%~dp0rime_user"
if not exist "%SRC%" (
  echo [ERROR] rime_user folder not found next to this script.
  pause
  exit /b 1
)

set "DST="
for /f "tokens=2,*" %%A in ('reg query "HKCU\Software\Rime\Weasel" /v RimeUserDir 2^>nul ^| find /i "RimeUserDir"') do set "DST=%%B"
if not defined DST set "DST=%APPDATA%\Rime"
echo [INFO] Rime user dir: "%DST%"
if not exist "%DST%" mkdir "%DST%"

xcopy "%SRC%\*" "%DST%\" /E /I /Y /H >nul
if errorlevel 1 (
  echo [ERROR] Copy failed. Close Weasel/WeaselServer first and retry.
  pause
  exit /b 1
)

set "DEP="
if exist "C:\Program Files\Rime\weasel-0.18.0\WeaselDeployer.exe" set "DEP=C:\Program Files\Rime\weasel-0.18.0\WeaselDeployer.exe"
if exist "C:\Program Files (x86)\Rime\weasel-0.18.0\WeaselDeployer.exe" set "DEP=C:\Program Files (x86)\Rime\weasel-0.18.0\WeaselDeployer.exe"
if exist "D:\Program Files\Rime\weasel-0.18.0\WeaselDeployer.exe" set "DEP=D:\Program Files\Rime\weasel-0.18.0\WeaselDeployer.exe"
if not defined DEP (
  echo [ERROR] WeaselDeployer.exe not found. Install Weasel first, then run this script again.
  pause
  exit /b 2
)

echo [INFO] Deploying, please wait 1-2 minutes...
"%DEP%" /deploy
if errorlevel 1 (
  echo [WARN] Deploy returned non-zero. You can run "WeaselDeployer.exe /deploy" manually later.
)

for %%I in ("%DEP%") do set "BD=%%~dpI"
if exist "%BD%WeaselServer.exe" start "" "%BD%WeaselServer.exe"

echo [OK] Restore finished. Press Win+Space and choose Weasel (小狼毫).
pause
