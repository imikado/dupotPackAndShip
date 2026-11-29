extends Node

## Partie en cours, difficulte et tableau des meilleurs scores.
## Les regles reprennent GamePlay.java de Logistique en Folie.

const SCORES_PATH := "user://scores.cfg"
const SETTINGS_PATH := "user://settings.cfg"
const MAX_SCORES := 10
const START_LIVES := 3

const CAMERA := "camera"
const TABLET := "tablet"
const USBKEY := "usbkey"
# 4e produit, en jeu a partir du niveau HEADPHONES_LEVEL
const HEADPHONES := "headphones"
const PRODUCTS := [CAMERA, USBKEY, TABLET, HEADPHONES]
const HEADPHONES_LEVEL := 4
# Produits ranges dans leur propre armoire (Shelf.reserved), jamais ailleurs
const RESERVED_PRODUCTS := [HEADPHONES]
# Casques par tablette de leur armoire
const HEADPHONES_CAPACITY := 2
# Cles de traduction (src/Locales/translations.csv)
const PRODUCT_NAMES := {CAMERA: "PRODUCT_CAMERA", TABLET: "PRODUCT_TABLET", USBKEY: "PRODUCT_USBKEY", HEADPHONES: "PRODUCT_HEADPHONES"}

const BELT_SLOTS := 6
# 5 points par produit dans un carton complet
const POINTS_PER_ITEM := 5
# Cartons de petits produits poses sur chaque tablette
const SLOT_CAPACITY := 4
# Stock d'un produit (depart et reassort) : peu de cartons, repartis entre les
# deux rangees pour obliger a alterner : 2 dans l'armoire du bas, 1 en haut
const STOCK_BOTTOM := 2
const STOCK_TOP := 1

# Courbe de difficulte : commandes jouees en boucle par niveau et delai entre
# deux commandes. On commence par 1 produit de chaque couleur, puis 2, puis 3.
# Le casque (HEADPHONES) arrive au niveau 4.
const ORDER_TEMPLATES := {
	1: [[USBKEY], [TABLET], [CAMERA]],
	2: [[CAMERA], [USBKEY], [TABLET], [USBKEY], [CAMERA], [TABLET]],
	3: [[USBKEY, CAMERA], [TABLET], [CAMERA, TABLET], [USBKEY], [TABLET, USBKEY], [CAMERA]],
	4: [[HEADPHONES], [USBKEY, CAMERA], [CAMERA, HEADPHONES], [TABLET, USBKEY], [HEADPHONES, TABLET], [CAMERA, USBKEY]],
	5: [[USBKEY, CAMERA, TABLET], [HEADPHONES, USBKEY], [TABLET, CAMERA, HEADPHONES], [CAMERA, USBKEY], [HEADPHONES, TABLET, CAMERA]],
	6: [[USBKEY, CAMERA, HEADPHONES], [CAMERA, TABLET, USBKEY], [HEADPHONES, CAMERA], [TABLET, HEADPHONES, USBKEY], [USBKEY, TABLET, CAMERA]],
}

# Commandes speciales : doree (peu de temps, points x3), fragile (pas de
# lancer), geante (les 4 produits)
enum OrderKind { NORMAL, GOLD, FRAGILE, GIANT }
const GOLD_LEVEL := 2
const GOLD_CHANCE := 0.12
const GOLD_TIME_FACTOR := 0.6
const GOLD_POINTS_FACTOR := 3
const FRAGILE_LEVEL := 3
const FRAGILE_CHANCE := 0.15
const GIANT_LEVEL := 5
const GIANT_CHANCE := 0.10

# Serie de colis sans rater : multiplicateur x2 des 3, x3 des 6, x4 des 10
const COMBO_STEPS := [3, 6, 10]
# Carton boucle avec au moins la moitie du temps restant : bonus EXPRESS
const EXPRESS_RATIO := 0.5

# Bonus poses au sol de temps en temps
const POWERUPS := ["coffee", "clock", "heart"]
const POWERUP_FIRST_DELAY := 20.0
const POWERUP_INTERVAL := Vector2(18, 28)
const POWERUP_LIFETIME := 10.0
const COFFEE_TIME := 10.0
const CLOCK_TIME := 5.0
const HEART_CHANCE := 0.10

