@tool
extends Node2D

## Marquage au sol des zones de chargement du quai (step 2) : au sud de chaque
## vehicule gare, contour en tirets dores sur fond leger. Place sous World dans
## la scene ; pixel art, uniquement des draw_rect.

const FILL := Color(1.0, 0.84, 0.36, 0.10)
const EDGE := Color(1.0, 0.84, 0.36, 0.55)
const DASH := 4
const STEP := 7

var zones: Array[Rect2] = []


func set_zones(value: Array[Rect2]) -> void:
	if value == zones:
		return
	zones = value
	queue_redraw()


func _draw() -> void:
	for zone in zones:
		var r := Rect2(zone.position.round(), zone.size.round())
		# fond a l'interieur du contour : les translucides ne se recouvrent pas
		draw_rect(r.grow(-1), FILL)
		for x in range(0, int(r.size.x), STEP):
			var w := minf(DASH, r.size.x - x)
			draw_rect(Rect2(r.position.x + x, r.position.y, w, 1), EDGE)
			draw_rect(Rect2(r.position.x + x, r.end.y - 1, w, 1), EDGE)
		for y in range(1, int(r.size.y) - 1, STEP):
			var h := minf(DASH, r.size.y - 1 - y)
			draw_rect(Rect2(r.position.x, r.position.y + y, 1, h), EDGE)
			draw_rect(Rect2(r.end.x - 1, r.position.y + y, 1, h), EDGE)
