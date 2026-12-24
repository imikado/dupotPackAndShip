class_name TrafficCar
extends Node2D

## Voiture de la circulation : roule d'une intersection a l'autre sur la voie
## de droite, s'arrete au feu, suit celle qui precede et cede le passage aux
## trajectoires qui coupent la sienne au carrefour.

const SPEED := 55.0
const LANE := 18.0
# Arret au feu : sous cette distance au centre du carrefour, on passe
const STOP_MIN := 52.0
# Demi-longueur (sur l'axe) du virage arrondi ; reste sous STOP_MIN
const TURN := 36.0
const NONE := Vector2i(-1, -1)
const ACCEL := 60.0
const BRAKE := 120.0
# Point d'arret vise (centre de la voiture) : le nez reste derriere la ligne
const STOP_LINE := 66.0
# Distance gardee avec la voiture qui precede
const FOLLOW_GAP := 10.0
# Attente hors feu au-dela de laquelle la voiture passe quand meme
const PATIENCE := 6.0
# Deux trajectoires plus proches que cela se coupent
const PATH_CLEARANCE := 21.0

var city: City
var from := Vector2i.ZERO
var to := Vector2i.ZERO
# Intersections d'avant et d'apres, pour arrondir les virages
var prev := NONE
var next := Vector2i.ZERO
# Position sur l'axe de la rue (sans le decalage de voie)
var axis_pos := Vector2.ZERO
var wait := 0.0
var speed := 0.0
# Temps d'immobilite hors feu
var stuck := 0.0
# Arretee par le joueur (ou dans la file derriere lui) : on ne passe pas au travers
var held := false
# Patience epuisee : on reste lance jusqu'a s'etre degage
var forcing := false
var _rolling := false
# Arret au feu decide
var stopping := false
# Carrefour reserve, avec les sens d'entree et de sortie
var holding := NONE
var hold_in := Vector2.ZERO
var hold_out := Vector2.ZERO
# Capsule de la carrosserie, en px du monde
var radius := 0.0
var half_length := 0.0
var half_size := Vector2.ZERO


func setup(owner_city: City, start: Vector2i, skin: int) -> void:
	city = owner_city
	from = start
	to = city.random_neighbor(start, start)
	next = city.random_neighbor(to, from)
	axis_pos = city.inter(start)
	var sprite := Sprite2D.new()
	sprite.texture = load("res://src/Levels/City/traffic-%d.png" % skin)
	sprite.scale = Vector2.ONE * CityVehicle.SPRITE_SCALE
	add_child(sprite)
	# Les traffic-<n>.png sont cadres sur une carrosserie de la taille de "car"
	half_size = City.body_half("car")
	var body := half_size * 2.0
	radius = body.x / 2.0
	half_length = maxf(body.y / 2.0 - radius, 0.0)
	_place()


func advance(delta: float) -> void:
	# Elle part du milieu d'un carrefour : elle l'occupe des son premier pas
	if !_rolling:
		_rolling = true
		_claim(from, _dir(from, to), _dir(from, to))
	if wait > 0.0:
		wait -= delta
		speed = 0.0
		held = true
		return
	# Le vehicule du joueur barre la route : on attend au lieu de le traverser
	if city.blocks_car(self):
		speed = 0.0
		held = true
		return
	held = false
	forcing = false
	var free := minf(_free_behind_leader(), _free_before_crossing())
	var target := minf(SPEED, sqrt(2.0 * BRAKE * free))
	speed = move_toward(speed, target, (BRAKE if target < speed else ACCEL) * delta)
	var step := minf(speed * delta, free)
	if step <= 0.0:
		speed = 0.0
	if speed >= 1.0:
		# La patience ne se regagne qu'une fois le carrefour degage
		if !forcing and holding == NONE:
			stuck = 0.0
	elif !stopping:
		stuck += delta
	var d := city.inter(to) - axis_pos
	var dist := d.length()
	if dist <= step:
		axis_pos = city.inter(to)
		prev = from
		from = to
		to = next
		next = city.random_neighbor(to, from)
		stopping = false
	elif step > 0.0:
		axis_pos += d / dist * step
	# Carrefour degage : on le libere
	if holding == from and _progress() > TURN + half_size.y + 2.0:
		holding = NONE
	_place()


func _dir(a: Vector2i, b: Vector2i) -> Vector2:
	return Vector2(b - a).normalized()


## Distance parcourue depuis l'intersection de depart
func _progress() -> float:
	return axis_pos.distance_to(city.inter(from))


func _claim(idx: Vector2i, dir_in: Vector2, dir_out: Vector2) -> void:
	holding = idx
	hold_in = dir_in
	hold_out = dir_out


## Distance libre jusqu'a la voiture qui precede sur la meme voie
func _free_behind_leader() -> float:
	var length := half_size.y * 2.0
	var mine := _progress()
	var best := INF
	for other in city._traffic:
		if other == self or !other._rolling:
			continue
		var gap := INF
		if other.from == from and other.to == to:
			var theirs := other._progress()
			# A egalite, la premiere de la liste passe devant
			if theirs > mine or (theirs == mine and other.get_index() < get_index()):
				gap = theirs - mine
		elif other.from == to and (other.to == next or (other.prev == from and other._progress() < TURN + length)):
			gap = CityLayout.CELL - mine + other._progress()
		if gap == INF:
			continue
		# Les virages raccourcissent le trajet : la distance reelle compte aussi
		var free := minf(gap, position.distance_to(other.position)) - length - FOLLOW_GAP
		if free >= best:
			continue
		# Patience epuisee : on passe, sauf dans une file arretee par le joueur
		if free <= 0.0 and other.held:
			held = true
		elif stuck > PATIENCE and !other.held:
			forcing = true
			continue
		best = maxf(free, 0.0)
	return best


