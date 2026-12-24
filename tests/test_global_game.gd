extends TestCase

## Regles de GlobalGame : cycles (niveaux), commandes, temps, CA, rythme infini.

const D := GlobalGame.Difficulty


func test_level_follows_the_cycle_number() -> void:
	GlobalGame.level = 1
	assert_eq(GlobalGame.get_level(), 1)
	GlobalGame.level = 4
	assert_eq(GlobalGame.get_level(), 4)
	GlobalGame.level = 1


func test_products_for_level() -> void:
	assert_eq(GlobalGame.products_for_level(1).size(), 3)
	assert_false(GlobalGame.HEADPHONES in GlobalGame.products_for_level(3))
	assert_true(GlobalGame.HEADPHONES in GlobalGame.products_for_level(GlobalGame.HEADPHONES_LEVEL))


func test_templates_only_use_available_products() -> void:
	for level in range(1, GlobalGame.MAX_LEVEL + 1):
		var allowed := GlobalGame.products_for_level(level)
		for template in GlobalGame.ORDER_TEMPLATES[level]:
			var seen := []
			for product in template:
				assert_true(product in allowed, "niveau %d : %s" % [level, product])
				assert_false(product in seen, "doublon dans une commande du niveau %d" % level)
				seen.append(product)


func test_template_loops() -> void:
	var size: int = GlobalGame.ORDER_TEMPLATES[2].size()
	assert_eq(GlobalGame.get_order_template(2, 0), GlobalGame.get_order_template(2, size))
	assert_eq(GlobalGame.get_order_template(2, 1), GlobalGame.get_order_template(2, size + 1))


func test_level_one_orders_have_one_product() -> void:
	for template in GlobalGame.ORDER_TEMPLATES[1]:
		assert_eq(template.size(), 1)


func test_giant_items_are_the_four_products() -> void:
	var items := GlobalGame.giant_items()
	assert_eq(items.size(), 4)
	for p in GlobalGame.PRODUCTS:
		assert_true(p in items)


func test_order_kind_by_level() -> void:
	for i in 300:
		assert_eq(GlobalGame.roll_order_kind(1), GlobalGame.OrderKind.NORMAL)
		assert_true(GlobalGame.roll_order_kind(2) in [GlobalGame.OrderKind.NORMAL, GlobalGame.OrderKind.GOLD])
		assert_ne(GlobalGame.roll_order_kind(3), GlobalGame.OrderKind.GIANT)


func test_order_time_normal() -> void:
	assert_almost(GlobalGame.get_order_time(1), 18.0)
	assert_almost(GlobalGame.get_order_time(3), 30.0)


func test_order_time_gold_is_shorter() -> void:
	assert_almost(GlobalGame.get_order_time(2, GlobalGame.OrderKind.GOLD), 24.0 * GlobalGame.GOLD_TIME_FACTOR)


func test_order_time_follows_difficulty() -> void:
	GlobalGame.difficulty = D.EASY
	var easy := GlobalGame.get_order_time(2)
	GlobalGame.difficulty = D.NORMAL
	var normal := GlobalGame.get_order_time(2)
	GlobalGame.difficulty = D.HARD
	var hard := GlobalGame.get_order_time(2)
	assert_true(easy > normal and normal > hard, "facile > normal > difficile")
	assert_almost(normal, 24.0)


func test_ca_order_is_the_sum_of_product_prices() -> void:
	assert_eq(GlobalGame.ca_order(["camera"]), GlobalGame.PRODUCT_PRICES[GlobalGame.CAMERA])
	assert_eq(GlobalGame.ca_order(["camera", "usbkey", "tablet"]), 30 + 10 + 50)
	assert_eq(GlobalGame.ca_order([]), 0)


func test_ca_order_covers_every_product() -> void:
	for product in GlobalGame.PRODUCTS:
		assert_true(GlobalGame.PRODUCT_PRICES.has(product), product)
		assert_true(GlobalGame.ca_order([product]) > 0, product)


func test_gold_order_pays_triple_ca() -> void:
	assert_eq(GlobalGame.ca_order(["camera"], GlobalGame.OrderKind.GOLD), 30 * GlobalGame.GOLD_CA_FACTOR)


func test_scale_points_by_difficulty() -> void:
	GlobalGame.difficulty = D.EASY
	assert_eq(GlobalGame.scale_points(20), 15)
	GlobalGame.difficulty = D.NORMAL
	assert_eq(GlobalGame.scale_points(20), 20)
	GlobalGame.difficulty = D.HARD
	assert_eq(GlobalGame.scale_points(20), 30)


