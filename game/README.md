# Mini Drift, prototype 0.7

Course en 3 tours contre 3 adversaires ou contre-la-montre, sur un circuit de cuisine. Godot 4.7.2, tout est dessiné et sonorisé par le code.

- `scripts/car.gd` : la conduite (constantes de drift et de turbo en haut du fichier)
- `scripts/track.gd` : le tracé (`CORNERS` : x, z, rayon)
- `scripts/main.gd` : course, caméra, menu de réglages
- `scripts/models.gd` : les 4 voitures et le pilote ; `scripts/ai.gd` : les adversaires
- `tools/sculpter.py` : fabrique une carrosserie à partir des vues de face, de dos et de côté (`tools/vues/`)
- `scripts/garage_ui.gd` : le garage (choix et personnalisation)
- `scripts/net.gd` : parties à plusieurs sur le même Wi-Fi (sans internet ni serveur)
- `scripts/pads.gd` : commandes tactiles ; `scripts/sfx.gd` : sons ; `scripts/scenery.gd` : décor

## Fabriquer l'APK
`./build.sh` produit `build/mini-drift.apk`.

`android_key/essai.keystore` est une clé d'essai sans valeur (mot de passe public `android`), gardée ici pour que
les nouvelles versions s'installent par-dessus les anciennes. **Ne pas l'utiliser pour le Play Store.**

## Tests
```bash
godot --headless --path game --fixed-fps 120 -s tests/pilote.gd -- --niveau=1   # un robot fait la course (0, 1, 2 ou --solo)
tests/reseau.sh   # trois instances font une course en réseau
xvfb-run godot --path game -s tests/tactile.gd                     # doigts simulés
```
