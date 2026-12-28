class_name City
extends Node2D

## Step 3 : livraison en ville, vue du dessus facon GTA 1. Les vehicules
## charges au step 2 (GlobalGame.delivery_fleet) sont gares au depot ; le
## joueur choisit leur ordre de passage (DriveOrderPicker), puis les conduit
## un par un sous un chrono partage (25 s + 30 s par colis charge). Il faut livrer 90 %
## des colis, sinon la livraison est rejouee. La mini-carte montre les clients du
## vehicule conduit : au joueur de choisir son itineraire. Un client livre en
## passant pres de lui ; un vehicule vide laisse la place au suivant.

## Pour les effets de la vue 3D
signal vehicle_activated
signal crashed
## Le vehicule conduit a perdu de la vie
## Le vehicule conduit est hors service
signal wrecked
signal damaged

# Grille des rues (memes mesures que tools/citySprites.py)
const GRID := CityLayout.GRID
const CELL := CityLayout.CELL
const MARGIN := CityLayout.MARGIN
const ROAD_W := 72.0
const WORLD_SIZE := CityLayout.WORLD_SIZE
const VIEW := Vector2(480.0, 270.0)
# Zoom de la camera (5 px d'ecran par pixel du monde en 1440x810)
const ZOOM := 5.0 / 3.0
# La camera prend de la hauteur avec la vitesse : zoom a pleine vitesse, et
# vitesse absolue qui le donne
const ZOOM_FAR := 1.25
const ZOOM_SPEED := 160.0
# Lissage par seconde : la camera monte vite et redescend doucement
const ZOOM_OUT_RATE := 1.2
const ZOOM_IN_RATE := 0.6
# Coup de zoom au choc, et duree pour qu'il se resorbe
const ZOOM_KICK := 0.04
const ZOOM_KICK_TIME := 0.2
# Force a partir de laquelle un choc fige l'image (circulation)
const BIG_CRASH := 3.0
# Cour du depot, au-dessus de la rue du bas : places a gauche, sortie a droite
const DEPOT := CityLayout.DEPOT
const PARK_ORIGIN := Vector2(134.0, 1168.0)
const DEPOT_REACH := 26.0
# Secondes offertes pour ramener au parking un vehicule vide
const RETURN_BONUS := 20.0
# A pied : portees du depot d'un colis (au repere), de la prise (milieu du
# pare-chocs arriere) et de la remontee (bord de la carrosserie)
const DROP_REACH := 16.0
const REAR_REACH := 16.0
const BOARD_REACH := 14.0
# Ecart que la circulation garde derriere le vehicule quand Gordon est a pied
const REAR_SPACE := 24.0
# Aucun client a moins de cette distance du depot : on n'y descend pas
const DEPOT_CLEARANCE := 82.0
# Colis lance du volant : portee, vitesse maximale (part de la pointe), durees
# du vol et du retour d'un colis rate
const THROW_RANGE := 70.0
const THROW_SPEED_MAX := 0.6
const THROW_TIME := 0.35
const THROW_RETURN := 1.5
# Ecart au repere pour le gros pourboire, puis pour la livraison
const THROW_PERFECT := 10.0
const THROW_HIT := 24.0
# Dispersion : part de la portee et part de la vitesse maximale au lancer
const THROW_SPREAD_DISTANCE := 16.0
const THROW_SPREAD_SPEED := 28.0
const TIP_PERFECT := 15
const TIP_HIT := 5
const TipLine := preload("res://src/UI/TipLine.gd")
# Consignes du premier cycle guide, sous l'objectif
const TIPS := {"map": "CITY_TIP_MAP", "drop": "CITY_TIP_DROP",
		"throw": "CITY_TIP_THROW", "gps": "CITY_TIP_GPS"}
const TIP_RECT := Rect2(96, 44, 288, 12)
# Apres une livraison, delai avant la carte : le gain reste visible
const MAP_DELAY := 0.6
# Chute du scooter : glissade de Gordon, temps a terre puis a se relever
const FALL_SLIDE := 26.0
const FALL_SLIDE_TIME := 0.4
const FALL_DOWN_TIME := 0.9
const FALL_RISE_TIME := 0.4
# Sortie en douceur de Gordon hors du scooter couche, px par tick
const FALL_PUSH_STEP := 2.0
# Attente sur un vehicule detruit avant de passer au suivant
const WRECK_DELAY := 1.5
## Jauge de vie : orange a partir de HEALTH_WORN, rouge a partir de HEALTH_LOW
const HEALTH_WORN := 60.0
const HEALTH_LOW := 30.0
const HEALTH_GREEN := Color8(51, 194, 71)
const HEALTH_ORANGE := Color8(232, 120, 24)
enum ThrowResult { PERFECT, DELIVERED, MISSED }
# Chrono : secondes de base, puis secondes accordees par colis charge
const TIME_BASE := 25.0
const TIME_PER_BOX := 20.0  # au niveau 1, -0,5 s par niveau
const TIME_PER_BOX_MIN := 16.0
# CA gagne par seconde restante quand tous les colis sont livres
const TIME_BONUS := 1
# Part des colis (en %) a livrer pour passer au cycle suivant
const GOAL_PERCENT := 90
# Abandon au depot : duree de maintien d'action et vitesse maximale (quasi a l'arret)
const SKIP_HOLD := 1.0
const SKIP_SPEED := 8.0
# Une voiture s'arrete a cette distance (bord a bord) du joueur devant elle
const TRAFFIC_GAP := 2.0
# Coins coupes des carrosseries, pour les chocs entre vehicules (px du monde)
const BODY_CHAMFER := 2.0
# Feux : cycle complet, moitie pour chaque sens
const LIGHT_CYCLE := 8.0
# Fin du vert affichee a l'orange (sans amende)
const LIGHT_ORANGE := 1.2
enum LightState { RED, ORANGE, GREEN }
const TRAFFIC_MAX := 12  # carrefours de depart disponibles
const TRAFFIC_SKINS := 5
# Feux grilles toleres par vehicule ; marge de sortie d'un carrefour, pour
# ne compter qu'une faute par passage
const RED_LIGHT_LIVES := 3
# Amende de l'arrestation, retiree du CA livre (jamais sous zero)
const FINE := 60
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
# Tactile : direction a gauche, gaz / frein-recul / frein a main a droite (pas
# de joystick : il est lu en relatif au vehicule). Voir TouchControls
const DRIVE_BUTTONS := {
	"move_left": ["Arrow", Vector2(34, 226), 3.0, PI],
	"move_right": ["Arrow", Vector2(92, 226), 3.0],
	"move_up": ["Arrow", Vector2(450, 202), 3.0, -PI / 2, "TOUCH_GAS"],
	"move_down": ["Arrow", Vector2(398, 228), 2.5, PI / 2, "TOUCH_BRAKE"],
	"dash": ["Jump", Vector2(430, 146), 2.0, 0.0, "TOUCH_HANDBRAKE"],
	"vehicle": ["Action", Vector2(384, 176), 2.0, 0.0, "TOUCH_VEHICLE"],
	"throw": ["Arrow", Vector2(462, 122), 2.0, -PI / 2, "HINT_THROW"],
	"gps": ["Action", Vector2(386, 122), 1.5, 0.0, "TOUCH_GPS"],
	"pause": ["Pause", Vector2(366, 14), 1.5],
}
# A pied : joystick a gauche (zone par defaut), colis et portiere a droite
const WALK_BUTTONS := {
	"action": ["Action", Vector2(452, 222), 2.5, 0.0, "TOUCH_HAND"],
	"vehicle": ["Action", Vector2(400, 192), 2.0, 0.0, "TOUCH_VEHICLE"],
	"pause": ["Pause", Vector2(366, 14), 1.5],
}

@onready var _camera: Camera2D = %Camera
@onready var _view: SubViewport = $Viewport
@onready var _world: City3D = $Viewport/World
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
@onready var _gps_hud: GpsHud = %Gps
@onready var _health_bar: PixelBar = %HealthBar

