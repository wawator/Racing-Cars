#!/bin/bash
# Lance Mini Drift avec le moteur d'image léger, adapté aux petits PC. Journal en cas de souci : journal.txt
DIR="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
exec "$DIR/mini-drift.x86_64" --rendering-method gl_compatibility "$@" > "$DIR/journal.txt" 2>&1
