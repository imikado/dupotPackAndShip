extends SceneTree
# Pilote automatique pour enregistrer le GIF de demo et les captures
# (voir tools/capture/capture.sh).
#
# Lance par Godot en mode Movie Maker (--write-movie, temps fixe) : chaque image
# est enregistree, la partie est reproductible (graine fixe). Les moments
# marquants sont notes dans <dossier>/marks.txt (« nom numero_d_image »), que
# capture.sh relit pour choisir les captures et les extraits du GIF.
#
# Storyboard : menu, ecran TOUCHES, step 1 joue par le bot, bilan du step 1,
# composition de flotte (FleetPicker), step 2 au quai (LoadingDock : file de
# colis, transpalette, colonne de vehicules), bilan anime du step 2, step 3 en
# ville (ordre de conduite, livraisons, changement de vehicule) et son bilan.
#
# Usage : godot --path . --fixed-fps 30 --write-movie <dossier>/f.png \
#             -s tools/capture/capture.gd -- <dossier>

# Storyboard (secondes)
const MENU_TIME := 3.0
const CONTROLS_TIME := 2.5
# Duree d'un stage pour la demo (GlobalGame.step_minutes, sans toucher aux
# reglages enregistres) : le step 1 se termine tout seul par son minuteur
const STEP_MINUTES := 1
# Le mouton vient dormir dans une allee (evenement force pour la demo)
const SHEEP_TIME := 12.0
# Bilan du step 1 laisse ouvert, puis flotte composee vehicule par vehicule
const SUMMARY1_TIME := 1.2
const FLEET_SHOW_TIME := 0.8
const FLEET_ADD_DELAY := 0.6
const FLEET_CONFIRM_DELAY := 1.0
# Bilan anime du step 2 (compteurs CA) laisse ouvert plus longtemps
const SUMMARY2_TIME := 2.2
const SUMMARY2_LINGER := 0.8
# Step 3 : ordre de conduite (le vehicule le moins charge passe en premier,
# pour voir vite un changement de vehicule), conduite vers les vrais clients,
# puis bilan
const CITY_ORDER_DELAY := 0.9
const CITY_ORDER_STEP := 0.35
const CITY_DRIVE_TIME := 32.0
const SUMMARY3_TIME := 3.0
# Step 2 : 3 colis poses sur le transpalette puis vides dans un vehicule,
# le reste de la file charge a la main
const PALLET_DEMO_BOXES := 3
const FLEET_DEMO := ["truck_big", "truck_med", "car", "scooter"]

const SCORES_PATH := "user://scores.cfg"

# Repere de l'entrepot (voir Warehouse.gd)
const CORRIDORS := [140.0, 260.0, 380.0]
const ROW2_TOP := 158.0
const STAND_ROW1 := 107.0
const STAND_ROW2 := 186.0
const STAND_BOX := 204.0
const ARRIVE := 4.0
const DASH_MIN := 120.0
# Allees libres de toute etagere (y des pieds de Gordon), par bande
const BAND1_SAFE := Vector2(104.0, 150.0)
const BAND2_SAFE := Vector2(184.0, 208.0)
# Un produit sur THROW_EVERY est lance depuis l'allee du haut
const THROW_EVERY := 3

var GlobalGame
var GlobalTransition

var _out := ""
var _frame := 0
var _time := 0.0
var _step := 0
var _marks := {}
var _scores_backup: PackedByteArray = []
var _had_scores := false

# Etat du pilote
var _game: Node = null
var _goal := Vector2.ZERO
var _goal_kind := ""
var _goal_ref: Object = null
var _path: Array = []
var _leg_dashed := false
var _cooldown := 0.0
var _pressed := {}
var _deliveries := 0
var _throw_plan := false
var _throw_phase := 0
var _throw_hold := 0.0
var _stuck_time := 0.0
var _last_pos := Vector2.ZERO
var _sheep_sent := false

# Etat des segments apres le step 1
var _phase_time := 0.0
var _last_summary: Object = null
var _summary_confirmed := false
var _city_path: Array[Vector2] = []
var _city_target := {}
var _city_vehicle := -1
var _city_left := 0
var _city_stuck := 0.0
var _city_reverse := 0.0
var _city_wait := 0.0
var _fleet_added := 0
var _dock_scene: Node = null
var _dock_phase := 0
var _dock_pallet_count := 0
var _dock_depart_seen := false
var _dock_cooldown := 0.0
var _dock_start_time := 0.0


