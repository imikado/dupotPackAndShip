extends SceneTree
# Pilote automatique pour enregistrer le GIF de demo et les captures
# (lance par ./generate_media.sh).
#
# Temps fixe (--fixed-fps, hors Movie Maker : le jeu tourne aussi vite que la
# machine) et graine fixe : la partie est reproductible. Une image sur
# SAMPLE_EVERY est rendue et gardee un peu plus d'une seconde en memoire ; seules
# les captures (SHOTS) et les images des extraits du GIF (SEGMENTS) sont ecrites,
# calees sur les moments marquants (notes dans <dossier>/marks.txt).
# Sortie : <dossier>/shots/*.png, <dossier>/g*.png et gif.txt (liste concat de
# ffmpeg).
#
# Storyboard : menu, ecran TOUCHES, step 1 joue par le bot, bilan du step 1,
# composition de flotte (FleetPicker), step 2 au quai (LoadingDock : file de
# colis, chariot, colonne de vehicules), bilan anime du step 2, step 3 en
# ville (ordre de conduite, livraisons, accident au retour a vide : vehicule
# cabosse puis detruit, changement de vehicule) et son bilan.
#
# Usage : godot --path . --resolution 1440x810 --fixed-fps 30 --disable-vsync \
#             -s tools/capture/capture.gd -- <dossier> [screenshots|gif]

const FPS := 30
const SIZE := Vector2i(1440, 810)
# Une image sur 3 : 10 images/s, la cadence du GIF
const SAMPLE_EVERY := 3
# Images gardees en memoire pour les decalages negatifs (-1 s au plus)
const RING_FRAMES := 36

# Captures : [nom, repere, decalage (s)] ; absentes si le repere manque
const SHOTS := [
	["menu", "menu", 0.0],
	["controls", "controls", 0.0],
	["contracts", "game_begin", 3.0],
	["game", "game_begin", 9.0],
	["throw", "throw", 0.2],
	["sheep", "sheep", 7.0],
	["trex", "trex", 3.0],
	["restock", "restock", 2.5],
	["streak", "streak", 0.3],
	["dockstack", "dockpile", 1.2],
	["late_game", "game_end", -1.0],
	["summary1", "summary_1", 0.6],
	["fleet", "fleet", 1.6],
	["dock", "dock_begin", 3.0],
	["fork", "pallet_full", 0.3],
	["push", "unload", -1.0],
	["unload", "unload", 0.3],
	["depart", "depart", 0.4],
	["minimap", "carry", 0.75],
	["summary2", "summary_2", 2.0],
	["order", "city_order", 0.8],
	["city", "city", 1.0],
	["delivery", "delivery", 0.25],
	["city_throw", "city_throw", 0.2],
	["damage", "damage", 0.5],
	["wrecked", "wrecked", 0.6],
	["next_vehicle", "next_vehicle", 0.8],
	["summary3", "summary_3", 2.0],
	["upgrade", "upgrade", 1.2],
]
# GIF : menu, puis les 3 stages a parts comparables, entrepot (lancer, combo),
# quai (flotte, chariot, depart), ville (ordre, conduite, livraison, dernier
# choc et destruction, vehicule suivant, bilan) : [repere, decalage, repere, decalage]. Chaque extrait
# est borne par un seul repere : sa duree ne depend pas de la partie.
# Decalage negatif : -1,1 s au plus (RING_FRAMES)
const SEGMENTS := [
	["menu", -0.2, "menu", 0.4],
	["throw", -0.9, "throw", 1.3],
	["restock", 0.5, "restock", 1.7],
	["fleet", 1.4, "fleet", 2.6],
	["pallet_full", -0.6, "pallet_full", 0.8],
	["unload", -0.8, "unload", 0.8],
	["city_order", 0.6, "city_order", 1.2],
	["city", 0.0, "city", 0.8],
	["delivery", -0.6, "delivery", 0.5],
	["wrecked", -0.8, "wrecked", 0.5],
	["next_vehicle", 0.0, "next_vehicle", 0.7],
	["summary_3", 1.2, "summary_3", 2.0],
]
# Duree maximale de la tournee en ville (secondes) ; une partie normale : 150
const CITY_MAX_TIME := 300.0

# Reperes sans lesquels un des 3 stages manque : generate_media.sh garde alors
# les images precedentes (fichier complete.txt absent)
const REQUIRED_MARKS := ["throw", "fleet", "pallet_full", "unload", "depart",
	"city_order", "city", "delivery", "damage", "wrecked", "next_vehicle",
	"summary_3",
	"upgrade"]

# Storyboard (secondes)
# Le titre finit son entree a 2,9 s ; capture du menu a 70 % de MENU_TIME
const MENU_TIME := 4.5
const CONTROLS_TIME := 2.5
# Duree d'un stage pour la demo (GlobalGame.step_minutes, sans toucher aux
# reglages enregistres) : minuteur garde-fou du step 1, coupe avant (_step1_done)
const STEP_MINUTES := 2
# Reperes du step 1 a avoir pris avant de le couper
const STEP1_MARKS := ["game_begin", "throw", "sheep", "trex", "restock", "streak", "dockpile"]
# Le mouton vient dormir dans une allee (evenement force pour la demo)
const SHEEP_TIME := 12.0
# Rupture de stock forcee : le T-Rex vient reapprovisionner (repere restock)
const RESTOCK_TIME := 30.0
# Bilan du step 1 laisse ouvert, puis flotte composee vehicule par vehicule
const SUMMARY1_TIME := 1.2
const FLEET_SHOW_TIME := 0.8
const FLEET_ADD_DELAY := 0.6
const FLEET_CONFIRM_DELAY := 1.0
# Bilan anime du step 2 (compteurs CA) laisse ouvert plus longtemps
const SUMMARY2_TIME := 2.2
const SUMMARY2_LINGER := 0.8
# Step 3 : ordre de conduite (le vehicule le moins charge passe en premier,
# pour voir vite un changement de vehicule), conduite vers les vrais clients
# jusqu'a la derniere livraison, puis bilan
const CITY_ORDER_DELAY := 0.9
const CITY_ORDER_STEP := 0.35
const SUMMARY3_TIME := 3.0
# Choix de la carte d'amelioration laisse ouvert
const UPGRADE_TIME := 2.0
# Step 2 : au volant du chariot, jusqu'a 3 colis pris a la file puis vides dans
# un vehicule ; Gordon descend, le reste de la file charge a la main. Il en reste au moins 3 a la main : la
# voiture part alors avant la fin du stage, depart visible a l'ecran
const FORK_DEMO_BOXES := 3
const MANUAL_MIN_BOXES := 3
# Cartons au quai qui suffisent a la suite (2 au chariot + charge a la main) ;
# une minute entiere n'en donne pas plus
const DEMO_BOXES := MANUAL_MIN_BOXES + 2
# Conduite en ville : voie de droite (celle de la circulation, TrafficCar.LANE),
# doublement par la gauche si une voiture est devant a moins de CITY_PASS_DIST
const CITY_LANE := 18.0
const CITY_PASS_DIST := 100.0
const CITY_AIM_AHEAD := 45.0
# Distance a la porte ou le pilote s'arrete pour descendre
const CITY_STOP_DIST := 45.0
# Accident mis en scene, au retour a vide : le vehicule est d'abord use par
# trois chocs de CRASH_WEAR points, puis fonce sur une voiture venant en face
const CRASH_WEAR := 14.0
# Vie restante avant le deuxieme vrai choc (qui doit detruire), posee un peu
# apres le premier (capture damage)
const CRASH_LAST_HEALTH := 6.0
const CRASH_LAST_DELAY := 0.8
const CRASH_BACK_TIME := 0.5
const CRASH_TIMEOUT := 12.0
# Troncon droit : marge aux carrefours ; distance de la voiture amenee en face
const CRASH_CLEAR := 70.0
const CRASH_CAR_AHEAD := 130.0
# La voiture (2 colis) en premier : elle est vite pleine, on voit un depart
# meme quand le step 1 n'a rempli que peu de cartons
const FLEET_DEMO := ["car", "truck_big", "truck_med", "scooter"]