var _vehicles: Array[CityVehicle] = []
# Clients : {ca, address, vehicle, ci, pos, done, box, marker}
var _customers: Array[Dictionary] = []
var _traffic: Array[TrafficCar] = []
# Ordre de passage (indices de _vehicles) et rang du vehicule conduit
var _order: Array[int] = []
var _order_index := 0
var _current := -1
# Gordon descendu du vehicule conduit
var _gordon: CityGordon
var _on_foot := false
# Choc en scooter, traite apres les collisions et le feu rouge
var _fall_pending := false
var _fall_time := 0.0
var _fall_direction := Vector2.ZERO
# Vie a zero, traitee apres les collisions et le feu rouge ; puis attente
var _wreck_pending := false
var _wreck_time := 0.0
var _left_depot := false
# Vehicule vide : retour au parking avant de prendre le suivant
var _returning := false
var _stage_time := 0.0
var _stage_delivered := 0
var _started := false
var _ended := false
var _cycle_done := false
var _upgrade_offered := false
# Score d'avant la tentative, rendu en cas d'echec
var _score_before := 0
var _time := 0.0
# Zoom selon la vitesse, sans le coup de zoom du choc (part ajoutee a part)
var _zoom := ZOOM
var _zoom_kick := 0.0
var _picker: DriveOrderPicker
var _tip: TipLine = null
var _pause_column: VBoxContainer
var _banner_tween: Tween
var _skip_bar: PixelBar
var _skip_time := 0.0
# Arme par un nouvel appui fait en position d'abandonner ; une touche deja
# tenue ne compte pas
var _skip_armed := false
var _action_was_down := true
var _vehicle_was_down := true
# Feux grilles par le vehicule conduit, carrefour ou il se trouve
var _red_faults := 0
# Un feu a ete grille pendant la tournee (tous vehicules confondus)
var _round_faulted := false
var _crossing := NO_CROSSING
# Arrete par la police : tout est fige le temps de la saisie
var _busted := false
var _busted_scene: Busted
# Amendes payees pendant la tournee, rendues si elle est annulee
var _stage_fines := 0
# Pourboires des colis lances, annules avec la tournee
var _stage_tips := 0
# Colis lance en cours : {customer, from, to, time, result} ; vide sinon
var _flight := {}
# Poubelles, cartons, mouton et raccourcis (CityLife)
var _life: CityLife
# Points de casse, annules avec la tournee
var _stage_smash := 0
var _throw_was_down := true
# GPS : charges restantes et temps restant de la charge en cours
var _gps_was_down := true
# Faux (tests, outils) : aucune carte, la destination est le client le plus proche
var map_enabled := true
# Carte de choix du client ouverte : tout est fige
var _choosing := false
var _map: DestinationPicker
# Indice dans _customers du client choisi (-1 : aucun)
var _destination := -1
# Carte attendue apres une livraison, et banniere retenue jusqu'au choix
var _map_pending := false
var _map_wait := 0.0
var _map_banner := ""
# Transport et bonus vert deja comptes (une seule fois par tournee)
var _transport_settled := false
# Voitures de parking de la ville du niveau (CityVariant), lues au chargement
var _parked: Array = []
var _touch: TouchControls
var _walk_touch: TouchControls
var _picker_touch: TouchControls
# Attente entre la fin du chrono et le bilan
var _time_up_left := 0.0
var _last_tick := 0


func _ready() -> void:
	_gps_hud.hint = _hint
	# Le chrono s'affiche des l'arrivee, meme pendant le choix de l'ordre
	_score_before = GlobalGame.score
	_load_city(GlobalGame.level)
	_build_vehicles()
	_gordon = CityGordon.create()
	_gordon.visible = false
	_vehicles_layer.add_child(_gordon)
	_build_customers()
	_build_life()
	_stage_time = stage_duration()
	_spawn_traffic()
	_build_skip_bar()
	_setup_pause()
	_banner_label.modulate.a = 0.0
	_snap_camera(DEPOT)
	($View3D/Screen as TextureRect).texture = _view.get_texture()
	_world.setup(self)
	Ui.keep_between(%GoalPanel, %VehiclePanel, %InfoPanel)
	_update_timer_hud()
	_refresh_hud()
	GlobalAudio.play_music("city")
	if _vehicles.is_empty():
		_end_stage()
	else:
		_open_picker()


# --- construction ---------------------------------------------------------------

## Decor (collisions des immeubles) et parkings de la ville du niveau
func _load_city(level: int) -> void:
	var decor := CityVariant.decor(level).instantiate() as Node2D
	decor.name = "Decor"
	decor.visible = false
	add_child(decor)
	move_child(decor, 0)
	_parked = CityVariant.blocks(level)["PARKED"]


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
			marker.on_foot = !can_throw(box)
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


## Objets a percuter et mouton, a l'ecart des balises de la tournee
func _build_life() -> void:
	var marks: Array[Vector2] = []
	marks.assign(_customers.map(func(customer): return customer.pos))
	_life = CityLife.new(marks, _parked, GlobalGame.level)


## Voitures en circulation : 6 au niveau 1, une de plus par niveau
static func traffic_count(level: int) -> int:
	return mini(TRAFFIC_MAX, 5 + level)


func _spawn_traffic() -> void:
	# Un carrefour different par voiture, et aucune devant le depot au depart
	var starts: Array[Vector2i] = []
	for x in GRID:
		for y in GRID:
			if x > 1 or y < GRID - 2:
				starts.append(Vector2i(x, y))
	starts.shuffle()
	for i in traffic_count(GlobalGame.level):
		var start := starts[i]
		var car := TrafficCar.new()
		_traffic_layer.add_child(car)
		car.setup(self, start, i % TRAFFIC_SKINS)
		_traffic.append(car)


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
	Ui.add_setting_toggles(_pause_column, menu)
	var version := Ui.label(Ui.version_text(), 8, Ui.COLOR_DIM)
	version.name = "Version"
	version.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_column.add_child(version)
	Ui.register_overlay(_pause_column)
	Contracts.add_to_pause(_pause_column)
	UpgradePicker.add_to_pause(_pause_column, resume)
	_refresh_hint()
	%PauseListener.toggled.connect(_on_pause_toggled)


func _on_pause_toggled() -> void:
	if !_ended or get_tree().paused:
		_set_paused(!get_tree().paused)


func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	# L'appui qui ferme la pause ne doit pas armer l'abandon
	_reset_skip()
	if paused:
		GlobalAudio.engine_stop()
	Ui.show_overlay(_pause_column, paused)
	GlobalAudio.duck_music(paused)
	GlobalAudio.play_sfx("pause")


func _exit_tree() -> void:
	GlobalAudio.engine_stop()


func _quit_to_menu() -> void:
	_close_map()
	get_tree().paused = false
	GlobalAudio.duck_music(false)
	# Tournee abandonnee sans l'objectif : son CA n'est pas garde
	if _started and delivered_boxes() < required_boxes():
		_cancel_revenue()
	elif _started:
		# Objectif atteint : la tournee est gardee, son transport est du
		_settle_transport()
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
	var far := CityLayout.CUSTOMER_OFFSET.x
	var side := CityLayout.CUSTOMER_OFFSET.y
	var places: Array[Vector2] = [CityLayout.door(ci)]
	for offset: Vector2 in [Vector2(-far, -side), Vector2(-far, side), Vector2(far, -side), Vector2(far, side),
			Vector2(side, far), Vector2(-side, -far), Vector2(side, -far), Vector2(-side, far)]:
		places.append(inter(ci) + offset)
	var world := Rect2(0, 0, WORLD_SIZE, WORLD_SIZE).grow(-16)
	for ring in 6:
		for place in places:
			# Au-dela des places de base : on s'eloigne le long de la rue
			var offset := place - inter(ci)
			var longer := Vector2(signf(offset.x), 0) if absf(offset.x) > absf(offset.y) else Vector2(0, signf(offset.y))
			var pos := place + longer * ring * 12.0
			if world.has_point(pos) and !CityLayout.DEPOT_YARD.has_point(pos) \
					and pos.distance_to(DEPOT) >= DEPOT_CLEARANCE \
					and !_customers.any(func(c): return (c.pos as Vector2).distance_to(pos) < 8.0):
				return pos
	return places[0]


func random_neighbor(idx: Vector2i, not_back: Vector2i) -> Vector2i:
	var options: Array[Vector2i] = []
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var next := idx + d
		if next != not_back and next.x >= 0 and next.y >= 0 and next.x < GRID and next.y < GRID:
			options.append(next)
	return options.pick_random() if !options.is_empty() else not_back


