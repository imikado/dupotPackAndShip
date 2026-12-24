extends TestCase

## Donnees de la ville 3D (CityBlocks, genere) comparees a la scene 2D.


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
