#!/usr/bin/env bash
# =====================================================================
# FuzeOS — FuzeCorp Edition · Script d'Installation & Construction
# Base : Ubuntu 24.04 LTS (Xubuntu / XFCE) ou Debian 12 (XFCE)
# =====================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
R="${DESTDIR:-}"
SYS=1
[[ -n "$R" ]] && SYS=0

if (( SYS )) && [[ $EUID -ne 0 ]]; then
  echo "→ Ce script doit être lancé avec sudo (ou en root dans le chroot de construction)."
  exit 1
fi

export DEBIAN_FRONTEND=noninteractive

HOST_FUZE="fuzecorp-pc"
USER_FUZE="didier"
PASS_FUZE="${FUZE_PASS:-fuzecorp}"

# Dossiers cibles
SKEL="$R/etc/skel"
SHARE="$R/usr/share/fuzeos"
BG="$R/usr/share/backgrounds/fuzeos"
ICONS="$R/usr/share/icons/hicolor/scalable/apps"
APPS="$R/usr/share/applications"
BIN="$R/usr/local/bin"
AUTOSTART="$R/etc/xdg/autostart"

log()  { printf '\e[1;38;2;123;44;191m[FuzeOS]\e[0m %s\n' "$*"; }
warn() { printf '\e[1;38;2;255;69;0m[FuzeOS][!]\e[0m %s\n' "$*"; }

# ---------------------------------------------------------------------
# 0. INSTALLATION DES PAQUETS NÉCESSAIRES
# ---------------------------------------------------------------------
if (( SYS )); then
  log "Mise à jour des dépôts et installation des paquets..."
  apt-get update -y

  if [[ "${INSTALL_DESKTOP:-0}" == 1 ]]; then
    if grep -qi ubuntu /etc/os-release; then
      apt-get install -y xubuntu-core lightdm
    else
      apt-get install -y task-xfce-desktop lightdm
    fi
  fi

  # Outils essentiels, multimédia (mpv pour la vidéo boot), GTK3 Python pour le wizard
  apt-get install -y --no-install-recommends \
    sudo zenity curl wget ca-certificates lm-sensors \
    librsvg2-bin xdg-utils desktop-file-utils libglib2.0-bin \
    mpv python3 python3-gi gir1.2-gtk-3.0

  apt-get install -y fastfetch 2>/dev/null || apt-get install -y neofetch 2>/dev/null || warn "ni fastfetch ni neofetch"
  apt-get install -y libfuse2t64 2>/dev/null || apt-get install -y libfuse2 2>/dev/null || warn "libfuse2 absent (nécessaire pour AppImage)"
fi

# ---------------------------------------------------------------------
# 1. IDENTITÉ FUZEOS (Hostname, Issue, Motd, Casper)
# ---------------------------------------------------------------------
log "Configuration de l'identité FuzeOS..."
mkdir -p "$R/etc"
echo "$HOST_FUZE" > "$R/etc/hostname"

if [[ -f "$R/etc/hosts" ]]; then
  grep -q '^127.0.1.1' "$R/etc/hosts" && sed -i "s/^127.0.1.1.*/127.0.1.1 $HOST_FUZE/" "$R/etc/hosts" \
    || echo "127.0.1.1 $HOST_FUZE" >> "$R/etc/hosts"
fi

if [[ -e "$R/etc/os-release" ]]; then
  sed -i --follow-symlinks 's/^PRETTY_NAME=.*/PRETTY_NAME="FuzeOS — FuzeCorp Edition"/' "$R/etc/os-release" 2>/dev/null || true
fi

cat > "$R/etc/issue" <<'EOF'
FuzeOS — FuzeCorp Edition \n \l
« Didier te regarde. »

EOF

cat > "$R/etc/motd" <<'EOF'
FuzeOS — FuzeCorp Edition · Propulsé par l'obsidienne de Didier
EOF

if [[ -f "$R/etc/casper.conf" ]]; then
  sed -i "s/^export USERNAME=.*/export USERNAME=\"$USER_FUZE\"/; s/^export HOST=.*/export HOST=\"$HOST_FUZE\"/; s/^export USERFULLNAME=.*/export USERFULLNAME=\"Didier\"/" "$R/etc/casper.conf"
fi

# ---------------------------------------------------------------------
# 2. COPIE DES FICHIERS ASSETS (Fonds d'écran 4K, Icônes, Vidéo de boot)
# ---------------------------------------------------------------------
log "Copie des fonds d'écran, logos et icônes..."
mkdir -p "$BG" "$ICONS" "$SHARE/videos"

# Wallpapers
cp -r "$SCRIPT_DIR/assets/wallpapers/"* "$BG/" 2>/dev/null || true

# Conversion PNG des wallpapers pour compatibilité maximale
if command -v rsvg-convert >/dev/null 2>&1; then
  for svg in "$BG/"*.svg; do
    png="${svg%.svg}.png"
    [[ -f "$png" ]] || rsvg-convert -w 1920 -h 1080 "$svg" -o "$png" 2>/dev/null || true
  done
fi

# Icons
cp -r "$SCRIPT_DIR/assets/icons/"* "$ICONS/" 2>/dev/null || true

# Vidéo de démarrage
if [[ -f "$SCRIPT_DIR/assets/videos/fuzeos-boot.mp4" ]]; then
  log "Installation de la vidéo de démarrage (intro officielle)..."
  cp "$SCRIPT_DIR/assets/videos/fuzeos-boot.mp4" "$SHARE/videos/fuzeos-boot.mp4"
fi

