extends Node

## Touches du joueur, comme GlobalInput de Save The Sheep : une touche clavier et
## un bouton de manette par action, modifiables dans l'ecran TOUCHES du menu et
## sauves dans user://controls.cfg. Touches physiques : meme place en AZERTY et
## QWERTY ; la disposition choisie par le joueur (`layout`) ne sert qu'a
## nommer les touches (le W physique s'affiche Z en AZERTY). Les touches du projet (fleches, E, Entree...) restent valides, sauf
## celles reprises par une autre action. Sur la manette, les deplacements
## restent sur la croix et le stick gauche.

## Dernier peripherique utilise : les aides affichent ses touches
signal device_changed(device: int)
## Controles tactiles a l'ecran affiches (true) ou caches (false)
signal touch_mode_changed(enabled: bool)

enum Device { KEYBOARD, GAMEPAD, TOUCH }

const PATH_CONFIG := "user://controls.cfg"
const ACTIONS := ["move_up", "move_down", "move_left", "move_right", "action", "dash", "throw", "gps", "vehicle"]
const ACTION_LABELS := {
	"move_up": "CONTROL_UP",
	"move_down": "CONTROL_DOWN",
	"move_left": "CONTROL_LEFT",
	"move_right": "CONTROL_RIGHT",
	"action": "CONTROL_ACTION",
	"dash": "CONTROL_DASH",
	"throw": "CONTROL_THROW",
	"gps": "CONTROL_GPS",
	"vehicle": "CONTROL_VEHICLE",
}
const DEFAULT_KEYS := {
	"move_up": KEY_W, "move_down": KEY_S, "move_left": KEY_A, "move_right": KEY_D,
	"action": KEY_SPACE, "dash": KEY_SHIFT, "throw": KEY_X, "gps": KEY_G,
	"vehicle": KEY_R,
}
const GAMEPAD_MOVE := {
	"move_up": [JOY_BUTTON_DPAD_UP, JOY_AXIS_LEFT_Y, -1.0],
	"move_down": [JOY_BUTTON_DPAD_DOWN, JOY_AXIS_LEFT_Y, 1.0],
	"move_left": [JOY_BUTTON_DPAD_LEFT, JOY_AXIS_LEFT_X, -1.0],
	"move_right": [JOY_BUTTON_DPAD_RIGHT, JOY_AXIS_LEFT_X, 1.0],
}
const GAMEPAD_REMAPPABLE := ["action", "dash", "throw", "gps", "vehicle"]
const DEFAULT_BUTTONS := {"action": JOY_BUTTON_A, "dash": JOY_BUTTON_B, "throw": JOY_BUTTON_Y,
	"gps": JOY_BUTTON_RIGHT_STICK, "vehicle": JOY_BUTTON_X}
# Deplacements et pause
const GAMEPAD_RESERVED := [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN,
	JOY_BUTTON_START, JOY_BUTTON_BACK, JOY_BUTTON_GUIDE]
const BUTTON_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
}
const DEADZONE := 0.5
# Controles tactiles (fixes) : joystick a gauche, boutons a droite
const TOUCH_LABELS := {
	"move_up": "CONTROLS_JOYSTICK", "move_down": "CONTROLS_JOYSTICK",
	"move_left": "CONTROLS_JOYSTICK", "move_right": "CONTROLS_JOYSTICK",
	"action": "TOUCH_HAND", "dash": "TOUCH_RUN", "throw": "TOUCH_ARROW", "gps": "TOUCH_GPS",
	"vehicle": "TOUCH_VEHICLE",
}

const LAYOUTS := ["qwerty", "azerty"]
const LAYOUT_NAMES := {"qwerty": "QWERTY", "azerty": "AZERTY"}
# Touche physique (position QWERTY) -> nom en AZERTY ; les chiffres gardent
# leur nom (pas d'accents dans la police Pixeled)
const AZERTY_LABELS := {
	KEY_Q: "A", KEY_W: "Z", KEY_A: "Q", KEY_Z: "W", KEY_SEMICOLON: "M",
	KEY_M: ",", KEY_COMMA: ";", KEY_PERIOD: ":", KEY_SLASH: "!",
	KEY_BRACKETLEFT: "^", KEY_BRACKETRIGHT: "$", KEY_APOSTROPHE: "U",
}

