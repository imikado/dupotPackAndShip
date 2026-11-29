extends Node2D

## L'entrepot : Gordon prend les produits sur les etageres et remplit les
## cartons qui arrivent sur le tapis roulant avant la fin de leur minuteur.
## Regles reprises de GamePlay.java (Logistique en Folie).

const SCREEN := Vector2(480, 270)
const WALL_H := 40.0
const BELT_Y := 222.0
const BELT_H := 32.0
const BOX_Y := BELT_Y + 6.0
# Convoyeur a rouleaux : 6 places, remplies de droite a gauche ; Canon Rex
# debout sur la plaque du bout gauche tire chaque nouveau carton
const BOX_SPACING := 72.0
const BOX_FIRST_X := 440.0
const BELT_TILE := 16.0
# Cadres de belt.png : 0-3 rouleaux qui tournent, 4 plaque
const ROLLER_FRAMES := 4
const PLATE_FRAME := 4
const PLATE_TILES := 3
const CANON_POS := Vector2(16, 240)
# Carton tire a LAUNCH_SPEED, freine jusqu'a ROLL_SPEED (px/s) puis roule
# jusqu'au carton precedent ; les rouleaux dessous tournent a ROLLER_FPS
const LAUNCH_SPEED := 300.0
const ROLL_SPEED := 90.0
const ROLL_FRICTION := 260.0
const ROLLER_FPS := 14.0
const BOX_HALF_W := 12.0
# Gordon atteint un carton depuis cette bande au-dessus du tapis
const BOX_REACH_Y := 196.0
const BOX_REACH_X := 30.0
# Produits poses par terre : portee pour les ramasser, distance de lancer
const FLOOR_REACH := 16.0
const THROW_TIME := 0.35
const RESTOCK_DELAY := 0.5
# Allee du milieu, entre les deux rangees d'armoires : le T-Rex du reassort
const RESTOCK_LANE := 122.0

# Etageres : 3 colonnes de 2, chaque colonne garnie d'un produit au depart
const SHELF_COLUMNS := [80.0, 200.0, 320.0]
const SHELF_ROWS := [100.0, 180.0]
# Armoire du casque, vide jusqu'au niveau HEADPHONES_LEVEL
const RESERVED_SHELF_POS := Vector2(440, 100)
# Bonus et flaques : distance a laquelle Gordon les ramasse / y marche
const POWERUP_REACH := 12.0
# Musique plus rapide quand il ne reste qu'un coeur
const DANGER_TEMPO := 1.12
const COLOR_CAN := Color.WHITE
const COLOR_CANNOT := Color(1, 0.35, 0.35)

var _gordon: Gordon
var _world: Node2D
var _boxes_layer: Node2D
var _shelves: Array[Shelf] = []
var _headphones_shelf: Shelf
var _boxes: Array[Box] = []
var _marker: Sprite2D
var _camera: Camera2D
# Troncons de rouleaux (sans la plaque) et leur rotation (en cadres)
var _belt_sprites: Array[Sprite2D] = []
var _belt_phase: Array[float] = []
# Vitesse de chaque carton qui roule (carton -> px/s)
var _box_speed := {}
var _canon: CanonRex

var _spawn_timer := 1.0
var _order_number := 0
var _template_index := 0
var _floor_items: Array[FloorItem] = []
# Produits dont le reassort est en route
var _restocking := {}
var _level := 1
var _playing := false

# Serie de colis expedies sans en rater un (multiplicateur de points)
var _combo := 0
# Bonus au sol et evenements d'entrepot
var _floor_layer: Node2D
var _powerups: Array[PowerUp] = []
var _powerup_timer := GlobalGame.POWERUP_FIRST_DELAY
var _puddles: Array[Puddle] = []
# Mouton endormi dans une allee (evenement), un seul a la fois
var _sheep: Sheep = null
var _event_timer := 0.0
var _rush_time := 0.0
var _clock_time := 0.0
var _danger := false
# Bannieres en file : une a la fois
var _banner_queue: Array = []
var _banner_showing := false

# HUD
var _hearts: Array[TextureRect] = []
var _score_label: Label
var _level_label: Label
var _shipped_label: Label
var _combo_label: Label
var _bonus_label: Label
var _hint: Label
var _pause_layer: CanvasLayer
var _pause_panel: VBoxContainer
var _resume_button: Button

# Ecoute la touche pause meme quand l'arbre est en pause
class PauseListener extends Node:
	signal toggled

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("pause"):
			get_viewport().set_input_as_handled()
			toggled.emit()


# Produit pose ou lance par terre, a ramasser plus tard
class FloorItem extends Node2D:
	var product := ""
	var icon: Sprite2D

	func _init(p: String) -> void:
		product = p
		icon = Sprite2D.new()
		icon.texture = Ui.product_texture(p)
		icon.position = Vector2(0, -6)
		add_child(icon)

	func _draw() -> void:
		Ui.draw_pixel_ellipse(self, Vector2(0, -1), 6.0, 2.5, Color(0, 0, 0, 0.35))


var _heart_full: Texture2D = preload("res://src/UI/Hud/heart-full.png")
var _heart_empty: Texture2D = preload("res://src/UI/Hud/heart-empty.png")


func _ready() -> void:
	GlobalGame.reset_game()
	_level = GlobalGame.get_level()
	_build_room()
	_build_belt()
	_build_world()
	_build_hud()
	_build_pause()
	# Joystick et boutons a l'ecran en mode tactile
	add_child(TouchControls.new())
	GlobalAudio.play_music("level")
	_start()


# --- construction ---------------------------------------------------------------

func _tiled(path: String, rect: Rect2) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = load(path)
	tr.stretch_mode = TextureRect.STRETCH_TILE
	tr.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	tr.position = rect.position
	tr.size = rect.size
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tr)
	return tr


# Degrade sombre vertical (vers le bas si down, sinon vers le haut)
func _shade(rect: Rect2, alpha: float, down: bool) -> void:
	var tint := Color(0.02, 0.03, 0.1)
	var tr := TextureRect.new()
	tr.texture = Ui.pixel_gradient(rect.size, Color(tint, alpha if down else 0.0), Color(tint, 0.0 if down else alpha))
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.position = rect.position
	tr.size = rect.size
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tr)


