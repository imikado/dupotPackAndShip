# Stage 3 : la ville

Scène et règles : `src/Levels/City.tscn` / `City.gd`. Véhicule : `src/Actors/Props/CityVehicle.gd`. Annexes : `src/Levels/City/`. Tests : `city`.

## Déroulé

`_ready` → `_open_picker` (ordre des véhicules) → `start_stage(order)` → `_activate(rank)` → `_update_deliveries` → `_next_vehicle` → `_end_stage` ou `_time_up` → bilan → `_next_cycle` (niveau +1), ou `_fail_stage` → `_retry_stage`.

- Les véhicules se conduisent un par un, sous un chrono partagé de 20 s × colis (`stage_duration`). Pas de GPS.
- Livraison en passant près du client (`DELIVER_REACH` 64 + bonus du véhicule). Véhicule vide : au suivant.
- Objectif : `GOAL_PERCENT` 90 % des colis (`required_boxes`). Raté : on rejoue avec la même flotte, le CA de la tentative est annulé.
- 3 feux grillés avec le même véhicule : `_bust`, fin de partie.
- Abandonner un véhicule : maintenir action 1 s à l'arrêt au dépôt (`_update_skip`, `SKIP_HOLD`, `SKIP_SPEED`).

## Géométrie

`CityLayout.gd` est la seule source en jeu : `GRID` 6, `CELL` 184, `MARGIN` 84, monde de 1088, `DEPOT` (216, 936), `CUSTOMER_OFFSET` (68, 44). `ROAD_W` 72 et `ZOOM` 5/3 sont dans City.gd.

`tools/citySprites.py` reprend **les mêmes mesures** : changer les deux ensemble.
- Lancer : `nix develop --command python3 tools/citySprites.py` ; argument `police` = police.png seul.
- Il **écrase `CityDecor.tscn`** : vérifier d'abord qu'il redonne l'existant, sinon les retouches faites dans l'éditeur sont perdues.
- Des commentaires de City.gd citent `tools/buildCity.gd` : ce fichier n'existe pas, il s'agit de citySprites.py.

## Conduite (`CityVehicle.gd`, valeurs dans `GlobalGame.VEHICLES`)

| Type | accel | top_speed | turn | steer_rate | grip | brake | crash_keep | reach_bonus |
|---|---|---|---|---|---|---|---|---|
| truck_big | 45 | 90 | 2,4 | 3,5 | 7 | 140 | 0,6 | 0 |
| truck_med | 80 | 115 | 3,1 | 5 | 9 | 200 | 0,45 | 0 |
| car | 120 | 160 | 4,0 | 7 | 11 | 260 | 0,3 | 0 |
| scooter | 200 | 130 | 4,8 | 10 | 15 | 300 | 0,1 | 12 |

- Fonctions : `drive`, `_turn`, `_advance`, `_scrape`, `rebound`, `bump`, `take_crash`, `park`, `leave`, `reach_bonus`.
- Réglages : `TURN_SPEED`, `FAST_TURN`, `STEER_RETURN`, `HANDBRAKE_*`, `KNOCK_*`, `SCRAPE_*`.
- Sprites `Vehicle/<dir>/<dir>_idle_up.png` dessinés à la main, affichés à `SPRITE_SCALE` 1/3.

## Feux et circulation

- Cycle `LIGHT_CYCLE` 8 s, orange 1,2 s. `TRAFFIC_COUNT` 14 voitures (`TrafficCar` : vitesse 55, voie à 18 px du centre).
- Limites connues : les voitures ne ralentissent pas à l'orange et se traversent entre elles.
- `Ui.rising_text` borne x à la largeur de l'écran : ne pas lui passer une position du monde, convertir par `_to_screen`.

## Où est quoi dans `City.gd`

| Sujet | Fonctions |
|---|---|
| Construction | `_build_vehicles`, `_build_customers`, `_spawn_traffic`, `_build_minimap`, `_build_skip_bar` |
| Feux | `light_green_for`, `light_state`, `intersection_at`, `_in_crossing`, `_check_red_light`, `_red_light_fault`, `_bust` |
| Collisions | `_collide_vehicles`, `_collide_with`, `_contact`, `blocks_car`, `_on_crash` |
| Caméra | `_clamp_view`, `_to_screen`, `_snap_camera`, `_update_camera`, `_fade_minimap` |
| HUD | `_refresh_minimap`, `_refresh_hud`, `_update_timer_hud`, `_tick_alert`, `_banner`, `_refresh_hint` |
| Bilan | `_show_summary`, `summary_notes`, `delivered_boxes`, `required_boxes` |

Annexes : `Busted` (arrestation), `RedLightLives` (feux restants), `CustomerMarker` (client), `TrafficLights` (dessin des feux).
Ordre des véhicules : `src/UI/Controls/DriveOrderPicker.gd` (signal `order_confirmed`). Tactile : `DRIVE_BUTTONS`, `PICKER_BUTTONS`.
