@echo off
chcp 65001 >nul
title NA Connect - check
net session >nul 2>&1
if %errorlevel% neq 0 (
  echo Asking for administrator rights so the check can read the program's files and logs...
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0NA-Connect-Check.ps1"
echo.
echo The report was saved on your Desktop: NA-Connect-report.txt
start "" notepad "%USERPROFILE%\Desktop\NA-Connect-report.txt"
pause