# ---------------------------------------------------------------------
# 3. SCRIPTS EXÉCUTABLES & COMMANDES
# ---------------------------------------------------------------------
log "Installation des scripts exécutables dans /usr/local/bin..."
mkdir -p "$BIN"

install -m 755 "$SCRIPT_DIR/scripts/apply-edition.sh" "$BIN/apply-edition"
install -m 755 "$SCRIPT_DIR/scripts/fuzeos-boot-video.sh" "$BIN/fuzeos-boot-video"
install -m 755 "$SCRIPT_DIR/scripts/fuzeos-setup-wizard.py" "$BIN/fuzeos-setup-wizard"
install -m 755 "$SCRIPT_DIR/scripts/install-recube.sh" "$BIN/install-recube.sh"
install -m 755 "$SCRIPT_DIR/scripts/recube-launch" "$BIN/recube-launch"
install -m 755 "$SCRIPT_DIR/scripts/didier" "$BIN/didier"
install -m 755 "$SCRIPT_DIR/scripts/geiger" "$BIN/geiger"
install -m 755 "$SCRIPT_DIR/scripts/fuzeos-usb-trap" "$BIN/fuzeos-usb-trap"
install -m 755 "$SCRIPT_DIR/scripts/fuzeos-welcome" "$BIN/fuzeos-welcome"

# ---------------------------------------------------------------------
# 4. CONFIGURATIONS BUREAU, MENUS & THEMES
# ---------------------------------------------------------------------
log "Installation des configurations de bureau..."
mkdir -p "$R/etc/xdg/xfce4/xfconf/xfce-perchannel-xml"
mkdir -p "$SKEL/.config/xfce4/terminal"
mkdir -p "$SKEL/.config/gtk-3.0"
mkdir -p "$R/etc/xdg/menus/applications-merged"
mkdir -p "$R/usr/share/desktop-directories"
mkdir -p "$AUTOSTART"

# XFCE desktop & settings
cp "$SCRIPT_DIR/config/xfce4/xfce4-desktop.xml" "$R/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/"
cp "$SCRIPT_DIR/config/xfce4/xsettings.xml" "$R/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/"
cp "$SCRIPT_DIR/config/xfce4/terminalrc" "$SKEL/.config/xfce4/terminal/"
cp "$SCRIPT_DIR/config/gtk-3.0/gtk.css" "$SKEL/.config/gtk-3.0/"

# Menus FuzeCorp
cp "$SCRIPT_DIR/config/menus/fuzecorp.menu" "$R/etc/xdg/menus/applications-merged/"
cp "$SCRIPT_DIR/config/menus/fuzecorp.directory" "$R/usr/share/desktop-directories/"

# Autostart (Wizard premier boot + Vidéo de démarrage)
cp "$SCRIPT_DIR/config/autostart/"* "$AUTOSTART/"

# ---------------------------------------------------------------------
# 5. DOSSIER SKEL (Bureau, Dossier secret, .bashrc)
# ---------------------------------------------------------------------
log "Configuration du dossier /etc/skel..."
mkdir -p "$SKEL/Desktop" "$APPS"
cp -r "$SCRIPT_DIR/skel/Desktop/"*.desktop "$APPS/"
cp -r "$SCRIPT_DIR/skel/Desktop/"*.desktop "$SKEL/Desktop/"
chmod 755 "$SKEL/Desktop/"*.desktop "$APPS/"*.desktop 2>/dev/null || true

cp -r "$SCRIPT_DIR/skel/.FuzeCorp_Confidentiel" "$SKEL/"
cp "$SCRIPT_DIR/skel/.bashrc" "$SKEL/.bashrc"

# GNOME Wallpaper Override si présent
if [[ -f "$R/usr/share/glib-2.0/schemas/org.gnome.desktop.background.gschema.xml" ]]; then
  cat > "$R/usr/share/glib-2.0/schemas/90_fuzeos.gschema.override" <<'EOF'
[org.gnome.desktop.background]
picture-uri='file:///usr/share/backgrounds/fuzeos/wallpaper-didier.svg'
picture-uri-dark='file:///usr/share/backgrounds/fuzeos/wallpaper-didier.svg'
primary-color='#0D0D12'
[org.gnome.desktop.interface]
color-scheme='prefer-dark'
EOF
  (( SYS )) && { glib-compile-schemas /usr/share/glib-2.0/schemas/ 2>/dev/null || true; }
fi

# ---------------------------------------------------------------------
# 6. UTILISATEUR & FINALISATION
# ---------------------------------------------------------------------
if (( SYS )); then
  gtk-update-icon-cache -f /usr/share/icons/hicolor 2>/dev/null || true
  update-desktop-database 2>/dev/null || true

  groups=""; for g in sudo adm cdrom plugdev audio video; do getent group "$g" >/dev/null && groups+="$g,"; done
  if ! id "$USER_FUZE" &>/dev/null; then
    log "Création de l'utilisateur $USER_FUZE (mot de passe : $PASS_FUZE)"
    useradd -m -s /bin/bash -c "Didier" -G "${groups%,}" "$USER_FUZE"
    echo "$USER_FUZE:$PASS_FUZE" | chpasswd
  fi
  cp -rn "$SKEL/." "/home/$USER_FUZE/" 2>/dev/null || true
  chown -R "$USER_FUZE:$USER_FUZE" "/home/$USER_FUZE" 2>/dev/null || true

  apt-get clean
fi

log "====================================================================="
log " FuzeOS — FuzeCorp Edition a été installée avec succès !"
log " Éditions disponibles : Didier, Fuze, Paladium, Recube"
log " Vidéo de boot configurée. Didier valide. ⛏"
log "====================================================================="
