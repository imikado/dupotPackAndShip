extends TestCase

## Step 3 : vraie scene City.tscn. Deux vehicules (voiture puis scooter).

var _city: City


func before_each() -> void:
	GlobalGame.delivery_fleet.assign([
		{"kind": "car", "boxes": [{"ca": 30, "address": Vector2(0.5, 0.5)}, {"ca": 10, "address": Vector2(0.2, 0.2)}]},
		{"kind": "scooter", "boxes": [{"ca": 30, "address": Vector2(0.8, 0.8)}]},
	])
	_city = load("res://src/Levels/City.tscn").instantiate()
	add_child(_city)
	_city.set_process(false)
	_city.set_physics_process(false)


func after_each() -> void:
	get_tree().paused = false
	Input.action_release("action")
	_city.queue_free()
	await frames()


func _deliver_one(index: int) -> void:
	_city._vehicles[_city._current].position = _city._customers[index].pos
	_city._update_deliveries()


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


func test_only_the_scooter_delivers_from_further() -> void:
	_city.start_stage([0, 1] as Array[int])
	var offset := Vector2(City.DELIVER_REACH + 6.0, 0)
	_city._vehicles[0].position = _city._customers[0].pos + offset
	_city._update_deliveries()
	assert_false(_city._customers[0].done, "voiture trop loin")
	_city._next_vehicle()
	_city._vehicles[1].position = _city._customers[2].pos + offset
	_city._update_deliveries()
	assert_true(_city._customers[2].done, "le scooter livre de plus loin")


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
	_city._refresh_minimap()
	assert_eq(_city._minimap.marks.size(), 2, "seulement les clients du vehicule conduit")
	assert_true(_city._minimap.marks[0].done)


func test_empty_vehicle_hands_over_without_resetting_the_timer() -> void:
	_city.start_stage([0, 1] as Array[int])
	_city._process(5.0)
	_deliver_one(0)
	_deliver_one(1)
	assert_eq(_city._current, 1)
	assert_eq(_city._vehicles[0].state, CityVehicle.State.DONE)
	assert_eq(_city._vehicles[1].position, City.DEPOT)
	assert_almost(_city._stage_time, _city.stage_duration() - 5.0)


func test_skip_only_after_coming_back_to_the_depot() -> void:
	_city.start_stage([0, 1] as Array[int])
	assert_false(_city._can_skip(), "au depart")
	_city._vehicles[0].position = City.DEPOT + Vector2(200, 0)
	_city._update_deliveries()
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
	Input.action_press("action")
	_hold(0.6)
	assert_eq(_city._current, 0)
	assert_true(_city._skip_bar.visible)
	Input.action_release("action")
	_hold(0.1)
	assert_false(_city._skip_bar.visible)
	Input.action_press("action")
	_hold(0.6)
	assert_eq(_city._current, 0, "repart de zero")
	_hold(0.6)
	assert_eq(_city._current, 1)


func test_skip_needs_a_stopped_vehicle() -> void:
	_park_at_depot()
	_hold(0.1)
	_city._vehicles[0].speed = City.SKIP_SPEED + 20.0
	Input.action_press("action")
	_hold(2.0)
	assert_eq(_city._current, 0)


func test_action_held_on_arrival_does_nothing() -> void:
	_city.start_stage([0, 1] as Array[int])
	Input.action_press("action")
	_hold(0.2)
	_city._left_depot = true
	_hold(2.0)
	assert_eq(_city._current, 0)
	Input.action_release("action")
	_hold(0.1)
	Input.action_press("action")
	_hold(1.1)
	assert_eq(_city._current, 1)


func test_skip_with_the_touch_button() -> void:
	_park_at_depot()
	_hold(0.1)
	var controls: TouchControls = _city.get_children().filter(func(n): return n is TouchControls)[0]
	controls.visible = true
	await get_tree().process_frame
	var touch := InputEventScreenTouch.new()
	touch.position = controls.buttons_layout.action[1]
	touch.pressed = true
	get_viewport().push_input(touch, true)
	assert_true(Input.is_action_pressed("action"), "le bouton appuie sur action")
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
	assert_eq(GlobalGame.score, 70)