func _build_room() -> void:
	_camera = Camera2D.new()
	# Interpolation physique du projet : la camera suit en mode physique
	_camera.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	_camera.position = SCREEN / 2
	add_child(_camera)

	_tiled("res://src/Levels/Warehouse/floor.png", Rect2(0, WALL_H, SCREEN.x, SCREEN.y - WALL_H))
	_tiled("res://src/Levels/Warehouse/wall.png", Rect2(0, 0, SCREEN.x, WALL_H))
	_tiled("res://src/Levels/Warehouse/hazard.png", Rect2(0, BELT_Y - 4, SCREEN.x, 4))
	# Ombre du mur sur le haut du sol, et du rebord du tapis
	_shade(Rect2(0, WALL_H, SCREEN.x, 10), 0.45, true)
	_shade(Rect2(0, BELT_Y - 10, SCREEN.x, 6), 0.25, false)

	# Murs invisibles autour de la zone de marche
	var bounds := StaticBody2D.new()
	add_child(bounds)
	for r in [
		Rect2(-20, 0, SCREEN.x + 40, WALL_H + 4),           # mur du fond
		Rect2(-20, BELT_Y - 2, SCREEN.x + 40, 60),          # tapis
		Rect2(-20, CANON_POS.y - 40, 62, 60),              # Canon Rex
		Rect2(-20, 0, 22, SCREEN.y),                        # gauche
		Rect2(SCREEN.x - 2, 0, 22, SCREEN.y),               # droite
	]:
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = r.size
		shape.shape = rect
		shape.position = r.position + r.size / 2
		bounds.add_child(shape)


func _build_belt() -> void:
	var tex: Texture2D = load("res://src/Levels/Warehouse/belt.png")
	var x := 0.0
	while x < SCREEN.x:
		var s := Sprite2D.new()
		s.texture = tex
		s.hframes = ROLLER_FRAMES + 1
		s.centered = false
		s.position = Vector2(x, BELT_Y)
		add_child(s)
		if x < PLATE_TILES * BELT_TILE:
			s.frame = PLATE_FRAME
		else:
			_belt_sprites.append(s)
			_belt_phase.append(0.0)
		x += BELT_TILE
	_boxes_layer = Node2D.new()
	_boxes_layer.z_index = 5
	# les cartons avancent dans _process, au meme rythme que les rouleaux :
	# sans interpolation (sinon ils ont une image de retard)
	_boxes_layer.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_boxes_layer)
	_canon = CanonRex.new()
	_canon.position = CANON_POS
	_boxes_layer.add_child(_canon)


func _build_world() -> void:
	_floor_layer = Node2D.new()
	add_child(_floor_layer)
	_world = Node2D.new()
	_world.y_sort_enabled = true
	add_child(_world)

	for row in SHELF_ROWS:
		for column in SHELF_COLUMNS.size():
			var product: String = GlobalGame.PRODUCTS[column]
			var shelf := Shelf.new()
			shelf.position = Vector2(SHELF_COLUMNS[column], row)
			_world.add_child(shelf)
			var top: bool = row == SHELF_ROWS[0]
			shelf.set_slot(0, product, GlobalGame.STOCK_TOP if top else GlobalGame.STOCK_BOTTOM)
			_shelves.append(shelf)

	_headphones_shelf = Shelf.new()
	_headphones_shelf.reserved = GlobalGame.HEADPHONES
	_headphones_shelf.capacity = GlobalGame.HEADPHONES_CAPACITY
	_headphones_shelf.position = RESERVED_SHELF_POS
	_world.add_child(_headphones_shelf)
	_shelves.append(_headphones_shelf)

	_gordon = Gordon.new()
	_gordon.position = Vector2(240, 140)
	_gordon.throw_released.connect(_throw)
	_world.add_child(_gordon)

	_marker = Sprite2D.new()
	_marker.texture = load("res://src/Levels/Warehouse/arrow.png")
	_marker.z_index = 20
	_marker.visible = false
	add_child(_marker)
	var bob := _marker.create_tween().set_loops()
	bob.tween_property(_marker, "offset:y", -2.0, 0.25).set_trans(Tween.TRANS_SINE)
	bob.tween_property(_marker, "offset:y", 1.0, 0.25).set_trans(Tween.TRANS_SINE)


func _hud_panel(parent: Control, pos: Vector2) -> HBoxContainer:
	var panel := PanelContainer.new()
	panel.position = pos
	parent.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(row)
	return row


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	# Vies, comme la jauge de Gordon dans Save The Sheep
	var lives := _hud_panel(root, Vector2(4, 4))
	var portrait := TextureRect.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = load("res://src/Actors/Players/Gordon/Player-idle.png")
	atlas.region = Rect2(8, 2, 18, 16)
	portrait.texture = atlas
	lives.add_child(portrait)
	for i in GlobalGame.START_LIVES:
		var heart := TextureRect.new()
		heart.texture = _heart_full
		heart.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		heart.pivot_offset = Vector2(5, 5)
		lives.add_child(heart)
		_hearts.append(heart)

	# Score au centre
	var score_row := _hud_panel(root, Vector2(0, 4))
	score_row.custom_minimum_size = Vector2(80, 0)
	_score_label = Ui.label("0", 16, Ui.COLOR_GOLD)
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_row.add_child(_score_label)
	var score_panel := score_row.get_parent() as Control
	score_panel.position.x = (SCREEN.x - 92) / 2
	score_panel.custom_minimum_size = Vector2(92, 0)

	_combo_label = Ui.title("", 8, Ui.COLOR_GOLD)
	_combo_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo_label.size = Vector2(120, 12)
	_combo_label.position = Vector2((SCREEN.x - 120) / 2, 36)
	_combo_label.pivot_offset = Vector2(60, 6)
	root.add_child(_combo_label)

	_bonus_label = Ui.label("", 8, Ui.COLOR_TEXT)
	_bonus_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_bonus_label.add_theme_color_override("font_shadow_color", Ui.COLOR_DARK)
	_bonus_label.position = Vector2(6, 30)
	root.add_child(_bonus_label)

	# Niveau et colis expedies a droite
	var info := _hud_panel(root, Vector2(0, 4))
	info.add_child(Ui.label("HUD_LEVEL", 8, Ui.COLOR_DIM))
	_level_label = Ui.label("1", 8, Ui.COLOR_GOLD)
	# Le 1 de Pixeled est un simple trait : on lui garde de la place
	_level_label.custom_minimum_size = Vector2(10, 0)
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_child(_level_label)
	var box_icon := TextureRect.new()
	var box_atlas := AtlasTexture.new()
	box_atlas.atlas = load("res://src/Actors/Props/Box/box.png")
	box_atlas.region = Rect2(48, 2, 24, 22)
	box_icon.texture = box_atlas
	box_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	info.add_child(box_icon)
	_shipped_label = Ui.label("0", 8, Ui.COLOR_TEXT)
	_shipped_label.custom_minimum_size = Vector2(18, 0)
	info.add_child(_shipped_label)
	var info_panel := info.get_parent() as Control
	info_panel.custom_minimum_size = Vector2(112, 0)
	info_panel.position.x = SCREEN.x - 112 - 4

	_hint = Ui.label(GlobalInput.hint_text(), 8, Ui.COLOR_TEXT)
	_hint.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_hint.add_theme_color_override("font_shadow_color", Ui.COLOR_DARK)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.size = Vector2(SCREEN.x, 12)
	_hint.position = Vector2(0, SCREEN.y - 14)
	root.add_child(_hint)

	_refresh_hud()