## Distance libre avant le prochain carrefour (feu, priorite, sortie encombree)
func _free_before_crossing() -> float:
	var dist := axis_pos.distance_to(city.inter(to))
	if dist <= STOP_MIN:
		# Trop tard pour s'arreter : on passe
		if holding != to and dist > 0.0:
			_claim(to, _dir(from, to), _dir(to, next))
		stopping = false
		return INF
	var braking := speed * speed / (2.0 * BRAKE)
	var north_south := from.x == to.x
	if city.light_state(to, north_south) == City.LightState.GREEN:
		stopping = false
	elif !stopping and dist - braking >= STOP_MIN:
		# Rouge ou orange, et l'arret est encore possible
		stopping = true
	var line := dist - STOP_LINE if dist - braking >= STOP_LINE - 1.0 else dist - STOP_MIN - 0.5
	line = maxf(line, 0.0)
	if stopping:
		if holding == to:
			holding = NONE
		return line
	if holding == to or dist > STOP_LINE + braking + 6.0:
		return INF
	if stuck <= PATIENCE and !_may_enter(_dir(from, to), _dir(to, next)):
		return line
	_claim(to, _dir(from, to), _dir(to, next))
	return INF


## Personne sur une trajectoire qui coupe, et de la place a la sortie
func _may_enter(dir_in: Vector2, dir_out: Vector2) -> bool:
	for other in city._traffic:
		if other == self or !other._rolling:
			continue
		if other.holding == to and other.hold_in != dir_in \
				and paths_cross(dir_in, dir_out, other.hold_in, other.hold_out):
			return false
		if other.from == to and other.to == next and other.speed < 5.0 \
				and other._progress() < TURN + half_size.y * 2.0 + FOLLOW_GAP:
			return false
	return true


static var _crossings := {}


## Les deux mouvements a un meme carrefour se genent-ils ?
static func paths_cross(in_a: Vector2, out_a: Vector2, in_b: Vector2, out_b: Vector2) -> bool:
	var key := [in_a, out_a, in_b, out_b]
	if !_crossings.has(key):
		var b := _path(in_b, out_b)
		var found := false
		for p in _path(in_a, out_a):
			for q in b:
				if p.distance_to(q) < PATH_CLEARANCE:
					found = true
		_crossings[key] = found
	return _crossings[key]


## Points de la trajectoire autour d'un carrefour centre sur l'origine
static func _path(dir_in: Vector2, dir_out: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for a in range(-48, 49, 3):
		if a < -TURN:
			points.append(dir_in * a + _lane_offset(dir_in))
		elif a > TURN:
			points.append(dir_out * a + _lane_offset(dir_out))
		else:
			var curve := _curve(Vector2.ZERO, dir_in, dir_out)
			points.append(curve[0].bezier_interpolate(curve[1], curve[2], curve[3], (a + TURN) / (TURN * 2.0)))
	return points


func _place() -> void:
	var dir := Vector2(to - from).normalized()
	var ahead := axis_pos.distance_to(city.inter(to))
	var behind := axis_pos.distance_to(city.inter(from))
	if ahead < TURN:
		_place_turn(to, dir, Vector2(next - to).normalized(), (TURN - ahead) / (TURN * 2.0))
	elif behind < TURN and prev != NONE:
		_place_turn(from, Vector2(from - prev).normalized(), dir, (TURN + behind) / (TURN * 2.0))
	else:
		position = axis_pos + _lane_offset(dir)
		rotation = dir.angle() + PI / 2


static func _lane_offset(dir: Vector2) -> Vector2:
	return dir.orthogonal() * -LANE


## Courbe de Bezier entre la voie d'arrivee et la voie de depart
static func _curve(center: Vector2, dir_in: Vector2, dir_out: Vector2) -> PackedVector2Array:
	var start := center - dir_in * TURN + _lane_offset(dir_in)
	var end := center + dir_out * TURN + _lane_offset(dir_out)
	var c1: Vector2
	var c2: Vector2
	if dir_in.dot(dir_out) < -0.5:
		# Demi-tour : boucle au-dela de l'entree
		c1 = start + dir_in * TURN
		c2 = end + dir_in * TURN
	else:
		var corner := center + _lane_offset(dir_in)
		if absf(dir_in.dot(dir_out)) < 0.5:
			corner += _lane_offset(dir_out)
		c1 = start.lerp(corner, 2.0 / 3.0)
		c2 = end.lerp(corner, 2.0 / 3.0)
	return PackedVector2Array([start, c1, c2, end])


## t de 0 a 1
func _place_turn(idx: Vector2i, dir_in: Vector2, dir_out: Vector2, t: float) -> void:
	var c := _curve(city.inter(idx), dir_in, dir_out)
	position = c[0].bezier_interpolate(c[1], c[2], c[3], t)
	rotation = c[0].bezier_derivative(c[1], c[2], c[3], t).angle() + PI / 2