func _initialize() -> void:
	GlobalGame = root.get_node("GlobalGame")
	GlobalTransition = root.get_node("GlobalTransition")
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else OS.get_user_data_dir().path_join("capture")
	DirAccess.make_dir_recursive_absolute(_out)
	seed(20261129)
	# La partie de demo ne doit pas entrer dans les meilleurs scores
	_had_scores = FileAccess.file_exists(SCORES_PATH)
	if _had_scores:
		_scores_backup = FileAccess.get_file_as_bytes(SCORES_PATH)
	# Demo en anglais, difficulte DIFFICILE pour voir vite les niveaux
	# (sans toucher aux reglages enregistres)
	_setup.call_deferred()
	change_scene_to_file("res://src/UI/Screens/Menu.tscn")


func _setup() -> void:
	GlobalGame.language = "en"
	TranslationServer.set_locale("en")
	GlobalGame.difficulty = GlobalGame.Difficulty.HARD
	# Stages courts pour la demo : affectation directe (set_step_minutes
	# ecrirait le settings.cfg du joueur)
	GlobalGame.step_minutes = STEP_MINUTES


func _mark(name: String) -> void:
	if !_marks.has(name):
		_marks[name] = _frame


func _process(delta: float) -> bool:
	_frame += 1
	_time += delta
	match _step:
		0:
			_capture_menu()
		1:
			_capture_controls()
		2:
			_goto_warehouse()
		3:
			_capture_step1(delta)
		4:
			_capture_summary(delta, 1)
		5:
			_capture_fleet(delta)
		6:
			_goto_dock(delta)
		7:
			_capture_step2(delta)
		8:
			_capture_summary(delta, 2)
		9:
			_capture_step3(delta)
	return false


# --- segments du storyboard ---------------------------------------------------------

func _capture_menu() -> void:
	if _time >= MENU_TIME * 0.7:
		_mark("menu")
	if _time >= MENU_TIME:
		_step = 1
		_phase_time = 0.0
		current_scene._show_controls()


func _capture_controls() -> void:
	if _time >= MENU_TIME + CONTROLS_TIME * 0.6:
		_mark("controls")
	if _time >= MENU_TIME + CONTROLS_TIME:
		_step = 2
		_phase_time = 0.0
		_mark("game_begin")
		GlobalTransition.change_scene("res://src/Levels/Warehouse.tscn")


func _goto_warehouse() -> void:
	if current_scene and current_scene.has_method("_spawn_order"):
		_game = current_scene
		_step = 3
		_phase_time = 0.0


## Step 1 : le bot existant joue jusqu'a la fin du stage (minuteur), puis le
## bilan s'ouvre : on le repere et on passe au segment suivant
func _capture_step1(delta: float) -> void:
	if !is_instance_valid(_game) or current_scene != _game:
		_finish()
		return
	var summary = _find_script_child(_game, "StageSummary.gd")
	if summary:
		_mark("game_end")
		_mark("summary_1")
		_last_summary = summary
		_release_all()
		_step = 4
		_phase_time = 0.0
		return
	_drive(delta)
	# Garde-fou : si le stage ne se termine jamais, on force son bilan
	if _time >= MENU_TIME + CONTROLS_TIME + STEP_MINUTES * 60.0 + 30.0:
		_game._end_fill_stage()


## Bilan de fin de stage : laisse ouvert (compteurs animes) puis valide par
## appel direct (la touche « action » serait aussi avalee par le FleetPicker)
func _capture_summary(delta: float, step: int) -> void:
	_phase_time += delta
	var wait := SUMMARY1_TIME if step == 1 else SUMMARY2_TIME
	if !_summary_confirmed and _phase_time >= wait:
		_summary_confirmed = true
		if is_instance_valid(_last_summary):
			_last_summary.confirm()
	if step == 1:
		if _summary_confirmed:
			_summary_confirmed = false
			_step = 5
			_phase_time = 0.0
			_fleet_added = 0
		return
	# Sans colis charge la ville affiche directement son bilan : on s'arrete la
	if _phase_time >= wait + SUMMARY2_LINGER:
		if current_scene and current_scene.has_method("start_stage"):
			_summary_confirmed = false
			_step = 9
			_phase_time = 0.0
		elif _phase_time > wait + 10.0 or root.get_node("GlobalGame").delivery_fleet.is_empty():
			_mark("cycle_end")
			_finish()


## Step 3 : ecran de l'ordre de conduite, tournee chez les clients, bilan
func _capture_step3(delta: float) -> void:
	_phase_time += delta
	var city = current_scene
	if city == null or !city.has_method("start_stage"):
		_finish()
		return
	if city._ended:
		_release_all()
		_mark("summary_3")
		_city_wait += delta
		if _city_wait >= SUMMARY3_TIME:
			_mark("cycle_end")
			_finish()
		return
	if !city._started:
		_order_city(city)
		return
	if _phase_time >= CITY_DRIVE_TIME:
		city._end_stage()
		return
	_drive_city(city, delta)


