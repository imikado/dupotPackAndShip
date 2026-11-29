class_name MenuDecor
extends Node2D

## Decor anime du menu : un coin d'entrepot (mur, etageres garnies, sol)
## assombri, un tapis roulant ou defilent les cartons et Gordon qui fait
## l'aller-retour pour lancer un produit dans chaque carton ouvert.

const SCREEN := Vector2(480, 270)
const WALL_H := 40.0
const BELT_Y := 222.0
const BOX_Y := BELT_Y + 6.0
const BELT_SPEED := 36.0
const BOX_SPACING := 76.0
const SHELF_Y := 88.0
const SHELF_XS := [40.0, 112.0, 184.0, 256.0, 328.0, 400.0, 472.0]
const BACKDROP_TINT := Color(0.5, 0.52, 0.72)
# Trajet de Gordon le long du tapis, et point d'ou il lance
const GORDON_Y := 216.0
const GORDON_LEFT := 86.0
const GORDON_RIGHT := 290.0
const GORDON_SPEED := 55.0
const THROW_TIME := 0.45

var _belt_sprites: Array[Sprite2D] = []
# Rotation des rouleaux (en cadres de belt.png)
var _roller_phase := 0.0
var _boxes: Array[Sprite2D] = []
var _gordon: Node2D
var _gordon_sprite: AnimatedSprite2D
var _carry: Sprite2D
var _state := "fetch"
var _product_index := 0


func _ready() -> void:
	var backdrop := Node2D.new()
	backdrop.modulate = BACKDROP_TINT
	add_child(backdrop)
	_tiled(backdrop, "res://src/Levels/Warehouse/floor.png", Rect2(0, WALL_H, SCREEN.x, SCREEN.y - WALL_H))
	_tiled(backdrop, "res://src/Levels/Warehouse/wall.png", Rect2(0, 0, SCREEN.x, WALL_H))
	for i in SHELF_XS.size():
		var shelf := Shelf.create()
		# Etageres serrees du decor : pas de panneau
		shelf.show_sign = false
		shelf.position = Vector2(SHELF_XS[i], SHELF_Y)
		backdrop.add_child(shelf)
		shelf.set_slot(0, GlobalGame.PRODUCTS[i % 3], GlobalGame.SLOT_CAPACITY - i % 2)
		shelf.set_slot(1, GlobalGame.PRODUCTS[i % 3], GlobalGame.SLOT_CAPACITY - (i + 1) % 3)

	# Degrade sombre en haut pour que le titre ressorte
	var shade := TextureRect.new()
	shade.texture = Ui.pixel_gradient(Vector2(SCREEN.x, 150), Color(Ui.COLOR_DARK, 0.75), Color(Ui.COLOR_DARK, 0.0))
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.size = Vector2(SCREEN.x, 150)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	_tiled(self, "res://src/Levels/Warehouse/hazard.png", Rect2(0, BELT_Y - 4, SCREEN.x, 4))
	var belt_tex: Texture2D = load("res://src/Levels/Warehouse/belt.png")
	var x := 0.0
	while x < SCREEN.x:
		var s := Sprite2D.new()
		s.texture = belt_tex
		s.hframes = 5
		s.centered = false
		s.position = Vector2(x, BELT_Y)
		add_child(s)
		_belt_sprites.append(s)
		x += 16.0

	# Pile de cartons ou Gordon se sert
	var box_tex: Texture2D = load("res://src/Actors/Props/Box/box.png")
	for pos in [Vector2(18, 214), Vector2(40, 214), Vector2(62, 214), Vector2(29, 194), Vector2(51, 194), Vector2(40, 174)]:
		var crate := Sprite2D.new()
		crate.texture = box_tex
		crate.hframes = 4
		crate.frame = Box.FRAME_CLOSED
		crate.offset = Vector2(0, -12)
		crate.position = pos
		add_child(crate)

	_build_gordon()

	var bx := SCREEN.x + 20.0
	while bx > -40.0:
		var box := Sprite2D.new()
		box.texture = box_tex
		box.hframes = 4
		box.frame = Box.FRAME_OPEN if randf() < 0.6 else Box.FRAME_CLOSED
		box.position = Vector2(bx, BOX_Y)
		add_child(box)
		_boxes.append(box)
		bx -= BOX_SPACING


