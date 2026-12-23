# Pack & Ship — description technique

Titre affiché : **PACK & SHIP** (nom anglais). Remake Godot 4.7 (GDScript, renderer GL Compatibility) de **Logistique en Folie**, ancien jeu Android en Java.
Héros : **Gordon** (loup gris des autres jeux dupot). Style visuel et UI : ceux de **dupotSaveTheSheep**.
Vue **top-down** (3/4), pixel art 480×270, fenêtre 1440×810, stretch `canvas_items` / `keep`, filtre nearest, snap pixel.

**Avant toute modification** : lire `docs/API.md` (index fonction → fichier:ligne, ne pas relire les gros scripts) et `docs/WORKFLOW.md` (boucle de vérification, conventions, pièges). Les fichiers de reprise `RESUME.md` / `RESUME_PHASE3.md` disent où en est le projet (step 3 = City) — ne pas les committer.

## Sources de référence

| Quoi | Où |
|---|---|
| Code Java d'origine (règles) | `/home/mika/Downloads/dupotLogistiqueEnFolie` — surtout `Domain/GamePlay.java`, `Box.java`, `Rack.java` |
| Assets / captures d'origine | `/home/mika/Pictures/sync/android/logistiqueEnFolie` |
| Style UI, thème, sons, shaders | `../dupotSaveTheSheep` (`src/UI/`, `assets/audio/`) |
| Sprites Gordon vue de dessus 32×32 | `../dupotLittleAdventure/common/characters/player/` (générés par `tools/gordonSprites.py`) |

## Arborescence (par périmètre, comme SaveTheSheep)

Chaque script est rangé à côté de ses sprites. Ne pas recréer de dossier global `assets/sprites`.

