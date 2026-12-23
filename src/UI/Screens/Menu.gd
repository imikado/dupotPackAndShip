extends Control

## Menu principal, dans l'esprit de celui de Save The Sheep : titre en gros
## pixels et colonne de boutons a droite, sur un decor d'entrepot anime
## (MenuDecor : etageres, tapis roulant, Gordon qui remplit les cartons).
## Menu leger : JOUER (passe par l'ecran TOUCHES), OPTIONS (difficulte,
## langue, son), SCORES, AIDE, QUITTER.

var _column: VBoxContainer
var _play_button: Button
var _options_button: Button
var _help_button: Button
var _sound_button: Button
var _difficulty_button: Button
var _step_button: Button
var _language_button: Button
var _layout_button: Button
var _touch_button: Button
var _keys_label: Label
var _controls: ControlsScreen
var _howto: VBoxContainer
var _debug_row: HBoxContainer
var _options: VBoxContainer


func _ready() -> void:
	add_child(MenuDecor.new())
	_build_title()
	_build_buttons()
	_build_options()
	_build_howto()
	if GlobalGame.debug_mode:
		_build_debug()

	Ui.version_label(self)

	GlobalAudio.play_music("menu")
	_play_button.grab_focus()
	_animate_in()


# Les boutons arrivent un a un depuis la droite
func _animate_in() -> void:
	var delay := 0.0
	for button in _column.get_children():
		button.modulate.a = 0.0
		var tween := button.create_tween().set_parallel()
		tween.tween_property(button, "modulate:a", 1.0, 0.2).set_delay(delay)
		delay += 0.05
	var x := _column.position.x
	_column.position.x = x + 24
	create_tween().tween_property(_column, "position:x", x, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _build_title() -> void:
	# Un carton qui sautille a cote de FOLIE, comme le mouton de Save The Sheep
	var box := Sprite2D.new()
	box.texture = load("res://src/Actors/Props/Box/box.png")
	box.hframes = 4
	box.frame = 2
	box.material = Ui.outline_material()
	box.scale = Vector2(3, 3)
	box.position = Vector2(236, 74)
	add_child(box)
	var hop := box.create_tween().set_loops()
	hop.tween_property(box, "position:y", 66.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	hop.tween_property(box, "position:y", 74.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	hop.tween_interval(0.6)

	var product := Sprite2D.new()
	product.texture = Ui.product_texture("usbkey")
	product.material = Ui.outline_material()
	product.scale = Vector2(2, 2)
	product.position = Vector2(278, 28)
	product.rotation = -0.3
	add_child(product)
	var spin := product.create_tween().set_loops()
	spin.tween_property(product, "rotation", 0.3, 0.8).set_trans(Tween.TRANS_SINE)
	spin.tween_property(product, "rotation", -0.3, 0.8).set_trans(Tween.TRANS_SINE)

	# PACK & SHIP : le & manque a la police Pixeled, il est dessine en sprite
	var line1 := Ui.title("PACK", 48, Ui.COLOR_GOLD)
	line1.position = Vector2(14, 4)
	add_child(line1)
	var ampersand := Sprite2D.new()
	ampersand.texture = load("res://src/UI/Screens/Menu/title-ampersand.png")
	ampersand.material = Ui.outline_material()
	ampersand.scale = Vector2(4, 4)
	ampersand.position = Vector2(58, 118)
	add_child(ampersand)
	var line2 := Ui.title("SHIP", 48, Ui.COLOR_TEXT)
	line2.position = Vector2(96, 100)
	add_child(line2)

	var subtitle := Ui.title("MENU_SUBTITLE", 8, Ui.COLOR_GOLD)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.size = Vector2(240, 12)
	subtitle.position = Vector2(56, 164)
	add_child(subtitle)


func _build_buttons() -> void:
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 6)
	_column.position = Vector2(318, 40)
	_column.custom_minimum_size = Vector2(154, 0)
	add_child(_column)

	_play_button = Ui.big_button("MENU_PLAY")
	_play_button.pressed.connect(_show_controls)
	_column.add_child(_play_button)

	_options_button = Ui.big_button("MENU_OPTIONS")
	_options_button.pressed.connect(_show_panel.bind(true, "options"))
	_column.add_child(_options_button)

	var scores := Ui.big_button("MENU_SCORES")
	scores.pressed.connect(func(): GlobalTransition.change_scene("res://src/UI/Screens/Scores.tscn"))
	_column.add_child(scores)

	_help_button = Ui.big_button("MENU_HELP")
	_help_button.pressed.connect(_show_panel.bind(true, "help"))
	_column.add_child(_help_button)

	# Pas de bouton quitter dans un navigateur
	if OS.get_name() != "Web":
		var quit := Ui.big_button("MENU_QUIT")
		quit.pressed.connect(get_tree().quit)
		_column.add_child(quit)


# --- debug (DEBUG=1) --------------------------------------------------------------

# Raccourcis vers les steps 2 et 3, sous le titre (textes non traduits)
func _build_debug() -> void:
	_debug_row = HBoxContainer.new()
	_debug_row.add_theme_constant_override("separation", 6)
	_debug_row.position = Vector2(92, 196)
	add_child(_debug_row)
	_debug_button("STAGE 2", GlobalGame.debug_start_dock, "res://src/Levels/LoadingDock.tscn")
	_debug_button("STAGE 3", GlobalGame.debug_start_city, "res://src/Levels/City.tscn")


func _debug_button(text: String, prepare: Callable, scene: String) -> void:
	var button := Ui.big_button(text)
	button.pressed.connect(func():
		# Un seul appui : un second preparerait une autre partie pendant le fondu
		for child in _debug_row.get_children():
			(child as Button).disabled = true
		prepare.call()
		GlobalTransition.change_scene(scene))
	_debug_row.add_child(button)


# --- options --------------------------------------------------------------------

func _build_options() -> void:
	_options = Ui.overlay_panel(self, "MENU_OPTIONS", 240)

	_difficulty_button = _option_row("OPTIONS_DIFFICULTY")
	_difficulty_button.pressed.connect(func(): GlobalGame.next_difficulty(); _refresh_difficulty())
	_refresh_difficulty()

	# Duree de chaque stage (remplissage, chargement, livraison)
	_step_button = _option_row("OPTIONS_STEP_TIME")
	_step_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_step_button.pressed.connect(func(): GlobalGame.next_step_minutes(); _refresh_step())
	_refresh_step()

	_language_button = _option_row("OPTIONS_LANGUAGE")
	_language_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_language_button.pressed.connect(func(): GlobalGame.next_language(); _refresh_language())
	_refresh_language()

	# Disposition du clavier : nomme les touches (ZQSD ou WASD)
	_layout_button = _option_row("CONTROLS_KEYBOARD")
	_layout_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_layout_button.pressed.connect(func(): GlobalInput.next_layout(); _layout_button.text = GlobalInput.get_layout_name())
	_layout_button.text = GlobalInput.get_layout_name()

	# Joystick et boutons a l'ecran (actifs d'office sur telephone / tablette)
	_touch_button = _option_row("CONTROLS_TOUCH")
	_touch_button.pressed.connect(GlobalInput.toggle_touch_mode)
	GlobalInput.touch_mode_changed.connect(func(_on): _refresh_touch())
	_refresh_touch()

	_sound_button = _option_row("OPTIONS_SOUND")
	_sound_button.expand_icon = false
	_sound_button.pressed.connect(GlobalAudio.toggle_sound)
	GlobalAudio.sound_toggled.connect(func(_on): _refresh_sound())
	_refresh_sound()

	var back := Ui.big_button("CONTROLS_BACK")
	back.pressed.connect(_show_panel.bind(false, "options"))
	_options.add_child(back)


# Intitule a gauche, bouton (valeur qui change a chaque appui) a droite
func _option_row(caption_key: String) -> Button:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var caption := Ui.label(caption_key, 8, Ui.COLOR_DIM)
	caption.custom_minimum_size = Vector2(72, 0)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(caption)
	var button := Ui.big_button("")
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(button)
	_options.add_child(row)
	return button


func _refresh_language() -> void:
	_language_button.text = GlobalGame.get_language_name()


func _refresh_difficulty() -> void:
	_difficulty_button.text = GlobalGame.get_difficulty_name()


func _refresh_step() -> void:
	_step_button.text = tr("OPTIONS_MINUTES") % GlobalGame.step_minutes


func _refresh_touch() -> void:
	_touch_button.text = "OPTIONS_ON" if GlobalInput.is_touch_mode() else "OPTIONS_OFF"


func _refresh_sound() -> void:
	var on := GlobalAudio.is_sound_enabled()
	_sound_button.text = "OPTIONS_ON" if on else "OPTIONS_OFF"
	_sound_button.icon = load("res://src/UI/Controls/Shared/icon-sound-on.png" if on else "res://src/UI/Controls/Shared/icon-sound-off.png")


# --- aide -----------------------------------------------------------------------

func _build_howto() -> void:
	var column := Ui.overlay_panel(self, "HELP_TITLE", 456)
	_howto = column

	# Deux colonnes : regles de base a gauche, extras (combo, cartons
	# speciaux, bonus, evenements) a droite
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 3)
	column.add_child(grid)
	var lines := [
		["box", "HELP_1"], ["heart-empty", "HELP_COMBO"],
		["camera", "HELP_2"], ["box", "HELP_STAGES"],
		["arrow", "HELP_3"], ["gold", "HELP_GOLD"],
		["tablet", "HELP_4"], ["fragile", "HELP_FRAGILE"],
		["usbkey", "HELP_5"], ["coffee", "HELP_POWERUPS"],
		["heart-empty", "HELP_6"], ["sheep", "HELP_EVENTS"],
	]
	for line in lines:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		row.add_child(_help_icon(line[0]))
		var text := Ui.label(line[1])
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size = Vector2(196, 0)
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(text)
		grid.add_child(row)

	# Touches choisies : texte mis a jour a chaque ouverture
	_keys_label = Ui.label("", 8, Ui.COLOR_DIM)
	_keys_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_keys_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_keys_label)

	var back := Ui.big_button("CONTROLS_BACK")
	back.pressed.connect(_show_panel.bind(false, "help"))
	column.add_child(back)


