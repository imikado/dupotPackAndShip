class_name CityLife
extends RefCounted

## Vie et casse de la ville (simulation 2D, affichee par CityLife3D) : poubelles
## et piles de cartons au bord des trottoirs, mouton qui traverse, raccourcis.
## City applique les gains et les pertes.

const OBJECTS := 18
# Distance a l'axe de la rue : sur le trottoir
const CURB := 42.0
const OBJECT_RADIUS := 4.0
const OBJECT_SPACING := 48.0
# Positions le long d'un troncon, loin des carrefours et de leurs feux
const SPOTS_ALONG := [110.0, 200.0, 290.0]
const CUSTOMER_CLEARANCE := 32.0
const YARD_CLEARANCE := 40.0
const SMASH_POINTS := 1
const POINTS_MAX := 20
const SPEED_KEEP := 0.92

const SHEEP_LEVEL := 2
const SHEEP_WAIT := Vector2(25.0, 40.0)
const SHEEP_RETRY := 3.0
const SHEEP_SPEED := 24.0
const SHEEP_FLEE := 70.0
# De part et d'autre de l'axe : d'un trottoir a l'autre
const SHEEP_SPAN := 48.0
const SHEEP_AHEAD := [150.0, 190.0, 230.0, -150.0]
const SHEEP_CROSSING_CLEARANCE := 70.0
const SHEEP_RADIUS := 6.0
# Sous cette vitesse, il voit venir le vehicule et se sauve
const SHEEP_SLOW := 50.0
const SHEEP_SHY := 36.0
const HORN_RANGE := 80.0
const HOP_TIME := 0.6
const SHEEP_FINE := 10

# Pates du parc et de la place de chaque ville (VARIANTS de tools/citySprites.py)
const PARKS: Array[Vector2i] = [Vector2i(2, 1), Vector2i(0, 0), Vector2i(1, 2)]
const PLAZAS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(2, 2), Vector2i(0, 1)]
# Bord du pate depuis l'axe de la rue, et cote du pate
const BLOCK_START := 36.0
const BLOCK_SIZE := 328.0
# Ligne du raccourci depuis le bord haut du pate : a cote du bassin du parc,
# entre la fontaine et les parasols de la place
const PARK_LINE := 186.0
const PLAZA_LINE := 126.0

enum Sheep { NONE, CROSSING, HOP, FLEE }

# {pos, kind : "bin" ou "boxes", smashed}
var objects: Array[Dictionary] = []
# Points de casse deja gagnes pendant la tournee
var points := 0
var sheep_state := Sheep.NONE
var sheep_pos := Vector2.ZERO
var sheep_to := Vector2.ZERO
var sheep_from := Vector2.ZERO
var sheep_wait := 0.0
var _hop := 0.0
# Position des clients de la tournee
var _customers: Array[Vector2] = []


## seed_value : impose le hasard (tests) ; -1 = au hasard
func _init(customers: Array[Vector2] = [], parked: Array = [], level := 1, seed_value := -1) -> void:
	_customers = customers
	var rng := RandomNumberGenerator.new()
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	sheep_wait = rng.randf_range(SHEEP_WAIT.x, SHEEP_WAIT.y)
	_place_objects(parked, level, rng)


## Deux lignes droites a travers le parc et la place : [depart, arrivee]
static func shortcuts(level: int) -> Array[PackedVector2Array]:
	var i := CityVariant.index(level)
	var lines: Array[PackedVector2Array] = []
	for entry: Array in [[PARKS[i], PARK_LINE], [PLAZAS[i], PLAZA_LINE]]:
		var start := CityLayout.inter(entry[0]) + Vector2(BLOCK_START, BLOCK_START + entry[1])
		lines.append(PackedVector2Array([start, start + Vector2(BLOCK_SIZE, 0)]))
	return lines


## Ni devant le depot ni devant une balise
func is_free(pos: Vector2, clearance := CUSTOMER_CLEARANCE) -> bool:
	return !CityLayout.DEPOT_YARD.grow(YARD_CLEARANCE).has_point(pos) \
			and pos.distance_to(CityLayout.DEPOT) >= City.DEPOT_CLEARANCE \
			and _customers.all(func(c: Vector2): return c.distance_to(pos) >= clearance)


func _place_objects(parked: Array, level: int, rng: RandomNumberGenerator) -> void:
	var spots: Array[Vector2] = []
	for line in CityLayout.GRID:
		var axis := CityLayout.MARGIN + line * CityLayout.CELL
		for segment in CityLayout.GRID - 1:
			for along: float in SPOTS_ALONG:
				var at := CityLayout.MARGIN + segment * CityLayout.CELL + along
				for side: float in [-CURB, CURB]:
					spots.append(Vector2(axis + side, at))
					spots.append(Vector2(at, axis + side))
	var lines := shortcuts(level)
	while !spots.is_empty() and objects.size() < OBJECTS:
		var pos: Vector2 = spots.pop_at(rng.randi() % spots.size())
		if !is_free(pos) \
				or parked.any(func(p): return (p["pos"] as Vector2).distance_to(pos) < 20.0) \
				or lines.any(func(l): return Geometry2D.get_closest_point_to_segment(pos, l[0], l[1]).distance_to(pos) < 24.0) \
				or objects.any(func(o): return (o.pos as Vector2).distance_to(pos) < OBJECT_SPACING):
			continue
		objects.append({"pos": pos, "kind": "bin" if objects.size() % 2 == 0 else "boxes", "smashed": false})


