extends TestCase

## Contrats de partie et succes (Contracts)


func _set_contracts(ids: Array) -> void:
	GlobalGame.contracts.assign(ids)
	GlobalGame.contract_progress = {}


func test_three_distinct_contracts_are_drawn() -> void:
	assert_true(Contracts.LIST.size() >= 8)
	for i in 30:
		GlobalGame.reset_game()
		assert_eq(GlobalGame.contracts.size(), 3)
		var seen := {}
		for id in GlobalGame.contracts:
			assert_true(Contracts.LIST.has(id))
			seen[id] = true
		assert_eq(seen.size(), 3)
	for id: String in Contracts.LIST:
		assert_between(Contracts.LIST[id].reward, 15, 40)


func test_progress_counts_or_keeps_the_best() -> void:
	_set_contracts(["long_throws", "combo6"])
	Contracts.notify("long_throw")
	Contracts.notify("long_throw")
	Contracts.notify("combo", 4)
	Contracts.notify("combo", 1)
	Contracts.notify("express")
	assert_eq(Contracts.progress("long_throws"), 2)
	assert_eq(Contracts.progress("combo6"), 4)
	assert_eq(Contracts.progress("express3"), 0, "contrat non tire")


func test_reward_is_paid_once() -> void:
	_set_contracts(["express3"])
	for i in 5:
		Contracts.notify("express")
	assert_true(Contracts.is_done("express3"))
	assert_eq(Contracts.progress("express3"), 3)
	assert_eq(GlobalProgress.wallet, 15)


func test_debug_run_pays_and_records_nothing() -> void:
	GlobalGame.debug_run = true
	_set_contracts(["green_round"])
	Contracts.notify("green_round")
	assert_eq(GlobalProgress.wallet, 0)
	assert_true(GlobalProgress.achievements.is_empty())


func test_achievement_is_saved_once() -> void:
	_set_contracts([])
	Contracts.notify("combo", 10)
	Contracts.notify("combo", 12)
	GlobalProgress.load_progress()
	assert_eq(GlobalProgress.achievements, ["combo_10"] as Array[String])


func test_three_contracts_give_an_achievement() -> void:
	_set_contracts(["clean_round", "one_quarter", "intact"])
	for event: String in ["clean_round", "one_quarter", "intact_cycle"]:
		Contracts.notify(event)
	assert_eq(GlobalProgress.wallet, 85)
	assert_true(GlobalProgress.achievements.has("all_contracts"))
