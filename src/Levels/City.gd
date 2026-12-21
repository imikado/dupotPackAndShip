class_name City
extends Node2D

## Step 3 : livraison en ville, vue du dessus facon GTA 1. Les vehicules
## charges au step 2 (GlobalGame.delivery_fleet) sont gares au depot ; le
## joueur choisit son ordre de tournee (un vehicule a la fois, changement
## autorise seulement au depot), conduit (direction + acceleration selon
## l'agilite), suit l'itineraire GPS vers le client choisi sur la carte et
## livre en passant pres de lui. Tout le monde partage le minuteur du stage.
## La circulation et les feux tricolores genent la navigation.

const GRID := 6
const CELL := 72.0
const MARGIN := 48.0
const ROAD_W := 18.0
const WORLD_SIZE := MARGIN * 2.0 + CELL * (GRID - 1)
# Ecran : la ville (carree) est plus etroite que l'ecran en largeur, donc la
# camera ne bouge que sur y et reste centree sur x (bornes = demi-ecran)
const VIEW := Vector2(480.0, 270.0)
const DEPOT := Vector2(24.0, WORLD_SIZE - 24.0)
const DELIVER_REACH := 26.0
const DEPOT_REACH := 34.0
# Feux : cycle complet, moitie pour chaque sens
const LIGHT_CYCLE := 8.0
const TRAFFIC_COUNT := 5
const TRAFFIC_SPEED := 55.0
# Conduite : rotation de base (rad/s), acceleration, frein, frottement
const TURN_SPEED := 2.6
const ACCEL := 150.0
const BRAKE := 240.0
const FRICTION := 100.0
const CAR_RADIUS := 7.0
const CRASH_COOLDOWN := 0.6

const BLOCK_COLORS := [Color(0.16, 0.13, 0.2), Color(0.13, 0.16, 0.2), Color(0.18, 0.14, 0.16)]
const ROAD_COLOR := Color(0.13, 0.15, 0.24)
const DASH_COLOR := Color(0.3, 0.34, 0.48)
const GROUND := Color(0.05, 0.07, 0.12)
# Au-dela du monde (l'ecran est plus large que la ville) : encore plus sombre
const VOID := Color(0.02, 0.03, 0.06)

# Vehicules de la tournee : {kind, boxes, pos, heading, speed, sprite, driven}
var _vehicles: Array[Dictionary] = []
var _current := -1
# Clients : {ca, address, vehicle, pos, ci, done, box}
var _customers: Array[Dictionary] = []
var _target := -1
var _route: Array[Vector2i] = []
var _traffic: Array[Dictionary] = []
var _blocks: Array[Rect2] = []
var _stage_time := 0.0
var _stage_delivered := 0
var _started := false
var _time := 0.0
var _crash_time := 0.0
var _map: CityMap = null
var _minimap: MiniMap = null
var _pause_column: VBoxContainer
var _hud_time: Label
var _hud_vehicle: Label
var _hud_left: Label
var _camera: Camera2D
var _arrow_tex: Texture2D


func _ready() -> void:
	_camera = $Camera
	# Le chrono s'affiche des l'arrivee, meme pendant le choix de la tournee
	_stage_time = GlobalGame.get_step_time()
	_arrow_tex = load("res://src/Levels/Warehouse/arrow.png")
	_build_blocks()
	_build_vehicles()
	_build_customers()
	_spawn_traffic()
	_build_hud()
	_minimap = MiniMap.new()
	get_node("Hud/Root").add_child(_minimap)
	# MiniMap._ready remet mouse_filter a IGNORE : le clic de la ville se regle
	# apres l'ajout a l'arbre
	_minimap.mouse_filter = Control.MOUSE_FILTER_STOP
	_minimap.position = Vector2(382, 24)
	_minimap.pressed_at.connect(_on_minimap_pressed)
	_setup_pause()
	# Conduite tactile : le joystick donne gaz et volant (axes move_*), on ne
	# garde que pause et action (choix sur la carte, validation du bilan)
	add_child(TouchControls.new(Rect2(0, 60, 300, 210), Vector2(60, 200), {
		"action": ["Action", Vector2(452, 222), 2.5],
		"pause": ["Pause", Vector2(464, 42), 1.5],
	}))
	GlobalAudio.play_music("level")
	if _vehicles.is_empty():
		_end_stage()
	else:
		_open_map(true)


