#!/usr/bin/env bash
# =====================================================================
#  FuzeOS — FuzeCorp Edition  ·  build-fuzeos.sh
#  Base : Ubuntu 24.04 LTS (Xubuntu / XFCE) ou Debian 12 (XFCE)
#
#  Usage :
#    sudo ./build-fuzeos.sh                    -> VM, ou chroot Cubic
#    sudo INSTALL_DESKTOP=1 ./build-fuzeos.sh  -> installe aussi XFCE
#    DESTDIR=./rootfs ./build-fuzeos.sh        -> génère seulement l'overlay
#         de fichiers (sans apt/user) pour live-build config/includes.chroot
# =====================================================================
set -euo pipefail

R="${DESTDIR:-}"; SYS=1; [[ -n "$R" ]] && SYS=0
if (( SYS )) && [[ $EUID -ne 0 ]]; then echo "→ Lance ce script avec sudo (ou en root dans le chroot Cubic)."; exit 1; fi
export DEBIAN_FRONTEND=noninteractive

HOST_FUZE="fuzecorp-pc"
USER_FUZE="didier"
PASS_FUZE="${FUZE_PASS:-fuzecorp}"
C_BG="#0D0D12"; C_VIO="#7B2CBF"; C_ORA="#FF4500"; C_CYA="#00E5FF"

SKEL="$R/etc/skel"
SHARE="$R/usr/share/fuzeos"
BG="$R/usr/share/backgrounds/fuzeos"
ICONS="$R/usr/share/icons/hicolor/scalable/apps"
APPS="$R/usr/share/applications"
BIN="$R/usr/local/bin"

log()  { printf '\e[1;38;2;123;44;191m[FuzeOS]\e[0m %s\n' "$*"; }
warn() { printf '\e[1;38;2;255;69;0m[FuzeOS][!]\e[0m %s\n' "$*"; }
w()    { mkdir -p "$(dirname "$1")"; cat > "$1"; }          # écrit stdin dans un fichier
wx()   { w "$1"; chmod 755 "$1"; }                          # idem + exécutable

# ---------------------------------------------------------------------
# 0. PAQUETS
# ---------------------------------------------------------------------
if (( SYS )); then
  log "Installation des paquets..."
  apt-get update -y
  if [[ "${INSTALL_DESKTOP:-0}" == 1 ]]; then
    . /etc/os-release
    if [[ "$ID" == ubuntu ]]; then apt-get install -y xubuntu-core lightdm
    else apt-get install -y task-xfce-desktop; fi
  fi
  apt-get install -y sudo zenity curl wget ca-certificates lm-sensors figlet lolcat \
      librsvg2-bin xdg-utils desktop-file-utils libglib2.0-bin
  apt-get install -y fastfetch || apt-get install -y neofetch || warn "ni fastfetch ni neofetch"
  apt-get install -y libfuse2t64 || apt-get install -y libfuse2 || warn "libfuse2 absent (AppImage)"
fi

# ---------------------------------------------------------------------
# 1. IDENTITÉ
# ---------------------------------------------------------------------
log "Identité FuzeOS..."
w "$R/etc/hostname" <<< "$HOST_FUZE"
if [[ -f "$R/etc/hosts" ]]; then
  grep -q '^127.0.1.1' "$R/etc/hosts" && sed -i "s/^127.0.1.1.*/127.0.1.1 $HOST_FUZE/" "$R/etc/hosts" \
    || echo "127.0.1.1 $HOST_FUZE" >> "$R/etc/hosts"
fi
if [[ -e "$R/etc/os-release" ]]; then
  sed -i --follow-symlinks 's/^PRETTY_NAME=.*/PRETTY_NAME="FuzeOS — FuzeCorp Edition"/' "$R/etc/os-release"
fi
w "$R/etc/issue" <<'EOF'
FuzeOS — FuzeCorp Edition \n \l
« Didier te regarde. »

EOF
w "$R/etc/motd" <<'EOF'
 FuzeOS — FuzeCorp Edition · propulsé par l'obsidienne de Didier