# Icone d'une ligne de l'aide (sprite manquant : case vide)
func _help_icon(kind: String) -> Control:
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(24, 16)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	var paths := {
		"box": ["res://src/Actors/Props/Box/box.png", Rect2(0, 2, 24, 22)],
		"gold": ["res://src/Actors/Props/Box/box-gold.png", Rect2(0, 2, 24, 22)],
		"fragile": ["res://src/Actors/Props/Box/fragile.png", Rect2()],
		"coffee": ["res://src/Actors/Props/PowerUp/powerup-coffee.png", Rect2()],
		"puddle": ["res://src/Levels/Warehouse/puddle.png", Rect2()],
		"sheep": ["res://src/Actors/Props/Sheep/sheep.png", Rect2(162, 8, 28, 16)],
		"arrow": ["res://src/Levels/Warehouse/arrow.png", Rect2()],
		"heart-empty": ["res://src/UI/Hud/heart-empty.png", Rect2()],
	}
	var path := ""
	var region := Rect2()
	if kind in GlobalGame.PRODUCTS:
		path = "res://src/Actors/Props/Products/product-%s.png" % kind
	elif paths.has(kind):
		path = paths[kind][0]
		region = paths[kind][1]
	if path == "" or !ResourceLoader.exists(path):
		return icon
	var tex: Texture2D = load(path)
	# Flaque plus large que la case : on n'en garde que le centre
	if kind == "puddle" and tex.get_width() > 24:
		region = Rect2((tex.get_width() - 24) / 2.0, maxf(0.0, (tex.get_height() - 16) / 2.0), 24, mini(16, tex.get_height()))
	if region.has_area():
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = region
		tex = atlas
	icon.texture = tex
	return icon