## Feux tricolores (CityLayout.has_lights) : les carrefours sans feu passent
## toujours au vert
func light_green_for(idx: Vector2i, north_south: bool) -> bool:
	if !CityLayout.has_lights(idx):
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
	if CityLayout.has_lights(idx) and left <= LIGHT_ORANGE:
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
	if GlobalGame.has_upgrade("bribe") and GlobalGame.bribes_used < Upgrades.BRIBE_FAULTS:
		GlobalGame.bribes_used += 1
		Ui.rising_text(self, tr("CITY_BRIBED"), _to_screen(vehicle.position + Vector2(0, -16)), Ui.COLOR_GOLD)
		GlobalAudio.play_sfx("pickup_key")
		return
	_round_faulted = true
	_red_faults += 1
	_lights_hud.burnt = _red_faults
	_lights_hud.flash()
	Ui.rising_text(self, tr("CITY_RED_LIGHT"), _to_screen(vehicle.position + Vector2(0, -16)), Ui.COLOR_RED)
	GlobalAudio.play_sfx("empty")
	_shake(2.5)
	if _red_faults >= RED_LIGHT_LIVES:
		_bust(vehicle, came_from)


## Troisieme feu grille : tout se fige, la police arrive, amende et saisie
func _bust(vehicle: CityVehicle, came_from: Vector2) -> void:
	_busted = true
	_fall_pending = false
	_cancel_wreck()
	GlobalAudio.engine_stop()
	_close_map()
	_get_in()
	_ended = true
	_started = false
	vehicle.speed = 0.0
	_reset_skip()
	if _banner_tween:
		_banner_tween.kill()
	_banner_label.modulate.a = 0.0
	_hint.hide()
	_touch.active = false
	var fine := mini(FINE, GlobalGame.ca_delivered)
	GlobalGame.ca_delivered -= fine
	GlobalGame.score = GlobalGame.ca_delivered
	_stage_fines += fine
	var target := _to_screen(vehicle.position)
	# La police s'arrete pare-chocs a 3 px de la carrosserie, quel que soit son cap
	var side := Vector2.from_angle(vehicle.heading + PI / 2)
	var reach := absf(came_from.dot(side)) * vehicle.half_size.x \
			+ absf(came_from.dot(Vector2.from_angle(vehicle.heading))) * vehicle.half_size.y
	_busted_scene = Busted.new(target, came_from, _camera.zoom.x, reach + body_half("car").y + 3.0)
	_busted_scene.note = tr("CITY_SEIZED") % fine
	_busted_scene.finished.connect(_after_bust)
	add_child(_busted_scene)


## Le vehicule saisi est retire avec ses colis non livres : au suivant, ou fin
## de tournee jugee sur l'objectif
func _after_bust() -> void:
	if !_busted:
		return
	_busted = false
	_busted_scene.queue_free()
	_busted_scene = null
	_ended = false
	_started = true
	_touch.active = true
	_hint.show()
	_next_vehicle()


func _show_game_over() -> void:
	if GlobalGame.test_mode:
		return
	GlobalTransition.change_scene("res://src/UI/Screens/GameOver.tscn")


# --- objectif --------------------------------------------------------------------

## Duree du stage (la duree des OPTIONS ne concerne que le step 1)
func stage_duration() -> float:
	# Flotte vide : aucune tournee a jouer
	if _customers.is_empty():
		return 0.0
	var factor := float(GlobalGame.DIFFICULTY_TUNING[GlobalGame.difficulty].time)
	# Le temps restant du quai est deja acquis : la difficulte ne le multiplie pas
	return (TIME_BASE + _customers.size() * time_per_box(GlobalGame.level)) * factor + GlobalGame.dock_time_left


static func time_per_box(level: int) -> float:
	return maxf(TIME_PER_BOX_MIN, TIME_PER_BOX - 0.5 * (level - 1))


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
	_add_picker_touch()


## Bouton pause seul, au-dessus d'un panneau de choix
func _add_picker_touch() -> void:
	_picker_touch = TouchControls.new(Rect2(), Vector2.ZERO, PICKER_BUTTONS)
	_picker_touch.joystick = false
	_picker_touch.layer = 17
	add_child(_picker_touch)


func _remove_picker_touch() -> void:
	if _picker_touch:
		remove_child(_picker_touch)
		_picker_touch.queue_free()
		_picker_touch = null


## Depart du chrono ; order = indices des vehicules dans l'ordre de passage
func start_stage(order: Array[int] = []) -> void:
	if _started or _ended or _vehicles.is_empty():
		return
	# Le panneau masque les commandes tactiles tant qu'il est ouvert
	if is_instance_valid(_picker):
		_picker.close()
	_order = order.duplicate()
	if _order.is_empty():
		_order.assign(range(_vehicles.size()))
	_started = true
	_stage_time = stage_duration()
	# Ajoutes seulement maintenant : les boutons ne genent pas le glisser-deposer
	_remove_picker_touch()
	_touch = TouchControls.new(Rect2(), Vector2.ZERO, DRIVE_BUTTONS)
	_touch.joystick = false
	add_child(_touch)
	_walk_touch = TouchControls.new(Rect2(), Vector2.ZERO, WALK_BUTTONS)
	_walk_touch.active = false
	add_child(_walk_touch)
	if !GlobalProgress.tutorial_done:
		_tip = TipLine.new(TIPS, TIP_RECT)
		_hud_root.add_child(_tip)
	_activate(0)


func _activate(rank: int) -> void:
	_order_index = rank
	_current = _order[rank]
	_fall_pending = false
	_cancel_wreck()
	_get_in()
	var vehicle := _vehicles[_current]
	vehicle.state = CityVehicle.State.DRIVEN
	vehicle.park(DEPOT)
	vehicle.set_highlight(true)
	_snap_camera(DEPOT)
	vehicle_activated.emit()
	_left_depot = false
	_returning = false
	_reset_skip()
	_flight = {}
	_life.clear_sheep()
	_throw_was_down = true
	_gps_was_down = true
	# Nouveau vehicule : feux remis a neuf ; deja dans un carrefour = pas de faute
	_red_faults = 0
	_lights_hud.burnt = 0
	_health_bar.reset(vehicle.health)
	_health_bar.fill_color = health_color(vehicle.health)
	_health_bar.modulate.a = 1.0
	_crossing = intersection_at(vehicle.position)
	for c in _customers:
		c.marker.visible = c.vehicle == _current
	_refresh_hud()
	_destination = -1
	var banner := "STAGE_DELIVER" if rank == 0 else "CITY_NEXT_READY"
	open_map()
	if !_choosing:
		_banner(banner)
		return
	# La banniere de depart attend le choix
	_map_banner = banner
	if _banner_tween:
		_banner_tween.kill()
	_banner_label.modulate.a = 0.0


# --- carte de choix du client ----------------------------------------------------

## Ouvre la carte en grand avec les colis restants du vehicule ; rien au retour
## au depot ni pendant le vol d'un colis
func open_map() -> void:
	if !map_enabled or _choosing or !_started or _ended or _busted or _returning \
			or _wreck_time > 0.0 or !_flight.is_empty() or _gordon.pose != CityGordon.Pose.WALK:
		return
	var from := _player_pos()
	var parcels: Array[Dictionary] = []
	for i in _customers.size():
		var c: Dictionary = _customers[i]
		if c.done or c.vehicle != _current:
			continue
		parcels.append({"customer": i, "pos": c.pos / WORLD_SIZE, "color": Ui.COLOR_GOLD,
				"kind": int(c.box.get("kind", GlobalGame.OrderKind.NORMAL)), "ca": int(c.ca),
				"distance": CityLayout.street_distance(from, c.pos)})
	if parcels.is_empty():
		return
	_map_pending = false
	_choosing = true
	_map = DestinationPicker.new()
	_map.parcels = parcels
	_map.grid = CityLayout.grid_lines()
	_map.depot = CityLayout.depot_map_pos()
	_map.player = from / WORLD_SIZE
	_map.heading = _vehicles[_current].heading
	_map.chosen.connect(_on_destination)
	add_child(_map)
	_map.open()
	# La vitesse est gardee, le moteur se tait
	GlobalAudio.engine_stop()
	_touch.active = false
	_walk_touch.active = false
	_add_picker_touch()


func _on_destination(customer: int) -> void:
	var banner := _map_banner
	_close_map()
	_destination = customer
	# L'appui du choix ne doit ni livrer, ni lancer, ni rouvrir
	_action_was_down = true
	_vehicle_was_down = true
	_throw_was_down = true
	_gps_was_down = true
	_touch.active = !_on_foot
	_walk_touch.active = _on_foot
	if !banner.is_empty():
		_banner(banner)


## Ferme la carte sans choix et annule une ouverture en attente
func _close_map() -> void:
	_map_pending = false
	_map_banner = ""
	if !_choosing:
		return
	_choosing = false
	if is_instance_valid(_map):
		_map.close()
	_map = null
	_remove_picker_touch()