const SCORES_PATH := "user://scores.cfg"

# Repere de l'entrepot (voir Warehouse.gd)
const CORRIDORS := [140.0, 260.0, 380.0]
const ROW2_TOP := 158.0
const STAND_ROW1 := 107.0
const STAND_ROW2 := 186.0
const STAND_BOX := 204.0
const ARRIVE := 4.0
const DASH_MIN := 120.0
# Allees libres de toute etagere (y des pieds de Gordon), par bande
const BAND1_SAFE := Vector2(104.0, 150.0)
const BAND2_SAFE := Vector2(184.0, 208.0)
# Un produit sur THROW_EVERY est lance depuis l'allee du haut
const THROW_EVERY := 3

var GlobalGame
var GlobalTransition

var _out := ""
var _frame := 0
var _time := 0.0
var _step := 0
var _marks := {}
var _scores_backup: PackedByteArray = []
var _had_scores := false

# Images : tampon [numero, Image], captures en attente, images du GIF ecrites
var _ring: Array = []
var _shot_targets := {}  # numero d'image -> noms des captures
var _gif_saved := {}  # numero d'image -> true
var _only := ""
var _headless := false
var _done := false

# Etat du pilote
var _game: Node = null
var _goal := Vector2.ZERO
var _goal_kind := ""
var _goal_ref: Object = null
var _path: Array = []
var _leg_dashed := false
var _cooldown := 0.0
var _pressed := {}
var _deliveries := 0
var _throw_plan := false
var _throw_phase := 0
var _throw_hold := 0.0
var _stuck_time := 0.0
var _last_pos := Vector2.ZERO
var _sheep_sent := false
var _restock_sent := false

# Etat des segments apres le step 1
var _phase_time := 0.0
var _last_summary: Object = null
var _summary_confirmed := false
var _city_path: Array[Vector2] = []
var _city_target := {}
var _city_vehicle := -1
var _city_left := 0
var _city_returning := false
var _city_stuck := 0.0
var _city_last := Vector2.ZERO    # derniere position ou le vehicule avancait
var _city_anchor := Vector2.ZERO  # zone du dernier blocage
var _city_tries := 0              # marches arriere de suite dans cette zone
var _city_reverse := 0.0
var _city_wait := 0.0
var _city_from := Vector2.ZERO
var _city_pass := 0.0
# Accident : 0 a venir, 1 en cours, 2 fini ou abandonne
var _crash_state := 0
var _crash_car: Node2D = null
var _crash_time := 0.0
var _crash_back := 0.0
var _crash_hit := -1.0  # temps ecoule depuis le premier vrai choc
# A pied : points a suivre et temps passe bloque
var _walk: Array[Vector2] = []
var _walk_stuck := 0.0
var _walk_last := Vector2.ZERO
var _fleet_added := 0
var _dock_scene: Node = null
var _dock_phase := 0
var _dock_fork_count := 0
var _dock_fork_goal := 0
var _dock_cooldown := 0.0
var _dock_start_time := 0.0


func _initialize() -> void:
	GlobalGame = root.get_node("GlobalGame")
	GlobalTransition = root.get_node("GlobalTransition")
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else OS.get_user_data_dir().path_join("capture")
	_only = args[1] if args.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(_out.path_join("shots"))
	# Sans affichage il n'y a pas d'image : seuls les reperes sont notes
	_headless = DisplayServer.get_name() == "headless"
	# Sans focus, ni le clavier du joueur ni un clic ailleurs ne genent le pilote
	root.unfocusable = true
	seed(20261129)
	# La partie de demo ne doit pas entrer dans les meilleurs scores
	_had_scores = FileAccess.file_exists(SCORES_PATH)
	if _had_scores:
		_scores_backup = FileAccess.get_file_as_bytes(SCORES_PATH)
	# Demo en anglais, difficulte DIFFICILE pour voir vite les niveaux
	# (sans toucher aux reglages enregistres)
	_setup.call_deferred()
	change_scene_to_file("res://src/UI/Screens/Menu.tscn")


func _setup() -> void:
	# Ni le portefeuille du joueur, ni ses cartes debloquees
	var progress := root.get_node("GlobalProgress")
	progress.progress_path = "user://capture_progress.cfg"
	progress.load_progress()
	# Sans le premier cycle guide : JOUER montre alors l'ecran TOUCHES
	progress.tutorial_done = true
	GlobalGame.language = "en"
	TranslationServer.set_locale("en")
	GlobalGame.difficulty = GlobalGame.Difficulty.HARD
	# Stages courts pour la demo : affectation directe (set_step_minutes
	# ecrirait le settings.cfg du joueur)
	GlobalGame.step_minutes = STEP_MINUTES


func _mark(name: String) -> void:
	if _marks.has(name):
		return
	_marks[name] = _frame
	if _headless:
		return
	if _only != "gif":
		for shot in SHOTS:
			if shot[1] != name:
				continue
			var target := _target(name, shot[2])
			if target > _frame:
				if !_shot_targets.has(target):
					_shot_targets[target] = []
				_shot_targets[target].append(shot[0])
			else:
				_save_shot_from_ring(shot[0], target)
	# Debut d'extrait dans le passe : les images du tampon sont reprises
	for entry in _ring:
		_keep_for_gif(entry[0], entry[1])


# Numero d'image d'un repere + decalage (l'image « repere » est celle qui suit)
func _target(mark: String, offset: float) -> int:
	return maxi(1, _marks[mark] + int(offset * FPS) + 1)


func _in_segment(frame: int, segment: Array) -> bool:
	if !_marks.has(segment[0]) or frame < _target(segment[0], segment[1]):
		return false
	return !_marks.has(segment[2]) or frame < _target(segment[2], segment[3])


func _keep_for_gif(frame: int, image: Image) -> void:
	if _only == "screenshots" or frame % SAMPLE_EVERY != 0 or _gif_saved.has(frame):
		return
	for segment in SEGMENTS:
		if _in_segment(frame, segment):
			image.save_png(_out.path_join("g%06d.png" % frame))
			_gif_saved[frame] = true
			return


# Derniere image du tampon qui ne depasse pas la cible
func _save_shot_from_ring(name: String, target: int) -> void:
	if _ring.is_empty():
		return
	var best: Image = _ring[0][1]
	for entry in _ring:
		if entry[0] <= target:
			best = entry[1]
	best.save_png(_out.path_join("shots/%s.png" % name))


# Lit l'image une fois rendue
func _sample(frame: int) -> void:
	await RenderingServer.frame_post_draw
	if _done:
		return
	var image := root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	if image.get_size() != SIZE:
		image.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_NEAREST)
	_ring.append([frame, image])
	while _ring[0][0] < frame - RING_FRAMES:
		_ring.pop_front()
	for name in _shot_targets.get(frame, []):
		image.save_png(_out.path_join("shots/%s.png" % name))
	_shot_targets.erase(frame)
	_keep_for_gif(frame, image)


func _write_gif_list() -> void:
	var lines := PackedStringArray()
	var frames := _gif_saved.keys()
	frames.sort()
	# Deux extraits peuvent se chevaucher : jamais deux fois la meme image
	var last := -1
	var segments: Array = []
	for segment in SEGMENTS:
		if !_marks.has(segment[0]) or !_marks.has(segment[2]):
			print("Repere manquant : segment ", segment, " ignore")
			continue
		segments.append(segment)
	# Dans l'ordre de la partie : l'accident suit ou precede le premier
	# changement de vehicule selon l'ordre de la tournee
	segments.sort_custom(func(x, y): return _target(x[0], x[1]) < _target(y[0], y[1]))
	for segment in segments:
		for frame in frames:
			if frame > last and _in_segment(frame, segment):
				last = frame
				lines.append("file '%s'" % _out.path_join("g%06d.png" % frame))
	var file := FileAccess.open(_out.path_join("gif.txt"), FileAccess.WRITE)
	file.store_string("\n".join(lines) + "\n")
	file.close()


