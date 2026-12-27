class_name MenuTitle
extends Node2D

## Titre du menu sur trois lignes : PACK, / SHIP & / DELIVERY sur son camion
## (composition dans MenuTitle.tscn). play_intro() joue l'entree, settle() met
## tout en place ; ensuite chaque mot refait un geste a tour de role. Rien ne
## demarre seul : l'appelant choisit.

signal intro_finished

@export var time_scale := 1.0
## Debut de chaque entree, en secondes
@export var pack_at := 0.15
@export var ship_at := 0.8
@export var ampersand_at := 1.2
@export var truck_at := 1.45
@export var wave_at := 2.2
@export var intro_time := 2.9
## Durees
@export var fall_time := 0.26
@export var squash_time := 0.22
@export var ship_time := 0.45
@export var ampersand_time := 0.4
@export var drive_time := 0.95
@export var idle_wait := 2.5

const FALL_FROM := -80.0
const SHIP_FROM := -230.0
const TRUCK_FROM := -320.0
const AMPERSAND_FROM := Vector2(330, -40)
const DUST_COLOR := Color(0.92549, 0.937255, 1, 0.8)
const SMOKE_COLOR := Color(0.7, 0.72, 0.8, 0.55)

var is_playing := false
var _tweens: Array[Tween] = []
var _idle: Tween
var _gesture: Tween
var _turn := 0
# Poussiere devant le titre, fumee derriere le camion
var _dust := Node2D.new()
var _smoke := Node2D.new()

@onready var _pack: TitleWord = %Pack
@onready var _ship: TitleWord = %Ship
@onready var _ampersand: Sprite2D = %Ampersand
@onready var _truck: MenuVehicle = %Truck
@onready var _delivery: TitleWord = _truck.get_node("%Delivery")
@onready var _ampersand_pos := _ampersand.position
@onready var _ampersand_scale := _ampersand.scale
@onready var _truck_x := _truck.position.x


func _ready() -> void:
	add_child(_smoke)
	move_child(_smoke, _truck.get_index())
	add_child(_dust)


func play_intro() -> void:
	_stop()
	_rest_state()
	is_playing = true
	_intro_pack()
	_intro_ship()
	_intro_ampersand()
	_intro_truck()
	_intro_wave()
	var end := _tween()
	end.tween_interval(_t(intro_time))
	end.tween_callback(func():
		_finish()
		intro_finished.emit())


## Tout en place tout de suite, puis repos
func settle() -> void:
	_stop()
	for fx in _dust.get_children() + _smoke.get_children():
		fx.queue_free()
	_finish()


## Geste d'un mot au repos : 0 PACK, 1 SHIP &, 2 DELIVERY
func idle_gesture(index: int) -> Tween:
	if _gesture:
		_gesture.kill()
		_rest_state()
	_gesture = create_tween().set_parallel()
	var end := 0.0
	match index:
		0:
			end = _gesture_pack()
		1:
			end = _gesture_ship()
		_:
			end = _gesture_truck()
	# Retour exact au repos : aucune derive d'un tour a l'autre
	_gesture.tween_callback(_rest_state).set_delay(_t(end))
	return _gesture


func _t(seconds: float) -> float:
	return seconds * time_scale


func _tween() -> Tween:
	var tween := create_tween()
	_tweens.append(tween)
	return tween


func _stop() -> void:
	for tween in _tweens:
		tween.kill()
	_tweens.clear()
	if _idle:
		_idle.kill()
	if _gesture:
		_gesture.kill()
		_gesture = null


func _rest_state() -> void:
	for word: TitleWord in [_pack, _ship, _delivery]:
		word.reset_letters()
	_ampersand.visible = true
	_ampersand.position = _ampersand_pos
	_ampersand.rotation = 0.0
	_ampersand.scale = _ampersand_scale
	_truck.position.x = _truck_x
	_truck.driving = false


func _finish() -> void:
	_stop()
	_rest_state()
	is_playing = false
	_turn = 0
	_idle = create_tween().set_loops()
	_idle.tween_interval(maxf(_t(idle_wait), 0.01))
	_idle.tween_callback(func():
		idle_gesture(_turn)
		_turn = (_turn + 1) % 3)


