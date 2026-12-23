extends TestCase

## Transpalette du step 2 : 3 colis max, empiles, decharges dans un vehicule.

var _pallet: PalletJack
var _nodes: Array[Node] = []


func before_each() -> void:
	_pallet = PalletJack.create()
	add_child(_pallet)
	_nodes.append(_pallet)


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
		assert_true(_pallet.add_box(_box()))
	assert_true(_pallet.is_full())
	assert_false(_pallet.add_box(_box()), "4e colis refuse")
	assert_eq(_pallet.boxes.size(), 3)


func test_boxes_stack_on_the_forks() -> void:
	var first := _box()
	_pallet.add_box(first)
	var second := _box()
	_pallet.add_box(second)
	assert_true(second.position.y < first.position.y, "le 2e colis est pose sur le 1er")


func test_unload_into_vehicle_transfers_what_fits() -> void:
	for i in 3:
		_pallet.add_box(_box())
	var car := Vehicle.create("car")
	car.setup("car")
	add_child(car)
	_nodes.append(car)
	var moved := _pallet.unload_into(car)
	assert_eq(moved, 2, "la voiture ne prend que 2 colis")
	assert_eq(car.loaded.size(), 2)
	assert_eq(_pallet.boxes.size(), 1)
	assert_eq(_pallet.unload_into(car), 0, "plus de place")


func test_unload_counts_the_ca_of_the_vehicle() -> void:
	for i in 3:
		_pallet.add_box(_box())
	var truck := Vehicle.create("truck_med")
	truck.setup("truck_med")
	add_child(truck)
	_nodes.append(truck)
	_pallet.unload_into(truck)
	assert_eq(truck.ca_loaded(), 90)
