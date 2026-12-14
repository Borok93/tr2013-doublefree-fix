@echo off
setlocal EnableExtensions
title Tomb Raider 2013 - Load Patch (experimental)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0TR2013_Patch.ps1" -Set load %*
set "rc=%ERRORLEVEL%"
echo.
pause
exit /b %rc%