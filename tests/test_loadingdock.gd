extends TestCase

## Quai de chargement (step 2, scene LoadingDock) : file FIFO des colis
## transferes par l'entrepot, prise de la tete de file, chargement a la main
## ou au transpalette, depart des vehicules pleins, mini-carte, bilan et
## minuteur. La scene reelle est instanciee ; _process est coupe et les
## tests appellent _update_load / _interact a la main.

var dock: Node2D
var gordon: Gordon


func after_each() -> void:
	if dock != null and is_instance_valid(dock):
		dock.queue_free()
		await frames(2)
	dock = null
	gordon = null
	GlobalGame.test_mode = false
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
func _make_dock(fleet: Array[String], n_boxes: int) -> Node2D:
	GlobalGame.test_mode = true
	GlobalGame.reset_game()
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


# --- tactile --------------------------------------------------------------------------

func test_the_touch_buttons_have_no_dash_nor_throw() -> void:
	await _make_dock(["car"], 1)
	var controls := dock.get_children().filter(func(n): return n is TouchControls)
	assert_eq(controls.size(), 1)
	var actions: Array = controls[0]._buttons.map(func(b): return b.action)
	actions.sort()
	assert_eq(actions, ["action", "pause"])
	assert_true(controls[0].joystick, "le joystick reste pour se deplacer")


# --- file de colis (rack de gauche) ----------------------------------------------------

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
			assert_true(Rect2(Vector2.ZERO, dock.SCREEN).encloses(used), "%s : dessin %s" % [kind, used])
		var body: Rect2 = dock._body_rect(kind, vehicle.position, vehicle.body_size.y)
		assert_true(Rect2(Vector2.ZERO, dock.SCREEN).encloses(body), "%s : emprise %s" % [kind, body])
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


# --- transpalette -----------------------------------------------------------------------

func test_the_pallet_jack_carries_three_boxes_then_unloads_into_a_vehicle() -> void:
	await _make_dock(["truck_med"], 3)
	var truck: Vehicle = dock._parked[0]
	for i in 3:
		_take_head()
		gordon.position = dock._pallet.position + Vector2(0, 16)
		dock._interact()
	assert_eq(dock._pallet.boxes.size(), 3, "3 colis sur les fourches")
	assert_true(dock._dock.is_empty())
	# Transpalette pousse a cote du camion (PALLET_TO_VEHICLE), Gordon devant
	dock._pallet.position = truck.position + Vector2(0, 30)
	gordon.position = truck.position + Vector2(0, 20)
	dock._interact()
	assert_eq(truck.loaded.size(), 3)
	assert_eq(truck.ca_loaded(), 90)
	assert_true(dock._pallet.is_empty())


func test_the_pallet_jack_unloads_at_the_rear_of_a_truck() -> void:
	await _make_dock(["truck_big"], 1)
	var truck: Vehicle = dock._parked[0]
	_take_head()
	gordon.position = dock._pallet.position + Vector2(0, 16)
	dock._interact()
	# Au cul du camion (cote gauche), Gordon pousse depuis la gauche
	dock._pallet.position = truck.position + Vector2(-truck.get_width() / 2.0 - 12.0, -10)
	assert_false(dock._pallet_blocked(dock._pallet.position))
	gordon.position = dock._pallet.position + Vector2(-14, 0)
	dock._update_marker()
	assert_true(dock._marker.visible, "la fleche signale le dechargement")
	dock._interact()
	assert_eq(truck.loaded.size(), 1)
	assert_true(dock._pallet.is_empty())


func test_the_pallet_jack_is_pushed_out_when_a_vehicle_moves_up_over_it() -> void:
	await _make_dock(["car", "truck_med"], 1)
	dock._pallet.position = Vector2(430, 134)
	dock._depart(dock._parked[0])
	await get_tree().create_timer(0.5).timeout
	var pos: Vector2 = dock._pallet.position
	assert_false(dock._pallet_blocked(pos), "le transpalette est sorti de l'emprise du camion")
	assert_eq(dock._clamp_pallet(pos), pos, "il reste dans les bornes")


