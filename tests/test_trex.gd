extends TestCase

## TRex : livraison de reassort (done appele), tween de lancer lie au noeud
## (BUG-04) et absence de timer du SceneTree residuel.

var trex: TRex


func after_each() -> void:
	if is_instance_valid(trex):
		trex.queue_free()
	trex = null


func _make(deliveries: Array) -> TRex:
	var t := TRex.create()
	t.kind = "camera"
	t.deliveries = deliveries
	add_child(t)
	t.position = Vector2(0, 120)
	return t


func test_deliver_calls_done_when_nothing_to_toss() -> void:
	var calls := [0]
	var done: Callable = func(): calls[0] += 1
	trex = _make([{"x": 20.0, "target": Vector2(200, 60), "count": 0, "done": done}])
	await frames(3)
	assert_eq(calls[0], 1, "done appele immediatement quand tossed == 0")


func test_deliver_tosses_two_crates_then_calls_done() -> void:
	var calls := [0]
	var done: Callable = func(): calls[0] += 1
	trex = _make([{"x": 20.0, "target": Vector2(200, 60), "count": 2, "done": done}])
	# le 2e carton passe par le tween de retry (0,12 s) puis le vol (0,4 s)
	await get_tree().create_timer(1.2).timeout
	assert_eq(calls[0], 1, "done appele une fois apres le dernier lancer")


func test_free_during_toss_does_not_crash() -> void:
	var calls := [0]
	var done: Callable = func(): calls[0] += 1
	trex = _make([{"x": 20.0, "target": Vector2(200, 60), "count": 2, "done": done}])
	# la livraison part des la 1re image : on libere le T-Rex pendant que le
	# tween de retry du 2e carton (0,12 s) est encore en attente. Les tweens
	# sont lies au noeud : ils meurent avec lui, aucun callback sur instance
	# liberee (BUG-04).
	await frames(1)
	trex.queue_free()
	await get_tree().create_timer(0.6).timeout
	assert_false(is_instance_valid(trex))


func test_no_scene_tree_timer_left() -> void:
	var f := FileAccess.open("res://src/Actors/Props/TRex.gd", FileAccess.READ)
	assert_not_null(f)
	assert_false(f.get_as_text().contains("get_tree().create_timer"), "plus de timer du SceneTree dans TRex.gd")
	f.close()
