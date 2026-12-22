@echo off
setlocal
cd /d "%~dp0"
if not exist research-fund.jar (
  echo Run build.ps1 before launching.
  exit /b 1
)
java -cp "research-fund.jar;lib/*" rf.Main %*
exit /b %errorlevel%
