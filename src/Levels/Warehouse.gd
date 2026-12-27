extends Node2D

## L'entrepot : Gordon prend les produits sur les etageres et remplit les
## cartons qui arrivent sur le tapis roulant avant la fin de leur minuteur.
## Regles reprises de GamePlay.java (Logistique en Folie).

const SCREEN := Vector2(480, 270)
const WALL_H := 40.0
const BELT_Y := 222.0
const BELT_H := 32.0
const BOX_Y := BELT_Y + 6.0
# Convoyeur a rouleaux : 6 places, remplies de droite a gauche ; Canon Rex
# debout sur la plaque du bout gauche tire chaque nouveau carton
const BOX_SPACING := 72.0
const BOX_FIRST_X := 440.0
const BELT_TILE := 16.0
# Cadres de belt.png qui tournent (0-3) ; le 4 est la plaque (noeud Belt/Plate)
const ROLLER_FRAMES := 4
# Carton tire a LAUNCH_SPEED, freine jusqu'a ROLL_SPEED (px/s) puis roule
# jusqu'au carton precedent ; les rouleaux dessous tournent a ROLLER_FPS
const LAUNCH_SPEED := 300.0
const ROLL_SPEED := 90.0
const ROLL_FRICTION := 260.0
const ROLLER_FPS := 14.0
const BOX_HALF_W := 12.0
# Gordon atteint un carton depuis cette bande au-dessus du tapis
const BOX_REACH_Y := 196.0
const BOX_REACH_X := 30.0

# Quai de chargement : bout droit du tapis, les colis complets s'y empilent
# en attendant d'etre charges dans les vehicules (step 2) ; pas de 16 px
# vertical pour lire la pile (numeros masques), le reste compte en "+N"
const DOCK_POS := Vector2(464, 240)
const DOCK_VISIBLE_MAX := 8
const DOCK_STEP := 16.0

# Etapes d'un cycle (niveau) : remplissage des cartons puis bilans ; le
# chargement des vehicules (step 2) se deroule dans la scene LoadingDock
enum Stage { FILL, SUMMARY }
# Produits poses par terre : portee pour les ramasser, distance de lancer
const FLOOR_REACH := 16.0
const THROW_TIME := 0.35
const RESTOCK_RETRY := 2.0
# Allee du milieu, entre les deux rangees d'armoires : le T-Rex du reassort
const RESTOCK_LANE := 122.0
# Bonus et flaques : distance a laquelle Gordon les ramasse / y marche
const POWERUP_REACH := 12.0
# BUG-06 : les bonus apparaissent loin des moutons (obstacle solide une fois
# endormis : un bonus dessous serait hors de portee) et loin des flaques
const POWERUP_SHEEP_AVOID := 28.0
const POWERUP_PUDDLE_AVOID := 20.0
# Musique plus rapide quand il ne reste qu'un coeur
const DANGER_TEMPO := 1.12
# Bonus du stage : express (plus de la moitie du temps restant) et lancers
const EXPRESS_RATIO := 0.25
const CONTRACTS_TIME := 6.0
const Blackout := preload("res://src/Levels/Warehouse/Blackout.gd")
const ICE_TINT := Color(0.75, 0.92, 1.25)
const Coin := preload("res://src/Levels/Warehouse/Coin.gd")
const TipLine := preload("res://src/UI/TipLine.gd")
# Premier cycle guide : le stage s'arrete a ce nombre de colis emballes
const TUTORIAL_BOXES := 6
const TIPS := {"take": "WH_TIP_TAKE", "fill": "WH_TIP_FILL", "throw": "WH_TIP_THROW"}
# sous le compteur de colis emballes
const TIP_RECT := Rect2(90, 44, 300, 12)
## Montee du son entre deux pieces
const COIN_PITCH_STEP := 0.15
const THROW_POINTS := 2
const LONG_THROW_POINTS := 5
const LONG_THROW := Gordon.THROW_MAX * 0.6
# Trainee d'un lancer long : ecart entre carres (part du vol) et duree
const TRAIL_STEP := 0.07
const TRAIL_FADE := 0.2
const SHIP_PITCH_STEP := 0.06
const SHIP_PITCH_MAX := 1.6
const COLOR_CAN := Color.WHITE
const COLOR_CANNOT := Color(1, 0.35, 0.35)

# Noeuds de Warehouse.tscn (tout se regle dans l'editeur : decor, tapis,
# armoires du dossier World, HUD, pause)
@onready var _gordon: Gordon = %Gordon
@onready var _world: Node2D = %World
@onready var _boxes_layer: Node2D = %BoxesLayer
@onready var _floor_layer: Node2D = %FloorLayer
@onready var _marker: Sprite2D = %Marker
@onready var _camera: Camera2D = %Camera
@onready var _canon: CanonRex = %CanonRex
# Troncons de rouleaux (sans la plaque) et leur rotation (en cadres)
var _belt_sprites: Array[Sprite2D] = []
var _belt_phase: Array[float] = []
var _shelves: Array[Shelf] = []
var _boxes: Array[Box] = []
# Vitesse de chaque carton qui roule (carton -> px/s)
var _box_speed := {}

var _spawn_timer := 1.0
var _order_number := 0
# Sac des modeles de commande encore a tirer (index dans ORDER_TEMPLATES)
var _template_bag: Array[int] = []
var _last_template := -1
var _floor_items: Array[FloorItem] = []
# Produits dont le reassort est en route
var _restocking := {}
var _level := 1
var _playing := false
# Stage en cours et son minuteur (GlobalGame.get_step_time())
var _stage := Stage.FILL
var _stage_time := 0.0
var _timer_danger := false
# Colis complets empiles sur le quai, en attente de chargement
var _dock: Array[Box] = []
var _dock_label: Label = null

# Serie de colis prepares sans en rater un (coeur offert)
var _streak := 0
# Facteur affiche au HUD et versement unique du bonus de stage
var _shown_factor := 1.0
# Produits lances en vol (produit -> nombre) : comptes comme du stock
var _in_flight := {}
var _hint_timer := 0.0
# Garde-fou de stock : verification periodique du reassort (BUG-01)
var _stock_timer := 0.0
# Bonus au sol et evenements d'entrepot
var _powerups: Array[PowerUp] = []
var _powerup_timer := GlobalGame.POWERUP_FIRST_DELAY
var _puddles: Array[Puddle] = []
# Mouton endormi dans une allee (evenement), un seul a la fois
var _sheep: Sheep = null
# Moutons qui dorment sur place (2 avec la carte BERGER) ; _sheep : l'un d'eux
var _flock: Array[Sheep] = []
var _event_timer := 0.0
# Niveau 1 : le mouton n'est envoye qu'une fois
var _first_sheep_sent := false
var _rush_time := 0.0
var _clock_time := 0.0
var _danger := false
# Bannieres en file : une a la fois
var _banner_queue: Array = []
var _banner_showing := false
# Annonces de cartons speciaux en file : une a la fois
var _announce_queue: Array = []
var _announce_showing := false

# HUD
var _hearts: Array[TextureRect] = []
@onready var _score_label: Label = %ScoreLabel
@onready var _level_label: Label = %LevelLabel
@onready var _shipped_label: Label = %ShippedLabel
@onready var _stage_label: Label = %StageLabel
@onready var _timer_label: Label = %TimerLabel
@onready var _bonus_label: Label = %BonusLabel
@onready var _combo_label: Label = %ComboLabel
@onready var _boxed_label: Label = %BoxedLabel
@onready var _coins_layer: Node2D = %Coins
var _coins_pending := 0
var _tip: TipLine = null
# Journee d'inspection : amendes recues pendant le stage
var _inspection_fines := 0
@onready var _belt_lamps: Node2D = %BeltLamps
@onready var _hint: Label = %Hint
@onready var _pause_panel: VBoxContainer = %Column
@onready var _resume_button: Button = %ResumeButton

var _heart_full: Texture2D = preload("res://src/UI/Hud/heart-full.png")
var _heart_empty: Texture2D = preload("res://src/UI/Hud/heart-empty.png")


