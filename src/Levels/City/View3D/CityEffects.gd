class_name CityEffects
extends Node3D

## Effets du vehicule conduit dans la ville 3D : traces de pneus, fumee, debris,
## feux stop et phares. Affichage seul. Les reserves sont fixes (MultiMesh) :
## aucun noeud n'est cree en roulant.

const SKID_MAX := 200
const PUFF_MAX := 24
const DEBRIS_PER_CRASH := 8
const DEBRIS_MAX := 24

const SKID_SLIP := 0.25
const SKID_HANDBRAKE_SPEED := 40.0
# Un segment tous les 4 px : la reserve couvre environ 400 px de derapage
const SKID_STEP := 4.0
const SKID_WIDTH := 2.0
const SKID_HEIGHT := 0.2
const SKID_COLOR := Color(0.04, 0.04, 0.07, 0.6)

const PUFF_SIZE := 3.0
const PUFF_LIFE := 0.5
const PUFF_PERIOD := 0.12
const PUFF_HEIGHT := 3.0
const PUFF_COLOR := Color(0.72, 0.72, 0.75, 0.7)
# Fumee du capot : sous ces seuils de vie, [periode, taille, couleur]
const WORN_HEALTH := 50.0
const BAD_HEALTH := 25.0
const WORN_SMOKE := [0.35, 3.0, Color(0.65, 0.65, 0.68, 0.75)]
const BAD_SMOKE := [0.15, 3.5, Color(0.33, 0.32, 0.34, 0.85)]
const WRECK_SMOKE := [0.08, 4.5, Color(0.08, 0.07, 0.08, 0.9)]
# En dessous, le vehicule est a l'arret : le prochain depart fume
const START_SPEED := 5.0

const DEBRIS_SIZE := 2.0
const DEBRIS_LIFE := 0.7
const DEBRIS_GRAVITY := 160.0
const DEBRIS_FLOOR := 0.4

const BRAKE_SIZE := 3.0
const BRAKE_COLOR := Color(1.0, 0.12, 0.1)
# Lumiere des deux phares, d'un seul tenant : longueur, largeur au nez et au
# bout en pixels de texture, puis paliers de fondu
const BEAM_LENGTH := 32
const BEAM_NEAR := 16
const BEAM_FAR := 28
const BEAM_STEPS := 8
const BEAM_HEIGHT := 0.25
const BEAM_COLOR := Color(1.0, 0.95, 0.7, 0.3)

var _city: City
var _skids: MultiMesh
var _skid_next := 0
var _skid_used := 0
# Position des deux roues arriere au dernier segment ; vide hors derapage
var _wheels := PackedVector2Array()
var _puffs: MultiMesh
var _debris: MultiMesh
# Particules vivantes, une case par instance : {pos, velocity, age}
var _puff_slots: Array[Dictionary] = []
var _debris_slots: Array[Dictionary] = []
var _puff_next := 0
var _debris_next := 0
var _puff_wait := 0.0
var _damage_wait := 0.0
var _stopped := true
var _random := RandomNumberGenerator.new()
var _puff_material: StandardMaterial3D
var _debris_material: StandardMaterial3D
# Feux accroches au vehicule conduit : interpoles comme son sprite
var _rig := Node3D.new()
var _brakes: Array[MeshInstance3D] = []
var _beams: Array[MeshInstance3D] = []
var _beam_material: StandardMaterial3D
var _night := 0.0
static var _body_colors := {}


func _ready() -> void:
	var still := Node3D.new()
	# Les instances recyclees ne doivent pas glisser d'une place a l'autre
	still.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(still)
	_skids = _pool(still, "Skids", SKID_MAX, _flat_material())
	_puff_material = _flat_material()
	_puffs = _pool(still, "Puffs", PUFF_MAX, _puff_material)
	_debris_material = _flat_material()
	_debris = _pool(still, "Debris", DEBRIS_MAX, _debris_material)
	_puff_slots.resize(PUFF_MAX)
	_debris_slots.resize(DEBRIS_MAX)

	_rig.name = "Rig"
	_rig.visible = false
	add_child(_rig)
	var square := PlaneMesh.new()
	square.size = Vector2.ONE * BRAKE_SIZE
	var red := _flat_material()
	red.vertex_color_use_as_albedo = false
	red.albedo_color = BRAKE_COLOR
	var beam := PlaneMesh.new()
	beam.size = Vector2(BEAM_FAR, BEAM_LENGTH)
	_beam_material = _flat_material()
	_beam_material.vertex_color_use_as_albedo = false
	_beam_material.albedo_texture = _beam_texture()
	for side in 2:
		_brakes.append(_add_quad(square, red))
	_beams.append(_add_quad(beam, _beam_material))
	clear()


