# Stage 1 : l'entrepôt

Scène et règles : `src/Levels/Warehouse.tscn` / `Warehouse.gd`. Constantes d'équilibrage : `GlobalGame.gd` (voir COMMUN.md).
Tests : `warehouse`, `box`, `shelf`, `gordon`, `floor_item`, `sheep`, `trex`.

## Déroulé

`enum Stage {FILL, SUMMARY}` : `_start` → `_begin_stage` → `_process` → `_end_fill_stage` → `_show_summary` → `_after_fill_summary` → FleetPicker → `_on_fleet_chosen` → LoadingDock (quai vide : second bilan puis `_end_cycle`).

Au gong : cartons incomplets perdus sans cœur, produits portés rendus à une étagère compatible (ou au sol), T-Rex, mouton et flaques nettoyés (`_clear_stage_entities`).

## Repères

- Mur 0–40, sol 40–222, bande jaune 218, tapis 222–254 (cartons à y = 228), aide en bas.
- `_world` (tri y) : étagères, Gordon, pile du quai ; origines aux pieds. Cartons dans `_boxes_layer` (z 5), au-dessus de Gordon, sans interpolation physique (sinon une image de retard).
- Collision d'une étagère : 22 px du bas, Gordon passe derrière le haut. Flèche de cible de la rangée haute bornée sous le mur (`Shelf.get_marker_position`).
- Couloirs verticaux x = 140 / 260 / 380 ; allées y ≈ 107 et y ≈ 186–204.
- Quai : pile des colis expédiés (`DOCK_POS`, `DOCK_STEP` 16, 8 visibles puis « +N »).
- HUD (CanvasLayer 10) : portrait et cœurs à gauche, score au centre, niveau et colis à droite.

## Règles

**Produits et étagères**
- `camera`, `usbkey`, `tablet`, puis `headphones` dès le niveau 4 (`products_for_level`).
- 6 étagères (x = 80 / 200 / 320, 2 rangées) à 2 tablettes ; `SLOT_CAPACITY` 4 cartons par tablette. **Une armoire ne porte qu'un seul produit** (`Shelf.get_product`), sinon on ne pourrait pas choisir lequel prendre.
- Départ : colonne 0 caméra, 1 clé USB, 2 tablette ; stock réduit pour forcer l'alternance (`STOCK_BOTTOM` 2, `STOCK_TOP` 1).
- Casque : 7e étagère (440,100), `reserved`, `HEADPHONES_CAPACITY` 2 ; lui seul y va et il ne va nulle part ailleurs (`RESERVED_PRODUCTS`, `Shelf.allows`). Ouverte par `_introduce_product`.
- Exports d'une armoire dans l'éditeur : `row` (TOP / BOTTOM), `start_product`, `reserved`, `capacity` (0 = auto), `show_sign`. En ajouter une dans la scène suffit.

**Porter, ranger, viser**
- Gordon porte un produit (2 avec le sac à dos). Mains vides : prend sur la 1re tablette garnie. Mains pleines : range sur une tablette du même produit non pleine, sinon vide (`get_slot_for`).
- `_find_target` : carton qui accepte un produit porté, puis étagère à portée (`can_reach`), puis carton quand même (refus visible). Un carton qui accepte l'emporte sur un plus proche qui refuse. Les cartons se visent près du tapis (y ≥ 196, |dx| < 30).
- Sans cible en portant : pose au sol. Mains vides, un produit au sol à moins de 16 px est prioritaire. Sol : `FLOOR_ITEM_LIFETIME`, `FLOOR_ITEM_MAX` (le plus ancien disparaît).
- Lancer : maintenir remplit la jauge (0,8 s, Gordon ralenti), 64 à 180 px. Atterrit dans un carton qui accepte, sinon une étagère, sinon au sol. Le carton visé réserve le produit (`Box.reserve`) ; un fragile n'est visé que s'il n'y en a pas d'autre.
- Dash : 300 px/s pendant 0,16 s, recharge 0,5 s ; traverse le mouton endormi (couche 2).

