extends TestCase

## Step 3 : vraie scene City.tscn. Deux vehicules (voiture puis scooter).

var _city: City


func before_each() -> void:
	GlobalGame.dock_time_left = 0
	GlobalGame.delivery_fleet.assign([
		{"kind": "car", "boxes": [{"ca": 30, "address": Vector2(0.5, 0.5)}, {"ca": 10, "address": Vector2(0.2, 0.2)}]},
		{"kind": "scooter", "boxes": [{"ca": 30, "address": Vector2(0.8, 0.8)}]},
	])
	_city = load("res://src/Levels/City.tscn").instantiate()
	_city.map_enabled = false
	add_child(_city)
	_city.set_process(false)
	_city.set_physics_process(false)


func after_each() -> void:
	get_tree().paused = false
	for action in ["action", "vehicle", "throw", "gps", "move_up", "move_down", "move_left", "move_right"]:
		Input.action_release(action)
	_city.queue_free()
	await frames()


func _deliver_one(index: int) -> void:
	_city._deliver(_city._customers[index])
	# Retour au parking simule, pour enchainer les vehicules
	if _city._returning:
		_city._next_vehicle()


func test_vehicles_parked_and_customers_built() -> void:
	assert_eq(_city._vehicles.size(), 2)
	assert_eq(_city._customers.size(), 3)
	for v in _city._vehicles:
		assert_eq(v.state, CityVehicle.State.PARKED)
		assert_true(v.position.distance_to(City.DEPOT) < 100.0)


func test_timer_waits_for_the_order_screen() -> void:
	assert_not_null(_city._picker)
	var before := _city._stage_time
	_city._process(1.0)
	assert_almost(_city._stage_time, before)


func test_picker_reorders_and_starts() -> void:
	var picker := _city._picker
	assert_eq(picker.cursor, 2, "DEMARRER vise a l'ouverture")
	picker.move(-2)
	picker.activate()
	picker.move(1)
	picker.activate()
	assert_eq(picker.order, [1, 0] as Array[int])
	picker.confirm()
	assert_eq(_city._current, 1)


