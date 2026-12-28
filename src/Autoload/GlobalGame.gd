extends Node

## Partie en cours, difficulte et tableau des meilleurs scores.
## Les regles reprennent GamePlay.java de Logistique en Folie.

const SCORES_PATH := "user://scores.cfg"
const SETTINGS_PATH := "user://settings.cfg"
# Modifiable : les tests n'ecrivent jamais les vrais reglages
var settings_path := SETTINGS_PATH
# Options SECOUSSES et VIBRATIONS (lues par GlobalFeel)
var screen_shake := true
var vibration := true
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
# Prix de chaque produit : le chiffre d'affaires (CA) d'une commande est la
# somme des prix de ses produits
const PRODUCT_PRICES := {CAMERA: 30, USBKEY: 10, TABLET: 50, HEADPHONES: 25}

const BELT_SLOTS := 6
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

# Commandes speciales : doree (peu de temps, CA x3), fragile (pas de
# lancer), geante (les 4 produits)
enum OrderKind { NORMAL, GOLD, FRAGILE, GIANT }
const GOLD_LEVEL := 2
const GOLD_CHANCE := 0.12
const GOLD_TIME_FACTOR := 0.6
const GOLD_CA_FACTOR := 3
const FRAGILE_LEVEL := 3
const FRAGILE_CHANCE := 0.15
const GIANT_LEVEL := 5
const GIANT_CHANCE := 0.10
# Niveau 1 : la commande de ce rang est toujours doree
const FIRST_GOLD_ORDER := 3

# Stages : chaque niveau (cycle) se joue en 3 etapes — remplissage des
# cartons, chargement des vehicules, livraison en ville — avec un temps
# par etape reglable dans les OPTIONS
const STEP_MINUTES_CHOICES := [1, 2, 3, 5, 10]
const DEFAULT_STEP_MINUTES := 2

# Flotte du step 2 : le parking offre 6 emplacements (24 quarts) ; le joueur
# compose sa flotte. quarters = place occupee, capacity = colis transportes ;
# conduite en ville (step 3) : accel, top_speed, turn, brake, crash_keep (part
# de vitesse gardee au choc) ; perk = cle de la ligne d'atout du choix de flotte ;
# cost = prix d'une sortie en ville ; electric = moteur electrique
const FLEET_QUARTERS := 24
const VEHICLES := {
	"truck_big": {"quarters": 4, "capacity": 6, "sprite_dir": "big_truck", "accel": 45.0, "top_speed": 90.0, "turn": 2.4, "steer_rate": 3.5, "grip": 7.0, "brake": 140.0, "crash_keep": 0.6, "fragility": 0.5, "color": Color(0.85, 0.3, 0.3), "name": "VEHICLE_TRUCK_BIG", "perk": "PERK_TRUCK_BIG", "cost": 90, "electric": false},
	"truck_med": {"quarters": 4, "capacity": 4, "sprite_dir": "truck", "accel": 80.0, "top_speed": 115.0, "turn": 3.1, "steer_rate": 5.0, "grip": 9.0, "brake": 200.0, "crash_keep": 0.45, "fragility": 0.7, "color": Color(0.35, 0.55, 0.85), "name": "VEHICLE_TRUCK_MED", "perk": "PERK_TRUCK_MED", "cost": 60, "electric": false},
	"car": {"quarters": 2, "capacity": 2, "sprite_dir": "car", "accel": 120.0, "top_speed": 160.0, "turn": 4.0, "steer_rate": 7.0, "grip": 11.0, "brake": 260.0, "crash_keep": 0.3, "fragility": 1.0, "color": Color(0.35, 0.75, 0.45), "name": "VEHICLE_CAR", "perk": "PERK_CAR", "cost": 30, "electric": false},
	"ecar": {"quarters": 2, "capacity": 2, "sprite_dir": "ecar", "accel": 165.0, "top_speed": 145.0, "turn": 4.0, "steer_rate": 7.0, "grip": 11.0, "brake": 260.0, "crash_keep": 0.28, "fragility": 1.1, "color": Color(0.3, 0.85, 0.85), "name": "VEHICLE_ECAR", "perk": "PERK_ECAR", "cost": 10, "electric": true, "locked": true},
	"scooter": {"quarters": 1, "capacity": 1, "sprite_dir": "scooter", "accel": 200.0, "top_speed": 130.0, "turn": 4.8, "steer_rate": 10.0, "grip": 15.0, "brake": 300.0, "crash_keep": 0.1, "fragility": 1.6, "color": Color(1.0, 0.84, 0.36), "name": "VEHICLE_SCOOTER", "perk": "PERK_SCOOTER", "cost": 4, "electric": true},
}
# Ordre d'affichage du choix de flotte (du plus gros au plus petit)
const VEHICLE_ORDER := ["truck_big", "truck_med", "car", "ecar", "scooter"]
# Tournee 100 % electrique : part du CA livre offerte en plus
const GREEN_BONUS := 0.10

