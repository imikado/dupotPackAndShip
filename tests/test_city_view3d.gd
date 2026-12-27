extends TestCase

## Ville 3D : camera a la verticale et meshes des immeubles.

const TRAFFIC_LIGHTS := preload("res://src/Levels/City/TrafficLights.gd")

var _viewport: SubViewport
var _world: City3D


func before_each() -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(720, 405)
	_viewport.own_world_3d = true
	add_child(_viewport)
	_world = load("res://src/Levels/City/View3D/City3D.tscn").instantiate()
	_viewport.add_child(_world)


func after_each() -> void:
	_viewport.queue_free()
	await frames()


func test_camera_height() -> void:
	assert_almost(City3D.camera_height(5.0 / 3.0, 60.0), 140.3, 0.05)


func test_ground_points_project_like_the_2d_view() -> void:
	var zoom := 5.0 / 3.0
	var focus := Vector2(480, 700)
	_world.look_at_ground(focus, zoom)
	_world.camera.reset_physics_interpolation()
	await frames(2)
	for offset: Vector2 in [Vector2.ZERO, Vector2(-144, -81), Vector2(144, 81), Vector2(37, -52)]:
		var point := focus + offset
		var on_screen := _world.camera.unproject_position(Vector3(point.x, 0, point.y)) * (City.VIEW.x / _viewport.size.x)
		var expected := offset * zoom + City.VIEW / 2.0
		assert_true(on_screen.distance_to(expected) <= 0.1, "%s au lieu de %s" % [on_screen, expected])


func test_one_mesh_per_texture() -> void:
	var count := _world.get_node("Buildings").get_child_count()
	assert_between(count, 1, 13)


func _load_city() -> City:
	GlobalGame.delivery_fleet.assign([
		{"kind": "car", "boxes": [{"ca": 30, "address": Vector2(0.99, 0.5)}]},
		{"kind": "scooter", "boxes": [{"ca": 10, "address": Vector2(0.2, 0.2)}]},
	])
	var city: City = load("res://src/Levels/City.tscn").instantiate()
	add_child(city)
	city.set_process(false)
	city.set_physics_process(false)
	city._world.set_physics_process(false)
	city.map_enabled = false
	return city


func _actor(city: City, node: Node2D) -> ActorSprite3D:
	for actor: ActorSprite3D in city._world.get_node("Actors").get_children():
		if actor.source == node:
			return actor
	return null


func test_actors_follow_the_simulation() -> void:
	var city := _load_city()
	city.start_stage()
	var vehicle := city._vehicles[0]
	vehicle.position = Vector2(480, 700)
	vehicle.heading = 0.7
	for car in city._traffic:
		car.advance(0.5)
	city._world.sync()
	var nodes: Array = city._vehicles + city._traffic
	assert_eq(city._world.get_node("Actors").get_child_count(), nodes.size())
	for node: Node2D in nodes:
		var actor := _actor(city, node)
		assert_true(Vector2(actor.position.x, actor.position.z).distance_to(node.position) < 0.001)
	assert_almost(angle_difference(_actor(city, vehicle).rotation.y, -(vehicle.heading + PI / 2)), 0.0, 0.001)
	city.queue_free()
	await frames()


func test_gone_vehicle_is_hidden() -> void:
	var city := _load_city()
	var vehicle := city._vehicles[0]
	vehicle.state = CityVehicle.State.DONE
	vehicle.hide()
	city._world.sync()
	assert_false(_actor(city, vehicle).visible)
	city.queue_free()
	await frames()


func test_lights_at_every_other_crossing_follow_the_state() -> void:
	var city := _load_city()
	var lights: TrafficLights3D = city._world.get_node("Lights").get_child(0)
	assert_eq(lights.lights.size(), 24)
	for step in 4:
		city._time = City.LIGHT_CYCLE * 0.27 * step
		city._world.sync()
		var wrong := 0
		for light in lights.lights:
			var idx: Vector2i = light.idx
			var state := city.light_state(idx, light.north_south)
			var material := (light.face as MeshInstance3D).material_override as ShaderMaterial
			var texture: Texture2D = material.get_shader_parameter("tex")
			if !CityLayout.has_lights(idx) or !texture.resource_path.ends_with(TrafficLights3D.TEXTURES[state]):
				wrong += 1
			for key: String in ["band", "glow"]:
				var flat := (light[key] as MeshInstance3D).material_override as StandardMaterial3D
				if !Color(flat.albedo_color, 1.0).is_equal_approx(TRAFFIC_LIGHTS.LAMPS[state]):
					wrong += 1
		assert_eq(wrong, 0, "feux faux au pas %d" % step)
	city.queue_free()
	await frames()


