extends TestCase

## Ecran de composition de flotte (step 2) : les 6 emplacements (24 quarts)
## se remplissent vehicule par vehicule, rien au-dela.

var _picker: FleetPicker


func before_each() -> void:
	_picker = FleetPicker.new()
	add_child(_picker)
	await frames(2)


func after_each() -> void:
	_picker.queue_free()
	await frames(2)


func test_starts_empty_and_refuses_to_start() -> void:
	assert_true(_picker.fleet.is_empty())
	_picker.confirm()
	assert_true(_picker.fleet.is_empty(), "pas de flotte vide validee")


func test_adding_vehicles_fills_the_slots() -> void:
	_picker._add("truck_med")
	_picker._add("car")
	_picker._add("scooter")
	assert_eq(_picker.fleet, ["truck_med", "car", "scooter"] as Array[String])
	assert_eq(GlobalGame.fleet_quarters(_picker.fleet), 7)


func test_adding_beyond_six_slots_is_refused() -> void:
	for i in 6:
		_picker._add("truck_med")
	assert_eq(_picker.fleet.size(), 6)
	_picker._add("scooter")
	assert_eq(_picker.fleet.size(), 6, "plus un quart de libre")
	_picker._add("car")
	assert_eq(_picker.fleet.size(), 6)


func test_remove_takes_the_last_vehicle() -> void:
	_picker._add("truck_big")
	_picker._add("scooter")
	_picker._remove()
	assert_eq(_picker.fleet, ["truck_big"] as Array[String])
	_picker._remove()
	_picker._remove()
	assert_true(_picker.fleet.is_empty())


func test_confirm_emits_the_chosen_fleet() -> void:
	_picker._add("car")
	var got: Array[String] = []
	# assign() modifie le tableau capture en place (une lambda GDScript
	# capture les locales par valeur)
	_picker.confirmed.connect(func(fleet: Array[String]): got.assign(fleet))
	_picker.confirm()
	assert_eq(got, ["car"] as Array[String])


func test_the_action_key_presses_the_focused_button_without_confirming() -> void:
	_picker.open()
	var done := [false]
	_picker.confirmed.connect(func(_f): done[0] = true)
	var event := InputEventAction.new()
	event.action = "action"
	event.pressed = true
	_picker._unhandled_input(event)
	_picker._unhandled_input(event)
	assert_eq(_picker.fleet.size(), 2, "action ajoute le vehicule choisi")
	assert_false(done[0], "seul CHARGER valide")
	_picker._start_button.grab_focus()
	_picker._unhandled_input(event)
	assert_true(done[0])


func test_fleet_cost_and_green_fleet() -> void:
	assert_eq(GlobalGame.fleet_cost(["truck_big", "truck_med", "car", "scooter"]), 184)
	assert_eq(GlobalGame.fleet_cost([]), 0)
	assert_true(GlobalGame.is_green_fleet(["scooter", "scooter"]))
	assert_false(GlobalGame.is_green_fleet(["scooter", "car"]))
	assert_false(GlobalGame.is_green_fleet([]))


func test_the_picker_shows_the_transport_total() -> void:
	_picker._add("truck_med")
	_picker._add("scooter")
	assert_true(_picker._cost_label.text.contains("-64"), _picker._cost_label.text)


# Vrais evenements (enfonce puis relache), comme un appui du joueur : un
# appui ne doit compter qu'une fois

## Ouvre le selecteur et attend la fin de l'animation du panneau
func _open_and_settle() -> void:
	_picker.open()
	await get_tree().create_timer(0.6).timeout


## Envoie l'evenement enfonce puis relache
func _press(event: InputEvent) -> void:
	for pressed in [true, false]:
		var copy := event.duplicate() as InputEvent
		copy.set("pressed", pressed)
		Input.parse_input_event(copy)
		await frames(3)


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	return event


## Centre du bouton en coordonnees de la fenetre
func _screen_center(button: Button) -> Vector2:
	return get_viewport().get_final_transform() * button.get_global_rect().get_center()


## Un seul appui sur le bouton scooter ayant le focus
func _assert_one_scooter(event: InputEvent, input_name: String) -> void:
	await _press(event)
	assert_eq(_picker.fleet, ["scooter"] as Array[String], "%s : un seul scooter" % input_name)


