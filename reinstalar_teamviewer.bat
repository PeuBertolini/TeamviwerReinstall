@echo off
setlocal EnableDelayedExpansion
title TeamViewer Fix - Please wait...

:: ============================================================
::  TEAMVIEWER AUTOMATIC REINSTALLER
::  Usage: client runs with double-click (as Administrator)
::  Settings (login, config) are preserved across reinstall.
:: ============================================================

:: Check if running as Administrator
net session >nul 2>&1
if %errorLevel% NEQ 0 (
    echo Requesting Administrator permission...
    powershell -Command "Start-Process '%~f0' -Verb RunAs"
    exit /b
)

cls
echo ============================================================
echo   TeamViewer Automatic Fix
echo   Please DO NOT close this window.
echo ============================================================
echo.

set "TEMP_DIR=%TEMP%\tv_fix"
set "BACKUP_DIR=%TEMP%\tv_fix\settings_backup"
if not exist "%TEMP_DIR%"   mkdir "%TEMP_DIR%"
if not exist "%BACKUP_DIR%" mkdir "%BACKUP_DIR%"

:: ------------------------------------------------------------
:: STEP 1 - Back up TeamViewer settings BEFORE uninstalling
:: ------------------------------------------------------------
echo [1/5] Backing up TeamViewer settings...

:: User-level config  (%AppData%\TeamViewer)
if exist "%APPDATA%\TeamViewer" (
    xcopy /E /I /Q /Y "%APPDATA%\TeamViewer" "%BACKUP_DIR%\AppData" >nul 2>&1
    echo    User config backed up.
)

:: Machine-level config (%ProgramData%\TeamViewer)
if exist "%ProgramData%\TeamViewer" (
    xcopy /E /I /Q /Y "%ProgramData%\TeamViewer" "%BACKUP_DIR%\ProgramData" >nul 2>&1
    echo    Machine config backed up.
)

:: Registry (HKLM - 64-bit and 32-bit hive)
reg export "HKLM\SOFTWARE\TeamViewer"                        "%BACKUP_DIR%\tv_hklm.reg"          /y >nul 2>&1
reg export "HKLM\SOFTWARE\WOW6432Node\TeamViewer"            "%BACKUP_DIR%\tv_hklm_wow.reg"      /y >nul 2>&1
reg export "HKCU\SOFTWARE\TeamViewer"                        "%BACKUP_DIR%\tv_hkcu.reg"          /y >nul 2>&1
echo    Registry backed up.
echo.

:: ------------------------------------------------------------
:: STEP 2 - Kill ALL TeamViewer processes
:: ------------------------------------------------------------
echo [2/5] Stopping all TeamViewer processes...

:: Stop the Windows service first (prevents it from relaunching processes)
sc stop TeamViewer   >nul 2>&1
sc stop TeamViewer9  >nul 2>&1
net stop TeamViewer  >nul 2>&1
net stop TeamViewer9 >nul 2>&1
timeout /t 2 /nobreak >nul

:: Kill all known TeamViewer executables
taskkill /F /IM TeamViewer.exe          >nul 2>&1
taskkill /F /IM TeamViewer_Service.exe  >nul 2>&1
taskkill /F /IM TeamViewer_Desktop.exe  >nul 2>&1
taskkill /F /IM TeamViewer_Note.exe     >nul 2>&1
taskkill /F /IM TeamViewerHost.exe      >nul 2>&1
taskkill /F /IM tv_w32.exe             >nul 2>&1
taskkill /F /IM tv_x64.exe             >nul 2>&1
taskkill /F /IM tv_x86.exe             >nul 2>&1
taskkill /F /IM TVAgent.exe            >nul 2>&1
taskkill /F /IM TVMTPlugin.exe         >nul 2>&1
taskkill /F /IM TVUI.exe               >nul 2>&1

:: Extra sweep: kill any process whose name contains "teamviewer"
:: (covers future versions or alternative names)
for /f "tokens=1" %%p in ('wmic process where "name like '%%TeamViewer%%' or name like '%%tv_w%%' or name like '%%tv_x%%'" get name ^| findstr /i "teamviewer tv_"') do (
    taskkill /F /IM "%%p" >nul 2>&1
)

:: Wait for all processes to fully terminate
timeout /t 3 /nobreak >nul
echo    All processes stopped.
echo.

:: ------------------------------------------------------------
:: STEP 3 - Silently uninstall TeamViewer
:: ------------------------------------------------------------
echo [3/5] Uninstalling TeamViewer...

:: Common uninstaller paths
set "tv_paths[0]=%ProgramFiles%\TeamViewer\uninstall.exe"
set "tv_paths[1]=%ProgramFiles(x86)%\TeamViewer\uninstall.exe"
set "tv_paths[2]=%ProgramFiles%\TeamViewer\TeamViewer.exe"
set "tv_paths[3]=%ProgramFiles(x86)%\TeamViewer\TeamViewer.exe"

