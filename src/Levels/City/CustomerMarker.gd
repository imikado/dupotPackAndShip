@tool
class_name CustomerMarker
extends Node2D

## Client a livrer : carton devant la porte avec un halo qui pulse. Une fois
## livre, il ne reste qu'une coche verte.

var done := false
var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if done:
		for p in [Vector2(-3, 0), Vector2(-2, 1), Vector2(-1, 2), Vector2(0, 1), Vector2(1, 0), Vector2(2, -1)]:
			draw_rect(Rect2(p, Vector2(2, 2)), Color(0.45, 0.85, 0.5))
		return
	var pulse := int(fmod(_time * 6.0, 4.0))
	Ui.draw_pixel_ellipse(self, Vector2.ZERO, 9 + pulse, 7 + pulse, Ui.COLOR_GOLD, true)
	draw_rect(Rect2(-5, -5, 10, 10), Color(0.24, 0.16, 0.1))
	draw_rect(Rect2(-4, -4, 8, 8), Color(0.72, 0.52, 0.3))
	draw_rect(Rect2(-1, -4, 2, 8), Color(0.9, 0.78, 0.5))
