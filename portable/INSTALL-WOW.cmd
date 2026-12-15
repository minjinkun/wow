@echo off
setlocal
title WOW Linux Installer

where wsl.exe >nul 2>nul
if errorlevel 1 (
  echo WSL is not installed on this computer.
  echo Install Ubuntu from Microsoft Store or run: wsl --install
  if not defined WOW_NO_PAUSE pause
  exit /b 1
)

set "STAGE=%TEMP%\WOW-LINUX-INSTALL-%RANDOM%-%RANDOM%"
mkdir "%STAGE%" >nul 2>nul
if errorlevel 1 (
  echo Could not create the temporary installation folder.
  if not defined WOW_NO_PAUSE pause
  exit /b 1
)

echo Copying the verified package to a WSL-accessible temporary folder...
copy /y "%~dp0install.sh" "%STAGE%\install.sh" >nul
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

echo Installing WOW in the default WSL distribution...
wsl.exe bash "%WSL_STAGE%/install.sh"
set "INSTALL_STATUS=%ERRORLEVEL%"
rmdir /s /q "%STAGE%"

if not "%INSTALL_STATUS%"=="0" (
  echo.
  echo WOW installation failed. Review the message above.
  if not defined WOW_NO_PAUSE pause
  exit /b %INSTALL_STATUS%
)

echo.
echo WOW installation completed.
echo Use RUN-WOW.cmd to start it.
if not defined WOW_NO_PAUSE pause