func _process(delta: float) -> bool:
	_frame += 1
	_time += delta
	match _step:
		0:
			_capture_menu()
		1:
			_capture_controls()
		2:
			_goto_warehouse()
		3:
			_capture_step1(delta)
		4:
			_capture_summary(delta, 1)
		5:
			_capture_fleet(delta)
		6:
			_goto_dock(delta)
		7:
			_capture_step2(delta)
		8:
			_capture_summary(delta, 2)
		9:
			_capture_step3(delta)
	if !_headless and !_done:
		# Rendu coupe sur les images qui ne servent pas (le jeu avance quand meme)
		var wanted := _frame % SAMPLE_EVERY == 0 or _shot_targets.has(_frame)
		RenderingServer.render_loop_enabled = wanted
		if wanted:
			_sample(_frame)
	return false


# --- segments du storyboard ---------------------------------------------------------

func _capture_menu() -> void:
	if _time >= MENU_TIME * 0.7:
		_mark("menu")
	if _time >= MENU_TIME:
		_step = 1
		_phase_time = 0.0
		current_scene._show_controls()


func _capture_controls() -> void:
	if _time >= MENU_TIME + CONTROLS_TIME * 0.6:
		_mark("controls")
	if _time >= MENU_TIME + CONTROLS_TIME:
		_step = 2
		_phase_time = 0.0
		_mark("game_begin")
		# Comme le bouton JOUER du menu : vies, contrats tires au sort
		GlobalGame.reset_game()
		GlobalTransition.change_scene("res://src/Levels/Warehouse.tscn")


func _goto_warehouse() -> void:
	if current_scene and current_scene.has_method("_spawn_order"):
		_game = current_scene
		_step = 3
		_phase_time = 0.0


## Step 1 : le bot existant joue jusqu'a avoir tout montre (ou au minuteur), puis
## le bilan s'ouvre : on le repere et on passe au segment suivant
func _capture_step1(delta: float) -> void:
	if !is_instance_valid(_game) or current_scene != _game:
		_finish()
		return
	var summary = _find_script_child(_game, "StageSummary.gd")
	if summary:
		_mark("game_end")
		_mark("summary_1")
		_last_summary = summary
		_release_all()
		_step = 4
		_phase_time = 0.0
		return
	_drive(delta)
	if _game._playing and _step1_done():
		_release_all()
		_game._end_fill_stage()
	# Garde-fou : si le stage ne se termine jamais, on force son bilan
	if _time >= MENU_TIME + CONTROLS_TIME + STEP_MINUTES * 60.0 + 30.0:
		_game._end_fill_stage()


## Assez de cartons au quai, reperes pris et leurs captures / extraits passes
func _step1_done() -> bool:
	if _game._dock.size() < DEMO_BOXES:
		return false
	for mark in STEP1_MARKS:
		if !_marks.has(mark):
			return false
	for shot in SHOTS:
		if shot[1] in STEP1_MARKS and _frame <= _target(shot[1], shot[2]):
			return false
	for segment in SEGMENTS:
		if segment[2] in STEP1_MARKS and _frame <= _target(segment[2], segment[3]):
			return false
	return true


## Bilan de fin de stage : laisse ouvert (compteurs animes) puis valide par
## appel direct (la touche « action » serait aussi avalee par le FleetPicker)
func _capture_summary(delta: float, step: int) -> void:
	_phase_time += delta
	var wait := SUMMARY1_TIME if step == 1 else SUMMARY2_TIME
	if !_summary_confirmed and _phase_time >= wait:
		_summary_confirmed = true
		if is_instance_valid(_last_summary):
			_last_summary.confirm()
	if step == 1:
		if _summary_confirmed:
			_summary_confirmed = false
			_step = 5
			_phase_time = 0.0
			_fleet_added = 0
		return
	# Sans colis charge la ville affiche directement son bilan : on s'arrete la
	if _phase_time >= wait + SUMMARY2_LINGER:
		if current_scene and current_scene.has_method("start_stage"):
			_summary_confirmed = false
			_step = 9
			_phase_time = 0.0
		elif _phase_time > wait + 10.0 or root.get_node("GlobalGame").delivery_fleet.is_empty():
			_mark("cycle_end")
			_finish()


## Step 3 : ecran de l'ordre de conduite, tournee chez les clients, bilan
func _capture_step3(delta: float) -> void:
	_phase_time += delta
	var city = current_scene
	if city == null or !city.has_method("start_stage"):
		_finish()
		return
	if city._ended:
		_release_all()
		if !_marks.has("summary_3"):
			print("ville : ", city.delivered_boxes(), "/", city._customers.size(), " colis, objectif ", city.required_boxes(), ", CA ", GlobalGame.ca_delivered)
		_mark("summary_3")
		_city_wait += delta
		_capture_upgrade(city)
		return
	if !city._started:
		_order_city(city)
		return
	# Le chrono du jeu est maintenu en ville : si le pilote reste bloque, on
	# arrete (partie incomplete)
	if _phase_time > CITY_MAX_TIME:
		_finish()
		return
	_drive_city(city, delta)


## Bilan valide, puis choix de la carte (seulement si la tournee est reussie :
## sinon la validation relancerait la ville)
func _capture_upgrade(city) -> void:
	if _city_wait < SUMMARY3_TIME:
		return
	var picker = _find_script_child(city, "UpgradePicker.gd")
	if picker:
		_mark("upgrade")
	else:
		var summary = _find_script_child(city, "StageSummary.gd")
		if summary and city.delivered_boxes() >= city.required_boxes() and _city_wait < SUMMARY3_TIME + 1.0:
			summary.confirm()
			return
	if _city_wait >= SUMMARY3_TIME + UPGRADE_TIME or (!picker and _city_wait >= SUMMARY3_TIME + 1.0):
		_mark("cycle_end")
		_finish()


## Ordre de passage montre a l'ecran : le vehicule le moins charge est pris
## puis remonte en tete, et la tournee demarre
func _order_city(city) -> void:
	# La demo conduit au plus proche : pas de carte de choix
	city.map_enabled = false
	var picker = city._picker
	if !is_instance_valid(picker):
		return
	if _phase_time >= 0.5:
		_mark("city_order")
	if _phase_time < CITY_ORDER_DELAY:
		return
	_phase_time -= CITY_ORDER_STEP
	var order: Array = picker.order
	var best := 0
	for i in order.size():
		if picker.vehicles[order[i]].count < picker.vehicles[order[best]].count:
			best = i
	if picker.held:
		if picker.cursor > 0:
			picker.move(-1)
		else:
			picker.activate()
			_city_wait = 1.0  # ordre pret : on demarre au prochain pas
	elif _city_wait > 0.0 or best == 0:
		_city_wait = 0.0
		picker.confirm()
		_phase_time = 0.0
	elif picker.cursor != best:
		picker.move(signi(best - picker.cursor))
	else:
		picker.activate()


