class_name City
extends Node2D

## Step 3 : livraison en ville, vue du dessus facon GTA 1. Les vehicules
## charges au step 2 (GlobalGame.delivery_fleet) sont gares au depot ; le
## joueur choisit leur ordre de passage (DriveOrderPicker), puis les conduit
## un par un sous un chrono partage. La mini-carte montre les clients du
## vehicule conduit : au joueur de choisir son itineraire. Un client livre en
## passant pres de lui ; un vehicule vide laisse la place au suivant.

# Grille des rues (memes mesures que tools/buildCity.gd)
const GRID := 6
const CELL := 144.0
const MARGIN := 64.0
const ROAD_W := 32.0
const WORLD_SIZE := MARGIN * 2.0 + CELL * (GRID - 1)
const VIEW := Vector2(480.0, 270.0)
# Parking du depot, au-dessus de la rue du bas
const DEPOT := Vector2(136.0, 740.0)
const PARK_ORIGIN := Vector2(104.0, 684.0)
const DEPOT_REACH := 26.0
const DELIVER_REACH := 30.0
# Feux : cycle complet, moitie pour chaque sens
const LIGHT_CYCLE := 8.0
const TRAFFIC_COUNT := 14
const TRAFFIC_COLORS := [Color(0.8, 0.82, 0.95), Color(0.65, 0.5, 0.85), Color(0.55, 0.8, 0.85)]
# Camera : avance vers l'avant, en secondes de trajet
const LOOK_AHEAD := 0.35

@onready var _camera: Camera2D = %Camera
@onready var _customers_layer: Node2D = %Customers
@onready var _vehicles_layer: Node2D = %Vehicles
@onready var _traffic_layer: Node2D = %Traffic
@onready var _hud_root: Control = %HudRoot
@onready var _time_label: Label = %TimeLabel
@onready var _vehicle_label: Label = %VehicleLabel
@onready var _left_label: Label = %LeftLabel
@onready var _ca_label: Label = %CaLabel
@onready var _hint: Label = %Hint
@onready var _banner_label: Label = %Banner

var _vehicles: Array[CityVehicle] = []
# Clients : {ca, address, vehicle, ci, pos, done, box, marker}
var _customers: Array[Dictionary] = []
var _traffic: Array[TrafficCar] = []
# Ordre de passage (indices de _vehicles) et rang du vehicule conduit
var _order: Array[int] = []
var _order_index := 0
var _current := -1
var _left_depot := false
var _stage_time := 0.0
var _stage_delivered := 0
var _started := false
var _ended := false
var _cycle_done := false
var _time := 0.0
var _picker: DriveOrderPicker
var _minimap: MiniMap
var _pause_column: VBoxContainer
var _banner_tween: Tween


func _ready() -> void:
	# Le chrono s'affiche des l'arrivee, meme pendant le choix de l'ordre
	_stage_time = GlobalGame.get_step_time()
	_build_vehicles()
	_build_customers()
	_spawn_traffic()
	_build_minimap()
	_setup_pause()
	_banner_label.modulate.a = 0.0
	_snap_camera(DEPOT)
	_update_timer_hud()
	_refresh_hud()
	GlobalAudio.play_music("level")
	if _vehicles.is_empty():
		_end_stage()
	else:
		_open_picker()


# --- construction ---------------------------------------------------------------

func _build_vehicles() -> void:
	var entries := GlobalGame.delivery_fleet.filter(func(e): return !(e.boxes as Array).is_empty())
	for entry in entries:
		var vehicle := CityVehicle.create(entry.kind)
		vehicle.boxes = (entry.boxes as Array).duplicate(true)
		vehicle.total = vehicle.boxes.size()
		_vehicles_layer.add_child(vehicle)
		vehicle.crashed.connect(_on_crash.bind(2.0))
		_vehicles.append(vehicle)
	# Parking : rangees de 5 ; serrees quand il n'y a que de petits vehicules
	var row_step := 30.0 if _vehicles.size() <= 10 else 14.0
	for i in _vehicles.size():
		_vehicles[i].park(PARK_ORIGIN + Vector2((i % 5) * 16.0, (i / 5) * row_step))


func _build_customers() -> void:
	for vi in _vehicles.size():
		for box in _vehicles[vi].boxes:
			var ci := customer_inter(box.address)
			var marker := CustomerMarker.new()
			marker.position = _customer_pos(ci)
			marker.visible = false
			_customers_layer.add_child(marker)
			_customers.append({
				"ca": box.ca,
				"address": box.address,
				"vehicle": vi,
				"ci": ci,
				"pos": marker.position,
				"done": false,
				"box": box,
				"marker": marker,
			})


