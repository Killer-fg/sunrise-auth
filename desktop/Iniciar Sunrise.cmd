@echo off
setlocal
title SUNRISE TWEAKS - 1.4
where powershell.exe >nul 2>&1
if errorlevel 1 (
  echo O Windows PowerShell 5.1 nao foi encontrado.
  pause
  exit /b 1
)
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Sunrise.ps1"
if errorlevel 1 (
  echo.
  echo O Sunrise encerrou com erro. Consulte a mensagem acima.
  pause
)
endlocal
