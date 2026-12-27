# UI, écrans et touches

## `src/UI/Ui.gd` (`class_name Ui`, helpers statiques, `@tool`)

- Couleurs `COLOR_*` reprises de Save the Sheep.
- **Pixeled** a un interligne énorme : toujours `label()` / `title()`, qui appliquent `compact_font(size)`. Dans les scènes : variations de thème `Label8/16/24`, `Title8/16/24`, `BigButton`.
- Boutons : `big_button`, `small_button`, `button_row`, `smooth_button` (focus au survol, rebond). Marges du 9-patch (`Theme.tres`) : 10 en largeur, 3 en hauteur.
- Titres d'écran (boutique, scores, fin de partie) : `Ui.screen_title` (16, y 4).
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
| `MiniMap` | 2, 3 | `marks`, `carried`, `boxes`, `grid`, `depot`, `add_loaded` ; dépôt = carré creux bleu |
| `DriveOrderPicker` | 3 | `vehicles`, `marks`, `move`, `activate`, `confirm`, signal `order_confirmed` |
| `DestinationPicker` | 3 | `parcels`, `open`, `move`, `choose`, `close`, `ready_to_choose`, signal `chosen` |
| `StageSummary` | tous | `new(title_key, rows)`, `notes`, `confirm_delay`, `confirm_key`, `with_menu`, signaux `confirmed`, `menu_requested` |
| `UpgradePicker` | 3 → 1 | `new(cartes)`, `open()`, signal `chosen(id)` ; choix bloqué `CONFIRM_DELAY` (0,8 s), puis focus sur la 1re carte |
| `TouchControls` | tous | `new(joy_zone, joy_rest, layout)`, `joystick`, `active` |

## Écrans (`src/UI/Screens/`)

