class_name FleetPicker
extends CanvasLayer

## Composition de la flotte (debut du step 2) : le parking offre 6
## emplacements (24 quarts, GlobalGame.FLEET_QUARTERS). On ajoute des
## vehicules (gros camion et camion = 1 place, voiture 1/2, scooter 1/4),
## capacite et agilite affichees, puis on valide : les vehicules sont gares
## dans l'allee centrale de l'entrepot.

signal confirmed(fleet: Array[String])

var fleet: Array[String] = []
# Nombre de colis a charger au quai (0 = inconnu) : compare a la capacite
var box_count := 0
var _column: VBoxContainer
var _gauge: Gauge
var _capacity_label: Label
var _add_buttons: Dictionary = {}
var _remove_button: Button
var _start_button: Button
var _closed := false


## Jauge des 6 emplacements : chaque quart occupe prend la couleur du
## vehicule qui l'occupe, les quarts libres restent sombres
class Gauge extends Control:
	var fleet: Array[String] = []

	func _draw() -> void:
		var cell := 10.0
		var x := 0.0
		for quarter in GlobalGame.FLEET_QUARTERS:
			var color := Color(0.14, 0.17, 0.3)
			var acc := 0
			for kind in fleet:
				var n: int = GlobalGame.VEHICLES[kind].quarters
				if quarter >= acc and quarter < acc + n:
					color = GlobalGame.VEHICLES[kind].color
				acc += n
			draw_rect(Rect2(Vector2(x, 0), Vector2(cell - 2, 14)), color)
			if quarter % 4 == 3:
				draw_rect(Rect2(Vector2(x + cell - 2, 0), Vector2(4, 14)), Color(0.03, 0.05, 0.14))
			x += cell


func _ready() -> void:
	layer = 16
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	_column = Ui.overlay_panel(root, "FLEET_TITLE", 320)

	_gauge = Gauge.new()
	_gauge.custom_minimum_size = Vector2(244, 14)
	_column.add_child(_gauge)

	_capacity_label = Ui.label("", 8, Ui.COLOR_DIM)
	_capacity_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_capacity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_column.add_child(_capacity_label)

	for kind in GlobalGame.VEHICLE_ORDER:
		var info: Dictionary = GlobalGame.VEHICLES[kind]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var button := Ui.small_button(info.name)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_add.bind(kind))
		row.add_child(button)
		_add_buttons[kind] = button
		var detail := Ui.label("FLEET_INFO", 8, Ui.COLOR_DIM)
		detail.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		detail.text = tr("FLEET_INFO_ONE" if info.capacity == 1 else "FLEET_INFO") % [info.capacity, info.agility]
		detail.custom_minimum_size = Vector2(110, 0)
		row.add_child(detail)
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
	_refresh()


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
	for kind in _add_buttons:
		var candidate := fleet.duplicate()
		candidate.append(kind)
		(_add_buttons[kind] as Button).disabled = !GlobalGame.fleet_fits(candidate)
	_remove_button.disabled = fleet.is_empty()
	_start_button.disabled = fleet.is_empty()


func _unhandled_input(event: InputEvent) -> void:
	if _closed:
		return
	if event.is_action_pressed("action") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		confirm()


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