# Bonus poses au sol de temps en temps
const POWERUPS := ["coffee", "clock", "heart", "backpack"]
const POWERUP_FIRST_DELAY := 20.0
const POWERUP_INTERVAL := Vector2(18, 28)
const POWERUP_LIFETIME := 10.0
const COFFEE_TIME := 10.0
const CLOCK_TIME := 5.0
const HEART_CHANCE := 0.20
# Sac a dos : Gordon porte 2 produits pendant ce temps
const BACKPACK_TIME := 12.0
const BACKPACK_CAPACITY := 2
# Coeur garanti : colis d'affilee (si une vie manque)
const HEART_STREAK := 8
# Coeur ramasse alors que les vies sont pleines : converti en CA (BUG-05)
const HEART_BONUS_POINTS := 25
# Produits poses par terre : duree de vie et nombre max
const FLOOR_ITEM_LIFETIME := 30.0
const FLOOR_ITEM_MAX := 6

# Evenements d'entrepot a partir du niveau EVENT_LEVEL (les EARLY_EVENTS
# seuls, puis tous des ALL_EVENTS_LEVEL). Au niveau 1, un seul mouton,
# apres FIRST_SHEEP_DELAY secondes de jeu
const EVENT_LEVEL := 2
const ALL_EVENTS_LEVEL := 3
const FIRST_SHEEP_DELAY := Vector2(40, 50)
const EVENT_INTERVAL := Vector2(25, 40)
const EVENTS := ["puddle", "broken_shelf", "rush", "double", "sheep"]
const EARLY_EVENTS := ["puddle", "sheep", "rush"]
# Mouton endormi : nombre de sommes (il change de place entre chacun), duree
# d'un somme, allees ou il se couche (y des pieds)
const SHEEP_NAPS := 3
const SHEEP_NAP_TIME := 5.0
const SHEEP_AISLE_Y := Vector2(114, 128)
const SHEEP_BELT_Y := 200.0
# Bonus livres par le T-Rex et son chariot, allees qu'il emprunte (y des pieds)
const TREX_POWERUPS := ["coffee", "clock", "backpack"]
const TREX_LANES := [122.0, 202.0]
const PUDDLE_TIME := 15.0
const BROKEN_SHELF_TIME := 10.0
const RUSH_TIME := 8.0
const RUSH_FACTOR := 1.5
const ORDER_DELAYS := {1: 9.0, 2: 7.5, 3: 7.5, 4: 7.5, 5: 7.5, 6: 7.0}
const ORDER_DELAY_PER_ITEM := 1.5
const ORDER_DELAY_PER_BOX := 0.3
# Plus aucun carton en attente : le suivant arrive au plus tard apres
const EMPTY_BELT_DELAY := 2.5
# Pause apres un changement de niveau, avant la commande suivante
const LEVEL_UP_DELAY := 4.0
# Reassort : delai avant le depart du T-Rex, plus long a chaque niveau
const RESTOCK_DELAY := 0.5
const RESTOCK_DELAY_PER_LEVEL := 0.25
# Apres le dernier palier : rythme (delai entre commandes) et temps des cartons
# diminuent a chaque colis expedie, jusqu'a un plancher
const ENDLESS_DELAY_STEP := 0.02
const ENDLESS_MIN_DELAY := 0.55
const ENDLESS_TIME_STEP := 0.01
const ENDLESS_MIN_TIME := 0.7
const LEVEL_SUBTITLES := {
	2: "LEVEL_SUB_2",
	3: "LEVEL_SUB_3",
	4: "LEVEL_SUB_4",
	5: "LEVEL_SUB_5",
	6: "LEVEL_SUB_6",
}
const MAX_LEVEL := 6
# Journees speciales (stage 1) : des DAY_FIRST_LEVEL, une chance sur deux
const DAY_MODES: Array[String] = ["blackout", "ice", "black_friday", "inspection"]
const DAY_FIRST_LEVEL := 3
const DAY_CHANCE := 0.5
const BLACK_FRIDAY_DELAY := 0.7
# Premier cycle guide : les commandes arrivent moins vite
const TUTORIAL_DELAY := 1.3
const BLACK_FRIDAY_CA := 1.25
const INSPECTION_DELAY := 8.0
const INSPECTION_FINE := 5
const INSPECTION_BONUS := 60
# Teinte de l'entrepot et du quai la nuit : legere, les produits restent distincts
const NIGHT_TINT := Color(0.74, 0.78, 1.0)

