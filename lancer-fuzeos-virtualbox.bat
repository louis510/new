@echo off
chcp 65001 >nul
title FuzeOS ? Lancement VirtualBox
color 0D
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0creer-vm-virtualbox.ps1"
pause