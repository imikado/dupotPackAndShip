# Stage 3 : la ville

Scène et règles : `src/Levels/City.tscn` / `City.gd`. Véhicule : `src/Actors/Props/CityVehicle.gd`. Annexes : `src/Levels/City/`. Tests : `city`.

## Déroulé

`_ready` → `_open_picker` (ordre des véhicules) → `start_stage(order)` → `_activate(rank)` → conduite, puis à pied (`interact`, `_deliver`) → `_next_vehicle` → `_end_stage` ou `_time_up` → bilan → `_next_cycle` (niveau +1), ou `_fail_stage` → `_retry_stage`.

- Les véhicules se conduisent un par un, sous un chrono partagé de 30 s × colis, plus le temps restant du quai (`stage_duration`). Pas de GPS.
- Livraison à pied, tout par l'action (`interact`, un appui = une chose, détecté par `_action_was_down`) : descendre (à l'arrêt, `SKIP_SPEED`, hors du dépôt), prendre un colis au pare-chocs arrière (`REAR_REACH` 16, un seul à la fois, le même geste le remet), le poser au repère (`DROP_REACH` 16 ; sur un repère déjà livré, message `CITY_ALREADY_DELIVERED` et le colis reste en main, le pare-chocs passant avant), remonter près de la carrosserie (`BOARD_REACH` 14). Véhicule vide : au suivant, sans remonter.
- Gordon à pied (`src/Actors/Players/CityGordon.gd`, `SPEED` 70, `RADIUS` 4, arrêté par les immeubles) : repoussé hors des carrosseries (`_keep_gordon_out`) ; la circulation s'arrête devant lui et laisse `REAR_SPACE` 24 derrière le véhicule arrêté. Caméra et mini-carte suivent `_player_pos`.
- Objectif : `GOAL_PERCENT` 90 % des colis (`required_boxes`). Raté : on rejoue avec la même flotte, le CA de la tentative est annulé.
- 3 feux grillés avec le même véhicule : `_bust`, fin de partie.
- Abandonner un véhicule : maintenir action 1 s à l'arrêt au dépôt (`_update_skip`, `SKIP_HOLD`, `SKIP_SPEED`).

## Géométrie

`CityLayout.gd` est la seule source en jeu : `GRID` 4, `CELL` 400, `MARGIN` 84, monde de 1368 (pâtés de 328 px), `DEPOT` (216, 1216), cour `DEPOT_YARD` (112×112, sans client), `CUSTOMER_OFFSET` (120, 44). `door(idx)` : porte d'un carrefour, vers l'ouest dans la dernière colonne ; `_customer_pos` ajoute les autres places et écarte celles hors du monde. `ROAD_W` 72 et `ZOOM` 5/3 sont dans City.gd.