func test_step_time_follows_the_setting() -> void:
	var saved: int = GlobalGame.step_minutes
	GlobalGame.step_minutes = 3
	assert_almost(GlobalGame.get_step_time(), 180.0)
	GlobalGame.step_minutes = 1
	assert_almost(GlobalGame.get_step_time(), 60.0)
	GlobalGame.step_minutes = saved


func test_step_minutes_choices_include_the_default() -> void:
	assert_true(GlobalGame.DEFAULT_STEP_MINUTES in GlobalGame.STEP_MINUTES_CHOICES)


func test_fleet_quarters_capacity_and_fit() -> void:
	assert_eq(GlobalGame.fleet_quarters(["truck_big", "car", "scooter"]), 7)
	assert_eq(GlobalGame.fleet_capacity(["truck_med", "scooter"]), 5)
	assert_eq(GlobalGame.fleet_capacity([]), 0)
	# 6 emplacements = 24 quarts : 6 gros camions pile, pas un de plus
	assert_true(GlobalGame.fleet_fits(["truck_big", "truck_big", "truck_big", "truck_big", "truck_big", "truck_big"]))
	var too_many := ["truck_big", "truck_big", "truck_big", "truck_big", "truck_big", "truck_big", "scooter"]
	assert_false(GlobalGame.fleet_fits(too_many))
	assert_true(GlobalGame.fleet_fits(["truck_med", "car", "car", "scooter", "scooter", "scooter"]))


func test_order_delay_bounds() -> void:
	for i in 100:
		var delay := GlobalGame.get_order_delay(1)
		assert_between(delay, 9.0 * 0.85, 9.0 * 1.15)


func test_order_delay_grows_with_previous_order_and_queue() -> void:
	var base := 0.0
	var big := 0.0
	var queued := 0.0
	for i in 200:
		base += GlobalGame.get_order_delay(3, 0, 1)
		big += GlobalGame.get_order_delay(3, 0, 3)
		queued += GlobalGame.get_order_delay(3, 2, 1)
	assert_true(big > base)
	assert_true(queued > base)


func test_order_delays_never_ease_after_level_two() -> void:
	# le rythme ne doit pas se relacher quand on monte de niveau
	for level in range(3, GlobalGame.MAX_LEVEL + 1):
		assert_true(GlobalGame.ORDER_DELAYS[level] <= GlobalGame.ORDER_DELAYS[level - 1], "niveau %d" % level)


func test_order_delay_follows_difficulty() -> void:
	var easy := 0.0
	var hard := 0.0
	for i in 200:
		GlobalGame.difficulty = D.EASY
		easy += GlobalGame.get_order_delay(2)
		GlobalGame.difficulty = D.HARD
		hard += GlobalGame.get_order_delay(2)
	assert_true(easy > hard)


func test_endless_steps_start_after_max_level() -> void:
	GlobalGame.level = GlobalGame.MAX_LEVEL
	assert_eq(GlobalGame.get_endless_steps(), 0)
	GlobalGame.level = GlobalGame.MAX_LEVEL + 10
	assert_eq(GlobalGame.get_endless_steps(), 10)
	GlobalGame.level = 1
	assert_eq(GlobalGame.get_endless_steps(), 0)


func test_endless_factors_decrease_then_floor() -> void:
	GlobalGame.level = GlobalGame.MAX_LEVEL
	assert_almost(GlobalGame.get_endless_delay_factor(), 1.0)
	assert_almost(GlobalGame.get_endless_time_factor(), 1.0)
	GlobalGame.level = GlobalGame.MAX_LEVEL + 10
	assert_almost(GlobalGame.get_endless_delay_factor(), 0.8)
	assert_almost(GlobalGame.get_endless_time_factor(), 0.9)
	GlobalGame.level = 10000
	assert_almost(GlobalGame.get_endless_delay_factor(), GlobalGame.ENDLESS_MIN_DELAY)
	assert_almost(GlobalGame.get_endless_time_factor(), GlobalGame.ENDLESS_MIN_TIME)
	GlobalGame.level = 1


func test_endless_makes_orders_tighter() -> void:
	GlobalGame.level = GlobalGame.MAX_LEVEL
	var before := GlobalGame.get_order_time(2)
	GlobalGame.level = GlobalGame.MAX_LEVEL + 44
	assert_true(GlobalGame.get_order_time(2) < before)
	GlobalGame.level = 1


