# Vérifier, capturer, exporter

## Boucle de travail

1. Lire le doc du périmètre (table de `CLAUDE.md`), puis seulement les fonctions utiles.
2. Modifier. Nouveau PNG, `class_name` ou clé de traduction : `godot --headless --import` (2 passes au tout premier import, les erreurs du thème au 1er passage sont normales).
3. Pendant le travail, `./run_tests.sh <filtre>` ; suite complète une seule fois à la fin.
4. Mettre à jour le doc du périmètre si une règle ou une fonction clé a changé.

```bash
godot --headless --quit-after 300 res://src/Levels/Warehouse.tscn   # erreurs de script d'une scène
godot --path . -s tools/screenshots.gd -- <dossier>                 # vérifier un rendu (affichage nécessaire)
```

## Tests

- `tests/test_*.gd` : `extends TestCase`, méthodes `test_*`, `before_each` / `after_each` ; `await` possible.
- Le lanceur est une **scène** (pas `-s`) pour que les autoloads soient des identifiants.
- Scores dans `user://test_scores.cfg` (`GlobalGame.scores_path`). Progression dans `user://test_progress.cfg` (`GlobalProgress.progress_path`), vierge à chaque test. Ne pas appeler `set_difficulty` (écrit settings.cfg) : affecter `GlobalGame.difficulty`.
- `test_warehouse.gd` instancie la vraie scène, coupe `_process` et appelle les méthodes privées. Un carton posé à la main doit être à x = 440 pour être « arrivé ».
- Une erreur de script n'échoue pas forcément le test : lire aussi les `SCRIPT ERROR` de la sortie.

## Pièges

- NixOS : crash libjack → `env -u LD_LIBRARY_PATH`. Outils manquants → `nix develop --command ./script.sh`.
- `--check-only` et `-s` signalent à tort « Identifier not found » sur les autoloads. Dans un script `-s` : `root.get_node("GlobalGame")`, et ne pas nommer les classes qui en dépendent (`Box`).
- « Cannot infer the type » : pas de `:=` sur une expression non typée.
- Tableaux typés : `assign()`. Les lambdas capturent par valeur : passer par un dictionnaire.
- Les fuites ObjectDB au `--quit-after` sont préexistantes.
- Classes de dessin (ombres, bulle, panneau) : fichier séparé, `@tool` pour être vues dans l'éditeur.

## Sprites

```bash
python3 tools/warehouseSprites.py [dossier_apercus]
python3 tools/icons/generate_icons.py
```
```bash
tools/blender/run.sh                                     # mobilier 3D (Blender flatpak), puis import
godot --path . -s tools/city_shots.gd -- <dossier>       # captures de la ville 3D
```
Ville : voir STAGE3.md avant de lancer `citySprites.py`. Nouveau sprite : l'ajouter au générateur ou le copier d'un autre jeu dupot, dans le dossier du script qui l'utilise.

## Captures et GIF

```bash
./generate_media.sh [screenshots|gif]   # une seule partie jouée ; sans argument, les deux
godot --headless --path . --fixed-fps 30 -s tools/capture/capture.gd -- <dossier>   # tester le pilote sans affichage
```
Le pilote `capture.gd` joue une partie à graine fixe. Il lâche les touches à la distance de freinage, sinon il se coince contre une étagère. Vies maintenues ≥ 2, feux grillés remis à zéro en ville, scores.cfg sauvegardé puis restauré, progression à part (`capture_progress.cfg`) avec `tutorial_done` forcé (sinon JOUER saute l'écran TOUCHES et le storyboard casse). `CAPTURE_DEBUG=1` affiche son état.

En ville, le pilote roule dans la voie de droite, double les voitures par la gauche et va jusqu'à la dernière livraison (il affiche `ville : n/total colis`), lance du volant quand un client est à portée, ramène un véhicule vide au parking avant le suivant, puis valide le bilan réussi pour montrer le choix de carte (`upgrade`). Au premier retour à vide d'un véhicule (ni scooter ni dernier de la tournée), il met en scène un accident (`_stage_crash`) : vie abaissée par le pilote, voiture de la circulation amenée en face, vrais chocs jusqu'à la destruction (repères `damage` et `wrecked`, exigés). Au step 1 il force une rupture de stock (`restock`), puis coupe le stage (`_step1_done`) dès que les repères sont pris et que `DEMO_BOXES` (5) cartons sont au quai ; au quai la voiture est garée en premier pour voir un départ. La partie sans affichage ne se déroule pas comme l'enregistrement (autant de cartons au step 1 non garanti) : vérifier les repères sur `marks.txt` d'un vrai lancement. Le chrono de la ville est maintenu ≥ 20 s (clients tirés loin du dépôt), avec `CITY_MAX_TIME` comme garde-fou ; une voiture qui n'avance plus recule de plus en plus longtemps. La fenêtre ne prend pas le focus et `_press` réappuie une touche que Godot a relâchée (perte de focus).

Deux parties ne se déroulent pas à l'identique malgré la graine : `capture.gd` n'écrit `complete.txt` que si tous les `REQUIRED_MARKS` (les 3 stages et une tournée réussie) sont atteints. Sinon `generate_media.sh` rejoue, 3 fois au plus, puis garde les images précédentes. La liste des captures (`SHOTS`) et des extraits (`SEGMENTS`) est dans `capture.gd` : seules ces images sont écrites.

## Exports

```bash
./export_html5.sh && ./generate_itchio.sh   # web + visuels itch.io
./export_snap.sh [--install]                # snap (snapcraft, ou son image podman s'il est absent)
./upload_snap.sh [canal]                     # publie le dernier snap (stable par défaut ; --login : refaire la connexion)
./export_flathub.sh                         # bundle Flathub (captures commitées et poussées)
./update_version.sh [X.Y.Z "changement"…]  # nouvelle version
```
Version : la première `<release>` de `export/Linux/flatpak/org.dupot.packandship.appdata.xml` fait foi ; ne pas modifier `config/version` à la main.

Page : https://dupot-org.itch.io/pack-ship ; description : `export/itchio/description.html`.
