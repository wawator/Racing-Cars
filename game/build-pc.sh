#!/bin/bash
# Fabrique build/mini-drift-pc.zip (Linux 64 bits). Prérequis : godot 4.7.2 + modèle d'export linux_release.x86_64.
set -e
cd "$(dirname "$0")"
rm -rf build/mini-drift-pc build/mini-drift-pc.zip
mkdir -p build/mini-drift-pc
godot --headless --path . --export-release Linux build/mini-drift-pc/mini-drift.x86_64
cp pc/installer.sh pc/jouer.sh pc/LISEZ-MOI.txt build/mini-drift-pc/
cp "$(sed -n 's#^config/icon="res://\(.*\)"#\1#p' project.godot)" build/mini-drift-pc/icone.png
chmod +x build/mini-drift-pc/*.sh
(cd build && zip -qr mini-drift-pc.zip mini-drift-pc)
