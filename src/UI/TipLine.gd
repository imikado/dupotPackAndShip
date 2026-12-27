extends Label

## Ligne de consigne : affiche la premiere consigne non validee, un geste a la
## fois ; plus rien quand tous les gestes sont faits (quai, entrepot, ville).

# geste -> cle de traduction, dans l'ordre d'affichage
var _tips: Dictionary
var _done := {}


func _init(tips: Dictionary, rect: Rect2) -> void:
	_tips = tips
	add_theme_font_override("font", Ui.compact_font(8))
	add_theme_font_size_override("font_size", 8)
	add_theme_color_override("font_color", Ui.COLOR_GOLD)
	add_theme_color_override("font_outline_color", Color.BLACK)
	add_theme_constant_override("outline_size", 3)
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	position = rect.position
	size = rect.size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_refresh()


## Un geste valide sa consigne, meme fait avant son tour
func complete(gesture: String) -> void:
	_done[gesture] = true
	_refresh()


func _refresh() -> void:
	for gesture in _tips:
		if !_done.has(gesture):
			text = _tips[gesture]
			return
	visible = false
