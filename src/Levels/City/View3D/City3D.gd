class_name City3D
extends Node3D

## Vue 3D de la ville : elle affiche, la simulation reste en 2D (City.gd).
## 1 unite 3D = 1 pixel du monde ; Vector2(x, y) devient Vector3(x, hauteur, y).

## Au-dela de ce saut en un tick, on teleporte sans interpoler
const TELEPORT := 40.0
# Colis lance : hauteur au sol et sommet de l'arc
const PARCEL_HEIGHT := 4.0
const PARCEL_ARC := 14.0

# Heures possibles : jour, fin d'apres-midi, nuit
const DAY_TINTS: Array[Color] = [Color(1.0, 1.0, 1.0), Color(1.0, 0.88, 0.74),
		Color(0.5, 0.54, 0.78)]
# Eclat des fenetres allumees a chacune de ces heures
const DAY_NIGHTS: Array[float] = [0.0, 0.0, 1.0]
# Heure des niveaux 1 a 4, puis on recommence : la nuit aux niveaux pairs
const LEVEL_HOURS: Array[int] = [0, 2, 1, 2]

var _city: City
var _actors: Array[ActorSprite3D] = []
var _markers: Array[CustomerMarker3D] = []
var _lights: TrafficLights3D
var _gordon: GordonSprite3D
# Fleche au-dessus du pare-chocs arriere : ou prendre un colis
var _rear_arrow: MeshInstance3D
# Colis lance du volant
var _parcel: MeshInstance3D
var _life: CityLife3D
var _props := CityProps.new()
var effects := CityEffects.new()
# Ville du niveau au chargement : le niveau monte avant le changement de scene
var _blocks := {}

@onready var camera: Camera3D = $Camera


