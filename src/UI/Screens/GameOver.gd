extends Control

## Fin de partie, comme celle de Save The Sheep : le titre tombe et rebondit,
## le panneau apparait et le score defile, tampon RECORD si besoin.

const COUNT_TIME := 1.0

var _title: Label
var _panel: PanelContainer
var _score_label: Label
var _record: Label
var _replay: Button


func _ready() -> void:
	Ui.sky(self, false)
	var score := GlobalGame.score
	var list := GlobalGame.get_high_scores()
	var rank := GlobalGame.get_last_rank()
	# Le score vient d'etre enregistre : record s'il est seul en tete
	var is_record := rank == 1 and score > 0 and (list.size() < 2 or int(list[1].score) < score)

	_title = Ui.title("GAME_OVER", 32, Ui.COLOR_RED)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.size = Vector2(480, 40)
	_title.position = Vector2(0, 12)
	add_child(_title)

	var gordon := AnimatedSprite2D.new()
	gordon.sprite_frames = Ui.gordon_frames()
	gordon.material = Ui.outline_material()
	gordon.scale = Vector2(3, 3)
	gordon.position = Vector2(70, 150)
	gordon.play("idle")
	add_child(gordon)

	_panel = PanelContainer.new()
	_panel.position = Vector2(140, 66)
	_panel.custom_minimum_size = Vector2(200, 0)
	add_child(_panel)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 4)
	_panel.add_child(grid)

	_score_label = _add_row(grid, "GAMEOVER_SCORE", "0", Ui.COLOR_GOLD, 16)
	var best := _add_row(grid, "GAMEOVER_BEST", str(max(score, GlobalGame.get_best_score())), Ui.COLOR_TEXT)
	if is_record:
		best.add_theme_color_override("font_color", Ui.COLOR_GOLD)
	_add_row(grid, "GAMEOVER_SHIPPED", str(GlobalGame.shipped), Ui.COLOR_TEXT)
	_add_row(grid, "GAMEOVER_LEVEL", str(GlobalGame.get_level()), Ui.COLOR_TEXT)
	var rank_label := _add_row(grid, "GAMEOVER_RANK", "#%d" % rank if rank > 0 else "-", Ui.COLOR_TEXT)
	if rank > 0 and rank <= 3:
		rank_label.add_theme_color_override("font_color", Ui.COLOR_GOLD)

	_record = Ui.title("GAMEOVER_RECORD", 16, Ui.COLOR_GOLD)
	_record.position = Vector2(346, 74)
	_record.rotation = 0.25
	_record.visible = false
	add_child(_record)

	var buttons := Ui.button_row(self, ["GAMEOVER_REPLAY", "MENU_SCORES", "BUTTON_MENU"], 228)
	_replay = buttons[0]
	_replay.pressed.connect(func(): GlobalTransition.change_scene("res://src/Levels/Warehouse.tscn"))
	buttons[1].pressed.connect(func(): GlobalTransition.change_scene("res://src/UI/Screens/Scores.tscn"))
	buttons[2].pressed.connect(func(): GlobalTransition.change_scene("res://src/UI/Screens/Menu.tscn"))

	GlobalAudio.play_music("menu")
	_animate(score, is_record)


func _add_row(grid: GridContainer, name: String, value: String, color: Color, size := 8) -> Label:
	var key := Ui.label(name, 8, Ui.COLOR_DIM)
	key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	grid.add_child(key)
	var val := Ui.label(value, size, color)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	grid.add_child(val)
	return val


# Le focus arrive apres le titre : une touche encore enfoncee ne passe pas l'ecran
func _animate(score: int, is_record: bool) -> void:
	var target_y := _title.position.y
	_title.position.y = target_y - 60
	_panel.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_title, "position:y", target_y, 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_replay.grab_focus)
	tween.tween_property(_panel, "modulate:a", 1.0, 0.2)
	tween.tween_method(_set_score, 0, score, COUNT_TIME)
	if is_record:
		tween.tween_callback(_show_record)


func _set_score(value: int) -> void:
	if _score_label.text != str(value):
		GlobalAudio.play_sfx("score_tick", 0.0, -8.0)
	_score_label.text = str(value)


func _show_record() -> void:
	_record.visible = true
	_record.pivot_offset = _record.size / 2
	Ui.pop(_record, 2.0, 0.25)
	GlobalAudio.play_sfx("level_complete")
	var pulse := _record.create_tween().set_loops()
	pulse.tween_interval(0.3)
	pulse.tween_property(_record, "scale", Vector2(1.1, 1.1), 0.3).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(_record, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_SINE)