# --- construction ---------------------------------------------------------------

func _build_blocks() -> void:
	for i in GRID - 1:
		for j in GRID - 1:
			var a := _inter(Vector2i(i, j)) + Vector2(ROAD_W / 2 + 2, ROAD_W / 2 + 2)
			var b := _inter(Vector2i(i + 1, j + 1)) - Vector2(ROAD_W / 2 + 2, ROAD_W / 2 + 2)
			_blocks.append(Rect2(a, b - a))


func _build_vehicles() -> void:
	for entry in GlobalGame.delivery_fleet:
		var sprite := Sprite2D.new()
		sprite.texture = load("res://src/Actors/Props/Vehicle/vehicle-%s.png" % entry.kind)
		add_child(sprite)
		_vehicles.append({
			"kind": entry.kind,
			"boxes": (entry.boxes as Array).duplicate(true),
			"pos": Vector2.ZERO,
			"heading": -PI / 2,
			"speed": 0.0,
			"sprite": sprite,
			"driven": false,
		})
	for i in _vehicles.size():
		_vehicles[i].pos = DEPOT + Vector2(26 + i * 26, 6)
	_refresh_vehicle_sprites()


func _build_customers() -> void:
	for vi in _vehicles.size():
		for box in _vehicles[vi].boxes:
			var ci := _customer_inter(box.address)
			_customers.append({
				"ca": box.ca,
				"address": box.address,
				"vehicle": vi,
				"ci": ci,
				"pos": _customer_pos(ci, _customers.size()),
				"done": false,
				"box": box,
			})


func _spawn_traffic() -> void:
	for i in TRAFFIC_COUNT:
		var a := Vector2i(randi() % GRID, randi() % GRID)
		var b := _random_neighbor(a, a)
		_traffic.append({"from": a, "to": b, "pos": _inter(a), "wait": 0.0, "color": Color(0.7, 0.72, 0.85) if i % 2 else Color(0.55, 0.4, 0.75)})