EOF
if [[ -f "$R/etc/casper.conf" ]]; then   # session live Ubuntu
  sed -i "s/^export USERNAME=.*/export USERNAME=\"$USER_FUZE\"/; s/^export HOST=.*/export HOST=\"$HOST_FUZE\"/; s/^export USERFULLNAME=.*/export USERFULLNAME=\"Didier\"/" "$R/etc/casper.conf"
fi

# ---------------------------------------------------------------------
# 2. FOND D'ÉCRAN SVG (Didier + logo FuzeOS, style Minecraft)
# ---------------------------------------------------------------------
log "Génération du fond d'écran..."
mkdir -p "$BG"
W="$BG/fuzeos-wallpaper.svg"
px() { printf '<rect x="%d" y="%d" width="%d" height="%d" fill="%s"/>\n' $(($1*25)) $(($2*25)) $(($3*25)) $(($4*25)) "$5"; }
RANDOM=1337
{
cat <<EOF
<svg xmlns="http://www.w3.org/2000/svg" width="3840" height="2160" viewBox="0 0 1920 1080">
<defs>
  <radialGradient id="bg" cx="50%" cy="45%" r="75%"><stop offset="0" stop-color="#1c1033"/><stop offset="1" stop-color="$C_BG"/></radialGradient>
  <linearGradient id="logo" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="$C_VIO"/><stop offset="1" stop-color="$C_CYA"/></linearGradient>
  <filter id="glow" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="8" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
  <filter id="halo" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="60"/></filter>
  <pattern id="grid" width="48" height="48" patternUnits="userSpaceOnUse"><path d="M48 0H0V48" fill="none" stroke="#ffffff" stroke-opacity="0.04"/></pattern>
</defs>
<rect width="1920" height="1080" fill="url(#bg)"/>
<rect width="1920" height="1080" fill="url(#grid)"/>
EOF
# blocs "Minecraft" aléatoires (reproductibles)
cols=("$C_VIO" "$C_CYA" "$C_ORA" "$C_VIO")
for ((y=0; y<23; y++)); do for ((x=0; x<40; x++)); do
  if (( RANDOM % 100 < 14 )); then
    printf '<rect x="%d" y="%d" width="48" height="48" fill="%s" opacity="0.%02d"/>\n' $((x*48)) $((y*48)) "${cols[RANDOM%4]}" $((6 + RANDOM%9))
  fi
done; done
cat <<EOF
<ellipse cx="1260" cy="540" rx="330" ry="330" fill="$C_VIO" opacity="0.35" filter="url(#halo)"/>
<g transform="translate(1060,340)">
EOF
# Didier : bloc d'obsidienne 16x16
shades=("#120d1f" "#1a1230" "#221542" "#0f0c18" "#2a1a52" "#170f2a")
for ((y=0; y<16; y++)); do for ((x=0; x<16; x++)); do px $x $y 1 1 "${shades[RANDOM%6]}"; done; done
px 3 3 3 1 "$C_ORA";  px 10 3 3 1 "$C_ORA"            # sourcils
px 3 5 3 2 "$C_CYA";  px 10 5 3 2 "$C_CYA"            # yeux
px 4 6 1 1 "$C_BG";   px 11 6 1 1 "$C_BG"             # pupilles
px 3 5 1 1 "#ffffff"; px 10 5 1 1 "#ffffff"           # reflets
px 3 9 1 1 "#f2f2f2"; px 12 9 1 1 "#f2f2f2"           # sourire
px 4 10 8 2 "#f2f2f2"
px 6 10 1 2 "$C_BG";  px 9 10 1 2 "$C_BG"             # dents
cat <<EOF
<rect x="0" y="0" width="400" height="400" fill="none" stroke="$C_VIO" stroke-width="8" filter="url(#glow)"/>
</g>
<g transform="translate(140,400)" filter="url(#glow)">
  <polygon points="60,0 120,35 120,105 60,140 0,105 0,35" fill="none" stroke="url(#logo)" stroke-width="10"/>
  <text x="60" y="95" text-anchor="middle" font-family="DejaVu Sans Mono, monospace" font-size="70" font-weight="bold" fill="$C_ORA">F</text>
  <text x="170" y="100" font-family="DejaVu Sans, Arial, sans-serif" font-size="110" font-weight="900" fill="#ffffff">FUZE<tspan fill="$C_ORA">OS</tspan></text>
</g>
<text x="310" y="540" font-family="DejaVu Sans, Arial, sans-serif" font-size="34" fill="$C_CYA" letter-spacing="10">FUZECORP EDITION</text>
<rect x="310" y="562" width="520" height="6" fill="$C_VIO"/>
<text x="310" y="620" font-family="DejaVu Sans, Arial, sans-serif" font-size="22" fill="#ffffff" opacity="0.6">J'ai des idées débiles, et je les documente ici !</text>
<g>
  <rect x="310" y="980" width="40" height="40" fill="$C_BG" stroke="#ffffff" stroke-opacity="0.3"/>
  <rect x="360" y="980" width="40" height="40" fill="$C_VIO"/>
  <rect x="410" y="980" width="40" height="40" fill="$C_ORA"/>
  <rect x="460" y="980" width="40" height="40" fill="$C_CYA"/>
</g>
</svg>
EOF
} > "$W"
command -v rsvg-convert >/dev/null && rsvg-convert -w 1920 -h 1080 "$W" -o "$BG/fuzeos-wallpaper.png" || true

