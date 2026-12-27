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
# Delai entre deux tentatives pour se coucher, et nombre max de tentatives
const SLEEP_RETRY := 0.3
const SLEEP_MAX_TRIES := 16
# Couloirs verticaux entre les armoires (x), pour changer d'allee
const CORRIDORS := [140.0, 260.0, 380.0]
const PEE_TIME := 1.6
const PEE_COLOR := Color(1.0, 0.86, 0.3)

# Couloirs de la scene (selon le plan des armoires, ShelfLayouts)
var corridors: Array = CORRIDORS

enum State { WALK, SIT, SLEEP, WAKE, LEAVE, PEE }

var target := Vector2.ZERO
var gordon: Node2D
## Renvoie la place du prochain somme (Vector2)
var spot_provider: Callable
var state := State.WALK
var pee_mode := false

var _route: Array[Vector2] = []
var _naps_left := 0

var _sleep_left := 0.0
var _sleep_tries := 0
var _z_timer := 0.0
var _pee_left := 0.0
var _drop_timer := 0.0

const SCENE := "res://src/Actors/Props/Sheep.tscn"

@onready var _sprite: AnimatedSprite2D = $Sprite
@onready var _shape: CollisionShape2D = $Collision


static func create() -> Sheep:
	return load(SCENE).instantiate()


func _ready() -> void:
	_sprite.animation_finished.connect(_on_animation_finished)
	# pas d'obstacle tant qu'il marche (collision_layer = 0 dans la scene)
	collision_layer = 0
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
		var corridor: float = corridors[0]
		for c in corridors:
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
				GlobalAudio.play_sfx("bleat", 0.05, -8.0)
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
	GlobalAudio.play_sfx("bleat", 0.05, -8.0, 0.85)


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
		# Au-dela de SLEEP_MAX_TRIES tentatives (~5 s) le mouton renonce et
		# part : sans cette limite, un joueur campe pres de la place
		# l'empecherait de dormir et l'evenement ne se terminerait jamais.
		_sleep_tries += 1
		if _sleep_tries >= SLEEP_MAX_TRIES:
			_sleep_tries = 0
			_leave()
			return
		# Tween lie au noeud (il meurt avec lui) : un timer du SceneTree
		# survivrait au mouton et rappellerait une instance liberee apres un
		# changement de scene.
		var retry := create_tween()
		retry.tween_interval(SLEEP_RETRY)
		retry.tween_callback(_try_sleep)
		return
	_sleep_tries = 0
	state = State.SLEEP
	_sprite.play("sleep")
	collision_layer = 2  # couche 2 : Gordon la traverse en dash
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