func _build_hud() -> void:
	var root := get_node("Hud/Root")
	_hud_time = Ui.label("0:00", 16, Ui.COLOR_GOLD)
	_hud_time.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_hud_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_time.position = Vector2(190, 2)
	_hud_time.size = Vector2(100, 20)
	root.add_child(_hud_time)
	var stage := Ui.label("STAGE_DELIVER", 8, Ui.COLOR_DIM)
	stage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage.position = Vector2(140, 22)
	stage.size = Vector2(200, 12)
	root.add_child(stage)
	_hud_vehicle = Ui.label("", 8, Ui.COLOR_DIM)
	_hud_vehicle.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_hud_vehicle.position = Vector2(6, 8)
	root.add_child(_hud_vehicle)
	_hud_left = Ui.label("", 8, Ui.COLOR_TEXT)
	_hud_left.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_hud_left.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hud_left.position = Vector2(360, 8)
	_hud_left.size = Vector2(114, 12)
	root.add_child(_hud_left)
	var hint := Ui.label("CITY_HINT", 8, Ui.COLOR_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.position = Vector2(0, 256)
	hint.size = Vector2(480, 12)
	root.add_child(hint)
	_refresh_hud()


func _setup_pause() -> void:
	# Overlay dans un CanvasLayer : sous le Node2D du monde il suivrait la
	# camera et sortirait de l'ecran des qu'un vehicule roule
	var layer := CanvasLayer.new()
	layer.layer = 20
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(root)
	var column := Ui.overlay_panel(root, "PAUSE_TITLE", 180)
	var resume := Ui.big_button("PAUSE_RESUME")
	resume.pressed.connect(func(): _set_paused(false))
	column.add_child(resume)
	var menu := Ui.big_button("BUTTON_MENU")
	menu.pressed.connect(_quit_to_menu)
	column.add_child(menu)
	Ui.register_overlay(column)
	_pause_column = column
	get_node("PauseListener").toggled.connect(func(): _set_paused(!get_tree().paused))


func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	Ui.show_overlay(_pause_column, paused)
	GlobalAudio.duck_music(paused)
	GlobalAudio.play_sfx("pause")


func _quit_to_menu() -> void:
	GlobalAudio.duck_music(false)
	GlobalGame.save_score()
	if GlobalGame.test_mode:
		return
	GlobalTransition.change_scene("res://src/UI/Screens/Menu.tscn")


# --- geometrie de la ville ---------------------------------------------------------

func _inter(idx: Vector2i) -> Vector2:
	return Vector2(MARGIN + idx.x * CELL, MARGIN + idx.y * CELL)


func _nearest_inter(pos: Vector2) -> Vector2i:
	return Vector2i(clampi(roundi((pos.x - MARGIN) / CELL), 0, GRID - 1), clampi(roundi((pos.y - MARGIN) / CELL), 0, GRID - 1))


## Intersection desservie par un client (adresse normalisee 0-1)
func _customer_inter(address: Vector2) -> Vector2i:
	return Vector2i(clampi(roundi(address.x * (GRID - 1)), 0, GRID - 1), clampi(roundi(address.y * (GRID - 1)), 0, GRID - 1))


## Maison posee au coin du pate de maisons de l'intersection, cote varie
func _customer_pos(ci: Vector2i, seed_index: int) -> Vector2:
	var dirs := [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]
	var d: Vector2 = dirs[(ci.x + ci.y * 2 + seed_index) % 4]
	return _inter(ci) + d * (ROAD_W / 2 + 8)


## Plus court chemin sur la grille (tous les troncons ont le meme cout)
func route_between(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	if a == b:
		return [a]
	var previous := {}
	var queue := [a]
	var seen := {a: true}
	while !queue.is_empty():
		var node: Vector2i = queue.pop_front()
		for next in [node + Vector2i(1, 0), node + Vector2i(-1, 0), node + Vector2i(0, 1), node + Vector2i(0, -1)]:
			if next.x < 0 or next.y < 0 or next.x >= GRID or next.y >= GRID or seen.has(next):
				continue
			seen[next] = true
			previous[next] = node
			if next == b:
				var path := [b]
				var cur := b
				while cur != a:
					cur = previous[cur]
					path.append(cur)
				path.reverse()
				return path
			queue.append(next)
	return []


func _random_neighbor(idx: Vector2i, not_back: Vector2i) -> Vector2i:
	var options := []
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n := idx + d
		if n == not_back:
			continue
		if n.x >= 0 and n.y >= 0 and n.x < GRID and n.y < GRID:
			options.append(n)
	return options.pick_random() if !options.is_empty() else not_back


## Feux tricolores : une intersection sur deux est equipee ; les autres
## passent toujours au vert
func light_green_for(idx: Vector2i, north_south: bool) -> bool:
	if (idx.x + idx.y) % 2 != 0:
		return true
	var t := fmod(_time + idx.x * 1.7 + idx.y * 2.3, LIGHT_CYCLE)
	var ns_green := t < LIGHT_CYCLE * 0.5
	return ns_green if north_south else !ns_green


# --- tournee -----------------------------------------------------------------------

## Clients encore a livrer du vehicule courant
func _remaining_of(vi: int) -> Array:
	return _customers.filter(func(c): return c.vehicle == vi and !c.done)


func _total_remaining() -> int:
	return _customers.filter(func(c): return !c.done).size()


## Vehicules avec des colis, gares au depot (jamais conduits ou revenus)
func _switchable() -> Array:
	var list := []
	for i in _vehicles.size():
		if i == _current or _vehicles[i].boxes.is_empty():
			continue
		if (_vehicles[i].pos as Vector2).distance_to(DEPOT) < DEPOT_REACH:
			list.append(i)
	return list


func select_customer(index: int) -> void:
	if index < 0 or index >= _customers.size():
		return
	var customer: Dictionary = _customers[index]
	if customer.done:
		return
	if _started and customer.vehicle != _current:
		return
	if !_started:
		_current = customer.vehicle
		_vehicles[_current].driven = true
	_target = index
	_refresh_route()
	_refresh_hud()


func _refresh_route() -> void:
	_route = []
	if _target < 0 or _current < 0:
		return
	_route = route_between(_nearest_inter(_vehicles[_current].pos), _customers[_target].ci)


func start_stage() -> void:
	if _started or _current < 0:
		return
	_started = true
	_stage_time = GlobalGame.get_step_time()
	_refresh_hud()


func switch_to(vi: int) -> void:
	if !(vi in _switchable()):
		return
	_current = vi
	_vehicles[vi].driven = true
	_target = -1
	_refresh_route()
	_refresh_hud()


func _end_stage() -> void:
	_started = false
	var lost := _customers.filter(func(c): return !c.done).size()
	var rows: Array = [["SUMMARY_CA_TRUCKED", GlobalGame.ca_trucked], ["SUMMARY_CA_DELIVERED", _stage_delivered]]
	if lost > 0:
		rows.append(["SUMMARY_LOST_BOXES", lost])
	var summary := StageSummary.new("SUMMARY_TITLE_3", rows)
	summary.confirmed.connect(_next_cycle)
	add_child(summary)
	summary.open()


func _next_cycle() -> void:
	GlobalGame.level += 1
	GlobalGame.score = GlobalGame.ca_delivered
	GlobalGame.returning_from_city = true
	if GlobalGame.test_mode:
		return
	GlobalTransition.change_scene("res://src/Levels/Warehouse.tscn")


# --- boucle de jeu -------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	_update_traffic(delta)
	if _started and !_map_open() and !get_tree().paused:
		_stage_time -= delta
		_update_timer_hud()
		if _stage_time <= 0.0:
			_end_stage()
			return
		_drive(delta)
		_update_deliveries()
		_check_auto_end()
	_crash_time = maxf(0.0, _crash_time - delta)
	_update_camera(delta)
	_refresh_vehicle_sprites()
	_refresh_minimap()
	queue_redraw()


func _map_open() -> bool:
	return _map != null and is_instance_valid(_map) and !_map.is_closed()


func _drive(delta: float) -> void:
	var car: Dictionary = _vehicles[_current]
	var info: Dictionary = GlobalGame.VEHICLES[car.kind]
	var max_speed: float = info.speed
	var throttle := Input.get_axis("move_down", "move_up")
	var steer := Input.get_axis("move_left", "move_right")
	if throttle > 0.0:
		car.speed = minf(car.speed + ACCEL * info.agility * delta * throttle, max_speed)
	elif throttle < 0.0:
		car.speed = maxf(car.speed + BRAKE * delta * throttle, -max_speed * 0.4)
	else:
		car.speed = move_toward(car.speed, 0.0, FRICTION * delta)
	var grip := clampf(absf(car.speed) / 60.0, 0.25, 1.0)
	car.heading += steer * TURN_SPEED * info.agility * grip * delta * (1.0 if car.speed >= 0.0 else -1.0)
	var dir := Vector2(cos(car.heading), sin(car.heading))
	car.pos += dir * car.speed * delta
	_collide_buildings(car)
	car.pos.x = clampf(car.pos.x, 8.0, WORLD_SIZE - 8.0)
	car.pos.y = clampf(car.pos.y, 8.0, WORLD_SIZE - 8.0)
	_collide_traffic(car)


func _collide_buildings(car: Dictionary) -> void:
	for block in _blocks:
		var grown := block.grow(CAR_RADIUS)
		if !grown.has_point(car.pos):
			continue
		# Sortie par le bord le moins enfonce
		var left := car.pos.x - grown.position.x
		var right := grown.end.x - car.pos.x
		var top := car.pos.y - grown.position.y
		var bottom := grown.end.y - car.pos.y
		var m := minf(minf(left, right), minf(top, bottom))
		if m == left:
			car.pos.x = grown.position.x
		elif m == right:
			car.pos.x = grown.end.x
		elif m == top:
			car.pos.y = grown.position.y
		else:
			car.pos.y = grown.end.y
		if _crash_time <= 0.0:
			_crash_time = CRASH_COOLDOWN
			car.speed *= -0.25
			GlobalAudio.play_sfx("player_hurt", 0.0, -8.0)
			_shake(2.0)
		return


func _collide_traffic(car: Dictionary) -> void:
	for t in _traffic:
		var d := car.pos.distance_to(t.pos)
		if d < 12.0 and d > 0.01:
			var push := (car.pos - t.pos) / d
			car.pos = t.pos + push * 12.0
			car.speed *= 0.3
			t.wait = 1.0
			if _crash_time <= 0.0:
				_crash_time = CRASH_COOLDOWN
				GlobalAudio.play_sfx("player_hurt", 0.0, -6.0)
				_shake(3.0)


## Livraison automatique en passant pres d'un client du vehicule courant
func _update_deliveries() -> void:
	var car: Dictionary = _vehicles[_current]
	for i in _customers.size():
		var c: Dictionary = _customers[i]
		if c.done or c.vehicle != _current:
			continue
		if (car.pos as Vector2).distance_to(c.pos) < DELIVER_REACH:
			c.done = true
			car.boxes.erase(c.box)
			GlobalGame.ca_delivered += c.ca
			GlobalGame.score = GlobalGame.ca_delivered
			_stage_delivered += c.ca
			Ui.confetti(self, c.pos, 14)
			Ui.rising_text(self, "+%d" % c.ca, c.pos + Vector2(0, -16), Ui.COLOR_GOLD)
			GlobalAudio.play_sfx("pickup_life")
			if _target == i:
				_target = -1
			_refresh_route()
			_refresh_hud()


## Plus rien a faire (vehicule vide, aucun autre au depot) : fin du stage
func _check_auto_end() -> void:
	if !_vehicles[_current].boxes.is_empty():
		return
	if !_switchable().is_empty():
		return
	if _total_remaining() == 0 or _remaining_of(_current).is_empty():
		_end_stage()


func _update_traffic(delta: float) -> void:
	for t in _traffic:
		if t.wait > 0.0:
			t.wait -= delta
			continue
		var target := _inter(t.to)
		var d := target - t.pos
		var dist := d.length()
		# Feu rouge pour son sens : on s'arrete avant l'intersection
		if dist < 16.0 and dist > 4.0:
			var ns := absf(d.y) > absf(d.x)
			if !light_green_for(t.to, ns):
				t.wait = 0.2
				continue
		if dist < 3.0:
			t.pos = target
			var back: Vector2i = t.from
			t.from = t.to
			t.to = _random_neighbor(t.to, back)
		else:
			t.pos += d / dist * TRAFFIC_SPEED * delta


func _update_camera(delta: float) -> void:
	# La ville est plus etroite que l'ecran : x fixe au centre, seul y suit le
	# vehicule, sans decrocher du monde
	var focus := DEPOT if _current < 0 else _vehicles[_current].pos
	var target := Vector2(WORLD_SIZE / 2.0, clampf(focus.y, VIEW.y / 2.0, WORLD_SIZE - VIEW.y / 2.0))
	_camera.position = _camera.position.lerp(target, clampf(delta * 6.0, 0.0, 1.0))


func _refresh_vehicle_sprites() -> void:
	for i in _vehicles.size():
		var sprite: Sprite2D = _vehicles[i].sprite
		sprite.position = _vehicles[i].pos
		# Sprites vus du dessus dessinés vers le haut : heading -PI/2 = haut
		sprite.rotation = _vehicles[i].heading + PI / 2
		sprite.visible = true


func _refresh_minimap() -> void:
	_minimap.marks = _customers.map(func(c): return {"pos": c.pos / WORLD_SIZE, "color": GlobalGame.VEHICLES[_vehicles[c.vehicle].kind].color, "done": c.done})
	_minimap.route = _route.map(func(idx: Vector2i): return _inter(idx) / WORLD_SIZE)
	_minimap.player = (_vehicles[_current].pos / WORLD_SIZE) if _current >= 0 else Vector2(-1, -1)
	_minimap.queue_redraw()


func _refresh_hud() -> void:
	if _current >= 0:
		var car: Dictionary = _vehicles[_current]
		_hud_vehicle.text = "%s %d/%d" % [tr(GlobalGame.VEHICLES[car.kind].name), car.boxes.size(), _customers.filter(func(c): return c.vehicle == _current).size()]
	else:
		_hud_vehicle.text = tr("CITY_AT_DEPOT")
	_hud_left.text = tr("CITY_REMAINING") % _total_remaining()


func _update_timer_hud() -> void:
	var total := maxi(0, int(ceil(_stage_time)))
	_hud_time.text = "%d:%02d" % [total / 60, total % 60]
	_hud_time.add_theme_color_override("font_color", Ui.COLOR_RED if total <= 10 else Ui.COLOR_GOLD)


func _shake(strength: float) -> void:
	var tween := create_tween()
	for i in 6:
		tween.tween_property(_camera, "offset", Vector2(randf_range(-strength, strength), randf_range(-strength, strength) * 0.7), 0.04)
	tween.tween_property(_camera, "offset", Vector2.ZERO, 0.04)


# --- carte (choix des clients) et entrees ---------------------------------------------

func _open_map(first: bool) -> void:
	if _map_open():
		return
	_map = CityMap.new()
	_map.city = self
	_map.first = first
	_map.customer_selected.connect(select_customer)
	_map.start_pressed.connect(func():
		start_stage()
		_map.close())
	_map.switch_requested.connect(func(vi: int):
		switch_to(vi)
		_map.close())
	_map.closed.connect(func(): _map = null)
	add_child(_map)
	_map.open()


func _on_minimap_pressed(norm: Vector2) -> void:
	# norm : adresse 0-1 lue par MiniMap.address_at -> position dans le monde
	var world := norm * WORLD_SIZE
	var best := -1
	var best_d := 24.0
	for i in _customers.size():
		var c: Dictionary = _customers[i]
		if c.done or (_started and c.vehicle != _current):
			continue
		var d := (c.pos as Vector2).distance_to(world)
		if d < best_d:
			best_d = d
			best = i
	if best >= 0:
		select_customer(best)


func _unhandled_input(event: InputEvent) -> void:
	# La pause est deja portee par le PauseListener (process ALWAYS)
	if get_tree().paused:
		return
	if !_started:
		return
	if event.is_key_pressed() and event.physical_keycode == KEY_M and !event.echo:
		get_viewport().set_input_as_handled()
		if _map_open():
			_map.close()
		else:
			_open_map(false)


# --- dessin de la ville ------------------------------------------------------------------

func _draw() -> void:
	# Le vide autour du monde (l'ecran est plus large que la ville) reste noir
	draw_rect(Rect2(Vector2(-24, -24), Vector2(WORLD_SIZE + 48, WORLD_SIZE + 48)), VOID)
	draw_rect(Rect2(Vector2.ZERO, Vector2(WORLD_SIZE, WORLD_SIZE)), GROUND)
	# Routes
	for i in GRID:
		var p := MARGIN + i * CELL
		draw_rect(Rect2(Vector2(p - ROAD_W / 2, 0), Vector2(ROAD_W, WORLD_SIZE)), ROAD_COLOR)
		draw_rect(Rect2(Vector2(0, p - ROAD_W / 2), Vector2(WORLD_SIZE, ROAD_W)), ROAD_COLOR)
	for i in GRID:
		var p := MARGIN + i * CELL
		for d in range(6, int(WORLD_SIZE), 14):
			draw_rect(Rect2(Vector2(p - 1, d), Vector2(2, 6)), DASH_COLOR)
			draw_rect(Rect2(Vector2(d, p - 1), Vector2(6, 2)), DASH_COLOR)
	# Pates de maisons
	for b in _blocks.size():
		var block := _blocks[b]
		var base: Color = BLOCK_COLORS[b % BLOCK_COLORS.size()]
		draw_rect(block, base)
		draw_rect(block.grow(-3), base.lightened(0.12))
		for wx in range(int(block.position.x) + 6, int(block.end.x) - 4, 8):
			for wy in range(int(block.position.y) + 6, int(block.end.y) - 4, 8):
				if (wx * 7 + wy * 13 + b) % 5 < 2:
					draw_rect(Rect2(Vector2(wx, wy), Vector2(2, 2)), Color(0.95, 0.82, 0.45))
	# Depot
	draw_rect(Rect2(DEPOT - Vector2(18, 14), Vector2(36, 26)), Color(0.42, 0.3, 0.18))
	draw_rect(Rect2(DEPOT - Vector2(15, 11), Vector2(30, 8)), Color(0.55, 0.4, 0.24))
	draw_rect(Rect2(DEPOT - Vector2(6, 2), Vector2(12, 14)), Color(0.2, 0.15, 0.1))
	draw_rect(Rect2(DEPOT - Vector2(18, 14), Vector2(36, 3)), Ui.COLOR_GOLD)
	# Clients : maison + drapeau a la couleur du vehicule
	for i in _customers.size():
		var c: Dictionary = _customers[i]
		var pos: Vector2 = c.pos
		var color: Color = GlobalGame.VEHICLES[_vehicles[c.vehicle].kind].color
		draw_rect(Rect2(pos - Vector2(7, 6), Vector2(14, 12)), Color(0.5, 0.48, 0.55) if c.done else color.darkened(0.35))
		draw_rect(Rect2(pos - Vector2(8, 9), Vector2(16, 4)), Color(0.3, 0.28, 0.35))
		draw_rect(Rect2(pos - Vector2(2, 0), Vector2(4, 6)), Color(0.15, 0.13, 0.18))
		draw_rect(Rect2(pos + Vector2(8, -12), Vector2(2, 8)), Color(0.7, 0.7, 0.75))
		draw_rect(Rect2(pos + Vector2(10, -12), Vector2(5, 4)), Color(0.4, 0.42, 0.5) if c.done else color)
		if i == _target:
			Ui.draw_pixel_ellipse(self, pos, 12, 10, Ui.COLOR_GOLD, true)
	# Fleches de l'itineraire GPS aux intersections
	for k in range(1, _route.size()):
		var dir := _route[k] - _route[k - 1]
		var angle := 0.0
		if dir == Vector2i(1, 0):
			angle = -PI / 2
		elif dir == Vector2i(-1, 0):
			angle = PI / 2
		elif dir == Vector2i(0, -1):
			angle = PI
		draw_set_transform(_inter(_route[k]), angle, Vector2.ONE)
		draw_texture(_arrow_tex, -_arrow_tex.get_size() / 2)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Feux tricolores
	for i in GRID:
		for j in GRID:
			if (i + j) % 2 != 0:
				continue
			var p := _inter(Vector2i(i, j))
			var ns := light_green_for(Vector2i(i, j), true)
			draw_rect(Rect2(p + Vector2(-ROAD_W / 2 - 4, -ROAD_W / 2 - 4), Vector2(3, 3)), Ui.COLOR_GREEN if ns else Ui.COLOR_RED)
			draw_rect(Rect2(p + Vector2(ROAD_W / 2 + 1, ROAD_W / 2 + 1), Vector2(3, 3)), Ui.COLOR_GREEN if !ns else Ui.COLOR_RED)
	# Circulation
	for t in _traffic:
		var d := _inter(t.to) - t.pos
		var angle := atan2(d.y, d.x) if d.length() > 0.01 else 0.0
		draw_set_transform(t.pos, angle, Vector2.ONE)
		draw_rect(Rect2(Vector2(-6, -3), Vector2(12, 6)), t.color)
		draw_rect(Rect2(Vector2(1, -2), Vector2(3, 4)), Color(0.1, 0.12, 0.2))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# --- carte plein ecran : choix des clients et du vehicule --------------------------------

class CityMap extends CanvasLayer:
	signal customer_selected(index: int)
	signal start_pressed()
	signal switch_requested(index: int)
	signal closed()

	const MAP_SIZE := Vector2(300, 150)

	var city: City
	var first := false
	var _column: VBoxContainer
	var _map: MapView
	var _start_button: Button
	var _switch_button: Button
	var _highlight := -1
	var _closed := false

	class MapView extends Control:
		var city: City
		var highlight := -1

		## Monde -> pixels de la carte : etirement libre par axe (comme la
		## MiniMap), la carte n'a pas le meme format que la ville
		func _to_map(pos: Vector2) -> Vector2:
			return pos / City.WORLD_SIZE * size

		func _draw() -> void:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.05, 0.14))
			for i in City.GRID:
				var p: float = City.MARGIN + i * City.CELL
				var x: float = p / City.WORLD_SIZE * size.x
				var y: float = p / City.WORLD_SIZE * size.y
				draw_rect(Rect2(Vector2(x - 2, 0), Vector2(4, size.y)), Color(0.16, 0.2, 0.34))
				draw_rect(Rect2(Vector2(0, y - 2), Vector2(size.x, 4)), Color(0.16, 0.2, 0.34))
			draw_rect(Rect2(_to_map(city.DEPOT) - Vector2(3, 3), Vector2(7, 7)), Ui.COLOR_GOLD)
			for k in range(city._route.size() - 1):
				var a := _to_map(city._inter(city._route[k]))
				var b := _to_map(city._inter(city._route[k + 1]))
				if absf(a.x - b.x) < 0.5:
					draw_rect(Rect2(Vector2(a.x - 1, minf(a.y, b.y)), Vector2(2, absf(a.y - b.y) + 1)), Ui.COLOR_GOLD)
				else:
					draw_rect(Rect2(Vector2(minf(a.x, b.x), a.y - 1), Vector2(absf(a.x - b.x) + 1, 2)), Ui.COLOR_GOLD)
			for i in city._customers.size():
				var c: Dictionary = city._customers[i]
				var color: Color = GlobalGame.VEHICLES[city._vehicles[c.vehicle].kind].color
				if c.done:
					color = Color(0.35, 0.38, 0.5)
				var p: Vector2 = _to_map(c.pos)
				draw_rect(Rect2(p - Vector2(2, 2), Vector2(5, 5)), color)
				if i == highlight:
					Ui.draw_pixel_ellipse(self, p, 6, 5, Ui.COLOR_GOLD, true)
			if city._current >= 0:
				draw_rect(Rect2(_to_map(city._vehicles[city._current].pos) - Vector2(2, 2), Vector2(4, 4)), Color.WHITE)
			draw_rect(Rect2(Vector2.ZERO, size), Ui.COLOR_OUTLINE, false, 1.0)

		func _gui_input(event: InputEvent) -> void:
			var click: Vector2 = Vector2.ZERO
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				click = event.position
			elif event is InputEventScreenTouch and event.pressed:
				click = event.position
			else:
				return
			# Le rapproche se fait en pixels de la carte (les axes ne sont pas
			# a la meme echelle)
			var best := -1
			var best_d := 12.0
			for i in city._customers.size():
				var c: Dictionary = city._customers[i]
				if c.done or (city._started and c.vehicle != city._current):
					continue
				var d: float = _to_map(c.pos).distance_to(click)
				if d < best_d:
					best_d = d
					best = i
			if best >= 0:
				city.select_customer(best)
				highlight = best
				queue_redraw()

	func _ready() -> void:
		layer = 16
		var root := Control.new()
		root.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(root)
		_column = Ui.overlay_panel(root, "CITY_MAP_TITLE", 320)
		_map = MapView.new()
		_map.city = city
		_map.custom_minimum_size = MAP_SIZE
		_column.add_child(_map)
		var info := Ui.label("CITY_MAP_HELP", 8, Ui.COLOR_DIM)
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_column.add_child(info)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_switch_button = Ui.small_button("CITY_SWITCH")
		_switch_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_switch_button.pressed.connect(_on_switch)
		row.add_child(_switch_button)
		_start_button = Ui.small_button("CITY_START" if first else "CITY_CLOSE")
		_start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_start_button.pressed.connect(_on_primary)
		row.add_child(_start_button)
		_column.add_child(row)
		_refresh()

	func open() -> void:
		Ui.show_overlay(_column, true)

	func close() -> void:
		if _closed:
			return
		_closed = true
		Ui.show_overlay(_column, false)
		closed.emit()
		var tween := create_tween()
		tween.tween_interval(Ui.FADE_TIME * 2.0)
		tween.tween_callback(queue_free)

	func is_closed() -> bool:
		return _closed

	func _on_primary() -> void:
		if first and !city._started:
			if city._target < 0:
				GlobalAudio.play_sfx("empty")
				return
			start_pressed.emit()
		else:
			close()

	func _on_switch() -> void:
		var options: Array = city._switchable()
		if options.is_empty():
			GlobalAudio.play_sfx("empty")
			return
		# Vehicule suivant dans la liste des disponibles au depot
		switch_requested.emit(options[0])

	func _refresh() -> void:
		# On ne change de vehicule qu'en tournee, le vehicule courant vide et
		# un autre charge attendant au depot (_current = -1 avant le start)
		var can_switch := city._started and city._current >= 0 \
			and city._vehicles[city._current].boxes.is_empty() and !city._switchable().is_empty()
		_switch_button.disabled = !can_switch
		_start_button.text = "CITY_START" if first and !city._started else "CITY_CLOSE"
		_map.queue_redraw()

	func _process(_delta: float) -> void:
		_map.highlight = city._target
		_refresh()

	func _unhandled_input(event: InputEvent) -> void:
		if _closed:
			return
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			if !first or city._started:
				close()
			return
		if event.is_action_pressed("move_left") or event.is_action_pressed("move_right"):
			get_viewport().set_input_as_handled()
			_cycle(1 if event.is_action_pressed("move_right") else -1)
		elif event.is_action_pressed("action"):
			get_viewport().set_input_as_handled()
			if _highlight >= 0:
				city.select_customer(_highlight)
				_map.queue_redraw()

	func _cycle(step: int) -> void:
		var selectable := []
		for i in city._customers.size():
			var c: Dictionary = city._customers[i]
			if !c.done and (!city._started or c.vehicle == city._current):
				selectable.append(i)
		if selectable.is_empty():
			return
		var at := selectable.find(city._target)
		at = (at + step) % selectable.size() if at != -1 else 0
		_highlight = selectable[at]
		city.select_customer(_highlight)
		_map.queue_redraw()
