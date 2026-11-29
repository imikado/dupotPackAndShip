@tool
class_name PixelEllipse
extends Node2D

## Ellipse (ou anneau) pixel art, reglable dans l'editeur : ombres au sol des
## acteurs (Ui.draw_pixel_ellipse, une ligne de pixels a la fois)

@export var center := Vector2.ZERO:
	set(v):
		center = v
		queue_redraw()
@export var radius := Vector2(8, 2.5):
	set(v):
		radius = v
		queue_redraw()
@export var color := Color(0.03, 0.04, 0.12, 0.38):
	set(v):
		color = v
		queue_redraw()
@export var ring := false:
	set(v):
		ring = v
		queue_redraw()


func _draw() -> void:
	Ui.draw_pixel_ellipse(self, center, radius.x, radius.y, color, ring)
