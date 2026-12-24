# Où trouver les fichiers

## Sources de référence (hors dépôt)

| Quoi | Où |
|---|---|
| Code Java d'origine | `/home/mika/Downloads/dupotLogistiqueEnFolie`, surtout `Domain/GamePlay.java`, `Box.java`, `Rack.java` |
| Assets / captures d'origine | `/home/mika/Pictures/sync/android/logistiqueEnFolie` |
| Style UI, thème, sons, shaders | `../dupotSaveTheSheep` (`src/UI/`, `assets/audio/`) |
| Sprites de Gordon 32×32 | `../dupotLittleAdventure/common/characters/player/` (générés par `tools/gordonSprites.py` de ce jeu) |

## Racine

| Fichier | Rôle |
|---|---|
| `project.godot` | scène principale Boot.tscn, autoloads, entrées, thème global |
| `run_tests.sh`, `tests/` | tests : `TestRunner.tscn` (lanceur), `TestCase.gd` (assertions), `test_*.gd` |
| `flake.nix` | environnement NixOS : godot, python3 + Pillow, ffmpeg, zip |
| `export_presets.cfg` | presets « Web » et « Linux » (pck séparé, pour le snap) |
| `export_html5.sh`, `export_snap.sh` | builds web (+ zip itch.io) et snap |
| `generate_screenshots.sh`, `generate_gif.sh`, `generate_itchio.sh` | captures, GIF, visuels itch.io |
| `export/` | `.gdignore` ; screenshots, promo, icons, itchio, Linux/snap ; html5 et binaires ignorés par git |
| `assets/audio/{music,sfx}/` | sons de Save the Sheep |

## `src/`

```
Autoload/   GlobalGame (état, règles), GlobalInput (touches, tactile), GlobalAudio, GlobalTransition
Locales/    translations.csv (clés, en, fr)
Actors/Players/  Gordon.gd/.tscn ; CityGordon.gd/.tscn (à pied en ville) ; Gordon/ : Player-*.png, gordon_frames.tres, shadow.png, ThrowGauge.gd (entrepôt), city-walk.png (ville, `tools/cityGordonSprites.py`)
Actors/Shared/   PixelEllipse.gd (ombres), outline.gdshader, outline_ally/pickup.tres
Actors/Props/    un acteur = X.gd + X.tscn + dossier X/ (sprites, classes de dessin)
Levels/     Warehouse, LoadingDock, City (.gd + .tscn) ; Puddle (flaque) ; Shared/night_sky.gdshader
UI/         Theme.tres, Ui.gd, Controls/, Hud/ (cœurs), Screens/
```

### `Actors/Props/` par stage

| Stage | Acteurs |
|---|---|
| 1 | `Shelf` (ShelfShadow, ContentSign), `Box` (BoxShadow, Bubble, box-gold, fragile), `PowerUp` (Halo), `FloorItem`, `Sheep`, `TRex` (bonus et réassort), `CanonRex` (tire les cartons) |
| 2 | `Vehicle` (+ scènes par type BigTruck / Truck / Car / Scooter), `Forklift`, `Box` |
| 3 | `CityVehicle` |
| tous | `Products/product-<produit>.png` (icônes 14×14) |

### `Levels/` : dossiers annexes

- `Warehouse/` : floor, wall, belt, hazard, arrow, puddle ; `PauseListener.gd`, `DockMark.gd` (marquage du quai), `LoadZoneMark.gd` (zones de charge du stage 2).
- `Dock/` : `FleetQueue.gd` (bande des véhicules en attente), `SortZone.gd` (places de tri).
- `City/` : `CityLayout.gd` (géométrie), `CityDecor.tscn` + `city_ground/buildings.png` (générés), `TrafficCar.gd`, `TrafficLights.gd` (couleurs), `CustomerMarker.gd`, `RedLightLives.gd`, `Busted.gd`, `View3D/` (vue 3D, voir STAGE3.md).

### `UI/`

- `Controls/` : PixelBar, FleetPicker, DriveOrderPicker, MiniMap, StageSummary, TouchControls (+ `Touch/`), `Shared/` (police, boutons, panneau, icônes son).
- `Screens/` : Boot, Menu, GameOver, Scores, ControlsScreen, ControlsTestArea, MenuDecor, title_outline.gdshader.

## `tools/`

| Outil | Rôle |
|---|---|
| `warehouseSprites.py [dossier_apercus]` | génère les sprites de l'entrepôt, chacun dans son dossier (`SPRITE_DIRS`) |
| `citySprites.py [police]` | génère le décor de la ville ; **écrase `CityDecor.tscn`** (voir STAGE3.md) |
| `city3dSprites.py` | textures et données de la ville 3D (`View3D/`), après `citySprites.py` |
| `blender/run.sh`, `blender/props.py` | `.glb` du mobilier (`vehicles.py` inutilisé) |
| `city_shots.gd` | captures de la ville 3D (affichage nécessaire) |
| `vehicleSprites.gd` | sprites des véhicules |
| `forkliftSprite.gd` | sprites du chariot élévateur : profil, dos, face (stage 2) |
| `icons/generate_icons.py` | icon.png et `export/icons/` |
| `screenshots.gd` | captures rapides des écrans (affichage nécessaire) |
| `capture/capture.gd`, `capture/capture.sh` | pilote automatique, captures et GIF (voir WORKFLOW.md) |
| `nix-shell-reenter.sh` | sourcé par les scripts : relance dans `nix develop` s'il manque un outil |
