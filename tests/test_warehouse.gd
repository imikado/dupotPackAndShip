extends TestCase

## Scene de jeu : ciblage, depot dans les cartons, lancers, reassort, combo,
## evenements, bonus. La scene reelle est instanciee ; _process est coupe et
## les tests l'appellent a la main quand il le faut.

const D := GlobalGame.Difficulty
const BOX_Y := 228.0

var wh: Node2D
var gordon: Gordon


func before_each() -> void:
	wh = load("res://src/Levels/Warehouse.tscn").instantiate()
	add_child(wh)
	await frames(2)
	wh.set_process(false)
	wh._playing = true
	wh._spawn_timer = 9999.0
	wh._event_timer = 9999.0
	gordon = wh._gordon


func after_each() -> void:
	wh.queue_free()
	await frames(2)
	# La passation vers LoadingDock laisse des colis detaches dans
	# GlobalGame.dock_boxes : on les libere et on coupe le mode test
	GlobalGame.test_mode = false
	for box in GlobalGame.dock_boxes:
		if is_instance_valid(box):
			box.free()
	GlobalGame.dock_boxes = []


# --- argent et vente de secours -----------------------------------------------

func test_defeat_with_boxed_parcels_scores_and_saves_once() -> void:
	GlobalGame.test_mode = true
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GlobalGame.scores_path))
	GlobalGame.ca_boxed = 200
	GlobalGame.shipped = 2
	wh._game_over()
	wh._quit_to_menu()
	assert_eq(GlobalGame.last_rescue, 50)
	assert_eq(GlobalGame.score, 50)
	var list := GlobalGame.get_high_scores()
	assert_eq(list.size(), 1)
	assert_eq(int(list[0].score), 50)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GlobalGame.scores_path))


func test_boxed_counter_waits_for_the_coins() -> void:
	GlobalGame.ca_boxed = 240
	wh._fly_coins(100, Vector2(200, 200))
	wh._refresh_boxed()
	assert_eq(wh._boxed_label.text, wh.tr("GAME_BOXED") % 140)
	assert_between(wh._coins_layer.get_child_count(), 3, 5)
	wh._drop_coins()
	assert_eq(wh._boxed_label.text, wh.tr("GAME_BOXED") % 240)


# --- aides ---------------------------------------------------------------------

func _box(items: Array, x := 200.0, kind := GlobalGame.OrderKind.NORMAL) -> Box:
	var box := Box.create()
	box.setup(items, wh._boxes.size() + 1, kind)
	wh._boxes_layer.add_child(box)
	box.position = Vector2(x, BOX_Y)
	box.arrived = true
	wh._boxes.append(box)
	return box


func _clear_shelves() -> void:
	for shelf in wh._shelves:
		for i in shelf.slots.size():
			shelf.set_slot(i, "")


func _shelf_with(product: String, row: int) -> Shelf:
	for shelf in wh._shelves:
		if shelf.start_product == product and shelf.row == row:
			return shelf
	return null


func _trexes() -> Array:
	return wh._world.get_children().filter(func(n): return n is TRex)


# --- ciblage -----------------------------------------------------------------------

func test_empty_handed_prefers_the_shelf_over_a_box_that_wants_nothing() -> void:
	var shelf: Shelf = wh._shelves[0]
	shelf.position = Vector2(200, 192)
	gordon.position = Vector2(200, 199)
	_box(["camera"], 200.0)
	assert_eq(wh._find_target(), shelf)


func test_box_wins_when_carrying_a_product_it_accepts() -> void:
	var shelf: Shelf = wh._shelves[0]
	shelf.position = Vector2(200, 192)
	gordon.position = Vector2(200, 199)
	var box := _box(["camera"], 200.0)
	gordon.take("camera")
	assert_eq(wh._find_target(), box)


func test_shelf_wins_when_the_box_refuses_the_product() -> void:
	var shelf: Shelf = wh._shelves[0]
	shelf.position = Vector2(200, 192)
	gordon.position = Vector2(200, 199)
	_box(["camera"], 200.0)
	gordon.take("tablet")
	assert_eq(wh._find_target(), shelf)


func test_box_still_targeted_alone_so_the_product_is_not_dropped_by_mistake() -> void:
	gordon.position = Vector2(300, 205)
	var box := _box(["camera"], 300.0)
	gordon.take("tablet")
	assert_eq(wh._find_target(), box, "refus visible plutot qu'un produit pose au sol")


func test_nothing_in_reach_means_no_target() -> void:
	gordon.position = Vector2(300, 140)
	_box(["camera"], 300.0)
	assert_null(wh._find_target())


func test_box_that_accepts_beats_a_closer_one_that_does_not() -> void:
	gordon.position = Vector2(205, 205)
	var far := _box(["camera"], 185.0)
	_box(["tablet"], 204.0)
	gordon.take("camera")
	assert_eq(wh._find_target(), far)


func test_floor_item_first_when_a_hand_is_free() -> void:
	gordon.position = Vector2(300, 140)
	wh._spawn_floor_item("camera", gordon.position + Vector2(4, 0))
	assert_true(wh._find_target() is FloorItem)
	gordon.take("usbkey")
	assert_null(wh._find_target(), "mains pleines : on ne ramasse pas")


func test_cannot_interact_with_box_that_does_not_want_the_product() -> void:
	var box := _box(["camera"])
	assert_false(wh._can_interact(box), "mains vides")
	gordon.take("tablet")
	assert_false(wh._can_interact(box))
	gordon.drop()
	gordon.take("camera")
	assert_true(wh._can_interact(box))


func test_box_in_transit_cannot_be_filled_by_hand() -> void:
	var box := _box(["camera"], 200.0)
	box.arrived = false
	wh._move_boxes(0.0)
	assert_false(box.arrived, "encore en course sur le tapis")
	gordon.position = Vector2(200, 205)
	gordon.take("camera")
	assert_null(wh._box_near(gordon.position), "pas de depot avant l'arrivee a sa place")
	box.position.x = 440.0
	wh._move_boxes(0.0)
	assert_true(box.arrived)
	gordon.position = Vector2(440, 205)
	assert_eq(wh._box_near(gordon.position), box)


# --- depot / sac a dos --------------------------------------------------------------

func test_use_box_delivers_the_product_the_box_wants_from_the_stack() -> void:
	gordon.equip_backpack(10.0)
	gordon.take("camera")
	gordon.take("usbkey")
	var box := _box(["camera"])
	wh._use_box(box)
	assert_eq(gordon.carried_list, ["usbkey"] as Array[String])
	assert_eq(box.state, Box.State.SHIPPED)
	assert_eq(GlobalGame.shipped, 1)


