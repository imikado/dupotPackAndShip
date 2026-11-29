@tool
extends Node2D

## Bulle blanche a la largeur de la commande, avec sa pointe

@export var width := 21:
	set(value):
		width = value
		queue_redraw()
@export var border := Color(0.039, 0.055, 0.165):
	set(value):
		border = value
		queue_redraw()


# Corps arrondi (contour 1 px, coins coupes) et pointe centree en
# escalier 5-3-1 ; largeur impaire pour que la pointe tombe au milieu
func _draw() -> void:
	var w := width | 1
	var x := -(w - 1) / 2
	var dark := border
	var shade := Color(0.86, 0.89, 0.94)
	draw_rect(Rect2(x + 1, -19, w - 2, 1), dark)
	draw_rect(Rect2(x, -18, 1, 16), dark)
	draw_rect(Rect2(x + w - 1, -18, 1, 16), dark)
	draw_rect(Rect2(x + 1, -2, w - 2, 1), dark)
	draw_rect(Rect2(x + 1, -18, w - 2, 16), Color.WHITE)
	draw_rect(Rect2(x + 1, -3, w - 2, 1), shade)
	# pointe : remplace le bas du contour sur 5 px, puis 3, puis 1
	for k in 3:
		var half := 2 - k
		var y := -2 + k
		draw_rect(Rect2(-half, y, half * 2 + 1, 1), shade)
		draw_rect(Rect2(-half - 1, y, 1, 1), dark)
		draw_rect(Rect2(half + 1, y, 1, 1), dark)
	draw_rect(Rect2(0, 1, 1, 1), dark)
