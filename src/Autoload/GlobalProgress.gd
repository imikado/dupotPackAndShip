extends Node

## Progression gardee d'une partie a l'autre (user://progress.cfg), separee du
## score : portefeuille, achats, equipement, succes et statistiques. Chaque
## changement est enregistre aussitot.

const PROGRESS_PATH := "user://progress.cfg"
# Part du score versee au portefeuille : 1 / EARN_DIVISOR
const EARN_DIVISOR := 10
const DEFAULT_STATS := {"games": 0, "deliveries": 0, "best_throw": 0.0, "best_combo": 0}

# Chemin modifiable (tests et outils)
var progress_path := PROGRESS_PATH

var wallet := 0
var unlocked: Array[String] = []
# Emplacement -> id equipe
var equipped := {}
var achievements: Array[String] = []
var stats: Dictionary = DEFAULT_STATS.duplicate()
# Faux tant que la premiere ville n'est pas terminee : premier cycle guide
var tutorial_done := false


func _ready() -> void:
	load_progress()


## Fichier absent ou abime : valeurs par defaut (une valeur d'un autre type
## que prevu est ignoree)
func load_progress() -> void:
	wallet = 0
	unlocked.clear()
	equipped = {}
	achievements.clear()
	stats = DEFAULT_STATS.duplicate()
	tutorial_done = false
	var config := ConfigFile.new()
	if !FileAccess.file_exists(progress_path) or config.load(progress_path) != OK:
		return
	var value: Variant = config.get_value("progress", "wallet", 0)
	if value is int:
		wallet = maxi(value, 0)
	_read_ids(config.get_value("progress", "unlocked", []), unlocked)
	_read_ids(config.get_value("progress", "achievements", []), achievements)
	value = config.get_value("progress", "equipped", {})
	if value is Dictionary:
		for slot: Variant in value:
			if slot is String and value[slot] is String:
				equipped[slot] = value[slot]
	value = config.get_value("progress", "tutorial_done", false)
	if value is bool:
		tutorial_done = value
	value = config.get_value("progress", "stats", {})
	if value is Dictionary:
		for key: String in DEFAULT_STATS:
			if typeof(value.get(key)) == typeof(DEFAULT_STATS[key]):
				stats[key] = value[key]


func _read_ids(value: Variant, into: Array[String]) -> void:
	if value is Array:
		for id: Variant in value:
			if id is String and !into.has(id):
				into.append(id)


func _save() -> void:
	var config := ConfigFile.new()
	config.set_value("progress", "wallet", wallet)
	config.set_value("progress", "unlocked", unlocked)
	config.set_value("progress", "equipped", equipped)
	config.set_value("progress", "achievements", achievements)
	config.set_value("progress", "stats", stats)
	config.set_value("progress", "tutorial_done", tutorial_done)
	config.save(progress_path)


func earn(amount: int) -> void:
	if amount <= 0:
		return
	wallet += amount
	_save()


## false (et rien n'est debite) si le portefeuille ne suffit pas
func spend(amount: int) -> bool:
	if amount < 0 or amount > wallet:
		return false
	wallet -= amount
	_save()
	return true


func unlock(id: String) -> void:
	if unlocked.has(id):
		return
	unlocked.append(id)
	_save()


func is_unlocked(id: String) -> bool:
	return unlocked.has(id)


## Seul un objet debloque s'equipe ; id vide : l'emplacement revient au defaut
func equip(slot: String, id: String) -> void:
	if id == "":
		equipped.erase(slot)
	elif is_unlocked(id):
		equipped[slot] = id
	else:
		return
	_save()


## true la premiere fois seulement
func add_achievement(id: String) -> bool:
	if achievements.has(id):
		return false
	achievements.append(id)
	_save()
	return true


## Premiere ville terminee : plus de premier cycle guide
func finish_tutorial() -> void:
	if tutorial_done:
		return
	tutorial_done = true
	_save()


## Tout premier lancement : ni tutoriel termine ni partie jouee
func is_first_launch() -> bool:
	return !tutorial_done and stats.games == 0


## Fin d'une partie enregistree : statistiques et gain ; renvoie le montant gagne
func record_run(score: int, deliveries: int, best_throw: float, best_combo: int) -> int:
	stats.games += 1
	stats.deliveries += deliveries
	stats.best_throw = maxf(stats.best_throw, best_throw)
	stats.best_combo = maxi(stats.best_combo, best_combo)
	@warning_ignore("integer_division")
	var earned := maxi(score, 0) / EARN_DIVISOR
	wallet += earned
	_save()
	return earned
