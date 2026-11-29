@tool
extends Node2D

## Ombre portee au sol de l'armoire (lumiere en haut a gauche) : bande sous
## l'armoire et biseau sur son flanc droit, dessinee avant le sprite

const COLOR := Color(0.03, 0.04, 0.12, 0.38)
const SIZE := Vector2(64, 48)


func _draw() -> void:
	var half := SIZE.x / 2
	# rectangles d'un pixel qui ne se recouvrent jamais (une ombre
	# translucide superposee serait doublee), biseau en escalier
	# (un polygone aurait une diagonale lisse a l'ecran)
	for i in 6:
		var top := -SIZE.y + 7 + i
		draw_rect(Rect2(half + i, top, 1, 3 - top), COLOR)
	draw_rect(Rect2(-half + 3, -3, SIZE.x - 3, 6), COLOR)
	draw_rect(Rect2(-half + 5, 3, SIZE.x - 2, 2), COLOR)
