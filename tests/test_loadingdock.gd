extends TestCase

## Quai de chargement (step 2, scene LoadingDock) : file FIFO des colis
## transferes par l'entrepot, prise de la tete de file, chargement a la main
## ou au chariot, depart des vehicules pleins, mini-carte, bilan et
## minuteur. La scene reelle est instanciee ; _process est coupe et les
## tests appellent _update_load / _interact a la main.

var dock: Node2D
var gordon: Gordon
var _saved_difficulty: int = GlobalGame.difficulty


func after_each() -> void:
	if dock != null and is_instance_valid(dock):
		dock.queue_free()
		await frames(2)
	dock = null
	gordon = null
	GlobalGame.test_mode = false
	GlobalGame.difficulty = _saved_difficulty
	# Colis transferes pas encore consommes : detaches de la scene, a liberer
	for box in GlobalGame.dock_boxes:
		if is_instance_valid(box):
			box.free()
	GlobalGame.dock_boxes = []


# --- aides ---------------------------------------------------------------------

## Instancie LoadingDock avec une flotte imposee et n colis transferes par
## l'entrepot (GlobalGame.dock_boxes). Attend la banniere de debut (0,6 s) et
## l'entree des vehicules (0,5 s), puis coupe _process : les tests pilotent
## _update_load et _interact a la main.
func _make_dock(fleet: Array[String], n_boxes: int, level := 1) -> Node2D:
	GlobalGame.test_mode = true
	GlobalGame.reset_game()
	GlobalGame.level = level
	# sans sauvegarder : le chrono depend de la difficulte du joueur
	GlobalGame.difficulty = GlobalGame.Difficulty.NORMAL
	GlobalGame.fleet = fleet
	for i in n_boxes:
		var box := Box.create()
		box.setup(["camera"], i + 1)
		GlobalGame.dock_boxes.append(box)
	dock = load("res://src/Levels/LoadingDock.tscn").instantiate()
	add_child(dock)
	await frames(2)
	# ship() n'est possible qu'une fois le colis dans l'arbre (noeuds @onready)
	for box in dock._dock:
		box.ship()
	await get_tree().create_timer(1.3).timeout
	dock.set_process(false)
	gordon = dock._gordon
	return dock


func _last_summary() -> StageSummary:
	var summaries := dock.get_children().filter(func(n): return n is StageSummary and !n._closed)
	return null if summaries.is_empty() else summaries[-1]


## Gordon devant le colis de tete, il le prend (retourne le colis pris)
func _take_head() -> Box:
	var head: Box = dock._dock[0]
	gordon.position = head.position + Vector2(10, 0)
	dock._interact()
	return head


## Gordon monte dans le chariot
func _drive() -> void:
	gordon.position = dock._fork.position + Vector2(0, 10)
	dock._interact()


## Au volant, amene a la file, prend n colis ; puis Gordon reste au volant
func _load_forks(n: int) -> void:
	dock._fork.position = Vector2(dock.RACK_X + 26.0, dock.HEAD_Y)
	for i in n:
		dock._interact()


## Conduit pendant `steps` images avec cette touche enfoncee
func _hold(action: String, steps: int) -> void:
	Input.action_press(action)
	for i in steps:
		dock._update_fork_drive(1.0 / 60.0)
	Input.action_release(action)


func _press_dash() -> void:
	var event := InputEventAction.new()
	event.action = "dash"
	event.pressed = true
	dock._unhandled_input(event)


# --- consignes du niveau 1 ---------------------------------------------------------

func test_level_1_shows_the_first_tip_clear_of_the_hud() -> void:
	await _make_dock(["car"], 2)
	assert_eq(dock._tip.text, "DOCK_TIP_TAKE")
	assert_true(dock._tip.visible)
	var rect: Rect2 = dock._tip.get_global_rect()
	assert_true(rect.position.x >= 72.0 and rect.end.x <= 374.0, "ni mini-carte ni file")
	var panel: Control = dock._hud_root.get_node("ScorePanel")
	assert_false(rect.intersects(panel.get_global_rect()), "sous le bandeau")


func test_the_tip_moves_on_once_the_parcel_is_taken() -> void:
	await _make_dock(["car"], 2)
	_take_head()
	assert_eq(dock._tip.text, "DOCK_TIP_LOAD")


func test_a_gesture_done_early_is_skipped() -> void:
	await _make_dock(["car"], 2)
	_drive()
	assert_eq(dock._tip.text, "DOCK_TIP_TAKE")
	dock._exit_fork()
	_take_head()
	dock._do_load(dock._parked[0])
	assert_eq(dock._tip.text, "DOCK_TIP_UNLOAD")


func test_the_tips_vanish_once_all_gestures_are_done() -> void:
	await _make_dock(["car"], 2)
	for gesture in dock.TIPS:
		dock._tip_done(gesture)
	assert_false(dock._tip.visible)


func test_the_set_aside_tip_comes_last_at_level_1() -> void:
	await _make_dock(["car"], 2)
	for gesture in ["take", "load", "fork", "unload"]:
		dock._tip_done(gesture)
	assert_eq(dock._tip.text, "DOCK_TIP_ASIDE")
	assert_true(dock._tip.visible)
	dock._tip_done("aside")
	assert_false(dock._tip.visible)


func test_level_2_shows_only_the_set_aside_tip() -> void:
	await _make_dock(["car"], 2, 2)
	assert_eq(dock._tip.text, "DOCK_TIP_ASIDE")
	dock._tip_done("aside")
	assert_false(dock._tip.visible)


func test_no_tip_after_level_2() -> void:
	await _make_dock(["car"], 2, 3)
	assert_eq(dock._tip, null)
	_take_head()
	assert_eq(dock._tip, null)


# --- tactile --------------------------------------------------------------------------

func test_the_touch_buttons_have_a_dash_and_a_honk() -> void:
	await _make_dock(["car"], 1)
	var controls := dock.get_children().filter(func(n): return n is TouchControls)
	assert_eq(controls.size(), 1)
	var actions: Array = controls[0]._buttons.map(func(b): return b.action)
	actions.sort()
	assert_eq(actions, ["action", "dash", "pause", "throw"])
	assert_true(controls[0].joystick, "le joystick reste pour se deplacer")


# --- klaxon ----------------------------------------------------------------------------

func _press_honk() -> void:
	var event := InputEventAction.new()
	event.action = "throw"
	event.pressed = true
	dock._unhandled_input(event)


func test_the_horn_sends_a_partly_loaded_vehicle_away_without_bonus() -> void:
	await _make_dock(["car", "scooter"], 3)
	var car: Vehicle = dock._parked[0]
	var outside: int = dock._queue.size()
	_take_head()
	gordon.position = dock._load_zone(car).get_center()
	dock._interact()
	car.hurry_left = 5.0
	dock._refresh_hint()
	assert_true(dock._hint.text.contains(tr("HINT_HONK")))
	_press_honk()
	assert_false(dock._parked.has(car))
	assert_eq(GlobalGame.delivery_fleet.size(), 1)
	assert_eq(GlobalGame.delivery_fleet[0].boxes.size(), 1)
	assert_eq(dock._bonus, 0)
	assert_true(outside == 0 or dock._queue.size() < outside, "le suivant entre")
	dock._refresh_hint()
	assert_false(dock._hint.text.contains(tr("HINT_HONK")))


func test_the_horn_leaves_an_empty_vehicle_in_place() -> void:
	await _make_dock(["car"], 1)
	var car: Vehicle = dock._parked[0]
	gordon.position = dock._load_zone(car).get_center()
	_press_honk()
	assert_true(dock._parked.has(car))
	assert_true(GlobalGame.delivery_fleet.is_empty())