var keys := {}
var buttons := {}
var last_device: int = Device.KEYBOARD
var layout := "qwerty"
var _touch_mode := false
# false pendant les captures d'ecran : la config du joueur n'est pas ecrasee
var save_enabled := true
# Evenements des actions tels que definis dans project.godot
var _project_events := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# « pause » est memorisee aussi, sans etre reaffectable (hors ACTIONS)
	for action in ACTIONS + ["pause"]:
		_project_events[action] = InputMap.action_get_events(action).map(func(event): return event.duplicate())
	layout = _detect_layout()
	_touch_mode = is_mobile()
	reset()
	load_config()
	apply()
	if _touch_mode:
		last_device = Device.TOUCH


func _input(event: InputEvent) -> void:
	var device := -1
	if event is InputEventKey and event.pressed:
		device = Device.KEYBOARD
	elif event is InputEventJoypadButton and event.pressed:
		device = Device.GAMEPAD
	elif event is InputEventJoypadMotion and absf(event.axis_value) > DEADZONE:
		device = Device.GAMEPAD
	elif event is InputEventScreenTouch and event.pressed and _touch_mode:
		device = Device.TOUCH
	if device >= 0 and device != last_device:
		last_device = device
		device_changed.emit(device)


# Controles tactiles, comme Save The Sheep : reglage sauve (TACTILE dans les
# OPTIONS et l'ecran TOUCHES), actif par defaut sur telephone / tablette
func is_mobile() -> bool:
	if OS.has_feature("firetv"):
		return false
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


func is_touch_mode() -> bool:
	return _touch_mode


func set_touch_mode(enabled: bool) -> void:
	enabled = enabled and !OS.has_feature("firetv")
	if enabled == _touch_mode:
		return
	_touch_mode = enabled
	save_config()
	touch_mode_changed.emit(enabled)
	var device := Device.TOUCH if enabled else Device.KEYBOARD
	if device != last_device:
		last_device = device
		device_changed.emit(device)


func toggle_touch_mode() -> void:
	set_touch_mode(!_touch_mode)


func reset() -> void:
	keys = DEFAULT_KEYS.duplicate()
	buttons = DEFAULT_BUTTONS.duplicate()


# Disposition du systeme si on sait la lire, sinon AZERTY pour les francophones
func _detect_layout() -> String:
	if DisplayServer.get_name() != "headless" and DisplayServer.keyboard_get_keycode_from_physical(KEY_Q) == KEY_A:
		return "azerty"
	return "azerty" if OS.get_locale_language() == "fr" else "qwerty"


func set_layout(value: String) -> void:
	if LAYOUTS.has(value):
		layout = value
		save_config()


func next_layout() -> void:
	set_layout(LAYOUTS[(LAYOUTS.find(layout) + 1) % LAYOUTS.size()])


func get_layout_name() -> String:
	return LAYOUT_NAMES[layout]


func set_key(action: String, keycode: int) -> void:
	keys[action] = keycode
	apply()


func set_button(action: String, button: int) -> void:
	buttons[action] = button
	apply()


func is_remappable(action: String, device: int) -> bool:
	return device == Device.KEYBOARD or GAMEPAD_REMAPPABLE.has(action)


func has_gamepad() -> bool:
	return !Input.get_connected_joypads().is_empty()


func gamepad_name() -> String:
	var pads := Input.get_connected_joypads()
	return "" if pads.is_empty() else Input.get_joy_name(pads[0]).to_upper()


# Touche physique d'un evenement (la touche de la disposition s'il n'y en a pas)
func keycode_from_event(event: InputEventKey) -> int:
	return event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode


# Bouton pour la reaffectation, -1 si l'evenement ne convient pas
func button_from_event(event: InputEvent) -> int:
	if event is InputEventJoypadButton and event.pressed and not GAMEPAD_RESERVED.has(event.button_index):
		return event.button_index
	return -1


