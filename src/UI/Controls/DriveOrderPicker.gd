class_name DriveOrderPicker
extends CanvasLayer

## Ordre de passage des vehicules, avant le chrono du step 3. A gauche la
## liste (action : prendre / poser, haut-bas : deplacer ; glisser-deposer a
## la souris ou au doigt), a droite la carte de tous les clients aux couleurs
## des vehicules, puis DEMARRER.

signal order_confirmed(order: Array[int])

const VISIBLE_ROWS := 5
const ROW_SIZE := Vector2(230, 25)
# Mini-barres d'une rangee : bord gauche et longueur
const BAR_X := 180.0
const BAR_WIDTH := 44.0
# Le stick doit revenir sous ce seuil avant un nouveau pas
const STICK_RELEASE := 0.3
# Clients des autres vehicules, quand une ligne est visee
const MARK_DIMMED := Color(0.55, 0.58, 0.7)

# A remplir avant l'ajout a l'arbre : {kind, count, ca} par vehicule, et un
# repere {pos, color, done, vehicle} par client
var vehicles: Array[Dictionary] = []
var marks: Array[Dictionary] = []
var grid: Array[float] = []
var depot := Vector2.ZERO

var order: Array[int] = []
# Ligne visee ; order.size() = le bouton DEMARRER
var cursor := 0
var held := false
var _first := 0
var _dragging := false
var _rows: Array[Row] = []
var _map: MiniMap
var _column: VBoxContainer
var _start_button: Button
var _closed := false
# Sens de la poussee du stick deja comptee (-1 haut, 1 bas, 0 centre)
var _stick := 0


## Vitesse de pointe du vehicule le plus rapide : barre pleine
static func max_speed() -> float:
	var best := 0.0
	for info: Dictionary in GlobalGame.VEHICLES.values():
		best = maxf(best, info.top_speed)
	return best


class Row extends Control:
	var picker: DriveOrderPicker
	var slot := 0
	var _title: Label
	var _detail: Label

	func _init() -> void:
		custom_minimum_size = ROW_SIZE
		# La police descend sous son point de pose : -1 et 10 gardent les deux
		# lignes a l'interieur de la bordure
		_title = _label(Vector2(56, -1))
		_detail = _label(Vector2(56, 10))

	func _label(at: Vector2) -> Label:
		var l := Ui.label("", 8, Ui.COLOR_TEXT)
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.position = at
		add_child(l)
		return l

	func index() -> int:
		return picker._first + slot

	func refresh() -> void:
		var i := index()
		visible = i < picker.order.size()
		if !visible:
			return
		var v: Dictionary = picker.vehicles[picker.order[i]]
		_title.text = "%d. %s" % [i + 1, tr(GlobalGame.VEHICLES[v.kind].name)]
		var parcels: String = tr("CITY_PARCEL_ONE") if v.count == 1 else tr("CITY_PARCELS") % v.count
		_detail.text = "%s  CA %d" % [parcels, v.ca]
		_detail.add_theme_color_override("font_color", Ui.COLOR_DIM)
		queue_redraw()

	func _draw() -> void:
		var i := index()
		if i >= picker.order.size():
			return
		var info: Dictionary = GlobalGame.VEHICLES[picker.vehicles[picker.order[i]].kind]
		var active := i == picker.cursor
		draw_rect(Rect2(Vector2.ZERO, ROW_SIZE), Color(0.2, 0.24, 0.42) if active else Color(0.08, 0.1, 0.22))
		if active:
			draw_rect(Rect2(Vector2.ZERO, ROW_SIZE), Ui.COLOR_GOLD if picker.held else Ui.COLOR_TEXT, false, 1.0)
		draw_rect(Rect2(1, 1, 3, ROW_SIZE.y - 2), info.color)
		var texture := CityVehicle.texture_of(picker.vehicles[picker.order[i]].kind)
		var region := CityVehicle.region_of(picker.vehicles[picker.order[i]].kind)
		draw_set_transform(Vector2(30, 12), PI / 2, Vector2.ONE * CityVehicle.SPRITE_SCALE)
		draw_texture_rect_region(texture, Rect2(-region.size / 2, region.size), region)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# Mini-barres : acceleration (haut), vitesse de pointe (bas)
		_bar(Vector2(BAR_X, 6), info.accel / 200.0, Ui.COLOR_GREEN)
		_bar(Vector2(BAR_X, 14), info.top_speed / DriveOrderPicker.max_speed(), Ui.COLOR_GOLD)

	func _bar(at: Vector2, ratio: float, color: Color) -> void:
		draw_rect(Rect2(at, Vector2(BAR_WIDTH, 3)), Color(0.03, 0.05, 0.14))
		draw_rect(Rect2(at, Vector2(roundf(BAR_WIDTH * clampf(ratio, 0.0, 1.0)), 3)), color)

	func _gui_input(event: InputEvent) -> void:
		picker.row_input(self, event)