func _spawn_traffic() -> void:
	for i in TRAFFIC_COUNT:
		var start := Vector2i(randi() % GRID, randi() % GRID)
		# Pas de voiture devant le depot au depart
		if start.x <= 1 and start.y >= GRID - 2:
			start.x += 2
		var car := TrafficCar.new()
		_traffic_layer.add_child(car)
		car.setup(self, start, TRAFFIC_COLORS[i % TRAFFIC_COLORS.size()])
		_traffic.append(car)


func _build_minimap() -> void:
	_minimap = MiniMap.new()
	_minimap.grid = _grid_lines()
	_minimap.depot = DEPOT / WORLD_SIZE
	_minimap.position = Vector2(382, 36)
	_hud_root.add_child(_minimap)


func _grid_lines() -> Array[float]:
	var lines: Array[float] = []
	for i in GRID:
		lines.append((MARGIN + i * CELL) / WORLD_SIZE)
	return lines


func _setup_pause() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	_pause_column = Ui.overlay_panel(root, "PAUSE_TITLE", 180)
	var resume := Ui.big_button("PAUSE_RESUME")
	resume.pressed.connect(_set_paused.bind(false))
	_pause_column.add_child(resume)
	var menu := Ui.big_button("BUTTON_MENU")
	menu.pressed.connect(_quit_to_menu)
	_pause_column.add_child(menu)
	Ui.register_overlay(_pause_column)
	%PauseListener.toggled.connect(_on_pause_toggled)


func _on_pause_toggled() -> void:
	if !_ended or get_tree().paused:
		_set_paused(!get_tree().paused)


func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	Ui.show_overlay(_pause_column, paused)
	GlobalAudio.duck_music(paused)
	GlobalAudio.play_sfx("pause")


func _quit_to_menu() -> void:
	get_tree().paused = false
	GlobalAudio.duck_music(false)
	GlobalGame.save_score()
	if GlobalGame.test_mode:
		return
	GlobalTransition.change_scene("res://src/UI/Screens/Menu.tscn")


# --- geometrie de la ville ------------------------------------------------------

func inter(idx: Vector2i) -> Vector2:
	return Vector2(MARGIN + idx.x * CELL, MARGIN + idx.y * CELL)


## Intersection desservie par un client (adresse normalisee 0-1)
func customer_inter(address: Vector2) -> Vector2i:
	return Vector2i(clampi(roundi(address.x * (GRID - 1)), 0, GRID - 1), clampi(roundi(address.y * (GRID - 1)), 0, GRID - 1))


## Porte sur le trottoir d'un immeuble voisin : la premiere place libre
func _customer_pos(ci: Vector2i) -> Vector2:
	var offsets := [Vector2(48, 24), Vector2(-48, -24), Vector2(-48, 24), Vector2(48, -24),
			Vector2(24, 48), Vector2(-24, -48), Vector2(24, -48), Vector2(-24, 48)]
	for ring in 4:
		for offset: Vector2 in offsets:
			# Au-dela de 8 clients au meme carrefour : on s'eloigne le long de la rue
			var longer := Vector2(signf(offset.x), 0) if absf(offset.x) > absf(offset.y) else Vector2(0, signf(offset.y))
			var pos := inter(ci) + offset + longer * ring * 12.0
			if !_customers.any(func(c): return (c.pos as Vector2).distance_to(pos) < 8.0):
				return pos
	return inter(ci) + offsets[0]


func random_neighbor(idx: Vector2i, not_back: Vector2i) -> Vector2i:
	var options: Array[Vector2i] = []
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var next := idx + d
		if next != not_back and next.x >= 0 and next.y >= 0 and next.x < GRID and next.y < GRID:
			options.append(next)
	return options.pick_random() if !options.is_empty() else not_back


## Feux tricolores : une intersection sur deux est equipee ; les autres
## passent toujours au vert
func light_green_for(idx: Vector2i, north_south: bool) -> bool:
	if (idx.x + idx.y) % 2 != 0:
		return true
	var ns_green := fmod(_time + idx.x * 1.7 + idx.y * 2.3, LIGHT_CYCLE) < LIGHT_CYCLE * 0.5
	return ns_green if north_south else !ns_green


# --- tournee ---------------------------------------------------------------------