**Commandes**
- `BELT_SLOTS` 6 cartons, places x = 440 − i×72. Canon Rex les tire à gauche, ils roulent jusqu'au précédent ; seuls les rouleaux sous un carton en mouvement tournent.
- Délai : `ORDER_DELAYS[level]` + 1,5 s par produit de la commande précédente, +30 % par carton en attente, ±15 % ; tapis vide : ≤ 2,5 s.
- Temps d'un carton : 12 s + 6 s par produit (× difficulté, × rythme infini). Le minuteur part à la première arrivée (`Box.started`) et ne s'arrête plus.
- Chaque produit demandé n'est accepté qu'une fois.
- Complet : `_complete_box` (CA, `shipped`, série, pile du quai). Raté : `_fail_order` (−1 cœur, série à 0).
- Types (`OrderKind`, `roll_order_kind`) : GOLD (temps ×0,6, CA ×3), FRAGILE (un produit lancé s'y brise), GIANT (les 4 produits).

**Réassort**
- `_has_stock` compte étagères en état, produit porté, au sol et en vol. Plus rien nulle part : `_check_restock`, après `get_restock_delay(level)`. Contrôle périodique toutes les 2 s.
- Le T-Rex traverse l'allée (`RESTOCK_LANE` 122) et lance 2 cartons dans une armoire vide du bas ou 1 dans une du haut, au hasard. Aucune vide : `_plan_restock` ne remplace que le stock qu'aucun carton ne demande (la moins garnie), sinon nouvel essai (`RESTOCK_RETRY`).
- Pendant le trajet l'armoire est gardée (`Shelf.incoming`, compté par `get_product` ; `get_stocked` = tablettes seules).

**Bonus** (`PowerUp`, durée au sol `POWERUP_LIFETIME`)
- Café (`Gordon.boost`) et horloge (minuteurs gelés, `_clock_time`) livrés par le T-Rex (`TREX_POWERUPS`, `TREX_LANES`), sac à dos (`BACKPACK_TIME`), cœur (rare, ou offert par la série).

**Évènements** (dès `EVENT_LEVEL`, `_start_event`)
- Mouton : entre par un côté, dort au milieu du passage (`SHEEP_NAP_TIME`, `SHEEP_NAPS` sommes), solide seulement endormi. Allées `SHEEP_AISLE_Y` (114–128, au-delà il passe derrière le haut des armoires du bas) ou `SHEEP_BELT_Y`.
- Pipi du mouton : signal `peed` → flaque (`Puddle`), Gordon glisse (`slippery`) et encore 0,7 s après.
- Étagère en panne (`Shelf.set_broken`), rush (`RUSH_FACTOR`, ne s'use pas pendant l'horloge), livraison double.

## Où est quoi dans `Warehouse.gd`

| Sujet | Fonctions |
|---|---|
| Commandes | `_spawn_order`, `_launch_box`, `_move_boxes`, `_announce_later`, `_most_urgent_box`, `_update_shelf_hints` |
| Cible et action | `_find_target`, `_box_near`, `_can_fill`, `_floor_item_near`, `_update_marker`, `_can_interact`, `_interact`, `_use_shelf`, `_put_on_shelf`, `_use_box`, `_fill_box` |
| Sol et lancer | `_pick_up`, `_drop_on_floor`, `_spawn_floor_item`, `_pick_throw_box`, `_throw`, `_land_thrown` |
| Réassort | `_has_stock`, `_demanded_products`, `_periodic_stock_check`, `_check_restock`, `_plan_restock`, `_send_restock`, `_restock_shelf`, `_fill_reserved` |
| Quai | `_complete_box`, `_dock_box`, `_dock_slot`, `_refresh_dock` |
| Casque | `_introduce_product`, `_open_reserved` |
| Bonus | `_update_powerups`, `_spawn_powerup`, `_spawn_trex`, `_collect_powerup`, `_update_bonus_hud`, `_random_floor_spot` |
| Évènements | `_update_events`, `_start_event`, `_spawn_puddle`, `_spawn_sheep`, `_sheep_spot`, `_repair_later` |
| HUD et retours | `_refresh_hud`, `_refresh_hint`, `_float_text`, `_banner` → `_next_banner`, `_shake_camera`, `_refuse` |
| Pause et fin | `_setup_pause`, `_set_paused`, `_quit_to_menu`, `_fail_order`, `_game_over` |

La pause passe par `PauseListener` (process ALWAYS) : en pause, la scène ne reçoit plus d'entrées.

## Acteurs

- `Gordon` : signal `throw_released(distance)` ; `take`, `drop`, `drop_product`, `is_carrying`, `can_take`, `boost`, `equip_backpack`, `slippery`, `frozen`, `dash_enabled`. Vitesse 95, collision 12×6 aux pieds, gauche = flip de droite.
- `Shelf` : `get_slot_for`, `take`, `can_reach`, `flash`, `shake`, `set_hint`, `set_broken`, `set_open` ; panneau de contenu `ContentSign` (`_refresh_sign`).
- `Box` : `setup`, `tick(delta)` (true à l'expiration), `accepts`, `accepts_throw`, `reserve`, `add` (true si complet), `ship`, `fail`, `reject`, `crack`, `leave`, `set_highlight` (bordure de bulle or / rouge, car Gordon cache le haut des cartons).
- `Sheep` : `spot_provider`, `pee_mode`. `TRex` : `deliveries`, `drop_x`.
