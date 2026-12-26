# Mini Drift, prototype 0.16

Course en 3 tours contre 3 adversaires ou contre-la-montre, sur quatre cartes (la cuisine, le jardin, la salle de bain, la chambre la nuit), avec des boîtes surprises. Godot 4.7.2, tout est dessiné et sonorisé par le code.

- `scripts/car.gd` : la conduite (constantes de drift et de turbo en haut du fichier)
- `scripts/track.gd` : les cartes (`MAPS` : tracé, matières, tremplins, boîtes, escargot, petit train)
- `scripts/main.gd` : course, caméra, menu de réglages
- `scripts/models.gd` : les 6 voitures et le pilote ; `scripts/ai.gd` : les adversaires
- `modeles/` : voitures 3D reçues de Higgsfield (Meshy 7)
- `modeles/accueil/` : affiche, logo, boutons, icônes et idées de cartes Higgsfield ; `tools/accueil.py` les prépare pour `assets/accueil/` (police Lilita One, licence OFL)
- `scripts/home.gd` (démarrage et accueil), `scripts/deco.gd` (habillage des boutons)
- `scripts/surprises.gd` : boîtes et objets (banane, ketchup, mousse, popcorn) ; `scripts/garden.gd`, `scripts/bathroom.gd`, `scripts/bedroom.gd` : décors du jardin, de la salle de bain et de la chambre
- `modeles/jardin/` : images Higgsfield du jardin et des surprises ; `tools/jardin.py` les prépare
- `modeles/cartes/`, `modeles/accueil/volant.jpg` : images Higgsfield des deux dernières cartes et du volant ; `tools/cartes.py` les prépare
- `modeles/decor/` : images Higgsfield du décor ; `tools/textures.py` les prépare pour `assets/decor/`
- `build-pc.sh`, `pc/` : version Linux 64 bits (`build/mini-drift-pc.zip`), image allégée automatiquement (`scripts/ordi.gd`)
- `tools/decouper.py` : prépare une voiture de `modeles/` pour le jeu (roues, galerie, zones à repeindre)
- `scripts/garage_ui.gd` : le garage (choix et personnalisation)
- `scripts/net.gd` : parties à plusieurs sur le même Wi-Fi (sans internet ni serveur)
- `scripts/sfx.gd` : bruitages et musique ; `tools/sons.py` prépare `modeles/sons/` vers `assets/sons/`
- `scripts/cup.gd` : règles et sauvegarde du championnat ; `scripts/cup_ui.gd` : son tableau ; essai dans `tests/championnat.gd`
- `scripts/coins.gd` : pièces sur la piste ; `scripts/shop.gd` : prix et bonus ; `scripts/podium.gd` : fête d'arrivée ; `tools/podium.py` prépare `modeles/podium/`
- `scripts/pads.gd` : commandes tactiles ; `scripts/sfx.gd` : sons ; `scripts/scenery.gd` : décor

## Fabriquer l'APK
`./build.sh` produit `build/mini-drift.apk`.

`android_key/essai.keystore` est une clé d'essai sans valeur (mot de passe public `android`), gardée ici pour que
les nouvelles versions s'installent par-dessus les anciennes. **Ne pas l'utiliser pour le Play Store.**

## Tests
```bash
godot --headless --path game --fixed-fps 120 -s tests/pilote.gd -- --niveau=1   # un robot fait la course (0, 1, 2 ou --solo ; --carte=jardin ; --sans : sans surprises)
tests/reseau.sh   # trois instances font une course en réseau
xvfb-run godot --path game -s tests/tactile.gd                     # doigts simulés
```