func _ready() -> void:
	# Niveaux pairs : de nuit (le HUD, sur ses CanvasLayer, n'est pas teinte)
	%NightTint.color = GlobalGame.canvas_tint(GlobalGame.level)
	_level = GlobalGame.level
	# BoxesLayer est sans interpolation physique dans la scene : les cartons
	# avancent dans _process, au meme rythme que les rouleaux (sinon une
	# image de retard)
	_belt_sprites.assign(%Rollers.get_children())
	_belt_phase.resize(_belt_sprites.size())
	_belt_phase.fill(0.0)
	# Coeurs : les noeuds Heart* de la rangee des vies
	for child in %Row.get_children():
		if child.name.begins_with("Heart"):
			_hearts.append(child)
	for child in _world.get_children():
		if child is Shelf:
			_shelves.append(child)
	# Armoires reagencees selon le niveau, avant leur stock de depart
	ShelfLayouts.apply(_level, _shelves)
	for shelf in _shelves:
		shelf.fill_start()
	_gordon.apply_upgrades()
	_gordon.throw_released.connect(_throw)
	_apply_day()

	var bob := _marker.create_tween().set_loops()
	bob.tween_property(_marker, "offset:y", -2.0, 0.25).set_trans(Tween.TRANS_SINE)
	bob.tween_property(_marker, "offset:y", 1.0, 0.25).set_trans(Tween.TRANS_SINE)

	_refresh_hint()
	# BUG-08 : l'aide des touches suit le peripherique utilise (une manette
	# branchee en cours de partie remplace l'aide clavier)
	GlobalInput.device_changed.connect(_refresh_hint)
	# La musique demarre avant le premier _refresh_hud : play_music remet le
	# tempo a 1 et effacerait l'acceleration du dernier coeur
	GlobalAudio.play_music("level")
	Ui.keep_between($Hud/Root/ScorePanel, $Hud/Root/LivesPanel, $Hud/Root/InfoPanel)
	_refresh_hud()
	if !GlobalProgress.tutorial_done:
		_tip = TipLine.new(TIPS, TIP_RECT)
		_hint.get_parent().add_child(_tip)
	_setup_pause()
	# Niveau > 1 : la banniere d'annonce est jouee ici, au chargement de la scene
	if GlobalGame.level > 1:
		_banner(tr("GAME_LEVEL_N") % GlobalGame.level, GlobalGame.level_banner_subtitle(GlobalGame.level), Ui.COLOR_GOLD)
	# Casque : annonce au niveau ou il arrive ; au-dela (scene rechargee apres
	# la ville), son armoire est ouverte et remplie sans annonce
	if GlobalGame.level == GlobalGame.HEADPHONES_LEVEL:
		_introduce_product(GlobalGame.HEADPHONES)
	elif GlobalGame.level > GlobalGame.HEADPHONES_LEVEL:
		_open_reserved(GlobalGame.HEADPHONES)
	_start()


# Quitter en cours de partie : la musique reprend son volume et le score est garde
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


# --- deroulement ------------------------------------------------------------------

# Attente liee a la scene : si on la quitte, elle s'arrete avec elle (un
# create_timer reprendrait dans un script libere et ecrirait une erreur)
func _wait(seconds: float) -> void:
	var tween := create_tween()
	tween.tween_interval(seconds)
	await tween.finished


func _start() -> void:
	_gordon.frozen = true
	_begin_stage(Stage.FILL)
	var day := GlobalGame.day_mode.to_upper()
	if day == "":
		_banner("GAME_START", "GAME_START_SUB", Ui.COLOR_GOLD)
	else:
		_banner("DAY_" + day, "DAY_" + day + "_SUB", Ui.COLOR_GOLD, 16)
	if _level == 1:
		_show_contracts()
	await _wait(0.6)
	# Journee speciale : le chrono attend la fin de l'annonce
	while day != "" and _banner_showing:
		await _wait(0.1)
	_playing = true
	_gordon.frozen = false
	_event_timer = GlobalGame.first_event_delay(_level)


## Effets de la journee speciale visibles des le chargement
func _apply_day() -> void:
	match GlobalGame.day_mode:
		"ice":
			_gordon.icy = true
			$Floor.modulate = ICE_TINT
		"blackout":
			var dark := Blackout.new()
			dark.name = "Blackout"
			dark.target = _gordon
			add_child(dark)


## Inspection : un produit laisse trop longtemps au sol coute une amende,
## une fois par produit ; le CA livre ne passe jamais sous zero
func _update_inspection(delta: float) -> void:
	if GlobalGame.day_mode != "inspection":
		return
	for item in _floor_items:
		item.age += delta
		if item.fined or item.age <= GlobalGame.INSPECTION_DELAY:
			continue
		item.fined = true
		_inspection_fines += 1
		GlobalGame.ca_delivered = maxi(0, GlobalGame.ca_delivered - GlobalGame.INSPECTION_FINE)
		GlobalGame.score = GlobalGame.ca_delivered
		_refuse(tr("INSPECTION_FINE") % GlobalGame.INSPECTION_FINE, item.position + Vector2(0, -20))
		_refresh_hud()


## Contrats de la partie, quelques secondes au debut du premier entrepot
func _show_contracts() -> void:
	var board := Contracts.Board.new()
	board.dock_bottom(40.0)
	_hint.get_parent().add_child(board)
	var tween := board.create_tween()
	tween.tween_interval(CONTRACTS_TIME)
	tween.tween_property(board, "modulate:a", 0.0, 0.6)
	tween.tween_callback(board.queue_free)


## Geste du premier cycle guide
func _tip_done(gesture: String) -> void:
	if _tip:
		_tip.complete(gesture)


## Debut d'un stage : minuteur remis a la duree reglee dans les OPTIONS ;
## pour le remplissage, le CA du cycle et les arrivees de commandes repartent
func _begin_stage(stage: Stage) -> void:
	_stage = stage
	_stage_time = GlobalGame.get_step_time()
	_stage_label.text = "HUD_STAGE_FILL"
	_update_stage_timer()
	if stage == Stage.FILL:
		GlobalGame.reset_cycle()
		_spawn_timer = 2.5
		_hint.modulate.a = 1.0
		var tween := create_tween()
		tween.tween_interval(7.0)
		tween.tween_property(_hint, "modulate:a", 0.0, 0.6)
	_refresh_hud()


func _update_stage_timer() -> void:
	var total := maxi(0, int(ceil(_stage_time)))
	_timer_label.text = "%d:%02d" % [total / 60, total % 60]
	# Dernieres secondes : le minuteur vire au rouge
	var danger := total <= 10
	if danger != _timer_danger:
		_timer_danger = danger
		_timer_label.add_theme_color_override("font_color", Ui.COLOR_RED if danger else Ui.COLOR_TEXT)
		if danger:
			Ui.pop(_timer_label, 1.4, 0.3)


func _process(delta: float) -> void:
	_move_boxes(delta)
	if !_playing:
		_marker.visible = false
		return
	if _stage != Stage.FILL:
		_marker.visible = false
		return

	# Minuteur du stage : a zero, les cartons incomplets sont perdus et le
	# bilan du step 1 s'affiche
	_stage_time -= delta
	_update_stage_timer()
	if _stage_time <= 0.0:
		_end_fill_stage()
		return
	if !GlobalProgress.tutorial_done and _dock.size() >= TUTORIAL_BOXES:
		_end_fill_stage()
		return

	# Commandes echelonnees (GlobalGame.get_order_delay), s'il reste une
	# place sur le tapis ; sinon on reessaie un peu plus tard
	_spawn_timer -= delta
	if _waiting_boxes() == 0:
		_spawn_timer = minf(_spawn_timer, GlobalGame.EMPTY_BELT_DELAY)
	if _spawn_timer <= 0.0:
		if _boxes.size() < GlobalGame.BELT_SLOTS:
			var items := _spawn_order()
			_spawn_timer = GlobalGame.get_order_delay(_level, _waiting_boxes() - 1, items.size())
		else:
			_spawn_timer = 2.0

	# Le coup de feu ne s'use pas pendant que l'horloge gele les minuteurs
	if _clock_time <= 0.0:
		_rush_time = maxf(0.0, _rush_time - delta)
	_clock_time = maxf(0.0, _clock_time - delta)
	_hint_timer -= delta
	if _hint_timer <= 0.0:
		_hint_timer = 0.3
		_update_shelf_hints()
	# Garde-fou : si un produit s'est retrouve sans stock sans qu'aucun
	# evenement ne le remarque (remplacement d'armoire, etc.), le reassort
	# part quand meme. Bon marche : _check_restock rend la main immediatement
	# s'il reste du stock ou si un T-Rex est deja en route.
	_stock_timer -= delta
	if _stock_timer <= 0.0:
		_stock_timer = 2.0
		_periodic_stock_check()
	# Horloge : minuteurs geles ; rush : ils filent plus vite
	var speed := 0.0 if _clock_time > 0.0 else (GlobalGame.RUSH_FACTOR if _rush_time > 0.0 else 1.0)
	# Un seul carton joue le tic sonore (le plus urgent) : fin de la
	# mitraillette quand plusieurs minuteurs passent sous 4 s (BUG-11)
	var urgent: Box = _most_urgent_box()
	for box in _boxes.duplicate():
		if box.tick(delta, speed, box == urgent):
			_fail_order(box)
			if !_playing:
				return

	_update_powerups(delta)
	_update_events(delta)
	_update_inspection(delta)
	_update_shepherd()
	_update_bonus_hud()
	_update_marker()


func _unhandled_input(event: InputEvent) -> void:
	if !_playing or get_tree().paused:
		return
	if event.is_action_pressed("action"):
		get_viewport().set_input_as_handled()
		_interact()


func _on_pause_toggled() -> void:
	if _playing or get_tree().paused:
		_set_paused(!get_tree().paused)


func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	Ui.show_overlay(_pause_panel, paused)
	GlobalAudio.duck_music(paused)
	GlobalAudio.play_sfx("pause")


func _waiting_boxes() -> int:
	return _boxes.filter(func(b: Box): return b.state == Box.State.WAITING).size()


