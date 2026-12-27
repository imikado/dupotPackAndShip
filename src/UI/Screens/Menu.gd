extends Control

## Menu principal, dans l'esprit de celui de Save The Sheep : titre en gros
## pixels et colonne de boutons a droite, sur un decor d'entrepot anime
## (MenuDecor : etageres, tapis roulant, Gordon qui remplit les cartons).
## Menu leger : JOUER (passe par l'ecran TOUCHES), OPTIONS (difficulte,
## langue, son), BOUTIQUE, SCORES, AIDE, QUITTER.

# Le titre « PACK, SHIP & DELIVERY » est la scene MenuTitle : son entree est
# jouee au premier passage, ensuite il est deja en place.
static var intro_played := false

@onready var _title: MenuTitle = %Title
@onready var _column: VBoxContainer = %Buttons
@onready var _play_button: Button = %PlayButton
@onready var _options_button: Button = %OptionsButton
@onready var _shop_button: Button = %ShopButton
@onready var _scores_button: Button = %ScoresButton
@onready var _help_button: Button = %HelpButton
@onready var _quit_button: Button = %QuitButton
@onready var _debug_row: HBoxContainer = %DebugRow
@onready var _shake_button: Button = %ShakeButton
@onready var _vibration_button: Button = %VibrationButton
@onready var _sound_button: Button = %SoundButton
@onready var _difficulty_button: Button = %DifficultyButton
@onready var _step_button: Button = %StepButton
@onready var _language_button: Button = %LanguageButton
@onready var _layout_button: Button = %LayoutButton
@onready var _touch_button: Button = %TouchButton
@onready var _keys_label: Label = %KeysLabel
@onready var _howto: VBoxContainer = %HelpColumn
@onready var _options: VBoxContainer = %OptionsColumn
var _controls: ControlsScreen


func _ready() -> void:
	_show_title()
	_setup_buttons()
	_setup_debug()
	_setup_options()
	_setup_howto()
	%VersionLabel.text = Ui.version_text()

	GlobalAudio.play_music("menu")
	_play_button.grab_focus()
	_animate_in()


func _show_title() -> void:
	if intro_played:
		_title.settle()
		return
	intro_played = true
	_title.play_intro()