# Fond par défaut : XFCE (tous noms de moniteurs courants) + GNOME
XF="$R/etc/xdg/xfce4/xfconf/xfce-perchannel-xml"
mkdir -p "$XF"
{
  echo '<?xml version="1.0" encoding="UTF-8"?>'
  echo '<channel name="xfce4-desktop" version="1.0">'
  echo '  <property name="backdrop" type="empty">'
  echo '    <property name="screen0" type="empty">'
  for m in monitorVirtual1 monitorVirtual-1 monitor0 monitor1 monitorLVDS1 monitoreDP1 monitoreDP-1 monitorHDMI-1 monitorVGA-1 monitorDP-1 monitorVirtual-0; do
    echo "      <property name=\"$m\" type=\"empty\"><property name=\"workspace0\" type=\"empty\">"
    echo '        <property name="color-style" type="int" value="0"/>'
    echo '        <property name="image-style" type="int" value="5"/>'
    echo "        <property name=\"last-image\" type=\"string\" value=\"/usr/share/backgrounds/fuzeos/fuzeos-wallpaper.svg\"/>"
    echo '      </property></property>'
  done
  echo '    </property>'
  echo '  </property>'
  echo '</channel>'
} > "$XF/xfce4-desktop.xml"
w "$XF/xsettings.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xsettings" version="1.0">
  <property name="Net" type="empty">
    <property name="ThemeName" type="string" value="Greybird-dark"/>
  </property>
</channel>
EOF
if [[ -f "$R/usr/share/glib-2.0/schemas/org.gnome.desktop.background.gschema.xml" ]]; then
  w "$R/usr/share/glib-2.0/schemas/90_fuzeos.gschema.override" <<'EOF'
[org.gnome.desktop.background]
picture-uri='file:///usr/share/backgrounds/fuzeos/fuzeos-wallpaper.svg'
picture-uri-dark='file:///usr/share/backgrounds/fuzeos/fuzeos-wallpaper.svg'
primary-color='#0D0D12'
[org.gnome.desktop.interface]
color-scheme='prefer-dark'
EOF
  (( SYS )) && { glib-compile-schemas /usr/share/glib-2.0/schemas/ || true; }
fi

