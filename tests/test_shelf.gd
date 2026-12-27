extends TestCase

## Etagere : une armoire = un produit, capacite, reservee (casque), reassort.

var _shelves: Array[Shelf] = []


func after_each() -> void:
	for s in _shelves:
		s.queue_free()
	_shelves.clear()


func _make(row := Shelf.Row.TOP, start := "", reserved := "") -> Shelf:
	var shelf := Shelf.create()
	shelf.row = row
	shelf.start_product = start
	shelf.reserved = reserved
	add_child(shelf)
	_shelves.append(shelf)
	return shelf


func test_start_stock_depends_on_row() -> void:
	var top := _make(Shelf.Row.TOP, "camera")
	top.fill_start()
	assert_eq(top.count_of("camera"), GlobalGame.STOCK_TOP)
	var bottom := _make(Shelf.Row.BOTTOM, "usbkey")
	bottom.fill_start()
	assert_eq(bottom.count_of("usbkey"), GlobalGame.STOCK_BOTTOM)
	assert_eq(bottom.slots[1], "", "l'autre tablette reste vide")


func test_take_one_crate_at_a_time_then_empties() -> void:
	var shelf := _make(Shelf.Row.BOTTOM, "camera")
	shelf.fill_start()
	assert_eq(shelf.take(0), "camera")
	assert_eq(shelf.count_of("camera"), 1)
	assert_eq(shelf.take(0), "camera")
	assert_eq(shelf.slots[0], "")
	assert_eq(shelf.get_full_slot(), -1)
	assert_eq(shelf.get_stocked(), "")


func test_one_product_per_shelf() -> void:
	var shelf := _make(Shelf.Row.TOP, "camera")
	shelf.fill_start()
	assert_eq(shelf.get_slot_for("usbkey"), -1, "armoire deja occupee par un autre produit")
	assert_ne(shelf.get_slot_for("camera"), -1)


func test_empty_shelf_accepts_anything_but_reserved() -> void:
	var shelf := _make()
	assert_eq(shelf.get_slot_for("camera"), 0)
	assert_eq(shelf.get_slot_for(GlobalGame.HEADPHONES), -1, "le casque n'va que dans son armoire")


func test_slot_capacity() -> void:
	var shelf := _make()
	for i in GlobalGame.SLOT_CAPACITY:
		var slot := shelf.get_slot_for("camera")
		assert_eq(slot, 0)
		shelf.put(slot, "camera")
	assert_eq(shelf.get_slot_for("camera"), 1, "1re tablette pleine : la 2e")
	for i in GlobalGame.SLOT_CAPACITY:
		shelf.put(1, "camera")
	assert_eq(shelf.get_slot_for("camera"), -1, "armoire pleine")


func test_incoming_product_reserves_the_shelf() -> void:
	var shelf := _make()
	shelf.incoming = "tablet"
	assert_eq(shelf.get_product(), "tablet")
	assert_eq(shelf.get_slot_for("camera"), -1)
	assert_ne(shelf.get_slot_for("tablet"), -1)
	assert_eq(shelf.get_stocked(), "", "pas encore de stock reel")


func test_reserved_shelf_only_takes_its_product() -> void:
	var shelf := _make(Shelf.Row.TOP, "", GlobalGame.HEADPHONES)
	assert_true(shelf.allows(GlobalGame.HEADPHONES))
	assert_false(shelf.allows("camera"))
	assert_eq(shelf.capacity, GlobalGame.HEADPHONES_CAPACITY)
	assert_eq(shelf.get_slot_for("camera"), -1)


func test_normal_shelf_capacity() -> void:
	assert_eq(_make().capacity, GlobalGame.SLOT_CAPACITY)


func test_set_slot_zero_count_clears() -> void:
	var shelf := _make()
	shelf.set_slot(0, "camera", 0)
	assert_eq(shelf.slots[0], "")
	shelf.set_slot(0, "camera")
	assert_eq(shelf.counts[0], shelf.capacity, "sans nombre : tablette pleine")


func test_count_of_sums_both_slots() -> void:
	var shelf := _make()
	shelf.set_slot(0, "camera", 3)
	shelf.set_slot(1, "camera", 2)
	assert_eq(shelf.count_of("camera"), 5)
	assert_eq(shelf.count_of("usbkey"), 0)


func test_can_reach_front_of_the_shelf() -> void:
	var shelf := _make()
	shelf.position = Vector2(200, 100)
	assert_true(shelf.can_reach(Vector2(200, 104)))
	assert_true(shelf.can_reach(Vector2(200, 108)))
	assert_false(shelf.can_reach(Vector2(200, 130)))
	assert_false(shelf.can_reach(Vector2(300, 100)))


func test_hint_tint_and_broken() -> void:
	var shelf := _make()
	shelf.set_hint(true)
	assert_ne(shelf.get_node("Sprite").modulate, Color.WHITE)
	shelf.set_hint(false)
	assert_eq(shelf.get_node("Sprite").modulate, Color.WHITE)
	shelf.set_broken(true)
	assert_true(shelf.broken)
	shelf.set_broken(false)
	assert_false(shelf.broken)


func test_flash_keeps_hint_tint() -> void:
	var shelf := _make()
	shelf.set_hint(true)
	shelf.flash()
	await get_tree().create_timer(0.4).timeout
	assert_eq(shelf.get_node("Sprite").modulate, Shelf.HINT_TINT)


func test_hint_removed_during_flash() -> void:
	var shelf := _make()
	shelf.set_hint(true)
	shelf.flash()
	shelf.set_hint(false)
	await get_tree().create_timer(0.4).timeout
	assert_eq(shelf.get_node("Sprite").modulate, Color.WHITE)


func test_hint_comes_back_after_repair() -> void:
	var shelf := _make()
	shelf.set_broken(true)
	shelf.set_hint(true)
	assert_eq(shelf.get_node("Sprite").modulate, Color.WHITE)
	shelf.set_broken(false)
	await get_tree().create_timer(0.4).timeout
	assert_eq(shelf.get_node("Sprite").modulate, Shelf.HINT_TINT)