## Ordre de passage montre a l'ecran : le vehicule le moins charge est pris
## puis remonte en tete, et la tournee demarre
func _order_city(city) -> void:
	var picker = city._picker
	if !is_instance_valid(picker):
		return
	if _phase_time >= 0.5:
		_mark("city_order")
	if _phase_time < CITY_ORDER_DELAY:
		return
	_phase_time -= CITY_ORDER_STEP
	var order: Array = picker.order
	var best := 0
	for i in order.size():
		if picker.vehicles[order[i]].count < picker.vehicles[order[best]].count:
			best = i
	if picker.held:
		if picker.cursor > 0:
			picker.move(-1)
		else:
			picker.activate()
			_city_wait = 1.0  # ordre pret : on demarre au prochain pas
	elif _city_wait > 0.0 or best == 0:
		_city_wait = 0.0
		picker.confirm()
		_phase_time = 0.0
	elif picker.cursor != best:
		picker.move(signi(best - picker.cursor))
	else:
		picker.activate()


## Conduit vers le client le plus proche du vehicule en cours, par les rues
func _drive_city(city, delta: float) -> void:
	var vehicle = city._vehicles[city._current]
	var left: int = vehicle.boxes.size()
	if city._current != _city_vehicle:
		if _city_vehicle >= 0:
			_mark("next_vehicle")
		_city_vehicle = city._current
		_city_left = left
		_city_path.clear()
	elif left < _city_left:
		_mark("delivery")
		_city_left = left
	if _phase_time >= 3.0:
		_mark("city")
	if _city_path.is_empty() or _city_target.done:
		_plan_city(city, vehicle)
		if _city_path.is_empty():
			return
	var to: Vector2 = _city_path[0] - vehicle.position
	if to.length() < (26.0 if _city_path.size() > 1 else 6.0):
		_city_path.pop_front()
		return
	var turn := wrapf(to.angle() - vehicle.heading, -PI, PI)
	# Coince contre un mur ou une voiture : petite marche arriere
	_city_stuck = _city_stuck + delta if absf(vehicle.speed) < 8.0 else 0.0
	if _city_stuck > 0.8:
		_city_stuck = 0.0
		_city_reverse = 0.6
	_city_reverse = maxf(0.0, _city_reverse - delta)
	if _city_reverse > 0.0:
		_press("move_up", false)
		_press("move_down", true)
		_press("move_left", turn > 0.0)
		_press("move_right", turn <= 0.0)
		return
	_press("move_down", false)
	_press("move_left", turn < -0.08)
	_press("move_right", turn > 0.08)
	# Ralentit dans les virages et a l'approche du point vise
	var limit := 30.0 if absf(turn) > 0.4 else clampf(to.length() * 1.6, 45.0, 120.0)
	_press("move_up", vehicle.speed < limit)


## Trajet dans les rues : carrefour le plus proche, puis une ligne droite par
## axe jusqu'au carrefour du client, puis le bord de rue devant sa porte
func _plan_city(city, vehicle) -> void:
	_city_path.clear()
	var best := INF
	for c in city._customers:
		if c.done or c.vehicle != city._current:
			continue
		var d: float = vehicle.position.distance_to(c.pos)
		if d < best:
			best = d
			_city_target = c
	if best == INF:
		return
	var here: Vector2 = (vehicle.position - Vector2.ONE * city.MARGIN) / city.CELL
	var from := Vector2i(clampi(roundi(here.x), 0, city.GRID - 1), clampi(roundi(here.y), 0, city.GRID - 1))
	# Au depart du depot : d'abord rejoindre la rue du bas
	if vehicle.position.distance_to(city.DEPOT) < city.DEPOT_REACH:
		_city_path.append(Vector2(city.DEPOT.x, city.inter(Vector2i(0, city.GRID - 1)).y))
		from = Vector2i(1, city.GRID - 1)
	var ci: Vector2i = _city_target.ci
	var door: Vector2 = _city_target.pos
	var off: Vector2 = door - city.inter(ci)
	var along_x := absf(off.x) > absf(off.y)
	_city_path.append(city.inter(from))
	# Le dernier troncon suit la rue devant la porte
	var corner := Vector2i(from.x, ci.y) if along_x else Vector2i(ci.x, from.y)
	_city_path.append(city.inter(corner))
	_city_path.append(city.inter(ci))
	if along_x:
		_city_path.append(Vector2(door.x, city.inter(ci).y + signf(off.y) * 12.0))
	else:
		_city_path.append(Vector2(city.inter(ci).x + signf(off.x) * 12.0, door.y))


