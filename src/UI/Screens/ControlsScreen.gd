class_name ControlsScreen
extends CanvasLayer

## Ecran TOUCHES, passage oblige apres JOUER comme dans Save The Sheep et
## Beat and Match to Pass : colonnes CLAVIER, MANETTE et TACTILE (fixe :
## toucher la colonne active / coupe les controles a l'ecran), et une
## zone de test (ControlsTestArea, avec joystick et boutons en mode tactile). Seuls les boutons du bas sont
## selectionnables : JOUER, MODIFIER (choisir une case puis appuyer sur la
## nouvelle touche), TESTER, DEFAUT, AZERTY / QWERTY (disposition du clavier,
## pour nommer les touches), RETOUR.
## Haut / bas : ligne, gauche / droite : colonne, Entree : modifier,
## Echap : termine (ou retour / arreter le test / annuler la capture).

signal start_pressed
signal closed

const SCREEN := Ui.SCREEN
# Pas des lignes du tableau : 12 px pour que les textes ne se touchent pas
const ROW_HEIGHT := 12.0
const HIGHLIGHT_OFFSET_Y := 6.0
const COLOR_HIGHLIGHT := Color(1.0, 0.83, 0.3, 0.18)
const HIGHLIGHT_TIME := 0.08

const TABLE_RECT := Rect2(36, 26, 408, 127)
const NAME_X := 44.0
const NAME_WIDTH := 112.0
const COLUMN_X := [156.0, 252.0, 348.0]
const COLUMN_WIDTH := 92.0
# GlobalInput.Device.KEYBOARD, GlobalInput.Device.GAMEPAD, GlobalInput.Device.TOUCH
const DEVICES := [0, 1, 2]
const COL_TOUCH := 2
const DEVICE_TITLES := ["CONTROLS_KEYBOARD", "CONTROLS_GAMEPAD", "CONTROLS_TOUCH"]
# Joystick et boutons dans la zone de test (TEST_AREA), consigne a gauche
const TEST_JOY_ZONE := Rect2(12, 182, 240, 60)
const TEST_JOY_REST := Vector2(44, 212)
const TEST_BUTTONS := {
	"action": ["Action", Vector2(448, 222), 2.0],
	"throw": ["Arrow", Vector2(410, 224), 1.75],
	"dash": ["Jump", Vector2(372, 224), 1.75],
}

# Un label Pixeled 8 fait 23 px de haut, texte visible de y + 6 a y + 17 ;
# le titre (16) se voit de y + 5 a y + 26
const Y_TITLE := -2.0
const Y_HEADER := 24.0
const Y_FIRST_ROW := 36.0
const Y_PAD_NAME := 148.0
# Sous le tableau (fin 153) et au-dessus du cadre de la zone de test (179)
const Y_MESSAGE := 161.0
const TEST_AREA := Rect2(12, 182, 456, 60)
const Y_BUTTONS := 246.0
const BUTTON_HEIGHT := 20.0

# Une ligne par action (GlobalInput.ACTIONS), puis la rangee de boutons
const ROW_BUTTONS := 9
enum Choice { PLAY, CHANGE, TEST, RESET, LAYOUT, BACK }
const BUTTON_TEXTS := {
	Choice.PLAY: "MENU_PLAY",
	Choice.CHANGE: "CONTROLS_CHANGE",
	Choice.TEST: "CONTROLS_TEST",
	Choice.RESET: "CONTROLS_RESET",
	Choice.LAYOUT: "QWERTY",
	Choice.BACK: "CONTROLS_BACK",
}
const BUTTON_WIDTH := 72.0
const BUTTON_GAP := 4.0

var _button_ids: Array = []
var _row := ROW_BUTTONS
var _col := 0
var _editing := false
var _capturing := false
var _testing := false
var _leaving := false

var _root: Control
var _highlight: Panel
var _highlight_tween: Tween
# [colonne][ligne] -> Label
var _values: Array = [[], [], []]
var _names: Array = []
var _pad_label: Label
var _message: Label
var _buttons: Array = []
var _message_tween: Tween
var _test_area: ControlsTestArea
var _touch: TouchControls
var _headers: Array = []


