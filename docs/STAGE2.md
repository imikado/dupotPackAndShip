# Stage 2 : le quai de chargement

Scène et règles : `src/Levels/LoadingDock.tscn` / `LoadingDock.gd`. Acteurs : `Vehicle`, `Forklift`, `Box`.
Tests : `loadingdock`, `vehicle`, `forklift`, `fleet`.

**À ne pas refaire** : le stage 2 est une scène dédiée. L'ancien design (« allée centrale » dans l'entrepôt) a été rejeté par l'utilisateur.

## Déroulé

FleetPicker (à la fin du stage 1) → `_ready` → `_begin` → `_update_load` → `_end_load_stage` → bilan → `_next_cycle` → City.

- Chrono (`stage_duration`) : (`TIME_BASE` 8 s + colis × `time_per_box(niveau)`, soit 12 s par colis au niveau 1, −0,5 s par niveau, plancher 9 s) × temps de la difficulté, 0 sans colis ; l'option de durée ne s'applique pas. Un `tick` par seconde sous 10 s.
- Fin : chrono à 0, tout chargé, ou flotte épuisée. Le temps restant ne rapporte pas d'argent (voir plus bas).
- Les bonus de quai (`_bonus`, ligne « BONUS QUAI ») s'ajoutent à `ca_delivered` à la fin du stage, même si des colis sont perdus.
- Aucun colis chargé (`_has_deliveries` faux) : pas de ville, retour à l'entrepôt au même niveau.

## Repères et règles

