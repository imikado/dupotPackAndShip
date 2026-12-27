extends TestCase

## Gordon : produit(s) porte(s), sac a dos, lancer.

var gordon: Gordon


func before_each() -> void:
	gordon = Gordon.create()
	add_child(gordon)
	await frames(1)


func after_each() -> void:
	gordon.queue_free()


func test_carries_one_product_by_default() -> void:
	assert_false(gordon.is_carrying())
	assert_true(gordon.can_take())
	gordon.take("camera")
	assert_true(gordon.is_carrying())
	assert_eq(gordon.carried, "camera")
	assert_false(gordon.can_take())
	gordon.drop()
	assert_false(gordon.is_carrying())
	assert_eq(gordon.carried, "")


func test_backpack_allows_two_products() -> void:
	gordon.equip_backpack(GlobalGame.BACKPACK_TIME)
	assert_eq(gordon.carry_capacity, GlobalGame.BACKPACK_CAPACITY)
	gordon.take("camera")
	assert_true(gordon.can_take())
	gordon.take("usbkey")
	assert_false(gordon.can_take())
	assert_eq(gordon.carried, "usbkey", "le dernier pris est dessus")
	assert_eq(gordon.carry_count(), 2)


func test_drop_product_removes_the_right_one() -> void:
	gordon.equip_backpack(10.0)
	gordon.take("camera")
	gordon.take("usbkey")
	assert_true(gordon.drop_product("camera"))
	assert_eq(gordon.carried_list, ["usbkey"] as Array[String])
	assert_eq(gordon.carried, "usbkey")
	assert_false(gordon.drop_product("tablet"))
	assert_true(gordon.drop_product("usbkey"))
	assert_false(gordon.is_carrying())


func test_backpack_runs_out_and_keeps_what_is_held() -> void:
	gordon.equip_backpack(1.0)
	gordon.take("camera")
	gordon.take("usbkey")
	gordon._update_bonuses(2.0)
	assert_almost(gordon.backpack_time, 0.0)
	assert_eq(gordon.carry_capacity, 1)
	assert_eq(gordon.carry_count(), 2, "ce qui est porte reste porte")
	assert_false(gordon.can_take())


func test_backpack_time_does_not_shrink_when_picked_again() -> void:
	gordon.equip_backpack(10.0)
	gordon.equip_backpack(3.0)
	assert_almost(gordon.backpack_time, 10.0)


func test_throw_distance_grows_with_charge() -> void:
	gordon.throw_charge = 0.0
	assert_almost(gordon.get_throw_distance(), Gordon.THROW_MIN)
	gordon.throw_charge = 1.0
	assert_almost(gordon.get_throw_distance(), Gordon.THROW_MAX)
	gordon.throw_charge = 0.5
	assert_almost(gordon.get_throw_distance(), (Gordon.THROW_MIN + Gordon.THROW_MAX) / 2.0)


func test_boost_extends_but_does_not_shorten() -> void:
	gordon.boost(10.0)
	gordon.boost(2.0)
	assert_almost(gordon.boost_time, 10.0)


func test_sleeping_sheep_layer_is_in_gordons_mask() -> void:
	assert_true(gordon.get_collision_mask_value(1), "murs et etageres")
	assert_true(gordon.get_collision_mask_value(2), "mouton endormi")


func test_dash_passes_through_sleeping_sheep() -> void:
	gordon._start_dash(Vector2.RIGHT)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_true(gordon.is_dashing())
	assert_false(gordon.get_collision_mask_value(2))
	await get_tree().create_timer(Gordon.DASH_TIME + 0.2).timeout
	assert_true(gordon.get_collision_mask_value(2), "solide a nouveau apres le dash")


# Gordon fige, pour choisir l'animation a la main
func _pose(direction: Vector2) -> void:
	gordon.set_physics_process(false)
	gordon._animate(direction)


func test_product_is_held_in_front() -> void:
	_pose(Vector2.DOWN)
	gordon.take("camera")
	var hands: Node2D = gordon.get_node("Hands")
	var carry: Node2D = gordon.get_node("Hands/Carry")
	assert_true(hands.visible)
	assert_true(carry.position.y > -16.0, "plus bas que la tete")
	gordon.drop()
	assert_false(hands.visible)


func test_held_product_follows_the_side() -> void:
	gordon.take("camera")
	var carry: Node2D = gordon.get_node("Hands/Carry")
	_pose(Vector2.RIGHT)
	assert_true(carry.position.x > 0.0)
	_pose(Vector2.LEFT)
	assert_true(carry.position.x < 0.0)
	_pose(Vector2.ZERO)
	assert_true(absf(carry.position.x) <= 1.0, "a l'arret : pose de face")


func test_hands_go_behind_the_body_from_the_back() -> void:
	gordon.take("camera")
	var hands: Node = gordon.get_node("Hands")
	var sprite: Node = gordon.get_node("Sprite")
	var shadow: Node = gordon.get_node("Shadow")
	for i in 2:
		_pose(Vector2.UP)
		assert_true(hands.get_index() < sprite.get_index())
		assert_true(hands.get_index() > shadow.get_index())
		_pose(Vector2.DOWN)
		assert_true(hands.get_index() > sprite.get_index())


func test_backpack_holds_one_product_in_each_hand() -> void:
	_pose(Vector2.DOWN)
	gordon.equip_backpack(10.0)
	gordon.take("camera")
	gordon.take("usbkey")
	var carry: Sprite2D = gordon.get_node("Hands/Carry")
	var second: Sprite2D = gordon.get_node("Hands/CarrySecond")
	assert_true(carry.is_visible_in_tree() and second.is_visible_in_tree())
	assert_true(carry.position.x * second.position.x < 0.0, "de part et d'autre")
	assert_eq(carry.texture, Ui.product_texture(gordon.carried))
	gordon.drop_product("camera")
	assert_false(second.visible)
	assert_true(carry.visible)
	assert_true(absf(carry.position.x) <= 1.0, "seul et centre")


func test_upgrades_change_speed_and_capacity() -> void:
	gordon.apply_upgrades()
	assert_almost(gordon.speed_factor, 1.0)
	assert_eq(gordon.carry_capacity, 1)
	GlobalGame.upgrades.append("sneakers")
	gordon.apply_upgrades()
	assert_almost(gordon.speed_factor, Upgrades.SNEAKERS_SPEED)
	GlobalGame.upgrades.assign(["big_bag"])
	gordon.apply_upgrades()
	assert_almost(gordon.speed_factor, Upgrades.BIG_BAG_SPEED)
	assert_eq(gordon.carry_capacity, GlobalGame.BACKPACK_CAPACITY)
	gordon.equip_backpack(0.01)
	gordon._update_bonuses(1.0)
	assert_eq(gordon.carry_capacity, GlobalGame.BACKPACK_CAPACITY, "le sac fini, la carte reste")
	GlobalGame.upgrades.clear()