# Nom de la touche dans la disposition choisie (Z en AZERTY pour le W physique)
func key_label(keycode: int) -> String:
	var text := OS.get_keycode_string(keycode).to_upper()
	if layout == "azerty" and AZERTY_LABELS.has(keycode):
		text = AZERTY_LABELS[keycode]
	# Caractere absent de la police Pixeled : nom de la position QWERTY
	if text.length() == 1 and !Ui.FONT.has_char(text.unicode_at(0)):
		text = OS.get_keycode_string(keycode).to_upper()
	var translated := tr("KEY_" + text)
	return text if translated == "KEY_" + text else translated


func button_label(button: int) -> String:
	return BUTTON_NAMES.get(button, "BTN %d" % button)


func action_label(action: String, device: int) -> String:
	if device == Device.TOUCH:
		return tr(TOUCH_LABELS[action])
	if device == Device.KEYBOARD:
		return key_label(keys[action])
	if GAMEPAD_REMAPPABLE.has(action):
		return button_label(buttons[action])
	return tr("CONTROLS_STICK")


func _move_label() -> String:
	var move := tr("CONTROLS_STICK")
	if last_device == Device.TOUCH:
		move = tr("CONTROLS_JOYSTICK")
	elif last_device == Device.KEYBOARD:
		var names := []
		var short := true
		for action in ["move_up", "move_left", "move_down", "move_right"]:
			var name := key_label(keys[action])
			names.append(name)
			short = short and name.length() == 1
		move = "".join(names) if short else "/".join(names)
	return move


# Debut des aides : les deplacements. Rien en tactile (le joystick se voit,
# et la ligne depasserait l'ecran)
func _move_hint() -> String:
	if last_device == Device.TOUCH:
		return ""
	return "%s : %s   " % [_move_label(), tr("HINT_MOVE")]


## Aide des touches pour le peripherique utilise en dernier
func hint_text() -> String:
	return "%s%s : %s   %s : %s   %s : %s" % [
		_move_hint(),
		action_label("action", last_device), tr("HINT_ACTION"),
		action_label("dash", last_device), tr("HINT_DASH"),
		action_label("throw", last_device), tr("HINT_THROW"),
	]


## Aide du step 2 (quai) : a pied on monte dans le chariot, au volant le dash
## en descend ; « honk » ajoute le klaxon (vehicule charge a portee)
## a la place des deplacements, faute de largeur ; « throwing » (colis en main)
## annonce le lancer a la place du chariot
func stage2_hint_text(driving: bool, honk := false, throwing := false) -> String:
	var last := "%s : %s" % [action_label("dash", last_device), tr("HINT_GET_OFF")] if driving else tr("HINT_FORKLIFT")
	if honk:
		last += "   %s : %s" % [action_label("throw", last_device), tr("HINT_HONK")]
	if throwing:
		last = "%s : %s" % [action_label("throw", last_device), tr("HINT_THROW")]
	var first := "" if honk else _move_hint()
	return "%s%s : %s   %s" % [
		first,
		action_label("action", last_device), tr("HINT_ACTION"),
		last,
	]


## Commandes de conduite en ville (step 3) ; vide en tactile : les boutons a
## l'ecran portent deja leur nom (City.DRIVE_BUTTONS)
func city_drive_hint_text() -> String:
	if last_device == Device.TOUCH:
		return ""
	var handbrake := action_label("dash", last_device)
	if last_device == Device.GAMEPAD:
		return tr("CITY_DRIVE_PAD") % [tr("CONTROLS_STICK"), handbrake]
	return tr("CITY_DRIVE_KEYS") % [
		key_label(keys["move_up"]), key_label(keys["move_down"]),
		key_label(keys["move_left"]), key_label(keys["move_right"]), handbrake,
	]


func conflicting_keys() -> Array:
	var seen := {}
	var conflicts := []
	for action in ACTIONS:
		if seen.has(keys[action]):
			conflicts.append(keys[action])
		seen[keys[action]] = true
	return conflicts