enum Difficulty { EASY = 1, NORMAL = 2, HARD = 3 }
const DIFFICULTY_NAMES := {Difficulty.EASY: "DIFFICULTY_EASY", Difficulty.NORMAL: "DIFFICULTY_NORMAL", Difficulty.HARD: "DIFFICULTY_HARD"}
# Reglages par difficulte : temps des cartons, delai entre commandes, bonus
const DIFFICULTY_TUNING := {
	Difficulty.EASY: {"time": 1.25, "delay": 1.15, "score": 0.75},
	Difficulty.NORMAL: {"time": 1.0, "delay": 1.0, "score": 1.0},
	Difficulty.HARD: {"time": 0.85, "delay": 0.9, "score": 1.5},
}

# Langues traduites (colonnes de src/Locales/translations.csv)
const LANGUAGES := ["en", "fr"]
const LANGUAGE_NAMES := {"en": "ENGLISH", "fr": "FRANCAIS"}
const DEFAULT_LANGUAGE := "en"

## Part des colis rendue par la vente de secours
const RESCUE_RATIO := 0.25

var difficulty: int = Difficulty.NORMAL
var language := DEFAULT_LANGUAGE
var step_minutes := DEFAULT_STEP_MINUTES
# Le score est le CA livre (cumule sur les cycles)
var score := 0
var shipped := 0
var lives := START_LIVES
# Cycle (niveau) en cours : 1 cycle = 3 stages (remplissage, chargement, livraison)
var level := 1
# Journee speciale du niveau (DAY_MODES), "" = journee ordinaire
var day_mode := ""
# CA du cycle en cours : commandes recues, mis en colis, charge dans les
# vehicules, livre aux clients
var ca_orders := 0
var ca_boxed := 0
var ca_trucked := 0
var ca_delivered := 0
# Bonus du stage 1 (combo, express, lancers), verse au CA livre a la fin du
# stage ; hors de ca_boxed pour garder l'entonnoir juste
var stage_bonus := 0
# Vrai une fois stage_bonus verse au CA livre
var stage_bonus_paid := false
# Vente de secours (defaite ou abandon) : montant, une seule par partie
var last_rescue := 0
var rescue_done := false
# La partie est deja au tableau des scores
var run_saved := false
# Records de la partie : plus longue serie et plus long lancer reussi (px)
var best_combo := 0
var best_throw := 0.0
# Clients livres pendant la partie (statistiques)
var deliveries := 0
# Montant verse au portefeuille par la derniere partie enregistree
var last_earned := 0
# Cartes d'amelioration prises pendant la partie (ids d'Upgrades.CARDS)
var upgrades: Array[String] = []
# Contrats de la partie (Contracts.LIST) et leur avancement
var contracts: Array[String] = []
var contract_progress := {}
# Un produit a ete brise pendant le cycle
var product_broken := false
# Carte POT DE VIN : feux grilles deja pardonnes dans le cycle
var bribes_used := 0
# Flotte choisie pour le cycle (cles de VEHICLES, dans l'ordre du parking)
var fleet: Array[String] = []
# Colis complets transferes de l'entrepot (step 1) au quai de chargement
# (step 2) : Warehouse y depose les noeuds Box, LoadingDock les consomme
var dock_boxes: Array[Box] = []
# Flotte chargee partant en ville (step 3) : [{kind, boxes: [{ca, address}]}]
var delivery_fleet: Array[Dictionary] = []
## Secondes restees au chrono du quai, ajoutees au chrono de la livraison
var dock_time_left := 0
# Vrai entre la fin du step 3 et le retour a l'entrepot : le cycle continue,
# la partie n'est pas remise a zero
var returning_from_city := false
# Tests unitaires : les changements de scene Warehouse <-> Ville sont coupes
var test_mode := false
# Lance avec la variable d'environnement DEBUG=1 : le menu propose d'aller
# directement au step 2 ou 3
var debug_mode := OS.get_environment("DEBUG") == "1"
# Partie demarree par un raccourci debug : son score n'est pas enregistre
var debug_run := false
# Identifie la derniere partie dans le tableau des scores
var run_id := ""
# Fichier des scores (modifiable pour les tests)
var scores_path := SCORES_PATH


