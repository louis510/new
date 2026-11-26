#!/usr/bin/env bash
# =====================================================================
# FuzeOS — Générateur automatique d'ISO bootable (BIOS + UEFI)
# =====================================================================
set -euo pipefail

[[ $EUID -eq 0 ]] || exec sudo -E "$0" "$@"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK_DIR="/tmp/fuzeos-iso-build"
OUTPUT_ISO="$SCRIPT_DIR/FuzeOS-24.04-FuzeCorp-Edition.iso"
BASE_ISO="$SCRIPT_DIR/xubuntu-24.04-desktop-amd64.iso"

echo "=========================================================="
echo "   CONSTRUCTION DE L'ISO FUZEOS — FUZECORP EDITION        "
echo "=========================================================="

# 1. Dépendances
apt-get update -y
apt-get install -y xorriso squashfs-tools isolinux syslinux-utils rsync wget curl p7zip-full

# 2. Détection dynamique de l'URL valide de l'ISO Xubuntu 24.04
if [[ ! -f "$BASE_ISO" ]]; then
  echo "→ Recherche de la version officielle active de Xubuntu 24.04..."
  RELEASE_PAGE="https://cdimage.ubuntu.com/xubuntu/releases/24.04/release/"
  
  # Trouver le nom exact du fichier ISO (ex: xubuntu-24.04.3-desktop-amd64.iso ou 24.04.5)
  ISO_FILENAME=$(curl -fsSL "$RELEASE_PAGE" | grep -oE 'xubuntu-24\.04\.[0-9]+-desktop-amd64\.iso' | head -n1 || true)
  
  if [[ -n "$ISO_FILENAME" ]]; then
    BASE_ISO_URL="$RELEASE_PAGE$ISO_FILENAME"
  else
    BASE_ISO_URL="https://cdimage.ubuntu.com/xubuntu/releases/24.04/release/xubuntu-24.04.3-desktop-amd64.iso"
  fi

  echo "→ Téléchargement de l'ISO depuis : $BASE_ISO_URL"
  wget -c -O "$BASE_ISO" "$BASE_ISO_URL" || {
    # Secours vers le miroir Ubuntu standard
    echo "Secours : essai sur le miroir standard..."
    wget -c -O "$BASE_ISO" "https://cdimage.ubuntu.com/xubuntu/releases/24.04/release/xubuntu-24.04.5-desktop-amd64.iso"
  }
fi

# 3. Préparer l'espace de travail
echo "→ Préparation de l'espace de travail..."
rm -rf "$WORK_DIR"
mkdir -p "$WORK_DIR/iso" "$WORK_DIR/squashfs"

# 4. Extraire l'ISO sans boucle de périphérique (7z fonctionne partout)
echo "→ Extraction de l'ISO de base..."
7z x "$BASE_ISO" -o"$WORK_DIR/iso" -y >/dev/null

# 5. Décompresser le filesystem racine (squashfs)
echo "→ Décompression du système de fichiers (squashfs)..."
unsquashfs -d "$WORK_DIR/squashfs" "$WORK_DIR/iso/casper/filesystem.squashfs"

# 6. Injecter FuzeOS dans le rootfs
echo "→ Injection des composants FuzeOS (thèmes, wizards, vidéos, easter eggs)..."
DESTDIR="$WORK_DIR/squashfs" "$SCRIPT_DIR/build-fuzeos.sh"

# Monter les pseudo-systèmes pour chroot
mount --bind /dev "$WORK_DIR/squashfs/dev" 2>/dev/null || true
mount --bind /run "$WORK_DIR/squashfs/run" 2>/dev/null || true
mount --bind /proc "$WORK_DIR/squashfs/proc" 2>/dev/null || true
mount --bind /sys "$WORK_DIR/squashfs/sys" 2>/dev/null || true

chroot "$WORK_DIR/squashfs" /bin/bash -c "
  update-initramfs -u 2>/dev/null || true
  gtk-update-icon-cache -f /usr/share/icons/hicolor 2>/dev/null || true
  update-desktop-database 2>/dev/null || true
" || true

umount -l "$WORK_DIR/squashfs/dev" 2>/dev/null || true
umount -l "$WORK_DIR/squashfs/run" 2>/dev/null || true
umount -l "$WORK_DIR/squashfs/proc" 2>/dev/null || true
umount -l "$WORK_DIR/squashfs/sys" 2>/dev/null || true

# 7. Recompresser le squashfs FuzeOS
echo "→ Recompression du squashfs FuzeOS..."
rm -f "$WORK_DIR/iso/casper/filesystem.squashfs"
mksquashfs "$WORK_DIR/squashfs" "$WORK_DIR/iso/casper/filesystem.squashfs" -comp xz -b 1048576

# Mise à jour de la taille du filesystem
printf $(du -sx --block-size=1 "$WORK_DIR/squashfs" | cut -f1) > "$WORK_DIR/iso/casper/filesystem.size"

# Mise à jour des sommes MD5
cd "$WORK_DIR/iso"
rm -f md5sum.txt
find -type f -print0 | xargs -0 md5sum | grep -v isolinux/boot.cat > md5sum.txt 2>/dev/null || true
cd "$SCRIPT_DIR"

# 8. Options de démarrage bootable
BOOT_OPTS=()
if [[ -f "$WORK_DIR/iso/isolinux/isolinux.bin" ]]; then
  BOOT_OPTS+=(-b isolinux/isolinux.bin -c isolinux/boot.cat -no-emul-boot -boot-load-size 4 -boot-info-table)
elif [[ -f "$WORK_DIR/iso/boot/grub/i386-pc/eltorito.img" ]]; then
  BOOT_OPTS+=(-b boot/grub/i386-pc/eltorito.img -c boot.catalog -no-emul-boot -boot-load-size 4 -boot-info-table)
fi

if [[ -f "$WORK_DIR/iso/boot/grub/efi.img" ]]; then
  BOOT_OPTS+=(-eltorito-alt-boot -e boot/grub/efi.img -no-emul-boot -isohybrid-gpt-basdat)
fi

echo "→ Génération de l'ISO bootable FuzeOS avec xorriso..."
xorriso -as mkisofs \
  -r -V "FuzeOS_FuzeCorp" \
  -J -l \
  "${BOOT_OPTS[@]}" \
  -o "$OUTPUT_ISO" \
  "$WORK_DIR/iso"

# Nettoyage
rm -rf "$WORK_DIR" "$BASE_ISO"

echo "=========================================================="
echo " ✓ ISO FUZEOS CRÉÉE AVEC SUCCÈS !"
echo " Emplacement : $OUTPUT_ISO"
echo " Didier valide. ⛏"
echo "=========================================================="