## Modele de la prochaine commande : tous ceux du niveau sortent dans un ordre
## melange avant qu'un revienne, jamais deux fois de suite le meme.
func _next_template() -> int:
	if _template_bag.is_empty():
		for i in GlobalGame.ORDER_TEMPLATES[mini(_level, GlobalGame.MAX_LEVEL)].size():
			_template_bag.append(i)
		_template_bag.shuffle()
		# certains niveaux ont la meme commande sous deux index
		while not _is_bag_valid():
			_template_bag.shuffle()
	_last_template = _template_bag.pop_back()
	return _last_template


## Vrai si le sac, tire par la fin apres la derniere commande sortie, ne
## donne jamais deux fois de suite le meme contenu
func _is_bag_valid() -> bool:
	var previous: Array = [] if _last_template < 0 else _sorted_content(_last_template)
	for i in range(_template_bag.size() - 1, -1, -1):
		var content := _sorted_content(_template_bag[i])
		if content == previous:
			return false
		previous = content
	return true


## Produits d'un modele, sans tenir compte de leur ordre
func _sorted_content(index: int) -> Array:
	var content := GlobalGame.get_order_template(_level, index).duplicate()
	content.sort()
	return content


func _spawn_order() -> Array:
	_order_number += 1
	var items := GlobalGame.get_order_template(_level, _next_template())
	var kind := GlobalGame.order_kind_for(_level, _order_number)
	if kind == GlobalGame.OrderKind.GIANT:
		if GlobalGame.products_for_level(_level).size() >= 4:
			items = GlobalGame.giant_items()
		else:
			kind = GlobalGame.OrderKind.NORMAL
	var box := Box.create()
	box.setup(items, _order_number, kind)
	GlobalGame.ca_orders += box.ca
	_launch_box(box)
	_boxes.append(box)
	if kind != GlobalGame.OrderKind.NORMAL:
		var announce: String = {
			GlobalGame.OrderKind.GOLD: "GAME_ORDER_GOLD",
			GlobalGame.OrderKind.FRAGILE: "GAME_ORDER_FRAGILE",
			GlobalGame.OrderKind.GIANT: "GAME_ORDER_GIANT",
		}[kind]
		_announce_later(announce, kind == GlobalGame.OrderKind.GOLD)
	return items


# Annonce d'un carton special, une fois entre sur l'ecran ; elle attend la fin
# de la precedente
func _announce_later(text: String, gold: bool) -> void:
	await _wait(0.5)
	if !_playing:
		return
	_announce_queue.append([text, gold])
	if !_announce_showing:
		_next_announce()


func _next_announce() -> void:
	_announce_showing = !_announce_queue.is_empty()
	if !_announce_showing:
		return
	var args: Array = _announce_queue.pop_front()
	var gold: bool = args[1]
	var tween := _float_text(args[0], Vector2(SCREEN.x / 2, BELT_Y - 30), Ui.COLOR_GOLD if gold else Ui.COLOR_TEXT)
	tween.tween_callback(_next_announce)
	if gold:
		GlobalAudio.play_sfx("pickup_life", 0.0, -4.0, 1.4)


# Les cartons roulent jusqu'a leur place (contre le carton precedent) ; seuls
# les rouleaux sous un carton en mouvement tournent (isBeltRunning du jeu Java)
func _move_boxes(delta: float) -> void:
	var spinning: Array[bool] = []
	spinning.resize(_belt_sprites.size())
	for i in _boxes.size():
		var box := _boxes[i]
		var target := BOX_FIRST_X - i * BOX_SPACING
		if box.position.x >= target:
			box.arrived = true
			continue
		box.arrived = false
		if !box.visible:
			continue  # encore dans le canon
		var v: float = maxf(ROLL_SPEED, _box_speed.get(box, ROLL_SPEED) - ROLL_FRICTION * delta)
		_box_speed[box] = v
		box.position.x = minf(target, box.position.x + v * delta)
		for t in _belt_sprites.size():
			var tx := _belt_sprites[t].position.x
			if tx < box.position.x + BOX_HALF_W and tx + BELT_TILE > box.position.x - BOX_HALF_W:
				spinning[t] = true
		if box.position.x >= target:
			box.arrived = true
			_box_speed.erase(box)
			# toc contre le carton de devant (ou la butee)
			Ui.pop(box, 1.1, 0.12)
			GlobalAudio.play_sfx("tick", 0.1, -10.0, 0.8)
	for t in _belt_sprites.size():
		if spinning[t]:
			_belt_phase[t] = fmod(_belt_phase[t] + ROLLER_FPS * delta, ROLLER_FRAMES)
			_belt_sprites[t].frame = int(_belt_phase[t])


# --- interactions -----------------------------------------------------------------

# Cible de l'action. Un carton qui accepte un produit porte passe devant ;
# sinon l'etagere a portee ; sinon le carton quand meme (refus visible, et on
# ne pose pas son produit par erreur au bord du tapis)
func _find_target() -> Object:
	var feet := _gordon.position
	# Une main libre : on ramasse d'abord ce qui traine par terre
	if _gordon.can_take():
		var item := _floor_item_near(feet)
		if item:
			return item
	var box: Box = _box_near(feet) if feet.y >= BOX_REACH_Y else null
	if box and _can_fill(box):
		return box
	for shelf in _shelves:
		if shelf.can_reach(feet):
			return shelf
	return box


# Carton en attente le plus proche (|dx| < BOX_REACH_X), un carton qui accepte
# un produit porte l'emportant sur un plus proche qui n'en veut pas
func _box_near(feet: Vector2) -> Box:
	var best: Box = null
	var best_dx := BOX_REACH_X
	var best_fills := false
	for box in _boxes:
		var dx: float = abs(box.position.x - feet.x)
		# Un carton encore en course sur le tapis ne peut pas etre rempli :
		# son minuteur n'a pas demarre (bonus EXPRESS garanti sinon) (BUG-02)
		if box.state != Box.State.WAITING or !box.arrived or dx >= BOX_REACH_X:
			continue
		var fills := _can_fill(box)
		if best == null or (fills and !best_fills) or (fills == best_fills and dx < best_dx):
			best = box
			best_dx = dx
			best_fills = fills
	return best


# Gordon porte-t-il un produit que ce carton accepte ?
func _can_fill(box: Box) -> bool:
	for product in _gordon.carried_list:
		if box.accepts(product):
			return true
	return false


func _floor_item_near(feet: Vector2) -> FloorItem:
	var best: FloorItem = null
	var best_d := FLOOR_REACH
	for item in _floor_items:
		var d := item.position.distance_to(feet)
		if d < best_d:
			best = item
			best_d = d
	return best


func _update_marker() -> void:
	var target := _find_target()
	var can := target != null and _can_interact(target)
	for box in _boxes:
		box.set_highlight(box == target, can)
	# Au bord du tapis Gordon cache le haut des cartons : c'est la bulle du
	# carton vise qui s'allume, la fleche ne sert qu'aux etageres
	_marker.visible = target is Shelf or target is FloorItem
	if target is Shelf:
		_marker.position = target.get_marker_position()
		_marker.modulate = COLOR_CAN if can else COLOR_CANNOT
	elif target is FloorItem:
		_marker.position = (target as FloorItem).position + Vector2(0, -20)
		_marker.modulate = COLOR_CAN


# Fleche jaune si l'action est possible, rouge sinon (comme dans le jeu Java)
func _can_interact(target: Object) -> bool:
	if target is Shelf:
		var shelf: Shelf = target
		if shelf.broken:
			return false
		if _gordon.can_take() and shelf.get_full_slot() != -1:
			return true
		return _gordon.is_carrying() and shelf.get_slot_for(_gordon.carried) != -1
	if target is FloorItem:
		return _gordon.can_take()
	if target is Box:
		return _can_fill(target as Box)
	return false


func _interact() -> void:
	var target := _find_target()
	if target is Shelf:
		_use_shelf(target)
	elif target is Box:
		_use_box(target)
	elif target is FloorItem:
		_pick_up(target)
	elif _gordon.is_carrying():
		# Rien a cote : Gordon pose son produit par terre
		_drop_on_floor(_gordon.position + _gordon.facing * 6.0)


func _use_shelf(shelf: Shelf) -> void:
	var tip := shelf.position + Vector2(0, -58)
	if shelf.broken:
		_refuse("GAME_SHELF_BROKEN", tip)
		shelf.shake()
		return
	var can_take := _gordon.can_take() and shelf.get_full_slot() != -1
	if can_take or !_gordon.is_carrying():
		var slot := shelf.get_full_slot()
		if slot == -1:
			# BUG-03 : rien a prendre (armoire vide) mais une main est libre
			# (sac a dos) et un produit compatible est porte : on le range au
			# lieu de refuser. Mains vides devant armoire vide : refus.
			var put_slot := shelf.get_slot_for(_gordon.carried) if _gordon.is_carrying() else -1
			if put_slot == -1:
				_refuse("GAME_EMPTY_SHELF", tip)
				shelf.shake()
				return
			_put_on_shelf(shelf, put_slot)
			return
		var product := shelf.take(slot)
		_gordon.take(product)
		_tip_done("take")
		shelf.flash()
		GlobalAudio.play_sfx("pickup_key", 0.05)
		_check_restock(product)
	else:
		# Les mains pleines : Gordon range son produit s'il y a de la place
		var slot := shelf.get_slot_for(_gordon.carried)
		if slot == -1:
			_refuse("GAME_NO_ROOM", tip)
			shelf.shake()
			return
		_put_on_shelf(shelf, slot)


