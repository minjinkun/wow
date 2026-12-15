@echo off
setlocal
title WOW USB Verifier

where wsl.exe >nul 2>nul
if errorlevel 1 (
  echo WSL is not installed on this computer.
  if not defined WOW_NO_PAUSE pause
  exit /b 1
)

set "STAGE=%TEMP%\WOW-LINUX-VERIFY-%RANDOM%-%RANDOM%"
mkdir "%STAGE%" >nul 2>nul
if errorlevel 1 (
  echo Could not create the temporary verification folder.
  if not defined WOW_NO_PAUSE pause
  exit /b 1
)

echo Copying files for verification...
copy /y "%~dp0verify.sh" "%STAGE%\verify.sh" >nul
copy /y "%~dp0wow-runtime-x86_64-unknown-linux-gnu.tar.gz" "%STAGE%\wow-runtime-x86_64-unknown-linux-gnu.tar.gz" >nul
copy /y "%~dp0wow-runtime-x86_64-unknown-linux-gnu.tar.gz.sha256" "%STAGE%\wow-runtime-x86_64-unknown-linux-gnu.tar.gz.sha256" >nul
if errorlevel 1 (
  echo The USB package is incomplete or could not be copied.
  rmdir /s /q "%STAGE%"
  if not defined WOW_NO_PAUSE pause
  exit /b 1
)

set "WSL_STAGE="
for /f "usebackq delims=" %%I in (`wsl.exe wslpath -a "%STAGE%"`) do set "WSL_STAGE=%%I"
if not defined WSL_STAGE (
  echo WSL could not access the Windows temporary folder.
  rmdir /s /q "%STAGE%"
  if not defined WOW_NO_PAUSE pause
  exit /b 1
)

wsl.exe bash "%WSL_STAGE%/verify.sh"
set "VERIFY_STATUS=%ERRORLEVEL%"
rmdir /s /q "%STAGE%"

if "%VERIFY_STATUS%"=="0" (
  echo WOW USB verification completed successfully.
) else (
  echo WOW USB verification failed.
)
if not defined WOW_NO_PAUSE pause
exit /b %VERIFY_STATUS%