**Caméra et ambiance.** Le zoom va de `ZOOM` (à l'arrêt) à `ZOOM_FAR` 1.25 (à `ZOOM_SPEED` 160), avec un coup de 4 % au choc (`_update_zoom`) : lire `_camera.zoom.x`, jamais `ZOOM`, pour passer du monde à l'écran. L'heure suit `GlobalGame.level` (`City3D.apply_daylight`, cycle de 4) ; fenêtres allumées par l'uniform `night` de `ps1.gdshader`. Feux, clients et HUD ne sont pas teintés.

## Générateurs

`tools/citySprites.py` reprend **les mêmes mesures** que `CityLayout.gd` : changer les deux ensemble. À lancer dans cet ordre :

1. `nix develop --command python3 tools/citySprites.py` (argument `police` = police.png seul) : décor 2D et `CityDecor.tscn` (les collisions). Il **écrase `CityDecor.tscn`** : vérifier d'abord qu'il redonne l'existant, sinon les retouches faites dans l'éditeur sont perdues.
2. `nix develop --command python3 tools/city3dSprites.py` : textures et `CityBlocks.gd` de `View3D/`.
3. `tools/blender/run.sh` (`props.py`, Blender flatpak) : `.glb` du mobilier. Puis `godot --headless --import`.
4. `nix develop --command python3 tools/cityGordonSprites.py` (indépendant) : `Actors/Players/Gordon/city-walk.png`, Gordon à pied vu de dessus. Puis `godot --headless --import`.

## Vue 3D (`City/View3D/`)

La simulation reste en 2D ; `Decor`, `Traffic` et `Vehicles` sont invisibles, la `Camera2D` (désactivée) ne sert que de point visé. `City3D.sync` recopie à chaque tick les véhicules et la caméra, dans `Viewport` affiché par `View3D/Screen`. Tous les véhicules (conduit, garés, circulation, parkings) sont des sprites plats `ActorSprite3D` (`sprite.gdshader`), à `HEIGHT` 2 pour rester sur leur collision, sans contour, avec la caméra verticale en perspective (`fov` 60, 1 unité 3D = 1 px du monde ; rendu 720×405 agrandi ×2). Les voitures de parking viennent de `CityBlocks.PARKED` (nœud `Parked`), elles ne sont plus peintes dans `ground.png`. `VehicleModel3D`, `outline.gdshader` et `tools/blender/vehicles.py` sont inutilisés (conservés). `TrafficLights3D` suit `City.light_state` : un feu par arrivée, avec bande à la couleur du feu sur la ligne d'arrêt de la seule voie d'arrivée (rappel pâle derrière) et boîtier couché face au ciel sur le trottoir à droite, rouge au plus loin du conducteur ; `GordonSprite3D` recopie Gordon à pied, vu à la verticale comme dans GTA 1 (planche `Gordon/city-walk.png` : 48×48, 4 images de marche, ligne 2 les bras tendus ; échelle 1/3, hauteur 3, tourné vers `CityGordon.heading`, carton devant lui s'il porte) et `City3D` pose une flèche au pare-chocs arrière quand il a les mains vides ; `CustomerMarker3D` (anneau et flèche avant la livraison, carton et coche après) suit `visible` et `done` des `CustomerMarker`, invisibles (ils ne portent que la position et `done`). Petites textures générées par `tools/city3dSprites.py`. `CityProps` pose arbres et mobilier (`tools/blender/props.py`) en un `MultiMesh` par type depuis `CityBlocks.TREES` et `FURNITURE`, sans collision, bancs et lampadaires tournés vers la rue ; halos des lampadaires selon `night`. Aucun objet à moins de `CASING_CLEARANCE` (24 px) d'un boîtier de feu (`TrafficLights3D.casing_spots`) : il est omis. La couleur des sommets est affichée telle quelle (pas de conversion linéaire). Le canevas n'est pas décalé : tout élément d'écran passe par `_to_screen`.
**Effets** (`CityEffects`, véhicule conduit seul, affichage seul) : traces (`SKID_MAX` 200 segments recyclés, si `slip` > 0,25 ou frein à main au-dessus de 40), fumée (départ, frein à main), 8 débris au choc (couleur de la carrosserie), feux stop, phares au sol quand `night` > 0. Réserves fixes en `MultiMesh`, avancées par `City3D._physics_process` (figées à l'arrestation), effacées au signal `City.vehicle_activated` ; choc par `City.crashed`, point de contact déduit de `knock`.
Captures : `godot --path . -s tools/city_shots.gd -- <dossier>`. Textures vues en 3D : `detect_3d/compress_to=0`.

## Conduite (`CityVehicle.gd`, valeurs dans `GlobalGame.VEHICLES`)

| Type | accel | top_speed | turn | steer_rate | grip | brake | crash_keep |
|---|---|---|---|---|---|---|---|
| truck_big | 45 | 90 | 2,4 | 3,5 | 7 | 140 | 0,6 |
| truck_med | 80 | 115 | 3,1 | 5 | 9 | 200 | 0,45 |
| car | 120 | 160 | 4,0 | 7 | 11 | 260 | 0,3 |
| scooter | 200 | 130 | 4,8 | 10 | 15 | 300 | 0,1 |

- Fonctions : `drive`, `_turn`, `_advance`, `_scrape`, `rebound`, `bump`, `take_crash`, `park`, `leave`.
- Réglages : `TURN_SPEED`, `FAST_TURN`, `STEER_RETURN`, `HANDBRAKE_*`, `KNOCK_*`, `SCRAPE_*`.
- Sprites `Vehicle/<dir>/<dir>_idle_up.png` dessinés à la main, affichés à `SPRITE_SCALE` 1/3.

## Chocs entre véhicules

- Murs : capsule du `CharacterBody2D`. Entre véhicules : carrosserie affichée, rectangle aux coins coupés (`body_half`, `body_outline`, `BODY_CHAMFER` 2) et axes séparateurs (`_contact`).
- Seul le véhicule conduit heurte : circulation, véhicules garés au dépôt, voitures de parking (`CityBlocks.PARKED`, comptées comme au dépôt). La circulation reste dans les rues et ne croise aucun parking.
- Police (`Busted`) : à la taille de `body_half("car")`, arrêtée à 3 px de la carrosserie.

## Feux et circulation

- Feux à 6 carrefours sur 16 (`CityLayout.has_lights` : un sur deux, aucun aux coins ; repris par `tools/citySprites.py`).
- Cycle `LIGHT_CYCLE` 8 s, orange 1,2 s. `TRAFFIC_COUNT` 10 voitures (`TrafficCar` : voie à 18 px du centre, un carrefour de départ différent chacune).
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
| Construction | `_build_vehicles`, `_build_customers`, `_spawn_traffic`, `_build_minimap`, `_build_skip_bar` |
| Feux | `light_green_for`, `light_state`, `intersection_at`, `_in_crossing`, `_check_red_light`, `_red_light_fault`, `_bust` |
| À pied | `interact`, `_get_out`, `_get_in`, `_deliver`, `_keep_gordon_out`, `_player_pos`, `_rear_point` |
| Collisions | `_collide_vehicles`, `_collide_with`, `_contact`, `blocks_car`, `_on_crash` |
| Caméra | `_clamp_view`, `_to_screen`, `_snap_camera`, `_update_camera`, `_fade_minimap` |
| HUD | `_refresh_minimap`, `_refresh_hud`, `_update_timer_hud`, `_tick_alert`, `_banner`, `_refresh_hint` |
| Bilan | `_show_summary`, `summary_notes`, `delivered_boxes`, `required_boxes` |

Annexes : `Busted` (arrestation), `RedLightLives` (feux restants), `CustomerMarker` (position et état du client), `TrafficLights` (couleurs des feux).
Ordre des véhicules : `src/UI/Controls/DriveOrderPicker.gd` (signal `order_confirmed`). Tactile : `DRIVE_BUTTONS`, `WALK_BUTTONS` (à pied, avec joystick ; un seul actif, `_use_touch`), `PICKER_BUTTONS`.
