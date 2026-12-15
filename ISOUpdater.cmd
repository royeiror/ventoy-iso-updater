@echo off
rem Ventoy ISO Updater - doble clic para abrir la interfaz.
rem Para un reporte en consola: ISOUpdater.cmd -Reporte
cd /d "%~dp0"
if "%~1"=="" (
  start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%~dp0ISOUpdater.ps1"
) else (
  powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File "%~dp0ISOUpdater.ps1" %*
  pause
)
