extends Node2D

## Pattes de Gordon posees sur les produits qu'il tient (enfant de Hands)

const OUTLINE := Color8(34, 32, 52)
const FUR := Color8(150, 144, 150)

var points: Array[Vector2] = []:
	set(value):
		if value != points:
			points = value
			queue_redraw()


func _draw() -> void:
	for p in points:
		draw_rect(Rect2(p.x - 2, p.y - 2, 4, 5), OUTLINE)
		draw_rect(Rect2(p.x - 1, p.y - 1, 2, 3), FUR)
