# Brief : jeu de petites voitures (v1.2)

Statut : **prototype 0.19 (caméra derrière la voiture, canon et bazooka, esprit « Mad Max en jouet ») à tester** (voir `game/`).
✅ = décidé par toi · 💡 = proposition à valider

## En une phrase
Des courses nerveuses de voitures miniatures, vues d'en haut, dans des décors du quotidien devenus gigantesques, où bien drifter fait gagner.

## Décisions
- ✅ Jeu Android, installé par APK
- ✅ Moteur : Godot 4
- ✅ Petites voitures personnalisables, drift stylé, prise en main simple selon les modèles
- ✅ Inspiration principale : Mini Motor Racing
- ✅ Style visuel : **cartoon coloré** ([image de référence](concept/styles/2-cartoon.jpg))
- ✅ Téléphone de test : Pixel 9 Pro XL
- ✅ Un petit pilote casqué à visière noire, personnalisable lui aussi (visible dans le kart et le buggy ; 💡 vitres teintées pour les autres)
- 💡 Caméra plus haute, comme sur [l'essai low-poly](concept/styles/3-low-poly.jpg), et décor allégé pour rester lisible sur téléphone
- 💡 Voitures au dessin original, sans ressemblance avec de vrais modèles

## Inspiration : ce qu'on garde, ce qu'on change
| Mini Motor Racing | Notre jeu 💡 |
|---|---|
| Vue d'en haut / isométrique | Gardé, avec une caméra qui suit la voiture et se rapproche au départ et sur les sauts |
| Voitures améliorables | Gardé, plus une vraie personnalisation visuelle |
| Boost | Gardé, mais il se recharge en driftant |
| Carrière, circuits, météo variable | Gardé, en commençant petit |
| Plusieurs schémas de commandes | Gardé : volant ou boutons |
| Circuits miniatures | Différence : la voiture fait 5 cm dans une vraie cuisine, un vrai jardin |

On s'inspire du genre. Nom, voitures, circuits, images et sons seront originaux.

Point à soigner : des critiques reprochent au jeu une physique et des adversaires frustrants. Chez nous, être percuté ne doit pas ruiner une course.

## Conduite
- ✅ Téléphone à l'horizontale, accélération automatique
- ✅ Pouce gauche : un volant blanc translucide et discret ; il suffit de pousser le pouce à gauche ou à droite. Pouce droit : drift
- ✅ Caméra derrière la voiture
- ✅ Réglages choisis à l'essai : vitesse 20, direction 2,0, glisse 1,5, recul caméra 1,2
- 💡 Drift en 3 paliers de charge, visibles à la couleur de la fumée ; le turbo part quand on lâche
- 💡 Remise en piste automatique

| Voiture | Vitesse | Adhérence | Drift | Pour qui |
|---|---|---|---|---|
| Citadine | ●●○ | ●●● | ●○○ | Débuter |
| Buggy | ●●○ | ●●○ | ●●○ | Sauts et terre |
| Muscle car | ●●● | ●○○ | ●●● | Grosse glisse |
| Kart | ●●● | ●●○ | ●●○ | Experts |

Premières fiches (à valider) : [citadine](concept/voitures/1-citadine.jpg), [buggy](concept/voitures/2-buggy.jpg), [muscle car](concept/voitures/3-muscle-car.jpg), [kart](concept/voitures/4-kart.jpg).
Citadine et muscle car redessinées pour s'éloigner des modèles réels.

## Course
- ✅ 3 adversaires, course en 3 tours avec classement
- 💡 Le joueur part dernier ; niveaux facile, normal, difficile ; léger effet d'élastique pour garder la course serrée
- 💡 Mini-carte ; contacts entre voitures peu punitifs
- 💡 Contre-la-montre conservé à part

## Multijoueur
- ✅ En local, téléphones sur le même Wi-Fi
- 💡 2 à 4 joueurs, sans internet ni compte ; un téléphone crée la partie, les autres la voient s'afficher
- 💡 Robots pour compléter la grille ; un robot reprend la voiture d'un joueur qui quitte

## Personnalisation
- ✅ Garage : choix de la voiture, peinture, jantes, aileron, toit ouvrant, casque du pilote (tout est disponible pour l'instant)
- ✅ Chaque voiture a sa conduite ; les autres joueurs voient la voiture personnalisée en Wi-Fi
- 💡 Reste à faire :
- Visuel : peinture, jantes, ailerons, stickers, fumée, traces de pneus
- Pilote : casque, visière, combinaison
- Performance : moteur, pneus, turbo
- Tout se gagne en jouant

## Graphismes définitifs
- ✅ Les voitures et les décors actuels sont provisoires : tout sera refait
- ✅ Méthode : Higgsfield (modèle Meshy 7, 38 crédits par voiture) crée la voiture 3D à partir d'une image ; notre outil sépare les roues et la galerie et prépare la peinture. Tripo et Hunyuan échouent (temps dépassé)
- ✅ Les quatre voitures, le premier circuit et la cuisine sont faits, à valider 
- ✅ (fait en 0.17) Pilote, chapeaux, bords de piste et objets des quatre circuits : planche d'images à 0,75 crédit, puis `sam_3_3d` à 1 crédit par objet en nommant l'objet voulu ; `game/tools/objets.py` allège et prépare le modèle
- ✅ (fait en 0.18) Jantes, ailerons, bord du toit ouvrant et nuage du podium. Un aileron doit être seul sur son image, sinon `sam_3_3d` échoue
- ✅ (fait en 0.19) **Combat partout** (courses, championnat, Wi-Fi) : caméra derrière la voiture, canon (6 obus) ou bazooka (2 roquettes) sur le toit, missile dans les boîtes surprises, visée aidée, blindage qui se répare, tonneau de 2 secondes puis retour protégé, +5 pièces par voiture détruite. Armes et vue de derrière se coupent dans les réglages ; le chrono reste sans armes. Dans une course avec armes, le record du tour ne compte pas
- ✅ (fait en 0.19) Look Mad Max en jouet : pare-buffle, tôles à pointes, jantes à pointes (modèles, icônes et bruitages Higgsfield)
- ✅ Version PC Linux pour le portable de l'enfant (ASUS X200CA), aussi pour essayer le Wi-Fi à deux avec le téléphone
- 💡 Le tracé des pistes reste construit dans le jeu, habillé de belles matières
- 💡 Commencer par une seule voiture, la valider sur le téléphone, puis faire le reste

## Décors 💡
1. **Cuisine** : farine glissante, flaques, planche à découper en pont, grille-pain qui propulse
2. **Chambre d'enfant** : rails, briques, tunnel sous le lit
3. **Jardin** : herbe haute, terre, arrosage qui sert de pluie
4. **Garage** : huile, outils, câbles

## Storyboard 💡
1. **[Ouverture](concept/storyboard/1-ouverture.jpg)** : une cuisine normale ; la caméra plonge vers le plan de travail, jusqu'à une minuscule voiture
2. **[Garage](concept/storyboard/2-garage.jpg)** : la voiture tourne sur un couvercle de bocal, on change peinture et jantes
3. **[Départ](concept/storyboard/3-depart.jpg)** : 4 voitures derrière une ligne de farine, le minuteur du four fait le compte à rebours
4. **[Drift](concept/storyboard/4-drift.jpg)** : virage autour d'une tasse géante, la fumée change de couleur
5. **[Turbo](concept/storyboard/5-turbo.jpg)** : la charge est lâchée, dépassement
6. **[Saut](concept/storyboard/6-saut.jpg)** : le grille-pain éjecte la voiture, ralenti bref
7. **[Arrivée](concept/storyboard/7-arrivee.jpg)** : podium sur des boîtes de conserve, pièces gagnées, retour au garage

Détails à ne pas reprendre dans le jeu : chiffres faux sur le minuteur (3), muscle car à contresens (5), fils bizarres dans le grille-pain (6). Le pilote garde toujours sa visière noire (la scène 6 montre un visage : à ignorer).

## Premier prototype 💡
1 voiture, 1 circuit de cuisine, commandes tactiles, drift et turbo, chrono. Ni adversaires, ni garage.
But : vérifier que conduire est amusant avant de produire le reste.

## À trancher
- Premier décor (proposé : cuisine)
- Projet perso ou publication Play Store
- Multijoueur : à écarter de la première version ?
- Nom du jeu

## Prochaines cartes (idées illustrées dans `game/modeles/accueil/carte-*.jpg`, à choisir)
- ✅ **Jardin** (fait en 0.12) : terre qui glisse plus, règle-tremplin, pot de fleurs en tunnel, bac à sable, flaque de boue, escargot qui traverse
- ✅ **Salle de bain** (faite en 0.13) : bord de baignoire, pont en tapis de bain, tunnel en rouleau de papier toilette, savon glissant, canard géant
- ✅ **Chambre la nuit** (faite en 0.13) : rampe de livres, tunnel de cubes, petit train qui coupe la route, veilleuse et guirlandes

## Idées pour rendre le jeu plus drôle (à choisir)
1. ✅ (fait en 0.12) Boîtes surprises : peau de banane, ketchup sur l'écran des autres, bouclier de mousse, popcorn turbo
2. Pièges vivants du décor : grille-pain qui éjecte ses tartines, œuf qui roule, escargot, canard
3. ✅ (fait en 0.14) Klaxons rigolos à choisir au garage, têtes et chapeaux pour le pilote
4. ✅ (fait en 0.14) Podium de fin avec danse du gagnant et confettis
6. ✅ (fait en 0.16) Championnat en quatre courses contre les robots, coupes de bronze, d'argent et d'or
5. ✅ (fait en 0.14) Pièces à ramasser pour débloquer peintures, klaxons et chapeaux
