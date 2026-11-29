class_name Box
extends Node2D

## Carton de commande sur le tapis roulant (Box.java) : attend un ou
## plusieurs produits differents avant la fin de son minuteur, qui ne
## demarre qu'une fois le carton arrive a sa place.
## Cartons speciaux (GlobalGame.OrderKind) : DORE (urgent, plus de points),
## FRAGILE (on ne lance rien dedans), GEANT (4 produits).

enum State { WAITING, SHIPPED, FAILED }

const FRAME_OPEN := 0
const FRAME_FULL := 1
const FRAME_CLOSED := 2
const FRAME_FAILED := 3
const ICON_STEP := 15
const TEX_GOLD := "res://src/Actors/Props/Box/box-gold.png"
const COLOR_FROZEN := Color(0.6, 0.85, 1.4)
const GIANT_SCALE := 1.2

var items: Array = []
var inserted: Array = []
var number := 0
var time_total := 15.0
var time_left := 15.0
var state := State.WAITING
var arrived := false
var kind: int = GlobalGame.OrderKind.NORMAL

const SCENE := "res://src/Actors/Props/Box.tscn"

var _icons: Array[Sprite2D] = []
var _last_tick := -1
var _rest_border := Ui.COLOR_OUTLINE
var _frozen := false

# Noeuds de Box.tscn ; le corps tremble sans gener l'avancee sur le tapis
@onready var _body: Node2D = $Body
@onready var _shadow: Node2D = $Body/Shadow
@onready var _sprite: Sprite2D = $Body/Sprite
@onready var _fragile: Sprite2D = $Body/Fragile
@onready var _bubble: Node2D = $Body/Bubble
@onready var _bubble_shape: Node2D = $Body/Bubble/Shape
@onready var _bar: PixelBar = $Body/Bar
@onready var _number: Label = $Body/Number


## Carton pret a ajouter a la scene (appeler setup avant add_child)
static func create() -> Box:
	return load(SCENE).instantiate()


func setup(order_items: Array, order_number: int, order_kind: int = GlobalGame.OrderKind.NORMAL) -> void:
	items = order_items.duplicate()
	number = order_number
	kind = order_kind
	time_total = GlobalGame.get_order_time(items.size(), kind)
	time_left = time_total


func _ready() -> void:
	if kind == GlobalGame.OrderKind.GOLD:
		_sprite.texture = load(TEX_GOLD)
		_rest_border = Ui.COLOR_GOLD
		_start_sparkle()
	if kind == GlobalGame.OrderKind.GIANT:
		_sprite.scale = Vector2(GIANT_SCALE, GIANT_SCALE)
		_sprite.position.y -= 2
		_shadow.scale = Vector2(GIANT_SCALE, 1.0)
	_fragile.visible = kind == GlobalGame.OrderKind.FRAGILE

	_bubble_shape.width = 6 + items.size() * ICON_STEP
	_bubble_shape.border = _rest_border
	var start_x := -(items.size() - 1) * ICON_STEP / 2.0
	for i in items.size():
		var icon := Sprite2D.new()
		icon.texture = Ui.product_texture(items[i])
		icon.position = Vector2(start_x + i * ICON_STEP, -10)
		_bubble.add_child(icon)
		_icons.append(icon)

	_bar.max_value = time_total
	_bar.value = time_total
	_number.text = "#%d" % number

	Ui.pop(_bubble, 1.5, 0.3)


