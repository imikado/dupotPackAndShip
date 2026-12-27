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


func test_third_order_is_golden_at_level_one() -> void:
	assert_eq(GlobalGame.order_kind_for(1, 1), GlobalGame.OrderKind.NORMAL)
	assert_eq(GlobalGame.order_kind_for(1, GlobalGame.FIRST_GOLD_ORDER), GlobalGame.OrderKind.GOLD)
	assert_eq(GlobalGame.order_kind_for(1, 4), GlobalGame.OrderKind.NORMAL)


func test_events_allowed_by_level() -> void:
	assert_eq(GlobalGame.events_for_level(1).size(), 0)
	assert_eq(GlobalGame.events_for_level(2), ["puddle", "sheep", "rush"])
	assert_eq(GlobalGame.events_for_level(3), GlobalGame.EVENTS)
	for i in 100:
		assert_true(GlobalGame.roll_event(2) in GlobalGame.EARLY_EVENTS)


func test_first_event_delay() -> void:
	for i in 100:
		assert_between(GlobalGame.first_event_delay(1), 40.0, 50.0)
		assert_between(GlobalGame.first_event_delay(2), GlobalGame.EVENT_INTERVAL.x, GlobalGame.EVENT_INTERVAL.y)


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


func test_ca_order_follows_difficulty() -> void:
	GlobalGame.difficulty = D.HARD
	assert_eq(GlobalGame.ca_order(["camera"]), 45)
	GlobalGame.difficulty = D.EASY
	assert_eq(GlobalGame.ca_order(["camera"]), 23, "22,5 arrondi")
	GlobalGame.difficulty = D.NORMAL
	assert_eq(GlobalGame.ca_order(["camera"]), 30)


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


func test_rescue_sale_once_and_skips_paid_bonus() -> void:
	GlobalGame.ca_boxed = 200
	GlobalGame.stage_bonus = 42
	assert_eq(GlobalGame.rescue_sale(), 61, "25 % de 242, arrondi")
	assert_eq(GlobalGame.ca_delivered, 61)
	assert_eq(GlobalGame.score, 61)
	assert_eq(GlobalGame.rescue_sale(), 0, "une seule fois")
	assert_eq(GlobalGame.score, 61)
	GlobalGame.reset_game()
	GlobalGame.ca_boxed = 200
	GlobalGame.stage_bonus = 42
	GlobalGame.stage_bonus_paid = true
	assert_eq(GlobalGame.rescue_sale(), 50, "le bonus deja verse ne compte plus")


func test_score_saved_once_even_with_zero_points() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GlobalGame.scores_path))
	GlobalGame.score = 0
	GlobalGame.shipped = 1
	GlobalGame.save_score()
	GlobalGame.save_score()
	assert_eq(GlobalGame.get_high_scores().size(), 1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GlobalGame.scores_path))


func test_scores_sorted_capped_and_ranked() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GlobalGame.scores_path))
	for s in [50, 10, 90, 30]:
		GlobalGame.score = s
		GlobalGame.run_saved = false
		GlobalGame.save_score()
	var list := GlobalGame.get_high_scores()
	assert_eq(list.size(), 4)
	assert_eq(int(list[0].score), 90)
	assert_eq(GlobalGame.get_best_score(), 90)
	assert_eq(GlobalGame.get_last_rank(), 3, "90, 50, 30, 10 : la derniere partie (30) est 3e")
	for i in 15:
		GlobalGame.score = 100 + i
		GlobalGame.run_saved = false
		GlobalGame.save_score()
	assert_eq(GlobalGame.get_high_scores().size(), GlobalGame.MAX_SCORES)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GlobalGame.scores_path))


func test_saved_score_keeps_the_step_time() -> void:
	GlobalGame.score = 100
	GlobalGame.save_score()
	assert_eq(int(GlobalGame.get_high_scores()[0].minutes), GlobalGame.step_minutes)


func test_scores_screen_rows_fit_the_panel() -> void:
	var locale := TranslationServer.get_locale()
	TranslationServer.set_locale("fr")
	var config := ConfigFile.new()
	config.set_value("scores", "list", [
		{"score": 999999, "shipped": 999, "difficulty": GlobalGame.Difficulty.HARD, "minutes": 10,
			"date": "2026-12-25 23:59:59", "run": "a"},
		{"score": 10, "shipped": 1, "date": "2026-01-01 10:00:00"},
	])
	config.save(GlobalGame.scores_path)
	var screen: Control = load("res://src/UI/Screens/Scores.tscn").instantiate()
	add_child(screen)
	await frames(2)
	var table: VBoxContainer = screen._table
	assert_eq(table.get_child_count(), 2)
	var panel: PanelContainer = table.get_parent()
	assert_true(panel.get_combined_minimum_size().x <= panel.custom_minimum_size.x,
		"largeur %s" % panel.get_combined_minimum_size().x)
	screen.queue_free()
	TranslationServer.set_locale(locale)
	await frames(2)


func test_combo_factor_steps() -> void:
	var expected := {0: 1.0, 2: 1.0, 3: 1.5, 5: 1.5, 6: 2.0, 9: 2.0, 10: 3.0, 25: 3.0}
	for streak in expected:
		assert_eq(GlobalGame.combo_factor(streak), expected[streak], "serie %d" % streak)