## Conduit vers le client le plus proche du vehicule en cours, par les rues
func _drive_city(city, delta: float) -> void:
	# Le pilote grille les feux : pas d'arrestation pendant la demo
	city._red_faults = 0
	# Clients tires loin du depot : la tournee va quand meme a son terme
	city._stage_time = maxf(city._stage_time, 20.0)
	var vehicle = city._vehicles[city._current]
	if OS.has_environment("CAPTURE_DEBUG") and _frame % 15 == 0:
		print(_frame, " ville v=", city._current, " a pied=", city._on_foot, " retour=", city._returning,
			" pos=", vehicle.position.round(), " cap=", snappedf(vehicle.heading, 0.01), " vit=", roundi(vehicle.speed),
			" gordon=", city._gordon.position.round(), " colis=", vehicle.boxes.size(),
			" trajet=", _city_path, " marche=", _walk)
	# Vehicule detruit : le jeu attend puis passe seul au suivant
	if city._wreck_time > 0.0:
		_release_moves()
		return
	var left: int = vehicle.boxes.size()
	if city._current != _city_vehicle:
		if _city_vehicle >= 0:
			_mark("next_vehicle")
		_city_vehicle = city._current
		_city_left = left
		_city_path.clear()
	elif left < _city_left:
		_mark("delivery")
		_city_left = left
	if _phase_time >= 3.0:
		_mark("city")
	# Vehicule vide : on replanifie une fois, vers le parking
	if city._returning != _city_returning:
		_city_returning = city._returning
		_city_path.clear()
		_walk.clear()
	if city._on_foot:
		_walk_city(city, vehicle, delta)
		return
	if _city_path.is_empty() or (!_city_returning and _city_target.done):
		_plan_city(city, vehicle)
		if _city_path.is_empty():
			return
	if _stage_crash(city, vehicle, delta):
		return
	# Client a portee : le colis est lance du volant (sans ecart pour la demo)
	var ratio: float = absf(vehicle.speed) / float(GlobalGame.VEHICLES[vehicle.kind].top_speed)
	var target: Dictionary = city._throw_target()
	if !_city_returning and !target.is_empty() and city._flight.is_empty() and city.can_throw(target.box) and ratio < city.THROW_SPEED_MAX:
		city.throw_parcel(Vector2.ZERO)
		_mark("city_throw")
	# Devant la porte : on freine, puis on descend a l'arret
	if !_city_returning and _city_path.size() == 1 and vehicle.position.distance_to(_city_target.pos) < CITY_STOP_DIST:
		_press("move_left", false)
		_press("move_right", false)
		_press("move_up", vehicle.speed < -city.SKIP_SPEED)
		_press("move_down", vehicle.speed > city.SKIP_SPEED)
		if absf(vehicle.speed) <= city.SKIP_SPEED:
			_release_moves()
			_walk.clear()
			city.use_vehicle()
		return
	var goal: Vector2 = _city_path[0]
	var along: Vector2 = goal - _city_from
	var left_dist: float = along.normalized().dot(goal - vehicle.position)
	if vehicle.position.distance_to(goal) < 6.0 or (_city_path.size() > 1
			and (vehicle.position.distance_to(goal) < 26.0 or left_dist < 26.0)):
		_city_from = _city_path.pop_front()
		return
	var to: Vector2 = _city_aim(city, vehicle, delta) - vehicle.position
	var turn := wrapf(to.angle() - vehicle.heading, -PI, PI)
	# Coince contre un mur ou une voiture : petite marche arriere
	# (jugee au deplacement : la vitesse remonte meme contre un mur), de plus en
	# plus longue tant que le vehicule reste au meme endroit
	if vehicle.position.distance_to(_city_anchor) > 40.0:
		_city_anchor = vehicle.position
		_city_tries = 0
	if _city_reverse > 0.0 or vehicle.position.distance_to(_city_last) > 5.0:
		_city_last = vehicle.position
		_city_stuck = 0.0
	_city_stuck += delta
	if _city_stuck > 0.8:
		_city_stuck = 0.0
		_city_tries += 1
		_city_reverse = minf(0.6 * _city_tries, 2.4)
	_city_reverse = maxf(0.0, _city_reverse - delta)
	if _city_reverse > 0.0:
		_press("move_up", false)
		_press("move_down", true)
		_press("move_left", turn > 0.0)
		_press("move_right", turn <= 0.0)
		return
	_press("move_down", false)
	_press("move_left", turn < -0.08)
	_press("move_right", turn > 0.08)
	# Ralentit dans les virages et a l'approche du point vise
	var limit := 30.0 if absf(turn) > 0.4 else clampf(to.length() * 1.6, 45.0, 120.0)
	_press("move_up", vehicle.speed < limit)


## A pied, sans teleportation : prendre le colis a l'arriere, le porter a la
## porte, puis remonter s'il en reste, en contournant le vehicule
func _walk_city(city, vehicle, delta: float) -> void:
	var gordon = city._gordon
	var pos: Vector2 = gordon.position
	var door: Vector2 = _city_target.pos
	var half: Vector2 = vehicle.half_size
	var forward := Vector2.from_angle(vehicle.heading)
	var lateral := forward.orthogonal()
	# Coince : on passe au point suivant
	_walk_stuck = _walk_stuck + delta if pos.distance_to(_walk_last) < 0.5 else 0.0
	_walk_last = pos
	if _walk_stuck > 1.0 and !_walk.is_empty():
		_walk_stuck = 0.0
		_walk.pop_front()
	if !_walk.is_empty() and pos.distance_to(_walk[0]) < 3.0:
		_walk.pop_front()
	if _walk.is_empty():
		var goal := door
		if !gordon.carrying:
			if _city_target.done or city._returning:
				# Portiere : sur le flanc, vers l'avant, loin du coffre
				var side := 1.0 if (pos - vehicle.position).dot(lateral) >= 0.0 else -1.0
				goal = vehicle.position + lateral * side * (half.x + 8.0) + forward * half.y
			else:
				goal = vehicle.position - forward * (half.y + 8.0)
		if pos.distance_to(goal) < 5.0:
			_release_moves()
			# Mains vides et plus rien a prendre : on est a la portiere
			if !gordon.carrying and (_city_target.done or city._returning):
				city.use_vehicle()
			else:
				city.interact()
			return
		# Par le coin arriere, du cote du but (ou de Gordon pour aller au coffre)
		var from_side := pos if goal != door else door
		var side := 1.0 if (from_side - vehicle.position).dot(lateral) >= 0.0 else -1.0
		var corner: Vector2 = vehicle.position + lateral * side * (half.x + 9.0) - forward * (half.y + 9.0)
		_walk.append(corner)
		_walk.append(goal)
	var to: Vector2 = _walk[0] - pos
	_press("move_left", to.x < -1.5)
	_press("move_right", to.x > 1.5)
	_press("move_up", to.y < -1.5)
	_press("move_down", to.y > 1.5)


func _release_moves() -> void:
	for action in ["move_left", "move_right", "move_up", "move_down"]:
		_press(action, false)


## Accident mis en scene (une fois) : vrai tant qu'il tient le volant
func _stage_crash(city, vehicle, delta: float) -> bool:
	if _crash_state == 0:
		return _start_crash(city, vehicle)
	if _crash_state != 1:
		return false
	_crash_time += delta
	if _crash_time > CRASH_TIMEOUT:
		print("accident abandonne")
		_crash_state = 2
		_city_path.clear()
		return false
	if _crash_hit >= 0.0:
		_crash_hit += delta
		if _crash_hit >= CRASH_LAST_DELAY and vehicle.health > CRASH_LAST_HEALTH:
			vehicle.health = CRASH_LAST_HEALTH
			_show_health(city, vehicle)
	var to: Vector2 = _crash_car.position - vehicle.position
	var turn := wrapf(to.angle() - vehicle.heading, -PI, PI)
	# Voiture depassee sans la toucher : on recule aussi
	if absf(turn) > PI / 2.0 and _crash_back <= 0.0:
		_crash_back = CRASH_BACK_TIME
	_crash_back = maxf(0.0, _crash_back - delta)
	var back := _crash_back > 0.0
	_press("move_up", !back)
	_press("move_down", back)
	_press("move_left", !back and turn < -0.05)
	_press("move_right", !back and turn > 0.05)
	return true