# --- entree ---------------------------------------------------------------------

# P, A, C, K tombent et s'ecrasent, puis la virgule surgit
func _intro_pack() -> void:
	var last := _pack.letters.size() - 1
	for i in last:
		var letter := _pack.letters[i]
		letter.position.y = FALL_FROM - _pack.position.y
		var tween := _tween()
		tween.tween_interval(_t(pack_at + 0.09 * i))
		tween.tween_property(letter, "position:y", _pack.rest[i].y, _t(fall_time)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_callback(func():
			letter.scale = Vector2(1.25, 0.7)
			GlobalAudio.play_sfx("box_close", 0.0, -4.0, 1.1 + 0.1 * i)
			_add_dust(_pack.position + _pack.rest[i]))
		tween.tween_property(letter, "scale", Vector2.ONE, _t(squash_time)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var comma := _pack.letters[last]
	comma.scale = Vector2.ZERO
	comma.modulate.a = 0.0
	var pop := _tween()
	pop.tween_interval(_t(pack_at + 0.09 * (last - 1) + fall_time))
	pop.tween_callback(func(): comma.modulate.a = 1.0)
	pop.tween_property(comma, "scale", Vector2.ONE, _t(0.2)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# Expedie depuis la gauche : penche en arriere, freine, bascule, se redresse.
# Un skew positif pousse le haut de la lettre vers la droite
func _intro_ship() -> void:
	var count := _ship.letters.size()
	for i in count:
		var letter := _ship.letters[i]
		var delay := _t(ship_at + 0.04 * (count - 1 - i))
		letter.position.x = _ship.rest[i].x + SHIP_FROM - _ship.position.x
		var move := _tween()
		move.tween_interval(delay)
		move.tween_property(letter, "position:x", _ship.rest[i].x, _t(ship_time)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		var lean := _tween()
		lean.tween_interval(delay)
		lean.tween_property(letter, "skew", -0.35, _t(ship_time * 0.2))
		lean.tween_interval(_t(ship_time * 0.35))
		lean.tween_property(letter, "skew", 0.18, _t(ship_time * 0.35))
		lean.tween_property(letter, "skew", 0.0, _t(0.15)).set_trans(Tween.TRANS_SINE)
	var sound := _tween()
	sound.tween_interval(_t(ship_at))
	sound.tween_callback(GlobalAudio.play_sfx.bind("throw_ok", 0.0, -10.0))


# Le & arrive en cloche en faisant un tour, puis rebondit
func _intro_ampersand() -> void:
	_ampersand.visible = false
	var tween := _tween()
	tween.tween_interval(_t(ampersand_at))
	tween.tween_callback(_ampersand.show)
	tween.tween_method(func(t: float):
		_ampersand.position = AMPERSAND_FROM.lerp(_ampersand_pos, t) + Vector2(0, -30.0 * sin(t * PI))
		_ampersand.rotation = -TAU * (1.0 - t), 0.0, 1.0, _t(ampersand_time))
	# Pas Ui.pop : l'echelle de repos n'est pas 1
	tween.tween_property(_ampersand, "scale", _ampersand_scale, _t(0.25)).from(_ampersand_scale * 1.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _intro_truck() -> void:
	_truck.position.x = TRUCK_FROM
	var drive := _tween()
	drive.tween_interval(_t(truck_at))
	drive.tween_callback(func():
		_truck.driving = true
		GlobalAudio.play_sfx("horn", 0.0, -8.0))
	drive.tween_property(_truck, "position:x", _truck_x, _t(drive_time)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	drive.tween_callback(func():
		_truck.driving = false
		_add_smoke(4))
	# Les lettres partent en arriere, basculent au freinage, se redressent une a une
	for i in _delivery.letters.size():
		var letter := _delivery.letters[i]
		var lean := _tween()
		lean.tween_interval(_t(truck_at))
		lean.tween_property(letter, "skew", -0.3, _t(0.15))
		lean.tween_interval(_t(drive_time * 0.45))
		lean.tween_property(letter, "skew", 0.3, _t(0.25)).set_trans(Tween.TRANS_SINE)
		lean.tween_interval(_t(0.03 * i))
		lean.tween_property(letter, "skew", 0.0, _t(0.15)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _intro_wave() -> void:
	var order := 0
	for word: TitleWord in [_pack, _ship, _delivery]:
		for i in word.letters.size():
			var letter := word.letters[i]
			var tween := _tween()
			tween.tween_interval(_t(wave_at + 0.03 * order))
			tween.tween_property(letter, "position:y", word.rest[i].y - 5.0, _t(0.1)).from(word.rest[i].y).set_ease(Tween.EASE_OUT)
			tween.tween_property(letter, "position:y", word.rest[i].y, _t(0.1)).set_ease(Tween.EASE_IN)
			order += 1


# --- gestes au repos ------------------------------------------------------------
# Chacun rend sa duree (avant time_scale)

func _gesture_pack() -> float:
	var count := _pack.letters.size()
	for i in count:
		var letter := _pack.letters[i]
		var delay := _t(0.07 * i)
		_gesture.tween_property(letter, "scale", Vector2(1.2, 0.75), _t(0.08)).set_delay(delay)
		_gesture.tween_property(letter, "scale", Vector2.ONE, _t(squash_time)).set_delay(delay + _t(0.08)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return 0.07 * count + 0.08 + squash_time


func _gesture_ship() -> float:
	var count := _ship.letters.size()
	for i in count:
		var letter := _ship.letters[i]
		var delay := _t(0.04 * (count - 1 - i))
		_gesture.tween_property(letter, "skew", -0.3, _t(0.12)).set_delay(delay)
		_gesture.tween_property(letter, "skew", 0.12, _t(0.12)).set_delay(delay + _t(0.2))
		_gesture.tween_property(letter, "skew", 0.0, _t(0.12)).set_delay(delay + _t(0.32))
	_gesture.tween_property(_ampersand, "position:y", _ampersand_pos.y - 8.0, _t(0.12)).set_delay(_t(0.55)).set_ease(Tween.EASE_OUT)
	_gesture.tween_property(_ampersand, "position:y", _ampersand_pos.y, _t(0.15)).set_delay(_t(0.67)).set_ease(Tween.EASE_IN)
	return 0.85


# Coup de moteur : les lettres sautent sur le plateau
func _gesture_truck() -> float:
	_truck.driving = true
	_add_smoke(3)
	var count := _delivery.letters.size()
	for i in count:
		var letter := _delivery.letters[i]
		var y := _delivery.rest[i].y
		var delay := _t(0.03 * i)
		_gesture.tween_property(letter, "position:y", y - 6.0, _t(0.11)).set_delay(delay).set_ease(Tween.EASE_OUT)
		_gesture.tween_property(letter, "position:y", y, _t(0.11)).set_delay(delay + _t(0.11)).set_ease(Tween.EASE_IN)
	return maxf(0.5, 0.03 * count + 0.22)


# --- effets ---------------------------------------------------------------------

func _add_dust(at: Vector2) -> void:
	for offset: Vector2 in [Vector2(-24, -3), Vector2(-17, -7), Vector2(15, -6), Vector2(22, -2)]:
		var target := at + offset + Vector2(signf(offset.x) * 9.0, -4)
		_add_square(_dust, at + offset, target, 3, DUST_COLOR, 0.3)


# Bouffees au pied des roues arriere, espacees pour ne pas se recouvrir
func _add_smoke(count: int) -> void:
	var at := Vector2(_truck_x + 4, _truck.position.y + 58)
	for i in count:
		var from := at + Vector2(9 * i, -2 * (i % 2))
		_add_square(_smoke, from, from + Vector2(-12, -10), 7 - i % 2 * 2, SMOKE_COLOR, 0.6)


func _add_square(parent: Node2D, from: Vector2, to: Vector2, side: int, color: Color, duration: float) -> void:
	var square := ColorRect.new()
	square.mouse_filter = Control.MOUSE_FILTER_IGNORE
	square.color = color
	square.size = Vector2(side, side)
	square.position = from
	parent.add_child(square)
	var tween := square.create_tween()
	tween.tween_property(square, "position", to, _t(duration)).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(square, "modulate:a", 0.0, _t(duration)).set_ease(Tween.EASE_IN)
	tween.tween_callback(square.queue_free)