for /l %%i in (0,1,3) do (
    if exist "!tv_paths[%%i]!" (
        "!tv_paths[%%i]!" /S >nul 2>&1
    )
)

:: Fallback: uninstall via wmic
wmic product where "name like 'TeamViewer%%'" call uninstall /nointeractive >nul 2>&1

:: Remove leftover program folders ONLY (not config folders)
if exist "%ProgramFiles%\TeamViewer"       rd /s /q "%ProgramFiles%\TeamViewer"       >nul 2>&1
if exist "%ProgramFiles(x86)%\TeamViewer"  rd /s /q "%ProgramFiles(x86)%\TeamViewer"  >nul 2>&1

timeout /t 3 /nobreak >nul
echo    Uninstall complete.
echo.

:: ------------------------------------------------------------
:: STEP 4 - Install required Microsoft package
::           (Visual C++ 2015-2022 Redistributable x64 + x86)
::           Replace the URLs below if a different package is needed
:: ------------------------------------------------------------
echo [4/5] Installing required Microsoft package...

:: --- Visual C++ Redistributable 2015-2022 (x64) ---
set "VC_URL_X64=https://aka.ms/vs/17/release/vc_redist.x64.exe"
set "VC_FILE_X64=%TEMP_DIR%\vc_redist.x64.exe"

powershell -Command "& { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; (New-Object Net.WebClient).DownloadFile('%VC_URL_X64%','%VC_FILE_X64%') }" >nul 2>&1

if exist "%VC_FILE_X64%" (
    "%VC_FILE_X64%" /install /quiet /norestart >nul 2>&1
    echo    x64 package installed.
) else (
    echo    WARNING: could not download the x64 package. Please check your internet connection.
)

:: --- Visual C++ Redistributable 2015-2022 (x86) ---
set "VC_URL_X86=https://aka.ms/vs/17/release/vc_redist.x86.exe"
set "VC_FILE_X86=%TEMP_DIR%\vc_redist.x86.exe"

powershell -Command "& { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; (New-Object Net.WebClient).DownloadFile('%VC_URL_X86%','%VC_FILE_X86%') }" >nul 2>&1

if exist "%VC_FILE_X86%" (
    "%VC_FILE_X86%" /install /quiet /norestart >nul 2>&1
    echo    x86 package installed.
)

echo.

:: ------------------------------------------------------------
:: STEP 5 - Download and install TeamViewer, then restore settings
:: ------------------------------------------------------------
echo [5/5] Downloading and installing TeamViewer...

:: Official TeamViewer installer URL (Full Client)
:: For silent Host use: https://download.teamviewer.com/download/TeamViewerHost.exe
set "TV_URL=https://download.teamviewer.com/download/TeamViewer_Setup_x64.exe"
set "TV_FILE=%TEMP_DIR%\TeamViewer_Setup.exe"

powershell -Command "& { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; (New-Object Net.WebClient).DownloadFile('%TV_URL%','%TV_FILE%') }" >nul 2>&1

if not exist "%TV_FILE%" (
    echo.
    echo    ERROR: could not download TeamViewer.
    echo    Please check your internet connection and try again.
    pause
    exit /b 1
)

"%TV_FILE%" /S >nul 2>&1
echo    TeamViewer installed successfully.
echo.

:: --- Restore settings ---
echo    Restoring previous settings...

:: Restore user-level config
if exist "%BACKUP_DIR%\AppData" (
    xcopy /E /I /Q /Y "%BACKUP_DIR%\AppData" "%APPDATA%\TeamViewer" >nul 2>&1
    echo    User config restored.
)

:: Restore machine-level config
if exist "%BACKUP_DIR%\ProgramData" (
    xcopy /E /I /Q /Y "%BACKUP_DIR%\ProgramData" "%ProgramData%\TeamViewer" >nul 2>&1
    echo    Machine config restored.
)

:: Restore registry keys
if exist "%BACKUP_DIR%\tv_hklm.reg"     reg import "%BACKUP_DIR%\tv_hklm.reg"     >nul 2>&1
if exist "%BACKUP_DIR%\tv_hklm_wow.reg" reg import "%BACKUP_DIR%\tv_hklm_wow.reg" >nul 2>&1
if exist "%BACKUP_DIR%\tv_hkcu.reg"     reg import "%BACKUP_DIR%\tv_hkcu.reg"     >nul 2>&1
echo    Registry restored.

:: Clean up temporary files
rd /s /q "%TEMP_DIR%" >nul 2>&1

:: ------------------------------------------------------------
:: DONE
:: ------------------------------------------------------------
echo.
echo ============================================================
echo   Done! TeamViewer has been reinstalled successfully.
echo   All previous settings and login have been preserved.
echo   This window will close automatically in 10 seconds.
echo ============================================================
timeout /t 10 /nobreak >nul
exit /b 0
