class_name FleetPicker
extends CanvasLayer

## Composition de la flotte (debut du step 2) : le parking offre 6
## emplacements (24 quarts, GlobalGame.FLEET_QUARTERS). On ajoute des
## vehicules (gros camion et camion = 1 place, voiture 1/2, scooter 1/4),
## barres de capacite / acceleration / vitesse / maniabilite et ligne
## d'atout affichees, prix d'une sortie et total du transport, puis on valide : les vehicules sont gares
## dans l'allee centrale de l'entrepot.

signal confirmed(fleet: Array[String])

# Colonnes des barres : cle de l'en-tete et caracteristique de VEHICLES
const STATS := [["STAT_CAPACITY", "capacity"], ["STAT_ACCEL", "accel"], ["STAT_SPEED", "top_speed"], ["STAT_HANDLING", "turn"]]
## Colonne d'une caracteristique, commune a l'en-tete et aux barres : plus
## large que le plus long des titres (40 px)
const STAT_WIDTH := 44.0
const NAME_WIDTH := 100.0
const PERK_WIDTH := 140.0
const PRICE_WIDTH := 30.0
const COLUMN_GAP := 4
## Six crans de 4 px espaces d'un px
const BARS_WIDTH := 29.0
const PANEL_WIDTH := 470.0
## Hauteur des boutons : agrandis au doigt
const BUTTON_HEIGHT := 15.0
const TOUCH_BUTTON_HEIGHT := 22.0
# Cinq vehicules (voiture electrique achetee) : sinon le panneau deborde
const TOUCH_BUTTON_HEIGHT_TIGHT := 18.0

var fleet: Array[String] = []
# Nombre de colis a charger au quai (0 = inconnu) : compare a la capacite
var box_count := 0
var _column: VBoxContainer
var _gauge: Gauge
var _capacity_label: Label
var _cost_label: Label
var _add_buttons: Dictionary = {}
var _remove_button: Button
var _start_button: Button
# En-tetes et barres, pour verifier leur alignement
var _titles: Array[Label] = []
var _bars: Array[StatBars] = []
var _closed := false


## Jauge des 6 emplacements : chaque quart occupe prend la couleur du
## vehicule qui l'occupe, les quarts libres restent sombres
class Gauge extends Control:
	var fleet: Array[String] = []

	func _draw() -> void:
		var cell := 10.0
		for quarter in GlobalGame.FLEET_QUARTERS:
			var color := Color(0.14, 0.17, 0.3)
			var acc := 0
			for kind in fleet:
				var n: int = GlobalGame.VEHICLES[kind].quarters
				if quarter >= acc and quarter < acc + n:
					color = GlobalGame.VEHICLES[kind].color
				acc += n
			draw_rect(Rect2(Vector2(quarter * cell, 0), Vector2(cell - 2, 14)), color)
		# Separateurs des emplacements apres toutes les cellules, sinon la
		# suivante en recouvre une partie
		for quarter in range(4, GlobalGame.FLEET_QUARTERS, 4):
			draw_rect(Rect2(Vector2(quarter * cell - 3, 0), Vector2(4, 14)), Color(0.03, 0.05, 0.14))


## Barres d'un vehicule : 6 crans par caracteristique, le meilleur est plein
class StatBars extends Control:
	var kind := ""

	func _draw() -> void:
		# Centrees dans la colonne, a la hauteur du texte de la rangee
		var x := floorf((STAT_WIDTH - BARS_WIDTH) / 2)
		var y := ceilf((size.y - 7) / 2)
		for stat in STATS:
			var best := 0.0
			for other in GlobalGame.VEHICLES.values():
				best = maxf(best, other[stat[1]])
			var filled := roundi(6.0 * GlobalGame.VEHICLES[kind][stat[1]] / best)
			for i in 6:
				var color: Color = GlobalGame.VEHICLES[kind].color if i < filled else Color(0.14, 0.17, 0.3)
				draw_rect(Rect2(x + i * 5, y, 4, 7), color)
			x += STAT_WIDTH


