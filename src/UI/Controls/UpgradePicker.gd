class_name UpgradePicker
extends CanvasLayer

## Choix d'une carte d'amelioration entre deux cycles (apres le bilan de la
## ville) : jusqu'a trois cartes cote a cote, icone, nom et effet. Clavier,
## manette, souris et tactile ; le choix n'est possible qu'apres un court delai,
## qui donne alors le focus a la premiere carte.

signal chosen(id: String)

const CHOICES := 3
const CARD_SIZE := Vector2(136, 116)
# Case des icones : loge la plus grande texture (32 px) a l'echelle 1
const ICON_SIZE := 32.0
# Marge au-dessus de l'icone : les cartes sont alignees par le haut
const CONTENT_TOP := 8.0
const CONFIRM_DELAY := 0.8

var cards: Array[String] = []
var buttons: Array[Button] = []
var _column: VBoxContainer
var _locked := true
var _closed := false


func _init(card_ids: Array[String] = []) -> void:
	cards = card_ids


## Rappel en icones des cartes possedees, au-dessus des boutons d'une pause
## (aux trois stages : le panneau y garde la meme place)
static func add_to_pause(column: VBoxContainer, before: Control) -> void:
	if GlobalGame.upgrades.is_empty():
		return
	var row := HBoxContainer.new()
	row.name = "Cards"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	# Jusqu'a dix icones : sans ecart pour ne pas trop elargir le panneau
	row.add_theme_constant_override("separation", 0)
	# Colonne resserree : avec le cadre des contrats, le panneau reste a l'ecran
	column.add_theme_constant_override("separation", 4)
	for id in GlobalGame.upgrades:
		row.add_child(icon_rect(id, ICON_SIZE))
	column.add_child(row)
	column.move_child(row, before.get_index())


## Icone d'une carte dans une case de side px, a l'echelle entiere (1 ou 2)
static func icon_rect(id: String, side: float) -> Control:
	var box := Control.new()
	box.custom_minimum_size = Vector2(side, side)
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rect := TextureRect.new()
	rect.name = "Texture"
	rect.texture = Upgrades.icon(id)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	var texture_size := rect.texture.get_size()
	var factor := clampf(floorf(side / maxf(texture_size.x, texture_size.y)), 1.0, 2.0)
	rect.size = texture_size * factor
	rect.position = ((Vector2(side, side) - rect.size) / 2.0).floor()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(rect)
	return box


func _ready() -> void:
	layer = 16
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	_column = Ui.overlay_panel(root, "UPGRADE_TITLE", 0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for id in cards:
		row.add_child(_card(id))
	_column.add_child(row)


func _card(id: String) -> Button:
	var button := Button.new()
	button.custom_minimum_size = CARD_SIZE
	button.focus_mode = Control.FOCUS_ALL
	button.pressed.connect(choose.bind(id))
	Ui.smooth_button(button)
	var content := VBoxContainer.new()
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.offset_top = CONTENT_TOP
	content.add_theme_constant_override("separation", 4)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(icon_rect(id, ICON_SIZE))
	var info: Dictionary = Upgrades.CARDS[id]
	for part in [[info.name, Ui.COLOR_GOLD], [info.effect, Ui.COLOR_TEXT]]:
		var text := Ui.label(part[0], 8, part[1])
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		content.add_child(text)
	button.add_child(content)
	buttons.append(button)
	return button


func open() -> void:
	Ui.show_overlay(_column, true)
	# show_overlay donne le focus d'office : rendu apres le delai seulement
	for button in buttons:
		button.release_focus()
	var wait := create_tween()
	wait.tween_interval(CONFIRM_DELAY)
	wait.tween_callback(unlock)


func unlock() -> void:
	if !_locked or _closed:
		return
	_locked = false
	if !buttons.is_empty():
		buttons[0].grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	# ui_accept est deja traite par le bouton qui a le focus
	if _closed or event.is_action("ui_accept"):
		return
	if event.is_action_pressed("action"):
		get_viewport().set_input_as_handled()
		var focused := get_viewport().gui_get_focus_owner() as Button
		if focused != null and is_ancestor_of(focused):
			focused.pressed.emit()


func choose(id: String) -> void:
	if _locked or _closed:
		return
	_closed = true
	GlobalAudio.play_sfx("action")
	Ui.show_overlay(_column, false)
	chosen.emit(id)
	var tween := create_tween()
	tween.tween_interval(Ui.FADE_TIME * 2.0)
	tween.tween_callback(queue_free)
