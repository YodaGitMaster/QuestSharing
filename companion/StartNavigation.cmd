@echo off
setlocal
cd /d "%~dp0"
call :find_python
if defined NAV_PY goto launch
echo Python with Tk is missing. Installing Python 3.11 for this user...
where winget >nul 2>nul
if errorlevel 1 (
    echo Install Microsoft App Installer from Microsoft Store, then run this file again.
    echo Or install Python with Tcl/Tk from https://www.python.org/downloads/windows/
    pause
    exit /b 1
)
winget install --id Python.Python.3.11 --exact --scope user --silent --accept-package-agreements --accept-source-agreements --disable-interactivity
if errorlevel 1 (
    echo Python installation failed. Install Python with Tcl/Tk, then retry.
    pause
    exit /b 1
)
call :find_python
if not defined NAV_PY (
    echo Restart this launcher after Python installation finishes.
    pause
    exit /b 1
)
:launch
%NAV_PY% navigate.py %*
if errorlevel 1 pause
exit /b
:find_python
set "NAV_PY="
py -3 -c "import sys,tkinter; assert sys.version_info >= (3,8)" >nul 2>nul
if not errorlevel 1 (
    set "NAV_PY=py -3"
    exit /b
)
if exist "%LOCALAPPDATA%\Programs\Python\Python311\python.exe" (
    "%LOCALAPPDATA%\Programs\Python\Python311\python.exe" -c "import tkinter" >nul 2>nul
    if not errorlevel 1 (
        set NAV_PY="%LOCALAPPDATA%\Programs\Python\Python311\python.exe"
        exit /b
    )
)
python -c "import sys,tkinter; assert sys.version_info >= (3,8)" >nul 2>nul
if not errorlevel 1 set "NAV_PY=python"
exit /b
