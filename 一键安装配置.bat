@echo off
setlocal
rem ============================================================
rem  Weasel-Sogou one-click installer launcher (ASCII only)
rem  Double-click this file on a new PC. It launches
rem  setup\setup.ps1 which installs Weasel and configures all.
rem ============================================================
set "PS1=%~dp0setup\setup.ps1"
if not exist "%PS1%" (
  echo [ERROR] setup\setup.ps1 not found.
  echo         Please extract the whole zip to a folder first, then run this file.
  pause
  exit /b 1
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%PS1%"
if errorlevel 1 (
  echo.
  echo [ERROR] Setup exited abnormally. See log: %TEMP%\weasel-sogou-setup.log
  pause
)
exit /b 0
