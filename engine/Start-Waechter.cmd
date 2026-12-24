@echo off
setlocal EnableExtensions DisableDelayedExpansion

set "__APPDIR__="
set "ComSpec=%__APPDIR__%cmd.exe"
if not exist "%ComSpec%" goto fehler_cmd

set "SYSROOT="
pushd "%__APPDIR__%"
for /f "tokens=1,2,*" %%A in ('.\reg.exe query "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" /v SystemRoot 2^>nul') do if /i "%%A"=="SystemRoot" if /i "%%B"=="REG_SZ" set "SYSROOT=%%C"
popd
if not defined SYSROOT for %%I in ("%__APPDIR__%..") do set "SYSROOT=%%~fI"
if not exist "%SYSROOT%\System32\" goto fehler_sysroot

set "PS=%SYSROOT%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%PS%" set "PS=%SYSROOT%\System32\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%PS%" goto fehler_ps

set "SystemRoot=%SYSROOT%"
set "windir=%SYSROOT%"
set "PSModulePath=%SYSROOT%\System32\WindowsPowerShell\v1.0\Modules"
set "WAECHTER_TESTMODUS="
set "ENTFERNT="
for %%P in (COR_ CORECLR_ COMPlus_ DOTNET_STARTUP_HOOKS DOTNET_ADDITIONAL_DEPS DOTNET_SHARED_STORE) do for /f "delims==" %%V in ('set %%P 2^>nul') do (
    set "%%V="
    set "ENTFERNT=1"
    echo WARNUNG: Gefaehrliche Umgebungsvariable fuer den Scanner entfernt: %%V
)

set "ADMIN=0"
"%SYSROOT%\System32\fltMC.exe" >nul 2>&1
if not errorlevel 1 set "ADMIN=1"

set "WAECHTER=%~dp0Waechter.ps1"
set "WAECHTER_CMD=%~f0"
set "WAECHTER_CMDEXE=%SYSROOT%\System32\cmd.exe"

if /i "%~1"=="/selbsttest" goto selbsttest
if not exist "%WAECHTER%" goto fehler_engine
if defined ENTFERNT (
    echo.
    echo Diese Variablen laden fremden Code in .NET-Programme und PowerShell.
    echo Sie stehen vermutlich in den Umgebungsvariablen des Benutzers - HKCU\Environment -
    echo und wirken dort weiter. Der Scan meldet sie. Bitte entfernen und neu anmelden.
    echo.
    pause
)

setlocal EnableDelayedExpansion
title ONIDEV Shield - Waechter-Engine
set "RECHTE=Standardbenutzer - einige Pruefungen eingeschraenkt"
if "!ADMIN!"=="1" set "RECHTE=Administrator"

:menue
cls
echo ==================================================================
echo   ONIDEV Shield - Waechter-Engine
echo   ONIDEV Shield by Oni - github.com/iamtherealcat
echo   Rechte: !RECHTE!
echo ==================================================================
echo.
echo   1  Vollscan (Autostarts, System, Projektordner)
echo   2  Projektordner scannen (Pfade eingeben)
echo   3  Quarantaene / Bereinigen (aus letztem Bericht)
echo   4  Wiederherstellen (aus Quarantaene)
echo   5  Als Administrator neu starten
echo   0  Beenden
echo.
set "WAHL="
set /p "WAHL=Auswahl: "
if "!WAHL!"=="1" goto vollscan
if "!WAHL!"=="2" goto projektscan
if "!WAHL!"=="3" goto quarantaene
if "!WAHL!"=="4" goto wiederherstellen
if "!WAHL!"=="5" goto admin
if "!WAHL!"=="0" goto ende
goto menue

:vollscan
"!PS!" -NoProfile -ExecutionPolicy Bypass -File "!WAECHTER!" -Modus Scan
echo.
pause
goto menue

:projektscan
echo.
echo Ordner eingeben, mehrere mit ; trennen. Ordner koennen auch per
echo Drag and Drop in dieses Fenster gezogen werden.
set "PFADE="
set /p "PFADE=Pfad(e): "
if not defined PFADE goto menue
set "PFADE=!PFADE:"=!"
set "PFADE=!PFADE:;=|!"
"!PS!" -NoProfile -ExecutionPolicy Bypass -File "!WAECHTER!" -Modus ProjektScan -ProjektPfade "!PFADE!"
echo.
pause
goto menue

:quarantaene
"!PS!" -NoProfile -ExecutionPolicy Bypass -File "!WAECHTER!" -Modus Quarantaene
echo.
pause
goto menue

:wiederherstellen
"!PS!" -NoProfile -ExecutionPolicy Bypass -File "!WAECHTER!" -Modus Wiederherstellen
echo.
pause
goto menue

:admin
echo Starte mit Administratorrechten neu. Windows fragt nach Bestaetigung ...
"!PS!" -NoProfile -NonInteractive -Command "$z = [char]34; try { Start-Process -FilePath $env:WAECHTER_CMDEXE -ArgumentList ('/d /c ' + $z + $z + $env:WAECHTER_CMD + $z + $z) -Verb RunAs -ErrorAction Stop; exit 0 } catch { exit 1 }"
if errorlevel 1 (
    echo Neustart als Administrator wurde abgebrochen.
    pause
    goto menue
)
goto ende

:selbsttest
echo SYSROOT=%SYSROOT%
echo COMSPEC=%ComSpec%
echo PS=%PS%
echo PSMODULEPATH=%PSModulePath%
echo ADMIN=%ADMIN%
for %%P in (COR_ CORECLR_ COMPlus_ DOTNET_STARTUP_HOOKS DOTNET_ADDITIONAL_DEPS DOTNET_SHARED_STORE WAECHTER_TESTMODUS) do for /f "delims==" %%V in ('set %%P 2^>nul') do echo REST=%%V
"%PS%" -NoProfile -NonInteractive -Command "'PSKIND=' + $env:SystemRoot + '|' + $env:PSModulePath; [Environment]::GetEnvironmentVariables().Keys | Where-Object { $_ -match '^(COR_|CORECLR_|COMPLUS_|DOTNET_STARTUP_HOOKS|DOTNET_ADDITIONAL_DEPS|DOTNET_SHARED_STORE|WAECHTER_TESTMODUS)' } | ForEach-Object { 'PSREST=' + $_ }"
endlocal
exit /b 0

:fehler_cmd
echo FEHLER: cmd.exe im Systemordner nicht gefunden.
goto fehler_ende
:fehler_sysroot
echo FEHLER: Windows-Ordner nicht ermittelbar.
goto fehler_ende
:fehler_ps
echo FEHLER: Windows PowerShell nicht gefunden: "%PS%"
goto fehler_ende
:fehler_engine
echo FEHLER: Waechter.ps1 nicht gefunden neben dieser Datei.
goto fehler_ende
:fehler_ende
if /i not "%~1"=="/selbsttest" pause
endlocal
exit /b 1

:ende
endlocal
exit /b 0
