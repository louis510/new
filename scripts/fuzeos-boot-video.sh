#!/usr/bin/env bash
# =====================================================================
# FuzeOS — Vidéo de démarrage (Intro Boot / Login)
# =====================================================================
set -euo pipefail

VIDEO="/usr/share/fuzeos/videos/fuzeos-boot.mp4"
FLAG_FILE="$HOME/.config/fuzeos/boot-video-enabled"

# Vérifier si la vidéo existe
if [[ ! -f "$VIDEO" ]]; then
  # Chercher dans le dossier local de dev
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  if [[ -f "$SCRIPT_DIR/../assets/videos/fuzeos-boot.mp4" ]]; then
    VIDEO="$SCRIPT_DIR/../assets/videos/fuzeos-boot.mp4"
  else
    exit 0
  fi
fi

# Si l'utilisateur a explicitement désactivé la vidéo
if [[ -f "$HOME/.config/fuzeos/boot-video-disabled" ]]; then
  exit 0
fi

# Petit délai pour laisser le gestionnaire de fenêtres initialiser l'écran
sleep 0.8

# Jouer avec le lecteur disponible
if command -v mpv >/dev/null 2>&1; then
  mpv --fs --no-osc --no-osd-bar --no-input-default-bindings --really-quiet --ontop "$VIDEO" 2>/dev/null || true
elif command -v ffplay >/dev/null 2>&1; then
  ffplay -fs -autoexit -loglevel quiet "$VIDEO" 2>/dev/null || true
elif command -v cvlc >/dev/null 2>&1; then
  cvlc --play-and-exit --fullscreen --no-video-title-show "$VIDEO" 2>/dev/null || true
elif command -v vlc >/dev/null 2>&1; then
  vlc --play-and-exit --fullscreen --no-video-title-show "$VIDEO" 2>/dev/null || true
fi
