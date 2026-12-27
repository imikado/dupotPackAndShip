extends TestCase

## Touches reaffectees : P et M ne font plus que l'action choisie.

var _keys := {}
var _buttons := {}
var _save_enabled := true


func before_each() -> void:
	_save_enabled = GlobalInput.save_enabled
	GlobalInput.save_enabled = false
	_keys = GlobalInput.keys.duplicate()
	_buttons = GlobalInput.buttons.duplicate()
	GlobalInput.reset()
	GlobalInput.apply()


func after_each() -> void:
	GlobalInput.keys = _keys
	GlobalInput.buttons = _buttons
	GlobalInput.apply()
	GlobalInput.save_enabled = _save_enabled


func _key(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	event.keycode = keycode
	event.pressed = true
	return event


func test_p_reaffectee_ne_met_plus_en_pause() -> void:
	GlobalInput.set_key("throw", KEY_P)
	assert_true(_key(KEY_P).is_action("throw"))
	assert_false(_key(KEY_P).is_action("pause"))
	assert_true(_key(KEY_ESCAPE).is_action("pause"))


func test_p_met_en_pause_avec_les_touches_par_defaut() -> void:
	GlobalInput.set_key("throw", KEY_P)
	GlobalInput.set_key("throw", GlobalInput.DEFAULT_KEYS["throw"])
	assert_true(_key(KEY_P).is_action("pause"))


func test_m_reaffectee_ne_coupe_plus_le_son() -> void:
	assert_true(GlobalAudio._is_mute_key(_key(KEY_M)))
	GlobalInput.set_key("throw", KEY_M)
	assert_false(GlobalAudio._is_mute_key(_key(KEY_M)))


func test_aide_sans_deplacements_en_tactile() -> void:
	var device := GlobalInput.last_device
	GlobalInput.last_device = GlobalInput.Device.TOUCH
	var joystick := tr("CONTROLS_JOYSTICK")
	assert_false(GlobalInput.hint_text().contains(joystick))
	assert_false(GlobalInput.stage2_hint_text(false).contains(joystick))
	GlobalInput.last_device = GlobalInput.Device.KEYBOARD
	var move := tr("HINT_MOVE")
	assert_true(GlobalInput.hint_text().contains(move))
	assert_true(GlobalInput.stage2_hint_text(false).contains(move))
	GlobalInput.last_device = device


func _button(index: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = true
	return event


func test_vehicle_a_sa_touche_et_son_bouton() -> void:
	assert_true(_key(KEY_R).is_action("vehicle"))
	assert_true(_button(JOY_BUTTON_X).is_action("vehicle"))
	assert_false(_button(JOY_BUTTON_X).is_action("action"))
	assert_true(_button(JOY_BUTTON_A).is_action("action"))
	assert_eq(GlobalInput.validation_error(), "")


func test_ecran_touches_une_ligne_par_action() -> void:
	assert_eq(ControlsScreen.ROW_BUTTONS, GlobalInput.ACTIONS.size())
	var bottom := ControlsScreen.Y_FIRST_ROW + ControlsScreen.ROW_HEIGHT * GlobalInput.ACTIONS.size()
	assert_true(bottom <= ControlsScreen.Y_PAD_NAME)


func test_libelle_vehicule_tient_dans_la_colonne() -> void:
	var locale := TranslationServer.get_locale()
	for language in ["fr", "en"]:
		TranslationServer.set_locale(language)
		var text := tr("CONTROL_VEHICLE")
		assert_true(text != "CONTROL_VEHICLE")
		var width := Ui.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		assert_true(width <= ControlsScreen.NAME_WIDTH - 4, "%s : %d px" % [text, width])
	TranslationServer.set_locale(locale)
