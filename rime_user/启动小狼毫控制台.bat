@echo off
setlocal EnableExtensions
rem ============================================================
rem  Weasel Console launcher (starts local server + app window)
rem  Server only listens on 127.0.0.1.
rem ============================================================
set "CDIR="
for /d %%D in ("%~dp0*") do if exist "%%D\server.py" set "CDIR=%%D"
if not defined CDIR (
  echo [ERROR] Console folder ^(server.py^) not found next to this file.
  pause
  exit /b 1
)
rem ---- locate pythonw.exe ----
rem 1) bundled portable runtime (works without installing Python)
set "PYW="
if exist "%CDIR%\runtime\python\pythonw.exe" set "PYW=%CDIR%\runtime\python\pythonw.exe"
rem 2) pythonw in PATH
if not defined PYW for %%P in (pythonw.exe) do set "PYW=%%~$PATH:P"
rem 3) common Python install folders
if not defined PYW for /d %%D in ("%LOCALAPPDATA%\Programs\Python\Python3*") do if exist "%%~fD\pythonw.exe" set "PYW=%%~fD\pythonw.exe"
if not defined PYW for /d %%D in ("%ProgramFiles%\Python3*") do if exist "%%~fD\pythonw.exe" set "PYW=%%~fD\pythonw.exe"
if not defined PYW for /d %%D in ("%ProgramFiles(x86)%\Python3*") do if exist "%%~fD\pythonw.exe" set "PYW=%%~fD\pythonw.exe"
if not defined PYW (
  echo [ERROR] pythonw.exe not found ^(bundled runtime / PATH / Python install^).
  echo         Reinstall the package or install Python 3, then retry.
  pause
  exit /b 1
)
start "" "%PYW%" "%CDIR%\server.py" --open
exit /b 0
