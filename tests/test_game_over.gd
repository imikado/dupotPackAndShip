extends TestCase

## Ecran de fin de partie : REJOUER repart d'une partie neuve.


func test_rejouer_remet_la_partie_a_zero() -> void:
	GlobalGame.lives = 0
	GlobalGame.level = 3
	GlobalGame.score = 500
	GlobalGame.ca_delivered = 500
	GlobalGame.shipped = 9
	var screen = load("res://src/UI/Screens/GameOver.tscn").instantiate()
	add_child(screen)
	screen._replay_game()
	assert_eq(GlobalGame.lives, GlobalGame.START_LIVES)
	assert_eq(GlobalGame.level, 1)
	assert_eq(GlobalGame.score, 0)
	assert_eq(GlobalGame.ca_delivered, 0)
	assert_eq(GlobalGame.shipped, 0)
	screen.queue_free()
	await frames(2)


func _open() -> Control:
	var screen: Control = load("res://src/UI/Screens/GameOver.tscn").instantiate()
	add_child(screen)
	return screen


func _texts(node: Node) -> Array:
	return node.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)


# Enregistre une partie apres un tableau neuf contenant `previous`
func _finish_after(previous: int, score: int) -> Control:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GlobalGame.scores_path))
	GlobalGame.score = previous
	GlobalGame.save_score()
	GlobalGame.reset_game()
	GlobalGame.score = score
	GlobalGame.save_score()
	return _open()


func test_ecart_au_record() -> void:
	var screen := _finish_after(500, 455)
	assert_eq(screen.previous_best(), 500)
	var texts := _texts(screen)
	assert_true(texts.has("GAMEOVER_GAP"))
	assert_eq(texts[texts.find("GAMEOVER_GAP") + 1], "45")
	screen.queue_free()


func test_record_egale() -> void:
	var screen := _finish_after(500, 500)
	var texts := _texts(screen)
	assert_true(texts.has("GAMEOVER_TIE"))
	assert_false(texts.has("GAMEOVER_GAP"))
	screen.queue_free()


func test_nouveau_record() -> void:
	var screen := _finish_after(500, 600)
	assert_eq(screen.previous_best(), 500, "sans la partie qui vient de finir")
	var texts := _texts(screen)
	assert_false(texts.has("GAMEOVER_TIE"))
	assert_false(texts.has("GAMEOVER_GAP"))
	await get_tree().create_timer(2.5).timeout
	assert_true(screen._record.visible)
	screen.queue_free()


func test_prochain_objet_puis_tout_achete() -> void:
	GlobalProgress.earn(10)
	var screen := _open()
	assert_eq(screen.next_item().price, 30)
	assert_almost(screen._bar_ratio, 10.0 / 30.0, 0.001)
	screen.queue_free()
	for entry in ShopCatalog.ITEMS:
		GlobalProgress.unlock(entry.id)
	screen = _open()
	assert_true(screen.next_item().is_empty())
	assert_null(screen._bar_fill)
	assert_true(_texts(screen).has(tr("GAMEOVER_ALL_OWNED")))
	screen.queue_free()


func test_gain_avec_les_contrats_reussis() -> void:
	GlobalGame.contracts.assign(["express3", "golden3", "intact"])
	GlobalGame.contract_progress = {"express3": 3}
	GlobalGame.last_earned = 40
	var screen := _open()
	assert_eq(screen.run_earnings(), 55)
	assert_true(_texts(screen).has(Contracts.line("express3")))
	screen.queue_free()


func test_focus_sur_rejouer() -> void:
	var screen := _open()
	await get_tree().create_timer(1.0).timeout
	assert_true(screen._replay.has_focus())
	screen.queue_free()
	await frames(2)


func test_panneaux_centres_et_valeurs_alignees() -> void:
	var screen := _finish_after(500, 455)
	await frames(3)
	for panel: Control in screen.find_children("*", "PanelContainer", true, false):
		if panel.get_parent() == screen._body:
			var rect := panel.get_global_rect()
			assert_almost(rect.get_center().x, 240.0, 1.0)
	var columns := screen._body.get_child(0) as Control
	assert_almost(columns.get_global_rect().get_center().x, 240.0, 1.0)
	for grid: GridContainer in screen.find_children("*", "GridContainer", true, false):
		var right := (grid.get_child(1) as Control).get_global_rect().end.x
		for i in range(1, grid.get_child_count(), 2):
			var value := grid.get_child(i) as Label
			assert_eq(value.horizontal_alignment, HORIZONTAL_ALIGNMENT_RIGHT)
			assert_almost(value.get_global_rect().end.x, right, 0.5)
	var row: HBoxContainer = screen._replay.get_parent()
	var first := (row.get_child(0) as Control).get_global_rect()
	var last := (row.get_child(row.get_child_count() - 1) as Control).get_global_rect()
	assert_almost((first.position.x + last.end.x) / 2.0, 240.0, 1.0)
	screen.queue_free()
