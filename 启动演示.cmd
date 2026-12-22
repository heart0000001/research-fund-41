@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0demo.ps1" %*
set "rf_exit=%errorlevel%"
if not "%rf_exit%"=="0" pause
exit /b %rf_exit%
