@tool
class_name TitleWord
extends Node2D

## Mot du titre dont chaque lettre bouge seule. L'origine est a gauche de la
## ligne de base ; le pivot de chaque lettre est en bas, au centre.

@export var text := "":
	set(value):
		text = value
		_build()
@export var font_size := 48:
	set(value):
		font_size = value
		_build()
@export var color := Ui.COLOR_GOLD:
	set(value):
		color = value
		_build()

var letters: Array[Node2D] = []
## Positions de repos des lettres
var rest: Array[Vector2] = []


## Hauteur des capitales de Pixeled au-dessus de la ligne de base (mesuree)
func cap_height() -> float:
	return ceilf(font_size * 1.2)


## Remet toutes les lettres au repos
func reset_letters() -> void:
	for i in letters.size():
		var letter := letters[i]
		letter.position = rest[i]
		letter.scale = Vector2.ONE
		letter.rotation = 0.0
		letter.skew = 0.0
		letter.modulate = Color.WHITE


# Les lettres sont creees sans owner : la scene n'enregistre que le texte
func _build() -> void:
	for letter in letters:
		letter.free()
	letters.clear()
	rest.clear()
	var font := Ui.compact_font(font_size)
	var x := 0.0
	for character in text:
		var width := font.get_string_size(character, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var pivot := Node2D.new()
		pivot.position = Vector2(x + roundf(width / 2.0), 0)
		var label := Ui.title(character, font_size, color)
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.position = Vector2(-roundf(width / 2.0), -font.get_ascent(font_size))
		pivot.add_child(label)
		add_child(pivot)
		letters.append(pivot)
		rest.append(pivot.position)
		x += width