# Range le produit porte (dessus de la pile avec le sac a dos) sur l'armoire
func _put_on_shelf(shelf: Shelf, slot: int) -> void:
	shelf.put(slot, _gordon.carried)
	_gordon.drop()
	GlobalAudio.play_sfx("action")


func _use_box(box: Box) -> void:
	var tip := box.position + Vector2(0, -56)
	if !_gordon.is_carrying():
		_refuse("GAME_NO_PRODUCT", tip)
		box.reject()
		return
	var product := ""
	for i in range(_gordon.carried_list.size() - 1, -1, -1):
		if box.accepts(_gordon.carried_list[i]):
			product = _gordon.carried_list[i]
			break
	if product == "":
		_refuse("GAME_WRONG_ORDER", tip)
		box.reject()
		return

	_gordon.drop_product(product)
	_tip_done("fill")
	_fill_box(box, product)


func _fill_box(box: Box, product: String) -> void:
	if box.add(product):
		_complete_box(box)
	else:
		GlobalAudio.play_sfx("pickup_key", 0.05, 0.0, 1.3)
	# Le produit est consomme : plus de stock nulle part, le T-Rex en rapporte
	_check_restock(product)


func _pick_up(item: FloorItem) -> void:
	_floor_items.erase(item)
	_gordon.take(item.product)
	_tip_done("take")
	item.queue_free()
	GlobalAudio.play_sfx("pickup_key", 0.05)


func _clamp_to_floor(pos: Vector2) -> Vector2:
	return Vector2(clamp(pos.x, 10.0, SCREEN.x - 10.0), clamp(pos.y, WALL_H + 10.0, BELT_Y - 6.0))


func _drop_on_floor(pos: Vector2) -> void:
	var product := _gordon.carried
	_gordon.drop()
	_spawn_floor_item(product, pos)


# Un produit au sol disparait : s'il etait le dernier, on en rapporte
func _on_floor_item_expired(item: FloorItem) -> void:
	_floor_items.erase(item)
	if _playing:
		_check_restock(item.product)


func _spawn_floor_item(product: String, pos: Vector2) -> void:
	var item := FloorItem.create(product)
	item.position = _clamp_to_floor(pos)
	item.lifetime = GlobalGame.FLOOR_ITEM_LIFETIME
	item.expired.connect(_on_floor_item_expired.bind(item))
	_world.add_child(item)
	_floor_items.append(item)
	if _floor_items.size() > GlobalGame.FLOOR_ITEM_MAX:
		_floor_items[0].expire()
	Ui.pop(item.icon, 1.4)
	GlobalAudio.play_sfx("action", 0.05, -3.0, 0.8)


# Carton qui recoit un produit lance sur ce point du tapis : un carton qui
# l'accepte au lancer, sinon un carton fragile (le produit s'y brisera)
func _pick_throw_box(product: String, landing: Vector2) -> Box:
	if landing.y < BELT_Y - 8.0:
		return null
	var best: Box = null
	var best_dx := BOX_REACH_X
	var fragile: Box = null
	var fragile_dx := BOX_REACH_X
	for box in _boxes:
		# BUG-02 : pas de depot non plus au lancer dans un carton en transit
		if !box.arrived:
			continue
		var dx: float = abs(box.position.x - landing.x)
		if box.accepts_throw(product):
			if dx < best_dx:
				best = box
				best_dx = dx
		elif box.accepts(product) and dx < fragile_dx:
			fragile = box
			fragile_dx = dx
	return best if best else fragile


# Lancer devant soi (plus loin si la touche a ete maintenue) : dans un carton
# s'il tombe sur le tapis, sur une etagere s'il y a de la place, sinon par terre
func _throw(distance: float) -> void:
	if !_playing or get_tree().paused or !_gordon.is_carrying():
		return
	var product := _gordon.carried
	var start := _gordon.get_carry_position()
	var landing := _gordon.position + _gordon.facing * distance
	var catcher: Object = _pick_throw_box(product, landing)

	if catcher == null:
		for shelf in _shelves:
			if shelf.can_reach(landing) and abs(landing.y - shelf.position.y) < 24.0:
				if !shelf.broken and shelf.get_slot_for(product) != -1:
					catcher = shelf
				else:
					landing.y = shelf.position.y + 6.0
				break

	_gordon.drop()
	_tip_done("throw")
	GlobalAudio.play_sfx("ui_move", 0.1, 0.0, 1.3)
	var end := _clamp_to_floor(landing)
	if catcher is Box:
		end = (catcher as Box).position + Vector2(0, -8)
		# Le produit en vol est reserve : un 2e lancer ou un depot a la main
		# ne peut pas prendre sa place
		(catcher as Box).reserve(product)
	elif catcher is Shelf:
		end = (catcher as Shelf).position + Vector2(0, -24)
	_in_flight[product] = _in_flight.get(product, 0) + 1

	# Le produit vole en cloche jusqu'a sa destination
	var flying := Sprite2D.new()
	flying.texture = Ui.product_texture(product)
	flying.z_index = 25
	flying.position = start
	add_child(flying)
	var lift := 24.0 + distance * 0.15
	var target_icon := end + (Vector2(0, -6) if catcher == null else Vector2.ZERO)
	var long_throw := distance > LONG_THROW
	var last_bit := [0.0]
	var arc := func(t: float) -> void:
		if long_throw and t - last_bit[0] >= TRAIL_STEP:
			last_bit[0] = t
			_trail_bit(flying.position)
		flying.position = start.lerp(target_icon, t) + Vector2(0, -lift * 4.0 * t * (1.0 - t))
		flying.rotation = t * TAU
	var tween := flying.create_tween()
	tween.tween_method(arc, 0.0, 1.0, THROW_TIME * (0.7 + 0.3 * distance / Gordon.THROW_MIN))
	await tween.finished
	flying.queue_free()
	_in_flight[product] = maxi(0, _in_flight.get(product, 0) - 1)
	if catcher != null and !is_instance_valid(catcher):
		catcher = null
	if catcher is Box:
		(catcher as Box).unreserve(product)
	if !_playing:
		return
	_land_thrown(product, catcher, end, landing, distance)


# Petit carre qui s'efface derriere un lancer long
func _trail_bit(pos: Vector2) -> void:
	var bit := ColorRect.new()
	bit.color = Ui.COLOR_GOLD
	bit.size = Vector2(2, 2)
	bit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bit.z_index = 24
	bit.position = pos.round() - Vector2.ONE
	add_child(bit)
	var tween := bit.create_tween()
	tween.tween_property(bit, "modulate:a", 0.0, TRAIL_FADE)
	tween.tween_callback(bit.queue_free)


# Arrivee d'un produit lance : dans le carton, sur l'etagere, sinon par terre
func _land_thrown(product: String, catcher: Object, end: Vector2, landing: Vector2, distance := 0.0) -> void:
	if catcher is Box and (catcher as Box).accepts(product):
		var box: Box = catcher
		# Carton fragile : un produit lance s'y brise
		if !box.accepts_throw(product):
			box.crack()
			GlobalGame.product_broken = true
			GlobalAudio.play_sfx("break")
			GlobalFeel.rumble(0.5, 0.2, 0.12)
			_refuse("GAME_BROKEN", box.position + Vector2(0, -56))
			_shake_camera(2.0)
			_check_restock(product)
			return
		_reward_throw(distance, box.position + Vector2(0, -44))
		_fill_box(box, product)
		return
	if catcher is Shelf:
		var slot := (catcher as Shelf).get_slot_for(product)
		if slot != -1 and !(catcher as Shelf).broken:
			(catcher as Shelf).put(slot, product)
			GlobalAudio.play_sfx("action")
			return
	# Carte BRAS D'OR : un lancer manque brise le produit
	if GlobalGame.has_upgrade("golden_arm"):
		GlobalGame.product_broken = true
		GlobalAudio.play_sfx("break")
		_refuse("GAME_BROKEN", end + Vector2(0, -12))
		_check_restock(product)
		return
	# Plus de place a l'arrivee : le produit retombe par terre a cote
	var pos := end
	if catcher is Shelf:
		pos = (catcher as Shelf).position + Vector2(0, 8)
	elif catcher is Box:
		pos = _clamp_to_floor(landing)
	_spawn_floor_item(product, pos)


## Lancer reussi dans un carton : points de bonus, plus s'il est long
func _reward_throw(distance: float, pos: Vector2) -> void:
	var points := LONG_THROW_POINTS if distance > LONG_THROW else THROW_POINTS
	if distance > LONG_THROW and GlobalGame.has_upgrade("golden_arm"):
		points *= Upgrades.GOLDEN_ARM_BONUS
	points = GlobalGame.scale_points(points)
	GlobalGame.stage_bonus += points
	GlobalGame.best_throw = maxf(GlobalGame.best_throw, distance)
	if distance > LONG_THROW:
		Contracts.notify("long_throw")
	GlobalAudio.play_sfx("throw_ok", 0.0, -4.0)
	Ui.rising_text(self, "+%d" % points, pos, Ui.COLOR_GREEN, 8)
	_refresh_boxed()