func _build_pause() -> void:
	_pause_layer = CanvasLayer.new()
	_pause_layer.layer = 20
	_pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_pause_layer)
	var listener := PauseListener.new()
	listener.toggled.connect(_on_pause_toggled)
	add_child(listener)

	var root := Control.new()
	root.size = SCREEN
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_layer.add_child(root)
	_pause_panel = Ui.overlay_panel(root, "PAUSE_TITLE", 180)
	_resume_button = Ui.big_button("PAUSE_RESUME")
	_resume_button.pressed.connect(_set_paused.bind(false))
	_pause_panel.add_child(_resume_button)
	var menu := Ui.big_button("BUTTON_MENU")
	menu.pressed.connect(func(): GlobalTransition.change_scene("res://src/UI/Screens/Menu.tscn"))
	_pause_panel.add_child(menu)
	var version := Ui.label(Ui.version_text(), 8, Ui.COLOR_DIM)
	version.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_panel.add_child(version)


# --- deroulement ------------------------------------------------------------------

func _start() -> void:
	_banner("GAME_START", "GAME_START_SUB", Ui.COLOR_GOLD)
	await get_tree().create_timer(0.6).timeout
	_playing = true
	_event_timer = randf_range(GlobalGame.EVENT_INTERVAL.x, GlobalGame.EVENT_INTERVAL.y)
	var tween := create_tween()
	tween.tween_interval(7.0)
	tween.tween_property(_hint, "modulate:a", 0.0, 0.6)


func _process(delta: float) -> void:
	_move_boxes(delta)
	if !_playing:
		_marker.visible = false
		return

	# Commandes echelonnees (GlobalGame.get_order_delay), s'il reste une
	# place sur le tapis ; sinon on reessaie un peu plus tard
	_spawn_timer -= delta
	if _waiting_boxes() == 0:
		_spawn_timer = minf(_spawn_timer, GlobalGame.EMPTY_BELT_DELAY)
	if _spawn_timer <= 0.0:
		if _boxes.size() < GlobalGame.BELT_SLOTS:
			var items := _spawn_order()
			_spawn_timer = GlobalGame.get_order_delay(_level, _waiting_boxes() - 1, items.size())
		else:
			_spawn_timer = 2.0

	_rush_time = maxf(0.0, _rush_time - delta)
	_clock_time = maxf(0.0, _clock_time - delta)
	# Horloge : minuteurs geles ; rush : ils filent plus vite
	var speed := 0.0 if _clock_time > 0.0 else (GlobalGame.RUSH_FACTOR if _rush_time > 0.0 else 1.0)
	for box in _boxes.duplicate():
		if box.tick(delta, speed):
			_fail_order(box)
			if !_playing:
				return

	_update_powerups(delta)
	_update_events(delta)
	_update_bonus_hud()
	_update_marker()


func _unhandled_input(event: InputEvent) -> void:
	if !_playing or get_tree().paused:
		return
	if event.is_action_pressed("action"):
		get_viewport().set_input_as_handled()
		_interact()


func _on_pause_toggled() -> void:
	if _playing or get_tree().paused:
		_set_paused(!get_tree().paused)


func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	Ui.show_overlay(_pause_panel, paused)
	GlobalAudio.duck_music(paused)
	GlobalAudio.play_sfx("pause")


func _waiting_boxes() -> int:
	return _boxes.filter(func(b: Box): return b.state == Box.State.WAITING).size()


func _spawn_order() -> Array:
	_order_number += 1
	var items := GlobalGame.get_order_template(_level, _template_index)
	_template_index += 1
	var kind := GlobalGame.roll_order_kind(_level)
	if kind == GlobalGame.OrderKind.GIANT:
		if GlobalGame.products_for_level(_level).size() >= 4:
			items = GlobalGame.giant_items()
		else:
			kind = GlobalGame.OrderKind.NORMAL
	var box := Box.new()
	box.setup(items, _order_number, kind)
	_launch_box(box)
	_boxes.append(box)
	if kind != GlobalGame.OrderKind.NORMAL:
		var announce: String = {
			GlobalGame.OrderKind.GOLD: "GAME_ORDER_GOLD",
			GlobalGame.OrderKind.FRAGILE: "GAME_ORDER_FRAGILE",
			GlobalGame.OrderKind.GIANT: "GAME_ORDER_GIANT",
		}[kind]
		_announce_later(announce, kind == GlobalGame.OrderKind.GOLD)
	return items


# Annonce d'un carton special, une fois entre sur l'ecran
func _announce_later(text: String, gold: bool) -> void:
	await get_tree().create_timer(0.5, false).timeout
	if !_playing:
		return
	_float_text(text, Vector2(SCREEN.x / 2, BELT_Y - 30), Ui.COLOR_GOLD if gold else Ui.COLOR_TEXT)
	if gold:
		GlobalAudio.play_sfx("pickup_life", 0.0, -4.0, 1.4)


