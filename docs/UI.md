# UI, écrans et touches

## `src/UI/Ui.gd` (`class_name Ui`, helpers statiques, `@tool`)

- Couleurs `COLOR_*` reprises de Save the Sheep.
- **Pixeled** a un interligne énorme : toujours `label()` / `title()`, qui appliquent `compact_font(size)`. Dans les scènes : variations de thème `Label8/16/24`, `Title8/16/24`, `BigButton`.
- Boutons : `big_button`, `small_button`, `button_row`, `smooth_button` (focus au survol, rebond).
- Overlays : `overlay_panel` + `show_overlay` / `is_overlay_open` ; fait dans l'éditeur : `register_overlay(column)`.
- Effets : `pop`, `shake`, `confetti`, `rising_text`, `sky`, `FADE_TIME`.
- Pixel art : le rendu est en 1440×810, donc `draw_pixel_ellipse` et `pixel_gradient` (une bande par pixel du jeu). Les formes translucides ne doivent pas se recouvrir (ombre doublée). Lumière en haut à gauche.
- Contours : `outline_material` (sprites agrandis), `actor_outline` (acteurs, `src/Actors/Shared/`).
- Version : `version_text`, `version_label` (`application/config/version`).

## Contrôles partagés (`src/UI/Controls/`)

| Contrôle | Stage | API |
|---|---|---|
| `PixelBar` | 1 | minuteur des cartons |
| `FleetPicker` | 1 → 2 | `box_count`, signal `confirmed(fleet)` |
| `MiniMap` | 2, 3 | `marks`, `carried`, `boxes`, `grid`, `depot`, `add_loaded`, `target_view`, `update_view` ; dépôt = carré creux bleu |
| `DriveOrderPicker` | 3 | `vehicles`, `marks`, `move`, `activate`, `confirm`, signal `order_confirmed` |
| `StageSummary` | tous | `new(title_key, rows)`, `notes`, `confirm_delay`, `confirm_key`, `with_menu`, signaux `confirmed`, `menu_requested` |
| `TouchControls` | tous | `new(joy_zone, joy_rest, layout)`, `joystick`, `active` |

## Écrans (`src/UI/Screens/`)

- `Boot` → `Menu` (JOUER, OPTIONS, SCORES, AIDE, QUITTER ; décor `MenuDecor`) → `ControlsScreen` (passage obligé) → partie → `GameOver` → `Scores` (top 10).
- Menu, GameOver, Scores, écran TOUCHES, `MenuDecor`, `ControlsTestArea` et `TouchControls` sont construits en code, pas dans l'éditeur.
- Le « & » du titre est un sprite (`Menu/title-ampersand.png`) : la police ne l'a pas.

## Touches (`src/Autoload/GlobalInput.gd`)

| Action | Clavier | Manette |
|---|---|---|
| `move_*` | flèches, WASD physiques (ZQSD) | croix, stick (non modifiable) |
| `action` | Espace, E, Entrée | 0, 2 |
| `dash` | Maj, C | 1, 10 |
| `throw` | X, F | 3, 9 |
| `pause` | Échap, P | Start |

- Une touche et un bouton modifiables par action (`ACTIONS`). Celles de project.godot restent valides, sauf si une autre action les reprend.
- `layout` azerty / qwerty ne change que les noms affichés (`key_label`, `AZERTY_LABELS`).
- Aides à l'écran, selon le dernier périphérique : `hint_text` (stage 1), `stage2_hint_text`, `city_drive_hint_text`.
- Écran TOUCHES : JOUER, MODIFIER, TESTER, DEFAUT, AZERTY/QWERTY, RETOUR ; JOUER et RETOUR refusés tant qu'une touche est en double (`validation_error`). La navigation est gérée par l'écran (boutons sans focus). TESTER utilise `ControlsTestArea` ; Échap / Start arrêtent le test.

## Tactile

`is_touch_mode` / `toggle_touch_mode`, actif par défaut sur mobile. Joystick flottant analogique à gauche, boutons à droite (main = action, coureur = dash, flèche = lancer, pause). Stage 3 : boutons de conduite au volant, joystick et action à pied (`City.WALK_BUTTONS`). `emulate_touch_from_mouse` : se teste à la souris sur PC.