func test_the_horn_works_from_the_forklift() -> void:
	await _make_dock(["car"], 3)
	var car: Vehicle = dock._parked[0]
	_drive()
	_load_forks(1)
	dock._fork.position = car.position + Vector2(-car.get_width() / 2.0 - 8.0, 0)
	dock._interact()
	assert_eq(car.loaded.size(), 1)
	_press_honk()
	assert_false(dock._parked.has(car))


func test_the_dock_hint_with_the_horn_fits_on_screen() -> void:
	await _make_dock(["car"], 1)
	var saved_locale := TranslationServer.get_locale()
	var saved_device: int = GlobalInput.last_device
	for locale in ["en", "fr"]:
		TranslationServer.set_locale(locale)
		for device in GlobalInput.Device.values():
			GlobalInput.last_device = device
			for mode in [[false, true, false], [true, true, false], [false, false, true]]:
				var label: Label = dock._hint
				var text: String = GlobalInput.stage2_hint_text(mode[0], mode[1], mode[2])
				var width := label.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
				assert_true(width <= 480.0, "%s : %d px" % [text, width])
	TranslationServer.set_locale(saved_locale)
	GlobalInput.last_device = saved_device


# --- file de colis (rack de gauche) ----------------------------------------------------

func test_the_set_aside_zone_is_named_under_its_places() -> void:
	await _make_dock(["car"], 1, 2)
	var zone: Node2D = null
	for child in dock._load_marks.get_children():
		if child.get_script() == dock.SortZone:
			zone = child
	assert_not_null(zone)
	var labels := zone.find_children("*", "Label", false, false)
	assert_eq(labels.size(), 1)
	var label: Label = labels[0]
	assert_eq(label.text, tr("DOCK_SET_ASIDE"))
	for slot in dock.SORT_SLOTS:
		assert_true(label.position.y >= slot.y + zone.SIZE.y / 2.0, "label sous la place")
	assert_true(label.position.y + label.size.y * label.scale.y <= 256.0 / dock.ZOOM, "label au-dessus de l'aide")


func test_the_queue_is_built_from_the_transferred_dock_boxes() -> void:
	await _make_dock(["car"], 3)
	assert_eq(dock._dock.size(), 3)
	assert_true(GlobalGame.dock_boxes.is_empty(), "la passation a vide GlobalGame.dock_boxes")
	var head: Box = dock._dock[0]
	assert_almost(head.position.x, dock.RACK_X, 0.001)
	assert_almost(head.position.y, dock.HEAD_Y, 0.001, "tete de file en bas du rack")
	assert_almost(dock._dock[1].position.y, dock.HEAD_Y - dock.RACK_STEP, 0.001, "les suivants s'empilent vers le haut")


func test_only_the_head_box_can_be_taken() -> void:
	await _make_dock(["car"], 3)
	var head: Box = dock._dock[0]
	var second: Box = dock._dock[1]
	var taken := _take_head()
	assert_eq(taken, head)
	assert_eq(dock._carried_box, head)
	assert_eq(dock._dock.size(), 2)
	assert_eq(dock._dock[0], second, "la file est descendue d'un cran")


func test_a_box_that_is_not_at_the_head_cannot_be_taken() -> void:
	await _make_dock(["car"], 3)
	# Gordon pres du 2e colis mais hors de portee de la tete de file
	gordon.position = Vector2(dock.RACK_X + 25, dock.HEAD_Y - dock.RACK_STEP)
	dock._interact()
	assert_null(dock._carried_box, "seul le colis de tete est prenable")
	assert_eq(dock._dock.size(), 3)


# --- chargement des vehicules ----------------------------------------------------------

func test_the_carried_box_is_held_low_and_gets_its_size_back() -> void:
	await _make_dock(["car"], 1, 2)
	var box := _take_head()
	await get_tree().create_timer(0.4).timeout
	dock._update_carried_box()
	var center: float = box.position.y + box._body.position.y * box.scale.y
	assert_true(center > gordon.position.y - 12.0, "dans les pattes, sous la tete")
	assert_true(box.scale.x < dock.SMALL_SCALE, "reduit tant qu'il est porte")
	var slot: Vector2 = dock.SORT_SLOTS[0]
	gordon.position = slot
	dock._do_drop(0)
	assert_eq(box.scale, Vector2.ONE * dock.SMALL_SCALE)
	assert_eq(box.position, slot)
	assert_eq(box._body.position.y, 0.0)


func test_a_carried_box_goes_into_a_parked_vehicle_by_hand() -> void:
	await _make_dock(["car"], 1)
	var vehicle: Vehicle = dock._parked[0]
	var head := _take_head()
	assert_eq(dock._carried_box, head)
	# Cote sud du vehicule gare (VEHICLE_REACH)
	gordon.position = vehicle.position + Vector2(0, 20)
	dock._update_carried_box()
	dock._interact()
	assert_eq(vehicle.loaded.size(), 1)
	assert_eq(vehicle.loaded[0], head)
	assert_null(dock._carried_box)
	assert_null(dock._minimap.carried)


func test_the_load_zone_is_marked_south_of_each_parked_vehicle() -> void:
	await _make_dock(["car", "car"], 1)
	dock._refresh_load_zones()
	assert_eq(dock._load_marks.zones.size(), dock._parked.size())
	var vehicle: Vehicle = dock._parked[0]
	var zone: Rect2 = dock._load_marks.zones[0]
	assert_eq(dock._vehicle_near(zone.get_center()), vehicle, "le marquage est la zone valide")
	assert_null(dock._vehicle_near(Vector2(zone.get_center().x, vehicle.position.y - 2.0)), "pas sur les roues")
	dock._playing = false
	dock._refresh_load_zones()
	assert_true(dock._load_marks.zones.is_empty())


func test_every_parked_vehicle_kind_fits_on_screen() -> void:
	for kind in GlobalGame.VEHICLES:
		await _make_dock([kind], 1)
		var vehicle: Vehicle = dock._parked[0]
		assert_almost(vehicle.position.x, dock.COLUMN_X, 0.5, kind)
		var sprite: AnimatedSprite2D = vehicle.get_node("Sprite")
		for i in sprite.sprite_frames.get_frame_count("idle"):
			var frame: Texture2D = sprite.sprite_frames.get_frame_texture("idle", i)
			var used := Rect2(frame.get_image().get_used_rect())
			used.position += vehicle.position + sprite.position - frame.get_size() / 2.0
			assert_true(Rect2(Vector2.ZERO, dock.WORLD).encloses(used), "%s : dessin %s" % [kind, used])
		var body: Rect2 = dock._body_rect(kind, vehicle.position, vehicle.body_size.y)
		assert_true(Rect2(Vector2.ZERO, dock.WORLD).encloses(body), "%s : emprise %s" % [kind, body])
		await after_each()


func test_the_hud_score_is_labelled() -> void:
	await _make_dock(["car"], 1)
	var title: Label = dock.get_node("%ScoreTitle")
	assert_eq(title.text, "HUD_REVENUE")
	assert_eq(title.get_index() + 1, dock._score_label.get_index())