func test_timeout_ends_the_round() -> void:
	_city.start_stage([0, 1] as Array[int])
	_city._process(_city.stage_duration() + 1.0)
	assert_true(_city._ended)


func _summary() -> StageSummary:
	return _city.get_children().filter(func(n): return n is StageSummary)[0]


func test_timer_is_twenty_seconds_per_box() -> void:
	assert_almost(_city._stage_time, 60.0)
	_city.start_stage([0, 1] as Array[int])
	assert_almost(_city._stage_time, 60.0)


func test_goal_is_ninety_percent_rounded_up() -> void:
	assert_eq(_city.required_boxes(), 3)
	_city._customers.resize(0)
	for i in 20:
		_city._customers.append({"done": false})
	assert_eq(_city.required_boxes(), 18)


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
	Input.action_press("action")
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


func test_fleet_without_boxes_passes() -> void:
	GlobalGame.delivery_fleet.assign([{"kind": "car", "boxes": []}])
	var empty: City = load("res://src/Levels/City.tscn").instantiate()
	add_child(empty)
	assert_true(empty._ended)
	var summary: StageSummary = empty.get_children().filter(func(n): return n is StageSummary)[0]
	assert_eq(summary.confirm_key, "SUMMARY_CONTINUE")
	empty.queue_free()


func test_traffic_lights_alternate() -> void:
	var before := _city.light_green_for(Vector2i.ZERO, true)
	_city._time += City.LIGHT_CYCLE * 0.5
	assert_eq(_city.light_green_for(Vector2i.ZERO, true), !before)
	assert_true(_city.light_green_for(Vector2i(1, 0), true), "carrefour sans feu")


func test_orange_light_ends_the_green_without_fine() -> void:
	_city._time = City.LIGHT_CYCLE * 0.5 - City.LIGHT_ORANGE * 0.5
	assert_eq(_city.light_state(Vector2i.ZERO, true), City.LightState.ORANGE)
	assert_eq(_city.light_state(Vector2i.ZERO, false), City.LightState.RED)
	assert_true(_city.light_green_for(Vector2i.ZERO, true), "pas d'amende a l'orange")
	_city._time = 0.0
	assert_eq(_city.light_state(Vector2i.ZERO, true), City.LightState.GREEN)


## Pose le vehicule a l'entree sud du carrefour (0,0), feu au rouge ou au vert
func _enter_crossing(red: bool) -> void:
	var v := _city._vehicles[_city._current]
	_city._time = City.LIGHT_CYCLE * (0.75 if red else 0.25)
	v.position = _city.inter(Vector2i.ZERO) + Vector2(18, 72)
	_city._check_red_light(v)
	v.position = _city.inter(Vector2i.ZERO) + Vector2(18, 30)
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
		v.position = _city.inter(Vector2i.ZERO) + offset
		_city._check_red_light(v)
	assert_eq(_city._red_faults, 1)


func test_no_fault_when_starting_inside_a_crossing() -> void:
	_city.start_stage([0, 1] as Array[int])
	var v := _city._vehicles[0]
	_city._time = City.LIGHT_CYCLE * 0.75
	v.position = _city.inter(Vector2i.ZERO)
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


func test_third_red_light_is_game_over() -> void:
	var path := GlobalGame.scores_path
	GlobalGame.scores_path = "user://test_scores.cfg"
	GlobalGame.score = 50
	_city.start_stage([0, 1] as Array[int])
	for i in 3:
		_enter_crossing(true)
	assert_true(_city._busted)
	assert_true(_city._ended)
	assert_true(GlobalGame.get_last_rank() > 0, "score enregistre")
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
	GlobalGame.scores_path = path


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
	v.position = _city.inter(Vector2i(3, 2))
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


func test_camera_jumps_to_the_next_vehicle() -> void:
	_city.start_stage([0, 1] as Array[int])
	_city._camera.position = Vector2(600, 200)
	_city._next_vehicle()
	assert_eq(_city._camera.position, _city._clamp_view(City.DEPOT))
	assert_not_null(_city._vehicles[1].get_node("Sprite").material)
	assert_true(_city._vehicles[0].get_node("Sprite").material == null)


