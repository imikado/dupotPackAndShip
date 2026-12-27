extends TestCase

## Panneau de choix du client (DestinationPicker), utilise seul.

var _picker: DestinationPicker
var _chosen: Array[int] = []
var _was_save := true


func before_each() -> void:
	_was_save = GlobalInput.save_enabled
	GlobalInput.save_enabled = false
	_chosen = []


func after_each() -> void:
	if is_instance_valid(_picker):
		_picker.queue_free()
	await frames(2)
	GlobalInput.save_enabled = _was_save


## distances en px ; le client de la ligne i porte l'indice 10 + i
func _open(distances: Array) -> void:
	_picker = DestinationPicker.new()
	for i in distances.size():
		_picker.parcels.append({"customer": 10 + i, "pos": Vector2(0.1 + 0.1 * i, 0.02),
			"color": Ui.COLOR_RED, "kind": i % 4, "ca": 100 + i, "distance": float(distances[i])})
	_picker.grid = CityLayout.grid_lines()
	_picker.depot = CityLayout.depot_map_pos()
	_picker.player = Vector2(0.01, 0.01)
	_picker.chosen.connect(func(i: int): _chosen.append(i))
	add_child(_picker)
	_picker.open()


func _wait_guard() -> void:
	await get_tree().create_timer(DestinationPicker.INPUT_DELAY + 0.1).timeout


func _action(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	_picker._input(event)


func _stick(value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_LEFT_Y
	event.axis_value = value
	_picker._input(event)


func test_cursor_opens_on_the_nearest_and_is_bounded() -> void:
	_open([300, 100, 200])
	assert_eq(_picker.cursor, 1)
	_picker.move(-5)
	assert_eq(_picker.cursor, 0)
	_picker.move(5)
	assert_eq(_picker.cursor, 2)


func test_choose_waits_for_the_guard_and_emits_once() -> void:
	_open([300, 100, 200])
	assert_false(_picker.ready_to_choose())
	_picker.choose()
	assert_eq(_chosen.size(), 0)
	await _wait_guard()
	assert_true(_picker.ready_to_choose())
	_picker.choose()
	_picker.choose()
	assert_eq(_chosen, [11] as Array[int])


func test_events_move_and_choose() -> void:
	_open([100, 200, 300])
	await _wait_guard()
	_action("move_down")
	assert_eq(_picker.cursor, 1)
	_stick(0.8)
	_stick(1.0)
	assert_eq(_picker.cursor, 2, "une poussee maintenue : un seul pas")
	_stick(0.0)
	_stick(-1.0)
	assert_eq(_picker.cursor, 1)
	_action("action")
	assert_eq(_chosen, [11] as Array[int])


func test_click_on_a_row_chooses_it() -> void:
	_open([100, 200, 300])
	await _wait_guard()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	_picker.row_input(_picker._rows[2], click)
	assert_eq(_chosen, [12] as Array[int])


func test_aimed_row_stays_visible() -> void:
	_open([1, 2, 3, 4, 5, 6, 7, 8])
	for i in 8:
		var slot: int = _picker.cursor - _picker._first
		assert_between(slot, 0, DestinationPicker.VISIBLE_ROWS - 1)
		assert_eq(_picker._rows[slot].index(), _picker.cursor)
		_picker.move(1)
	assert_eq(_picker.cursor, 7)
	assert_eq(_picker._first, 2)


func test_map_marks_and_full_view() -> void:
	_open([300, 100, 200])
	await frames(5)
	var marks: Array[Dictionary] = _picker._map.marks
	for i in marks.size():
		assert_eq(marks[i].blink, i == 1)
		assert_eq(marks[i].big, i == 1)
		assert_eq(marks[i].color, Ui.COLOR_RED if i == 1 else DriveOrderPicker.MARK_DIMMED)
	assert_eq(_picker._map.view, MiniMap.FULL_VIEW)


func test_close_emits_nothing() -> void:
	_open([100, 200])
	await _wait_guard()
	_picker.close()
	_picker.choose()
	assert_eq(_chosen.size(), 0)
