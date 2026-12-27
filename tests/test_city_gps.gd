extends TestCase

## Step 3 : carte de choix du client branchee dans la ville, et fleche.

var _city: City


func before_each() -> void:
	GlobalGame.dock_time_left = 0
	GlobalGame.delivery_fleet.assign([
		{"kind": "car", "boxes": [{"ca": 30, "address": Vector2(0.5, 0.5)}, {"ca": 10, "address": Vector2(0.2, 0.2)}]},
		{"kind": "scooter", "boxes": [{"ca": 30, "address": Vector2(0.8, 0.8)}]},
	])
	_city = load("res://src/Levels/City.tscn").instantiate()
	add_child(_city)
	_city.set_process(false)
	_city.set_physics_process(false)
	_city.start_stage([0, 1] as Array[int])


func after_each() -> void:
	get_tree().paused = false
	for action in ["action", "vehicle", "throw", "gps", "move_up"]:
		Input.action_release(action)
	_city.queue_free()
	await frames()


func _choose(customer: int) -> void:
	var map := _city._map
	map._age = DestinationPicker.INPUT_DELAY
	for i in map.parcels.size():
		if map.parcels[i].customer == customer:
			map.cursor = i
	map.choose()


func _step(delta := 0.1) -> void:
	_city._physics_process(delta)


func _wait_for_map() -> void:
	_step(City.MAP_DELAY + 0.1)


func test_map_opens_for_each_delivery_and_not_on_the_way_back() -> void:
	assert_true(_city._choosing)
	assert_eq(_city._map.parcels.size(), 2)
	_choose(0)
	assert_false(_city._choosing)
	_city._deliver(_city._customers[0])
	_step(0.1)
	assert_false(_city._choosing, "le gain reste visible un instant")
	_wait_for_map()
	assert_eq(_city._map.parcels.size(), 1)
	_choose(1)
	# Loin du depot, sinon le retour est immediat
	_city._vehicles[0].position = City.DEPOT + Vector2(200, 0)
	_city._deliver(_city._customers[1])
	_wait_for_map()
	assert_true(_city._returning)
	assert_false(_city._choosing)
	_city._vehicles[0].position = City.DEPOT
	_step()
	assert_eq(_city._current, 1)
	assert_true(_city._choosing)
	assert_eq(_city._map.parcels.size(), 1)


func test_everything_is_frozen_while_choosing() -> void:
	var vehicle := _city._vehicles[0]
	vehicle.speed = 80.0
	var at := vehicle.position
	var time := _city._stage_time
	var cars: Array = _city._traffic.map(func(c): return c.position)
	assert_false(_city._touch.active)
	assert_false(_city._gps_hud.visible)
	_city._process(1.0)
	_step(1.0)
	assert_almost(_city._stage_time, time)
	assert_eq(vehicle.position, at)
	assert_eq(_city._traffic.map(func(c): return c.position), cars)
	_choose(0)
	assert_true(_city._touch.active)
	assert_almost(vehicle.speed, 80.0)
	Input.action_press("move_up")
	_city._process(1.0)
	_step()
	assert_almost(_city._stage_time, time - 1.0)
	assert_true(vehicle.position != at)


func test_arrow_keeps_aiming_at_the_chosen_customer() -> void:
	var from := _city._vehicles[0].position
	var near: Dictionary = _city.gps_target()
	var far := 1 if near == _city._customers[0] else 0
	_choose(far)
	assert_eq(_city.gps_target(), _city._customers[far])
	_city._process(20.0)
	assert_true(_city._gps_hud.visible)
	assert_true(_city._gps_hud._distance.visible)
	assert_almost(_city._gps_hud._direction.angle(), from.direction_to(_city._customers[far].pos).angle(), 0.001)


func test_gps_key_reopens_the_map() -> void:
	_choose(0)
	_step()
	Input.action_press("gps")
	_step()
	assert_true(_city._choosing)
	_choose(1)
	assert_eq(_city.gps_target(), _city._customers[1])
	_step()
	assert_false(_city._choosing, "l'appui tenu ne rouvre pas")


func test_the_choosing_press_neither_delivers_nor_throws() -> void:
	var c: Dictionary = _city._customers[0]
	_city._vehicles[0].position = c.pos + Vector2(30, 0)
	Input.action_press("action")
	Input.action_press("throw")
	_choose(0)
	_step()
	assert_false(_city._on_foot)
	assert_true(_city._flight.is_empty())


func test_a_vehicle_key_held_on_closing_the_map_does_not_get_out() -> void:
	_city._vehicles[0].position = _city.inter(Vector2i(2, 2))
	Input.action_press("vehicle")
	_choose(0)
	_step()
	assert_false(_city._on_foot)


func test_delivering_another_customer_reopens_the_map() -> void:
	_choose(1)
	_city._deliver(_city._customers[0])
	assert_true(_city._customers[0].done)
	_wait_for_map()
	assert_true(_city._choosing)
	assert_eq(_city._map.parcels[0].customer, 1)


func test_the_map_waits_for_the_flying_parcel() -> void:
	_choose(0)
	_city._deliver(_city._customers[0])
	_city._flight = {"customer": _city._customers[1], "time": 0.0, "to": Vector2.ZERO,
			"result": City.ThrowResult.MISSED}
	_wait_for_map()
	assert_false(_city._choosing)
	_step(City.THROW_RETURN)
	_step()
	assert_true(_city._choosing)


func test_stop_and_fine_close_the_map() -> void:
	_city._time_up()
	assert_false(_city._choosing)
	_city._ended = false
	_city._started = true
	_city.open_map()
	_city._bust(_city._vehicles[0], Vector2.RIGHT)
	assert_false(_city._choosing)
	_city.open_map()
	assert_false(_city._choosing)


func test_fine_cancels_a_pending_map() -> void:
	_choose(0)
	_city._deliver(_city._customers[0])
	_city._bust(_city._vehicles[0], Vector2.RIGHT)
	assert_false(_city._map_pending)
	_wait_for_map()
	assert_false(_city._choosing)
