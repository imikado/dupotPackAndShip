extends TestCase

## Boutique : achats, etats affiches et retour au menu

var shop: Control


func before_each() -> void:
	GlobalProgress.earn(100)
	shop = load("res://src/UI/Screens/Shop.tscn").instantiate()
	add_child(shop)
	await frames(2)


func after_each() -> void:
	shop.queue_free()


func test_every_locked_card_is_sold() -> void:
	for id: String in Upgrades.CARDS:
		assert_eq(!ShopCatalog.item(id).is_empty(), Upgrades.CARDS[id].locked, id)


func test_buying_debits_and_unlocks() -> void:
	assert_eq(shop.buttons["bribe"].text, "SHOP_BUY")
	shop.buttons["bribe"].pressed.emit()
	assert_eq(GlobalProgress.wallet, 40)
	assert_true(GlobalProgress.is_unlocked("bribe"))
	assert_eq(shop.buttons["bribe"].text, "SHOP_OWNED")
	assert_eq(shop.wallet_label.text, tr("SHOP_WALLET") % 40)
	shop.buttons["bribe"].pressed.emit()
	assert_eq(GlobalProgress.wallet, 40, "pas de second debit")


func test_not_enough_money_changes_nothing() -> void:
	shop.buttons["luxury"].pressed.emit()
	assert_eq(GlobalProgress.wallet, 100)
	assert_false(GlobalProgress.is_unlocked("luxury"))
	assert_eq(shop.buttons["luxury"].text, "SHOP_BUY")


func test_states_of_an_equipable_item() -> void:
	assert_eq(ShopCatalog.state("horn", "x"), ShopCatalog.State.BUY)
	GlobalProgress.unlock("x")
	assert_eq(ShopCatalog.state("horn", "x"), ShopCatalog.State.EQUIP)
	GlobalProgress.equip("horn", "x")
	assert_eq(ShopCatalog.state("horn", "x"), ShopCatalog.State.EQUIPPED)


func test_back_to_the_menu() -> void:
	var seen := {"closed": 0}
	shop.closed.connect(func(): seen.closed += 1)
	shop.menu_button.pressed.emit()
	assert_eq(seen.closed, 1)


func test_one_item_per_slot_and_the_look_follows() -> void:
	GlobalProgress.earn(500)
	assert_null(Cosmetics.outfit_material())
	for id in ["outfit_red", "outfit_gold"]:
		assert_true(ShopCatalog.buy(id))
		GlobalProgress.equip("outfit", id)
	assert_eq(ShopCatalog.state("outfit", "outfit_red"), ShopCatalog.State.EQUIP)
	assert_eq(Cosmetics.outfit_material().get_shader_parameter("to_0"), Color("d9a52e"))
	var gordon := Gordon.create()
	add_child(gordon)
	assert_not_null(gordon.get_node("Sprite").material)
	gordon.queue_free()


func test_a_paint_changes_the_body_of_the_vehicles() -> void:
	var before := CityVehicle.texture_of("car").get_image()
	GlobalProgress.unlock("paint_violet")
	GlobalProgress.equip("paint", "paint_violet")
	var after := CityVehicle.texture_of("car").get_image()
	assert_ne(before.get_data().hex_encode().md5_text(), after.get_data().hex_encode().md5_text())
	var vehicle := Vehicle.create("car")
	vehicle.setup("car")
	add_child(vehicle)
	var frame := vehicle.get_node("Sprite").sprite_frames.get_frame_texture("idle", 0) as AtlasTexture
	assert_true(frame.atlas is ImageTexture)
	vehicle.queue_free()


func test_every_cosmetic_and_horn_exists() -> void:
	for entry in ShopCatalog.ITEMS:
		if entry.slot == "outfit":
			assert_true(Cosmetics.OUTFITS.has(entry.id), entry.id)
		elif entry.slot == "paint":
			assert_true(Cosmetics.PAINTS.has(entry.id), entry.id)
		elif entry.slot == "horn":
			assert_true(GlobalAudio.SFX_LIST.has(entry.id), entry.id)
			assert_true(ResourceLoader.exists(GlobalAudio.SFX_PATH % entry.id), entry.id)


func test_the_outfit_also_dresses_the_city_sheet() -> void:
	var sheet: Texture2D = load("res://src/Actors/Players/Gordon/city-walk.png")
	assert_eq(Cosmetics.outfit_texture(sheet, ""), sheet)
	var image := Cosmetics.outfit_texture(sheet, "outfit_red").get_image()
	var used := {}
	for y in image.get_height():
		for x in image.get_width():
			used[image.get_pixel(x, y).to_html(false)] = true
	assert_false(used.has("3f3f74"), "pantalon repeint")
	assert_true(used.has("ac3232"))
	assert_true(used.has("847e87"), "pelage intact")
	assert_true(used.has("222034"), "contour intact")