# Un seul panneau a la fois ; les boutons du menu ne prennent plus le focus
# tant qu'il est ouvert
func _show_panel(show: bool, which: String) -> void:
	var column := _options if which == "options" else _howto
	if which == "help":
		_keys_label.text = GlobalInput.hint_text()
	_set_menu_focusable(!show)
	Ui.show_overlay(column, show)
	if !show:
		(_options_button if which == "options" else _help_button).grab_focus()


func _set_menu_focusable(enabled: bool) -> void:
	var buttons := _column.get_children()
	if _debug_row:
		buttons += _debug_row.get_children()
	for child in buttons:
		(child as Button).focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE


# --- JOUER : ecran des touches avant la partie ----------------------------------------

func _show_controls() -> void:
	if _controls:
		return
	_set_menu_focusable(false)
	_controls = ControlsScreen.new(true)
	_controls.start_pressed.connect(func():
		GlobalGame.reset_game()
		GlobalTransition.change_scene("res://src/Levels/Warehouse.tscn"))
	_controls.closed.connect(_on_controls_closed)
	add_child(_controls)


func _on_controls_closed() -> void:
	_controls.queue_free()
	_controls = null
	_set_menu_focusable(true)
	_play_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if !event.is_action_pressed("ui_cancel"):
		return
	if Ui.is_overlay_open(_options):
		get_viewport().set_input_as_handled()
		_show_panel(false, "options")
	elif Ui.is_overlay_open(_howto):
		get_viewport().set_input_as_handled()
		_show_panel(false, "help")