func _open_picker() -> void:
	_picker = DriveOrderPicker.new()
	for vi in _vehicles.size():
		var ca := 0
		for box in _vehicles[vi].boxes:
			ca += int(box.ca)
		_picker.vehicles.append({"kind": _vehicles[vi].kind, "count": _vehicles[vi].total, "ca": ca})
	_picker.marks.assign(_customers.map(func(c): return {
		"pos": c.pos / WORLD_SIZE,
		"color": GlobalGame.VEHICLES[_vehicles[c.vehicle].kind].color,
		"done": false,
	}))
	_picker.grid = _grid_lines()
	_picker.depot = DEPOT / WORLD_SIZE
	_picker.order_confirmed.connect(start_stage)
	add_child(_picker)
	_picker.open()


## Depart du chrono ; order = indices des vehicules dans l'ordre de passage
func start_stage(order: Array[int] = []) -> void:
	if _started or _ended or _vehicles.is_empty():
		return
	_order = order.duplicate()
	if _order.is_empty():
		_order.assign(range(_vehicles.size()))
	_started = true
	_stage_time = GlobalGame.get_step_time()
	# Ajoute seulement maintenant : le joystick ne gene pas le glisser-deposer
	add_child(TouchControls.new(Rect2(0, 60, 300, 210), Vector2(60, 200), {
		"action": ["Action", Vector2(452, 222), 2.5],
		"pause": ["Pause", Vector2(366, 14), 1.5],
	}))
	_activate(0)


func _activate(rank: int) -> void:
	_order_index = rank
	_current = _order[rank]
	var vehicle := _vehicles[_current]
	vehicle.state = CityVehicle.State.DRIVEN
	vehicle.park(DEPOT)
	vehicle.set_highlight(true)
	_snap_camera(DEPOT)
	_left_depot = false
	for c in _customers:
		c.marker.visible = c.vehicle == _current
	_banner("STAGE_DELIVER" if rank == 0 else "CITY_NEXT_VEHICLE")
	_refresh_hud()


## Vehicule vide ou abandonne : au suivant, ou fin du stage
func _next_vehicle() -> void:
	var vehicle := _vehicles[_current]
	vehicle.leave()
	for c in _customers:
		if c.vehicle == _current and !c.done:
			c.marker.visible = false
	if _order_index + 1 >= _order.size():
		_end_stage()
	else:
		_activate(_order_index + 1)


## Revenu au depot en cours de tournee : action = abandonner les colis restants
func _can_skip() -> bool:
	return _started and _left_depot and _vehicles[_current].position.distance_to(DEPOT) < DEPOT_REACH


## Livraison automatique en passant pres d'un client du vehicule conduit
func _update_deliveries() -> void:
	var vehicle := _vehicles[_current]
	if vehicle.position.distance_to(DEPOT) > DEPOT_REACH * 2.0:
		_left_depot = true
	for c in _customers:
		if c.done or c.vehicle != _current or vehicle.position.distance_to(c.pos) >= DELIVER_REACH:
			continue
		c.done = true
		c.marker.done = true
		vehicle.boxes.erase(c.box)
		GlobalGame.ca_delivered += c.ca
		GlobalGame.score = GlobalGame.ca_delivered
		_stage_delivered += c.ca
		Ui.confetti(self, c.pos, 14)
		Ui.rising_text(self, "+%d" % c.ca, c.pos + Vector2(0, -16), Ui.COLOR_GOLD)
		GlobalAudio.play_sfx("pickup_life")
		_refresh_hud()
	if vehicle.boxes.is_empty():
		_next_vehicle()


func _end_stage() -> void:
	if _ended:
		return
	_ended = true
	_started = false
	var lost := _customers.filter(func(c): return !c.done).size()
	var rows: Array = [["SUMMARY_CA_TRUCKED", GlobalGame.ca_trucked], ["SUMMARY_CA_DELIVERED", _stage_delivered]]
	if lost > 0:
		rows.append(["SUMMARY_LOST_BOXES", lost])
	var summary := StageSummary.new("SUMMARY_TITLE_3", rows)
	summary.confirmed.connect(_next_cycle)
	add_child(summary)
	summary.open()


func _next_cycle() -> void:
	if _cycle_done:
		return
	_cycle_done = true
	GlobalGame.level += 1
	GlobalGame.score = GlobalGame.ca_delivered
	GlobalGame.returning_from_city = true
	if GlobalGame.test_mode:
		return
	GlobalTransition.change_scene("res://src/Levels/Warehouse.tscn")


# --- boucle de jeu ----------------------------------------------------------------

func _process(delta: float) -> void:
	if _started:
		_stage_time -= delta
		_update_timer_hud()
		if _stage_time <= 0.0:
			_end_stage()
	_refresh_minimap()


