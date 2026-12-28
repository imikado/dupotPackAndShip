extends TestCase

## Step 3 : dommages des vehicules (vie, degats, vehicule detruit).

const STEP := 0.05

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
	_city.start_stage([0, 1] as Array[int])
	_city._traffic.clear()
	_city._parked = []


func after_each() -> void:
	get_tree().paused = false
	for action in ["action", "vehicle", "throw", "gps", "move_up"]:
		Input.action_release(action)
	_city.queue_free()
	await frames()


func _car() -> CityVehicle:
	return _city._vehicles[0]


func _run(time: float) -> void:
	for i in ceili(time / STEP):
		_city._physics_process(STEP)


func _crash(impact: float) -> void:
	_city._vehicles[_city._current].impact = impact
	_city._on_crash(2.0)


## Detruit le vehicule conduit et laisse passer l'image qui le constate
func _destroy() -> void:
	_crash(10000.0)
	_city._physics_process(STEP)


func _loss(kind: String, impact: float) -> float:
	var vehicle := CityVehicle.create(kind)
	vehicle.impact = impact
	var lost := vehicle.take_damage()
	vehicle.free()
	return lost


func test_full_health_at_activation() -> void:
	assert_almost(_car().health, CityVehicle.HEALTH_MAX)


func test_heavier_vehicles_take_less_damage() -> void:
	var losses: Array[float] = []
	for kind in ["truck_big", "truck_med", "car", "scooter"]:
		losses.append(_loss(kind, 100.0))
	for i in range(1, losses.size()):
		assert_true(losses[i - 1] < losses[i], str(losses))
	assert_true(_loss("car", 120.0) > _loss("car", 60.0))
	assert_almost(_loss("car", 160.0), 24.0)


func test_crash_without_impact_costs_nothing() -> void:
	_city._on_crash(3.0)
	assert_almost(_car().health, CityVehicle.HEALTH_MAX)


func test_two_hits_within_the_cooldown_count_once() -> void:
	var at := _city.inter(Vector2i(2, 2))
	_car().position = at
	_car().heading = 0.0
	_car().speed = 90.0
	_city._parked = [{"pos": at + Vector2(20, 0)}]
	_city._physics_process(STEP)
	var after := _car().health
	assert_true(after < CityVehicle.HEALTH_MAX, "voiture garee")
	_car().position = at
	_car().speed = 90.0
	_city._physics_process(STEP)
	assert_almost(_car().health, after)


func test_hitting_traffic_damages() -> void:
	_city._spawn_traffic()
	var car: TrafficCar = _city._traffic[0]
	_city._traffic.assign([car])
	car.set_physics_process(false)
	_car().position = car.position - Vector2(20, 0)
	_car().heading = 0.0
	_car().speed = 90.0
	_city._physics_process(0.001)
	assert_true(_car().health < CityVehicle.HEALTH_MAX)


func test_hitting_a_wall_damages() -> void:
	var wall := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	(shape.shape as RectangleShape2D).size = Vector2(100, 20)
	wall.add_child(shape)
	_city.add_child(wall)
	_car().position = _city.inter(Vector2i(2, 2))
	wall.position = _car().position + Vector2(0, -30)
	_car().heading = -PI / 2
	_car().speed = 120.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	for i in 20:
		_city._physics_process(1.0 / 60.0)
	assert_between(_car().health, 75.0, 90.0)


func test_sheep_bin_and_red_light_cost_nothing() -> void:
	_car().impact = 0.0
	_car().speed = 100.0
	_city._on_sheep_hit()
	_city._on_smash(_car(), _car().position)
	_city._red_light_fault(_car(), Vector2.RIGHT)
	assert_almost(_car().health, CityVehicle.HEALTH_MAX)


func test_wreck_waits_then_next_vehicle_without_fine() -> void:
	_city._deliver(_city._customers[0])
	var money := GlobalGame.ca_delivered
	_destroy()
	assert_true(_city._wreck_time > 0.0)
	assert_eq(_city._current, 0)
	_run(City.WRECK_DELAY + STEP)
	assert_eq(_city._current, 1)
	assert_almost(_city._vehicles[1].health, CityVehicle.HEALTH_MAX)
	assert_false(_city._vehicles[1].fallen)
	assert_eq(_car().state, CityVehicle.State.DONE)
	assert_true(_city._customers[0].done)
	assert_false(_city._customers[1].done)
	assert_eq(GlobalGame.ca_delivered, money)


func test_last_vehicle_wrecked_ends_the_stage() -> void:
	_city._activate(1)
	_destroy()
	assert_true(_city._vehicles[1].fallen, "scooter couche")
	assert_false(_city._on_foot)
	_run(City.WRECK_DELAY + STEP)
	assert_true(_city._ended)


func test_time_up_during_the_wait_cancels_it() -> void:
	_destroy()
	_city._process(_city._stage_time + 1.0)
	assert_true(_city._ended)
	assert_almost(_city._wreck_time, 0.0)
	_run(City.WRECK_DELAY + STEP)
	assert_eq(_city._current, 0)