func test_use_box_refuses_unwanted_product() -> void:
	gordon.take("tablet")
	var box := _box(["camera"])
	wh._use_box(box)
	assert_eq(gordon.carried, "tablet")
	assert_eq(box.state, Box.State.WAITING)


func test_use_shelf_takes_a_second_product_with_the_backpack() -> void:
	var shelf := _shelf_with("usbkey", Shelf.Row.TOP)
	gordon.equip_backpack(10.0)
	gordon.take("camera")
	wh._use_shelf(shelf)
	assert_eq(gordon.carry_count(), 2)
	assert_eq(gordon.carried, "usbkey")


func test_use_shelf_puts_back_when_hands_are_full() -> void:
	var shelf := _shelf_with("usbkey", Shelf.Row.TOP)
	var before := shelf.count_of("usbkey")
	gordon.take("usbkey")
	wh._use_shelf(shelf)
	assert_false(gordon.is_carrying())
	assert_eq(shelf.count_of("usbkey"), before + 1)


func test_use_empty_shelf_does_nothing() -> void:
	var shelf := _shelf_with("usbkey", Shelf.Row.TOP)
	shelf.set_slot(0, "")
	wh._use_shelf(shelf)
	assert_false(gordon.is_carrying())


# BUG-03 : une main libre (sac a dos) devant une armoire vide ou incompatible
# en prise ne doit pas empecher d'y ranger son produit

func test_use_shelf_stores_carried_product_on_empty_shelf_with_backpack() -> void:
	var shelf := _shelf_with("usbkey", Shelf.Row.TOP)
	_clear_shelves()
	gordon.equip_backpack(10.0)
	gordon.take("camera")
	wh._use_shelf(shelf)
	assert_false(gordon.is_carrying(), "main libre avec le sac a dos : le produit est range")
	assert_eq(shelf.count_of("camera"), 1)


func test_use_shelf_stores_carried_product_on_empty_shelf_without_backpack() -> void:
	var shelf := _shelf_with("usbkey", Shelf.Row.TOP)
	_clear_shelves()
	gordon.take("camera")
	wh._use_shelf(shelf)
	assert_false(gordon.is_carrying())
	assert_eq(shelf.count_of("camera"), 1)


func test_use_empty_shelf_empty_handed_still_refuses() -> void:
	var shelf := _shelf_with("usbkey", Shelf.Row.TOP)
	_clear_shelves()
	wh._use_shelf(shelf)
	assert_false(gordon.is_carrying())
	assert_eq(shelf.get_stocked(), "", "mains vides devant armoire vide : rien ne se passe")


func test_broken_shelf_refuses() -> void:
	var shelf := _shelf_with("usbkey", Shelf.Row.TOP)
	shelf.set_broken(true)
	wh._use_shelf(shelf)
	assert_false(gordon.is_carrying())
	assert_false(wh._can_interact(shelf))


# --- lancers --------------------------------------------------------------------------

func test_throw_target_prefers_a_normal_box_over_a_closer_fragile_one() -> void:
	_box(["camera"], 200.0, GlobalGame.OrderKind.FRAGILE)
	var normal := _box(["camera"], 215.0)
	assert_eq(wh._pick_throw_box("camera", Vector2(200, 230)), normal)


func test_throw_target_falls_back_on_fragile_box() -> void:
	var fragile := _box(["camera"], 200.0, GlobalGame.OrderKind.FRAGILE)
	assert_eq(wh._pick_throw_box("camera", Vector2(200, 230)), fragile, "le produit s'y brisera")


func test_throw_target_none_away_from_the_belt_or_for_unwanted_product() -> void:
	_box(["camera"], 200.0)
	assert_null(wh._pick_throw_box("camera", Vector2(200, 120)))
	assert_null(wh._pick_throw_box("tablet", Vector2(200, 230)))
	assert_null(wh._pick_throw_box("camera", Vector2(300, 230)), "trop loin du carton")


func test_reserved_box_is_not_a_throw_target() -> void:
	var box := _box(["camera"], 200.0)
	box.reserve("camera")
	assert_null(wh._pick_throw_box("camera", Vector2(200, 230)))


func test_throw_ignores_a_box_still_rolling() -> void:
	var box := _box(["camera"], 200.0)
	box.arrived = false
	wh._move_boxes(0.0)
	assert_false(box.arrived)
	assert_null(wh._pick_throw_box("camera", Vector2(200, 230)), "carton en transit : minuteur pas demarre")
	box.position.x = 440.0
	wh._move_boxes(0.0)
	assert_eq(wh._pick_throw_box("camera", Vector2(440, 230)), box)


func test_throw_reserves_the_box_in_flight_then_fills_it() -> void:
	_clear_shelves()
	var box := _box(["camera"], 200.0)
	gordon.position = Vector2(200, 150)
	gordon.facing = Vector2.DOWN
	gordon.take("camera")
	wh._throw(80.0)
	assert_true("camera" in box.reserved)
	assert_eq(wh._in_flight.get("camera", 0), 1)
	assert_true(wh._has_stock("camera"), "un produit en vol compte comme du stock")
	assert_false(gordon.is_carrying())
	await get_tree().create_timer(0.8).timeout
	assert_eq(box.state, Box.State.SHIPPED)
	assert_eq(box.reserved.size(), 0)
	assert_eq(wh._in_flight.get("camera", 0), 0)


func test_second_throw_cannot_take_the_slot_of_the_first() -> void:
	_clear_shelves()
	var box := _box(["camera"], 200.0)
	gordon.position = Vector2(200, 150)
	gordon.facing = Vector2.DOWN
	gordon.take("camera")
	wh._throw(80.0)
	gordon.take("camera")
	wh._throw(80.0)
	await get_tree().create_timer(0.8).timeout
	assert_eq(box.state, Box.State.SHIPPED)
	assert_eq(wh._floor_items.size(), 1, "le 2e produit retombe par terre")


func test_throw_at_fragile_box_breaks_the_product() -> void:
	_clear_shelves()
	var box := _box(["camera"], 200.0, GlobalGame.OrderKind.FRAGILE)
	gordon.position = Vector2(200, 150)
	gordon.facing = Vector2.DOWN
	gordon.take("camera")
	wh._throw(80.0)
	await get_tree().create_timer(0.8).timeout
	assert_eq(box.state, Box.State.WAITING)
	assert_eq(box.inserted.size(), 0)
	assert_eq(wh._floor_items.size(), 0)


# --- stock et reassort ----------------------------------------------------------------