## Sur un troncon droit, loin d'un carrefour : use le vehicule et amene en face
## une voiture hors de l'ecran. Ni scooter ni dernier vehicule de la tournee
func _start_crash(city, vehicle) -> bool:
	if !city._returning or vehicle.kind == "scooter" or city._order_index + 1 >= city._order.size():
		return false
	var along: Vector2 = _city_path[0] - _city_from
	var horizontal := absf(along.x) > absf(along.y)
	var dir := Vector2(signf(along.x), 0.0) if horizontal else Vector2(0.0, signf(along.y))
	if vehicle.speed < 50.0 or absf(wrapf(dir.angle() - vehicle.heading, -PI, PI)) > 0.15:
		return false
	var pos: Vector2 = vehicle.position
	var coord: float = (pos.x if horizontal else pos.y) - city.MARGIN
	var across: float = (pos.y if horizontal else pos.x) - city.MARGIN
	var street := roundi(across / city.CELL)
	var off := fposmod(coord, city.CELL)
	if absf(across - street * city.CELL) > 30.0 or off < CRASH_CLEAR or off > city.CELL - CRASH_CLEAR:
		return false
	if city._traffic.is_empty():
		return false
	var traffic = city._traffic[0]
	# La voiture : entre deux carrefours, hors de leurs virages
	var ahead: float = coord + CRASH_CAR_AHEAD * (dir.x + dir.y)
	var cell := floori(ahead / city.CELL)
	var ahead_off := fposmod(ahead, city.CELL)
	if cell < 0 or cell > city.GRID - 2 or ahead_off < traffic.TURN + 4.0 \
			or ahead_off > city.CELL - traffic.TURN - 4.0:
		return false
	var low := Vector2i(cell, street) if horizontal else Vector2i(street, cell)
	var high := low + (Vector2i(1, 0) if horizontal else Vector2i(0, 1))
	var forward := dir.x + dir.y > 0.0
	var from := high if forward else low
	var to := low if forward else high
	var axis: Vector2 = city.inter(low) + Vector2(absf(dir.x), absf(dir.y)) * ahead_off
	var spot: Vector2 = axis + traffic._lane_offset(-dir)
	var car = null
	for other in city._traffic:
		if other.position.distance_to(spot) < 60.0:
			return false
		if car == null and other.position.distance_to(pos) > 320.0:
			car = other
	if car == null:
		return false
	car.from = from
	car.to = to
	car.prev = car.NONE
	var straight := to * 2 - from
	var inside: bool = straight.x >= 0 and straight.y >= 0 and straight.x < city.GRID and straight.y < city.GRID
	car.next = straight if inside else city.random_neighbor(to, from)
	car.axis_pos = axis
	car.holding = car.NONE
	car.stopping = false
	car.stuck = 0.0
	car.wait = 0.0
	car.speed = car.SPEED
	car._place()
	_crash_car = car

	# Usure : nez, flanc, arriere
	var nose := Vector2.from_angle(vehicle.heading)
	var fragility: float = GlobalGame.VEHICLES[vehicle.kind].fragility
	for normal: Vector2 in [-nose, nose.orthogonal(), nose]:
		vehicle.knock = normal
		vehicle.impact = CRASH_WEAR / (vehicle.DAMAGE_RATIO * fragility)
		vehicle.take_damage()
	vehicle.knock = Vector2.ZERO
	_show_health(city, vehicle)

	_crash_state = 1
	_crash_time = 0.0
	city.damaged.connect(_on_demo_damaged)
	city.crashed.connect(_on_demo_crashed)
	city.wrecked.connect(_on_demo_wrecked)
	return true


func _show_health(city, vehicle) -> void:
	city._health_bar.reset(vehicle.health)
	city._health_bar.fill_color = city.health_color(vehicle.health)


func _on_demo_damaged() -> void:
	if _crash_state == 1:
		_mark("damage")
		_crash_hit = maxf(_crash_hit, 0.0)


func _on_demo_crashed() -> void:
	if _crash_state == 1:
		_crash_back = CRASH_BACK_TIME


func _on_demo_wrecked() -> void:
	if _crash_state == 1:
		_mark("wrecked")
		_crash_state = 2
		_city_reverse = 0.0
		_city_stuck = 0.0


## Point vise : un peu en avant sur le troncon en cours, dans la voie de droite,
## ou celle de gauche le temps de depasser ou d'eviter une voiture
func _city_aim(city, vehicle, delta: float) -> Vector2:
	var goal: Vector2 = _city_path[0]
	var along: Vector2 = goal - _city_from
	# Troncon court (depot, devant la porte) : droit sur le point
	if along.length() < 80.0 or _city_path.size() == 1:
		return goal
	var dir := along.normalized()
	var right := Vector2(-dir.y, dir.x)
	_city_pass = maxf(0.0, _city_pass - delta)
	for car in city._traffic:
		var d: Vector2 = car.position - vehicle.position
		var ahead := d.dot(dir)
		var side: float = (car.position - _city_from).dot(right)
		if ahead > 0.0 and ahead < CITY_PASS_DIST and side > 4.0 and side < CITY_LANE * 2.0:
			_city_pass = 0.8
	var done := clampf((vehicle.position - _city_from).dot(dir) + CITY_AIM_AHEAD, 0.0, along.length())
	return _city_from + dir * done + right * (-CITY_LANE if _city_pass > 0.0 else CITY_LANE)


## Trajet dans les rues : carrefour le plus proche, puis une ligne droite par
## axe jusqu'au carrefour du client, puis le bord de rue devant sa porte.
## Vehicule vide : par la rue du bas jusqu'au parking
func _plan_city(city, vehicle) -> void:
	_city_path.clear()
	_city_from = vehicle.position
	var here: Vector2 = (vehicle.position - Vector2.ONE * city.MARGIN) / city.CELL
	var from := Vector2i(clampi(roundi(here.x), 0, city.GRID - 1), clampi(roundi(here.y), 0, city.GRID - 1))
	if city._returning:
		var col := clampi(roundi((city.DEPOT.x - city.MARGIN) / city.CELL), 0, city.GRID - 1)
		var bottom: Vector2 = city.inter(Vector2i(col, city.GRID - 1))
		_city_path.append(city.inter(from))
		_city_path.append(city.inter(Vector2i(from.x, city.GRID - 1)))
		_city_path.append(bottom)
		_city_path.append(Vector2(city.DEPOT.x, bottom.y))
		_city_path.append(city.DEPOT)
		_dedupe_city_path()
		return
	var best := INF
	for c in city._customers:
		if c.done or c.vehicle != city._current:
			continue
		var d: float = vehicle.position.distance_to(c.pos)
		if d < best:
			best = d
			_city_target = c
	if best == INF:
		return
	# Au depart du depot : d'abord rejoindre la rue du bas
	if vehicle.position.distance_to(city.DEPOT) < city.DEPOT_REACH:
		_city_path.append(Vector2(city.DEPOT.x, city.inter(Vector2i(0, city.GRID - 1)).y))
		from = Vector2i(1, city.GRID - 1)
	var ci: Vector2i = _city_target.ci
	var door: Vector2 = _city_target.pos
	var off: Vector2 = door - city.inter(ci)
	var along_x := absf(off.x) > absf(off.y)
	_city_path.append(city.inter(from))
	# Le dernier troncon suit la rue devant la porte
	var corner := Vector2i(from.x, ci.y) if along_x else Vector2i(ci.x, from.y)
	_city_path.append(city.inter(corner))
	_city_path.append(city.inter(ci))
	_dedupe_city_path()
	if along_x:
		_city_path.append(Vector2(door.x, city.inter(ci).y + signf(off.y) * 12.0))
	else:
		_city_path.append(Vector2(city.inter(ci).x + signf(off.x) * 12.0, door.y))


func _dedupe_city_path() -> void:
	for i in range(_city_path.size() - 1, 0, -1):
		if _city_path[i].is_equal_approx(_city_path[i - 1]):
			_city_path.remove_at(i)


