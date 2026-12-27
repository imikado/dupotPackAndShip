extends TestCase

## Menu principal : decor en scene et titre

const MenuScript := preload("res://src/UI/Screens/Menu.gd")

var menu: Control


func before_each() -> void:
	MenuScript.intro_played = false
	menu = load("res://src/UI/Screens/Menu.tscn").instantiate()
	add_child(menu)


func after_each() -> void:
	menu.queue_free()


func _node(path: String) -> Node2D:
	return menu.get_node("Decor/" + path)


func test_decor_is_filled() -> void:
	var shelves := _node("Backdrop/Shelves").get_children()
	assert_eq(shelves.size(), 7)
	for shelf: Shelf in shelves:
		assert_ne(shelf.get_stocked(), "", shelf.name)
	assert_eq(_node("Belt").get_child_count(), 30)
	assert_eq(_node("Boxes").get_child_count(), 8)


func test_gordon_walks_right_of_the_title() -> void:
	var gordon := _node("Gordon")
	for x: float in [gordon.position.x, _node("ThrowPoint").position.x]:
		assert_true(x >= 230.0 and x <= 316.0, str(x))


func test_a_throw_closes_the_carton_then_it_reopens() -> void:
	var decor: MenuDecor = menu.get_node("Decor")
	var gordon := _node("Gordon")
	var carton: Sprite2D = _node("Carton")
	decor.gordon_speed = 600.0
	decor.throw_time = 0.05
	decor.closed_time = 0.3
	assert_eq(carton.frame, Box.FRAME_OPEN)
	for expected: int in [Box.FRAME_CLOSED, Box.FRAME_OPEN]:
		var tries := 0
		while carton.frame != expected and tries < 150:
			await get_tree().create_timer(0.02).timeout
			assert_true(gordon.position.x >= 230.0 and gordon.position.x <= 316.0, str(gordon.position.x))
			tries += 1
		assert_eq(carton.frame, expected)


func test_title_intro_plays_only_on_the_first_visit() -> void:
	var first: MenuTitle = menu.get_node("%Title")
	assert_true(first.is_playing)
	var other: Control = load("res://src/UI/Screens/Menu.tscn").instantiate()
	add_child(other)
	var second: MenuTitle = other.get_node("%Title")
	assert_true(not second.is_playing)
	_assert_title_at_rest(second)
	other.queue_free()


func test_play_has_focus() -> void:
	assert_true((menu.get_node("%Title") as MenuTitle).is_playing)
	assert_true((menu.get_node("%PlayButton") as Button).has_focus())


func test_buttons_order_and_keys() -> void:
	var texts := []
	for button: Button in menu.get_node("%Buttons").get_children():
		texts.append(button.text)
	assert_eq(texts, ["MENU_PLAY", "MENU_OPTIONS", "MENU_SHOP", "MENU_SCORES", "MENU_HELP", "MENU_QUIT"])


func test_version_label() -> void:
	assert_eq((menu.get_node("%VersionLabel") as Label).text, Ui.version_text())


func test_debug_row_follows_debug_mode() -> void:
	var before := GlobalGame.debug_mode
	for on: bool in [true, false]:
		GlobalGame.debug_mode = on
		var other: Control = load("res://src/UI/Screens/Menu.tscn").instantiate()
		add_child(other)
		assert_eq((other.get_node("%DebugRow") as Control).visible, on)
		other.queue_free()
	GlobalGame.debug_mode = before


func test_settled_title_does_not_touch_the_buttons() -> void:
	var title: MenuTitle = menu.get_node("%Title")
	title.settle()
	var column := (menu.get_node("%Buttons") as Control).position.x
	var sprite: Sprite2D = title.get_node("%Truck").get_node("%Sprite")
	assert_true(sprite.global_position.x + sprite.texture.get_width() / sprite.hframes <= column)
	for word in _title_words(title):
		var last: Node2D = word.letters[-1]
		assert_true(last.global_position.x + word.font_size / 2.0 <= column, word.text)


func test_panels_hidden_at_start() -> void:
	for path: String in ["OptionsOverlay", "HelpOverlay"]:
		assert_false((menu.get_node(path) as Control).visible, path)


