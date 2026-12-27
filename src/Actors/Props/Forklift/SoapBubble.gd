class_name SoapBubble
extends Node2D

## Bulle de savon crachee par un pot du chariot : monte, oscille, puis eclate.

const RISE_MIN := 14.0
const RISE_MAX := 22.0
const LIFE_MIN := 1.2
const LIFE_MAX := 2.2
const SWAY := 4.0
const POP_TIME := 0.12
const RING := Color(0.85, 0.95, 1.0, 0.85)
const FILL := Color(0.85, 0.95, 1.0, 0.15)

var radius := 2.5
var life := 1.5
var age := 0.0
var _rise := 18.0
var _phase := 0.0
var _base := Vector2.ZERO
var _push := Vector2.ZERO
var _pop := -1.0


## Cree une bulle dans parent a la position pos (poussee initiale push)
static func spawn(parent: Node, pos: Vector2, push := Vector2.ZERO) -> SoapBubble:
	var bubble := SoapBubble.new()
	bubble.radius = randf_range(1.5, 3.5)
	bubble.life = randf_range(LIFE_MIN, LIFE_MAX)
	bubble._rise = randf_range(RISE_MIN, RISE_MAX)
	bubble._phase = randf() * TAU
	bubble._push = push
	bubble._base = pos
	bubble.position = pos
	bubble.z_index = 50
	parent.add_child(bubble)
	return bubble


func _process(delta: float) -> void:
	step(delta)


## Avance la bulle de delta secondes (appelee par _process)
func step(delta: float) -> void:
	if _pop >= 0.0:
		_pop += delta
		if _pop >= POP_TIME:
			queue_free()
		queue_redraw()
		return
	age += delta
	_push = _push.move_toward(Vector2.ZERO, 40.0 * delta)
	_base += _push * delta
	_base.y -= _rise * delta
	position = (_base + Vector2(sin(age * 3.0 + _phase) * SWAY, 0)).round()
	if age >= life:
		_pop = 0.0
	queue_redraw()


func _draw() -> void:
	if _pop >= 0.0:
		var spread := 1.0 + _pop / POP_TIME * 4.0
		for d in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			draw_rect(Rect2((d * spread).round(), Vector2(1, 1)), RING)
		return
	Ui.draw_pixel_ellipse(self, Vector2.ZERO, radius, radius, FILL)
	Ui.draw_pixel_ellipse(self, Vector2.ZERO, radius, radius, RING, true)
	draw_rect(Rect2(-radius + 1, -radius + 1, 1, 1), Color.WHITE)
