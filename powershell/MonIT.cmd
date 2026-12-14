@echo off
rem MonIT launcher: the execution policy is bypassed for this process only,
rem the machine-wide policy is left unchanged.
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0MonIT.ps1" %*
if errorlevel 1 pause