func _ready() -> void:
	layer = 16
	for i in vehicles.size():
		order.append(i)
	cursor = order.size()
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	_column = Ui.overlay_panel(root, "CITY_ORDER_TITLE", 420)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	_column.add_child(body)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 0)
	body.add_child(side)
	side.add_child(_legend())
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	list.custom_minimum_size = Vector2(ROW_SIZE.x, VISIBLE_ROWS * (ROW_SIZE.y + 2))
	side.add_child(list)
	for slot in VISIBLE_ROWS:
		var row := Row.new()
		row.picker = self
		row.slot = slot
		list.add_child(row)
		_rows.append(row)
	_map = MiniMap.new()
	_map.map_size = Vector2(118, 118)
	_map.grid = grid
	_map.depot = depot
	body.add_child(_map)

	# En tactile, pas de touches a annoncer : seulement le glisser-deposer
	var help_key := "CITY_ORDER_HELP_TOUCH" if GlobalInput.is_touch_mode() else "CITY_ORDER_HELP"
	var help := Ui.label(help_key, 8, Ui.COLOR_DIM)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_column.add_child(help)
	_start_button = Ui.big_button("CITY_START")
	_start_button.pressed.connect(confirm)
	_column.add_child(_start_button)
	_refresh()


## Legende des mini-barres, aux memes couleurs, calee sur leur bord droit
func _legend() -> HBoxContainer:
	var legend := HBoxContainer.new()
	legend.add_theme_constant_override("separation", 8)
	legend.alignment = BoxContainer.ALIGNMENT_END
	legend.add_child(Ui.label("STAT_ACCEL", 8, Ui.COLOR_GREEN))
	legend.add_child(Ui.label("STAT_SPEED", 8, Ui.COLOR_GOLD))
	var margin := Control.new()
	# La separation s'ajoute a cette marge
	margin.custom_minimum_size = Vector2(ROW_SIZE.x - BAR_X - BAR_WIDTH - 8, 0)
	legend.add_child(margin)
	return legend


func open() -> void:
	Ui.show_overlay(_column, true)
	_refresh()


## Haut / bas : deplace le curseur, ou le vehicule pris
func move(step: int) -> void:
	var last := order.size() - 1 if held else order.size()
	var target := clampi(cursor + step, 0, last)
	if target == cursor:
		return
	if held:
		_swap(cursor, target)
	cursor = target
	GlobalAudio.play_sfx("pickup_key", 0.05)
	_refresh()


## Action : prend / pose le vehicule vise, ou demarre
func activate() -> void:
	if cursor >= order.size():
		confirm()
		return
	held = !held
	GlobalAudio.play_sfx("action", 0.0, -4.0)
	_refresh()


func _swap(a: int, b: int) -> void:
	var tmp := order[a]
	order[a] = order[b]
	order[b] = tmp


func _refresh() -> void:
	if cursor < order.size():
		_first = clampi(_first, maxi(0, cursor - VISIBLE_ROWS + 1), cursor)
	for row in _rows:
		row.refresh()
	_refresh_map()
	if !_start_button.is_inside_tree():
		return
	if cursor >= order.size():
		_start_button.grab_focus()
	else:
		_start_button.release_focus()


## Ligne visee : ses clients clignotent, les autres sont grises
func _refresh_map() -> void:
	var aimed := order[cursor] if cursor < order.size() else -1
	_map.marks.assign(marks.map(func(m):
		var mark: Dictionary = m.duplicate()
		if aimed >= 0:
			mark.blink = mark.vehicle == aimed
			if !mark.blink:
				mark.color = MARK_DIMMED
		return mark))
	_map.queue_redraw()


## Glisser-deposer (le tactile est emule en souris par le moteur)
func row_input(row: Row, event: InputEvent) -> void:
	if _closed:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		held = event.pressed
		if event.pressed:
			cursor = row.index()
		_refresh()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		move(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
	elif event is InputEventMouseMotion and _dragging:
		var y: float = row.position.y + event.position.y
		var target := _first + floori(y / (ROW_SIZE.y + 2))
		while target != cursor and target >= 0 and target < order.size():
			move(signi(target - cursor))


func _input(event: InputEvent) -> void:
	if _closed or event is InputEventMouse or event is InputEventScreenTouch:
		return
	if event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_Y \
			and absf(event.axis_value) < STICK_RELEASE:
		_stick = 0
	var up := event.is_action_pressed("move_up") or event.is_action_pressed("ui_up")
	var down := event.is_action_pressed("move_down") or event.is_action_pressed("ui_down")
	if up or down:
		var step := -1 if up else 1
		# Le stick envoie un evenement a chaque variation : un seul pas par
		# poussee (l'evenement reste consomme pour ne pas deplacer le focus)
		if event is InputEventJoypadMotion:
			if _stick != step:
				_stick = step
				move(step)
		else:
			move(step)
	elif event.is_action_pressed("action") or event.is_action_pressed("ui_accept"):
		activate()
	else:
		return
	get_viewport().set_input_as_handled()


func confirm() -> void:
	if _closed:
		return
	GlobalAudio.play_sfx("action")
	var chosen := order.duplicate()
	close()
	order_confirmed.emit(chosen)


## Ferme le panneau sans valider d'ordre (depart lance sans lui)
func close() -> void:
	if _closed:
		return
	_closed = true
	Ui.show_overlay(_column, false)
	var tween := create_tween()
	tween.tween_interval(Ui.FADE_TIME * 2.0)
	tween.tween_callback(queue_free)
