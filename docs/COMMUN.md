# Règles communes aux 3 stages

Script : `src/Autoload/GlobalGame.gd` (constantes et états en tête, puis fonctions). Tests : `global_game`.

## Cycle et passation

Menu JOUER → écran TOUCHES (sauté au tout premier lancement) → `reset_game` → stage 1 → 2 → 3 → `City._next_cycle` (niveau +1) → stage 1. Game over : REJOUER (`GameOver._replay_game`) repasse aussi par `reset_game` avant le stage 1.

| Passage | Donnée | Contenu |
|---|---|---|
| 1 → 2 | `dock_boxes` | nœuds `Box` des colis complets |
| 1 → 2 | flotte choisie | `FleetPicker` puis `Warehouse._on_fleet_chosen` |
| 2 → 3 | `delivery_fleet` | `[{kind, boxes: [{ca, address, kind}]}]` (`kind` du colis : NORMAL si absent) |
| 3 → 1 | `returning_from_city` | retour de ville |

- Quai vide à la fin du stage 1 : pas de stage 2 ni 3, `Warehouse._end_cycle` relance l'entrepôt au **même niveau** (scène neuve).
- Aucun colis chargé au stage 2 : pas de ville, retour à l'entrepôt au **même niveau**.
- `reset_cycle` remet les compteurs au début de chaque stage 1. `debug_start_dock` / `debug_start_city` : raccourcis `DEBUG=1` (score non enregistré).
- `test_mode` coupe les changements de scène dans les tests.

## Chiffre d'affaires (CA) = score

- `PRODUCT_PRICES` : caméra 30, clé USB 10, tablette 50, casque 25. Commande dorée ×3 (`GOLD_CA_FACTOR`). Calcul : `ca_order` (facteur de difficulté inclus), fixé une seule fois à la création du carton.
- Entonnoir : `ca_orders` (commandé) → `ca_boxed` (emballé) → `ca_trucked` (chargé) → `ca_delivered` (livré). `score = ca_delivered`.
- Vente de secours (`rescue_sale`) : 25 % de `ca_boxed` + `stage_bonus` non versé, ajoutés à `ca_delivered` ; une fois par partie, à la défaite au stage 1 et à l'abandon depuis l'entrepôt ou le quai ; ligne « VENTE DE SECOURS » à l'écran de fin (`last_rescue`).
- `save_score` : une entrée par partie (`run_saved`), dès qu'un colis est expédié ou un point gagné ; rien en `debug_run`. Appelé à chaque défaite et retour au menu.
- `scale_points` (facteur de difficulté) s'applique aux commandes, aux bonus du quai (`LoadingDock._add_bonus`), au bonus de temps de la ville (`City.time_bonus`, ajouté à `ca_delivered`) et au cœur ramassé à vies pleines (`HEART_BONUS_POINTS` 25), ainsi qu'aux points de lancer du stage 1. Le bonus du stage 1 (`stage_bonus`) rejoint `ca_delivered` à la fin du stage ; records de partie `best_combo` et `best_throw`.

## Niveau

`GlobalGame.level` = numéro du cycle. Il **ne dépend pas** du nombre de colis expédiés.

| Niveau | Commandes (`ORDER_TEMPLATES`) |
|---|---|
| 1 | 1 produit de chaque couleur |
| 2 | plus rapide |
| 3 | parfois 2 produits |
| 4 | 2 produits, casque (`HEADPHONES_LEVEL`) |
| 5 | parfois 3 |
| 6 | 3 |

- Au-delà de `MAX_LEVEL` (6), rythme infini par cycle : délai −2 % (plancher 0,55), temps −1 % (plancher 0,7), `get_endless_*_factor`. `get_order_template` et `get_order_delay` gardent au-delà les commandes et le délai de base du niveau 6.
- Surprises du niveau 1 : 3e commande dorée et un mouton. Évènements d'entrepôt et de quai dès `EVENT_LEVEL` (2), tous les évènements d'entrepôt dès `ALL_EVENTS_LEVEL` (3). Sous-titres de bannière : `LEVEL_SUBTITLES`.

## Difficulté (`DIFFICULTY_TUNING`)

| | FACILE | NORMAL | DIFFICILE |
|---|---|---|---|
| Temps des cartons, du quai et de la ville | ×1,25 | ×1 | ×0,85 |
| Délai entre commandes | ×1,15 | ×1 | ×0,9 |
| Points (`scale_points`) | ×0,75 | ×1 | ×1,5 |

