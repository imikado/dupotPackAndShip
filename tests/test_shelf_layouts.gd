extends TestCase

## Plans des armoires par niveau (ShelfLayouts)

const STEP := 4
const FEET := Vector2(12, 6)

var wh: Node


func _load(level: int) -> Node:
	GlobalGame.level = level
	var scene: Node = load("res://src/Levels/Warehouse.tscn").instantiate()
	add_child(scene)
	scene.set_process(false)
	await frames(2)
	return scene


func _positions(scene: Node) -> Dictionary:
	var positions := {}
	for shelf in scene._shelves:
		positions[String(shelf.name)] = shelf.position
	return positions


func _body(shelf: Shelf) -> Rect2:
	return Rect2(shelf.position + Vector2(-32, -22), Vector2(64, 22))


func test_level_one_is_the_scene_layout() -> void:
	var raw: Node = load("res://src/Levels/Warehouse.tscn").instantiate()
	var expected := {}
	var rows := {}
	for child in raw.get_node("World").get_children():
		if child is Shelf:
			expected[String(child.name)] = child.position
			rows[String(child.name)] = child.row
	raw.free()
	wh = await _load(1)
	assert_eq(_positions(wh), expected)
	for shelf in wh._shelves:
		assert_eq(shelf.row, rows[String(shelf.name)])
	assert_eq(ShelfLayouts.corridors_for(wh._shelves), Sheep.CORRIDORS)
	wh.queue_free()


func test_each_level_changes_the_layout() -> void:
	assert_true(ShelfLayouts.PLANS.size() >= 4)
	for i in ShelfLayouts.PLANS.size():
		var next := (i + 1) % ShelfLayouts.PLANS.size()
		assert_ne(ShelfLayouts.PLANS[i], ShelfLayouts.PLANS[next])
	assert_eq(ShelfLayouts.plan_index(ShelfLayouts.PLANS.size() + 1), 0)


func test_every_plan_is_playable() -> void:
	for level in range(1, ShelfLayouts.PLANS.size() + 1):
		wh = await _load(level)
		var shelves: Array[Shelf] = wh._shelves
		assert_eq(shelves.size(), ShelfLayouts.PLANS[level - 1].size())
		var corridors := ShelfLayouts.corridors_for(shelves)
		assert_true(corridors.size() >= 2, "couloirs niveau %d" % level)
		var stock := {}
		for shelf in shelves:
			var body := _body(shelf)
			assert_true(shelf.position.x - 50 >= 0 and body.end.x <= 480, "hors ecran niveau %d" % level)
			assert_true(shelf.position.y in [ShelfLayouts.TOP_Y, ShelfLayouts.BOTTOM_Y])
			for other in shelves:
				if other != shelf and other.position.y == shelf.position.y:
					assert_true(absf(other.position.x - shelf.position.x) >= 96, "passage niveau %d" % level)
			for c in corridors:
				assert_false(body.intersects(Rect2(c - 12, 0, 24, 270)), "couloir niveau %d" % level)
			if shelf.get_stocked() != "" and shelf.reserved == "":
				stock[shelf.get_stocked()] = stock.get(shelf.get_stocked(), 0) + shelf.count_of(shelf.get_stocked())
		var total := GlobalGame.STOCK_TOP + GlobalGame.STOCK_BOTTOM
		assert_eq(stock, {"camera": total, "usbkey": total, "tablet": total}, "stock niveau %d" % level)
		_assert_reachable(level)
		wh.queue_free()
		await frames(1)


# Remplissage du sol depuis la place de depart de Gordon, pieds compris
func _assert_reachable(level: int) -> void:
	var walls: Array[Rect2] = []
	for shape in wh.get_node("Bounds").get_children():
		var size: Vector2 = shape.shape.size
		walls.append(Rect2(shape.position - size / 2.0, size))
	for shelf in wh._shelves:
		walls.append(_body(shelf))
	var start := Vector2i(wh._gordon.position)
	var seen := {start: true}
	var todo: Array[Vector2i] = [start]
	while !todo.is_empty():
		var cell: Vector2i = todo.pop_back()
		for dir in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + dir * STEP
			if seen.has(next) or !Rect2(0, 0, 480, 270).has_point(next):
				continue
			var feet := Rect2(Vector2(next) + Vector2(-FEET.x / 2.0, -FEET.y), FEET)
			if walls.any(func(w: Rect2): return w.intersects(feet)):
				continue
			seen[next] = true
			todo.append(next)
	for shelf in wh._shelves:
		assert_true(seen.keys().any(func(c: Vector2i): return shelf.can_reach(Vector2(c))),
				"%s hors d'atteinte, niveau %d" % [shelf.name, level])


func test_headphones_arrive_at_level_four() -> void:
	wh = await _load(GlobalGame.HEADPHONES_LEVEL)
	var found := false
	for shelf in wh._shelves:
		if shelf.reserved == GlobalGame.HEADPHONES:
			found = true
			assert_eq(shelf.position, ShelfLayouts.PLANS[3]["ShelfHeadphones"])
			wh._open_reserved(GlobalGame.HEADPHONES)
			assert_true(shelf.count_of(GlobalGame.HEADPHONES) > 0)
	assert_true(found)
	wh.queue_free()
