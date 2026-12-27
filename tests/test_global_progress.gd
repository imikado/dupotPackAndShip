extends TestCase

## Portefeuille et progression (GlobalProgress) ; le lanceur fournit un
## fichier temporaire vierge a chaque test


func test_the_real_progress_file_is_not_used() -> void:
	assert_ne(GlobalProgress.progress_path, GlobalProgress.PROGRESS_PATH)


func test_progress_is_saved_and_read_back() -> void:
	GlobalProgress.earn(100)
	assert_true(GlobalProgress.spend(30))
	GlobalProgress.unlock("bribe")
	GlobalProgress.equip("card", "bribe")
	GlobalProgress.record_run(250, 3, 120.0, 4)
	GlobalProgress.wallet = 0
	GlobalProgress.load_progress()
	assert_eq(GlobalProgress.wallet, 95)
	assert_true(GlobalProgress.is_unlocked("bribe"))
	assert_eq(GlobalProgress.equipped, {"card": "bribe"})
	assert_eq(GlobalProgress.stats, {"games": 1, "deliveries": 3, "best_throw": 120.0, "best_combo": 4})


func test_purchase_without_money_is_refused() -> void:
	GlobalProgress.earn(50)
	assert_false(GlobalProgress.spend(60))
	assert_eq(GlobalProgress.wallet, 50)
	GlobalProgress.equip("card", "bribe")
	assert_true(GlobalProgress.equipped.is_empty(), "objet verrouille")


func test_damaged_file_gives_default_values() -> void:
	for text: String in ["[progress\nwallet=@@@", "[progress]\nwallet=\"abc\"\nunlocked=5\nstats={\"games\": \"x\"}\n"]:
		GlobalProgress.wallet = 12
		var file := FileAccess.open(GlobalProgress.progress_path, FileAccess.WRITE)
		file.store_string(text)
		file.close()
		GlobalProgress.load_progress()
		assert_eq(GlobalProgress.wallet, 0)
		assert_true(GlobalProgress.unlocked.is_empty())
		assert_eq(GlobalProgress.stats, GlobalProgress.DEFAULT_STATS)


func test_a_saved_game_pays_once() -> void:
	GlobalGame.score = 455
	GlobalGame.shipped = 2
	GlobalGame.save_score()
	GlobalGame.save_score()
	assert_eq(GlobalGame.last_earned, 45)
	assert_eq(GlobalProgress.wallet, 45)
	assert_eq(GlobalProgress.stats.games, 1)


func test_debug_run_earns_nothing() -> void:
	GlobalGame.debug_run = true
	GlobalGame.score = 455
	GlobalGame.save_score()
	assert_eq(GlobalProgress.wallet, 0)
	assert_eq(GlobalGame.last_earned, 0)


func test_locked_cards_are_drawn_only_once_unlocked() -> void:
	for id in ["luxury", "eager_trex", "shepherd", "bribe"]:
		assert_false(Upgrades.draw(20, [], GlobalProgress.unlocked).has(id))
		GlobalProgress.unlock(id)
		assert_true(Upgrades.draw(20, [], GlobalProgress.unlocked).has(id))


func test_the_tutorial_flag_is_saved() -> void:
	GlobalProgress.load_progress()
	assert_false(GlobalProgress.tutorial_done)
	assert_true(GlobalProgress.is_first_launch())
	GlobalProgress.finish_tutorial()
	GlobalProgress.load_progress()
	assert_true(GlobalProgress.tutorial_done)
	assert_false(GlobalProgress.is_first_launch())


func test_orders_come_slower_during_the_first_cycle() -> void:
	seed(1)
	var normal: float = GlobalGame.get_order_delay(1)
	GlobalProgress.tutorial_done = false
	seed(1)
	assert_almost(GlobalGame.get_order_delay(1), normal * GlobalGame.TUTORIAL_DELAY, 0.001)
