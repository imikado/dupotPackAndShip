class_name Contracts
extends RefCounted

## Contrats (3 petits objectifs par partie, payes au portefeuille) et succes
## durables. Les stages signalent des evenements nommes par `notify` ;
## l'avancement d'une partie est garde dans GlobalGame.

const COUNT := 3
## event : evenement suivi ; max : la valeur est un record (sinon un cumul).
## Tous sont faisables au niveau 1 ou 2.
const LIST := {
	"long_throws": {"event": "long_throw", "target": 5, "reward": 20},
	"combo6": {"event": "combo", "target": 6, "reward": 25, "max": true},
	"express3": {"event": "express", "target": 3, "reward": 15},
	"clean_round": {"event": "clean_round", "target": 1, "reward": 30},
	"one_quarter": {"event": "one_quarter", "target": 1, "reward": 30},
	"green_round": {"event": "green_round", "target": 1, "reward": 35},
	"golden3": {"event": "golden", "target": 3, "reward": 40},
	"intact": {"event": "intact_cycle", "target": 1, "reward": 25},
}
const ACHIEVEMENTS := ["first_delivery", "deliveries_100", "combo_10", "level_5",
		"green_round", "clean_round", "one_quarter", "all_contracts"]
const TOAST_GROUP := "contract_toast"
const TOAST_TIME := 2.5
# Hauteur reservee au cadre sous le panneau de pause
const PAUSE_SPACE := 52.0
# Largeur commune du panneau de pause et du cadre
const PAUSE_WIDTH := 240.0


static func draw(count := COUNT) -> Array[String]:
	var ids: Array[String] = []
	ids.assign(LIST.keys())
	ids.shuffle()
	return ids.slice(0, count)


static func progress(id: String) -> int:
	return GlobalGame.contract_progress.get(id, 0)


static func is_done(id: String) -> bool:
	return progress(id) >= int(LIST[id].target)


## Evenement de jeu : avance les contrats de la partie (recompense versee une
## fois, au moment de la reussite) et les succes. Partie debug : rien n'est
## verse ni enregistre.
static func notify(event: String, value := 1) -> void:
	for id in GlobalGame.contracts:
		var contract: Dictionary = LIST[id]
		if contract.event != event or is_done(id):
			continue
		var now := maxi(progress(id), value) if contract.get("max", false) else progress(id) + value
		GlobalGame.contract_progress[id] = mini(now, contract.target)
		if is_done(id) and !GlobalGame.debug_run:
			GlobalProgress.earn(contract.reward)
			_toast("%s +%d" % [_text("CONTRACT_DONE"), contract.reward], Ui.COLOR_GREEN)
	if !GlobalGame.debug_run:
		_check_achievements(event, value)


static func _check_achievements(event: String, value: int) -> void:
	match event:
		"delivery":
			_achieve("first_delivery")
			# Les livraisons de la partie ne rejoignent les statistiques qu'a la fin
			if GlobalProgress.stats.deliveries + GlobalGame.deliveries >= 100:
				_achieve("deliveries_100")
		"combo":
			if value >= 10:
				_achieve("combo_10")
		"level":
			if value >= 5:
				_achieve("level_5")
		"green_round", "clean_round", "one_quarter":
			_achieve(event)
	if GlobalGame.contracts.size() == COUNT and GlobalGame.contracts.all(is_done):
		_achieve("all_contracts")


static func _achieve(id: String) -> void:
	if GlobalProgress.add_achievement(id):
		_toast("%s : %s" % [_text("ACH_UNLOCKED"), _text("ACH_" + id.to_upper())], Ui.COLOR_GOLD)


static func _text(key: String) -> String:
	return String(TranslationServer.translate(key))


## Bandeau court en haut de l'ecran ; pose sur la racine pour survivre a un
## changement de scene
static func _toast(text: String, color: Color) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var row := tree.get_nodes_in_group(TOAST_GROUP).size()
	var layer := CanvasLayer.new()
	layer.layer = 25
	layer.add_to_group(TOAST_GROUP)
	var label := Ui.title(text, 8, color)
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = Vector2(0, 36 + 14 * row)
	label.size = Vector2(Ui.SCREEN.x, 12)
	layer.add_child(label)
	tree.root.add_child.call_deferred(layer)
	var end := func() -> void:
		var tween := layer.create_tween()
		tween.tween_interval(TOAST_TIME)
		tween.tween_property(label, "modulate:a", 0.0, 0.3)
		tween.tween_callback(layer.queue_free)
	layer.ready.connect(end)


## Ligne d'un contrat : nom, avancement, recompense
static func line(id: String) -> String:
	return "%s  %d/%d  +%d" % [_text("CONTRACT_" + id.to_upper()), progress(id),
			LIST[id].target, LIST[id].reward]


## Cadre des contrats de la partie, mis a jour a chaque affichage
class Board extends PanelContainer:
	var _column := VBoxContainer.new()

	func _init() -> void:
		name = "Contracts"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_column.add_theme_constant_override("separation", 0)
		add_child(_column)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_READY or (what == NOTIFICATION_VISIBILITY_CHANGED and is_node_ready()):
			if is_visible_in_tree():
				refresh()

	func refresh() -> void:
		for child in _column.get_children():
			_column.remove_child(child)
			child.queue_free()
		for id in GlobalGame.contracts:
			var label := Ui.label(Contracts.line(id), 8, Ui.COLOR_GREEN if Contracts.is_done(id) else Ui.COLOR_TEXT)
			label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_column.add_child(label)

	## Centre en largeur, bord bas a `bottom` pixels du bas de l'ecran
	func dock_bottom(bottom: float) -> void:
		anchor_left = 0.5
		anchor_right = 0.5
		anchor_top = 1.0
		anchor_bottom = 1.0
		grow_horizontal = Control.GROW_DIRECTION_BOTH
		grow_vertical = Control.GROW_DIRECTION_BEGIN
		offset_top = -bottom
		offset_bottom = -bottom


## Ajoute le cadre au bas d'une pause (colonne d'un overlay_panel)
static func add_to_pause(column: VBoxContainer) -> void:
	var board := Board.new()
	board.dock_bottom(3.0)
	board.custom_minimum_size.x = PAUSE_WIDTH
	var overlay: Control = column.get_meta("overlay")
	overlay.add_child(board)
	# Le panneau de la pause se centre au-dessus du cadre
	var panel: Control = overlay.get_meta("panel")
	panel.custom_minimum_size.x = PAUSE_WIDTH
	var center: Control = panel.get_parent()
	center.offset_bottom = -PAUSE_SPACE