func _ready() -> void:
	# Par defaut, la langue du systeme si elle est traduite
	var system_language := OS.get_locale_language()
	language = system_language if LANGUAGES.has(system_language) else DEFAULT_LANGUAGE
	load_settings()


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(settings_path) == OK:
		difficulty = config.get_value("game", "difficulty", Difficulty.NORMAL)
		var saved = config.get_value("game", "language", language)
		if LANGUAGES.has(saved):
			language = saved
		var minutes: int = config.get_value("game", "step_minutes", DEFAULT_STEP_MINUTES)
		if minutes in STEP_MINUTES_CHOICES:
			step_minutes = minutes
		screen_shake = config.get_value("game", "screen_shake", true)
		vibration = config.get_value("game", "vibration", true)
	TranslationServer.set_locale(language)


func reset_game() -> void:
	score = 0
	shipped = 0
	lives = START_LIVES
	run_id = ""
	level = 1
	day_mode = ""
	ca_delivered = 0
	delivery_fleet = []
	dock_time_left = 0
	dock_boxes = []
	returning_from_city = false
	debug_run = false
	best_combo = 0
	best_throw = 0.0
	deliveries = 0
	last_earned = 0
	upgrades.clear()
	contracts = Contracts.draw()
	contract_progress = {}
	last_rescue = 0
	rescue_done = false
	run_saved = false
	reset_cycle()


## Compteurs de CA du cycle (remis a zero a chaque stage de remplissage)
func reset_cycle() -> void:
	bribes_used = 0
	product_broken = false
	ca_orders = 0
	ca_boxed = 0
	ca_trucked = 0
	stage_bonus = 0
	stage_bonus_paid = false
	fleet = []
	dock_boxes = []
	# La flotte chargee du cycle precedent ne repart pas en ville
	delivery_fleet = []
	dock_time_left = 0


## Raccourci debug : partie neuve au step 2, le quai recoit des colis complets
## (la flotte est choisie a l'arrivee)
func debug_start_dock(count := 8) -> void:
	reset_game()
	debug_run = true
	for i in count:
		var box := Box.create()
		box.setup(get_order_template(3, i), i + 1)
		# Carton ferme : ship() a besoin des noeuds, donc a l'ajout en scene
		box.ready.connect(box.ship, CONNECT_ONE_SHOT)
		dock_boxes.append(box)
		ca_orders += box.ca
		ca_boxed += box.ca
	shipped = count


## Raccourci debug : partie neuve au step 3, une flotte chargee part en ville
func debug_start_city() -> void:
	reset_game()
	debug_run = true
	fleet.assign(["truck_med", "car", "scooter"])
	var count := 0
	for kind in fleet:
		count += int(VEHICLES[kind].capacity)
	var addresses := CityLayout.draw_addresses(count)
	for kind in fleet:
		var boxes: Array = []
		for i in int(VEHICLES[kind].capacity):
			var ca := ca_order(get_order_template(3, shipped))
			boxes.append({"ca": ca, "address": addresses.pop_back()})
			ca_trucked += ca
			shipped += 1
		delivery_fleet.append({"kind": kind, "boxes": boxes})
	ca_orders = ca_trucked
	ca_boxed = ca_trucked