FACILE teinte aussi les armoires du produit demandé par le carton le plus urgent.

## Vies

3 cœurs (`START_LIVES`). Carton raté au stage 1 : −1. 0 cœur : fin de partie. Un cœur est offert toutes les `HEART_STREAK` (8) expéditions d'affilée s'il manque une vie (`is_heart_reward`). Stage 3 : tournée sous l'objectif : −1 (à 0, fin de partie) ; 3 feux grillés ne coûtent qu'une amende et le véhicule.

## Durées

`get_step_time` : option 1 / 2 / 3 / 5 / 10 min (2 par défaut), **stage 1 seulement**. Stage 2 : (8 s + colis × 12 s (−0,5 s par niveau, plancher 9 s)) × temps de la difficulté, 0 sans colis. Stage 3 : (25 s + colis × 20 s (−0,5 s par niveau, plancher 16 s)) × temps de la difficulté + secondes restées au quai (`dock_time_left`, zéro si un colis est perdu), + 20 s (`City.RETURN_BONUS`, sans facteur) à chaque véhicule vidé qui en laisse un autre à conduire.

## Flotte (`VEHICLES`, `fleet_*`)

24 quarts de place à répartir. Statistiques de conduite dans STAGE3.md.

| Type | Quarts | Colis | Prix (`cost`) | Moteur (`electric`) |
|---|---|---|---|---|
| `truck_big` | 4 | 6 | 90 | thermique |
| `truck_med` | 4 | 4 | 60 | thermique |
| `car` | 2 | 2 | 30 | thermique |
| `ecar` (boutique) | 2 | 2 | 10 | électrique |
| `scooter` | 1 | 1 | 4 | électrique |

Au bilan **réussi** de la ville, une seule fois (`City._settle_transport`) : tournée 100 % électrique (`is_green_fleet`) → `GREEN_BONUS` 10 % du CA livré dans la tournée ; puis transport = `scale_points(fleet_cost)` des véhicules partis avec au moins un colis, plafonné au CA livré dans la tournée (et à `ca_delivered`). Quitter par le menu une fois l'objectif atteint compte aussi le transport (avant `save_score`). Rien si la tournée échoue, est abandonnée sous l'objectif ou si aucun véhicule ne part. `FleetPicker` affiche le prix de chaque type et le total de la flotte composée.

## Cartes d'amélioration (`Upgrades.gd`)

Une carte vaut jusqu'à la fin de la partie (`GlobalGame.upgrades`, `has_upgrade`, vidé par `reset_game`). `Upgrades.draw(n, possédées, débloquées, rng)` : cartes distinctes, ni possédées ni verrouillées. Après le bilan réussi de la ville, avant le niveau suivant, `UpgradePicker` en propose 3 (moins s'il en reste moins ; aucune : on passe). Cartes débloquées : `GlobalProgress.unlocked` ; verrouillées au départ : `luxury`, `eager_trex`, `shepherd`, `bribe`, vendues à la boutique du menu (`ShopCatalog` : 60 / 90 / 120 / 120 pour `bribe`, `shepherd`, `luxury`, `eager_trex`).

Autres articles (de la variété, pas de puissance) : `ecar` 200 ; tenues `outfit_red` 40, `outfit_gold` 80 ; couleurs `paint_violet` 40, `paint_gold` 60 (`Actors/Shared/Cosmetics.gd`) ; klaxons `horn_duck` 30, `horn_train` 50 (nom du son) ; décors `decor_plant` 30, `decor_poster` 50 (`Levels/Warehouse/ShopDecor.gd`, sans collision). Un seul objet équipé par emplacement. `ecar` (2 quarts, 2 colis, coût 10, électrique, verrouillée) n'est proposée que débloquée (`GlobalGame.available_vehicles`).

