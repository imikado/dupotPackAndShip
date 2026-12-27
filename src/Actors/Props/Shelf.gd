class_name Shelf
extends StaticBody2D

## Etagere a deux tablettes. Chaque tablette porte jusqu'a SLOT_CAPACITY
## petits cartons d'un meme produit : on en prend un a la fois.
## Origine en bas au centre, pour le tri en Y.

const SIZE := Vector2(64, 48)
# Gordon peut se servir a cette distance de l'etagere
const REACH := 10.0
# Largeur d'un petit carton dans crates-<produit>.png
const CRATE_STEP := 13

# Produit de chaque tablette, "" si elle est vide
var slots: Array[String] = ["", ""]
# Nombre de cartons sur chaque tablette
var counts: Array[int] = [0, 0]

const SCENE := "res://src/Actors/Props/Shelf.tscn"

enum Row { TOP, BOTTOM }

## Rangee de l'armoire : stock de depart (GlobalGame.STOCK_TOP / STOCK_BOTTOM)
## et reassort du T-Rex (2 cartons en bas, 1 en haut)
@export var row := Row.TOP
## Produit pose sur la 1re tablette au debut de la partie ("" = vide)
@export var start_product := ""
## Armoire reservee a un produit (le casque) : lui seul y va, et il ne va
## nulle part ailleurs (GlobalGame.RESERVED_PRODUCTS). Plaque du produit en haut.
@export var reserved := ""
## Cartons par tablette, 0 = automatique (GlobalGame.SLOT_CAPACITY, ou
## HEADPHONES_CAPACITY pour l'armoire du casque)
@export var capacity := 0
## Petit panneau sur pied a gauche de l'armoire : icones de ce qu'elle contient
@export var show_sign := true

# Etagere en panne (evenement) : la scene refuse d'y prendre ou ranger
var broken := false
# Produit en route (reassort apporte par le T-Rex) : l'armoire lui est gardee
var incoming := ""
var _open := true
var _hint := false
var _flash_tween: Tween
const HINT_TINT := Color(1.25, 1.15, 0.75)

@onready var _sprite: Sprite2D = $Sprite
@onready var _crates: Array[Sprite2D] = [$Crates1, $Crates2]
@onready var _tape: Sprite2D = $Tape
@onready var _sign: Node2D = $Sign


## Armoire prete a ajouter a la scene
static func create() -> Shelf:
	return load(SCENE).instantiate()


func _ready() -> void:
	if capacity <= 0:
		capacity = GlobalGame.HEADPHONES_CAPACITY if reserved == GlobalGame.HEADPHONES else GlobalGame.SLOT_CAPACITY
	if !show_sign:
		_sign.queue_free()
		_sign = null
	if reserved != "":
		_open = false
	_refresh()


## Stock du debut de partie (start_product, selon la rangee)
func fill_start() -> void:
	if start_product != "":
		set_slot(0, start_product, GlobalGame.STOCK_TOP if row == Row.TOP else GlobalGame.STOCK_BOTTOM)


func _refresh() -> void:
	_refresh_sign()
	for i in slots.size():
		var product := slots[i]
		_crates[i].visible = product != ""
		if product != "":
			_crates[i].texture = load("res://src/Actors/Props/Shelf/crates-%s.png" % product)
			_crates[i].region_rect = Rect2(0, 0, counts[i] * CRATE_STEP - 2, 10)


## Armoire reservee : plaque grisee tant que son produit n'est pas en jeu
func set_open(value: bool) -> void:
	_open = value
	_refresh()
	if value and _sign:
		Ui.pop(_sign, 1.5, 0.3)


## Le produit peut-il aller sur cette etagere ?
func allows(product: String) -> bool:
	if reserved != "":
		return product == reserved
	return !(product in GlobalGame.RESERVED_PRODUCTS)


# Le panneau suit le contenu ; l'armoire reservee montre toujours son produit
func _refresh_sign() -> void:
	if _sign == null:
		return
	var products := []
	if reserved != "":
		products = [reserved]
	else:
		for p in slots:
			if p != "" and !(p in products):
				products.append(p)
	_sign.show_products(products, !_open)


