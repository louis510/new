#!/usr/bin/env bash
# =====================================================================
# FuzeOS — Télécharge et installe le Launcher officiel Recube
# =====================================================================
set -euo pipefail
[[ $EUID -eq 0 ]] || exec sudo -E "$0" "$@"
[[ "$(uname -m)" == x86_64 ]] || { echo "Recube : x86_64 uniquement."; exit 1; }

PAGE="${RECUBE_PAGE:-https://recube.gg/telecharger}"
URL="${RECUBE_URL:-}"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

if [[ -z "$URL" ]]; then
  echo "→ Recherche du lien Linux officiel sur $PAGE..."
  html=$(curl -fsSL -A "Mozilla/5.0 (X11; Linux x86_64)" "$PAGE" || true)
  base=$(sed -E 's#(https?://[^/]+).*#\1#' <<<"$PAGE")
  links=$(grep -oE "(https?:)?(//|/)[^\"' <>)]+\.(deb|AppImage)" <<<"$html" | sort -u || true)
  URL=$(grep -iE '\.deb$' <<<"$links" | head -n1 || true)
  [[ -n "$URL" ]] || URL=$(grep -iE '\.AppImage$' <<<"$links" | head -n1 || true)
  case "$URL" in
    "")
      echo "✗ Aucun .deb/.AppImage détecté automatiquement sur $PAGE."
      echo "→ Indique l'URL directe avec : RECUBE_URL=<url> install-recube.sh"
      exit 1
      ;;
    //*)  URL="https:$URL" ;;
    /*)   URL="$base$URL" ;;
  esac
fi

echo "→ Téléchargement de Recube depuis : $URL"
if [[ "$URL" == *.deb ]]; then
  curl -fL -o "$tmp/recube.deb" "$URL"
  apt-get install -y "$tmp/recube.deb"
else
  install -d /opt/recube
  curl -fL -o /opt/recube/Recube.AppImage "$URL"
  chmod 755 /opt/recube/Recube.AppImage
fi

echo "✓ Recube Launcher installé avec succès ! Disponible dans le menu FuzeCorp."