func test_options_panel_focus() -> void:
	var play: Button = menu.get_node("%PlayButton")
	menu._show_panel(true, "options")
	assert_true((menu.get_node("OptionsOverlay") as Control).visible)
	assert_true((menu.get_node("%DifficultyButton") as Button).has_focus())
	assert_eq(play.focus_mode, Control.FOCUS_NONE)
	menu._show_panel(false, "options")
	assert_eq(play.focus_mode, Control.FOCUS_ALL)
	assert_true((menu.get_node("%OptionsButton") as Button).has_focus())


func test_help_panel_focus() -> void:
	var play: Button = menu.get_node("%PlayButton")
	menu._show_panel(true, "help")
	assert_true((menu.get_node("HelpOverlay") as Control).visible)
	assert_true((menu.get_node("%HelpKeysButton") as Button).has_focus())
	assert_eq((menu.get_node("%KeysLabel") as Label).text, GlobalInput.hint_text())
	assert_eq(play.focus_mode, Control.FOCUS_NONE)
	menu._show_panel(false, "help")
	assert_eq(play.focus_mode, Control.FOCUS_ALL)
	assert_true((menu.get_node("%HelpButton") as Button).has_focus())


func test_panel_rows() -> void:
	var rows := menu.get_node("%OptionsColumn").get_children().filter(func(c): return c is HBoxContainer)
	assert_eq(rows.size(), 8)
	var lines := menu.get_node("%Grid").get_children()
	assert_eq(lines.size(), 14)
	for line: Node in lines:
		assert_true((line.get_node("Icon") as TextureRect).texture != null, line.name)


func test_shake_button_toggles() -> void:
	var before := GlobalGame.screen_shake
	var button: Button = menu.get_node("%ShakeButton")
	button.pressed.emit()
	assert_eq(GlobalGame.screen_shake, !before)
	assert_eq(button.text, "OPTIONS_OFF" if before else "OPTIONS_ON")
	# Remet le reglage du joueur
	button.pressed.emit()
	assert_eq(GlobalGame.screen_shake, before)


func _empty_message(scores: Node) -> Array:
	return scores.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.text == "SCORES_EMPTY")


func test_message_only_without_score() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GlobalGame.scores_path))
	var scores: Node = load("res://src/UI/Screens/Scores.tscn").instantiate()
	add_child(scores)
	assert_eq(_empty_message(scores).size(), 1)
	scores.queue_free()
	GlobalGame.score = 10
	GlobalGame.save_score()
	scores = load("res://src/UI/Screens/Scores.tscn").instantiate()
	add_child(scores)
	assert_eq(_empty_message(scores).size(), 0)
	scores.queue_free()
	GlobalGame.reset_game()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GlobalGame.scores_path))


func test_longest_summary_fits_the_screen() -> void:
	var rows := []
	for i in 5:
		rows.append(["SUMMARY_CONTINUE", 9999])
	var locale := TranslationServer.get_locale()
	for lang: String in ["fr", "en"]:
		TranslationServer.set_locale(lang)
		var summary := StageSummary.new("SUMMARY_TITLE_2", rows)
		summary.with_menu = true
		add_child(summary)
		summary.open()
		await get_tree().create_timer(0.4).timeout
		var panel: Control = summary._column.get_parent()
		assert_true(Rect2(Vector2.ZERO, Ui.SCREEN).encloses(panel.get_global_rect()), "%s %s" % [lang, panel.get_global_rect()])
		summary.queue_free()
	TranslationServer.set_locale(locale)


# Icones dans des cases egales : le texte de chaque colonne part du meme x
func test_help_texts_share_the_same_x() -> void:
	menu._show_panel(true, "help")
	await get_tree().process_frame
	await get_tree().process_frame
	var grid := menu.get_node("%HelpColumn/Grid") as GridContainer
	for i in grid.get_child_count():
		var line := grid.get_child(i)
		var icon := line.get_node("Icon") as TextureRect
		assert_eq(icon.size.x, 28.0, line.name)
		var first := grid.get_child(i % 2).get_node("Text") as Control
		assert_eq((line.get_node("Text") as Control).global_position.x, first.global_position.x, line.name)


func test_locked_and_unlocked_achievements_look_different() -> void:
	GlobalProgress.achievements.append("combo_10")
	var scores: Control = load("res://src/UI/Screens/Scores.tscn").instantiate()
	add_child(scores)
	var done: Node = scores.find_child("combo_10", true, false)
	var locked: Node = scores.find_child("level_5", true, false)
	assert_true(done.get_node("Mark").checked)
	assert_true(!locked.get_node("Mark").checked)
	assert_ne(done.get_node("Text").get_theme_color("font_color"),
		locked.get_node("Text").get_theme_color("font_color"))
	scores.queue_free()