func test_a_full_vehicle_departs_and_its_ca_is_trucked() -> void:
	await _make_dock(["scooter"], 2)
	var scooter: Vehicle = dock._parked[0]
	_take_head()
	var ca: int = dock._carried_box.ca
	var address: Vector2 = dock._carried_box.address
	gordon.position = scooter.position + Vector2(0, 20)
	dock._interact()
	assert_false(scooter in dock._parked, "le scooter plein quitte la colonne")
	assert_eq(GlobalGame.ca_trucked, ca)
	assert_eq(GlobalGame.delivery_fleet.size(), 1)
	assert_eq(GlobalGame.delivery_fleet[0].kind, "scooter")
	assert_eq(GlobalGame.delivery_fleet[0].boxes.size(), 1)
	assert_eq(GlobalGame.delivery_fleet[0].boxes[0].ca, ca)
	assert_eq(GlobalGame.delivery_fleet[0].boxes[0].address, address, "l'adresse du client part en ville")
	assert_eq(GlobalGame.delivery_fleet[0].boxes[0].kind, GlobalGame.OrderKind.NORMAL)
	# Sortie animee vers la droite (pivot + profil) puis liberation du noeud
	await get_tree().create_timer(1.2).timeout
	assert_false(is_instance_valid(scooter), "le vehicule parti est libere")


func test_the_next_vehicle_of_the_fleet_takes_the_column_head_after_a_departure() -> void:
	await _make_dock(["scooter", "car"], 2)
	var scooter: Vehicle = dock._parked[0]
	assert_eq(scooter.kind, "scooter")
	_take_head()
	gordon.position = scooter.position + Vector2(0, 20)
	dock._interact()
	# Le scooter est parti : la voiture prend la tete de colonne (garee des
	# le debut si la colonne le permet, sinon entree apres le depart)
	assert_eq(dock._parked.size(), 1)
	var car: Vehicle = dock._parked[0]
	assert_eq(car.kind, "car")
	assert_almost(dock._grounds[car], dock.COL_TOP + dock._vehicle_height("car"), 0.001, "repositionnee en haut de la colonne")


# --- tailles -------------------------------------------------------------------

func test_gordon_and_the_parcels_are_smaller_on_the_dock_only() -> void:
	await _make_dock(["car"], 3)
	var small: Vector2 = Vector2.ONE * dock.SMALL_SCALE
	assert_eq(dock.SMALL_SCALE, 0.75)
	assert_eq(gordon.scale, small)
	for box in dock._dock:
		assert_eq(box.scale, small, "colis de la file")
	var taken := _take_head()
	await get_tree().create_timer(0.4).timeout
	assert_eq(taken.scale, Vector2.ONE * dock.CARRY_SCALE, "le rebond revient a l'echelle en main")
	assert_eq(dock._parked[0].scale, Vector2.ONE, "vehicules inchanges")


# --- chariot -----------------------------------------------------------------------

func test_the_forklift_carries_three_boxes_then_unloads_into_a_vehicle() -> void:
	await _make_dock(["truck_med"], 4)
	var truck: Vehicle = dock._parked[0]
	_drive()
	assert_true(dock._driving)
	assert_false(gordon.visible, "Gordon est dans la cabine")
	_load_forks(4)
	assert_eq(dock._fork.boxes.size(), 3, "3 colis sur les fourches, le 4e refuse")
	assert_eq(dock._dock.size(), 1)
	await frames(20)
	assert_eq(dock._fork.boxes[0].position, dock._fork._stack_slot(0), "le colis reste sur les fourches")
	assert_eq(dock._minimap.carried, dock._fork.boxes[-1], "adresse du colis du sommet")
	dock._fork.position = truck.position + Vector2(0, 30)
	dock._interact()
	assert_eq(truck.loaded.size(), 3)
	assert_eq(truck.ca_loaded(), 90)
	assert_true(dock._fork.is_empty())
	assert_null(dock._minimap.carried)


func test_the_forklift_unloads_at_the_rear_of_a_truck() -> void:
	await _make_dock(["truck_big"], 1)
	var truck: Vehicle = dock._parked[0]
	_drive()
	_load_forks(1)
	# Au cul du camion (cote gauche)
	dock._fork.position = truck.position + Vector2(-truck.get_width() / 2.0 - 12.0, -10)
	assert_false(dock._fork_blocked(dock._fork.position))
	dock._update_marker()
	assert_true(dock._marker.visible, "la fleche signale le dechargement")
	dock._interact()
	assert_eq(truck.loaded.size(), 1)
	assert_true(dock._fork.is_empty())


func test_gordon_drives_the_forklift_and_gets_off() -> void:
	await _make_dock(["truck_big"], 1)
	_drive()
	var from: Vector2 = dock._fork.position
	_hold("move_left", 45)
	assert_true(dock._fork.position.x < from.x - 40.0, "le chariot roule")
	assert_eq(gordon.position, dock._fork.position)
	_press_dash()
	assert_false(dock._driving)
	assert_true(gordon.visible)
	assert_false(gordon.frozen)
	assert_false(dock._fork._driver.visible)
	assert_eq(dock._nearest_free(gordon.position, dock.GORDON_RECT, dock.BODY_H, dock._clamp_gordon), gordon.position, "hors obstacle")
	assert_true(dock._near_fork(gordon.position), "a cote du chariot")


func test_the_forklift_speeds_up_gradually_and_brakes_quickly() -> void:
	await _make_dock(["car"], 1)
	_drive()
	_hold("move_left", 12)
	assert_true(dock._fork_velocity.length() < 50.0, "demarrage progressif")
	_hold("move_left", 30)
	assert_almost(dock._fork_velocity.length(), dock.FORK_SPEED, 0.001)
	assert_true(dock._fork_velocity.length() > Gordon.SPEED, "plus rapide que la marche")
	# 17 images sans direction : moins de 0,3 s
	for i in 17:
		dock._update_fork_drive(1.0 / 60.0)
	assert_eq(dock._fork_velocity, Vector2.ZERO)


func test_the_forklift_does_not_go_through_a_vehicle() -> void:
	await _make_dock(["truck_big"], 1)
	var truck: Vehicle = dock._parked[0]
	_drive()
	dock._fork.position = Vector2(truck.position.x - truck.get_width() / 2.0 - 40.0, truck.position.y - 4.0)
	_hold("move_right", 90)
	assert_false(dock._fork_blocked(dock._fork.position))
	assert_true(dock._fork.position.x < truck.position.x - truck.get_width() / 2.0)


func test_the_stage_ending_at_the_wheel_brings_gordon_back() -> void:
	await _make_dock(["car"], 1)
	_drive()
	dock._end_load_stage()
	assert_false(dock._driving)
	assert_true(gordon.visible)
	assert_true(gordon.frozen)


func test_the_forklift_is_pushed_out_when_a_vehicle_moves_up_over_it() -> void:
	await _make_dock(["car", "truck_med"], 1)
	dock._fork.position = Vector2(dock.COLUMN_X + 26.0, dock.COL_TOP + 64.0)
	dock._depart(dock._parked[0])
	await get_tree().create_timer(0.5).timeout
	var pos: Vector2 = dock._fork.position
	assert_false(dock._fork_blocked(pos), "le chariot est sorti de l'emprise du camion")
	assert_eq(dock._clamp_fork(pos), pos, "il reste dans les bornes")


func test_gordon_bumps_into_the_parked_forklift() -> void:
	await _make_dock(["car"], 1)
	gordon.position = dock._fork.position + Vector2(-40, -4)
	Input.action_press("move_right")
	for i in 60:
		await get_tree().physics_frame
	Input.action_release("move_right")
	assert_true(gordon.position.x > dock._fork.position.x - 26.0, "il a marche jusqu'au chariot")
	assert_true(gordon.position.x < dock._fork.position.x - 23.0, "il ne le traverse pas")