func _push_stick(picker: DriveOrderPicker, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_LEFT_Y
	event.axis_value = value
	picker._input(event)


func test_picker_stick_moves_one_step_per_push() -> void:
	var picker := _city._picker
	for value in [-0.6, -0.8, -1.0, -0.4, -0.9]:
		_push_stick(picker, value)
	assert_eq(picker.cursor, 1, "une poussee = un pas")
	_push_stick(picker, 0.0)
	_push_stick(picker, -1.0)
	assert_eq(picker.cursor, 0, "retour au centre puis nouveau pas")


func test_start_stage_follows_the_order() -> void:
	_city.start_stage([1, 0] as Array[int])
	assert_eq(_city._current, 1)
	assert_eq(_city._vehicles[1].state, CityVehicle.State.DRIVEN)
	assert_eq(_city._vehicles[0].state, CityVehicle.State.PARKED)
	_city._process(1.0)
	assert_almost(_city._stage_time, _city.stage_duration() - 1.0)


func test_acceleration_and_top_speed() -> void:
	var speeds := {}
	for kind in ["truck_big", "car", "scooter"]:
		var v := CityVehicle.create(kind)
		add_child(v)
		for i in 360:
			v.drive(1.0 / 60.0, 1.0, 0.0)
			if i == 59:
				speeds[kind + "_1"] = v.speed
		speeds[kind + "_6"] = v.speed
		v.queue_free()
	assert_true(speeds.scooter_1 > speeds.truck_big_1)
	assert_true(speeds.car_6 > speeds.scooter_6)


func test_steering_needs_speed_and_is_progressive() -> void:
	var v := CityVehicle.create("car")
	add_child(v)
	v.drive(1.0 / 60.0, 0.0, 1.0)
	assert_almost(v.heading, PI / 2)
	assert_true(v.steering > 0.0 and v.steering < 1.0, "volant progressif")
	v.speed = 100.0
	for i in 30:
		v.drive(1.0 / 60.0, 1.0, 1.0)
	assert_true(v.slip > 0.0 and v.slip < 0.5, "legere derive : %s" % v.slip)
	assert_almost(v.get_node("Sprite").rotation, v.get_node("Collision").rotation)
	for i in 60:
		v.drive(1.0 / 60.0, 1.0, 0.0)
	assert_almost(v.steering, 0.0)
	assert_true(absf(v.slip) < 0.01, "trajectoire revenue sur le cap")
	v.queue_free()


func test_heavy_vehicle_keeps_more_speed_on_a_bump() -> void:
	var kept: Array[float] = []
	for kind in GlobalGame.VEHICLE_ORDER:
		var v := CityVehicle.create(kind)
		v.speed = 100.0
		v.bump()
		kept.append(v.speed)
		v.free()
	for i in kept.size() - 1:
		assert_true(kept[i] > kept[i + 1], str(kept))


func test_delivery_turns_the_mark_off() -> void:
	_city.start_stage([0, 1] as Array[int])
	_deliver_one(0)
	assert_eq(GlobalGame.ca_delivered, 30)
	assert_true(_city._customers[0].done)
	assert_eq(_city._vehicles[0].boxes.size(), 1)
	_city.map_enabled = true
	_city.open_map()
	assert_eq(_city._map.parcels.size(), 1, "le colis livre n'est plus sur la carte")
	assert_eq(_city._map.parcels[0].customer, 1)


func test_empty_vehicle_hands_over_without_resetting_the_timer() -> void:
	_city.start_stage([0, 1] as Array[int])
	_city._process(5.0)
	_deliver_one(0)
	_deliver_one(1)
	assert_eq(_city._current, 1)
	assert_eq(_city._vehicles[0].state, CityVehicle.State.DONE)
	assert_eq(_city._vehicles[1].position, City.DEPOT)
	assert_almost(_city._stage_time, _city.stage_duration() - 5.0 + City.RETURN_BONUS)


func test_skip_only_after_coming_back_to_the_depot() -> void:
	_city.start_stage([0, 1] as Array[int])
	assert_false(_city._can_skip(), "au depart")
	_city._vehicles[0].position = City.DEPOT + Vector2(200, 0)
	_city._update_left_depot()
	_city._vehicles[0].position = City.DEPOT
	assert_true(_city._can_skip())


func _park_at_depot() -> void:
	_city.start_stage([0, 1] as Array[int])
	_city._left_depot = true


func _hold(seconds: float) -> void:
	for i in int(round(seconds * 10.0)):
		_city._update_skip(0.1)


func test_skip_needs_a_held_action_and_release_cancels() -> void:
	_park_at_depot()
	_hold(0.1)
	Input.action_press("vehicle")
	_hold(0.6)
	assert_eq(_city._current, 0)
	assert_true(_city._skip_bar.visible)
	Input.action_release("vehicle")
	_hold(0.1)
	assert_false(_city._skip_bar.visible)
	Input.action_press("vehicle")
	_hold(0.6)
	assert_eq(_city._current, 0, "repart de zero")
	_hold(0.6)
	assert_eq(_city._current, 1)


func test_skip_needs_a_stopped_vehicle() -> void:
	_park_at_depot()
	_hold(0.1)
	_city._vehicles[0].speed = City.SKIP_SPEED + 20.0
	Input.action_press("vehicle")
	_hold(2.0)
	assert_eq(_city._current, 0)


func test_action_held_on_arrival_does_nothing() -> void:
	_city.start_stage([0, 1] as Array[int])
	Input.action_press("vehicle")
	_hold(0.2)
	_city._left_depot = true
	_hold(2.0)
	assert_eq(_city._current, 0)
	Input.action_release("vehicle")
	_hold(0.1)
	Input.action_press("vehicle")
	_hold(1.1)
	assert_eq(_city._current, 1)


func test_skip_with_the_touch_button() -> void:
	_park_at_depot()
	_hold(0.1)
	var controls: TouchControls = _city.get_children().filter(func(n): return n is TouchControls)[0]
	controls.visible = true
	await get_tree().process_frame
	var touch := InputEventScreenTouch.new()
	touch.position = controls.buttons_layout.vehicle[1]
	touch.pressed = true
	get_viewport().push_input(touch, true)
	assert_true(Input.is_action_pressed("vehicle"), "le bouton appuie sur vehicle")
	_hold(1.1)
	assert_eq(_city._current, 1)
	touch = touch.duplicate()
	touch.pressed = false
	get_viewport().push_input(touch, true)


func test_last_delivery_ends_the_round_and_next_cycle() -> void:
	_city.start_stage([0, 1] as Array[int])
	for i in 3:
		_deliver_one(i)
	assert_true(_city._ended)
	_city._next_cycle()
	_city._next_cycle()
	assert_eq(GlobalGame.level, 2, "un seul niveau gagne")
	assert_true(GlobalGame.returning_from_city)
	# 70 de colis + 105 secondes restantes (dont 20 de retour) - 34 de transport
	assert_eq(GlobalGame.score, 141)


func test_delivering_everything_pays_the_time_left() -> void:
	_city.start_stage([0, 1] as Array[int])
	_deliver_one(0)
	_deliver_one(1)
	_city._stage_time = 40.5
	_deliver_one(2)
	assert_eq(GlobalGame.ca_delivered, 76)
	assert_eq(GlobalGame.score, 76)
	assert_true(_summary()._rows.has(["SUMMARY_TIME_BONUS", 40]))


func test_a_lost_parcel_cancels_the_time_bonus() -> void:
	var boxes: Array = []
	for i in 10:
		boxes.append({"ca": 10, "address": Vector2(0.1 * i, 0.5)})
	GlobalGame.delivery_fleet.assign([{"kind": "car", "boxes": boxes}])
	_city.queue_free()
	await frames()
	_city = load("res://src/Levels/City.tscn").instantiate()
	_city.map_enabled = false
	add_child(_city)
	_city.set_process(false)
	_city.set_physics_process(false)
	_city.start_stage([0] as Array[int])
	for i in 9:
		_deliver_one(i)
	_city._stage_time = 40.5
	_city._end_stage()
	assert_eq(_city.time_bonus(), 0)
	assert_eq(GlobalGame.ca_delivered, 60)
	assert_eq(_summary().confirm_key, "SUMMARY_CONTINUE")
	assert_false(_summary()._rows.any(func(r): return r[0] == "SUMMARY_TIME_BONUS"))


func test_timeout_ends_the_round() -> void:
	_city.start_stage([0, 1] as Array[int])
	_city._process(_city.stage_duration() + 1.0)
	assert_true(_city._ended)


func _summary() -> StageSummary:
	return _city.get_children().filter(func(n): return n is StageSummary)[0]


func test_timer_is_a_base_plus_twenty_seconds_per_box() -> void:
	_city.start_stage([0, 1] as Array[int])
	assert_almost(_city._stage_time, 85.0)


func test_a_single_box_round_lasts_forty_five_seconds() -> void:
	_city._customers.resize(1)
	assert_almost(_city.stage_duration(), 45.0)


func test_traffic_grows_with_the_level_up_to_twelve() -> void:
	assert_eq(City.traffic_count(1), 6)
	assert_eq(City.traffic_count(3), 8)
	assert_eq(City.traffic_count(7), 12)
	assert_eq(City.traffic_count(30), 12)


func test_the_city_time_per_box_shrinks_with_the_level() -> void:
	assert_almost(City.time_per_box(1), 20.0, 0.001)
	assert_almost(City.time_per_box(5), 18.0, 0.001)
	assert_almost(City.time_per_box(20), 16.0, 0.001)


func test_the_city_time_follows_the_difficulty() -> void:
	GlobalGame.difficulty = GlobalGame.Difficulty.HARD
	assert_almost(_city.stage_duration(), 72.25, 0.001)


func test_goal_is_ninety_percent_rounded_up() -> void:
	assert_eq(_city.required_boxes(), 3)
	_city._customers.resize(0)
	for i in 20:
		_city._customers.append({"done": false})
	assert_eq(_city.required_boxes(), 18)


func _start_with_previous_revenue() -> void:
	GlobalGame.ca_delivered = 100
	GlobalGame.score = 100
	_city._score_before = 100
	_city.start_stage([0, 1] as Array[int])


func test_quitting_before_the_goal_cancels_the_round_revenue() -> void:
	_start_with_previous_revenue()
	_deliver_one(0)
	_city._quit_to_menu()
	assert_eq(GlobalGame.score, 100)
	assert_eq(GlobalGame.ca_delivered, 100)


func test_quitting_after_the_goal_keeps_the_round_revenue() -> void:
	_start_with_previous_revenue()
	_deliver_one(0)
	_deliver_one(1)
	# Sans _deliver, qui finirait la tournee
	_city._customers[2].done = true
	assert_false(_city._ended)
	_city._quit_to_menu()
	# 40 livres - 34 de transport
	assert_eq(GlobalGame.score, 106)
	assert_eq(GlobalGame.ca_delivered, 106)


func test_failed_round_cancels_revenue_and_keeps_level() -> void:
	GlobalGame.level = 1
	GlobalGame.ca_delivered = 100
	GlobalGame.score = 100
	_city._score_before = 100
	_city.start_stage([0, 1] as Array[int])
	_deliver_one(0)
	_deliver_one(1)
	# Dernier vehicule abandonne : son colis n'est pas livre
	_city._left_depot = true
	_city._vehicles[1].position = City.DEPOT
	_hold(0.1)
	Input.action_press("vehicle")
	_hold(1.1)
	assert_true(_city._ended)
	assert_eq(GlobalGame.ca_delivered, 100)
	assert_eq(GlobalGame.score, 100)
	assert_eq(_summary().confirm_key, "SUMMARY_RETRY")
	assert_true(_summary().with_menu)
	_summary().confirm()
	assert_eq(GlobalGame.level, 1)
	assert_false(GlobalGame.returning_from_city)
	assert_eq(GlobalGame.delivery_fleet[0].boxes.size(), 2, "flotte intacte")
	assert_eq(GlobalGame.delivery_fleet[1].boxes.size(), 1)


func test_vehicle_key_while_driving_says_to_stop() -> void:
	_city.start_stage([0, 1] as Array[int])
	var vehicle := _city._vehicles[0]
	vehicle.position = City.DEPOT + Vector2(200, 0)
	vehicle.speed = 50.0
	var before := _city.get_child_count()
	_city.use_vehicle()
	assert_false(_city._on_foot)
	assert_eq(_city.get_child_count(), before + 1)
	assert_eq((_city.get_child(before) as Label).text, tr("CITY_STOP_FIRST"))


func test_skip_warns_when_goal_is_lost() -> void:
	_city.start_stage([0, 1] as Array[int])
	assert_true(_city.skip_loses_goal(), "3 colis non livres")
	_city._left_depot = true
	_city._refresh_hint()
	var action := GlobalInput.action_label("vehicle", GlobalInput.last_device)
	assert_eq(_city._hint.text, tr("CITY_SKIP_LOST") % action)
	for c in _city._customers:
		if c.vehicle == 0:
			c.done = true
	assert_false(_city.skip_loses_goal(), "colis du vehicule courant livres")
	_city._refresh_hint()
	assert_eq(_city._hint.text, tr("CITY_SKIP") % action)


func test_fleet_without_boxes_passes() -> void:
	GlobalGame.delivery_fleet.assign([{"kind": "car", "boxes": []}])
	var empty: City = load("res://src/Levels/City.tscn").instantiate()
	add_child(empty)
	assert_true(empty._ended)
	var summary: StageSummary = empty.get_children().filter(func(n): return n is StageSummary)[0]
	assert_eq(summary.confirm_key, "SUMMARY_CONTINUE")
	empty.queue_free()


func test_traffic_lights_alternate() -> void:
	var before := _city.light_green_for(Vector2i(1, 1), true)
	_city._time += City.LIGHT_CYCLE * 0.5
	assert_eq(_city.light_green_for(Vector2i(1, 1), true), !before)
	assert_true(_city.light_green_for(Vector2i(1, 0), true), "carrefour sans feu")


func test_orange_light_ends_the_green_without_fine() -> void:
	# Le carrefour (1,1) est decale d'un demi-cycle
	_city._time = City.LIGHT_CYCLE - City.LIGHT_ORANGE * 0.5
	assert_eq(_city.light_state(Vector2i(1, 1), true), City.LightState.ORANGE)
	assert_eq(_city.light_state(Vector2i(1, 1), false), City.LightState.RED)
	assert_true(_city.light_green_for(Vector2i(1, 1), true), "pas d'amende a l'orange")
	_city._time = City.LIGHT_CYCLE * 0.5
	assert_eq(_city.light_state(Vector2i(1, 1), true), City.LightState.GREEN)


## Pose le vehicule a l'entree sud du carrefour (1,1), feu au rouge ou au vert
func _enter_crossing(red: bool) -> void:
	var v := _city._vehicles[_city._current]
	_city._time = City.LIGHT_CYCLE * (0.25 if red else 0.75)
	v.position = _city.inter(Vector2i(1, 1)) + Vector2(18, 72)
	_city._check_red_light(v)
	v.position = _city.inter(Vector2i(1, 1)) + Vector2(18, 30)
	_city._check_red_light(v)


func test_red_light_counts_once_per_crossing() -> void:
	_city.start_stage([0, 1] as Array[int])
	_enter_crossing(false)
	assert_eq(_city._red_faults, 0, "vert")
	_enter_crossing(true)
	assert_eq(_city._red_faults, 1)
	assert_eq(_city._lights_hud.burnt, 1)
	var v := _city._vehicles[0]
	# Va-et-vient sur le bord, puis traversee et sortie
	for offset in [Vector2(18, 38), Vector2(18, 34), Vector2(18, 0), Vector2(18, -52)]:
		v.position = _city.inter(Vector2i(1, 1)) + offset
		_city._check_red_light(v)
	assert_eq(_city._red_faults, 1)


func test_red_light_shakes_without_crash() -> void:
	_city.start_stage([0, 1] as Array[int])
	var crashes := [0]
	_city.crashed.connect(func() -> void: crashes[0] += 1)
	_enter_crossing(true)
	assert_eq(_city._red_faults, 1)
	assert_eq(crashes[0], 0, "pas de choc")


func test_no_fault_when_starting_inside_a_crossing() -> void:
	_city.start_stage([0, 1] as Array[int])
	var v := _city._vehicles[0]
	_city._time = City.LIGHT_CYCLE * 0.25
	v.position = _city.inter(Vector2i(1, 1))
	_city._crossing = _city.intersection_at(v.position)
	_city._check_red_light(v)
	v.position += Vector2(0, -60)
	_city._check_red_light(v)
	assert_eq(_city._red_faults, 0)


func test_red_lights_renewed_for_the_next_vehicle() -> void:
	_city.start_stage([0, 1] as Array[int])
	_enter_crossing(true)
	_city._next_vehicle()
	assert_eq(_city._red_faults, 0)
	assert_eq(_city._lights_hud.burnt, 0)


func _bust_now() -> void:
	for i in 3:
		_enter_crossing(true)


func test_third_red_light_fines_and_freezes() -> void:
	GlobalGame.ca_delivered = 100
	GlobalGame.score = 100
	_city.start_stage([0, 1] as Array[int])
	_bust_now()
	assert_true(_city._busted)
	assert_true(_city._ended)
	assert_eq(GlobalGame.ca_delivered, 100 - City.FINE)
	assert_eq(GlobalGame.score, 100 - City.FINE)
	var time := _city._time
	var left := _city._stage_time
	var car: TrafficCar = _city._traffic[0]
	var at := car.position
	_city._physics_process(1.0)
	_city._process(1.0)
	assert_almost(_city._time, time)
	assert_almost(_city._stage_time, left)
	assert_eq(car.position, at)
	var busted := _city._busted_scene
	var start := busted.police_position()
	busted.advance(Busted.ARRIVAL + 0.1)
	assert_true(busted.police_position().distance_to(busted.target) < start.distance_to(busted.target))
	assert_true(busted.title_visible())


func test_the_fine_never_goes_below_zero() -> void:
	GlobalGame.ca_delivered = 25
	GlobalGame.score = 25
	_city.start_stage([0, 1] as Array[int])
	_bust_now()
	assert_eq(GlobalGame.ca_delivered, 0)
	assert_eq(GlobalGame.score, 0)


func test_seizure_hands_over_to_the_next_vehicle() -> void:
	_city.start_stage([0, 1] as Array[int])
	_bust_now()
	_city._busted_scene.advance(Busted.ARRIVAL + Busted.HOLD + 0.1)
	assert_false(_city._busted)
	assert_false(_city._ended)
	assert_true(_city._started)
	assert_eq(_city._current, 1)
	assert_eq(_city._red_faults, 0)
	assert_eq(_city._vehicles[0].state, CityVehicle.State.DONE)
	assert_false(_city._customers[0].marker.visible)
	assert_false(_city._customers[0].done, "colis saisi non livre")
	assert_true(_city._customers[2].marker.visible)


func test_seizing_the_last_vehicle_ends_the_round_on_the_goal() -> void:
	_city.start_stage([1, 0] as Array[int])
	_deliver_one(2)
	_bust_now()
	_city._after_bust()
	assert_true(_city._ended)
	assert_eq(_summary().confirm_key, "SUMMARY_RETRY")
	assert_eq(GlobalGame.lives, GlobalGame.START_LIVES - 1)


func test_a_failed_round_costs_a_heart_and_offers_a_retry() -> void:
	GlobalGame.lives = 3
	_city.start_stage([0, 1] as Array[int])
	_city._time_up()
	_city._show_summary()
	assert_eq(GlobalGame.lives, 2)
	assert_eq(_summary().confirm_key, "SUMMARY_RETRY")
	assert_true(_summary().with_menu)


func test_the_last_heart_ends_the_run() -> void:
	var path := GlobalGame.scores_path
	GlobalGame.scores_path = "user://test_scores.cfg"
	GlobalGame.lives = 1
	GlobalGame.ca_delivered = 50
	GlobalGame.score = 50
	_city._score_before = 50
	_city.start_stage([0, 1] as Array[int])
	_city._time_up()
	_city._show_summary()
	assert_eq(GlobalGame.lives, 0)
	assert_eq(_summary().confirm_key, "SUMMARY_CONTINUE")
	assert_false(_summary().with_menu)
	assert_true(GlobalGame.get_last_rank() > 0, "score enregistre")
	GlobalGame.scores_path = path


func test_retry_restores_vehicles_parcels_and_money() -> void:
	GlobalGame.lives = 3
	GlobalGame.ca_delivered = 100
	GlobalGame.score = 100
	_city._score_before = 100
	_city.start_stage([0, 1] as Array[int])
	_deliver_one(0)
	_bust_now()
	_city._after_bust()
	_city._time_up()
	_city._show_summary()
	assert_eq(GlobalGame.ca_delivered, 100, "amende annulee")
	assert_eq(GlobalGame.score, 100)
	var again: City = load("res://src/Levels/City.tscn").instantiate()
	again.map_enabled = false
	add_child(again)
	again.set_process(false)
	again.set_physics_process(false)
	assert_eq(again._vehicles.size(), 2)
	assert_eq(again._customers.size(), 3)
	assert_eq(GlobalGame.lives, 2, "le coeur reste perdu")
	again.queue_free()


func test_traffic_moves_without_jumps() -> void:
	var car: TrafficCar = _city._traffic[0]
	var delta := 1.0 / 60.0
	var crossings := 0
	var worst := 0.0
	var worst_turn := 0.0
	for i in 3000:
		var before := car.position
		var angle := car.rotation
		var target := car.to
		_city._time += delta
		car.advance(delta)
		worst = maxf(worst, car.position.distance_to(before))
		worst_turn = maxf(worst_turn, absf(angle_difference(angle, car.rotation)))
		if car.to != target:
			crossings += 1
	assert_true(crossings >= 5, "carrefours traverses : %d" % crossings)
	assert_true(worst <= TrafficCar.SPEED * delta * 1.6, "saut de %s px" % worst)
	assert_true(worst_turn < 0.3, "rotation brusque : %s" % worst_turn)


func test_buildings_stop_the_vehicle() -> void:
	_city.start_stage([0, 1] as Array[int])
	await get_tree().physics_frame
	await get_tree().physics_frame
	var v := _city._vehicles[0]
	v.position = _city.inter(Vector2i(1, 2)) + Vector2(City.CELL / 2.0, 0)
	v.heading = -PI / 2
	for i in 120:
		v.drive(1.0 / 60.0, 1.0, 0.0)
	assert_true(v.position.y > _city.inter(Vector2i(1, 1)).y + 30.0, "le toit bloque : %s" % v.position)


func test_camera_follows_and_stays_in_the_world() -> void:
	_city.start_stage([0, 1] as Array[int])
	var v := _city._vehicles[0]
	var half := City.VIEW / (2.0 * City.ZOOM)
	assert_almost(_city._camera.zoom.x, City.ZOOM)
	v.position = _city.inter(Vector2i(2, 2))
	for i in 120:
		_city._update_camera(1.0 / 60.0)
	assert_true(_city._camera.position.distance_to(v.position) < 2.0, "centree a l'arret")
	v.speed = GlobalGame.VEHICLES.car.top_speed
	v.heading = 0.0
	for i in 60:
		v.position.x += v.speed / 60.0
		_city._update_camera(1.0 / 60.0)
		assert_true(absf(v.position.x - _city._camera.position.x) < half.x * 0.5)
	v.position = Vector2(City.WORLD_SIZE - 8.0, 8.0)
	for i in 240:
		_city._update_camera(1.0 / 60.0)
	assert_true(_city._camera.position.x <= City.WORLD_SIZE - half.x + 0.01)
	assert_true(_city._camera.position.y >= half.y - 0.01)


func test_camera_rises_with_speed() -> void:
	_city.start_stage([0, 1] as Array[int])
	var v := _city._vehicles[0]
	v.position = _city.inter(Vector2i(2, 2))
	_city._update_camera(1.0 / 60.0)
	assert_almost(_city._camera.zoom.x, City.ZOOM)
	v.speed = City.ZOOM_SPEED
	var outside := 0
	for i in 300:
		# Un choc de temps en temps : le coup de zoom reste borne
		if i % 100 == 0:
			_city._on_crash(1.0)
		_city._update_camera(1.0 / 60.0)
		var zoom := _city._camera.zoom.x
		if zoom < City.ZOOM_FAR - 0.001 or zoom > City.ZOOM * (1.0 + City.ZOOM_KICK) + 0.001:
			outside += 1
	assert_eq(outside, 0)
	assert_almost(_city._camera.zoom.x, City.ZOOM_FAR, 0.01)
	v.speed = 0.0
	_city._update_camera(1.0 / 60.0)
	_city._on_crash(1.0)
	var before := _city._zoom
	_city._update_camera(1.0 / 60.0)
	assert_almost(_city._camera.zoom.x / _city._zoom, 1.0 + City.ZOOM_KICK, 0.001)
	assert_true(_city._zoom - before < 0.01, "redescend doucement")
	for i in 13:
		_city._update_camera(1.0 / 60.0)
	assert_almost(_city._camera.zoom.x, _city._zoom, 0.001)
	_city._snap_camera(City.DEPOT)
	assert_almost(_city._camera.zoom.x, City.ZOOM)


func test_view_stays_in_the_world_at_both_zooms() -> void:
	_city.start_stage([0, 1] as Array[int])
	var v := _city._vehicles[0]
	var far := City.WORLD_SIZE - 8.0
	for speed: float in [0.0, City.ZOOM_SPEED]:
		for corner: Vector2 in [Vector2(8, 8), Vector2(far, 8), Vector2(8, far), Vector2(far, far)]:
			_city._snap_camera(corner)
			v.position = corner
			v.speed = speed
			var outside := 0
			for i in 300:
				_city._update_camera(1.0 / 60.0)
				var half := City.VIEW / (2.0 * _city._camera.zoom.x)
				var view := Rect2(_city._camera.position - half, half * 2.0)
				if !Rect2(Vector2.ZERO, Vector2.ONE * City.WORLD_SIZE).grow(0.01).encloses(view):
					outside += 1
			assert_eq(outside, 0, "coin %s a %s" % [corner, speed])


func test_screen_positions_match_the_3d_camera_at_both_zooms() -> void:
	var view: SubViewport = _city._view
	for zoom: float in [City.ZOOM, City.ZOOM_FAR]:
		_city._camera.zoom = Vector2(zoom, zoom)
		_city._camera.position = Vector2(480, 700)
		_city._world.sync()
		_city._world.camera.reset_physics_interpolation()
		await frames(2)
		for offset: Vector2 in [Vector2.ZERO, Vector2(-144, -81), Vector2(144, 81), Vector2(37, -52)]:
			var point := _city._camera.position + offset
			var in_3d := _city._world.camera.unproject_position(Vector3(point.x, 0, point.y)) \
					* (City.VIEW.x / view.size.x)
			assert_true(in_3d.distance_to(_city._to_screen(point)) <= 0.5,
					"zoom %s : %s au lieu de %s" % [zoom, in_3d, _city._to_screen(point)])


func test_camera_jumps_to_the_next_vehicle() -> void:
	_city.start_stage([0, 1] as Array[int])
	_city._camera.position = Vector2(600, 200)
	_city._next_vehicle()
	assert_eq(_city._camera.position, _city._clamp_view(City.DEPOT))
	assert_not_null(_city._vehicles[1].get_node("Sprite").material)
	assert_true(_city._vehicles[0].get_node("Sprite").material == null)


func test_maps_keep_the_city_proportions() -> void:
	var map: MiniMap = _city._picker._map
	assert_eq(map.map_size.x, map.map_size.y, "ville carree, carte carree")
	var span := map._map_pos(Vector2.ONE) - map._map_pos(Vector2.ZERO)
	assert_almost(span.x, span.y)


func test_touch_driving_has_pedals_and_no_joystick() -> void:
	var before: bool = GlobalInput._touch_mode
	GlobalInput._touch_mode = true
	_city.start_stage([0, 1] as Array[int])
	var touch := _city._touch
	var actions := touch._buttons.map(func(b): return b.action)
	for action in ["move_up", "move_down", "move_left", "move_right", "dash", "vehicle", "throw", "pause"]:
		assert_true(action in actions, action)
	assert_false(touch._joystick.visible)
	GlobalInput._touch_mode = before


func test_no_customer_within_reach_of_the_depot() -> void:
	_city._customers.clear()
	for x in CityLayout.GRID:
		for y in CityLayout.GRID:
			for i in 8:
				var pos := _city._customer_pos(Vector2i(x, y))
				assert_true(pos.distance_to(City.DEPOT) >= City.DEPOT_CLEARANCE, str(pos))
				_city._customers.append({"pos": pos})
	_city._customers.clear()


func test_picker_highlights_the_aimed_line_on_the_map() -> void:
	var picker := _city._picker
	assert_false(picker._map.marks.any(func(m): return m.get("blink", false)), "DEMARRER : tout en couleur")
	picker.move(-1)
	for mark in picker._map.marks:
		assert_eq(mark.blink, mark.vehicle == 1)
		assert_eq(mark.color == DriveOrderPicker.MARK_DIMMED, mark.vehicle != 1)
	picker.move(1)
	assert_false(picker._map.marks.any(func(m): return m.color == DriveOrderPicker.MARK_DIMMED))


func test_time_up_shows_a_banner_before_a_locked_summary() -> void:
	_city.start_stage([0, 1] as Array[int])
	_city._process(_city.stage_duration() + 1.0)
	assert_eq(_city._banner_label.text, "CITY_TIME_UP")
	assert_eq(_city.get_children().filter(func(n): return n is StageSummary).size(), 0)
	_city._process(City.TIME_UP_DELAY + 0.1)
	var menus: Array[bool] = [false]
	_summary().menu_requested.disconnect(_city._quit_to_menu)
	_summary().menu_requested.connect(func(): menus[0] = true)
	_summary()._on_button(_summary().quit)
	assert_false(menus[0], "validation ignoree au debut")


func test_summary_details_each_kind_of_vehicle() -> void:
	_city.start_stage([0, 1] as Array[int])
	_deliver_one(0)
	var notes := _city.summary_notes()
	assert_eq(notes.size(), 3)
	assert_true(notes[2].contains("X1 : 1/2"), notes[2])
	assert_true(notes[2].contains("X1 : 0/1"), notes[2])


func test_only_pause_touch_button_while_choosing_the_order() -> void:
	assert_eq(_city._picker_touch.buttons_layout.keys(), ["pause"])
	_city.start_stage([0, 1] as Array[int])
	assert_eq(_city._picker_touch, null)
	var controls := _city.get_children().filter(func(n): return n is TouchControls)
	assert_eq(controls, [_city._touch, _city._walk_touch], "celui du choix de l'ordre est parti")
	assert_true(_city._touch.active and !_city._walk_touch.active)


func test_scraping_a_wall_slows_down_without_stopping() -> void:
	var v := CityVehicle.create("car")
	add_child(v)
	v.speed = 160.0
	for i in 120:
		v.speed = minf(v.speed + 2.0, 160.0)
		v._scrape(1.0 / 60.0)
	assert_almost(v.speed, 160.0 * CityVehicle.SCRAPE_RATIO)
	v.queue_free()


func test_hint_explains_the_driving_keys_per_device() -> void:
	var device := GlobalInput.last_device
	var locale := TranslationServer.get_locale()
	var font := _city._hint.get_theme_font("font")
	var size := _city._hint.get_theme_font_size("font_size")
	_city.start_stage()
	for language in ["en", "fr"]:
		TranslationServer.set_locale(language)
		for used in [GlobalInput.Device.KEYBOARD, GlobalInput.Device.GAMEPAD, GlobalInput.Device.TOUCH]:
			GlobalInput.last_device = used
			_city._refresh_hint()
			var lines := Array(_city._hint.text.split("\n"))
			assert_eq(lines.size(), 1 if used == GlobalInput.Device.TOUCH else 2)
			if used != GlobalInput.Device.TOUCH:
				assert_true(lines[0].contains(GlobalInput.action_label("dash", used)))
			# Au depot : la touche d'abandon est nommee (les deux messages tiennent)
			_city._left_depot = true
			var keep := tr("CITY_SKIP") % GlobalInput.action_label("vehicle", used)
			lines.append(keep)
			_city._refresh_hint()
			assert_true(_city._hint.text.contains(GlobalInput.action_label("vehicle", used)))
			lines.append(_city._hint.text)
			_city._left_depot = false
			for line: String in lines:
				var width := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
				assert_true(width <= 480.0, "%s : %d px" % [line, width])
	GlobalInput.last_device = device
	TranslationServer.set_locale(locale)


func test_traffic_and_parked_vehicles_are_solid_and_bounce() -> void:
	_city.start_stage([0, 1] as Array[int])
	var v := _city._vehicles[0]
	var parked := _city._vehicles[1]
	var car: TrafficCar = _city._traffic[0]
	for other in _city._traffic:
		other.position = Vector2(900, 100)
	# Arrivee par le bas sur le scooter gare, puis sur une voiture en travers
	for target: Node2D in [parked, car]:
		if target == car:
			car.position = Vector2(500, 500)
			car.rotation = PI / 2
		v.park(target.position + Vector2(0, 30))
		v.heading = -PI / 2
		v.speed = 100.0
		var bounced := false
		for i in 40:
			v.drive(1.0 / 60.0, 1.0 if !bounced else 0.0, 0.0)
			_city._collide_vehicles(v)
			bounced = bounced or v.knock.y > 0.0
			assert_true(v.position.y > target.position.y + 6.0, "pas de traversee : %s" % v.position)
		assert_true(bounced, "rebond")


func test_traffic_waits_instead_of_driving_through_the_player() -> void:
	_city.start_stage([0, 1] as Array[int])
	var v := _city._vehicles[0]
	var car: TrafficCar = _city._traffic[0]
	car.wait = 0.0
	var forward := Vector2.from_angle(car.rotation - PI / 2)
	v.position = car.position + forward * (v.half_length + v.radius + car.half_length + car.radius)
	v.heading = forward.angle()
	var at := car.position
	car.advance(1.0 / 60.0)
	assert_eq(car.position, at)
	v.position += forward * 40.0
	car.advance(1.0 / 60.0)
	assert_true(car.position != at, "repart")


func test_parked_cars_stop_the_driven_vehicle() -> void:
	_city.start_stage([0, 1] as Array[int])
	var v := _city._vehicles[0]
	for other in _city._traffic:
		other.position = Vector2(900, 100)
	var half := City.body_half("car")
	var west: Vector2 = CityBlocks.PARKED[0]["pos"]
	var ignored := 0
	for parked in CityBlocks.PARKED:
		var at: Vector2 = parked["pos"]
		if at.x < west.x:
			west = at
		v.park(at)
		v.position += Vector2(3, 3)
		var before := v.position
		_city._collide_vehicles(v)
		if v.position == before:
			ignored += 1
	assert_eq(ignored, 0, "voitures de parking traversables")
	# Fonce depuis l'ouest sur la rangee : arret au pare-chocs, avec rebond
	v.park(west - Vector2(half.x + v.half_size.y + 10.0, 0))
	v.heading = 0.0
	v.speed = 100.0
	var bounced := false
	for i in 30:
		v.drive(1.0 / 60.0, 1.0 if !bounced else 0.0, 0.0)
		_city._collide_vehicles(v)
		bounced = bounced or v.knock.x < 0.0
		assert_true(west.x - v.position.x >= half.x + v.half_size.y - 0.01, "pas de traversee : %s" % v.position)
	assert_true(bounced, "rebond")


func test_bodies_touch_without_overlap_or_gap() -> void:
	_city.start_stage([0, 1] as Array[int])
	var v := _city._vehicles[0]
	var half := City.body_half("car")
	var at := Vector2(500, 500)
	# Nez contre le flanc d'une voiture en travers
	v.heading = 0.0
	v.position = at - Vector2(half.x + v.half_size.y - 1.0, 0)
	var contact := _city._contact(v, at, 0.0, half)
	assert_true(Vector2(contact.x, contact.y).distance_to(Vector2.LEFT) < 0.001)
	assert_almost(contact.z, 1.0, 0.001)
	v.position.x -= 1.01
	assert_eq(_city._contact(v, at, 0.0, half), Vector3.ZERO)
	# Les coins comptent : deux carrosseries decalees se touchent encore
	v.position = at + Vector2(-(half.x + v.half_size.y - 0.5), half.y + v.half_size.x - 6.0)
	assert_true(_city._contact(v, at, 0.0, half) != Vector3.ZERO, "coin contre coin")


func test_traffic_never_crosses_parked_cars() -> void:
	# La circulation reste dans les rues : aucune voiture de parking n'y deborde
	var half := City.body_half("car")
	for parked in CityBlocks.PARKED:
		var gap := CityProps.to_street(parked["pos"]).abs()
		var off := maxf(gap.x - half.x, gap.y - half.y)
		assert_true(off >= City.ROAD_W / 2.0, "voiture garee sur la chaussee : %s" % parked["pos"])


func test_police_car_is_the_size_of_a_car() -> void:
	for zoom: float in [City.ZOOM, City.ZOOM_FAR]:
		var busted := Busted.new(Vector2(240, 135), Vector2.DOWN, zoom)
		add_child(busted)
		assert_true(busted.police_size().distance_to(City.body_half("car") * 2.0 * zoom) < 0.01)
		busted.queue_free()
	await frames()


func test_traffic_speeds_up_progressively() -> void:
	var car: TrafficCar = _city._traffic[0]
	for other in _city._traffic.slice(1):
		other.free()
	_city._traffic.assign([car])
	car.advance(1.0 / 60.0)
	assert_almost(car.speed, TrafficCar.ACCEL / 60.0)


func test_traffic_stops_at_orange_only_when_it_can() -> void:
	var car: TrafficCar = _city._traffic[0]
	for other in _city._traffic.slice(1):
		other.free()
	_city._traffic.assign([car])
	# Vers le carrefour a feux (1, 1) en venant du sud, a l'orange
	for near: bool in [false, true]:
		car.from = Vector2i(1, 2)
		car.to = Vector2i(1, 1)
		car.next = Vector2i(2, 1)
		car.prev = TrafficCar.NONE
		car.holding = TrafficCar.NONE
		car.stopping = false
		car.speed = TrafficCar.SPEED
		car.axis_pos = _city.inter(car.to) + Vector2(0, 58.0 if near else 90.0)
		_city._time = City.LIGHT_CYCLE - City.LIGHT_ORANGE * 0.5
		for i in 90:
			car.advance(1.0 / 60.0)
		var passed := car.from == Vector2i(1, 1) or car.axis_pos.y < _city.inter(Vector2i(1, 1)).y + TrafficCar.STOP_MIN
		assert_eq(passed, near)


## Aucun recouvrement de plus de 0,5 s ni arret de plus de 20 s
func test_traffic_never_overlaps_nor_locks() -> void:
	var delta := 1.0 / 60.0
	for seed_value in [1, 2, 3, 4, 5]:
		seed(seed_value)
		for car in _city._traffic:
			car.free()
		_city._traffic.clear()
		_city._time = 0.0
		_city._spawn_traffic()
		var cars := _city._traffic
		var overlap := {}
		var still := {}
		var worst_overlap := 0.0
		var worst_still := 0.0
		for tick in 3000:
			_city._time += delta
			for car in cars:
				var before := car.position
				car.advance(delta)
				still[car] = still.get(car, 0.0) + delta if car.position == before else 0.0
				worst_still = maxf(worst_still, still[car])
			for i in cars.size():
				for j in range(i + 1, cars.size()):
					var key := i * 100 + j
					overlap[key] = overlap.get(key, 0.0) + delta if _capsules_touch(cars[i], cars[j]) else 0.0
					worst_overlap = maxf(worst_overlap, overlap[key])
		assert_true(worst_overlap <= 0.5, "graine %d : recouvrement de %.2f s" % [seed_value, worst_overlap])
		assert_true(worst_still <= 20.0, "graine %d : immobile %.1f s" % [seed_value, worst_still])
	randomize()


func _capsules_touch(a: TrafficCar, b: TrafficCar) -> bool:
	if a.position.distance_to(b.position) > a.half_size.y * 2.0:
		return false
	var u := Vector2.from_angle(a.rotation - PI / 2) * a.half_length
	var v := Vector2.from_angle(b.rotation - PI / 2) * b.half_length
	var p := Geometry2D.get_closest_points_between_segments(a.position - u, a.position + u, b.position - v, b.position + v)
	return p[0].distance_to(p[1]) < a.radius + b.radius - 0.1


func test_the_dock_time_left_extends_the_delivery_timer() -> void:
	var base := _city.stage_duration()
	GlobalGame.dock_time_left = 25
	assert_almost(_city.stage_duration(), base + 25.0, 0.001)
	GlobalGame.dock_time_left = 0


func test_lights_only_at_six_crossings() -> void:
	var lit: Array[Vector2i] = []
	for x in CityLayout.GRID:
		for y in CityLayout.GRID:
			if CityLayout.has_lights(Vector2i(x, y)):
				lit.append(Vector2i(x, y))
	assert_eq(lit, [Vector2i(0, 2), Vector2i(1, 1), Vector2i(1, 3), Vector2i(2, 0), Vector2i(2, 2),
			Vector2i(3, 1)] as Array[Vector2i])


func test_doors_are_in_the_world_and_away_from_crossings() -> void:
	_city._customers.clear()
	var world := Rect2(0, 0, City.WORLD_SIZE, City.WORLD_SIZE)
	for x in CityLayout.GRID:
		for y in CityLayout.GRID:
			for i in 8:
				var pos := _city._customer_pos(Vector2i(x, y))
				assert_true(world.has_point(pos), str(pos))
				for a in CityLayout.GRID:
					for b in CityLayout.GRID:
						assert_true(pos.distance_to(_city.inter(Vector2i(a, b))) > 60.0, str(pos))
				_city._customers.append({"pos": pos})
	_city._customers.clear()


# --- livraison a pied -------------------------------------------------------------

## Vehicule arrete en pleine rue, loin du depot, nez vers le sud
func _stop_in_street(at := Vector2.ZERO) -> CityVehicle:
	_city.start_stage([0, 1] as Array[int])
	for car in _city._traffic:
		car.position = Vector2(-500, -500)
	var v := _city._vehicles[0]
	v.position = at if at != Vector2.ZERO else _city.inter(Vector2i(1, 1)) + Vector2(0, 150)
	return v


func _step(seconds := 1.0 / 60.0) -> void:
	for i in maxi(1, int(round(seconds * 60.0))):
		_city._physics_process(1.0 / 60.0)


## Un appui complet sur une touche, vu par la boucle de jeu
func _tap(action := "action") -> void:
	Input.action_release(action)
	_step()
	Input.action_press(action)
	_step()
	Input.action_release(action)


func test_driving_past_a_customer_delivers_nothing() -> void:
	_city.start_stage([0, 1] as Array[int])
	var v := _city._vehicles[0]
	v.position = _city._customers[0].pos
	v.speed = 100.0
	_step(0.2)
	assert_false(_city._customers[0].done)
	assert_eq(v.boxes.size(), 2)


func test_no_getting_out_while_rolling_or_at_the_depot() -> void:
	_city.start_stage([0, 1] as Array[int])
	_city.use_vehicle()
	assert_false(_city._on_foot, "au depot")
	var v := _stop_in_street()
	v.speed = City.SKIP_SPEED + 20.0
	_city.use_vehicle()
	assert_false(_city._on_foot, "en roulant")
	v.speed = 0.0
	_city.use_vehicle()
	assert_true(_city._on_foot)
	assert_true(_city._gordon.visible)
	assert_true(_city._gordon.position.x > v.position.x, "portiere gauche, nez au sud")


func test_full_delivery_on_foot() -> void:
	var v := _stop_in_street()
	var c: Dictionary = _city._customers[0]
	_tap("vehicle")
	assert_true(_city._on_foot)
	_city._gordon.position = _city._rear_point() + Vector2(0, -6)
	_tap()
	assert_true(_city._gordon.carrying)
	_city._gordon.position = c.pos
	_tap()
	assert_true(c.done and c.marker.done)
	assert_false(_city._gordon.carrying)
	assert_eq(GlobalGame.ca_delivered, 30)
	assert_eq(v.boxes.size(), 1)


func test_dropping_needs_a_parcel_and_the_mark() -> void:
	_stop_in_street()
	_city.use_vehicle()
	var c: Dictionary = _city._customers[0]
	_city._gordon.position = c.pos
	_city.interact()
	assert_false(c.done, "sans colis")
	_city._gordon.position = _city._rear_point()
	_city.interact()
	_city._gordon.position = c.pos + Vector2(City.DROP_REACH + 2.0, 0)
	_city.interact()
	assert_false(c.done, "trop loin du repere")
	assert_true(_city._gordon.carrying)
	_city._gordon.position = _city._rear_point()
	_city.interact()
	assert_false(_city._gordon.carrying, "un seul colis : le second appui le remet")


func _already_delivered_labels() -> int:
	return _city.get_children().filter(
			func(n): return n is Label and n.text == tr("CITY_ALREADY_DELIVERED")).size()


## Client 0 livre, Gordon a pied
func _on_foot_after_first_delivery() -> void:
	_stop_in_street()
	_city.use_vehicle()
	_deliver_one(0)


func test_a_delivered_customer_refuses_a_second_parcel() -> void:
	_on_foot_after_first_delivery()
	_city._gordon.position = _city._rear_point()
	_city.interact()
	assert_true(_city._gordon.carrying)
	var ca := GlobalGame.ca_delivered
	_city._gordon.position = _city._customers[0].pos
	_city.interact()
	assert_true(_city._gordon.carrying, "le colis reste en main")
	assert_eq(GlobalGame.ca_delivered, ca)
	assert_eq(_already_delivered_labels(), 1)
	assert_true(_city._on_foot)


func test_empty_hands_on_a_delivered_mark_say_nothing() -> void:
	_on_foot_after_first_delivery()
	_city._gordon.position = _city._customers[0].pos
	_city.interact()
	assert_eq(_already_delivered_labels(), 0)


func test_a_pending_mark_wins_over_a_delivered_one() -> void:
	_on_foot_after_first_delivery()
	_city._gordon.position = _city._rear_point()
	_city.interact()
	var c: Dictionary = _city._customers[1]
	c.pos = _city._customers[0].pos + Vector2(4, 0)
	_city._gordon.position = _city._customers[0].pos
	_city.interact()
	assert_true(c.done)
	assert_eq(_already_delivered_labels(), 0)


func test_getting_back_in_keeps_the_parcel() -> void:
	var v := _stop_in_street()
	_city.use_vehicle()
	var door := _city._gordon.position
	_city._gordon.position = _city._rear_point()
	_city.interact()
	_city._gordon.position = door
	_city.use_vehicle()
	assert_false(_city._on_foot)
	assert_false(_city._gordon.carrying)
	assert_false(_city._gordon.visible)
	assert_eq(v.boxes.size(), 2)


func test_last_parcel_hands_over_to_the_next_vehicle() -> void:
	_stop_in_street()
	_deliver_one(0)
	_city.use_vehicle()
	_city._gordon.position = _city._rear_point()
	_city.interact()
	_city._gordon.position = _city._customers[1].pos
	_city.interact()
	assert_true(_city._returning)
	_city._get_in()
	_city._vehicles[0].position = City.DEPOT
	_step()
	assert_eq(_city._current, 1)
	assert_false(_city._on_foot)
	assert_false(_city._gordon.visible)


func test_a_held_vehicle_key_does_not_loop() -> void:
	_stop_in_street()
	_step()
	Input.action_press("vehicle")
	_step(0.5)
	assert_true(_city._on_foot, "descendu une fois")
	_tap("vehicle")
	assert_false(_city._on_foot)
	_step()
	Input.action_press("vehicle")
	_step(0.5)
	assert_true(_city._on_foot)


func test_gordon_does_not_cross_his_vehicle() -> void:
	var v := _stop_in_street()
	_city.use_vehicle()
	_city._gordon.position = v.position + Vector2(v.half_size.x + 6.0, 0)
	Input.action_press("move_left")
	_step(1.0)
	assert_true(_city._gordon.position.x >= v.position.x + v.half_size.x + CityGordon.RADIUS - 0.1)


func test_gordon_turns_towards_his_walk() -> void:
	_stop_in_street()
	_city.use_vehicle()
	_city._gordon.heading = PI / 2
	Input.action_press("move_right")
	_step(0.5)
	assert_almost(_city._gordon.heading, 0.0, 0.001, "tourne vers l'est")
	_step(0.2)
	assert_true(_city._gordon.frame > 0, "il marche")
	Input.action_release("move_right")
	_step()
	assert_almost(_city._gordon.heading, 0.0, 0.001, "garde son cap a l'arret")
	assert_eq(_city._gordon.frame, 0)


func test_gordon_gets_out_facing_like_the_vehicle() -> void:
	var v := _stop_in_street()
	v.heading = 1.2
	_city.use_vehicle()
	assert_true(_city._on_foot)
	assert_almost(_city._gordon.heading, 1.2, 0.001)


func test_buildings_stop_gordon() -> void:
	_stop_in_street(_city.inter(Vector2i(1, 2)) + Vector2(150, 0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	_city.use_vehicle()
	Input.action_press("move_up")
	_step(3.0)
	assert_true(_city._gordon.position.y > _city.inter(Vector2i(1, 2)).y - 80.0,
			"immeuble traverse : %s" % _city._gordon.position)


func test_a_car_stops_in_front_of_gordon() -> void:
	_stop_in_street()
	_city.use_vehicle()
	var car: TrafficCar = _city._traffic[0]
	car.position = Vector2(600, 600)
	car.rotation = 0.0
	_city._gordon.position = car.position + Vector2(0, -car.half_size.y - 6.0)
	assert_true(_city.blocks_car(car))
	_city._gordon.position = car.position + Vector2(18, -10)
	assert_false(_city.blocks_car(car), "a cote")
	_city._gordon.position = car.position + Vector2(0, 20)
	assert_false(_city.blocks_car(car), "derriere")


func test_traffic_leaves_room_behind_the_stopped_vehicle() -> void:
	var v := _stop_in_street()
	var car: TrafficCar = _city._traffic[0]
	car.rotation = PI
	car.position = v.position - Vector2(0, v.half_size.y + car.half_size.y + 16.0)
	assert_false(_city.blocks_car(car), "au volant")
	_city.use_vehicle()
	assert_true(_city.blocks_car(car), "a pied")
	car.position.x += 36.0
	assert_false(_city.blocks_car(car), "voie d'en face")


func test_traffic_still_stops_behind_after_time_up() -> void:
	var v := _stop_in_street()
	var car: TrafficCar = _city._traffic[0]
	car.rotation = PI
	car.position = v.position - Vector2(0, v.half_size.y + car.half_size.y + 16.0)
	_city.use_vehicle()
	assert_true(_city.blocks_car(car), "a pied")
	# Le temps ecoule remet Gordon au volant : l'ecart redevient TRAFFIC_GAP
	_city._time_up()
	car.position.y = v.position.y - v.half_size.y - car.half_size.y - City.TRAFFIC_GAP * 0.5
	assert_true(_city.blocks_car(car), "temps ecoule")
	v.state = CityVehicle.State.DONE
	assert_false(_city.blocks_car(car), "vehicule parti")


func test_walking_from_the_door_reaches_the_back_of_every_vehicle() -> void:
	var v := _stop_in_street()
	for kind in GlobalGame.VEHICLE_ORDER:
		var other := CityVehicle.create(kind)
		_city._vehicles_layer.add_child(other)
		other.park(v.position)
		# Un colis a bord : vide, il n'en donnerait plus
		other.boxes.assign(v.boxes)
		_city._vehicles[0] = other
		v.hide()
		_city._get_out()
		var gordon := _city._gordon
		Input.action_press("move_up")
		for i in 120:
			if gordon.position.y <= other.position.y - other.half_size.y - CityGordon.RADIUS:
				break
			_step()
		Input.action_release("move_up")
		Input.action_press("move_left")
		for i in 120:
			if gordon.position.x <= other.position.x:
				break
			_step()
		Input.action_release("move_left")
		assert_true(gordon.position.distance_to(_city._rear_point()) < City.REAR_REACH, kind)
		_city.interact()
		assert_true(gordon.carrying, kind)
		_city._get_in()
		_city._vehicles[0] = v
		other.free()


func test_hint_follows_the_walking_situation() -> void:
	var device := GlobalInput.last_device
	var locale := TranslationServer.get_locale()
	var font := _city._hint.get_theme_font("font")
	var size := _city._hint.get_theme_font_size("font_size")
	_stop_in_street()
	for language in ["en", "fr"]:
		TranslationServer.set_locale(language)
		for used in [GlobalInput.Device.KEYBOARD, GlobalInput.Device.GAMEPAD, GlobalInput.Device.TOUCH]:
			GlobalInput.last_device = used
			var action := GlobalInput.action_label("action", used)
			var door := GlobalInput.action_label("vehicle", used)
			_city._get_in()
			_city._refresh_hint()
			var texts: Array[String] = [_city._hint.text]
			assert_true(_city._hint.text.ends_with(tr("CITY_HINT") % door))
			_city._get_out()
			for carrying: bool in [false, true]:
				_city._gordon.carrying = carrying
				_city._refresh_hint()
				var first := tr("CITY_DROP" if carrying else "CITY_TAKE") % action
				assert_eq(_city._hint.text, first + "\n" + tr("CITY_BOARD") % door)
				texts.append(_city._hint.text)
			for text: String in texts:
				for line: String in text.split("\n"):
					var width := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
					assert_true(width <= 480.0, "%s : %d px" % [line, width])
	GlobalInput.last_device = device
	TranslationServer.set_locale(locale)


func test_one_touch_layout_at_a_time() -> void:
	_stop_in_street()
	assert_true(_city._touch.active and !_city._walk_touch.active)
	_city.use_vehicle()
	assert_true(_city._walk_touch.active and !_city._touch.active)
	assert_true(_city._walk_touch.joystick)
	_city._get_in()
	assert_true(_city._touch.active and !_city._walk_touch.active)
	_city.use_vehicle()
	_city._time_up()
	assert_false(_city._touch.active or _city._walk_touch.active)


func test_the_stage_plays_its_own_music_in_a_loop() -> void:
	assert_eq(GlobalAudio._music_name, "city")
	var stream := load(GlobalAudio.MUSIC_PATH % "city") as AudioStreamOggVorbis
	assert_not_null(stream)
	assert_true(stream.loop, "en boucle")


## Remplace la scene par une tournee avec cette flotte
func _restart_with(entries: Array) -> void:
	GlobalGame.delivery_fleet.assign(entries)
	_city.queue_free()
	await frames()
	_city = load("res://src/Levels/City.tscn").instantiate()
	_city.map_enabled = false
	add_child(_city)
	_city.set_process(false)
	_city.set_physics_process(false)
	_city.start_stage()


func _boxes(count: int, ca: int) -> Array:
	var boxes: Array = []
	for i in count:
		boxes.append({"ca": ca, "address": Vector2(0.2 + 0.2 * i, 0.5)})
	return boxes


## Livre tout, chrono a zero (pas de bonus de temps) : le bilan s'ouvre seul
func _deliver_all() -> void:
	for i in _city._customers.size():
		_city._stage_time = 0.0
		_deliver_one(i)


func test_an_empty_vehicle_is_free() -> void:
	await _restart_with([{"kind": "car", "boxes": _boxes(1, 100)}, {"kind": "truck_big", "boxes": []}])
	_deliver_all()
	assert_true(_summary()._rows.has(["SUMMARY_TRANSPORT", -30]))


func test_transport_never_exceeds_the_round_revenue() -> void:
	GlobalGame.ca_delivered = 100
	await _restart_with([{"kind": "truck_big", "boxes": _boxes(1, 20)}])
	_deliver_all()
	assert_true(_summary()._rows.has(["SUMMARY_TRANSPORT", -20]))
	assert_eq(GlobalGame.ca_delivered, 100)


func test_transport_is_paid_only_once() -> void:
	_city.start_stage([0, 1] as Array[int])
	_deliver_all()
	var after := GlobalGame.ca_delivered
	assert_eq(after, 36)
	assert_true(_city._settle_transport().is_empty())
	assert_eq(GlobalGame.ca_delivered, after)


func test_an_all_electric_round_earns_a_green_bonus() -> void:
	await _restart_with([{"kind": "scooter", "boxes": _boxes(1, 100)}, {"kind": "scooter", "boxes": _boxes(1, 100)}])
	_deliver_all()
	assert_true(_summary()._rows.has(["SUMMARY_GREEN", 20]))
	assert_true(_summary()._rows.has(["SUMMARY_TRANSPORT", -8]))
	assert_eq(GlobalGame.ca_delivered, 212)
	assert_eq(GlobalGame.score, 212)


func test_a_mixed_fleet_earns_no_green_bonus() -> void:
	_city.start_stage([0, 1] as Array[int])
	_deliver_all()
	assert_false(_summary()._rows.any(func(r): return r[0] == "SUMMARY_GREEN"))


func test_a_replayed_round_pays_transport_once() -> void:
	GlobalGame.lives = 3
	_city.start_stage([0, 1] as Array[int])
	_city._time_up()
	_city._show_summary()
	assert_eq(GlobalGame.ca_delivered, 0, "tournee ratee : rien de retire")
	await _restart_with(GlobalGame.delivery_fleet.duplicate())
	_deliver_all()
	assert_eq(GlobalGame.ca_delivered, 36)


# --- cartes d'amelioration ----------------------------------------------------

func _picker_of_cards() -> UpgradePicker:
	for child in _city.get_children():
		if child is UpgradePicker:
			return child
	return null


func _finish_round_cards() -> void:
	_city.start_stage([0, 1] as Array[int])
	for i in 3:
		_deliver_one(i)


func test_quitting_after_the_goal_pays_the_transport_once() -> void:
	var path := GlobalGame.scores_path
	GlobalGame.scores_path = "user://test_scores.cfg"
	_start_with_previous_revenue()
	_deliver_one(0)
	_deliver_one(1)
	_city._customers[2].done = true
	_city._quit_to_menu()
	_city._quit_to_menu()
	assert_eq(GlobalGame.ca_delivered, 106)
	assert_eq(GlobalGame.get_high_scores()[0].score, 106, "transport retire avant le score")
	DirAccess.remove_absolute(GlobalGame.scores_path)
	GlobalGame.scores_path = path


func test_three_distinct_cards_then_choice_and_next_level() -> void:
	_finish_round_cards()
	_city._offer_upgrade()
	_city._offer_upgrade()
	assert_eq(GlobalGame.level, 1, "le niveau attend le choix")
	var picker := _picker_of_cards()
	assert_eq(picker.cards.size(), 3)
	for id in picker.cards:
		assert_eq(picker.cards.count(id), 1)
	picker.choose(picker.cards[0])
	assert_true(GlobalGame.upgrades.is_empty(), "choix bloque a l'ouverture")
	picker.unlock()
	assert_true(picker.buttons[0].has_focus())
	picker.choose(picker.cards[1])
	picker.choose(picker.cards[2])
	assert_eq(GlobalGame.upgrades, [picker.cards[1]] as Array[String])
	assert_eq(GlobalGame.level, 2)


func test_no_card_left_goes_straight_on() -> void:
	GlobalGame.upgrades.assign(Upgrades.CARDS.keys())
	_finish_round_cards()
	_city._offer_upgrade()
	assert_null(_picker_of_cards())
	assert_eq(GlobalGame.level, 2)


func test_sport_tires_boost_pickup_and_grip() -> void:
	var vehicle: CityVehicle = _city._vehicles[0]
	var gain: Array[float] = []
	var slip: Array[float] = []
	for owned in [false, true]:
		GlobalGame.upgrades.clear()
		if owned:
			GlobalGame.upgrades.append("sport_tires")
		vehicle.speed = 0.0
		vehicle.drive(0.1, 1.0, 0.0)
		gain.append(vehicle.speed)
		vehicle.slip = 0.5
		vehicle._turn(0.1, 0.0, false)
		slip.append(vehicle.slip)
	assert_almost(gain[1], gain[0] * 1.2)
	assert_true(slip[1] < slip[0])


func test_bribe_forgives_one_red_light_per_cycle() -> void:
	GlobalGame.upgrades.append("bribe")
	_city.start_stage([0, 1] as Array[int])
	var vehicle: CityVehicle = _city._vehicles[0]
	_city._red_light_fault(vehicle, Vector2.LEFT)
	assert_eq(_city._red_faults, 0)
	_city._red_light_fault(vehicle, Vector2.LEFT)
	assert_eq(_city._red_faults, 1)
	GlobalGame.reset_cycle()
	assert_eq(GlobalGame.bribes_used, 0)


func test_bribe_takes_a_tenth_of_the_round() -> void:
	GlobalGame.upgrades.append("bribe")
	_finish_round_cards()
	assert_true(_summary()._rows.has(["SUMMARY_BRIBE", -7]))


# --- colis lance du volant ----------------------------------------------------

## Gare le vehicule conduit a cette distance au sud du premier client
func _aim(distance := 40.0, kind := GlobalGame.OrderKind.NORMAL) -> Dictionary:
	_city.start_stage([0, 1] as Array[int])
	var c: Dictionary = _city._customers[0]
	c.box.kind = kind
	_city._vehicles[0].position = c.pos + Vector2(0, distance)
	_city._vehicles[0].speed = 0.0
	return c


func _fly() -> void:
	_city._update_flight(City.THROW_TIME)


func test_throw_thresholds() -> void:
	assert_eq(City.throw_result(10.0), City.ThrowResult.PERFECT)
	assert_eq(City.throw_result(10.1), City.ThrowResult.DELIVERED)
	assert_eq(City.throw_result(24.0), City.ThrowResult.DELIVERED)
	assert_eq(City.throw_result(24.1), City.ThrowResult.MISSED)
	assert_true(City.throw_spread(60.0, 0.0) > City.throw_spread(20.0, 0.0))
	assert_true(City.throw_spread(20.0, 0.5) > City.throw_spread(20.0, 0.0))


func test_a_good_throw_delivers_once_with_a_tip() -> void:
	var c := _aim()
	_city.throw_parcel(Vector2.ZERO)
	assert_false(c.done, "livre a l'arrivee du colis")
	_city.throw_parcel(Vector2.ZERO)
	_fly()
	assert_true(c.done)
	var tip := GlobalGame.scale_points(City.TIP_PERFECT)
	assert_eq(GlobalGame.ca_delivered, 30 + tip)
	_city.throw_parcel(Vector2.ZERO)
	_fly()
	_city._deliver(c)
	assert_eq(GlobalGame.ca_delivered, 30 + tip, "client livre une seule fois")
	assert_eq(_city._vehicles[0].boxes.size(), 1)
	_city._cancel_revenue()
	assert_eq(GlobalGame.ca_delivered, 0, "pourboire annule avec la tournee")


func test_a_missed_throw_comes_back() -> void:
	var c := _aim(60.0)
	_city._vehicles[0].speed = 0.55 * GlobalGame.VEHICLES.car.top_speed
	_city.throw_parcel(Vector2.RIGHT)
	_fly()
	assert_false(c.done)
	assert_eq(_city._vehicles[0].boxes.size(), 2, "colis non perdu")
	assert_false(_city._flight.is_empty(), "encore au sol")
	_city._update_flight(City.THROW_RETURN)
	assert_true(_city._flight.is_empty())
	assert_eq(GlobalGame.ca_delivered, 0)


func test_throw_refused_when_fast_far_or_on_foot_only() -> void:
	_aim()
	_city._vehicles[0].speed = City.THROW_SPEED_MAX * GlobalGame.VEHICLES.car.top_speed
	_city.throw_parcel(Vector2.ZERO)
	assert_true(_city._flight.is_empty(), "trop vite")
	_aim(City.THROW_RANGE)
	_city.throw_parcel(Vector2.ZERO)
	assert_true(_city._flight.is_empty(), "trop loin")
	for kind in [GlobalGame.OrderKind.FRAGILE, GlobalGame.OrderKind.GIANT]:
		var c := _aim(40.0, kind)
		_city.throw_parcel(Vector2.ZERO)
		assert_true(_city._flight.is_empty(), "a livrer a pied : %d" % kind)
		assert_false(c.done)


func test_the_throw_key_throws() -> void:
	_aim()
	_city._throw_was_down = false
	Input.action_press("throw")
	_city._physics_process(1.0 / 60.0)
	assert_false(_city._flight.is_empty())


func test_round_ending_during_a_flight_cancels_it() -> void:
	var c := _aim()
	_city.throw_parcel(Vector2.ZERO)
	_city._time_up()
	_fly()
	assert_true(_city._flight.is_empty())
	assert_false(c.done)
	assert_eq(GlobalGame.ca_delivered, 0)


func test_smashable_objects_keep_clear_in_the_three_cities() -> void:
	var marks: Array[Vector2] = []
	for customer in _city._customers:
		marks.append(customer.pos)
	for level in [1, 2, 3]:
		var blocks := CityVariant.blocks(level)
		for seed_value in 20:
			var life := CityLife.new(marks, blocks["PARKED"], level, seed_value)
			assert_eq(life.objects.size(), CityLife.OBJECTS)
			for object in life.objects:
				var pos: Vector2 = object.pos
				assert_true(life.is_free(pos), "depot et balises")
				assert_true(blocks["BUILDINGS"].all(func(b): return !(b["rect"] as Rect2).grow(2).has_point(pos)), "hors immeubles")
				var along := pos - Vector2.ONE * CityLayout.MARGIN
				var crossing := (along / CityLayout.CELL).round() * CityLayout.CELL
				assert_true(along.distance_to(crossing) > 80.0, "loin des feux")


func test_shortcuts_are_free_of_collisions() -> void:
	for level in [1, 2, 3]:
		var blocks := CityVariant.blocks(level)
		var lines := CityLife.shortcuts(level)
		assert_eq(lines.size(), 2)
		for line in lines:
			for i in 83:
				var at := line[0].lerp(line[1], i / 82.0)
				# Largeur d'un camion
				assert_true(blocks["BUILDINGS"].all(func(b): return !(b["rect"] as Rect2).grow(12).has_point(at)), "immeuble, niveau %d" % level)
				assert_true(blocks["PARKED"].all(func(p): return (p["pos"] as Vector2).distance_to(at) > 20.0), "parking")


func test_smashing_scores_slows_and_is_capped() -> void:
	_city.start_stage()
	var vehicle := _city._vehicles[0]
	var object: Dictionary = _city._life.objects[0]
	vehicle.position = object.pos
	vehicle.speed = 100.0
	_city._update_life(0.0, vehicle)
	var gain := GlobalGame.scale_points(CityLife.SMASH_POINTS)
	assert_true(object.smashed)
	assert_eq(GlobalGame.ca_delivered, gain)
	assert_almost(vehicle.speed, 100.0 * CityLife.SPEED_KEEP)
	_city._update_life(0.0, vehicle)
	assert_eq(GlobalGame.ca_delivered, gain, "casse une seule fois")
	_city._life.points = CityLife.POINTS_MAX - 1
	assert_eq(_city._life.take_points(5), 1)
	assert_eq(_city._life.take_points(5), 0, "plafond")
	_city._cancel_revenue()
	assert_eq(GlobalGame.ca_delivered, 0)


func _sheep_in_front(speed: float) -> CityVehicle:
	_city.start_stage()
	var vehicle := _city._vehicles[0]
	vehicle.position = Vector2(300, 484)
	vehicle.heading = 0.0
	vehicle.speed = speed
	_city._life.start_crossing(Vector2(300, 484), Vector2(300, 532))
	return vehicle


func test_hitting_the_sheep_costs_once() -> void:
	var vehicle := _sheep_in_front(100.0)
	GlobalGame.ca_delivered = 50
	for i in 10:
		_city._update_life(1.0 / 60.0, vehicle)
	assert_eq(GlobalGame.ca_delivered, 50 - CityLife.SHEEP_FINE)
	_city._cancel_revenue()
	assert_eq(GlobalGame.ca_delivered, 50, "rendu avec la tournee")


func test_the_sheep_flees_when_slow_or_honked_at() -> void:
	var vehicle := _sheep_in_front(20.0)
	GlobalGame.ca_delivered = 50
	_city._update_life(1.0 / 60.0, vehicle)
	assert_eq(_city._life.sheep_state, CityLife.Sheep.FLEE)
	assert_eq(GlobalGame.ca_delivered, 50)
	_city._life.start_crossing(Vector2(360, 484), Vector2(360, 532))
	_city._on_throw_key()
	assert_eq(_city._life.sheep_state, CityLife.Sheep.FLEE, "klaxon")


func test_sheep_only_from_level_two_and_away_from_lights() -> void:
	var life: CityLife = _city._life
	var half := Vector2(5, 8)
	life.sheep_wait = 0.0
	life.step_sheep(0.1, 1, Vector2(200, 484), 0.0, half, 0.0)
	assert_eq(life.sheep_state, CityLife.Sheep.NONE)
	life.step_sheep(0.1, 2, Vector2(200, 484), 0.0, half, 0.0)
	assert_eq(life.sheep_state, CityLife.Sheep.CROSSING)
	var offset := fposmod(life.sheep_pos.x - CityLayout.MARGIN, CityLayout.CELL)
	assert_true(minf(offset, CityLayout.CELL - offset) >= CityLife.SHEEP_CROSSING_CLEARANCE)
	assert_true(life.sheep_wait >= CityLife.SHEEP_WAIT.x and life.sheep_wait <= CityLife.SHEEP_WAIT.y)


func test_gps_aims_at_the_nearest_then_the_next() -> void:
	_city.start_stage()
	var first: Dictionary = _city._customers[0]
	_city._vehicles[0].position = first.pos
	assert_eq(_city.gps_target(), first)
	_city._deliver(first)
	assert_eq(_city.gps_target(), _city._customers[1])


func test_street_distance_follows_the_grid() -> void:
	var a := CityLayout.inter(Vector2i(0, 0)) + Vector2(100, 0)
	var b := CityLayout.inter(Vector2i(0, 1)) + Vector2(100, 0)
	assert_almost(CityLayout.street_distance(a, a + Vector2(50, 0)), 50.0)
	assert_almost(CityLayout.street_distance(a, b), CityLayout.CELL + 200.0)


# --- premier cycle guide ------------------------------------------------------

func test_tips_follow_the_gestures_then_the_first_city_ends_the_tutorial() -> void:
	GlobalProgress.tutorial_done = false
	_city.start_stage([0, 1] as Array[int])
	assert_eq(_city._tip.text, "CITY_TIP_MAP")
	var vehicle: CityVehicle = _city._vehicles[0]
	vehicle.position = City.DEPOT + Vector2(City.DEPOT_REACH * 3.0, 0)
	_city._update_left_depot()
	assert_eq(_city._tip.text, "CITY_TIP_DROP")
	_deliver_one(0)
	assert_eq(_city._tip.text, "CITY_TIP_THROW")
	_city._tip_done("throw")
	assert_eq(_city._tip.text, "CITY_TIP_GPS")
	_city.map_enabled = true
	_city.use_gps()
	assert_false(_city._tip.visible)
	_city._next_cycle()
	assert_true(GlobalProgress.tutorial_done)


func test_no_tip_once_the_tutorial_is_done() -> void:
	_city.start_stage([0, 1] as Array[int])
	assert_eq(_city._tip, null)


# --- retour au parking ------------------------------------------------------------

## Voiture videe loin du depot, au volant
func _empty_first_vehicle() -> CityVehicle:
	var v := _stop_in_street()
	_city._deliver(_city._customers[0])
	_city._deliver(_city._customers[1])
	return v


func test_an_empty_vehicle_must_come_back_for_twenty_seconds_more() -> void:
	_stop_in_street()
	var before := _city._stage_time
	_city._deliver(_city._customers[0])
	assert_false(_city._returning)
	_city._deliver(_city._customers[1])
	_city._deliver(_city._customers[1])
	_step(0.5)
	assert_eq(_city._current, 0)
	assert_true(_city._returning)
	assert_almost(_city._stage_time, before + City.RETURN_BONUS)


func test_reaching_the_car_park_hands_over_to_the_next_vehicle() -> void:
	var v := _empty_first_vehicle()
	v.position = City.DEPOT
	_step()
	assert_eq(_city._current, 1)
	assert_false(_city._returning)
	assert_eq(_city._vehicles[1].position, City.DEPOT)


func test_on_foot_the_next_vehicle_waits() -> void:
	var v := _empty_first_vehicle()
	_city._get_out()
	v.position = City.DEPOT
	_step()
	assert_eq(_city._current, 0)
	assert_true(_city._returning)


func test_the_last_vehicle_ends_the_round_without_extra_time() -> void:
	_city.start_stage([1, 0] as Array[int])
	_city._current = 1
	_city._order_index = 1
	_city._order.assign([0, 1])
	var before := _city._stage_time
	_city._deliver(_city._customers[2])
	assert_true(_city._ended)
	assert_false(_city._returning)
	assert_almost(_city._stage_time, before)


func test_giving_up_or_seizure_gives_no_extra_time() -> void:
	_park_at_depot()
	var before := _city._stage_time
	_hold(0.1)
	Input.action_press("vehicle")
	_hold(1.1)
	assert_eq(_city._current, 1)
	assert_false(_city._returning)
	assert_almost(_city._stage_time, before)
	await _restart_with([{"kind": "car", "boxes": _boxes(1, 10)}, {"kind": "scooter", "boxes": _boxes(1, 10)}])
	before = _city._stage_time
	_bust_now()
	_city._after_bust()
	assert_eq(_city._current, 1)
	assert_false(_city._returning)
	assert_almost(_city._stage_time, before)


func test_an_empty_vehicle_gives_no_parcel_at_its_bumper() -> void:
	_empty_first_vehicle()
	_city.use_vehicle()
	assert_true(_city._on_foot)
	_city._gordon.position = _city._rear_point()
	_city.interact()
	assert_false(_city._gordon.carrying)
	assert_true(_city._on_foot, "action ne fait pas remonter")
	_city.use_vehicle()
	assert_false(_city._on_foot, "remonte")


func test_the_hint_sends_back_to_the_car_park() -> void:
	var device := GlobalInput.last_device
	var locale := TranslationServer.get_locale()
	var font := _city._hint.get_theme_font("font")
	var size := _city._hint.get_theme_font_size("font_size")
	var banner_font := _city._banner_label.get_theme_font("font")
	var banner_size := _city._banner_label.get_theme_font_size("font_size")
	_empty_first_vehicle()
	for language in ["en", "fr"]:
		TranslationServer.set_locale(language)
		for used in [GlobalInput.Device.KEYBOARD, GlobalInput.Device.GAMEPAD, GlobalInput.Device.TOUCH]:
			GlobalInput.last_device = used
			_city._get_in()
			_city._refresh_hint()
			var texts: Array[String] = [_city._hint.text]
			assert_true(_city._hint.text.ends_with(tr("CITY_RETURN_HINT")))
			_city._get_out()
			_city._refresh_hint()
			assert_eq(_city._hint.text, tr("CITY_BOARD") % GlobalInput.action_label("vehicle", used)
					+ "\n" + tr("CITY_RETURN_HINT"))
			texts.append(_city._hint.text)
			for text: String in texts:
				for line: String in text.split("\n"):
					var width := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
					assert_true(width <= 480.0, "%s : %d px" % [line, width])
		for key: String in ["CITY_RETURN", "CITY_NEXT_READY"]:
			assert_true(tr(key) != key, key)
			var width := banner_font.get_string_size(tr(key), HORIZONTAL_ALIGNMENT_LEFT, -1, banner_size).x
			assert_true(width <= 480.0, "%s : %d px" % [key, width])
	GlobalInput.last_device = device
	TranslationServer.set_locale(locale)


func test_the_car_park_is_shown_on_the_way_back_only() -> void:
	var v := _empty_first_vehicle()
	assert_eq(_city.gps_target().pos, City.DEPOT)
	_city._refresh_gps()
	assert_true(_city._gps_hud._distance.visible)
	v.position = City.DEPOT
	_step()
	assert_eq(_city.gps_target(), _city._customers[2], "de nouveau un client")


func test_time_up_on_the_way_back_ends_the_round() -> void:
	_empty_first_vehicle()
	_city._process(_city._stage_time + 1.0)
	assert_true(_city._ended)
	assert_false(_city._returning)


func test_action_neither_gets_out_nor_back_in() -> void:
	var v := _stop_in_street()
	_tap()
	assert_false(_city._on_foot, "action au volant")
	_tap("vehicle")
	_city._gordon.position = v.position + Vector2(v.half_size.x + 6.0, 0)
	_tap()
	assert_true(_city._on_foot, "action contre la carrosserie")


func test_vehicle_key_at_the_bumper_takes_no_parcel() -> void:
	var v := _stop_in_street()
	_tap("vehicle")
	_city._gordon.position = _city._rear_point() + Vector2(0, -6)
	_tap("vehicle")
	assert_false(_city._on_foot)
	assert_false(_city._gordon.carrying)
	assert_eq(v.boxes.size(), 2)


func test_vehicle_key_on_the_mark_delivers_nothing() -> void:
	_stop_in_street()
	_tap("vehicle")
	_city._gordon.carrying = true
	_city._gordon.position = _city._customers[0].pos
	_tap("vehicle")
	assert_false(_city._customers[0].done)


func test_action_held_at_the_depot_gives_up_nothing() -> void:
	_park_at_depot()
	_hold(0.1)
	Input.action_press("action")
	_step(2.0)
	assert_eq(_city._current, 0)
	assert_false(_city._skip_bar.visible)


func test_walking_touch_buttons_do_not_overlap() -> void:
	var door: Array = City.WALK_BUTTONS.vehicle
	var parcel: Array = City.WALK_BUTTONS.action
	assert_true((door[1] as Vector2).distance_to(parcel[1]) >= 9.0 * (door[2] + parcel[2]))


func test_hud_panels_never_overlap() -> void:
	var locale := TranslationServer.get_locale()
	_city.start_stage([0, 1] as Array[int])
	var root: Control = _city._hud_root
	var left: Control = root.get_node("VehiclePanel")
	var goal: Control = root.get_node("GoalPanel")
	var right: Control = root.get_node("InfoPanel")
	for lang in ["en", "fr"]:
		TranslationServer.set_locale(lang)
		_city._stage_delivered = 99999
		_city._refresh_hud()
		var longest := ""
		for kind in GlobalGame.VEHICLES:
			var vehicle_name := tr(GlobalGame.VEHICLES[kind].name)
			if vehicle_name.length() > longest.length():
				longest = vehicle_name
		_city._vehicle_label.text = longest + " 4/4"
		await frames(3)
		var a := left.get_global_rect()
		var b := goal.get_global_rect()
		var c := right.get_global_rect()
		var seen := "%s %s %s %s" % [lang, a, b, c]
		assert_true(a.position.x >= 0.0 and c.end.x <= 480.0, seen)
		assert_true(b.position.x - a.end.x >= 4.0 and c.position.x - b.end.x >= 4.0, seen)
		assert_eq(a.size.y, 38.0, seen)
		assert_eq(b.size.y, 38.0, seen)
		assert_eq(c.size.y, 38.0, seen)
		var hint: Rect2 = _city._hint.get_global_rect()
		assert_true(hint.position.x >= 0.0 and hint.end.x <= 480.0 and hint.end.y <= 270.0,
				"%s %s" % [lang, hint])
		assert_almost(hint.size.x, _city._hint.get_combined_minimum_size().x, 1.0)
	TranslationServer.set_locale(locale)


func test_gps_distance_never_crosses_the_arrow() -> void:
	var gps: GpsHud = _city._gps_hud
	var screen := Rect2(Vector2.ZERO, Ui.SCREEN)
	var spots := [Ui.SCREEN / 2.0, Vector2(2, 135), Vector2(478, 135), Vector2(240, 2), Vector2(240, 268),
			Vector2.ZERO, Ui.SCREEN]
	for at: Vector2 in spots:
		for i in 8:
			gps.refresh(at, Vector2.from_angle(i * PI / 4.0), 39996.0)
			var arrow := gps.arrow_rect()
			var text := Rect2(gps._distance.position, gps._distance.size)
			var seen := "%s %d %s %s" % [at, i, arrow, text]
			assert_true(screen.encloses(arrow) and screen.encloses(text), seen)
			# Ecart le long de la fleche : le texte est tout entier devant la pointe
			var direction := Vector2.from_angle(i * PI / 4.0)
			var nearest := INF
			for corner in [text.position, text.end, Vector2(text.end.x, text.position.y),
					Vector2(text.position.x, text.end.y)]:
				nearest = minf(nearest, (corner - arrow.get_center()).dot(direction))
			assert_true(nearest >= GpsHud.ARROW_LENGTH + 1.0, seen)
	# Aide visible : une fleche vers le bas reste au-dessus d'elle
	var hint := _city._hint
	assert_eq(gps.hint, hint as Control)
	hint.text = "A\nB"
	hint.show()
	await frames(2)
	for i in [1, 2, 3]:
		gps.refresh(Vector2(240, 260), Vector2.from_angle(i * PI / 4.0), 39996.0)
		var bottom := maxf(gps.arrow_rect().end.y, gps._distance.position.y + gps._distance.size.y)
		assert_true(bottom <= hint.position.y, "%d %s %s" % [i, bottom, hint.position.y])


func test_order_rows_keep_their_texts_inside() -> void:
	var picker := _city._picker
	var locale := TranslationServer.get_locale()
	for lang in ["en", "fr"]:
		TranslationServer.set_locale(lang)
		picker.vehicles[picker.order[0]].count = 1
		picker.vehicles[picker.order[1]].count = 2
		picker._refresh()
		await frames(2)
		assert_true(picker._rows[0]._detail.text.begins_with(tr("CITY_PARCEL_ONE") + " "), picker._rows[0]._detail.text)
		assert_true(picker._rows[1]._detail.text.begins_with(tr("CITY_PARCELS") % 2 + " "), picker._rows[1]._detail.text)
		for i in picker.order.size():
			var row := picker._rows[i]
			for label: Label in [row._title, row._detail]:
				assert_true(label.position.x + label.size.x <= DriveOrderPicker.BAR_X, "%s %s" % [lang, label.text])
			# Les glyphes vont de 2 a 12 px sous le point de pose du label
			assert_true(row._title.position.y + 2 >= 1, lang)
			assert_true(row._title.position.y + 12 <= row._detail.position.y + 2, lang)
			assert_true(row._detail.position.y + 13 <= DriveOrderPicker.ROW_SIZE.y - 1, lang)
	TranslationServer.set_locale(locale)


func test_order_speed_bar_is_full_for_the_fastest_vehicle() -> void:
	var fastest := DriveOrderPicker.max_speed()
	var reached := false
	for kind in GlobalGame.VEHICLES:
		var speed: float = GlobalGame.VEHICLES[kind].top_speed
		assert_true(speed <= fastest, kind)
		reached = reached or speed == fastest
	assert_true(reached)


func test_police_sheet_is_derived_from_the_car() -> void:
	var body := CityVehicle.body_of("car")
	var sheet := (load("res://src/Levels/City/police.png") as Texture2D).get_image()
	assert_eq(sheet.get_size(), Vector2i(body.size.x * 2, body.size.y))
	var car := CityVehicle.texture_of("car").get_image()
	var holes := 0
	var differences := 0
	for y in body.size.y:
		for x in body.size.x:
			var solid := car.get_pixel(body.position.x + x, body.position.y + y).a > 0.5
			for frame in 2:
				if (sheet.get_pixel(frame * body.size.x + x, y).a > 0.5) != solid:
					holes += 1
			if sheet.get_pixel(x, y) != sheet.get_pixel(body.size.x + x, y):
				differences += 1
	assert_eq(holes, 0)
	assert_true(differences > 0)
	var busted := Busted.new(Vector2(240, 135), Vector2.DOWN, 1.0)
	add_child(busted)
	var police: Sprite2D = busted._police
	assert_true(is_equal_approx(police.scale.x, police.scale.y))
	busted.queue_free()