## Vehicules proposes au choix de flotte : les verrouilles (voiture
## electrique) seulement une fois achetes a la boutique
func available_vehicles() -> Array:
	return VEHICLE_ORDER.filter(func(kind: String) -> bool:
		return !VEHICLES[kind].get("locked", false) or GlobalProgress.is_unlocked(kind))


## Quarts d'emplacement occupes par une flotte
func fleet_quarters(fleet_list: Array) -> int:
	var total := 0
	for kind in fleet_list:
		total += int(VEHICLES.get(kind, {}).get("quarters", 0))
	return total


## La flotte tient-elle sur les 6 emplacements du parking ?
func fleet_fits(fleet_list: Array) -> bool:
	return fleet_quarters(fleet_list) <= FLEET_QUARTERS


## Nombre total de colis que la flotte peut emporter
func fleet_capacity(fleet_list: Array) -> int:
	var total := 0
	for kind in fleet_list:
		total += int(VEHICLES.get(kind, {}).get("capacity", 0))
	return total


## Prix d'une sortie de la flotte, avant le facteur de difficulte
func fleet_cost(fleet_list: Array) -> int:
	var total := 0
	for kind in fleet_list:
		total += int(VEHICLES.get(kind, {}).get("cost", 0))
	return total


## Flotte non vide et entierement electrique ?
func is_green_fleet(kinds: Array) -> bool:
	return !kinds.is_empty() and kinds.all(
			func(kind) -> bool: return VEHICLES.get(kind, {}).get("electric", false))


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


func set_step_minutes(value: int) -> void:
	if !(value in STEP_MINUTES_CHOICES):
		return
	step_minutes = value
	_save_settings()


func next_step_minutes() -> void:
	set_step_minutes(STEP_MINUTES_CHOICES[(STEP_MINUTES_CHOICES.find(step_minutes) + 1) % STEP_MINUTES_CHOICES.size()])


## Duree d'un stage en secondes
func get_step_time() -> float:
	return step_minutes * 60.0


func _save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("game", "difficulty", difficulty)
	config.set_value("game", "language", language)
	config.set_value("game", "step_minutes", step_minutes)
	config.set_value("game", "screen_shake", screen_shake)
	config.set_value("game", "vibration", vibration)
	config.save(settings_path)


func toggle_screen_shake() -> void:
	screen_shake = !screen_shake
	_save_settings()


func toggle_vibration() -> void:
	vibration = !vibration
	_save_settings()


func next_difficulty() -> void:
	set_difficulty(difficulty % 3 + 1)


func get_difficulty_name() -> String:
	return DIFFICULTY_NAMES[difficulty]


func get_level() -> int:
	return level


## Cycles boucles au-dela du dernier palier (rythme infini)
func get_endless_steps() -> int:
	return maxi(0, level - MAX_LEVEL)


## Facteur du delai entre commandes : diminue a chaque colis apres le niveau max
func get_endless_delay_factor() -> float:
	return maxf(ENDLESS_MIN_DELAY, 1.0 - ENDLESS_DELAY_STEP * get_endless_steps())


## Facteur du temps des cartons : diminue plus doucement
func get_endless_time_factor() -> float:
	return maxf(ENDLESS_MIN_TIME, 1.0 - ENDLESS_TIME_STEP * get_endless_steps())


## Tire la journee speciale du niveau (au passage de niveau) : jamais deux fois
## la meme de suite ; rng impose le tirage dans un test
func roll_day(new_level: int, rng: RandomNumberGenerator = null) -> String:
	var previous := day_mode
	day_mode = ""
	if new_level < DAY_FIRST_LEVEL:
		return day_mode
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	if rng.randf() < DAY_CHANCE:
		var choices := DAY_MODES.filter(func(mode: String): return mode != previous)
		day_mode = choices[rng.randi_range(0, choices.size() - 1)]
	return day_mode


## CA (commandes et bonus) module par la difficulte
## Un niveau sur deux se joue de nuit : les niveaux pairs
func is_night(level: int) -> bool:
	return level % 2 == 0


