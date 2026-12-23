#!/bin/bash
# Fabrique build/mini-drift.apk. Prérequis : godot 4.7.2 + modèles d'export, JDK, paquet apksigner.
# Même clé d'essai à chaque fois : une nouvelle version s'installe par-dessus l'ancienne.
set -e
cd "$(dirname "$0")"
mkdir -p build
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$PWD/android_key/essai.keystore"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=androiddebugkey
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=android
godot --headless --path . --export-release Android build/mini-drift.apk
apksigner verify --print-certs build/mini-drift.apk