## Distance d'un point a la carrosserie
static func body_distance(point: Vector2, at: Vector2, heading: float, half: Vector2) -> float:
	var local := (point - at).rotated(-(heading + PI / 2))
	return (local.abs() - half).max(Vector2.ZERO).length()


## Objets percutes par le vehicule : marques casses, renvoyes
func smash(at: Vector2, heading: float, half: Vector2) -> Array[Dictionary]:
	var hit: Array[Dictionary] = []
	for object in objects:
		if !object.smashed and body_distance(object.pos, at, heading, half) < OBJECT_RADIUS:
			object.smashed = true
			hit.append(object)
	return hit


## Points gagnes pour un objet casse, dans la limite de la tournee
func take_points(value: int) -> int:
	var gain := clampi(value, 0, POINTS_MAX - points)
	points += gain
	return gain


## Traversee devant le vehicule, sur sa rue : [depart, arrivee], vide si aucune
## place (depot, balise ou carrefour)
func crossing_for(at: Vector2, heading: float) -> PackedVector2Array:
	var cell := Vector2.ONE * CityLayout.CELL
	var margin := Vector2.ONE * CityLayout.MARGIN
	var nearest := margin + ((at - margin) / cell).round() \
			.clamp(Vector2.ZERO, Vector2.ONE * (CityLayout.GRID - 1)) * cell
	# Rue verticale : on est plus pres de son axe que d'un axe horizontal
	var vertical := absf(at.x - nearest.x) < absf(at.y - nearest.y)
	var forward := Vector2.from_angle(heading)
	var direction := signf(forward.y if vertical else forward.x)
	if direction == 0.0:
		direction = 1.0
	var last := CityLayout.MARGIN + (CityLayout.GRID - 1) * CityLayout.CELL
	for ahead: float in SHEEP_AHEAD:
		var along := (at.y if vertical else at.x) + direction * ahead
		if along < CityLayout.MARGIN or along > last:
			continue
		var offset := fposmod(along - CityLayout.MARGIN, CityLayout.CELL)
		if minf(offset, CityLayout.CELL - offset) < SHEEP_CROSSING_CLEARANCE:
			continue
		var center := Vector2(nearest.x, along) if vertical else Vector2(along, nearest.y)
		if !is_free(center, SHEEP_SPAN):
			continue
		var span := Vector2(SHEEP_SPAN, 0) if vertical else Vector2(0, SHEEP_SPAN)
		return PackedVector2Array([center - span, center + span])
	return PackedVector2Array()


func start_crossing(from: Vector2, to: Vector2) -> void:
	sheep_from = from
	sheep_pos = from
	sheep_to = to
	sheep_state = Sheep.CROSSING


func clear_sheep() -> void:
	sheep_state = Sheep.NONE


## Avance le mouton ; vrai au seul tick ou le vehicule le heurte
func step_sheep(delta: float, level: int, at: Vector2, heading: float, half: Vector2, speed: float) -> bool:
	if sheep_state == Sheep.NONE:
		if level < SHEEP_LEVEL:
			return false
		sheep_wait -= delta
		if sheep_wait > 0.0:
			return false
		var path := crossing_for(at, heading)
		if path.is_empty():
			sheep_wait = SHEEP_RETRY
			return false
		start_crossing(path[0], path[1])
		sheep_wait = randf_range(SHEEP_WAIT.x, SHEEP_WAIT.y)
		return false
	if sheep_state == Sheep.CROSSING:
		var distance := body_distance(sheep_pos, at, heading, half)
		if distance < SHEEP_RADIUS and absf(speed) > SHEEP_SLOW:
			sheep_state = Sheep.HOP
			_hop = 0.0
			_turn_away(at)
			return true
		if distance < SHEEP_SHY and absf(speed) <= SHEEP_SLOW:
			_flee(at)
	if sheep_state == Sheep.HOP:
		_hop += delta
		if _hop >= HOP_TIME:
			sheep_state = Sheep.FLEE
	var pace := SHEEP_SPEED if sheep_state == Sheep.CROSSING else SHEEP_FLEE
	sheep_pos = sheep_pos.move_toward(sheep_to, pace * delta)
	if sheep_state != Sheep.HOP and sheep_pos == sheep_to:
		sheep_state = Sheep.NONE
	return false


func honk(at: Vector2) -> void:
	if sheep_state == Sheep.CROSSING and sheep_pos.distance_to(at) < HORN_RANGE:
		_flee(at)


## Hauteur du bond
func hop_height() -> float:
	return sin(PI * _hop / HOP_TIME) * 12.0 if sheep_state == Sheep.HOP else 0.0


func _flee(threat: Vector2) -> void:
	sheep_state = Sheep.FLEE
	_turn_away(threat)


## Vers le trottoir a l'oppose de la menace
func _turn_away(threat: Vector2) -> void:
	if threat.distance_squared_to(sheep_from) > threat.distance_squared_to(sheep_to):
		var back := sheep_from
		sheep_from = sheep_to
		sheep_to = back