## Teinte du CanvasModulate des scenes a plat : blanc le jour
func canvas_tint(level: int) -> Color:
	return NIGHT_TINT if is_night(level) else Color.WHITE


## Sous-titre de la banniere de niveau : JOUR ou NUIT, puis la nouveaute
func level_banner_subtitle(level: int) -> String:
	var text := tr("TIME_NIGHT" if is_night(level) else "TIME_DAY")
	if LEVEL_SUBTITLES.has(level):
		text += " - " + tr(LEVEL_SUBTITLES[level])
	return text


func scale_points(points: int) -> int:
	return roundi(points * float(DIFFICULTY_TUNING[difficulty].score))


## Delai avant le depart du T-Rex de reassort
func get_restock_delay(level: int) -> float:
	return RESTOCK_DELAY + RESTOCK_DELAY_PER_LEVEL * (level - 1)


## Un coeur est offert tous les HEART_STREAK colis d'affilee s'il manque une vie
func is_heart_reward(streak: int, current_lives: int) -> bool:
	return streak > 0 and streak % HEART_STREAK == 0 and current_lives < START_LIVES


## Multiplicateur d'expedition selon la serie en cours
static func combo_factor(streak: int) -> float:
	if streak >= 10:
		return 3.0
	if streak >= 6:
		return 2.0
	if streak >= 3:
		return 1.5
	return 1.0


func get_order_template(level: int, index: int) -> Array:
	var templates: Array = ORDER_TEMPLATES[mini(level, MAX_LEVEL)]
	return templates[index % templates.size()]


## Delai avant la commande suivante : delai du niveau, +1,5 s par produit
## en plus dans la derniere commande, +30 % par carton deja en attente,
## et un peu de hasard pour que les arrivees ne tombent pas en rythme.
func get_order_delay(level: int, waiting := 0, last_items := 1) -> float:
	var delay: float = ORDER_DELAYS[mini(level, MAX_LEVEL)] + ORDER_DELAY_PER_ITEM * (last_items - 1)
	delay *= 1.0 + ORDER_DELAY_PER_BOX * waiting
	delay *= float(DIFFICULTY_TUNING[difficulty].delay) * get_endless_delay_factor()
	if day_mode == "black_friday":
		delay *= BLACK_FRIDAY_DELAY
	if !GlobalProgress.tutorial_done:
		delay *= TUTORIAL_DELAY
	return delay * randf_range(0.85, 1.15)


## Produits en jeu : les 3 de depart, puis le casque des HEADPHONES_LEVEL
func products_for_level(level: int) -> Array:
	return PRODUCTS if level >= HEADPHONES_LEVEL else PRODUCTS.slice(0, 3)


func has_upgrade(id: String) -> bool:
	return upgrades.has(id)


## Type de la prochaine commande selon le niveau ; forced (0 a 1) impose le
## tirage dans un test
func roll_order_kind(level: int, forced := -1.0) -> int:
	var roll := forced if forced >= 0.0 else randf()
	if level >= GIANT_LEVEL:
		if roll < GIANT_CHANCE:
			return OrderKind.GIANT
		roll -= GIANT_CHANCE
	# Carte SOIGNEUX : fragiles plus frequentes, des le niveau en cours
	var careful := has_upgrade("careful")
	if level >= FRAGILE_LEVEL or careful:
		var fragile := FRAGILE_CHANCE * (Upgrades.CAREFUL_CHANCE if careful else 1.0)
		if roll < fragile:
			return OrderKind.FRAGILE
		roll -= fragile
	var gold := GOLD_CHANCE * (Upgrades.LUXURY_GOLD_CHANCE if has_upgrade("luxury") else 1.0)
	if level >= GOLD_LEVEL and roll < gold:
		return OrderKind.GOLD
	return OrderKind.NORMAL


## Type de la commande de rang `number` (1 = la premiere du cycle)
func order_kind_for(level: int, number: int) -> int:
	if level == 1 and number == FIRST_GOLD_ORDER:
		return OrderKind.GOLD
	return roll_order_kind(level)


## Commande geante : les 4 produits, dans le desordre
func giant_items() -> Array:
	var items := PRODUCTS.duplicate()
	items.shuffle()
	return items