# Les cartons roulent jusqu'a leur place (contre le carton precedent) ; seuls
# les rouleaux sous un carton en mouvement tournent (isBeltRunning du jeu Java)
func _move_boxes(delta: float) -> void:
	var spinning: Array[bool] = []
	spinning.resize(_belt_sprites.size())
	for i in _boxes.size():
		var box := _boxes[i]
		var target := BOX_FIRST_X - i * BOX_SPACING
		if box.position.x >= target:
			box.arrived = true
			continue
		box.arrived = false
		if !box.visible:
			continue  # encore dans le canon
		var v: float = maxf(ROLL_SPEED, _box_speed.get(box, ROLL_SPEED) - ROLL_FRICTION * delta)
		_box_speed[box] = v
		box.position.x = minf(target, box.position.x + v * delta)
		for t in _belt_sprites.size():
			var tx := _belt_sprites[t].position.x
			if tx < box.position.x + BOX_HALF_W and tx + BELT_TILE > box.position.x - BOX_HALF_W:
				spinning[t] = true
		if box.position.x >= target:
			box.arrived = true
			_box_speed.erase(box)
			# toc contre le carton de devant (ou la butee)
			Ui.pop(box, 1.1, 0.12)
			GlobalAudio.play_sfx("tick", 0.1, -10.0, 0.8)
	for t in _belt_sprites.size():
		if spinning[t]:
			_belt_phase[t] = fmod(_belt_phase[t] + ROLLER_FPS * delta, ROLLER_FRAMES)
			_belt_sprites[t].frame = int(_belt_phase[t])


# --- interactions -----------------------------------------------------------------

func _find_target() -> Object:
	var feet := _gordon.position
	# Une main libre : on ramasse d'abord ce qui traine par terre
	if _gordon.can_take():
		var item := _floor_item_near(feet)
		if item:
			return item
	if feet.y >= BOX_REACH_Y:
		var best: Box = null
		var best_dx := BOX_REACH_X
		for box in _boxes:
			var dx: float = abs(box.position.x - feet.x)
			if box.state == Box.State.WAITING and dx < best_dx:
				best = box
				best_dx = dx
		if best:
			return best
	for shelf in _shelves:
		if shelf.can_reach(feet):
			return shelf
	return null


func _floor_item_near(feet: Vector2) -> FloorItem:
	var best: FloorItem = null
	var best_d := FLOOR_REACH
	for item in _floor_items:
		var d := item.position.distance_to(feet)
		if d < best_d:
			best = item
			best_d = d
	return best


func _update_marker() -> void:
	var target := _find_target()
	var can := target != null and _can_interact(target)
	for box in _boxes:
		box.set_highlight(box == target, can)
	# Au bord du tapis Gordon cache le haut des cartons : c'est la bulle du
	# carton vise qui s'allume, la fleche ne sert qu'aux etageres
	_marker.visible = target is Shelf or target is FloorItem
	if target is Shelf:
		_marker.position = target.get_marker_position()
		_marker.modulate = COLOR_CAN if can else COLOR_CANNOT
	elif target is FloorItem:
		_marker.position = (target as FloorItem).position + Vector2(0, -20)
		_marker.modulate = COLOR_CAN


# Fleche jaune si l'action est possible, rouge sinon (comme dans le jeu Java)
func _can_interact(target: Object) -> bool:
	if target is Shelf:
		var shelf: Shelf = target
		if shelf.broken:
			return false
		if _gordon.can_take() and shelf.get_full_slot() != -1:
			return true
		return _gordon.is_carrying() and shelf.get_slot_for(_gordon.carried) != -1
	if target is FloorItem:
		return _gordon.can_take()
	if target is Box:
		return _gordon.is_carrying() and (target as Box).accepts(_gordon.carried)
	return false


func _interact() -> void:
	var target := _find_target()
	if target is Shelf:
		_use_shelf(target)
	elif target is Box:
		_use_box(target)
	elif target is FloorItem:
		_pick_up(target)
	elif _gordon.is_carrying():
		# Rien a cote : Gordon pose son produit par terre
		_drop_on_floor(_gordon.position + _gordon.facing * 6.0)


func _use_shelf(shelf: Shelf) -> void:
	var tip := shelf.position + Vector2(0, -58)
	if shelf.broken:
		_refuse("GAME_SHELF_BROKEN", tip)
		shelf.shake()
		return
	if !_gordon.is_carrying():
		var slot := shelf.get_full_slot()
		if slot == -1:
			_refuse("GAME_EMPTY_SHELF", tip)
			shelf.shake()
			return
		var product := shelf.take(slot)
		_gordon.take(product)
		shelf.flash()
		GlobalAudio.play_sfx("pickup_key", 0.05)
		_check_restock(product)
	else:
		# Les mains pleines : Gordon range son produit s'il y a de la place
		var slot := shelf.get_slot_for(_gordon.carried)
		if slot == -1:
			_refuse("GAME_NO_ROOM", tip)
			shelf.shake()
			return
		shelf.put(slot, _gordon.carried)
		_gordon.drop()
		GlobalAudio.play_sfx("action")


func _use_box(box: Box) -> void:
	var tip := box.position + Vector2(0, -56)
	if !_gordon.is_carrying():
		_refuse("GAME_NO_PRODUCT", tip)
		box.reject()
		return
	if !box.accepts(_gordon.carried):
		_refuse("GAME_WRONG_ORDER", tip)
		box.reject()
		return

	var product := _gordon.carried
	_gordon.drop()
	_fill_box(box, product)


func _fill_box(box: Box, product: String) -> void:
	if box.add(product):
		_ship_order(box)
	else:
		GlobalAudio.play_sfx("pickup_key", 0.05, 0.0, 1.3)


func _pick_up(item: FloorItem) -> void:
	_floor_items.erase(item)
	_gordon.take(item.product)
	item.queue_free()
	GlobalAudio.play_sfx("pickup_key", 0.05)


