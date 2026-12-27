class_name DestinationPicker
extends CanvasLayer

## Choix du prochain client, step 3 : a gauche la ville entiere en grand, a
## droite les colis restants du vehicule. Haut-bas puis action, ou un appui
## sur une ligne. Le premier vise est le plus proche.

signal chosen(index: int)

const VISIBLE_ROWS := 6
const ROW_SIZE := Vector2(226, 22)
const ROW_GAP := 2
const MAP_SIZE := Vector2(172, 172)
# Aucun choix juste apres l'ouverture : l'appui qui vient de livrer ou de
# valider le panneau precedent ne doit pas compter
const INPUT_DELAY := 0.25
const KIND_KEYS := {
	GlobalGame.OrderKind.GOLD: "CITY_KIND_GOLD",
	GlobalGame.OrderKind.FRAGILE: "CITY_KIND_FRAGILE",
	GlobalGame.OrderKind.GIANT: "CITY_KIND_GIANT",
}

# A remplir avant l'ajout a l'arbre : {customer, pos (normalisee), color, kind,
# ca, distance (px du monde)} par colis restant
var parcels: Array[Dictionary] = []
var grid: Array[float] = []
var depot := Vector2.ZERO
var player := Vector2(-1, -1)
var heading := 0.0

# Ligne visee
var cursor := 0
var _first := 0
var _age := 0.0
var _closed := false
# Sens de la poussee du stick deja comptee (-1 haut, 1 bas, 0 centre)
var _stick := 0
var _rows: Array[Row] = []
var _map: MiniMap
var _column: VBoxContainer


class Row extends Control:
	var picker: DestinationPicker
	var slot := 0
	var _number: Label
	var _kind: Label
	var _ca: Label
	var _distance: Label

	func _init() -> void:
		custom_minimum_size = ROW_SIZE
		_number = _label(10)
		_ca = _label(32)
		_kind = _label(96)
		_distance = _label(172)

	func _label(x: float) -> Label:
		var l := Ui.label("", 8, Ui.COLOR_TEXT)
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.position = Vector2(x, 3)
		add_child(l)
		return l

	func index() -> int:
		return picker._first + slot

	func refresh() -> void:
		var i := index()
		visible = i < picker.parcels.size()
		if !visible:
			return
		var parcel: Dictionary = picker.parcels[i]
		_number.text = "%d." % (i + 1)
		var key: String = DestinationPicker.KIND_KEYS.get(parcel.kind, "")
		_kind.text = tr(key) if key != "" else ""
		_ca.text = "CA %d" % parcel.ca
		_distance.text = tr("CITY_GPS_DISTANCE") % roundi(parcel.distance / GpsHud.PIXELS_PER_METER)
		queue_redraw()

	func _draw() -> void:
		var i := index()
		if i >= picker.parcels.size():
			return
		var active := i == picker.cursor
		draw_rect(Rect2(Vector2.ZERO, ROW_SIZE), Color(0.2, 0.24, 0.42) if active else Color(0.08, 0.1, 0.22))
		if active:
			draw_rect(Rect2(Vector2.ZERO, ROW_SIZE), Ui.COLOR_TEXT, false, 1.0)
		draw_rect(Rect2(1, 1, 3, ROW_SIZE.y - 2), picker.parcels[i].color)

	func _gui_input(event: InputEvent) -> void:
		picker.row_input(self, event)


func _ready() -> void:
	layer = 16
	for i in parcels.size():
		if parcels[i].distance < parcels[cursor].distance:
			cursor = i
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	_column = Ui.overlay_panel(root, "CITY_MAP_TITLE", 420)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	_column.add_child(body)
	_map = MiniMap.new()
	_map.map_size = MAP_SIZE
	_map.grid = grid
	_map.depot = depot
	_map.player = player
	_map.heading = heading
	body.add_child(_map)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", ROW_GAP)
	list.custom_minimum_size = Vector2(ROW_SIZE.x, VISIBLE_ROWS * (ROW_SIZE.y + ROW_GAP))
	body.add_child(list)
	for slot in VISIBLE_ROWS:
		var row := Row.new()
		row.picker = self
		row.slot = slot
		list.add_child(row)
		_rows.append(row)

	var help_key := "CITY_MAP_HELP_TOUCH" if GlobalInput.is_touch_mode() else "CITY_MAP_HELP"
	var help := Ui.label(help_key, 8, Ui.COLOR_DIM)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_column.add_child(help)
	_refresh()


func _process(delta: float) -> void:
	_age += delta


func open() -> void:
	_age = 0.0
	# Stick deja pousse : il devra revenir au centre avant de compter
	for device in Input.get_connected_joypads():
		var axis := Input.get_joy_axis(device, JOY_AXIS_LEFT_Y)
		if absf(axis) >= DriveOrderPicker.STICK_RELEASE:
			_stick = int(signf(axis))
	Ui.show_overlay(_column, true)
	_refresh()


func ready_to_choose() -> bool:
	return !_closed and _age >= INPUT_DELAY


func move(step: int) -> void:
	var target := clampi(cursor + step, 0, maxi(0, parcels.size() - 1))
	if _closed or target == cursor:
		return
	cursor = target
	GlobalAudio.play_sfx("pickup_key", 0.05)
	_refresh()


## Choisit le client vise : ferme puis emet, une seule fois
func choose() -> void:
	if !ready_to_choose() or parcels.is_empty():
		return
	GlobalAudio.play_sfx("action")
	var customer: int = parcels[cursor].customer
	close()
	chosen.emit(customer)


## Ferme le panneau sans choisir
func close() -> void:
	if _closed:
		return
	_closed = true
	Ui.show_overlay(_column, false)
	var tween := create_tween()
	tween.tween_interval(Ui.FADE_TIME * 2.0)
	tween.tween_callback(queue_free)


func _refresh() -> void:
	_first = clampi(_first, maxi(0, cursor - VISIBLE_ROWS + 1), cursor)
	for row in _rows:
		row.refresh()
	_refresh_map()


## Le client vise clignote en plus gros, les autres sont grises
func _refresh_map() -> void:
	var marks: Array[Dictionary] = []
	for i in parcels.size():
		var aimed := i == cursor
		marks.append({"pos": parcels[i].pos, "done": false, "blink": aimed, "big": aimed,
			"color": parcels[i].color if aimed else DriveOrderPicker.MARK_DIMMED})
	_map.marks.assign(marks)
	_map.queue_redraw()


## Appui sur une ligne (le tactile est emule en souris par le moteur)
func row_input(row: Row, event: InputEvent) -> void:
	if _closed or !(event is InputEventMouseButton) or !event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		if ready_to_choose():
			cursor = row.index()
			_refresh()
			choose()
	elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
		move(-1)
	elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		move(1)


func _input(event: InputEvent) -> void:
	if _closed or event is InputEventMouse or event is InputEventScreenTouch \
			or event is InputEventScreenDrag or event.is_action("pause"):
		return
	if event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_Y \
			and absf(event.axis_value) < DriveOrderPicker.STICK_RELEASE:
		_stick = 0
	var up := event.is_action_pressed("move_up") or event.is_action_pressed("ui_up")
	var down := event.is_action_pressed("move_down") or event.is_action_pressed("ui_down")
	if up or down:
		var step := -1 if up else 1
		# Le stick envoie un evenement a chaque variation : un seul pas par poussee
		if !(event is InputEventJoypadMotion):
			move(step)
		elif _stick != step:
			_stick = step
			move(step)
	elif event.is_action_pressed("action") or event.is_action_pressed("ui_accept"):
		choose()
	get_viewport().set_input_as_handled()