## Composition de la flotte : le selecteur est montre vide, puis les
## vehicules sont ajoutes un par un et le step 2 demarre
func _capture_fleet(delta: float) -> void:
	_phase_time += delta
	var picker = _find_script_child(_game, "FleetPicker.gd")
	if picker:
		_mark("fleet")
		var adds_done := FLEET_SHOW_TIME + FLEET_ADD_DELAY * _fleet_added
		if _fleet_added < FLEET_DEMO.size():
			if _phase_time >= adds_done:
				picker._add(FLEET_DEMO[_fleet_added])
				_fleet_added += 1
		elif _phase_time >= adds_done + FLEET_CONFIRM_DELAY:
			picker.confirm()
			_step = 6
			_phase_time = 0.0
		return
	# Quai vide a la fin du step 1 : pas de selecteur, le bilan du step 2
	# s'affiche directement (rien a charger)
	if _phase_time > 1.5:
		var summary = _find_script_child(_game, "StageSummary.gd")
		if summary and summary != _last_summary:
			_mark("summary_2")
			_last_summary = summary
			_step = 8
			_phase_time = 0.0


## Changement de scene vers le quai de chargement (fondu compris)
func _goto_dock(delta: float) -> void:
	_phase_time += delta
	var scene := current_scene
	if scene and scene.get_script() and scene.get_script().resource_path.ends_with("LoadingDock.gd"):
		_dock_scene = scene
		_dock_phase = 0
		_dock_pallet_count = 0
		_dock_depart_seen = false
		_dock_start_time = _time
		_mark("dock_begin")
		_step = 7
		_phase_time = 0.0
	elif _phase_time > 10.0:
		_finish()


## Step 2 (LoadingDock) : file de colis a gauche, transpalette, colonne de
## vehicules a droite ; le stage se termine par son minuteur ou file vide
func _capture_step2(delta: float) -> void:
	if !is_instance_valid(_dock_scene) or current_scene != _dock_scene:
		_finish()
		return
	if !_dock_scene._playing:
		var summary = _find_script_child(_dock_scene, "StageSummary.gd")
		if summary:
			_mark("summary_2")
			_last_summary = summary
			_release_all()
			_step = 8
			_phase_time = 0.0
		return
	_drive_dock(delta)
	# Garde-fou : si le stage ne se termine jamais, on force son bilan
	if _time - _dock_start_time > STEP_MINUTES * 60.0 + 30.0:
		_dock_scene._end_load_stage()


func _finish() -> void:
	_release_all()
	var lines := PackedStringArray()
	for name in _marks:
		lines.append("%s %d" % [name, _marks[name]])
	var file := FileAccess.open(_out.path_join("marks.txt"), FileAccess.WRITE)
	file.store_string("\n".join(lines) + "\n")
	file.close()
	if _had_scores:
		var f := FileAccess.open(SCORES_PATH, FileAccess.WRITE)
		f.store_buffer(_scores_backup)
		f.close()
	elif FileAccess.file_exists(SCORES_PATH):
		DirAccess.remove_absolute(SCORES_PATH)
	print("marks: ", _marks)
	quit()


# --- entrees simulees ------------------------------------------------------------

func _press(action: String, on: bool) -> void:
	if _pressed.get(action, false) == on:
		return
	_pressed[action] = on
	var event := InputEventAction.new()
	event.action = action
	event.pressed = on
	event.strength = 1.0 if on else 0.0
	Input.parse_input_event(event)


func _tap(action: String) -> void:
	_press(action, true)
	_release_later(action)


func _release_later(action: String) -> void:
	await process_frame
	await process_frame
	_press(action, false)


func _steer(dir: Vector2) -> void:
	_press("move_left", dir.x < 0)
	_press("move_right", dir.x > 0)
	_press("move_up", dir.y < 0)
	_press("move_down", dir.y > 0)


func _release_all() -> void:
	for action in _pressed.keys():
		_press(action, false)


# --- pilote ----------------------------------------------------------------------

