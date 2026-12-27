extends Node2D

## Quai de chargement (step 2) : scene dediee au chargement des colis dans
## les vehicules. A gauche, la file FIFO des colis remplis au step 1 (tete
## de file en bas, seul le colis de tete est prenable, a portee + action).
## A droite, la colonne verticale des vehicules gares en vue de profil
## (vers la droite, cul vers l'allee) : ils entrent en marche arriere depuis
## la droite, un vehicule plein repart en avant vers la droite et le suivant
## de la flotte prend sa place.
## Gordon charge a la main par le cote sud des vehicules, ou monte dans le
## chariot elevateur (3 colis) et le conduit : action prend la tete de file
## ou vide les fourches, dash descend. La mini-carte montre en or clignotant
## la destination en ville du colis porte (au volant : celui du sommet), puis
## garde celles des colis charges a la couleur de leur vehicule.

# L'ecran du HUD ; le quai, lui, est plus grand et vu dezoome
const SCREEN := Vector2(480, 270)
const WORLD := Vector2(720, 405)
# 1 px du jeu = 2 px de la fenetre 1440x810
const ZOOM := 2.0 / 3.0
const WALL_H := 60.0
# File de colis (gauche) : tete en bas, les suivants empiles vers le haut ;
# au-dela de RACK_VISIBLE_MAX, un label "+N" compte les colis caches
const RACK_X := 24.0
# assez bas pour passer sous la mini-carte
const HEAD_Y := 360.0
# Pas de 14 px (numeros masques) : la pile reste lisible et loin de l'aide
const RACK_STEP := 12.0
const RACK_VISIBLE_MAX := 8
const RACK_REACH := 26.0
# Rectangle de la file : le chariot ne la traverse pas
# (jusqu'au bord gauche : on ne se glisse pas derriere)
const RACK_RECT := Rect2(0.0, HEAD_Y - RACK_VISIBLE_MAX * RACK_STEP - 11.0, RACK_X + 9.0, RACK_VISIBLE_MAX * RACK_STEP + 22.0)
# Colonne de vehicules (droite) : gares du haut vers le bas en vue de
# profil, entree en marche arriere depuis la droite de l'ecran ;
# position = les pieds (ground) du vehicule
# x des pieds : le plus large (gros camion, dessin jusqu a x + 74) reste a l ecran
const COLUMN_X := 644.0
const COL_GAP := 24.0
const COL_TOP := 100.0
# Laisse la bande de l'aide en bas (y 256-268 a l'ecran, 384-402 dans le monde)
const COL_BOTTOM := 372.0
# Chariot et portees des interactions
const FORK_START := Vector2(360, 240)
const FORK_REACH := 14.0
const VEHICLE_REACH := 34.0
# Portee de la prise a la file, au volant
const FORK_TAKE_REACH := 36.0
# Marge autour du rectangle du vehicule pour y vider le chariot : au sud,
# meme portee que le chargement a la main (20 = hauteur de l'emprise du chariot)
const FORK_TO_VEHICLE := VEHICLE_REACH - 20.0
# Hauteur du chassis (depuis les pieds) qui arrete le chariot : moins que
# le sprite, pour qu'il passe a l'aise entre deux camions (36 px de jeu au moins)
const FORK_BODY_H := 24.0
# Hauteur de la collision des vehicules (scenes) et emprise des pieds de Gordon
const BODY_H := 14.0
# Au quai, Gordon et les colis sont reduits (le stage 1 reste a l'echelle 1) ;
# le chariot et les vehicules gardent leur taille
const SMALL_SCALE := 0.75
# Colis en main : reduit a 12x12 pour laisser voir le visage de Gordon
const CARRY_SCALE := 0.5
const GORDON_RECT := Rect2(Vector2(-6, -6) * SMALL_SCALE, Vector2(12, 6) * SMALL_SCALE)
# Temps de base du quai, ajoute au temps par colis
const TIME_BASE := 8.0
# Chrono du stage : secondes par colis a charger, et CA par seconde restante
# quand tout est charge
const TIME_PER_BOX := 12.0
# Le delai se resserre a chaque niveau, sans descendre sous le plancher
const TIME_PER_LEVEL := 0.5
const TIME_PER_BOX_MIN := 9.0
# Tournee groupee : CA par colis du meme quartier, au depart d'un vehicule plein
const ROUTE_BONUS := 10
# Zone de tri : places au sol (non solides) et portee pour poser / reprendre
const SORT_SLOTS: Array[Vector2] = [Vector2(200, 340), Vector2(236, 340), Vector2(272, 340)]
const SORT_REACH := 18.0
# Au volant, la place la plus proche (elles sont espacees de 36)
const FORK_SORT_REACH := 26.0
const FleetQueue := preload("res://src/Levels/Dock/FleetQueue.gd")
const SortZone := preload("res://src/Levels/Dock/SortZone.gd")
# Niveau ou la consigne de mise de cote s'affiche seule
const ASIDE_TIP_LEVEL := 2
const TipLine := preload("res://src/UI/TipLine.gd")
# Colis express (dore) : charge dans un vehicule avant ce delai, il est paye
const EXPRESS_TIME := 6.0
const EXPRESS_BONUS := 25
# Colis geant porte a la main : Gordon ralentit
const GIANT_CARRY_FACTOR := 0.65
# Conduite du chariot : vitesse, acceleration, freinage sans direction (les
# deux remplaces par une tres faible adherence dans une flaque) et vitesse
# au-dessus de laquelle un choc abime
const FORK_SPEED := 120.0
const FORK_ACCEL := 200.0
const FORK_BRAKE := 500.0
const FORK_SLIP_ACCEL := 90.0
const CRASH_SPEED := 105.0
# Vehicule presse : niveau, chance a l'arrivee, secondes et CA par place
const HURRY_LEVEL := 3
const HURRY_CHANCE := 0.35
const HURRY_TIME := 9.0
const HURRY_BONUS := 8
# Lancer d'un colis : duree du vol, bonus d'un long lancer dans un vehicule,
# marge autour du sprite qui le recoit ; un colis manque reste a gauche de la
# colonne (FLOOR_MAX_X), jamais sous un vehicule, et hors de la file
const THROW_TIME := 0.35
const THROW_BONUS := 5
const LONG_THROW := Gordon.THROW_MAX * 0.6
const CATCH_MARGIN := 8.0
const FLOOR_MAX_X := 560.0
const FLOOR_BOX_RECT := Rect2(-8, -12, 16, 12)
# Evenements (des GlobalGame.EVENT_LEVEL) : bonus et flaques au sol
const EVENT_FIRST := 12.0
const EVENT_DELAY := Vector2(18.0, 28.0)
const EVENT_AREA := Rect2(170, 110, 380, 210)
const EVENT_PICK_REACH := 14.0
const CLOCK_BONUS_TIME := 10.0
# Consignes (niveau 1, puis rappel de la mise de cote au niveau 2), dans l'ordre d'affichage : geste -> cle
const TIPS := {
	"take": "DOCK_TIP_TAKE",
	"load": "DOCK_TIP_LOAD",
	"fork": "DOCK_TIP_FORK",
	"unload": "DOCK_TIP_UNLOAD",
	"aside": "DOCK_TIP_ASIDE",
}
# entre la mini-carte (x < 72) et la file des vehicules (x > 374)
const TIP_RECT := Rect2(106, 44, 268, 12)
# Tactile : action, dash (descendre du chariot), lancer (ici le klaxon) et
# pause. A gauche de la colonne des vehicules (x < 376) pour laisser leurs
# zones de chargement visibles, a droite de la zone de tri
const DOCK_BUTTONS := {
	"action": ["Action", Vector2(354, 222), 2.5],
	"dash": ["Jump", Vector2(352, 176), 2.0],
	"throw": ["Arrow", Vector2(314, 236), 2.0],
	"pause": ["Pause", Vector2(464, 42), 1.5],
}

# Noeuds de LoadingDock.tscn
@onready var _gordon: Gordon = %Gordon
@onready var _marker: Sprite2D = %Marker
# Textes du monde, affiches en coordonnees d'ecran pour rester lisibles
@onready var _texts: CanvasLayer = %Texts
@onready var _world: Node2D = %World
@onready var _load_marks: Node2D = %LoadZones
@onready var _hud_root: Control = %HudRoot
@onready var _score_label: Label = %ScoreLabel
@onready var _level_label: Label = %LevelLabel
@onready var _timer_label: Label = %TimerLabel
@onready var _hint: Label = %Hint
@onready var _pause_panel: VBoxContainer = %Column
@onready var _resume_button: Button = %ResumeButton