func test_has_stock_counts_shelves_hands_floor_and_ignores_broken_shelves() -> void:
	_clear_shelves()
	assert_false(wh._has_stock("camera"))
	gordon.take("camera")
	assert_true(wh._has_stock("camera"))
	gordon.drop()
	assert_false(wh._has_stock("camera"))
	wh._spawn_floor_item("camera", Vector2(100, 150))
	assert_true(wh._has_stock("camera"))
	wh._floor_items[0].expire()
	assert_false(wh._has_stock("camera"))
	var shelf := _shelf_with("camera", Shelf.Row.TOP)
	shelf.set_slot(0, "camera", 2)
	assert_true(wh._has_stock("camera"))
	shelf.set_broken(true)
	assert_false(wh._has_stock("camera"), "stock d'une etagere en panne inutilisable")


func test_restock_not_triggered_while_gordon_holds_the_last_product() -> void:
	_clear_shelves()
	gordon.take("camera")
	wh._check_restock("camera")
	assert_false(wh._restocking.get("camera", false))


func test_restock_triggered_when_the_last_product_is_used() -> void:
	_clear_shelves()
	var box := _box(["camera"])
	gordon.take("camera")
	wh._use_box(box)
	assert_true(wh._restocking.get("camera", false))


func test_restock_cancelled_if_stock_comes_back_during_the_delay() -> void:
	_clear_shelves()
	wh._check_restock("camera")
	assert_true(wh._restocking.get("camera", false))
	_shelf_with("camera", Shelf.Row.TOP).set_slot(0, "camera", 1)
	await get_tree().create_timer(GlobalGame.get_restock_delay(1) + 0.3).timeout
	assert_false(wh._restocking.get("camera", false))
	assert_eq(_trexes().size(), 0)


func test_restock_sends_a_trex_and_reserves_the_shelves() -> void:
	_clear_shelves()
	wh._check_restock("camera")
	await get_tree().create_timer(GlobalGame.get_restock_delay(1) + 0.3).timeout
	assert_eq(_trexes().size(), 1)
	var reserved := 0
	for shelf in wh._shelves:
		if shelf.incoming == "camera":
			reserved += 1
	assert_eq(reserved, 2, "une armoire en bas, une en haut")


func test_restock_delay_grows_with_the_level() -> void:
	wh._level = 1
	var low: float = GlobalGame.get_restock_delay(wh._level)
	wh._level = 6
	assert_true(GlobalGame.get_restock_delay(wh._level) > low)


func test_floor_item_expiring_triggers_restock_when_it_was_the_last() -> void:
	_clear_shelves()
	wh._spawn_floor_item("camera", Vector2(100, 150))
	wh._check_restock("camera")
	assert_false(wh._restocking.get("camera", false), "le produit au sol compte")
	wh._floor_items[0].expire()
	assert_true(wh._restocking.get("camera", false))


func test_restock_shelf_replacing_the_last_stock_rechecks_the_replaced_product() -> void:
	_clear_shelves()
	var camera_shelf := _shelf_with("camera", Shelf.Row.TOP)
	camera_shelf.set_slot(0, "camera", 1)
	# Le T-Rex livre des cles USB a la place du dernier appareil photo
	wh._restock_shelf(camera_shelf, "usbkey", GlobalGame.STOCK_TOP, false)
	assert_true(wh._restocking.get("camera", false), "le produit efface par le remplacement est reassorti")


func test_restock_shelf_keeps_stock_of_the_same_product() -> void:
	var shelf := _shelf_with("camera", Shelf.Row.TOP)
	shelf.set_slot(0, "camera", 1)
	wh._restock_shelf(shelf, "camera", GlobalGame.STOCK_TOP, false)
	assert_true(shelf.count_of("camera") > 1)
	assert_false(wh._restocking.get("camera", false), "il reste du stock : pas de reassort")


func test_periodic_stock_check_triggers_restock_for_a_product_with_no_stock() -> void:
	_clear_shelves()
	assert_false(wh._restocking.get("camera", false))
	wh._periodic_stock_check()
	assert_true(wh._restocking.get("camera", false), "garde-fou periodique")


func test_periodic_stock_check_does_nothing_while_stock_remains() -> void:
	wh._periodic_stock_check()
	assert_false(wh._restocking.get("camera", false))
	assert_false(wh._restocking.get("usbkey", false))


func test_restock_shelf_skips_a_broken_shelf() -> void:
	var shelf := _shelf_with("usbkey", Shelf.Row.TOP)
	_clear_shelves()
	shelf.set_broken(true)
	wh._restock_shelf(shelf, "usbkey", GlobalGame.STOCK_TOP, false)
	assert_eq(shelf.count_of("usbkey"), 0, "armoire en panne : pas de livraison")


func test_plan_empty_shelves_two_below_one_above() -> void:
	_clear_shelves()
	var plan: Dictionary = wh._plan_restock("camera")
	assert_eq(plan.size(), 2)
	for shelf in plan:
		var expected := GlobalGame.STOCK_BOTTOM if shelf.row == Shelf.Row.BOTTOM else GlobalGame.STOCK_TOP
		assert_eq(plan[shelf], expected)


func test_plan_skips_broken_shelves() -> void:
	_clear_shelves()
	for shelf in wh._shelves:
		if shelf != _shelf_with("camera", Shelf.Row.TOP):
			shelf.set_broken(true)
	var plan: Dictionary = wh._plan_restock("camera")
	assert_eq(plan.size(), 1)
	for shelf in plan:
		assert_false(shelf.broken)


func test_plan_headphones_fill_their_own_shelf_only() -> void:
	_clear_shelves()
	var plan: Dictionary = wh._plan_restock(GlobalGame.HEADPHONES)
	assert_eq(plan.size(), 1)
	for shelf in plan:
		assert_eq(shelf.reserved, GlobalGame.HEADPHONES)
		assert_eq(plan[shelf], shelf.capacity * shelf.slots.size())
		shelf.set_broken(true)
	assert_true(wh._plan_restock(GlobalGame.HEADPHONES).is_empty(), "armoire en panne : on attend")


func _fill_all_with_usbkey() -> void:
	_clear_shelves()
	var n := 1
	for shelf in wh._shelves:
		if shelf.reserved == "":
			shelf.set_slot(0, "usbkey", n)
			n += 1


func test_plan_replaces_the_least_stocked_shelf_nobody_asks_for() -> void:
	_fill_all_with_usbkey()
	var plan: Dictionary = wh._plan_restock("camera")
	assert_eq(plan.size(), 1)
	for shelf in plan:
		assert_eq(shelf.count_of("usbkey"), 1, "la moins garnie")