func _update_map_wait(delta: float) -> void:
	if !_map_pending:
		return
	_map_wait -= delta
	if _map_wait <= 0.0 and _flight.is_empty() and _gordon.pose == CityGordon.Pose.WALK:
		_map_pending = false
		open_map()


## Geste du premier cycle guide
func _tip_done(gesture: String) -> void:
	if _tip:
		_tip.complete(gesture)


## Vehicule vide ou abandonne : au suivant, ou fin du stage
func _next_vehicle() -> void:
	_close_map()
	_get_in()
	var vehicle := _vehicles[_current]
	# Un scooter detruit reste couche pendant son fondu
	vehicle.fallen = vehicle.health <= 0.0 and vehicle.kind == "scooter"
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


## Vrai si abandonner le vehicule courant rend l'objectif inatteignable : ne
## comptent que les colis livres et ceux des vehicules encore a conduire
func skip_loses_goal() -> bool:
	var reachable := 0
	for c in _customers:
		if c.done or (c.vehicle != _current and _vehicles[c.vehicle].state != CityVehicle.State.DONE):
			reachable += 1
	return reachable < required_boxes()


## Maintenir vehicle SKIP_HOLD secondes abandonne les colis restants ; relacher,
## rouler ou quitter le depot annule
func _update_skip(delta: float) -> void:
	var down := Input.is_action_pressed("vehicle")
	if !down or !_can_skip():
		_skip_armed = false
		_skip_time = 0.0
	elif !_vehicle_was_down:
		_skip_armed = true
	_vehicle_was_down = down
	if _skip_armed:
		_skip_time += delta
		if _skip_time >= SKIP_HOLD:
			_next_vehicle()
	_refresh_skip_bar()


func _reset_skip() -> void:
	_skip_armed = false
	_skip_time = 0.0
	_action_was_down = true
	_vehicle_was_down = true
	_refresh_skip_bar()


## Jauge au-dessus du vehicule conduit
func _refresh_skip_bar() -> void:
	if _skip_bar == null:
		return
	_skip_bar.visible = _skip_armed
	_skip_bar.value = _skip_time
	if _skip_armed:
		var on_screen := _to_screen(_vehicles[_current].position)
		_skip_bar.position = (on_screen - Vector2(_skip_bar.size.x / 2.0, 24.0 * _camera.zoom.x)).round()


## Vrai depuis que le vehicule conduit s'est eloigne du depot
func _update_left_depot() -> void:
	if _vehicles[_current].position.distance_to(DEPOT) > DEPOT_REACH * 2.0:
		_left_depot = true
		_tip_done("map")


# --- a pied -----------------------------------------------------------------------

## Touche action, a pied seulement : livrer, prendre ou remettre un colis
func interact() -> void:
	# Ejecte : rien avant d'etre releve
	if !_started or _wreck_time > 0.0 or !_on_foot or _gordon.pose != CityGordon.Pose.WALK:
		return
	var vehicle := _vehicles[_current]
	# Scooter couche : aucun colis a y prendre
	if vehicle.fallen:
		return
	if _gordon.carrying:
		var best := {}
		var nearest := DROP_REACH
		for c in _customers:
			var dist := _gordon.position.distance_to(c.pos)
			if !c.done and c.vehicle == _current and dist < nearest:
				best = c
				nearest = dist
		if !best.is_empty():
			_deliver(best)
			return
	# Vehicule vide : plus rien a prendre
	if !vehicle.boxes.is_empty() and _gordon.position.distance_to(_rear_point()) < REAR_REACH:
		_gordon.carrying = !_gordon.carrying
		GlobalAudio.play_sfx("ui_select")
		return
	# Apres le pare-chocs (on peut toujours remettre le colis)
	if _gordon.carrying:
		for c in _customers:
			if c.done and c.vehicle == _current and _gordon.position.distance_to(c.pos) < DROP_REACH:
				_already_delivered()
				return


## Touche vehicle : descendre, remonter ou relever le scooter
func use_vehicle() -> void:
	if !_started or _wreck_time > 0.0:
		return
	var vehicle := _vehicles[_current]
	if !_on_foot:
		if vehicle.position.distance_to(DEPOT) > DEPOT_REACH:
			if absf(vehicle.speed) > SKIP_SPEED:
				Ui.rising_text(self, tr("CITY_STOP_FIRST"), _to_screen(vehicle.position + Vector2(0, -16)), Ui.COLOR_RED)
				GlobalAudio.play_sfx("empty")
			else:
				_get_out()
	elif _gordon.pose == CityGordon.Pose.WALK and _beside(vehicle):
		_get_in()
		# L'appui qui fait remonter ne doit pas armer l'abandon
		_reset_skip()
		GlobalAudio.play_sfx("ui_move")


## Gordon a portee de la carrosserie pour remonter
func _beside(vehicle: CityVehicle) -> bool:
	var local := (_gordon.position - vehicle.position).rotated(-vehicle.heading - PI / 2)
	return (local.abs() - vehicle.half_size).max(Vector2.ZERO).length() < BOARD_REACH


## Milieu du pare-chocs arriere du vehicule conduit
func _rear_point() -> Vector2:
	var vehicle := _vehicles[_current]
	return vehicle.position - Vector2.from_angle(vehicle.heading) * vehicle.half_size.y


## Gordon descend par la portiere conducteur (a gauche), ou de l'autre cote si
## un immeuble occupe la place
func _get_out() -> void:
	GlobalAudio.engine_stop()
	var vehicle := _vehicles[_current]
	vehicle.speed = 0.0
	vehicle.knock = Vector2.ZERO
	vehicle.slip = 0.0
	var forward := Vector2.from_angle(vehicle.heading)
	var ahead := vehicle.position + forward * vehicle.half_size.y * 0.4
	var left := forward.rotated(-PI / 2) * (vehicle.half_size.x + 6.0)
	_gordon.heading = vehicle.heading
	_gordon.position = ahead + left
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = (_gordon.get_node("Collision") as CollisionShape2D).shape
	query.transform = Transform2D(0.0, _gordon.position)
	query.collision_mask = _gordon.collision_mask
	if !get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty():
		_gordon.position = ahead - left
	_gordon.reset_physics_interpolation()
	_gordon.show()
	_on_foot = true
	_use_touch(true)
	GlobalAudio.play_sfx("ui_move")


## Un seul jeu de commandes tactiles a la fois : conduite ou marche. Sans
## changement, rien (desactiver relache les directions tenues)
func _use_touch(on_foot: bool) -> void:
	if _walk_touch and _walk_touch.active != on_foot:
		_touch.active = !on_foot
		_walk_touch.active = on_foot


## Retour au volant ; un colis porte retourne dans le vehicule
func _get_in() -> void:
	_on_foot = false
	_gordon.carrying = false
	_gordon.hide()
	_gordon.pose = CityGordon.Pose.WALK
	if _current >= 0:
		_vehicles[_current].fallen = false
	_use_touch(false)


# --- chute du scooter -------------------------------------------------------------

## Le scooter reste couche, Gordon est ejecte dans le sens de sa marche
func _fall_off() -> void:
	_fall_pending = false
	var vehicle := _vehicles[_current]
	# Choc a l'arret : il part a l'oppose de l'obstacle
	var motion := vehicle.last_motion if vehicle.last_motion.length() >= 1.0 else vehicle.knock
	_fall_direction = motion.normalized() if motion != Vector2.ZERO \
			else Vector2.from_angle(vehicle.heading)
	_fall_time = 0.0
	vehicle.fallen = true
	vehicle.speed = 0.0
	vehicle.knock = Vector2.ZERO
	vehicle.slip = 0.0
	GlobalAudio.engine_stop()
	_reset_skip()
	_gordon.carrying = false
	_gordon.heading = _fall_direction.angle()
	_gordon.pose = CityGordon.Pose.THROWN
	_gordon.position = vehicle.position
	_gordon.reset_physics_interpolation()
	_gordon.show()
	_on_foot = true
	_use_touch(true)


## Glissade ralentie (arretee par les murs), a terre, puis il se releve seul
func _update_fall(delta: float) -> void:
	var before := _slid(_fall_time)
	_fall_time += delta
	var step := _slid(_fall_time) - before
	if step > 0.0:
		_gordon.move_and_collide(_fall_direction * step)
	if _fall_time < FALL_SLIDE_TIME:
		_gordon.pose = CityGordon.Pose.THROWN
	elif _fall_time < FALL_SLIDE_TIME + FALL_DOWN_TIME:
		_gordon.pose = CityGordon.Pose.DOWN
	elif _fall_time < FALL_SLIDE_TIME + FALL_DOWN_TIME + FALL_RISE_TIME:
		_gordon.pose = CityGordon.Pose.RISING
	else:
		_gordon.pose = CityGordon.Pose.WALK