func setup(city: City) -> void:
	_city = city
	city.vehicle_activated.connect(clear)
	city.crashed.connect(_on_crash)
	city.wrecked.connect(_on_wreck)


## Teinte de l'heure ; les phares ne s'allument qu'avec la nuit
func set_daylight(tint: Color, night: float) -> void:
	_night = night
	_puff_material.albedo_color = tint
	_debris_material.albedo_color = tint
	_beam_material.albedo_color = Color(1.0, 1.0, 1.0, night)
	for beam in _beams:
		beam.visible = night > 0.0


## Vehicule suivant : plus rien du precedent
func clear() -> void:
	for pool: MultiMesh in [_skids, _puffs, _debris]:
		for i in pool.instance_count:
			_hide(pool, i)
	_puff_slots.fill({})
	_debris_slots.fill({})
	_skid_next = 0
	_skid_used = 0
	_puff_next = 0
	_debris_next = 0
	_puff_wait = 0.0
	_damage_wait = 0.0
	_stopped = true
	_wheels.clear()
	_rig.visible = false


## Une image d'effets, avec les commandes du joueur
func step(delta: float, throttle: float, handbrake: bool) -> void:
	_age(_puffs, _puff_slots, delta, PUFF_LIFE, 0.0)
	_age(_debris, _debris_slots, delta, DEBRIS_LIFE, DEBRIS_GRAVITY)
	var vehicle := _driven()
	if vehicle == null:
		_wheels.clear()
		_rig.visible = false
		return
	var pace := absf(vehicle.speed)
	var locked := handbrake and pace > SKID_HANDBRAKE_SPEED
	_skid(vehicle, locked or (absf(vehicle.slip) > SKID_SLIP and pace > START_SPEED))
	_smoke(vehicle, delta, throttle, locked)
	_damage_smoke(vehicle, delta)
	var braking := pace > 1.0 and (handbrake or throttle * vehicle.speed < 0.0)
	_follow(vehicle, braking)


func skid_count() -> int:
	return _skid_used


func puff_count() -> int:
	return _puff_slots.reduce(func(n, p): return n + int(!p.is_empty()), 0)


func debris_count() -> int:
	return _debris_slots.reduce(func(n, p): return n + int(!p.is_empty()), 0)


func braking_shown() -> bool:
	return _rig.visible and _brakes[0].visible


## Couleur dominante de la carrosserie, hors traits sombres et vitres
static func body_color(kind: String) -> Color:
	if !_body_colors.has(kind):
		var image := CityVehicle.texture_of(kind).get_image()
		var body := CityVehicle.body_of(kind)
		var counts := {}
		var best := Color.GRAY
		var most := 0
		for y in range(body.position.y, body.end.y):
			for x in range(body.position.x, body.end.x):
				var pixel := image.get_pixel(x, y)
				if pixel.a <= 0.5 or pixel.v < 0.15:
					continue
				counts[pixel] = int(counts.get(pixel, 0)) + 1
				if counts[pixel] > most:
					most = counts[pixel]
					best = pixel
		_body_colors[kind] = best
	return _body_colors[kind]


func _driven() -> CityVehicle:
	if _city == null or !_city._started or _city._current < 0:
		return null
	return _city._vehicles[_city._current]


## Point du vehicule : ahead vers le nez, side vers la droite
static func _local(vehicle: CityVehicle, ahead: float, side: float) -> Vector2:
	var forward := Vector2.from_angle(vehicle.heading)
	return vehicle.position + forward * ahead + forward.orthogonal() * -side