func test_plan_never_destroys_stock_that_a_box_still_wants() -> void:
	_fill_all_with_usbkey()
	_box(["usbkey"])
	assert_true(wh._plan_restock("camera").is_empty())


func test_plan_ignores_products_already_put_in_the_box() -> void:
	_fill_all_with_usbkey()
	var box := _box(["usbkey", "tablet"])
	box.add("usbkey")
	assert_false(wh._plan_restock("camera").is_empty(), "l'cle USB est deja dans le carton")


# --- CA, quai, coeurs ------------------------------------------------------------------

func _complete_camera_box() -> Box:
	var box := _box(["camera"])
	wh._fill_box(box, "camera")
	return box


func test_completing_a_box_earns_its_ca_and_docks_it() -> void:
	var box := _complete_camera_box()
	assert_eq(GlobalGame.ca_boxed, 30)
	assert_eq(box.ca, 30)
	assert_eq(GlobalGame.shipped, 1)
	assert_eq(box.state, Box.State.SHIPPED)
	assert_eq(wh._dock.size(), 1)
	assert_false(box in wh._boxes, "le colis a quitte le tapis")


func test_ca_grows_with_each_completed_box() -> void:
	_complete_camera_box()
	_complete_camera_box()
	assert_eq(GlobalGame.ca_boxed, 60)
	assert_eq(wh._dock.size(), 2)


func test_dock_hides_boxes_beyond_the_visible_cap() -> void:
	for i in wh.DOCK_VISIBLE_MAX + 2:
		_complete_camera_box()
	assert_eq(wh._dock.size(), wh.DOCK_VISIBLE_MAX + 2)
	var hidden: int = wh._dock.filter(func(b: Box): return !b.visible).size()
	assert_eq(hidden, 2, "les colis en trop sont comptes mais caches")


func test_missed_box_costs_a_life_and_the_streak() -> void:
	wh._streak = 5
	var box := _box(["camera"])
	wh._fail_order(box)
	assert_eq(GlobalGame.lives, GlobalGame.START_LIVES - 1)
	assert_eq(wh._streak, 0)
	assert_eq(box.state, Box.State.FAILED)


func test_heart_offered_after_a_streak_when_a_life_is_missing() -> void:
	GlobalGame.lives = 2
	wh._streak = GlobalGame.HEART_STREAK - 1
	_complete_camera_box()
	assert_eq(wh._powerups.size(), 1)
	assert_eq(wh._powerups[0].kind, "heart")


func test_no_heart_offered_at_full_life() -> void:
	wh._streak = GlobalGame.HEART_STREAK - 1
	_complete_camera_box()
	assert_eq(wh._powerups.size(), 0)


func test_heart_powerup_restores_a_life_up_to_the_max() -> void:
	GlobalGame.lives = 2
	wh._spawn_powerup("heart", gordon.position)
	wh._update_powerups(0.0)
	assert_eq(GlobalGame.lives, 3)
	wh._spawn_powerup("heart", gordon.position)
	wh._update_powerups(0.0)
	assert_eq(GlobalGame.lives, GlobalGame.START_LIVES)


# BUG-05 : un coeur ramasse a vies pleines ne doit pas etre perdu

func test_heart_at_full_lives_is_converted_to_ca() -> void:
	GlobalGame.ca_delivered = 0
	assert_eq(GlobalGame.lives, GlobalGame.START_LIVES)
	wh._spawn_powerup("heart", gordon.position)
	wh._update_powerups(0.0)
	assert_eq(GlobalGame.lives, GlobalGame.START_LIVES, "vies inchangees")
	assert_eq(GlobalGame.ca_delivered, GlobalGame.scale_points(GlobalGame.HEART_BONUS_POINTS), "coeur converti en CA")
	assert_eq(GlobalGame.score, GlobalGame.ca_delivered)
	assert_eq(wh._powerups.size(), 0)


func test_heart_with_a_missing_life_still_restores_it_without_ca() -> void:
	GlobalGame.lives = GlobalGame.START_LIVES - 1
	GlobalGame.ca_delivered = 0
	wh._spawn_powerup("heart", gordon.position)
	wh._update_powerups(0.0)
	assert_eq(GlobalGame.lives, GlobalGame.START_LIVES)
	assert_eq(GlobalGame.ca_delivered, 0, "cas normal : pas de CA")


# --- bonus -------------------------------------------------------------------------------

func test_backpack_powerup_is_collected_and_shown_in_the_hud() -> void:
	wh._spawn_powerup("backpack", gordon.position)
	wh._update_powerups(0.0)
	assert_true(gordon.backpack_time > 0.0)
	assert_eq(gordon.carry_capacity, GlobalGame.BACKPACK_CAPACITY)
	assert_eq(wh._powerups.size(), 0)
	wh._update_bonus_hud()
	assert_true(wh._bonus_label.text.contains(tr("POWERUP_BACKPACK")))


func test_clock_freezes_box_timers() -> void:
	var box := _box(["camera"], 440.0)
	wh._clock_time = 3.0
	wh._process(1.0)
	assert_almost(box.time_left, box.time_total)
	wh._clock_time = 0.0
	wh._process(1.0)
	assert_true(box.time_left < box.time_total)


func test_rush_does_not_wear_down_while_the_clock_is_active() -> void:
	wh._rush_time = 5.0
	wh._clock_time = 3.0
	wh._process(1.0)
	assert_almost(wh._rush_time, 5.0)
	assert_almost(wh._clock_time, 2.0)
	wh._clock_time = 0.0
	wh._process(1.0)
	assert_almost(wh._rush_time, 4.0)


# BUG-06 : pas de bonus hors de portee sous un mouton endormi ou dans une flaque

func test_random_floor_spot_avoids_sheep_and_puddles() -> void:
	# Armoires ecartees de la zone de tirage (leurs rectangles d'evitement
	# couvriraient plus de la moitie du sol) : le test isole l'evitement du
	# mouton et de la flaque, sinon le fallback des 30 tentatives rend le
	# tirage aleatoire
	for shelf: Shelf in wh._shelves:
		shelf.position.y = 30.0
	var sheep := Sheep.create()
	sheep.position = Vector2(240, 120)
	wh._world.add_child(sheep)
	# La flaque doit passer par _spawn_puddle pour etre dans wh._puddles
	wh._spawn_puddle(Vector2(100, 150))
	var puddle: Puddle = wh._puddles[0]
	gordon.position = Vector2(430, 150)
	for i in 40:
		var pos: Vector2 = wh._random_floor_spot()
		assert_true(pos.distance_to(sheep.position) >= 28.0, "bonus trop pres du mouton : %s" % pos)
		assert_false(puddle.contains(pos), "bonus dans la flaque : %s" % pos)
		assert_true(pos.distance_to(puddle.position) >= 20.0, "bonus trop pres de la flaque : %s" % pos)