## with_play : ecran ouvert par JOUER, avec le bouton JOUER en premier
func _init(with_play := true) -> void:
	layer = 20
	_button_ids = [Choice.CHANGE, Choice.TEST, Choice.RESET, Choice.LAYOUT, Choice.BACK]
	if with_play:
		_button_ids.push_front(Choice.PLAY)


func _ready() -> void:
	# Les boutons du menu derriere ne doivent pas reagir aux touches de cet ecran
	get_viewport().gui_release_focus()
	_build_ui()
	_test_area = ControlsTestArea.new(TEST_AREA)
	_root.add_child(_test_area)
	_touch = TouchControls.new(TEST_JOY_ZONE, TEST_JOY_REST, TEST_BUTTONS)
	_touch.layer = layer + 1
	_touch.active = false
	add_child(_touch)
	GlobalInput.touch_mode_changed.connect(func(_on): refresh())
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	refresh()
	# Taille reelle des boutons connue apres la mise en page
	_place_highlight.call_deferred(true)
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, Ui.FADE_TIME * 1.5)


func _on_joy_connection_changed(_device: int, _connected: bool) -> void:
	refresh()


func _label(text: String, position: Vector2, width: float, alignment := HORIZONTAL_ALIGNMENT_LEFT, size := 8) -> Label:
	var label := Ui.label(text, size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 3)
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = position
	label.size = Vector2(width, ROW_HEIGHT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(label)
	return label


# Clic / toucher : selectionne la case puis la modifie
func _clickable(label: Label, row: int, col: int) -> void:
	label.mouse_filter = Control.MOUSE_FILTER_STOP
	label.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and !_capturing and !_leaving:
			if _testing:
				return
			if col == COL_TOUCH:
				_toggle_touch()
				return
			if !GlobalInput.is_remappable(GlobalInput.ACTIONS[row], DEVICES[col]):
				return
			_editing = true
			_row = row
			_col = col
			activate()
	)


func _build_ui() -> void:
	_root = Control.new()
	_root.size = SCREEN
	add_child(_root)

	# Meme fond que les autres ecrans ; arrete aussi les clics vers le menu
	Ui.sky(_root, false).mouse_filter = Control.MOUSE_FILTER_STOP
	for rect in [TABLE_RECT, TEST_AREA.grow(3)]:
		var panel := Panel.new()
		panel.position = rect.position
		panel.size = rect.size
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(panel)

	# Cadre or qui glisse d'une case a l'autre
	_highlight = Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = COLOR_HIGHLIGHT
	style.set_border_width_all(1)
	style.border_color = Ui.COLOR_GOLD
	style.anti_aliasing = false
	_highlight.add_theme_stylebox_override("panel", style)
	_highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_highlight.z_index = 1
	_root.add_child(_highlight)

	var title := Ui.title("CONTROLS_TITLE", 16, Ui.COLOR_GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, Y_TITLE)
	title.size = Vector2(SCREEN.x, 20)
	_root.add_child(title)

	for col in DEVICES.size():
		var header := _label(DEVICE_TITLES[col], Vector2(COLUMN_X[col], Y_HEADER), COLUMN_WIDTH, HORIZONTAL_ALIGNMENT_CENTER)
		header.add_theme_color_override("font_color", Ui.COLOR_GOLD)
		_headers.append(header)
		if col == COL_TOUCH:
			_clickable(header, 0, col)

	for row in GlobalInput.ACTIONS.size():
		var y := Y_FIRST_ROW + ROW_HEIGHT * row
		var action: String = GlobalInput.ACTIONS[row]
		_names.append(_label(GlobalInput.ACTION_LABELS[action], Vector2(NAME_X + 4, y), NAME_WIDTH))
		for col in DEVICES.size():
			var value := _label("", Vector2(COLUMN_X[col], y), COLUMN_WIDTH, HORIZONTAL_ALIGNMENT_CENTER)
			value.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			_clickable(value, row, col)
			_values[col].append(value)

	_pad_label = _label("", Vector2(0, Y_PAD_NAME), SCREEN.x, HORIZONTAL_ALIGNMENT_CENTER)
	_pad_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_pad_label.clip_text = true
	_pad_label.add_theme_color_override("font_color", Ui.COLOR_DIM)
	_message = _label("", Vector2(0, Y_MESSAGE), SCREEN.x, HORIZONTAL_ALIGNMENT_CENTER)

	var total := _button_ids.size() * BUTTON_WIDTH + (_button_ids.size() - 1) * BUTTON_GAP
	for i in _button_ids.size():
		var x := (SCREEN.x - total) / 2 + i * (BUTTON_WIDTH + BUTTON_GAP)
		var button := Ui.small_button(BUTTON_TEXTS[_button_ids[i]])
		# Pas de focus : la navigation est geree ici, comme les sons
		button.set_meta("no_ui_sound", true)
		button.focus_mode = Control.FOCUS_NONE
		button.position = Vector2(x, Y_BUTTONS)
		if _button_ids[i] == Choice.LAYOUT:
			button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.pressed.connect(_on_button_pressed.bind(i))
		_root.add_child(button)
		# Apres l'ajout : la taille minimale vient alors du theme du jeu
		button.size = Vector2(BUTTON_WIDTH, BUTTON_HEIGHT)
		_buttons.append(button)


