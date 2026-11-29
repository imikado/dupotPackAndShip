class_name Shelf
extends StaticBody2D

## Etagere a deux tablettes. Chaque tablette porte jusqu'a SLOT_CAPACITY
## petits cartons d'un meme produit : on en prend un a la fois.
## Origine en bas au centre, pour le tri en Y.

const SIZE := Vector2(64, 48)
# Gordon peut se servir a cette distance de l'etagere
const REACH := 10.0
# Position des rangees de cartons sur les tablettes haute et basse
const SLOT_OFFSETS := [Vector2(-26, -34), Vector2(-26, -16)]
# Largeur d'un petit carton dans crates-<produit>.png
const CRATE_STEP := 13

# Produit de chaque tablette, "" si elle est vide
var slots: Array[String] = ["", ""]
# Nombre de cartons sur chaque tablette
var counts: Array[int] = [0, 0]

# Etagere en panne (evenement) : la scene refuse d'y prendre ou ranger
var broken := false
# Armoire reservee a un produit (le casque) : lui seul y va, et il ne va
# nulle part ailleurs (GlobalGame.RESERVED_PRODUCTS). Plaque du produit en haut.
var reserved := ""
# Produit en route (reassort apporte par le T-Rex) : l'armoire lui est gardee
var incoming := ""
# Cartons par tablette (moins pour l'armoire reservee)
var capacity := GlobalGame.SLOT_CAPACITY
# Petit panneau sur pied a gauche de l'armoire : icones de ce qu'elle contient
var show_sign := true
var _sign: ContentSign
var _open := true


# Ombre portee au sol (lumiere en haut a gauche) : bande sous l'armoire et
# biseau sur son flanc droit, dessinee avant le sprite
class ShelfShadow extends Node2D:
	const COLOR := Color(0.03, 0.04, 0.12, 0.38)

	func _draw() -> void:
		var half := Shelf.SIZE.x / 2
		# rectangles d'un pixel qui ne se recouvrent jamais (une ombre
		# translucide superposee serait doublee), biseau en escalier
		# (un polygone aurait une diagonale lisse a l'ecran)
		for i in 6:
			var top := -Shelf.SIZE.y + 7 + i
			draw_rect(Rect2(half + i, top, 1, 3 - top), COLOR)
		draw_rect(Rect2(-half + 3, -3, Shelf.SIZE.x - 3, 6), COLOR)
		draw_rect(Rect2(-half + 5, 3, Shelf.SIZE.x - 2, 2), COLOR)


# Panneau en bois : une icone par produit present (ou celui reserve)
class ContentSign extends Node2D:
	const BOARD_W := 18
	const ICON_STEP := 15
	var icons: Array[Sprite2D] = []
	var count := 1:
		set(value):
			count = value
			queue_redraw()

	func _init() -> void:
		for i in 2:
			var icon := Sprite2D.new()
			icon.visible = false
			add_child(icon)
			icons.append(icon)

	func board_rect() -> Rect2:
		var h := 3 + maxi(count, 1) * ICON_STEP
		return Rect2(-BOARD_W / 2, -46, BOARD_W, h)

	func _draw() -> void:
		var r := board_rect()
		var outline := Ui.COLOR_OUTLINE
		# ombre du pied (celle de la planche tomberait sur le montant de
		# l'armoire, dessine dessous : ombre doublee)
		draw_rect(Rect2(-4, -2, 9, 4), ShelfShadow.COLOR)
		var wood := Color(0.62, 0.43, 0.25)
		var wood_dark := Color(0.45, 0.3, 0.17)
		# pied
		draw_rect(Rect2(-2, r.end.y, 4, -r.end.y), outline)
		draw_rect(Rect2(-1, r.end.y, 2, -r.end.y - 1), wood_dark)
		# planche
		draw_rect(r.grow(1), outline)
		draw_rect(r, wood)
		draw_rect(Rect2(r.position.x, r.end.y - 2, r.size.x, 2), wood_dark)
		draw_rect(Rect2(r.position.x + 2, r.position.y + 2, r.size.x - 4, r.size.y - 5), Color(0.93, 0.88, 0.76))
		if count == 0:
			# armoire vide : un trait
			draw_rect(Rect2(-4, r.position.y + 9, 8, 2), Color(0.55, 0.45, 0.35))

	func show_products(products: Array, dim: bool) -> void:
		count = products.size()
		var r := board_rect()
		for i in icons.size():
			icons[i].visible = i < products.size()
			if icons[i].visible:
				icons[i].texture = Ui.product_texture(products[i])
				# l'appareil photo et le casque ont du vide en haut de leur icone
				var lift := 1 if products[i] in ["camera", "headphones"] else 0
				icons[i].position = Vector2(0, r.position.y + 1 - lift + ICON_STEP / 2.0 + i * ICON_STEP)
				icons[i].modulate = Color(0.45, 0.45, 0.55, 0.7) if dim else Color.WHITE

var _crates: Array[Sprite2D] = []
var _sprite: Sprite2D
var _tape: Sprite2D


func _ready() -> void:
	add_child(ShelfShadow.new())
	_sprite = Sprite2D.new()
	_sprite.texture = load("res://src/Actors/Props/Shelf/shelf.png")
	_sprite.position = Vector2(0, -SIZE.y / 2)
	add_child(_sprite)

	for offset in SLOT_OFFSETS:
		var crate := Sprite2D.new()
		crate.centered = false
		crate.region_enabled = true
		crate.position = offset
		add_child(crate)
		_crates.append(crate)

	if show_sign:
		_sign = ContentSign.new()
		_sign.position = Vector2(-SIZE.x / 2 - 9, 0)
		add_child(_sign)
	if reserved != "":
		_open = false

	_tape = Sprite2D.new()
	_tape.texture = load("res://src/Actors/Props/Shelf/broken-tape.png")
	_tape.position = _sprite.position
	_tape.visible = false
	add_child(_tape)

	# Gordon passe derriere le haut de l'etagere, il ne bute que sur le bas
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(SIZE.x, 22)
	shape.shape = rect
	shape.position = Vector2(0, -11)
	add_child(shape)

	_refresh()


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


func get_marker_position() -> Vector2:
	return position + Vector2(0, -SIZE.y - 6)


func flash() -> void:
	var tween := create_tween()
	_sprite.modulate = Color(1.5, 1.5, 1.5)
	tween.tween_property(_sprite, "modulate", Color.WHITE, 0.2)


## Panne : etagere grisee barree de ruban de chantier
func set_broken(value: bool) -> void:
	broken = value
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


func shake() -> void:
	Ui.shake(_sprite, 1.5, 0.2)