func _clamp_to_floor(pos: Vector2) -> Vector2:
	return Vector2(clamp(pos.x, 10.0, SCREEN.x - 10.0), clamp(pos.y, WALL_H + 10.0, BELT_Y - 6.0))


func _drop_on_floor(pos: Vector2) -> void:
	var product := _gordon.carried
	_gordon.drop()
	_spawn_floor_item(product, pos)


func _spawn_floor_item(product: String, pos: Vector2) -> void:
	var item := FloorItem.new(product)
	item.position = _clamp_to_floor(pos)
	_world.add_child(item)
	_floor_items.append(item)
	Ui.pop(item.icon, 1.4)
	GlobalAudio.play_sfx("action", 0.05, -3.0, 0.8)


# Lancer devant soi (plus loin si la touche a ete maintenue) : dans un carton
# s'il tombe sur le tapis, sur une etagere s'il y a de la place, sinon par terre
func _throw(distance: float) -> void:
	if !_playing or get_tree().paused or !_gordon.is_carrying():
		return
	var product := _gordon.carried
	var start := _gordon.get_carry_position()
	var landing := _gordon.position + _gordon.facing * distance
	var catcher: Object = null

	if landing.y >= BELT_Y - 8.0:
		var best_dx := BOX_REACH_X
		for box in _boxes:
			var dx: float = abs(box.position.x - landing.x)
			if box.accepts(product) and dx < best_dx:
				catcher = box
				best_dx = dx
	if catcher == null:
		for shelf in _shelves:
			if shelf.can_reach(landing) and abs(landing.y - shelf.position.y) < 24.0:
				if !shelf.broken and shelf.get_slot_for(product) != -1:
					catcher = shelf
				else:
					landing.y = shelf.position.y + 6.0
				break

	_gordon.drop()
	GlobalAudio.play_sfx("ui_move", 0.1, 0.0, 1.3)
	var end := _clamp_to_floor(landing)
	if catcher is Box:
		end = (catcher as Box).position + Vector2(0, -8)
	elif catcher is Shelf:
		end = (catcher as Shelf).position + Vector2(0, -24)

	# Le produit vole en cloche jusqu'a sa destination
	var flying := Sprite2D.new()
	flying.texture = Ui.product_texture(product)
	flying.z_index = 25
	flying.position = start
	add_child(flying)
	var lift := 24.0 + distance * 0.15
	var target_icon := end + (Vector2(0, -6) if catcher == null else Vector2.ZERO)
	var arc := func(t: float) -> void:
		flying.position = start.lerp(target_icon, t) + Vector2(0, -lift * 4.0 * t * (1.0 - t))
		flying.rotation = t * TAU
	var tween := flying.create_tween()
	tween.tween_method(arc, 0.0, 1.0, THROW_TIME * (0.7 + 0.3 * distance / Gordon.THROW_MIN))
	await tween.finished
	flying.queue_free()
	if !_playing:
		return

	if catcher is Box and (catcher as Box).accepts(product):
		var box: Box = catcher
		# Carton fragile : un produit lance s'y brise
		if !box.accepts_throw(product):
			box.crack()
			_refuse("GAME_BROKEN", box.position + Vector2(0, -56))
			_shake_camera(2.0)
			_check_restock(product)
			return
		_fill_box(box, product)
		return
	if catcher is Shelf:
		var slot := (catcher as Shelf).get_slot_for(product)
		if slot != -1 and !(catcher as Shelf).broken:
			(catcher as Shelf).put(slot, product)
			GlobalAudio.play_sfx("action")
			return
	# Plus de place a l'arrivee : le produit retombe par terre a cote
	var pos := end
	if catcher is Shelf:
		pos = (catcher as Shelf).position + Vector2(0, 8)
	elif catcher is Box:
		pos = _clamp_to_floor(landing)
	_spawn_floor_item(product, pos)


func _refuse(text: String, pos: Vector2) -> void:
	GlobalAudio.play_sfx("empty")
	_float_text(text, pos, Ui.COLOR_RED)


# Quand plus aucune tablette ne porte un produit, le T-Rex en rapporte : il
# traverse l'allee du milieu et lance les cartons dans des armoires vides prises
# au hasard (gardees pour ce produit pendant le trajet : Shelf.incoming)
func _check_restock(product: String) -> void:
	if _restocking.get(product, false):
		return
	for shelf in _shelves:
		if shelf.count_of(product) > 0:
			return
	_restocking[product] = true
	await get_tree().create_timer(RESTOCK_DELAY, false).timeout
	if !_playing:
		_restocking[product] = false
		return
	# armoire -> nombre de cartons
	var plan := {}
	# Produit a armoire reservee : il revient dans son armoire, remplie
	for shelf in _shelves:
		if shelf.reserved == product:
			plan[shelf] = shelf.capacity * shelf.slots.size()
	# Comme au depart : 2 cartons dans une armoire vide du bas, 1 dans une du
	# haut, au hasard (une armoire ne porte qu'un produit ; rangee pleine :
	# n'importe quelle armoire vide)
	if plan.is_empty():
		for part in [[SHELF_ROWS[1], GlobalGame.STOCK_BOTTOM], [SHELF_ROWS[0], GlobalGame.STOCK_TOP]]:
			var empty_row: Array[Shelf] = []
			var empty_any: Array[Shelf] = []
			for shelf in _shelves:
				if shelf.broken or !shelf.allows(product) or shelf.get_product() != "" or plan.has(shelf):
					continue
				empty_any.append(shelf)
				if is_equal_approx(shelf.position.y, part[0]):
					empty_row.append(shelf)
			var choices: Array[Shelf] = empty_row if !empty_row.is_empty() else empty_any
			if !choices.is_empty():
				plan[choices.pick_random()] = part[1]
	# Plus aucune armoire vide : le produit remplacera le contenu d'une armoire
	if plan.is_empty():
		var any := _shelves.filter(func(s: Shelf): return !s.broken and s.allows(product) and s.incoming == "")
		if any.is_empty():
			_restocking[product] = false
			return
		plan[any.pick_random()] = GlobalGame.STOCK_BOTTOM
	_send_restock(product, plan)


