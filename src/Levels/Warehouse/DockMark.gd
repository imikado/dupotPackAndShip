@tool
extends Node2D

## Marquage du quai de chargement (bout droit du tapis, step 1) : baie peinte
## sous la pile des colis expedies + echartes aux coins de la colonne. Dessine
## au-dessus du tapis (noeud place apres Belt dans la scene) : pixel art,
## uniquement des draw_rect alignes sur les axes.

const PAINT := Color(0.62, 0.65, 0.78, 0.30)
const GOLD := Color(1.0, 0.84, 0.36, 0.45)
# Colonne des colis empiles (DOCK_STEP 16, DOCK_VISIBLE_MAX 8) : de la baie
# jusqu'au colis du haut
const COL_TOP := -124.0
const COL_BOTTOM := -12.0

func _draw() -> void:
	# Baie peinte sous le premier colis (base de la pile)
	_outline(Rect2(-16, -14, 32, 28), PAINT)
	# Echartes lateraux de la colonne de colis
	draw_rect(Rect2(-16, COL_TOP, 1, COL_BOTTOM - COL_TOP), PAINT)
	draw_rect(Rect2(15, COL_TOP, 1, COL_BOTTOM - COL_TOP), PAINT)
	# Coins dorees en haut de la colonne
	draw_rect(Rect2(-16, COL_TOP, 4, 1), GOLD)
	draw_rect(Rect2(12, COL_TOP, 4, 1), GOLD)
	draw_rect(Rect2(-16, COL_TOP, 1, 4), GOLD)
	draw_rect(Rect2(15, COL_TOP, 1, 4), GOLD)

func _outline(r: Rect2, color: Color) -> void:
	draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), color)
	draw_rect(Rect2(Vector2(r.position.x, r.end.y - 1), Vector2(r.size.x, 1)), color)
	draw_rect(Rect2(Vector2(r.position.x, r.position.y), Vector2(1, r.size.y)), color)
	draw_rect(Rect2(Vector2(r.end.x - 1, r.position.y), Vector2(1, r.size.y)), color)