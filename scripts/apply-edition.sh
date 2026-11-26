#!/usr/bin/env bash
# =====================================================================
# FuzeOS — Script de changement d'Édition (Fond d'écran + Palette)
# Usage : apply-edition [didier|fuze|paladium|recube]
# =====================================================================
set -euo pipefail

EDITION="${1:-didier}"
BG_DIR="/usr/share/backgrounds/fuzeos"
WP=""
ACCENT="#7B2CBF"

case "$EDITION" in
  didier)
    WP="$BG_DIR/wallpaper-didier.svg"
    ACCENT="#7B2CBF"
    ;;
  fuze)
    WP="$BG_DIR/wallpaper-fuze.svg"
    ACCENT="#FF4500"
    ;;
  paladium)
    WP="$BG_DIR/wallpaper-paladium.svg"
    ACCENT="#FF6B35"
    ;;
  recube)
    WP="$BG_DIR/wallpaper-recube.svg"
    ACCENT="#00E5FF"
    ;;
  *)
    echo "Usage: apply-edition [didier|fuze|paladium|recube]"
    exit 1
    ;;
esac

# 1. Appliquer le fond d'écran dans XFCE
if command -v xfconf-query >/dev/null 2>&1; then
  for prop in $(xfconf-query -c xfce4-desktop -l 2>/dev/null | grep 'last-image$' || true); do
    xfconf-query -c xfce4-desktop -p "$prop" -s "$WP" 2>/dev/null || true
  done
  for prop in $(xfconf-query -c xfce4-desktop -l 2>/dev/null | grep 'image-style$' || true); do
    xfconf-query -c xfce4-desktop -p "$prop" -s 5 2>/dev/null || true
  done
fi

# 2. Appliquer dans GNOME / MATE si présent
if command -v gsettings >/dev/null 2>&1; then
  gsettings set org.gnome.desktop.background picture-uri "file://$WP" 2>/dev/null || true
  gsettings set org.gnome.desktop.background picture-uri-dark "file://$WP" 2>/dev/null || true
fi

# 3. Sauvegarder l'édition courante
mkdir -p /etc/fuzeos
echo "$EDITION" > /etc/fuzeos/current-edition
echo "$WP" > /etc/fuzeos/current-wallpaper

# 4. Mettre à jour l'accent GTK si le fichier existe
if [[ -f "$HOME/.config/gtk-3.0/gtk.css" ]]; then
  sed -i "s/@define-color accent_color .*/@define-color accent_color $ACCENT;/" "$HOME/.config/gtk-3.0/gtk.css" 2>/dev/null || true
  sed -i "s/@define-color theme_selected_bg_color .*/@define-color theme_selected_bg_color $ACCENT;/" "$HOME/.config/gtk-3.0/gtk.css" 2>/dev/null || true
fi

echo "✓ Édition FuzeOS appliquée : $EDITION ($WP)"
