class_name CityVehicle
extends CharacterBody2D

## Vehicule conduit en ville (step 3), vu de dessus. La conduite (accel,
## top_speed, turn, brake, crash_keep) vient de GlobalGame.VEHICLES[kind]. Le noeud ne
## tourne pas : le sprite est arrondi a 16 directions, la collision suit le
## cap exact.

signal crashed

enum State { PARKED, DRIVEN, DONE }

const SCENE := "res://src/Actors/Props/CityVehicle.tscn"
# Les sprites dessines sont 3 fois plus fins que le decor : un pixel du
# dessin = un pixel d'ecran en 1440x810
const SPRITE_SCALE := 1.0 / 3.0
const FRICTION := 70.0
const REVERSE_RATIO := 0.35
const STEP_ANGLE := TAU / 16.0
# En dessous de cette vitesse d'impact, on glisse le long du mur sans rebond
const CRASH_SPEED := 45.0
const CRASH_COOLDOWN := 0.5
# En frottant un mur, la vitesse retombe a cette part de la vitesse de pointe
# (jamais moins : le vehicule ne peut pas s'y coincer)
const SCRAPE_RATIO := 0.5
const SCRAPE_DECEL := 250.0

var kind := "car"
# Colis restants : [{ca, address}]
var boxes: Array = []
var total := 0
var speed := 0.0
var heading := PI / 2
var state := State.PARKED

var _crash_time := 0.0
# Zone opaque de chaque image, calculee une fois
static var _regions := {}


static func create(vehicle_kind: String) -> CityVehicle:
	var vehicle: CityVehicle = (load(SCENE) as PackedScene).instantiate()
	vehicle.kind = vehicle_kind
	return vehicle


static func texture_of(vehicle_kind: String) -> Texture2D:
	var dir: String = GlobalGame.VEHICLES[vehicle_kind].sprite_dir
	return load("res://src/Actors/Props/Vehicle/%s/%s_idle_up.png" % [dir, dir])


## Carrosserie dans l'image : les pixels pleins, sans les ombres ni les traits
## a demi transparents du dessin
static func body_of(vehicle_kind: String) -> Rect2i:
	if !_regions.has(vehicle_kind):
		var image := texture_of(vehicle_kind).get_image()
		var from := image.get_size()
		var to := Vector2i.ZERO
		for y in image.get_height():
			for x in image.get_width():
				if image.get_pixel(x, y).a > 0.5:
					from = from.min(Vector2i(x, y))
					to = to.max(Vector2i(x + 1, y + 1))
		_regions[vehicle_kind] = Rect2i(from, to - from)
	return _regions[vehicle_kind]


## Partie affichee : la carrosserie et 3 px autour (ombre du dessin, contour)
static func region_of(vehicle_kind: String) -> Rect2:
	return Rect2(body_of(vehicle_kind).grow(3))


func _ready() -> void:
	var texture := texture_of(kind)
	for sprite: Sprite2D in [$Sprite, $Shadow]:
		sprite.texture = texture
		sprite.region_enabled = true
		sprite.region_rect = region_of(kind)
		sprite.scale = Vector2.ONE * SPRITE_SCALE
	# Capsule dans la longueur : ne s'accroche pas aux angles en tournant
	var shape := CapsuleShape2D.new()
	var body := Vector2(body_of(kind).size) * SPRITE_SCALE
	shape.radius = body.x / 2.0
	shape.height = maxf(body.y, body.x)
	$Collision.shape = shape
	_orient()


## Contour du vehicule conduit : le distingue de la circulation
func set_highlight(on: bool) -> void:
	if !on:
		$Sprite.material = null
		return
	# Contour or opaque, plus net que celui des personnages
	var outline: ShaderMaterial = Ui.actor_outline().duplicate()
	for side in ["light", "dark"]:
		outline.set_shader_parameter(side + "_color", Ui.COLOR_GOLD)
		outline.set_shader_parameter(side + "_strength", 1.0)
	outline.set_shader_parameter("width", 1.0 / SPRITE_SCALE)
	$Sprite.material = outline


## Portee de livraison propre au vehicule, ajoutee a celle de la ville
func reach_bonus() -> float:
	return GlobalGame.VEHICLES[kind].reach_bonus


## Choc contre la circulation : ne garde qu'une partie de la vitesse
func bump() -> void:
	speed *= GlobalGame.VEHICLES[kind].crash_keep


## Une image de conduite : throttle et steer dans [-1, 1]
func drive(delta: float, throttle: float, steer: float, handbrake := false) -> void:
	var info: Dictionary = GlobalGame.VEHICLES[kind]
	var top: float = info.top_speed
	if handbrake:
		speed = move_toward(speed, 0.0, info.brake * 0.6 * delta)
	elif throttle > 0.0:
		if speed < 0.0:
			speed = move_toward(speed, 0.0, info.brake * delta)
		else:
			speed = minf(speed + info.accel * throttle * delta, top)
	elif throttle < 0.0:
		if speed > 0.0:
			speed = move_toward(speed, 0.0, info.brake * -throttle * delta)
		else:
			speed = maxf(speed + info.accel * throttle * delta, -top * REVERSE_RATIO)
	else:
		speed = move_toward(speed, 0.0, FRICTION * delta)
	var grip := clampf(absf(speed) / 50.0, 0.25, 1.0)
	var turn: float = info.turn * (1.6 if handbrake else 1.0)
	heading = wrapf(heading + steer * turn * grip * delta * (-1.0 if speed < 0.0 else 1.0), -PI, PI)
	_orient()
	_crash_time = maxf(0.0, _crash_time - delta)
	_advance(delta)


func _advance(delta: float) -> void:
	var direction := Vector2.from_angle(heading)
	var hit := move_and_collide(direction * speed * delta)
	if hit == null:
		return
	var impact := absf(direction.dot(hit.get_normal()) * speed)
	if impact > CRASH_SPEED:
		# Un vehicule lourd encaisse : il rebondit peu et repart vite
		speed *= -0.4 * (1.0 - float(GlobalGame.VEHICLES[kind].crash_keep))
		if _crash_time <= 0.0:
			_crash_time = CRASH_COOLDOWN
			crashed.emit()
	else:
		move_and_collide(hit.get_remainder().slide(hit.get_normal()))
		_scrape(delta)


func _scrape(delta: float) -> void:
	var info: Dictionary = GlobalGame.VEHICLES[kind]
	var cap: float = info.top_speed * SCRAPE_RATIO
	if absf(speed) > cap:
		# L'accel s'ajoute au frein pour qu'un gaz a fond ne l'annule pas
		speed = move_toward(speed, signf(speed) * cap, (info.accel + SCRAPE_DECEL) * delta)


func _orient() -> void:
	# Les sprites regardent vers le haut : cap -PI/2 = rotation nulle
	$Collision.rotation = heading + PI / 2
	var snapped_angle := snappedf(heading + PI / 2, STEP_ANGLE)
	$Sprite.rotation = snapped_angle
	$Shadow.rotation = snapped_angle


## Gare le vehicule a cette place
func park(at: Vector2) -> void:
	position = at
	speed = 0.0
	heading = PI / 2
	_orient()
	reset_physics_interpolation()


## Tournee finie : le vehicule disparait en fondu
func leave() -> void:
	state = State.DONE
	set_highlight(false)
	speed = 0.0
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.5)
	tween.tween_callback(hide)
