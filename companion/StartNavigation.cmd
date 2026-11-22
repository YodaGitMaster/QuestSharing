@echo off
cd /d "%~dp0"
where py >nul 2>nul
if %errorlevel% equ 0 (
    py -3 navigate.py %*
) else (
    python navigate.py %*
)
if errorlevel 1 (
    echo Install Python 3 from python.org if it is missing, then try again.
    pause
)
