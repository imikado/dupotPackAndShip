extends Control

## Fin de partie, comme celle de Save The Sheep : le titre tombe et rebondit,
## le panneau apparait et le score defile, tampon RECORD si besoin.

const COUNT_TIME := 1.0
const BAR_TIME := 0.4
# 1 metre affiche = 16 pixels du jeu
const METER := 16.0
const BAR_SIZE := Vector2(200, 4)
# Les deux colonnes et le panneau du bas, centres a l'ecran
const COLUMN_WIDTH := 180.0
const COLUMN_GAP := 6
const BODY_WIDTH := COLUMN_WIDTH * 2 + COLUMN_GAP
const BODY_X := (Ui.SCREEN.x - BODY_WIDTH) / 2

var _title: Label
var _score_label: Label
var _record: Label
var _replay: Button
# Panneaux, reveles ensemble apres le titre
var _body: Control
var _bar_fill: ColorRect
var _bar_ratio := 0.0


func _ready() -> void:
	Ui.sky(self, false)
	var score := GlobalGame.score
	var list := GlobalGame.get_high_scores()
	var rank := GlobalGame.get_last_rank()
	# Le score vient d'etre enregistre : record s'il est seul en tete
	var is_record := rank == 1 and score > 0 and (list.size() < 2 or int(list[1].score) < score)

	_title = Ui.screen_title(self, "GAME_OVER", Ui.COLOR_RED)

	var gordon := AnimatedSprite2D.new()
	gordon.sprite_frames = Ui.gordon_frames()
	gordon.material = Ui.outline_material()
	gordon.scale = Vector2(2, 2)
	gordon.position = Vector2(28, 100)
	gordon.play("idle")
	add_child(gordon)

	_body = Control.new()
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)
	var columns := HBoxContainer.new()
	columns.position = Vector2(BODY_X, 43)
	columns.add_theme_constant_override("separation", COLUMN_GAP)
	_body.add_child(columns)
	_build_score(_add_grid(columns), score, is_record)
	_build_feats(_add_grid(columns))
	_build_goals()

	_record = Ui.title("GAMEOVER_RECORD", 8, Ui.COLOR_GOLD)
	_record.position = Vector2(396, 18)
	_record.rotation = 0.25
	_record.visible = false
	add_child(_record)

	var buttons := Ui.button_row(self, ["GAMEOVER_REPLAY", "MENU_SCORES", "BUTTON_MENU"], 228)
	_replay = buttons[0]
	_replay.pressed.connect(_replay_game)
	buttons[1].pressed.connect(func(): GlobalTransition.change_scene("res://src/UI/Screens/Scores.tscn"))
	buttons[2].pressed.connect(func(): GlobalTransition.change_scene("res://src/UI/Screens/Menu.tscn"))

	GlobalAudio.play_music("menu")
	_animate(score, is_record)


## Meilleur score du tableau avant la partie qui vient de finir
static func previous_best() -> int:
	for entry: Dictionary in GlobalGame.get_high_scores():
		if GlobalGame.run_id == "" or entry.get("run", "") != GlobalGame.run_id:
			return int(entry.score)
	return 0


## Article de la boutique le moins cher pas encore achete ; {} si tout l'est
static func next_item() -> Dictionary:
	var cheapest := {}
	for entry in ShopCatalog.ITEMS:
		if !GlobalProgress.is_unlocked(entry.id) and (cheapest.is_empty() or entry.price < cheapest.price):
			cheapest = entry
	return cheapest


## Gain de la partie : part du score et contrats reussis
static func run_earnings() -> int:
	var total := GlobalGame.last_earned
	if !GlobalGame.debug_run:
		for id in GlobalGame.contracts:
			if Contracts.is_done(id):
				total += int(Contracts.LIST[id].reward)
	return total


func _add_grid(parent: Control) -> GridContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(COLUMN_WIDTH, 0)
	parent.add_child(panel)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 0)
	panel.add_child(grid)
	return grid


