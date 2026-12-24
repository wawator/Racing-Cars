#!/bin/bash
# Trois instances se trouvent, courent ensemble et doivent obtenir le même classement.
cd "$(dirname "$0")/.."; O=$(mktemp -d)
run() { timeout 175 godot --headless --path . -s tests/reseau.gd -- "$@" > "$O/$2.txt" 2>&1; }
run --hote --id=hote --joueurs=3 $1 & sleep 1
run --client --id=ami1 & run --client --id=ami2 $2 & wait
cat "$O"/*.txt | grep -E "hote|ami|ERROR|at:" | grep -v leaked | sort -u | tee "$O/tout"
! grep -q ECHEC "$O/tout" && [ "$(grep -h CLASSEMENT "$O"/*.txt | sed 's/.*CLASSEMENT//' | sort -u | wc -l)" = 1 ] && echo "RESULTAT : OK, même classement partout" || echo "RESULTAT : ECHEC"