# BUG-08 : l'aide des touches suit le dernier peripherique utilise

func test_hint_follows_the_last_device() -> void:
	var saved: int = GlobalInput.last_device
	GlobalInput.last_device = GlobalInput.Device.KEYBOARD
	wh._refresh_hint()
	var keyboard_hint: String = wh._hint.text
	assert_eq(keyboard_hint, GlobalInput.hint_text())
	# Une manette est utilisee : le signal de GlobalInput met l'aide a jour
	GlobalInput.last_device = GlobalInput.Device.GAMEPAD
	GlobalInput.device_changed.emit(GlobalInput.Device.GAMEPAD)
	assert_eq(wh._hint.text, GlobalInput.hint_text(), "aide synchronisee avec la manette")
	assert_ne(wh._hint.text, keyboard_hint, "le texte a change")
	GlobalInput.last_device = saved
	wh._refresh_hint()


# --- produits par terre -------------------------------------------------------------------

func test_floor_items_are_capped_and_the_oldest_disappears() -> void:
	for i in GlobalGame.FLOOR_ITEM_MAX + 1:
		wh._spawn_floor_item("camera", Vector2(60 + i * 20, 150))
	assert_eq(wh._floor_items.size(), GlobalGame.FLOOR_ITEM_MAX)


func test_floor_items_get_a_lifetime() -> void:
	wh._spawn_floor_item("camera", Vector2(100, 150))
	assert_almost(wh._floor_items[0].lifetime, GlobalGame.FLOOR_ITEM_LIFETIME, 0.5)


func test_drop_on_floor_when_nothing_is_around() -> void:
	gordon.position = Vector2(300, 140)
	gordon.take("camera")
	wh._interact()
	assert_false(gordon.is_carrying())
	assert_eq(wh._floor_items.size(), 1)


func test_no_drop_next_to_a_box_that_refuses() -> void:
	gordon.position = Vector2(300, 205)
	_box(["camera"], 300.0)
	gordon.take("tablet")
	wh._interact()
	assert_eq(gordon.carried, "tablet", "pas de depot accidentel au bord du tapis")
	assert_eq(wh._floor_items.size(), 0)


# --- evenements -----------------------------------------------------------------------------

func test_double_delivery_needs_two_free_slots() -> void:
	for i in GlobalGame.BELT_SLOTS - 1:
		_box(["camera"], 100.0 + i * 10)
	wh._start_event("double")
	assert_eq(wh._boxes.size(), GlobalGame.BELT_SLOTS - 1, "aucun carton ajoute")
	assert_almost(wh._event_timer, 5.0)


func test_double_delivery_adds_two_boxes() -> void:
	wh._start_event("double")
	assert_eq(wh._boxes.size(), 2)


func test_third_order_is_golden_at_level_one() -> void:
	wh._level = 1
	for i in 3:
		wh._spawn_order()
	assert_eq(wh._boxes[0].kind, GlobalGame.OrderKind.NORMAL)
	assert_eq(wh._boxes[1].kind, GlobalGame.OrderKind.NORMAL)
	assert_eq(wh._boxes[2].kind, GlobalGame.OrderKind.GOLD)


func test_a_single_sheep_at_level_one() -> void:
	wh._level = 1
	wh._event_timer = 1.0
	wh._update_events(2.0)
	assert_not_null(wh._sheep)
	wh._sheep.free()
	wh._sheep = null
	wh._event_timer = 1.0
	wh._update_events(1000.0)
	assert_null(wh._sheep, "un seul mouton")
	assert_eq(wh._puddles.size(), 0)
	assert_almost(wh._rush_time, 0.0)


func test_shelf_hints_only_on_easy() -> void:
	var box := _box(["camera"])
	box.started = true
	GlobalGame.difficulty = D.EASY
	wh._update_shelf_hints()
	assert_true(_shelf_with("camera", Shelf.Row.TOP)._hint)
	assert_true(_shelf_with("camera", Shelf.Row.BOTTOM)._hint)
	assert_false(_shelf_with("usbkey", Shelf.Row.TOP)._hint)
	GlobalGame.difficulty = D.NORMAL
	wh._update_shelf_hints()
	assert_false(_shelf_with("camera", Shelf.Row.TOP)._hint)


func test_shelf_hint_follows_the_most_urgent_box_and_skips_broken_shelves() -> void:
	GlobalGame.difficulty = D.EASY
	var slow := _box(["usbkey"])
	var urgent := _box(["tablet"])
	slow.started = true
	urgent.started = true
	urgent.time_left = 2.0
	_shelf_with("tablet", Shelf.Row.BOTTOM).set_broken(true)
	wh._update_shelf_hints()
	assert_true(_shelf_with("tablet", Shelf.Row.TOP)._hint)
	assert_false(_shelf_with("tablet", Shelf.Row.BOTTOM)._hint)
	assert_false(_shelf_with("usbkey", Shelf.Row.TOP)._hint)


func test_most_urgent_box_skips_boxes_not_started_or_finished() -> void:
	var late := _box(["camera"])
	late.started = true
	late.time_left = 8.0
	var urgent := _box(["tablet"])
	urgent.started = true
	urgent.time_left = 3.0
	var not_started := _box(["usbkey"])
	not_started.started = false
	not_started.time_left = 1.0
	var shipped := _box(["camera"])
	shipped.started = true
	shipped.time_left = 0.5
	shipped.ship()
	assert_eq(wh._most_urgent_box(), urgent)


func test_no_urgent_box_when_none_started() -> void:
	var box := _box(["camera"])
	box.started = false
	assert_null(wh._most_urgent_box())


func test_game_starts_with_reduced_stock() -> void:
	assert_eq(_shelf_with("camera", Shelf.Row.BOTTOM).count_of("camera"), GlobalGame.STOCK_BOTTOM)
	assert_eq(_shelf_with("camera", Shelf.Row.TOP).count_of("camera"), GlobalGame.STOCK_TOP)


func test_headphones_shelf_is_closed_at_start() -> void:
	for shelf in wh._shelves:
		if shelf.reserved == GlobalGame.HEADPHONES:
			assert_eq(shelf.count_of(GlobalGame.HEADPHONES), 0)


func _reload_at_level(level: int) -> Shelf:
	GlobalGame.level = level
	wh.queue_free()
	wh = load("res://src/Levels/Warehouse.tscn").instantiate()
	add_child(wh)
	await frames(2)
	wh.set_process(false)
	GlobalGame.level = 1
	for shelf in wh._shelves:
		if shelf.reserved == GlobalGame.HEADPHONES:
			return shelf
	return null


