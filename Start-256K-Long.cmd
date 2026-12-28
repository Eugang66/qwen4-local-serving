@echo off
setlocal
echo Starting Qwen4 long-256k profile (ContextSize=262144).
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\start-profile.ps1" -Profile long-256k %*
if errorlevel 1 pause