func test_each_approach_has_its_own_light() -> void:
	var city := _load_city()
	var lights: TrafficLights3D = city._world.get_node("Lights").get_child(0)
	var dirs := {}
	var wrong_axis := 0
	var off_lane := 0
	var over_cross := 0
	var pole_on_road := 0
	var in_building := 0
	for light in lights.lights:
		var idx: Vector2i = light.idx
		var dir: Vector2 = light.dir
		var right := -dir.orthogonal()
		var center := city.inter(idx)
		dirs.get_or_add(idx, {})[dir] = true
		if light.north_south != (dir.x == 0.0):
			wrong_axis += 1
		for key: String in ["band", "glow"]:
			var strip: MeshInstance3D = light[key]
			var size := (strip.mesh as PlaneMesh).size
			var at := Vector2(strip.position.x, strip.position.z) - center
			# Dans la voie d'arrivee, avant le carrefour
			if at.dot(right) - size.x / 2.0 < 0.0 or at.dot(right) + size.x / 2.0 > City.ROAD_W / 2.0 \
					or at.dot(dir) + size.y / 2.0 > -City.ROAD_W / 2.0:
				off_lane += 1
		var face: MeshInstance3D = light.face
		var from := Vector2(face.position.x, face.position.z) - center
		var casing := TrafficLights3D.CASING
		# Boitier au-dessus de la voie d'arrivee, hors de la rue de travers
		if from.dot(right) - casing.x / 2.0 < 0.0 or from.dot(right) + casing.x / 2.0 > City.ROAD_W / 2.0:
			off_lane += 1
		if from.dot(dir) + casing.y / 2.0 > -City.ROAD_W / 2.0:
			over_cross += 1
		# Poteau sur le trottoir, dans aucun immeuble des trois villes
		var pole: MeshInstance3D = light.pole
		var foot := Vector2(pole.position.x, pole.position.z)
		var width := TrafficLights3D.POLE_WIDTH
		if absf((foot - center).dot(right)) - width / 2.0 < City.ROAD_W / 2.0 \
				or absf((foot - center).dot(dir)) - width / 2.0 < City.ROAD_W / 2.0:
			pole_on_road += 1
		var base := Rect2(foot - Vector2.ONE * width / 2.0, Vector2.ONE * width)
		for level in [1, 2, 3]:
			for block: Dictionary in CityVariant.blocks(level)["BUILDINGS"]:
				if (block["rect"] as Rect2).intersects(base):
					in_building += 1
	assert_eq(dirs.size(), 6)
	for idx: Vector2i in dirs:
		assert_eq(dirs[idx].size(), 4)
	assert_eq(wrong_axis, 0, "axe")
	assert_eq(off_lane, 0, "bandes hors de la voie d'arrivee")
	assert_eq(over_cross, 0, "boitier sur la rue de travers")
	assert_eq(pole_on_road, 0, "poteau sur la chaussee")
	assert_eq(in_building, 0, "boitiers dans un immeuble")
	city.queue_free()
	await frames()


