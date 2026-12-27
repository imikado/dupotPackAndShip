class_name ControlsTestArea
extends Node2D

## Petit bout d'entrepot de l'ecran TOUCHES : Gordon s'y deplace, prend des
## cartons sur une etagere qui ne se vide jamais, les pose, les ramasse, les
## lance (jauge en maintenant) dans un carton ou par terre, et dashe.
## Inactif (Gordon immobile) tant que TESTER n'est pas choisi.

const FLOOR_REACH := 16.0
const BOX_REACH := 26.0
const MAX_FLOOR_ITEMS := 12
const THROW_TIME := 0.35
const REFILL_DELAY := 0.6
const COLOR_FLOOR := Color(0.16, 0.15, 0.26)
const COLOR_VEIL := Color(0.02, 0.03, 0.10, 0.6)

var area: Rect2
var active := false

var _gordon: Gordon
var _shelf: Shelf
var _box: Sprite2D
var _box_count := 0
var _box_label: Label
var _world: Node2D
var _floor_items: Array[Sprite2D] = []
var _hint: Label
var _veil: ColorRect
var _veil_tween: Tween
var _feedback: Label
var _feedback_tween: Tween


func _init(rect: Rect2) -> void:
	area = rect


func _ready() -> void:
	_world = Node2D.new()
	_world.y_sort_enabled = true
	add_child(_world)

	var walk_top := area.position.y + 14
	_add_wall(Rect2(area.position.x, walk_top - 20, area.size.x, 20))
	_add_wall(Rect2(area.position.x, area.end.y, area.size.x, 20))
	_add_wall(Rect2(area.position.x - 20, walk_top - 20, 20, area.size.y + 40))
	_add_wall(Rect2(area.end.x, walk_top - 20, 20, area.size.y + 40))

	_shelf = Shelf.create()
	_shelf.position = Vector2(area.position.x + 130, area.end.y - 10)
	_world.add_child(_shelf)
	_shelf.set_slot(0, GlobalGame.PRODUCTS[0])
	_shelf.set_slot(1, GlobalGame.PRODUCTS[0])

	_box = Sprite2D.new()
	_box.texture = load("res://src/Actors/Props/Box/box.png")
	_box.hframes = 4
	_box.offset = Vector2(0, -12)
	_box.position = Vector2(area.end.x - 140, area.end.y - 18)
	_world.add_child(_box)
	_box_label = _label("", _box.position + Vector2(-20, -38), 40)
	_box_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_box_label.add_theme_color_override("font_color", Ui.COLOR_GOLD)

	_gordon = Gordon.create()
	_gordon.frozen = true
	_gordon.position = Vector2(area.get_center().x, area.end.y - 18)
	_gordon.throw_released.connect(_throw)
	_world.add_child(_gordon)

	# Zone voilee tant que TESTER n'est pas choisi, consigne en bas, sous Gordon
	_veil = ColorRect.new()
	_veil.color = COLOR_VEIL
	_veil.position = area.position
	_veil.size = area.size
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.z_index = 35
	add_child(_veil)
	_hint = _label("CONTROLS_TEST_HINT", Vector2(area.position.x, area.end.y - 18), area.size.x)
	_hint.add_theme_color_override("font_color", Ui.COLOR_TEXT)
	_feedback = _label("", Vector2(area.position.x, area.position.y + 1), area.size.x)
	_feedback.add_theme_color_override("font_color", Ui.COLOR_GOLD)


func _draw() -> void:
	draw_rect(area, COLOR_FLOOR)


func _label(text: String, pos: Vector2, width: float) -> Label:
	var label := Ui.label(text, 8)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 3)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = pos
	label.size = Vector2(width, 12)
	label.z_index = 40
	add_child(label)
	return label


func _add_wall(rect: Rect2) -> void:
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	body.add_child(shape)
	body.position = rect.get_center()
	add_child(body)


func set_active(enabled: bool) -> void:
	active = enabled
	if _veil_tween:
		_veil_tween.kill()
	_veil_tween = create_tween().set_parallel()
	for node in [_veil, _hint]:
		_veil_tween.tween_property(node, "modulate:a", 0.0 if enabled else 1.0, Ui.FADE_TIME * 1.5)
	_feedback.text = ""
	_gordon.frozen = !enabled
	if !enabled:
		_gordon.velocity = Vector2.ZERO


func _process(_delta: float) -> void:
	if !active:
		return
	if Input.is_action_just_pressed("action"):
		_interact()
		_show_feedback("CONTROL_ACTION")
	if Input.is_action_just_pressed("dash"):
		_show_feedback("CONTROL_DASH")
	if Input.is_action_just_pressed("throw") and _gordon.is_carrying():
		_show_feedback("CONTROL_THROW")


func _show_feedback(key: String) -> void:
	if _feedback_tween:
		_feedback_tween.kill()
	_feedback.text = key
	_feedback.modulate.a = 1.0
	_feedback_tween = create_tween()
	_feedback_tween.tween_interval(0.6)
	_feedback_tween.tween_property(_feedback, "modulate:a", 0.0, 0.3)


