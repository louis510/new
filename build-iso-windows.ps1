# -*- coding: utf-8 -*-
<#
.SYNOPSIS
    Générateur d'ISO FuzeOS pour Windows (PowerShell)
    Permet de créer l'ISO FuzeOS directement depuis Windows via WSL ou d'exporter le projet.
#>

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$ErrorActionPreference = "Continue"

Write-Host ""
Write-Host " ==================================================================== " -ForegroundColor Magenta
Write-Host "          FUZEOS — FUZECORP EDITION · BUILDER WINDOWS                 " -ForegroundColor Cyan
Write-Host " ==================================================================== " -ForegroundColor Magenta
Write-Host "  Éditions incluses : Didier, Fuze, Paladium, Recube                  " -ForegroundColor Yellow
Write-Host "  Vidéo de démarrage : Oui (Reddit media)                             " -ForegroundColor Green
Write-Host "  Menu de configuration (OOBE) : Oui (style Windows/Debian)           " -ForegroundColor Cyan
Write-Host " ==================================================================== " -ForegroundColor Magenta
Write-Host ""

$CurrentDir = $PSScriptRoot
if (-not $CurrentDir) { $CurrentDir = (Get-Location).Path }

# Convertir le chemin Windows en chemin WSL (/mnt/c/...)
$DriveLetter = $CurrentDir.Substring(0, 1).ToLower()
$PathWithoutDrive = $CurrentDir.Substring(2).Replace("\", "/")
$WslPath = "/mnt/$DriveLetter$PathWithoutDrive"

Write-Host "[1/3] Vérification de l'environnement Linux sous Windows..." -ForegroundColor Cyan

# 1. Vérifier si WSL a au moins une distribution installée
$rawDistros = wsl.exe -l -q 2>$null
$installedDistros = @()
if ($rawDistros) {
    foreach ($line in $rawDistros) {
        # Nettoyage des caractères nuls Unicode
        $cleanLine = ($line -replace "\x00", "").Trim()
        if ($cleanLine.Length -gt 0) {
            $installedDistros += $cleanLine
        }
    }
}

if ($installedDistros.Count -eq 0) {
    Write-Host "  [!] WSL est activé mais AUCUNE distribution Linux n'est encore installée." -ForegroundColor DarkYellow
    Write-Host "      Pour générer l'ISO, une distribution (Ubuntu 24.04) est nécessaire." -ForegroundColor DarkGray
    Write-Host ""
    Write-Host "Voulez-vous installer Ubuntu 24.04 automatiquement maintenant ? (O/N)" -ForegroundColor Yellow
    $installChoice = Read-Host "Votre choix"

    if ($installChoice -match "^[oOyY]") {
        Write-Host ""
        Write-Host "→ Téléchargement et installation d'Ubuntu 24.04 via WSL..." -ForegroundColor Cyan
        Write-Host "  (Une fenêtre ou un prompt Windows peut s'ouvrir pour finaliser le premier lancement)" -ForegroundColor DarkGray
        Write-Host ""
        
        # Lance l'installation officielle d'Ubuntu
        Start-Process -FilePath "wsl.exe" -ArgumentList "--install", "-d", "Ubuntu-24.04" -Wait

        Write-Host ""
        Write-Host "Vérification après installation..." -ForegroundColor Cyan
        $rawDistros = wsl.exe -l -q 2>$null
        $installedDistros = @()
        if ($rawDistros) {
            foreach ($line in $rawDistros) {
                $cleanLine = ($line -replace "\x00", "").Trim()
                if ($cleanLine.Length -gt 0) { $installedDistros += $cleanLine }
            }
        }
    } else {
        Write-Host ""
        Write-Host "Sans distribution Linux dans WSL, vous pouvez :" -ForegroundColor Cyan
        Write-Host "  1. Lancer dans un terminal administrateur : wsl --install -d Ubuntu-24.04" -ForegroundColor White
        Write-Host "  2. Utiliser Cubic dans une VM VirtualBox avec Xubuntu 24.04" -ForegroundColor White
        Write-Host ""
        pause
        exit 0
    }
}

# 2. Si une distribution est présente, lancer la compilation
if ($installedDistros.Count -gt 0) {
    $targetDistro = $installedDistros[0]
    Write-Host "  [OK] Distribution détectée : $targetDistro" -ForegroundColor Green
    Write-Host ""
    Write-Host "Lancement de la compilation de l'ISO FuzeOS dans $targetDistro..." -ForegroundColor Cyan
    Write-Host "Chemin du projet : $WslPath" -ForegroundColor DarkGray
    Write-Host ""

    # Exécution dans WSL
    wsl.exe -d $targetDistro -u root -e bash -c "cd '$WslPath' && chmod +x build-fuzeos.sh tools/*.sh scripts/* && ./tools/build-iso-linux.sh"

    $ExpectedIso = Join-Path $CurrentDir "FuzeOS-24.04-FuzeCorp-Edition.iso"
    if (Test-Path $ExpectedIso) {
        Write-Host ""
        Write-Host "==========================================================" -ForegroundColor Green
        Write-Host " SUCCÈS ! L'ISO est prête dans votre dossier Windows :" -ForegroundColor Green
        Write-Host " $ExpectedIso" -ForegroundColor Yellow
        Write-Host " Vous pouvez la monter dans VirtualBox, VMware ou Rufus." -ForegroundColor Green
        Write-Host "==========================================================" -ForegroundColor Green
    }
} else {
    Write-Host "Installation reportée. Relancez ce script une fois Ubuntu installé." -ForegroundColor DarkYellow
}

Write-Host ""
pause