# Les boutons arrivent un a un depuis la droite
func _animate_in() -> void:
	var delay := 0.0
	for button in _column.get_children():
		button.modulate.a = 0.0
		var tween := button.create_tween().set_parallel()
		tween.tween_property(button, "modulate:a", 1.0, 0.2).set_delay(delay)
		delay += 0.05
	var x := _column.position.x
	_column.position.x = x + 24
	create_tween().tween_property(_column, "position:x", x, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _setup_buttons() -> void:
	# Par boucle : un bouton ajoute dans l'editeur en profite aussi
	for child in _column.get_children() + _debug_row.get_children():
		if child is Button:
			Ui.smooth_button(child)
			child.pivot_offset = child.size / 2

	_play_button.pressed.connect(_show_controls)
	_options_button.pressed.connect(_show_panel.bind(true, "options"))
	_shop_button.pressed.connect(func(): GlobalTransition.change_scene("res://src/UI/Screens/Shop.tscn"))
	_scores_button.pressed.connect(func(): GlobalTransition.change_scene("res://src/UI/Screens/Scores.tscn"))
	_help_button.pressed.connect(_show_panel.bind(true, "help"))
	_quit_button.pressed.connect(get_tree().quit)
	# Pas de bouton quitter dans un navigateur
	if OS.get_name() == "Web":
		_quit_button.hide()


# --- debug (DEBUG=1) --------------------------------------------------------------

# Raccourcis vers les steps 2 et 3, sous le titre (textes non traduits)
func _setup_debug() -> void:
	_debug_row.visible = GlobalGame.debug_mode
	_setup_debug_button(%Stage2Button, GlobalGame.debug_start_dock, "res://src/Levels/LoadingDock.tscn")
	_setup_debug_button(%Stage3Button, GlobalGame.debug_start_city, "res://src/Levels/City.tscn")


func _setup_debug_button(button: Button, prepare: Callable, scene: String) -> void:
	button.pressed.connect(func():
		# Un seul appui : un second preparerait une autre partie pendant le fondu
		for child in _debug_row.get_children():
			(child as Button).disabled = true
		prepare.call()
		GlobalTransition.change_scene(scene))


# --- options --------------------------------------------------------------------

func _setup_options() -> void:
	_setup_overlay(_options)

	_difficulty_button.pressed.connect(func(): GlobalGame.next_difficulty(); _refresh_difficulty())
	_refresh_difficulty()

	# Duree de chaque stage (remplissage, chargement, livraison)
	_step_button.pressed.connect(func(): GlobalGame.next_step_minutes(); _refresh_step())
	_refresh_step()

	_language_button.pressed.connect(func(): GlobalGame.next_language(); _refresh_language())
	_refresh_language()

	# Disposition du clavier : nomme les touches (ZQSD ou WASD)
	_layout_button.pressed.connect(func(): GlobalInput.next_layout(); _layout_button.text = GlobalInput.get_layout_name())
	_layout_button.text = GlobalInput.get_layout_name()

	# Joystick et boutons a l'ecran (actifs d'office sur telephone / tablette)
	_touch_button.pressed.connect(GlobalInput.toggle_touch_mode)
	GlobalInput.touch_mode_changed.connect(func(_on): _refresh_touch())
	_refresh_touch()

	_sound_button.pressed.connect(GlobalAudio.toggle_sound)
	GlobalAudio.sound_toggled.connect(func(_on): _refresh_sound())
	_refresh_sound()

	_shake_button.pressed.connect(func(): GlobalGame.toggle_screen_shake(); _refresh_feel())
	_vibration_button.pressed.connect(func(): GlobalGame.toggle_vibration(); _refresh_feel())
	_refresh_feel()

	var back: Button = %OptionsBackButton
	Ui.smooth_button(back)
	back.pressed.connect(_show_panel.bind(false, "options"))


# Panneau pose dans la scene : masque au depart, meme s'il est reste visible
# dans l'editeur
func _setup_overlay(column: VBoxContainer) -> void:
	Ui.register_overlay(column)
	(column.get_meta("overlay") as Control).hide()


func _refresh_language() -> void:
	_language_button.text = GlobalGame.get_language_name()


func _refresh_difficulty() -> void:
	_difficulty_button.text = GlobalGame.get_difficulty_name()


func _refresh_step() -> void:
	_step_button.text = tr("OPTIONS_MINUTES") % GlobalGame.step_minutes


func _refresh_touch() -> void:
	_touch_button.text = "OPTIONS_ON" if GlobalInput.is_touch_mode() else "OPTIONS_OFF"


func _refresh_sound() -> void:
	var on := GlobalAudio.is_sound_enabled()
	_sound_button.text = "OPTIONS_ON" if on else "OPTIONS_OFF"
	_sound_button.icon = load("res://src/UI/Controls/Shared/icon-sound-on.png" if on else "res://src/UI/Controls/Shared/icon-sound-off.png")


func _refresh_feel() -> void:
	_shake_button.text = "OPTIONS_ON" if GlobalGame.screen_shake else "OPTIONS_OFF"
	_vibration_button.text = "OPTIONS_ON" if GlobalGame.vibration else "OPTIONS_OFF"


# --- aide -----------------------------------------------------------------------

func _setup_howto() -> void:
	_setup_overlay(_howto)
	var keys: Button = %HelpKeysButton
	Ui.smooth_button(keys)
	keys.pressed.connect(_show_help_controls)
	var back: Button = %HelpBackButton
	Ui.smooth_button(back)
	back.pressed.connect(_show_panel.bind(false, "help"))


# Un seul panneau a la fois ; les boutons du menu ne prennent plus le focus
# tant qu'il est ouvert
func _show_panel(show: bool, which: String) -> void:
	var column := _options if which == "options" else _howto
	if which == "help":
		_keys_label.text = GlobalInput.hint_text()
	_set_menu_focusable(!show)
	Ui.show_overlay(column, show)
	if !show:
		(_options_button if which == "options" else _help_button).grab_focus()


func _set_menu_focusable(enabled: bool) -> void:
	var buttons := _column.get_children()
	buttons += _debug_row.get_children()
	for child in buttons:
		(child as Button).focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE


# --- JOUER : ecran des touches avant la partie ----------------------------------------

func _show_controls() -> void:
	if _controls:
		return
	# Tout premier lancement : on joue tout de suite, les consignes guident
	if GlobalProgress.is_first_launch():
		_start_game()
		return
	_open_controls(true)


func _open_controls(with_play: bool) -> void:
	_set_menu_focusable(false)
	_controls = ControlsScreen.new(with_play)
	_controls.start_pressed.connect(_start_game)
	_controls.closed.connect(_on_controls_closed)
	add_child(_controls)


func _start_game() -> void:
	GlobalGame.reset_game()
	if GlobalGame.test_mode:
		return
	GlobalTransition.change_scene("res://src/Levels/Warehouse.tscn")


## L'ecran des touches, sans JOUER, depuis l'aide
func _show_help_controls() -> void:
	if _controls:
		return
	_show_panel(false, "help")
	_open_controls(false)


func _on_controls_closed() -> void:
	_controls.queue_free()
	_controls = null
	_set_menu_focusable(true)
	_play_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if !event.is_action_pressed("ui_cancel"):
		return
	if Ui.is_overlay_open(_options):
		get_viewport().set_input_as_handled()
		_show_panel(false, "options")
	elif Ui.is_overlay_open(_howto):
		get_viewport().set_input_as_handled()
		_show_panel(false, "help")
