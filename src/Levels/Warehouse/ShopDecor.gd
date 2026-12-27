extends Node2D

## Decor d'entrepot achete a la boutique : dessine contre un mur, sans
## collision. Le noeud porte le nom de l'article (ShopCatalog) ; visible
## seulement s'il est equipe.

const OUTLINE := Color8(34, 32, 52)

@export var item := ""


func _ready() -> void:
	visible = GlobalProgress.equipped.get("decor", "") == item


func _draw() -> void:
	match item:
		"decor_plant":
			_draw_plant()
		"decor_poster":
			_draw_poster()


# Origine au pied du pot
func _draw_plant() -> void:
	Ui.draw_pixel_ellipse(self, Vector2.ZERO, 8.0, 2.0, Color(0, 0, 0, 0.3))
	for leaf: Rect2 in [Rect2(-2, -26, 5, 14), Rect2(-9, -21, 7, 6), Rect2(3, -22, 7, 6),
			Rect2(-7, -16, 6, 6), Rect2(2, -16, 6, 6)]:
		draw_rect(leaf.grow(1), OUTLINE)
		draw_rect(leaf, Color8(55, 148, 110))
		draw_rect(Rect2(leaf.position, Vector2(leaf.size.x, 2)), Color8(106, 190, 48))
	draw_rect(Rect2(-7, -11, 14, 11), OUTLINE)
	draw_rect(Rect2(-6, -8, 12, 7), Color8(172, 90, 50))
	draw_rect(Rect2(-6, -10, 12, 2), Color8(217, 134, 72))


# Origine au centre de l'affiche : une tete de loup sur fond de ciel
func _draw_poster() -> void:
	draw_rect(Rect2(-13, -15, 26, 30), OUTLINE)
	draw_rect(Rect2(-12, -14, 24, 28), Color8(238, 238, 225))
	draw_rect(Rect2(-10, -12, 20, 20), Color8(99, 155, 255))
	for part: Rect2 in [Rect2(-6, -8, 3, 5), Rect2(3, -8, 3, 5), Rect2(-6, -4, 12, 9), Rect2(-3, 4, 6, 4)]:
		draw_rect(part, Color8(132, 126, 135))
	draw_rect(Rect2(-4, -2, 2, 2), OUTLINE)
	draw_rect(Rect2(2, -2, 2, 2), OUTLINE)
	draw_rect(Rect2(-1, 3, 2, 2), OUTLINE)
	draw_rect(Rect2(-8, 10, 16, 2), Color8(172, 50, 50))