func _ready() -> void:
	# Apres City : on lit les positions du tick en cours
	process_physics_priority = 100
	var level := GlobalGame.level
	_blocks = CityVariant.blocks(level)
	(($Ground as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial) \
			.set_shader_parameter("tex", CityVariant.ground(level))
	for mesh in CityMesh.build_buildings(level):
		$Buildings.add_child(mesh)
	_props.name = "Props"
	_props.data = _blocks
	add_child(_props)
	effects.name = "Effects"
	add_child(effects)


## Branche la vue sur la ville : vehicules, circulation, clients et feux
func setup(city: City) -> void:
	_city = city
	for vehicle in city._vehicles:
		var texture := CityVehicle.texture_of(vehicle.kind)
		var region := CityVehicle.region_of(vehicle.kind)
		_add_actor($Actors, ScooterSprite3D.new(vehicle, texture, region) if vehicle.kind == "scooter"
				else ActorSprite3D.new(vehicle, texture, region))
	var car_size := Vector2(CityVehicle.body_of("car").size)
	for i in city._traffic.size():
		var car := city._traffic[i]
		var texture: Texture2D = (car.get_child(0) as Sprite2D).texture
		# Hauteurs a peine differentes : deux voitures qui se croisent ne clignotent pas
		_add_actor($Actors, ActorSprite3D.new(car, texture, Rect2(Vector2.ZERO, car_size),
				ActorSprite3D.HEIGHT + 0.02 * (i + 1)))
	_add_parked_cars(car_size)
	for customer in city._customers:
		var marker := CustomerMarker3D.new(customer.marker)
		$Customers.add_child(marker)
		_markers.append(marker)
	_lights = TrafficLights3D.new()
	$Lights.add_child(_lights)
	_lights.setup(city)
	effects.setup(city)
	_life = CityLife3D.new(city._life, GlobalGame.level)
	_life.name = "Life"
	add_child(_life)
	_gordon = GordonSprite3D.new(city._gordon)
	_gordon.name = "Gordon"
	add_child(_gordon)
	_rear_arrow = MeshInstance3D.new()
	CustomerMarker3D.setup_arrow(_rear_arrow)
	_rear_arrow.name = "RearArrow"
	_rear_arrow.visible = false
	add_child(_rear_arrow)
	_parcel = MeshInstance3D.new()
	CustomerMarker3D.flat(_parcel, load(CustomerMarker3D.DIR + "carton.png"),
			Vector2.ONE * GordonSprite3D.CARTON_SIZE, PARCEL_HEIGHT)
	_parcel.name = "Parcel"
	_parcel.visible = false
	add_child(_parcel)
	apply_daylight(GlobalGame.level)
	sync()
	reset_physics_interpolation()


## Teinte le sol, les immeubles, le mobilier et les vehicules selon le niveau.
## Les feux et les clients gardent leurs couleurs.
func apply_daylight(level: int) -> void:
	var hour := LEVEL_HOURS[posmod(level - 1, LEVEL_HOURS.size())]
	var tint := DAY_TINTS[hour]
	(($Ground as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial) \
			.set_shader_parameter("tint", tint)
	for instance: MeshInstance3D in $Buildings.get_children():
		var material := instance.mesh.surface_get_material(0) as ShaderMaterial
		material.set_shader_parameter("tint", tint)
		# Les toits n'ont pas de fenetres
		if instance.name != &"Roofs":
			material.set_shader_parameter("night", DAY_NIGHTS[hour])
	_props.set_daylight(tint, DAY_NIGHTS[hour])
	effects.set_daylight(tint, DAY_NIGHTS[hour])
	if _life:
		_life.set_tint(tint)
	for actor in _actors:
		actor.set_tint(tint)
	if _gordon:
		_gordon.set_tint(tint)


## Voitures des parkings : immobiles, posees une fois
func _add_parked_cars(car_size: Vector2) -> void:
	var parent := Node3D.new()
	parent.name = "Parked"
	add_child(parent)
	for parked: Dictionary in _blocks["PARKED"]:
		var texture: Texture2D = load("res://src/Levels/City/traffic-%d.png" % parked["skin"])
		var actor := ActorSprite3D.new(null, texture, Rect2(Vector2.ZERO, car_size))
		_add_actor(parent, actor)
		actor.place(parked["pos"], 0.0)


func _add_actor(parent: Node, actor: ActorSprite3D) -> void:
	parent.add_child(actor)
	_actors.append(actor)


func _physics_process(delta: float) -> void:
	sync()
	# Arrestation ou choix du client : les effets se figent avec le reste
	if _city != null and !_city._busted and !_city._choosing:
		# A pied : ni fumee ni feux stop
		var throttle := 0.0 if _city._on_foot else Input.get_axis("move_down", "move_up")
		effects.step(delta, throttle, !_city._on_foot and Input.is_action_pressed("dash"))


## Recopie la simulation 2D : vehicules, circulation, clients, feux et camera
func sync() -> void:
	if _city == null:
		return
	for actor in _actors:
		var node := actor.source
		if node is CityVehicle:
			actor.follow((node as CityVehicle).heading + PI / 2)
			if actor is ScooterSprite3D:
				(actor as ScooterSprite3D).ride(!_city._on_foot)
		elif node != null:
			actor.follow(node.rotation)
	for marker in _markers:
		marker.sync(_city._time)
	_lights.sync()
	_gordon.sync(_city._on_foot)
	_sync_rear_arrow()
	_sync_parcel()
	_life.sync(_city._time)
	var view := _city._camera
	var before := camera.position
	look_at_ground(view.position + view.offset, view.zoom.x)
	if camera.position.distance_to(before) > TELEPORT:
		camera.reset_physics_interpolation()


## Visible a pied, les mains vides, tant qu'il reste des colis ; au-dessus du
## scooter couche tant qu'il faut le reprendre
func _sync_rear_arrow() -> void:
	# Avant le depart, aucun vehicule n'est conduit
	var vehicle: CityVehicle = _city._vehicles[_city._current] if _city._on_foot else null
	var shown := vehicle != null and (vehicle.fallen
			or (!_city._gordon.carrying and !vehicle.boxes.is_empty()))
	var appeared := shown and !_rear_arrow.visible
	_rear_arrow.visible = shown
	if !shown:
		return
	var rear: Vector2 = vehicle.position if vehicle.fallen else _city._rear_point()
	_rear_arrow.position = Vector3(rear.x, CustomerMarker3D.bounce(_city._time),
			rear.y + CustomerMarker3D.ARROW_OFFSET)
	if appeared:
		_rear_arrow.reset_physics_interpolation()


## En arc pendant le vol (plus haut et decale vers le nord), puis au sol
func _sync_parcel() -> void:
	var shown := !_city._flight.is_empty()
	var appeared := shown and !_parcel.visible
	_parcel.visible = shown
	if !shown:
		return
	var t := minf(float(_city._flight.time) / City.THROW_TIME, 1.0)
	var at: Vector2 = (_city._flight.from as Vector2).lerp(_city._flight.to, t)
	var lift := sin(PI * t) * PARCEL_ARC
	_parcel.position = Vector3(at.x, PARCEL_HEIGHT + lift, at.y - lift)
	if appeared:
		_parcel.reset_physics_interpolation()


## Hauteur d'ou le sol est vu a l'echelle du zoom 2D (fov vertical en degres)
static func camera_height(zoom: float, fov: float) -> float:
	return City.VIEW.y / 2.0 / zoom / tan(deg_to_rad(fov) / 2.0)


## Vise un point du monde, a la verticale
func look_at_ground(focus: Vector2, zoom: float) -> void:
	camera.position = Vector3(focus.x, camera_height(zoom, camera.fov), focus.y)
