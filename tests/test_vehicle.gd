extends TestCase

## Vehicules de livraison du step 2 : capacite, chargement.

var _nodes: Array[Node] = []


func after_each() -> void:
	for node in _nodes:
		node.queue_free()
	_nodes.clear()


func _make(kind: String) -> Vehicle:
	var vehicle := Vehicle.create(kind)
	vehicle.setup(kind)
	add_child(vehicle)
	_nodes.append(vehicle)
	return vehicle


func _box(number: int) -> Box:
	var box := Box.create()
	box.setup(["camera"], number)
	add_child(box)
	_nodes.append(box)
	return box


func test_setup_reads_capacity() -> void:
	var truck := _make("truck_big")
	assert_eq(truck.capacity, 6)
	var scooter := _make("scooter")
	assert_eq(scooter.capacity, 1)


func test_every_kind_announces_its_perk() -> void:
	for kind in GlobalGame.VEHICLE_ORDER:
		var key: String = GlobalGame.VEHICLES[kind].perk
		assert_true(tr(key) != key, key)


func test_width_follows_the_kind() -> void:
	assert_true(_make("truck_big").get_width() > _make("truck_med").get_width())
	assert_true(_make("truck_med").get_width() > _make("car").get_width())
	assert_true(_make("car").get_width() > _make("scooter").get_width())


func test_load_box_up_to_capacity() -> void:
	var car := _make("car")
	assert_true(car.load_box(_box(1)))
	assert_true(car.load_box(_box(2)))
	assert_true(car.is_full())
	assert_false(car.load_box(_box(3)), "voiture pleine : refus")
	assert_eq(car.loaded.size(), 2)
	assert_false(car.loaded[0].visible, "le colis disparait dans le vehicule")


func test_ca_loaded_is_the_sum_of_the_boxes() -> void:
	var truck := _make("truck_med")
	truck.load_box(_box(1))
	truck.load_box(_box(2))
	assert_eq(truck.ca_loaded(), 60)
