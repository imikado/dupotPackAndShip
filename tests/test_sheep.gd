extends TestCase

## Sheep : endormissement (retry tant que Gordon est proche), renoncement
## apres trop de tentatives (BUG-07) et tween de retry lie au noeud (BUG-04).

var sheep: Sheep
var gordon: Node2D


func before_each() -> void:
	gordon = Node2D.new()
	add_child(gordon)
	sheep = Sheep.create()
	add_child(sheep)
	await frames(1)
	sheep.position = Vector2(100, 100)
	sheep.gordon = gordon
	# on force l'etat assis : les tests pilotent _try_sleep directement
	sheep.state = Sheep.State.SIT
	# sprite stoppe : sinon la fin de l'animation « sit » rappellerait
	# _try_sleep toute seule et fausserait les tests de retry
	sheep._sprite.stop()


func after_each() -> void:
	if is_instance_valid(sheep):
		sheep.queue_free()
	sheep = null
	if is_instance_valid(gordon):
		gordon.queue_free()
	gordon = null


func test_sleeps_when_gordon_is_far() -> void:
	gordon.position = Vector2(400, 200)
	sheep._try_sleep()
	assert_eq(sheep.state, Sheep.State.SLEEP, "il se couche tout de suite")
	assert_eq(sheep.collision_layer, 2, "obstacle sur la couche 2")
	assert_eq(sheep._sleep_tries, 0)


func test_waits_then_sleeps_once_gordon_leaves() -> void:
	gordon.position = sheep.position + Vector2(10, 0)
	sheep._try_sleep()
	assert_eq(sheep.state, Sheep.State.SIT, "Gordon proche : il reste assis")
	assert_eq(sheep._sleep_tries, 1, "une tentative comptee")
	gordon.position = Vector2(400, 200)
	await get_tree().create_timer(0.7).timeout
	assert_eq(sheep.state, Sheep.State.SLEEP, "la retry du tween aboutit")
	assert_eq(sheep._sleep_tries, 0, "compteur remis a zero en dormant")


func test_free_during_retry_does_not_crash() -> void:
	gordon.position = sheep.position + Vector2(10, 0)
	sheep._try_sleep()
	assert_eq(sheep.state, Sheep.State.SIT)
	# le tween de retry est lie au noeud : il meurt avec lui, aucun callback
	# sur instance liberee (BUG-04)
	sheep.queue_free()
	await get_tree().create_timer(0.5).timeout
	assert_false(is_instance_valid(sheep))


func test_gives_up_and_leaves_after_max_tries() -> void:
	gordon.position = sheep.position + Vector2(10, 0)
	sheep._sleep_tries = Sheep.SLEEP_MAX_TRIES - 1
	sheep._try_sleep()
	await frames(2)
	assert_eq(sheep.state, Sheep.State.LEAVE, "il part au lieu de rester campe")
	assert_eq(sheep._sleep_tries, 0, "compteur remis a zero en renoncant")


func test_no_scene_tree_timer_left() -> void:
	var f := FileAccess.open("res://src/Actors/Props/Sheep.gd", FileAccess.READ)
	assert_not_null(f)
	assert_false(f.get_as_text().contains("get_tree().create_timer"), "plus de timer du SceneTree dans Sheep.gd")
	f.close()