func _refuse(text: String, pos: Vector2) -> void:
	GlobalAudio.play_sfx("empty")
	_float_text(text, pos, Ui.COLOR_RED)


# Reste-t-il du stock de ce produit ? Etageres en etat de marche, mais aussi
# produit porte, par terre ou en vol (il reviendra en jeu)
func _has_stock(product: String) -> bool:
	for shelf in _shelves:
		if !shelf.broken and shelf.count_of(product) > 0:
			return true
	if product in _gordon.carried_list:
		return true
	for item in _floor_items:
		if item.product == product:
			return true
	return _in_flight.get(product, 0) > 0


# Produits encore attendus par les cartons en attente
func _demanded_products() -> Array:
	var wanted := []
	for box in _boxes:
		if box.state != Box.State.WAITING:
			continue
		for item in box.items:
			if !(item in box.inserted) and !(item in wanted):
				wanted.append(item)
	return wanted


# Garde-fou periodique (BUG-01) : chaque produit du niveau passe par
# _check_restock, qui ne fait rien tant qu'il reste du stock quelque part
func _periodic_stock_check() -> void:
	for product in GlobalGame.products_for_level(_level):
		_check_restock(product)


# Quand plus aucun stock d'un produit n'existe, le T-Rex en rapporte : il
# traverse l'allee du milieu et lance les cartons dans des armoires vides prises
# au hasard (gardees pour ce produit pendant le trajet : Shelf.incoming)
func _check_restock(product: String) -> void:
	if _restocking.get(product, false) or _has_stock(product):
		return
	_restocking[product] = true
	# Carte T-REX PRESSE : il part tout de suite
	if !GlobalGame.has_upgrade("eager_trex"):
		await _wait(GlobalGame.get_restock_delay(_level))
	# du stock a pu revenir pendant l'attente (produit repose, etc.)
	if !_playing or _has_stock(product):
		_restocking[product] = false
		return
	var plan := _plan_restock(product)
	if plan.is_empty():
		# aucune armoire disponible (pannes, tout est demande) : on reessaie
		_restocking[product] = false
		await _wait(RESTOCK_RETRY)
		if _playing:
			_check_restock(product)
		return
	_send_restock(product, plan)


# armoire -> nombre de cartons a livrer ({} : rien a faire pour l'instant)
func _plan_restock(product: String) -> Dictionary:
	var plan := {}
	# Produit a armoire reservee : il revient dans son armoire, remplie
	for shelf in _shelves:
		if shelf.reserved == product and !shelf.broken:
			plan[shelf] = shelf.capacity * shelf.slots.size()
	# Comme au depart : 2 cartons dans une armoire vide du bas, 1 dans une du
	# haut, au hasard (une armoire ne porte qu'un produit ; rangee pleine :
	# n'importe quelle armoire vide)
	if plan.is_empty():
		for part in [[Shelf.Row.BOTTOM, GlobalGame.STOCK_BOTTOM], [Shelf.Row.TOP, GlobalGame.STOCK_TOP]]:
			var empty_row: Array[Shelf] = []
			var empty_any: Array[Shelf] = []
			for shelf in _shelves:
				if shelf.broken or !shelf.allows(product) or shelf.get_product() != "" or plan.has(shelf):
					continue
				empty_any.append(shelf)
				if shelf.row == part[0]:
					empty_row.append(shelf)
			var choices: Array[Shelf] = empty_row if !empty_row.is_empty() else empty_any
			if !choices.is_empty():
				plan[choices.pick_random()] = part[1]
	# Plus aucune armoire vide : le produit remplacera le stock d'une armoire que
	# plus aucun carton en attente ne demande (la moins garnie d'abord)
	if plan.is_empty():
		var wanted := _demanded_products()
		var choices: Array = _shelves.filter(func(s: Shelf):
			return !s.broken and s.allows(product) and s.incoming == "" and !(s.get_stocked() in wanted))
		if !choices.is_empty():
			choices.sort_custom(func(a: Shelf, b: Shelf): return a.count_of(a.get_stocked()) < b.count_of(b.get_stocked()))
			plan[choices[0]] = GlobalGame.STOCK_BOTTOM
	return plan


# T-Rex de reassort : entre du cote le plus proche des armoires a livrer
func _send_restock(product: String, plan: Dictionary) -> void:
	var trex := TRex.create()
	trex.kind = product
	var mean_x := 0.0
	# les lambdas capturent par valeur : compteur partage dans un dictionnaire
	var state := {"left": plan.size()}
	for shelf: Shelf in plan:
		shelf.incoming = product
		mean_x += shelf.position.x / plan.size()
		trex.deliveries.append({
			"x": shelf.position.x,
			"target": shelf.get_slot_position(0) + Vector2(5, 5),
			"count": plan[shelf],
			"done": func():
				shelf.incoming = ""
				if _playing:
					_restock_shelf(shelf, product, plan[shelf], state.left == plan.size())
				state.left -= 1
				if state.left == 0:
					_restocking[product] = false})
	if GlobalGame.has_upgrade("eager_trex"):
		trex.bump_target = _gordon
	trex.direction = 1.0 if mean_x < SCREEN.x / 2.0 else -1.0
	trex.position = Vector2(-60.0 if trex.direction > 0.0 else SCREEN.x + 60.0, RESTOCK_LANE)
	_world.add_child(trex)


# Cartons arrives : ajoutes au stock de l'armoire (une armoire d'un autre
# produit est videe d'abord)
func _restock_shelf(shelf: Shelf, product: String, count: int, announce: bool) -> void:
	# L'armoire est tombee en panne pendant le trajet du T-Rex : on ne la
	# livre pas (le callback done a deja nettoye Shelf.incoming). Le
	# garde-fou periodique (_periodic_stock_check) relancera le reassort
	# une fois l'armoire reparee, si besoin (BUG-09).
	if shelf.broken:
		return
	if shelf.reserved == product:
		for i in shelf.slots.size():
			shelf.set_slot(i, product, -1, true)
	else:
		var old := shelf.get_stocked()
		if old != product:
			for i in shelf.slots.size():
				shelf.set_slot(i, "")
		var slot := shelf.get_slot_for(product)
		if slot < 0:
			return
		shelf.set_slot(slot, product, mini(shelf.capacity, shelf.counts[slot] + count), true)
		# Le remplacement vient peut-etre d'effacer le dernier stock d'un
		# autre produit, sans evenement pour le remarquer : on verifie son
		# reassort tout de suite (BUG-01)
		if old != "" and old != product:
			_check_restock(old)
	if announce:
		_float_text("GAME_RESTOCK", shelf.position + Vector2(0, -58), Ui.COLOR_GOLD)


func _fill_reserved(shelf: Shelf, text: String) -> void:
	for i in shelf.slots.size():
		shelf.set_slot(i, shelf.reserved, -1, true)
	if text != "":
		_float_text(text, shelf.position + Vector2(0, -58), Ui.COLOR_GOLD)


## Carton complet : son chiffre d'affaires est gagne (CA en colis) et il part
## s'empiler sur le quai de chargement, en attendant le step 2
func _complete_box(box: Box) -> void:
	box.ship()
	var boxed_before := _boxed_total()
	GlobalGame.ca_boxed += box.ca
	GlobalGame.shipped += 1
	_streak += 1
	GlobalGame.best_combo = maxi(GlobalGame.best_combo, _streak)
	Contracts.notify("combo", _streak)
	var pitch := minf(SHIP_PITCH_MAX, 1.0 + SHIP_PITCH_STEP * (_streak - 1))
	GlobalAudio.play_sfx("pickup_life", 0.0, 0.0, pitch)
	GlobalAudio.play_sfx("box_close")
	var top := box.global_position + Vector2(0, -34)
	Ui.confetti(self, top, 24 if box.kind == GlobalGame.OrderKind.GOLD else 16)
	Ui.rising_text(self, "+%d" % box.ca, top + Vector2(0, -8), Ui.COLOR_GOLD)
	# Bonus de serie et d'express, hors de l'entonnoir du CA
	GlobalGame.stage_bonus += int(round(box.ca * (GlobalGame.combo_factor(_streak) - 1.0)))
	if box.time_left > box.time_total / 2.0:
		var express := int(round(box.ca * EXPRESS_RATIO))
		GlobalGame.stage_bonus += express
		GlobalAudio.play_sfx("express", 0.0, -4.0)
		Contracts.notify("express")
		Ui.rising_text(self, "%s +%d" % [tr("GAME_EXPRESS"), express], top + Vector2(0, -26), Ui.COLOR_GREEN, 8)
	_fly_coins(_boxed_total() - boxed_before, top)
	if box.kind == GlobalGame.OrderKind.GOLD:
		GlobalFeel.hitstop()
		GlobalFeel.rumble(0.4, 0.7, 0.15)
		Contracts.notify("golden")
	_dock_box(box)
	# Une belle serie sans rater : un coeur apparait s'il en manque un
	if GlobalGame.is_heart_reward(_streak, GlobalGame.lives):
		_spawn_powerup("heart", _random_floor_spot())
	Ui.pop(_score_label, 1.4)
	_refresh_hud()