func _tiled(parent: Node, path: String, rect: Rect2) -> void:
	var tr := TextureRect.new()
	tr.texture = load(path)
	tr.stretch_mode = TextureRect.STRETCH_TILE
	tr.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	tr.position = rect.position
	tr.size = rect.size
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tr)


func _build_gordon() -> void:
	_gordon = Node2D.new()
	_gordon.position = Vector2(GORDON_LEFT, GORDON_Y)
	add_child(_gordon)
	var shadow := Sprite2D.new()
	shadow.texture = load("res://src/Actors/Players/Gordon/shadow.png")
	shadow.position = Vector2(0, -1)
	_gordon.add_child(shadow)
	_gordon_sprite = AnimatedSprite2D.new()
	_gordon_sprite.sprite_frames = Ui.gordon_frames()
	_gordon_sprite.material = Ui.outline_material()
	_gordon_sprite.position = Vector2(0, -15)
	_gordon.add_child(_gordon_sprite)
	_carry = Sprite2D.new()
	_carry.material = Ui.outline_material()
	_carry.position = Vector2(0, -36)
	_carry.visible = false
	_gordon.add_child(_carry)
	var bob := _carry.create_tween().set_loops()
	bob.tween_property(_carry, "offset:y", -1.0, 0.2)
	bob.tween_property(_carry, "offset:y", 0.0, 0.2)
	_take_product()


func _process(delta: float) -> void:
	# Tapis et cartons, qui reviennent a gauche une fois sortis
	# rouleaux : tous tournent, les cartons roulent en continu
	_roller_phase = fmod(_roller_phase + BELT_SPEED / 4.0 * delta, 4.0)
	for s in _belt_sprites:
		s.frame = int(_roller_phase)
	for box in _boxes:
		box.position.x += BELT_SPEED * delta
		if box.position.x > SCREEN.x + 30.0:
			box.position.x -= BOX_SPACING * _boxes.size()
			box.frame = Box.FRAME_OPEN if randf() < 0.7 else Box.FRAME_CLOSED
	_move_gordon(delta)


func _move_gordon(delta: float) -> void:
	match _state:
		"deliver":
			_walk(GORDON_RIGHT, delta)
			if _gordon.position.x >= GORDON_RIGHT:
				_state = "aim"
				_gordon_sprite.play("walk_down")
				_gordon_sprite.pause()
		"aim":
			# Attend qu'un carton ouvert passe sous lui
			var landing := GORDON_RIGHT + BELT_SPEED * THROW_TIME
			for box in _boxes:
				if box.frame == Box.FRAME_OPEN and abs(box.position.x + BELT_SPEED * THROW_TIME - landing) < 3.0:
					_throw(box)
					break
		"fetch":
			_walk(GORDON_LEFT, delta)
			if _gordon.position.x <= GORDON_LEFT:
				_take_product()


func _walk(target: float, delta: float) -> void:
	_gordon.position.x = move_toward(_gordon.position.x, target, GORDON_SPEED * delta)
	_gordon_sprite.flip_h = target < _gordon.position.x
	if _gordon_sprite.animation != "walk_right" or !_gordon_sprite.is_playing():
		_gordon_sprite.play("walk_right")


func _take_product() -> void:
	_carry.texture = Ui.product_texture(GlobalGame.PRODUCTS[_product_index % 3])
	_product_index += 1
	_carry.visible = true
	Ui.pop(_carry, 1.5)
	_state = "deliver"


# Lancer en cloche jusque dans le carton, qui se ferme dans la foulee
func _throw(box: Sprite2D) -> void:
	_state = "throwing"
	_carry.visible = false
	var flying := Sprite2D.new()
	flying.texture = _carry.texture
	flying.material = Ui.outline_material()
	flying.position = _gordon.position + Vector2(0, -36)
	add_child(flying)
	var end := Vector2(box.position.x + BELT_SPEED * THROW_TIME, BOX_Y - 6)
	var start := flying.position
	var tween := flying.create_tween()
	tween.tween_method(func(t: float):
		flying.position = start.lerp(end, t) + Vector2(0, -24 * sin(t * PI))
		flying.rotation = t * TAU, 0.0, 1.0, THROW_TIME)
	tween.tween_callback(func():
		flying.queue_free()
		box.frame = Box.FRAME_CLOSED
		Ui.pop(box, 1.3))
	await get_tree().create_timer(0.25).timeout
	_state = "fetch"
