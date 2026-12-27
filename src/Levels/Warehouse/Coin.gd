extends Node2D

## Petite piece doree qui vole du carton expedie au compteur "EN COLIS"

const FLIGHT := 0.45


func _draw() -> void:
	draw_rect(Rect2(-2, -2, 4, 4), Ui.COLOR_DARK)
	draw_rect(Rect2(-1, -1, 3, 3), Ui.COLOR_GOLD)


## Vole jusqu'a target apres delay, appelle on_arrived puis disparait
func fly(target: Vector2, delay: float, on_arrived: Callable) -> void:
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_property(self, "position", target, FLIGHT).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(on_arrived)
	tween.tween_callback(queue_free)