func _skid(vehicle: CityVehicle, on: bool) -> void:
	if !on:
		_wheels.clear()
		return
	var back := 4.0 - vehicle.half_size.y
	var out := vehicle.half_size.x - 2.0
	var now := PackedVector2Array([_local(vehicle, back, -out), _local(vehicle, back, out)])
	if _wheels.is_empty():
		_wheels = now
		return
	if _wheels[0].distance_to(now[0]) < SKID_STEP and _wheels[1].distance_to(now[1]) < SKID_STEP:
		return
	for i in 2:
		var along := now[i] - _wheels[i]
		var middle := (now[i] + _wheels[i]) / 2.0
		var basis := Basis(Vector3.UP, -along.angle()) \
				* Basis.from_scale(Vector3(along.length() + 1.0, 1.0, SKID_WIDTH))
		_skids.set_instance_transform(_skid_next, Transform3D(basis, Vector3(middle.x, SKID_HEIGHT, middle.y)))
		_skids.set_instance_color(_skid_next, SKID_COLOR)
		_skid_next = (_skid_next + 1) % SKID_MAX
		_skid_used = mini(_skid_used + 1, SKID_MAX)
	_wheels = now


func _smoke(vehicle: CityVehicle, delta: float, throttle: float, locked: bool) -> void:
	var pace := absf(vehicle.speed)
	var count := 0
	if pace < START_SPEED:
		_stopped = true
	elif _stopped:
		_stopped = false
		if throttle != 0.0:
			count = 3
	_puff_wait -= delta
	if locked and _puff_wait <= 0.0:
		count = maxi(count, 2)
	if count == 0:
		return
	_puff_wait = PUFF_PERIOD
	var away := -Vector2.from_angle(vehicle.heading) * signf(vehicle.speed)
	for i in count:
		var at := _local(vehicle, -vehicle.half_size.y * signf(vehicle.speed),
				_random.randf_range(-vehicle.half_size.x, vehicle.half_size.x) * 0.8)
		var drift := away * _random.randf_range(6.0, 16.0)
		_add_puff(at, Vector3(drift.x, 4.0, drift.y), PUFF_COLOR, PUFF_SIZE)


## Fumee continue du capot d'un vehicule abime
func _damage_smoke(vehicle: CityVehicle, delta: float) -> void:
	_damage_wait -= delta
	if vehicle.health >= WORN_HEALTH or _damage_wait > 0.0:
		return
	var smoke: Array = WORN_SMOKE
	if vehicle.health <= 0.0:
		smoke = WRECK_SMOKE
	elif vehicle.health < BAD_HEALTH:
		smoke = BAD_SMOKE
	_damage_wait = smoke[0]
	var at := _local(vehicle, vehicle.half_size.y - 3.0,
			_random.randf_range(-vehicle.half_size.x, vehicle.half_size.x) * 0.4)
	_add_puff(at, Vector3(_random.randf_range(-6.0, 6.0), 8.0, _random.randf_range(-14.0, -6.0)),
			smoke[2], smoke[1])


func _add_puff(at: Vector2, velocity: Vector3, color: Color, size: float) -> void:
	_puff_slots[_puff_next] = {"pos": Vector3(at.x, PUFF_HEIGHT, at.y),
			"velocity": velocity, "age": 0.0, "color": color, "size": size}
	_place(_puffs, _puff_next, _puff_slots[_puff_next], PUFF_LIFE)
	_puff_next = (_puff_next + 1) % PUFF_MAX


## Eclats d'un objet percute, projetes vers l'avant
func burst(at: Vector2, direction: Vector2) -> void:
	_throw_debris(at, direction, Color(0.78, 0.6, 0.38))


## Debris au point de contact : l'elan du rebond pointe de l'obstacle vers nous
func _on_crash() -> void:
	var vehicle := _driven()
	if vehicle == null:
		return
	_throw_debris(vehicle.contact_point(), vehicle.crash_normal(), body_color(vehicle.kind))


## Vehicule detruit : deux salves, vers l'avant et vers l'arriere
func _on_wreck() -> void:
	var vehicle := _driven()
	if vehicle == null:
		return
	var forward := Vector2.from_angle(vehicle.heading)
	for normal: Vector2 in [forward, -forward]:
		_throw_debris(vehicle.position, normal, body_color(vehicle.kind))


