extends Control

## Logo Dupot, puis le menu.


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color8(238, 95, 0)  # orange du logo dupot
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var logo := TextureRect.new()
	logo.texture = load("res://src/UI/Screens/Boot/logodupot.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.set_anchors_preset(Control.PRESET_FULL_RECT)
	logo.offset_left = 140
	logo.offset_right = -140
	logo.offset_top = 60
	logo.offset_bottom = -60
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	logo.modulate.a = 0.0
	add_child(logo)
	var tween := create_tween()
	tween.tween_property(logo, "modulate:a", 1.0, 0.4)
	tween.tween_interval(1.0)
	tween.tween_callback(_next)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_pressed() and !event.is_echo():
		_next()


func _next() -> void:
	GlobalTransition.change_scene("res://src/UI/Screens/Menu.tscn")
