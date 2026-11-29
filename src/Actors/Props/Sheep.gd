class_name Sheep
extends StaticBody2D

## Le mouton de Save the Sheep (evenement) : il entre par un cote le long
## d'une allee, s'assoit puis s'endort au milieu du passage. Endormi, c'est un
## obstacle (Gordon doit faire le tour). Apres chaque somme
## (GlobalGame.SHEEP_NAP_TIME) il change de place (spot_provider, trajet par
## les couloirs entre les armoires) ; apres GlobalGame.SHEEP_NAPS sommes il
## repart par le cote le plus proche.
## Mode pipi (pee_mode, evenement flaque) : il va a sa place, fait pipi
## (signal peed : la flaque apparait) puis repart, sans jamais bloquer.
## Origine aux pieds (ajoute dans le monde trie en Y).
## Sheep/sheep.png : 10 cadres 32x24 : marche de profil x2, assis x3 (repris
## de Save the Sheep), couche, marche de face x2 et de dos x2 (generes).

signal finished
signal peed(pos: Vector2)

const SPEED := 32.0
const BODY := Vector2(24, 8)
const Z_INTERVAL := 0.9
# Gordon trop pres de la place : le mouton attend assis avant de se coucher
const ROOM := 16.0
# Couloirs verticaux entre les armoires (x), pour changer d'allee
const CORRIDORS := [140.0, 260.0, 380.0]
const PEE_TIME := 1.6
const PEE_COLOR := Color(1.0, 0.86, 0.3)

enum State { WALK, SIT, SLEEP, WAKE, LEAVE, PEE }

var target := Vector2.ZERO
var gordon: Node2D
## Renvoie la place du prochain somme (Vector2)
var spot_provider: Callable
var state := State.WALK
var pee_mode := false

var _route: Array[Vector2] = []
var _naps_left := 0

var _sprite: AnimatedSprite2D
var _shape: CollisionShape2D
var _sleep_left := 0.0
var _z_timer := 0.0
var _pee_left := 0.0
var _drop_timer := 0.0


# Ombre pixel sous le mouton
class SheepShadow extends Node2D:
	func _draw() -> void:
		Ui.draw_pixel_ellipse(self, Vector2(0, -1), 11.0, 2.5, Color(0.03, 0.04, 0.12, 0.38))


func _ready() -> void:
	add_child(SheepShadow.new())
	var sheet: Texture2D = load("res://src/Actors/Props/Sheep/sheep.png")
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for anim in [["walk", [0, 1], 6.0, true], ["sit", [2, 3, 4], 6.0, false], ["sleep", [5], 1.0, false],
			["walk_down", [6, 7], 6.0, true], ["walk_up", [8, 9], 6.0, true]]:
		frames.add_animation(anim[0])
		frames.set_animation_speed(anim[0], anim[2])
		frames.set_animation_loop(anim[0], anim[3])
		for i in anim[1]:
			var atlas := AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = Rect2(i * 32, 0, 32, 24)
			frames.add_frame(anim[0], atlas)
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = frames
	_sprite.offset = Vector2(0, -12)
	_sprite.material = Ui.actor_outline()
	_sprite.animation_finished.connect(_on_animation_finished)
	add_child(_sprite)

	# pas d'obstacle tant qu'il marche
	collision_layer = 0
	_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = BODY
	_shape.shape = rect
	_shape.position = Vector2(0, -BODY.y / 2)
	add_child(_shape)

	_naps_left = 1 if pee_mode else GlobalGame.SHEEP_NAPS
	_walk_to(target)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.3)


func _face(dx: float) -> void:
	if absf(dx) > 0.5:
		_sprite.flip_h = dx < 0.0


# Trajet en angle droit : meme allee -> tout droit, sinon par le couloir le
# plus proche
func _walk_to(spot: Vector2) -> void:
	target = spot
	_route.clear()
	if absf(spot.y - position.y) > 4.0:
		var mid := (position.x + spot.x) / 2.0
		var corridor: float = CORRIDORS[0]
		for c in CORRIDORS:
			if absf(c - mid) < absf(corridor - mid):
				corridor = c
		_route.append(Vector2(corridor, position.y))
		_route.append(Vector2(corridor, spot.y))
	_route.append(spot)