```
project.godot                 main scene = Boot.tscn, autoloads, inputs, theme global
assets/audio/{music,sfx}/     seul contenu resté dans assets/ (sons de SaveTheSheep)
src/Autoload/
  GlobalGame.gd               état de partie, règles, difficulté, langue, meilleurs scores
  GlobalInput.gd              touches clavier / boutons manette modifiables, mode tactile, aide des touches (hint_text)
  GlobalAudio.gd              copie adaptée de SaveTheSheep (pool sfx, musique, toggle M, blips UI auto)
  GlobalTransition.gd         fondu entre scènes : change_scene(path)
src/Locales/translations.csv  clés + colonnes en, fr (importé en .translation)
src/Actors/Players/Gordon.gd/.tscn  CharacterBody2D ; Gordon/ : Player-*.png, gordon_frames.tres (SpriteFrames), shadow.png, ThrowGauge.gd
src/Actors/Props/
  Shelf.gd/.tscn + Shelf/     étagère 2 tablettes (shelf.png, crates-<produit>.png, ShelfShadow.gd, ContentSign.gd)
  Box.gd/.tscn + Box/         carton de commande (box.png / box-gold.png, 4 frames ; fragile.png ; BoxShadow.gd, Bubble.gd)
  PowerUp.gd/.tscn + PowerUp/ bonus au sol (powerup-<kind>.png, Halo.gd)
  FloorItem.gd/.tscn          produit posé / lancé par terre
  Sheep.gd/.tscn + Sheep/     mouton (sheep_frames.tres ; sheep.png : 10 cadres 32×24 : profil x2, assis x3 de Save the Sheep ; couché, face x2, dos x2 dessinés)
  TRex.gd/.tscn + TRex/             T-Rex livreur : bonus et réassort (trex-idle.png de Save the Sheep, cart.png généré)
  CanonRex.gd/.tscn + CanonRex/     Canon Rex de Save the Sheep (idle, shoot) : tire les cartons sur le convoyeur
  Vehicle.gd/.tscn + Vehicle/       véhicule de livraison du step 2 (vehicle-<kind>.png ; jauge n/cap, ca_loaded)
  PalletJack.gd/.tscn + PalletJack/ transpalette poussable (3 colis) du step 2 (palletjack.png)
  Shared/                     PixelEllipse.gd (@tool, ombres ellipses réglables) ; outline.gdshader + outline_ally/pickup.tres (contour 1 px de Save the Sheep, `Ui.actor_outline`) ; ally ajoute une ombre interne (`inner_shade` / `inner_light` : bords bas-droite assombris, haut-gauche éclaircis, sens écran via dFdx)
  Products/                   product-<produit>.png (icônes 14×14)
src/Levels/
  Warehouse.tscn/.gd          step 1 : décor, tapis, armoires, quai (marquage + pile des colis
                              expédiés), HUD, pause dans la scène ; le script = règles
  LoadingDock.tscn/.gd        step 2 dédié : file FIFO des colis à gauche (triée en y, solide :
                              `RackColumn`), colonne verticale de véhicules à droite (chargés par
                              le côté sud, `COL_GAP` 24 ; plein = il part, le suivant entre),
                              transpalette, MiniMap (la file n'est pas montrée, le colis porté
                              clignote en or) ; pas de dash ; passation depuis Warehouse via
                              GlobalGame.dock_boxes
  Warehouse/                  floor, wall, belt (rouleaux : 4 frames + plaque), hazard, arrow,
                              PauseListener.gd, DockMark.gd (marquage du quai : baie + échartes, @tool)
  City.tscn/.gd               step 3 : ville vue de dessus ; choix de l'ordre des véhicules, puis
                              conduite un par un sous un chrono partagé (pas de GPS), livraison en
                              passant près du client ; véhicule vide = suivant ; au dépôt, action =
                              abandonner. `Actors/Props/CityVehicle` ; `City/` : décor TileMap
                              (tools/buildCity.gd, tools/citySprites.py), circulation, feux, clients
  Puddle.gd/.tscn             flaque glissante (Warehouse/puddle.png)
  Shared/night_sky.gdshader   ciel étoilé (SaveTheSheep)
src/UI/
  Theme.tres                  thème SaveTheSheep (chemins adaptés), type variation BigButton
  Ui.gd                       class_name Ui : helpers statiques (voir plus bas)
  Controls/PixelBar.gd        jauge pixel de SaveTheSheep (minuteurs des cartons)
  Controls/FleetPicker.gd     overlay de composition de flotte avant le step 2 (24 quarts)
  Controls/MiniMap.gd         mini-carte ville (y = 52) : adresse du colis porté en or clignotant
                              (step 2, la file n'est pas dessinée — jeu sur la mémoire), clients du véhicule conduit (step 3)
  Controls/DriveOrderPicker.gd ordre de conduite des véhicules avant le chrono du step 3
  Controls/StageSummary.gd    bilan animé de fin de stage (entonnoir CA, touche action)
  Controls/TouchControls.gd   joystick flottant + boutons a l'ecran (sprites Save the Sheep dans Controls/Touch/)
  Controls/Shared/            Pixeled.ttf, button*.png, panel.png, icon-sound-*.png
  Hud/                        heart-full/empty.png
  Screens/                    Boot, Menu, GameOver, Scores (.tscn = Control + script) ; title_outline.gdshader ; Boot/logodupot.png
  Screens/ControlsScreen.gd   écran TOUCHES (CanvasLayer ouvert par JOUER)
  Screens/MenuDecor.gd        decor anime du menu (entrepot assombri, rouleaux, Gordon qui lance dans les cartons)
  Screens/ControlsTestArea.gd zone de test de l'écran TOUCHES (étagère infinie, carton, sol)
  Screens/Menu/               title-ampersand.png (le « & » absent de Pixeled, généré)
tools/
  warehouseSprites.py         génère tous les sprites de l'entrepôt (PIL), chacun dans son dossier (SPRITE_DIRS)
  screenshots.gd              captures rapides des écrans (avec affichage, pour vérifier un rendu)
  capture/capture.gd          pilote automatique (Movie Maker, graine fixe) : menu, TOUCHES, partie jouée par un bot ; note les moments dans marks.txt
  capture/capture.sh          lance capture.gd puis extrait export/screenshots/*.png et export/promo/pack_and_ship.gif (ffmpeg)
  icons/generate_icons.py     icon.png (projet) + export/icons/<n>x<n>.png, style dupot (coin orange « d », disque, sprites agrandis)
export_presets.cfg            presets « Web » (export/html5/index.html) et « Linux » (pck séparé, pour le snap)
export_snap.sh                export Linux dans export/Linux/snap/ puis .snap (build-snap.sh, version synchronisée par update-version.sh, snapcraft.yaml : snap dupot-pack-and-ship) ; --install = installation locale
generate_screenshots.sh       captures seules (CAPTURE_ONLY=screenshots capture.sh) ; generate_gif.sh : GIF seul
export_html5.sh               export HTML5 + zip itch.io
generate_itchio.sh            cover / banner / embed_bg + export/itchio/ITCHIO.md depuis les captures (description : export/itchio/description.html)
                              page : https://dupot-org.itch.io/pack-ship
tests/                        tests unitaires : TestRunner.tscn (lanceur), TestCase.gd (assertions), test_*.gd (global_game, box, shelf, gordon, floor_item, warehouse, loading_dock = vraie scène)
docs/                         API.md (index fonction → fichier:ligne) ; WORKFLOW.md (boucle de vérification, conventions)
run_tests.sh                  ./run_tests.sh [filtre sur le nom de fichier] ; code de sortie 1 si un test échoue
export/                       .gdignore ; screenshots, promo, icons, itchio, Linux/snap (scripts + yaml) suivis par git, html5 et binaires / .pck / .snap ignorés
```

