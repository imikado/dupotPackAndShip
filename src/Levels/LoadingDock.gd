extends Node2D

## Quai de chargement (step 2) : scene dediee au chargement des colis dans
## les vehicules. A gauche, la file FIFO des colis remplis au step 1 (tete
## de file en bas, seul le colis de tete est prenable, a portee + action).
## A droite, la colonne verticale des vehicules gares en vue de profil
## (vers la droite, cul vers l'allee) : ils entrent en marche arriere depuis
## la droite, un vehicule plein repart en avant vers la droite et le suivant
## de la flotte prend sa place.
## Gordon pousse le transpalette (3 colis) en marchant contre lui et charge
## chaque vehicule par son cote sud. La mini-carte montre en or clignotant
## la destination en ville du colis porte.

const SCREEN := Vector2(480, 270)
const WALL_H := 40.0
# File de colis (gauche) : tete en bas, les suivants empiles vers le haut ;
# au-dela de RACK_VISIBLE_MAX, un label "+N" compte les colis caches
const RACK_X := 60.0
const HEAD_Y := 234.0
# Pas de 14 px (numeros masques) : la pile reste lisible et loin de l'aide
const RACK_STEP := 14.0
const RACK_VISIBLE_MAX := 8
const RACK_REACH := 26.0
# Rectangle de la file : le transpalette ne la traverse pas
const RACK_RECT := Rect2(RACK_X - 12.0, HEAD_Y - RACK_VISIBLE_MAX * RACK_STEP - 11.0, 24.0, RACK_VISIBLE_MAX * RACK_STEP + 22.0)
# Colonne de vehicules (droite) : gares du haut vers le bas en vue de
# profil, entree en marche arriere depuis la droite de l'ecran ;
# position = les pieds (ground) du vehicule
const COLUMN_X := 430.0
const COL_GAP := 24.0
const COL_TOP := 70.0
# Laisse la bande de l'aide en bas (y 256-268)
const COL_BOTTOM := 248.0
# Transpalette et portees des interactions
const PALLET_START := Vector2(240, 160)
const PALLET_REACH := 26.0
const VEHICLE_REACH := 34.0
const PALLET_TO_VEHICLE := 44.0

# Noeuds de LoadingDock.tscn
@onready var _gordon: Gordon = %Gordon
@onready var _marker: Sprite2D = %Marker
@onready var _world: Node2D = %World
@onready var _hud_root: Control = %HudRoot
@onready var _score_label: Label = %ScoreLabel
@onready var _level_label: Label = %LevelLabel
@onready var _timer_label: Label = %TimerLabel
@onready var _hint: Label = %Hint
@onready var _pause_panel: VBoxContainer = %Column
@onready var _resume_button: Button = %ResumeButton

# File FIFO des colis du quai (index 0 = tete de file, en bas)
var _dock: Array[Box] = []
# Vehicules gares et types de la flotte pas encore entres
var _parked: Array[Vehicle] = []
var _queue: Array[String] = []
# Ordonnee des pieds (ground) de chaque vehicule gare : les tweens d'entree
# et de sortie animent position.y, le calcul de la colonne reste exact
var _grounds := {}
var _pallet: PalletJack = null
var _minimap: MiniMap = null
var _carried_box: Box = null
var _playing := false
var _stage_time := 0.0
var _timer_danger := false
# Label "+N" au-dessus du rack (colis caches)
var _rack_label: Label = null
# Bannieres en file : une a la fois
var _banner_queue: Array = []
var _banner_showing := false


func _ready() -> void:
	# Les colis complets transferes par Warehouse (noeuds deja detaches de
	# leur ancien parent) rejoignent la file du rack
	for transferred in GlobalGame.dock_boxes:
		# tri en Y : Gordon passe devant / derriere la file selon son ordonnee
		_world.add_child(transferred)
		_dock.append(transferred)
	GlobalGame.dock_boxes = []
	for i in _dock.size():
		var box := _dock[i]
		box.position = _rack_slot(i)
		box.set_number_visible(false)
	_refresh_rack()
	_refresh_hint()
	# Fleche de cible (comme au step 1) : colis de tete, transpalette ou vehicule
	var bob := _marker.create_tween().set_loops()
	bob.tween_property(_marker, "offset:y", -2.0, 0.25).set_trans(Tween.TRANS_SINE)
	bob.tween_property(_marker, "offset:y", 1.0, 0.25).set_trans(Tween.TRANS_SINE)
	_gordon.frozen = true
	# pas de dash au quai : l'aide des touches ne le mentionne pas
	_gordon.dash_enabled = false
	# L'aide des touches suit le peripherique utilise (BUG-08)
	GlobalInput.device_changed.connect(_refresh_hint)
	_refresh_hud()
	_setup_pause()
	GlobalAudio.play_music("level")
	# Garde-fou : la flotte est normalement choisie avant le changement de
	# scene ; sinon on ouvre le selecteur ici
	if GlobalGame.fleet.is_empty():
		var picker := FleetPicker.new()
		picker.box_count = _dock.size()
		picker.confirmed.connect(_on_fleet_chosen)
		add_child(picker)
		picker.open()
	else:
		_begin()


