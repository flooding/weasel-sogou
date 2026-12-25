@echo off
setlocal EnableExtensions
rem ============================================================
rem  Weasel Console launcher (starts local server + app window)
rem  Server only listens on 127.0.0.1, files stay on D: drive.
rem ============================================================
set "CDIR="
for /d %%D in ("%~dp0*") do if exist "%%D\server.py" set "CDIR=%%D"
if not defined CDIR (
  echo [ERROR] Console folder ^(server.py^) not found next to this file.
  pause
  exit /b 1
)
rem ---- locate pythonw.exe: PATH first, then common install folders ----
set "PYW="
for %%P in (pythonw.exe) do set "PYW=%%~$PATH:P"
if not defined PYW for /d %%D in ("%LOCALAPPDATA%\Programs\Python\Python3*") do if exist "%%~fD\pythonw.exe" set "PYW=%%~fD\pythonw.exe"
if not defined PYW for /d %%D in ("%ProgramFiles%\Python3*") do if exist "%%~fD\pythonw.exe" set "PYW=%%~fD\pythonw.exe"
if not defined PYW for /d %%D in ("%ProgramFiles(x86)%\Python3*") do if exist "%%~fD\pythonw.exe" set "PYW=%%~fD\pythonw.exe"
if not defined PYW if exist "H:\WorkBuddyData\.workbuddy\binaries\python\versions\current\pythonw.exe" set "PYW=H:\WorkBuddyData\.workbuddy\binaries\python\versions\current\pythonw.exe"
if not defined PYW for /d %%D in ("H:\WorkBuddyData\.workbuddy\binaries\python\versions\3*") do if exist "%%~fD\pythonw.exe" set "PYW=%%~fD\pythonw.exe"
if not defined PYW (
  echo [ERROR] pythonw.exe not found ^(PATH / Python install / WorkBuddy runtime^).
  echo         Install Python 3, or edit this bat and set PYW to the full pythonw.exe path.
  pause
  exit /b 1
)
start "" "%PYW%" "%CDIR%\server.py" --open
exit /b 0