func _drive(delta: float) -> void:
	if OS.has_environment("CAPTURE_DEBUG") and _frame % 15 == 0:
		print(_frame, " pos=", _game._gordon.position.round(), " carry=", _game._gordon.carried,
			" goal=", _goal_kind, " ", _goal.round(), " path=", _path, " lives=", GlobalGame.lives)
	var gordon = _game._gordon
	_track_marks()
	if !_game._playing:
		_steer(Vector2.ZERO)
		return
	# Jamais de fin de partie pendant la demo (un coeur perdu reste visible)
	if GlobalGame.lives < 2:
		GlobalGame.lives = 2
		_game._refresh_hud()
	_cooldown = maxf(0.0, _cooldown - delta)
	if !_sheep_sent and _time >= MENU_TIME + CONTROLS_TIME + SHEEP_TIME:
		_sheep_sent = true
		_game._start_event("sheep")
		_mark("sheep")

	if _throw_phase > 0:
		_do_throw(delta)
		return

	_choose_goal(gordon)
	if _path.is_empty():
		_steer(Vector2.ZERO)
		if _cooldown <= 0.0:
			_arrived(gordon)
		return
	_follow(gordon, delta)


func _track_marks() -> void:
	# Le niveau ne monte plus pendant le step 1 (il progresse par cycle) et
	# les cartons speciaux n'apparaissent qu'au niveau 2 : plus de reperes
	# level / special ici
	if _game._streak >= 3:
		# Serie de colis reussis (coeur offert toutes les HEART_STREAK) :
		# l'ancienne mechanic "combo" (multiplicateur) n'existe plus
		_mark("streak")
	if _game._dock.size() >= 2:
		# Pile du quai lisible (marquage DockMark) : deux colis empiles
		_mark("dockpile")
	if !_game._powerups.is_empty():
		_mark("powerup")
	for child in _game._world.get_children():
		if child.get_script() and child.get_script().resource_path.ends_with("TRex.gd"):
			# chariot de cartons (reassort) ou de bonus
			_mark("restock" if child._restock else "trex")
	if !_game._puddles.is_empty():
		_mark("puddle")


func _urgent_boxes() -> Array:
	var boxes: Array = _game._boxes.filter(func(b): return b.state == 0 and b.position.x > 0)
	boxes.sort_custom(func(a, b): return a.time_left < b.time_left)
	return boxes


func _missing(box) -> Array:
	return box.items.filter(func(p): return !(p in box.inserted))


func _shelf_with(product: String):
	var best = null
	var best_d := INF
	for shelf in _game._shelves:
		if shelf.broken:
			continue
		for i in shelf.slots.size():
			if shelf.slots[i] == product and shelf.counts[i] > 0:
				var d: float = shelf.position.distance_to(_game._gordon.position)
				if d < best_d:
					best = shelf
					best_d = d
	return best


func _set_goal(kind: String, ref: Object, pos: Vector2) -> void:
	# Meme objectif : on suit seulement un carton qui avance encore
	if kind == _goal_kind and ref == _goal_ref:
		if kind == "box" and absf(pos.x - _goal.x) > 6.0:
			_goal = pos
			_replan()
		return
	_goal_kind = kind
	_goal_ref = ref
	_goal = pos
	_replan()


func _choose_goal(gordon) -> void:
	var boxes := _urgent_boxes()
	if gordon.is_carrying():
		var product: String = gordon.carried
		for box in boxes:
			if box.accepts(product):
				if _throw_plan and box.accepts_throw(product) and box.arrived:
					_set_goal("throw", box, Vector2(box.position.x, STAND_ROW1))
				else:
					_set_goal("box", box, Vector2(box.position.x, STAND_BOX))
				return
		# Plus personne n'en veut : retour sur une etagere
		for shelf in _game._shelves:
			if !shelf.broken and shelf.get_slot_for(product) != -1:
				_set_goal("shelf", shelf, _stand_for(shelf))
				return
		_set_goal("drop", null, gordon.position)
		return

	for box in boxes:
		for product in _missing(box):
			for item in _game._floor_items:
				if item.product == product:
					_set_goal("floor", item, item.position)
					return
			var shelf = _shelf_with(product)
			if shelf:
				_set_goal("shelf", shelf, _stand_for(shelf))
				return
	for powerup in _game._powerups:
		_set_goal("powerup", powerup, powerup.position)
		return
	_set_goal("idle", null, Vector2(260, STAND_BOX - 10))


func _stand_for(shelf) -> Vector2:
	return Vector2(shelf.position.x, STAND_ROW1 if shelf.position.y < 150.0 else STAND_ROW2)


func _band(y: float) -> int:
	return 1 if y < ROW2_TOP else 2


