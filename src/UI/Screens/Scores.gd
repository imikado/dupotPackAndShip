extends Control

## Tableau des meilleurs scores : podium pour les 3 premiers, ligne de la
## derniere partie en surbrillance, lignes qui glissent une a une.

const COLOR_SILVER := Color(0.85, 0.87, 0.95)
const COLOR_BRONZE := Color(0.85, 0.55, 0.3)
const COLOR_ROW := Color(0.0196078, 0.0392157, 0.172549, 0.6)
const COLOR_ROW_ALT := Color(0.0980392, 0.105882, 0.317647, 0.6)
const COLOR_ROW_LAST := Color(0.360784, 0.380392, 0.835294, 0.55)
const COLOR_LOCKED := Color(0.45, 0.47, 0.68)
const PODIUM := [Ui.COLOR_GOLD, COLOR_SILVER, COLOR_BRONZE]

var _menu_button: Button
var _achievements_button: Button
var _achievements: VBoxContainer
var _table: VBoxContainer


func _ready() -> void:
	Ui.sky(self)
	var title := Ui.screen_title(self, "SCORES_TITLE")

	var panel := PanelContainer.new()
	panel.position = Vector2(60, 46)
	panel.custom_minimum_size = Vector2(360, 176)
	add_child(panel)
	_table = VBoxContainer.new()
	_table.add_theme_constant_override("separation", 1)
	panel.add_child(_table)

	var list := GlobalGame.get_high_scores()
	if list.is_empty():
		var empty := Ui.label("SCORES_EMPTY", 8, Ui.COLOR_DIM)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_table.add_child(empty)
	for i in list.size():
		_table.add_child(_row(i, list[i]))

	var buttons := Ui.button_row(self, ["SCORES_ACHIEVEMENTS", "BUTTON_MENU"], 230)
	_achievements_button = buttons[0]
	_achievements_button.pressed.connect(_show_achievements.bind(true))
	_menu_button = buttons[1]
	_menu_button.pressed.connect(_back)
	_build_achievements()
	_menu_button.grab_focus()

	GlobalAudio.play_music("menu")
	_animate(title)


func _row(rank: int, entry: Dictionary) -> Control:
	var is_last: bool = GlobalGame.run_id != "" and entry.get("run", "") == GlobalGame.run_id
	var style := StyleBoxFlat.new()
	style.anti_aliasing = false
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	style.bg_color = COLOR_ROW_ALT if rank % 2 == 1 else COLOR_ROW
	if is_last:
		style.bg_color = COLOR_ROW_LAST
		style.set_border_width_all(1)
		style.border_color = Ui.COLOR_GOLD

	var line := PanelContainer.new()
	line.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	line.add_child(row)

	var color: Color = PODIUM[rank] if rank < PODIUM.size() else (Ui.COLOR_GOLD if is_last else Ui.COLOR_TEXT)
	var rank_label := Ui.label(str(rank + 1), 8, color)
	rank_label.custom_minimum_size = Vector2(16, 0)
	row.add_child(rank_label)
	var date := Ui.label(str(entry.get("date", "")).substr(0, 10), 8, Ui.COLOR_DIM)
	date.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(date)
	# Conditions de la partie : un ancien score ne les a pas toutes
	if entry.has("difficulty"):
		var conditions: String = tr(GlobalGame.DIFFICULTY_NAMES[int(entry.difficulty)])
		if entry.has("minutes"):
			conditions += " " + tr("OPTIONS_MINUTES") % int(entry.minutes)
		row.add_child(Ui.label(conditions, 8, Ui.COLOR_DIM))
	var shipped := Ui.label(tr("SCORES_SHIPPED") % int(entry.get("shipped", 0)), 8, Ui.COLOR_DIM)
	row.add_child(shipped)
	var score := Ui.label(str(int(entry.score)), 8, color)
	score.custom_minimum_size = Vector2(40, 0)
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(score)
	return line


## Panneau des succes : case cochee et texte clair si obtenu, case vide et
## texte terne sinon
func _build_achievements() -> void:
	_achievements = Ui.overlay_panel(self, "ACH_TITLE", 300)
	# Bloc centre, lignes alignees a gauche pour que les cases se suivent
	var list := VBoxContainer.new()
	list.name = "List"
	list.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	list.add_theme_constant_override("separation", 2)
	for id: String in Contracts.ACHIEVEMENTS:
		list.add_child(_achievement_row(id, GlobalProgress.achievements.has(id)))
	_achievements.add_child(list)
	_achievements.add_theme_constant_override("separation", 2)
	var close := Ui.big_button("SCORES_BACK")
	close.pressed.connect(_show_achievements.bind(false))
	_achievements.add_child(close)


func _achievement_row(id: String, done: bool) -> Control:
	var row := HBoxContainer.new()
	row.name = id
	row.add_theme_constant_override("separation", 6)
	var mark := CheckMark.new()
	mark.name = "Mark"
	mark.checked = done
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(mark)
	var label := Ui.label("ACH_" + id.to_upper(), 8, Ui.COLOR_TEXT if done else COLOR_LOCKED)
	label.name = "Text"
	row.add_child(label)
	return row


func _show_achievements(show: bool) -> void:
	Ui.show_overlay(_achievements, show)
	for b: Button in [_achievements_button, _menu_button]:
		b.focus_mode = Control.FOCUS_NONE if show else Control.FOCUS_ALL
	if !show:
		_achievements_button.grab_focus()


func _animate(title: Label) -> void:
	var target_y := title.position.y
	title.position.y = target_y - 40
	var tween := create_tween()
	tween.tween_property(title, "position:y", target_y, 0.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	var delay := 0.15
	for line in _table.get_children():
		line.modulate.a = 0.0
		var t := create_tween()
		t.tween_property(line, "modulate:a", 1.0, 0.15).set_delay(delay)
		delay += 0.06


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if Ui.is_overlay_open(_achievements):
			_show_achievements(false)
		else:
			_back()


func _back() -> void:
	GlobalTransition.change_scene("res://src/UI/Screens/Menu.tscn")


## Case d'un succes, en pixels du jeu : coche doree si obtenu
class CheckMark extends Control:
	var checked := false

	func _init() -> void:
		custom_minimum_size = Vector2(9, 9)

	func _draw() -> void:
		var color: Color = Ui.COLOR_TEXT if checked else COLOR_LOCKED
		for rect in [Rect2(0, 0, 9, 1), Rect2(0, 8, 9, 1), Rect2(0, 1, 1, 7), Rect2(8, 1, 1, 7)]:
			draw_rect(rect, color)
		if checked:
			for point: Vector2 in [Vector2(2, 4), Vector2(3, 5), Vector2(4, 4), Vector2(5, 3), Vector2(6, 2)]:
				draw_rect(Rect2(point, Vector2(1, 2)), Ui.COLOR_GOLD)
