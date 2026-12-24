class_name City
extends Node2D

## Step 3 : livraison en ville, vue du dessus facon GTA 1. Les vehicules
## charges au step 2 (GlobalGame.delivery_fleet) sont gares au depot ; le
## joueur choisit leur ordre de passage (DriveOrderPicker), puis les conduit
## un par un sous un chrono partage (20 s par colis charge). Il faut livrer 90 %
## des colis, sinon la livraison est rejouee. La mini-carte montre les clients du
## vehicule conduit : au joueur de choisir son itineraire. Un client livre en
## passant pres de lui ; un vehicule vide laisse la place au suivant.

# Grille des rues (memes mesures que tools/buildCity.gd)
const GRID := CityLayout.GRID
const CELL := CityLayout.CELL
const MARGIN := CityLayout.MARGIN
const ROAD_W := 72.0
const WORLD_SIZE := CityLayout.WORLD_SIZE
const VIEW := Vector2(480.0, 270.0)
# Zoom de la camera (5 px d'ecran par pixel du monde en 1440x810)
const ZOOM := 5.0 / 3.0
# Cour du depot, au-dessus de la rue du bas : places a gauche, sortie a droite
const DEPOT := CityLayout.DEPOT
const PARK_ORIGIN := Vector2(134.0, 888.0)
const DEPOT_REACH := 26.0
# La porte est a 44 px de l'axe : 64 couvre la voie opposee (62 px)
const DELIVER_REACH := 64.0
# Aucun client a moins de cette distance du depot : il serait livre au depart
# (portee la plus grande, bonus du scooter compris)
const DEPOT_CLEARANCE := 82.0
# Chrono : secondes accordees par colis charge
const TIME_PER_BOX := 20.0
# Part des colis (en %) a livrer pour passer au cycle suivant
const GOAL_PERCENT := 90
# Abandon au depot : duree de maintien d'action et vitesse maximale (quasi a l'arret)
const SKIP_HOLD := 1.0
const SKIP_SPEED := 8.0
# Une voiture s'arrete a cette distance (bord a bord) du joueur devant elle
const TRAFFIC_GAP := 2.0
# Feux : cycle complet, moitie pour chaque sens
const LIGHT_CYCLE := 8.0
# Fin du vert affichee a l'orange (sans amende)
const LIGHT_ORANGE := 1.2
enum LightState { RED, ORANGE, GREEN }
const TRAFFIC_COUNT := 14
const TRAFFIC_SKINS := 5
# Feux grilles toleres par vehicule ; marge de sortie d'un carrefour, pour
# ne compter qu'une faute par passage
const RED_LIGHT_LIVES := 3
const CROSSING_EXIT := 4.0
const NO_CROSSING := Vector2i(-1, -1)
# Camera : avance vers l'avant, en secondes de trajet
const LOOK_AHEAD := 0.35
# Tic sonore sous ce nombre de secondes ; a zero, la banniere reste
# TIME_UP_DELAY s avant le bilan, qui ignore la validation CONFIRM_DELAY s
const ALERT_SECONDS := 10
const TIME_UP_DELAY := 1.5
const CONFIRM_DELAY := 0.8
# Pendant le choix de l'ordre : la pause seule (B20)
const PICKER_BUTTONS := {"pause": ["Pause", Vector2(464, 14), 1.5]}
# Mini-carte en haut a droite, carree comme la ville
const MINIMAP_SIZE := Vector2(80, 80)
# Tactile : direction a gauche, gaz / frein-recul / frein a main a droite (pas
# de joystick : il est lu en relatif au vehicule). Voir TouchControls
const DRIVE_BUTTONS := {
	"move_left": ["Arrow", Vector2(34, 226), 3.0, PI],
	"move_right": ["Arrow", Vector2(92, 226), 3.0],
	"move_up": ["Arrow", Vector2(450, 202), 3.0, -PI / 2, "TOUCH_GAS"],
	"move_down": ["Arrow", Vector2(398, 228), 2.5, PI / 2, "TOUCH_BRAKE"],
	"dash": ["Jump", Vector2(430, 146), 2.0, 0.0, "TOUCH_HANDBRAKE"],
	"action": ["Action", Vector2(452, 250), 2.0],
	"pause": ["Pause", Vector2(366, 14), 1.5],
}