- `Boot` → `Menu` (JOUER, OPTIONS, BOUTIQUE, SCORES, AIDE, QUITTER ; décor `MenuDecor`) → `ControlsScreen` (passage obligé, sauf au tout premier lancement, `GlobalProgress.is_first_launch` : JOUER lance la partie ; AIDE a un bouton TOUCHES qui ouvre l'écran sans JOUER) → partie → `GameOver` → `Scores` (top 10).
- `Menu` → `Shop` (boutique) : solde, liste défilante de `ShopCatalog.ITEMS`, bouton ACHETER / EQUIPER / EQUIPE (une carte ou l'e-voiture achetée : DEBLOQUE) ; prix en rouge si trop cher ; MENU ou Échap revient (signal `closed`).
- `GameOver` : deux colonnes (score, meilleur, « IL MANQUAIT » face au record d'avant la partie ou « RECORD EGALE », rang ; colis, niveau, combo, plus long lancer à 16 px le mètre, vente de secours, gain = part du score + contrats), puis barre vers l'article le moins cher non acheté (`next_item`) et contrats réussis. REJOUER a le focus après la chute du titre ; animation de moins de 3 s.
- GameOver, Scores, Shop, écran TOUCHES, `ControlsTestArea` et `TouchControls` sont construits en code, pas dans l'éditeur.
- Le menu s'édite dans Godot : `Menu.tscn` (titre, `Buttons`, `DebugRow`, `VersionLabel`, panneaux `OptionsOverlay` / `HelpOverlay`, masqués : les rendre visibles pour les éditer, le code les remasque au lancement), `MenuDecor.tscn` (décor, camions). `Menu.gd` ne garde que les comportements. Variations de thème ajoutées : `Title48`, `SmallButton`.
- Bilan (`StageSummary`) : la validation par le joueur est ignorée pendant `confirm_delay` après l'ouverture (0,8 s par défaut ; la ville fixe la sienne, `CONFIRM_DELAY`). `confirm()` appelé par le code n'est pas bloqué.
- Titre du menu (`Menu._send_delivery`) : après `delivery_delay` (2 s, `@export` de la racine `Menu`), le petit camion puis le gros camion arrivent par la droite (`MenuVehicle`), et un colis « !! » tombe derrière le camion. Petit camion garé (`_hand_over_ampersand`), une virgule suit PACK, SHIP glisse de `ship_shift` (30 px) et le « & » saute sur sa caisse (`ampersand_jump_time`) ; le gros porte « DELIVERY » (`Menu/title-delivery.png`) : on lit « PACK, SHIP & DELIVERY ». Non traduit, comme le titre ; remplace le sous-titre et fait remonter SHIP. Camions et colis sont placés à leur position finale dans `MenuDecor.tscn` (`DeliveryLayer`, derrière Gordon et les cartons) ; décor, camions (`MenuSmallTruck.tscn`, `MenuBigTruck.tscn`) et `ThrowPoint` se modifient dans l'éditeur.
- Le « & » du titre est un sprite (`Menu/title-ampersand.png`) : la police ne l'a pas.
- Contrats (`Contracts.Board`) : au bas des pauses des 3 stages (le panneau de pause remonte de `Contracts.PAUSE_SPACE`) et 6 s au début du premier entrepôt. Réussite d'un contrat ou d'un succès : bandeau court en haut (`Contracts._toast`).
- SCORES : bouton SUCCES, panneau des 8 succès (case cochée et texte clair : obtenu ; case vide et texte terne : à faire, `Scores.CheckMark`) ; Échap ferme le panneau avant de quitter l'écran.

## Touches (`src/Autoload/GlobalInput.gd`)

| Action | Clavier | Manette |
|---|---|---|
| `move_*` | flèches, WASD physiques (ZQSD) | croix, stick (non modifiable) |
| `action` | Espace, E, Entrée | 0 (A) |
| `dash` | Maj, C | 1, 10 |
| `throw` | X, F | 3, 9 |
| `gps` (ville) | G | 8 (R3) |
| `vehicle` (ville) | R | 2 (X) |
| `pause` | Échap, P | Start |

- Une touche et un bouton modifiables par action (`ACTIONS`). Celles de project.godot restent valides, sauf si une autre action les reprend.
- Une touche donnée à une action de jeu ne fait plus que cela : P ne met plus en pause (`apply`) et M ne coupe plus le son (`GlobalAudio._is_mute_key`). Échap et Start gardent la pause.
- `layout` azerty / qwerty ne change que les noms affichés (`key_label`, `AZERTY_LABELS`).
- Aides à l'écran, selon le dernier périphérique : `hint_text` (stage 1), `stage2_hint_text` (colis en main : LANCER à la place du chariot), `city_drive_hint_text` (en ville, la ligne du but devient « LANCER LE COLIS » quand un lancer est possible).
- AIDE (`Menu.tscn`) : toutes les icônes dans une case 28 × 22 (`expand_mode` 1), panneau à 262 px de haut au plus juste : revérifier la hauteur si une ligne s'ajoute ou s'allonge. BOUTIQUE : la liste suit le focus par `Shop._scroll_to`.
- Écran TOUCHES : JOUER, MODIFIER, TESTER, DEFAUT, AZERTY/QWERTY, RETOUR ; JOUER et RETOUR refusés tant qu'une touche est en double (`validation_error`). La navigation est gérée par l'écran (boutons sans focus). TESTER utilise `ControlsTestArea` ; Échap / Start arrêtent le test. Lignes du tableau au pas de 12 px (un label Pixeled 8 ne se voit que de y + 6 à y + 17). Icônes des cartes (`UpgradePicker.icon_rect` : cartes, pauses, boutique) : case de 32 px, texture de 32 px au plus affichée à l'échelle 1 ou 2.

## Tactile

`is_touch_mode` / `toggle_touch_mode`, actif par défaut sur mobile. Joystick flottant analogique à gauche, boutons à droite (main = action, coureur = dash, flèche = lancer ; au quai lancer le colis en main, sinon klaxon ; en ville au volant lancer chez le client, sinon klaxon, pause). Places : stage 1 au-dessus du tapis (`GAME_BUTTONS`), quai à gauche de la colonne des véhicules (`LoadingDock.DOCK_BUTTONS`). En tactile les aides n'annoncent pas les déplacements, et le choix d'ordre ne parle que du glisser-déposer. Stage 3 : boutons de conduite au volant (flèche LANCER à droite, bouton CARTE (`gps`) à sa gauche ; HUD `GpsHud` sous le panneau des feux, avec le nom de la touche hors tactile), joystick, main (colis) et PORTE (`vehicle`) à pied (`City.WALK_BUTTONS`) ; au volant PORTE descend ou abandonne. Réglage `pointing/emulate_touch_from_mouse` (project.godot) : se teste à la souris sur PC.

Sous un panneau ouvert par `Ui.show_overlay` (pause, bilan, flotte, ordre ; groupe `Ui.OVERLAY_GROUP`), joystick et boutons sont masqués, sauf la pause.

Pauses des 3 stages : `Ui.add_setting_toggles` insère SON et TACTILE (pas de tactile sur Fire TV) entre CONTINUER et MENU. Les 3 pauses ont la même largeur que le cadre des contrats (`Contracts.PAUSE_WIDTH`), la version, et les cartes possédées en icônes au-dessus de CONTINUER (`UpgradePicker.add_to_pause`). En tactile, les boutons de `FleetPicker` passent de 15 à 22 px de haut. OPTIONS (`Menu.tscn`) : intitulés `Caption` de même largeur (108 px), boutons `SmallButton` de 20 px de haut pour que les 8 réglages tiennent à l'écran.

## Impacts

Autoload `GlobalFeel` : `hitstop` (image figée 60 ms au plus, sans cumul ; commande dorée expédiée, choc de circulation en ville), `rumble` (manettes et mobile ; en plus : colis brisé, commande ratée, chocs légers, chariot), `shake_allowed`. Options SECOUSSES (secousses de nœuds, caméra, coup de zoom) et VIBRATIONS. Aucun effet en `test_mode`.