func _on_fleet_chosen(fleet: Array[String]) -> void:
	GlobalGame.fleet = fleet
	_begin()


## Demarrage du stage : banniere, minuteur, transpalette, mini-carte et
## premiers vehicules de la flotte
func _begin() -> void:
	_gordon.frozen = true
	_banner("STAGE_LOAD", "STAGE_LOAD_SUB", Ui.COLOR_GOLD)
	await _wait(0.6)
	_playing = true
	_gordon.frozen = false
	_stage_time = GlobalGame.get_step_time()
	_update_stage_timer()
	_pallet = PalletJack.create()
	_pallet.position = PALLET_START
	_world.add_child(_pallet)
	# egalite de tri en Y : Gordon reste devant le transpalette
	_world.move_child(_pallet, _gordon.get_index())
	_minimap = MiniMap.new()
	_minimap.position = Vector2(6, 52)
	_hud_root.add_child(_minimap)
	# Mini-carte « memoire » : la file n'est pas montree (on joue sur la memoire), mais l'adresse du colis porte clignote en or tant qu'on le porte
	_queue = GlobalGame.fleet.duplicate()
	_enter_next()


# Quitter en cours de partie : la musique reprend son volume et le score est garde
func _quit_to_menu() -> void:
	GlobalAudio.duck_music(false)
	if _playing:
		GlobalGame.save_score()
	GlobalTransition.change_scene("res://src/UI/Screens/Menu.tscn")


func _setup_pause() -> void:
	Ui.register_overlay(_pause_panel)
	%PauseListener.toggled.connect(_on_pause_toggled)
	for b: Button in [_resume_button, %MenuButton]:
		Ui.smooth_button(b)
	_resume_button.pressed.connect(_set_paused.bind(false))
	%MenuButton.pressed.connect(_quit_to_menu)
	%Version.text = Ui.version_text()


func _on_pause_toggled() -> void:
	if _playing or get_tree().paused:
		_set_paused(!get_tree().paused)


func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	Ui.show_overlay(_pause_panel, paused)
	GlobalAudio.duck_music(paused)
	GlobalAudio.play_sfx("pause")


# Attente liee a la scene : si on la quitte, elle s'arrete avec elle
func _wait(seconds: float) -> void:
	var tween := create_tween()
	tween.tween_interval(seconds)
	await tween.finished


func _process(delta: float) -> void:
	if !_playing:
		return
	_update_load(delta)


func _unhandled_input(event: InputEvent) -> void:
	if !_playing or get_tree().paused:
		return
	if event.is_action_pressed("action"):
		get_viewport().set_input_as_handled()
		_interact()


# --- boucle du stage ------------------------------------------------------------------

func _update_load(delta: float) -> void:
	_stage_time -= delta
	_update_stage_timer()
	_update_pallet_push(delta)
	_update_carried_box()
	# Un vehicule sorti peut laisser la place au suivant de la flotte
	_enter_next()
	_update_marker()
	# Minuteur a zero ou plus rien a charger : le stage se termine
	if _stage_time <= 0.0 or (_dock.is_empty() and _carried_box == null and (_pallet == null or _pallet.is_empty())):
		_end_load_stage()


func _update_stage_timer() -> void:
	var total := maxi(0, int(ceil(_stage_time)))
	_timer_label.text = "%d:%02d" % [total / 60, total % 60]
	# Dernieres secondes : le minuteur vire au rouge
	var danger := total <= 10
	if danger != _timer_danger:
		_timer_danger = danger
		_timer_label.add_theme_color_override("font_color", Ui.COLOR_RED if danger else Ui.COLOR_GOLD)
		if danger:
			Ui.pop(_timer_label, 1.4, 0.3)


