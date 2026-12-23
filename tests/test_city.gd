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


func test_start_stage_follows_the_order() -> void:
	_city.start_stage([1, 0] as Array[int])
	assert_eq(_city._current, 1)
	assert_eq(_city._vehicles[1].state, CityVehicle.State.DRIVEN)
	assert_eq(_city._vehicles[0].state, CityVehicle.State.PARKED)
	_city._process(1.0)
	assert_almost(_city._stage_time, GlobalGame.get_step_time() - 1.0)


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
	assert_almost(_city._stage_time, GlobalGame.get_step_time() - 5.0)


func test_skip_only_after_coming_back_to_the_depot() -> void:
	_city.start_stage([0, 1] as Array[int])
	assert_false(_city._can_skip(), "au depart")
	_city._vehicles[0].position = City.DEPOT + Vector2(200, 0)
	_city._update_deliveries()
	_city._vehicles[0].position = City.DEPOT
	assert_true(_city._can_skip())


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
	_city._process(GlobalGame.get_step_time() + 1.0)
	assert_true(_city._ended)


func test_traffic_lights_alternate() -> void:
	var before := _city.light_green_for(Vector2i.ZERO, true)
	_city._time += City.LIGHT_CYCLE * 0.5
	assert_eq(_city.light_green_for(Vector2i.ZERO, true), !before)
	assert_true(_city.light_green_for(Vector2i(1, 0), true), "carrefour sans feu")


func test_buildings_stop_the_vehicle() -> void:
	_city.start_stage([0, 1] as Array[int])
	await get_tree().physics_frame
	await get_tree().physics_frame
	var v := _city._vehicles[0]
	v.position = _city.inter(Vector2i(1, 2)) + Vector2(72, 0)
	v.heading = -PI / 2
	for i in 120:
		v.drive(1.0 / 60.0, 1.0, 0.0)
	assert_true(v.position.y > _city.inter(Vector2i(1, 1)).y + 30.0, "le toit bloque : %s" % v.position)


func test_camera_follows_and_stays_in_the_world() -> void:
	_city.start_stage([0, 1] as Array[int])
	var v := _city._vehicles[0]
	var half := City.VIEW / 2.0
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
	_city._vehicles[0].position = Vector2(784, 64)
	_city._fade_minimap()
	assert_true(_city._minimap.modulate.a < 1.0)
	_city._vehicles[0].position = Vector2(600, 135)
	_city._fade_minimap()
	assert_almost(_city._minimap.modulate.a, 1.0)
