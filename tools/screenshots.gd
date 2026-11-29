extends SceneTree

## Captures des ecrans du jeu (avec affichage, pas en headless) :
##   godot --path . -s tools/screenshots.gd -- <dossier>

var _out := "user://screenshots"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(name: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(_out.path_join(name + ".png"))
	print("shot ", name)


func _run() -> void:
	for screen in ["Menu", "Scores"]:
		change_scene_to_file("res://src/UI/Screens/%s.tscn" % screen)
		await _wait(1.2)
		await _shot(screen.to_lower())

	# Partie : quelques commandes, Gordon au pied du tapis avec un produit
	change_scene_to_file("res://src/Levels/Warehouse.tscn")
	await _wait(0.3)
	var game := current_scene
	var global_game := root.get_node("GlobalGame")
	global_game.score = 20
	game._level = 2
	game._spawn_timer = 99.0
	for i in 4:
		game._spawn_order()
	await _wait(3.5)
	var gordon = game._gordon
	gordon.position = Vector2(440, 205)
	gordon.take("usbkey")
	game._shelves[0].take(0)
	game._shelves[4].take(0)
	game._refresh_hud()
	await _wait(0.6)
	await _shot("game")
	game._interact()
	await _wait(0.1)
	await _shot("game_drop")

	global_game = root.get_node("GlobalGame")
	global_game.score = 35
	global_game.shipped = 5
	change_scene_to_file("res://src/UI/Screens/GameOver.tscn")
	await _wait(2.5)
	await _shot("gameover")
	quit()