@onready var _camera: Camera2D = %Camera
@onready var _customers_layer: Node2D = %Customers
@onready var _vehicles_layer: Node2D = %Vehicles
@onready var _traffic_layer: Node2D = %Traffic
@onready var _hud_root: Control = %HudRoot
@onready var _time_label: Label = %TimeLabel
@onready var _vehicle_label: Label = %VehicleLabel
@onready var _left_label: Label = %LeftLabel
@onready var _ca_label: Label = %CaLabel
@onready var _goal_label: Label = %GoalLabel
@onready var _hint: Label = %Hint
@onready var _banner_label: Label = %Banner
@onready var _lights_hud: RedLightLives = %RedLights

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
# Score d'avant la tentative, rendu en cas d'echec
var _score_before := 0
var _time := 0.0
var _picker: DriveOrderPicker
var _minimap: MiniMap
var _pause_column: VBoxContainer
var _banner_tween: Tween
var _skip_bar: PixelBar
var _skip_time := 0.0
# Arme par un nouvel appui fait en position d'abandonner ; une action deja
# tenue ne compte pas
var _skip_armed := false
var _action_was_down := true
# Feux grilles par le vehicule conduit, carrefour ou il se trouve
var _red_faults := 0
var _crossing := NO_CROSSING
# Arrete par la police : tout est fige
var _busted := false
var _busted_scene: Busted
var _touch: TouchControls
var _picker_touch: TouchControls
# Attente entre la fin du chrono et le bilan
var _time_up_left := 0.0
var _last_tick := 0


func _ready() -> void:
	# Le chrono s'affiche des l'arrivee, meme pendant le choix de l'ordre
	_score_before = GlobalGame.score
	_build_vehicles()
	_build_customers()
	_stage_time = stage_duration()
	_spawn_traffic()
	_build_minimap()
	_build_skip_bar()
	_setup_pause()
	_banner_label.modulate.a = 0.0
	_camera.zoom = Vector2(ZOOM, ZOOM)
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
	# Parking : rangees de 4 ; serrees quand il n'y a que de petits vehicules
	var row_step := 44.0 if _vehicles.size() <= 8 else 14.0
	for i in _vehicles.size():
		_vehicles[i].park(PARK_ORIGIN + Vector2((i % 4) * 20.0, (i / 4) * row_step))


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
		car.setup(self, start, i % TRAFFIC_SKINS)
		_traffic.append(car)


func _build_minimap() -> void:
	_minimap = MiniMap.new()
	_minimap.map_size = MINIMAP_SIZE
	_minimap.position = Vector2(394, 36)
	_hud_root.add_child(_minimap)


func _build_skip_bar() -> void:
	_skip_bar = PixelBar.new()
	_skip_bar.max_value = SKIP_HOLD
	_skip_bar.value = 0.0
	_skip_bar.segment_size = 0.0
	_skip_bar.low_ratio = 0.0
	_skip_bar.fill_color = Ui.COLOR_GOLD
	_skip_bar.size = Vector2(40, 6)
	_skip_bar.visible = false
	_hud_root.add_child(_skip_bar)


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
	_refresh_hint()
	%PauseListener.toggled.connect(_on_pause_toggled)


func _on_pause_toggled() -> void:
	if !_ended or get_tree().paused:
		_set_paused(!get_tree().paused)


func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	# L'appui qui ferme la pause ne doit pas armer l'abandon
	_reset_skip()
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
	return CityLayout.inter(idx)


## Intersection desservie par un client (adresse normalisee 0-1)
func customer_inter(address: Vector2) -> Vector2i:
	return CityLayout.customer_inter(address)


## Porte sur le trottoir d'un immeuble voisin : la premiere place libre
func _customer_pos(ci: Vector2i) -> Vector2:
	var offsets := [CityLayout.CUSTOMER_OFFSET, Vector2(-68, -44), Vector2(-68, 44), Vector2(68, -44),
			Vector2(44, 68), Vector2(-44, -68), Vector2(44, -68), Vector2(-44, 68)]
	for ring in 4:
		for offset: Vector2 in offsets:
			# Au-dela de 8 clients au meme carrefour : on s'eloigne le long de la rue
			var longer := Vector2(signf(offset.x), 0) if absf(offset.x) > absf(offset.y) else Vector2(0, signf(offset.y))
			var pos := inter(ci) + offset + longer * ring * 12.0
			if pos.distance_to(DEPOT) >= DEPOT_CLEARANCE \
					and !_customers.any(func(c): return (c.pos as Vector2).distance_to(pos) < 8.0):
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
	var ns_green := _light_phase(idx) < LIGHT_CYCLE * 0.5
	return ns_green if north_south else !ns_green