func _ready() -> void:
	layer = 16
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	_column = Ui.overlay_panel(root, "FLEET_TITLE", PANEL_WIDTH)

	_gauge = Gauge.new()
	_gauge.custom_minimum_size = Vector2(238, 14)
	_gauge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_column.add_child(_gauge)

	_capacity_label = Ui.label("", 8, Ui.COLOR_DIM)
	_capacity_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_capacity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_column.add_child(_capacity_label)

	_cost_label = Ui.label("", 8, Ui.COLOR_DIM)
	_cost_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_column.add_child(_cost_label)

	# En-tete et rangees ont la meme largeur, et chacune est centree : meme
	# marge des deux cotes. Pas de conteneur autour : Ui.show_overlay donne le
	# focus au premier bouton d'une rangee enfant de la colonne
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", COLUMN_GAP)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(NAME_WIDTH, 0)
	header.add_child(spacer)
	var titles := HBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	for stat in STATS:
		var title := Ui.label(stat[0], 8, Ui.COLOR_DIM)
		title.custom_minimum_size = Vector2(STAT_WIDTH, 0)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		titles.add_child(title)
		_titles.append(title)
	header.add_child(titles)
	for width: float in [PRICE_WIDTH, PERK_WIDTH]:
		var tail := Control.new()
		tail.custom_minimum_size = Vector2(width, 0)
		header.add_child(tail)
	header.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_column.add_child(header)

	for kind: String in GlobalGame.available_vehicles():
		var info: Dictionary = GlobalGame.VEHICLES[kind]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", COLUMN_GAP)
		var button := Ui.small_button(info.name)
		button.custom_minimum_size.x = NAME_WIDTH
		button.pressed.connect(_add.bind(kind))
		row.add_child(button)
		_add_buttons[kind] = button
		var bars := StatBars.new()
		bars.kind = kind
		bars.custom_minimum_size = Vector2(STAT_WIDTH * STATS.size(), 15)
		row.add_child(bars)
		_bars.append(bars)
		# Prix d'une sortie, en vert et marque ELEC pour l'electrique
		var price := Ui.label("", 8, Ui.COLOR_GREEN if info.electric else Ui.COLOR_GOLD)
		price.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		price.text = str(GlobalGame.scale_points(info.cost))
		price.custom_minimum_size = Vector2(PRICE_WIDTH, 0)
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(price)
		var perk := Ui.label(info.perk, 8, Ui.COLOR_TEXT)
		if info.electric:
			perk.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			perk.text = "%s - %s" % [tr("VEHICLE_ELECTRIC"), tr(info.perk)]
			perk.add_theme_color_override("font_color", Ui.COLOR_GREEN)
		perk.custom_minimum_size = Vector2(PERK_WIDTH, 0)
		row.add_child(perk)
		row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_column.add_child(row)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_remove_button = Ui.small_button("FLEET_REMOVE")
	_remove_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_remove_button.pressed.connect(_remove)
	row.add_child(_remove_button)
	_start_button = Ui.small_button("FLEET_START")
	_start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_button.pressed.connect(confirm)
	row.add_child(_start_button)
	_column.add_child(row)
	GlobalInput.touch_mode_changed.connect(_apply_button_height)
	_apply_button_height(GlobalInput.is_touch_mode())
	_refresh()


func _apply_button_height(touch: bool) -> void:
	var buttons: Array = _add_buttons.values() + [_remove_button, _start_button]
	var height := TOUCH_BUTTON_HEIGHT if _add_buttons.size() <= 4 else TOUCH_BUTTON_HEIGHT_TIGHT
	for button: Button in buttons:
		button.custom_minimum_size.y = height if touch else BUTTON_HEIGHT


func open() -> void:
	Ui.show_overlay(_column, true)


func _add(kind: String) -> void:
	var candidate := fleet.duplicate()
	candidate.append(kind)
	if !GlobalGame.fleet_fits(candidate):
		GlobalAudio.play_sfx("empty")
		Ui.pop(_gauge, 1.1, 0.2)
		return
	fleet = candidate
	GlobalAudio.play_sfx("pickup_key", 0.05)
	_refresh()


func _remove() -> void:
	if fleet.is_empty():
		GlobalAudio.play_sfx("empty")
		return
	fleet.pop_back()
	GlobalAudio.play_sfx("action", 0.0, -4.0)
	_refresh()


func _refresh() -> void:
	_gauge.fleet = fleet.duplicate()
	_gauge.queue_redraw()
	var capacity := GlobalGame.fleet_capacity(fleet)
	if box_count > 0:
		_capacity_label.text = tr("FLEET_TO_LOAD") % [box_count, capacity]
	else:
		_capacity_label.text = tr("FLEET_CAPACITY") % capacity
	# Capacite insuffisante : les colis en trop seront perdus au quai
	_capacity_label.add_theme_color_override("font_color", Ui.COLOR_RED if box_count > 0 and capacity < box_count else Ui.COLOR_DIM)
	_cost_label.text = tr("FLEET_COST") % GlobalGame.scale_points(GlobalGame.fleet_cost(fleet))
	for kind in _add_buttons:
		var candidate := fleet.duplicate()
		candidate.append(kind)
		(_add_buttons[kind] as Button).disabled = !GlobalGame.fleet_fits(candidate)
	_remove_button.disabled = fleet.is_empty()
	_start_button.disabled = fleet.is_empty()
	# Parking plein : le curseur va sur CHARGER
	if !fleet.is_empty() and _add_buttons.values().all(func(b: Button) -> bool: return b.disabled):
		if _start_button.is_inside_tree():
			_start_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if _closed:
		return
	# Espace et Entree sont aussi dans ui_accept : le bouton qui a le focus
	# les traite deja, les reprendre ici compterait l'appui deux fois
	if event.is_action("ui_accept"):
		return
	# action (E, bouton manette) = appuyer sur le bouton choisi, jamais
	# valider d'office : seul CHARGER valide la flotte
	if event.is_action_pressed("action"):
		get_viewport().set_input_as_handled()
		var focused := get_viewport().gui_get_focus_owner() as Button
		if focused != null and is_ancestor_of(focused) and !focused.disabled:
			focused.pressed.emit()


func confirm() -> void:
	if _closed or fleet.is_empty():
		return
	_closed = true
	GlobalAudio.play_sfx("action")
	Ui.show_overlay(_column, false)
	confirmed.emit(fleet.duplicate())
	var tween := create_tween()
	tween.tween_interval(Ui.FADE_TIME * 2.0)
	tween.tween_callback(queue_free)
