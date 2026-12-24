extends Node2D

## Zone de tri du quai : un cadre en tirets par place au sol ou poser un colis
## (les memes tirets que les zones de chargement, en clair).

const SIZE := Vector2(26, 20)
const EDGE := Color(0.75, 0.8, 0.95, 0.55)
const FILL := Color(0.75, 0.8, 0.95, 0.08)
const DASH := 4
const STEP := 7

# Centres des places, regles avant l'ajout a l'arbre
var slots: Array[Vector2] = []
# Compense le zoom de la camera, pour que le nom reste lisible
var text_scale := 1.0


## Nom de la zone, sous les places : dessine au sol avec elle
func _ready() -> void:
	if slots.is_empty():
		return
	var center := 0.0
	var top := 0.0
	for slot in slots:
		center += slot.x / slots.size()
		top = maxf(top, slot.y + SIZE.y / 2.0 + 1.0)
	var label := Ui.label(tr("DOCK_SET_ASIDE"), 8, Ui.COLOR_DIM)
	add_child(label)
	label.scale = Vector2.ONE * text_scale
	label.position = Vector2(center - label.get_minimum_size().x * text_scale / 2.0, top).round()


func _draw() -> void:
	for slot in slots:
		var r := Rect2((slot - SIZE / 2.0).round(), SIZE)
		draw_rect(r.grow(-1), FILL)
		for x in range(0, int(r.size.x), STEP):
			var w := minf(DASH, r.size.x - x)
			draw_rect(Rect2(r.position.x + x, r.position.y, w, 1), EDGE)
			draw_rect(Rect2(r.position.x + x, r.end.y - 1, w, 1), EDGE)
		for y in range(1, int(r.size.y) - 1, STEP):
			var h := minf(DASH, r.size.y - 1 - y)
			draw_rect(Rect2(r.position.x, r.position.y + y, 1, h), EDGE)
			draw_rect(Rect2(r.end.x - 1, r.position.y + y, 1, h), EDGE)