func _throw_debris(contact: Vector2, normal: Vector2, color: Color) -> void:
	for i in DEBRIS_PER_CRASH:
		var throw := normal.rotated(_random.randf_range(-1.5, 1.5)) * _random.randf_range(40.0, 100.0)
		_debris_slots[_debris_next] = {"pos": Vector3(contact.x, 4.0, contact.y),
				"velocity": Vector3(throw.x, _random.randf_range(20.0, 50.0), throw.y), "age": 0.0,
				"color": color, "size": DEBRIS_SIZE}
		_place(_debris, _debris_next, _debris_slots[_debris_next], DEBRIS_LIFE)
		_debris_next = (_debris_next + 1) % DEBRIS_MAX


func _age(pool: MultiMesh, slots: Array[Dictionary], delta: float, life: float, gravity: float) -> void:
	for i in slots.size():
		var particle := slots[i]
		if particle.is_empty():
			continue
		particle.age += delta
		if particle.age >= life:
			slots[i] = {}
			_hide(pool, i)
			continue
		particle.velocity.y -= gravity * delta
		particle.pos += particle.velocity * delta
		if particle.pos.y < DEBRIS_FLOOR:
			particle.pos.y = DEBRIS_FLOOR
			particle.velocity = Vector3.ZERO
		_place(pool, i, particle, life)


func _place(pool: MultiMesh, index: int, particle: Dictionary, life: float) -> void:
	var basis := Basis.from_scale(Vector3(particle.size, 1.0, particle.size))
	pool.set_instance_transform(index, Transform3D(basis, particle.pos))
	var color: Color = particle.color
	# Les trois quarts de la vie opaques, puis le fondu
	color.a *= clampf((1.0 - particle.age / life) * 2.0, 0.0, 1.0)
	pool.set_instance_color(index, color)


func _follow(vehicle: CityVehicle, braking: bool) -> void:
	var at := Vector3(vehicle.position.x, 0.0, vehicle.position.y)
	var jumped := !_rig.visible or _rig.position.distance_to(at) > City3D.TELEPORT
	_rig.visible = true
	_rig.position = at
	_rig.rotation.y = -(vehicle.heading + PI / 2)
	var half := vehicle.half_size
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		# Couche : plus de feux
		_brakes[i].visible = braking and !vehicle.fallen
		# Juste au-dessus du sprite ; le nez est vers -Z
		_brakes[i].position = Vector3(side * (half.x - 2.5), ActorSprite3D.HEIGHT + 0.3, half.y - 1.5)
	# Le faisceau s'elargit avec le vehicule
	_beams[0].visible = _night > 0.0 and !vehicle.fallen
	_beams[0].position = Vector3(0.0, BEAM_HEIGHT, -half.y - BEAM_LENGTH / 2.0)
	_beams[0].scale.x = (2.0 * half.x - 1.0) / BEAM_NEAR
	if jumped:
		_rig.reset_physics_interpolation()


func _add_quad(mesh: Mesh, material: Material) -> MeshInstance3D:
	var quad := MeshInstance3D.new()
	quad.mesh = mesh
	quad.material_override = material
	_rig.add_child(quad)
	return quad


func _pool(parent: Node, node_name: String, count: int, material: Material) -> MultiMesh:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = count
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multimesh
	instance.material_override = material
	instance.custom_aabb = AABB(Vector3.ZERO, Vector3(CityLayout.WORLD_SIZE, 100.0, CityLayout.WORLD_SIZE))
	parent.add_child(instance)
	return multimesh


static func _hide(pool: MultiMesh, index: int) -> void:
	pool.set_instance_transform(index, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))


static func _flat_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.texture_repeat = false
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	return material


## Trapeze pixelise, plus pale en s'eloignant (BEAM_STEPS paliers)
static func _beam_texture() -> ImageTexture:
	var image := Image.create_empty(BEAM_FAR, BEAM_LENGTH, false, Image.FORMAT_RGBA8)
	for y in BEAM_LENGTH:
		# y = 0 est le bout du faisceau
		var far := 1.0 - float(y) / (BEAM_LENGTH - 1)
		var half := roundi(lerpf(BEAM_NEAR, BEAM_FAR, far) / 2.0)
		var color := BEAM_COLOR
		color.a *= 1.0 - float(mini(int(far * BEAM_STEPS), BEAM_STEPS - 1)) / BEAM_STEPS
		image.fill_rect(Rect2i(BEAM_FAR / 2 - half, y, half * 2, 1), color)
	return ImageTexture.create_from_image(image)