## Gordon pousse le transpalette en marchant contre lui
func _update_pallet_push(delta: float) -> void:
	if _pallet == null:
		return
	var d := _pallet.position - _gordon.position
	var dist := d.length()
	if dist > 20.0 or dist < 0.01:
		return
	var move := _gordon.velocity * delta
	if move.length() > 0.001 and (d / dist).dot(move.normalized()) > 0.2:
		var next := _clamp_pallet(_pallet.position + move)
		if !_pallet_blocked(next):
			_pallet.position = next
			_pallet._refresh_stack()
	if dist < 14.0:
		var snap := _clamp_pallet(_gordon.position + d / dist * 14.0)
		if !_pallet_blocked(snap):
			_pallet.position = snap
			_pallet._refresh_stack()


func _clamp_pallet(pos: Vector2) -> Vector2:
	return Vector2(clampf(pos.x, 16.0, SCREEN.x - 16.0), clampf(pos.y, WALL_H + 16.0, 246.0))


## Le transpalette ne traverse pas les vehicules gares (rectangle du sprite)
func _pallet_blocked(pos: Vector2) -> bool:
	var pallet_rect := Rect2(pos + Vector2(-12, -20), Vector2(24, 20))
	for vehicle in _parked:
		var w := vehicle.get_width()
		var h := _vehicle_height(vehicle.kind)
		var vehicle_rect := Rect2(vehicle.position + Vector2(-w / 2.0, -h), Vector2(w, h)).grow(-2.0)
		if pallet_rect.intersects(vehicle_rect):
			return true
	if pallet_rect.intersects(RACK_RECT):
		return true
	return false


## Le colis porte suit Gordon au-dessus de la tete
func _update_carried_box() -> void:
	if _carried_box == null:
		return
	# Au-dessus de la tete (le colis fait 24x24 : centre a -38)
	_carried_box.position = _gordon.position + Vector2(0, -38)


# --- rack de colis (gauche) ------------------------------------------------------------------

## Emplacement du colis i de la file : la tete (i = 0) est en bas
func _rack_slot(i: int) -> Vector2:
	return Vector2(RACK_X, HEAD_Y - i * RACK_STEP)


## Visibilite des colis de la file et label "+N" pour les colis caches
func _refresh_rack() -> void:
	for i in _dock.size():
		var box := _dock[i]
		box.visible = i < RACK_VISIBLE_MAX
		# le tri en Y du monde place deja la tete de file (la plus basse) devant
	var extra := _dock.size() - RACK_VISIBLE_MAX
	if extra > 0:
		if _rack_label == null:
			_rack_label = Ui.label("", 8, Ui.COLOR_DIM)
			_rack_label.z_index = 30
			add_child(_rack_label)
		_rack_label.text = "+%d" % extra
		_rack_label.reset_size()
		_rack_label.position = Vector2(
			clampf(RACK_X - _rack_label.size.x / 2.0, 2.0, SCREEN.x - _rack_label.size.x - 2.0),
			HEAD_Y - RACK_VISIBLE_MAX * RACK_STEP - 8.0)
		_rack_label.visible = true
	elif _rack_label != null:
		_rack_label.visible = false