# Thème : terminal XFCE + accents GTK3
w "$SKEL/.config/xfce4/terminal/terminalrc" <<'EOF'
[Configuration]
FontName=Monospace 11
MiscDefaultGeometry=110x32
ColorForeground=#E6E6F0
ColorBackground=#0D0D12
ColorCursor=#00E5FF
ColorPalette=#0D0D12;#FF4500;#7B2CBF;#FFB000;#00E5FF;#B565F0;#00BFD6;#E6E6F0;#2A2A38;#FF6B35;#9B4DDE;#FFD34D;#66F0FF;#D19CF7;#66E5F0;#FFFFFF
EOF
w "$SKEL/.config/gtk-3.0/gtk.css" <<'EOF'
@define-color accent_color #7B2CBF;
@define-color theme_selected_bg_color #7B2CBF;
selection, *:selected { background-color: #7B2CBF; color: #ffffff; }
EOF

# ---------------------------------------------------------------------
# 3. ICÔNES + MENU « FuzeCorp » + APPLICATIONS DES CHAÎNES
# ---------------------------------------------------------------------
log "Icônes, menu FuzeCorp, raccourcis..."
mkicon() { # nom couleur1 couleur2 texte taille
  w "$ICONS/fuzeos-$1.svg" <<EOF
<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">
<defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="$2"/><stop offset="1" stop-color="$3"/></linearGradient></defs>
<rect x="6" y="6" width="116" height="116" rx="18" fill="$C_BG" stroke="url(#g)" stroke-width="6"/>
<rect x="18" y="18" width="92" height="92" rx="10" fill="none" stroke="url(#g)" stroke-opacity="0.25" stroke-width="2" stroke-dasharray="8 8"/>
<text x="64" y="$((64 + $5 / 3))" text-anchor="middle" font-family="DejaVu Sans, Arial, sans-serif" font-size="$5" font-weight="bold" fill="url(#g)">$4</text>
</svg>
EOF
}
mkicon fuze3    "$C_VIO" "$C_CYA" "F3"  60
mkicon fiouze   "$C_CYA" "$C_VIO" "FP"  60
mkicon fuzay    "$C_ORA" "$C_VIO" "F2"  60
mkicon capquiz  "$C_ORA" "$C_CYA" "CQ"  58
mkicon reddit   "$C_ORA" "$C_ORA" "r/"  64
mkicon recube   "$C_CYA" "$C_ORA" "RC"  58
mkicon usb      "$C_ORA" "$C_VIO" "USB" 40
mkicon didier   "$C_VIO" "$C_ORA" "D"   72
mkicon geiger   "$C_ORA" "$C_CYA" "☢"   72
mkicon fuzecorp "$C_VIO" "$C_CYA" "FZ"  60

mkapp() { # id nom commentaire exec icone terminal(true|false) bureau(1|0)
  local f="$APPS/fuzeos-$1.desktop"
  w "$f" <<EOF
[Desktop Entry]
Type=Application
Version=1.0
Name=$2
Comment=$3
Exec=$4
Icon=fuzeos-$5
Terminal=$6
Categories=X-FuzeCorp;
StartupNotify=true
EOF
  [[ "$7" == 1 ]] && install -Dm755 "$f" "$SKEL/Desktop/fuzeos-$1.desktop"
  return 0
}
mkapp fuze3   "Fuze III (Chaîne Principale)"   "La chaîne principale de Fuze III"            "xdg-open https://www.youtube.com/@FuzeIII"        fuze3   false 1
mkapp fiouze  "Fiouze (Gaming)"                "La chaîne gaming"                            "xdg-open https://www.youtube.com/@FuzePlays"      fiouze  false 1
mkapp fuzay   "Fuzay² (Actu & Business)"       "Actu & Business"                             "xdg-open https://www.youtube.com/@FuzayAuCarre"   fuzay   false 1
mkapp capquiz "Capitaine Quiz (Chaîne Secrète)" "Chut. Personne ne t'a vu ici."              "xdg-open https://www.youtube.com/@CapitaineQuiz"  capquiz false 1
mkapp reddit  "Reddit r/FuzeLeVrai"            "Le subreddit de la communauté"               "xdg-open https://www.reddit.com/r/FuzeLeVrai/"    reddit  false 1
mkapp recube  "Recube Launcher (ex-Paladium / NationsGlory)" "Lance (ou installe) le launcher Recube" "/usr/local/bin/recube-launch" recube false 1
mkapp didier  "Didier (terminal)"              "Didier en grand + un fait FuzeCorp"          "bash -c 'didier; read -rp \"Entrée pour quitter...\"'" didier true 0
mkapp geiger  "Compteur Geiger"                "CPU + RAM en µSv/h"                          "geiger -l"                                       geiger  true 0

w "$R/usr/share/desktop-directories/fuzecorp.directory" <<'EOF'
[Desktop Entry]
Type=Directory
Name=FuzeCorp
Comment=Tout l'univers de Fuze III
Icon=fuzeos-fuzecorp
EOF
w "$R/etc/xdg/menus/applications-merged/fuzecorp.menu" <<'EOF'
<!DOCTYPE Menu PUBLIC "-//freedesktop//DTD Menu 1.0//EN" "http://www.freedesktop.org/standards/menu-spec/menu-1.0.dtd">
<Menu>
  <Name>Applications</Name>
  <Menu>
    <Name>FuzeCorp</Name>
    <Directory>fuzecorp.directory</Directory>
    <Include><Category>X-FuzeCorp</Category></Include>
  </Menu>
</Menu>
EOF

# ---------------------------------------------------------------------
# 4. LAUNCHER RECUBE
# ---------------------------------------------------------------------
log "Scripts Recube..."
wx "$BIN/install-recube.sh" <<'EOF'
#!/usr/bin/env bash
# Installe le launcher Recube (Linux x86_64) depuis la page officielle.
# Si la page est dynamique (JS) et qu'aucun lien n'est trouvé :
#   RECUBE_URL="https://.../recube.deb" install-recube.sh
set -euo pipefail
[[ $EUID -eq 0 ]] || exec sudo -E "$0" "$@"
[[ "$(uname -m)" == x86_64 ]] || { echo "Recube : x86_64 uniquement."; exit 1; }
PAGE="${RECUBE_PAGE:-https://recube.gg/telecharger}"
URL="${RECUBE_URL:-}"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

if [[ -z "$URL" ]]; then
  echo "→ Recherche du lien Linux sur $PAGE"
  html=$(curl -fsSL -A "Mozilla/5.0" "$PAGE")
  base=$(sed -E 's#(https?://[^/]+).*#\1#' <<<"$PAGE")
  links=$(grep -oE "(https?:)?(//|/)[^\"' <>)]+\.(deb|AppImage)" <<<"$html" | sort -u || true)
  URL=$(grep -iE '\.deb$' <<<"$links" | head -n1 || true)
  [[ -n "$URL" ]] || URL=$(grep -iE '\.AppImage$' <<<"$links" | head -n1 || true)
  case "$URL" in
    "")   echo "✗ Aucun .deb/.AppImage trouvé. Récupère le lien sur $PAGE puis : RECUBE_URL=<lien> install-recube.sh"; exit 1 ;;
    //*)  URL="https:$URL" ;;
    /*)   URL="$base$URL" ;;
  esac
fi

echo "→ Téléchargement : $URL"
if [[ "$URL" == *.deb ]]; then
  curl -fL -o "$tmp/recube.deb" "$URL"
  apt-get install -y "$tmp/recube.deb"
else
  install -d /opt/recube
  curl -fL -o /opt/recube/Recube.AppImage "$URL"
  chmod 755 /opt/recube/Recube.AppImage
fi
echo "✓ Recube installé. Lance « Recube Launcher » depuis le menu FuzeCorp."
EOF
wx "$BIN/recube-launch" <<'EOF'
#!/usr/bin/env bash
APP=/opt/recube/Recube.AppImage
[[ -x "$APP" ]] && exec "$APP" --no-sandbox "$@"
for c in recube Recube recube-launcher; do command -v "$c" >/dev/null && exec "$c" "$@"; done
if zenity --question --title="Recube" --text="Recube n'est pas encore installé.\nL'installer maintenant ?"; then
  x-terminal-emulator -e bash -c 'sudo install-recube.sh; read -rp "Entrée pour fermer..."'
fi
EOF

# ---------------------------------------------------------------------
# 5. EASTER EGGS TERMINAL
# ---------------------------------------------------------------------
log "Easter eggs..."
w "$SHARE/banner.txt" <<'EOF'
███████╗██╗   ██╗███████╗███████╗     ██████╗ ███████╗
██╔════╝██║   ██║╚══███╔╝██╔════╝    ██╔═══██╗██╔════╝
█████╗  ██║   ██║  ███╔╝ █████╗      ██║   ██║███████╗
██╔══╝  ██║   ██║ ███╔╝  ██╔══╝      ██║   ██║╚════██║
██║     ╚██████╔╝███████╗███████╗    ╚██████╔╝███████║
╚═╝      ╚═════╝ ╚══════╝╚══════╝     ╚═════╝ ╚══════╝
EOF
w "$SHARE/didier-big.txt" <<'EOF'
    ................
    .##############.
    .##^^^####^^^##.
    .##@@@####@@@##.
    .##@#@####@#@##.
    .##############.
    .##############.
    .##~~~~~~~~~~##.
    .###~~~~~~~~###.
    .##############.
    .##############.
    ................
EOF
w "$SHARE/didier-mini.txt" <<'EOF'
  ..........
  .########.
  .#^^##^^#.
  .#@@##@@#.
  .########.
  .#~~~~~~#.
  .########.
  ..........
EOF
w "$SHARE/quotes.txt" <<'EOF'
J'ai des idées débiles, et je les documente ici !
Encore une peluche Didier vendue...
Didier, valide-moi ça.
Ça ne coûte rien d'essayer. Enfin si, ça coûte du Paladium.
Je ne suis pas riche, j'ai juste énormément d'obsidienne.
Aujourd'hui, on va faire quelque chose d'inutile. Et on va le faire à fond.
Non mais là, c'est de la folie. Enfin, c'est surtout de la FuzeCorp.
EOF
w "$SHARE/facts.txt" <<'EOF'
Didier ne dort jamais : c'est un bloc d'obsidienne, il n'a pas de paupières.
La FuzeCorp compte officiellement 1 employé, 1 bloc d'obsidienne et 0 comptable.
Le département R&D de la FuzeCorp a pour devise : « On verra bien ce qui explose. »
Une peluche Didier met en moyenne 3 secondes à être vendue, et 3 semaines à être emballée.
Selon des sources internes (Didier), la FuzeCorp est solvable. Didier ne sait pas ce que ça veut dire.
Le bloc d'obsidienne est le seul actionnaire à n'avoir jamais demandé de dividendes.
Capitaine Quiz n'existe pas. Réponse C.
Rapport secret : la machine à café de la FuzeCorp tourne au Paladium.
EOF
w "$SHARE/lib.sh" <<'EOF'
# lib.sh — rendu couleur de Didier (art ASCII -> blocs truecolor)
fz_render() {
  local e=$'\e' z=$'\e[0m' b c o m ed
  b="${e}[38;2;60;30;110m"; ed="${e}[38;2;123;44;191m"; c="${e}[38;2;0;229;255m"
  o="${e}[38;2;255;69;0m";  m="${e}[38;2;240;240;240m"
  sed -e "s/#/${b}██${z}/g" -e "s/@/${c}██${z}/g" -e "s/\^/${o}██${z}/g" \
      -e "s/~/${m}██${z}/g" -e "s/\./${ed}██${z}/g" "$1"
}
EOF
wx "$BIN/fuzeos-welcome" <<'EOF'
#!/usr/bin/env bash
. /usr/share/fuzeos/lib.sh
cols=("123;44;191" "123;44;191" "160;70;230" "0;229;255" "0;229;255" "255;69;0")
i=0; echo
while IFS= read -r l; do printf '  \e[1;38;2;%sm%s\e[0m\n' "${cols[$((i % 6))]}" "$l"; i=$((i+1)); done < /usr/share/fuzeos/banner.txt
echo; fz_render /usr/share/fuzeos/didier-mini.txt; echo
printf '  \e[1;38;2;0;229;255m« %s »\e[0m\n  \e[38;2;123;44;191m— Fuze (citation parodique FuzeOS)\e[0m\n\n' "$(shuf -n1 /usr/share/fuzeos/quotes.txt)"
if   command -v fastfetch >/dev/null; then fastfetch -l small 2>/dev/null || fastfetch 2>/dev/null
elif command -v neofetch  >/dev/null; then neofetch --off 2>/dev/null
else uname -srm; uptime -p; fi
echo
EOF
wx "$BIN/didier" <<'EOF'
#!/usr/bin/env bash
. /usr/share/fuzeos/lib.sh
echo; fz_render /usr/share/fuzeos/didier-big.txt; echo
printf '  \e[1;38;2;255;69;0m⛏ FAIT FUZECORP :\e[0m %s\n\n' "$(shuf -n1 /usr/share/fuzeos/facts.txt)"
EOF
wx "$BIN/geiger" <<'EOF'
#!/usr/bin/env bash
# geiger [-l]  — compteur Geiger FuzeCorp (température CPU + charge RAM)
cpu_temp() {
  local z v
  for z in /sys/class/thermal/thermal_zone*/temp; do
    [[ -r $z ]] || continue; v=$(<"$z"); [[ $v =~ ^[0-9]+$ ]] && { echo $((v/1000)); return; }
  done
  command -v sensors >/dev/null && sensors 2>/dev/null | grep -m1 -oE '[0-9]+(\.[0-9]+)?°C' | grep -oE '^[0-9]+'
  return 0
}
render() {
  local t sim="" rt ru pct u lvl col n i bar=""
  t=$(cpu_temp); [[ -z "$t" ]] && { t=$((38 + RANDOM % 12)); sim=" (pas de capteur : valeur simulée)"; }
  read -r rt ru < <(free -m | awk '/^Mem:/{print $2, $3}')
  pct=$((ru * 100 / rt))
  u=$((8 + (t > 30 ? (t - 30) * 35 : 0) + pct * 12))
  if   (( u < 200 )); then lvl="Niveau banane 🍌 — tout va bien";        col="0;229;255"
  elif (( u < 500 )); then lvl="Uranium de cuisine ☢ — on surveille";    col="255;200;0"
  elif (( u < 900 )); then lvl="Odeur de Paladium en fusion 🔥";          col="255;69;0"
  else                     lvl="ÉVACUEZ LA FUZECORP !!! ☢☢☢";             col="255;0;60"; fi
  n=$((u * 30 / 1200)); (( n > 30 )) && n=30
  for ((i=0; i<30; i++)); do (( i < n )) && bar+="█" || bar+="░"; done
  printf '\n  \e[1;38;2;255;69;0m☢  COMPTEUR GEIGER FUZECORP  ☢\e[0m\n\n'
  printf '  CPU : %s°C%s\n  RAM : %s%% (%s/%s Mo)\n\n' "$t" "$sim" "$pct" "$ru" "$rt"
  printf '  \e[1;38;2;%sm[%s] %d.%02d µSv/h\e[0m\n  \e[38;2;%sm%s\e[0m\n\n  ' "$col" "$bar" $((u/100)) $((u%100)) "$col" "$lvl"
  for ((i=0; i < u/80 + 1 && i < 15; i++)); do printf 'tic '; done; printf '\n\n'
}
if [[ "${1:-}" == "-l" ]]; then while true; do clear; render; echo "  (Ctrl+C pour quitter)"; sleep 1; done
else render; fi
EOF

