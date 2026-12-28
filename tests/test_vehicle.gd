extends TestCase

## Vehicules de livraison du step 2 : capacite, chargement.

var _nodes: Array[Node] = []


func after_each() -> void:
	for node in _nodes:
		node.queue_free()
	_nodes.clear()


func _make(kind: String) -> Vehicle:
	var vehicle := Vehicle.create(kind)
	vehicle.setup(kind)
	add_child(vehicle)
	_nodes.append(vehicle)
	return vehicle


func _box(number: int) -> Box:
	var box := Box.create()
	box.setup(["camera"], number)
	add_child(box)
	_nodes.append(box)
	return box


func test_setup_reads_capacity() -> void:
	var truck := _make("truck_big")
	assert_eq(truck.capacity, 6)
	var scooter := _make("scooter")
	assert_eq(scooter.capacity, 1)


func test_every_kind_announces_its_perk() -> void:
	for kind in GlobalGame.VEHICLE_ORDER:
		var key: String = GlobalGame.VEHICLES[kind].perk
		assert_true(tr(key) != key, key)


func test_width_follows_the_kind() -> void:
	assert_true(_make("truck_big").get_width() > _make("truck_med").get_width())
	assert_true(_make("truck_med").get_width() > _make("car").get_width())
	assert_true(_make("car").get_width() > _make("scooter").get_width())


func test_load_box_up_to_capacity() -> void:
	var car := _make("car")
	assert_true(car.load_box(_box(1)))
	assert_true(car.load_box(_box(2)))
	assert_true(car.is_full())
	assert_false(car.load_box(_box(3)), "voiture pleine : refus")
	assert_eq(car.loaded.size(), 2)
	assert_false(car.loaded[0].visible, "le colis disparait dans le vehicule")


func test_ca_loaded_is_the_sum_of_the_boxes() -> void:
	var truck := _make("truck_med")
	truck.load_box(_box(1))
	truck.load_box(_box(2))
	assert_eq(truck.ca_loaded(), 60)


# Une adresse dont le client est dans le quartier demande
func _address_in(q: Vector2i) -> Vector2:
	for i in 2000:
		var address := CityLayout.random_address()
		if CityLayout.quarter(address) == q:
			return address
	return Vector2.ZERO


func _load_in(vehicle: Vehicle, q: Vector2i) -> void:
	var box := _box(vehicle.loaded.size() + 1)
	box.address = _address_in(q)
	vehicle.load_box(box)


func test_quarter_icon_is_hidden_on_an_empty_vehicle() -> void:
	var truck := _make("truck_big")
	assert_false(truck._quarters.visible)


func test_quarter_icon_shows_the_quarter_of_a_single_box() -> void:
	var truck := _make("truck_big")
	_load_in(truck, Vector2i(1, 0))
	assert_true(truck._quarters.visible)
	assert_eq(truck._quarters.dominant, Vector2i(1, 0))
	assert_false(truck._quarters.grouped)


func test_quarter_icon_turns_gold_with_two_boxes_of_a_quarter() -> void:
	var truck := _make("truck_big")
	_load_in(truck, Vector2i(0, 1))
	_load_in(truck, Vector2i(0, 1))
	assert_eq(truck._quarters.dominant, Vector2i(0, 1))
	assert_true(truck._quarters.grouped)


func test_quarter_icon_stays_dim_when_boxes_are_scattered() -> void:
	var truck := _make("truck_big")
	_load_in(truck, Vector2i(1, 1))
	_load_in(truck, Vector2i(0, 0))
	_load_in(truck, Vector2i(1, 0))
	assert_eq(truck._quarters.dominant, Vector2i(1, 1), "egalite : le premier charge")
	assert_false(truck._quarters.grouped)


# Le modele peint ne doit pas changer les collisions
func test_shading_keeps_the_collision_size() -> void:
	var sizes := {
		"truck_big": Vector2i(60, 145), "truck_med": Vector2i(60, 114),
		"car": Vector2i(54, 80), "ecar": Vector2i(54, 80), "scooter": Vector2i(22, 61),
	}
	for kind in GlobalGame.VEHICLES:
		assert_eq(CityVehicle.body_of(kind).size, sizes[kind], kind)


func test_paint_has_volume() -> void:
	var image := CityVehicle.texture_of("car").get_image()
	var paint := CityEffects.body_color("car")
	var values := {}
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			if pixel.a > 0.5 and pixel.s > 0.3 and pixel.v >= 0.15 and absf(pixel.h - paint.h) < 0.03:
				values[roundi(pixel.v * 255.0)] = true
	assert_true(values.size() >= 3, str(values.keys()))


# De profil : des pixels pleins ou une ombre legere, rien entre les deux
func test_profile_shadow_stays_light() -> void:
	for kind in GlobalGame.VEHICLES:
		var dir: String = GlobalGame.VEHICLES[kind].sprite_dir
		var texture: Texture2D = load("res://src/Actors/Props/Vehicle/%s/%s_idle_right.png" % [dir, dir])
		var image := texture.get_image()
		var wrong := 0
		for y in image.get_height():
			for x in image.get_width():
				var alpha := image.get_pixel(x, y).a8
				if alpha >= 120 and alpha <= 254:
					wrong += 1
		assert_eq(wrong, 0, kind)


