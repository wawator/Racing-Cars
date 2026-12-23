# Mini Drift, prototype 0.3

Contre-la-montre, une voiture, un circuit de cuisine. Godot 4.7.2, tout est dessiné et sonorisé par le code.

- `scripts/car.gd` : la conduite (constantes de drift et de turbo en haut du fichier)
- `scripts/track.gd` : le tracé (`CORNERS` : x, z, rayon)
- `scripts/main.gd` : course, caméra, menu de réglages
- `scripts/pads.gd` : commandes tactiles ; `scripts/sfx.gd` : sons ; `scripts/scenery.gd` : décor

## Fabriquer l'APK
`./build.sh` produit `build/mini-drift.apk`.

`android_key/essai.keystore` est une clé d'essai sans valeur (mot de passe public `android`), gardée ici pour que
les nouvelles versions s'installent par-dessus les anciennes. **Ne pas l'utiliser pour le Play Store.**

## Tests
```bash
godot --headless --path game --fixed-fps 120 -s tests/pilote.gd    # un robot boucle 3 tours
xvfb-run godot --path game -s tests/tactile.gd                     # doigts simulés
```