func test_headphones_shelf_is_open_and_full_when_loading_after_their_level() -> void:
	var shelf := await _reload_at_level(GlobalGame.HEADPHONES_LEVEL + 1)
	assert_true(shelf._open)
	assert_eq(shelf.count_of(GlobalGame.HEADPHONES), shelf.capacity * shelf.slots.size())


# --- stages du cycle ---------------------------------------------------------------------

func _last_summary() -> StageSummary:
	var summaries := wh.get_children().filter(func(n): return n is StageSummary and !n._closed)
	return null if summaries.is_empty() else summaries[-1]


func test_stage_starts_in_fill_with_the_configured_time() -> void:
	assert_eq(wh._stage, wh.Stage.FILL)
	assert_true(wh._stage_time <= GlobalGame.get_step_time())
	assert_true(wh._stage_time > GlobalGame.get_step_time() - 2.0)


func test_stage_timer_counts_down_during_fill() -> void:
	wh._stage_time = 10.0
	wh._process(1.0)
	assert_almost(wh._stage_time, 9.0)


func test_end_of_fill_fails_remaining_boxes_without_losing_hearts() -> void:
	var box := _box(["camera"])
	var lives := GlobalGame.lives
	wh._stage_time = 0.01
	wh._process(0.02)
	assert_eq(box.state, Box.State.FAILED)
	assert_eq(GlobalGame.lives, lives, "carton incomplet : CA perdu, pas de coeur")
	assert_eq(wh._stage, wh.Stage.SUMMARY)
	assert_false(wh._playing)
	assert_true(_last_summary() != null, "le bilan du step 1 est ouvert")


# Passation vers le step 2 : le FleetPicker confirme, les colis du quai sont
# transferes a GlobalGame.dock_boxes (detaches de la scene) et la main passe
# a LoadingDock — sans changement de scene en mode test
func test_summary_confirmed_opens_the_fleet_picker() -> void:
	GlobalGame.ca_orders = 100
	GlobalGame.ca_boxed = 60
	GlobalGame.test_mode = true
	var scene_before := get_tree().current_scene
	_complete_camera_box()
	wh._end_fill_stage()
	var summary := _last_summary()
	assert_true(summary != null)
	summary.confirm()
	await frames(2)
	var pickers := wh.get_children().filter(func(n): return n is FleetPicker and !n._closed)
	assert_eq(pickers.size(), 1, "le choix de flotte s'ouvre avant de charger")
	var picker: FleetPicker = pickers[0]
	picker._add("car")
	picker.confirm()
	assert_eq(GlobalGame.fleet, ["car"] as Array[String])
	assert_eq(GlobalGame.dock_boxes.size(), 1, "la passation a transfere le colis")
	assert_true(wh._dock.is_empty(), "le quai de l'entrepot est vide")
	assert_eq(get_tree().current_scene, scene_before, "test_mode : pas de changement de scene")
	assert_true(wh.is_inside_tree())


# Quai vide : pas de choix de flotte, le bilan du step 2 s'ouvre directement
# et sa validation relance le stage au meme niveau
func test_empty_dock_confirms_the_cycle_without_the_fleet_picker() -> void:
	GlobalGame.ca_delivered = 100
	GlobalGame.score = 100
	GlobalGame.ca_trucked = 30
	GlobalGame.test_mode = true
	wh._end_fill_stage()
	_last_summary().confirm()
	assert_eq(wh.get_children().filter(func(n): return n is FleetPicker).size(), 0, "quai vide : rien a charger")
	var second := _last_summary()
	assert_true(second != null, "le bilan du step 2 est ouvert")
	second.confirm()
	assert_eq(GlobalGame.level, 1)
	assert_eq(GlobalGame.ca_delivered, 100, "quai vide : ca_trucked remis a zero, rien de livre en plus")
	assert_eq(GlobalGame.score, 100, "score inchange")


# Aucun colis emballe : meme regle qu'au quai, le niveau ne monte pas
func test_empty_dock_keeps_the_same_level() -> void:
	GlobalGame.test_mode = true
	GlobalGame.level = 2
	wh._dock.clear()
	wh._after_fill_summary()
	var summary := _last_summary()
	assert_true(summary.notes.has(tr("DOCK_SAME_LEVEL")), "le bilan l'annonce")
	summary.confirm()
	assert_eq(GlobalGame.level, 2)
	GlobalGame.level = 1


# Fin du stage : plus aucun compteur de bonus a l'ecran
func test_end_of_fill_clears_the_bonus_counters() -> void:
	wh._gordon.boost_time = 5.0
	wh._rush_time = 6.0
	wh._clock_time = 4.0
	wh._update_bonus_hud()
	wh._end_fill_stage()
	assert_eq(wh._bonus_label.text, "")


# Un appui martele ne ferme pas le bilan
func test_summary_ignores_the_button_right_after_opening() -> void:
	var summary := StageSummary.new("SUMMARY_TITLE_1", [])
	add_child(summary)
	summary.open()
	summary._on_button(summary.confirm)
	assert_false(summary._closed, "validation ignoree a l'ouverture")
	await get_tree().create_timer(1.0).timeout
	summary._on_button(summary.confirm)
	assert_true(summary._closed, "validation acceptee apres le delai")
	await get_tree().create_timer(0.6).timeout


# Dernier coeur : la musique est acceleree des l'arrivee dans l'entrepot
func test_danger_tempo_when_entering_with_one_heart() -> void:
	GlobalGame.lives = 1
	var other: Node2D = load("res://src/Levels/Warehouse.tscn").instantiate()
	add_child(other)
	await get_tree().create_timer(0.8).timeout
	assert_almost(GlobalAudio._music.pitch_scale, other.DANGER_TEMPO, 0.01)
	other.queue_free()
	await frames(2)
	GlobalGame.lives = GlobalGame.START_LIVES
	GlobalAudio.set_music_tempo(1.0, 0.0)


# --- ordre des commandes -------------------------------------------------------

func test_commandes_melangees_sans_repetition() -> void:
	wh._level = 3
	wh._template_bag.clear()
	wh._last_template = -1
	var size: int = GlobalGame.ORDER_TEMPLATES[3].size()
	var drawn: Array[int] = []
	for i in 60:
		drawn.append(wh._next_template())
	for i in range(1, drawn.size()):
		assert_ne(drawn[i], drawn[i - 1])
	for start in range(0, drawn.size(), size):
		var group := drawn.slice(start, start + size)
		for index in size:
			assert_true(group.has(index))


