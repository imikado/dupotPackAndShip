@tool
extends Node2D

## Ombre du carton sur le tapis

const COLOR := Color(0.0, 0.0, 0.04, 0.6)


func _draw() -> void:
	draw_rect(Rect2(-9, 8, 22, 4), COLOR)
	draw_rect(Rect2(-7, 12, 18, 2), COLOR)