# Piège : fausse clé USB
wx "$BIN/fuzeos-usb-trap" <<'EOF'
#!/usr/bin/env bash
zenity --warning --width=480 --title="ALERTE FUZECORP" \
  --text="<b>🚨 ALERTE FUZECORP 🚨</b>\n\nTu as branché une clé USB inconnue !\nHeureusement que c'est FuzeOS...\n\n<i>(100 clés déposées, 0 virus ici.)</i>" || exit 0
( for p in $(seq 0 5 100); do echo "$p"; echo "# Analyse du « virus »... $p %"; sleep 0.15; done
  echo "# Résultat : 0 virus, 1 peluche Didier détectée." ) \
  | zenity --progress --title="FuzeCorp Antivirus™" --width=420 --auto-close
zenity --info --width=420 --title="FuzeCorp" \
  --text="✅ Aucun virus détecté.\nDidier veille sur toi.\n\nMoralité : ne branche JAMAIS une clé trouvée par terre."
EOF
w "$SKEL/Desktop/Cle_USB_Trouvee_Par_Terre.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Version=1.0
Name=Clé USB trouvée par terre
Comment=Ne clique pas. Sérieusement.
Exec=/usr/local/bin/fuzeos-usb-trap
Icon=fuzeos-usb
Terminal=false
EOF
chmod 755 "$SKEL/Desktop/"*.desktop

