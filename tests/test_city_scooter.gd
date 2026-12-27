extends TestCase

## Step 3 : chute du scooter.

const STEP := 0.05
# Glissade, a terre, se releve, avec une marge
const UP_AFTER := City.FALL_SLIDE_TIME + City.FALL_DOWN_TIME + City.FALL_RISE_TIME + 0.1

var _city: City


func before_each() -> void:
	_load(false)


func _load(map: bool) -> void:
	GlobalGame.dock_time_left = 0
	GlobalGame.delivery_fleet.assign([
		{"kind": "scooter", "boxes": [{"ca": 30, "address": Vector2(0.5, 0.5)}, {"ca": 10, "address": Vector2(0.2, 0.2)}]},
		{"kind": "car", "boxes": [{"ca": 30, "address": Vector2(0.8, 0.8)}]},
	])
	_city = load("res://src/Levels/City.tscn").instantiate()
	_city.map_enabled = map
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


## Milieu d'un carrefour : degage de tous cotes
func _road() -> Vector2:
	return _city.inter(Vector2i(2, 2))


func _scooter() -> CityVehicle:
	return _city._vehicles[0]


func _run(time: float) -> void:
	for i in ceili(time / STEP):
		_city._physics_process(STEP)


func _press() -> void:
	Input.action_release("vehicle")
	_city._vehicle_was_down = false
	Input.action_press("vehicle")
	_city._physics_process(STEP)
	Input.action_release("vehicle")


func _fall(at := Vector2.INF) -> void:
	if at == Vector2.INF:
		at = _road()
	_scooter().position = at
	_scooter().last_motion = Vector2.RIGHT * 100.0
	_city._on_crash(2.0)
	_city._fall_off()


## Fonce vers le haut sur le bord du monde
func _hit_wall(speed: float) -> void:
	var wall := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	(shape.shape as RectangleShape2D).size = Vector2(100, 20)
	wall.add_child(shape)
	_city.add_child(wall)
	_scooter().position = _road()
	wall.position = _scooter().position + Vector2(0, -22)
	_scooter().heading = -PI / 2
	_scooter().speed = speed
	await get_tree().physics_frame
	await get_tree().physics_frame
	for i in 20:
		_city._physics_process(1.0 / 60.0)


func test_fast_wall_throws_gordon_off() -> void:
	await _hit_wall(120.0)
	assert_true(_scooter().fallen)
	assert_true(_city._on_foot)
	assert_almost(_city._gordon.heading, -PI / 2)


func test_slow_wall_does_nothing() -> void:
	await _hit_wall(City.SKIP_SPEED * 3.0)
	assert_false(_scooter().fallen)
	assert_false(_city._on_foot)


func test_traffic_and_parked_cars_make_him_fall() -> void:
	var at := _road()
	_scooter().position = at
	_scooter().heading = 0.0
	_scooter().speed = 90.0
	_city._parked = [{"pos": at + Vector2(14, 0)}]
	_city._physics_process(STEP)
	assert_true(_scooter().fallen, "vehicule gare")
	_city._get_in()
	_city._parked = []
	_city._spawn_traffic()
	var car: TrafficCar = _city._traffic[0]
	_city._traffic.assign([car])
	car.set_physics_process(false)
	_scooter().position = car.position - Vector2(14, 0)
	_scooter().heading = 0.0
	_scooter().speed = 90.0
	_scooter()._crash_time = 0.0
	_city._physics_process(0.001)
	assert_true(_scooter().fallen, "circulation")


func test_the_car_never_falls() -> void:
	_city._activate(1)
	_city._on_crash(3.0)
	_city._physics_process(STEP)
	assert_false(_city._vehicles[1].fallen)
	assert_false(_city._on_foot)


func test_thrown_forward_and_stopped_by_walls() -> void:
	_fall()
	var from := _scooter().position
	_run(City.FALL_SLIDE_TIME)
	assert_true(_city._gordon.position.x > from.x + 15.0)
	_city._get_in()
	var wall := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	(shape.shape as RectangleShape2D).size = Vector2(10, 100)
	wall.add_child(shape)
	_city.add_child(wall)
	wall.position = from + Vector2(16, 0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_fall(from)
	_run(City.FALL_SLIDE_TIME)
	assert_true(_city._gordon.position.x <= from.x + 11.0 - CityGordon.RADIUS + 0.5)


func test_gets_up_alone_and_ignores_commands_before() -> void:
	_fall()
	Input.action_press("move_up")
	_run(City.FALL_SLIDE_TIME)
	var at := _city._gordon.position
	_press()
	_run(City.FALL_DOWN_TIME - 0.2)
	assert_eq(_city._gordon.pose, CityGordon.Pose.DOWN)
	assert_almost(_city._gordon.position.y, at.y)
	assert_true(_scooter().fallen)
	_run(UP_AFTER)
	assert_eq(_city._gordon.pose, CityGordon.Pose.WALK)
	assert_true(_city._gordon.position.y < at.y)


func test_remounts_only_from_close_by() -> void:
	_fall()
	_run(UP_AFTER)
	assert_eq(_city.gps_target().pos, _scooter().position)
	_city._gordon.position = _scooter().position + Vector2(60, 0)
	_press()
	assert_true(_scooter().fallen)
	_city._gordon.position = _scooter().position + Vector2(10, 0)
	_press()
	assert_false(_scooter().fallen)
	assert_false(_city._on_foot)
	var at := _scooter().position
	Input.action_press("move_up")
	_run(0.5)
	assert_true(_scooter().position != at)


func test_no_parcel_from_a_fallen_scooter() -> void:
	_fall()
	_run(UP_AFTER)
	_city._gordon.position = _city._rear_point()
	_city.interact()
	assert_false(_city._gordon.carrying)
	assert_true(_city._on_foot, "action ne fait rien")
	_city.use_vehicle()
	assert_false(_city._on_foot, "le pare-chocs fait remonter")


func test_remount_at_the_depot() -> void:
	_fall(City.DEPOT)
	_run(UP_AFTER)
	_city._gordon.position = City.DEPOT + Vector2(0, 10)
	_city._refresh_hint()
	assert_eq(_city._hint.text, tr("CITY_REMOUNT") % GlobalInput.action_label("vehicle", GlobalInput.last_device))
	_press()
	assert_false(_scooter().fallen)


func test_timer_runs_and_time_up_shows_the_summary() -> void:
	_fall()
	var time := _city._stage_time
	_city._process(1.0)
	assert_almost(_city._stage_time, time - 1.0)
	_city._process(_city._stage_time + 1.0)
	assert_true(_city._ended)
	assert_false(_scooter().fallen)
	_city._process(City.TIME_UP_DELAY + 0.1)
	assert_true(_city._time_up_left <= 0.0)


func test_red_light_bust_wins_over_the_fall() -> void:
	_city._red_faults = City.RED_LIGHT_LIVES - 1
	_city._on_crash(2.0)
	_city._red_light_fault(_scooter(), Vector2.RIGHT)
	_city._physics_process(STEP)
	assert_true(_city._busted)
	assert_false(_scooter().fallen)
	assert_false(_city._fall_pending)


func test_map_waits_until_he_is_up() -> void:
	_city.queue_free()
	await frames()
	_load(true)
	_city._close_map()
	_city._deliver(_city._customers[0])
	_fall()
	_run(City.MAP_DELAY + 0.1)
	assert_false(_city._choosing)
	_city.use_gps()
	assert_false(_city._choosing)
	_run(UP_AFTER)
	assert_true(_city._choosing)
