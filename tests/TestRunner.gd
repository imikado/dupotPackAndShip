extends Node

## Lance tous les tests de res://tests (fichiers test_*.gd) :
##   godot --headless --path . res://tests/TestRunner.tscn [-- filtre]
## Code de sortie 0 si tout passe, 1 sinon. Les scores et reglages du joueur
## ne sont pas touches (fichier de scores temporaire).

const DIR := "res://tests"
const TEST_SCORES := "user://test_scores.cfg"
const TEST_SETTINGS := "user://test_settings.cfg"
const TEST_PROGRESS := "user://test_progress.cfg"


func _ready() -> void:
	var filter := ""
	var args := OS.get_cmdline_user_args()
	if !args.is_empty():
		filter = args[0]
	var saved_difficulty: int = GlobalGame.difficulty
	GlobalGame.scores_path = TEST_SCORES
	GlobalGame.settings_path = TEST_SETTINGS
	GlobalProgress.progress_path = TEST_PROGRESS
	# Les scenes ne changent pas de niveau en mode test (Warehouse <->
	# LoadingDock <-> City) : les tests pilotent les fins de stage a la main
	GlobalGame.test_mode = true
	# BUG-10 : audio coupe pendant les tests : en headless (driver Dummy), les
	# playbacks du serveur audio (AudioStreamPlaybackWAV / OggVorbis) fuient a
	# la sortie meme stoppes ; ils retiennent en plus leurs flux (resources
	# still in use). Aucun test ne verifie le son.
	GlobalAudio.sfx_enabled = false
	GlobalAudio.music_enabled = false
	var total_tests := 0
	var total_checks := 0
	var failed: Array[String] = []

	for file in _test_files():
		if filter != "" and !file.contains(filter):
			continue
		var script: GDScript = load("%s/%s" % [DIR, file])
		if script == null or !script.can_instantiate():
			print("   FAIL %s : script illisible (erreur de syntaxe ?)" % file)
			failed.append(file)
			continue
		var suite: TestCase = script.new()
		add_child(suite)
		var methods: Array[String] = []
		for m in suite.get_method_list():
			if String(m.name).begins_with("test_"):
				methods.append(m.name)
		methods.sort()
		print("== %s (%d)" % [file, methods.size()])
		for method in methods:
			suite.failures.clear()
			# Certaines suites le remettent a faux en sortant
			GlobalGame.test_mode = true
			GlobalGame.difficulty = GlobalGame.Difficulty.NORMAL
			GlobalGame.screen_shake = true
			GlobalGame.vibration = true
			GlobalGame.reset_game()
			# Pas de score laisse par un autre test
			DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SCORES))
			_clear_progress()
			await suite.before_each()
			await suite.call(method)
			await suite.after_each()
			total_tests += 1
			if suite.failures.is_empty():
				print("   ok   %s" % method)
			else:
				for message in suite.failures:
					print("   FAIL %s : %s" % [method, message])
					failed.append("%s::%s : %s" % [file, method, message])
		total_checks += suite.checks
		suite.queue_free()

	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SCORES))
	_clear_progress()
	GlobalGame.difficulty = saved_difficulty
	GlobalGame.reset_game()
	# BUG-10 : la musique joue encore a la sortie et les players du pool SFX
	# retiennent leurs flux : fuites ObjectDB (AudioStreamWAV / OggVorbis et
	# leurs playbacks). On stoppe tout et on lache les references.
	GlobalAudio._kill_music_tween()
	if GlobalAudio._tempo_tween:
		GlobalAudio._tempo_tween.kill()
	GlobalAudio._music.stop()
	GlobalAudio._music.stream = null
	for player: AudioStreamPlayer in GlobalAudio._pool:
		player.stop()
		player.stream = null
	GlobalAudio._streams.clear()
	print("\n%d tests, %d verifications, %d echec(s)" % [total_tests, total_checks, failed.size()])
	get_tree().quit(0 if failed.is_empty() else 1)


## Progression vierge (fichier temporaire)
func _clear_progress() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PROGRESS))
	GlobalProgress.load_progress()
	# Par defaut les tests jouent hors du premier cycle guide
	GlobalProgress.tutorial_done = true


func _test_files() -> Array[String]:
	var files: Array[String] = []
	for f in DirAccess.get_files_at(DIR):
		if f.begins_with("test_") and f.ends_with(".gd"):
			files.append(f)
	files.sort()
	return files