- **Quai dézoomé** : monde `WORLD` 720×405, caméra à `ZOOM` 2/3 centrée en (360, 202.5) ; `SCREEN` 480×270 ne sert qu'au HUD. `WALL_H` 60. `FORK_START` (360, 240), Gordon (360, 300), `SORT_SLOTS` y 340, `EVENT_AREA` Rect2(170, 110, 380, 210).
- **Textes du monde** : illisibles au zoom 2/3. Ils vont dans la couche `Texts` (`layer` 5, `_to_screen`) ; ceux enfants d'un nœud du monde (étiquette de `Vehicle.set_text_scale`, `SortZone.text_scale`) sont à l'échelle 1 / `ZOOM`.
- **File** à gauche (`RackColumn`, solide, triée en y) : FIFO, tête en bas. `RACK_X` 24, `HEAD_Y` 360 (sous la mini-carte, jusqu'au bord gauche), pas de 12, 8 colis visibles.
- **Colis en main** : dans les pattes de Gordon (`Gordon.get_hold_point`, mêmes poses que `HOLD_POSES`), à `CARRY_SCALE` 0,5 ; la position reste au sol à ±0,5 px de Gordon (tri en Y : derrière lui de dos), `Box.hold` décale le dessin et ajoute les pattes, `Box.put_down` et `_release_carried` rétablissent tout. La barre express est au-dessus de sa tête.
- **Tailles** : au quai, Gordon (racine du nœud) et tous les colis (sauf en main) sont à `SMALL_SCALE` 0,75 (conducteur du chariot aussi) ; file au pas `RACK_STEP` 12, pile des fourches 7 px par colis. Chariot, véhicules et stage 1 inchangés. Ne pas faire `Ui.pop` sur un `Box` au quai (retour à l'échelle 1) : `_pop_box`.
- **Véhicules** à droite : `COLUMN_X` 644, `COL_GAP` 24, `COL_TOP` 100, `COL_BOTTOM` 372. Ils entrent en marche arrière depuis la droite et se chargent par leur zone de charge. Chaque scène a une ombre `Shadow` (`PixelEllipse`, avant `Sprite`) décalée vers la droite et le bas (lumière en haut à gauche).
- Véhicule plein : il part, la colonne se resserre et le suivant entre. Si sa place est occupée par Gordon ou le chariot, il attend (« LIBERE LA PLACE »).
- **Lancer** (`throw`, `_on_throw_key`) : à pied avec un colis, Gordon charge la jauge (`Gordon.holds_load`) puis lance (`_throw_box`, vol `THROW_TIME` 0,35 s). L'arrivée est jugée à l'atterrissage (`_land_box`) : sur le sprite d'un véhicule garé et non plein (marge `CATCH_MARGIN` 8), chargé comme à la main (`_after_load`), `THROW_BONUS` 5 CA si le lancer dépasse 60 % de `THROW_MAX`. Sinon au sol (`_floor_boxes`), dans les murs et à gauche de `FLOOR_MAX_X` 560 (jamais sous un véhicule), repris à pied (action `pickup`, portée `SORT_REACH`) ; il empêche la fin « tout chargé » et compte comme perdu. Fragile tombé au sol : brisé, perdu. Géant : lancer refusé (`DOCK_TOO_HEAVY`). Un colis en vol retient la fin « tout chargé » ; si le stage finit, il atterrit aussitôt.
- **Klaxon** (`throw` mains vides ou au volant, `_honk`) : fait partir le véhicule de la zone de charge (à pied) ou touché par le chariot (au volant) sans attendre le plein. Vide : refusé (`DOCK_HONK_EMPTY`). Aucun bonus (ni tournée groupée, ni pressé). Le son est le klaxon équipé (boutique). Quand un véhicule chargé est à portée, l'aide remplace les déplacements par `HINT_HONK`.
- **Adresses** : retirées à l'arrivée au quai (`CityLayout.draw_addresses`), dans 2 quartiers jusqu'à 8 colis (`CityLayout.FEW_BOXES`), 3 au-delà ; distinctes tant que ces quartiers ont un carrefour libre.
- **Tournée groupée** (`route_bonus`) : au départ d'un véhicule **plein**, si au moins 2 colis et les 2/3 du chargement vont dans le même quartier (ville coupée en 4, `CityLayout.quarter`) : `ROUTE_BONUS` 10 CA × colis groupés, doublé si tous y vont.
- **Zone de tri** : 3 places au sol non solides (`SORT_SLOTS`, dessin `Dock/SortZone.gd`, nommée `DOCK_SET_ASIDE` sous les places) pour poser et reprendre un colis, à pied ou au volant. Ouverte à tous les niveaux. Un colis resté au sol empêche la fin « tout chargé » et compte comme perdu.
- **Consignes** (`TIPS`, `_tip_done`, composant `UI/TipLine.gd`) : une ligne 8 px sous le bandeau (`TIP_RECT`). Niveau 1 : prendre à la main, charger à la main, monter dans le chariot, vider les fourches, mettre de côté ; niveau 2 (`ASIDE_TIP_LEVEL`) : mettre de côté seulement (clés `DOCK_TIP_*`). Chaque geste valide la sienne, même fait en avance ; puis plus rien.
- **File des véhicules** dehors : bande sous le panneau NIVEAU, sans passer dessous (`Dock/FleetQueue.gd`).
- **Chariot élévateur** (`Forklift`, 3 colis, `FORK_BODY_H` 24). À pied, mains vides, action à portée : Gordon monte (`_driving`, caché et gelé, sa position suit le chariot). Conduite aux touches de déplacement : `FORK_SPEED` 120 (× `BOOST_FACTOR` au café), `FORK_ACCEL` 200, `FORK_BRAKE` 500 sans direction, `FORK_SLIP_ACCEL` 90 dans une flaque (accélération et freinage) ; collision axe par axe. Au volant, les pots crachent des bulles de savon (`Forklift.puff`, débit `BUBBLE_RATE_IDLE` 2 à `BUBBLE_RATE_MAX` 14 par s selon l'allure, `MAX_BUBBLES` 40, `Forklift/SoapBubble.gd`) ; bouffée au démarrage (`burst`).
- **Chariot solide** à l'arrêt (`Body` de `Forklift.tscn`, `SOLID_RECT` 40×26 de profil, `SOLID_RECT_VERTICAL` 26×30 de dos ou de face, fourches comprises, seul le haut de la cage reste franchissable ; `solid_rect()` en coordonnées du parent ; `set_solid`) : non solide au volant. `_free_fork` passe avant `_free_gordon`, qui écarte Gordon de cette emprise et ne pose pas le chariot sur lui. En conduite, l'emprise face aux véhicules et à la file reste `Rect2(-12, -20, 24, 20)`.
- **Sens** (`heading`, `set_heading`) : suit l'entrée du joueur (axe dominant ; en diagonale l'axe reste, `TURN_BIAS`). Sprites `forklift.png` (profil), `-up` (dos), `-down` (face), conducteur assorti ; pile derrière l'engin quand il monte, devant sinon. On descend à l'opposé des fourches. Look excentrique : roues énormes, gros pots d'échappement chromés, carrosserie violette à flammes.
- **Portée** (`_near_fork`) : `FORK_REACH` 14 depuis le bord de l'emprise, pour monter comme pour charger. Colis en main, l'ordre est véhicule, chariot (`fork_put` : le colis passe sur les fourches, refus plein ou fragile au sommet, express perdu), place de tri.
- **Au volant**, action : vide les fourches dans un véhicule touché (le plus proche), sinon prend la tête de file à moins de `FORK_TAKE_REACH` 36 (pas d'express), sinon la place de tri la plus proche à moins de `FORK_SORT_REACH` 26 : occupée, le colis revient sur les fourches (`fork_pick`, refus plein ou fragile au sommet) ; libre, le colis du sommet s'y pose (`fork_drop`), un par appui. Dash : descendre ; la fin du stage fait aussi descendre. La mini-carte montre le colis du sommet.
- **Mini-carte** : adresse du colis porté en or clignotant ; colis chargés en points à la couleur du véhicule. Ni la file ni les colis posés n'y sont dessinés, exprès : c'est un jeu de mémoire. Deux traits séparent les quartiers (`show_quarters`).
- Gordon ne dashe pas (`Gordon.dash_enabled` faux). Choc contre un véhicule ou la file à plus de `CRASH_SPEED` 105 (les murs n'abîment rien) : chaque colis fragile à bord perd la moitié de son CA, une fois. Tactile `DOCK_BUTTONS`.
- **Colis spéciaux** (`Box.kind`, niveaux réglés par le stage 1) : doré = express (`EXPRESS_BONUS` 25 si chargé dans un véhicule en moins de 6 s, un passage au sol ou au chariot l'annule) ; fragile = rien ne se pose dessus sur le chariot (`blocks_stack`) ; géant = porté à la main, Gordon à 65 % (`carry_factor`).
- **Véhicule pressé** : dès le niveau 3, 35 % pour 2 places ou plus, un seul à la fois ; 9 s par place une fois garé. Plein à temps : `HURRY_BONUS` 8 CA × places.
- **Évènements** dès `EVENT_LEVEL` : premier à 12 s puis toutes les 18 à 28 s, café, horloge (+10 s) ou flaque au milieu du quai (`EVENT_AREA`).

## Où est quoi dans `LoadingDock.gd`

| Sujet | Fonctions |
|---|---|
| Prendre et déposer | `_current_action` / `_driving_action` (source unique de `_interact` et de la flèche), `_do_load` / `_do_unload` / `_do_drop` / `_do_pick`, `_take_head_box` / `_fork_take` (`_pop_head_box`), `_do_fork_put` (`_fork_refuses`), `_do_fork_drop` (`Forklift.take_top`) / `_do_fork_pick`, `_near_fork`, `_vehicle_near`, `_fork_unload_target`, `_mark_loaded` |
| Zones de charge | `_load_zone`, `_refresh_load_zones` (dessin : `Warehouse/LoadZoneMark.gd`) |
| Bonus | `_celebrate_departure`, `route_bonus`, `_add_bonus` |
| Départ et entrée | `_honk` / `_honk_target` (`_fork_touching`), `_depart`, `_record_delivery`, `_relayout_column`, `_enter_next`, `_spot_blocked`, `_show_wait_mark` |
| Lancer | `_on_throw_key`, `_throw_box`, `_land_box`, `_vehicle_under`, `_floor_spot`, `_floor_box_near`, `_do_pickup` |
| Colis porté et spéciaux | `_set_carried`, `_release_carried`, `_update_express`, `_roll_hurry` |
| Évènements | `_update_events`, `_spawn_powerup`, `_spawn_puddle`, `_collect_powerup`, `_clear_events` |
| Chariot | `_enter_fork`, `_exit_fork`, `_update_fork_drive`, `_show_fork_address`, `_crash_fork`, `_clamp_fork`, `_fork_blocked`, `_body_rect` |
| Dégager une place | `_free_fork`, `_free_gordon`, `_nearest_free` |

`Vehicle` : sprites `Vehicle/vehicle-<kind>.png`, jauge n/cap, indicateur 2x2 du quartier dominant des colis chargés à droite (`QuarterIcon` ; égalité : le premier chargé ; doré si la règle de la tournée groupée est remplie, caché si vide), une scène par type, `depart_right`. Le compteur est à `LABEL_GAP` au-dessus de la caisse, la jauge « pressé » 1 px au-dessus de ses chiffres (`_place_label`, `start_hurry`) ; « EN ROUTE » passe au-dessus (`LoadingDock._depart_text_pos`).
Types et capacités : COMMUN.md. Composition : `src/UI/Controls/FleetPicker.gd` (`box_count`, signal `confirmed(fleet)`). Espace / Entrée (`ui_accept`) sont traités par le seul `Button` ayant le focus, E / manette A par `_unhandled_input` : un appui = un véhicule.
- Temps restant à la fin : secondes ajoutées au chrono de la livraison (`GlobalGame.dock_time_left`, lu par `City.stage_duration`), seulement si aucun colis n'est perdu.