func _build_score(grid: GridContainer, score: int, is_record: bool) -> void:
	_score_label = _add_row(grid, "GAMEOVER_SCORE", "0", Ui.COLOR_GOLD, 16)
	var best := _add_row(grid, "GAMEOVER_BEST", str(max(score, GlobalGame.get_best_score())), Ui.COLOR_TEXT)
	if is_record:
		best.add_theme_color_override("font_color", Ui.COLOR_GOLD)
	var previous := previous_best()
	if previous > score:
		_add_row(grid, "GAMEOVER_GAP", str(previous - score), Ui.COLOR_RED)
	elif previous == score and score > 0:
		_add_row(grid, "GAMEOVER_TIE", str(score), Ui.COLOR_GOLD)
	var rank := GlobalGame.get_last_rank()
	var rank_label := _add_row(grid, "GAMEOVER_RANK", "#%d" % rank if rank > 0 else "-", Ui.COLOR_TEXT)
	if rank > 0 and rank <= 3:
		rank_label.add_theme_color_override("font_color", Ui.COLOR_GOLD)


func _build_feats(grid: GridContainer) -> void:
	_add_row(grid, "GAMEOVER_SHIPPED", str(GlobalGame.shipped), Ui.COLOR_TEXT)
	_add_row(grid, "GAMEOVER_LEVEL", str(GlobalGame.get_level()), Ui.COLOR_TEXT)
	_add_row(grid, "GAMEOVER_COMBO", str(GlobalGame.best_combo), Ui.COLOR_TEXT)
	_add_row(grid, "GAMEOVER_THROW", "%d M" % roundi(GlobalGame.best_throw / METER), Ui.COLOR_TEXT)
	if GlobalGame.last_rescue > 0:
		_add_row(grid, "GAMEOVER_RESCUE", str(GlobalGame.last_rescue), Ui.COLOR_GREEN)
	_add_row(grid, "GAMEOVER_EARNED", str(run_earnings()), Ui.COLOR_GOLD)


# Sous les colonnes : barre vers le prochain achat et contrats reussis
func _build_goals() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(BODY_X, 138)
	panel.custom_minimum_size = Vector2(BODY_WIDTH, 0)
	_body.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 1)
	panel.add_child(column)

	var item := next_item()
	if item.is_empty():
		_add_line(column, tr("GAMEOVER_ALL_OWNED"), Ui.COLOR_GOLD)
	else:
		var wallet := mini(GlobalProgress.wallet, item.price)
		_add_line(column, "%s : %s  %d/%d" % [tr("GAMEOVER_NEXT"), tr(item.name), wallet, item.price], Ui.COLOR_TEXT)
		_bar_ratio = float(wallet) / float(item.price)
		var bar := ColorRect.new()
		bar.color = Ui.COLOR_OUTLINE
		bar.custom_minimum_size = BAR_SIZE
		bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(bar)
		_bar_fill = ColorRect.new()
		_bar_fill.color = Ui.COLOR_GOLD
		_bar_fill.size = Vector2(0, BAR_SIZE.y)
		bar.add_child(_bar_fill)

	var done := GlobalGame.contracts.filter(Contracts.is_done)
	_add_line(column, "%s %d/%d" % [tr("GAMEOVER_CONTRACTS"), done.size(), GlobalGame.contracts.size()], Ui.COLOR_DIM)
	for id: String in done:
		_add_line(column, Contracts.line(id), Ui.COLOR_GREEN)


func _add_line(column: VBoxContainer, text: String, color: Color) -> void:
	var label := Ui.label(text, 8, color)
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(label)


# La partie repart de zero avant de revenir a l'entrepot
func _replay_game() -> void:
	GlobalGame.reset_game()
	if GlobalGame.test_mode:
		return
	GlobalTransition.change_scene("res://src/Levels/Warehouse.tscn")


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
	_body.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_title, "position:y", target_y, 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_replay.grab_focus)
	tween.tween_property(_body, "modulate:a", 1.0, 0.2)
	tween.tween_method(_set_score, 0, score, COUNT_TIME)
	if is_record:
		tween.tween_callback(_show_record)
	if _bar_fill != null:
		tween.tween_property(_bar_fill, "size:x", round(BAR_SIZE.x * _bar_ratio), BAR_TIME)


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