func _light_phase(idx: Vector2i) -> float:
	return fmod(_time + idx.x * 1.7 + idx.y * 2.3, LIGHT_CYCLE)


## Lampe affichee : l'orange est la fin du vert, on peut encore passer
func light_state(idx: Vector2i, north_south: bool) -> LightState:
	if !light_green_for(idx, north_south):
		return LightState.RED
	var half := LIGHT_CYCLE * 0.5
	var left := half - fmod(_light_phase(idx), half)
	if (idx.x + idx.y) % 2 == 0 and left <= LIGHT_ORANGE:
		return LightState.ORANGE
	return LightState.GREEN


## Carrefour (chaussee commune aux deux rues) qui contient pos, ou NO_CROSSING
func intersection_at(pos: Vector2) -> Vector2i:
	var idx := Vector2i(((pos - inter(Vector2i.ZERO)) / CELL).round())
	if idx.x < 0 or idx.y < 0 or idx.x >= GRID or idx.y >= GRID or !_in_crossing(pos, idx, 0.0):
		return NO_CROSSING
	return idx


func _in_crossing(pos: Vector2, idx: Vector2i, margin: float) -> bool:
	var d := (pos - inter(idx)).abs()
	return maxf(d.x, d.y) <= ROAD_W / 2.0 + margin


## Faute a l'entree d'un carrefour au rouge ; le cote d'entree donne le sens
func _check_red_light(vehicle: CityVehicle) -> void:
	if _crossing != NO_CROSSING and _in_crossing(vehicle.position, _crossing, CROSSING_EXIT):
		return
	_crossing = intersection_at(vehicle.position)
	if _crossing == NO_CROSSING:
		return
	var side := vehicle.position - inter(_crossing)
	var north_south := absf(side.y) > absf(side.x)
	if !light_green_for(_crossing, north_south):
		var axis := Vector2(0, signf(side.y)) if north_south else Vector2(signf(side.x), 0)
		_red_light_fault(vehicle, axis)


## came_from : direction (unitaire) par laquelle le vehicule est arrive
func _red_light_fault(vehicle: CityVehicle, came_from: Vector2) -> void:
	_red_faults += 1
	_lights_hud.burnt = _red_faults
	_lights_hud.flash()
	Ui.rising_text(self, tr("CITY_RED_LIGHT"), vehicle.position + Vector2(0, -16), Ui.COLOR_RED)
	GlobalAudio.play_sfx("empty")
	_on_crash(2.5)
	if _red_faults >= RED_LIGHT_LIVES:
		_bust(vehicle, came_from)


## Troisieme feu grille : tout se fige, la police arrive, fin de partie
func _bust(vehicle: CityVehicle, came_from: Vector2) -> void:
	_busted = true
	_ended = true
	_started = false
	vehicle.speed = 0.0
	_reset_skip()
	if _banner_tween:
		_banner_tween.kill()
	_banner_label.modulate.a = 0.0
	_hint.hide()
	_touch.active = false
	GlobalGame.save_score()
	var target := _to_screen(vehicle.position)
	_busted_scene = Busted.new(target, came_from)
	_busted_scene.finished.connect(_show_game_over)
	add_child(_busted_scene)


func _show_game_over() -> void:
	if GlobalGame.test_mode:
		return
	GlobalTransition.change_scene("res://src/UI/Screens/GameOver.tscn")


# --- objectif --------------------------------------------------------------------

## Duree du stage (la duree des OPTIONS ne concerne que le step 1)
func stage_duration() -> float:
	return _customers.size() * TIME_PER_BOX


## Colis a livrer : 90 % des colis charges, arrondi au superieur
func required_boxes() -> int:
	return (_customers.size() * GOAL_PERCENT + 99) / 100


