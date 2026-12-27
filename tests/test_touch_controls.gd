extends TestCase

## Commandes tactiles : joystick a sa place de repos, boutons de jeu masques
## sous un panneau ouvert.

var _touch: TouchControls
var _root: Control
var _column: VBoxContainer
var _was_touch := false
var _was_save := true


func before_each() -> void:
	_was_save = GlobalInput.save_enabled
	GlobalInput.save_enabled = false
	_was_touch = GlobalInput.is_touch_mode()
	GlobalInput.set_touch_mode(true)
	_root = Control.new()
	add_child(_root)
	_column = Ui.overlay_panel(_root, "PAUSE_TITLE", 180)
	_touch = TouchControls.new()
	add_child(_touch)
	await frames(2)


func after_each() -> void:
	_touch.queue_free()
	_root.queue_free()
	await frames(2)
	GlobalInput.set_touch_mode(_was_touch)
	GlobalInput.save_enabled = _was_save


func _button(action: String) -> TouchScreenButton:
	for button in _touch._buttons:
		if button.action == action:
			return button
	return null


func test_joystick_starts_at_rest() -> void:
	assert_eq(_touch._base.position, _touch.rest_position)


func test_overlay_hides_game_buttons_but_pause() -> void:
	Ui.show_overlay(_column, true)
	await frames(2)
	assert_false(_button("action").visible)
	assert_false(_button("dash").visible)
	assert_false(_button("throw").visible)
	assert_false(_touch._joystick.visible)
	assert_true(_button("pause").visible)
	Ui.show_overlay(_column, false)
	await frames(2)
	assert_true(_button("action").visible)
	assert_true(_touch._joystick.visible)


func test_touch_toggle_under_pause_keeps_buttons_hidden() -> void:
	GlobalInput.set_touch_mode(false)
	Ui.show_overlay(_column, true)
	await frames(2)
	GlobalInput.set_touch_mode(true)
	await frames(2)
	assert_false(_button("action").visible)
	assert_false(_touch._joystick.visible)


func test_fleet_buttons_taller_in_touch_mode() -> void:
	var picker := FleetPicker.new()
	add_child(picker)
	picker.open()
	await frames(2)
	assert_eq(picker._start_button.custom_minimum_size.y, FleetPicker.TOUCH_BUTTON_HEIGHT)
	var panel: Control = picker._column.get_parent()
	assert_true(panel.size.y <= Ui.SCREEN.y)
	GlobalInput.set_touch_mode(false)
	assert_eq(picker._start_button.custom_minimum_size.y, FleetPicker.BUTTON_HEIGHT)
	picker.queue_free()