func test_gordon_can_get_on_from_all_four_sides() -> void:
	await _make_dock(["car"], 1)
	var sides := {"move_right": Vector2(-30, -4), "move_left": Vector2(30, -4),
			"move_down": Vector2(0, -34), "move_up": Vector2(0, 20)}
	for action in sides:
		gordon.velocity = Vector2.ZERO
		gordon.position = dock._fork.position + sides[action]
		Input.action_press(action)
		for i in 45:
			await get_tree().physics_frame
		Input.action_release(action)
		assert_eq(dock._current_action().get("type", ""), "enter", action)


func test_gordon_walks_away_after_getting_off() -> void:
	await _make_dock(["car"], 1)
	_drive()
	await get_tree().physics_frame
	dock._exit_fork()
	var feet := Rect2(gordon.position + dock.GORDON_RECT.position, dock.GORDON_RECT.size)
	var solid: Rect2 = dock._fork.solid_rect()
	assert_false(feet.intersects(solid), "hors du chariot")
	var from := gordon.position
	Input.action_press("move_left")
	for i in 20:
		await get_tree().physics_frame
	Input.action_release("move_left")
	assert_true(gordon.position.x < from.x - 10.0, "pas bloque")


func test_gordon_gets_off_clear_of_the_forklift_whatever_the_heading() -> void:
	await _make_dock(["car"], 1)
	for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_drive()
		dock._fork.set_heading(dir)
		dock._exit_fork()
		var feet := Rect2(gordon.position + dock.GORDON_RECT.position, dock.GORDON_RECT.size)
		assert_false(feet.intersects(dock._fork.solid_rect()), "hors du chariot")
		assert_true((gordon.position - dock._fork.position).dot(dir) <= 0.0, "a l'oppose des fourches")


func test_the_forklift_turns_as_soon_as_a_key_is_held() -> void:
	await _make_dock(["car"], 1)
	_drive()
	var actions := {"move_up": Vector2.UP, "move_left": Vector2.LEFT,
			"move_down": Vector2.DOWN, "move_right": Vector2.RIGHT}
	for action in actions:
		_hold(action, 1)
		assert_eq(dock._fork.heading, actions[action], action)


func test_gordon_does_not_go_through_the_vertical_forklift() -> void:
	await _make_dock(["car"], 1)
	dock._fork.set_heading(Vector2.UP)
	await frames(2)
	var fork: Vector2 = dock._fork.position
	await _walk("move_left", Vector2(40, -28))
	assert_true(gordon.position.x > fork.x + 13.0, "bloque a droite")
	await _walk("move_down", Vector2(0, -55))
	assert_true(gordon.position.y < fork.y - 29.0, "bloque au-dessus")


## Marche `steps` images de vraie physique avec cette touche enfoncee
func _walk(action: String, from: Vector2, steps := 50) -> void:
	gordon.velocity = Vector2.ZERO
	gordon.position = dock._fork.position + from
	Input.action_press(action)
	for i in steps:
		await get_tree().physics_frame
	Input.action_release(action)


func test_gordon_goes_through_no_part_of_the_forklift() -> void:
	await _make_dock(["car"], 1)
	var fork: Vector2 = dock._fork.position
	# haut de la caisse, des deux cotes, puis les fourches par le haut
	await _walk("move_left", Vector2(45, -18))
	assert_true(gordon.position.x > fork.x + 20.0, "bloque a droite")
	await _walk("move_right", Vector2(-45, -18))
	assert_true(gordon.position.x < fork.x - 20.0, "bloque a gauche")
	await _walk("move_down", Vector2(18, -50))
	assert_true(gordon.position.y < fork.y - 25.0, "bloque au-dessus des fourches")


func test_a_carried_box_is_put_on_the_forks_from_all_four_sides() -> void:
	await _make_dock(["car"], 4)
	var sides := {"move_right": Vector2(-30, -4), "move_left": Vector2(30, -4),
			"move_down": Vector2(0, -34), "move_up": Vector2(0, 20)}
	var count := 0
	for action in sides:
		var box := _take_head()
		await _walk(action, sides[action], 45)
		assert_eq(dock._current_action().get("type", ""), "fork_put", action)
		dock._interact()
		count += 1
		if count <= 3:
			assert_eq(dock._fork.boxes.size(), count)
			assert_eq(dock._fork.boxes[-1], box)
			assert_eq(box.get_parent(), dock._fork)
			assert_eq(box.scale, Vector2.ONE * dock.SMALL_SCALE)
			assert_null(dock._carried_box)
			assert_null(dock._minimap.carried)
		else:
			assert_eq(dock._fork.boxes.size(), 3, "4e colis refuse")
			assert_eq(dock._carried_box, box, "toujours en main")
		await frames(20)
	dock._release_carried()
	gordon.position = dock._fork.position + Vector2(0, 8)
	assert_eq(dock._current_action().get("type", ""), "enter", "mains vides : monter")


func test_no_box_is_put_by_hand_on_a_fragile_one() -> void:
	await _make_dock(["car"], 2)
	dock._dock[0].kind = GlobalGame.OrderKind.FRAGILE
	_take_head()
	gordon.position = dock._fork.position + Vector2(0, 8)
	dock._interact()
	assert_eq(dock._fork.boxes.size(), 1)
	await frames(20)
	var second := _take_head()
	gordon.position = dock._fork.position + Vector2(0, 8)
	assert_false(dock._current_action().can)
	dock._interact()
	assert_eq(dock._fork.boxes.size(), 1)
	assert_eq(dock._carried_box, second)


# --- mini-carte -------------------------------------------------------------------------

func test_the_minimap_reveals_the_address_only_while_carrying() -> void:
	await _make_dock(["car"], 2, 2)
	assert_true(dock._minimap.boxes.is_empty(), "la file n'apparait pas : on joue sur la memoire")
	assert_null(dock._minimap.carried)
	var head := _take_head()
	assert_eq(dock._minimap.carried, head, "l'adresse du colis porte clignote en or")
	assert_true(dock._minimap.boxes.is_empty())
	gordon.position = dock.SORT_SLOTS[0]
	dock._interact()
	assert_null(dock._minimap.carried, "depose : plus rien a la carte, le joueur memorise")


func test_the_minimap_keeps_loaded_addresses_in_the_vehicle_color() -> void:
	await _make_dock(["scooter", "truck_med"], 3)
	var scooter: Vehicle = dock._parked[0]
	_take_head()
	var first: Vector2 = dock._carried_box.address
	gordon.position = scooter.position + Vector2(0, 20)
	dock._interact()
	assert_false(scooter in dock._parked, "le scooter est parti")
	assert_eq(dock._minimap.loaded.size(), 1, "le point reste apres le depart")
	assert_eq(dock._minimap.loaded[0].address, first)
	assert_eq(dock._minimap.loaded[0].color, GlobalGame.VEHICLES["scooter"].color)
	await get_tree().create_timer(0.8).timeout
	# Au chariot
	var truck: Vehicle = dock._parked[0]
	_drive()
	_load_forks(1)
	var second: Vector2 = dock._fork.boxes[0].address
	assert_eq(dock._minimap.loaded.size(), 1, "sur le chariot : pas encore charge")
	dock._fork.position = truck.position + Vector2(0, 30)
	dock._interact()
	assert_eq(dock._minimap.loaded.size(), 2)
	assert_eq(dock._minimap.loaded[1].address, second)
	assert_eq(dock._minimap.loaded[1].color, GlobalGame.VEHICLES["truck_med"].color)
	assert_true(dock._minimap.boxes.is_empty(), "la file reste cachee")