func delivered_boxes() -> int:
	return _customers.filter(func(c): return c.done).size()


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
		"vehicle": c.vehicle,
	}))
	_picker.grid = CityLayout.grid_lines()
	_picker.depot = CityLayout.depot_map_pos()
	_picker.order_confirmed.connect(start_stage)
	add_child(_picker)
	_picker.open()
	_picker_touch = TouchControls.new(Rect2(), Vector2.ZERO, PICKER_BUTTONS)
	_picker_touch.joystick = false
	# Au-dessus du choix de l'ordre
	_picker_touch.layer = 17
	add_child(_picker_touch)


## Depart du chrono ; order = indices des vehicules dans l'ordre de passage
func start_stage(order: Array[int] = []) -> void:
	if _started or _ended or _vehicles.is_empty():
		return
	_order = order.duplicate()
	if _order.is_empty():
		_order.assign(range(_vehicles.size()))
	_started = true
	_stage_time = stage_duration()
	# Ajoutes seulement maintenant : les boutons ne genent pas le glisser-deposer
	if _picker_touch:
		remove_child(_picker_touch)
		_picker_touch.queue_free()
		_picker_touch = null
	_touch = TouchControls.new(Rect2(), Vector2.ZERO, DRIVE_BUTTONS)
	_touch.joystick = false
	add_child(_touch)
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
	_reset_skip()
	# Nouveau vehicule : feux remis a neuf ; deja dans un carrefour = pas de faute
	_red_faults = 0
	_lights_hud.burnt = 0
	_crossing = intersection_at(vehicle.position)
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


## Revenu au depot en cours de tournee
func _at_depot() -> bool:
	return _started and _left_depot and _vehicles[_current].position.distance_to(DEPOT) < DEPOT_REACH


## Abandon possible : au depot et vehicule quasiment a l'arret
func _can_skip() -> bool:
	return _at_depot() and absf(_vehicles[_current].speed) <= SKIP_SPEED


## Maintenir action SKIP_HOLD secondes abandonne les colis restants ; relacher,
## rouler ou quitter le depot annule
func _update_skip(delta: float) -> void:
	var down := Input.is_action_pressed("action")
	if !down or !_can_skip():
		_skip_armed = false
		_skip_time = 0.0
	elif !_action_was_down:
		_skip_armed = true
	_action_was_down = down
	if _skip_armed:
		_skip_time += delta
		if _skip_time >= SKIP_HOLD:
			_next_vehicle()
	_refresh_skip_bar()


func _reset_skip() -> void:
	_skip_armed = false
	_skip_time = 0.0
	_action_was_down = true
	_refresh_skip_bar()


## Jauge au-dessus du vehicule conduit
func _refresh_skip_bar() -> void:
	if _skip_bar == null:
		return
	_skip_bar.visible = _skip_armed
	_skip_bar.value = _skip_time
	if _skip_armed:
		var on_screen := _to_screen(_vehicles[_current].position)
		_skip_bar.position = (on_screen - Vector2(_skip_bar.size.x / 2.0, 24.0 * ZOOM)).round()


## Livraison automatique en passant pres d'un client du vehicule conduit
func _update_deliveries() -> void:
	var vehicle := _vehicles[_current]
	if vehicle.position.distance_to(DEPOT) > DEPOT_REACH * 2.0:
		_left_depot = true
	for c in _customers:
		if c.done or c.vehicle != _current or vehicle.position.distance_to(c.pos) >= DELIVER_REACH + vehicle.reach_bonus():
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
	_stop_round()
	_show_summary()


func _stop_round() -> void:
	_ended = true
	_started = false
	_reset_skip()


## Chrono a zero : tout s'arrete, banniere, puis bilan apres un court delai
func _time_up() -> void:
	_stop_round()
	if _current >= 0:
		_vehicles[_current].speed = 0.0
	if _touch:
		_touch.active = false
	_hint.hide()
	_banner("CITY_TIME_UP")
	GlobalAudio.play_sfx("game_over")
	_time_up_left = TIME_UP_DELAY


func _show_summary() -> void:
	var delivered := delivered_boxes()
	if delivered < required_boxes():
		_fail_stage()
		return
	var lost := _customers.size() - delivered
	var rows: Array = [["SUMMARY_CA_TRUCKED", GlobalGame.ca_trucked], ["SUMMARY_CA_DELIVERED", _stage_delivered]]
	if lost > 0:
		rows.append(["SUMMARY_LOST_BOXES", lost])
	var summary := StageSummary.new("SUMMARY_TITLE_3", rows)
	summary.notes.assign(summary_notes())
	summary.confirm_delay = CONFIRM_DELAY
	summary.confirmed.connect(_next_cycle)
	add_child(summary)
	summary.open()