func test_minimap_fades_over_the_vehicle() -> void:
	_city.start_stage([0, 1] as Array[int])
	_city._camera.position = Vector2(600, 135)
	_city._vehicles[0].position = Vector2(716, 100)
	_city._fade_minimap()
	assert_true(_city._minimap.modulate.a < 1.0)
	_city._vehicles[0].position = Vector2(600, 135)
	_city._fade_minimap()
	assert_almost(_city._minimap.modulate.a, 1.0)


func test_minimap_keeps_the_city_proportions() -> void:
	var map := _city._minimap
	assert_eq(map.map_size.x, map.map_size.y, "ville carree, carte carree")
	assert_eq(_city._picker._map.map_size.x, _city._picker._map.map_size.y)
	var span := map._map_pos(Vector2.ONE) - map._map_pos(Vector2.ZERO)
	assert_almost(span.x, span.y)
	assert_eq(map.view, MiniMap.FULL_VIEW)


func test_minimap_zooms_in_while_approaching() -> void:
	var client := Vector2(0.9, 0.2)
	var clients: Array[Dictionary] = [{"pos": client, "done": false}, {"pos": Vector2(0.1, 0.1), "done": true}]
	assert_eq(MiniMap.target_view(Vector2(-1, -1), clients), MiniMap.FULL_VIEW)
	var last := 2.0
	for x in [0.05, 0.4, 0.6, 0.85]:
		var from := Vector2(x, 0.8)
		var view := MiniMap.target_view(from, clients)
		assert_true(view.size.x <= last, "de plus en plus serre")
		assert_almost(view.size.x, view.size.y)
		assert_true(view.has_point(from) and view.has_point(client), "les deux visibles")
		assert_true(MiniMap.FULL_VIEW.grow(0.001).encloses(view), "dans la ville")
		last = view.size.x
	assert_almost(MiniMap.target_view(client, clients).size.x, MiniMap.MIN_SPAN)
	clients[0].done = true
	assert_eq(MiniMap.target_view(client, clients), MiniMap.FULL_VIEW)


func test_minimap_zoom_is_smooth_and_keeps_the_player() -> void:
	var map := _city._minimap
	map.marks.assign([{"pos": Vector2(0.9, 0.9), "color": Color.WHITE, "done": false}])
	map.player = Vector2(0.85, 0.9)
	map.update_view(1.0 / 60.0)
	assert_true(map.view.size.x > 0.9, "pas de saut")
	assert_true(map.view.has_point(map.player))
	for i in 240:
		map.update_view(1.0 / 60.0)
	assert_almost(map.view.size.x, MiniMap.MIN_SPAN, 0.01)
	map.player = Vector2(0.1, 0.1)
	map.update_view(1.0 / 60.0)
	assert_true(map.view.has_point(map.player), "vehicule suivant")


func test_touch_driving_has_pedals_and_no_joystick() -> void:
	var before: bool = GlobalInput._touch_mode
	GlobalInput._touch_mode = true
	_city.start_stage([0, 1] as Array[int])
	var touch := _city._touch
	var actions := touch._buttons.map(func(b): return b.action)
	for action in ["move_up", "move_down", "move_left", "move_right", "dash", "action", "pause"]:
		assert_true(action in actions, action)
	assert_false(touch._joystick.visible)
	GlobalInput._touch_mode = before


func test_delivery_from_the_opposite_lane() -> void:
	_city.start_stage([0, 1] as Array[int])
	var door: Vector2 = _city._customers[0].pos
	# Porte a 44 px de l'axe, voie opposee 18 px plus loin
	_city._vehicles[0].position = door + Vector2(0, 62)
	_city._update_deliveries()
	assert_true(_city._customers[0].done)


func test_no_customer_within_reach_of_the_depot() -> void:
	var reach := 0.0
	for kind in GlobalGame.VEHICLE_ORDER:
		reach = maxf(reach, City.DELIVER_REACH + GlobalGame.VEHICLES[kind].reach_bonus)
	assert_true(reach < City.DEPOT_CLEARANCE)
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
	assert_eq(_city.get_children().filter(func(n): return n is TouchControls).size(), 1)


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
			# Au depot : la touche d'abandon est nommee
			_city._left_depot = true
			_city._refresh_hint()
			assert_true(_city._hint.text.contains(GlobalInput.action_label("action", used)))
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
