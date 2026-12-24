# Stage 2 : le quai de chargement

Scène et règles : `src/Levels/LoadingDock.tscn` / `LoadingDock.gd`. Acteurs : `Vehicle`, `PalletJack`, `Box`.
Tests : `loadingdock`, `vehicle`, `palletjack`, `fleet`.

**À ne pas refaire** : le stage 2 est une scène dédiée. L'ancien design (« allée centrale » dans l'entrepôt) a été rejeté par l'utilisateur.

## Déroulé

FleetPicker (à la fin du stage 1) → `_ready` → `_begin` → `_update_load` → `_end_load_stage` → bilan → `_next_cycle` → City.

- Chrono : `TIME_PER_BOX` 10 s × colis ; l'option de durée ne s'applique pas.
- Fin : chrono à 0, tout chargé, ou flotte épuisée. Bonus `BONUS_PER_SECOND` 1 CA/s restante si aucun colis perdu.
- Aucun colis chargé (`_has_deliveries` faux) : pas de ville, retour à l'entrepôt au même niveau.

## Repères et règles

- **File** à gauche (`RackColumn`, solide, triée en y) : FIFO, tête en bas. `RACK_X` 60, `HEAD_Y` 234, pas de 14, 8 colis visibles.
- **Véhicules** à droite : `COLUMN_X` 404, `COL_GAP` 24, `COL_TOP` 70, `COL_BOTTOM` 248. Ils entrent en marche arrière depuis la droite et se chargent par leur zone de charge.
- Véhicule plein : il part, la colonne se resserre et le suivant entre. Si sa place est occupée par Gordon ou la transpalette, il attend (« LIBERE LA PLACE »).
- **Transpalette** : poussée par Gordon, 3 colis, `PALLET_BODY_H` 24.
- **Mini-carte** : adresse du colis porté en or clignotant ; colis chargés en points à la couleur du véhicule. La file n'y est **pas** dessinée, exprès : c'est un jeu de mémoire.
- Pas de dash (`Gordon.dash_enabled` faux) ; tactile `DOCK_BUTTONS`.

## Où est quoi dans `LoadingDock.gd`

| Sujet | Fonctions |
|---|---|
| Prendre et déposer | `_interact`, `_take_head_box`, `_vehicle_near`, `_pallet_unload_target`, `_mark_loaded` |
| Zones de charge | `_load_zone`, `_refresh_load_zones` (dessin : `Warehouse/LoadZoneMark.gd`) |
| Départ et entrée | `_depart`, `_record_delivery`, `_relayout_column`, `_enter_next`, `_spot_blocked`, `_show_wait_mark` |
| Transpalette | `_update_pallet_push`, `_clamp_pallet`, `_pallet_blocked`, `_body_rect` |
| Dégager une place | `_free_pallet`, `_free_gordon`, `_nearest_free` |

`Vehicle` : sprites `Vehicle/vehicle-<kind>.png`, jauge n/cap, une scène par type, `depart_right`.
Types et capacités : COMMUN.md. Composition : `src/UI/Controls/FleetPicker.gd` (`box_count`, signal `confirmed(fleet)`).
