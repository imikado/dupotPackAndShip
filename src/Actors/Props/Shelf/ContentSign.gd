@tool
extends Node2D

## Panneau en bois sur pied a gauche de l'armoire : une icone par produit
## present (ou celui reserve). Enfants : Icon1, Icon2.

const BOARD_W := 18
const ICON_STEP := 15
const SHADOW_COLOR := Color(0.03, 0.04, 0.12, 0.38)

## Nombre d'icones (taille de la planche), 0 = armoire vide
@export_range(0, 2) var count := 1:
	set(value):
		count = value
		queue_redraw()

@onready var icons: Array[Sprite2D] = [$Icon1, $Icon2]


func board_rect() -> Rect2:
	var h := 3 + maxi(count, 1) * ICON_STEP
	return Rect2(-BOARD_W / 2, -46, BOARD_W, h)


func _draw() -> void:
	var r := board_rect()
	var outline := Ui.COLOR_OUTLINE
	# ombre du pied (celle de la planche tomberait sur le montant de
	# l'armoire, dessine dessous : ombre doublee)
	draw_rect(Rect2(-4, -2, 9, 4), SHADOW_COLOR)
	var wood := Color(0.62, 0.43, 0.25)
	var wood_dark := Color(0.45, 0.3, 0.17)
	# pied
	draw_rect(Rect2(-2, r.end.y, 4, -r.end.y), outline)
	draw_rect(Rect2(-1, r.end.y, 2, -r.end.y - 1), wood_dark)
	# planche
	draw_rect(r.grow(1), outline)
	draw_rect(r, wood)
	draw_rect(Rect2(r.position.x, r.end.y - 2, r.size.x, 2), wood_dark)
	draw_rect(Rect2(r.position.x + 2, r.position.y + 2, r.size.x - 4, r.size.y - 5), Color(0.93, 0.88, 0.76))
	if count == 0:
		# armoire vide : un trait
		draw_rect(Rect2(-4, r.position.y + 9, 8, 2), Color(0.55, 0.45, 0.35))


func show_products(products: Array, dim: bool) -> void:
	count = products.size()
	var r := board_rect()
	for i in icons.size():
		icons[i].visible = i < products.size()
		if icons[i].visible:
			icons[i].texture = Ui.product_texture(products[i])
			# l'appareil photo et le casque ont du vide en haut de leur icone
			var lift := 1 if products[i] in ["camera", "headphones"] else 0
			icons[i].position = Vector2(0, r.position.y + 1 - lift + ICON_STEP / 2.0 + i * ICON_STEP)
			icons[i].modulate = Color(0.45, 0.45, 0.55, 0.7) if dim else Color.WHITE
