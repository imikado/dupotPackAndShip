# Stage 3 : la ville

Scène et règles : `src/Levels/City.tscn` / `City.gd`. Véhicule : `src/Actors/Props/CityVehicle.gd`. Annexes : `src/Levels/City/`. Tests : `city`.

## Déroulé

`_ready` → `_open_picker` (ordre des véhicules) → `start_stage(order)` → `_activate(rank)` → conduite, puis à pied (`interact`, `_deliver`) → véhicule vide : `_start_return`, retour au parking → `_next_vehicle` → `_end_stage` ou `_time_up` → bilan → `_offer_upgrade` (carte d'amélioration, règle dans COMMUN.md) → `_next_cycle` (niveau +1), ou `_fail_stage` → `_retry_stage`.

- Les véhicules se conduisent un par un, sous un chrono partagé (`stage_duration`, 0 sans client) : (25 s (`TIME_BASE`) + colis × `time_per_box` (20 s au niveau 1, −0,5 s par niveau, plancher 16 s)) × temps de la difficulté, plus le temps restant du quai (non multiplié).
- **Premier cycle guidé** (`tutorial_done` faux) : consignes sous l'objectif (`TIPS`, `TIP_RECT`, `CITY_TIP_*`) : suivre la flèche (sortir du dépôt), livrer à pied, lancer, rouvrir la carte. `_next_cycle` (première ville réussie) appelle `GlobalProgress.finish_tutorial`.
- Livraison à pied, deux touches (un appui = une chose) : `vehicle` (`use_vehicle`, front `_vehicle_was_down`) descend et remonte, `action` (`interact`, front `_action_was_down`, à pied seulement) ne touche qu'aux colis. Avec elles : descendre (à l'arrêt, `SKIP_SPEED`, hors du dépôt), prendre un colis au pare-chocs arrière (`REAR_REACH` 16, un seul à la fois, le même geste le remet), le poser au repère (`DROP_REACH` 16 ; sur un repère déjà livré, message `CITY_ALREADY_DELIVERED` et le colis reste en main, le pare-chocs passant avant), remonter près de la carrosserie (`BOARD_REACH` 14). Au volant au-delà de `SKIP_SPEED`, hors du dépôt, `vehicle` affiche `CITY_STOP_FIRST`. Véhicule vide, avec un autre à conduire (`_start_return`) : +20 s (`RETURN_BONUS`), bannière `CITY_RETURN`, puis retour au parking (`DEPOT`) ; Gordon à pied doit remonter (le pare-chocs ne donne plus rien) ; arrivé au volant à moins de `DEPOT_REACH`, le suivant est pris aussitôt, sans appui. La flèche montre alors le dépôt. Dernier véhicule : ni bonus ni retour, bilan. Abandon ou saisie : pas de bonus.
- Lancer du volant (`throw_parcel`, `_update_flight`, touche `throw`) : client du véhicule conduit à moins de `THROW_RANGE` 70, vitesse sous `THROW_SPEED_MAX` 60 % de la pointe, colis normal ou doré (`can_throw` ; fragile et géant à pied : anneau rouge et double). Vol `THROW_TIME` 0,35 s, écart au hasard dans un rayon `throw_spread` (distance / 70 × 16 + part de vitesse × 28). `throw_result` : ≤ 10 px pourboire 15, ≤ 24 px livré pourboire 5 (× difficulté), au-delà raté : le colis reste au sol `THROW_RETURN` 1,5 s puis revient (il ne quitte jamais `boxes`). Un seul vol à la fois ; fin de tournée, saisie ou changement de véhicule l'annulent. Pourboires (`_stage_tips`) en ligne au bilan, annulés avec le CA de la tournée. `kind` vient de `delivery_fleet` (NORMAL si absent).
- Carte de choix (`open_map`, `DestinationPicker`) : à `_activate` (chaque véhicule, la bannière attend le choix) et `MAP_DELAY` 0,6 s après chaque livraison s'il reste des colis (`_update_map_wait`, attend la fin du vol d'un colis lancé) ; jamais au retour au dépôt, ni partie finie ou arrestation. Pendant le choix (`_choosing`, pas de pause de l'arbre) : chrono, circulation, conduite, marche et effets 3D figés, moteur coupé, vitesse gardée, seule la pause au tactile. Après : l'appui du choix ne livre, ne lance et ne rouvre rien. `_close_map` (fin, amende, sortie, véhicule suivant) ferme et annule. `map_enabled` faux (tests, outils) : aucune carte.
- Flèche (`City/GpsHud.gd`, `_refresh_gps`, `gps_target`) : permanente, au bord du véhicule (à pied : de Gordon), en ligne droite vers le client choisi (`_destination`, remis à -1 à chaque livraison et véhicule), sinon le plus proche par les rues ; au retour, le dépôt. Distance par les rues (4 px = 1 m). Cachée pendant le choix. La distance est posée au-delà de la pointe selon sa taille réelle (`GpsHud._place`), flèche et distance bornées ensemble à l’écran, et au-dessus de l’aide du bas quand elle est visible (`GpsHud.hint`). La touche `gps` (`use_gps`) rouvre la carte ; livrer un autre client que le choisi reste permis.
- Chute du scooter (`_on_crash` → `_fall_off`, `_update_fall`) : tout choc compté comme tel (mur au-delà de `CRASH_SPEED`, circulation, véhicule garé ; pas le mouton ni la casse) éjecte Gordon dans le sens de la marche d'avant le choc (`CityVehicle.last_motion`) ; le scooter reste couché. Glissade `FALL_SLIDE` 26 px en 0,4 s (arrêtée par les murs), à terre 0,9 s, se relève 0,4 s, sans commandes ; chrono et circulation continuent, la carte attend. Puis à pied : `vehicle` près du scooter (`BOARD_REACH`) pour remonter, aussi au dépôt ; aucun colis à y prendre ; la flèche le montre (`CITY_REMOUNT`). Feu grillé à la même image : amende, pas de chute. Les autres véhicules ne tombent pas.
- Gordon à pied (`src/Actors/Players/CityGordon.gd`, `SPEED` 70, `RADIUS` 4, arrêté par les immeubles) : repoussé hors des carrosseries (`_keep_gordon_out`) ; la circulation s'arrête devant lui et laisse `REAR_SPACE` 24 derrière le véhicule arrêté. Caméra et flèche suivent `_player_pos`.
- Objectif : `GOAL_PERCENT` 90 % des colis (`required_boxes`). Raté (`_fail_stage`) : le CA de la tentative est annulé (amendes rendues) et un cœur est perdu ; s'il en reste, REJOUER (même flotte, le cœur reste perdu) ou MENU ; à 0, `save_score`, CONTINUER puis game over. Quitter en cours de tournée sans avoir atteint l'objectif l'annule aussi (`_cancel_revenue`).
- Transport et bonus vert au bilan réussi (`_settle_transport`) : règle dans COMMUN.md, « Flotte ». Le son moteur suit la clé `electric` du véhicule conduit.
- Bonus de temps (`time_bonus`, au bilan réussi) : tous les colis livrés, `TIME_BONUS` 1 CA par seconde entière restante, × facteur de difficulté.
- 3 feux grillés avec le même véhicule : `_bust` : amende `FINE` 60 retirée de `ca_delivered` (plancher 0), écran `Busted` court, puis `_after_bust` saisit le véhicule et ses colis non livrés et passe au suivant (ou fin de tournée).
- Feu grillé : texte, son `empty` et secousse (`_shake`), sans `crashed` (ni débris, ni son de choc, ni coup de zoom).
- La circulation s'arrête derrière le véhicule courant tant qu'il est à l'état `DRIVEN`, même temps écoulé (`blocks_car`).
- Abandonner un véhicule : maintenir `vehicle` 1 s à l'arrêt au dépôt (`_update_skip`, `SKIP_HOLD`, `SKIP_SPEED`). Au dépôt, l'aide affiche `CITY_SKIP_LOST` au lieu de `CITY_SKIP` si l'abandon rend l'objectif inatteignable (`skip_loses_goal`).

## Vie et casse (`CityLife.gd`, vue `View3D/CityLife3D.gd`)

- `OBJECTS` 18 poubelles et piles de cartons à `CURB` 42 px de l'axe des rues (sur le trottoir), tirées à chaque chargement ; rien près de la cour du dépôt, des balises de la tournée, des parkings, des raccourcis ni à moins de 80 px d'un carrefour. Sans collision : percutées au-dessus de `SKIP_SPEED` par le véhicule conduit, elles éclatent (`CityEffects.burst`, son `break`), vitesse × 0,92, +1 point × difficulté, `POINTS_MAX` 20 par tournée. Ligne `SUMMARY_SMASH` au bilan, annulée avec la tournée (`_stage_smash`).
- Mouton dès le niveau 2, toutes les 25 à 40 s : traverse la rue du véhicule, 150 px devant (`crossing_for`, jamais à moins de 70 px d'un carrefour, ni devant le dépôt ou une balise). Heurté au-dessus de `SHEEP_SLOW` 50 : il bondit, indemne, et coûte `SHEEP_FINE` 10 (une fois ; rendu si la tournée est annulée, avec les amendes). À vitesse lente et proche, ou au klaxon, il se sauve.
- Klaxon en ville : touche `throw` au volant quand aucun colis ne part (`_on_throw_key`).
- 2 raccourcis par ville (`shortcuts`) : droit à travers le parc et la place (mêmes pâtés que `VARIANTS` de `citySprites.py`, à changer ensemble), marqués par des chevrons.

## Géométrie

`CityLayout.gd` est la seule source en jeu : `GRID` 4, `CELL` 400, `MARGIN` 84, monde de 1368 (pâtés de 328 px), `DEPOT` (216, 1216), cour `DEPOT_YARD` (112×112, sans client), `CUSTOMER_OFFSET` (120, 44). `door(idx)` : porte d'un carrefour, vers l'ouest dans la dernière colonne ; `_customer_pos` ajoute les autres places et écarte celles hors du monde. `ROAD_W` 72 et `ZOOM` 5/3 sont dans City.gd.

**Caméra et ambiance.** Le zoom va de `ZOOM` (à l'arrêt) à `ZOOM_FAR` 1.25 (à `ZOOM_SPEED` 160), avec un coup de 4 % au choc (`_update_zoom`) : lire `_camera.zoom.x`, jamais `ZOOM`, pour passer du monde à l'écran. L'heure suit `GlobalGame.level` (`City3D.apply_daylight`, `LEVEL_HOURS` : jour, nuit, fin d'après-midi, nuit, puis on recommence) ; fenêtres allumées par l'uniform `night` de `ps1.gdshader`. Feux, clients et HUD ne sont pas teintés.

## Générateurs

`tools/citySprites.py` reprend **les mêmes mesures** que `CityLayout.gd` : changer les deux ensemble. À lancer dans cet ordre :

1. `nix develop --command python3 tools/citySprites.py` (argument `police` = police.png seul) : décor 2D et `CityDecor.tscn` (les collisions). Il **écrase `CityDecor.tscn`** : vérifier d'abord qu'il redonne l'existant, sinon les retouches faites dans l'éditeur sont perdues.
2. `nix develop --command python3 tools/city3dSprites.py` : textures et `CityBlocks.gd` de `View3D/`.

Ville jouée : `CityVariant.index(level)` = `(level - 1) % 3` (niveau 1 = ville d'origine, 4 = 1). `City._load_city` instancie le décor (nœud `Decor`, plus dans `City.tscn`) et lit les parkings ; `City3D._ready` pose sol, toits, immeubles, mobilier et parkings de la même ville. Tout accès aux données passe par `CityVariant` (jamais `CityBlocks.` en direct).

Autres villes : mêmes deux commandes avec `--variant 1` ou `2` (sorties dans `City/Variant<n>/`, graine et places des parcs, places et parkings dans `VARIANTS` ; rues, dépôt, entrepôt et `CityLayout.gd` inchangés). Après le premier import, garder `detect_3d/compress_to=0` dans les `.import` de leurs `ground.png` et `roofs.png`, comme dans `View3D/`.
3. `tools/blender/run.sh` (`props.py`, Blender flatpak) : `.glb` du mobilier. Puis `godot --headless --import`.
4. `nix develop --command python3 tools/cityGordonSprites.py` (indépendant) : `Actors/Players/Gordon/city-walk.png`, Gordon à pied vu de dessus, et `city-scooter.png` (48×48 : au guidon, à terre, se relève). Puis `godot --headless --import`.

## Vue 3D (`City/View3D/`)

La simulation reste en 2D ; `Decor`, `Traffic` et `Vehicles` sont invisibles, la `Camera2D` (désactivée) ne sert que de point visé. `City3D.sync` recopie à chaque tick les véhicules et la caméra, dans `Viewport` affiché par `View3D/Screen`. Tous les véhicules (conduit, garés, circulation, parkings) sont des sprites plats `ActorSprite3D` (`sprite.gdshader`), à `HEIGHT` 2 pour rester sur leur collision, sans contour, avec une ombre au sol vers le bas à droite (opacité 0,5) d'autant plus longue que le véhicule est haut (`SHADOW_LENGTHS` : scooter 2, voitures 3, camions 4,5 et 5,5 px), avec la caméra verticale en perspective (`fov` 60, 1 unité 3D = 1 px du monde ; rendu 720×405 agrandi ×2). Les voitures de parking viennent de la constante `PARKED` de la ville jouée (nœud `Parked`), elles ne sont plus peintes dans `ground.png`. `VehicleModel3D`, `outline.gdshader` et `tools/blender/vehicles.py` sont inutilisés (conservés). `TrafficLights3D` suit `City.light_state` : un feu par arrivée, avec bande à la couleur du feu sur la ligne d'arrêt de la seule voie d'arrivée (rappel pâle derrière) et, à l'américaine, un boîtier horizontal suspendu au-dessus de la voie d'arrivée (rouge, orange, vert de gauche à droite pour le conducteur), tourné vers le conducteur (incliné de `TILT` 42° ; plus droit, la caméra verticale ne verrait plus les lampes), avec épaisseur, visières et faisceau de la lampe allumée vers les véhicules (`beam`), à `ARM_BACK` (42 px) avant le centre, au bout d'une potence dont le poteau est planté sur le trottoir à droite (`POLE_SIDE` 44), avec ombre au sol ; `GordonSprite3D` recopie Gordon à pied, vu à la verticale comme dans GTA 1 (planche `Gordon/city-walk.png` : 48×48, 4 images de marche, ligne 2 les bras tendus ; échelle 1/3, hauteur 3, tourné vers `CityGordon.heading`, carton devant lui s'il porte) et `City3D` pose une flèche au pare-chocs arrière quand il a les mains vides ; Le scooter du joueur est un `ScooterSprite3D` : Gordon (image 0, hauteur 3) assis dessus quand il le conduit ; `CityVehicle.fallen` le remplace par le profil couché (`fallen_texture_of`, `FALLEN_REGION`), sans phares ni feux stop, flèche arrière au-dessus de lui ; `CityGordon.pose` (THROWN, DOWN, RISING) choisit l'image à terre. `CustomerMarker3D` (anneau et flèche avant la livraison, carton et coche après) suit `visible` et `done` des `CustomerMarker`, invisibles (ils ne portent que la position et `done`). Petites textures générées par `tools/city3dSprites.py`. `CityProps` pose arbres et mobilier (`tools/blender/props.py`) en un `MultiMesh` par type depuis `TREES` et `FURNITURE` de la ville jouée, sans collision, bancs et lampadaires tournés vers la rue ; halos des lampadaires selon `night`. Aucun objet à moins de `POLE_CLEARANCE` (24 px) d'un poteau de feu (`TrafficLights3D.pole_spots`) : il est omis. La couleur des sommets est affichée telle quelle (pas de conversion linéaire). Le canevas n'est pas décalé : tout élément d'écran passe par `_to_screen`.
**Effets** (`CityEffects`, véhicule conduit seul, affichage seul) : traces (`SKID_MAX` 200 segments recyclés, si `slip` > 0,25 ou frein à main au-dessus de 40), fumée (départ, frein à main), 8 débris au choc (couleur de la carrosserie), feux stop, phares au sol (un seul faisceau, élargi selon le véhicule) quand `night` > 0. Réserves fixes en `MultiMesh`, avancées par `City3D._physics_process` (figées à l'arrestation), effacées au signal `City.vehicle_activated` ; choc par `City.crashed`, point de contact déduit de `knock` (`CityVehicle.contact_point`). Dommages : bosses (`CityVehicle.dents`, 8 au plus, rayon 2 à 5 px, dessinées par `sprite.gdshader` via `ActorSprite3D._show_dents` ; profil du scooter couché intact), fumée du capot sous 50 de vie, plus dense sous 25, noire à 0 (`_damage_smoke`), deux salves de débris à la destruction (signal `City.wrecked`).
Captures : `godot --path . -s tools/city_shots.gd -- <dossier>`. Textures vues en 3D : `detect_3d/compress_to=0`.

## Conduite (`CityVehicle.gd`, valeurs dans `GlobalGame.VEHICLES`)

| Type | accel | top_speed | turn | steer_rate | grip | brake | crash_keep | fragility |
|---|---|---|---|---|---|---|---|---|
| truck_big | 45 | 90 | 2,4 | 3,5 | 7 | 140 | 0,6 | 0,5 |
| truck_med | 80 | 115 | 3,1 | 5 | 9 | 200 | 0,45 | 0,7 |
| car | 120 | 160 | 4,0 | 7 | 11 | 260 | 0,3 | 1,0 |
| ecar (boutique) | 165 | 145 | 4,0 | 7 | 11 | 260 | 0,28 | 1,1 |
| scooter | 200 | 130 | 4,8 | 10 | 15 | 300 | 0,1 | 1,6 |

- Fonctions : `drive`, `_turn`, `_advance`, `_scrape`, `rebound`, `bump`, `take_crash`, `park`, `leave`.
- Réglages : `TURN_SPEED`, `FAST_TURN`, `STEER_RETURN`, `HANDBRAKE_*`, `KNOCK_*`, `SCRAPE_*`.
- Sprites `Vehicle/<dir>/<dir>_idle_up.png` dessinés à la main (sources en aplats dans `tools/vehicles/`), modelés par `tools/vehicleShading.py` (à relancer avant `ecar` et `traffic`), affichés à `SPRITE_SCALE` 1/3.

## Chocs entre véhicules

- Dommages : chaque choc compté (mur au-delà de `CRASH_SPEED`, circulation, véhicule garé ; un seul par `CRASH_COOLDOWN` ; ni mouton, ni casse, ni feu rouge) retire `impact * DAMAGE_RATIO (0,15) * fragility` de `health` (`HEALTH_MAX` 100 ; `CityVehicle.take_damage`, `City._on_crash`, signal `damaged`). Pas de réparation. À zéro (`_wreck`, `_update_wreck`) : `WRECK_DELAY` 1,5 s sans commandes (chrono et circulation continuent), bannière `CITY_WRECKED`, scooter couché, colis non livrés perdus, sans amende, puis `_next_vehicle`. La saisie l'emporte sur la casse, la casse sur la chute.

- Murs : capsule du `CharacterBody2D`. Entre véhicules : carrosserie affichée, rectangle aux coins coupés (`body_half`, `body_outline`, `BODY_CHAMFER` 2) et axes séparateurs (`_contact`).
- Seul le véhicule conduit heurte : circulation, véhicules garés au dépôt, voitures de parking (`PARKED` de la ville jouée, comptées comme au dépôt). La circulation reste dans les rues et ne croise aucun parking.
- Police (`Busted`) : `police.png` dérivée de la voiture (2 images de 54×80, gyrophare), à la taille de `body_half("car")`, arrêtée à 3 px de la carrosserie.

## Feux et circulation

- Feux à 6 carrefours sur 16 (`CityLayout.has_lights` : un sur deux, aucun aux coins ; repris par `tools/citySprites.py`).
- Cycle `LIGHT_CYCLE` 8 s, orange 1,2 s. `traffic_count` : 6 voitures au niveau 1, +1 par niveau, 12 max (`TRAFFIC_MAX`) (`TrafficCar` : voie à 18 px du centre, un carrefour de départ différent chacune).
- Vitesse `speed` progressive (`ACCEL` 60, `BRAKE` 120, plafond `SPEED` 55), lue par `_collide_vehicles`.
- Orange ou rouge : arrêt à `STOP_LINE` 66 si possible avant `STOP_MIN` 52, sinon elle passe.
- File : `FOLLOW_GAP` 10 px derrière la précédente (`_free_behind_leader`).
- Carrefour : réservé à l'approche (`holding`) ; pas d'entrée si une trajectoire réservée coupe la sienne (`paths_cross`) ou si la sortie est encombrée (`_may_enter`).
- Anti-blocage : après `PATIENCE` 6 s hors feu rouge elle passe, jusqu'au carrefour dégagé. Jamais à travers une file arrêtée par le joueur (`held`).
- Une voiture n'existe pour les autres qu'après son premier `advance` (`_rolling`).
- `Ui.rising_text` borne x à la largeur de l'écran : ne pas lui passer une position du monde, convertir par `_to_screen`.

## Où est quoi dans `City.gd`

| Sujet | Fonctions |
|---|---|
| Construction | `_build_vehicles`, `_build_customers`, `_spawn_traffic`, `_build_skip_bar` |
| Feux | `light_green_for`, `light_state`, `intersection_at`, `_in_crossing`, `_check_red_light`, `_red_light_fault`, `_bust`, `_after_bust` |
| Carte et flèche | `open_map`, `_on_destination`, `_close_map`, `_update_map_wait`, `use_gps`, `_update_gps`, `gps_target`, `_refresh_gps` |
| Lancer | `can_throw`, `throw_result`, `throw_spread`, `_throw_target`, `throw_parcel`, `_update_flight` |
| À pied | `interact`, `use_vehicle`, `_get_out`, `_get_in`, `_deliver`, `_start_return`, `_keep_gordon_out`, `_player_pos`, `_rear_point`, `_beside` |
| Chute du scooter | `_on_crash`, `_fall_off`, `_update_fall` |
| Collisions | `_collide_vehicles`, `_collide_with`, `_contact`, `blocks_car`, `_on_crash` |
| Caméra | `_clamp_view`, `_to_screen`, `_snap_camera`, `_update_camera` |
| HUD | `_refresh_hud`, `_update_timer_hud`, `_tick_alert`, `_banner`, `_refresh_hint` |
| Bilan | `_show_summary`, `summary_notes`, `delivered_boxes`, `required_boxes` |

HUD en trois panneaux de 38 px (`City.tscn` : `VehiclePanel`, `GoalPanel` centré par `Ui.keep_between`, `InfoPanel`) ; `VehiclePanel` porte les feux (`%RedLights`) et la jauge de vie du véhicule (`%HealthBar`, `PixelBar` : verte, orange à 60 `HEALTH_WORN`, rouge clignotante à 30 `HEALTH_LOW` ; `health_color`, `_update_health_hud`) ; l'aide du bas (`Hint`) a un fond ajusté au texte.

Annexes : `Busted` (arrestation), `RedLightLives` (feux restants), `CustomerMarker` (position et état du client), `TrafficLights` (couleurs des feux).
Ordre des véhicules : `src/UI/Controls/DriveOrderPicker.gd` (signal `order_confirmed`). Tactile : `DRIVE_BUTTONS`, `WALK_BUTTONS` (à pied, avec joystick ; un seul actif, `_use_touch`), `PICKER_BUTTONS`.