func test_the_minimap_matches_the_city_map() -> void:
	await _make_dock(["car"], 2)
	var map: MiniMap = dock._minimap
	assert_eq(map.map_size, MiniMap.SIZE)
	assert_eq(map.grid.size(), City.GRID)
	assert_eq(map.depot, City.DEPOT / City.WORLD_SIZE)
	var address := Vector2(0.47, 0.13)
	var ci := CityLayout.customer_inter(address)
	var door := (CityLayout.inter(ci) + CityLayout.CUSTOMER_OFFSET) / City.WORLD_SIZE
	assert_eq(CityLayout.customer_map_pos(address), door, "meme carrefour et meme porte qu'en ville")


# --- fin de stage et minuteur -------------------------------------------------------------

func test_end_of_stage_loses_remaining_boxes_and_opens_the_step_2_summary() -> void:
	await _make_dock(["scooter"], 3)
	var scene_before := get_tree().current_scene
	var scooter: Vehicle = dock._parked[0]
	_take_head()
	var ca: int = dock._carried_box.ca
	gordon.position = scooter.position + Vector2(0, 20)
	dock._interact()
	assert_eq(GlobalGame.ca_trucked, ca, "le scooter plein est deja parti en ville")
	dock._end_load_stage()
	assert_false(dock._playing)
	assert_true(dock._dock.is_empty(), "les colis restants sont perdus")
	var summary := _last_summary()
	assert_true(summary != null, "le bilan du step 2 est ouvert")
	assert_eq(summary._title_key, "SUMMARY_TITLE_2")
	summary.confirm()
	# Le CA charge part en ville (step 3) : c'est City qui compte la livraison
	# et fait passer au niveau suivant
	assert_eq(GlobalGame.level, 1, "le niveau avance apres la livraison en ville")
	assert_eq(GlobalGame.ca_delivered, 0, "le CA n'est livre qu'en ville")
	assert_eq(GlobalGame.delivery_fleet.size(), 1, "le vehicule plein part en ville")
	await get_tree().create_timer(0.4).timeout
	assert_eq(get_tree().current_scene, scene_before, "test_mode : pas de changement de scene")
	assert_true(dock.is_inside_tree())


func test_the_stage_ends_as_soon_as_the_fleet_is_exhausted() -> void:
	await _make_dock(["scooter"], 3)
	var scooter: Vehicle = dock._parked[0]
	dock._update_load(0.1)
	assert_true(dock._playing, "un vehicule gare : le stage continue")
	_take_head()
	gordon.position = scooter.position + Vector2(0, 20)
	dock._interact()
	dock._update_load(0.1)
	assert_false(dock._playing, "plus de vehicule gare ni attendu")
	assert_true(dock._dock.is_empty(), "les colis restants sont perdus")
	assert_true(_last_summary() != null, "le bilan du step 2 est ouvert")


func test_the_stage_timer_counts_down() -> void:
	await _make_dock(["car"], 1)
	dock._stage_time = 10.0
	dock._update_load(1.0)
	assert_almost(dock._stage_time, 9.0)


# --- passage, attente, chrono ----------------------------------------------------------

func test_the_forklift_passes_comfortably_between_two_trucks() -> void:
	await _make_dock(["truck_big", "truck_big"], 1)
	assert_eq(dock._parked.size(), 2)
	var top: float = dock._parked[0].position.y
	var bottom: float = dock._parked[1].position.y
	var free := range(int(top), int(bottom)).filter(func(y): return !dock._fork_blocked(Vector2(dock.COLUMN_X, y)))
	assert_true(free.size() >= 24, "couloir large : %d px" % free.size())


func test_the_next_vehicle_waits_for_gordon_or_the_fork_with_a_mark() -> void:
	for who in ["gordon", "fork"]:
		await _make_dock(["car"], 1)
		var spot := Vector2(dock.COLUMN_X, dock.COL_TOP + 100.0)
		dock._queue.append("car")
		var ground: float = dock._column_cursor() + dock._vehicle_height("car")
		spot.y = ground - 2.0
		if who == "gordon":
			gordon.position = spot
		else:
			dock._fork.position = spot
		dock._enter_next()
		assert_eq(dock._parked.size(), 1, who)
		assert_true(dock._wait_mark.visible, who)
		gordon.position = Vector2(150, 250)
		dock._fork.position = dock.FORK_START
		dock._enter_next()
		assert_eq(dock._parked.size(), 2, who)
		assert_false(dock._wait_mark.visible, who)
		# Gordon revenu sous le vehicule pendant la manoeuvre : ecarte a l'arrivee
		gordon.position = Vector2(dock.COLUMN_X, ground - 4.0)
		await get_tree().create_timer(0.8).timeout
		assert_false(Rect2(gordon.position + dock.GORDON_RECT.position, dock.GORDON_RECT.size).intersects(
				dock._body_rect("car", Vector2(dock.COLUMN_X, ground), dock.BODY_H)), who)
		dock.queue_free()
		await frames(2)


func test_the_stage_time_is_twelve_seconds_per_box() -> void:
	await _make_dock(["car"], 4)
	assert_between(dock._stage_time, dock.TIME_BASE + 4 * dock.TIME_PER_BOX - 1.0, dock.TIME_BASE + 4 * dock.TIME_PER_BOX)
	assert_eq(dock.TIME_PER_BOX, 12.0)


func test_the_stage_time_has_a_base_except_without_any_box() -> void:
	await _make_dock(["car"], 1)
	assert_almost(dock.stage_duration(1, 1, 0.85), 17.0, 0.001)
	assert_almost(dock.stage_duration(0, 1, 1.0), 0.0, 0.001)


func test_the_time_left_pays_nothing_at_the_dock() -> void:
	await _make_dock(["car"], 1)
	var vehicle: Vehicle = dock._parked[0]
	_take_head()
	gordon.position = vehicle.position + Vector2(0, 8)
	dock._interact()
	dock._stage_time = 7.5
	dock._update_load(0.1)
	assert_eq(GlobalGame.ca_delivered, 0)
	assert_eq(GlobalGame.dock_time_left, 7)


func test_nothing_loaded_skips_the_round_and_keeps_the_level() -> void:
	await _make_dock(["scooter"], 2)
	dock._end_load_stage()
	assert_false(dock._has_deliveries())
	var summary := _last_summary()
	assert_true(summary.notes.size() == 2, "message explicite")
	summary.confirm()
	assert_eq(GlobalGame.level, 1)
	assert_true(GlobalGame.returning_from_city)


# --- file des vehicules, tournee groupee et zone de tri ----------------------------------

func test_the_fleet_strip_shows_the_vehicles_still_outside() -> void:
	var fleet: Array[String] = ["truck_big", "truck_big", "truck_big", "truck_big", "truck_big", "car"]
	await _make_dock(fleet.duplicate(), 1)
	var outside := fleet.slice(dock._parked.size())
	assert_true(dock._parked.size() >= 2 and !outside.is_empty(), "une partie attend dehors")
	assert_eq(dock._fleet_queue.kinds, outside)
	assert_false(dock._fleet_queue.get_rect().intersects((dock._hud_root.get_node("InfoPanel") as Control).get_rect()), "file sous le panneau NIVEAU")


func test_the_fleet_strip_is_empty_when_everyone_is_in() -> void:
	await _make_dock(["car"], 1)
	assert_true(dock._fleet_queue.kinds.is_empty())


func _quarters_of(addresses: Array) -> Dictionary:
	var found := {}
	for address in addresses:
		found[CityLayout.quarter(address)] = true
	return found


func test_a_cycle_draws_two_districts_up_to_eight_boxes_then_three() -> void:
	for count in [8, 9]:
		var addresses := CityLayout.draw_addresses(count)
		assert_eq(addresses.size(), count)
		assert_true(_quarters_of(addresses).size() <= CityLayout.quarter_count(count))
		var distinct := {}
		for address in addresses:
			distinct[address] = true
		assert_eq(distinct.size(), count, "adresses distinctes")
	assert_eq(CityLayout.quarter_count(8), 2)
	assert_eq(CityLayout.quarter_count(9), 3)


