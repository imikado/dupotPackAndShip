extends Node2D

## Feux tricolores aux coins d'une intersection sur deux (l'etat vient de
## City.light_green_for).

@onready var _city: City = get_parent()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var edge := City.ROAD_W / 2.0
	for i in City.GRID:
		for j in City.GRID:
			if (i + j) % 2 != 0:
				continue
			var p := _city.inter(Vector2i(i, j))
			var ns := _city.light_green_for(Vector2i(i, j), true)
			_light(p + Vector2(-edge - 5, -edge - 5), ns)
			_light(p + Vector2(edge + 1, edge + 1), ns)
			_light(p + Vector2(edge + 1, -edge - 5), !ns)
			_light(p + Vector2(-edge - 5, edge + 1), !ns)


func _light(at: Vector2, green: bool) -> void:
	draw_rect(Rect2(at, Vector2(4, 4)), Color(0.08, 0.08, 0.1))
	draw_rect(Rect2(at + Vector2(1, 1), Vector2(2, 2)), Ui.COLOR_GREEN if green else Ui.COLOR_RED)