static func _slid(time: float) -> float:
	var left := 1.0 - minf(time / FALL_SLIDE_TIME, 1.0)
	return FALL_SLIDE * (1.0 - left * left)


# --- vehicule detruit -------------------------------------------------------------

## Vie a zero : le vehicule reste sur place, ses colis non livres sont perdus
func _wreck(vehicle: CityVehicle) -> void:
	_wreck_pending = false
	_fall_pending = false
	_wreck_time = WRECK_DELAY
	vehicle.speed = 0.0
	vehicle.knock = Vector2.ZERO
	vehicle.slip = 0.0
	# Scooter couche, Gordon reste a bord pour la logique
	vehicle.fallen = vehicle.kind == "scooter"
	GlobalAudio.engine_stop()
	_close_map()
	_reset_skip()
	_flight = {}
	GlobalAudio.play_sfx("break")
	_banner("CITY_WRECKED")
	wrecked.emit()


## Aucune commande n'agit ; les touches tenues sont retenues pour ne rien
## declencher ensuite
func _update_wreck(delta: float) -> void:
	_action_was_down = Input.is_action_pressed("action")
	_vehicle_was_down = Input.is_action_pressed("vehicle")
	_throw_was_down = Input.is_action_pressed("throw")
	_gps_was_down = Input.is_action_pressed("gps")
	_update_camera(delta)
	_wreck_time -= delta
	if _wreck_time <= 0.0:
		_next_vehicle()


func _cancel_wreck() -> void:
	_wreck_pending = false
	_wreck_time = 0.0


# --- lancer depuis le volant ------------------------------------------------------

## Seuls les colis normaux et dores se lancent
static func can_throw(box: Dictionary) -> bool:
	var kind: int = box.get("kind", GlobalGame.OrderKind.NORMAL)
	return kind == GlobalGame.OrderKind.NORMAL or kind == GlobalGame.OrderKind.GOLD


## Issue d'un lancer selon l'ecart au repere a l'arrivee
static func throw_result(distance_to_mark: float) -> ThrowResult:
	if distance_to_mark <= THROW_PERFECT:
		return ThrowResult.PERFECT
	if distance_to_mark <= THROW_HIT:
		return ThrowResult.DELIVERED
	return ThrowResult.MISSED


## Rayon de dispersion : croit avec la distance et la vitesse (part de la pointe)
static func throw_spread(distance: float, speed_ratio: float) -> float:
	return distance / THROW_RANGE * THROW_SPREAD_DISTANCE + speed_ratio * THROW_SPREAD_SPEED


## Client du vehicule conduit vise par un lancer : le plus proche a portee qui
## l'accepte, sinon le plus proche a livrer a pied ({} : personne)
func _throw_target() -> Dictionary:
	var best := {}
	var fallback := {}
	for c in _customers:
		if c.done or c.vehicle != _current:
			continue
		var dist := _vehicles[_current].position.distance_to(c.pos)
		if dist >= THROW_RANGE:
			continue
		if can_throw(c.box):
			if best.is_empty() or dist < _vehicles[_current].position.distance_to(best.pos):
				best = c
		else:
			fallback = c
	return fallback if best.is_empty() else best


## Lance le colis du client vise ; roll (dans le disque unite) impose l'ecart
func throw_parcel(roll := Vector2.INF) -> void:
	if !_started or _wreck_time > 0.0 or _on_foot or !_flight.is_empty():
		return
	var c := _throw_target()
	if c.is_empty():
		return
	var vehicle := _vehicles[_current]
	var ratio: float = absf(vehicle.speed) / float(GlobalGame.VEHICLES[vehicle.kind].top_speed)
	var refusal := ""
	if !can_throw(c.box):
		refusal = "CITY_ON_FOOT"
	elif ratio >= THROW_SPEED_MAX:
		refusal = "CITY_TOO_FAST"
	if !refusal.is_empty():
		Ui.rising_text(self, tr(refusal), _to_screen(vehicle.position + Vector2(0, -16)), Ui.COLOR_RED)
		GlobalAudio.play_sfx("empty")
		return
	if roll == Vector2.INF:
		roll = Vector2.from_angle(randf() * TAU) * randf()
	var to: Vector2 = c.pos + roll * throw_spread(vehicle.position.distance_to(c.pos), ratio)
	_flight = {"customer": c, "from": vehicle.position, "to": to, "time": 0.0,
			"result": throw_result(to.distance_to(c.pos))}
	_tip_done("throw")
	GlobalAudio.play_sfx("ui_move")


## Avance le vol ; un colis rate reste au sol puis revient : il n'a jamais
## quitte la liste du vehicule
func _update_flight(delta: float) -> void:
	if _flight.is_empty():
		return
	var before: float = _flight.time
	_flight.time = before + delta
	if _flight.time < THROW_TIME:
		return
	var c: Dictionary = _flight.customer
	if c.done:
		# Livre a pied pendant le vol
		_flight = {}
	elif _flight.result == ThrowResult.MISSED:
		if before < THROW_TIME:
			Ui.rising_text(self, tr("CITY_MISSED"), _to_screen(_flight.to), Ui.COLOR_RED)
			GlobalAudio.play_sfx("empty")
		if _flight.time >= THROW_TIME + THROW_RETURN:
			_flight = {}
			GlobalAudio.play_sfx("ui_select")
	else:
		var tip := GlobalGame.scale_points(
				TIP_PERFECT if _flight.result == ThrowResult.PERFECT else TIP_HIT)
		_flight = {}
		_stage_tips += tip
		GlobalGame.ca_delivered += tip
		Ui.rising_text(self, tr("CITY_TIP") % tip, _to_screen(c.pos + Vector2(0, -28)), Ui.COLOR_GOLD)
		_deliver(c, true)


## Colis pose chez le client ; le colis est generique, c'est le sien qui part.
## thrown : lance du volant, Gordon garde ce qu'il porte
func _deliver(c: Dictionary, thrown := false) -> void:
	if c.done:
		return
	var vehicle := _vehicles[_current]
	c.done = true
	c.marker.done = true
	vehicle.boxes.erase(c.box)
	if !thrown:
		_gordon.carrying = false
		_tip_done("drop")
	GlobalGame.ca_delivered += c.ca
	GlobalGame.score = GlobalGame.ca_delivered
	_stage_delivered += c.ca
	GlobalGame.deliveries += 1
	Contracts.notify("delivery")
	Ui.confetti(self, _to_screen(c.pos), 14)
	Ui.rising_text(self, "+%d" % c.ca, _to_screen(c.pos + Vector2(0, -16)), Ui.COLOR_GOLD)
	GlobalAudio.play_sfx("pickup_life")
	_refresh_hud()
	_destination = -1
	if !vehicle.boxes.is_empty():
		_map_pending = true
		_map_wait = MAP_DELAY
	else:
		if _order_index + 1 >= _order.size():
			_next_vehicle()
		else:
			_start_return()


## Vehicule vide, un autre attend : temps offert, puis retour au parking
func _start_return() -> void:
	_returning = true
	# Colis pris pendant le vol d'un lancer : il n'en reste aucun a porter
	_gordon.carrying = false
	_stage_time += RETURN_BONUS
	_last_tick = 0
	_update_timer_hud()
	# A droite du chrono, en coordonnees d'ecran
	Ui.rising_text(self, tr("CITY_EXTRA_TIME") % int(RETURN_BONUS), Vector2(320, 34), Ui.COLOR_GOLD)
	_banner("CITY_RETURN")


## Ce client a deja son colis : Gordon garde le sien
func _already_delivered() -> void:
	Ui.rising_text(self, tr("CITY_ALREADY_DELIVERED"),
			_to_screen(_gordon.position + Vector2(0, -16)), Ui.COLOR_RED)
	GlobalAudio.play_sfx("empty")


## Repousse Gordon hors des carrosseries et le garde dans le monde
func _keep_gordon_out() -> void:
	for i in _vehicles.size():
		var other := _vehicles[i]
		if i == _current and other.fallen:
			# Ejecte a travers son scooter, puis pousse dehors petit a petit
			if _gordon.pose != CityGordon.Pose.THROWN:
				_push_gordon(other.position, other.heading + PI / 2, other.half_size, FALL_PUSH_STEP)
		elif i == _current or other.state == CityVehicle.State.PARKED:
			_push_gordon(other.position, other.heading + PI / 2, other.half_size)
	for car in _traffic:
		_push_gordon(car.position, car.rotation, car.half_size)
	var car_half := body_half("car")
	for parked: Dictionary in _parked:
		_push_gordon(parked["pos"], 0.0, car_half)
	_gordon.position = _gordon.position.clamp(Vector2(8, 8), Vector2(WORLD_SIZE - 8, WORLD_SIZE - 8))


