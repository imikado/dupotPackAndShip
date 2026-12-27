class_name TouchControls
extends CanvasLayer

## Controles tactiles a l'ecran, comme Controls de Save The Sheep : joystick
## flottant a gauche (4 directions, analogique) et boutons a droite qui
## appuient sur les actions existantes (action, dash, throw, pause) ; la
## logique du jeu ne change pas. Visibles seulement en mode tactile
## (GlobalInput.is_touch_mode) et tant que `active`. Sous un panneau ouvert
## (Ui.OVERLAY_GROUP), seul le bouton pause reste.

const DIR := "res://src/UI/Controls/Touch/"
const BUTTON_ALPHA := 0.55
const BUTTON_PRESSED_ALPHA := 0.95
const JOY_IDLE_ALPHA := 0.35
const JOY_ACTIVE_ALPHA := 0.8
# Course du bouton du joystick et zone morte, en pixels du jeu
const TRAVEL := 12.0
const DEAD_ZONE := 3.0
const BUTTON_RADIUS := 9.0
const MOVES := ["move_left", "move_right", "move_up", "move_down"]
# action -> [texture, centre, echelle]
const GAME_BUTTONS := {
	"action": ["Action", Vector2(452, 164), 2.5],
	"throw": ["Arrow", Vector2(410, 174), 2.0],
	"dash": ["Jump", Vector2(456, 122), 2.0],
	"pause": ["Pause", Vector2(464, 54), 1.5],
}

## Zone ou le pouce lance le joystick
var zone := Rect2(0, 40, 300, 230)
## Ou attend le joystick quand aucun pouce n'est dessus
var rest_position := Vector2(56, 214)
var buttons_layout: Dictionary = GAME_BUTTONS
## false : pas de joystick, les deplacements passent par des boutons (conduite)
var joystick := true
var active := true:
	set(value):
		active = value
		_refresh()

var _base: Sprite2D
var _knob: Sprite2D
var _joystick: Node2D
var _buttons: Array[TouchScreenButton] = []
# Libelles des boutons, masques avec eux
var _captions: Array[Label] = []
# Un panneau est ouvert par-dessus le jeu
var _masked := false
var _touch_index := -1
var _origin := Vector2.ZERO


func _init(joy_zone := Rect2(), joy_rest := Vector2.ZERO, layout := {}) -> void:
	layer = 15
	if joy_zone.has_area():
		zone = joy_zone
		rest_position = joy_rest
	if !layout.is_empty():
		buttons_layout = layout


func _ready() -> void:
	# Le bouton pause doit marcher jeu en pause
	process_mode = Node.PROCESS_MODE_ALWAYS
	_joystick = Node2D.new()
	add_child(_joystick)
	_joystick.visible = joystick
	_base = Sprite2D.new()
	_base.texture = load(DIR + "JoystickBase.png")
	_joystick.add_child(_base)
	_knob = Sprite2D.new()
	_knob.texture = load(DIR + "JoystickKnob.png")
	_base.add_child(_knob)

	for action in buttons_layout:
		var spec: Array = buttons_layout[action]
		var button := TouchScreenButton.new()
		button.texture_normal = load(DIR + spec[0] + ".png")
		button.texture_pressed = load(DIR + spec[0] + "Pressed.png")
		var shape := CircleShape2D.new()
		shape.radius = BUTTON_RADIUS
		button.shape = shape
		button.shape_centered = true
		button.scale = Vector2.ONE * spec[2]
		# 4e valeur : rotation de l'icone autour du centre ; 5e : cle du libelle
		var angle: float = spec[3] if spec.size() > 3 else 0.0
		button.rotation = angle
		button.position = (spec[1] - (Vector2(8, 8) * spec[2]).rotated(angle)).round()
		# Le pouce peut glisser d'un bouton a l'autre (conduite)
		button.passby_press = !joystick and action not in ["pause", "throw", "gps", "vehicle"]
		button.action = action
		button.modulate.a = BUTTON_ALPHA
		button.pressed.connect(func(): button.modulate.a = BUTTON_PRESSED_ALPHA)
		button.released.connect(func(): button.modulate.a = BUTTON_ALPHA)
		add_child(button)
		_buttons.append(button)
		if spec.size() > 4:
			var caption := Ui.label(spec[4])
			caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
			caption.size.x = 64
			caption.position = (spec[1] + Vector2(-32, 8.0 * spec[2] - 6.0)).round()
			add_child(caption)
			if action != "pause":
				_captions.append(caption)

	GlobalInput.touch_mode_changed.connect(func(_on): _refresh())
	_refresh()
	# Le joystick part de sa place de repos, pas du coin (0, 0)
	reset()
	_update_mask()


func _process(_delta: float) -> void:
	_update_mask()


# Masque les commandes sous les panneaux ; reset au changement d'etat seulement
func _update_mask() -> void:
	var masked := get_tree().get_first_node_in_group(Ui.OVERLAY_GROUP) != null
	if masked == _masked:
		return
	_masked = masked
	# Avant de masquer : les boutons encore presses relachent leur action
	if visible:
		reset()
	_joystick.visible = joystick and !masked
	for button in _buttons:
		if button.action != "pause":
			button.visible = !masked
	for caption in _captions:
		caption.visible = !masked


func _exit_tree() -> void:
	reset()


func _refresh() -> void:
	var shown := active and GlobalInput.is_touch_mode()
	if visible != shown or !shown:
		reset()
	visible = shown


## Relache le joystick et les boutons
func reset() -> void:
	_touch_index = -1
	for action in MOVES:
		Input.action_release(action)
	for button in _buttons:
		if button.is_pressed() and button.action != "pause":
			Input.action_release(button.action)
		button.modulate.a = BUTTON_ALPHA
	if _base:
		_base.position = rest_position
		_knob.position = Vector2.ZERO
		_joystick.modulate.a = JOY_IDLE_ALPHA


func _input(event: InputEvent) -> void:
	# Ecoute aussi en pause (process ALWAYS) : le lacher du pouce n'est pas perdu
	if !visible or !joystick or _masked:
		return
	if event is InputEventScreenTouch:
		if event.pressed and _touch_index == -1 and zone.has_point(event.position):
			_touch_index = event.index
			_origin = event.position
			_base.position = event.position.round()
			_joystick.modulate.a = JOY_ACTIVE_ALPHA
			_update(event.position)
		elif !event.pressed and event.index == _touch_index:
			reset()
	elif event is InputEventScreenDrag and event.index == _touch_index:
		_update(event.position)


func _update(thumb: Vector2) -> void:
	var delta := thumb - _origin
	if delta.length() > TRAVEL:
		# Le socle suit le pouce : repartir dans l'autre sens reagit aussitot
		_origin = thumb - delta.normalized() * TRAVEL
		delta = thumb - _origin
		_base.position = _origin.round()
	_knob.position = delta.round()
	var dir := Vector2.ZERO if delta.length() < DEAD_ZONE else delta / TRAVEL
	_set_action("move_left", -dir.x)
	_set_action("move_right", dir.x)
	_set_action("move_up", -dir.y)
	_set_action("move_down", dir.y)


func _set_action(action: String, strength: float) -> void:
	if strength > 0.0:
		Input.action_press(action, clampf(strength, 0.0, 1.0))
	else:
		Input.action_release(action)
