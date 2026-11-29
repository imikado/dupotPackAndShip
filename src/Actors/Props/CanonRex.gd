class_name CanonRex
extends Node2D

## Canon Rex de Save the Sheep, debout sur la plaque au bout gauche du
## convoyeur : il tire chaque nouveau carton de commande avec son canon
## (fire), le carton roule ensuite sur les rouleaux.
## Origine aux pieds. CanonRex/canonrex-idle.png et canonrex-shoot.png :
## 3 cadres 64x64 de Save the Sheep (tourne a gauche : retourne ici).

# Bouche du canon par rapport aux pieds (sprite retourne)
const MUZZLE := Vector2(26, -32)
# Delai entre fire() et le cadre du tir (le carton sort a ce moment)
const SHOT_DELAY := 0.1
const SMOKE_COLORS := [Color(0.85, 0.86, 0.92), Color(0.62, 0.64, 0.74)]

var _sprite: Sprite2D
var _idle: Texture2D = load("res://src/Actors/Props/CanonRex/canonrex-idle.png")
var _shoot: Texture2D = load("res://src/Actors/Props/CanonRex/canonrex-shoot.png")
var _time := 0.0
var _shooting := false


class Shadow extends Node2D:
	func _draw() -> void:
		Ui.draw_pixel_ellipse(self, Vector2(4, -1), 16.0, 2.5, Color(0.03, 0.04, 0.12, 0.38))


func _ready() -> void:
	add_child(Shadow.new())
	_sprite = Sprite2D.new()
	_sprite.texture = _idle
	_sprite.hframes = 3
	_sprite.flip_h = true
	_sprite.offset = Vector2(0, -32)
	_sprite.material = Ui.actor_outline()
	add_child(_sprite)


func _process(delta: float) -> void:
	if _shooting:
		return
	_time += delta
	_sprite.frame = int(_time * 4.0) % 3


## Bouche du canon (coordonnees globales)
func muzzle() -> Vector2:
	return global_position + MUZZLE


## Coup de canon : animation de tir, recul et fumee
func fire() -> void:
	_shooting = true
	_sprite.texture = _shoot
	_sprite.frame = 0
	var tween := create_tween()
	tween.tween_callback(func(): _sprite.frame = 1).set_delay(SHOT_DELAY / 2.0)
	tween.tween_callback(func():
		_sprite.frame = 2
		_puff()).set_delay(SHOT_DELAY / 2.0)
	tween.tween_property(_sprite, "position:x", -2.0, 0.04)
	tween.tween_property(_sprite, "position:x", 0.0, 0.12)
	tween.tween_interval(0.2)
	tween.tween_callback(func():
		_sprite.texture = _idle
		_shooting = false)
	GlobalAudio.play_sfx("action", 0.05, -4.0, 0.7)


# Petits carres de fumee qui s'echappent de la bouche du canon
func _puff() -> void:
	for i in 6:
		var smoke := ColorRect.new()
		smoke.color = SMOKE_COLORS[i % 2]
		smoke.size = Vector2(2, 2) if i % 3 else Vector2(3, 3)
		smoke.position = MUZZLE + Vector2(randf_range(-2, 2), randf_range(-3, 2))
		smoke.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(smoke)
		var drift := Vector2(randf_range(4, 14), randf_range(-12, -3))
		var tween := smoke.create_tween().set_parallel()
		tween.tween_property(smoke, "position", (smoke.position + drift).round(), 0.45)
		tween.tween_property(smoke, "modulate:a", 0.0, 0.45).set_delay(0.15)
		tween.chain().tween_callback(smoke.queue_free)