func test_an_address_is_reused_only_when_the_districts_are_full() -> void:
	var quarters: Array[Vector2i] = [Vector2i(1, 0)]
	var taken: Array[Vector2] = []
	for i in 5:
		taken.append(CityLayout.random_address_in(quarters, taken))
	assert_eq(_quarters_of(taken).keys(), [Vector2i(1, 0)])
	var distinct := {}
	for address in taken:
		distinct[address] = true
	assert_eq(distinct.size(), 4)


func test_the_dock_groups_the_addresses_of_the_cycle() -> void:
	await _make_dock(["car"], 8)
	var addresses: Array = dock._dock.map(func(box): return box.address)
	assert_true(_quarters_of(addresses).size() <= 2)


func test_route_bonus_rewards_the_same_district() -> void:
	await _make_dock(["car"], 1)
	var a := Vector2(0, 0)
	var b := Vector2(1, 0)
	var c := Vector2(0, 1)
	var d := Vector2(1, 1)
	assert_eq(dock.route_bonus([a, a] as Array[Vector2]), 40)
	assert_eq(dock.route_bonus([a, b] as Array[Vector2]), 0)
	assert_eq(dock.route_bonus([a, a, a, b] as Array[Vector2]), 30)
	assert_eq(dock.route_bonus([a, a, b, c] as Array[Vector2]), 0)
	assert_eq(dock.route_bonus([a, a, a, a, c, d] as Array[Vector2]), 40)
	assert_eq(dock.route_bonus([a] as Array[Vector2]), 0)


func test_a_grouped_round_is_paid_at_the_end_of_the_stage() -> void:
	await _make_dock(["car"], 2)
	for box in dock._dock:
		box.address = Vector2(0, 0)
	var vehicle: Vehicle = dock._parked[0]
	for i in 2:
		_take_head()
		gordon.position = vehicle.position + Vector2(0, 10)
		dock._interact()
	assert_eq(dock._bonus, 40)
	var delivered := GlobalGame.ca_delivered
	dock._end_load_stage()
	assert_eq(GlobalGame.ca_delivered, delivered + 40)


func test_a_box_can_be_dropped_and_picked_up_again() -> void:
	await _make_dock(["car"], 2, 2)
	var box := _take_head()
	gordon.position = dock.SORT_SLOTS[0]
	dock._interact()
	assert_null(dock._carried_box)
	assert_null(dock._minimap.carried)
	assert_eq(box.position, dock.SORT_SLOTS[0])
	dock._interact()
	assert_eq(dock._carried_box, box)
	assert_eq(dock._minimap.carried, box)
	assert_true(dock._sorted.is_empty())


func test_a_used_slot_takes_no_second_box() -> void:
	await _make_dock(["car"], 2, 2)
	var first := _take_head()
	gordon.position = dock.SORT_SLOTS[0]
	dock._interact()
	await frames(20)
	var second := _take_head()
	gordon.position = dock.SORT_SLOTS[0]
	dock._interact()
	assert_eq(dock._carried_box, second)
	assert_eq(dock._sorted[0], first)


func test_a_box_on_the_floor_keeps_the_stage_running_then_is_lost() -> void:
	await _make_dock(["car"], 1, 2)
	_take_head()
	gordon.position = dock.SORT_SLOTS[1]
	dock._interact()
	dock._update_load(0.1)
	assert_true(dock._playing)
	dock._end_load_stage()
	assert_true(dock._sorted.is_empty())
	assert_true(dock._summary_rows(1).has(["SUMMARY_LOST_BOXES", 1]))
	assert_eq(GlobalGame.dock_time_left, 0, "un colis perdu annule le bonus de temps")


# --- zone de tri au volant ----------------------------------------------------------------

## Au volant avec n colis sur les fourches, chariot arrete sur la place
func _drive_to_slot(n: int, slot: int) -> void:
	_drive()
	_load_forks(n)
	dock._fork.position = dock.SORT_SLOTS[slot]


func test_the_forklift_drops_its_top_box_and_takes_it_back() -> void:
	await _make_dock(["car"], 3, 2)
	_drive_to_slot(2, 0)
	var bottom: Box = dock._fork.boxes[0]
	var top: Box = dock._fork.boxes[1]
	dock._interact()
	assert_eq(dock._fork.boxes.size(), 1)
	assert_eq(dock._sorted[0], top)
	assert_eq(top.get_parent(), dock._world)
	assert_eq(top.position, dock.SORT_SLOTS[0])
	assert_eq(top.scale, Vector2.ONE * dock.SMALL_SCALE)
	assert_eq(dock._minimap.carried, bottom)
	dock._interact()
	assert_eq(dock._fork.boxes[-1], top)
	assert_eq(dock._minimap.carried, top)
	assert_true(dock._sorted.is_empty())


func test_a_box_dropped_from_the_forklift_is_taken_by_hand() -> void:
	await _make_dock(["car"], 2, 2)
	_drive_to_slot(1, 0)
	var box: Box = dock._fork.boxes[0]
	dock._interact()
	dock._exit_fork()
	gordon.position = dock.SORT_SLOTS[0]
	dock._interact()
	assert_eq(dock._carried_box, box)


func test_empty_forks_do_nothing_on_a_free_slot() -> void:
	await _make_dock(["car"], 2)
	_drive_to_slot(0, 0)
	assert_true(dock._current_action().is_empty())


func test_a_fragile_top_refuses_a_used_slot_but_can_be_dropped() -> void:
	await _make_dock(["car"], 3, 2)
	_drive_to_slot(1, 0)
	var first: Box = dock._fork.boxes[0]
	dock._interact()
	dock._dock[0].kind = GlobalGame.OrderKind.FRAGILE
	_load_forks(1)
	var fragile: Box = dock._fork.boxes[0]
	dock._fork.position = dock.SORT_SLOTS[0]
	assert_false(dock._current_action().can)
	dock._interact()
	assert_eq(dock._sorted[0], first)
	assert_eq(dock._fork.boxes.size(), 1)
	dock._fork.position = dock.SORT_SLOTS[1]
	dock._interact()
	assert_eq(dock._sorted[1], fragile)
	assert_true(dock._fork.is_empty())


func test_full_forks_take_nothing_from_the_sorting_zone() -> void:
	await _make_dock(["car"], 4, 2)
	_drive_to_slot(1, 0)
	var first: Box = dock._fork.boxes[0]
	dock._interact()
	_load_forks(3)
	dock._fork.position = dock.SORT_SLOTS[0]
	assert_false(dock._current_action().can)
	dock._interact()
	assert_eq(dock._sorted[0], first)
	assert_eq(dock._fork.boxes.size(), 3)


func test_a_box_dropped_from_the_forklift_is_lost_at_the_end() -> void:
	await _make_dock(["car"], 1)
	_drive_to_slot(1, 1)
	dock._interact()
	dock._update_load(0.1)
	assert_true(dock._playing)
	dock._end_load_stage()
	assert_true(dock._sorted.is_empty())
	assert_true(dock._summary_rows(1).has(["SUMMARY_LOST_BOXES", 1]))


# --- colis speciaux ----------------------------------------------------------------------

## Au volant, prend le colis de tete avec ce type
func _stack_head(kind: int) -> Box:
	var box: Box = dock._dock[0]
	box.kind = kind
	if !dock._driving:
		_drive()
	_load_forks(1)
	return box


