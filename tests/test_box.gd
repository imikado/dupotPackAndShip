extends TestCase

## Carton de commande : acceptation, reservation (lancers en vol), minuteur.

var _boxes: Array[Box] = []


func after_each() -> void:
	for b in _boxes:
		b.queue_free()
	_boxes.clear()


func _make(items: Array, kind := GlobalGame.OrderKind.NORMAL) -> Box:
	var box := Box.create()
	box.setup(items, 1, kind)
	add_child(box)
	_boxes.append(box)
	return box


func test_setup_copies_items_and_sets_time() -> void:
	var items := ["camera", "usbkey"]
	var box := _make(items)
	items.clear()
	assert_eq(box.items.size(), 2)
	assert_almost(box.time_total, 24.0)
	assert_almost(box.time_left, 24.0)


func test_gold_box_is_shorter_and_pays_triple() -> void:
	var box := _make(["camera"], GlobalGame.OrderKind.GOLD)
	assert_almost(box.time_total, 18.0 * GlobalGame.GOLD_TIME_FACTOR)
	assert_eq(box.ca, 30 * GlobalGame.GOLD_CA_FACTOR)


func test_ca_is_the_sum_of_product_prices() -> void:
	var box := _make(["camera", "usbkey", "tablet"])
	assert_eq(box.ca, 30 + 10 + 50)


func test_address_is_inside_the_city_bounds() -> void:
	for i in 20:
		var box := _make(["camera"])
		assert_between(box.address.x, 0.0, 1.0)
		assert_between(box.address.y, 0.0, 1.0)


func test_accepts_requested_product_once() -> void:
	var box := _make(["camera", "usbkey"])
	assert_true(box.accepts("camera"))
	assert_false(box.accepts("tablet"))
	assert_false(box.add("camera"), "pas complet")
	assert_false(box.accepts("camera"), "deja pose")
	assert_true(box.accepts("usbkey"))


func test_add_returns_true_when_complete() -> void:
	var box := _make(["camera", "usbkey"])
	box.add("camera")
	assert_true(box.add("usbkey"))


func test_reserved_product_is_refused_until_released() -> void:
	var box := _make(["camera"])
	box.reserve("camera")
	assert_false(box.accepts("camera"), "un produit en vol est reserve")
	assert_true(box.accepts("camera", true), "mais son propre lancer passe")
	box.unreserve("camera")
	assert_true(box.accepts("camera"))


func test_reserve_is_not_duplicated() -> void:
	var box := _make(["camera"])
	box.reserve("camera")
	box.reserve("camera")
	assert_eq(box.reserved.size(), 1)


func test_fragile_refuses_throws_but_takes_hand_delivery() -> void:
	var box := _make(["camera"], GlobalGame.OrderKind.FRAGILE)
	assert_true(box.accepts("camera"))
	assert_false(box.accepts_throw("camera"))
	var normal := _make(["camera"])
	assert_true(normal.accepts_throw("camera"))


func test_shipped_box_accepts_nothing() -> void:
	var box := _make(["camera"])
	box.add("camera")
	box.ship()
	assert_eq(box.state, Box.State.SHIPPED)
	assert_false(box.accepts("camera"))


func test_timer_waits_for_arrival() -> void:
	var box := _make(["camera"])
	assert_false(box.tick(5.0))
	assert_almost(box.time_left, box.time_total, 0.0001, "pas arrive : le temps ne tourne pas")
	box.arrived = true
	box.tick(5.0)
	assert_almost(box.time_left, box.time_total - 5.0)


func test_timer_keeps_running_once_started() -> void:
	# un carton qui avance d'un cran apres une expedition continue de compter
	var box := _make(["camera"])
	box.arrived = true
	box.tick(1.0)
	box.arrived = false
	box.tick(1.0)
	assert_almost(box.time_left, box.time_total - 2.0)


func test_timer_expires() -> void:
	var box := _make(["camera"])
	box.arrived = true
	assert_false(box.tick(box.time_total - 1.0))
	assert_true(box.tick(1.5))
	assert_almost(box.time_left, 0.0)


func test_clock_freezes_and_rush_speeds_up() -> void:
	var box := _make(["camera"])
	box.arrived = true
	box.tick(3.0, 0.0)
	assert_almost(box.time_left, box.time_total, 0.0001, "gele")
	box.tick(2.0, 1.5)
	assert_almost(box.time_left, box.time_total - 3.0)


func test_failed_box_does_not_tick() -> void:
	var box := _make(["camera"])
	box.arrived = true
	box.fail()
	assert_false(box.tick(1000.0))
	assert_eq(box.state, Box.State.FAILED)


func test_tick_without_sound_still_counts_down() -> void:
	# BUG-11 : seul le carton le plus urgent joue le tic, les autres
	# clignotent en silence mais leur minuteur tourne normalement
	var box := _make(["camera"])
	box.arrived = true
	box.time_left = 3.0
	assert_false(box.tick(1.0, 1.0, false))
	assert_almost(box.time_left, 2.0)
	assert_false(box.tick(1.0))
	assert_almost(box.time_left, 1.0)


func test_addresses_cover_every_crossing_evenly() -> void:
	var seen := {}
	for i in 3600:
		var ci := CityLayout.customer_inter(CityLayout.random_address())
		seen[ci] = seen.get(ci, 0) + 1
	assert_eq(seen.size(), CityLayout.GRID * CityLayout.GRID)
	for ci in seen:
		var mean := 3600 / (CityLayout.GRID * CityLayout.GRID)
		assert_between(seen[ci], mean / 2, mean * 8 / 5)