## Sort Gordon par le bord le plus proche du rectangle agrandi de son rayon
func _push_gordon(at: Vector2, angle: float, half: Vector2, max_step := INF) -> void:
	var local := (_gordon.position - at).rotated(-angle)
	var depth := half + Vector2.ONE * CityGordon.RADIUS - local.abs()
	if depth.x <= 0.0 or depth.y <= 0.0:
		return
	var push := Vector2(depth.x if local.x >= 0.0 else -depth.x, 0.0)
	if depth.y < depth.x:
		push = Vector2(0.0, depth.y if local.y >= 0.0 else -depth.y)
	_gordon.move_and_collide(push.limit_length(max_step).rotated(angle))


## Ce que suivent la camera et la fleche
func _player_pos() -> Vector2:
	return _gordon.position if _on_foot else _vehicles[_current].position


func _end_stage() -> void:
	if _tip:
		_tip.visible = false
	if _ended:
		return
	_stop_round()
	_show_summary()


func _stop_round() -> void:
	_close_map()
	if _tip:
		_tip.visible = false
	GlobalAudio.engine_stop()
	_fall_pending = false
	_cancel_wreck()
	_get_in()
	_ended = true
	_started = false
	_returning = false
	_flight = {}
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
	var bonus := time_bonus()
	if bonus > 0:
		GlobalGame.ca_delivered += bonus
		GlobalGame.score = GlobalGame.ca_delivered
		_refresh_hud()
		rows.append(["SUMMARY_TIME_BONUS", bonus])
	if _stage_tips > 0:
		rows.append(["SUMMARY_TIPS", _stage_tips])
	if _stage_smash > 0:
		rows.append(["SUMMARY_SMASH", _stage_smash])
	rows.append_array(_settle_transport())
	if !_round_faulted:
		Contracts.notify("clean_round")
	if !GlobalGame.product_broken:
		Contracts.notify("intact_cycle")
	var summary := StageSummary.new("SUMMARY_TITLE_3", rows)
	summary.notes.assign(summary_notes())
	summary.confirm_delay = CONFIRM_DELAY
	summary.confirmed.connect(_offer_upgrade)
	add_child(summary)
	summary.open()


## Bilan reussi : bonus de la tournee tout electrique, part du POT DE VIN, puis
## prix des vehicules
## partis avec au moins un colis (jamais plus que le CA livre). Rend les
## lignes du bilan ; un second appel ne change rien
func _settle_transport() -> Array:
	var rows: Array = []
	if _transport_settled:
		return rows
	_transport_settled = true
	var kinds: Array = _vehicles.map(func(v): return v.kind)
	if GlobalGame.is_green_fleet(kinds):
		Contracts.notify("green_round")
		var green := roundi(_stage_delivered * GlobalGame.GREEN_BONUS)
		if green > 0:
			GlobalGame.ca_delivered += green
			rows.append(["SUMMARY_GREEN", green])
	var bribe := 0
	if GlobalGame.has_upgrade("bribe"):
		bribe = mini(roundi(_stage_delivered * Upgrades.BRIBE_CUT), GlobalGame.ca_delivered)
		if bribe > 0:
			GlobalGame.ca_delivered -= bribe
			rows.append(["SUMMARY_BRIBE", -bribe])
	var cost := mini(GlobalGame.scale_points(GlobalGame.fleet_cost(kinds)),
			mini(_stage_delivered - bribe, GlobalGame.ca_delivered))
	if cost > 0:
		GlobalGame.ca_delivered -= cost
		rows.append(["SUMMARY_TRANSPORT", -cost])
	GlobalGame.score = GlobalGame.ca_delivered
	_refresh_hud()
	return rows


## Bonus de temps : nul si un colis manque ou sans aucun client
func time_bonus() -> int:
	if _customers.is_empty() or delivered_boxes() < _customers.size():
		return 0
	return GlobalGame.scale_points(maxi(0, int(_stage_time)) * TIME_BONUS)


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


## Objectif manque : le CA de la tentative est annule et un coeur est perdu
func _fail_stage() -> void:
	_cancel_revenue()
	var summary := StageSummary.new("SUMMARY_TITLE_3_FAILED", [])
	summary.notes.assign(summary_notes() + [tr("CITY_REQUIRED") % required_boxes(), tr("CITY_REVENUE_CANCELLED")])
	summary.confirm_delay = CONFIRM_DELAY
	# Une tournee ratee coute un coeur ; sans coeur, la partie est finie
	GlobalGame.lives = maxi(0, GlobalGame.lives - 1)
	summary.notes.append(tr("CITY_HEART_LOST") % GlobalGame.lives)
	if GlobalGame.lives > 0:
		summary.confirm_key = "SUMMARY_RETRY"
		summary.with_menu = true
		summary.confirmed.connect(_retry_stage)
		summary.menu_requested.connect(_quit_to_menu)
	else:
		GlobalGame.save_score()
		summary.confirmed.connect(_show_game_over)
	add_child(summary)
	summary.open()


## Retire le CA livre pendant la tournee et rend les amendes ; un second appel
## ne change rien
func _cancel_revenue() -> void:
	GlobalGame.ca_delivered += _stage_fines - _stage_delivered - _stage_tips - _stage_smash
	_stage_fines = 0
	_stage_tips = 0
	_stage_smash = 0
	GlobalGame.score = _score_before
	_stage_delivered = 0


## Meme flotte et memes colis (delivery_fleet n'est jamais modifiee) : la scene
## est rechargee pour repartir propre
func _retry_stage() -> void:
	if _cycle_done:
		return
	_cycle_done = true
	if GlobalGame.test_mode:
		return
	GlobalTransition.change_scene("res://src/Levels/City.tscn")


## Apres le bilan reussi : une carte d'amelioration parmi trois avant le cycle
## suivant ; plus aucune carte disponible : on passe directement
func _offer_upgrade() -> void:
	if _upgrade_offered or _cycle_done:
		return
	_upgrade_offered = true
	var cards := Upgrades.draw(UpgradePicker.CHOICES, GlobalGame.upgrades,
			GlobalProgress.unlocked)
	if cards.is_empty():
		_next_cycle()
		return
	var picker := UpgradePicker.new(cards)
	picker.chosen.connect(_on_upgrade_chosen)
	add_child(picker)
	picker.open()


func _on_upgrade_chosen(id: String) -> void:
	GlobalGame.upgrades.append(id)
	_next_cycle()


func _next_cycle() -> void:
	if _cycle_done:
		return
	_cycle_done = true
	GlobalProgress.finish_tutorial()
	GlobalGame.level += 1
	GlobalGame.roll_day(GlobalGame.level)
	Contracts.notify("level", GlobalGame.level)
	GlobalGame.score = GlobalGame.ca_delivered
	GlobalGame.returning_from_city = true
	if GlobalGame.test_mode:
		return
	GlobalTransition.change_scene("res://src/Levels/Warehouse.tscn")


## Aide du bas d'ecran : commandes et but, ou abandon au depot, avec les noms
## du dernier peripherique utilise
func _refresh_hint() -> void:
	if _started and _vehicles[_current].fallen:
		_hint.text = tr("CITY_REMOUNT") % GlobalInput.action_label("vehicle", GlobalInput.last_device)
		return
	if _started and _returning:
		var back := tr("CITY_RETURN_HINT")
		if _on_foot:
			_hint.text = tr("CITY_BOARD") % GlobalInput.action_label("vehicle", GlobalInput.last_device) + "\n" + back
		else:
			var keys := GlobalInput.city_drive_hint_text()
			_hint.text = back if keys.is_empty() else keys + "\n" + back
		return
	if _started and _at_depot():
		var key := "CITY_SKIP_LOST" if skip_loses_goal() else "CITY_SKIP"
		_hint.text = tr(key) % GlobalInput.action_label("vehicle", GlobalInput.last_device)
		return
	if _on_foot:
		var next := "CITY_DROP" if _gordon.carrying else "CITY_TAKE"
		_hint.text = tr(next) % GlobalInput.action_label("action", GlobalInput.last_device) \
				+ "\n" + tr("CITY_BOARD") % GlobalInput.action_label("vehicle", GlobalInput.last_device)
		return
	var drive := GlobalInput.city_drive_hint_text()
	var goal := tr("CITY_HINT") % GlobalInput.action_label("vehicle", GlobalInput.last_device)
	var target := _throw_target()
	if !target.is_empty() and can_throw(target.box):
		goal = tr("CITY_THROW") % GlobalInput.action_label("throw", GlobalInput.last_device)
	_hint.text = goal if drive.is_empty() else drive + "\n" + goal