func test_commandes_de_meme_contenu_jamais_a_la_suite() -> void:
	wh._level = 2
	wh._template_bag.clear()
	wh._last_template = -1
	var size: int = GlobalGame.ORDER_TEMPLATES[2].size()
	var drawn: Array[int] = []
	for i in 120:
		drawn.append(wh._next_template())
	for i in range(1, drawn.size()):
		assert_ne(GlobalGame.get_order_template(2, drawn[i]), GlobalGame.get_order_template(2, drawn[i - 1]))
	for start in range(0, drawn.size(), size):
		var group := drawn.slice(start, start + size)
		for index in size:
			assert_true(group.has(index))


func test_pause_has_sound_and_touch_toggles() -> void:
	var column: VBoxContainer = wh._pause_panel
	var sound := column.get_node("SoundToggle") as Button
	var touch := column.get_node("TouchToggle") as Button
	var resume: Button = wh._resume_button
	var menu: Button = wh.get_node("%MenuButton")
	assert_true(resume.get_index() < sound.get_index())
	assert_true(sound.get_index() < touch.get_index())
	assert_true(touch.get_index() < menu.get_index())


# --- combo, express, bonus du stage ----------------------------------------------------

func _complete_late_box() -> Box:
	var box := _box(["camera"])
	box.time_left = box.time_total * 0.4
	box.add("camera")
	wh._complete_box(box)
	return box


func test_third_box_in_a_row_adds_the_exact_combo_supplement() -> void:
	_complete_late_box()
	_complete_late_box()
	assert_eq(GlobalGame.stage_bonus, 0)
	var box := _complete_late_box()
	assert_eq(GlobalGame.stage_bonus, int(round(box.ca * 0.5)))
	assert_eq(GlobalGame.ca_boxed, box.ca * 3, "bonus hors de l'entonnoir")
	assert_eq(box.ca, 30)
	assert_eq(GlobalGame.best_combo, 3)
	assert_true(wh._combo_label.visible)
	assert_eq(wh._combo_label.text, "X1.5")


func test_missed_box_resets_the_combo() -> void:
	for i in 3:
		_complete_late_box()
	wh._fail_order(_box(["camera"]))
	assert_false(wh._combo_label.visible)
	var before := GlobalGame.stage_bonus
	_complete_late_box()
	assert_eq(GlobalGame.stage_bonus, before)
	assert_eq(GlobalGame.best_combo, 3)


func test_express_only_with_more_than_half_the_time_left() -> void:
	var box := _complete_camera_box()
	assert_eq(GlobalGame.stage_bonus, int(round(box.ca * 0.25)))
	assert_eq(GlobalGame.ca_boxed, box.ca)
	GlobalGame.stage_bonus = 0
	_complete_late_box()
	assert_eq(GlobalGame.stage_bonus, 0)


func test_successful_throw_earns_points_and_records_the_distance() -> void:
	var box := _box(["camera", "tablet", "usbkey"])
	wh._land_thrown("camera", box, box.position, box.position, 80.0)
	assert_eq(GlobalGame.stage_bonus, GlobalGame.scale_points(2))
	GlobalGame.stage_bonus = 0
	wh._land_thrown("tablet", box, box.position, box.position, 150.0)
	assert_eq(GlobalGame.stage_bonus, GlobalGame.scale_points(5))
	assert_eq(GlobalGame.best_throw, 150.0)


func test_stage_bonus_is_paid_once_at_the_end_of_the_fill() -> void:
	GlobalGame.ca_delivered = 100
	GlobalGame.stage_bonus = 12
	wh._end_fill_stage()
	wh._pay_stage_bonus()
	assert_eq(GlobalGame.ca_delivered, 112)
	assert_eq(GlobalGame.score, 112)
	assert_true(["SUMMARY_BONUS", 12] in wh._summary_rows(1))


func test_no_bonus_row_without_bonus() -> void:
	assert_eq(wh._summary_rows(1).size(), 2)


# --- cartes d'amelioration ----------------------------------------------------

func test_golden_arm_triples_long_throws_and_breaks_misses() -> void:
	var long := Gordon.THROW_MAX
	wh._reward_throw(long, Vector2.ZERO)
	var plain := GlobalGame.stage_bonus
	wh._land_thrown("camera", null, Vector2(200, 120), Vector2(200, 120))
	assert_eq(wh._floor_items.size(), 1, "sans la carte : au sol")
	GlobalGame.upgrades.append("golden_arm")
	GlobalGame.stage_bonus = 0
	wh._reward_throw(long, Vector2.ZERO)
	assert_eq(GlobalGame.stage_bonus, plain * Upgrades.GOLDEN_ARM_BONUS)
	wh._land_thrown("camera", null, Vector2(200, 120), Vector2(200, 120))
	assert_eq(wh._floor_items.size(), 1, "avec la carte : brise")
	GlobalGame.upgrades.clear()


func test_strong_coffee_doubles_the_boost() -> void:
	for factor in [1.0, Upgrades.STRONG_COFFEE_TIME]:
		if factor > 1.0:
			GlobalGame.upgrades.append("strong_coffee")
		gordon.boost_time = 0.0
		wh._spawn_powerup("coffee", Vector2(200, 120))
		wh._collect_powerup(wh._powerups[-1])
		assert_almost(gordon.boost_time, GlobalGame.COFFEE_TIME * factor)
	GlobalGame.upgrades.clear()


func test_eager_trex_restocks_at_once_and_bumps() -> void:
	_clear_shelves()
	wh._check_restock("camera")
	assert_eq(_trexes().size(), 0, "sans la carte : il attend")
	wh._restocking = {}
	GlobalGame.upgrades.append("eager_trex")
	wh._check_restock("camera")
	assert_eq(_trexes().size(), 1)
	var trex: TRex = _trexes()[0]
	assert_eq(trex.bump_target, gordon)
	gordon.frozen = false
	gordon.position = trex.position + Vector2(trex.direction * 20.0, 0)
	trex._check_bump()
	assert_true(gordon.velocity.x * trex.direction > 0.0, "bouscule")
	assert_null(trex.bump_target, "une seule fois")
	GlobalGame.upgrades.clear()