# Ombre au sol du quai : sous le vehicule, donc avant le sprite
func test_every_scene_has_a_shadow_under_the_sprite() -> void:
	for kind in Vehicle.SCENES:
		var vehicle := _make(kind)
		var shadow := vehicle.get_node_or_null("Shadow")
		assert_true(shadow is PixelEllipse, kind)
		if shadow:
			assert_true(shadow.get_index() < vehicle.get_node("Sprite").get_index(), kind)


# Zone des chiffres du compteur, dans le repere du vehicule
func _counter_rect(vehicle: Vehicle) -> Rect2:
	var label: Label = vehicle._label
	return Rect2(label.position + Vector2(0, 2) * label.scale, Vector2(label.size.x, 10) * label.scale)


# Zone dessinee du vehicule (toutes les images)
func _body_drawn(vehicle: Vehicle) -> Rect2:
	var sprite: AnimatedSprite2D = vehicle.get_node("Sprite")
	var drawn := Rect2()
	for i in sprite.sprite_frames.get_frame_count("idle"):
		var frame: AtlasTexture = sprite.sprite_frames.get_frame_texture("idle", i)
		var used := frame.atlas.get_image().get_region(Rect2i(frame.region)).get_used_rect()
		var rect := Rect2(Vector2(used.position) + sprite.position - frame.region.size / 2, used.size)
		drawn = rect if i == 0 else drawn.merge(rect)
	return drawn


# A l'echelle de la scene comme a celle du quai dezoome
func test_the_counter_stays_clear_of_the_body_and_the_gauge() -> void:
	for kind in GlobalGame.VEHICLES:
		for value: float in [1.0, 1.5]:
			var vehicle := _make(kind)
			vehicle.set_text_scale(value)
			vehicle.start_hurry(10.0)
			var counter := _counter_rect(vehicle)
			var gauge := Rect2(vehicle._hurry_bar.position, vehicle._hurry_bar.size)
			assert_false(counter.intersects(_body_drawn(vehicle)), "%s x%s caisse" % [kind, value])
			assert_false(counter.intersects(gauge), "%s x%s jauge" % [kind, value])


# Les camions doivent etre aussi vifs que le scooter (hors bleu des vitres)
func test_trucks_are_as_vivid_as_the_scooter() -> void:
	for kind: String in ["truck_med", "truck_big"]:
		var image := CityVehicle.texture_of(kind).get_image()
		var vivid := 0
		for y in image.get_height():
			for x in image.get_width():
				var pixel := image.get_pixel(x, y)
				if pixel.a > 0.5 and pixel.s > 0.55 and pixel.v > 0.5 and (pixel.h < 0.52 or pixel.h > 0.72):
					vivid += 1
		assert_true(vivid > 500, "%s : %d pixels vifs" % [kind, vivid])


const LENS := Color8(255, 246, 200)


# Rectangle des pixels pleins d'une image
func _solid_rect(image: Image) -> Rect2i:
	var rect := Rect2i()
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a > 0.5:
				var pixel := Rect2i(x, y, 1, 1)
				rect = pixel if rect.size == Vector2i.ZERO else rect.merge(pixel)
	return rect


func _lens_pixels(image: Image) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).to_rgba32() == LENS.to_rgba32():
				found.append(Vector2i(x, y))
	return found


func test_headlights_on_both_front_corners() -> void:
	for kind: String in ["car", "ecar", "truck_med", "truck_big"]:
		var image := CityVehicle.texture_of(kind).get_image()
		var body := _solid_rect(image)
		var middle := body.position.x + body.size.x / 2.0
		var left := 0
		var right := 0
		for p in _lens_pixels(image):
			assert_true(p.y < body.position.y + body.size.y / 4.0, "%s : phare hors de l'avant" % kind)
			if p.x + 0.5 < middle:
				left += 1
			else:
				right += 1
		assert_true(left >= 15 and right >= 15, "%s : %d / %d" % [kind, left, right])


func test_headlight_in_every_profile_frame() -> void:
	for kind: String in ["car", "ecar", "truck_med", "truck_big"]:
		var dir: String = GlobalGame.VEHICLES[kind].sprite_dir
		var texture: Texture2D = load("res://src/Actors/Props/Vehicle/%s/%s_idle_right.png" % [dir, dir])
		var sheet := texture.get_image()
		for i in 3:
			var image := sheet.get_region(Rect2i(150 * i, 0, 150, sheet.get_height()))
			var body := _solid_rect(image)
			var found := _lens_pixels(image)
			assert_true(found.size() >= 10, "%s image %d : %d" % [kind, i, found.size()])
			for p in found:
				assert_true(p.x >= body.position.x + body.size.x * 2 / 3.0, "%s image %d" % [kind, i])
