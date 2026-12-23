extends TestCase

## Quai de chargement (step 2, scene LoadingDock) : file FIFO des colis
## transferes par l'entrepot, prise de la tete de file, chargement a la main
## ou au transpalette, depart des vehicules pleins, mini-carte, bilan et
## minuteur. La scene reelle est instanciee ; _process est coupe et les
## tests appellent _update_load / _interact a la main.

var dock: Node2D
var gordon: Gordon


func after_each() -> void:
	if dock != null and is_instance_valid(dock):
		dock.queue_free()
		await frames(2)
	dock = null
	gordon = null
	GlobalGame.test_mode = false
	# Colis transferes pas encore consommes : detaches de la scene, a liberer
	for box in GlobalGame.dock_boxes:
		if is_instance_valid(box):
			box.free()
	GlobalGame.dock_boxes = []


# --- aides ---------------------------------------------------------------------

## Instancie LoadingDock avec une flotte imposee et n colis transferes par
## l'entrepot (GlobalGame.dock_boxes). Attend la banniere de debut (0,6 s) et
## l'entree des vehicules (0,5 s), puis coupe _process : les tests pilotent
## _update_load et _interact a la main.
func _make_dock(fleet: Array[String], n_boxes: int) -> Node2D:
	GlobalGame.test_mode = true
	GlobalGame.reset_game()
	GlobalGame.fleet = fleet
	for i in n_boxes:
		var box := Box.create()
		box.setup(["camera"], i + 1)
		GlobalGame.dock_boxes.append(box)
	dock = load("res://src/Levels/LoadingDock.tscn").instantiate()
	add_child(dock)
	await frames(2)
	# ship() n'est possible qu'une fois le colis dans l'arbre (noeuds @onready)
	for box in dock._dock:
		box.ship()
	await get_tree().create_timer(1.3).timeout
	dock.set_process(false)
	gordon = dock._gordon
	return dock


func _last_summary() -> StageSummary:
	var summaries := dock.get_children().filter(func(n): return n is StageSummary and !n._closed)
	return null if summaries.is_empty() else summaries[-1]


## Gordon devant le colis de tete, il le prend (retourne le colis pris)
func _take_head() -> Box:
	var head: Box = dock._dock[0]
	gordon.position = head.position + Vector2(10, 0)
	dock._interact()
	return head


# --- file de colis (rack de gauche) ----------------------------------------------------

func test_the_queue_is_built_from_the_transferred_dock_boxes() -> void:
	await _make_dock(["car"], 3)
	assert_eq(dock._dock.size(), 3)
	assert_true(GlobalGame.dock_boxes.is_empty(), "la passation a vide GlobalGame.dock_boxes")
	var head: Box = dock._dock[0]
	assert_almost(head.position.x, dock.RACK_X, 0.001)
	assert_almost(head.position.y, dock.HEAD_Y, 0.001, "tete de file en bas du rack")
	assert_almost(dock._dock[1].position.y, dock.HEAD_Y - dock.RACK_STEP, 0.001, "les suivants s'empilent vers le haut")


func test_only_the_head_box_can_be_taken() -> void:
	await _make_dock(["car"], 3)
	var head: Box = dock._dock[0]
	var second: Box = dock._dock[1]
	var taken := _take_head()
	assert_eq(taken, head)
	assert_eq(dock._carried_box, head)
	assert_eq(dock._dock.size(), 2)
	assert_eq(dock._dock[0], second, "la file est descendue d'un cran")


func test_a_box_that_is_not_at_the_head_cannot_be_taken() -> void:
	await _make_dock(["car"], 3)
	# Gordon pres du 2e colis mais hors de portee de la tete de file
	gordon.position = Vector2(dock.RACK_X + 25, dock.HEAD_Y - dock.RACK_STEP)
	dock._interact()
	assert_null(dock._carried_box, "seul le colis de tete est prenable")
	assert_eq(dock._dock.size(), 3)


# --- chargement des vehicules ----------------------------------------------------------

func test_a_carried_box_goes_into_a_parked_vehicle_by_hand() -> void:
	await _make_dock(["car"], 1)
	var vehicle: Vehicle = dock._parked[0]
	var head := _take_head()
	assert_eq(dock._carried_box, head)
	# Cote sud du vehicule gare (VEHICLE_REACH)
	gordon.position = vehicle.position + Vector2(0, 20)
	dock._update_carried_box()
	dock._interact()
	assert_eq(vehicle.loaded.size(), 1)
	assert_eq(vehicle.loaded[0], head)
	assert_null(dock._carried_box)
	assert_null(dock._minimap.carried)