# File FIFO des colis du quai (index 0 = tete de file, en bas)
var _dock: Array[Box] = []
# Vehicules gares et types de la flotte pas encore entres
var _parked: Array[Vehicle] = []
var _queue: Array[String] = []
# Ordonnee des pieds (ground) de chaque vehicule gare : les tweens d'entree
# et de sortie animent position.y, le calcul de la colonne reste exact
var _grounds := {}
var _fork: Forklift = null
var _minimap: MiniMap = null
var _carried_box: Box = null
var _carry_tween: Tween = null
# Colis poses dans la zone de tri (index de place -> Box)
var _sorted := {}
# Colis lances : en vol (colis -> arrivee, distance, express, tween), tombes
# au sol, et nombre de fragiles brises
var _flying := {}
var _floor_boxes: Array[Box] = []
var _broken := 0
# Bonus gagnes au quai, verses au score a la fin du stage
var _bonus := 0
# Bande des vehicules qui attendent dehors
var _fleet_queue: FleetQueue = null
# Temps restant pour charger le colis express porte, et sa jauge
var _express_left := 0.0
var _express_bar: PixelBar = null
var _fork_velocity := Vector2.ZERO
# Gordon est au volant du chariot
var _driving := false
# Evenements : minuteur, bonus et flaques presents au sol
var _event_timer := EVENT_FIRST
var _powerups: Array[PowerUp] = []
var _puddles: Array[Puddle] = []
# Derniere seconde du chrono annoncee par un tick
var _last_tick := -1
var _playing := false
var _stage_time := 0.0
var _timer_danger := false
# Marquage de la place reservee quand le vehicule suivant ne peut pas entrer
var _wait_mark: Control = null
# Label "+N" au-dessus du rack (colis caches)
var _rack_label: Label = null
# Consigne affichee (niveau 1 seulement) et gestes deja faits
var _tip: TipLine = null
# Bannieres en file : une a la fois
var _banner_queue: Array = []
var _banner_showing := false


func _ready() -> void:
	# Niveaux pairs : de nuit (le HUD, sur ses CanvasLayer, n'est pas teinte)
	%NightTint.color = GlobalGame.canvas_tint(GlobalGame.level)
	# Les colis complets transferes par Warehouse (noeuds deja detaches de
	# leur ancien parent) rejoignent la file du rack
	for transferred in GlobalGame.dock_boxes:
		# tri en Y : Gordon passe devant / derriere la file selon son ordonnee
		_world.add_child(transferred)
		_dock.append(transferred)
	GlobalGame.dock_boxes = []
	# Le nombre de colis est connu : les adresses du cycle sont regroupees
	var addresses := CityLayout.draw_addresses(_dock.size())
	for i in _dock.size():
		var box := _dock[i]
		box.address = addresses[i]
		box.position = _rack_slot(i)
		box.scale = Vector2.ONE * SMALL_SCALE
		box.set_number_visible(false)
	_refresh_rack()
	_refresh_hint()
	# Fleche de cible (comme au step 1) : colis de tete, chariot ou vehicule
	var bob := _marker.create_tween().set_loops()
	bob.tween_property(_marker, "offset:y", -2.0, 0.25).set_trans(Tween.TRANS_SINE)
	bob.tween_property(_marker, "offset:y", 1.0, 0.25).set_trans(Tween.TRANS_SINE)
	_gordon.frozen = true
	# la racine, jamais le sprite (Ui.pop le remettrait a 1)
	_gordon.scale = Vector2.ONE * SMALL_SCALE
	# pas de dash au quai : l'aide des touches ne le mentionne pas
	_gordon.dash_enabled = false
	_gordon.throw_released.connect(_throw_box)
	add_child(TouchControls.new(Rect2(), Vector2.ZERO, DOCK_BUTTONS))
	# L'aide des touches suit le peripherique utilise (BUG-08)
	GlobalInput.device_changed.connect(_refresh_hint)
	Ui.keep_between(_hud_root.get_node("ScorePanel"), null, _hud_root.get_node("InfoPanel"))
	_refresh_hud()
	_setup_pause()
	GlobalAudio.play_music("dock")
	# Garde-fou : la flotte est normalement choisie avant le changement de
	# scene ; sinon on ouvre le selecteur ici
	if GlobalGame.fleet.is_empty():
		var picker := FleetPicker.new()
		picker.box_count = _dock.size()
		picker.confirmed.connect(_on_fleet_chosen)
		add_child(picker)
		picker.open()
	else:
		_begin()


func _on_fleet_chosen(fleet: Array[String]) -> void:
	GlobalGame.fleet = fleet
	_begin()


## Demarrage du stage : banniere, minuteur, chariot, mini-carte et
## premiers vehicules de la flotte
func _begin() -> void:
	_gordon.frozen = true
	_banner("STAGE_LOAD", "STAGE_LOAD_SUB", Ui.COLOR_GOLD)
	await _wait(0.6)
	_playing = true
	_gordon.frozen = false
	_stage_time = stage_duration(_dock.size(), GlobalGame.level, float(GlobalGame.DIFFICULTY_TUNING[GlobalGame.difficulty].time))
	_update_stage_timer()
	_fork = Forklift.create()
	_fork.position = FORK_START
	_world.add_child(_fork)
	_fork.set_driver(false)
	# egalite de tri en Y : Gordon reste devant le chariot
	_world.move_child(_fork, _gordon.get_index())
	_minimap = MiniMap.new()
	_minimap.position = Vector2(6, 52)
	_hud_root.add_child(_minimap)
	_minimap.show_quarters = true
	_fleet_queue = FleetQueue.new()
	# sous le panneau NIVEAU (y 4..42)
	_fleet_queue.position = Vector2(384, 44)
	_fleet_queue.size = Vector2(100, 8)
	_hud_root.add_child(_fleet_queue)
	var sort_zone := SortZone.new()
	sort_zone.slots = SORT_SLOTS
	sort_zone.text_scale = 1.0 / ZOOM
	_load_marks.add_child(sort_zone)
	# Mini-carte « memoire » : la file n'est pas montree (on joue sur la memoire), mais l'adresse du colis porte clignote en or tant qu'on le porte
	_queue = GlobalGame.fleet.duplicate()
	_enter_next()
	if GlobalGame.level <= ASIDE_TIP_LEVEL:
		_make_tip()


## Ligne de consigne sous le bandeau HUD : tous les gestes au niveau 1 (la mise
## de cote en dernier), puis elle seule au niveau 2
func _make_tip() -> void:
	var tips := TIPS.duplicate()
	if GlobalGame.level >= ASIDE_TIP_LEVEL:
		tips = {"aside": TIPS.aside}
	_tip = TipLine.new(tips, TIP_RECT)
	_hud_root.add_child(_tip)


func _tip_done(gesture: String) -> void:
	if _tip:
		_tip.complete(gesture)


# Quitter en cours de partie : la musique reprend son volume et le score est garde
func _exit_tree() -> void:
	GlobalAudio.engine_stop()


func _quit_to_menu() -> void:
	GlobalAudio.duck_music(false)
	GlobalGame.rescue_sale()
	GlobalGame.save_score()
	if GlobalGame.test_mode:
		return
	GlobalTransition.change_scene("res://src/UI/Screens/Menu.tscn")


func _setup_pause() -> void:
	Ui.register_overlay(_pause_panel)
	%PauseListener.toggled.connect(_on_pause_toggled)
	for b: Button in [_resume_button, %MenuButton]:
		Ui.smooth_button(b)
	_resume_button.pressed.connect(_set_paused.bind(false))
	%MenuButton.pressed.connect(_quit_to_menu)
	%Version.text = Ui.version_text()
	Ui.add_setting_toggles(_pause_panel, %MenuButton)
	Contracts.add_to_pause(_pause_panel)
	UpgradePicker.add_to_pause(_pause_panel, _resume_button)


func _on_pause_toggled() -> void:
	if _playing or get_tree().paused:
		_set_paused(!get_tree().paused)


func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	if paused:
		GlobalAudio.engine_stop()
	Ui.show_overlay(_pause_panel, paused)
	GlobalAudio.duck_music(paused)
	GlobalAudio.play_sfx("pause")


# Attente liee a la scene : si on la quitte, elle s'arrete avec elle
func _wait(seconds: float) -> void:
	var tween := create_tween()
	tween.tween_interval(seconds)
	await tween.finished


func _process(delta: float) -> void:
	_refresh_load_zones()
	if !_playing:
		return
	_update_load(delta)


func _unhandled_input(event: InputEvent) -> void:
	if !_playing or get_tree().paused:
		return
	if event.is_action_pressed("action"):
		get_viewport().set_input_as_handled()
		_interact()
	elif event.is_action_pressed("dash") and _driving:
		get_viewport().set_input_as_handled()
		GlobalAudio.play_sfx("ui_move")
		_exit_fork()
	elif event.is_action_pressed("throw"):
		get_viewport().set_input_as_handled()
		_on_throw_key()


## Touche de lancer : un colis en main se lance (Gordon charge lui-meme la
## jauge), mains vides ou au volant c'est le klaxon
func _on_throw_key() -> void:
	if _driving or _carried_box == null:
		_honk()
	elif _carried_box.kind == GlobalGame.OrderKind.GIANT:
		_refuse("DOCK_TOO_HEAVY", _gordon.position + Vector2(0, -36))