func test_orders_keep_coming_after_max_level() -> void:
	var last := GlobalGame.MAX_LEVEL
	for level in [last + 1, 50]:
		GlobalGame.level = level
		for index in GlobalGame.ORDER_TEMPLATES[last].size():
			assert_eq(GlobalGame.get_order_template(level, index), GlobalGame.get_order_template(last, index))
		assert_true(GlobalGame.get_order_delay(level) > 0.0)
	GlobalGame.level = 1


func test_restock_delay_grows_with_level() -> void:
	assert_almost(GlobalGame.get_restock_delay(1), GlobalGame.RESTOCK_DELAY)
	assert_true(GlobalGame.get_restock_delay(6) > GlobalGame.get_restock_delay(2))


func test_heart_reward_every_streak_only_if_a_life_is_missing() -> void:
	assert_true(GlobalGame.is_heart_reward(GlobalGame.HEART_STREAK, 2))
	assert_true(GlobalGame.is_heart_reward(GlobalGame.HEART_STREAK * 2, 1))
	assert_false(GlobalGame.is_heart_reward(GlobalGame.HEART_STREAK, GlobalGame.START_LIVES))
	assert_false(GlobalGame.is_heart_reward(GlobalGame.HEART_STREAK + 1, 1))
	assert_false(GlobalGame.is_heart_reward(0, 1))


func test_powerup_roll() -> void:
	for i in 300:
		assert_ne(GlobalGame.roll_powerup(GlobalGame.START_LIVES), "heart", "pas de coeur a vie pleine")
		assert_true(GlobalGame.roll_powerup(1) in GlobalGame.POWERUPS)
	var hearts := 0
	for i in 500:
		if GlobalGame.roll_powerup(1) == "heart":
			hearts += 1
	assert_true(hearts > 0, "un coeur finit par sortir quand il manque une vie")


func test_trex_powerups_have_a_sprite() -> void:
	for kind in GlobalGame.POWERUPS:
		assert_true(ResourceLoader.exists("res://src/Actors/Props/PowerUp/powerup-%s.png" % kind), kind)


func test_every_translation_key_exists_for_powerups() -> void:
	for kind in GlobalGame.POWERUPS:
		assert_ne(tr("POWERUP_" + kind.to_upper()), "POWERUP_" + kind.to_upper(), kind)


func test_reset_game() -> void:
	GlobalGame.score = 99
	GlobalGame.shipped = 4
	GlobalGame.lives = 1
	GlobalGame.level = 5
	GlobalGame.ca_orders = 300
	GlobalGame.ca_boxed = 200
	GlobalGame.ca_trucked = 150
	GlobalGame.ca_delivered = 100
	GlobalGame.reset_game()
	assert_eq(GlobalGame.score, 0)
	assert_eq(GlobalGame.shipped, 0)
	assert_eq(GlobalGame.lives, GlobalGame.START_LIVES)
	assert_eq(GlobalGame.level, 1)
	assert_eq(GlobalGame.ca_orders, 0)
	assert_eq(GlobalGame.ca_boxed, 0)
	assert_eq(GlobalGame.ca_trucked, 0)
	assert_eq(GlobalGame.ca_delivered, 0)


func test_reset_cycle_keeps_delivered_ca() -> void:
	GlobalGame.ca_delivered = 500
	GlobalGame.ca_orders = 300
	GlobalGame.ca_boxed = 200
	GlobalGame.ca_trucked = 150
	GlobalGame.reset_cycle()
	assert_eq(GlobalGame.ca_orders, 0)
	assert_eq(GlobalGame.ca_boxed, 0)
	assert_eq(GlobalGame.ca_trucked, 0)
	assert_eq(GlobalGame.ca_delivered, 500, "le CA livre est cumule sur la partie")
	GlobalGame.ca_delivered = 0


func test_scores_not_saved_when_zero() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GlobalGame.scores_path))
	GlobalGame.score = 0
	GlobalGame.save_score()
	assert_eq(GlobalGame.get_high_scores().size(), 0)
	assert_eq(GlobalGame.get_last_rank(), 0)


func test_scores_sorted_capped_and_ranked() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GlobalGame.scores_path))
	for s in [50, 10, 90, 30]:
		GlobalGame.score = s
		GlobalGame.save_score()
	var list := GlobalGame.get_high_scores()
	assert_eq(list.size(), 4)
	assert_eq(int(list[0].score), 90)
	assert_eq(GlobalGame.get_best_score(), 90)
	assert_eq(GlobalGame.get_last_rank(), 3, "90, 50, 30, 10 : la derniere partie (30) est 3e")
	for i in 15:
		GlobalGame.score = 100 + i
		GlobalGame.save_score()
	assert_eq(GlobalGame.get_high_scores().size(), GlobalGame.MAX_SCORES)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GlobalGame.scores_path))