# Memes regles que l'entrepot : ramasser, prendre, ranger, mettre dans le carton, poser
func _interact() -> void:
	var feet := _gordon.position
	if !_gordon.is_carrying():
		var item := _floor_item_near(feet)
		if item:
			_floor_items.erase(item)
			_gordon.take(item.get_meta("product"))
			item.queue_free()
			GlobalAudio.play_sfx("pickup_key", 0.05)
			return
		if _shelf.can_reach(feet) and _shelf.get_full_slot() != -1:
			var slot := _shelf.get_full_slot()
			if randf() < 0.5 and _shelf.slots[1] != "":
				slot = 1
			var product := _shelf.take(slot)
			_gordon.take(product)
			_shelf.flash()
			GlobalAudio.play_sfx("pickup_key", 0.05, 0.0, 1.3)
			if _shelf.counts[slot] == 0:
				_refill_later(slot, product)
			return
		GlobalAudio.play_sfx("empty")
		return
	if feet.distance_to(_box.position) < BOX_REACH:
		_fill_box(_gordon.carried)
		_gordon.drop()
		return
	if _shelf.can_reach(feet):
		var slot := _shelf.get_slot_for(_gordon.carried)
		if slot != -1:
			_shelf.put(slot, _gordon.carried)
			_gordon.drop()
			GlobalAudio.play_sfx("action")
			return
	_drop_on_floor(_gordon.carried, _clamp(feet + _gordon.facing * 6.0))
	_gordon.drop()


# L'etagere ne se vide jamais : la tablette se regarnit aussitot
func _refill_later(slot: int, product: String) -> void:
	await get_tree().create_timer(REFILL_DELAY).timeout
	if is_instance_valid(_shelf) and _shelf.slots[slot] == "":
		_shelf.set_slot(slot, product, GlobalGame.SLOT_CAPACITY, true)


func _floor_item_near(feet: Vector2) -> Sprite2D:
	var best: Sprite2D = null
	var best_d := FLOOR_REACH
	for item in _floor_items:
		var d := item.position.distance_to(feet)
		if d < best_d:
			best = item
			best_d = d
	return best


func _clamp(pos: Vector2) -> Vector2:
	return Vector2(clampf(pos.x, area.position.x + 8, area.end.x - 8),
		clampf(pos.y, area.position.y + 16, area.end.y - 4))


func _drop_on_floor(product: String, pos: Vector2) -> void:
	var item := Sprite2D.new()
	item.texture = Ui.product_texture(product)
	item.offset = Vector2(0, -6)
	item.position = pos
	item.set_meta("product", product)
	_world.add_child(item)
	_floor_items.append(item)
	Ui.pop(item, 1.4)
	GlobalAudio.play_sfx("action", 0.05, -3.0, 0.8)
	# A l'infini, mais sans encombrer : le plus ancien disparait
	if _floor_items.size() > MAX_FLOOR_ITEMS:
		var oldest: Sprite2D = _floor_items.pop_front()
		var tween := oldest.create_tween()
		tween.tween_property(oldest, "modulate:a", 0.0, 0.3)
		tween.tween_callback(oldest.queue_free)


func _fill_box(product: String) -> void:
	_box_count += 1
	_box_label.text = "x%d" % _box_count
	Ui.pop(_box_label, 1.5)
	_box.frame = 1
	Ui.pop(_box, 1.2)
	GlobalAudio.play_sfx("pickup_life", 0.05)
	var icon := Sprite2D.new()
	icon.texture = Ui.product_texture(product)
	icon.position = _box.position + Vector2(0, -18)
	icon.z_index = 30
	add_child(icon)
	var tween := icon.create_tween()
	tween.tween_property(icon, "position:y", icon.position.y - 10, 0.3)
	tween.parallel().tween_property(icon, "modulate:a", 0.0, 0.3)
	tween.tween_callback(icon.queue_free)
	tween.tween_callback(func(): _box.frame = 0)


# Le produit vole en cloche : dans le carton, sur l'etagere ou par terre
func _throw(distance: float) -> void:
	if !active or !_gordon.is_carrying():
		return
	var product := _gordon.carried
	var start := _gordon.get_carry_position()
	var landing := _clamp(_gordon.position + _gordon.facing * distance)
	var catcher := ""
	var end := landing
	if landing.distance_to(_box.position) < BOX_REACH:
		catcher = "box"
		end = _box.position + Vector2(0, -8)
	elif _shelf.can_reach(landing) and _shelf.get_slot_for(product) != -1:
		catcher = "shelf"
		end = _shelf.position + Vector2(0, -24)
	_gordon.drop()
	GlobalAudio.play_sfx("ui_move", 0.1, 0.0, 1.3)

	var flying := Sprite2D.new()
	flying.texture = Ui.product_texture(product)
	flying.z_index = 25
	add_child(flying)
	var lift := 24.0 + distance * 0.15
	var target := end + (Vector2(0, -6) if catcher == "" else Vector2.ZERO)
	var arc := func(t: float) -> void:
		flying.position = start.lerp(target, t) + Vector2(0, -lift * 4.0 * t * (1.0 - t))
		flying.rotation = t * TAU
	var tween := flying.create_tween()
	tween.tween_method(arc, 0.0, 1.0, THROW_TIME * (0.7 + 0.3 * distance / Gordon.THROW_MIN))
	await tween.finished
	flying.queue_free()

	match catcher:
		"box":
			_fill_box(product)
		"shelf":
			var slot := _shelf.get_slot_for(product)
			if slot != -1:
				_shelf.put(slot, product)
				GlobalAudio.play_sfx("action")
			else:
				_drop_on_floor(product, _clamp(_shelf.position + Vector2(0, 8)))
		_:
			_drop_on_floor(product, landing)