# Dossier confidentiel (parodie, 100 % fictif)
CF="$SKEL/.FuzeCorp_Confidentiel"
w "$CF/bilan_financier_paladium_recube.txt" <<'EOF'
=== BILAN FINANCIER — PALADIUM / RECUBE (DOCUMENT 100 % FICTIF) ===
Recettes   : 1 000 000 000 de Paladium (monnaie fictive, non convertible)
Dépenses   : 3 pioches, 1 serveur, 47 cafés
Bénéfice   : « Oui. » — Didier
Dettes     : 12 peluches Didier dues à la communauté
Remarque   : le bloc d'obsidienne a refusé de signer le bilan.
EOF
w "$CF/plans_secrets_de_didier.txt" <<'EOF'
=== PLANS SECRETS DE DIDIER — TOP SECRET (Didier lit ça sur ton épaule) ===
1. Rester immobile. Toujours.
2. Se faire vendre en peluche.
3. Attendre que Fuze dise « Didier, valide-moi ça ».
4. Valider.
5. ???
6. Obsidienne.
EOF
w "$CF/note_secrete_capitaine_quiz.txt" <<'EOF'
=== NOTE SECRÈTE : CAPITAINE QUIZ ===
Question : qui se cache derrière le Capitaine Quiz ?
  A) Personne   B) Quelqu'un   C) Didier   D) Tu ne le sauras jamais
