extends TestCase

## Produit par terre : duree de vie.

func test_without_lifetime_never_expires() -> void:
	var item := FloorItem.create("camera")
	var expired := [false]
	item.expired.connect(func(): expired[0] = true)
	add_child(item)
	await frames(5)
	assert_false(expired[0])
	assert_true(is_instance_valid(item))
	item.queue_free()


func test_expires_after_its_lifetime() -> void:
	var item := FloorItem.create("usbkey")
	item.lifetime = 0.1
	var expired := [false]
	item.expired.connect(func(): expired[0] = true)
	add_child(item)
	await get_tree().create_timer(0.4).timeout
	assert_true(expired[0])
	assert_false(is_instance_valid(item), "retire de la scene")


func test_expire_signals_once() -> void:
	var item := FloorItem.create("tablet")
	var count := [0]
	item.expired.connect(func(): count[0] += 1)
	add_child(item)
	item.expire()
	await frames(2)
	assert_eq(count[0], 1)
