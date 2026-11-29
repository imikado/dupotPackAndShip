extends SceneTree
# Pilote automatique pour enregistrer le GIF de demo et les captures
# (voir tools/capture/capture.sh).
#
# Lance par Godot en mode Movie Maker (--write-movie, temps fixe) : chaque image
# est enregistree, la partie est reproductible (graine fixe). Les moments
# marquants sont notes dans <dossier>/marks.txt (« nom numero_d_image »), que
# capture.sh relit pour choisir les captures et les extraits du GIF.
#
# Usage : godot --path . --fixed-fps 30 --write-movie <dossier>/f.png \
#             -s tools/capture/capture.gd -- <dossier>

# Storyboard (secondes)
const MENU_TIME := 3.0
const CONTROLS_TIME := 2.5
const GAME_TIME := 80.0
# Le mouton vient dormir dans une allee (evenement force pour la demo)
const SHEEP_TIME := 12.0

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
var _last_level := 1
var _special_seen := false
var _sheep_sent := false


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


func _mark(name: String) -> void:
	if !_marks.has(name):
		_marks[name] = _frame


func _process(delta: float) -> bool:
	_frame += 1
	_time += delta
	match _step:
		0:
			if _time >= MENU_TIME * 0.7:
				_mark("menu")
			if _time >= MENU_TIME:
				_step = 1
				current_scene._show_controls()
		1:
			if _time >= MENU_TIME + CONTROLS_TIME * 0.6:
				_mark("controls")
			if _time >= MENU_TIME + CONTROLS_TIME:
				_step = 2
				_mark("game_begin")
				GlobalTransition.change_scene("res://src/Levels/Warehouse.tscn")
		2:
			if current_scene and current_scene.has_method("_spawn_order"):
				_game = current_scene
				_step = 3
		3:
			if !is_instance_valid(_game) or current_scene != _game:
				_finish()
				return false
			_drive(delta)
			if _time >= MENU_TIME + CONTROLS_TIME + GAME_TIME:
				_mark("game_end")
				_finish()
	return false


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
	var level: int = _game._level
	if level != _last_level:
		_last_level = level
		_mark("level_%d" % level)
	if !_special_seen:
		for box in _game._boxes:
			if box.kind != GlobalGame.OrderKind.NORMAL and box.arrived:
				_special_seen = true
				_mark("special")
	if _game._combo >= 3:
		_mark("combo")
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
