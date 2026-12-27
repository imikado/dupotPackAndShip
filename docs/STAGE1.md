# Stage 1 : l'entrepôt

Scène et règles : `src/Levels/Warehouse.tscn` / `Warehouse.gd`. Constantes d'équilibrage : `GlobalGame.gd` (voir COMMUN.md).
Tests : `warehouse`, `box`, `shelf`, `gordon`, `floor_item`, `sheep`, `trex`.

## Déroulé

`enum Stage {FILL, SUMMARY}` : `_start` → `_begin_stage` → `_process` → `_end_fill_stage` → `_show_summary` → `_after_fill_summary` → FleetPicker → `_on_fleet_chosen` → LoadingDock (quai vide : second bilan avec `DOCK_SAME_LEVEL`, puis `_end_cycle` relance la scène au même niveau).

Au gong : cartons incomplets perdus sans cœur, produits portés rendus à une étagère compatible (ou au sol), T-Rex, mouton et flaques nettoyés (`_clear_stage_entities`).

## Repères

- Mur 0–40, sol 40–222, bande jaune 218, tapis 222–254 (cartons à y = 228), aide en bas.
- `_world` (tri y) : étagères, Gordon, pile du quai ; origines aux pieds. Cartons dans `_boxes_layer` (z 5), au-dessus de Gordon, sans interpolation physique (sinon une image de retard).
- Collision d'une étagère : 22 px du bas, Gordon passe derrière le haut. Flèche de cible de la rangée haute bornée sous le mur (`Shelf.get_marker_position`).
- Armoires réagencées à chaque niveau (`Warehouse/ShelfLayouts.gd`) : 4 plans en boucle, le niveau 1 = la scène. Mêmes rangées y 100 / 180, ≥ 96 px entre deux centres, un haut et un bas par produit de base ; le casque peut changer de place. Couloirs verticaux des moutons calculés (`corridors_for`, 140 / 260 / 380 au niveau 1) ; allées y ≈ 107 et y ≈ 186–204.
- **Premier cycle guidé** (tant que `GlobalProgress.tutorial_done` est faux) : le stage s'arrête à `TUTORIAL_BOXES` 6 colis emballés (les cartons en attente sont perdus), délai entre commandes x1,3 (`GlobalGame.TUTORIAL_DELAY`), consignes une par une prendre / remplir / lancer (`TIPS`, `WH_TIP_*`, `UI/TipLine.gd`).
- Quai : pile des colis expédiés (`DOCK_POS`, `DOCK_STEP` 16, 8 visibles puis « +N »).
- HUD (CanvasLayer 10) : portrait et cœurs à gauche ; au centre stage et « EN COLIS » empilés, chrono (blanc, rouge à la fin), CA (or) ; niveau et colis à droite. Au quai comme ici : panneaux de 38 px, panneau droit ancré à x=476, panneau central placé par `Ui.keep_between` (4 px d'écart) ; libellés courts `HUD_STAGE_FILL` / `HUD_STAGE_LOAD` (les bannières gardent `STAGE_*`).

## Règles

**Produits et étagères**
- `camera`, `usbkey`, `tablet`, puis `headphones` dès le niveau 4 (`products_for_level`).
- 6 étagères (2 rangées, abscisses selon le plan du niveau) à 2 tablettes ; `SLOT_CAPACITY` 4 cartons par tablette. **Une armoire ne porte qu'un seul produit** (`Shelf.get_product`), sinon on ne pourrait pas choisir lequel prendre.
- Départ : colonne 0 caméra, 1 clé USB, 2 tablette ; stock réduit pour forcer l'alternance (`STOCK_BOTTOM` 2, `STOCK_TOP` 1).
- Casque : 7e étagère ((440,100) au niveau 1), `reserved`, `HEADPHONES_CAPACITY` 2 ; lui seul y va et il ne va nulle part ailleurs (`RESERVED_PRODUCTS`, `Shelf.allows`). Ouverte par `_introduce_product`.
- Exports d'une armoire dans l'éditeur : `row` (TOP / BOTTOM), `start_product`, `reserved`, `capacity` (0 = auto), `show_sign`. En ajouter une dans la scène suffit pour le niveau 1 ; lui donner aussi une position dans chaque plan de `ShelfLayouts.PLANS` (clé = nom du nœud), sinon elle reste à sa place de scène.

**Porter, ranger, viser**
- Gordon porte un produit (2 avec le sac à dos). Mains vides : prend sur la 1re tablette garnie. Mains pleines : range sur une tablette du même produit non pleine, sinon vide (`get_slot_for`).
- Tenue : devant lui, dans les pattes, selon l’animation (`HOLD_POSES`, `_place_hands`) ; de dos le produit dépasse sur le côté, derrière le corps ; avec le sac à dos, un dans chaque main.
- `_find_target` : carton qui accepte un produit porté, puis étagère à portée (`can_reach`), puis carton quand même (refus visible). Un carton qui accepte l'emporte sur un plus proche qui refuse. Les cartons se visent près du tapis (y ≥ 196, |dx| < 30).
- Sans cible en portant : pose au sol. Mains vides, un produit au sol à moins de 16 px est prioritaire. Sol : `FLOOR_ITEM_LIFETIME`, `FLOOR_ITEM_MAX` (le plus ancien disparaît).
- Lancer : maintenir remplit la jauge (0,8 s, Gordon ralenti), 64 à 180 px. Atterrit dans un carton qui accepte, sinon une étagère, sinon au sol. Le carton visé réserve le produit (`Box.reserve`) ; un fragile n'est visé que s'il n'y en a pas d'autre.
- Dash : 300 px/s pendant 0,16 s, recharge 0,5 s ; traverse le mouton endormi (couche 2).

**Commandes**
- Modèles (`ORDER_TEMPLATES` du niveau) tirés dans un ordre mélangé (`_next_template`) : tous sortent avant qu'un revienne, jamais deux commandes de mêmes produits à la suite (même dans un autre ordre, `_is_bag_valid`).
- `BELT_SLOTS` 6 cartons, places x = 440 − i×72. Canon Rex les tire à gauche, ils roulent jusqu'au précédent ; seuls les rouleaux sous un carton en mouvement tournent.
- Délai : `ORDER_DELAYS[level]` + 1,5 s par produit de la commande précédente, +30 % par carton en attente, ±15 % ; tapis vide : ≤ 2,5 s.
- Temps d'un carton : 12 s + 6 s par produit (× difficulté, × rythme infini). Le minuteur part à la première arrivée (`Box.started`) et ne s'arrête plus.
- Chaque produit demandé n'est accepté qu'une fois.
- Complet : `_complete_box` (CA, `shipped`, série, pile du quai). Raté : `_fail_order` (−1 cœur, série à 0).
- Bonus (`GlobalGame.stage_bonus`, hors `ca_boxed`) : facteur de série `combo_factor` (x1,5 dès 3, x2 dès 6, x3 dès 10, « X2 » au HUD, lampes `BeltLamps` à x3) ; EXPRESS +25 % de `box.ca` s'il reste plus de la moitié du temps ; lancer réussi +2, +5 au-delà de 60 % de la portée (`_reward_throw`). Versé à `ca_delivered` à la fin du stage (`_pay_stage_bonus`), ligne « BONUS » au bilan s'il n'est pas nul.
- Argent visible : « EN COLIS » (`%BoxedLabel`) = `ca_boxed + stage_bonus` ; à l'expédition, 3 à 5 pièces (`Warehouse/Coin.gd`, `_fly_coins`) volent vers ce compteur, qui monte à leur arrivée. Défaite ou abandon : vente de secours (voir COMMUN.md).
- Niveau 1 : la 3e commande (`FIRST_GOLD_ORDER`) est toujours dorée (`order_kind_for`) ; le tirage de dorées commence à `GOLD_LEVEL` (2).
- Types (`OrderKind`, `roll_order_kind`) : GOLD (temps ×0,6, CA ×3), FRAGILE (un produit lancé s'y brise), GIANT (les 4 produits).

**Réassort**
- `_has_stock` compte étagères en état, produit porté, au sol et en vol. Plus rien nulle part : `_check_restock`, après `get_restock_delay(level)`. Contrôle périodique toutes les 2 s.
- Le T-Rex traverse l'allée (`RESTOCK_LANE` 122) et lance 2 cartons dans une armoire vide du bas ou 1 dans une du haut, au hasard. Aucune vide : `_plan_restock` ne remplace que le stock qu'aucun carton ne demande (la moins garnie), sinon nouvel essai (`RESTOCK_RETRY`).
- Pendant le trajet l'armoire est gardée (`Shelf.incoming`, compté par `get_product` ; `get_stocked` = tablettes seules).

**Bonus** (`PowerUp`, durée au sol `POWERUP_LIFETIME`)
- Café (`Gordon.boost`) et horloge (minuteurs gelés, `_clock_time`) livrés par le T-Rex (`TREX_POWERUPS`, `TREX_LANES`), sac à dos (`BACKPACK_TIME`), cœur (rare, ou offert par la série).

**Évènements** (`_update_events`, `_start_event`)
- Niveau 1 : un seul, toujours le mouton, après `FIRST_SHEEP_DELAY` (40 à 50 s de jeu). Niveau 2 (`EVENT_LEVEL`) : flaque, mouton, ruée (`EARLY_EVENTS`). Dès `ALL_EVENTS_LEVEL` (3) : tous (`events_for_level`).
- Mouton : entre par un côté, dort au milieu du passage (`SHEEP_NAP_TIME`, `SHEEP_NAPS` sommes), solide seulement endormi. Allées `SHEEP_AISLE_Y` (114–128, au-delà il passe derrière le haut des armoires du bas) ou `SHEEP_BELT_Y`.
- Pipi du mouton : signal `peed` → flaque (`Puddle`), Gordon glisse (`slippery`) et encore 0,7 s après.
- Étagère en panne (`Shelf.set_broken`), rush (`RUSH_FACTOR`, ne s'use pas pendant l'horloge), livraison double.

**Améliorations et contrats** (boutique : voir COMMUN.md)
- `Gordon.apply_upgrades` : `sneakers` (vitesse), `big_bag` (vitesse réduite, 2 produits portés d'office). Valeurs dans `Upgrades` (`SNEAKERS_SPEED`, `BIG_BAG_SPEED`).
- `_update_shepherd` (amélioration `shepherd`) : un mouton qu'on a approché (`SHEPHERD_RADIUS`) puis laissé derrière rapporte `SHEPHERD_POINTS` au bonus de stage ; `_flock` liste les moutons présents.
- `_show_contracts` : au début du stage, panneau des contrats actifs (`Contracts.Board`) affiché `CONTRACTS_TIME` (6 s).
- `Gordon.bump(push)` : le T-Rex qui presse le bouscule, l'élan retombe seul.

**Journées spéciales** (`GlobalGame.day_mode`, stage 1 seulement ; tirage : voir COMMUN.md)
- Annoncée par une bannière qui remplace « C'EST PARTI » ; `_start` attend la fin des bannières avant le chrono. Effets posés par `_apply_day`.
- `blackout` : `Warehouse/Blackout.gd` (z 28), halo pixel autour de Gordon ; bord adouci en paliers de 8 px (y 144..176), bande du tapis (y ≥ 176) à peine assombrie.
- `ice` : `Gordon.icy`, sol glissant partout (sans plouf), lancers ×1,1 (`ICE_THROW`), sol bleuté.
- `black_friday` : délai entre commandes ×0,7, CA des commandes ×1,25.
- `inspection` : produit au sol plus de 8 s = amende de 5 sur `ca_delivered` (jamais négatif, une fois par produit, `_update_inspection`) ; aucune amende au stage : +60 versés avec le bonus de stage.

## Où est quoi dans `Warehouse.gd`

| Sujet | Fonctions |
|---|---|
| Commandes | `_spawn_order`, `_next_template`, `_launch_box`, `_move_boxes`, `_announce_later`, `_next_announce` (annonces en file, une à la fois), `_most_urgent_box`, `_update_shelf_hints` |
| Cible et action | `_find_target`, `_box_near`, `_can_fill`, `_floor_item_near`, `_update_marker`, `_can_interact`, `_interact`, `_use_shelf`, `_put_on_shelf`, `_use_box`, `_fill_box` |
| Sol et lancer | `_pick_up`, `_drop_on_floor`, `_spawn_floor_item`, `_pick_throw_box`, `_throw`, `_land_thrown` |
| Réassort | `_has_stock`, `_demanded_products`, `_periodic_stock_check`, `_check_restock`, `_plan_restock`, `_send_restock`, `_restock_shelf`, `_fill_reserved` |
| Quai | `_complete_box`, `_dock_box`, `_dock_slot`, `_refresh_dock` |
| Casque | `_introduce_product`, `_open_reserved` |
| Journées spéciales | `_apply_day`, `_update_inspection` |
| Bonus | `_update_powerups`, `_spawn_powerup`, `_spawn_trex`, `_collect_powerup`, `_update_bonus_hud`, `_random_floor_spot` |
| Évènements | `_update_events`, `_start_event`, `_spawn_puddle`, `_spawn_sheep`, `_sheep_spot`, `_repair_later` |
| HUD et retours | `_refresh_hud`, `_refresh_hint`, `_float_text`, `_banner` → `_next_banner`, `_shake_camera`, `_refuse` |
| Pause et fin | `_setup_pause`, `_set_paused`, `_quit_to_menu`, `_fail_order`, `_game_over` |

La pause passe par `PauseListener` (process ALWAYS) : en pause, la scène ne reçoit plus d'entrées.

## Acteurs

- `Gordon` : `Paws.gd` (pattes qui tiennent le produit, `hold`, `put_down`), `ThrowGauge.gd` (jauge de lancer) ; signal `throw_released(distance)` ; `take`, `drop`, `drop_product`, `is_carrying`, `can_take`, `boost`, `equip_backpack`, `slippery`, `frozen`, `dash_enabled`. Vitesse 95, collision 12×6 aux pieds, gauche = flip de droite.
- `Shelf` : `get_slot_for`, `take`, `can_reach`, `flash`, `shake`, `set_hint`, `set_broken`, `set_open` ; panneau de contenu `ContentSign` (`_refresh_sign`).
- `Box` : `setup`, `tick(delta)` (true à l'expiration), `accepts`, `accepts_throw`, `reserve`, `add` (true si complet), `ship`, `fail`, `reject`, `crack`, `leave`, `set_highlight` (bordure de bulle or / rouge, car Gordon cache le haut des cartons).
- `Sheep` : `spot_provider`, `pee_mode`. `TRex` : `deliveries`, `drop_x`.