# --- boucle du stage ------------------------------------------------------------------

func _update_load(delta: float) -> void:
	_stage_time -= delta
	_update_stage_timer()
	_update_fork_drive(delta)
	_update_carried_box()
	_update_express(delta)
	_update_events(delta)
	for vehicle in _parked:
		vehicle.tick_hurry(delta)
	# Un vehicule sorti peut laisser la place au suivant de la flotte
	_enter_next()
	_update_marker()
	# l'aide propose le klaxon quand un vehicule charge est a portee
	_refresh_hint()
	# Minuteur a zero, plus rien a charger ou flotte epuisee : le stage se termine
	# (_queue est remplie par _begin des le premier tour : pas de fin avant l'entree)
	var fleet_exhausted := _parked.is_empty() and _queue.is_empty()
	if _stage_time <= 0.0 or fleet_exhausted or (_dock.is_empty() and _carried_box == null and _sorted.is_empty() and _floor_boxes.is_empty() and _flying.is_empty() and (_fork == null or _fork.is_empty())):
		_end_load_stage()


## Secondes accordees par colis a ce niveau (avant la difficulte)
static func time_per_box(level: int) -> float:
	return maxf(TIME_PER_BOX_MIN, TIME_PER_BOX - TIME_PER_LEVEL * (level - 1))


# Chrono du quai : une base fixe plus un temps par colis, rien sans colis
static func stage_duration(boxes: int, level: int, time_factor: float) -> float:
	if boxes <= 0:
		return 0.0
	return (TIME_BASE + boxes * time_per_box(level)) * time_factor


func _update_stage_timer() -> void:
	var total := maxi(0, int(ceil(_stage_time)))
	_timer_label.text = "%d:%02d" % [total / 60, total % 60]
	# Dernieres secondes : le minuteur vire au rouge
	var danger := total <= 10
	if _playing and danger and total > 0 and total != _last_tick:
		_last_tick = total
		GlobalAudio.play_sfx("tick")
	if danger != _timer_danger:
		_timer_danger = danger
		_timer_label.add_theme_color_override("font_color", Ui.COLOR_RED if danger else Ui.COLOR_TEXT)
		if danger:
			Ui.pop(_timer_label, 1.4, 0.3)


## Monte au volant : Gordon disparait dans la cabine
func _enter_fork() -> void:
	_driving = true
	_fork.set_solid(false)
	_fork_velocity = Vector2.ZERO
	_gordon.frozen = true
	_gordon.visible = false
	_gordon.velocity = Vector2.ZERO
	_gordon.slippery = false
	_gordon.position = _fork.position
	_fork.set_driver(true)
	_fork.burst(5)
	_show_fork_address()
	_refresh_hint()
	_tip_done("fork")
	GlobalAudio.play_sfx("action")


## Descend a la place libre la plus proche, derriere le chariot
func _exit_fork() -> void:
	_driving = false
	GlobalAudio.engine_stop()
	_fork_velocity = Vector2.ZERO
	_fork.set_driver(false)
	# a l'oppose des fourches, juste hors de l'emprise
	var offset := Vector2(-26.0 * _fork.heading.x, 0)
	if _fork.heading == Vector2.UP:
		offset = Vector2(0, 6)
	elif _fork.heading == Vector2.DOWN:
		offset = Vector2(0, -31)
	var behind := _clamp_gordon(_fork.position + offset)
	_gordon.position = _nearest_free(behind, GORDON_RECT, BODY_H, _clamp_gordon, [_fork.solid_rect()])
	_gordon.velocity = Vector2.ZERO
	# solide seulement une fois Gordon sorti de l'emprise
	_fork.set_solid(true)
	_gordon.visible = true
	_gordon.frozen = false
	if _minimap:
		_minimap.carried = null
	_refresh_hint()


## Au volant, la mini-carte montre l'adresse du colis du sommet des fourches
func _show_fork_address() -> void:
	if _minimap:
		_minimap.carried = null if _fork.is_empty() else _fork.boxes[-1]


## Conduite : deplacement axe par axe, pour glisser le long des obstacles.
## Gordon (cache) suit le chariot : il ramasse les bonus au passage
func _update_fork_drive(delta: float) -> void:
	if !_driving:
		return
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var boost := Gordon.BOOST_FACTOR if _gordon.boost_time > 0.0 else 1.0
	var wet := _puddles.any(func(p): return p.contains(_fork.position))
	var accel := FORK_BRAKE if input == Vector2.ZERO else FORK_ACCEL
	if wet:
		accel = FORK_SLIP_ACCEL
	_fork_velocity = _fork_velocity.move_toward(input * FORK_SPEED * boost, accel * delta)
	# l'entree du joueur, pas la vitesse : le chariot tourne tout de suite
	_fork.set_heading(input)
	var speed := _fork_velocity.length()
	_fork.puff(delta, clampf(speed / FORK_SPEED, 0.0, 1.0))
	var crashed := false
	for axis in 2:
		var next := _fork.position
		next[axis] += _fork_velocity[axis] * delta
		var clamped := _clamp_fork(next)
		if _fork_blocked(clamped):
			# choc seulement de face : frotter le long d'un obstacle n'abime rien
			if speed > CRASH_SPEED and absf(_fork_velocity[axis]) > CRASH_SPEED / 2.0:
				crashed = true
			_fork_velocity[axis] = 0.0
		else:
			_fork.position = clamped
			# les murs arretent sans choc
			if clamped != next:
				_fork_velocity[axis] = 0.0
	if crashed:
		_crash_fork()
	_gordon.position = _fork.position
	_gordon.velocity = Vector2.ZERO
	# chariot elevateur electrique
	GlobalAudio.engine(_fork_velocity.length() / FORK_SPEED, true)


## Choc violent : chaque colis fragile a bord perd la moitie de son CA, une fois
func _crash_fork() -> void:
	GlobalAudio.play_sfx("player_hurt", 0.0, -10.0)
	_fork.bump()
	GlobalFeel.rumble(0.4, 0.4, 0.15)
	for box in _fork.boxes:
		if box.kind != GlobalGame.OrderKind.FRAGILE or box.has_meta("cracked"):
			continue
		box.set_meta("cracked", true)
		box.crack()
		box.ca /= 2
		Ui.rising_text(_texts, tr("DOCK_BROKEN"), _to_screen(_fork.position + Vector2(0, -40)), Ui.COLOR_RED, 8)


func _clamp_fork(pos: Vector2) -> Vector2:
	return Vector2(clampf(pos.x, 16.0, WORLD.x - 16.0), clampf(pos.y, WALL_H + 16.0, 369.0))


## Le chariot ne traverse pas le chassis des vehicules gares (ni la file)
func _fork_blocked(pos: Vector2) -> bool:
	var fork_rect := Rect2(pos + Vector2(-12, -20), Vector2(24, 20))
	for vehicle in _parked:
		if fork_rect.intersects(_body_rect(vehicle.kind, vehicle.position, FORK_BODY_H).grow(-2.0)):
			return true
	return fork_rect.intersects(RACK_RECT)


## Bas d'un vehicule de ce type aux pieds `ground`, sur `height` px
func _body_rect(kind: String, ground: Vector2, height: float) -> Rect2:
	var w := _vehicle_size(kind).x
	return Rect2(ground + Vector2(-w / 2.0, -height), Vector2(w, height))


## Le colis porte suit Gordon, dans ses pattes (memes poses qu'a l'entrepot)
func _update_carried_box() -> void:
	if _carried_box == null:
		return
	var center := _gordon.get_hold_point() * SMALL_SCALE
	# Tri en Y : un demi-pixel derriere Gordon de dos, devant sinon
	var depth := -0.5 if _gordon.is_seen_from_behind() else 0.5
	_carried_box.position = _gordon.position + Vector2(center.x, depth)
	_carried_box.hold(center.y - depth, _gordon.get_hold_paws(), SMALL_SCALE)


# --- rack de colis (gauche) ------------------------------------------------------------------

## Emplacement du colis i de la file : la tete (i = 0) est en bas
func _rack_slot(i: int) -> Vector2:
	return Vector2(RACK_X, HEAD_Y - i * RACK_STEP)


## Visibilite des colis de la file et label "+N" pour les colis caches
func _refresh_rack() -> void:
	for i in _dock.size():
		var box := _dock[i]
		box.visible = i < RACK_VISIBLE_MAX
		# le tri en Y du monde place deja la tete de file (la plus basse) devant
	var extra := _dock.size() - RACK_VISIBLE_MAX
	if extra > 0:
		if _rack_label == null:
			_rack_label = Ui.label("", 8, Ui.COLOR_DIM)
			_texts.add_child(_rack_label)
		_rack_label.text = "+%d" % extra
		_rack_label.reset_size()
		var pos := _to_screen(Vector2(RACK_X, HEAD_Y - RACK_VISIBLE_MAX * RACK_STEP - 16.0))
		_rack_label.position = Vector2(
			clampf(pos.x - _rack_label.size.x / 2.0, 2.0, SCREEN.x - _rack_label.size.x - 2.0),
			pos.y).round()
		_rack_label.visible = true
	elif _rack_label != null:
		_rack_label.visible = false