func test_bonus_card_titles_are_aligned() -> void:
	# Effets sur une et deux lignes
	var picker := UpgradePicker.new(Array(["sneakers", "golden_arm", "big_bag"], TYPE_STRING, "", null))
	add_child(picker)
	picker.open()
	await get_tree().process_frame
	await get_tree().process_frame
	var tops: Array[float] = []
	for button in picker.buttons:
		tops.append((button.get_child(0).get_child(1) as Control).position.y)
	assert_eq(tops[0], tops[1])
	assert_eq(tops[0], tops[2])
	picker.queue_free()


# Partie visible d'un label Pixeled 8 (le rectangle du label fait 23 px)
func _visible_rect(label: Control) -> Rect2:
	return Rect2(label.position.x, label.position.y + 6, label.size.x, 11)


func test_controls_screen_blocks_do_not_cross() -> void:
	var screen := ControlsScreen.new()
	add_child(screen)
	await get_tree().process_frame
	await get_tree().process_frame
	var title_y := ControlsScreen.Y_TITLE
	var blocks: Array[Rect2] = [
		Rect2(0, title_y + 5, 480, 21),
		ControlsScreen.TABLE_RECT,
		_visible_rect(screen._pad_label),
		_visible_rect(screen._message),
		ControlsScreen.TEST_AREA.grow(3),
		(screen._buttons[0] as Button).get_rect(),
	]
	assert_true(blocks[0].position.y >= 2)
	assert_true(blocks[-1].end.y <= 267, str(blocks[-1]))
	for i in blocks.size():
		assert_true(Rect2(0, 0, 480, 270).encloses(blocks[i]), str(blocks[i]))
		if i > 0:
			assert_true(blocks[i].position.y >= blocks[i - 1].end.y, "%d %s" % [i, blocks[i]])
	# Lignes du tableau : 12 px au moins, dans le cadre
	var labels: Array = [screen._headers[0]] + screen._names
	for i in labels.size():
		assert_true(ControlsScreen.TABLE_RECT.encloses(Rect2(_visible_rect(labels[i]).position, Vector2(1, 11))), str(i))
		if i > 0:
			assert_true(labels[i].position.y - labels[i - 1].position.y >= 12.0, str(i))
	screen.queue_free()


func test_card_icons_use_an_integer_scale() -> void:
	for id: String in Upgrades.CARDS:
		var box := UpgradePicker.icon_rect(id, UpgradePicker.ICON_SIZE)
		var rect := box.get_node("Texture") as TextureRect
		var factor := rect.size.x / rect.texture.get_width()
		assert_true(factor == 1.0 or factor == 2.0, "%s x%f" % [id, factor])
		assert_eq(rect.size.y, rect.texture.get_height() * factor, id)
		assert_true(rect.size.x <= UpgradePicker.ICON_SIZE and rect.size.y <= UpgradePicker.ICON_SIZE, id)
		box.free()


# Pause avec cartes et contrats : le panneau reste a l'ecran
func test_pause_with_cards_fits_the_screen() -> void:
	GlobalGame.upgrades.assign(Upgrades.CARDS.keys())
	var game: Node = load("res://src/Levels/Warehouse.tscn").instantiate()
	add_child(game)
	game._set_paused(true)
	await get_tree().create_timer(0.5, true).timeout
	var panel: Control = game._pause_panel.get_parent()
	assert_true(panel.global_position.y >= 0 and panel.get_global_rect().end.y <= 270, str(panel.get_global_rect()))
	game._set_paused(false)
	game.queue_free()
	GlobalGame.upgrades.clear()


func _new_title() -> MenuTitle:
	var title: MenuTitle = load("res://src/UI/Screens/MenuTitle.tscn").instantiate()
	add_child(title)
	return title


func test_title_words_have_one_node_per_letter() -> void:
	var title := _new_title()
	assert_eq((title.get_node("%Pack") as TitleWord).letters.size(), 5)
	assert_eq((title.get_node("%Ship") as TitleWord).letters.size(), 4)
	assert_eq((title.get_node("%Truck").get_node("%Delivery") as TitleWord).letters.size(), 8)
	title.queue_free()