# Evenements d'entrepot a partir du niveau EVENT_LEVEL
const EVENT_LEVEL := 3
const EVENT_INTERVAL := Vector2(25, 40)
const EVENTS := ["puddle", "broken_shelf", "rush", "double", "sheep"]
# Mouton endormi : nombre de sommes (il change de place entre chacun), duree
# d'un somme, allees ou il se couche (y des pieds)
const SHEEP_NAPS := 3
const SHEEP_NAP_TIME := 7.0
const SHEEP_AISLE_Y := Vector2(114, 128)
const SHEEP_BELT_Y := 200.0
# Bonus livres par le T-Rex et son chariot, allees qu'il emprunte (y des pieds)
const TREX_POWERUPS := ["coffee", "clock"]
const TREX_LANES := [122.0, 202.0]
const PUDDLE_TIME := 15.0
const BROKEN_SHELF_TIME := 10.0
const RUSH_TIME := 8.0
const RUSH_FACTOR := 1.5
const ORDER_DELAYS := {1: 9.0, 2: 7.0, 3: 8.0, 4: 9.0, 5: 10.0, 6: 9.0}
const ORDER_DELAY_PER_ITEM := 1.5
const ORDER_DELAY_PER_BOX := 0.3
# Plus aucun carton en attente : le suivant arrive au plus tard apres
const EMPTY_BELT_DELAY := 2.5
# Pause apres un changement de niveau, avant la commande suivante
const LEVEL_UP_DELAY := 4.0
const LEVEL_SUBTITLES := {
	2: "LEVEL_SUB_2",
	3: "LEVEL_SUB_3",
	4: "LEVEL_SUB_4",
	5: "LEVEL_SUB_5",
	6: "LEVEL_SUB_6",
}
const MAX_LEVEL := 6

enum Difficulty { EASY = 1, NORMAL = 2, HARD = 3 }
const DIFFICULTY_NAMES := {Difficulty.EASY: "DIFFICULTY_EASY", Difficulty.NORMAL: "DIFFICULTY_NORMAL", Difficulty.HARD: "DIFFICULTY_HARD"}
# Colis a expedier pour passer aux niveaux 2, 3, 4, 5 et 6
const LEVEL_THRESHOLDS := {
	Difficulty.EASY: [5, 12, 22, 34, 50],
	Difficulty.NORMAL: [3, 8, 15, 24, 36],
	Difficulty.HARD: [2, 5, 9, 14, 20],
}

# Langues traduites (colonnes de src/Locales/translations.csv)
const LANGUAGES := ["en", "fr"]
const LANGUAGE_NAMES := {"en": "ENGLISH", "fr": "FRANCAIS"}
const DEFAULT_LANGUAGE := "en"

var difficulty: int = Difficulty.NORMAL
var language := DEFAULT_LANGUAGE
var score := 0
var shipped := 0
var lives := START_LIVES
# Identifie la derniere partie dans le tableau des scores
var run_id := ""


func _ready() -> void:
	# Par defaut, la langue du systeme si elle est traduite
	var system_language := OS.get_locale_language()
	language = system_language if LANGUAGES.has(system_language) else DEFAULT_LANGUAGE
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		difficulty = config.get_value("game", "difficulty", Difficulty.NORMAL)
		var saved = config.get_value("game", "language", language)
		if LANGUAGES.has(saved):
			language = saved
	TranslationServer.set_locale(language)


func reset_game() -> void:
	score = 0
	shipped = 0
	lives = START_LIVES
	run_id = ""


func set_difficulty(value: int) -> void:
	difficulty = value
	_save_settings()


func set_language(value: String) -> void:
	if !LANGUAGES.has(value):
		return
	language = value
	TranslationServer.set_locale(language)
	_save_settings()


func next_language() -> void:
	set_language(LANGUAGES[(LANGUAGES.find(language) + 1) % LANGUAGES.size()])


func get_language_name() -> String:
	return LANGUAGE_NAMES[language]


func _save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("game", "difficulty", difficulty)
	config.set_value("game", "language", language)
	config.save(SETTINGS_PATH)


func next_difficulty() -> void:
	set_difficulty(difficulty % 3 + 1)


func get_difficulty_name() -> String:
	return DIFFICULTY_NAMES[difficulty]


