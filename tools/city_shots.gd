extends SceneTree

## Captures de la ville 3D jouee (avec affichage, pas en headless) :
##   godot --path . -s tools/city_shots.gd -- <dossier> [niveau]
## Le niveau choisit la ville (CityVariant) et le nombre de voitures.

var _out := "user://screenshots"
# City.tscn, non typee : les autoloads n'existent pas a la compilation de ce script
var _city: Node


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(name: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(_out.path_join(name + ".png"))
	print("shot ", name)


## Capture centree sur le vehicule, effets arretes
func _fx_shot(name: String, vehicle: Node2D) -> void:
	_city._snap_camera(vehicle.position)
	_city._world.sync()
	_city._world.reset_physics_interpolation()
	await _wait(0.3)
	await _shot(name)


## Pose le vehicule conduit et la camera (simulation arretee)
func _place(at: Vector2, heading: float) -> void:
	var vehicle = _city._vehicles[_city._current]
	vehicle.position = at
	vehicle.heading = heading
	_city._camera.position = _city._clamp_view(at)


func _run() -> void:
	seed(4)
	var global_game := root.get_node("GlobalGame")
	# L'arrestation enregistre un score : pas dans celui du joueur
	global_game.scores_path = "user://shots_scores.cfg"
	var progress := root.get_node("GlobalProgress")
	progress.progress_path = "user://shots_progress.cfg"
	progress.load_progress()
	var fleet: Array = []
	var i := 0
	for kind in ["truck_big", "car", "scooter"]:
		var boxes: Array = []
		for k in 3:
			boxes.append({"ca": 10 + 5 * k, "address": Vector2(fmod(0.13 + 0.29 * i, 1.0), fmod(0.71 + 0.23 * i, 1.0))})
			i += 1
		fleet.append({"kind": kind, "boxes": boxes})
	global_game.delivery_fleet.assign(fleet)
	if OS.get_cmdline_user_args().size() > 1:
		global_game.level = int(OS.get_cmdline_user_args()[1])
	var blocks := CityVariant.blocks(global_game.level)
	change_scene_to_file("res://src/Levels/City.tscn")
	await _wait(0.8)
	_city = current_scene
	await _shot("1_picker")
	_city.map_enabled = false
	_city._picker.confirm()
	await _wait(2.5)
	await _wait(1.0)
	print("images par seconde au depot : ", Engine.get_frames_per_second())
	await _shot("2_depot")

	_city.set_physics_process(false)
	_place(_city.inter(Vector2i(2, 2)), PI / 2)
	await _wait(3.0)
	print("images par seconde au carrefour (2,2) : ", Engine.get_frames_per_second())
	await _shot("3_carrefour")
	_place(Vector2(_city.WORLD_SIZE - 30.0, _city.inter(Vector2i(0, 1)).y), 0.0)
	await _wait(0.5)
	await _shot("4_bord")
	_place(_city.inter(Vector2i(2, 3)), PI / 4)
	await _wait(0.5)
	await _shot("5_diagonale")

	# Un client du vehicule conduit, vu sans le livrer puis livre
	var customer: Dictionary = _city._customers.filter(func(c): return c.vehicle == _city._current)[0]
	_place(customer.pos + Vector2(90, 0), 0.0)
	_city._camera.position = _city._clamp_view(customer.pos)
	await _wait(0.5)
	await _shot("6_client")
	# Livraison a pied : arret dans la voie, devant la porte
	var driven = _city._vehicles[_city._current]
	var lane: Vector2 = Vector2(customer.pos.x + 24.0, _city.inter(customer.ci).y + 18.0)
	_place(lane, 0.0)
	_city._camera.position = _city._clamp_view(customer.pos)
	_city._get_out()
	_city._refresh_hint()
	_city._world.reset_physics_interpolation()
	await _wait(0.5)
	await _shot("6a_descendu")
	_city._gordon.position = customer.pos + Vector2(14, 0)
	_city._gordon.carrying = true
	_city._gordon.reset_physics_interpolation()
	_city._world.reset_physics_interpolation()
	await _wait(0.5)
	await _shot("6b_porte")
	_city._gordon.position = customer.pos
	_city._gordon.reset_physics_interpolation()
	_city.interact()
	_city._refresh_hint()
	await _wait(0.15)
	await _shot("7_livraison")
	# Gordon ecarte, pour voir la coche (la camera ne bouge pas)
	_city._gordon.position = driven.position + Vector2(0, -12)
	_city._gordon.reset_physics_interpolation()
	await _wait(1.2)
	await _shot("7b_livre")
	_city._get_in()

	# Les trois feux, vehicule a la ligne d'arret, venant du sud
	var idx := Vector2i(2, 2)
	_place(_city.inter(idx) + Vector2(18, 56), -PI / 2)
	var names := ["rouge", "orange", "vert"]
	for state in 3:
		for k in 80:
			_city._time = k * 0.1 + 0.05
			if _city.light_state(idx, true) == state:
				break
		await _wait(0.5)
		await _shot("10_feu_" + names[state])

	# Mobilier : une rue bordee, le plus grand parc, puis la rue de nuit
	var street: Vector2 = _city.inter(Vector2i(2, 2)) + Vector2(92, 0)
	_place(street + Vector2(0, 18), 0.0)
	_city._camera.position = _city._clamp_view(street)
	await _wait(0.5)
	await _shot("15_rue")
	_city._world.apply_daylight(4)
	await _wait(0.4)
	await _shot("17_rue_nuit")
	_city._world.apply_daylight(1)
	var park: Vector2 = blocks.TREES[0].pos + Vector2(28, 26)
	_place(park + Vector2(-90, 0), PI / 2)
	_city._camera.position = _city._clamp_view(park)
	await _wait(0.5)
	await _shot("16_parc")

	# A l'arret puis lance a pleine vitesse, au meme endroit
	var at: Vector2 = _city.inter(Vector2i(2, 2))
	var vehicle = _city._vehicles[_city._current]
	_city._snap_camera(at)
	_place(at + Vector2(-40, 18), 0.0)
	_city._camera.position = at
	await _wait(0.5)
	await _shot("12_arret")
	vehicle.speed = _city.ZOOM_SPEED
	for k in 300:
		_city._update_camera(1.0 / 60.0)
	print("zoom a pleine vitesse : ", _city._camera.zoom.x)
	await _wait(0.5)
	await _shot("13_vitesse")
	vehicle.speed = 0.0

	# Parking : voiture conduite contre une voiture garee, puis contre la circulation
	var half = _city.body_half("car")
	var west: Vector2 = blocks.PARKED[0].pos
	for p in blocks.PARKED:
		if p.pos.x < west.x:
			west = p.pos
	_city._current = 1
	var mine = _city._vehicles[1]
	mine.state = 1
	mine.show()
	mine.modulate.a = 1.0
	mine.position = west - Vector2(half.x + half.y + 6.0, 0)
	mine.heading = 0.0
	mine.speed = 60.0
	for k in 20:
		mine.drive(1.0 / 60.0, 1.0, 0.0)
		_city._collide_vehicles(mine)
		if mine.knock != Vector2.ZERO:
			break
	mine.position.x = west.x - half.x - half.y
	_city._snap_camera(west + Vector2(20, 30))
	await _wait(0.5)
	await _shot("18_parking_contact")
	var car = _city._traffic[0]
	car.position = _city.inter(Vector2i(2, 2)) + Vector2(18, 0)
	car.rotation = 0.0
	mine.position = car.position - Vector2(half.x + half.y - 1.0, 0)
	mine.knock = Vector2.ZERO
	mine.speed = 0.0
	_city._collide_vehicles(mine)
	_city._snap_camera(car.position)
	await _wait(0.5)
	await _shot("19_contact_circulation")
	_city._current = 0

	# Effets : la vue est avancee a la main, image par image
	_city._current = 1
	# Le vehicule du depot qui vient d'etre conduit ne doit pas boucher la vue
	_city._vehicles[0].hide()
	_city._world.set_physics_process(false)
	_city.vehicle_activated.emit()
	var effects = _city._world.effects
	var dt := 1.0 / 60.0
	mine.position = _city.inter(Vector2i(2, 2)) + Vector2(-70, 14)
	mine.heading = 0.0
	mine.speed = 0.0
	mine.slip = 0.0
	mine.steering = 0.0
	mine.knock = Vector2.ZERO
	for k in 95:
		var steer := -1.0 if k >= 45 else 0.0
		var hand := k >= 80
		mine.drive(dt, 1.0, steer, hand)
		effects.step(dt, 1.0, hand)
	await _fx_shot("20_derapage", mine)
	# Choc de face contre un immeuble, depuis la chaussee
	_city.vehicle_activated.emit()
	mine.position = _city.inter(Vector2i(2, 2)) + Vector2(90, 0)
	mine.heading = -PI / 2
	mine.speed = 120.0
	mine.slip = 0.0
	mine.steering = 0.0
	for k in 90:
		mine.drive(dt, 1.0, 0.0)
		effects.step(dt, 1.0, false)
		if effects.debris_count() > 0:
			break
	for k in 16:
		effects.step(dt, 0.0, false)
	await _fx_shot("21_choc", mine)
	# Nuit : phares, et feux stop en freinant
	_city.vehicle_activated.emit()
	_city._world.apply_daylight(4)
	mine.position = _city.inter(Vector2i(2, 2)) + Vector2(-60, 18)
	mine.heading = 0.0
	mine.speed = 60.0
	mine.knock = Vector2.ZERO
	effects.step(dt, -1.0, false)
	await _fx_shot("22_phares_nuit", mine)
	_city._world.apply_daylight(1)
	_city._world.set_physics_process(true)
	_city._vehicles[0].show()
	_city._current = 0

	# Circulation : une file arretee au feu rouge
	var queued = null
	for k in 30000:
		_city._time += 1.0 / 60.0
		for c in _city._traffic:
			c.advance(1.0 / 60.0)
		for c in _city._traffic:
			if c.stopping and c.speed == 0.0 and _city._traffic.any(func(o): return o != c and o.from == c.from and o.to == c.to and o.speed == 0.0):
				queued = c
		if queued:
			break
	if queued:
		_city._snap_camera(queued.position)
		_city._world.sync()
		_city._world.reset_physics_interpolation()
		await _wait(0.5)
		await _shot("23_file_au_feu")
	else:
		print("aucune file trouvee")

	# Les quatre heures, a un carrefour a feux
	_city._snap_camera(at)
	for level in range(1, 5):
		_city._world.apply_daylight(level)
		await _wait(0.4)
		await _shot("14_niveau_%d" % level)
	_city._world.apply_daylight(1)

	_city._set_paused(true)
	await _wait(0.6)
	await _shot("8_pause")
	_city._set_paused(false)
	for c in _city._customers:
		c.done = true
	_city._end_stage()
	await _wait(1.5)
	await _shot("9_bilan")
	change_scene_to_file("res://src/Levels/City.tscn")
	global_game.delivery_fleet.assign(fleet)
	await _wait(0.8)
	_city = current_scene
	_city.map_enabled = false
	_city._picker.confirm()
	await _wait(0.5)
	_city.set_physics_process(false)
	# La voiture, police venant de cote : les deux tailles se comparent
	var arrested = _city._vehicles[1]
	arrested.state = 1
	_city._current = 1
	_place(_city.inter(Vector2i(2, 2)) + Vector2(18, 20), -PI / 2)
	await _wait(0.5)
	_city._red_faults = 2
	_city._red_light_fault(arrested, Vector2(1, 0))
	await _wait(2.3)
	await _shot("11_arrestation")
	print("appels de dessin : ", _city._view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
	quit()
