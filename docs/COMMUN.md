# Règles communes aux 3 stages

Script : `src/Autoload/GlobalGame.gd` (constantes et états en tête, puis fonctions). Tests : `global_game`.

## Cycle et passation

Menu JOUER → écran TOUCHES → `reset_game` → stage 1 → 2 → 3 → `City._next_cycle` (niveau +1) → stage 1.

| Passage | Donnée | Contenu |
|---|---|---|
| 1 → 2 | `dock_boxes` | nœuds `Box` des colis complets |
| 1 → 2 | flotte choisie | `FleetPicker` puis `Warehouse._on_fleet_chosen` |
| 2 → 3 | `delivery_fleet` | `[{kind, boxes: [{ca, address}]}]` |
| 3 → 1 | `returning_from_city` | retour de ville |

- Quai vide à la fin du stage 1 : pas de stage 2 ni 3, `Warehouse._end_cycle` passe au niveau suivant.
- Aucun colis chargé au stage 2 : pas de ville, retour à l'entrepôt au **même niveau**.
- `reset_cycle` remet les compteurs au début de chaque stage 1. `debug_start_dock` / `debug_start_city` : raccourcis `DEBUG=1` (score non enregistré).
- `test_mode` coupe les changements de scène dans les tests.

## Chiffre d'affaires (CA) = score

- `PRODUCT_PRICES` : caméra 30, clé USB 10, tablette 50, casque 25. Commande dorée ×3 (`GOLD_CA_FACTOR`). Calcul : `ca_order`.
- Entonnoir : `ca_orders` (commandé) → `ca_boxed` (emballé) → `ca_trucked` (chargé) → `ca_delivered` (livré). `score = ca_delivered`.
- `scale_points` (facteur de difficulté) ne sert qu'au cœur ramassé à vies pleines (`HEART_BONUS_POINTS` 25).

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
- Évènements d'entrepôt dès `EVENT_LEVEL`. Sous-titres de bannière : `LEVEL_SUBTITLES`.

## Difficulté (`DIFFICULTY_TUNING`)

| | FACILE | NORMAL | DIFFICILE |
|---|---|---|---|
| Temps des cartons et du quai | ×1,25 | ×1 | ×0,85 |
| Délai entre commandes | ×1,15 | ×1 | ×0,9 |
| Points (`scale_points`) | ×0,75 | ×1 | ×1,5 |

FACILE teinte aussi les armoires du produit demandé par le carton le plus urgent.

## Vies

3 cœurs (`START_LIVES`). Carton raté au stage 1 : −1. 0 cœur : fin de partie. Un cœur est offert toutes les `HEART_STREAK` (8) expéditions d'affilée s'il manque une vie (`is_heart_reward`). Le stage 3 a ses propres fins (feux rouges, objectif).

## Durées

`get_step_time` : option 1 / 2 / 3 / 5 / 10 min (3 par défaut), **stage 1 seulement**. Stage 2 : colis × 12 s (−0,5 s par niveau, plancher 9 s) × temps de la difficulté. Stage 3 : 30 s × colis + secondes restées au quai (`dock_time_left`, zéro si un colis est perdu).

## Flotte (`VEHICLES`, `fleet_*`)

24 quarts de place à répartir. Statistiques de conduite dans STAGE3.md.

| Type | Quarts | Colis |
|---|---|---|
| `truck_big` | 4 | 6 |
| `truck_med` | 4 | 4 |
| `car` | 2 | 2 |
| `scooter` | 1 | 1 |

## Langues

- `LANGUAGES` = en, fr ; langue du système par défaut ; `next_language()`.
- Label et Button traduisent seuls leur clé. Texte composé : `tr("CLE") % valeur` avec `auto_translate_mode = DISABLED`.
- Nouvelle clé : l'ajouter au CSV (guillemets si virgule), puis `godot --headless --import`.

## Son et transitions

`GlobalAudio` : `play_sfx(nom, variation, volume, hauteur)`, `play_music`, `play_jingle`, `duck_music`, `set_music_tempo` (accéléré à 1 cœur), touche M. `GlobalTransition.change_scene(path)` : fondu entre scènes.

## Fichiers sauvegardés (`user://`)

- `scores.cfg` : `scores/list` = [{score, shipped, difficulty, date, run}], trié, 10 max ; `run_id` = dernière partie.
- `settings.cfg` : `game/difficulty`, `game/language`. `controls.cfg` : `controls/keys`, `buttons`, `layout`, `touch`. `audio.cfg` : GlobalAudio.
