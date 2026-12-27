extends TestCase

## Rotation des villes (CityVariant) et scene City.tscn dans chacune.


func _load_city(level: int) -> City:
	GlobalGame.level = level
	GlobalGame.delivery_fleet.assign([
		{"kind": "car", "boxes": [{"ca": 30, "address": Vector2(0.5, 0.5)}]},
	])
	var city: City = load("res://src/Levels/City.tscn").instantiate()
	add_child(city)
	city.set_process(false)
	city.set_physics_process(false)
	return city


func after_each() -> void:
	GlobalGame.level = 1
	get_tree().paused = false
	await frames()


func test_three_cities_in_rotation() -> void:
	assert_eq(CityVariant.index(1), 0)
	assert_eq(CityVariant.index(4), CityVariant.index(1))
	assert_eq(CityVariant.blocks(1)["BUILDINGS"], CityBlocks.BUILDINGS)
	assert_eq(CityVariant.decor(1).resource_path, "res://src/Levels/City/CityDecor.tscn")
	for pair: Array in [[1, 2], [2, 3], [1, 3]]:
		assert_ne(CityVariant.blocks(pair[0])["BUILDINGS"], CityVariant.blocks(pair[1])["BUILDINGS"])
		assert_ne(CityVariant.ground(pair[0]), CityVariant.ground(pair[1]))
		assert_ne(CityVariant.roofs(pair[0]), CityVariant.roofs(pair[1]))


func test_the_scene_loads_one_city_only() -> void:
	for level in [1, 2, 3]:
		var city := _load_city(level)
		var blocks := CityVariant.blocks(level)
		var buildings: Array = blocks["BUILDINGS"]
		# Collisions : un sprite par immeuble, aux memes emprises que les volumes
		var sprites: Array[Sprite2D] = []
		for node in city.get_node("Decor/Buildings").get_children():
			if String(node.name).begins_with("Building"):
				sprites.append(node as Sprite2D)
		assert_eq(sprites.size(), buildings.size(), "niveau %d" % level)
		assert_eq(sprites[5].position, (buildings[5]["rect"] as Rect2).position)
		var ground := (city._world.get_node("Ground") as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial
		assert_eq(ground.get_shader_parameter("tex"), CityVariant.ground(level))
		assert_eq(city._world.get_node("Parked").get_child_count(), (blocks["PARKED"] as Array).size())
		assert_eq(city._parked, blocks["PARKED"])
		city.queue_free()
		await frames()


func test_every_customer_marker_is_reachable() -> void:
	var half := City.body_half("car")
	for level in [1, 2, 3]:
		var city := _load_city(level)
		var blocks := CityVariant.blocks(level)
		var blocked := 0
		for x in City.GRID:
			for y in City.GRID:
				var at := city._customer_pos(Vector2i(x, y))
				for block: Dictionary in blocks["BUILDINGS"]:
					if (block["rect"] as Rect2).grow(CityGordon.RADIUS).has_point(at):
						blocked += 1
				for parked: Dictionary in blocks["PARKED"]:
					var reach := half + Vector2.ONE * CityGordon.RADIUS
					if Rect2((parked["pos"] as Vector2) - reach, reach * 2.0).has_point(at):
						blocked += 1
		assert_eq(blocked, 0, "ville du niveau %d : balises bloquees" % level)
		city.queue_free()
		await frames()
