# Pack & Ship

Jeu Godot 4.7 (GDScript, GL Compatibility), pixel art 480×270 vu de dessus, fenêtre 1440×810. Titre affiché : **PACK & SHIP**, qui devient **PACK, SHIP & DELIVERY** au menu. Remake de **Logistique en Folie** (Android / Java). Héros : **Gordon**, loup gris. Style visuel et UI de **dupotSaveTheSheep**.

Un cycle = 3 stages, puis retour au stage 1 au niveau suivant :
**1 Entrepôt** (`Warehouse`, remplir les cartons) → choix de flotte → **2 Quai** (`LoadingDock`, charger les véhicules) → **3 Ville** (`City`, livrer).

## Quoi lire selon le travail

Ne lire que le doc du périmètre touché ; les autres ne servent à rien pour la tâche.

| Je travaille sur… | Lire | Script principal | Tests (`./run_tests.sh <filtre>`) |
|---|---|---|---|
| Stage 1 : commandes, étagères, lancer, bonus, évènements | [docs/STAGE1.md](docs/STAGE1.md) | `src/Levels/Warehouse.gd` | `warehouse`, `box`, `shelf`, `shelf_layouts`, `gordon`, `floor_item`, `sheep`, `trex` |
| Stage 2 : file de colis, chariot, véhicules, flotte | [docs/STAGE2.md](docs/STAGE2.md) | `src/Levels/LoadingDock.gd` | `loadingdock`, `vehicle`, `forklift`, `fleet`, `destination_picker` |
| Stage 3 : conduite, ville, feux, circulation, livraison | [docs/STAGE3.md](docs/STAGE3.md) | `src/Levels/City.gd` | `city` (couvre `city_blocks`, `city_gps`, `city_scooter`, `city_variant`, `city_view3d`) |
| Règles communes : CA, niveau, difficulté, passage entre stages, sauvegardes, langues | [docs/COMMUN.md](docs/COMMUN.md) | `src/Autoload/GlobalGame.gd` | `global_game`, `global_progress`, `global_audio`, `shop`, `contracts` |
| Menus, HUD, thème, touches, tactile, mini-carte, bilan | [docs/UI.md](docs/UI.md) | `src/UI/Ui.gd`, `src/Autoload/GlobalInput.gd` | `menu`, `game_over`, `global_input`, `touch_controls` |
| Trouver un fichier, un sprite, un outil, une source d'origine | [docs/FICHIERS.md](docs/FICHIERS.md) | | |
| Tests, captures, exports, pièges Godot / NixOS | [docs/WORKFLOW.md](docs/WORKFLOW.md) | | |
| Reprendre ou démarrer une feature / un bug | [docs/suivi/README.md](docs/suivi/README.md) | | |

Les gros scripts (Warehouse, City et LoadingDock : ~1700 à 1800 lignes chacun) ne se lisent pas en entier : repérer la fonction dans le doc du stage, puis `grep -nE '^(static )?(func|signal|enum|class)' <fichier>` et lire la plage utile. Les docs ne donnent pas de numéros de ligne : ils se périment.

## Règles à toujours respecter

- **Commentaires en français.** Textes affichés = clés de `src/Locales/translations.csv` (en, fr), en MAJUSCULES sans accents ; la police Pixeled n'a ni accents, ni `&`, `<`, `>`, `%`.
- Labels par `Ui.label()` / `Ui.title()` (interligne de Pixeled), tailles multiples de 8.
- Instancier un acteur par `X.create()`, jamais `X.new()` (nœuds enfants absents).
- Niveaux et acteurs sont des `.tscn` éditables dans l'éditeur ; le code ne crée que le dynamique.
- Chaque script est rangé à côté de ses sprites ; pas de dossier global `assets/sprites`.
- Ombres et formes en pixels du jeu (`draw_rect`, `Ui.draw_pixel_ellipse`), jamais `draw_circle` / `draw_arc`.
- `var x := …` interdit si l'expression n'est pas typée ; pas de `uid=` dans les `ext_resource` écrits à la main.
- Pas de commit git par l'agent : l'utilisateur gère git.

## Commandes

```bash
./run_tests.sh [filtre]            # tests ; code de sortie 1 si échec
godot --headless --import          # après un nouveau PNG, class_name ou clé de traduction
DEBUG=1 godot --path .             # menu avec raccourcis STAGE 2 / STAGE 3
```
NixOS : si `godot` plante sur libjack, préfixer par `env -u LD_LIBRARY_PATH`.

## Tenir la mémoire à jour

- Travail en plusieurs étapes : un fichier dans `docs/suivi/`, créé depuis `_MODELE.md`, archivé une fois fini.
- Règle, constante ou fonction clé modifiée : corriger le doc du périmètre dans la même tâche. En cas de désaccord, **le code fait foi**.
- Ne rien ajouter ici qui ne serve pas à toutes les sessions : ce fichier est chargé à chaque fois.
- `docs/suivi/archive/` est de l'historique : ne pas le lire sauf demande.