Réponse officielle : C.
(Cette note s'autodétruira dans 5... 4... non, en fait elle restera là.)
EOF

# .bashrc
if ! grep -q 'FUZEOS' "$SKEL/.bashrc" 2>/dev/null; then
  mkdir -p "$SKEL"
  cat >> "$SKEL/.bashrc" <<'EOF'

# --- FUZEOS ---
PS1='\[\e[1;38;2;123;44;191m\]\u@\h\[\e[0m\] \[\e[38;2;0;229;255m\]\w\[\e[38;2;255;69;0m\] ⛏ \[\e[0m\]'
alias ll='ls -alF --color=auto'
alias fuze='xdg-open https://www.youtube.com/@FuzeIII >/dev/null 2>&1'
[[ $- == *i* ]] && command -v fuzeos-welcome >/dev/null && fuzeos-welcome
# --- /FUZEOS ---
EOF
fi

# ---------------------------------------------------------------------
# 6. UTILISATEUR, CACHES, RECUBE
# ---------------------------------------------------------------------
if (( SYS )); then
  gtk-update-icon-cache -f /usr/share/icons/hicolor 2>/dev/null || true
  update-desktop-database 2>/dev/null || true

  groups=""; for g in sudo adm cdrom plugdev audio video; do getent group "$g" >/dev/null && groups+="$g,"; done
  if ! id "$USER_FUZE" &>/dev/null; then
    log "Création de l'utilisateur $USER_FUZE (mot de passe : $PASS_FUZE)"
    useradd -m -s /bin/bash -c "Didier" -G "${groups%,}" "$USER_FUZE"
    echo "$USER_FUZE:$PASS_FUZE" | chpasswd
  else
    cp -rn "$SKEL/." "/home/$USER_FUZE/"; chown -R "$USER_FUZE:$USER_FUZE" "/home/$USER_FUZE"
  fi

  log "Installation de Recube..."
  /usr/local/bin/install-recube.sh || warn "Recube non installé (réseau/lien). Relance plus tard : install-recube.sh"
  apt-get clean
fi

log "Terminé. FuzeOS — FuzeCorp Edition est prête. Didier valide. ⛏"