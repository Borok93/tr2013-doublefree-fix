@echo off
setlocal EnableExtensions
title Tomb Raider 2013 - Stability Fixes
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0TR2013_Patch.ps1" -Set stability %*
echo.
pause
exit /b %ERRORLEVEL%