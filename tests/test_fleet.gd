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
