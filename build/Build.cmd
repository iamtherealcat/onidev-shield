@echo off
setlocal
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "%~dp0Build.ps1" %*
set "AF_RC=%ERRORLEVEL%"
if not "%~1"=="" goto ende
if defined AF_KEINE_PAUSE goto ende
set "AF_DOPPELKLICK="
for %%a in (%CMDCMDLINE%) do if /i "%%~a"=="/c" set "AF_DOPPELKLICK=1"
if not defined AF_DOPPELKLICK goto ende
echo.
pause
:ende
endlocal & exit /b %AF_RC%