func test_lights_hang_horizontally_over_the_lane() -> void:
	var city := _load_city()
	var lights: TrafficLights3D = city._world.get_node("Lights").get_child(0)
	var wrong := 0
	for light in lights.lights:
		var face: MeshInstance3D = light.face
		var size := (face.mesh as PlaneMesh).size
		# En travers pour le conducteur (x local), en hauteur au-dessus des vehicules
		var right: Vector2 = -(light.dir as Vector2).orthogonal()
		var across := Vector2(face.basis.x.x, face.basis.x.z)
		if size.x <= size.y or across.dot(right) < 0.99 \
				or face.position.y < TrafficLights3D.POLE_HEIGHT - 1.0 or face.position.y <= ActorSprite3D.HEIGHT:
			wrong += 1
		# Face inclinee vers le conducteur, mais encore visible d'en haut
		var toward := face.basis.y.dot(Vector3(-light.dir.x, 0.0, -light.dir.y))
		if toward < 0.5 or face.basis.y.y < 0.5:
			wrong += 1
		# Faisceau de la lampe allumee vers le vehicule, jusqu'au sol, dans sa voie
		var beam: MeshInstance3D = light.beam
		var bounds := beam.transform * beam.mesh.get_aabb()
		var tip := beam.transform * Vector3(0.0, 0.0, beam.mesh.get_aabb().end.z)
		if (tip - face.position).dot(Vector3(-light.dir.x, 0.0, -light.dir.y)) < 30.0 \
				or bounds.position.y < 0.0 or beam.mesh != lights._beams[light.state]:
			wrong += 1
	assert_eq(wrong, 0, "boitiers")
	assert_true(TrafficLights3D.CASING.x <= 18.0 and TrafficLights3D.CASING.y <= 8.0, "taille du boitier")
	# Rouge allume a gauche, vert a droite
	var red: Image = (load(TrafficLights3D.DIR + TrafficLights3D.TEXTURES[0]) as Texture2D).get_image()
	var green: Image = (load(TrafficLights3D.DIR + TrafficLights3D.TEXTURES[2]) as Texture2D).get_image()
	assert_true(red.get_pixel(3, 4).get_luminance() > red.get_pixel(13, 4).get_luminance(), "rouge a gauche")
	assert_true(green.get_pixel(13, 4).get_luminance() > green.get_pixel(3, 4).get_luminance(), "vert a droite")
	city.queue_free()
	await frames()


func test_customers_shown_for_the_driven_vehicle_only() -> void:
	var city := _load_city()
	city.start_stage()
	city._world.sync()
	var markers := city._world.get_node("Customers").get_children()
	assert_eq(markers.size(), city._customers.size())
	for i in markers.size():
		var marker: CustomerMarker3D = markers[i]
		assert_eq(marker.visible, city._customers[i].vehicle == city._current)
	var first: CustomerMarker3D = markers[0]
	assert_true(first.arrow.visible and first.ring.visible and !first.box.visible and !first.check.visible)
	first.source.done = true
	city._world.sync()
	assert_false(first.arrow.visible or first.ring.visible)
	assert_true(first.box.visible and first.check.visible)
	city.queue_free()
	await frames()


