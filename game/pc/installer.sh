#!/bin/bash
# Installe Mini Drift sur un PC Linux : une icône sur le bureau et dans le menu. Ne touche à rien d'autre.
set -e
SRC="$(cd "$(dirname "$0")" && pwd)"
DIR="$HOME/.mini-drift"
mkdir -p "$DIR" "$HOME/.local/share/applications"
for f in mini-drift.x86_64 jouer.sh icone.png; do cp "$SRC/$f" "$DIR/$f.new"; mv -f "$DIR/$f.new" "$DIR/$f"; done
chmod +x "$DIR/mini-drift.x86_64" "$DIR/jouer.sh"
APP="$HOME/.local/share/applications/mini-drift.desktop"
cat > "$APP" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Mini Drift
Comment=Course de petites voitures
Exec="$DIR/jouer.sh"
Icon=$DIR/icone.png
Categories=Game;
Terminal=false
DESKTOP
chmod +x "$APP"
BUREAU="$(xdg-user-dir DESKTOP 2>/dev/null || true)"
[ -d "$BUREAU" ] || BUREAU="$HOME/Bureau"
if [ -d "$BUREAU" ] && [ "$BUREAU" != "$HOME" ]; then
  cp "$APP" "$BUREAU/mini-drift.desktop"
  chmod +x "$BUREAU/mini-drift.desktop"
  # évite la question « lanceur non fiable » (Linux Mint XFCE, puis GNOME)
  gio set -t string "$BUREAU/mini-drift.desktop" metadata::xfce-exe-checksum "$(sha256sum "$BUREAU/mini-drift.desktop" | cut -d' ' -f1)" 2>/dev/null || true
  gio set "$BUREAU/mini-drift.desktop" metadata::trusted true 2>/dev/null || true
fi
echo "✓ Mini Drift est installé : icône « Mini Drift » sur le bureau et dans le menu, partie Jeux."
