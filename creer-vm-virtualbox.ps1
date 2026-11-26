<#
.SYNOPSIS
    Créateur automatique de Machine Virtuelle FuzeOS pour VirtualBox
#>

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$ErrorActionPreference = "Stop"

Write-Host ""
Write-Host " ==================================================================== " -ForegroundColor Magenta
Write-Host "         FUZEOS — CRÉATION AUTOMATIQUE DE LA VM VIRTUALBOX            " -ForegroundColor Cyan
Write-Host " ==================================================================== " -ForegroundColor Magenta
Write-Host ""

$VBoxManage = "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe"
if (-not (Test-Path $VBoxManage)) {
    Write-Host "ERREUR : VirtualBox n'est pas trouvé dans 'C:\Program Files\Oracle\VirtualBox\'" -ForegroundColor Red
    pause
    exit 1
}

$CurrentDir = $PSScriptRoot
if (-not $CurrentDir) { $CurrentDir = (Get-Location).Path }

$VmName = "FuzeOS-FuzeCorp-Edition"
$DiskPath = Join-Path $CurrentDir "FuzeOS-disk.vdi"

# Vérifier si une ISO Xubuntu / Ubuntu est déjà présente dans le dossier
$existingIso = Get-ChildItem -Path $CurrentDir -Filter "*.iso" | Where-Object { $_.Name -match "ubuntu|debian" } | Select-Object -First 1

if ($existingIso) {
    $IsoPath = $existingIso.FullName
    Write-Host "[1/3] [OK] ISO locale détectée : $($existingIso.Name)" -ForegroundColor Green
} else {
    $IsoPath = Join-Path $CurrentDir "xubuntu-24.04-desktop-amd64.iso"
    $IsoUrl = "https://cdimage.ubuntu.com/xubuntu/releases/24.04/release/xubuntu-24.04.3-desktop-amd64.iso"

    Write-Host "[1/3] L'ISO de base Xubuntu 24.04 n'est pas encore présente." -ForegroundColor Yellow
    Write-Host "      Taille : environ 4 Go (système officiel sécurisé)." -ForegroundColor DarkGray
    Write-Host ""
    Write-Host "Voulez-vous lancer le téléchargement maintenant ? (O/N)" -ForegroundColor Cyan
    $dlChoice = Read-Host "Votre choix"
    if ($dlChoice -match "^[oOyY]") {
        Write-Host ""
        Write-Host "→ Téléchargement officiel en cours (reprise automatique supportée)..." -ForegroundColor Cyan
        Write-Host "URL : $IsoUrl" -ForegroundColor DarkGray
        Write-Host ""
        
        # Téléchargement robuste avec curl (intégré à Windows 10/11)
        & curl.exe -# -L -C - -o $IsoPath $IsoUrl
        
        if (-not (Test-Path $IsoPath) -or (Get-Item $IsoPath).Length -lt 1000000) {
            Write-Host "Échec du téléchargement. Vérifiez votre connexion internet." -ForegroundColor Red
            pause
            exit 1
        }
        Write-Host ""
        Write-Host "  [OK] Téléchargement terminé avec succès !" -ForegroundColor Green
    } else {
        Write-Host "Téléchargement annulé. Déposez une ISO Xubuntu dans ce dossier et relancez." -ForegroundColor Yellow
        pause
        exit 0
    }
}

# 2. Configuration dans VirtualBox
Write-Host ""
Write-Host "[2/3] Configuration de la Machine Virtuelle dans VirtualBox..." -ForegroundColor Cyan
$existingVms = & $VBoxManage list vms
if ($existingVms -match """$VmName""") {
    Write-Host "  → La VM '$VmName' existe déjà. Démarrage..." -ForegroundColor Yellow
} else {
    Write-Host "  → Création de la VM '$VmName'..." -ForegroundColor Cyan
    & $VBoxManage createvm --name $VmName --ostype "Ubuntu_64" --register

    Write-Host "  → Allocation des ressources (4 Go RAM, 2 CPUs, 128 Mo VRAM)..." -ForegroundColor DarkGray
    & $VBoxManage modifyvm $VmName --memory 4096 --cpus 2 --vram 128 --graphicscontroller vmsvga --boot1 dvd --boot2 disk --audio-enabled on

    Write-Host "  → Création du disque virtuel (25 Go)..." -ForegroundColor DarkGray
    if (-not (Test-Path $DiskPath)) {
        & $VBoxManage createmedium disk --filename $DiskPath --size 25000
    }

    Write-Host "  → Connexion du stockage et de l'ISO..." -ForegroundColor DarkGray
    & $VBoxManage storagectl $VmName --name "SATA Controller" --add sata --controller IntelAhci
    & $VBoxManage storageattach $VmName --storagectl "SATA Controller" --port 0 --device 0 --type hdd --medium $DiskPath
    & $VBoxManage storageattach $VmName --storagectl "SATA Controller" --port 1 --device 0 --type dvddrive --medium $IsoPath

    Write-Host "  → Configuration du dossier partagé FuzeOS..." -ForegroundColor DarkGray
    & $VBoxManage sharedfolder add $VmName --name "fuzeos_share" --hostpath $CurrentDir --automount
}

# 3. Démarrer la VM
Write-Host ""
Write-Host "[3/3] Démarrage de FuzeOS dans VirtualBox..." -ForegroundColor Green
& $VBoxManage startvm $VmName

Write-Host ""
Write-Host "==========================================================" -ForegroundColor Magenta
Write-Host " MACHINE VIRTUELLE DÉMARRÉE AVEC SUCCÈS DANS VIRTUALBOX ! " -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Magenta
Write-Host ""
Write-Host "Dans la fenêtre VirtualBox qui vient de s'ouvrir :" -ForegroundColor Yellow
Write-Host "1. Choisissez 'Try or Install Xubuntu'." -ForegroundColor White
Write-Host "2. Une fois sur le bureau, ouvrez le terminal (Ctrl+Alt+T)." -ForegroundColor White
Write-Host "3. Accédez au dossier partagé avec Windows :" -ForegroundColor White
Write-Host "   cd /media/sf_fuzeos_share" -ForegroundColor Cyan
Write-Host "4. Lancez l'installation de FuzeOS :" -ForegroundColor White
Write-Host "   chmod +x build-fuzeos.sh && sudo ./build-fuzeos.sh" -ForegroundColor Cyan
Write-Host "5. Redémarrez : FuzeOS est en place avec la vidéo," -ForegroundColor White
Write-Host "   le menu de configuration, les fonds d'écran et tout !" -ForegroundColor White
Write-Host "==========================================================" -ForegroundColor Magenta
Write-Host ""
pause