func _replan() -> void:
	var from: Vector2 = _game._gordon.position
	_path.clear()
	_leg_dashed = false
	# Hors de l'allee (contre une etagere) : on y revient d'abord
	var safe := BAND1_SAFE if _band(from.y) == 1 else BAND2_SAFE
	if from.y < safe.x or from.y > safe.y:
		from.y = clampf(from.y, safe.x + 4.0, safe.y - 4.0)
		_path.append(from)
	if _band(from.y) == _band(_goal.y):
		_path.append_array([Vector2(_goal.x, from.y), _goal])
		return
	var mid := (from.x + _goal.x) / 2.0
	var corridor: float = CORRIDORS[0]
	for c in CORRIDORS:
		if absf(c - mid) < absf(corridor - mid):
			corridor = c
	_path.append_array([Vector2(corridor, from.y), Vector2(corridor, _goal.y), Vector2(_goal.x, _goal.y)])


func _follow(gordon, delta: float) -> void:
	var pos: Vector2 = gordon.position
	var target: Vector2 = _path[0]
	var d := target - pos
	var dir := Vector2.ZERO
	# on lache la touche a la distance de freinage (Gordon a de l'elan)
	var v: Vector2 = gordon.velocity
	var brake_x := maxf(ARRIVE, v.x * v.x / (2.0 * gordon.ACCEL) + 1.0)
	var brake_y := maxf(ARRIVE, v.y * v.y / (2.0 * gordon.ACCEL) + 1.0)
	if absf(d.x) > brake_x:
		dir.x = signf(d.x)
	elif absf(d.x) > ARRIVE and absf(v.x) > 5.0:
		pass
	elif absf(d.y) > brake_y:
		dir.y = signf(d.y)
	elif absf(d.y) > ARRIVE and absf(v.y) > 5.0:
		pass
	else:
		_path.pop_front()
		_leg_dashed = false
		if _path.is_empty():
			_steer(Vector2.ZERO)
		return
	_steer(dir)
	# Grande ligne droite dans une allee : un petit dash
	if !_leg_dashed and dir.x != 0.0 and absf(d.x) > DASH_MIN:
		_leg_dashed = true
		_tap("dash")
	# Bloque : mouton endormi devant -> pas de cote ; sinon (flaque,
	# etagere) on recalcule le trajet
	if pos.distance_to(_last_pos) < 0.3:
		_stuck_time += delta
		if _stuck_time > 0.4:
			_stuck_time = 0.0
			var sheep = _game._sheep
			if is_instance_valid(sheep) and sheep.is_blocking() and pos.distance_to(sheep.position) < 30.0:
				_sidestep(pos, dir, sheep.position)
			else:
				_replan()
	else:
		_stuck_time = 0.0
	_last_pos = pos


# Contourne l'obstacle : un pas perpendiculaire, du cote libre de l'allee
func _sidestep(pos: Vector2, dir: Vector2, obstacle: Vector2) -> void:
	var step := Vector2.ZERO
	if dir.x != 0.0:
		var safe := BAND1_SAFE if _band(pos.y) == 1 else BAND2_SAFE
		var s := 1.0 if pos.y >= obstacle.y else -1.0
		if pos.y + s * 16.0 < safe.x or pos.y + s * 16.0 > safe.y:
			s = -s
		step = Vector2(0, s * 16.0)
		_path.push_front(pos + step)
	else:
		# dans un couloir : de cote, puis on longe jusqu'a la hauteur visee
		step = Vector2((1.0 if pos.x >= obstacle.x else -1.0) * 22.0, 0)
		var next: Vector2 = _path[0]
		_path.push_front(Vector2(pos.x + step.x, next.y))
		_path.push_front(pos + step)
	_leg_dashed = true


func _arrived(gordon) -> void:
	match _goal_kind:
		"throw":
			_throw_phase = 1
			_throw_hold = 0.0
			return
		"powerup", "idle":
			_goal_kind = ""
			return
	var was_carrying: bool = gordon.is_carrying()
	_tap("action")
	_cooldown = 0.2
	_goal_kind = ""
	if !was_carrying:
		# De temps en temps, le produit sera lance depuis l'allee du haut
		_throw_plan = (_deliveries + 1) % THROW_EVERY == 0
	else:
		_deliveries += 1
		_throw_plan = false


# Lancer depuis l'allee du haut : se tourner vers le tapis puis charger
func _do_throw(delta: float) -> void:
	var gordon = _game._gordon
	match _throw_phase:
		1:
			_steer(Vector2.DOWN)
			_throw_phase = 2
		2:
			_steer(Vector2.ZERO)
			_press("throw", true)
			_throw_phase = 3
		3:
			_throw_hold += delta
			var distance: float = _game.BOX_Y - gordon.position.y
			var charge: float = clampf((distance - 64.0) / (180.0 - 64.0), 0.0, 1.0)
			if _throw_hold >= charge * 0.8:
				_press("throw", false)
				_mark("throw")
				_deliveries += 1
				_throw_plan = false
				_throw_phase = 0
				_goal_kind = ""
				_cooldown = 0.3


