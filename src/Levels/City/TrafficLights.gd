extends Node2D

## Feux tricolores (boitier a trois lampes sur poteau) a droite de chaque voie
## d'entree d'une intersection sur deux (l'etat vient de City.light_state).

const BOX := Vector2(9, 21)
const POLE := 5.0
const DARK := Color(0.08, 0.08, 0.1)
const RIM := Color(0.95, 0.75, 0.15)
const LAMPS: Array[Color] = [Color(1.0, 0.2, 0.15), Color(1.0, 0.65, 0.05), Color(0.2, 1.0, 0.35)]

@onready var _city: City = get_parent()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var edge := City.ROAD_W / 2.0
	var left := -edge - BOX.x - 1.0
	var right := edge + 1.0
	var top := -edge - BOX.y - POLE
	var bottom := edge + 2.0
	for i in City.GRID:
		for j in City.GRID:
			if (i + j) % 2 != 0:
				continue
			var idx := Vector2i(i, j)
			var p := _city.inter(idx)
			var ns := _city.light_state(idx, true)
			var ew := _city.light_state(idx, false)
			_light(p + Vector2(left, top), ns)
			_light(p + Vector2(right, bottom), ns)
			_light(p + Vector2(right, top), ew)
			_light(p + Vector2(left, bottom), ew)


## at : coin haut-gauche du boitier
func _light(at: Vector2, state: City.LightState) -> void:
	draw_rect(Rect2(at + Vector2(3, BOX.y), Vector2(3, POLE)), DARK)
	draw_rect(Rect2(at - Vector2.ONE, BOX + Vector2(2, 2)), RIM)
	draw_rect(Rect2(at, BOX), DARK)
	# Du haut vers le bas : rouge, orange, vert (ordre de City.LightState)
	for k in LAMPS.size():
		var color := LAMPS[k] if k == state else LAMPS[k].darkened(0.75)
		draw_rect(Rect2(at + Vector2(3, 2 + k * 6), Vector2(3, 5)), color)
		draw_rect(Rect2(at + Vector2(2, 3 + k * 6), Vector2(5, 3)), color)
	var center := at + Vector2(4.5, 4.5 + state * 6)
	Ui.draw_pixel_ellipse(self, center, 8.0, 8.0, Color(LAMPS[state], 0.3))
	draw_rect(Rect2(at + Vector2(3, 3 + state * 6), Vector2(2, 2)), LAMPS[state].lightened(0.6))