**Scènes éditables dans l'éditeur** : le niveau et les acteurs sont des `.tscn` complets (nœuds, sprites, collisions, HUD) ; les scripts récupèrent leurs nœuds par `@onready` (`$Sprite`, `%Gordon` : noms uniques) et ne créent en code que le dynamique (icônes des commandes, effets, objets apparus en jeu).
- Instancier un acteur : `X.create()` (`static func create()` qui charge `X.SCENE`), jamais `X.new()` (pas de nœuds enfants). `PowerUp.create(kind)`, `FloorItem.create(product)`.
- Classes de dessin (ombres, bulle, panneau…) : fichiers séparés à côté des sprites, `@tool` pour être vues dans l'éditeur (`Ui` est `@tool`).
- Armoires de `Warehouse.tscn` (nœud `World`) : exports `row` (TOP/BOTTOM : stock de départ et réassort), `start_product`, `reserved`, `capacity` (0 = auto), `show_sign`. Ajouter / déplacer une armoire dans l'éditeur suffit (`_shelves` = enfants Shelf de World).
- Textes des scènes : variations de thème `Label8/16/24` et `Title8/16/24` (police compacte, contour + ombre des titres) ; overlay fait dans l'éditeur : `Ui.register_overlay(column)` ; boutons : `Ui.smooth_button(b)`.
- Écrans du menu (Menu, GameOver, Scores, TOUCHES), `MenuDecor`, `ControlsTestArea`, `TouchControls` : encore construits en code.

## Règles du jeu (reprises de GamePlay.java)

