extends Node2D

## Jauge au-dessus de la tete de Gordon et point de chute au sol pendant la
## charge d'un lancer (enfant de Gordon)

@onready var gordon: Gordon = get_parent()


func _draw() -> void:
	if !gordon.is_charging():
		return
	var charge := gordon.throw_charge
	var color := Ui.COLOR_GOLD.lerp(Ui.COLOR_RED, charge)
	# Point de chute
	# Gordon est reduit au quai : la distance reste celle du monde
	var target := gordon.facing * gordon.get_throw_distance() / gordon.scale
	Ui.draw_pixel_ellipse(self, target, 5.0, 3.0, color, true)
	# Jauge
	var rect := Rect2(-10, -40, 20, 4)
	draw_rect(rect.grow(1), Ui.COLOR_OUTLINE)
	draw_rect(rect, Ui.COLOR_DARK)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * charge, rect.size.y)), color)