| Carte | Effet | Verrouillée |
|---|---|---|
| `sneakers` | vitesse x1,15 | non |
| `big_bag` | 2 produits en permanence, vitesse x0,9 (le sac à dos n'ajoute rien) | non |
| `golden_arm` | bonus de lancer long x3 ; un lancer manqué brise le produit | non |
| `strong_coffee` | café x2 en durée | non |
| `luxury` | chance de dorée x2 ; commandes normales x0,8 | oui |
| `careful` | fragiles payées x2 et deux fois plus fréquentes, à tout niveau | non |
| `eager_trex` | réassort sans délai ; le T-Rex de réassort bouscule Gordon | oui |
| `shepherd` | 2 moutons ; +15 par mouton endormi approché puis quitté, une fois | oui |
| `sport_tires` | ville : accélération et adhérence x1,2 | non |
| `bribe` | ville : 1 feu grillé pardonné par cycle (`bribes_used`, remis par `reset_cycle`) ; la tournée réussie paie 10 % du CA livré en moins | non |

## Contrats et succès (`Levels/Shared/Contracts.gd`)

`reset_game` tire 3 contrats distincts parmi 8 (`Contracts.LIST` : `event`, `target`, `reward` 15 à 40, `max`), avancement dans `GlobalGame.contract_progress`. Les stages signalent `Contracts.notify(event, valeur)` : `long_throw`, `combo`, `express` (entrepôt et quai), `golden`, `delivery`, `level`, et à la réussite d'une tournée `clean_round` (aucun feu grillé, tous véhicules), `intact_cycle` (`GlobalGame.product_broken`, remis par `reset_cycle`), `green_round` ; `one_quarter` au départ d'un véhicule plein d'au moins 2 colis d'un seul quartier. Récompense versée au portefeuille une fois, avec un bandeau. 8 succès (`Contracts.ACHIEVEMENTS`, enregistrés par `GlobalProgress.add_achievement`, sans gain). En `debug_run` : ni versement ni succès.

## Langues

- `LANGUAGES` = en, fr ; langue du système par défaut ; `next_language()`.
- Label et Button traduisent seuls leur clé. Texte composé : `tr("CLE") % valeur` avec `auto_translate_mode = DISABLED`.
- Nouvelle clé : l'ajouter au CSV (guillemets si virgule), puis `godot --headless --import`.

## Son et transitions

`GlobalAudio` : `play_sfx(nom, variation, volume, hauteur)`, `play_music`, `play_jingle`, `duck_music`, `set_music_tempo` (accéléré à 1 cœur), touche M. Musiques : `menu`, `level` (entrepôt), `dock` (quai), `city` (ville). `engine(ratio_vitesse, electrique)` / `engine_stop()` : boucle du moteur (hauteur 0,7 à 1,6 ; -16 dB ; électrique x1,35 et -21 dB), pour la ville et le chariot du quai, à couper en pause, en fin de stage, à pied et au changement de scène. `GlobalTransition.change_scene(path)` : fondu entre scènes.

## Fichiers sauvegardés (`user://`)

- `progress.cfg` : `GlobalProgress` (autoload), section `progress` : `wallet`, `unlocked` (ids), `equipped` (emplacement -> id), `achievements`, `stats` (`games`, `deliveries`, `best_throw`, `best_combo`), `tutorial_done` (premier cycle guidé terminé). `earn`, `spend`, `unlock`, `is_unlocked`, `equip` ; absent ou abîmé = défauts ; chemin `progress_path`. `save_score` y verse `score / 10` une fois par partie (`GlobalGame.last_earned`), rien en `debug_run`.
- `scores.cfg` : `scores/list` = [{score, shipped, difficulty, minutes, date, run}], trié, 10 max ; `run_id` = dernière partie.
- `settings.cfg` : `game/difficulty`, `game/language`, `game/step_minutes`, `game/screen_shake`, `game/vibration` (chemin `GlobalGame.settings_path`). `controls.cfg` : `controls/keys`, `buttons`, `layout`, `touch`. `audio.cfg` : GlobalAudio.

## Jour et nuit

Nuit aux niveaux pairs (`GlobalGame.is_night`). Entrepôt et quai : `CanvasModulate` `%NightTint` de la scène (`canvas_tint`, `NIGHT_TINT`), HUD non teinté. Ville : voir STAGE3.md. La bannière de niveau de l'entrepôt annonce JOUR ou NUIT (`level_banner_subtitle`, niveau > 1).

## Journées spéciales

`GlobalGame.day_mode` ("" = journée ordinaire), tiré par `roll_day(level, rng)` au passage de niveau (`City.gd`) : rien avant `DAY_FIRST_LEVEL` 3, puis une chance sur deux (`DAY_CHANCE`) parmi `DAY_MODES` (`blackout`, `ice`, `black_friday`, `inspection`), jamais la même deux niveaux de suite. Remis à "" par `reset_game` ; gardé si le niveau est rejoué (quai vide). Effets : voir STAGE1.md (`black_friday` agit sur `ca_order` et `get_order_delay`).