## Detail du bilan : colis livres, temps restant, puis livres / charges par
## type de vehicule (deux types par ligne : la flotte peut compter 24 scooters)
func summary_notes() -> Array[String]:
	var seconds := maxi(0, int(_stage_time))
	var notes: Array[String] = [
		tr("CITY_DELIVERED") % [delivered_boxes(), _customers.size()],
		tr("CITY_TIME_LEFT") % [seconds / 60, seconds % 60],
	]
	var parts: Array[String] = []
	for kind: String in GlobalGame.VEHICLE_ORDER:
		var count := _vehicles.filter(func(v): return v.kind == kind).size()
		if count == 0:
			continue
		var mine := _customers.filter(func(c): return _vehicles[c.vehicle].kind == kind)
		parts.append("%s X%d : %d/%d" % [tr(GlobalGame.VEHICLES[kind].name), count,
				mine.filter(func(c): return c.done).size(), mine.size()])
	for i in range(0, parts.size(), 2):
		notes.append(" - ".join(parts.slice(i, i + 2)))
	return notes


## Objectif manque : le CA de la tentative est annule, puis on rejoue ou on quitte
func _fail_stage() -> void:
	GlobalGame.ca_delivered -= _stage_delivered
	GlobalGame.score = _score_before
	var summary := StageSummary.new("SUMMARY_TITLE_3_FAILED", [])
	summary.notes.assign(summary_notes() + [tr("CITY_REQUIRED") % required_boxes(), tr("CITY_REVENUE_CANCELLED")])
	summary.confirm_delay = CONFIRM_DELAY
	summary.confirm_key = "SUMMARY_RETRY"
	summary.with_menu = true
	summary.confirmed.connect(_retry_stage)
	summary.menu_requested.connect(_quit_to_menu)
	add_child(summary)
	summary.open()


## Meme flotte et memes colis (delivery_fleet n'est jamais modifiee) : la scene
## est rechargee pour repartir propre
func _retry_stage() -> void:
	if _cycle_done:
		return
	_cycle_done = true
	if GlobalGame.test_mode:
		return
	GlobalTransition.change_scene("res://src/Levels/City.tscn")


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


## Aide du bas d'ecran : commandes et but, ou abandon au depot, avec les noms
## du dernier peripherique utilise
func _refresh_hint() -> void:
	if _started and _at_depot():
		_hint.text = tr("CITY_SKIP") % GlobalInput.action_label("action", GlobalInput.last_device)
		return
	var drive := GlobalInput.city_drive_hint_text()
	var goal := tr("CITY_HINT")
	_hint.text = goal if drive.is_empty() else drive + "\n" + goal


# --- boucle de jeu ----------------------------------------------------------------

func _process(delta: float) -> void:
	if _started:
		_stage_time -= delta
		_update_timer_hud()
		_tick_alert()
		if _stage_time <= 0.0:
			_time_up()
	elif _time_up_left > 0.0:
		_time_up_left -= delta
		if _time_up_left <= 0.0:
			_show_summary()
	_refresh_minimap()


func _physics_process(delta: float) -> void:
	# Arrestation : circulation, feux et vehicule restent figes
	if _busted:
		return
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
	_collide_vehicles(vehicle)
	_check_red_light(vehicle)
	if _busted:
		return
	_update_deliveries()
	if _started:
		_update_camera(delta)
		_fade_minimap()
		_update_skip(delta)
		_refresh_hint()


## Tous les autres vehicules sont solides a la taille de leur carrosserie :
## la circulation et les vehicules encore gares au depot
func _collide_vehicles(vehicle: CityVehicle) -> void:
	for car in _traffic:
		var forward := Vector2.from_angle(car.rotation - PI / 2)
		var car_motion := forward * TrafficCar.SPEED if car.wait <= 0.0 and !blocks_car(car) else Vector2.ZERO
		if _collide_with(vehicle, car.position, car.rotation, car.half_length, car.radius, car_motion):
			car.wait = 1.0
			if vehicle.take_crash():
				_on_crash(3.0)
	for other in _vehicles:
		if other == vehicle or other.state != CityVehicle.State.PARKED:
			continue
		if _collide_with(vehicle, other.position, other.heading + PI / 2, other.half_length, other.radius, Vector2.ZERO) \
				and vehicle.take_crash():
			_on_crash(2.0)


