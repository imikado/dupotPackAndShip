extends TestCase

## Chariot du step 2 : 3 colis max, empiles, decharges dans un vehicule.

var _fork: Forklift
var _nodes: Array[Node] = []


func before_each() -> void:
	_fork = Forklift.create()
	add_child(_fork)
	_nodes.append(_fork)


func after_each() -> void:
	for node in _nodes:
		node.queue_free()
	_nodes.clear()


func _box() -> Box:
	var box := Box.create()
	box.setup(["camera"], _nodes.size())
	add_child(box)
	_nodes.append(box)
	return box


func test_capacity_is_three() -> void:
	for i in 3:
		assert_true(_fork.add_box(_box()))
	assert_true(_fork.is_full())
	assert_false(_fork.add_box(_box()), "4e colis refuse")
	assert_eq(_fork.boxes.size(), 3)


func test_boxes_stack_on_the_forks() -> void:
	var first := _box()
	_fork.add_box(first)
	var second := _box()
	_fork.add_box(second)
	assert_true(second.position.y < first.position.y, "le 2e colis est pose sur le 1er")


func test_take_top_gives_back_the_boxes_from_the_top() -> void:
	var first := _box()
	var second := _box()
	_fork.add_box(first)
	_fork.add_box(second)
	assert_eq(_fork.take_top(), second)
	assert_eq(second.get_parent(), null)
	assert_eq(second.z_index, 0)
	assert_eq(_fork.take_top(), first)
	assert_eq(_fork.take_top(), null)
	add_child(first)
	add_child(second)


func test_unload_into_vehicle_transfers_what_fits() -> void:
	for i in 3:
		_fork.add_box(_box())
	var car := Vehicle.create("car")
	car.setup("car")
	add_child(car)
	_nodes.append(car)
	var moved := _fork.unload_into(car)
	assert_eq(moved, 2, "la voiture ne prend que 2 colis")
	assert_eq(car.loaded.size(), 2)
	assert_eq(_fork.boxes.size(), 1)
	assert_eq(_fork.unload_into(car), 0, "plus de place")


func test_unload_counts_the_ca_of_the_vehicle() -> void:
	for i in 3:
		_fork.add_box(_box())
	var truck := Vehicle.create("truck_med")
	truck.setup("truck_med")
	add_child(truck)
	_nodes.append(truck)
	_fork.unload_into(truck)
	assert_eq(truck.ca_loaded(), 90)


func test_boxes_follow_the_heading_of_the_forklift() -> void:
	var box := _box()
	_fork.add_box(box)
	assert_true(box.position.x > 0.0, "fourches a droite au depart")
	_fork.set_heading(Vector2.LEFT)
	assert_true(box.position.x < 0.0, "colis passes a gauche")
	_fork.set_heading(Vector2.ZERO)
	assert_true(box.position.x < 0.0, "0 ne change rien")


func test_heading_and_texture_follow_the_direction() -> void:
	var sprite: Sprite2D = _fork.get_node("Sprite")
	var textures := {Vector2.UP: Forklift.TEX_UP, Vector2.LEFT: Forklift.TEX_SIDE,
			Vector2.DOWN: Forklift.TEX_DOWN, Vector2.RIGHT: Forklift.TEX_SIDE}
	for dir in textures:
		_fork.set_heading(dir)
		assert_eq(_fork.heading, dir)
		assert_eq(sprite.texture, textures[dir])
		assert_eq(sprite.flip_h, dir == Vector2.LEFT)


func test_a_diagonal_keeps_the_current_axis() -> void:
	_fork.set_heading(Vector2(1, -1).normalized())
	assert_eq(_fork.heading, Vector2.RIGHT, "reste de profil")
	_fork.set_heading(Vector2.UP)
	_fork.set_heading(Vector2(1, -1).normalized())
	assert_eq(_fork.heading, Vector2.UP, "reste de dos")
	_fork.set_heading(Vector2.ZERO)
	assert_eq(_fork.heading, Vector2.UP)


func test_the_stack_is_behind_going_up_and_in_front_going_down() -> void:
	var first := _box()
	var second := _box()
	_fork.add_box(first)
	_fork.add_box(second)
	var sprite := _fork.get_node("Sprite")
	var driver := _fork.get_node("Driver")
	_fork.set_heading(Vector2.UP)
	assert_true(first.position.y < -30.0 and second.position.y < first.position.y, "en haut")
	assert_true(second.get_index() < driver.get_index(), "derriere le conducteur")
	assert_true(first.get_index() < second.get_index())
	assert_eq(second.z_index, 0)
	_fork.set_heading(Vector2.DOWN)
	assert_true(first.position.y > -5.0, "en bas")
	assert_true(first.get_index() > sprite.get_index(), "devant l'engin")
	assert_true(second.get_index() > first.get_index())


func test_the_collision_follows_the_heading() -> void:
	var collision: CollisionShape2D = _fork.get_node("Body/Collision")
	for dir in [Vector2.UP, Vector2.LEFT, Vector2.DOWN, Vector2.RIGHT]:
		_fork.set_heading(dir)
		var rect := _fork.solid_rect()
		assert_eq(collision.shape.size, rect.size)
		assert_eq(collision.position, rect.get_center() - _fork.position)
	var other := Forklift.create()
	add_child(other)
	_nodes.append(other)
	_fork.set_heading(Vector2.UP)
	assert_eq(other.get_node("Body/Collision").shape.size, Forklift.SOLID_RECT.size, "forme non partagee")


func test_driver_shows_only_when_asked() -> void:
	var driver: Sprite2D = _fork.get_node("Driver")
	assert_false(driver.visible)
	_fork.set_driver(true)
	assert_true(driver.visible)


func _bubbles() -> Array:
	return get_children().filter(func(c): return c is SoapBubble and !c.is_queued_for_deletion())


func test_no_bubbles_without_driver() -> void:
	_fork.puff(1.0, 1.0)
	assert_eq(_bubbles().size(), 0)


func test_puff_scales_with_speed_and_is_capped() -> void:
	_fork.set_driver(true)
	_fork.puff(1.0, 1.0)
	var fast := _bubbles().size()
	assert_true(fast >= Forklift.BUBBLE_RATE_MAX - 1)
	for i in 5:
		_fork.puff(1.0, 1.0)
	assert_true(_bubbles().size() <= Forklift.MAX_BUBBLES)
	for b in _bubbles():
		b.free()
	_fork.puff(1.0, 0.0)
	assert_true(_bubbles().size() < fast)
	for b in _bubbles():
		b.free()


func test_a_bubble_frees_itself_after_its_life() -> void:
	var bubble := SoapBubble.spawn(self, Vector2.ZERO)
	for i in 40:
		bubble.step(0.1)
	assert_true(bubble.is_queued_for_deletion())