## Composition de la flotte : le selecteur est montre vide, puis les
## vehicules sont ajoutes un par un et le step 2 demarre
func _capture_fleet(delta: float) -> void:
	_phase_time += delta
	var picker = _find_script_child(_game, "FleetPicker.gd")
	if picker:
		_mark("fleet")
		var adds_done := FLEET_SHOW_TIME + FLEET_ADD_DELAY * _fleet_added
		if _fleet_added < FLEET_DEMO.size():
			if _phase_time >= adds_done:
				picker._add(FLEET_DEMO[_fleet_added])
				_fleet_added += 1
		elif _phase_time >= adds_done + FLEET_CONFIRM_DELAY:
			picker.confirm()
			_step = 6
			_phase_time = 0.0
		return
	# Quai vide a la fin du step 1 : pas de selecteur, le bilan du step 2
	# s'affiche directement (rien a charger)
	if _phase_time > 1.5:
		var summary = _find_script_child(_game, "StageSummary.gd")
		if summary and summary != _last_summary:
			_mark("summary_2")
			_last_summary = summary
			_step = 8
			_phase_time = 0.0


## Changement de scene vers le quai de chargement (fondu compris)
func _goto_dock(delta: float) -> void:
	_phase_time += delta
	var scene := current_scene
	if scene and scene.get_script() and scene.get_script().resource_path.ends_with("LoadingDock.gd"):
		_dock_scene = scene
		_dock_phase = 0
		_dock_fork_count = 0
		_dock_start_time = _time
		_mark("dock_begin")
		_step = 7
		_phase_time = 0.0
	elif _phase_time > 10.0:
		_finish()


## Step 2 (LoadingDock) : file de colis a gauche, chariot, colonne de
## vehicules a droite ; le stage se termine par son minuteur ou file vide
func _capture_step2(delta: float) -> void:
	if !is_instance_valid(_dock_scene) or current_scene != _dock_scene:
		_finish()
		return
	if !_dock_scene._playing:
		var summary = _find_script_child(_dock_scene, "StageSummary.gd")
		if summary:
			_mark("summary_2")
			_last_summary = summary
			_release_all()
			_step = 8
			_phase_time = 0.0
		return
	_drive_dock(delta)
	# Un vehicule plein est parti (charge a la main ou au chariot)
	if !GlobalGame.delivery_fleet.is_empty():
		_mark("depart")
	# Garde-fou : si le stage ne se termine jamais, on force son bilan
	if _time - _dock_start_time > STEP_MINUTES * 60.0 + 30.0:
		_dock_scene._end_load_stage()


func _finish() -> void:
	_release_all()
	var lines := PackedStringArray()
	for name in _marks:
		lines.append("%s %d" % [name, _marks[name]])
	var file := FileAccess.open(_out.path_join("marks.txt"), FileAccess.WRITE)
	file.store_string("\n".join(lines) + "\n")
	file.close()
	var missing := REQUIRED_MARKS.filter(func(mark): return !_marks.has(mark))
	if missing.is_empty():
		FileAccess.open(_out.path_join("complete.txt"), FileAccess.WRITE).close()
	else:
		print("Reperes manquants : ", ", ".join(missing))
	_done = true
	if !_headless:
		# Captures visees apres la fin de la partie : derniere image
		for target in _shot_targets:
			for name in _shot_targets[target]:
				_save_shot_from_ring(name, target)
		if _only != "gif":
			for shot in SHOTS:
				if !_marks.has(shot[1]):
					print("Repere « ", shot[1], " » absent : pas de capture ", shot[0])
		if _only != "screenshots":
			_write_gif_list()
	if _had_scores:
		var f := FileAccess.open(SCORES_PATH, FileAccess.WRITE)
		f.store_buffer(_scores_backup)
		f.close()
	elif FileAccess.file_exists(SCORES_PATH):
		DirAccess.remove_absolute(SCORES_PATH)
	print("marks: ", _marks)
	quit()


# --- entrees simulees ------------------------------------------------------------

func _press(action: String, on: bool) -> void:
	# L'etat reel compte aussi : si la fenetre perd le focus, Godot relache les
	# touches et le pilote resterait sur place en les croyant enfoncees
	if _pressed.get(action, false) == on and Input.is_action_pressed(action) == on:
		return
	_pressed[action] = on
	var event := InputEventAction.new()
	event.action = action
	event.pressed = on
	event.strength = 1.0 if on else 0.0
	Input.parse_input_event(event)


func _tap(action: String) -> void:
	_press(action, true)
	_release_later(action)


func _release_later(action: String) -> void:
	await process_frame
	await process_frame
	_press(action, false)


func _steer(dir: Vector2) -> void:
	_press("move_left", dir.x < 0)
	_press("move_right", dir.x > 0)
	_press("move_up", dir.y < 0)
	_press("move_down", dir.y > 0)


func _release_all() -> void:
	for action in _pressed.keys():
		_press(action, false)


# --- pilote ----------------------------------------------------------------------

func _drive(delta: float) -> void:
	if OS.has_environment("CAPTURE_DEBUG") and _frame % 15 == 0:
		print(_frame, " pos=", _game._gordon.position.round(), " carry=", _game._gordon.carried,
			" goal=", _goal_kind, " ", _goal.round(), " path=", _path, " lives=", GlobalGame.lives)
	var gordon = _game._gordon
	_track_marks()
	if !_game._playing:
		_steer(Vector2.ZERO)
		return
	# Jamais de fin de partie pendant la demo (un coeur perdu reste visible)
	if GlobalGame.lives < 2:
		GlobalGame.lives = 2
		_game._refresh_hud()
	_cooldown = maxf(0.0, _cooldown - delta)
	if !_sheep_sent and _time >= MENU_TIME + CONTROLS_TIME + SHEEP_TIME:
		_sheep_sent = true
		_game._start_event("sheep")
		_mark("sheep")
	if !_restock_sent and _time >= MENU_TIME + CONTROLS_TIME + RESTOCK_TIME:
		_restock_sent = true
		_force_restock()

	if _throw_phase > 0:
		_do_throw(delta)
		return

	_choose_goal(gordon)
	if _path.is_empty():
		_steer(Vector2.ZERO)
		if _cooldown <= 0.0:
			_arrived(gordon)
		return
	_follow(gordon, delta)


## Vide le stock d'un produit (de preference demande par aucun carton) : le jeu
## lance alors son reassort normal
func _force_restock() -> void:
	var wanted: Array = [_game._gordon.carried]
	for box in _game._boxes:
		wanted.append_array(box.items)
	var products: Array = GlobalGame.products_for_level(_game._level)
	var free := products.filter(func(p): return !(p in wanted))
	var product: String = free[0] if !free.is_empty() else products[0]
	for shelf in _game._shelves:
		for i in shelf.slots.size():
			if shelf.slots[i] == product:
				shelf.set_slot(i, "")
	_game._check_restock(product)


func _track_marks() -> void:
	# Le niveau ne monte plus pendant le step 1 (il progresse par cycle) et
	# les cartons speciaux n'apparaissent qu'au niveau 2 : plus de reperes
	# level / special ici
	if _game._streak >= 3:
		# Serie de colis reussis (coeur offert toutes les HEART_STREAK) :
		# l'ancienne mechanic "combo" (multiplicateur) n'existe plus
		_mark("streak")
	if _game._dock.size() >= 2:
		# Pile du quai lisible (marquage DockMark) : deux colis empiles
		_mark("dockpile")
	if !_game._powerups.is_empty():
		_mark("powerup")
	for child in _game._world.get_children():
		if child.get_script() and child.get_script().resource_path.ends_with("TRex.gd"):
			# chariot de cartons (reassort) ou de bonus
			_mark("restock" if child._restock else "trex")
	if !_game._puddles.is_empty():
		_mark("puddle")


func _urgent_boxes() -> Array:
	var boxes: Array = _game._boxes.filter(func(b): return b.state == 0 and b.position.x > 0)
	boxes.sort_custom(func(a, b): return a.time_left < b.time_left)
	return boxes


func _missing(box) -> Array:
	return box.items.filter(func(p): return !(p in box.inserted))


