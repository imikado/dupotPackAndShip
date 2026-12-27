extends Node2D

## Lampes clignotantes le long du tapis (serie au facteur maximal) ; visible
## seulement pendant ce temps, cf. Warehouse._refresh_combo

const STEP := 24
const Y := 219.0
const PERIOD := 0.25

var _time := 0.0


func _process(delta: float) -> void:
	if !visible:
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	var phase := int(_time / PERIOD) % 2
	for i in int(480.0 / STEP):
		var color := Ui.COLOR_GOLD if i % 2 == phase else Ui.COLOR_RED
		var pos := Vector2(i * STEP + STEP / 2.0 - 2.0, Y)
		draw_rect(Rect2(pos, Vector2(4, 4)), Ui.COLOR_OUTLINE)
		draw_rect(Rect2(pos + Vector2(1, 1), Vector2(2, 2)), color)
