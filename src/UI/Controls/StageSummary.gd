class_name StageSummary
extends CanvasLayer

## Bilan anime de fin de stage : fond assombri, panneau titre, une ligne par
## valeur (CA commandes, CA en colis, CA en camion, CA livre, colis perdus)
## avec compteurs qui defilent, validation par la touche action ou le bouton
## CONTINUER (compatible tactile). Le minuteur du jeu est fige tant qu'il
## est ouvert (Warehouse coupe _playing).

signal confirmed
signal menu_requested

const COUNT_TIME := 0.6
const ROW_DELAY := 0.35
# Au-dela, les valeurs passent en petit : le panneau sortirait de l'ecran
const BIG_ROWS := 3

# Options a regler avant l'ajout a l'arbre : lignes de texte deja traduites,
# intitule du bouton principal, second bouton MENU
var notes: Array[String] = []
var confirm_key := "SUMMARY_CONTINUE"
var with_menu := false
# Delai apres l'ouverture pendant lequel le joueur ne peut pas valider (un
# appui martele ne passe pas le bilan)
var confirm_delay := 0.8

var _locked := false

var _menu_button: Button
var _title_key: String
var _rows: Array
var _column: VBoxContainer
var _value_labels: Array[Label] = []
var _button: Button
var _closed := false


## rows : [[cle_de_traduction_intitule, valeur_int], ...]
func _init(title_key: String, rows: Array) -> void:
	_title_key = title_key
	_rows = rows


func _ready() -> void:
	layer = 16
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	_column = Ui.overlay_panel(root, _title_key, 230)
	for row in _rows:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		var caption := Ui.label(row[0], 8, Ui.COLOR_DIM)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.add_child(caption)
		var value := Ui.label("0", 16 if _rows.size() <= BIG_ROWS else 8, Ui.COLOR_GOLD)
		value.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(value)
		_column.add_child(line)
		_value_labels.append(value)
	for note in notes:
		var text := Ui.label(note, 8, Ui.COLOR_TEXT)
		text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_column.add_child(text)
	_button = Ui.big_button(confirm_key)
	Ui.smooth_button(_button)
	_button.pressed.connect(_on_button.bind(confirm))
	_column.add_child(_button)
	if with_menu:
		_menu_button = Ui.big_button("BUTTON_MENU")
		_menu_button.pressed.connect(_on_button.bind(quit))
		_column.add_child(_menu_button)


## Ouvre le panneau et lance le defilement des compteurs
func open() -> void:
	Ui.show_overlay(_column, true)
	if confirm_delay > 0.0:
		_locked = true
		var wait := create_tween()
		wait.tween_interval(confirm_delay)
		wait.tween_callback(func(): _locked = false)
	for i in _rows.size():
		var label := _value_labels[i]
		var target := int(_rows[i][1])
		var tween := label.create_tween()
		tween.tween_interval(0.2 + ROW_DELAY * i)
		tween.tween_method(func(v: int): label.text = str(v), 0, target, COUNT_TIME)
		if target > 0:
			tween.parallel().tween_callback(GlobalAudio.play_sfx.bind("score_tick", 0.0, -6.0))


func _unhandled_input(event: InputEvent) -> void:
	if _closed:
		return
	if event.is_action_pressed("action") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_on_button(quit if _menu_button and _menu_button.has_focus() else confirm)


## Validation par le joueur (touche ou bouton), ignoree pendant confirm_delay
func _on_button(action: Callable) -> void:
	if !_locked:
		action.call()


func quit() -> void:
	if _closed:
		return
	_closed = true
	GlobalAudio.play_sfx("action")
	menu_requested.emit()


func confirm() -> void:
	if _closed:
		return
	_closed = true
	GlobalAudio.play_sfx("action")
	Ui.show_overlay(_column, false)
	confirmed.emit()
	var tween := create_tween()
	tween.tween_interval(Ui.FADE_TIME * 2.0)
	tween.tween_callback(queue_free)
