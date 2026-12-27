extends TestCase

## Donnees de la ville 3D (CityBlocks, genere) comparees a la scene 2D.

# Largeur d'une rue (ROAD de tools/citySprites.py)
const ROAD := 72.0


func test_buildings_match_the_2d_decor() -> void:
	var decor: Node2D = load("res://src/Levels/City/CityDecor.tscn").instantiate()
	var sprites: Array[Sprite2D] = []
	for node in decor.get_node("Buildings").get_children():
		if String(node.name).begins_with("Building"):
			sprites.append(node as Sprite2D)
	assert_eq(CityBlocks.BUILDINGS.size(), 423)
	assert_eq(sprites.size(), CityBlocks.BUILDINGS.size())
	var wrong := 0
	for i in mini(sprites.size(), CityBlocks.BUILDINGS.size()):
		var rect: Rect2 = CityBlocks.BUILDINGS[i]["rect"]
		if rect != Rect2(sprites[i].position, sprites[i].region_rect.size):
			wrong += 1
		if (CityBlocks.BUILDINGS[i]["roof"] as Rect2).size != rect.size:
			wrong += 1
	assert_eq(wrong, 0, "immeubles decales entre CityBlocks et CityDecor.tscn")
	decor.free()


func test_trees_and_heights() -> void:
	assert_eq(CityBlocks.TREES.size(), 12)
	for block in CityBlocks.BUILDINGS:
		var height: float = block["height"]
		assert_true(height <= 84.0 and fmod(height, 12.0) == 0.0, "hauteur %s" % height)


func test_no_building_on_the_depot_yard_or_parking_spots() -> void:
	# Cour du depot et ses deux rangees de places
	for block in CityBlocks.BUILDINGS:
		var rect: Rect2 = block["rect"]
		assert_false(rect.intersects(CityLayout.DEPOT_YARD), "immeuble dans la cour : %s" % rect)
		for i in 8:
			var spot := City.PARK_ORIGIN + Vector2((i % 4) * 20.0, (i / 4) * 40.0)
			assert_false(rect.has_point(spot), "immeuble sur une place : %s" % rect)


## Villes 1 et 2 (Variant<n>/) : memes controles, sans figer leur nombre
## d'immeubles
func test_variants_match_their_decor_and_keep_streets_free() -> void:
	for variant in [1, 2]:
		var dir := "res://src/Levels/City/Variant%d/" % variant
		var data: Script = load(dir + "CityBlocks%d.gd" % variant)
		var constants: Dictionary = data.get_script_constant_map()
		var buildings: Array = constants["BUILDINGS"]
		var decor: Node2D = load(dir + "CityDecor.tscn").instantiate()
		var sprites: Array[Sprite2D] = []
		for node in decor.get_node("Buildings").get_children():
			if String(node.name).begins_with("Building"):
				sprites.append(node as Sprite2D)
		assert_true(buildings.size() > 100, "ville %d trop vide" % variant)
		assert_eq(sprites.size(), buildings.size())
		assert_eq((constants["TREES"] as Array).size(), 12)
		assert_false((constants["FURNITURE"] as Array).is_empty())
		assert_false((constants["PARKED"] as Array).is_empty())
		var roofs: Texture2D = load(dir + "roofs.png")
		var wrong := 0
		var tall := 0
		var on_road := 0
		var in_depot := 0
		for i in mini(sprites.size(), buildings.size()):
			var rect: Rect2 = buildings[i]["rect"]
			var roof: Rect2 = buildings[i]["roof"]
			var height: float = buildings[i]["height"]
			if rect != Rect2(sprites[i].position, sprites[i].region_rect.size):
				wrong += 1
			if roof.size != rect.size or not Rect2(Vector2.ZERO, roofs.get_size()).encloses(roof):
				wrong += 1
			if height > 84.0 or fmod(height, 12.0) != 0.0:
				tall += 1
			if _on_road(rect):
				on_road += 1
			if _in_depot(rect):
				in_depot += 1
		assert_eq(wrong, 0, "ville %d : decor et volumes decales" % variant)
		assert_eq(tall, 0, "ville %d : hauteurs" % variant)
		assert_eq(on_road, 0, "ville %d : immeubles sur une rue" % variant)
		assert_eq(in_depot, 0, "ville %d : immeubles sur le depot" % variant)
		decor.free()


func test_variants_differ() -> void:
	var cities: Array[Array] = [CityBlocks.BUILDINGS]
	for variant in [1, 2]:
		var data: Script = load("res://src/Levels/City/Variant%d/CityBlocks%d.gd" % [variant, variant])
		cities.append(data.get_script_constant_map()["BUILDINGS"])
	for i in cities.size():
		for j in range(i + 1, cities.size()):
			assert_ne(cities[i], cities[j], "villes %d et %d identiques" % [i, j])


func _on_road(rect: Rect2) -> bool:
	for i in CityLayout.GRID:
		var start := CityLayout.MARGIN + i * CityLayout.CELL - ROAD / 2.0
		if rect.position.x < start + ROAD and rect.end.x > start:
			return true
		if rect.position.y < start + ROAD and rect.end.y > start:
			return true
	return false


func _in_depot(rect: Rect2) -> bool:
	if rect.intersects(CityLayout.DEPOT_YARD):
		return true
	for i in 8:
		if rect.has_point(City.PARK_ORIGIN + Vector2((i % 4) * 20.0, (i / 4) * 40.0)):
			return true
	return false