func test_nothing_goes_on_top_of_a_fragile_box() -> void:
	await _make_dock(["car"], 2)
	_stack_head(GlobalGame.OrderKind.FRAGILE)
	await frames(20)
	_stack_head(GlobalGame.OrderKind.NORMAL)
	assert_eq(dock._fork.boxes.size(), 1)
	assert_eq(dock._dock.size(), 1)


func test_a_fragile_box_goes_on_top_of_a_normal_one() -> void:
	await _make_dock(["car"], 2)
	_stack_head(GlobalGame.OrderKind.NORMAL)
	await frames(20)
	_stack_head(GlobalGame.OrderKind.FRAGILE)
	assert_eq(dock._fork.boxes.size(), 2)


func test_a_giant_box_slows_gordon_until_it_is_loaded() -> void:
	await _make_dock(["car"], 1)
	dock._dock[0].kind = GlobalGame.OrderKind.GIANT
	_take_head()
	assert_almost(gordon.carry_factor, 0.65, 0.001)
	gordon.position = dock._parked[0].position + Vector2(0, 10)
	dock._interact()
	assert_almost(gordon.carry_factor, 1.0, 0.001)


func test_the_express_bonus_needs_a_quick_load() -> void:
	await _make_dock(["truck_big"], 3, 2)
	var vehicle: Vehicle = dock._parked[0]
	# adresses dispersees et vehicule jamais plein : seul l'express compte
	for box in dock._dock:
		box.kind = GlobalGame.OrderKind.GOLD
	_take_head()
	gordon.position = vehicle.position + Vector2(0, 10)
	dock._interact()
	assert_eq(dock._bonus, 25)
	await frames(20)
	_take_head()
	dock._update_express(7.0)
	gordon.position = vehicle.position + Vector2(0, 10)
	dock._interact()
	assert_eq(dock._bonus, 25, "trop tard")
	await frames(20)
	_take_head()
	gordon.position = dock.SORT_SLOTS[0]
	dock._interact()
	dock._interact()
	gordon.position = vehicle.position + Vector2(0, 10)
	dock._interact()
	assert_eq(dock._bonus, 25, "perdu par un passage au sol")


# --- chocs ---------------------------------------------------------------------------

func test_a_fast_crash_damages_a_fragile_box_only_once() -> void:
	await _make_dock(["truck_big"], 1)
	var truck: Vehicle = dock._parked[0]
	dock._dock[0].ca = 100
	var box := _stack_head(GlobalGame.OrderKind.FRAGILE)
	var start := Vector2(truck.position.x - truck.get_width() / 2.0 - 60.0, truck.position.y - 4.0)
	for i in 2:
		dock._fork.position = start
		_hold("move_right", 60)
		assert_eq(box.ca, 50)


func test_a_wall_does_no_damage() -> void:
	await _make_dock(["car"], 1)
	dock._dock[0].ca = 100
	var box := _stack_head(GlobalGame.OrderKind.FRAGILE)
	dock._fork.position = Vector2(150, dock.WALL_H + 50.0)
	_hold("move_up", 60)
	assert_eq(box.ca, 100)


# --- vehicule presse ----------------------------------------------------------------------

func _fill_car(seconds_before: float) -> void:
	for box in dock._dock:
		box.address = Vector2(0, 0)
	var vehicle: Vehicle = dock._parked[0]
	vehicle.start_hurry(18.0)
	vehicle.tick_hurry(seconds_before)
	for i in 2:
		_take_head()
		gordon.position = vehicle.position + Vector2(0, 10)
		dock._interact()


func test_a_hurried_car_filled_in_time_pays() -> void:
	await _make_dock(["car"], 2)
	_fill_car(1.0)
	assert_eq(dock._bonus, 40 + 16, "tournee parfaite et a l heure")


func test_a_hurried_car_filled_too_late_pays_nothing_more() -> void:
	await _make_dock(["car"], 2)
	_fill_car(20.0)
	assert_eq(dock._bonus, 40)


func test_no_vehicle_is_in_a_hurry_before_level_3() -> void:
	await _make_dock(["car"], 1, 2)
	for i in 40:
		dock._roll_hurry(dock._parked[0])
	assert_true(!dock._parked[0].has_meta("hurry") and !dock._parked[0].is_hurried())


func test_a_column_relayout_does_not_restart_the_hurry() -> void:
	await _make_dock(["car"], 1)
	var vehicle: Vehicle = dock._parked[0]
	vehicle.set_meta("hurry", true)
	dock._park(vehicle)
	vehicle.tick_hurry(5.0)
	dock._park(vehicle)
	assert_almost(vehicle.hurry_left, 13.0, 0.001)


# --- evenements --------------------------------------------------------------------------

func test_the_clock_adds_time_and_the_coffee_boosts() -> void:
	await _make_dock(["car"], 1)
	var time: float = dock._stage_time
	for kind in ["clock", "coffee"]:
		dock._spawn_powerup(kind, gordon.position)
	dock._update_events(0.0)
	assert_almost(dock._stage_time, time + 10.0, 0.001)
	assert_true(gordon.boost_time > 0.0)
	assert_true(dock._powerups.is_empty())


func test_a_puddle_makes_gordon_slip_until_the_stage_ends() -> void:
	await _make_dock(["car"], 1)
	dock._spawn_puddle(gordon.position)
	dock._update_events(0.0)
	assert_true(gordon.slippery)
	dock._end_load_stage()
	assert_true(!gordon.slippery)


func test_nothing_appears_at_level_1() -> void:
	await _make_dock(["car"], 1)
	dock._update_events(100.0)
	assert_true(dock._powerups.is_empty() and dock._puddles.is_empty())


func test_the_time_per_box_shrinks_with_the_level() -> void:
	await _make_dock(["car"], 1)
	assert_almost(dock.time_per_box(1), 12.0, 0.001)
	assert_almost(dock.time_per_box(5), 10.0, 0.001)
	assert_almost(dock.time_per_box(30), 9.0, 0.001)


func test_the_time_left_is_kept_for_the_delivery() -> void:
	await _make_dock(["car"], 1)
	dock._stage_time = 42.5
	dock._dock.clear()
	dock._end_load_stage()
	assert_eq(GlobalGame.dock_time_left, 42)


# --- quai dezoome ----------------------------------------------------------------------

func test_the_dock_is_wide_and_seen_from_further() -> void:
	await _make_dock(["truck_big"], 1)
	assert_true(dock.COLUMN_X - dock.RACK_X >= 550.0, "long trajet")
	var camera: Camera2D = dock.get_node("%Camera")
	assert_almost(camera.zoom.x, dock.ZOOM, 0.001)
	assert_almost(camera.zoom.y, dock.ZOOM, 0.001)
	assert_eq(camera.position, dock.WORLD / 2.0)
	assert_almost(dock.WORLD.x * dock.ZOOM, dock.SCREEN.x, 0.001)


func test_the_queue_stays_below_the_minimap_on_screen() -> void:
	await _make_dock(["car"], 12)
	var map: Rect2 = dock._minimap.get_global_rect()
	var top: Vector2 = dock._to_screen(dock.RACK_RECT.position)
	assert_true(top.y >= map.end.y, "file a %d, mini-carte jusqu'a %d" % [top.y, map.end.y])
	var label: Label = dock._rack_label
	assert_eq(label.get_parent(), dock._texts)
	assert_false(label.get_global_rect().intersects(map), "+N lisible")