func _on_button_pressed(index: int) -> void:
	if _capturing or _leaving:
		return
	if _button_ids[index] != Choice.CHANGE:
		_editing = false
	_row = ROW_BUTTONS
	_col = index
	activate()


func set_testing(enabled: bool) -> void:
	_capturing = false
	_testing = enabled
	_test_area.set_active(enabled)
	_touch.active = enabled
	refresh()


func _toggle_touch() -> void:
	GlobalInput.toggle_touch_mode()
	GlobalAudio.play_sfx("ui_select")
	refresh()


func refresh() -> void:
	var key_conflicts := GlobalInput.conflicting_keys()
	var button_conflicts := GlobalInput.conflicting_buttons()
	for row in GlobalInput.ACTIONS.size():
		var action: String = GlobalInput.ACTIONS[row]
		for col in DEVICES.size():
			var device: int = DEVICES[col]
			var label: Label = _values[col][row]
			var selected := _is_selected(row, col)
			if selected and _capturing:
				label.text = tr("CONTROLS_PRESS_KEY" if device == GlobalInput.Device.KEYBOARD else "CONTROLS_PRESS_BUTTON")
			else:
				label.text = GlobalInput.action_label(action, device)
			var editable := GlobalInput.is_remappable(action, device)
			if device == GlobalInput.Device.TOUCH:
				editable = GlobalInput.is_touch_mode()
			var error: bool = key_conflicts.has(GlobalInput.keys[action]) if device == GlobalInput.Device.KEYBOARD \
				else device == GlobalInput.Device.GAMEPAD and button_conflicts.has(action)
			_set_color(label, selected, Ui.COLOR_RED if error else (Ui.COLOR_TEXT if editable else Ui.COLOR_DIM))

	var touch_header: Label = _headers[COL_TOUCH]
	touch_header.text = "%s %s" % [tr("CONTROLS_TOUCH"), tr("OPTIONS_ON" if GlobalInput.is_touch_mode() else "OPTIONS_OFF")]
	touch_header.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	touch_header.add_theme_color_override("font_color", Ui.COLOR_GOLD if GlobalInput.is_touch_mode() else Ui.COLOR_DIM)

	var pad_name := GlobalInput.gamepad_name()
	_pad_label.text = pad_name if pad_name != "" else tr("CONTROLS_NO_GAMEPAD")

	var error_key := GlobalInput.validation_error()
	var color := Ui.COLOR_DIM
	if _capturing:
		var keyboard: bool = DEVICES[_col] == GlobalInput.Device.KEYBOARD
		_message.text = "CONTROLS_MSG_CAPTURE_KEY" if keyboard else "CONTROLS_MSG_CAPTURE_BUTTON"
		color = Ui.COLOR_GOLD
	elif _testing:
		_message.text = "CONTROLS_MSG_TEST_TOUCH" if GlobalInput.is_touch_mode() else "CONTROLS_MSG_TEST"
		color = Ui.COLOR_GOLD
	elif error_key != "":
		_message.text = error_key
		color = Ui.COLOR_RED
	elif _editing:
		_message.text = "CONTROLS_MSG_EDIT"
	elif GlobalInput.is_touch_mode():
		_message.text = "CONTROLS_MSG_IDLE_TOUCH"
	else:
		_message.text = "CONTROLS_MSG_IDLE"
	_message.add_theme_color_override("font_color", color)

	for i in _buttons.size():
		var enabled: bool = _button_ids[i] != Choice.PLAY or error_key == ""
		_set_color(_buttons[i], _is_selected(ROW_BUTTONS, i), Ui.COLOR_TEXT if enabled else Ui.COLOR_DIM)
		if _button_ids[i] == Choice.TEST:
			_buttons[i].text = "CONTROLS_STOP" if _testing else "CONTROLS_TEST"
		elif _button_ids[i] == Choice.LAYOUT:
			_buttons[i].text = GlobalInput.get_layout_name()
	_place_highlight()