# --- pilote du step 2 (LoadingDock) ---------------------------------------------------

## Enfant dont le script se termine par `suffix` (bilan, selecteur de flotte)
func _find_script_child(node: Node, suffix: String):
	for child in node.get_children():
		var script = child.get_script()
		if script and script.resource_path.ends_with(suffix):
			return child
	return null


## Pieds de Gordon pour prendre la tete de file (RACK_REACH = 26)
func _dock_rack_spot() -> Vector2:
	# Cote est de la colonne : la pile est solide (collider RackColumn de la
	# scene), les pieds restent a RACK_REACH du colis de tete (RACK_X, HEAD_Y)
	return Vector2(_dock_scene.RACK_X + 18.0, _dock_scene.HEAD_Y)


## Pieds de Gordon pour charger un vehicule : cote sud, vers l'arriere du
## profil (VEHICLE_REACH = 34)
func _dock_vehicle_spot(vehicle) -> Vector2:
	return Vector2(vehicle.position.x - vehicle.get_width() / 4.0, vehicle.position.y + 16.0)


func _dock_interact() -> bool:
	if _dock_cooldown > 0.0:
		return false
	_dock_cooldown = 0.3
	_dock_scene._interact()
	return true


func _drive_dock(delta: float) -> void:
	var gordon = _dock_scene._gordon
	_dock_cooldown = maxf(0.0, _dock_cooldown - delta)
	if OS.has_environment("CAPTURE_DEBUG") and _frame % 15 == 0:
		var pallet_n := -1
		var pallet_pos := Vector2.ZERO
		if _dock_scene._pallet:
			pallet_n = _dock_scene._pallet.boxes.size()
			pallet_pos = _dock_scene._pallet.position
		print(_frame, " dock phase=", _dock_phase,
			" pos=", gordon.position.round(), " pallet=", pallet_n, " @", pallet_pos.round(),
			" vel=", gordon.velocity.round(), " pressed=", _pressed,
			" carry=", _dock_scene._carried_box != null, " file=", _dock_scene._dock.size(),
			" gares=", _dock_scene._parked.size())
	# Colis porte : son adresse clignote en or sur la mini-carte (reperes
	# pour la capture du point clignotant)
	if _dock_scene._carried_box != null:
		_mark("carry")
	match _dock_phase:
		0:
			# Attente du premier vehicule gare (tween d'entree)
			if !_dock_scene._parked.is_empty():
				_dock_phase = 1
		1:
			_dock_phase_pallet(gordon, delta)
		2, 3:
			_dock_phase_push(gordon, delta)
		4:
			_dock_phase_manual(gordon, delta)


## Pose PALLET_DEMO_BOXES colis de la tete de file sur le transpalette
func _dock_phase_pallet(gordon, delta: float) -> void:
	if _dock_scene._pallet == null:
		return
	if _dock_scene._carried_box == null:
		if _dock_scene._dock.is_empty():
			_dock_phase = 4  # file deja vide : pas de demo transpalette
			return
		if _dock_goto(gordon, delta, _dock_rack_spot()):
			_dock_interact()
		return
	var spot: Vector2 = _dock_scene._pallet.position + Vector2(0, 22)
	if _dock_goto(gordon, delta, spot):
		if _dock_interact():
			_dock_pallet_count += 1
			if _dock_pallet_count >= PALLET_DEMO_BOXES:
				_mark("pallet_full")
				_dock_phase = 2
		

## Pousse le transpalette vers le vehicule gare a sa hauteur (2) puis l'y
## vide (3) : la poussee est horizontale, seul ce vehicule est a portee
func _dock_phase_push(gordon, delta: float) -> void:
	var pallet = _dock_scene._pallet
	var vehicle = _dock_push_vehicle()
	if pallet == null or vehicle == null or pallet.is_empty() or pallet.position.x > vehicle.position.x:
		_dock_phase = 4
		return
	if _dock_phase == 2:
		# Derriere le transpalette, a l'ouest, pour pousser vers l'est
		if _dock_goto(gordon, delta, Vector2(pallet.position.x - 20.0, pallet.position.y)):
			_dock_phase = 3
		return
	# 43 px : le dechargement du jeu passe sous 44 (PALLET_TO_VEHICLE)
	if pallet.position.distance_to(vehicle.position) > 43.0 or _dock_scene._vehicle_near(gordon.position) != vehicle:
		_steer(Vector2.RIGHT)
		return
	_steer(Vector2.ZERO)
	if _dock_interact():
		_mark("unload")
		_dock_phase = 4