# Avance vers le prochain point ; profil a l'horizontale, face / dos a la
# verticale
func _follow_route(delta: float, speed: float) -> bool:
	while !_route.is_empty() and position.is_equal_approx(_route[0]):
		_route.pop_front()
	if _route.is_empty():
		return true
	var d := _route[0] - position
	var anim := "walk"
	if absf(d.y) > absf(d.x):
		anim = "walk_down" if d.y > 0.0 else "walk_up"
		_sprite.flip_h = false
	else:
		_face(d.x)
	if _sprite.animation != anim or !_sprite.is_playing():
		_sprite.play(anim)
	position = position.move_toward(_route[0], speed * delta)
	return false


func _physics_process(delta: float) -> void:
	match state:
		State.WALK:
			if _follow_route(delta, SPEED):
				if pee_mode:
					_start_pee()
					return
				state = State.SIT
				_sprite.play("sit")
				GlobalAudio.play_sfx("pickup_life", 0.05, -8.0, 0.6)
		State.PEE:
			_pee_left -= delta
			_drop_timer -= delta
			if _drop_timer <= 0.0:
				_drop_timer = 0.05
				_drop()
			if _pee_left <= 0.0:
				_leave()
		State.SLEEP:
			_sleep_left -= delta
			_z_timer -= delta
			if _z_timer <= 0.0:
				_z_timer = Z_INTERVAL
				_snore()
			if _sleep_left <= 0.0:
				_wake()
		State.LEAVE:
			if _follow_route(delta, SPEED * 1.5):
				set_physics_process(false)
				finished.emit()
				queue_free()


func _on_animation_finished() -> void:
	match state:
		State.SIT:
			_try_sleep()
		State.WAKE:
			_naps_left -= 1
			if _naps_left > 0 and spot_provider.is_valid():
				# encore sommeil : il va se recoucher ailleurs
				state = State.WALK
				_walk_to(spot_provider.call())
				return
			_leave()


func _leave() -> void:
	state = State.LEAVE
	var exit_x := -24.0 if position.x < 240.0 else 504.0
	_route = [Vector2(exit_x, position.y)]
	var tween := create_tween()
	tween.tween_interval(maxf(0.0, absf(exit_x - position.x) / (SPEED * 1.5) - 0.3))
	tween.tween_property(self, "modulate:a", 0.0, 0.3)


# Pipi : de profil, immobile, un filet jaune sous l'arriere-train
func _start_pee() -> void:
	state = State.PEE
	_pee_left = PEE_TIME
	_sprite.play("walk")
	_sprite.stop()
	_sprite.frame = 0
	peed.emit(position + Vector2(_rear_x(), 0))
	GlobalAudio.play_sfx("pickup_life", 0.05, -8.0, 0.5)


func _rear_x() -> float:
	return 9.0 if _sprite.flip_h else -9.0


func _drop() -> void:
	var drop := ColorRect.new()
	drop.color = PEE_COLOR
	drop.size = Vector2(1, 2)
	drop.position = Vector2(_rear_x() + randi_range(-1, 0), -6)
	drop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(drop)
	var tween := drop.create_tween()
	tween.tween_property(drop, "position:y", -1.0, 0.18)
	tween.tween_callback(drop.queue_free)


# Se couche (devient un obstacle) seulement si Gordon n'est pas sur la place
func _try_sleep() -> void:
	if state != State.SIT:
		return
	if gordon and absf(gordon.position.x - position.x) < BODY.x / 2 + ROOM and absf(gordon.position.y - position.y) < ROOM:
		get_tree().create_timer(0.3, false).timeout.connect(_try_sleep)
		return
	state = State.SLEEP
	_sprite.play("sleep")
	collision_layer = 1
	_sleep_left = GlobalGame.SHEEP_NAP_TIME
	_z_timer = 0.3


func _wake() -> void:
	state = State.WAKE
	collision_layer = 0
	_sprite.play_backwards("sit")
	Ui.pop(_sprite, 1.2)


# « Z » qui monte en ondulant au-dessus de la tete
func _snore() -> void:
	var z := Ui.label("Z", 8, Ui.COLOR_TEXT)
	z.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	z.add_theme_color_override("font_shadow_color", Ui.COLOR_DARK)
	z.z_index = 20
	add_child(z)
	var head_x := -10.0 if _sprite.flip_h else 6.0
	z.position = Vector2(head_x, -22)
	var tween := z.create_tween()
	tween.tween_property(z, "position", z.position + Vector2(randf_range(-4, 4), -14), 1.4)
	tween.parallel().tween_property(z, "modulate:a", 0.0, 0.5).set_delay(0.9)
	tween.tween_callback(z.queue_free)


## Endormi : Gordon bute dessus (pour le pilote de capture et l'aide)
func is_blocking() -> bool:
	return state == State.SLEEP