func test_shepherd_doubles_sheep_and_pays_once() -> void:
	wh._spawn_sheep()
	assert_eq(wh._flock.size(), 1)
	for sheep in wh._flock:
		sheep.free()
	wh._flock.clear()
	wh._sheep = null
	GlobalGame.upgrades.append("shepherd")
	wh._spawn_sheep()
	assert_eq(wh._flock.size(), 2)
	var sheep: Sheep = wh._flock[0]
	wh._flock[1].position = Vector2(-500, -500)
	sheep.set_physics_process(false)
	sheep.state = Sheep.State.SLEEP
	sheep.position = Vector2(200, 120)
	for i in 2:
		gordon.position = sheep.position + Vector2(20, 0)
		wh._update_shepherd()
		gordon.position = sheep.position + Vector2(80, 0)
		wh._update_shepherd()
	assert_eq(GlobalGame.stage_bonus, GlobalGame.scale_points(Upgrades.SHEPHERD_POINTS))
	GlobalGame.upgrades.clear()


func test_order_announcements_show_one_at_a_time() -> void:
	var texts := ["GAME_ORDER_GOLD", "GAME_ORDER_FRAGILE"]
	wh._announce_later(texts[0], true)
	wh._announce_later(texts[1], false)
	var seen := {}
	var most := 0
	var limit := Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < limit and (seen.size() < 2 or wh._announce_showing):
		var visible_now := 0
		for child in wh.get_children():
			if child is Label and child.text in texts and child.modulate.a > 0.0 and !child.is_queued_for_deletion():
				seen[child.text] = true
				visible_now += 1
		most = maxi(most, visible_now)
		await frames(1)
	assert_eq(most, 1, "jamais deux annonces ensemble")
	assert_eq(seen.size(), 2, "les deux passent")


func test_order_announcements_are_dropped_at_stage_end() -> void:
	wh._announce_queue.append(["GAME_ORDER_GOLD", true])
	wh._end_fill_stage()
	assert_eq(wh._announce_queue.size(), 0)


# --- journees speciales --------------------------------------------------------

func _reload_with_day(mode: String) -> void:
	await after_each()
	GlobalGame.day_mode = mode
	await before_each()


func test_blackout_lamp_follows_gordon() -> void:
	assert_null(wh.get_node_or_null("Blackout"))
	await _reload_with_day("blackout")
	var dark: Node2D = wh.get_node("Blackout")
	gordon.position = Vector2(100, 120)
	dark._process(0.1)
	assert_eq(dark.material.get_shader_parameter("lamp"), Vector2(100, 108))
	assert_true(dark.BELT_TOP < BOX_Y - 30, "les bulles restent eclairees")


func test_ice_day_slides_and_throws_further() -> void:
	var normal := gordon.get_throw_distance()
	await _reload_with_day("ice")
	assert_true(gordon.icy)
	assert_almost(gordon.get_throw_distance(), normal * 1.1)
	wh._clear_stage_entities()
	assert_false(gordon.icy)


func test_inspection_fines_once_and_never_below_zero() -> void:
	await _reload_with_day("inspection")
	GlobalGame.ca_delivered = 8
	wh._spawn_floor_item("camera", Vector2(100, 120))
	wh._update_inspection(7.0)
	assert_eq(GlobalGame.ca_delivered, 8)
	wh._update_inspection(2.0)
	assert_eq(GlobalGame.ca_delivered, 3)
	wh._update_inspection(5.0)
	assert_eq(GlobalGame.ca_delivered, 3, "une seule amende par produit")
	wh._spawn_floor_item("tablet", Vector2(200, 120))
	wh._update_inspection(9.0)
	assert_eq(GlobalGame.ca_delivered, 0)
	assert_eq(GlobalGame.score, 0)
	wh._end_fill_stage()
	assert_eq(GlobalGame.stage_bonus, 0, "amende recue : pas de prime")


func test_clean_inspection_pays_a_bonus_once() -> void:
	await _reload_with_day("inspection")
	wh._end_fill_stage()
	assert_eq(GlobalGame.stage_bonus, GlobalGame.INSPECTION_BONUS)
	assert_eq(GlobalGame.ca_delivered, GlobalGame.INSPECTION_BONUS)


# --- premier cycle guide ------------------------------------------------------

## Recharge l'entrepot hors tutoriel termine
func _restart_as_first_cycle() -> void:
	wh.queue_free()
	await frames(2)
	GlobalProgress.tutorial_done = false
	await before_each()


func test_the_first_cycle_stops_at_six_parcels() -> void:
	await _restart_as_first_cycle()
	for i in wh.TUTORIAL_BOXES:
		assert_eq(wh._stage, wh.Stage.FILL)
		wh._process(0.01)
		var box := Box.create()
		box.setup(["camera"], i + 1)
		wh._boxes_layer.add_child(box)
		wh._boxes.append(box)
		box.add("camera")
		wh._complete_box(box)
	wh._process(0.01)
	assert_eq(wh._stage, wh.Stage.SUMMARY)


func test_tips_follow_the_gestures_of_the_first_cycle_only() -> void:
	assert_eq(wh._tip, null)
	await _restart_as_first_cycle()
	assert_eq(wh._tip.text, "WH_TIP_TAKE")
	wh._use_shelf(wh._shelves[0])
	assert_eq(wh._tip.text, "WH_TIP_FILL")
	wh._tip_done("fill")
	wh._throw(Gordon.THROW_MIN)
	assert_false(wh._tip.visible)
	await get_tree().create_timer(1.0).timeout


func test_hud_panels_never_overlap() -> void:
	var locale := TranslationServer.get_locale()
	var root: Control = wh.get_node("Hud/Root")
	var lives: Control = root.get_node("LivesPanel")
	var score: Control = root.get_node("ScorePanel")
	var info: Control = root.get_node("InfoPanel")
	for lang in ["en", "fr"]:
		TranslationServer.set_locale(lang)
		wh._level = 12
		GlobalGame.score = 99999
		GlobalGame.shipped = 999
		GlobalGame.ca_boxed = 99999
		wh._refresh_hud()
		await frames(3)
		var rects: Array[Rect2] = [lives.get_global_rect(), score.get_global_rect(), info.get_global_rect()]
		for rect in rects:
			assert_true(rect.position.x >= 0.0 and rect.end.x <= 480.0, "%s hors ecran %s" % [lang, rect])
			assert_eq(rect.size.y, rects[0].size.y, "meme hauteur " + lang)
		assert_true(rects[1].position.x - rects[0].end.x >= 4.0, "%s vies %s" % [lang, rects])
		assert_true(rects[2].position.x - rects[1].end.x >= 4.0, "%s niveau %s" % [lang, rects])
		assert_true(score.is_ancestor_of(wh._boxed_label))
		assert_false(wh._boxed_label.get_global_rect().intersects(wh._timer_label.get_global_rect()), "chrono " + lang)
		assert_false(wh._combo_label.get_global_rect().intersects(rects[2]), "combo " + lang)
	TranslationServer.set_locale(locale)