## Temps pour remplir un carton : 12 s + 6 s par produit (moins pour un dore),
## modules par la difficulte et le rythme infini
func get_order_time(item_count: int, kind := OrderKind.NORMAL) -> float:
	var time: float = (12.0 + 6.0 * item_count) * float(DIFFICULTY_TUNING[difficulty].time) * get_endless_time_factor()
	return time * GOLD_TIME_FACTOR if kind == OrderKind.GOLD else time


## CA d'une commande : somme des prix des produits, x3 pour une commande doree
func ca_order(items: Array, kind := OrderKind.NORMAL) -> int:
	var total := 0
	for product in items:
		total += int(PRODUCT_PRICES.get(product, 0))
	if kind == OrderKind.GOLD:
		total *= GOLD_CA_FACTOR
	elif kind == OrderKind.FRAGILE and has_upgrade("careful"):
		total *= Upgrades.CAREFUL_CA
	elif kind == OrderKind.NORMAL and has_upgrade("luxury"):
		total = roundi(total * Upgrades.LUXURY_NORMAL_CA)
	if day_mode == "black_friday":
		total = roundi(total * BLACK_FRIDAY_CA)
	return scale_points(total)


## Bonus a faire apparaitre ; le coeur est rare et seulement s'il en manque un
func roll_powerup(lives: int) -> String:
	if lives < START_LIVES and randf() < HEART_CHANCE:
		return "heart"
	return ["coffee", "clock", "backpack"].pick_random()


## Evenements possibles a ce niveau (le mouton du niveau 1 est a part)
func events_for_level(level: int) -> Array:
	if level < EVENT_LEVEL:
		return []
	return EVENTS if level >= ALL_EVENTS_LEVEL else EARLY_EVENTS


## Evenement tire au hasard, a partir d'EVENT_LEVEL
func roll_event(level: int) -> String:
	return events_for_level(level).pick_random()


## Attente avant le premier evenement d'un stage
func first_event_delay(level: int) -> float:
	var delay := FIRST_SHEEP_DELAY if level == 1 else EVENT_INTERVAL
	return randf_range(delay.x, delay.y)


# --- meilleurs scores ---------------------------------------------------------

func get_high_scores() -> Array:
	var config := ConfigFile.new()
	if config.load(scores_path) != OK:
		return []
	var list: Array = config.get_value("scores", "list", [])
	list.sort_custom(func(a, b): return a.score > b.score)
	return list


func get_best_score() -> int:
	var list := get_high_scores()
	return 0 if list.is_empty() else int(list[0].score)


## Vente de secours : 25 % de ce qui est emballe (et du bonus pas encore
## verse) rejoint le CA livre ; un second appel ne rapporte rien
func rescue_sale() -> int:
	if rescue_done:
		return 0
	rescue_done = true
	var unpaid := 0 if stage_bonus_paid else stage_bonus
	last_rescue = int(round((ca_boxed + unpaid) * RESCUE_RATIO))
	ca_delivered += last_rescue
	score = ca_delivered
	return last_rescue


## Une entree par partie : les appels suivants sont ignores
func save_score() -> void:
	if run_saved or debug_run or (score <= 0 and shipped <= 0):
		return
	run_saved = true
	run_id = str(Time.get_unix_time_from_system()) + "-" + str(randi())
	var list := get_high_scores()
	list.append({
		"score": score,
		"shipped": shipped,
		"difficulty": difficulty,
		"minutes": step_minutes,
		"date": Time.get_datetime_string_from_system(false, true),
		"run": run_id,
	})
	list.sort_custom(func(a, b): return a.score > b.score)
	list = list.slice(0, MAX_SCORES)
	var config := ConfigFile.new()
	config.set_value("scores", "list", list)
	config.save(scores_path)
	last_earned = GlobalProgress.record_run(score, deliveries, best_throw, best_combo)


# Rang de la derniere partie dans le tableau, 0 si elle n'y est pas
func get_last_rank() -> int:
	if run_id == "":
		return 0
	var list := get_high_scores()
	for i in list.size():
		if list[i].get("run", "") == run_id:
			return i + 1
	return 0
