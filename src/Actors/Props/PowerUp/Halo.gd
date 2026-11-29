@tool
extends Node2D

## Halo dore pulse derriere l'icone du bonus et ombre au sol

@export var pulse := 0.0:
	set(v):
		pulse = v
		queue_redraw()


func _draw() -> void:
	Ui.draw_pixel_ellipse(self, Vector2(0, -1), 6.0, 2.5, Color(0, 0, 0, 0.35))
	var r := roundf(9.0 + pulse)
	Ui.draw_pixel_ellipse(self, Vector2(0, -11), r - 1.0, r - 1.0, Color(Ui.COLOR_GOLD, 0.18))
	Ui.draw_pixel_ellipse(self, Vector2(0, -11), r, r, Color(Ui.COLOR_GOLD, 0.5), true)