func _is_selected(row: int, col: int) -> bool:
	return _row == row and _col == col and !_testing


func _set_color(control: Control, selected: bool, normal := Ui.COLOR_TEXT) -> void:
	var color := Ui.COLOR_GOLD if selected else normal
	control.add_theme_color_override("font_color", color)
	if control is Button:
		control.add_theme_color_override("font_hover_color", color)
		control.add_theme_color_override("font_pressed_color", color)


func _place_highlight(instant := false) -> void:
	_highlight.visible = !_testing
	var rect: Rect2 = (_buttons[_col] as Button).get_rect().grow(1) if _row == ROW_BUTTONS \
		else Rect2(COLUMN_X[_col], Y_FIRST_ROW + ROW_HEIGHT * _row + HIGHLIGHT_OFFSET_Y, COLUMN_WIDTH, ROW_HEIGHT)
	if _highlight_tween:
		_highlight_tween.kill()
	if instant:
		_highlight.position = rect.position
		_highlight.size = rect.size
		return
	_highlight_tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_highlight_tween.tween_property(_highlight, "position", rect.position, HIGHLIGHT_TIME)
	_highlight_tween.tween_property(_highlight, "size", rect.size, HIGHLIGHT_TIME)


# Lignes modifiables de la colonne (sur la manette, les deplacements sont fixes)
func selectable_rows() -> Array:
	if !_editing:
		return [ROW_BUTTONS]
	if DEVICES[_col] == GlobalInput.Device.TOUCH:
		return [0]
	var rows := []
	for row in GlobalInput.ACTIONS.size():
		if GlobalInput.is_remappable(GlobalInput.ACTIONS[row], DEVICES[_col]):
			rows.append(row)
	return rows


func set_editing(enabled: bool) -> void:
	if _testing:
		set_testing(false)
	_editing = enabled
	_row = 0 if enabled else ROW_BUTTONS
	_col = 0 if enabled else _button_ids.find(Choice.CHANGE)
	GlobalAudio.play_sfx("ui_move")
	refresh()