func test_reset_clears_stage_bonus_and_records() -> void:
	GlobalGame.stage_bonus = 5
	GlobalGame.best_combo = 4
	GlobalGame.best_throw = 90.0
	GlobalGame.reset_cycle()
	assert_eq(GlobalGame.stage_bonus, 0)
	assert_eq(GlobalGame.best_combo, 4)
	GlobalGame.reset_game()
	assert_eq(GlobalGame.best_combo, 0)
	assert_eq(GlobalGame.best_throw, 0.0)


func test_feel_options_are_saved_and_read() -> void:
	var language: String = GlobalGame.language
	var minutes: int = GlobalGame.step_minutes
	GlobalGame.toggle_screen_shake()
	GlobalGame.toggle_vibration()
	assert_false(GlobalFeel.shake_allowed())
	GlobalGame.screen_shake = true
	GlobalGame.vibration = true
	GlobalGame.load_settings()
	assert_false(GlobalGame.screen_shake, "secousses relues")
	assert_false(GlobalGame.vibration, "vibrations relues")
	assert_eq(GlobalGame.language, language)
	assert_eq(GlobalGame.step_minutes, minutes)
	GlobalGame.toggle_screen_shake()
	GlobalGame.toggle_vibration()


func test_shake_option_is_respected() -> void:
	var node := Node2D.new()
	add_child(node)
	GlobalGame.screen_shake = false
	Ui.shake(node, 5.0, 0.2)
	await frames(3)
	assert_eq(node.position, Vector2.ZERO)
	node.queue_free()


func test_hitstop_restores_time_scale() -> void:
	GlobalGame.test_mode = false
	GlobalFeel.hitstop()
	GlobalFeel.hitstop(1.0)
	GlobalGame.test_mode = true
	assert_almost(Engine.time_scale, GlobalFeel.HITSTOP_SCALE)
	await get_tree().create_timer(0.2, true, false, true).timeout
	assert_almost(Engine.time_scale, 1.0)


func test_day_and_night_alternate() -> void:
	for level in range(1, 9):
		assert_eq(GlobalGame.is_night(level), level % 2 == 0)
	assert_eq(GlobalGame.canvas_tint(1), Color.WHITE)
	assert_eq(GlobalGame.canvas_tint(2), GlobalGame.NIGHT_TINT)
	assert_true(GlobalGame.level_banner_subtitle(1) != GlobalGame.level_banner_subtitle(2))


# --- cartes d'amelioration ----------------------------------------------------

func test_draw_skips_duplicates_owned_and_locked_cards() -> void:
	var rng := RandomNumberGenerator.new()
	for seed_value in 30:
		rng.seed = seed_value
		var cards := Upgrades.draw(3, ["sneakers"], [], rng)
		assert_eq(cards.size(), 3)
		for id in cards:
			assert_eq(cards.count(id), 1)
			assert_ne(id, "sneakers")
			assert_false(Upgrades.CARDS[id].locked)
	assert_eq(Upgrades.draw(20, [], []).size(), 6)
	assert_eq(Upgrades.draw(20, [], ["luxury", "shepherd"]).size(), 8)
	assert_eq(Upgrades.draw(3, Upgrades.CARDS.keys(), []).size(), 0)


func test_upgrades_are_reset_with_the_game() -> void:
	GlobalGame.upgrades.append("careful")
	assert_true(GlobalGame.has_upgrade("careful"))
	GlobalGame.reset_game()
	assert_false(GlobalGame.has_upgrade("careful"))


func test_luxury_and_careful_change_orders() -> void:
	var items := ["camera", "camera"]
	var normal := GlobalGame.ca_order(items)
	var fragile := GlobalGame.ca_order(items, GlobalGame.OrderKind.FRAGILE)
	assert_eq(GlobalGame.roll_order_kind(2, 0.2), GlobalGame.OrderKind.NORMAL)
	assert_eq(GlobalGame.roll_order_kind(1, 0.2), GlobalGame.OrderKind.NORMAL)
	GlobalGame.upgrades.append("luxury")
	assert_eq(GlobalGame.roll_order_kind(2, 0.2), GlobalGame.OrderKind.GOLD)
	assert_true(GlobalGame.ca_order(items) < normal)
	GlobalGame.upgrades.assign(["careful"])
	assert_eq(GlobalGame.roll_order_kind(1, 0.2), GlobalGame.OrderKind.FRAGILE)
	assert_eq(GlobalGame.ca_order(items, GlobalGame.OrderKind.FRAGILE), fragile * Upgrades.CAREFUL_CA)
	assert_eq(GlobalGame.ca_order(items), normal)
	GlobalGame.upgrades.clear()


func test_day_draw_waits_level_three_and_never_repeats() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 20:
		assert_eq(GlobalGame.roll_day(2, rng), "")
	var seen := {}
	var previous := ""
	for i in 200:
		var mode := GlobalGame.roll_day(3, rng)
		seen[mode] = true
		if mode != "":
			assert_ne(mode, previous)
		previous = mode
	assert_eq(seen.size(), GlobalGame.DAY_MODES.size() + 1)


func test_black_friday_effects_end_with_the_day() -> void:
	var ca := GlobalGame.ca_order(["tablet"])
	var delay: float = GlobalGame.ORDER_DELAYS[3]
	GlobalGame.day_mode = "black_friday"
	assert_eq(GlobalGame.ca_order(["tablet"]), roundi(ca * 1.25))
	assert_between(GlobalGame.get_order_delay(3), delay * 0.7 * 0.85, delay * 0.7 * 1.15)
	GlobalGame.roll_day(1)
	assert_eq(GlobalGame.ca_order(["tablet"]), ca)
	assert_between(GlobalGame.get_order_delay(3), delay * 0.85, delay * 1.15)