# --- boucle de jeu ----------------------------------------------------------------

func _process(delta: float) -> void:
	if _choosing:
		pass
	elif _started:
		_stage_time -= delta
		_update_timer_hud()
		_tick_alert()
		_update_health_hud()
		if _stage_time <= 0.0:
			_time_up()
	elif _time_up_left > 0.0:
		_time_up_left -= delta
		if _time_up_left <= 0.0:
			_show_summary()
	_refresh_gps()


func _physics_process(delta: float) -> void:
	# Arrestation ou choix du client : circulation, feux et vehicule figes
	if _busted or _choosing:
		return
	_time += delta
	for car in _traffic:
		car.advance(delta)
	if !_started:
		return
	if _wreck_time > 0.0:
		_update_wreck(delta)
		return
	var vehicle := _vehicles[_current]
	var down := Input.is_action_pressed("action")
	var pressed := down and !_action_was_down
	_action_was_down = down
	# Lu avant _update_skip, qui retient l'etat de la touche vehicule
	var vehicle_down := Input.is_action_pressed("vehicle")
	var vehicle_pressed := vehicle_down and !_vehicle_was_down
	if _on_foot:
		if _gordon.pose == CityGordon.Pose.WALK:
			_gordon.walk(delta, Input.get_vector("move_left", "move_right", "move_up", "move_down"))
		else:
			_update_fall(delta)
		_keep_gordon_out()
	else:
		vehicle.drive(delta, Input.get_axis("move_down", "move_up"),
				Input.get_axis("move_left", "move_right"), Input.is_action_pressed("dash"))
		var half := vehicle.position.clamp(Vector2(8, 8), Vector2(WORLD_SIZE - 8, WORLD_SIZE - 8))
		vehicle.position = half
		_collide_vehicles(vehicle)
		_check_red_light(vehicle)
		if _busted:
			return
		_update_life(delta, vehicle)
		_update_left_depot()
		var top: float = GlobalGame.VEHICLES[vehicle.kind].top_speed
		GlobalAudio.engine(absf(vehicle.speed) / top, GlobalGame.VEHICLES[vehicle.kind].electric)
		# La casse l'emporte sur la chute
		if _wreck_pending:
			_wreck(vehicle)
			return
		if _fall_pending:
			_fall_off()
	var throwing := Input.is_action_pressed("throw")
	if throwing and !_throw_was_down and _started:
		_on_throw_key()
	_throw_was_down = throwing
	if _started:
		_update_gps()
	if _choosing:
		return
	if pressed:
		interact()
	# Au depot, la touche vehicule au volant est reservee a l'abandon ; a pied
	# (chute), elle sert a remonter
	if vehicle_pressed and (_on_foot or !_at_depot()):
		use_vehicle()
	if _started:
		_update_flight(delta)
	# Ramene au volant : le vehicule suivant attend au parking. Sans _at_depot,
	# faux si le dernier colis a ete lance pres du depot
	if _started and _returning and !_on_foot \
			and _vehicles[_current].position.distance_to(DEPOT) < DEPOT_REACH:
		_next_vehicle()
		return
	if _started:
		_update_camera(delta)
		if _on_foot:
			_vehicle_was_down = vehicle_down
		else:
			_update_skip(delta)
		_refresh_hint()
		_update_map_wait(delta)


## La touche de lancer : lance le colis s'il y a un client, sinon au volant
## klaxonne
func _on_throw_key() -> void:
	if _wreck_time > 0.0:
		return
	var flying := !_flight.is_empty()
	throw_parcel()
	if _on_foot or flying or !_flight.is_empty():
		return
	GlobalAudio.play_sfx(GlobalProgress.equipped.get("horn", "horn"))
	_life.honk(_vehicles[_current].position)


## Touche GPS : rouvre la carte pour changer de client
func use_gps() -> void:
	open_map()
	if !_choosing:
		return
	_tip_done("gps")
	GlobalAudio.play_sfx("ui_select")


func _update_gps() -> void:
	var down := Input.is_action_pressed("gps")
	if down and !_gps_was_down:
		use_gps()
	_gps_was_down = down


## Ou pointe la fleche : le depot au retour, sinon le client choisi, sinon le
## client a livrer du vehicule actif le plus proche par les rues ({} : aucun)
func gps_target() -> Dictionary:
	if _current >= 0 and _vehicles[_current].fallen:
		return {"pos": _vehicles[_current].position}
	if _returning:
		return {"pos": DEPOT}
	if _destination >= 0 and !_customers[_destination].done \
			and _customers[_destination].vehicle == _current:
		return _customers[_destination]
	var best := {}
	var best_distance := INF
	for c in _customers:
		if c.done or c.vehicle != _current:
			continue
		var distance := CityLayout.street_distance(_player_pos(), c.pos)
		if distance < best_distance:
			best = c
			best_distance = distance
	return best


func _refresh_gps() -> void:
	_gps_hud.visible = _started and !_choosing and _wreck_time <= 0.0
	if !_gps_hud.visible:
		return
	var target := gps_target()
	if target.is_empty():
		_gps_hud.refresh()
		return
	var from := _player_pos()
	_gps_hud.refresh(_to_screen(from), from.direction_to(target.pos),
			CityLayout.street_distance(from, target.pos))


## Casse au passage et mouton
func _update_life(delta: float, vehicle: CityVehicle) -> void:
	if absf(vehicle.speed) > SKIP_SPEED:
		for object in _life.smash(vehicle.position, vehicle.heading, vehicle.half_size):
			_on_smash(vehicle, object.pos)
	if _life.step_sheep(delta, GlobalGame.level, vehicle.position, vehicle.heading,
			vehicle.half_size, vehicle.speed):
		_on_sheep_hit()


func _on_smash(vehicle: CityVehicle, at: Vector2) -> void:
	vehicle.speed *= CityLife.SPEED_KEEP
	_world.effects.burst(at, Vector2.from_angle(vehicle.heading))
	GlobalAudio.play_sfx("break")
	var gain := _life.take_points(GlobalGame.scale_points(CityLife.SMASH_POINTS))
	if gain > 0:
		_stage_smash += gain
		GlobalGame.ca_delivered += gain
		GlobalGame.score = GlobalGame.ca_delivered
		Ui.rising_text(self, "+%d" % gain, _to_screen(at + Vector2(0, -12)), Ui.COLOR_GOLD)
		_refresh_hud()


## Le mouton bondit, indemne ; le CA paie, rendu si la tournee est annulee
func _on_sheep_hit() -> void:
	var fine := mini(CityLife.SHEEP_FINE, GlobalGame.ca_delivered)
	GlobalGame.ca_delivered -= fine
	GlobalGame.score = GlobalGame.ca_delivered
	_stage_fines += fine
	GlobalAudio.play_sfx("bleat")
	Ui.rising_text(self, tr("CITY_SHEEP") % CityLife.SHEEP_FINE,
			_to_screen(_life.sheep_pos + Vector2(0, -16)), Ui.COLOR_RED)
	_refresh_hud()


## Tous les autres vehicules sont solides a la taille de leur carrosserie :
## la circulation, les vehicules encore gares au depot et ceux des parkings
func _collide_vehicles(vehicle: CityVehicle) -> void:
	for car in _traffic:
		var forward := Vector2.from_angle(car.rotation - PI / 2)
		if _collide_with(vehicle, car.position, car.rotation, car.half_size, forward * car.speed):
			car.wait = 1.0
			car.speed = 0.0
			if vehicle.take_crash():
				_on_crash(3.0)
	for other in _vehicles:
		if other == vehicle or other.state != CityVehicle.State.PARKED:
			continue
		if _collide_with(vehicle, other.position, other.heading + PI / 2, other.half_size, Vector2.ZERO) \
				and vehicle.take_crash():
			_on_crash(2.0)
	var car_half := body_half("car")
	for parked: Dictionary in _parked:
		if _collide_with(vehicle, parked["pos"], 0.0, car_half, Vector2.ZERO) and vehicle.take_crash():
			_on_crash(2.0)