## Prend le colis de tete : son adresse s'allume sur la mini-carte et les
## colis suivants descendent d'un cran
func _take_head_box() -> void:
	if _dock.is_empty():
		return
	var box: Box = _dock.pop_front()
	_carried_box = box
	box.visible = true
	if _minimap:
		_minimap.carried = box
	GlobalAudio.play_sfx("pickup_key", 0.05)
	Ui.pop(box, 1.3)
	for i in _dock.size():
		var following := _dock[i]
		var tween := following.create_tween()
		tween.tween_property(following, "position", _rack_slot(i), 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_refresh_rack()


# --- colonne de vehicules (droite) ------------------------------------------------------------------

## Texture de profil d'un type de vehicule (sprite gare au quai)
func _vehicle_texture(kind: String) -> Texture2D:
	return load("res://src/Actors/Props/Vehicle/vehicle-%s-side.png" % kind)


## Hauteur du sprite d'un type de vehicule
func _vehicle_height(kind: String) -> float:
	return _vehicle_texture(kind).get_size().y


## Ordonnee du prochain vehicule a garer (pieds de la colonne)
func _column_cursor() -> float:
	if _parked.is_empty():
		return COL_TOP
	var last: Vehicle = _parked[-1]
	return float(_grounds[last]) + COL_GAP


## Fait entrer depuis la droite autant de vehicules de la flotte que la
## colonne peut en garer (sans depasser COL_BOTTOM)
func _enter_next() -> void:
	while !_queue.is_empty():
		var kind: String = _queue[0]
		var ground := _column_cursor() + _vehicle_height(kind)
		if ground > COL_BOTTOM:
			break
		# Transpalette gare sur la place : le vehicule attend qu'il bouge
		if _pallet_blocks_spot(COLUMN_X, ground, kind):
			break
		_queue.pop_front()
		var vehicle := Vehicle.create()
		vehicle.setup(kind)
		_world.add_child(vehicle)
		_parked.append(vehicle)
		_grounds[vehicle] = ground
		# Entree en marche arriere : le vehicule recule depuis hors ecran
		# jusqu'a sa place, cul vers l'allee de chargement ; collision coupee
		# pendant le trajet pour ne pas bloquer Gordon
		vehicle.position = Vector2(SCREEN.x + _vehicle_texture(kind).get_size().x / 2.0 + 4.0, ground)
		vehicle.set_solid(false)
		var tween := vehicle.create_tween()
		tween.tween_property(vehicle, "position:x", COLUMN_X, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_callback(vehicle.set_solid.bind(true))


## Le transpalette occupe-t-il la place du futur vehicule (rectangle du sprite) ?
func _pallet_blocks_spot(x: float, ground: float, kind: String) -> bool:
	if _pallet == null:
		return false
	var h := _vehicle_height(kind)
	var w := _vehicle_texture(kind).get_size().x
	var pallet_rect := Rect2(_pallet.position + Vector2(-12, -20), Vector2(24, 20))
	var vehicle_rect := Rect2(Vector2(x - w / 2.0, ground - h), Vector2(w, h))
	return pallet_rect.intersects(vehicle_rect)


## Recale la colonne apres un depart : chaque vehicule gare reprend sa
## place du haut vers le bas
func _relayout_column() -> void:
	var cursor := COL_TOP
	for vehicle in _parked:
		var ground := cursor + _vehicle_height(vehicle.kind)
		cursor = ground + COL_GAP
		_grounds[vehicle] = ground
		if absf(vehicle.position.y - ground) > 0.5:
			var tween := vehicle.create_tween()
			tween.tween_property(vehicle, "position:y", ground, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Vehicule gare dont les pieds de Gordon sont assez proches pour charger ;
## chargement par le cote sud (allee), jamais en chevauchant le sprite (les
## vehicules encore en train d'entrer sont ignores)
func _vehicle_near(feet: Vector2) -> Vehicle:
	for vehicle in _parked:
		if absf(vehicle.position.x - COLUMN_X) > 2.0:
			continue
		var half := vehicle.get_width() / 2.0 + 8.0
		if abs(feet.x - vehicle.position.x) < half and feet.y > vehicle.position.y + 2.0 and feet.y < vehicle.position.y + VEHICLE_REACH:
			return vehicle
	return null


## Le vehicule est plein : son CA et ses colis partent en ville (step 3),
## il roule vers l'avant et sort par la droite, liberant la place pour la
## suite de la flotte
func _depart(vehicle: Vehicle) -> void:
	_parked.erase(vehicle)
	_grounds.erase(vehicle)
	_record_delivery(vehicle)
	for box in vehicle.loaded:
		box.queue_free()
	vehicle.loaded.clear()
	vehicle.depart_right()
	_relayout_column()
	_enter_next()


## Compte le CA du vehicule et memorise ses colis (ca + adresse) pour la
## livraison en ville
func _record_delivery(vehicle: Vehicle) -> void:
	GlobalGame.ca_trucked += vehicle.ca_loaded()
	var boxes: Array = []
	for box in vehicle.loaded:
		boxes.append({"ca": box.ca, "address": box.address})
	GlobalGame.delivery_fleet.append({"kind": vehicle.kind, "boxes": boxes})


# --- interactions ------------------------------------------------------------------

func _interact() -> void:
	var vehicle := _vehicle_near(_gordon.position)
	var near_pallet := _pallet != null and _pallet.position.distance_to(_gordon.position) < PALLET_REACH
	if _carried_box != null:
		# Vehicule et transpalette a portee : le plus proche de Gordon gagne
		var use_vehicle := vehicle != null
		if use_vehicle and near_pallet:
			use_vehicle = _gordon.position.distance_to(vehicle.position) <= _gordon.position.distance_to(_pallet.position)
		if use_vehicle:
			if vehicle.load_box(_carried_box):
				var ca: int = vehicle.loaded[-1].ca
				_carried_box = null
				if _minimap:
					_minimap.carried = null
				_ca_truck_feedback(vehicle, ca)
				if vehicle.is_full():
					_depart(vehicle)
			else:
				_refuse("GAME_TRUCK_FULL", vehicle.position + Vector2(0, -50))
			return
		if near_pallet:
			if _pallet.add_box(_carried_box):
				_carried_box = null
				if _minimap:
					_minimap.carried = null
				GlobalAudio.play_sfx("action")
			else:
				_refuse("GAME_PALLET_FULL", _gordon.position + Vector2(0, -30))
		return
	# Mains libres : le transpalette plein se vide dans le vehicule gare a
	# cote, sinon on prend le colis de tete du rack
	if vehicle != null and _pallet != null and !_pallet.is_empty() and _pallet.position.distance_to(vehicle.position) < PALLET_TO_VEHICLE:
		var before := vehicle.ca_loaded()
		if _pallet.unload_into(vehicle) > 0:
			_ca_truck_feedback(vehicle, vehicle.ca_loaded() - before)
			if vehicle.is_full():
				_depart(vehicle)
		else:
			_refuse("GAME_TRUCK_FULL", vehicle.position + Vector2(0, -50))
		return
	if !_dock.is_empty() and _dock[0].position.distance_to(_gordon.position) < RACK_REACH:
		_take_head_box()


func _ca_truck_feedback(vehicle: Vehicle, ca: int) -> void:
	GlobalAudio.play_sfx("pickup_life", 0.0, -6.0)
	Ui.rising_text(self, "+%d" % ca, vehicle.position + Vector2(0, -_vehicle_height(vehicle.kind) - 10.0), Ui.COLOR_GOLD)


func _refuse(text: String, pos: Vector2) -> void:
	GlobalAudio.play_sfx("empty")
	_float_text(text, pos, Ui.COLOR_RED)


# --- fin de stage ------------------------------------------------------------------

## Fin du stage de chargement : les colis pas charges sont perdus, le CA des
## vehicules encore gares est compte, puis le bilan du step 2 s'affiche
func _end_load_stage() -> void:
	_playing = false
	_gordon.frozen = true
	_marker.visible = false
	_stage_time = 0.0
	_update_stage_timer()
	var lost := 0
	for box in _dock.duplicate():
		lost += 1
		box.leave()
	_dock.clear()
	if _pallet != null:
		for box in _pallet.boxes.duplicate():
			lost += 1
			box.leave()
		_pallet.boxes.clear()
	if _carried_box != null:
		lost += 1
		_carried_box.leave()
		_carried_box = null
	if _minimap:
		_minimap.boxes = []
		_minimap.carried = null
	_refresh_rack()
	# Les vehicules encore gares partent aussi en ville
	for vehicle in _parked:
		_record_delivery(vehicle)
	var summary := StageSummary.new("SUMMARY_TITLE_2", _summary_rows(lost))
	summary.confirmed.connect(_next_cycle)
	add_child(summary)
	summary.open()


## Lignes du bilan : le CA en entonnoir (commandes -> colis -> camions)
## et les colis perdus pendant le stage
func _summary_rows(lost: int) -> Array:
	var rows: Array = [["SUMMARY_CA_ORDERS", GlobalGame.ca_orders], ["SUMMARY_CA_BOXED", GlobalGame.ca_boxed], ["SUMMARY_CA_TRUCKED", GlobalGame.ca_trucked]]
	if lost > 0:
		rows.append(["SUMMARY_LOST_BOXES", lost])
	return rows


## Bilan valide : la flotte part livrer en ville (step 3). C'est City qui
## compte le CA livre, fait passer au niveau suivant et revient a
## l'entrepot (pas de changement de scene en mode test)
func _next_cycle() -> void:
	GlobalAudio.play_sfx("level_complete")
	_refresh_hud()
	if GlobalGame.test_mode:
		return
	GlobalTransition.change_scene("res://src/Levels/City.tscn")


# --- feedbacks --------------------------------------------------------------------

## Fleche au-dessus de la cible de l'action : colis de tete, transpalette ou
## vehicule (blanche / doree si possible, rouge sinon)
func _update_marker() -> void:
	var vehicle := _vehicle_near(_gordon.position)
	var near_pallet := _pallet != null and _pallet.position.distance_to(_gordon.position) < PALLET_REACH
	var pos := Vector2.ZERO
	var can := true
	var show := false
	if _carried_box != null:
		var use_vehicle := vehicle != null
		if use_vehicle and near_pallet:
			use_vehicle = _gordon.position.distance_to(vehicle.position) <= _gordon.position.distance_to(_pallet.position)
		if use_vehicle:
			show = true
			can = !vehicle.is_full()
			pos = _vehicle_marker_pos(vehicle)
		elif near_pallet:
			show = true
			can = !_pallet.is_full()
			pos = _pallet.position + Vector2(0, -30)
	elif vehicle != null and _pallet != null and !_pallet.is_empty() and _pallet.position.distance_to(vehicle.position) < PALLET_TO_VEHICLE:
		show = true
		can = !vehicle.is_full()
		pos = _vehicle_marker_pos(vehicle)
	elif !_dock.is_empty() and _dock[0].position.distance_to(_gordon.position) < RACK_REACH:
		show = true
		pos = _dock[0].position + Vector2(0, -22)
	_marker.visible = show
	if show:
		_marker.position = pos
		_marker.modulate = Color.WHITE if can else Color(1, 0.35, 0.35)


func _vehicle_marker_pos(vehicle: Vehicle) -> Vector2:
	var p := vehicle.position + Vector2(0, -_vehicle_height(vehicle.kind) - 28.0)
	return Vector2(p.x, maxf(p.y, 54.0))


func _refresh_hud() -> void:
	_score_label.text = str(GlobalGame.score)
	_level_label.text = str(GlobalGame.level)


# Aide des touches du quai (pas de dash ni de lancer ici), synchronisee avec
# le peripherique utilise (BUG-08) ; parametre optionnel car connecte a
# GlobalInput.device_changed(device)
func _refresh_hint(_device := -1) -> void:
	var text := GlobalInput.stage2_hint_text()
	if text != _hint.text:
		_hint.text = text


func _float_text(text: String, pos: Vector2, color: Color) -> void:
	var l := Ui.label(text, 8, color)
	l.add_theme_color_override("font_shadow_color", Ui.COLOR_DARK)
	l.z_index = 30
	add_child(l)
	l.reset_size()
	# reste dans l'ecran meme pres des bords
	l.position = Vector2(clampf(pos.x - l.size.x / 2, 2.0, SCREEN.x - l.size.x - 2.0), pos.y)
	var tween := l.create_tween()
	tween.tween_property(l, "position:y", pos.y - 14, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(l, "modulate:a", 0.0, 0.3).set_delay(0.5)
	tween.tween_callback(l.queue_free)


func _banner(text: String, subtitle: String, color: Color, size := 24) -> void:
	_banner_queue.append([text, subtitle, color, size])
	if !_banner_showing:
		_next_banner()


func _next_banner() -> void:
	if _banner_queue.is_empty():
		_banner_showing = false
		return
	_banner_showing = true
	var args: Array = _banner_queue.pop_front()
	_show_banner(args[0], args[1], args[2], args[3])


func _show_banner(text: String, subtitle: String, color: Color, size: int) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 15
	add_child(layer)
	var column := VBoxContainer.new()
	column.size = Vector2(SCREEN.x, 60)
	column.position = Vector2(0, 80)
	column.pivot_offset = Vector2(SCREEN.x / 2, 30)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	layer.add_child(column)
	var title := Ui.title(text, size, color)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	if subtitle != "":
		var sub := Ui.title(subtitle, 8, Ui.COLOR_TEXT)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(sub)
	column.scale = Vector2(2, 2)
	column.modulate.a = 0.0
	var tween := layer.create_tween()
	tween.tween_property(column, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(column, "modulate:a", 1.0, 0.15)
	tween.tween_interval(1.4)
	tween.tween_property(column, "modulate:a", 0.0, 0.3)
	tween.tween_callback(layer.queue_free)
	tween.tween_callback(_next_banner)