## Prend le colis de tete : son adresse s'allume sur la mini-carte et les
## colis suivants descendent d'un cran
func _take_head_box() -> void:
	if _dock.is_empty():
		return
	var box := _pop_head_box()
	_set_carried(box)
	if box.kind == GlobalGame.OrderKind.GOLD:
		_express_left = EXPRESS_TIME
	_tip_done("take")
	_pop_box(box)


## Rebond du colis pris : Ui.pop reviendrait a l'echelle 1
func _pop_box(box: Box) -> void:
	box.scale = Vector2.ONE * CARRY_SCALE * 1.3
	_carry_tween = box.create_tween()
	_carry_tween.tween_property(box, "scale", Vector2.ONE * CARRY_SCALE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Au volant : la tete de file passe sur les fourches (pas d'express)
func _fork_take() -> void:
	if _fork_refuses():
		return
	_fork.add_box(_pop_head_box())
	_show_fork_address()


## Pose sur les fourches le colis porte (l'express est perdu)
func _do_fork_put() -> void:
	if _fork_refuses():
		return
	var box := _carried_box
	_release_carried()
	_fork.add_box(box)
	GlobalAudio.play_sfx("pickup_key", 0.05)


## Au volant : le colis du sommet passe sur une place de tri
func _do_fork_drop(slot: int) -> void:
	var box := _fork.take_top()
	_world.add_child(box)
	box.position = SORT_SLOTS[slot]
	_sorted[slot] = box
	_show_fork_address()
	_tip_done("aside")
	GlobalAudio.play_sfx("action")


## Au volant : un colis de la zone de tri revient sur les fourches
func _do_fork_pick(slot: int) -> void:
	if _fork_refuses():
		return
	var box: Box = _sorted[slot]
	_sorted.erase(slot)
	_fork.add_box(box)
	_show_fork_address()
	GlobalAudio.play_sfx("pickup_key", 0.05)


## Fourches pleines ou fragile au sommet : le signale et renvoie vrai
func _fork_refuses() -> bool:
	if !_fork.is_full() and !_fork.blocks_stack():
		return false
	var cause := "GAME_PALLET_FULL" if _fork.is_full() else "DOCK_FRAGILE_TOP"
	_refuse(cause, _fork.position + Vector2(0, -40))
	return true


## A portee du chariot, mesuree au bord de son emprise
func _near_fork(feet: Vector2) -> bool:
	return _fork != null and _fork.solid_rect().grow(FORK_REACH).has_point(feet)


## Retire la tete de file (non vide) et fait descendre les suivants
func _pop_head_box() -> Box:
	var box: Box = _dock.pop_front()
	_stop_slide(box)
	box.visible = true
	GlobalAudio.play_sfx("pickup_key", 0.05)
	for i in _dock.size():
		var following := _dock[i]
		_stop_slide(following)
		var tween := following.create_tween()
		tween.tween_property(following, "position", _rack_slot(i), 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		following.set_meta("slide", tween)
	_refresh_rack()
	return box


## Arrete la descente en cours : elle deplacerait le colis une fois pris
func _stop_slide(box: Box) -> void:
	if box.has_meta("slide"):
		(box.get_meta("slide") as Tween).kill()
		box.remove_meta("slide")


# --- colonne de vehicules (droite) ------------------------------------------------------------------

## Emprise (largeur, hauteur) d un type de vehicule gare au quai
func _vehicle_size(kind: String) -> Vector2:
	return Vehicle.size_of(kind)


## Hauteur du sprite d'un type de vehicule
func _vehicle_height(kind: String) -> float:
	return _vehicle_size(kind).y


## Ordonnee du prochain vehicule a garer (pieds de la colonne)
func _column_cursor() -> float:
	if _parked.is_empty():
		return COL_TOP
	var last: Vehicle = _parked[-1]
	return float(_grounds[last]) + COL_GAP


## Fait entrer depuis la droite autant de vehicules de la flotte que la
## colonne peut en garer (sans depasser COL_BOTTOM) ; place occupee par le
## chariot ou Gordon : le suivant attend et la place est signalee
func _enter_next() -> void:
	var blocked := Rect2()
	while !_queue.is_empty():
		var kind: String = _queue[0]
		var ground := _column_cursor() + _vehicle_height(kind)
		if ground > COL_BOTTOM:
			break
		# Chariot ou Gordon sur la place : le vehicule attend
		if _spot_blocked(COLUMN_X, ground, kind):
			blocked = _body_rect(kind, Vector2(COLUMN_X, ground), FORK_BODY_H)
			break
		_queue.pop_front()
		var vehicle := Vehicle.create(kind)
		vehicle.setup(kind)
		_world.add_child(vehicle)
		vehicle.set_text_scale(1.0 / ZOOM)
		_parked.append(vehicle)
		_grounds[vehicle] = ground
		# Entree en marche arriere : le vehicule recule depuis hors ecran
		# jusqu'a sa place, cul vers l'allee de chargement ; collision coupee
		# pendant le trajet pour ne pas bloquer Gordon
		vehicle.position = Vector2(WORLD.x + _vehicle_size(kind).x / 2.0 + 4.0, ground)
		vehicle.set_solid(false)
		var tween := vehicle.create_tween()
		tween.tween_property(vehicle, "position:x", COLUMN_X, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_callback(_park.bind(vehicle))
		_roll_hurry(vehicle)
	_show_wait_mark(blocked)
	if _fleet_queue != null:
		_fleet_queue.set_kinds(_queue)


## Fin de manoeuvre : le vehicule devient solide, Gordon et le chariot
## qui se seraient glisses dessous entre-temps sont ecartes
func _park(vehicle: Vehicle) -> void:
	vehicle.set_solid(true)
	_free_fork()
	_free_gordon()
	# Le compte a rebours demarre une fois gare ; la meta retiree evite de le
	# relancer quand la colonne se recale
	if vehicle.has_meta("hurry") and _playing:
		vehicle.remove_meta("hurry")
		vehicle.start_hurry(HURRY_TIME * vehicle.capacity)
		GlobalAudio.play_sfx("tick", 0.0, 0.0, 1.4)
		_float_text("DOCK_HURRY", vehicle.position + Vector2(-70.0 / ZOOM, -16), Ui.COLOR_RED)


## Tire si le vehicule qui arrive est presse (un seul a la fois)
func _roll_hurry(vehicle: Vehicle) -> void:
	if GlobalGame.level < HURRY_LEVEL or vehicle.capacity < 2:
		return
	if _parked.any(func(v): return v.is_hurried() or v.has_meta("hurry")):
		return
	if randf() < HURRY_CHANCE:
		vehicle.set_meta("hurry", true)


## Le chariot ou Gordon occupe-t-il la place du futur vehicule ?
func _spot_blocked(x: float, ground: float, kind: String) -> bool:
	var feet := Rect2(_gordon.position + GORDON_RECT.position, GORDON_RECT.size)
	if feet.intersects(_body_rect(kind, Vector2(x, ground), BODY_H)):
		return true
	if _fork == null:
		return false
	var fork_rect := Rect2(_fork.position + Vector2(-12, -20), Vector2(24, 20))
	return fork_rect.intersects(_body_rect(kind, Vector2(x, ground), FORK_BODY_H))


## Cadre clignotant sur la place reservee (rect vide : masque)
func _show_wait_mark(spot: Rect2) -> void:
	if !spot.has_area():
		if _wait_mark != null:
			_wait_mark.visible = false
		return
	if _wait_mark == null:
		_wait_mark = _make_wait_mark()
		_texts.add_child(_wait_mark)
	spot = spot.intersection(Rect2(Vector2.ZERO, WORLD - Vector2(3, 0)))
	_wait_mark.position = _to_screen(spot.position).round()
	_wait_mark.size = _to_screen(spot.size).round()
	_wait_mark.visible = true


# Quatre bords d'un pixel et un message au-dessus
func _make_wait_mark() -> Control:
	var mark := Control.new()
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for preset in [Control.PRESET_TOP_WIDE, Control.PRESET_BOTTOM_WIDE, Control.PRESET_LEFT_WIDE, Control.PRESET_RIGHT_WIDE]:
		var edge := ColorRect.new()
		edge.color = Ui.COLOR_GOLD
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.add_child(edge)
		edge.set_anchors_and_offsets_preset(preset)
		edge.custom_minimum_size = Vector2(1, 1)
		edge.grow_horizontal = Control.GROW_DIRECTION_BEGIN if preset == Control.PRESET_RIGHT_WIDE else Control.GROW_DIRECTION_END
		edge.grow_vertical = Control.GROW_DIRECTION_BEGIN if preset == Control.PRESET_BOTTOM_WIDE else Control.GROW_DIRECTION_END
	var label := Ui.label("DOCK_CLEAR_SPOT", 8, Ui.COLOR_GOLD)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.position.y = -12.0
	var blink := mark.create_tween().set_loops()
	blink.tween_property(mark, "modulate:a", 0.4, 0.4)
	blink.tween_property(mark, "modulate:a", 1.0, 0.4)
	return mark


## Recale la colonne apres un depart : chaque vehicule gare reprend sa
## place du haut vers le bas
func _relayout_column() -> void:
	var cursor := COL_TOP
	for vehicle in _parked:
		var ground := cursor + _vehicle_height(vehicle.kind)
		cursor = ground + COL_GAP
		_grounds[vehicle] = ground
		if absf(vehicle.position.y - ground) > 0.5:
			vehicle.set_solid(false)
			var tween := vehicle.create_tween()
			tween.tween_property(vehicle, "position:y", ground, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tween.tween_callback(_park.bind(vehicle))
	_free_fork()
	_free_gordon()


## Un vehicule qui remonte peut recouvrir le chariot, alors bloque dans
## toutes les directions : on le pousse a la place libre la plus proche (bornes
## et file de colis comprises), d apres les places d arrivee des vehicules
func _free_fork() -> void:
	if _fork == null:
		return
	var shape := Rect2(-12, -20, 24, 20)
	var pos := _nearest_free(_fork.position, shape, FORK_BODY_H, _clamp_fork)
	# s'il faut le deplacer, ne pas le poser sur Gordon a pied
	if pos != _fork.position and !_driving:
		var feet := Rect2(_gordon.position + GORDON_RECT.position, GORDON_RECT.size)
		# agrandi de ce dont l'emprise solide deborde de `shape`
		var solid := _fork.solid_rect()
		solid.position -= _fork.position
		var blocked := feet.grow_individual(solid.end.x - shape.end.x, solid.end.y - shape.end.y,
				shape.position.x - solid.position.x, shape.position.y - solid.position.y)
		pos = _nearest_free(_fork.position, shape, FORK_BODY_H, _clamp_fork, [blocked])
	if pos != _fork.position:
		_fork.position = pos
		_fork_velocity = Vector2.ZERO
		_fork._refresh_stack()


## Meme chose pour Gordon, jamais laisse dans la collision d'un vehicule ni du
## chariot a l'arret (appeler apres _free_fork)
func _free_gordon() -> void:
	var extra: Array[Rect2] = []
	if _fork != null and !_driving:
		extra.append(_fork.solid_rect())
	_gordon.position = _nearest_free(_gordon.position, GORDON_RECT, BODY_H, _clamp_gordon, extra)


func _clamp_gordon(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, 8.0, WORLD.x - 8.0), clampf(p.y, WALL_H + 8.0, 375.0))


## Position libre la plus proche de `from` pour l'emprise `shape` (relative a
## la position), face au bas des vehicules gares sur `height` px, a la file et
## aux obstacles `extra`
func _nearest_free(from: Vector2, shape: Rect2, height: float, clamp_pos: Callable, extra: Array[Rect2] = []) -> Vector2:
	var rects: Array[Rect2] = [RACK_RECT]
	rects.append_array(extra)
	for vehicle in _parked:
		rects.append(_body_rect(vehicle.kind, Vector2(COLUMN_X, float(_grounds[vehicle])), height))
	var free := func(pos: Vector2) -> bool:
		var own := Rect2(pos + shape.position, shape.size)
		return rects.all(func(r: Rect2) -> bool: return !own.intersects(r))
	if free.call(from):
		return from
	# Places candidates : au ras de chaque cote des obstacles
	var xs: Array[float] = [from.x]
	var ys: Array[float] = [from.y]
	for r in rects:
		xs.append_array([r.position.x - shape.end.x, r.end.x - shape.position.x])
		ys.append_array([r.position.y - shape.end.y, r.end.y - shape.position.y])
	var best := Vector2.INF
	for x in xs:
		for y in ys:
			var pos: Vector2 = clamp_pos.call(Vector2(x, y))
			if free.call(pos) and from.distance_squared_to(pos) < from.distance_squared_to(best):
				best = pos
	return from if best == Vector2.INF else best


## Vehicule gare dont les pieds de Gordon sont assez proches pour charger ;
## chargement par le cote sud (allee), jamais en chevauchant le sprite (les
## vehicules encore en train d'entrer sont ignores)
func _vehicle_near(feet: Vector2) -> Vehicle:
	for vehicle in _parked:
		if absf(vehicle.position.x - COLUMN_X) > 2.0:
			continue
		var zone := _load_zone(vehicle)
		if feet.x > zone.position.x and feet.x < zone.end.x and feet.y > zone.position.y and feet.y < zone.end.y:
			return vehicle
	return null


## Bande au sud d'un vehicule ou les pieds de Gordon permettent de charger
func _load_zone(vehicle: Vehicle) -> Rect2:
	var half := vehicle.get_width() / 2.0 + 8.0
	return Rect2(vehicle.position.x - half, vehicle.position.y + 2.0, half * 2.0, VEHICLE_REACH - 2.0)


## Marquage au sol des zones de chargement : vehicules arrives a leur place,
## tant que le stage se joue
func _refresh_load_zones() -> void:
	var zones: Array[Rect2] = []
	if _playing:
		for vehicle in _parked:
			if absf(vehicle.position.x - COLUMN_X) <= 2.0:
				# coupee au bord de l'ecran, pour garder son bord droit visible
				zones.append(_load_zone(vehicle).intersection(Rect2(Vector2.ZERO, WORLD)))
	_load_marks.set_zones(zones)


## Vehicule dans lequel le chariot peut se vider : son emprise touche le
## rectangle du sprite (tous cotes, cul du camion compris) ; le plus proche
## si deux se touchent
func _fork_unload_target() -> Vehicle:
	if _fork == null or _fork.is_empty():
		return null
	return _fork_touching()


## Vehicule gare que le chariot touche, fourches vides ou non
func _fork_touching() -> Vehicle:
	var fork_rect := Rect2(_fork.position + Vector2(-12, -20), Vector2(24, 20))
	var target: Vehicle = null
	var best := INF
	for vehicle in _parked:
		if absf(vehicle.position.x - COLUMN_X) > 2.0:
			continue
		var w := vehicle.get_width()
		var h := _vehicle_height(vehicle.kind)
		var rect := Rect2(vehicle.position + Vector2(-w / 2.0, -h), Vector2(w, h)).grow(FORK_TO_VEHICLE)
		if !fork_rect.intersects(rect):
			continue
		var gap := absf(_fork.position.y - 10.0 - (vehicle.position.y - BODY_H / 2.0))
		if gap < best:
			target = vehicle
			best = gap
	return target


## Vehicule que le klaxon ferait partir (null : aucun) : au volant celui que
## le chariot touche, a pied celui de la zone de charge
func _honk_target() -> Vehicle:
	return _fork_touching() if _driving else _vehicle_near(_gordon.position)


## Klaxon : le vehicule part sans attendre d'etre plein (un vide reste)
func _honk() -> void:
	var vehicle := _honk_target()
	if vehicle == null:
		return
	if vehicle.loaded.is_empty():
		_refuse("DOCK_HONK_EMPTY", vehicle.position + Vector2(0, -50))
		return
	GlobalAudio.play_sfx(GlobalProgress.equipped.get("horn", "horn"))
	_depart(vehicle)


## Le vehicule est plein ou klaxonne : son CA et ses colis partent en ville
## (step 3), il roule vers l'avant et sort par la droite, liberant la place pour la
## suite de la flotte
func _depart(vehicle: Vehicle) -> void:
	_parked.erase(vehicle)
	_grounds.erase(vehicle)
	_record_delivery(vehicle)
	_celebrate_departure(vehicle)
	for box in vehicle.loaded:
		box.queue_free()
	vehicle.loaded.clear()
	vehicle.depart_right(WORLD.x + 20.0)
	_relayout_column()
	_enter_next()


## Fete le depart d'un vehicule ; plein, il paie la tournee groupee et le
## « presse » (a appeler tant que ses colis sont a bord)
func _celebrate_departure(vehicle: Vehicle) -> void:
	var height := _vehicle_height(vehicle.kind)
	Ui.confetti(self, vehicle.position + Vector2(0, -30), 16)
	GlobalAudio.play_sfx("level_complete", 0.0, -8.0, 1.3)
	var addresses: Array[Vector2] = []
	for box in vehicle.loaded:
		addresses.append(box.address)
	var bonus := route_bonus(addresses) if vehicle.is_full() else 0
	Ui.rising_text(_texts, tr("DOCK_DEPART"), _to_screen(_depart_text_pos(vehicle, bonus > 0)), Ui.COLOR_TEXT, 8)
	# aucun bonus pour un depart au klaxon, sinon deux colis suffiraient
	if !vehicle.is_full():
		return
	if bonus > 0:
		var perfect := bonus == ROUTE_BONUS * addresses.size() * 2
		# 14 px d'ecran au-dessus du « +CA » : les deux textes ne se recouvrent pas
		if perfect:
			Contracts.notify("one_quarter")
		_add_bonus(bonus, "DOCK_ROUTE_PERFECT" if perfect else "DOCK_ROUTE_GOOD", vehicle.position + Vector2(0, -height - 10.0 - 14.0 / ZOOM))
	# A gauche du vehicule : les autres textes sont au-dessus
	if vehicle.is_hurried():
		_add_bonus(HURRY_BONUS * vehicle.capacity, "DOCK_ON_TIME", vehicle.position + Vector2(-70.0 / ZOOM, -height - 6.0))


## « En route » : au-dessus du compteur et du « +CA », et encore un cran plus
## haut quand le bonus de tournee prend cette place (14 px d'ecran par texte)
func _depart_text_pos(vehicle: Vehicle, with_bonus: bool) -> Vector2:
	var lines := 2 if with_bonus else 1
	return vehicle.position + Vector2(0, -_vehicle_height(vehicle.kind) - 10.0 - lines * 14.0 / ZOOM)


## Bonus d'un chargement complet selon ses adresses (0 : colis trop disperses) :
## il faut au moins 2 colis et les 2/3 du chargement dans le meme quartier ;
## double si tous y sont
static func route_bonus(addresses: Array[Vector2]) -> int:
	var counts := {}
	var same := 0
	for address in addresses:
		var q := CityLayout.quarter(address)
		counts[q] = int(counts.get(q, 0)) + 1
		same = maxi(same, counts[q])
	if same < 2 or same * 3 < addresses.size() * 2:
		return 0
	return ROUTE_BONUS * same * (2 if same == addresses.size() else 1)


## Bonus gagne au quai : cumule, verse au score a la fin du stage
func _add_bonus(amount: int, text_key: String, pos: Vector2) -> void:
	amount = GlobalGame.scale_points(amount)
	_bonus += amount
	Ui.rising_text(_texts, "%s +%d" % [tr(text_key), amount], _to_screen(pos), Ui.COLOR_GREEN, 8)


## Compte le CA du vehicule et memorise ses colis (ca + adresse) pour la
## livraison en ville
func _record_delivery(vehicle: Vehicle) -> void:
	GlobalGame.ca_trucked += vehicle.ca_loaded()
	var boxes: Array = []
	for box in vehicle.loaded:
		boxes.append({"ca": box.ca, "address": box.address, "kind": box.kind})
	GlobalGame.delivery_fleet.append({"kind": vehicle.kind, "boxes": boxes})


# --- interactions ------------------------------------------------------------------

## Ce que ferait la touche action maintenant ({} : rien). Source unique de
## _interact et de la fleche de cible
func _current_action() -> Dictionary:
	if _driving:
		return _driving_action()
	var feet := _gordon.position
	if _carried_box != null:
		var vehicle := _vehicle_near(feet)
		if vehicle != null:
			return {"type": "load", "target": vehicle, "can": !vehicle.is_full(), "pos": _vehicle_marker_pos(vehicle)}
		if _near_fork(feet):
			return {"type": "fork_put", "can": !_fork.is_full() and !_fork.blocks_stack(), "pos": _fork.position + Vector2(0, -34)}
		var free_slot := _sort_slot_near(true)
		if free_slot >= 0:
			return {"type": "drop", "slot": free_slot, "can": true, "pos": SORT_SLOTS[free_slot] + Vector2(0, -22)}
		return {}
	if !_dock.is_empty() and _dock[0].position.distance_to(feet) < RACK_REACH:
		return {"type": "take", "can": true, "pos": _dock[0].position + Vector2(0, -22)}
	var used_slot := _sort_slot_near(false)
	if used_slot >= 0:
		return {"type": "pick", "slot": used_slot, "can": true, "pos": SORT_SLOTS[used_slot] + Vector2(0, -22)}
	var floor_box := _floor_box_near(feet)
	if floor_box != null:
		return {"type": "pickup", "target": floor_box, "can": true, "pos": floor_box.position + Vector2(0, -22)}
	if _near_fork(feet):
		return {"type": "enter", "can": true, "pos": _fork.position + Vector2(0, -34)}
	return {}


## Action au volant : vider dans un vehicule, sinon prendre a la file,
## sinon poser ou reprendre un colis sur la zone de tri
func _driving_action() -> Dictionary:
	var target := _fork_unload_target()
	if target != null:
		return {"type": "unload", "target": target, "can": !target.is_full(), "pos": _vehicle_marker_pos(target)}
	# place de tete, et non le colis encore en train de descendre
	if !_dock.is_empty() and _rack_slot(0).distance_to(_fork.position) < FORK_TAKE_REACH:
		return {"type": "fork_take", "can": !_fork.is_full() and !_fork.blocks_stack(), "pos": _rack_slot(0) + Vector2(0, -22)}
	# la place la plus proche decide, sans repli sur une autre
	var slot := -1
	var best := FORK_SORT_REACH
	for i in SORT_SLOTS.size():
		var dist := _fork.position.distance_to(SORT_SLOTS[i])
		if dist < best:
			slot = i
			best = dist
	if slot < 0:
		return {}
	var pos := SORT_SLOTS[slot] + Vector2(0, -22)
	if _sorted.has(slot):
		return {"type": "fork_pick", "slot": slot, "can": !_fork.is_full() and !_fork.blocks_stack(), "pos": pos}
	if !_fork.is_empty():
		return {"type": "fork_drop", "slot": slot, "can": true, "pos": pos}
	return {}


func _interact() -> void:
	var action := _current_action()
	match action.get("type", ""):
		"load":
			_do_load(action.target)
		"enter":
			_enter_fork()
		"fork_take":
			_fork_take()
		"fork_put":
			_do_fork_put()
		"fork_drop":
			_do_fork_drop(action.slot)
		"fork_pick":
			_do_fork_pick(action.slot)
		"drop":
			_do_drop(action.slot)
		"unload":
			_do_unload(action.target)
		"take":
			_take_head_box()
		"pick":
			_do_pick(action.slot)
		"pickup":
			_do_pickup(action.target)


## Charge a la main le colis porte
func _do_load(vehicle: Vehicle) -> void:
	if !vehicle.load_box(_carried_box):
		_refuse("GAME_TRUCK_FULL", vehicle.position + Vector2(0, -50))
		return
	var express := _express_left > 0.0
	_release_carried()
	_after_load(vehicle, express)


## Suite d'un colis charge, a la main ou lance : mini-carte, express, CA et
## depart d'un vehicule plein
func _after_load(vehicle: Vehicle, express: bool) -> void:
	_tip_done("load")
	_mark_loaded(vehicle, vehicle.loaded.size() - 1)
	var ca: int = vehicle.loaded[-1].ca
	if express:
		_add_bonus(EXPRESS_BONUS, "DOCK_EXPRESS", vehicle.position + Vector2(-70, -_vehicle_height(vehicle.kind) / 2.0))
		Contracts.notify("express")
	_ca_truck_feedback(vehicle, ca)
	if vehicle.is_full():
		_depart(vehicle)


# --- colis lances ------------------------------------------------------------------

## Lancer du colis porte devant Gordon, jauge relachee (throw_released)
func _throw_box(distance: float) -> void:
	if !_playing or get_tree().paused or _driving or _carried_box == null:
		return
	if _carried_box.kind == GlobalGame.OrderKind.GIANT:
		return
	var box := _carried_box
	var express := _express_left > 0.0
	var start := box.position
	var landing := _clamp_gordon(_gordon.position + _gordon.facing * distance)
	_release_carried()
	var vehicle := _vehicle_under(landing)
	var end := _floor_spot(landing) if vehicle == null else vehicle.position + Vector2(0, -_vehicle_height(vehicle.kind) / 2.0)
	var lift := 24.0 + distance * 0.15
	box.z_index = 25
	box.position = start
	var arc := func(t: float) -> void:
		box.position = start.lerp(end, t) + Vector2(0, -lift * 4.0 * t * (1.0 - t))
	var tween := box.create_tween()
	tween.tween_method(arc, 0.0, 1.0, THROW_TIME)
	tween.tween_callback(_land_box.bind(box))
	_flying[box] = {"landing": landing, "distance": distance, "express": express, "tween": tween}
	GlobalAudio.play_sfx("ui_move", 0.1, 0.0, 1.3)


## Arrivee d'un colis lance, jugee a cet instant : dans le vehicule s'il est
## toujours la et pas plein, sinon au sol (un fragile s'y brise)
func _land_box(box: Box) -> void:
	if !_flying.has(box):
		return
	var flight: Dictionary = _flying[box]
	_flying.erase(box)
	(flight.tween as Tween).kill()
	box.z_index = 0
	var landing: Vector2 = flight.landing
	var vehicle := _vehicle_under(landing)
	if vehicle != null and vehicle.load_box(box):
		if float(flight.distance) > LONG_THROW:
			GlobalAudio.play_sfx("throw_ok", 0.0, -4.0)
			_add_bonus(THROW_BONUS, "DOCK_LONG_THROW", vehicle.position + Vector2(-70.0 / ZOOM, 0))
		_after_load(vehicle, flight.express)
		return
	box.position = _floor_spot(landing)
	if box.kind == GlobalGame.OrderKind.FRAGILE:
		_broken += 1
		GlobalGame.product_broken = true
		GlobalAudio.play_sfx("break")
		GlobalFeel.rumble(0.5, 0.2, 0.12)
		_refuse("GAME_BROKEN", box.position + Vector2(0, -24))
		box.crack()
		box.leave()
		return
	_floor_boxes.append(box)
	GlobalAudio.play_sfx("action", 0.05, -3.0, 0.8)


## Vehicule gare, ouvert et non plein, sur lequel tombe ce point (null : aucun)
func _vehicle_under(point: Vector2) -> Vehicle:
	for vehicle in _parked:
		if vehicle.is_full() or absf(vehicle.position.x - COLUMN_X) > 2.0:
			continue
		var rect := _body_rect(vehicle.kind, vehicle.position, _vehicle_height(vehicle.kind))
		if rect.grow(CATCH_MARGIN).has_point(point):
			return vehicle
	return null


## Place au sol d'un colis manque : reprenable par Gordon
func _floor_spot(landing: Vector2) -> Vector2:
	var pos := Vector2(minf(landing.x, FLOOR_MAX_X), landing.y)
	var extra: Array[Rect2] = []
	if _fork != null and !_driving:
		extra.append(_fork.solid_rect())
	return _nearest_free(pos, FLOOR_BOX_RECT, BODY_H, _clamp_gordon, extra)


## Colis au sol le plus proche a portee de Gordon (null : aucun)
func _floor_box_near(feet: Vector2) -> Box:
	var found: Box = null
	var best := SORT_REACH
	for box in _floor_boxes:
		var dist := feet.distance_to(box.position)
		if dist < best:
			found = box
			best = dist
	return found


func _do_pickup(box: Box) -> void:
	_floor_boxes.erase(box)
	_set_carried(box)
	GlobalAudio.play_sfx("pickup_key", 0.05)


## Vide le chariot dans un vehicule
func _do_unload(vehicle: Vehicle) -> void:
	var before := vehicle.ca_loaded()
	var first := vehicle.loaded.size()
	if _fork.unload_into(vehicle) <= 0:
		_refuse("GAME_TRUCK_FULL", vehicle.position + Vector2(0, -50))
		return
	_tip_done("unload")
	_mark_loaded(vehicle, first)
	_show_fork_address()
	_ca_truck_feedback(vehicle, vehicle.ca_loaded() - before)
	if vehicle.is_full():
		_depart(vehicle)


## Gordon prend ce colis : adresse sur la mini-carte, pas lourd s'il est geant
func _set_carried(box: Box) -> void:
	_carried_box = box
	_gordon.holds_load = box.kind != GlobalGame.OrderKind.GIANT
	box.scale = Vector2.ONE * CARRY_SCALE
	_update_carried_box()
	_gordon.carry_factor = GIANT_CARRY_FACTOR if box.kind == GlobalGame.OrderKind.GIANT else 1.0
	if _minimap:
		_minimap.carried = box


## Les mains se vident : plus d'adresse a faire clignoter, plus d'express
func _release_carried() -> void:
	if _carry_tween != null:
		_carry_tween.kill()
		_carry_tween = null
	# Pose (au sol, sur les fourches, dans un vehicule) : taille d'origine
	if _carried_box != null:
		_carried_box.put_down()
		_carried_box.scale = Vector2.ONE * SMALL_SCALE
	_carried_box = null
	_gordon.holds_load = false
	_gordon.carry_factor = 1.0
	_express_left = 0.0
	_refresh_express_bar()
	if _minimap:
		_minimap.carried = null


## Delai du colis express ; passe, rien n'est perdu
func _update_express(delta: float) -> void:
	_express_left = maxf(0.0, _express_left - delta)
	_refresh_express_bar()


func _refresh_express_bar() -> void:
	var on := _express_left > 0.0 and _carried_box != null
	if _express_bar == null:
		if !on:
			return
		_express_bar = PixelBar.new()
		_express_bar.show_numbers = false
		_express_bar.segment_size = 0.0
		_express_bar.max_value = EXPRESS_TIME
		_express_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_express_bar.z_index = 30
		_express_bar.size = Vector2(20, 4)
		add_child(_express_bar)
	_express_bar.visible = on
	if on:
		_express_bar.value = _express_left
		# au-dessus de la tete de Gordon
		_express_bar.position = (_gordon.position + Vector2(-10, -30)).round()


# --- zone de tri ------------------------------------------------------------------

## Place de tri a portee de Gordon, libre ou occupee selon `want_empty` (-1 : aucune)
func _sort_slot_near(want_empty: bool) -> int:
	var found := -1
	var best := SORT_REACH
	for i in SORT_SLOTS.size():
		var dist := _gordon.position.distance_to(SORT_SLOTS[i])
		if dist < best and _sorted.has(i) != want_empty:
			found = i
			best = dist
	return found


## Pose le colis porte au sol, pour le reprendre plus tard
func _do_drop(slot: int) -> void:
	_carried_box.position = SORT_SLOTS[slot]
	_sorted[slot] = _carried_box
	_release_carried()
	_tip_done("aside")
	GlobalAudio.play_sfx("action")


## Reprend un colis pose au sol : son adresse clignote de nouveau
func _do_pick(slot: int) -> void:
	_set_carried(_sorted[slot])
	_sorted.erase(slot)
	GlobalAudio.play_sfx("pickup_key", 0.05)


## Les colis charges a partir de `first` restent sur la mini-carte, a la
## couleur du vehicule (a appeler avant un eventuel depart)
func _mark_loaded(vehicle: Vehicle, first: int) -> void:
	if _minimap == null:
		return
	for i in range(first, vehicle.loaded.size()):
		_minimap.add_loaded(vehicle.loaded[i].address, GlobalGame.VEHICLES[vehicle.kind].color)


func _ca_truck_feedback(vehicle: Vehicle, ca: int) -> void:
	# La note monte avec le remplissage
	var fill := float(vehicle.loaded.size()) / vehicle.capacity
	GlobalAudio.play_sfx("pickup_life", 0.0, -6.0, 1.0 + 0.4 * fill)
	Ui.rising_text(_texts, "+%d" % ca, _to_screen(vehicle.position + Vector2(0, -_vehicle_height(vehicle.kind) - 10.0)), Ui.COLOR_GOLD)


func _refuse(text: String, pos: Vector2) -> void:
	GlobalAudio.play_sfx("empty")
	_float_text(text, pos, Ui.COLOR_RED)


# --- evenements (bonus et flaques au sol) --------------------------------------------

func _update_events(delta: float) -> void:
	# Flaques : Gordon glisse tant qu'il a les pieds dedans
	# (au volant, c'est le chariot qui patine : voir _update_fork_drive)
	_gordon.slippery = !_driving and _puddles.any(func(p): return p.contains(_gordon.position))
	for powerup in _powerups.duplicate():
		if powerup.position.distance_to(_gordon.position) < EVENT_PICK_REACH:
			_collect_powerup(powerup)

	if GlobalGame.level < GlobalGame.EVENT_LEVEL:
		return
	_event_timer -= delta
	if _event_timer > 0.0:
		return
	_event_timer = randf_range(EVENT_DELAY.x, EVENT_DELAY.y)
	var spot := _random_event_spot()
	if spot == Vector2.INF:
		return
	var kind: String = ["coffee", "clock", "puddle"].pick_random()
	if kind == "puddle":
		_spawn_puddle(spot)
	else:
		_spawn_powerup(kind, spot)


## Place au milieu du quai, loin de Gordon et du chariot (INF : aucune)
func _random_event_spot() -> Vector2:
	for attempt in 8:
		var spot := Vector2(randf_range(EVENT_AREA.position.x, EVENT_AREA.end.x), randf_range(EVENT_AREA.position.y, EVENT_AREA.end.y)).round()
		if spot.distance_to(_gordon.position) > 40.0 and (_fork == null or spot.distance_to(_fork.position) > 30.0):
			return spot
	return Vector2.INF


func _spawn_puddle(pos: Vector2) -> void:
	var puddle := Puddle.create()
	puddle.position = pos
	puddle.finished.connect(func(): _puddles.erase(puddle))
	_load_marks.add_child(puddle)
	_puddles.append(puddle)


func _spawn_powerup(kind: String, pos: Vector2) -> void:
	var powerup := PowerUp.create(kind)
	powerup.position = pos
	powerup.expired.connect(func(): _powerups.erase(powerup))
	_world.add_child(powerup)
	_powerups.append(powerup)
	GlobalAudio.play_sfx("ui_select", 0.0, -4.0, 1.3)


func _collect_powerup(powerup: PowerUp) -> void:
	_powerups.erase(powerup)
	var pos := powerup.position + Vector2(0, -28)
	if powerup.kind == "coffee":
		_gordon.boost(GlobalGame.COFFEE_TIME)
		_float_text("POWERUP_COFFEE", pos, Ui.COLOR_GOLD)
	else:
		_stage_time += CLOCK_BONUS_TIME
		_update_stage_timer()
		_float_text("+%d" % CLOCK_BONUS_TIME, pos, Ui.COLOR_GOLD)
	powerup.collect()
	Ui.confetti(self, pos, 10)
	GlobalAudio.play_sfx("pickup_life", 0.0, -2.0, 1.25)


## Fin de stage : le sol se vide
func _clear_events() -> void:
	for powerup in _powerups:
		powerup.queue_free()
	_powerups.clear()
	for puddle in _puddles:
		puddle.queue_free()
	_puddles.clear()
	_gordon.slippery = false


# --- fin de stage ------------------------------------------------------------------

## Fin du stage de chargement : les colis pas charges sont perdus, le CA des
## vehicules encore gares est compte, puis le bilan du step 2 s'affiche
func _end_load_stage() -> void:
	if _tip:
		_tip.visible = false
	_playing = false
	if _driving:
		_exit_fork()
	_gordon.frozen = true
	_marker.visible = false
	_show_wait_mark(Rect2())
	_clear_events()
	_fork_velocity = Vector2.ZERO
	var seconds_left := maxi(0, int(_stage_time))
	_stage_time = 0.0
	_update_stage_timer()
	# Colis en vol : ils arrivent tout de suite (avant les bonus et la tournee)
	for box in _flying.keys():
		_land_box(box)
	var lost := _broken
	for box in _floor_boxes:
		lost += 1
		box.leave()
	_floor_boxes.clear()
	for box in _dock.duplicate():
		lost += 1
		box.leave()
	_dock.clear()
	if _fork != null:
		for box in _fork.boxes.duplicate():
			lost += 1
			box.leave()
		_fork.boxes.clear()
	if _carried_box != null:
		lost += 1
		_carried_box.leave()
	_release_carried()
	for box in _sorted.values():
		lost += 1
		box.leave()
	_sorted.clear()
	if _minimap:
		_minimap.boxes = []
	_refresh_rack()
	# Les vehicules encore gares partent aussi en ville
	for vehicle in _parked:
		_record_delivery(vehicle)
	GlobalGame.ca_delivered += _bonus
	# Le temps restant ne sert qu'a la livraison, et seulement sans colis perdu
	GlobalGame.dock_time_left = seconds_left if lost == 0 else 0
	GlobalGame.score = GlobalGame.ca_delivered
	_refresh_hud()
	var summary := StageSummary.new("SUMMARY_TITLE_2", _summary_rows(lost))
	if !_has_deliveries():
		summary.notes.assign([tr("DOCK_NO_ROUND"), tr("DOCK_SAME_LEVEL")])
	elif GlobalGame.dock_time_left > 0:
		summary.notes.assign([tr("DOCK_TIME_CARRIED") % GlobalGame.dock_time_left])
	summary.confirmed.connect(_next_cycle)
	add_child(summary)
	summary.open()


## Lignes du bilan : le CA en entonnoir (commandes -> colis -> camions)
## et les colis perdus pendant le stage
func _summary_rows(lost: int) -> Array:
	var rows: Array = [["SUMMARY_CA_ORDERS", GlobalGame.ca_orders], ["SUMMARY_CA_BOXED", GlobalGame.ca_boxed], ["SUMMARY_CA_TRUCKED", GlobalGame.ca_trucked]]
	if lost > 0:
		rows.append(["SUMMARY_LOST_BOXES", lost])
	if _bonus > 0:
		rows.append(["SUMMARY_DOCK_BONUS", _bonus])
	return rows


## Au moins un colis part en ville
func _has_deliveries() -> bool:
	return GlobalGame.delivery_fleet.any(func(e): return !(e.boxes as Array).is_empty())


## Bilan valide : la flotte part livrer en ville (step 3). C'est City qui
## compte le CA livre, fait passer au niveau suivant et revient a
## l'entrepot (pas de changement de scene en mode test)
func _next_cycle() -> void:
	# Aucun colis charge : pas de tournee, retour a l'entrepot au meme niveau
	if !_has_deliveries():
		GlobalGame.returning_from_city = true
		if !GlobalGame.test_mode:
			GlobalTransition.change_scene("res://src/Levels/Warehouse.tscn")
		return
	GlobalAudio.play_sfx("level_complete")
	_refresh_hud()
	if GlobalGame.test_mode:
		return
	GlobalTransition.change_scene("res://src/Levels/City.tscn")


# --- feedbacks --------------------------------------------------------------------

## Fleche au-dessus de la cible de l'action (blanche / doree si possible,
## rouge sinon), voir _current_action
func _update_marker() -> void:
	var action := _current_action()
	_marker.visible = !action.is_empty()
	if _marker.visible:
		_marker.position = action.pos
		_marker.modulate = Color.WHITE if action.can else Color(1, 0.35, 0.35)


func _vehicle_marker_pos(vehicle: Vehicle) -> Vector2:
	var p := vehicle.position + Vector2(0, -_vehicle_height(vehicle.kind) - 28.0)
	return Vector2(p.x, maxf(p.y, 54.0 / ZOOM))


func _refresh_hud() -> void:
	_score_label.text = str(GlobalGame.score)
	_level_label.text = str(GlobalGame.level)


# Aide des touches du quai (a pied ou au volant), synchronisee avec
# le peripherique utilise (BUG-08) ; parametre optionnel car connecte a
# GlobalInput.device_changed(device)
func _refresh_hint(_device := -1) -> void:
	var target := _honk_target() if _playing else null
	# colis en main a pied : la touche lance, elle ne klaxonne pas
	var throwing := !_driving and _carried_box != null and _carried_box.kind != GlobalGame.OrderKind.GIANT
	var honk := (_driving or _carried_box == null) and target != null and !target.loaded.is_empty()
	var text := GlobalInput.stage2_hint_text(_driving, honk, throwing)
	if text != _hint.text:
		_hint.text = text


## Point du monde vers l'ecran (la camera est fixe, coin (0, 0) en haut a gauche)
func _to_screen(pos: Vector2) -> Vector2:
	return pos * ZOOM


func _float_text(text: String, pos: Vector2, color: Color) -> void:
	var l := Ui.label(text, 8, color)
	l.add_theme_color_override("font_shadow_color", Ui.COLOR_DARK)
	_texts.add_child(l)
	l.reset_size()
	pos = _to_screen(pos)
	# reste dans l'ecran meme pres des bords
	l.position = Vector2(clampf(pos.x - l.size.x / 2, 2.0, SCREEN.x - l.size.x - 2.0), pos.y)
	var tween := l.create_tween()
	tween.tween_property(l, "position:y", pos.y - 14, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(l, "modulate:a", 0.0, 0.3).set_delay(0.5)
	tween.tween_callback(l.queue_free)


func _banner(text: String, subtitle: String, color: Color, size := 24) -> void:
	_banner_queue.append([text, subtitle, color, size])
	if !_banner_showing:
		_next_banner()


func _next_banner() -> void:
	if _banner_queue.is_empty():
		_banner_showing = false
		return
	_banner_showing = true
	var args: Array = _banner_queue.pop_front()
	_show_banner(args[0], args[1], args[2], args[3])


func _show_banner(text: String, subtitle: String, color: Color, size: int) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 15
	add_child(layer)
	var column := VBoxContainer.new()
	column.size = Vector2(SCREEN.x, 60)
	column.position = Vector2(0, 80)
	column.pivot_offset = Vector2(SCREEN.x / 2, 30)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	layer.add_child(column)
	var title := Ui.title(text, size, color)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	if subtitle != "":
		var sub := Ui.title(subtitle, 8, Ui.COLOR_TEXT)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(sub)
	column.scale = Vector2(2, 2)
	column.modulate.a = 0.0
	var tween := layer.create_tween()
	tween.tween_property(column, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(column, "modulate:a", 1.0, 0.15)
	tween.tween_interval(1.4)
	tween.tween_property(column, "modulate:a", 0.0, 0.3)
	tween.tween_callback(layer.queue_free)
	tween.tween_callback(_next_banner)
