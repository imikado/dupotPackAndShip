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
| `export_html5.sh`, `export_snap.sh`, `export_flathub.sh`, `upload_snap.sh` | builds web (+ zip itch.io), snap et bundle Flathub ; envoi au Snap Store |
| `update_version.sh` | version : `<release>` de l'appdata → `project.godot` et `snapcraft.yaml` |
| `generate_media.sh`, `generate_itchio.sh` | captures, GIF, visuels itch.io |
| `export/` | `.gdignore` ; screenshots, promo, icons, itchio, Linux/snap (`snapcraft.yaml`, `build-snap.sh`, `update-version.sh`), Linux/flatpak (appdata = suivi des releases, desktop) ; html5 et binaires ignorés par git |
| `assets/audio/{music,sfx}/` | sons de Save the Sheep (dont `roar.wav`) ; les autres bruitages : `tools/makeSounds.py` ; musiques `dock.ogg` et `city.ogg` : `tools/makeMusic.py` |
| `src/Levels/Shared/Contracts.gd` | contrats de partie et succès, cadre et bandeaux ; voir COMMUN.md |
| `src/Levels/Shared/Upgrades.gd` | cartes d'amélioration (données, tirage) ; effets : voir COMMUN.md |

## `src/`

```
Autoload/   GlobalGame (état, règles), GlobalInput (touches, tactile), GlobalAudio, GlobalTransition, GlobalFeel (arrêt sur image, vibrations)
Locales/    translations.csv (clés, en, fr)
Actors/Players/  Gordon.gd/.tscn ; CityGordon.gd/.tscn (à pied en ville) ; Gordon/ : Player-*.png, gordon_frames.tres, shadow.png, ThrowGauge.gd (entrepôt), Paws.gd (pattes sur les produits tenus), city-walk.png et city-scooter.png (ville : marche ; au guidon, à terre, se relève ; `tools/cityGordonSprites.py`)
Actors/Shared/   PixelEllipse.gd (ombres), outline.gdshader, outline_ally/pickup.tres
Actors/Props/    un acteur = X.gd + X.tscn + dossier X/ (sprites, classes de dessin)
Levels/     Warehouse, LoadingDock, City (.gd + .tscn) ; Puddle (flaque) ; Shared/night_sky.gdshader
UI/         Theme.tres, Ui.gd, TipLine.gd (astuces), Controls/, Hud/ (cœurs), Screens/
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
- `City/` : `CityLayout.gd` (géométrie), `CityDecor.tscn` + `city_ground/buildings.png` (générés), `TrafficCar.gd`, `TrafficLights.gd` (couleurs), `CustomerMarker.gd`, `RedLightLives.gd`, `GpsHud.gd`, `Busted.gd`, `CityLife.gd` (casse, mouton, raccourcis ; vue `View3D/CityLife3D.gd`), `View3D/` (vue 3D, voir STAGE3.md), `CityVariant.gd` (ville jouée selon le niveau), `Variant1/` et `Variant2/` (autres villes, générées : `CityDecor.tscn`, `city_ground/buildings.png`, `ground.png`, `roofs.png`, `CityBlocks<n>.gd`).

### `UI/`

- `Controls/` : PixelBar, FleetPicker, DriveOrderPicker, DestinationPicker, MiniMap, StageSummary, UpgradePicker, TouchControls (+ `Touch/`), `Shared/` (police, boutons, panneau, icônes son).
- `src/UI/Screens/` : `Shop.tscn` / `Shop.gd` (boutique), `ShopCatalog.gd` (articles, prix, états, achat).
- `src/Levels/Warehouse/Blackout.gd` : obscurité de la journée « panne de courant ».
- `src/Actors/Shared/Cosmetics.gd` (tenue, peinture équipées), `Gordon/outfit.gdshader`, `src/Levels/Warehouse/ShopDecor.gd` (décors).
- `Screens/` : Boot, Menu, GameOver, Scores, ControlsScreen, ControlsTestArea, MenuDecor, MenuTitle, MenuVehicle, `Menu/TitleWord.gd`, title_outline.gdshader (`title_outline.tres`). Scènes éditables : `Menu.tscn`, `MenuDecor.tscn`, `MenuTitle.tscn`, `MenuTruck.tscn`.

## `tools/`

| Outil | Rôle |
|---|---|
| `warehouseSprites.py [dossier_apercus]` | génère les sprites de l'entrepôt, chacun dans son dossier (`SPRITE_DIRS`) |
| `citySprites.py [police\|traffic] [--variant n]` | génère le décor de la ville (n = 1 ou 2 : dans `Variant<n>/`), ou seulement `police.png` et `police-icon.png` (dérivées de la voiture : relancer `police` après `vehicleShading.py`) / les `traffic-<n>.png` ; **écrase `CityDecor.tscn`** (voir STAGE3.md) |
| `city3dSprites.py [--variant n]` | textures et données de la ville 3D (`View3D/`, ou `Variant<n>/`), après `citySprites.py` |
| `blender/run.sh`, `blender/props.py` | `.glb` du mobilier (`vehicles.py` inutilisé) |
| `city_shots.gd` | captures de la ville 3D (affichage nécessaire) |
| `makeSounds.py` | bruitages `horn`, `box_close`, `throw_ok`, `bleat`, `break`, `coin`, `express`, `engine`, `horn_duck`, `horn_train` dans `assets/audio/sfx/` (puis `godot --headless --import`) |
| `makeMusic.py` | musiques `dock.ogg` (105 bpm) et `city.ogg` (140 bpm) dans `assets/audio/music/`, volume moyen de `level.ogg` ; demande `ffmpeg` (puis `godot --headless --import`) |
| `vehicleShading.py` | modelé (volumes, reflets, ombre peinte) et phares (voiture et camions, ajoutés par le script, pas dans les sources) des sprites de véhicules : lit les aplats de `tools/vehicles/` (les sources à retoucher, avec les mêmes couleurs dans `PAINT` et `BOX` ; éviter une peinture bleue, que `Recolor.gd` prend pour une vitre), écrit dans `Vehicle/<dir>/` ; relancer ensuite `citySprites.py traffic` |
| `vehicleSprites.gd` | anciens sprites `vehicle-*.png` |
| `ecarSprites.py` | voiture électrique `ecar/` : utilitaire turquoise ouvert à benne en carton (profil et dessus) ; carton et clignotants dans la plage jaune que `Recolor.gd` épargne |
| `forkliftSprite.gd` | sprites du chariot élévateur : profil 44x40, dos et face 32x44 (stage 2), look monster-truck : roues énormes, pots chromés |
| `icons/generate_icons.py` | icon.png et `export/icons/` |
| `screenshots.gd` | captures rapides des écrans (affichage nécessaire) |
| `capture/capture.gd` | pilote automatique de `generate_media.sh`, captures et GIF (voir WORKFLOW.md) |
| `nix-shell-reenter.sh` | sourcé par les scripts : relance dans `nix develop` s'il manque un outil |