# --- mini-carte -------------------------------------------------------------------------

func test_the_minimap_reveals_the_address_only_while_carrying() -> void:
	await _make_dock(["car"], 2)
	assert_true(dock._minimap.boxes.is_empty(), "la file n'apparait pas : on joue sur la memoire")
	assert_null(dock._minimap.carried)
	var head := _take_head()
	assert_eq(dock._minimap.carried, head, "l'adresse du colis porte clignote en or")
	assert_true(dock._minimap.boxes.is_empty())
	gordon.position = dock._pallet.position + Vector2(0, 16)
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
	# Au transpalette
	var truck: Vehicle = dock._parked[0]
	_take_head()
	var second: Vector2 = dock._carried_box.address
	gordon.position = dock._pallet.position + Vector2(0, 16)
	dock._interact()
	assert_eq(dock._minimap.loaded.size(), 1, "sur le transpalette : pas encore charge")
	dock._pallet.position = truck.position + Vector2(0, 30)
	gordon.position = truck.position + Vector2(0, 20)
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

func test_the_pallet_jack_passes_comfortably_between_two_trucks() -> void:
	await _make_dock(["truck_big", "truck_big"], 1)
	assert_eq(dock._parked.size(), 2)
	var top: float = dock._parked[0].position.y
	var bottom: float = dock._parked[1].position.y
	var free := range(int(top), int(bottom)).filter(func(y): return !dock._pallet_blocked(Vector2(dock.COLUMN_X, y)))
	assert_true(free.size() >= 24, "couloir large : %d px" % free.size())


func test_the_next_vehicle_waits_for_gordon_or_the_pallet_with_a_mark() -> void:
	for who in ["gordon", "pallet"]:
		await _make_dock(["car"], 1)
		var spot := Vector2(dock.COLUMN_X, dock.COL_TOP + 100.0)
		dock._queue.append("car")
		var ground: float = dock._column_cursor() + dock._vehicle_height("car")
		spot.y = ground - 2.0
		if who == "gordon":
			gordon.position = spot
		else:
			dock._pallet.position = spot
		dock._enter_next()
		assert_eq(dock._parked.size(), 1, who)
		assert_true(dock._wait_mark.visible, who)
		gordon.position = Vector2(150, 200)
		dock._pallet.position = dock.PALLET_START
		dock._enter_next()
		assert_eq(dock._parked.size(), 2, who)
		assert_false(dock._wait_mark.visible, who)
		# Gordon revenu sous le vehicule pendant la manoeuvre : ecarte a l'arrivee
		gordon.position = Vector2(dock.COLUMN_X, ground - 4.0)
		await get_tree().create_timer(0.8).timeout
		assert_false(Rect2(gordon.position + Vector2(-6, -6), Vector2(12, 6)).intersects(
				dock._body_rect("car", Vector2(dock.COLUMN_X, ground), dock.BODY_H)), who)
		dock.queue_free()
		await frames(2)


func test_the_stage_time_is_ten_seconds_per_box() -> void:
	await _make_dock(["car"], 4)
	assert_between(dock._stage_time, 39.0, 40.0)


func test_a_time_bonus_is_paid_only_when_every_box_is_loaded() -> void:
	await _make_dock(["car"], 1)
	var vehicle: Vehicle = dock._parked[0]
	_take_head()
	gordon.position = vehicle.position + Vector2(0, 8)
	dock._interact()
	dock._stage_time = 7.5
	dock._update_load(0.1)
	assert_eq(GlobalGame.ca_delivered, 7)
	assert_eq(GlobalGame.score, 7)
	assert_true(["SUMMARY_TIME_BONUS", 7] in _last_summary()._rows)


func test_nothing_loaded_skips_the_round_and_keeps_the_level() -> void:
	await _make_dock(["scooter"], 2)
	dock._end_load_stage()
	assert_false(dock._has_deliveries())
	var summary := _last_summary()
	assert_true(summary.notes.size() == 2, "message explicite")
	summary.confirm()
	assert_eq(GlobalGame.level, 1)
	assert_true(GlobalGame.returning_from_city)