func test_world_texts_are_shown_at_their_normal_size() -> void:
	await _make_dock(["car"], 1)
	var vehicle: Vehicle = dock._parked[0]
	dock._float_text("DOCK_HURRY", vehicle.position, Ui.COLOR_RED)
	var label: Label = dock._texts.get_child(dock._texts.get_child_count() - 1)
	assert_eq(label.scale, Vector2.ONE)
	assert_eq(dock._texts.layer, 5)
	assert_almost(label.position.x + label.size.x / 2.0, vehicle.position.x * dock.ZOOM, 1.0)
	var plate: Label = vehicle.get_node("LoadLabel")
	assert_almost(plate.scale.x * dock.ZOOM, 1.0, 0.001)


func test_dock_bonus_follows_difficulty() -> void:
	await _make_dock(["car"], 1)
	GlobalGame.difficulty = GlobalGame.Difficulty.HARD
	dock._add_bonus(20, "DOCK_ON_TIME", Vector2.ZERO)
	assert_eq(dock._bonus, 30)


func test_the_stage_plays_its_own_music_in_a_loop() -> void:
	assert_eq(GlobalAudio._music_name, "dock")
	var stream := load(GlobalAudio.MUSIC_PATH % "dock") as AudioStreamOggVorbis
	assert_not_null(stream)
	assert_true(stream.loop, "en boucle")


# --- lancer les colis --------------------------------------------------------------

## Gordon prend le colis de tete puis le lance vers la droite, pour qu'il
## tombe en `target` ; l'arrivee est forcee sans attendre le vol
func _throw_at(target: Vector2, distance := 70.0) -> Box:
	var box := _take_head()
	gordon.facing = Vector2.RIGHT
	gordon.position = target - Vector2(distance, 0)
	dock._throw_box(distance)
	return box


func _car_middle(car: Vehicle) -> Vector2:
	return car.position + Vector2(0, -10)


func test_a_thrown_box_is_loaded_in_flight() -> void:
	await _make_dock(["truck_big"], 3)
	var truck: Vehicle = dock._parked[0]
	var box := _throw_at(_car_middle(truck))
	assert_eq(dock._carried_box, null)
	assert_false(gordon.holds_load)
	assert_true(dock._flying.has(box))
	await get_tree().create_timer(0.6).timeout
	assert_true(dock._flying.is_empty())
	assert_true(truck.loaded.has(box))
	assert_eq(dock._bonus, 0, "lancer court")


func test_only_a_long_throw_pays_a_bonus() -> void:
	await _make_dock(["truck_big"], 3)
	var truck: Vehicle = dock._parked[0]
	var box := _throw_at(_car_middle(truck), 150.0)
	dock._land_box(box)
	assert_eq(dock._bonus, GlobalGame.scale_points(5))


func test_a_missed_box_stays_on_the_floor_and_is_picked_up_again() -> void:
	await _make_dock(["car"], 3)
	var box := _throw_at(Vector2(300, 200))
	dock._land_box(box)
	assert_true(dock._floor_boxes.has(box))
	assert_eq(box.position, Vector2(300, 200))
	gordon.position = box.position + Vector2(5, 0)
	dock._interact()
	assert_eq(dock._carried_box, box)
	assert_true(dock._floor_boxes.is_empty())


func test_a_missed_box_stays_within_the_walls_and_out_of_the_column() -> void:
	await _make_dock(["car"], 3)
	var box := _take_head()
	gordon.facing = Vector2.UP
	gordon.position = Vector2(300, dock.WALL_H + 20.0)
	dock._throw_box(180.0)
	dock._land_box(box)
	assert_true(box.position.y >= dock.WALL_H + 8.0)
	box = _throw_at(Vector2(700, 390), 70.0)
	dock._land_box(box)
	assert_true(box.position.x <= dock.FLOOR_MAX_X and box.position.y <= 375.0)


func test_a_full_vehicle_does_not_catch_a_box() -> void:
	await _make_dock(["car"], 4)
	var car: Vehicle = dock._parked[0]
	var box := _throw_at(_car_middle(car))
	# rempli pendant le vol
	car.capacity = 0
	dock._land_box(box)
	assert_true(car.loaded.is_empty())
	assert_true(dock._floor_boxes.has(box))


func test_a_fragile_box_breaks_on_the_floor() -> void:
	await _make_dock(["car"], 2)
	dock._dock[0].kind = GlobalGame.OrderKind.FRAGILE
	var box := _throw_at(Vector2(300, 200))
	dock._land_box(box)
	assert_true(dock._floor_boxes.is_empty())
	assert_eq(dock._broken, 1)
	assert_true(GlobalGame.product_broken)
	dock._end_load_stage()
	assert_eq(dock._summary_rows(2).filter(func(r): return r[0] == "SUMMARY_LOST_BOXES")[0][1], 2)
	assert_eq(GlobalGame.dock_time_left, 0)


func test_a_giant_box_cannot_be_thrown() -> void:
	await _make_dock(["car"], 2)
	dock._dock[0].kind = GlobalGame.OrderKind.GIANT
	var box := _take_head()
	assert_false(gordon.holds_load)
	_press_honk()
	dock._throw_box(100.0)
	assert_eq(dock._carried_box, box)
	assert_true(dock._flying.is_empty())


func test_the_throw_key_does_not_honk_with_a_box_in_hand() -> void:
	await _make_dock(["car"], 3)
	var car: Vehicle = dock._parked[0]
	_take_head()
	gordon.position = dock._load_zone(car).get_center()
	dock._interact()
	await frames(20)
	_take_head()
	gordon.position = dock._load_zone(car).get_center()
	_press_honk()
	assert_true(dock._parked.has(car))
	assert_true(gordon.holds_load)


func test_the_stage_waits_for_a_box_in_flight() -> void:
	await _make_dock(["truck_big"], 1)
	var truck: Vehicle = dock._parked[0]
	_throw_at(_car_middle(truck))
	dock._update_load(0.01)
	assert_true(dock._playing)
	await get_tree().create_timer(0.6).timeout
	dock._update_load(0.01)
	assert_false(dock._playing)
	assert_eq(GlobalGame.delivery_fleet[0].boxes.size(), 1)


func test_the_time_running_out_lands_the_box_in_flight() -> void:
	await _make_dock(["truck_big"], 1)
	var truck: Vehicle = dock._parked[0]
	_throw_at(_car_middle(truck))
	dock._stage_time = 0.0
	dock._update_load(0.01)
	assert_false(dock._playing)
	assert_true(dock._flying.is_empty())
	assert_eq(GlobalGame.delivery_fleet[0].boxes.size(), 1)


func test_the_sorting_zone_is_open_from_level_1() -> void:
	await _make_dock(["car"], 2)
	var box := _take_head()
	gordon.position = dock.SORT_SLOTS[0]
	assert_eq(dock._sort_slot_near(true), 0)
	dock._interact()
	assert_null(dock._carried_box)
	assert_eq(dock._sorted[0], box)
	dock._interact()
	assert_eq(dock._carried_box, box)




func test_hud_panels_never_overlap() -> void:
	var locale := TranslationServer.get_locale()
	await _make_dock(["car"], 2)
	var score: Control = dock._hud_root.get_node("ScorePanel")
	var info: Control = dock._hud_root.get_node("InfoPanel")
	for lang in ["en", "fr"]:
		TranslationServer.set_locale(lang)
		GlobalGame.level = 12
		GlobalGame.score = 99999
		dock._refresh_hud()
		await frames(3)
		var left: Rect2 = score.get_global_rect()
		var right: Rect2 = info.get_global_rect()
		assert_true(left.position.x >= 0.0 and right.end.x <= 480.0, "%s %s %s" % [lang, left, right])
		assert_true(right.position.x - left.end.x >= 4.0, "%s %s %s" % [lang, left, right])
		assert_eq(left.size.y, right.size.y, "meme hauteur " + lang)
	TranslationServer.set_locale(locale)