func test_no_command_during_the_wait() -> void:
	_destroy()
	var at := _car().position
	for action in ["move_up", "vehicle", "throw", "gps", "action"]:
		Input.action_press(action)
	_city._physics_process(STEP)
	_city.use_vehicle()
	_city.throw_parcel()
	_city.use_gps()
	assert_eq(_car().position, at)
	assert_false(_city._on_foot)
	assert_true(_city._flight.is_empty())
	assert_false(_city._choosing)


func test_bust_wins_over_the_wreck() -> void:
	_city._red_faults = City.RED_LIGHT_LIVES - 1
	_crash(10000.0)
	_city._red_light_fault(_car(), Vector2.RIGHT)
	_city._physics_process(STEP)
	assert_true(_city._busted)
	assert_false(_city._wreck_pending)
	assert_almost(_city._wreck_time, 0.0)


func _bar() -> PixelBar:
	return _city._health_bar


func test_gauge_follows_health() -> void:
	assert_almost(_bar().value, CityVehicle.HEALTH_MAX)
	_crash(100.0)
	assert_almost(_bar().value, _car().health)
	assert_true(_bar().value < CityVehicle.HEALTH_MAX)
	assert_true(_bar()._popup != null, "le premier choc est anime")


func test_gauge_is_reset_for_the_next_vehicle() -> void:
	_destroy()
	_run(City.WRECK_DELAY + STEP)
	assert_almost(_bar().value, CityVehicle.HEALTH_MAX)
	assert_true(_bar()._popup == null)
	assert_false(_bar()._tween.is_valid())
	assert_eq(_bar().fill_color, City.HEALTH_GREEN)


func test_gauge_colors() -> void:
	for step in [[61.0, City.HEALTH_GREEN], [60.0, City.HEALTH_ORANGE],
			[31.0, City.HEALTH_ORANGE], [30.0, Ui.COLOR_RED]]:
		assert_eq(City.health_color(step[0]), step[1], str(step[0]))
	_crash(400.0)
	assert_eq(_bar().fill_color, City.health_color(_car().health))


func _effects() -> CityEffects:
	return _city._world.effects


## Fumees vivantes apres une seconde a l'arret avec cette vie
func _smoke_at(health: float) -> int:
	_effects().clear()
	_car().health = health
	for i in 20:
		_effects().step(STEP, 0.0, false)
	return _effects().puff_count()


## Choc recu de l'obstacle place du cote donne (repere vehicule, nez vers -y)
func _dent_from(heading: float, side: Vector2) -> Vector3:
	var car := _car()
	car.dents.clear()
	car.health = CityVehicle.HEALTH_MAX
	car.heading = heading
	car.knock = -side.rotated(heading + PI / 2) * 50.0
	_crash(100.0)
	return car.dents[0]


func test_no_dent_without_damage() -> void:
	_city._on_crash(3.0)
	assert_true(_car().dents.is_empty())


func test_dent_is_where_the_hit_was_whatever_the_heading() -> void:
	for heading in [0.0, PI / 2, -PI / 2, 2.3]:
		var front := _dent_from(heading, Vector2.UP)
		assert_true(front.y < -_car().half_size.y + 3.0 and absf(front.x) < 0.1, str(front))
		var right := _dent_from(heading, Vector2.RIGHT)
		assert_true(right.x > _car().half_size.x - 3.0 and absf(right.y) < 0.1, str(right))


func test_dents_are_bounded_and_on_the_body() -> void:
	var half := _car().half_size
	for i in 30:
		_car().health = CityVehicle.HEALTH_MAX
		_car().knock = Vector2.from_angle(i * 0.7) * 50.0
		_car().impact = 300.0
		_car().take_damage()
	assert_eq(_car().dents.size(), CityVehicle.DENT_MAX)
	for dent in _car().dents:
		assert_true(absf(dent.x) <= half.x and absf(dent.y) <= half.y, str(dent))
		assert_between(dent.z, CityVehicle.DENT_RADIUS_MIN, CityVehicle.DENT_RADIUS_MAX)


func test_dents_reach_the_shader_and_not_the_next_vehicle() -> void:
	var material: ShaderMaterial = _city._world._actors[0]._material
	_crash(100.0)
	_city._world.sync()
	assert_eq(material.get_shader_parameter("dent_count"), 1)
	_destroy()
	_run(City.WRECK_DELAY + STEP)
	assert_true(_city._vehicles[1].dents.is_empty())


func test_hood_smoke_grows_with_damage() -> void:
	var nodes := _effects().find_children("*", "", true, false).size()
	assert_eq(_smoke_at(100.0), 0)
	var worn := _smoke_at(40.0)
	assert_true(worn > 0)
	assert_true(_smoke_at(20.0) > worn)
	assert_between(_smoke_at(0.0), worn + 1, CityEffects.PUFF_MAX)
	assert_eq(_effects().find_children("*", "", true, false).size(), nodes)


func test_wreck_throws_two_bursts_of_debris() -> void:
	_effects().clear()
	_destroy()
	assert_eq(_effects().debris_count(), 3 * CityEffects.DEBRIS_PER_CRASH)