func _physics_process(delta: float) -> void:
	_time += delta
	for car in _traffic:
		car.advance(delta)
	if !_started:
		return
	var vehicle := _vehicles[_current]
	vehicle.drive(delta, Input.get_axis("move_down", "move_up"),
			Input.get_axis("move_left", "move_right"), Input.is_action_pressed("dash"))
	var half := vehicle.position.clamp(Vector2(8, 8), Vector2(WORLD_SIZE - 8, WORLD_SIZE - 8))
	vehicle.position = half
	_collide_traffic(vehicle)
	_update_deliveries()
	if _started:
		_update_camera(delta)
		_fade_minimap()
		_hint.text = "CITY_SKIP" if _can_skip() else "CITY_HINT"


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or !_can_skip():
		return
	if event.is_action_pressed("action"):
		get_viewport().set_input_as_handled()
		_next_vehicle()


func _collide_traffic(vehicle: CityVehicle) -> void:
	for car in _traffic:
		var distance := vehicle.position.distance_to(car.position)
		if distance >= 13.0 or distance < 0.01:
			continue
		var push := (vehicle.position - car.position) / distance
		vehicle.move_and_collide(push * (13.0 - distance))
		if car.wait <= 0.0:
			vehicle.speed *= 0.3
			car.wait = 1.0
			_on_crash(3.0)


func _on_crash(strength: float) -> void:
	GlobalAudio.play_sfx("player_hurt", 0.0, -7.0)
	var tween := create_tween()
	for i in 6:
		tween.tween_property(_camera, "offset", Vector2(randf_range(-strength, strength), randf_range(-strength, strength) * 0.7), 0.04)
	tween.tween_property(_camera, "offset", Vector2.ZERO, 0.04)


func _clamp_view(focus: Vector2) -> Vector2:
	return focus.clamp(VIEW / 2.0, Vector2(WORLD_SIZE, WORLD_SIZE) - VIEW / 2.0)


## Cadrage immediat (depart, vehicule suivant), sans travelling
func _snap_camera(focus: Vector2) -> void:
	_camera.position = _clamp_view(focus)
	_camera.reset_physics_interpolation()


## La mini-carte s'efface quand le vehicule conduit passe dessous
func _fade_minimap() -> void:
	var on_screen := _vehicles[_current].position - _camera.position + VIEW / 2.0
	var hidden := Rect2(_minimap.position, _minimap.map_size).grow(14.0).has_point(on_screen)
	_minimap.modulate.a = 0.3 if hidden else 1.0


func _update_camera(delta: float) -> void:
	var vehicle := _vehicles[_current]
	var focus := vehicle.position + Vector2.from_angle(vehicle.heading) * vehicle.speed * LOOK_AHEAD
	_camera.position = _camera.position.lerp(_clamp_view(focus), clampf(delta * 5.0, 0.0, 1.0))


# --- HUD --------------------------------------------------------------------------

func _refresh_minimap() -> void:
	var marks := _customers.filter(func(c): return c.vehicle == _current)
	_minimap.marks.assign(marks.map(func(c): return {"pos": c.pos / WORLD_SIZE, "color": Ui.COLOR_GOLD, "done": c.done, "blink": true}))
	if _current >= 0:
		_minimap.player = _vehicles[_current].position / WORLD_SIZE
		_minimap.heading = _vehicles[_current].heading
	_minimap.queue_redraw()


func _refresh_hud() -> void:
	_ca_label.text = "CA %d" % _stage_delivered
	if _current < 0:
		_vehicle_label.text = ""
		_left_label.text = ""
		return
	var vehicle := _vehicles[_current]
	_vehicle_label.text = "%s %d/%d" % [tr(GlobalGame.VEHICLES[vehicle.kind].name), _order_index + 1, _order.size()]
	_left_label.text = tr("CITY_REMAINING") % vehicle.boxes.size()


func _update_timer_hud() -> void:
	var total := maxi(0, int(ceil(_stage_time)))
	_time_label.text = "%d:%02d" % [total / 60, total % 60]
	var danger := total <= 10
	_time_label.add_theme_color_override("font_color", Ui.COLOR_RED if danger else Ui.COLOR_GOLD)
	# Clignote sous 10 s, comme les cartons
	_time_label.modulate.a = 0.35 if danger and fmod(_stage_time, 0.5) < 0.2 else 1.0


func _banner(key: String) -> void:
	_banner_label.text = key
	if _banner_tween:
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner_label, "modulate:a", 1.0, Ui.FADE_TIME)
	_banner_tween.tween_interval(1.2)
	_banner_tween.tween_property(_banner_label, "modulate:a", 0.0, Ui.FADE_TIME)