# T-Rex de reassort : entre du cote le plus proche des armoires a livrer
func _send_restock(product: String, plan: Dictionary) -> void:
	var trex := TRex.new()
	trex.kind = product
	var mean_x := 0.0
	# les lambdas capturent par valeur : compteur partage dans un dictionnaire
	var state := {"left": plan.size()}
	for shelf: Shelf in plan:
		shelf.incoming = product
		mean_x += shelf.position.x / plan.size()
		var slot: Vector2 = Shelf.SLOT_OFFSETS[0]
		trex.deliveries.append({
			"x": shelf.position.x,
			"target": shelf.global_position + slot + Vector2(5, 5),
			"count": plan[shelf],
			"done": func():
				shelf.incoming = ""
				if _playing:
					_restock_shelf(shelf, product, plan[shelf], state.left == plan.size())
				state.left -= 1
				if state.left == 0:
					_restocking[product] = false})
	trex.direction = 1.0 if mean_x < SCREEN.x / 2.0 else -1.0
	trex.position = Vector2(-60.0 if trex.direction > 0.0 else SCREEN.x + 60.0, RESTOCK_LANE)
	_world.add_child(trex)


# Cartons arrives : ajoutes au stock de l'armoire (une armoire d'un autre
# produit est videe d'abord)
func _restock_shelf(shelf: Shelf, product: String, count: int, announce: bool) -> void:
	if shelf.reserved == product:
		for i in shelf.slots.size():
			shelf.set_slot(i, product, -1, true)
	else:
		if shelf.get_stocked() != product:
			for i in shelf.slots.size():
				shelf.set_slot(i, "")
		var slot := shelf.get_slot_for(product)
		if slot < 0:
			return
		shelf.set_slot(slot, product, mini(shelf.capacity, shelf.counts[slot] + count), true)
	if announce:
		_float_text("GAME_RESTOCK", shelf.position + Vector2(0, -58), Ui.COLOR_GOLD)


func _fill_reserved(shelf: Shelf, text: String) -> void:
	for i in shelf.slots.size():
		shelf.set_slot(i, shelf.reserved, -1, true)
	_float_text(text, shelf.position + Vector2(0, -58), Ui.COLOR_GOLD)


func _ship_order(box: Box) -> void:
	var express := box.is_express()
	box.ship()
	var base := box.points()
	if express:
		base += GlobalGame.get_express_bonus(base)
		box.stamp_express()
		GlobalAudio.play_sfx("level_complete", 0.0, -8.0, 1.5)
	var previous := GlobalGame.get_combo_multiplier(_combo)
	_combo += 1
	var multiplier := GlobalGame.get_combo_multiplier(_combo)
	var points := base * multiplier
	GlobalGame.score += points
	GlobalGame.shipped += 1
	GlobalAudio.play_sfx("pickup_life")
	var top := box.global_position + Vector2(0, -34)
	Ui.confetti(self, top, 24 if box.kind == GlobalGame.OrderKind.GOLD else 16)
	Ui.rising_text(self, "+%d" % points, top + Vector2(0, -8), Ui.COLOR_GOLD if multiplier > 1 else Ui.COLOR_GREEN)
	if multiplier > previous:
		_float_text(tr("GAME_COMBO") % multiplier, Vector2(SCREEN.x / 2, 44), Ui.COLOR_GOLD)
		GlobalAudio.play_sfx("score_tick", 0.0, 0.0, 1.0 + 0.15 * multiplier)
	_remove_box_later(box, 0.8 if express else 0.5)
	Ui.pop(_score_label, 1.4)
	_refresh_hud()

	var new_level := GlobalGame.get_level()
	if new_level != _level:
		_level_up(new_level)


func _fail_order(box: Box) -> void:
	box.fail()
	if GlobalGame.get_combo_multiplier(_combo) > 1:
		_float_text("GAME_COMBO_LOST", Vector2(SCREEN.x / 2, 44), Ui.COLOR_RED)
	_combo = 0
	GlobalGame.lives -= 1
	GlobalAudio.play_sfx("player_hurt")
	_gordon.hurt_flash()
	_shake_camera()
	_float_text("GAME_MISSED", box.position + Vector2(0, -30), Ui.COLOR_RED)
	_remove_box_later(box, 1.0)
	_refresh_hud()
	if GlobalGame.lives >= 0 and GlobalGame.lives < _hearts.size():
		Ui.pop(_hearts[GlobalGame.lives], 1.8, 0.4)
	if GlobalGame.lives <= 0:
		_game_over()


