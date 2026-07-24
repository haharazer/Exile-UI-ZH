@echo off
setlocal
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0apply-runtime-patch.ps1" -ExileUiRoot "%~dp0."
if errorlevel 1 (
  echo.
  echo Runtime patch failed. Please check that this package was extracted to the Exile UI root folder.
  pause
  exit /b 1
)
echo.
echo Runtime patch installed successfully. You can now start Exile UI.
pause
