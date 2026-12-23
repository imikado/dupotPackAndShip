@tool
class_name RedLightLives
extends Control

## HUD du step 3 : un mini feu par faute toleree. Rouge allume = disponible,
## eteint et barre = grille.

const COUNT := 3
const STEP := 10.0

var burnt := 0:
	set(value):
		burnt = value
		queue_redraw()


## Clignote apres une faute
func flash() -> void:
	var tween := create_tween()
	for i in 4:
		tween.tween_property(self, "modulate:a", 0.15, 0.08)
		tween.tween_property(self, "modulate:a", 1.0, 0.08)


func _draw() -> void:
	for i in COUNT:
		var at := Vector2(i * STEP, 0)
		# Les feux grilles sont ceux de droite
		var gone := i >= COUNT - burnt
		draw_rect(Rect2(at, Vector2(7, 15)), Ui.COLOR_OUTLINE)
		draw_rect(Rect2(at + Vector2(1, 1), Vector2(5, 13)), Color(0.35, 0.35, 0.4) if gone else Color(0.16, 0.17, 0.22))
		for lamp in 3:
			var color := Ui.COLOR_RED if lamp == 0 and !gone else Color(0.07, 0.07, 0.09)
			draw_rect(Rect2(at + Vector2(2, 2 + lamp * 4), Vector2(3, 3)), color)
		if gone:
			for k in 7:
				draw_rect(Rect2(at + Vector2(k, 4 + k), Vector2.ONE), Ui.COLOR_TEXT)
				draw_rect(Rect2(at + Vector2(6 - k, 4 + k), Vector2.ONE), Ui.COLOR_TEXT)