func _focus_scooter() -> Button:
	await _open_and_settle()
	var button: Button = _picker._add_buttons["scooter"]
	button.grab_focus()
	return button


func test_one_space_press_adds_one_vehicle() -> void:
	await _focus_scooter()
	await _assert_one_scooter(_key(KEY_SPACE), "espace")


func test_one_enter_press_adds_one_vehicle() -> void:
	await _focus_scooter()
	await _assert_one_scooter(_key(KEY_ENTER), "entree")


func test_one_e_press_adds_one_vehicle() -> void:
	await _focus_scooter()
	await _assert_one_scooter(_key(KEY_E), "E")


func test_one_pad_a_press_adds_one_vehicle() -> void:
	await _focus_scooter()
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_A
	await _assert_one_scooter(event, "manette A")


func test_one_click_adds_one_vehicle() -> void:
	var button: Button = await _focus_scooter()
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = _screen_center(button)
	event.global_position = event.position
	await _assert_one_scooter(event, "clic gauche")


func test_one_touch_adds_one_vehicle() -> void:
	var button: Button = await _focus_scooter()
	var event := InputEventScreenTouch.new()
	event.position = _screen_center(button)
	await _assert_one_scooter(event, "toucher")


func test_two_space_presses_add_two_vehicles() -> void:
	await _focus_scooter()
	await _press(_key(KEY_SPACE))
	await _press(_key(KEY_SPACE))
	assert_eq(_picker.fleet.size(), 2)


func test_one_space_press_on_remove_takes_one_vehicle() -> void:
	await _open_and_settle()
	for i in 3:
		_picker._add("scooter")
	_picker._remove_button.grab_focus()
	await _press(_key(KEY_SPACE))
	assert_eq(_picker.fleet.size(), 2, "un seul vehicule retire")


func test_one_space_press_on_start_confirms_once() -> void:
	await _open_and_settle()
	_picker._add("car")
	var count := [0]
	_picker.confirmed.connect(func(_f): count[0] += 1)
	_picker._start_button.grab_focus()
	await _press(_key(KEY_SPACE))
	assert_eq(count[0], 1, "confirmed emis une fois")


func test_the_electric_car_shows_up_once_bought() -> void:
	assert_false(_picker._add_buttons.has("ecar"))
	GlobalProgress.unlock("ecar")
	var picker := FleetPicker.new()
	add_child(picker)
	await frames(2)
	assert_true(picker._add_buttons.has("ecar"))
	picker.queue_free()


func test_a_fleet_with_the_electric_car_is_green() -> void:
	assert_true(GlobalGame.is_green_fleet(["ecar", "scooter"]))
	assert_eq(GlobalGame.fleet_cost(["ecar"]), 10)
	assert_eq(GlobalGame.fleet_quarters(["ecar"]), 2)
	assert_eq(GlobalGame.fleet_capacity(["ecar"]), 2)
	for side in ["up", "right"]:
		assert_true(ResourceLoader.exists("res://src/Actors/Props/Vehicle/ecar/ecar_idle_%s.png" % side))


func test_headers_line_up_with_their_bar_columns() -> void:
	var locale := TranslationServer.get_locale()
	for lang in ["en", "fr"]:
		TranslationServer.set_locale(lang)
		# Les conteneurs ne se placent qu'une fois le panneau affiche
		await _open_and_settle()
		for i in FleetPicker.STATS.size():
			var title := _picker._titles[i]
			assert_eq(title.size.x, FleetPicker.STAT_WIDTH, "%s %s" % [lang, title.text])
			for bars in _picker._bars:
				assert_eq(title.global_position.x, bars.global_position.x + i * FleetPicker.STAT_WIDTH,
						"%s %s" % [lang, title.text])
				assert_eq(bars.size.x, FleetPicker.STAT_WIDTH * FleetPicker.STATS.size(), lang)
		var panel: Control = _picker._column.get_parent()
		assert_eq(panel.size.x, FleetPicker.PANEL_WIDTH, "%s : le tableau tient dans le panneau" % lang)
	TranslationServer.set_locale(locale)
