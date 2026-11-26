#!/usr/bin/env bash
# =====================================================================
# FuzeOS — Générateur automatique d'ISO bootable (BIOS + UEFI)
# Ce script peut être exécuté sous Linux ou dans WSL 2 sous Windows
# =====================================================================
set -euo pipefail

[[ $EUID -eq 0 ]] || exec sudo -E "$0" "$@"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK_DIR="/tmp/fuzeos-iso-build"
OUTPUT_ISO="$SCRIPT_DIR/FuzeOS-24.04-FuzeCorp-Edition.iso"
BASE_ISO_URL="https://cdimage.ubuntu.com/xubuntu/releases/24.04/release/xubuntu-24.04-desktop-amd64.iso"
BASE_ISO="$SCRIPT_DIR/xubuntu-24.04-desktop-amd64.iso"

echo "=========================================================="
echo "   CONSTRUCTION DE L'ISO FUZEOS — FUZECORP EDITION        "
echo "=========================================================="

# 1. Vérifier / installer les paquets de compilation d'ISO
apt-get update -y
apt-get install -y xorriso squashfs-tools isolinux syslinux-utils rsync wget curl

# 2. Télécharger l'ISO de base Xubuntu si elle n'est pas déjà présente
if [[ ! -f "$BASE_ISO" ]]; then
  echo "→ Téléchargement de l'ISO de base Xubuntu 24.04 (peut prendre quelques minutes)..."
  wget -c -O "$BASE_ISO" "$BASE_ISO_URL" || {
    echo "Téléchargement échoué. Placez 'xubuntu-24.04-desktop-amd64.iso' dans le dossier du projet."
    exit 1
  }
fi

# 3. Préparer les répertoires de travail
echo "→ Préparation de l'espace de travail..."
rm -rf "$WORK_DIR"
mkdir -p "$WORK_DIR/iso" "$WORK_DIR/squashfs" "$WORK_DIR/mnt"

# 4. Extraire le contenu de l'ISO originale
echo "→ Extraction de l'ISO de base..."
mount -o loop,ro "$BASE_ISO" "$WORK_DIR/mnt"
rsync -a --exclude="/casper/filesystem.squashfs" "$WORK_DIR/mnt/" "$WORK_DIR/iso/"

# 5. Décompresser le système de fichiers (squashfs)
echo "→ Décompression du système de fichiers racine (rootfs)..."
unsquashfs -d "$WORK_DIR/squashfs" "$WORK_DIR/mnt/casper/filesystem.squashfs"
umount "$WORK_DIR/mnt"

# 6. Injecter FuzeOS dans le rootfs
echo "→ Injection de FuzeOS (thèmes, wizards, vidéos, easter eggs)..."
DESTDIR="$WORK_DIR/squashfs" "$SCRIPT_DIR/build-fuzeos.sh"

# Exécuter les mises à jour nécessaires dans le chroot
mount --bind /dev "$WORK_DIR/squashfs/dev"
mount --bind /run "$WORK_DIR/squashfs/run"
mount --bind /proc "$WORK_DIR/squashfs/proc"
mount --bind /sys "$WORK_DIR/squashfs/sys"

chroot "$WORK_DIR/squashfs" /bin/bash -c "
  update-initramfs -u
  gtk-update-icon-cache -f /usr/share/icons/hicolor 2>/dev/null || true
  update-desktop-database 2>/dev/null || true
"

umount "$WORK_DIR/squashfs/dev" || true
umount "$WORK_DIR/squashfs/run" || true
umount "$WORK_DIR/squashfs/proc" || true
umount "$WORK_DIR/squashfs/sys" || true

# 7. Recompresser le squashfs
echo "→ Recompression du squashfs FuzeOS..."
rm -f "$WORK_DIR/iso/casper/filesystem.squashfs"
mksquashfs "$WORK_DIR/squashfs" "$WORK_DIR/iso/casper/filesystem.squashfs" -comp xz -b 1048576

# Mettre à jour la taille du filesystem
printf $(du -sx --block-size=1 "$WORK_DIR/squashfs" | cut -f1) > "$WORK_DIR/iso/casper/filesystem.size"

# Mettre à jour les sommes MD5
cd "$WORK_DIR/iso"
rm -f md5sum.txt
find -type f -print0 | xargs -0 md5sum | grep -v isolinux/boot.cat > md5sum.txt || true
cd "$SCRIPT_DIR"

# 8. Générer l'ISO bootable avec xorriso
echo "→ Génération de l'ISO hybride bootable BIOS + UEFI..."
xorriso -as mkisofs \
  -r -V "FuzeOS_FuzeCorp" \
  -J -l -b isolinux/isolinux.bin \
  -c isolinux/boot.cat \
  -no-emul-boot -boot-load-size 4 -boot-info-table \
  -eltorito-alt-boot \
  -e boot/grub/efi.img \
  -no-emul-boot -isohybrid-gpt-basdat \
  -o "$OUTPUT_ISO" \
  "$WORK_DIR/iso"

# Nettoyage
rm -rf "$WORK_DIR"

echo "=========================================================="
echo " ✓ ISO FUZEOS CRÉÉE AVEC SUCCÈS !"
echo " Emplacement : $OUTPUT_ISO"
echo " Didier valide. Vous pouvez tester dans VirtualBox / VMware !"
echo "=========================================================="
