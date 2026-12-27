class_name MenuDecor
extends Node2D

## Decor anime du menu : un coin d'entrepot (mur, etageres garnies, sol)
## assombri, un tapis roulant ou defilent les cartons et, a droite du titre,
## Gordon qui fait l'aller-retour pour remplir le grand carton.

const SCREEN := Vector2(480, 270)
# Echelle de repos du grand carton et ouverture ou tombe le produit
const CARTON_SCALE := Vector2(3, 3)
const CARTON_MOUTH := Vector2(0, -6)

@export var belt_speed := 36.0
## Ecart entre deux cartons du tapis (pour les faire revenir a gauche)
@export var box_spacing := 76.0
@export var gordon_speed := 55.0
@export var throw_time := 0.45
## Temps pendant lequel le grand carton reste ferme
@export var closed_time := 0.85

# Rotation des rouleaux (en cadres de belt.png)
var _roller_phase := 0.0
var _belt_sprites: Array[Sprite2D] = []
var _boxes: Array[Sprite2D] = []
@onready var _carton: Sprite2D = %Carton
@onready var _gordon: Node2D = %Gordon
@onready var _gordon_sprite: AnimatedSprite2D = %Sprite
# Produit et pattes, comme le noeud Hands de Gordon
@onready var _hands: Node2D = %Hands
@onready var _carry: Sprite2D = %Carry
@onready var _paws: Node2D = %Paws
# Depart de Gordon (ou il se sert) et point d'ou il lance, lus dans la scene
@onready var _left_x: float = _gordon.position.x
@onready var _throw_x: float = (%ThrowPoint as Marker2D).position.x
@onready var _hands_y: float = _hands.position.y
var _state := "fetch"
var _product_index := 0


func _ready() -> void:
	var shelves := %Shelves.get_children()
	for i in shelves.size():
		var shelf := shelves[i] as Shelf
		shelf.set_slot(0, GlobalGame.PRODUCTS[i % 3], GlobalGame.SLOT_CAPACITY - i % 2)
		shelf.set_slot(1, GlobalGame.PRODUCTS[i % 3], GlobalGame.SLOT_CAPACITY - (i + 1) % 3)
	_belt_sprites.assign(%Belt.get_children())
	_boxes.assign(%Boxes.get_children())
	for box in _boxes:
		box.frame = Box.FRAME_OPEN if randf() < 0.6 else Box.FRAME_CLOSED
	_carton.frame = Box.FRAME_OPEN
	_take_product()


func _process(delta: float) -> void:
	# Tapis et cartons, qui reviennent a gauche une fois sortis
	# rouleaux : tous tournent, les cartons roulent en continu
	_roller_phase = fmod(_roller_phase + belt_speed / 4.0 * delta, 4.0)
	for s in _belt_sprites:
		s.frame = int(_roller_phase)
	for box in _boxes:
		box.position.x += belt_speed * delta
		if box.position.x > SCREEN.x + 30.0:
			box.position.x -= box_spacing * _boxes.size()
			box.frame = Box.FRAME_OPEN if randf() < 0.7 else Box.FRAME_CLOSED
	_move_gordon(delta)
	_place_hands()


func _move_gordon(delta: float) -> void:
	match _state:
		"deliver":
			_walk(_throw_x, delta)
			if _gordon.position.x >= _throw_x:
				_state = "aim"
				_gordon_sprite.play("walk_down")
				_gordon_sprite.pause()
		"aim":
			# Ne lance que si le carton est rouvert
			if _carton.frame == Box.FRAME_OPEN:
				_throw()
		"fetch":
			_walk(_left_x, delta)
			if _gordon.position.x <= _left_x:
				_take_product()


func _walk(target: float, delta: float) -> void:
	_gordon.position.x = move_toward(_gordon.position.x, target, gordon_speed * delta)
	_gordon_sprite.flip_h = target < _gordon.position.x
	if _gordon_sprite.animation != "walk_right" or !_gordon_sprite.is_playing():
		_gordon_sprite.play("walk_right")


func _take_product() -> void:
	_carry.texture = Ui.product_texture(GlobalGame.PRODUCTS[_product_index % 3])
	_product_index += 1
	_carry.visible = true
	Ui.pop(_carry, 1.5)
	_state = "deliver"


# Tient le produit devant lui, aux memes positions que Gordon en jeu
func _place_hands() -> void:
	_hands.visible = _carry.visible
	if !_hands.visible:
		return
	var animation := String(_gordon_sprite.animation)
	var pose: Dictionary = Gordon.HOLD_POSES.get(animation, Gordon.HOLD_FRONT)
	var mirror := Vector2(-1, 1) if _gordon_sprite.flip_h else Vector2.ONE
	var centers: Array = pose["one"]
	_carry.position = centers[0] * mirror
	var paws: Array[Vector2] = []
	for point: Vector2 in pose["one_paws"]:
		paws.append(point * mirror)
	_paws.points = paws
	# Balancement de marche
	var step := _gordon_sprite.is_playing() and animation.begins_with("walk") and _gordon_sprite.frame % 4 < 2
	_hands.position.y = _hands_y + (-1.0 if step else 0.0)


# Lancer en cloche dans le grand carton : il se ferme, sautille, puis se
# rouvre vide
func _throw() -> void:
	_state = "throwing"
	_carry.visible = false
	var flying := Sprite2D.new()
	flying.texture = _carry.texture
	flying.material = Ui.outline_material()
	flying.position = _gordon.position + _hands.position + _carry.position
	add_child(flying)
	var start := flying.position
	var end := _carton.position + CARTON_MOUTH
	var tween := create_tween()
	tween.tween_method(func(t: float):
		flying.position = start.lerp(end, t) + Vector2(0, -24 * sin(t * PI))
		flying.scale = Vector2.ONE * (1.0 + t)
		flying.rotation = t * TAU, 0.0, 1.0, throw_time)
	tween.tween_callback(func():
		flying.queue_free()
		_close_carton())
	tween.tween_interval(0.25)
	tween.tween_callback(func(): _state = "fetch")
	tween.tween_interval(maxf(closed_time - 0.25, 0.01))
	tween.tween_callback(func(): _carton.frame = Box.FRAME_OPEN)


# Pas Ui.pop : l'echelle de repos n'est pas 1
func _close_carton() -> void:
	_carton.frame = Box.FRAME_CLOSED
	GlobalAudio.play_sfx("box_close", 0.0, -10.0)
	var tween := _carton.create_tween()
	tween.tween_property(_carton, "scale", CARTON_SCALE, 0.25).from(CARTON_SCALE * 1.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