## Vehicule gare dont la hauteur est la plus proche de celle du transpalette
func _dock_push_vehicle():
	var best = null
	for vehicle in _dock_scene._parked:
		var dy: float = absf(vehicle.position.y - _dock_scene._pallet.position.y)
		if best == null or dy < absf(best.position.y - _dock_scene._pallet.position.y):
			best = vehicle
	return best


## Vehicule gare le plus proche d'etre plein (pour voir un depart vite),
## null tant qu'un vehicule entre encore (tween de marche arriere sur x)
func _dock_load_target():
	var best = null
	var best_free := 1 << 30
	for vehicle in _dock_scene._parked:
		if absf(vehicle.position.x - _dock_scene.COLUMN_X) > 2.0:
			return null
		var free: int = vehicle.capacity - vehicle.loaded.size()
		if free > 0 and free < best_free:
			best = vehicle
			best_free = free
	return best


## Le reste de la file part a la main : tete de file puis cote sud du
## premier vehicule gare ; un vehicule plein demarre et sort (repere depart)
func _dock_phase_manual(gordon, delta: float) -> void:
	if _dock_scene._carried_box != null:
		var vehicle = _dock_load_target()
		if vehicle == null:
			_steer(Vector2.ZERO)
			return
		if _dock_goto(gordon, delta, _dock_vehicle_spot(vehicle)):
			if _dock_interact():
				if !(vehicle in _dock_scene._parked) and !_dock_depart_seen:
					_dock_depart_seen = true
					_mark("depart")
		return
	# Transpalette charge a portee d'un vehicule : aller le vider avant de
	# reprendre la file, sinon ses colis ne partiraient jamais
	var pallet = _dock_scene._pallet
	if pallet != null and !pallet.is_empty():
		var target = _dock_pallet_target(pallet)
		if target != null:
			if _dock_goto(gordon, delta, _dock_vehicle_spot(target)):
				if _dock_interact():
					if !(target in _dock_scene._parked) and !_dock_depart_seen:
						_dock_depart_seen = true
						_mark("depart")
			return
	if _dock_scene._dock.is_empty():
		_steer(Vector2.ZERO)  # plus rien a charger : le stage se termine
		return
	if _dock_goto(gordon, delta, _dock_rack_spot()):
		_dock_interact()


## Vehicule gare stable a portee de transpalette (PALLET_TO_VEHICLE)
func _dock_pallet_target(pallet):
	for vehicle in _dock_scene._parked:
		if absf(vehicle.position.x - _dock_scene.COLUMN_X) > 2.0:
			continue
		if pallet.position.distance_to(vehicle.position) < _dock_scene.PALLET_TO_VEHICLE:
			return vehicle
	return null


## Trajet direct (sol degage) avec freinage a ARRIVE, comme a l'entrepot.
## La colonne de vehicules barre tout trajet vertical a l'est de x = 360 :
## vers elle, on monte d'abord a la hauteur visee loin de la colonne.
func _dock_goto(gordon, delta: float, target: Vector2) -> bool:
	var pos: Vector2 = gordon.position
	var d: Vector2 = target - pos
	var v: Vector2 = gordon.velocity
	var dir := Vector2.ZERO
	var brake_x := maxf(ARRIVE, v.x * v.x / (2.0 * gordon.ACCEL) + 1.0)
	var brake_y := maxf(ARRIVE, v.y * v.y / (2.0 * gordon.ACCEL) + 1.0)
	var y_first := target.x > 360.0 and absf(d.y) > 8.0
	if y_first:
		if absf(d.y) > brake_y:
			dir.y = signf(d.y)
		elif absf(d.y) > ARRIVE and absf(v.y) > 5.0:
			pass
		elif absf(d.x) > brake_x:
			dir.x = signf(d.x)
		elif absf(d.x) > ARRIVE and absf(v.x) > 5.0:
			pass
		else:
			_steer(Vector2.ZERO)
			return true
	elif absf(d.x) > brake_x:
		dir.x = signf(d.x)
	elif absf(d.x) > ARRIVE and absf(v.x) > 5.0:
		pass
	elif absf(d.y) > brake_y:
		dir.y = signf(d.y)
	elif absf(d.y) > ARRIVE and absf(v.y) > 5.0:
		pass
	else:
		_steer(Vector2.ZERO)
		return true
	_steer(dir)
	return false
