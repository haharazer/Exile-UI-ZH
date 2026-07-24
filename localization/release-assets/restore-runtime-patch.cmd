@echo off
setlocal
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0restore-runtime-patch.ps1" -ExileUiRoot "%~dp0."
if errorlevel 1 (
  echo.
  echo Restore failed. Please review the error above.
  pause
  exit /b 1
)
echo.
echo Original Exile UI source files restored successfully.
pause
