extends Control

## Bande du HUD du quai : les vehicules de la flotte qui attendent dehors, dans
## l'ordre d'arrivee. Un rectangle par vehicule, d'autant plus large qu'il est
## grand, a sa couleur.

const UNIT := 3
const HEIGHT := 6
const GAP := 1

var kinds: Array[String] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_kinds(value: Array[String]) -> void:
	if value == kinds:
		return
	kinds = value.duplicate()
	queue_redraw()


func _draw() -> void:
	var x := 1
	for kind in kinds:
		var w: int = GlobalGame.VEHICLES[kind].quarters * UNIT
		draw_rect(Rect2(x - 1, 0, w + 2, HEIGHT + 2), Ui.COLOR_OUTLINE)
		draw_rect(Rect2(x, 1, w, HEIGHT), GlobalGame.VEHICLES[kind].color)
		x += w + GAP
