class_name TrafficCar
extends Node2D

## Voiture de la circulation : roule d'une intersection a l'autre sur la voie
## de droite, s'arrete au feu rouge.

const SPEED := 55.0
const LANE := 18.0
# Arret au feu : distance au centre du carrefour
const STOP_MIN := 52.0
const STOP_MAX := 64.0
# Demi-longueur (sur l'axe) du virage arrondi ; reste sous STOP_MIN
const TURN := 36.0
const NONE := Vector2i(-1, -1)

var city: City
var from := Vector2i.ZERO
var to := Vector2i.ZERO
# Intersections d'avant et d'apres, pour arrondir les virages
var prev := NONE
var next := Vector2i.ZERO
# Position sur l'axe de la rue (sans le decalage de voie)
var axis_pos := Vector2.ZERO
var wait := 0.0
# Capsule de la carrosserie, en px du monde
var radius := 0.0
var half_length := 0.0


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
	var body := Vector2(sprite.texture.get_image().get_used_rect().size) * CityVehicle.SPRITE_SCALE
	radius = body.x / 2.0
	half_length = maxf(body.y / 2.0 - radius, 0.0)
	_place()


func advance(delta: float) -> void:
	if wait > 0.0:
		wait -= delta
		return
	# Le vehicule du joueur barre la route : on attend au lieu de le traverser
	if city.blocks_car(self):
		return
	var d := city.inter(to) - axis_pos
	var dist := d.length()
	# Feu rouge pour son sens : on s'arrete avant l'intersection
	if dist < STOP_MAX and dist > STOP_MIN and !city.light_green_for(to, absf(d.y) > absf(d.x)):
		return
	if dist <= SPEED * delta:
		axis_pos = city.inter(to)
		prev = from
		from = to
		to = next
		next = city.random_neighbor(to, from)
	else:
		axis_pos += d / dist * SPEED * delta
	_place()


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


func _lane_offset(dir: Vector2) -> Vector2:
	return dir.orthogonal() * -LANE


## Courbe de Bezier entre la voie d'arrivee et la voie de depart (t de 0 a 1)
func _place_turn(idx: Vector2i, dir_in: Vector2, dir_out: Vector2, t: float) -> void:
	var center := city.inter(idx)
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
	position = start.bezier_interpolate(c1, c2, end, t)
	rotation = start.bezier_derivative(c1, c2, end, t).angle() + PI / 2