func conflicting_buttons() -> Array:
	var conflicts := []
	for action in GAMEPAD_REMAPPABLE:
		for other in GAMEPAD_REMAPPABLE:
			if other != action and buttons[other] == buttons[action] and not conflicts.has(action):
				conflicts.append(action)
	return conflicts


## "" si les touches sont jouables, sinon la cle du message a afficher
func validation_error() -> String:
	if !conflicting_keys().is_empty():
		return "CONTROLS_SAME_KEY"
	if !conflicting_buttons().is_empty():
		return "CONTROLS_SAME_BUTTON"
	return ""


# Touches et boutons vers l'InputMap
func apply() -> void:
	var configured := {}
	for action in ACTIONS:
		var events := []
		var key := InputEventKey.new()
		key.physical_keycode = keys[action]
		events.append(key)
		if GAMEPAD_MOVE.has(action):
			var button := InputEventJoypadButton.new()
			button.device = -1
			button.button_index = GAMEPAD_MOVE[action][0]
			events.append(button)
			var motion := InputEventJoypadMotion.new()
			motion.device = -1
			motion.axis = GAMEPAD_MOVE[action][1]
			motion.axis_value = GAMEPAD_MOVE[action][2]
			events.append(motion)
		else:
			var button := InputEventJoypadButton.new()
			button.device = -1
			button.button_index = buttons[action]
			events.append(button)
		configured[action] = events

	for action in ACTIONS:
		InputMap.action_erase_events(action)
		for event in configured[action]:
			InputMap.action_add_event(action, event)
		# Touches du projet encore libres
		for event in _project_events[action]:
			var taken := false
			for other in ACTIONS:
				for existing in configured[other]:
					if _same_input(event, existing):
						taken = true
			if !taken:
				InputMap.action_add_event(action, event.duplicate())

	# Pause : une touche reprise par une action de jeu ne met plus en pause
	InputMap.action_erase_events("pause")
	for event in _project_events["pause"]:
		var taken := false
		for action in ACTIONS:
			for existing in configured[action]:
				if _same_input(event, existing):
					taken = true
		if !taken:
			InputMap.action_add_event("pause", event.duplicate())


static func _same_input(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventKey and b is InputEventKey:
		var key_a: int = a.physical_keycode if a.physical_keycode != KEY_NONE else a.keycode
		var key_b: int = b.physical_keycode if b.physical_keycode != KEY_NONE else b.keycode
		return key_a == key_b
	if a is InputEventJoypadButton and b is InputEventJoypadButton:
		return a.button_index == b.button_index
	if a is InputEventJoypadMotion and b is InputEventJoypadMotion:
		return a.axis == b.axis and signf(a.axis_value) == signf(b.axis_value)
	return false


func save_config() -> void:
	if !save_enabled:
		return
	var config := ConfigFile.new()
	config.set_value("controls", "keys", keys)
	config.set_value("controls", "buttons", buttons)
	config.set_value("controls", "layout", layout)
	config.set_value("controls", "touch", _touch_mode)
	config.save(PATH_CONFIG)


func load_config() -> void:
	var config := ConfigFile.new()
	if config.load(PATH_CONFIG) != OK:
		return
	var saved_layout = config.get_value("controls", "layout", layout)
	if LAYOUTS.has(saved_layout):
		layout = saved_layout
	var touch = config.get_value("controls", "touch", _touch_mode)
	if touch is bool:
		_touch_mode = touch and !OS.has_feature("firetv")
	var saved_keys = config.get_value("controls", "keys", {})
	if saved_keys is Dictionary:
		for action in ACTIONS:
			if typeof(saved_keys.get(action)) == TYPE_INT:
				keys[action] = saved_keys[action]
	var saved_buttons = config.get_value("controls", "buttons", {})
	if saved_buttons is Dictionary:
		for action in GAMEPAD_REMAPPABLE:
			if typeof(saved_buttons.get(action)) == TYPE_INT:
				buttons[action] = saved_buttons[action]