func _input(event: InputEvent) -> void:
	if _leaving:
		return
	if _capturing:
		_capture(event)
		return
	if _testing:
		# Les touches pilotent Gordon (zone de test) ; Echap ou Start arretent
		# le test (pas ui_cancel : le bouton B de la manette est le dash)
		if _is_escape(event) or _is_pad_cancel(event):
			set_testing(false)
		if !(event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouse):
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("ui_up"):
		_move(-1)
	elif event.is_action_pressed("ui_down"):
		_move(1)
	elif event.is_action_pressed("ui_left"):
		_horizontal(-1)
	elif event.is_action_pressed("ui_right"):
		_horizontal(1)
	elif event.is_action_pressed("ui_cancel"):
		if _editing:
			set_editing(false)
		else:
			_leave(false)
	elif event.is_action_pressed("ui_accept"):
		activate()
	elif !(event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return
	# Rien d'autre n'atteint le menu derriere
	get_viewport().set_input_as_handled()


static func _is_escape(event: InputEvent) -> bool:
	return event is InputEventKey and event.pressed and !event.echo and event.keycode == KEY_ESCAPE


static func _is_pad_cancel(event: InputEvent) -> bool:
	return event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_START, JOY_BUTTON_BACK]


func _capture(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	var action: String = GlobalInput.ACTIONS[_row]
	if DEVICES[_col] == GlobalInput.Device.KEYBOARD:
		if event is InputEventKey and event.pressed and !event.echo:
			if !_is_escape(event):
				GlobalInput.set_key(action, GlobalInput.keycode_from_event(event))
				GlobalAudio.play_sfx("ui_select")
			_end_capture()
		elif event is InputEventJoypadButton and event.pressed:
			_end_capture()
		return
	if _is_escape(event) or _is_pad_cancel(event):
		_end_capture()
		return
	var button := GlobalInput.button_from_event(event)
	if button >= 0:
		GlobalInput.set_button(action, button)
		GlobalAudio.play_sfx("ui_select")
		_end_capture()


func _end_capture() -> void:
	_capturing = false
	refresh()


func _move(direction: int) -> void:
	var rows := selectable_rows()
	if rows.size() <= 1:
		return
	_row = rows[wrapi(rows.find(_row) + direction, 0, rows.size())]
	GlobalAudio.play_sfx("ui_move")
	refresh()


func _horizontal(direction: int) -> void:
	var count := _button_ids.size() if _row == ROW_BUTTONS else DEVICES.size()
	_col = wrapi(_col + direction, 0, count)
	var rows := selectable_rows()
	if !rows.has(_row):
		_row = rows[0]
	GlobalAudio.play_sfx("ui_move")
	refresh()


func activate() -> void:
	if _row != ROW_BUTTONS:
		if DEVICES[_col] == GlobalInput.Device.TOUCH:
			_toggle_touch()
			return
		if GlobalInput.is_remappable(GlobalInput.ACTIONS[_row], DEVICES[_col]):
			_capturing = true
			GlobalAudio.play_sfx("ui_move")
			refresh()
		return
	match _button_ids[_col]:
		Choice.PLAY:
			_leave(true)
		Choice.CHANGE:
			set_editing(true)
		Choice.TEST:
			set_testing(!_testing)
		Choice.RESET:
			if _testing:
				set_testing(false)
			GlobalInput.reset()
			GlobalInput.apply()
			GlobalAudio.play_sfx("ui_select")
			refresh()
		Choice.LAYOUT:
			GlobalInput.next_layout()
			GlobalAudio.play_sfx("ui_select")
			refresh()
		Choice.BACK:
			_leave(false)


# Touches en double : on reste sur l'ecran tant que ce n'est pas corrige
func _leave(start: bool) -> void:
	if _leaving:
		return
	if GlobalInput.validation_error() != "":
		GlobalAudio.play_sfx("empty")
		_shake_message()
		return
	_leaving = true
	set_testing(false)
	GlobalInput.save_config()
	if start:
		start_pressed.emit()
		return
	var tween := create_tween()
	tween.tween_property(_root, "modulate:a", 0.0, Ui.FADE_TIME)
	tween.tween_callback(closed.emit)


func _shake_message() -> void:
	if _message_tween:
		_message_tween.kill()
	_message_tween = create_tween()
	for offset in [-3, 3, -2, 2, 0]:
		_message_tween.tween_property(_message, "position:x", float(offset), 0.04)