# Petites etoiles qui scintillent sur le carton dore
func _start_sparkle() -> void:
	for i in 2:
		var star := Polygon2D.new()
		star.polygon = PackedVector2Array([Vector2(0, -2), Vector2(0.6, -0.6), Vector2(2, 0), Vector2(0.6, 0.6),
			Vector2(0, 2), Vector2(-0.6, 0.6), Vector2(-2, 0), Vector2(-0.6, -0.6)])
		star.color = Color(1, 1, 0.85)
		star.scale = Vector2.ZERO
		_body.add_child(star)
		var tween := star.create_tween().set_loops()
		tween.tween_interval(0.4 + i * 0.7)
		tween.tween_callback(func(): star.position = Vector2(randf_range(-9, 9), randf_range(-7, 6)))
		tween.tween_property(star, "scale", Vector2.ONE * 1.5, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(star, "scale", Vector2.ZERO, 0.25)
		tween.tween_interval(0.6)


## Avance le minuteur de delta x speed (0 : gele par l'horloge, 1.5 : rush),
## retourne true quand il vient d'expirer
func tick(delta: float, speed := 1.0) -> bool:
	if state != State.WAITING or !arrived:
		return false
	if speed <= 0.0:
		_frozen = true
		_bubble.modulate = COLOR_FROZEN
		_bar.modulate = COLOR_FROZEN
		return false
	if _frozen:
		# Fin du gel : couleurs normales
		_frozen = false
		_bubble.modulate = Color.WHITE
		_bar.modulate = Color.WHITE
	time_left = max(0.0, time_left - delta * speed)
	_bar.value = time_left
	# Les dernieres secondes, la bulle clignote et fait tic ; sous 3 s,
	# la jauge clignote aussi, plus vite
	if time_left < 4.0:
		var second := int(ceil(time_left))
		if second != _last_tick:
			_last_tick = second
			GlobalAudio.play_sfx("tick", 0.0, -4.0)
			Ui.pop(_bubble, 1.2, 0.2)
		var period := 0.25 if time_left < 3.0 else 0.5
		var on := fmod(time_left, period) < period / 2.0
		_bubble.modulate = Color(1.6, 0.7, 0.7) if on else Color.WHITE
		_bar.modulate = Color(2.0, 0.6, 0.6) if on and time_left < 3.0 else Color.WHITE
	return time_left <= 0.0


func accepts(product: String) -> bool:
	return state == State.WAITING and product in items and !(product in inserted)


## Un carton FRAGILE n'accepte que les produits poses a la main
func accepts_throw(product: String) -> bool:
	return accepts(product) and kind != GlobalGame.OrderKind.FRAGILE


func points() -> int:
	return GlobalGame.get_order_points(items.size(), kind)


## Rempli avant la moitie du temps : bonus EXPRESS
func is_express() -> bool:
	return time_left >= time_total * GlobalGame.EXPRESS_RATIO


func stamp_express() -> void:
	Ui.stamp(_body, "GAME_EXPRESS", Vector2(0, -4), Ui.COLOR_RED)


## Un produit lance s'est brise sur ce carton fragile : eclats de verre
func crack() -> void:
	Ui.shake(_body, 3.0, 0.3)
	var tween := create_tween()
	_sprite.modulate = Color(1.8, 0.6, 0.6)
	tween.tween_property(_sprite, "modulate", Color.WHITE, 0.3)
	for i in 8:
		var shard := Polygon2D.new()
		shard.polygon = PackedVector2Array([Vector2(0, -1.5), Vector2(1.2, 1), Vector2(-1.2, 1)])
		shard.color = Color(0.75, 0.92, 1.0) if i % 2 == 0 else Color.WHITE
		shard.position = Vector2(0, -10)
		shard.z_index = 2
		add_child(shard)
		var dir := Vector2(randf_range(-1, 1), randf_range(-1.4, -0.4)).normalized()
		var end := shard.position + dir * randf_range(10, 20) + Vector2(0, 12)
		var t := shard.create_tween().set_parallel()
		t.tween_property(shard, "position", end, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_property(shard, "rotation", randf_range(-6, 6), 0.45)
		t.tween_property(shard, "modulate:a", 0.0, 0.2).set_delay(0.25)
		t.chain().tween_callback(shard.queue_free)


## Ajoute un produit, retourne true si la commande est complete
func add(product: String) -> bool:
	inserted.append(product)
	# Le produit depose s'efface de la bulle
	for i in items.size():
		if items[i] == product:
			_icons[i].modulate = Color(1, 1, 1, 0.25)
			Ui.pop(_icons[i], 1.6)
			break
	_sprite.frame = FRAME_FULL
	Ui.pop(_body, 1.2, 0.2)
	return inserted.size() == items.size()


func ship() -> void:
	state = State.SHIPPED
	_bubble.visible = false
	_bar.visible = false
	var tween := create_tween()
	tween.tween_interval(0.15)
	tween.tween_callback(func(): _sprite.frame = FRAME_CLOSED; Ui.pop(_body, 1.4))


func fail() -> void:
	state = State.FAILED
	_sprite.frame = FRAME_FAILED
	_bubble.modulate = Color(1.0, 0.4, 0.4)
	_bar.visible = false
	Ui.pop(_body, 1.4)
	Ui.shake(_body, 3.0, 0.3)


func reject() -> void:
	Ui.shake(_body, 2.0, 0.2)
	var tween := create_tween()
	_bubble.modulate = Color(1.8, 0.5, 0.5)
	tween.tween_property(_bubble, "modulate", Color.WHITE, 0.3)


## Le carton quitte le tapis : vers le haut s'il est expedie, vers le bas sinon
func leave() -> void:
	var dy := -40.0 if state == State.SHIPPED else 20.0
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "position:y", position.y + dy, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "modulate:a", 0.0, 0.45)
	tween.chain().tween_callback(queue_free)


## Bulle cerclee d'or si Gordon peut y poser son produit, de rouge sinon
func set_highlight(active: bool, can: bool) -> void:
	if !active:
		_bubble_shape.border = _rest_border
	else:
		_bubble_shape.border = Ui.COLOR_GOLD if can else Ui.COLOR_RED