## Le colis quitte le tapis et rejoint la pile du quai (bout droit du tapis) ;
## au-dela de DOCK_VISIBLE_MAX, les colis sont comptes mais caches
func _dock_box(box: Box) -> void:
	_boxes.erase(box)
	_box_speed.erase(box)
	# La pile va dans le monde (tri en Y) : Gordon marche devant / derriere les colis au lieu d'etre cache par eux
	_boxes_layer.remove_child(box)
	_world.add_child(box)
	_dock.append(box)
	box.set_number_visible(false)
	var index := _dock.size() - 1
	if index >= DOCK_VISIBLE_MAX:
		box.visible = false
		_refresh_dock()
		return
	box.z_index = index
	var tween := box.create_tween()
	tween.tween_property(box, "position", _dock_slot(index), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_refresh_dock()


func _dock_slot(i: int) -> Vector2:
	return DOCK_POS + Vector2(float(i % 2) * 2.0, -DOCK_STEP * i)


# Label "+N" des colis du quai caches (au-dela de DOCK_VISIBLE_MAX)
func _refresh_dock() -> void:
	var extra := _dock.size() - DOCK_VISIBLE_MAX
	if extra > 0:
		if _dock_label == null:
			_dock_label = Ui.label("", 8, Ui.COLOR_DIM)
			_dock_label.z_index = 30
			add_child(_dock_label)
		_dock_label.text = "+%d" % extra
		_dock_label.reset_size()
		_dock_label.position = Vector2(
			clampf(DOCK_POS.x - _dock_label.size.x / 2.0, 2.0, SCREEN.x - _dock_label.size.x - 2.0),
			DOCK_POS.y - DOCK_VISIBLE_MAX * DOCK_STEP - 12.0)
		_dock_label.visible = true
	elif _dock_label != null:
		_dock_label.visible = false


func _fail_order(box: Box) -> void:
	box.fail()
	_streak = 0
	GlobalGame.lives -= 1
	GlobalAudio.play_sfx("player_hurt")
	_gordon.hurt_flash()
	_shake_camera()
	GlobalFeel.rumble(0.5, 0.6, 0.2)
	_float_text("GAME_MISSED", box.position + Vector2(0, -30), Ui.COLOR_RED)
	_remove_box_later(box, 1.0)
	_refresh_hud()
	if GlobalGame.lives >= 0 and GlobalGame.lives < _hearts.size():
		Ui.pop(_hearts[GlobalGame.lives], 1.8, 0.4)
	if GlobalGame.lives <= 0:
		_game_over()


# Canon Rex tire le carton : il sort du canon, retombe sur les rouleaux et
# roule (vitesse dans _box_speed)
func _launch_box(box: Box) -> void:
	var muzzle := _canon.muzzle() - _boxes_layer.global_position
	box.position = Vector2(muzzle.x, BOX_Y)
	_boxes_layer.add_child(box)
	_box_speed[box] = LAUNCH_SPEED
	_canon.fire()
	# il sort au cadre du tir, puis petit saut jusqu'aux rouleaux
	box.visible = false
	box.position.y = BOX_Y - 9.0
	box.scale = Vector2(0.6, 0.6)
	var tween := box.create_tween()
	tween.tween_callback(box.show).set_delay(CanonRex.SHOT_DELAY)
	tween.set_parallel()
	tween.tween_property(box, "position:y", BOX_Y, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(box, "scale", Vector2.ONE, 0.15)


func _remove_box_later(box: Box, delay: float) -> void:
	await _wait(delay)
	_boxes.erase(box)
	_box_speed.erase(box)
	box.leave()


# --- stages du cycle -----------------------------------------------------------------

## Fin du stage de remplissage : les cartons pas complets sont perdus (sans
## coeur en moins), les produits au sol sont balayes, puis le bilan s'affiche
func _end_fill_stage() -> void:
	_playing = false
	_announce_queue.clear()
	if _tip:
		_tip.visible = false
	_gordon.frozen = true
	_stage = Stage.SUMMARY
	_stage_time = 0.0
	_update_stage_timer()
	var lost := 0
	for box in _boxes.duplicate():
		if box.state == Box.State.WAITING:
			lost += 1
			box.fail()
			_remove_box_later(box, 0.6)
	for item in _floor_items.duplicate():
		item.expire()
	_floor_items.clear()
	# Gordon repose ce qu'il porte (les produits retournent sur une etagere
	# compatible, sinon au sol) et les bonus au sol disparaissent : le chargement
	# se fait les mains libres
	for product in _gordon.carried_list.duplicate():
		_gordon.carried = product
		var target: Shelf = null
		for shelf in _shelves:
			if shelf.broken:
				continue
			if shelf.get_slot_for(product) != -1:
				target = shelf
				break
		if target != null:
			_put_on_shelf(target, target.get_slot_for(product))
		else:
			_gordon.drop()
			_spawn_floor_item(product, _gordon.position)
	_gordon.backpack_time = 0.0
	_gordon.carry_capacity = _gordon.base_capacity
	# Les bonus s'arretent avec le stage : aucun compteur fige derriere le bilan
	_gordon.boost_time = 0.0
	_rush_time = 0.0
	_clock_time = 0.0
	_update_bonus_hud()
	for powerup in _powerups.duplicate():
		_powerups.erase(powerup)
		powerup.queue_free()
	_clear_stage_entities()
	_drop_coins()
	var notes: Array[String] = []
	if GlobalGame.day_mode == "inspection" and _inspection_fines == 0:
		GlobalGame.stage_bonus += GlobalGame.INSPECTION_BONUS
		notes.append(tr("INSPECTION_CLEAN") % GlobalGame.INSPECTION_BONUS)
	_pay_stage_bonus()
	_show_summary("SUMMARY_TITLE_1", _summary_rows(1, lost), _after_fill_summary, notes)


## Le bonus du stage rejoint le CA livre (et le score), une seule fois
func _pay_stage_bonus() -> void:
	if GlobalGame.stage_bonus_paid:
		return
	GlobalGame.stage_bonus_paid = true
	GlobalGame.ca_delivered += GlobalGame.stage_bonus
	GlobalGame.score = GlobalGame.ca_delivered
	_refresh_hud()


## Fin de stage : les vivants (T-Rex de reassort ou de bonus, mouton) et les
## flaques quittent l'entrepot, les armoires gardees pour un reassort en
## route sont liberees (le T-Rex libere n'appellera plus ses callbacks)
func _clear_stage_entities() -> void:
	for child in _world.get_children():
		if child is TRex or child is Sheep:
			child.queue_free()
	_sheep = null
	_flock.clear()
	for puddle in _puddles:
		puddle.queue_free()
	_puddles = []
	_gordon.slippery = false
	_gordon.icy = false
	_restocking = {}
	for shelf in _shelves:
		shelf.incoming = ""


## Lignes du bilan : le CA en entonnoir (commandes -> colis -> camions)
## et les cartons perdus pendant le stage
func _summary_rows(step: int, lost := 0) -> Array:
	var rows: Array = [["SUMMARY_CA_ORDERS", GlobalGame.ca_orders], ["SUMMARY_CA_BOXED", GlobalGame.ca_boxed]]
	if step >= 2:
		rows.append(["SUMMARY_CA_TRUCKED", GlobalGame.ca_trucked])
	if step == 1 and GlobalGame.stage_bonus > 0:
		rows.append(["SUMMARY_BONUS", GlobalGame.stage_bonus])
	if lost > 0:
		rows.append(["SUMMARY_LOST_BOXES", lost])
	return rows


func _show_summary(title_key: String, rows: Array, on_confirm: Callable, notes: Array[String] = []) -> void:
	var summary := StageSummary.new(title_key, rows)
	summary.notes.assign(notes)
	summary.confirmed.connect(on_confirm)
	add_child(summary)
	summary.open()


## Passation vers le step 2 : quai vide, le bilan s'affiche directement
## (rien a charger) ; sinon on compose d'abord sa flotte (6 emplacements)
func _after_fill_summary() -> void:
	if _dock.is_empty():
		GlobalGame.ca_trucked = 0
		_show_summary("SUMMARY_TITLE_2", _summary_rows(2, 0), _end_cycle, [tr("DOCK_SAME_LEVEL")])
		return
	var picker := FleetPicker.new()
	picker.box_count = _dock.size()
	picker.confirmed.connect(_on_fleet_chosen)
	add_child(picker)
	picker.open()


## Flotte confirmee : les colis du quai sont transferes a GlobalGame
## (detaches de la scene), puis la main passe a LoadingDock
func _on_fleet_chosen(fleet: Array[String]) -> void:
	GlobalGame.fleet = fleet
	GlobalGame.dock_boxes = _dock.duplicate()
	for box in _dock:
		box.get_parent().remove_child(box)
	_dock = []
	_refresh_dock()
	# En mode test, pas de changement de scene : les tests verifient la passation
	if GlobalGame.test_mode:
		return
	GlobalTransition.change_scene("res://src/Levels/LoadingDock.tscn")


## Quai vide (sinon la passation se fait vers LoadingDock) : rien a livrer,
## le niveau ne monte pas et l'entrepot repart d'une scene neuve
func _end_cycle() -> void:
	if GlobalGame.test_mode:
		return
	GlobalTransition.change_scene("res://src/Levels/Warehouse.tscn")


# Nouveau produit : son armoire reservee s'ouvre et se remplit
func _introduce_product(product: String) -> void:
	await _wait(1.2)
	if !_playing:
		return
	_open_reserved(product, "GAME_NEW_PRODUCT")
	GlobalAudio.play_sfx("pickup_life", 0.0, -4.0, 1.2)


# Ouvre et remplit l'armoire reservee au produit, si elle est encore vide
func _open_reserved(product: String, text := "") -> void:
	for shelf in _shelves:
		if shelf.reserved == product and shelf.count_of(product) == 0:
			shelf.set_open(true)
			_fill_reserved(shelf, text)


func _game_over() -> void:
	_playing = false
	_announce_queue.clear()
	if _tip:
		_tip.visible = false
	_gordon.frozen = true
	_gordon.slippery = false
	GlobalAudio.play_jingle("game_over")
	# Fin de partie : pas d'attente derriere les autres bannieres
	_banner_queue.clear()
	_show_banner("GAME_OVER", "", Ui.COLOR_RED, 24)
	GlobalGame.rescue_sale()
	_drop_coins()
	GlobalGame.save_score()
	await _wait(2.0)
	if GlobalGame.test_mode:
		return
	GlobalTransition.change_scene("res://src/UI/Screens/GameOver.tscn")


# --- feedbacks --------------------------------------------------------------------

# Aide des touches synchronisee avec GlobalInput.hint_text() (BUG-08) ;
# parametre optionnel car connecte a GlobalInput.device_changed(device)
func _refresh_hint(_device := -1) -> void:
	var text := GlobalInput.hint_text()
	if text != _hint.text:
		_hint.text = text


func _refresh_hud() -> void:
	_score_label.text = str(GlobalGame.score)
	_level_label.text = str(_level)
	_shipped_label.text = str(GlobalGame.shipped)
	_refresh_boxed()
	_refresh_combo()
	for i in _hearts.size():
		_hearts[i].texture = _heart_full if i < GlobalGame.lives else _heart_empty
	# Un seul coeur : la musique s'emballe
	var danger := GlobalGame.lives == 1
	if danger != _danger:
		_danger = danger
		GlobalAudio.set_music_tempo(DANGER_TEMPO if danger else 1.0)


# Chiffre emballe du cycle, bonus compris
func _boxed_total() -> int:
	return GlobalGame.ca_boxed + GlobalGame.stage_bonus


# Le compteur n'inclut pas l'argent des pieces encore en vol
func _refresh_boxed() -> void:
	_boxed_label.text = tr("GAME_BOXED") % (_boxed_total() - _coins_pending)


# 3 a 5 pieces volent du carton au compteur, qui monte a leur arrivee
func _fly_coins(amount: int, from: Vector2) -> void:
	if amount <= 0:
		return
	var count := clampi(3 + int(amount / 50.0), 3, 5)
	_coins_pending += amount
	var target := _boxed_label.global_position + _boxed_label.size / 2.0
	for i in count:
		@warning_ignore("integer_division")
		var share := amount / count + (1 if i < amount % count else 0)
		var coin := Coin.new()
		_coins_layer.add_child(coin)
		coin.position = from
		coin.fly(target, 0.06 * i, _on_coin_arrived.bind(share, 1.0 + COIN_PITCH_STEP * i))


func _on_coin_arrived(share: int, pitch: float) -> void:
	_coins_pending = maxi(0, _coins_pending - share)
	GlobalAudio.play_sfx("coin", 0.0, -8.0, pitch)
	_refresh_boxed()
	Ui.pop(_boxed_label, 1.2, 0.15)


# Fin de stage : les pieces en vol disparaissent, le compteur est complet
func _drop_coins() -> void:
	for coin in _coins_layer.get_children():
		coin.queue_free()
	_coins_pending = 0
	_refresh_boxed()


# Gros "X2" sous le compteur de colis et lampes du tapis au facteur maximal
func _refresh_combo() -> void:
	var factor := GlobalGame.combo_factor(_streak)
	_combo_label.visible = factor > 1.0
	_belt_lamps.visible = factor >= 3.0
	if factor != _shown_factor:
		_shown_factor = factor
		_combo_label.text = "X%s" % String.num(factor, 0 if factor == floorf(factor) else 1)
		if factor > 1.0:
			Ui.pop(_combo_label, 1.6, 0.3)


func _float_text(text: String, pos: Vector2, color: Color) -> Tween:
	var l := Ui.label(text, 8, color)
	l.add_theme_color_override("font_shadow_color", Ui.COLOR_DARK)
	l.z_index = 30
	add_child(l)
	l.reset_size()
	# reste dans l'ecran meme pres des bords
	l.position = Vector2(clampf(pos.x - l.size.x / 2, 2.0, SCREEN.x - l.size.x - 2.0), pos.y)
	var tween := l.create_tween()
	tween.tween_property(l, "position:y", pos.y - 14, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(l, "modulate:a", 0.0, 0.3).set_delay(0.5)
	tween.tween_callback(l.queue_free)
	return tween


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


func _shake_camera(strength := 3.0) -> void:
	if !GlobalFeel.shake_allowed():
		return
	var tween := create_tween()
	for i in 6:
		tween.tween_property(_camera, "offset", Vector2(randf_range(-strength, strength), randf_range(-strength, strength) * 0.7), 0.04)
	tween.tween_property(_camera, "offset", Vector2.ZERO, 0.04)


# --- bonus au sol ---------------------------------------------------------------------

# Case libre du sol : loin des etageres, du tapis et de Gordon
func _random_floor_spot(margin := 14.0) -> Vector2:
	var pos := Vector2.ZERO
	for attempt in 30:
		# pas de bonus sous la pile du quai (x 452-478)
		pos = Vector2(randf_range(24.0, 440.0), randf_range(WALL_H + 22.0, BOX_REACH_Y - 6.0))
		var ok := pos.distance_to(_gordon.position) > 48.0
		for shelf in _shelves:
			var rect := Rect2(shelf.position + Vector2(-Shelf.SIZE.x / 2, -26), Vector2(Shelf.SIZE.x, 30)).grow(margin)
			if rect.has_point(pos):
				ok = false
		# BUG-06 : pas de bonus sous un mouton (le mouton de l'evenement pipi
		# n'est pas dans _sheep : on iterate tous les Sheep de _world) ni dans
		# une flaque ; le fallback apres 30 tentatives reste le dernier tirage
		for child in _world.get_children():
			if child is Sheep and pos.distance_to((child as Sheep).position) < POWERUP_SHEEP_AVOID:
				ok = false
		for puddle in _puddles:
			if puddle.contains(pos) or pos.distance_to(puddle.position) < POWERUP_PUDDLE_AVOID:
				ok = false
		if ok:
			return pos
	return pos


func _update_powerups(delta: float) -> void:
	_powerup_timer -= delta
	if _powerup_timer <= 0.0:
		_powerup_timer = randf_range(GlobalGame.POWERUP_INTERVAL.x, GlobalGame.POWERUP_INTERVAL.y)
		var kind := GlobalGame.roll_powerup(GlobalGame.lives)
		if kind in GlobalGame.TREX_POWERUPS:
			_spawn_trex(kind)
		elif kind != "":
			_spawn_powerup(kind, _random_floor_spot())

	for powerup in _powerups.duplicate():
		if powerup.position.distance_to(_gordon.position) < POWERUP_REACH:
			_collect_powerup(powerup)


func _spawn_powerup(kind: String, pos: Vector2) -> void:
	var powerup := PowerUp.create(kind)
	powerup.position = pos
	powerup.expired.connect(func(): _powerups.erase(powerup))
	_world.add_child(powerup)
	_powerups.append(powerup)
	GlobalAudio.play_sfx("ui_select", 0.0, -4.0, 1.3)


# Le T-Rex traverse une allee avec son chariot ; un objet en tombe
func _spawn_trex(kind: String) -> void:
	var trex := TRex.create()
	trex.kind = kind
	trex.direction = 1.0 if randf() < 0.5 else -1.0
	var lane: float = GlobalGame.TREX_LANES.pick_random()
	trex.position = Vector2(-60.0 if trex.direction > 0.0 else SCREEN.x + 60.0, lane)
	trex.drop_x = randf_range(80.0, SCREEN.x - 120.0) if trex.direction > 0.0 else randf_range(120.0, SCREEN.x - 80.0)
	trex.floor_clamp = _clamp_to_floor
	trex.dropped.connect(func(k: String, pos: Vector2):
		if _playing:
			_spawn_powerup(k, pos))
	_world.add_child(trex)


func _collect_powerup(powerup: PowerUp) -> void:
	_powerups.erase(powerup)
	var pos := powerup.position + Vector2(0, -28)
	# BUG-05 : un coeur ramasse a vies pleines est converti en points et
	# affiche "+N" a la place du texte POWERUP_HEART
	var heart_as_points := false
	match powerup.kind:
		"coffee":
			var factor := Upgrades.STRONG_COFFEE_TIME if GlobalGame.has_upgrade("strong_coffee") else 1.0
			_gordon.boost(GlobalGame.COFFEE_TIME * factor)
		"clock":
			_clock_time = GlobalGame.CLOCK_TIME
		"backpack":
			_gordon.equip_backpack(GlobalGame.BACKPACK_TIME)
		"heart":
			if GlobalGame.lives >= GlobalGame.START_LIVES:
				# Le bonus est converti en CA, module par la difficulte
				# (scale_points)
				var bonus := GlobalGame.scale_points(GlobalGame.HEART_BONUS_POINTS)
				GlobalGame.ca_delivered += bonus
				GlobalGame.score = GlobalGame.ca_delivered
				Ui.rising_text(self, "+%d" % bonus, pos, Ui.COLOR_GOLD)
				heart_as_points = true
			else:
				GlobalGame.lives += 1
				Ui.pop(_hearts[GlobalGame.lives - 1], 1.8, 0.4)
			_refresh_hud()
	powerup.collect()
	if !heart_as_points:
		_float_text("POWERUP_" + powerup.kind.to_upper(), pos, Ui.COLOR_GOLD)
	Ui.confetti(self, pos, 10)
	GlobalAudio.play_sfx("pickup_life", 0.0, -2.0, 1.25)


# Bonus actifs et temps restant, sous les coeurs
func _update_bonus_hud() -> void:
	var parts := []
	if _gordon.boost_time > 0.0:
		parts.append("%s %d" % [tr("POWERUP_COFFEE"), ceili(_gordon.boost_time)])
	if _gordon.backpack_time > 0.0:
		parts.append("%s %d" % [tr("POWERUP_BACKPACK"), ceili(_gordon.backpack_time)])
	if _clock_time > 0.0:
		parts.append("%s %d" % [tr("POWERUP_CLOCK"), ceili(_clock_time)])
	if _rush_time > 0.0:
		parts.append("%s %d" % [tr("EVENT_RUSH_SHORT"), ceili(_rush_time)])
	_bonus_label.text = "\n".join(parts)


# Carton en attente dont le minuteur a demarre et qu'il reste le moins de
# temps : c'est lui qui joue le tic sonore (BUG-11) et qui pilote les indices
func _most_urgent_box() -> Box:
	var urgent: Box = null
	for box in _boxes:
		if box.state == Box.State.WAITING and box.started and (urgent == null or box.time_left < urgent.time_left):
			urgent = box
	return urgent


# Difficulte facile : les armoires qui portent un produit du carton le plus
# urgent sont teintees
func _update_shelf_hints() -> void:
	var wanted := []
	if GlobalGame.difficulty == GlobalGame.Difficulty.EASY:
		var urgent := _most_urgent_box()
		if urgent:
			for item in urgent.items:
				if !(item in urgent.inserted):
					wanted.append(item)
	for shelf in _shelves:
		shelf.set_hint(!shelf.broken and shelf.get_stocked() in wanted)


# --- evenements d'entrepot ------------------------------------------------------------

func _update_events(delta: float) -> void:
	# Flaques : Gordon glisse tant qu'il a les pieds dedans
	var slippery := false
	for puddle in _puddles:
		if puddle.contains(_gordon.position):
			slippery = true
	_gordon.slippery = slippery

	if _level < GlobalGame.EVENT_LEVEL and _first_sheep_sent:
		return
	_event_timer -= delta
	if _event_timer > 0.0:
		return
	_event_timer = randf_range(GlobalGame.EVENT_INTERVAL.x, GlobalGame.EVENT_INTERVAL.y)
	if _level < GlobalGame.EVENT_LEVEL:
		_first_sheep_sent = true
		_start_event("sheep")
		return
	_start_event(GlobalGame.roll_event(_level))


func _start_event(event: String) -> void:
	match event:
		"puddle":
			# le mouton vient faire pipi dans une allee : la flaque glisse
			var sheep := Sheep.create()
			sheep.pee_mode = true
			sheep.target = _sheep_spot()
			sheep.position = Vector2(-20.0 if sheep.target.x < SCREEN.x / 2.0 else SCREEN.x + 20.0, sheep.target.y)
			sheep.gordon = _gordon
			sheep.corridors = ShelfLayouts.corridors_for(_shelves)
			sheep.peed.connect(_spawn_puddle)
			_world.add_child(sheep)
		"sheep":
			if is_instance_valid(_sheep):
				_start_event("puddle")
				return
			_spawn_sheep()
		"broken_shelf":
			var candidates := _shelves.filter(func(s: Shelf): return !s.broken)
			if candidates.is_empty():
				return
			var shelf: Shelf = candidates.pick_random()
			shelf.set_broken(true)
			_repair_later(shelf)
			# son stock est inutilisable : s'il etait le dernier, on en rapporte
			var held := shelf.get_stocked()
			if held != "":
				_check_restock(held)
		"rush":
			_rush_time = GlobalGame.RUSH_TIME
		"double":
			# pas la place pour deux cartons : pas d'annonce, on reessaie bientot
			if GlobalGame.BELT_SLOTS - _boxes.size() < 2:
				_event_timer = 5.0
				return
			for i in 2:
				if _boxes.size() < GlobalGame.BELT_SLOTS:
					_spawn_order()
	GlobalAudio.play_sfx("pause", 0.0, 0.0, 0.8)
	_banner("EVENT_" + event.to_upper(), "EVENT_" + event.to_upper() + "_SUB", Ui.COLOR_RED, 16)


func _spawn_puddle(pos: Vector2) -> void:
	var puddle := Puddle.create()
	puddle.position = pos
	puddle.finished.connect(func(): _puddles.erase(puddle))
	_floor_layer.add_child(puddle)
	_puddles.append(puddle)


# Le mouton entre par le cote le plus proche de sa place, le long de l'allee
# (2 moutons avec la carte BERGER)
func _spawn_sheep() -> void:
	for i in (Upgrades.SHEPHERD_SHEEP if GlobalGame.has_upgrade("shepherd") else 1):
		var sheep := Sheep.create()
		sheep.target = _sheep_spot()
		var from_left := sheep.target.x < SCREEN.x / 2.0
		sheep.position = Vector2(-20.0 if from_left else SCREEN.x + 20.0, sheep.target.y)
		sheep.gordon = _gordon
		sheep.corridors = ShelfLayouts.corridors_for(_shelves)
		sheep.spot_provider = _sheep_spot
		sheep.finished.connect(_on_sheep_gone.bind(sheep))
		_world.add_child(sheep)
		_flock.append(sheep)
		_sheep = sheep
	GlobalAudio.play_sfx("bleat", 0.08, -6.0, 1.1)


func _on_sheep_gone(sheep: Sheep) -> void:
	_flock.erase(sheep)
	if _sheep == sheep:
		_sheep = null if _flock.is_empty() else _flock[0]


## Carte BERGER : points quand Gordon a contourne de pres un mouton endormi (il
## entre dans son voisinage puis en ressort), une fois par mouton
func _update_shepherd() -> void:
	if !GlobalGame.has_upgrade("shepherd"):
		return
	for sheep in _flock:
		if !is_instance_valid(sheep) or sheep.has_meta("herded"):
			continue
		var close := sheep.position.distance_to(_gordon.position) < Upgrades.SHEPHERD_RADIUS
		if close and sheep.is_blocking():
			sheep.set_meta("near", true)
		elif !close and sheep.has_meta("near"):
			sheep.set_meta("herded", true)
			var points := GlobalGame.scale_points(Upgrades.SHEPHERD_POINTS)
			GlobalGame.stage_bonus += points
			Ui.rising_text(self, "+%d" % points, sheep.position + Vector2(0, -24), Ui.COLOR_GREEN, 8)
			_refresh_boxed()


# Une place au milieu d'une allee (entre les rangees ou au bord du tapis),
# loin de Gordon, des flaques et des bonus
func _sheep_spot() -> Vector2:
	var pos := Vector2.ZERO
	for attempt in 30:
		var y := randf_range(GlobalGame.SHEEP_AISLE_Y.x, GlobalGame.SHEEP_AISLE_Y.y) if randf() < 0.5 else GlobalGame.SHEEP_BELT_Y
		pos = Vector2(randf_range(60.0, SCREEN.x - 60.0), roundf(y))
		var ok := pos.distance_to(_gordon.position) > 50.0
		# nouveau somme : vraiment ailleurs
		for other in _flock:
			if is_instance_valid(other):
				ok = ok and pos.distance_to(other.target) > 90.0
		for puddle in _puddles:
			ok = ok and pos.distance_to(puddle.position) > 30.0
		for powerup in _powerups:
			ok = ok and pos.distance_to(powerup.position) > 24.0
		if ok:
			return pos
	return pos


func _repair_later(shelf: Shelf) -> void:
	await _wait(GlobalGame.BROKEN_SHELF_TIME)
	shelf.set_broken(false)
	if _playing:
		_float_text("GAME_SHELF_REPAIRED", shelf.position + Vector2(0, -58), Ui.COLOR_GREEN)
