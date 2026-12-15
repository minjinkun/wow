@echo off
setlocal
title WOW
wsl.exe bash -lc "if [ ! -x \"$HOME/.local/bin/wow\" ]; then echo 'WOW is not installed. Run INSTALL-WOW.cmd first.'; exit 1; fi; exec \"$HOME/.local/bin/wow\""
if errorlevel 1 if not defined WOW_NO_PAUSE pause