- 4 produits : `camera`, `usbkey`, `tablet`, puis `headphones` dès le niveau 4 (`HEADPHONES_LEVEL`, `products_for_level()`). Le casque a **sa propre armoire** (7e étagère en 440,100, `Shelf.reserved` + plaque, `capacity` = `HEADPHONES_CAPACITY` 2) : lui seul y va, il ne va nulle part ailleurs (`RESERVED_PRODUCTS`, `Shelf.allows`) ; ouverte et remplie par `_introduce_product`, réassort dans la même armoire (`_fill_reserved`).
- 6 étagères (3 colonnes x = 80/200/320 × 2 rangées) × 2 tablettes = 12 emplacements ; au départ colonne 0 = camera, 1 = usbkey, 2 = tablet, **stock réduit** pour obliger à alterner entre les rangées : `STOCK_BOTTOM` = 2 cartons sur la 1re tablette de l'armoire du bas, `STOCK_TOP` = 1 sur celle du haut, l'autre tablette vide.
- Gordon porte **un** produit. Chaque tablette porte au plus `SLOT_CAPACITY` = 4 cartons d'un produit (`Shelf.counts`, sprite crates rogne par `region_rect`). Mains vides → prend **un** carton sur la 1re tablette garnie. Mains pleines → range sur une tablette du même produit non pleine, sinon vide (`get_slot_for`). **Une armoire ne porte qu'un seul produit** (`Shelf.get_product`) : sinon on ne pourrait pas choisir lequel prendre.
- **Réassort** (`_check_restock` → `_send_restock` → `_restock_shelf`) : quand plus aucune tablette ne porte un produit, le **T-Rex** (`TRex.deliveries`) traverse l'allée du milieu (`RESTOCK_LANE` 122) avec un chariot de cartons et les lance au passage, comme au départ : 2 dans une armoire vide **au hasard** de la rangée du bas, 1 dans une de la rangée du haut (« REASSORT ! ») ; plus aucune armoire vide → remplace le contenu d'une armoire au hasard ; armoire réservée → remplie. Pendant le trajet l'armoire est gardée (`Shelf.incoming`, compté par `get_product`, `get_stocked` = tablettes seules).
- **Ciblage** (`_find_target`) : un carton qui accepte un produit porté passe devant ; sinon l'étagère à portée ; sinon le carton quand même (refus visible, pas de dépôt accidentel au bord du tapis). Un carton qui accepte l'emporte sur un carton plus proche qui n'en veut pas.
- **Stock / réassort** : `_has_stock` compte les étagères en état (pas en panne), le produit porté, au sol ou en vol. Le réassort (`_check_restock`) part quand il n'y en a plus nulle part, y compris **après usage** du dernier produit (`_fill_box`) ou expiration d'un produit au sol ; délai `get_restock_delay(level)` (+0,25 s par niveau). `_plan_restock` ne remplace que le stock d'une armoire que plus aucun carton en attente ne demande (la moins garnie), sinon on réessaie (`RESTOCK_RETRY`). Lancer : le carton visé réserve le produit en vol (`Box.reserve`), un carton fragile n'est visé que s'il n'y en a pas d'autre.
- **Sac à dos** (bonus, T-Rex) : Gordon porte 2 produits `BACKPACK_TIME` s (`Gordon.equip_backpack`, `drop_product`) ; sans cible utile il prend sur l'étagère s'il lui reste une main libre, sinon il range. Produits au sol : durée de vie `FLOOR_ITEM_LIFETIME`, `FLOOR_ITEM_MAX` au plus (le plus ancien disparaît). Mouton endormi sur la couche 2 : Gordon le traverse en dash.
- **Par terre** : action sans cible en portant → produit posé au sol (`FloorItem`, dans `_world`) ; mains vides, un produit au sol à < 16 px est prioritaire. **Lancer** (`throw`) : maintenir remplit une jauge (`Gordon.THROW_CHARGE_TIME` 0,8 s, Gordon ralenti), au relâchement `Gordon.throw_released(distance)` → `_throw(distance)` : de 64 px (appui bref) à 180 px devant Gordon, en cloche ; atterrit dans un carton qui l'accepte si sur le tapis, sinon sur une étagère qui a de la place, sinon par terre.
- **Dash** (`dash`, `Gordon._start_dash`) : 300 px/s pendant 0,16 s, recharge 0,5 s, silhouettes fantômes ; désactivé au step 2 (`Gordon.dash_enabled`).
- **Difficulté** (`DIFFICULTY_TUNING`) : temps des cartons ×1,25 / 1 / 0,85, délai entre commandes ×1,15 / 1 / 0,9, points ×0,75 / 1 / 1,5 (`scale_points`) ; FACILE teinte les armoires du produit demandé par le carton le plus urgent (`Shelf.set_hint`). **Rythme infini** après le dernier palier : délai −2 % et temps −1 % par colis (`get_endless_*_factor`, planchers 0,55 et 0,7). Un cœur est offert toutes les `HEART_STREAK` (8) expéditions d'affilée s'il manque une vie ; 20 % de chance de cœur au tirage ; le coup de feu ne s'use pas pendant l'horloge.
- Courbe de difficulté : 6 niveaux, `ORDER_TEMPLATES[level]` joués en boucle (niv. 1 : 1 produit de chaque couleur ; 2 : plus rapide ; 3 : parfois 2 ; 4 : 2 ; 5 : parfois 3 ; 6 : 3), `get_order_delay()` entre deux commandes (si moins de `BELT_SLOTS` = 6 cartons) : `ORDER_DELAYS[level]` + 1,5 s par produit de la commande précédente, +30 % par carton déjà en attente, ±15 % de hasard ; plus aucun carton en attente → la suivante arrive en ≤ 2,5 s ; pause de 4 s au changement de niveau. Les cartons entrent à gauche (tirés par Canon Rex) et se rangent de droite à gauche (x = 440 − i×72).
- Un carton accepte chaque produit demandé une seule fois.
- Temps = 12 s + 6 s par produit (× difficulté et rythme infini) ; le minuteur démarre à la 1re arrivée du carton (`Box.started`) et ne s'arrête plus ensuite.
- Carton complet → `5 × nb produits` points. Minuteur à 0 → carton raté, −1 cœur (3 au départ). 0 cœur → fin de partie.
- Niveau = fonction du **nombre de colis expédiés** et de la difficulté (`LEVEL_THRESHOLDS`, seuils des niveaux 2 à 6) : FACILE 5/12/22/34/50, NORMAL 3/8/15/24/36 (défaut), DIFFICILE 2/5/9/14/20. Sous-titres de bannière : `LEVEL_SUBTITLES`.
- **Convoyeur à rouleaux** : Canon Rex (`CanonRex`, plaque au bout gauche, `CANON_POS`) tire chaque carton (`_launch_box`, sort au cadre du tir `SHOT_DELAY`) ; il part à `LAUNCH_SPEED`, freine jusqu'à `ROLL_SPEED` et roule jusqu'à sa place, contre le carton précédent (« toc »). Places x = 440 − i×72. Seuls les rouleaux sous un carton qui roule tournent (`isBeltRunning`). `_boxes_layer` sans interpolation physique (sinon une image de retard).
- **Cartons spéciaux** (`OrderKind`, `roll_order_kind`) : GOLD (temps × 0,6, points × 3, `box-gold.png`), FRAGILE (un produit lancé s'y brise : `Box.accepts_throw`, `crack`), GIANT (les 4 produits).
- **Bonus au sol** (`PowerUp`, `_update_powerups`, `_spawn_powerup`) : café et horloge sont livrés par le **T-Rex** de Save the Sheep (contour `Ui.actor_outline` comme le mouton et Canon Rex, pas Gordon) (`TRex`, `_spawn_trex`, `TREX_POWERUPS`) qui traverse une allée (`TREX_LANES`) en poussant un chariot ; au passage de `drop_x` un objet tombe et devient le bonus. Café (`Gordon.boost`), horloge (minuteurs gelés, `_clock_time`), sac à dos (2 produits), cœur (rare, ou offert après 8 colis d'affilée). Restent `POWERUP_LIFETIME`.
- **Évènements** dès `EVENT_LEVEL` (`_start_event`) : mouton de Save the Sheep (`Sheep`, `_spawn_sheep` / `_sheep_spot` : entre par un côté le long d'une allée, s'assoit puis dort `SHEEP_NAP_TIME` au milieu du passage, puis change de place (`spot_provider`, trajet par les couloirs x = 140/260/380) pour `SHEEP_NAPS` sommes en tout avant de repartir, obstacle solide seulement endormi, « Z » qui montent ; allées `SHEEP_AISLE_Y` 114–128 (au-delà il passe derrière le haut des armoires du bas) ou `SHEEP_BELT_Y` 200), pipi du mouton (`Sheep.pee_mode` : il va dans une allée, fait pipi, signal `peed` → `_spawn_puddle`, flaque jaune `Puddle`, `Gordon.slippery` : Gordon garde son élan, glisse encore 0,7 s après, gouttes + chancellement), étagère en panne (`Shelf.set_broken`), rush (minuteurs × `RUSH_FACTOR`), livraison double.
- **Finitions** : confettis + gros « +N » (`Ui.confetti`, `Ui.rising_text`), musique accélérée à 1 cœur (`GlobalAudio.set_music_tempo`), minuteur qui clignote plus vite sous 3 s, bannières en file (`_banner` → `_next_banner`).

## Scène de jeu : `src/Levels/Warehouse.gd`

- Repères : mur 0–40, sol 40–222, bande jaune 218, tapis 222–254 (cartons à y = 228), aide en bas ; flèche de cible de la rangée haute clampée sous le mur (`Shelf.get_marker_position`).
- Quai du step 1 : la pile des colis expédiés (DOCK_POS, DOCK_STEP 16) vit dans `_world` (tri y) et non au-dessus de Gordon ; le marquage (baie + échartes) est le nœud `DockMark` (`Warehouse/DockMark.gd`, `@tool`).
- `_world` (y_sort) contient étagères + Gordon (origines aux pieds). Cartons dans `_boxes_layer` (z 5), au-dessus de Gordon.
- Collisions : StaticBody2D des bords (mur, tapis, côtés) ; étagère = 22 px du bas seulement (Gordon passe derrière le haut).
- Ciblage `_find_target()` : si Gordon est à y ≥ 196, carton en attente le plus proche (|dx| < 30) ; sinon étagère dont `can_reach()` contient ses pieds.
- Ombres **pixel art** : le rendu est en 1440×810 (stretch `canvas_items`), donc pas de `draw_circle` / `draw_arc` / polygone en diagonale ni de dégradé lisse : `draw_rect` d'un pixel en escalier, `Ui.draw_pixel_ellipse` (ellipse ou anneau ligne par ligne), `Ui.pixel_gradient` (une bande par pixel du jeu). Les formes translucides ne doivent pas se recouvrir (ombre doublée).
- Ombres (lumière en haut à gauche) : `Shelf.ShelfShadow` (bande sous l'armoire + flanc droit) et pied du panneau, `Box.BoxShadow` sur le tapis, `_shade()` (dégradés au pied du mur et au bord du tapis), `Gordon/shadow.png` 20×7 centrée sous les pieds.
- Retour visuel : flèche jaune/rouge au-dessus de l'étagère ciblée ; pour un carton, bordure de bulle or/rouge (`Box.set_highlight`), car Gordon cache le haut des cartons.
- `_interact()` → `_use_shelf()` / `_use_box()` ; refus = sfx `empty` + texte flottant rouge.
- Flux : `_ship_order`, `_fail_order`, `_level_up` (bannière, `_template_index` remis à 0), `_game_over` (sauve le score puis GameOver.tscn).
- Fin de stage : les produits portés par Gordon sont rendus sur une étagère compatible (ou au sol) au lieu d'être jetés ; T-Rex, mouton et flaques nettoyés (`_clear_stage_entities`).
- Pause : classe interne `PauseListener` (process ALWAYS) car le nœud Game ne reçoit plus d'input en pause ; overlay CONTINUER / MENU.
- HUD (CanvasLayer 10) : portrait + cœurs à gauche, score au centre, niveau + colis à droite.

## Acteurs

- `Gordon` : signal `throw_released(distance)`, jauge et point de chute dessinés par la classe interne `ThrowGauge` ; vitesse 95, 4 directions (`walk_down/right/up`, gauche = flip, `idle`), collision 12×6 aux pieds, produit porté au-dessus de la tête (`take/drop/is_carrying`), `frozen` en fin de partie.
- `Shelf` : panneau en bois sur pied à gauche (classe interne `ContentSign`, `show_sign`, mis à jour par `_refresh_sign` : icônes des produits présents, trait si vide, produit réservé grisé tant que l'armoire est fermée `set_open`) ; `slots: Array[String]` ("" = vide), `set_slot`, `get_full_slot`, `get_empty_slot`, `take`, `can_reach`, `flash`, `shake`.
- `Box` : `setup(items, number)`, `tick(delta) -> bool` (true à l'expiration), `accepts`, `add -> bool` (complet), `ship`, `fail`, `reject`, `leave`, `set_highlight`. Bulle dessinée en code (classe interne `Bubble`, largeur selon nb de produits), `PixelBar` comme minuteur, `#n` sous le carton.

## UI (`Ui.gd`)

- Couleurs SaveTheSheep : `COLOR_GOLD/TEXT/DIM/DARK/OUTLINE/SHADOW/RED/GREEN`.
- **Police Pixeled** : interligne énorme → toujours passer par `Ui.label()` / `Ui.title()`, qui appliquent `compact_font(size)` (FontVariation spacing_top −0,75×size, spacing_bottom −0,4×size). Tailles multiples de 8.
- `version_text()` / `version_label(parent)` : version du projet (`application/config/version`), affichee au menu (bas gauche) et dans la pause ; `export_html5.sh` la met dans le nom du zip.
- `title()` : contour + ombre portée façon title.png ; `big_button()` : variation BigButton (survol souris = focus, petit rebond au focus via `smooth_button`) ; `small_button()` : mêmes textures en police 8 ; `button_row()` : rangée centrée de boutons de même largeur (bas des écrans) ; `overlay_panel()` + `show_overlay()` / `is_overlay_open()` : fond assombri + panneau centré animé (OPTIONS, AIDE, PAUSE) ; `FADE_TIME` : durée commune des fondus ; `sky()` : fond étoilé ; `outline_material()` : contour des sprites agrandis ; `gordon_frames()`, `product_texture()`, `pop()`, `shake()`.
- Écrans : Menu (titre « PACK & SHIP », le & en sprite, décor `MenuDecor`, boutons JOUER / OPTIONS / SCORES / AIDE / QUITTER qui arrivent un à un ; panneaux OPTIONS = intitulé + valeur pour difficulté, langue, son ; AIDE ; JOUER ouvre l'écran TOUCHES puis lance la partie), GameOver (titre qui rebondit, score qui défile, tampon RECORD, rang), Scores (top 10, podium, dernière partie surlignée).

## Langues

- `GlobalGame.LANGUAGES` = en, fr ; par défaut la langue du système si traduite ; bouton du menu = `next_language()`.
- Les textes affichés sont des **clés** de `src/Locales/translations.csv` : Label/Button les traduisent seuls (y compris au changement de langue). Texte composé : `tr("CLE") % valeur`, et `auto_translate_mode = DISABLED` sur les labels déjà traduits.
- Nouvelle clé : l'ajouter au CSV (MAJUSCULES sans accents, guillemets si virgule), puis `godot --headless --import`.

## Touches (`GlobalInput`, écran `ControlsScreen`)

- Une touche physique et un bouton par action (`ACTIONS`). Disposition `GlobalInput.layout` (azerty / qwerty, devinée au 1er lancement, bouton AZERTY/QWERTY de l'écran TOUCHES et ligne CLAVIER des OPTIONS) : ne change que les noms affichés (`key_label`, table `AZERTY_LABELS`), les touches restent à la même place ; sur la manette, les déplacements restent croix + stick. Les touches de project.godot restent valides sauf celles reprises par une autre action.
- Écran TOUCHES, passage obligé après JOUER (comme Save The Sheep / Beat and Match to Pass) : colonnes CLAVIER / MANETTE, boutons JOUER, MODIFIER, TESTER, DEFAUT, AZERTY/QWERTY, RETOUR (JOUER et RETOUR refusés tant qu'une touche est en double).
- Style commun : ciel étoilé, tableau et zone de test dans des `Panel` du thème, boutons `Ui.small_button` sans focus (navigation gérée par l'écran), cadre or qui glisse vers la case choisie, fondu à l'ouverture / fermeture.
- TESTER (`ControlsTestArea`, voilée avec la consigne tant qu'inactive) : Gordon bouge, dashe, prend sur une étagère qui se regarnit toujours, pose / ramasse par terre (12 produits max), lance avec la jauge dans un carton (compteur) ou par terre ; nom de l'action affiché. Échap / Start arrêtent le test.
- **Tactile** (`TouchControls`, comme Controls de Save The Sheep) : réglage `GlobalInput.is_touch_mode()` / `toggle_touch_mode()`, actif par défaut sur mobile / web mobile, sauvé (`controls/touch`), ligne TACTILE des OPTIONS ou en-tête de la colonne TACTILE de l'écran TOUCHES. Joystick flottant analogique (zone gauche, `Input.action_press` des `move_*`) et `TouchScreenButton` main = action, coureur = dash, flèche = throw (maintenir = jauge), pause ; CanvasLayer en process ALWAYS. En jeu : ajouté par `Warehouse._ready`. Écran TOUCHES : colonne TACTILE (non modifiable), TESTER affiche joystick et boutons dans la zone de test (même passage obligé que clavier / manette) ; pendant le test, toucher / souris ne sont pas avalés. `emulate_touch_from_mouse` : se teste à la souris sur PC.
- Aides (menu, bas de l'écran de jeu) : `GlobalInput.hint_text()`, selon le dernier périphérique utilisé.

## Données persistantes (`user://`)

- `scores.cfg` : `scores/list` = [{score, shipped, difficulty, date, run}] trié, 10 max ; `run_id` identifie la dernière partie.
- `settings.cfg` : `game/difficulty`, `game/language`. `controls.cfg` : `controls/keys`, `controls/buttons`, `controls/layout`. `audio.cfg` : géré par GlobalAudio.

## Entrées (project.godot)

Valeurs par défaut, modifiables en jeu (voir Touches) : `move_left/right/up/down` (flèches, touches physiques WASD = ZQSD en AZERTY, croix + stick), `action` (Espace, E, Entrée, boutons 0/2), `dash` (Maj, C, boutons 1/10), `throw` (X, F, boutons 3/9), `pause` (Échap, P, Start). `M` coupe le son (GlobalAudio).

## Tests

`./run_tests.sh [filtre]` (ou `godot --headless --path . res://tests/TestRunner.tscn -- filtre`) : lance chaque méthode `test_*` des fichiers `tests/test_*.gd` (classes `extends TestCase`, `before_each` / `after_each` et méthodes peuvent utiliser `await`). Le lanceur est une **scène** (pas `-s`) pour que les autoloads soient des identifiants ; après l'ajout d'un `class_name`, refaire `godot --headless --import`. Scores dans `user://test_scores.cfg` (`GlobalGame.scores_path`), jamais ceux du joueur ; ne pas utiliser `set_difficulty` (écrit settings.cfg), affecter `GlobalGame.difficulty`. Les tests de `test_warehouse.gd` instancient la vraie scène, coupent `_process` et appellent les méthodes privées ; un carton posé à la main doit être à x = 440 pour être « arrivé » dès `_process`. NixOS : si `godot` plante sur libjack, lancer avec `env -u LD_LIBRARY_PATH`.

## Commandes utiles

```bash
nix develop                                                # NixOS : godot 4.7, python3 + Pillow, ffmpeg, zip (flake.nix) ; ou nix develop --command ./script.sh
godot --headless --import                                  # 2 passes au 1er import : les erreurs du thème au 1er passage sont normales
godot --headless --quit-after 300 res://src/Levels/Warehouse.tscn   # détecter les erreurs de script
godot --path . -s tools/screenshots.gd -- <dossier>        # captures (nécessite l'affichage)
python3 tools/warehouseSprites.py [dossier_apercus]        # régénérer les sprites
./tools/capture/capture.sh [dossier_images]                # captures + GIF de démo (rejoue l'enregistrement si dossier fourni)
./generate_screenshots.sh [dossier] ; ./generate_gif.sh [dossier]   # l'un ou l'autre (même dossier = une seule partie jouée)
python3 tools/icons/generate_icons.py                      # icônes
./export_html5.sh && ./generate_itchio.sh                  # build web + assets itch.io
./export_snap.sh [--install]                               # build snap (nécessite snapcraft)
```

Pilote `capture.gd` : allées libres y≈107 (sous la rangée haute) et y≈186–204 (sous la rangée basse / bord du tapis), couloirs verticaux x = 140/260/380 ; il lâche les touches à la distance de freinage (sinon il dépasse et se coince contre une étagère). Les vies restent ≥ 2 (pas de fin de partie, scores.cfg sauvegardé puis restauré). `CAPTURE_DEBUG=1` affiche son état ; se teste sans affichage : `godot --headless --path . --fixed-fps 30 -s tools/capture/capture.gd -- <dossier>`.

Dans un script lancé avec `-s`, les autoloads ne sont pas des identifiants à la compilation : utiliser `root.get_node("GlobalGame")` et ne pas nommer directement les classes qui en dépendent (`Box`).

## Conventions

- Commentaires en français ; textes affichés via des clés de traduction, en MAJUSCULES sans accents (police Pixeled : ni accents, ni `&`, `<`, `>`, `%`).
- Nouveaux sprites : les ajouter au générateur ou les copier depuis les autres jeux dupot, dans le dossier du script qui les utilise.
- Pas de `uid=` dans les ext_resource écrits à la main (chargement par chemin).

## Pistes non faites

- « Toucher pour aller » avec recherche de chemin (l'original Android utilisait `PathFinder.java`).
- Exports Flathub / Android et script de bundle comme dans SaveTheSheep (HTML5 et Snap faits).