# Canon Rex tire le carton : il sort du canon, retombe sur les rouleaux et
# roule (vitesse dans _box_speed)
func _launch_box(box: Box) -> void:
	var muzzle := _canon.muzzle() - _boxes_layer.global_position
	box.position = Vector2(muzzle.x, BOX_Y)
	_boxes_layer.add_child(box)
	_box_speed[box] = LAUNCH_SPEED
	_canon.fire()
	# il sort au cadre du tir, puis petit saut jusqu'aux rouleaux
	box.visible = false
	box.position.y = BOX_Y - 9.0
	box.scale = Vector2(0.6, 0.6)
	var tween := box.create_tween()
	tween.tween_callback(box.show).set_delay(CanonRex.SHOT_DELAY)
	tween.set_parallel()
	tween.tween_property(box, "position:y", BOX_Y, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(box, "scale", Vector2.ONE, 0.15)


func _remove_box_later(box: Box, delay: float) -> void:
	await get_tree().create_timer(delay, false).timeout
	_boxes.erase(box)
	_box_speed.erase(box)
	box.leave()


func _level_up(new_level: int) -> void:
	_level = new_level
	_template_index = 0
	_spawn_timer = maxf(_spawn_timer, GlobalGame.LEVEL_UP_DELAY)
	GlobalAudio.play_sfx("level_complete")
	var subtitle: String = GlobalGame.LEVEL_SUBTITLES.get(_level, "")
	_banner(tr("GAME_LEVEL_N") % _level, subtitle, Ui.COLOR_GOLD)
	_refresh_hud()
	if _level == GlobalGame.HEADPHONES_LEVEL:
		_introduce_product(GlobalGame.HEADPHONES)


# Nouveau produit : son armoire reservee s'ouvre et se remplit
func _introduce_product(product: String) -> void:
	await get_tree().create_timer(1.2, false).timeout
	if !_playing:
		return
	for shelf in _shelves:
		if shelf.reserved == product and shelf.count_of(product) == 0:
			shelf.set_open(true)
			_fill_reserved(shelf, "GAME_NEW_PRODUCT")
	GlobalAudio.play_sfx("pickup_life", 0.0, -4.0, 1.2)


func _game_over() -> void:
	_playing = false
	_gordon.frozen = true
	GlobalAudio.play_jingle("game_over")
	# Fin de partie : pas d'attente derriere les autres bannieres
	_banner_queue.clear()
	_show_banner("GAME_OVER", "", Ui.COLOR_RED, 24)
	GlobalGame.save_score()
	await get_tree().create_timer(2.0).timeout
	GlobalTransition.change_scene("res://src/UI/Screens/GameOver.tscn")


# --- feedbacks --------------------------------------------------------------------

func _refresh_hud() -> void:
	_score_label.text = str(GlobalGame.score)
	_level_label.text = str(_level)
	_shipped_label.text = str(GlobalGame.shipped)
	for i in _hearts.size():
		_hearts[i].texture = _heart_full if i < GlobalGame.lives else _heart_empty
	var multiplier := GlobalGame.get_combo_multiplier(_combo)
	var combo_text := tr("GAME_COMBO") % multiplier if multiplier > 1 else ""
	if combo_text != _combo_label.text:
		_combo_label.text = combo_text
		if combo_text != "":
			Ui.pop(_combo_label, 1.6, 0.3)
	# Un seul coeur : la musique s'emballe
	var danger := GlobalGame.lives == 1
	if danger != _danger:
		_danger = danger
		GlobalAudio.set_music_tempo(DANGER_TEMPO if danger else 1.0)


func _float_text(text: String, pos: Vector2, color: Color) -> void:
	var l := Ui.label(text, 8, color)
	l.add_theme_color_override("font_shadow_color", Ui.COLOR_DARK)
	l.z_index = 30
	add_child(l)
	l.reset_size()
	# reste dans l'ecran meme pres des bords
	l.position = Vector2(clampf(pos.x - l.size.x / 2, 2.0, SCREEN.x - l.size.x - 2.0), pos.y)
	var tween := l.create_tween()
	tween.tween_property(l, "position:y", pos.y - 14, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(l, "modulate:a", 0.0, 0.3).set_delay(0.5)
	tween.tween_callback(l.queue_free)


func _banner(text: String, subtitle: String, color: Color, size := 24) -> void:
	_banner_queue.append([text, subtitle, color, size])
	if !_banner_showing:
		_next_banner()


func _next_banner() -> void:
	if _banner_queue.is_empty():
		_banner_showing = false
		return
	_banner_showing = true
	var args: Array = _banner_queue.pop_front()
	_show_banner(args[0], args[1], args[2], args[3])


func _show_banner(text: String, subtitle: String, color: Color, size: int) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 15
	add_child(layer)
	var column := VBoxContainer.new()
	column.size = Vector2(SCREEN.x, 60)
	column.position = Vector2(0, 80)
	column.pivot_offset = Vector2(SCREEN.x / 2, 30)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	layer.add_child(column)
	var title := Ui.title(text, size, color)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	if subtitle != "":
		var sub := Ui.title(subtitle, 8, Ui.COLOR_TEXT)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(sub)
	column.scale = Vector2(2, 2)
	column.modulate.a = 0.0
	var tween := layer.create_tween()
	tween.tween_property(column, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(column, "modulate:a", 1.0, 0.15)
	tween.tween_interval(1.4)
	tween.tween_property(column, "modulate:a", 0.0, 0.3)
	tween.tween_callback(layer.queue_free)
	tween.tween_callback(_next_banner)


func _shake_camera(strength := 3.0) -> void:
	var tween := create_tween()
	for i in 6:
		tween.tween_property(_camera, "offset", Vector2(randf_range(-strength, strength), randf_range(-strength, strength) * 0.7), 0.04)
	tween.tween_property(_camera, "offset", Vector2.ZERO, 0.04)


# --- bonus au sol ---------------------------------------------------------------------

# Case libre du sol : loin des etageres, du tapis et de Gordon
func _random_floor_spot(margin := 14.0) -> Vector2:
	var pos := Vector2.ZERO
	for attempt in 30:
		pos = Vector2(randf_range(24.0, SCREEN.x - 24.0), randf_range(WALL_H + 22.0, BOX_REACH_Y - 6.0))
		var ok := pos.distance_to(_gordon.position) > 48.0
		for shelf in _shelves:
			var rect := Rect2(shelf.position + Vector2(-Shelf.SIZE.x / 2, -26), Vector2(Shelf.SIZE.x, 30)).grow(margin)
			if rect.has_point(pos):
				ok = false
		if ok:
			return pos
	return pos


func _update_powerups(delta: float) -> void:
	_powerup_timer -= delta
	if _powerup_timer <= 0.0:
		_powerup_timer = randf_range(GlobalGame.POWERUP_INTERVAL.x, GlobalGame.POWERUP_INTERVAL.y)
		var kind := GlobalGame.roll_powerup(GlobalGame.lives)
		if kind in GlobalGame.TREX_POWERUPS:
			_spawn_trex(kind)
		elif kind != "":
			_spawn_powerup(kind, _random_floor_spot())

	for powerup in _powerups.duplicate():
		if powerup.position.distance_to(_gordon.position) < POWERUP_REACH:
			_collect_powerup(powerup)


func _spawn_powerup(kind: String, pos: Vector2) -> void:
	var powerup := PowerUp.new(kind)
	powerup.position = pos
	powerup.expired.connect(func(): _powerups.erase(powerup))
	_world.add_child(powerup)
	_powerups.append(powerup)
	GlobalAudio.play_sfx("ui_select", 0.0, -4.0, 1.3)


# Le T-Rex traverse une allee avec son chariot ; un objet en tombe
func _spawn_trex(kind: String) -> void:
	var trex := TRex.new()
	trex.kind = kind
	trex.direction = 1.0 if randf() < 0.5 else -1.0
	var lane: float = GlobalGame.TREX_LANES.pick_random()
	trex.position = Vector2(-60.0 if trex.direction > 0.0 else SCREEN.x + 60.0, lane)
	trex.drop_x = randf_range(80.0, SCREEN.x - 120.0) if trex.direction > 0.0 else randf_range(120.0, SCREEN.x - 80.0)
	trex.floor_clamp = _clamp_to_floor
	trex.dropped.connect(func(k: String, pos: Vector2):
		if _playing:
			_spawn_powerup(k, pos))
	_world.add_child(trex)


func _collect_powerup(powerup: PowerUp) -> void:
	_powerups.erase(powerup)
	var pos := powerup.position + Vector2(0, -28)
	match powerup.kind:
		"coffee":
			_gordon.boost(GlobalGame.COFFEE_TIME)
		"clock":
			_clock_time = GlobalGame.CLOCK_TIME
		"heart":
			GlobalGame.lives = mini(GlobalGame.lives + 1, GlobalGame.START_LIVES)
			Ui.pop(_hearts[GlobalGame.lives - 1], 1.8, 0.4)
			_refresh_hud()
	powerup.collect()
	_float_text("POWERUP_" + powerup.kind.to_upper(), pos, Ui.COLOR_GOLD)
	Ui.confetti(self, pos, 10)
	GlobalAudio.play_sfx("pickup_life", 0.0, -2.0, 1.25)


# Bonus actifs et temps restant, sous les coeurs
func _update_bonus_hud() -> void:
	var parts := []
	if _gordon.boost_time > 0.0:
		parts.append("%s %d" % [tr("POWERUP_COFFEE"), ceili(_gordon.boost_time)])
	if _clock_time > 0.0:
		parts.append("%s %d" % [tr("POWERUP_CLOCK"), ceili(_clock_time)])
	if _rush_time > 0.0:
		parts.append("%s %d" % [tr("EVENT_RUSH_SHORT"), ceili(_rush_time)])
	_bonus_label.text = "\n".join(parts)


# --- evenements d'entrepot ------------------------------------------------------------

func _update_events(delta: float) -> void:
	# Flaques : Gordon glisse tant qu'il a les pieds dedans
	var slippery := false
	for puddle in _puddles:
		if puddle.contains(_gordon.position):
			slippery = true
	_gordon.slippery = slippery

	if _level < GlobalGame.EVENT_LEVEL:
		return
	_event_timer -= delta
	if _event_timer > 0.0:
		return
	_event_timer = randf_range(GlobalGame.EVENT_INTERVAL.x, GlobalGame.EVENT_INTERVAL.y)
	_start_event(GlobalGame.roll_event())


func _start_event(event: String) -> void:
	match event:
		"puddle":
			# le mouton vient faire pipi dans une allee : la flaque glisse
			var sheep := Sheep.new()
			sheep.pee_mode = true
			sheep.target = _sheep_spot()
			sheep.position = Vector2(-20.0 if sheep.target.x < SCREEN.x / 2.0 else SCREEN.x + 20.0, sheep.target.y)
			sheep.gordon = _gordon
			sheep.peed.connect(_spawn_puddle)
			_world.add_child(sheep)
		"sheep":
			if is_instance_valid(_sheep):
				_start_event("puddle")
				return
			_spawn_sheep()
		"broken_shelf":
			var candidates := _shelves.filter(func(s: Shelf): return !s.broken)
			if candidates.is_empty():
				return
			var shelf: Shelf = candidates.pick_random()
			shelf.set_broken(true)
			_repair_later(shelf)
		"rush":
			_rush_time = GlobalGame.RUSH_TIME
		"double":
			for i in 2:
				if _boxes.size() < GlobalGame.BELT_SLOTS:
					_spawn_order()
	GlobalAudio.play_sfx("pause", 0.0, 0.0, 0.8)
	_banner("EVENT_" + event.to_upper(), "EVENT_" + event.to_upper() + "_SUB", Ui.COLOR_RED, 16)


func _spawn_puddle(pos: Vector2) -> void:
	var puddle := Puddle.new()
	puddle.position = pos
	puddle.finished.connect(func(): _puddles.erase(puddle))
	_floor_layer.add_child(puddle)
	_puddles.append(puddle)


# Le mouton entre par le cote le plus proche de sa place, le long de l'allee
func _spawn_sheep() -> void:
	var sheep := Sheep.new()
	sheep.target = _sheep_spot()
	var from_left := sheep.target.x < SCREEN.x / 2.0
	sheep.position = Vector2(-20.0 if from_left else SCREEN.x + 20.0, sheep.target.y)
	sheep.gordon = _gordon
	sheep.spot_provider = _sheep_spot
	sheep.finished.connect(func(): _sheep = null)
	_world.add_child(sheep)
	_sheep = sheep


# Une place au milieu d'une allee (entre les rangees ou au bord du tapis),
# loin de Gordon, des flaques et des bonus
func _sheep_spot() -> Vector2:
	var pos := Vector2.ZERO
	for attempt in 30:
		var y := randf_range(GlobalGame.SHEEP_AISLE_Y.x, GlobalGame.SHEEP_AISLE_Y.y) if randf() < 0.5 else GlobalGame.SHEEP_BELT_Y
		pos = Vector2(randf_range(60.0, SCREEN.x - 60.0), roundf(y))
		var ok := pos.distance_to(_gordon.position) > 50.0
		# nouveau somme : vraiment ailleurs
		if is_instance_valid(_sheep):
			ok = ok and pos.distance_to(_sheep.position) > 90.0
		for puddle in _puddles:
			ok = ok and pos.distance_to(puddle.position) > 30.0
		for powerup in _powerups:
			ok = ok and pos.distance_to(powerup.position) > 24.0
		if ok:
			return pos
	return pos


func _repair_later(shelf: Shelf) -> void:
	await get_tree().create_timer(GlobalGame.BROKEN_SHELF_TIME, false).timeout
	shelf.set_broken(false)
	if _playing:
		_float_text("GAME_SHELF_REPAIRED", shelf.position + Vector2(0, -58), Ui.COLOR_GREEN)
