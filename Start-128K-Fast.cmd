@echo off
setlocal
echo Starting Qwen4 fast-128k profile (ContextSize=131072).
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\start-profile.ps1" -Profile fast-128k %*
if errorlevel 1 pause