func test_a_full_vehicle_departs_and_its_ca_is_trucked() -> void:
	await _make_dock(["scooter"], 2)
	var scooter: Vehicle = dock._parked[0]
	_take_head()
	var ca: int = dock._carried_box.ca
	var address: Vector2 = dock._carried_box.address
	gordon.position = scooter.position + Vector2(0, 20)
	dock._interact()
	assert_false(scooter in dock._parked, "le scooter plein quitte la colonne")
	assert_eq(GlobalGame.ca_trucked, ca)
	assert_eq(GlobalGame.delivery_fleet.size(), 1)
	assert_eq(GlobalGame.delivery_fleet[0].kind, "scooter")
	assert_eq(GlobalGame.delivery_fleet[0].boxes.size(), 1)
	assert_eq(GlobalGame.delivery_fleet[0].boxes[0].ca, ca)
	assert_eq(GlobalGame.delivery_fleet[0].boxes[0].address, address, "l'adresse du client part en ville")
	# Sortie animee vers la droite (pivot + profil) puis liberation du noeud
	await get_tree().create_timer(1.2).timeout
	assert_false(is_instance_valid(scooter), "le vehicule parti est libere")


func test_the_next_vehicle_of_the_fleet_takes_the_column_head_after_a_departure() -> void:
	await _make_dock(["scooter", "car"], 2)
	var scooter: Vehicle = dock._parked[0]
	assert_eq(scooter.kind, "scooter")
	_take_head()
	gordon.position = scooter.position + Vector2(0, 20)
	dock._interact()
	# Le scooter est parti : la voiture prend la tete de colonne (garee des
	# le debut si la colonne le permet, sinon entree apres le depart)
	assert_eq(dock._parked.size(), 1)
	var car: Vehicle = dock._parked[0]
	assert_eq(car.kind, "car")
	assert_almost(dock._grounds[car], dock.COL_TOP + dock._vehicle_height("car"), 0.001, "repositionnee en haut de la colonne")


# --- transpalette -----------------------------------------------------------------------

func test_the_pallet_jack_carries_three_boxes_then_unloads_into_a_vehicle() -> void:
	await _make_dock(["truck_med"], 3)
	var truck: Vehicle = dock._parked[0]
	for i in 3:
		_take_head()
		gordon.position = dock._pallet.position + Vector2(0, 16)
		dock._interact()
	assert_eq(dock._pallet.boxes.size(), 3, "3 colis sur les fourches")
	assert_true(dock._dock.is_empty())
	# Transpalette pousse a cote du camion (PALLET_TO_VEHICLE), Gordon devant
	dock._pallet.position = truck.position + Vector2(0, 30)
	gordon.position = truck.position + Vector2(0, 20)
	dock._interact()
	assert_eq(truck.loaded.size(), 3)
	assert_eq(truck.ca_loaded(), 90)
	assert_true(dock._pallet.is_empty())


# --- mini-carte -------------------------------------------------------------------------

func test_the_minimap_reveals_the_address_only_while_carrying() -> void:
	await _make_dock(["car"], 2)
	assert_true(dock._minimap.boxes.is_empty(), "la file n'apparait pas : on joue sur la memoire")
	assert_null(dock._minimap.carried)
	var head := _take_head()
	assert_eq(dock._minimap.carried, head, "l'adresse du colis porte clignote en or")
	assert_true(dock._minimap.boxes.is_empty())
	gordon.position = dock._pallet.position + Vector2(0, 16)
	dock._interact()
	assert_null(dock._minimap.carried, "depose : plus rien a la carte, le joueur memorise")


# --- fin de stage et minuteur -------------------------------------------------------------

func test_end_of_stage_loses_remaining_boxes_and_opens_the_step_2_summary() -> void:
	await _make_dock(["scooter"], 3)
	var scene_before := get_tree().current_scene
	var scooter: Vehicle = dock._parked[0]
	_take_head()
	var ca: int = dock._carried_box.ca
	gordon.position = scooter.position + Vector2(0, 20)
	dock._interact()
	assert_eq(GlobalGame.ca_trucked, ca, "le scooter plein est deja parti en ville")
	dock._end_load_stage()
	assert_false(dock._playing)
	assert_true(dock._dock.is_empty(), "les colis restants sont perdus")
	var summary := _last_summary()
	assert_true(summary != null, "le bilan du step 2 est ouvert")
	assert_eq(summary._title_key, "SUMMARY_TITLE_2")
	summary.confirm()
	# Le CA charge part en ville (step 3) : c'est City qui compte la livraison
	# et fait passer au niveau suivant
	assert_eq(GlobalGame.level, 1, "le niveau avance apres la livraison en ville")
	assert_eq(GlobalGame.ca_delivered, 0, "le CA n'est livre qu'en ville")
	assert_eq(GlobalGame.delivery_fleet.size(), 1, "le vehicule plein part en ville")
	await get_tree().create_timer(0.4).timeout
	assert_eq(get_tree().current_scene, scene_before, "test_mode : pas de changement de scene")
	assert_true(dock.is_inside_tree())


func test_the_stage_timer_counts_down() -> void:
	await _make_dock(["car"], 1)
	dock._stage_time = 10.0
	dock._update_load(1.0)
	assert_almost(dock._stage_time, 9.0)