func test_daylight_follows_the_level() -> void:
	var city := _load_city()
	var buildings := city._world.get_node("Buildings")
	var wall := (buildings.get_node("Wall0") as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial
	var roofs := (buildings.get_node("Roofs") as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial
	var box := city._world.get_node("Customers").get_child(0).box.material_override as ShaderMaterial
	# Jour, nuit, fin d'apres-midi, nuit, puis on recommence
	var hours := {1: 0, 2: 2, 3: 1, 4: 2, 5: 0, 6: 2}
	for level: int in hours:
		city._world.apply_daylight(level)
		var hour: int = hours[level]
		assert_eq(wall.get_shader_parameter("tint"), City3D.DAY_TINTS[hour])
		assert_eq(wall.get_shader_parameter("night"), City3D.DAY_NIGHTS[hour])
	assert_eq(roofs.get_shader_parameter("night"), null)
	assert_eq(box.get_shader_parameter("tint"), null)
	city._world.apply_daylight(1)
	assert_eq(wall.get_shader_parameter("tint"), Color.WHITE)
	city.queue_free()
	await frames()


func test_delivery_text_stays_on_screen() -> void:
	var city := _load_city()
	city.start_stage()
	var customer: Dictionary = city._customers[0]
	assert_true(customer.pos.x > 900.0, "client a l'est du monde")
	city._vehicles[0].position = customer.pos
	city._snap_camera(customer.pos)
	# Calcule avant : la derniere livraison du vehicule replace la camera au depot
	var expected := city._to_screen(customer.pos + Vector2(0, -16))
	city._deliver(customer)
	var labels := city.get_children().filter(func(n): return n is Label)
	# Dernier colis du vehicule : montant du client, et temps offert pres du chrono
	var extra: String = city.tr("CITY_EXTRA_TIME") % int(City.RETURN_BONUS)
	assert_eq(labels.size(), 2 if city._returning else 1)
	for l: Label in labels:
		assert_true(Rect2(Vector2.ZERO, City.VIEW).encloses(Rect2(l.position, l.size)) or l.text != extra)
	labels = labels.filter(func(n): return n.text != extra)
	assert_eq(labels.size(), 1)
	var label: Label = labels[0]
	assert_true(Rect2(Vector2.ZERO, City.VIEW).has_point(label.position + label.size / 2.0))
	assert_true((label.position + label.size / 2.0).distance_to(expected) < 2.0)
	city.queue_free()
	await frames()


func test_vehicles_are_sprites_without_outline() -> void:
	var city := _load_city()
	city.start_stage()
	city._world.sync()
	var actors: Array = city._world.get_node("Actors").get_children() + city._world.get_node("Parked").get_children()
	for actor: ActorSprite3D in actors:
		assert_false(actor is VehicleModel3D)
		var meshes := actor.get_children()
		# Le scooter du joueur a en plus Gordon, son profil couche et son ombre
		assert_eq(meshes.size(), 5 if actor is ScooterSprite3D else 2, "le sprite et son ombre")
		for mesh: MeshInstance3D in meshes:
			assert_true(mesh.mesh is PlaneMesh)
	assert_false(load("res://src/Levels/City/View3D/sprite.gdshader").code.contains("outline"))
	city.queue_free()
	await frames()


# Decalage de l'ombre dans le monde (x, z), rotation du vehicule comprise
func _shadow_shift(actor: ActorSprite3D) -> Vector2:
	var shift := actor.basis * actor._shadow.position
	return Vector2(shift.x, shift.z)


func test_taller_vehicles_cast_a_longer_shadow() -> void:
	var truck := CityVehicle.create("truck_big")
	var scooter := CityVehicle.create("scooter")
	var shifts: Array[Vector2] = []
	for vehicle: CityVehicle in [truck, scooter]:
		var actor := ActorSprite3D.new(vehicle, CityVehicle.texture_of(vehicle.kind),
				CityVehicle.region_of(vehicle.kind))
		add_child(actor)
		actor.place(Vector2.ZERO, 0.0)
		var before := _shadow_shift(actor)
		assert_true(before.x > 0.0 and before.y > 0.0, vehicle.kind)
		for angle: float in [PI / 2, PI, -2.0]:
			actor.place(Vector2.ZERO, angle)
			assert_true(_shadow_shift(actor).distance_to(before) < 0.001, vehicle.kind)
		shifts.append(before)
		actor.queue_free()
		vehicle.free()
	assert_true(shifts[0].length() > shifts[1].length())
	await frames()


func test_parked_cars_have_their_sprite() -> void:
	var city := _load_city()
	var parked := city._world.get_node("Parked").get_children()
	assert_true(!parked.is_empty())
	assert_eq(parked.size(), CityBlocks.PARKED.size())
	for i in parked.size():
		var at: Vector2 = CityBlocks.PARKED[i]["pos"]
		var actor: ActorSprite3D = parked[i]
		assert_true(actor.visible and Vector2(actor.position.x, actor.position.z).distance_to(at) < 0.001)
	city.queue_free()
	await frames()


func test_props_match_the_data() -> void:
	var props := _world.get_node("Props")
	var poles := TrafficLights3D.pole_spots()
	var expected := {"tree_big": 0, "tree": 0, "lamp": 0, "bench": 0, "bin": 0, "hydrant": 0}
	for tree in CityBlocks.TREES:
		if !CityProps.hides_pole(tree["pos"], poles):
			expected.tree_big += 1
	for item in CityBlocks.FURNITURE:
		if !CityProps.hides_pole(item["pos"], poles):
			expected[item["kind"]] += 1
	for kind: String in expected:
		var multimesh := (props.get_node(kind) as MultiMeshInstance3D).multimesh
		assert_eq(multimesh.instance_count, expected[kind], kind)
		assert_true(multimesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() <= 180, "%s : 60 triangles au plus" % kind)
	assert_eq((props.get_node("halo") as MultiMeshInstance3D).multimesh.instance_count, expected.lamp)


func test_no_prop_on_the_road() -> void:
	var placed := CityProps.transforms()
	for kind: String in placed:
		for at: Transform3D in placed[kind]:
			var gap := CityProps.to_street(Vector2(at.origin.x, at.origin.z))
			assert_true(gap.length() >= City.ROAD_W / 2.0, "%s en %s" % [kind, at.origin])
	# La tete d'un lampadaire penche vers la rue sans depasser sur la chaussee
	for lamp: Transform3D in placed.lamp:
		var foot := Vector2(lamp.origin.x, lamp.origin.z)
		var head := lamp * Vector3(0.0, 0.0, -CityProps.LAMP_REACH)
		var toward := CityProps.to_street(foot).normalized()
		assert_true((Vector2(head.x, head.z) - foot).normalized().dot(toward) > 0.99, "bras vers la rue")


func test_no_prop_next_to_a_traffic_light() -> void:
	var poles := TrafficLights3D.pole_spots()
	assert_true(!poles.is_empty())
	var placed := CityProps.transforms()
	for kind: String in placed:
		for at: Transform3D in placed[kind]:
			var pos := Vector2(at.origin.x, at.origin.z)
			for pole in poles:
				assert_true(pos.distance_to(pole) >= 24.0, "%s en %s cache un feu" % [kind, pos])


func _drive(city: City, ticks: int, steer: float, handbrake: bool) -> void:
	var vehicle := city._vehicles[city._current]
	for i in ticks:
		vehicle.drive(1.0 / 60.0, 1.0, steer, handbrake)
		city._world.effects.step(1.0 / 60.0, 1.0, handbrake)


func test_no_skid_in_a_straight_line() -> void:
	var city := _load_city()
	city.start_stage()
	city._vehicles[0].position = city.inter(Vector2i(1, 2))
	city._vehicles[0].heading = 0.0
	_drive(city, 60, 0.0, false)
	assert_eq(city._world.effects.skid_count(), 0)
	city.queue_free()
	await frames()


func test_skid_pool_is_bounded_and_no_node_is_created() -> void:
	var city := _load_city()
	city.start_stage()
	var effects := city._world.effects
	var nodes := effects.find_children("*", "", true, false).size()
	var vehicle := city._vehicles[0]
	for i in 600:
		vehicle.position = city.inter(Vector2i(2, 2)) + Vector2.from_angle(i * 0.1) * 30.0
		vehicle.speed = 100.0
		vehicle.slip = 0.5
		effects.step(1.0 / 60.0, 1.0, true)
	assert_eq(effects.skid_count(), CityEffects.SKID_MAX)
	assert_between(effects.puff_count(), 1, CityEffects.PUFF_MAX)
	assert_eq(effects.find_children("*", "", true, false).size(), nodes)
	city.queue_free()
	await frames()


func test_effects_cleared_for_the_next_vehicle() -> void:
	var city := _load_city()
	city.start_stage()
	var effects := city._world.effects
	var vehicle := city._vehicles[0]
	vehicle.position = city.inter(Vector2i(2, 2))
	vehicle.heading = 0.0
	_drive(city, 60, 1.0, false)
	_drive(city, 10, 1.0, true)
	city._on_crash(2.0)
	assert_true(effects.skid_count() > 0)
	assert_true(effects.puff_count() > 0)
	assert_eq(effects.debris_count(), CityEffects.DEBRIS_PER_CRASH)
	city._next_vehicle()
	assert_eq(effects.skid_count(), 0)
	assert_eq(effects.puff_count(), 0)
	assert_eq(effects.debris_count(), 0)
	city.queue_free()
	await frames()


func test_brake_lights_and_headlights() -> void:
	var city := _load_city()
	city.start_stage()
	var effects := city._world.effects
	var vehicle := city._vehicles[0]
	vehicle.speed = 60.0
	effects.step(1.0 / 60.0, 1.0, false)
	assert_false(effects.braking_shown())
	effects.step(1.0 / 60.0, -1.0, false)
	assert_true(effects.braking_shown())
	city._world.apply_daylight(1)
	assert_false(effects._beams[0].visible)
	city._world.apply_daylight(4)
	assert_true(effects._beams[0].visible)
	city.queue_free()
	await frames()


func test_gordon_and_rear_arrow_on_foot() -> void:
	var city := _load_city()
	city.start_stage()
	var gordon: GordonSprite3D = city._world.get_node("Gordon")
	var arrow: MeshInstance3D = city._world.get_node("RearArrow")
	city._world.sync()
	assert_false(gordon.visible or arrow.visible)
	city._get_out()
	city._world.sync()
	assert_true(gordon.visible and arrow.visible and !gordon.carton.visible)
	assert_eq(Vector2(gordon.position.x, gordon.position.z), city._gordon.position)
	assert_almost(arrow.position.x, city._rear_point().x, 0.01)
	var material: ShaderMaterial = gordon.body.material_override
	var empty_handed: Vector4 = material.get_shader_parameter("region")
	city._gordon.carrying = true
	city._world.sync()
	assert_true(gordon.carton.visible and !arrow.visible)
	assert_true(material.get_shader_parameter("region") != empty_handed, "image les bras tendus")
	# La vue tourne avec le cap, le carton reste devant
	for heading: float in [0.0, PI / 2, PI, -PI / 2]:
		city._gordon.heading = heading
		city._world.sync()
		assert_almost(angle_difference(gordon.rotation.y, -(heading + PI / 2)), 0.0, 0.001)
		var ahead := gordon.to_global(gordon.carton.position) - gordon.global_position
		assert_true(Vector2(ahead.x, ahead.z).normalized().dot(Vector2.from_angle(heading)) > 0.99,
				"carton devant au cap %s" % heading)
	city._get_in()
	city._world.sync()
	assert_false(gordon.visible or arrow.visible)
	city.queue_free()
	await frames()


func _tint_of(mesh: MeshInstance3D) -> Color:
	return (mesh.material_override as ShaderMaterial).get_shader_parameter("tint")


func test_gordon_rides_the_driven_scooter_only() -> void:
	var city := _load_city()
	var scooter := city._vehicles[1]
	var actor := _actor(city, scooter) as ScooterSprite3D
	assert_false(_actor(city, city._vehicles[0]) is ScooterSprite3D, "la voiture n'a pas de pilote")
	city.start_stage([1, 0])
	city._world.sync()
	assert_true(actor.rider.visible and !actor.lying.visible)
	city._get_out()
	city._world.sync()
	assert_false(actor.rider.visible, "Gordon a pied")
	city.queue_free()
	await frames()
	city = _load_city()
	city.start_stage([0, 1])
	city._world.sync()
	assert_false((_actor(city, city._vehicles[1]) as ScooterSprite3D).rider.visible, "scooter gare")
	city.queue_free()
	await frames()


func test_fallen_scooter_shows_its_side_without_lights() -> void:
	var city := _load_city()
	city.start_stage([1, 0])
	var scooter := city._vehicles[1]
	var actor := _actor(city, scooter) as ScooterSprite3D
	var effects := city._world.effects
	city._world.apply_daylight(2)
	effects.step(1.0 / 60.0, 0.0, false)
	assert_true(effects._beams[0].visible, "phares la nuit")
	scooter.fallen = true
	city._get_out()
	city._gordon.carrying = true
	city._world.sync()
	effects.step(1.0 / 60.0, 0.0, false)
	assert_true(actor.lying.visible and actor.lying_shadow.visible)
	assert_false(actor._body.visible or actor._shadow.visible or actor.rider.visible)
	assert_false(effects._beams[0].visible or effects.braking_shown())
	var arrow: MeshInstance3D = city._world.get_node("RearArrow")
	assert_true(arrow.visible)
	assert_almost(arrow.position.x, scooter.position.x, 0.01)
	# L'avant du profil (+X) reste vers le cap
	for heading: float in [0.0, PI / 2, PI]:
		scooter.heading = heading
		city._world.sync()
		var nose := actor.lying.global_basis.x
		assert_true(Vector2(nose.x, nose.z).dot(Vector2.from_angle(heading)) > 0.99, "cap %s" % heading)
	var night: Color = City3D.DAY_TINTS[2]
	for mesh: MeshInstance3D in [actor._body, actor.rider, actor.lying]:
		assert_eq(_tint_of(mesh), night)
	city.queue_free()
	await frames()


func test_each_pose_shows_its_image() -> void:
	var city := _load_city()
	city.start_stage()
	city._get_out()
	var gordon: GordonSprite3D = city._world.get_node("Gordon")
	var material: ShaderMaterial = gordon.body.material_override
	var sprite := city._gordon.get_node("Sprite") as Sprite2D
	for pose: CityGordon.Pose in [CityGordon.Pose.THROWN, CityGordon.Pose.DOWN, CityGordon.Pose.RISING,
			CityGordon.Pose.WALK]:
		city._gordon.pose = pose
		city._world.sync()
		var walking := pose == CityGordon.Pose.WALK
		var column := 0 if walking else (2 if pose == CityGordon.Pose.RISING else 1)
		var sheet: Texture2D = CityGordon.WALK_SHEET if walking else CityGordon.SCOOTER_SHEET
		assert_eq(sprite.texture, sheet)
		assert_eq(sprite.frame_coords, Vector2i(column, 0))
		var region: Vector4 = material.get_shader_parameter("region")
		assert_almost(region.x, column / float(sprite.hframes), 0.001)
		assert_almost(region.z, 1.0 / sprite.hframes, 0.001)
	city.queue_free()
	await frames()