## Ecarte le vehicule conduit de l'obstacle (carrosserie) ; vrai s'il rebondit
func _collide_with(vehicle: CityVehicle, at: Vector2, angle: float, half: Vector2, motion: Vector2) -> bool:
	var contact := _contact(vehicle, at, angle, half)
	if contact == Vector3.ZERO:
		return false
	var normal := Vector2(contact.x, contact.y)
	var closing := (motion - vehicle.motion()).dot(normal)
	vehicle.move_and_collide(normal * contact.z)
	return vehicle.rebound(normal, closing)


## Demi-largeur et demi-longueur de la carrosserie affichee, en px du monde
static func body_half(kind: String) -> Vector2:
	return Vector2(CityVehicle.body_of(kind).size) * CityVehicle.SPRITE_SCALE / 2.0


## Carrosserie vue du dessus : un rectangle aux coins coupes. angle : celui du
## sprite (0 = nez vers le haut)
static func body_outline(at: Vector2, angle: float, half: Vector2) -> PackedVector2Array:
	var c := BODY_CHAMFER
	var points := PackedVector2Array([
		Vector2(-half.x + c, -half.y), Vector2(half.x - c, -half.y),
		Vector2(half.x, -half.y + c), Vector2(half.x, half.y - c),
		Vector2(half.x - c, half.y), Vector2(-half.x + c, half.y),
		Vector2(-half.x, half.y - c), Vector2(-half.x, -half.y + c),
	])
	return Transform2D(angle, at) * points


## Recouvrement entre la carrosserie conduite et une autre (axes separateurs) :
## (normale vers le vehicule, profondeur), ou zero
func _contact(vehicle: CityVehicle, at: Vector2, angle: float, half: Vector2, gap := 0.0) -> Vector3:
	if vehicle.position.distance_to(at) >= vehicle.half_size.length() + half.length() + gap:
		return Vector3.ZERO
	var mine := body_outline(vehicle.position, vehicle.heading + PI / 2, vehicle.half_size)
	var theirs := body_outline(at, angle, half)
	var best := Vector3(0.0, 0.0, INF)
	for outline: PackedVector2Array in [mine, theirs]:
		for i in outline.size():
			var axis := (outline[(i + 1) % outline.size()] - outline[i]).orthogonal().normalized()
			var a := _span(mine, axis)
			var b := _span(theirs, axis)
			# Recul a faire le long de l'axe, dans un sens ou dans l'autre
			var forward := b.y - a.x + gap
			var back := a.y - b.x + gap
			if forward <= 0.0 or back <= 0.0:
				return Vector3.ZERO
			if minf(forward, back) < best.z:
				var normal := axis if forward < back else -axis
				best = Vector3(normal.x, normal.y, minf(forward, back))
	return best


## Projection d'un contour sur un axe : (min, max)
static func _span(points: PackedVector2Array, axis: Vector2) -> Vector2:
	var span := Vector2(INF, -INF)
	for point in points:
		var d := point.dot(axis)
		span = Vector2(minf(span.x, d), maxf(span.y, d))
	return span


## Le vehicule conduit, ou Gordon a pied, est devant cette voiture, tout pres
func blocks_car(car: TrafficCar) -> bool:
	# Meme le temps ecoule, le vehicule reste sur la chaussee tant qu'il n'est pas parti
	if _current < 0 or _vehicles[_current].state != CityVehicle.State.DRIVEN:
		return false
	var vehicle := _vehicles[_current]
	var forward := Vector2.from_angle(car.rotation - PI / 2)
	if _on_foot:
		var to_gordon := _gordon.position - car.position
		var ahead := to_gordon.dot(forward)
		if ahead > 0.0 and ahead < car.half_size.y + CityGordon.RADIUS + 8.0 \
				and absf(to_gordon.cross(forward)) < car.half_size.x + CityGordon.RADIUS:
			return true
	if (vehicle.position - car.position).dot(forward) <= 0.0:
		return false
	# A pied, l'ecart s'allonge dans le sens de la marche seulement : la voie
	# d'en face n'est pas genee
	var half := car.half_size
	if _on_foot:
		half.y += REAR_SPACE - TRAFFIC_GAP
	return _contact(vehicle, car.position, car.rotation, half, TRAFFIC_GAP) != Vector3.ZERO


func _on_crash(strength: float) -> void:
	if _current >= 0 and !_on_foot:
		var vehicle := _vehicles[_current]
		if vehicle.take_damage() > 0.0:
			_health_bar.fill_color = health_color(vehicle.health)
			_health_bar.set_value_animated(vehicle.health)
			damaged.emit()
			# Rien n'est detruit ici : on est au milieu des collisions
			if vehicle.health <= 0.0:
				_wreck_pending = true
	crashed.emit()
	if _current >= 0 and !_on_foot and _vehicles[_current].kind == "scooter":
		_fall_pending = true
	if GlobalFeel.shake_allowed():
		_zoom_kick = ZOOM_KICK
	GlobalAudio.play_sfx("player_hurt", 0.0, -7.0)
	_shake(strength)
	if strength >= BIG_CRASH:
		GlobalFeel.hitstop()
		GlobalFeel.rumble(0.6, 1.0, 0.25)
	else:
		GlobalFeel.rumble(0.4, 0.3, 0.12)


## Secousse de la camera, sans eclats ni bruit de choc
func _shake(strength: float) -> void:
	if !GlobalFeel.shake_allowed():
		return
	var tween := create_tween()
	for i in 6:
		tween.tween_property(_camera, "offset", Vector2(randf_range(-strength, strength), randf_range(-strength, strength) * 0.7), 0.04)
	tween.tween_property(_camera, "offset", Vector2.ZERO, 0.04)


func _clamp_view(focus: Vector2) -> Vector2:
	var half := VIEW / (2.0 * _camera.zoom.x)
	return focus.clamp(half, Vector2(WORLD_SIZE, WORLD_SIZE) - half)


## Position du monde en coordonnees d'ecran (HUD)
func _to_screen(pos: Vector2) -> Vector2:
	return (pos - _camera.position) * _camera.zoom.x + VIEW / 2.0


## Cadrage immediat (depart, vehicule suivant), sans travelling
func _snap_camera(focus: Vector2) -> void:
	_zoom = ZOOM
	_zoom_kick = 0.0
	_camera.zoom = Vector2(ZOOM, ZOOM)
	_camera.position = _clamp_view(focus)
	_camera.reset_physics_interpolation()


func _update_camera(delta: float) -> void:
	var vehicle := _vehicles[_current]
	var speed := 0.0 if _on_foot else vehicle.speed
	# Le zoom d'abord : les bords du monde en dependent
	_update_zoom(delta, speed)
	var focus := _player_pos() + Vector2.from_angle(vehicle.heading) * speed * LOOK_AHEAD
	var next := _camera.position.lerp(_clamp_view(focus), clampf(delta * 5.0, 0.0, 1.0))
	# Borne de nouveau : en prenant de la hauteur pres d'un bord, la vue depasserait
	_camera.position = _clamp_view(next)


func _update_zoom(delta: float, speed: float) -> void:
	var target := lerpf(ZOOM, ZOOM_FAR, clampf(absf(speed) / ZOOM_SPEED, 0.0, 1.0))
	var rate := ZOOM_OUT_RATE if target < _zoom else ZOOM_IN_RATE
	_zoom = lerpf(_zoom, target, 1.0 - exp(-rate * delta))
	_camera.zoom = Vector2.ONE * _zoom * (1.0 + _zoom_kick)
	_zoom_kick = move_toward(_zoom_kick, 0.0, ZOOM_KICK / ZOOM_KICK_TIME * delta)


# --- HUD --------------------------------------------------------------------------

func _refresh_hud() -> void:
	_ca_label.text = "%s %d" % [tr("HUD_REVENUE"), _stage_delivered]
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
	_time_label.add_theme_color_override("font_color", Ui.COLOR_RED if danger else Ui.COLOR_TEXT)
	# Clignote sous 10 s, comme les cartons
	_time_label.modulate.a = 0.35 if danger and fmod(_stage_time, 0.5) < 0.2 else 1.0


## Couleur de la jauge de vie : verte, orange, puis rouge
static func health_color(health: float) -> Color:
	if health <= HEALTH_LOW:
		return Ui.COLOR_RED
	return HEALTH_ORANGE if health <= HEALTH_WORN else HEALTH_GREEN


## La jauge clignote doucement quand le vehicule est au plus mal
func _update_health_hud() -> void:
	var low := _current >= 0 and _vehicles[_current].health <= HEALTH_LOW
	_health_bar.modulate.a = 0.45 if low and fmod(_stage_time, 0.8) < 0.3 else 1.0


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