func get_level() -> int:
	var thresholds: Array = LEVEL_THRESHOLDS[difficulty]
	var level := 1
	for threshold in thresholds:
		if shipped >= threshold:
			level += 1
	return level


func get_order_template(level: int, index: int) -> Array:
	var templates: Array = ORDER_TEMPLATES[level]
	return templates[index % templates.size()]


## Delai avant la commande suivante : delai du niveau, +1,5 s par produit
## en plus dans la derniere commande, +30 % par carton deja en attente,
## et un peu de hasard pour que les arrivees ne tombent pas en rythme.
func get_order_delay(level: int, waiting := 0, last_items := 1) -> float:
	var delay: float = ORDER_DELAYS[level] + ORDER_DELAY_PER_ITEM * (last_items - 1)
	delay *= 1.0 + ORDER_DELAY_PER_BOX * waiting
	return delay * randf_range(0.85, 1.15)


## Produits en jeu : les 3 de depart, puis le casque des HEADPHONES_LEVEL
func products_for_level(level: int) -> Array:
	return PRODUCTS if level >= HEADPHONES_LEVEL else PRODUCTS.slice(0, 3)


## Type de la prochaine commande selon le niveau
func roll_order_kind(level: int) -> int:
	var roll := randf()
	if level >= GIANT_LEVEL:
		if roll < GIANT_CHANCE:
			return OrderKind.GIANT
		roll -= GIANT_CHANCE
	if level >= FRAGILE_LEVEL:
		if roll < FRAGILE_CHANCE:
			return OrderKind.FRAGILE
		roll -= FRAGILE_CHANCE
	if level >= GOLD_LEVEL and roll < GOLD_CHANCE:
		return OrderKind.GOLD
	return OrderKind.NORMAL


## Commande geante : les 4 produits, dans le desordre
func giant_items() -> Array:
	var items := PRODUCTS.duplicate()
	items.shuffle()
	return items


## Temps pour remplir un carton : 12 s + 6 s par produit (moins pour un dore)
func get_order_time(item_count: int, kind := OrderKind.NORMAL) -> float:
	var time := 12.0 + 6.0 * item_count
	return time * GOLD_TIME_FACTOR if kind == OrderKind.GOLD else time


## Points d'un carton complet : 5 par produit, x3 pour un dore
func get_order_points(item_count: int, kind := OrderKind.NORMAL) -> int:
	var points := POINTS_PER_ITEM * item_count
	return points * GOLD_POINTS_FACTOR if kind == OrderKind.GOLD else points


func get_combo_multiplier(streak: int) -> int:
	var multiplier := 1
	for step in COMBO_STEPS:
		if streak >= step:
			multiplier += 1
	return multiplier


func get_express_bonus(points: int) -> int:
	return ceili(points / 2.0)


## Bonus a faire apparaitre ; le coeur est rare et seulement s'il en manque un
func roll_powerup(lives: int) -> String:
	if lives < START_LIVES and randf() < HEART_CHANCE:
		return "heart"
	return ["coffee", "clock"].pick_random()


func roll_event() -> String:
	return EVENTS.pick_random()


# --- meilleurs scores ---------------------------------------------------------

func get_high_scores() -> Array:
	var config := ConfigFile.new()
	if config.load(SCORES_PATH) != OK:
		return []
	var list: Array = config.get_value("scores", "list", [])
	list.sort_custom(func(a, b): return a.score > b.score)
	return list


func get_best_score() -> int:
	var list := get_high_scores()
	return 0 if list.is_empty() else int(list[0].score)


func save_score() -> void:
	if score <= 0:
		return
	run_id = str(Time.get_unix_time_from_system()) + "-" + str(randi())
	var list := get_high_scores()
	list.append({
		"score": score,
		"shipped": shipped,
		"difficulty": difficulty,
		"date": Time.get_datetime_string_from_system(false, true),
		"run": run_id,
	})
	list.sort_custom(func(a, b): return a.score > b.score)
	list = list.slice(0, MAX_SCORES)
	var config := ConfigFile.new()
	config.set_value("scores", "list", list)
	config.save(SCORES_PATH)


# Rang de la derniere partie dans le tableau, 0 si elle n'y est pas
func get_last_rank() -> int:
	if run_id == "":
		return 0
	var list := get_high_scores()
	for i in list.size():
		if list[i].get("run", "") == run_id:
			return i + 1
	return 0
