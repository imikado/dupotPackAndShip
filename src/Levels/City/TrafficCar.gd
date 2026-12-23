class_name TrafficCar
extends Node2D

## Voiture de la circulation : roule d'une intersection a l'autre sur la voie
## de droite, s'arrete au feu rouge.

const SPEED := 55.0
const LANE := 8.0

var city: City
var from := Vector2i.ZERO
var to := Vector2i.ZERO
# Position sur l'axe de la rue (sans le decalage de voie)
var axis_pos := Vector2.ZERO
var wait := 0.0


func setup(owner_city: City, start: Vector2i, color: Color) -> void:
	city = owner_city
	from = start
	to = city.random_neighbor(start, start)
	axis_pos = city.inter(start)
	var sprite := Sprite2D.new()
	sprite.texture = CityVehicle.texture_of("car")
	sprite.modulate = color
	add_child(sprite)
	_place()


func advance(delta: float) -> void:
	if wait > 0.0:
		wait -= delta
		return
	var d := city.inter(to) - axis_pos
	var dist := d.length()
	# Feu rouge pour son sens : on s'arrete avant l'intersection
	if dist < 30.0 and dist > 18.0 and !city.light_green_for(to, absf(d.y) > absf(d.x)):
		return
	if dist <= SPEED * delta:
		axis_pos = city.inter(to)
		var back := from
		from = to
		to = city.random_neighbor(to, back)
	else:
		axis_pos += d / dist * SPEED * delta
	_place()


func _place() -> void:
	var dir := Vector2(to - from).normalized()
	position = axis_pos + dir.orthogonal() * -LANE
	rotation = dir.angle() + PI / 2