func _shelf_with(product: String):
	var best = null
	var best_d := INF
	for shelf in _game._shelves:
		if shelf.broken:
			continue
		for i in shelf.slots.size():
			if shelf.slots[i] == product and shelf.counts[i] > 0:
				var d: float = shelf.position.distance_to(_game._gordon.position)
				if d < best_d:
					best = shelf
					best_d = d
	return best


func _set_goal(kind: String, ref: Object, pos: Vector2) -> void:
	# Meme objectif : on suit seulement un carton qui avance encore
	if kind == _goal_kind and ref == _goal_ref:
		if kind == "box" and absf(pos.x - _goal.x) > 6.0:
			_goal = pos
			_replan()
		return
	_goal_kind = kind
	_goal_ref = ref
	_goal = pos
	_replan()


func _choose_goal(gordon) -> void:
	var boxes := _urgent_boxes()
	if gordon.is_carrying():
		var product: String = gordon.carried
		for box in boxes:
			if box.accepts(product):
				if _throw_plan and box.accepts_throw(product) and box.arrived:
					_set_goal("throw", box, Vector2(box.position.x, STAND_ROW1))
				else:
					_set_goal("box", box, Vector2(box.position.x, STAND_BOX))
				return
		# Plus personne n'en veut : retour sur une etagere
		for shelf in _game._shelves:
			if !shelf.broken and shelf.get_slot_for(product) != -1:
				_set_goal("shelf", shelf, _stand_for(shelf))
				return
		_set_goal("drop", null, gordon.position)
		return

	for box in boxes:
		for product in _missing(box):
			for item in _game._floor_items:
				if item.product == product:
					_set_goal("floor", item, item.position)
					return
			var shelf = _shelf_with(product)
			if shelf:
				_set_goal("shelf", shelf, _stand_for(shelf))
				return
	for powerup in _game._powerups:
		_set_goal("powerup", powerup, powerup.position)
		return
	_set_goal("idle", null, Vector2(260, STAND_BOX - 10))


func _stand_for(shelf) -> Vector2:
	return Vector2(shelf.position.x, STAND_ROW1 if shelf.position.y < 150.0 else STAND_ROW2)


func _band(y: float) -> int:
	return 1 if y < ROW2_TOP else 2


func _replan() -> void:
	var from: Vector2 = _game._gordon.position
	_path.clear()
	_leg_dashed = false
	# Hors de l'allee (contre une etagere) : on y revient d'abord
	var safe := BAND1_SAFE if _band(from.y) == 1 else BAND2_SAFE
	if from.y < safe.x or from.y > safe.y:
		from.y = clampf(from.y, safe.x + 4.0, safe.y - 4.0)
		_path.append(from)
	if _band(from.y) == _band(_goal.y):
		_path.append_array([Vector2(_goal.x, from.y), _goal])
		return
	var mid := (from.x + _goal.x) / 2.0
	var corridor: float = CORRIDORS[0]
	for c in CORRIDORS:
		if absf(c - mid) < absf(corridor - mid):
			corridor = c
	_path.append_array([Vector2(corridor, from.y), Vector2(corridor, _goal.y), Vector2(_goal.x, _goal.y)])


func _follow(gordon, delta: float) -> void:
	var pos: Vector2 = gordon.position
	var target: Vector2 = _path[0]
	var d := target - pos
	var dir := Vector2.ZERO
	# on lache la touche a la distance de freinage (Gordon a de l'elan)
	var v: Vector2 = gordon.velocity
	var brake_x := maxf(ARRIVE, v.x * v.x / (2.0 * gordon.ACCEL) + 1.0)
	var brake_y := maxf(ARRIVE, v.y * v.y / (2.0 * gordon.ACCEL) + 1.0)
	if absf(d.x) > brake_x:
		dir.x = signf(d.x)
	elif absf(d.x) > ARRIVE and absf(v.x) > 5.0:
		pass
	elif absf(d.y) > brake_y:
		dir.y = signf(d.y)
	elif absf(d.y) > ARRIVE and absf(v.y) > 5.0:
		pass
	else:
		_path.pop_front()
		_leg_dashed = false
		if _path.is_empty():
			_steer(Vector2.ZERO)
		return
	_steer(dir)
	# Grande ligne droite dans une allee : un petit dash
	if !_leg_dashed and dir.x != 0.0 and absf(d.x) > DASH_MIN:
		_leg_dashed = true
		_tap("dash")
	# Bloque : mouton endormi devant -> pas de cote ; sinon (flaque,
	# etagere) on recalcule le trajet
	if pos.distance_to(_last_pos) < 0.3:
		_stuck_time += delta
		if _stuck_time > 0.4:
			_stuck_time = 0.0
			var sheep = _game._sheep
			if is_instance_valid(sheep) and sheep.is_blocking() and pos.distance_to(sheep.position) < 30.0:
				_sidestep(pos, dir, sheep.position)
			else:
				_replan()
	else:
		_stuck_time = 0.0
	_last_pos = pos


# Contourne l'obstacle : un pas perpendiculaire, du cote libre de l'allee
func _sidestep(pos: Vector2, dir: Vector2, obstacle: Vector2) -> void:
	var step := Vector2.ZERO
	if dir.x != 0.0:
		var safe := BAND1_SAFE if _band(pos.y) == 1 else BAND2_SAFE
		var s := 1.0 if pos.y >= obstacle.y else -1.0
		if pos.y + s * 16.0 < safe.x or pos.y + s * 16.0 > safe.y:
			s = -s
		step = Vector2(0, s * 16.0)
		_path.push_front(pos + step)
	else:
		# dans un couloir : de cote, puis on longe jusqu'a la hauteur visee
		step = Vector2((1.0 if pos.x >= obstacle.x else -1.0) * 22.0, 0)
		var next: Vector2 = _path[0]
		_path.push_front(Vector2(pos.x + step.x, next.y))
		_path.push_front(pos + step)
	_leg_dashed = true


func _arrived(gordon) -> void:
	match _goal_kind:
		"throw":
			_throw_phase = 1
			_throw_hold = 0.0
			return
		"powerup", "idle":
			_goal_kind = ""
			return
	var was_carrying: bool = gordon.is_carrying()
	_tap("action")
	_cooldown = 0.2
	_goal_kind = ""
	if !was_carrying:
		# De temps en temps, le produit sera lance depuis l'allee du haut
		_throw_plan = (_deliveries + 1) % THROW_EVERY == 0
	else:
		_deliveries += 1
		_throw_plan = false


# Lancer depuis l'allee du haut : se tourner vers le tapis puis charger
func _do_throw(delta: float) -> void:
	var gordon = _game._gordon
	match _throw_phase:
		1:
			_steer(Vector2.DOWN)
			_throw_phase = 2
		2:
			_steer(Vector2.ZERO)
			_press("throw", true)
			_throw_phase = 3
		3:
			_throw_hold += delta
			var distance: float = _game.BOX_Y - gordon.position.y
			var charge: float = clampf((distance - 64.0) / (180.0 - 64.0), 0.0, 1.0)
			if _throw_hold >= charge * 0.8:
				_press("throw", false)
				_mark("throw")
				_deliveries += 1
				_throw_plan = false
				_throw_phase = 0
				_goal_kind = ""
				_cooldown = 0.3


# --- pilote du step 2 (LoadingDock) ---------------------------------------------------

## Enfant dont le script se termine par `suffix` (bilan, selecteur de flotte)
func _find_script_child(node: Node, suffix: String):
	for child in node.get_children():
		var script = child.get_script()
		if script and script.resource_path.ends_with(suffix):
			return child
	return null


## Pieds de Gordon pour prendre la tete de file (RACK_REACH = 26)
func _dock_rack_spot() -> Vector2:
	# Cote est de la colonne : la pile est solide (collider RackColumn de la
	# scene), les pieds restent a RACK_REACH du colis de tete (RACK_X, HEAD_Y)
	return Vector2(_dock_scene.RACK_X + 18.0, _dock_scene.HEAD_Y)