func set_slot(index: int, product: String, count := -1, animate := false) -> void:
	if count < 0:
		count = capacity
	slots[index] = product
	counts[index] = count if product != "" else 0
	if counts[index] == 0:
		slots[index] = ""
	_refresh()
	if animate and product != "":
		_glow(index)


func _glow(index: int) -> void:
	var crate := _crates[index]
	crate.modulate = Color(2.5, 2.5, 2.5)
	crate.create_tween().tween_property(crate, "modulate", Color.WHITE, 0.5)


## Premiere tablette garnie, -1 si l'etagere est vide
func get_full_slot() -> int:
	return slots.find_custom(func(p): return p != "")


## Premiere tablette vide, -1 si l'etagere est pleine
func get_empty_slot() -> int:
	return slots.find("")


## Tablette ou ranger ce produit : une du meme produit pas pleine, sinon une vide
## Une armoire ne porte qu'un seul produit (on ne pourrait pas choisir lequel
## prendre) : tablette vide seulement si l'armoire est vide ou de ce produit
func get_slot_for(product: String) -> int:
	if !allows(product):
		return -1
	var held := get_product()
	if held != "" and held != product:
		return -1
	for i in slots.size():
		if slots[i] == product and counts[i] < capacity:
			return i
	return get_empty_slot()


## Produit present dans l'armoire, sinon celui en route ("" si libre)
func get_product() -> String:
	var held := get_stocked()
	return held if held != "" else incoming


## Produit present sur les tablettes ("" si vide)
func get_stocked() -> String:
	for p in slots:
		if p != "":
			return p
	return ""


func count_of(product: String) -> int:
	var total := 0
	for i in slots.size():
		if slots[i] == product:
			total += counts[i]
	return total


## Prend un seul carton de la tablette
func take(index: int) -> String:
	var product := slots[index]
	set_slot(index, product, counts[index] - 1)
	return product


func put(index: int, product: String) -> void:
	set_slot(index, product, counts[index] + 1)
	_glow(index)


func can_reach(point: Vector2) -> bool:
	var area := Rect2(position + Vector2(-SIZE.x / 2, -24), Vector2(SIZE.x, 24)).grow(REACH)
	return area.has_point(point)


## Coin haut gauche des cartons d'une tablette (coordonnees globales)
func get_slot_position(index: int) -> Vector2:
	return _crates[index].global_position


func get_marker_position() -> Vector2:
	# La fleche reste sous la bande mur/ombre (0-50) : pour la rangee du haut
	# elle sinon posée sur le mur
	return Vector2(position.x, maxf(54.0, position.y - SIZE.y - 6))


func flash() -> void:
	_stop_flash()
	_sprite.modulate = Color(1.5, 1.5, 1.5)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_sprite, "modulate", _rest_tint(), 0.2)


func _stop_flash() -> void:
	if _flash_tween:
		_flash_tween.kill()


# Teinte au repos : celle de l'aide tant que l'armoire n'est pas en panne
func _rest_tint() -> Color:
	return HINT_TINT if _hint and !broken else Color.WHITE


## Panne : etagere grisee barree de ruban de chantier
func set_broken(value: bool) -> void:
	broken = value
	# Un flash en cours finirait sur l'ancienne teinte
	_stop_flash()
	_sprite.modulate = _rest_tint()
	var tint := Color(0.55, 0.55, 0.65) if value else Color.WHITE
	_sprite.self_modulate = tint
	for crate in _crates:
		crate.self_modulate = tint
	_tape.visible = value
	if value:
		Ui.pop(_tape, 1.3)
		shake()
	else:
		flash()


## Aide (difficulte facile) : l'armoire qui porte un produit demande est teintee
func set_hint(value: bool) -> void:
	if value == _hint:
		return
	_hint = value
	_stop_flash()
	_sprite.modulate = _rest_tint()


func shake() -> void:
	Ui.shake(_sprite, 1.5, 0.2)