func test_title_reset_letters_restores_a_moved_letter() -> void:
	var title := _new_title()
	var word: TitleWord = title.get_node("%Pack")
	var letter := word.letters[2]
	letter.position += Vector2(5, -30)
	letter.scale = Vector2(2, 0.5)
	letter.rotation = 1.0
	letter.skew = 0.3
	letter.modulate = Color.TRANSPARENT
	word.reset_letters()
	assert_eq(letter.position, word.rest[2])
	assert_eq(letter.scale, Vector2.ONE)
	assert_eq(letter.rotation, 0.0)
	assert_eq(letter.skew, 0.0)
	assert_eq(letter.modulate, Color.WHITE)
	title.queue_free()


func test_title_lines_do_not_cross_and_stay_in_their_area() -> void:
	var title := _new_title()
	var pack: TitleWord = title.get_node("%Pack")
	var ship: TitleWord = title.get_node("%Ship")
	var truck: Node2D = title.get_node("%Truck")
	var sprite: Sprite2D = truck.get_node("%Sprite")
	assert_true(ship.position.y - ship.cap_height() > pack.position.y)
	var size := Vector2(sprite.texture.get_width() / sprite.hframes, sprite.texture.get_height())
	assert_true(truck.position.x + size.x <= 318.0, str(truck.position.x + size.x))
	assert_true(truck.position.y + size.y <= 218.0, str(truck.position.y + size.y))
	title.queue_free()


func _title_words(title: MenuTitle) -> Array[TitleWord]:
	return [title.get_node("%Pack"), title.get_node("%Ship"), title.get_node("%Truck").get_node("%Delivery")]


func _assert_title_at_rest(title: MenuTitle) -> void:
	for word in _title_words(title):
		for i in word.letters.size():
			var letter := word.letters[i]
			assert_eq(letter.position, word.rest[i], "%s %d" % [word.text, i])
			assert_eq(letter.scale, Vector2.ONE, "%s %d" % [word.text, i])
			assert_eq(letter.skew, 0.0, "%s %d" % [word.text, i])
			assert_eq(letter.modulate, Color.WHITE, "%s %d" % [word.text, i])
	var ampersand: Sprite2D = title.get_node("%Ampersand")
	assert_true(ampersand.visible)
	assert_eq(ampersand.position, Vector2(208.5, 113.5))
	assert_eq(ampersand.scale, Vector2(5, 5))
	assert_eq(ampersand.rotation, 0.0)
	assert_eq((title.get_node("%Truck") as Node2D).position, Vector2(4, 150))


func test_title_intro_starts_hidden() -> void:
	var title := _new_title()
	title.play_intro()
	assert_true(title.is_playing)
	var pack: TitleWord = title.get_node("%Pack")
	for letter in pack.letters:
		assert_true(pack.position.y + letter.position.y < 0 or letter.modulate.a == 0.0)
	var ship: TitleWord = title.get_node("%Ship")
	for letter in ship.letters:
		assert_true(ship.position.x + letter.position.x + 24 < 0)
	assert_true((title.get_node("%Truck") as Node2D).position.x + 308 <= 0)
	assert_true(not (title.get_node("%Ampersand") as Sprite2D).visible)
	title.queue_free()


func test_title_intro_ends_at_rest() -> void:
	var title := _new_title()
	title.time_scale = 0.05
	title.idle_wait = 100.0
	title.play_intro()
	await title.intro_finished
	assert_true(not title.is_playing)
	_assert_title_at_rest(title)
	title.queue_free()


func test_title_settle_during_intro() -> void:
	var title := _new_title()
	title.time_scale = 0.05
	title.idle_wait = 100.0
	title.play_intro()
	await get_tree().create_timer(0.06).timeout
	title.settle()
	assert_true(not title.is_playing)
	_assert_title_at_rest(title)
	# Plus rien ne bouge les lettres apres coup
	await get_tree().create_timer(0.15).timeout
	_assert_title_at_rest(title)
	title.queue_free()


func test_title_idle_gestures_do_not_drift() -> void:
	var title := _new_title()
	title.time_scale = 0.05
	title.idle_wait = 100.0
	title.settle()
	for turn in 2:
		for index in 3:
			await title.idle_gesture(index).finished
			_assert_title_at_rest(title)
	title.queue_free()