## Pieds de Gordon pour charger un vehicule : cote sud, vers l'arriere du
## profil (VEHICLE_REACH = 34)
func _dock_vehicle_spot(vehicle) -> Vector2:
	return Vector2(vehicle.position.x - vehicle.get_width() / 4.0, vehicle.position.y + 16.0)


func _dock_interact() -> bool:
	if _dock_cooldown > 0.0:
		return false
	_dock_cooldown = 0.3
	_dock_scene._interact()
	return true


func _drive_dock(delta: float) -> void:
	var gordon = _dock_scene._gordon
	_dock_cooldown = maxf(0.0, _dock_cooldown - delta)
	if OS.has_environment("CAPTURE_DEBUG") and _frame % 15 == 0:
		var fork_n := -1
		var fork_pos := Vector2.ZERO
		if _dock_scene._fork:
			fork_n = _dock_scene._fork.boxes.size()
			fork_pos = _dock_scene._fork.position
		print(_frame, " dock phase=", _dock_phase,
			" pos=", gordon.position.round(), " fork=", fork_n, " @", fork_pos.round(),
			" vel=", gordon.velocity.round(), " pressed=", _pressed,
			" carry=", _dock_scene._carried_box != null, " file=", _dock_scene._dock.size(),
			" gares=", _dock_scene._parked.size())
	# Colis porte : son adresse clignote en or sur la mini-carte (reperes
	# pour la capture du point clignotant)
	if _dock_scene._carried_box != null:
		_mark("carry")
	match _dock_phase:
		0:
			# Attente du premier vehicule gare (tween d'entree)
			if !_dock_scene._parked.is_empty():
				_dock_phase = 1
		1:
			_dock_phase_enter(gordon, delta)
		2:
			_dock_phase_take(gordon, delta)
		3:
			_dock_phase_unload(gordon, delta)
		4:
			_dock_phase_manual(gordon, delta)


## Rejoint le chariot a pied et monte au volant
func _dock_phase_enter(gordon, delta: float) -> void:
	if _dock_scene._fork == null:
		return
	if _dock_scene._driving:
		_dock_phase = 2
		return
	if _dock_goto(gordon, delta, _dock_scene._fork.position + Vector2(-16, 8)):
		_dock_interact()


## Au volant : prend jusqu'a _dock_fork_goal colis a la tete de file
func _dock_phase_take(gordon, delta: float) -> void:
	var fork = _dock_scene._fork
	if _dock_fork_goal == 0:
		_dock_fork_goal = clampi(_dock_scene._dock.size() - MANUAL_MIN_BOXES, 1, FORK_DEMO_BOXES)
	if _dock_fork_count >= _dock_fork_goal or _dock_scene._dock.is_empty() \
			or fork.is_full() or fork.blocks_stack():
		_mark("pallet_full")
		_dock_phase = 3
		return
	# A l'est de la pile (solide pour le chariot), a FORK_TAKE_REACH de la tete
	if _dock_goto(gordon, delta, Vector2(_dock_scene.RACK_X + 28.0, _dock_scene.HEAD_Y)):
		if _dock_interact():
			_dock_fork_count += 1


## Conduit jusqu'a un vehicule, y vide les fourches, puis descend (dash)
func _dock_phase_unload(gordon, delta: float) -> void:
	var fork = _dock_scene._fork
	if !_dock_scene._driving:
		_dock_phase = 4
		return
	if fork.is_empty():
		_steer(Vector2.ZERO)
		if !_pressed.get("dash", false):
			_tap("dash")
		return
	var vehicle = _dock_load_target()
	if vehicle == null:
		_steer(Vector2.ZERO)
		return
	# Des que le jeu accepte le dechargement (son test, pas une distance)
	var touched = _dock_scene._fork_unload_target()
	if touched != null and !touched.is_full():
		_steer(Vector2.ZERO)
		if _dock_interact():
			_mark("unload")
		return
	# D'abord a l'ouest de toute la colonne, a la hauteur du vehicule, puis
	# marche avant jusqu'a le toucher
	var widest := 0.0
	for parked in _dock_scene._parked:
		widest = maxf(widest, parked.get_width())
	var stage := Vector2(_dock_scene.COLUMN_X - widest / 2.0 - 34.0, vehicle.position.y)
	if fork.position.x > stage.x - ARRIVE * 2.0 and absf(fork.position.y - stage.y) <= ARRIVE * 2.0:
		_steer(Vector2.RIGHT)
	else:
		_dock_goto(gordon, delta, stage)


## Vehicule gare le plus proche d'etre plein (pour voir un depart vite),
## null tant qu'un vehicule entre encore (tween de marche arriere sur x)
func _dock_load_target():
	var best = null
	var best_free := 1 << 30
	for vehicle in _dock_scene._parked:
		if absf(vehicle.position.x - _dock_scene.COLUMN_X) > 2.0:
			return null
		var free: int = vehicle.capacity - vehicle.loaded.size()
		if free > 0 and free < best_free:
			best = vehicle
			best_free = free
	return best


## Le reste de la file part a la main : tete de file puis cote sud du
## premier vehicule gare ; un vehicule plein demarre et sort (repere depart)
func _dock_phase_manual(gordon, delta: float) -> void:
	if _dock_scene._carried_box != null:
		var vehicle = _dock_load_target()
		if vehicle == null:
			_steer(Vector2.ZERO)
			return
		if _dock_goto(gordon, delta, _dock_vehicle_spot(vehicle)):
			_dock_interact()
		return
	if _dock_scene._dock.is_empty():
		_steer(Vector2.ZERO)  # plus rien a charger : le stage se termine
		return
	# Retour d'un vehicule plus haut que la tete de file : descendre a l'ecart
	# de la pile (solide) avant de l'aborder par le cote
	var spot := _dock_rack_spot()
	if gordon.position.y < spot.y - ARRIVE * 2.0:
		_dock_goto(gordon, delta, spot + Vector2(32, 0))
		return
	if _dock_goto(gordon, delta, spot):
		_dock_interact()


## Trajet direct (sol degage) avec freinage a ARRIVE, comme a l'entrepot.
## La colonne de vehicules barre tout trajet vertical a l'est de la colonne :
## vers elle, on monte d'abord a la hauteur visee loin de la colonne.
func _dock_goto(gordon, delta: float, target: Vector2) -> bool:
	# Au volant, c'est la position et l'elan du chariot qui comptent
	var driving: bool = _dock_scene._driving
	var pos: Vector2 = _dock_scene._fork.position if driving else gordon.position
	var d: Vector2 = target - pos
	var v: Vector2 = _dock_scene._fork_velocity if driving else gordon.velocity
	var accel: float = _dock_scene.FORK_ACCEL if driving else gordon.ACCEL
	var dir := Vector2.ZERO
	var brake_x := maxf(ARRIVE, v.x * v.x / (2.0 * accel) + 1.0)
	var brake_y := maxf(ARRIVE, v.y * v.y / (2.0 * accel) + 1.0)
	var y_first: bool = target.x > _dock_scene.COLUMN_X - 44.0 and absf(d.y) > 8.0
	if y_first:
		if absf(d.y) > brake_y:
			dir.y = signf(d.y)
		elif absf(d.y) > ARRIVE and absf(v.y) > 5.0:
			pass
		elif absf(d.x) > brake_x:
			dir.x = signf(d.x)
		elif absf(d.x) > ARRIVE and absf(v.x) > 5.0:
			pass
		else:
			_steer(Vector2.ZERO)
			return true
	elif absf(d.x) > brake_x:
		dir.x = signf(d.x)
	elif absf(d.x) > ARRIVE and absf(v.x) > 5.0:
		pass
	elif absf(d.y) > brake_y:
		dir.y = signf(d.y)
	elif absf(d.y) > ARRIVE and absf(v.y) > 5.0:
		pass
	else:
		_steer(Vector2.ZERO)
		return true
	_steer(dir)
	return false