## Ecarte le vehicule conduit de l'obstacle (capsule) ; vrai s'il rebondit
func _collide_with(vehicle: CityVehicle, at: Vector2, angle: float, half: float, radius: float, motion: Vector2) -> bool:
	var contact := _contact(vehicle, at, angle, half, radius)
	if contact == Vector3.ZERO:
		return false
	var normal := Vector2(contact.x, contact.y)
	var closing := (motion - vehicle.motion()).dot(normal)
	vehicle.move_and_collide(normal * contact.z)
	return vehicle.rebound(normal, closing)


## Recouvrement entre le vehicule conduit et une capsule : (normale vers le
## vehicule, profondeur), ou zero
func _contact(vehicle: CityVehicle, at: Vector2, angle: float, half: float, radius: float, gap := 0.0) -> Vector3:
	var reach := vehicle.radius + radius + gap
	if vehicle.position.distance_to(at) >= reach + vehicle.half_length + half:
		return Vector3.ZERO
	var mine := Vector2.from_angle(vehicle.heading) * vehicle.half_length
	var theirs := Vector2.from_angle(angle - PI / 2) * half
	var points := Geometry2D.get_closest_points_between_segments(
			vehicle.position - mine, vehicle.position + mine, at - theirs, at + theirs)
	var apart := points[0] - points[1]
	var distance := apart.length()
	if distance >= reach:
		return Vector3.ZERO
	var normal := apart / distance if distance > 0.01 else (vehicle.position - at).normalized()
	return Vector3(normal.x, normal.y, reach - distance)


## Le vehicule conduit est devant cette voiture, tout pres
func blocks_car(car: TrafficCar) -> bool:
	if !_started or _current < 0:
		return false
	var vehicle := _vehicles[_current]
	if (vehicle.position - car.position).dot(Vector2.from_angle(car.rotation - PI / 2)) <= 0.0:
		return false
	return _contact(vehicle, car.position, car.rotation, car.half_length, car.radius, TRAFFIC_GAP) != Vector3.ZERO


func _on_crash(strength: float) -> void:
	GlobalAudio.play_sfx("player_hurt", 0.0, -7.0)
	var tween := create_tween()
	for i in 6:
		tween.tween_property(_camera, "offset", Vector2(randf_range(-strength, strength), randf_range(-strength, strength) * 0.7), 0.04)
	tween.tween_property(_camera, "offset", Vector2.ZERO, 0.04)


func _clamp_view(focus: Vector2) -> Vector2:
	var half := VIEW / (2.0 * ZOOM)
	return focus.clamp(half, Vector2(WORLD_SIZE, WORLD_SIZE) - half)


## Position du monde en coordonnees d'ecran (HUD)
func _to_screen(pos: Vector2) -> Vector2:
	return (pos - _camera.position) * ZOOM + VIEW / 2.0


## Cadrage immediat (depart, vehicule suivant), sans travelling
func _snap_camera(focus: Vector2) -> void:
	_camera.position = _clamp_view(focus)
	_camera.reset_physics_interpolation()


## La mini-carte s'efface quand le vehicule conduit passe dessous
func _fade_minimap() -> void:
	var on_screen := _to_screen(_vehicles[_current].position)
	var hidden := Rect2(_minimap.position, _minimap.map_size).grow(14.0 * ZOOM).has_point(on_screen)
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
	_goal_label.text = tr("CITY_GOAL") % [delivered_boxes(), required_boxes()]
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


## Un tic par seconde sous ALERT_SECONDS
func _tick_alert() -> void:
	var seconds := int(ceil(_stage_time))
	if seconds > 0 and seconds <= ALERT_SECONDS and seconds != _last_tick:
		_last_tick = seconds
		GlobalAudio.play_sfx("tick")


func _banner(key: String) -> void:
	_banner_label.text = key
	if _banner_tween:
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner_label, "modulate:a", 1.0, Ui.FADE_TIME)
	_banner_tween.tween_interval(1.2)
	_banner_tween.tween_property(_banner_label, "modulate:a", 0.0, Ui.FADE_TIME)
