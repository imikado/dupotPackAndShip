class_name CityVehicle
extends CharacterBody2D

## Vehicule conduit en ville (step 3), vu de dessus. La conduite (accel,
## top_speed, turn, steer_rate, grip, brake, crash_keep) vient de
## GlobalGame.VEHICLES[kind]. Le noeud ne tourne pas : le sprite et la collision
## suivent le cap exact.

signal crashed

enum State { PARKED, DRIVEN, DONE }

const SCENE := "res://src/Actors/Props/CityVehicle.tscn"
# Les sprites dessines sont 3 fois plus fins que le decor : un pixel du
# dessin = un pixel d'ecran en 1440x810
const SPRITE_SCALE := 1.0 / 3.0
const FRICTION := 70.0
const REVERSE_RATIO := 0.35
# Vitesse a partir de laquelle le braquage donne toute sa rotation ; en dessous
# elle est proportionnelle (a l'arret le vehicule ne pivote pas)
const TURN_SPEED := 45.0
# Part de la rotation conservee a la vitesse de pointe (virages plus larges)
const FAST_TURN := 0.75
# Le volant revient au centre plus vite qu'il ne braque
const STEER_RETURN := 1.6
const HANDBRAKE_TURN := 1.5
# Au frein a main l'arriere decroche : adherence reduite
const HANDBRAKE_GRIP := 0.35
const MAX_SLIP := 0.9
# En dessous de cette vitesse d'impact, on glisse le long du mur sans rebond
const CRASH_SPEED := 45.0
const CRASH_COOLDOWN := 0.5
# Rebond : elan qui repousse de l'obstacle (px/s), amorti tres vite
const KNOCK_RATIO := 0.8
const KNOCK_MIN := 40.0
const KNOCK_MAX := 110.0
const KNOCK_DAMP := 8.0
# En dessous de cette vitesse de rapprochement, contact sans rebond
const BOUNCE_SPEED := 20.0
# En frottant un mur, la vitesse retombe a cette part de la vitesse de pointe
# (jamais moins : le vehicule ne peut pas s'y coincer)
const SCRAPE_RATIO := 0.5
const SCRAPE_DECEL := 250.0
# Dommages : points perdus = vitesse du choc x DAMAGE_RATIO x fragilite du type
const HEALTH_MAX := 100.0
const DAMAGE_RATIO := 0.15
# Bosses : rayon (px du monde) du plus petit au plus gros choc (DENT_FULL_LOSS points),
# et retrait depuis le bord pour tomber sur la carrosserie
const DENT_MAX := 8
const DENT_RADIUS_MIN := 2.0
const DENT_RADIUS_MAX := 5.0
const DENT_FULL_LOSS := 30.0
const DENT_INSET := 1.5

var kind := "car"
# Colis restants : [{ca, address}]
var boxes: Array = []
var total := 0
var speed := 0.0
var heading := PI / 2
# Position du volant dans [-1, 1], rejoint la commande progressivement
var steering := 0.0
# Ecart entre le cap et la direction reellement suivie (derive)
var slip := 0.0
var knock := Vector2.ZERO
# Mouvement d'avant le choc de cette image (_advance inverse la vitesse)
var last_motion := Vector2.ZERO
var state := State.PARKED
# Scooter couche apres une chute : la vue montre son profil
var fallen := false
# Vie restante ; a zero le vehicule est hors service
var health := HEALTH_MAX
# Vitesse du dernier choc (px/s), consommee par take_damage
var impact := 0.0
# Bosses : x, y dans le repere du vehicule (px du monde, nez vers -y), z = rayon
var dents: Array[Vector3] = []

var _crash_time := 0.0
# Zone opaque de chaque image, calculee une fois
static var _regions := {}

# Le scooter couche dans la premiere image de sa bande de profil
const FALLEN_REGION := Rect2(67, 69, 66, 42)

# Capsule de la carrosserie, en px du monde
var radius := 0.0
var half_length := 0.0
# Demi-carrosserie (largeur, longueur), pour les chocs entre vehicules
var half_size := Vector2.ZERO


static func create(vehicle_kind: String) -> CityVehicle:
	var vehicle: CityVehicle = (load(SCENE) as PackedScene).instantiate()
	vehicle.kind = vehicle_kind
	return vehicle


static func texture_of(vehicle_kind: String) -> Texture2D:
	var dir: String = GlobalGame.VEHICLES[vehicle_kind].sprite_dir
	return Cosmetics.painted("res://src/Actors/Props/Vehicle/%s/%s_idle_up.png" % [dir, dir])


## Profil (avant a droite) du vehicule couche, avec la peinture de la boutique ;
## null pour ceux qui ne tombent pas
static func fallen_texture_of(vehicle_kind: String) -> Texture2D:
	if vehicle_kind != "scooter":
		return null
	return Cosmetics.painted("res://src/Actors/Props/Vehicle/scooter/scooter_idle_right.png")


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
	half_size = body / 2.0
	radius = shape.radius
	half_length = shape.height / 2.0 - radius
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


## Choc contre la circulation : ne garde qu'une partie de la vitesse
func bump() -> void:
	speed *= GlobalGame.VEHICLES[kind].crash_keep


## Vitesse reelle, derive comprise
func motion() -> Vector2:
	return Vector2.from_angle(heading - slip) * speed


## Choc contre un autre vehicule : normal va de l'obstacle vers nous, closing
## est la vitesse de rapprochement. Faux si le contact est trop mou
func rebound(normal: Vector2, closing: float) -> bool:
	if closing < BOUNCE_SPEED:
		return false
	impact = closing
	if motion().dot(normal) < 0.0:
		bump()
		speed = -speed
	_kick(normal, closing)
	return true


## Vrai si le choc merite son et secousse (un seul par CRASH_COOLDOWN)
func take_crash() -> bool:
	if _crash_time > 0.0:
		return false
	_crash_time = CRASH_COOLDOWN
	return true


## Retire la vie du dernier choc et rend les points perdus (0 sans choc mesure)
func take_damage() -> float:
	var before := health
	var fragility: float = GlobalGame.VEHICLES[kind].fragility
	health = maxf(health - impact * DAMAGE_RATIO * fragility, 0.0)
	impact = 0.0
	if health < before:
		_add_dent(before - health)
	return before - health


## Direction de l'obstacle vers nous au dernier choc : l'elan du rebond
func crash_normal() -> Vector2:
	var normal := knock.normalized()
	if normal == Vector2.ZERO:
		normal = -Vector2.from_angle(heading)
	return normal


## Point touche : sortie de la carrosserie dans la direction de l'obstacle
func contact_point() -> Vector2:
	var normal := crash_normal()
	var local := (-normal).rotated(-(heading + PI / 2)).abs()
	var reach := minf(half_size.x / maxf(local.x, 0.001), half_size.y / maxf(local.y, 0.001))
	return position - normal * reach


## Au-dela de DENT_MAX, la bosse la plus proche grossit
func _add_dent(lost: float) -> void:
	var limit := (half_size - Vector2.ONE * DENT_INSET).max(Vector2.ZERO)
	var at := (contact_point() - position).rotated(-(heading + PI / 2)).clamp(-limit, limit)
	var size := lerpf(DENT_RADIUS_MIN, DENT_RADIUS_MAX, minf(lost / DENT_FULL_LOSS, 1.0))
	if dents.size() < DENT_MAX:
		dents.append(Vector3(at.x, at.y, size))
		return
	var near := 0
	for i in dents.size():
		if at.distance_to(Vector2(dents[i].x, dents[i].y)) < at.distance_to(Vector2(dents[near].x, dents[near].y)):
			near = i
	dents[near].z = minf(maxf(dents[near].z, size) + 0.5, DENT_RADIUS_MAX)


func _kick(normal: Vector2, closing: float) -> void:
	# Un vehicule lourd recule moins
	var weight := 1.0 - float(GlobalGame.VEHICLES[kind].crash_keep) * 0.4
	knock = normal * clampf(closing * KNOCK_RATIO * weight, KNOCK_MIN, KNOCK_MAX)


## Une image de conduite : throttle et steer dans [-1, 1]
func drive(delta: float, throttle: float, steer: float, handbrake := false) -> void:
	last_motion = motion()
	var info: Dictionary = GlobalGame.VEHICLES[kind]
	var top: float = info.top_speed
	var accel: float = info.accel * _tires()
	if handbrake:
		speed = move_toward(speed, 0.0, info.brake * 0.6 * delta)
	elif throttle > 0.0:
		if speed < 0.0:
			speed = move_toward(speed, 0.0, info.brake * delta)
		else:
			speed = minf(speed + accel * throttle * delta, top)
	elif throttle < 0.0:
		if speed > 0.0:
			speed = move_toward(speed, 0.0, info.brake * -throttle * delta)
		else:
			speed = maxf(speed + accel * throttle * delta, -top * REVERSE_RATIO)
	else:
		speed = move_toward(speed, 0.0, FRICTION * delta)
	_turn(delta, steer, handbrake)
	_orient()
	_crash_time = maxf(0.0, _crash_time - delta)
	_advance(delta)
	if knock != Vector2.ZERO:
		move_and_collide(knock * delta)
		knock *= exp(-KNOCK_DAMP * delta)
		if knock.length_squared() < 1.0:
			knock = Vector2.ZERO


## Carte PNEUS SPORT : acceleration et adherence
func _tires() -> float:
	return Upgrades.SPORT_TIRES if GlobalGame.has_upgrade("sport_tires") else 1.0


## Braquage progressif, rotation liee a la vitesse, puis l'adherence ramene la
## trajectoire sur le cap
func _turn(delta: float, steer: float, handbrake: bool) -> void:
	var info: Dictionary = GlobalGame.VEHICLES[kind]
	var rate: float = info.steer_rate
	if absf(steer) < absf(steering) or steer * steering < 0.0:
		rate *= STEER_RETURN
	steering = move_toward(steering, steer, rate * delta)
	var pace := absf(speed)
	var yaw: float = info.turn * steering * minf(pace / TURN_SPEED, 1.0)
	yaw *= lerpf(1.0, FAST_TURN, clampf(inverse_lerp(TURN_SPEED, info.top_speed, pace), 0.0, 1.0))
	if handbrake:
		yaw *= HANDBRAKE_TURN
	# En marche arriere le volant agit a l'envers, comme sur une voiture
	var turned := yaw * delta * (-1.0 if speed < 0.0 else 1.0)
	heading = wrapf(heading + turned, -PI, PI)
	var grip: float = info.grip * _tires() * (HANDBRAKE_GRIP if handbrake else 1.0)
	slip = clampf(slip + turned, -MAX_SLIP, MAX_SLIP) * exp(-grip * delta)


func _advance(delta: float) -> void:
	var direction := Vector2.from_angle(heading - slip)
	var hit := move_and_collide(direction * speed * delta)
	if hit == null:
		return
	var closing := absf(direction.dot(hit.get_normal()) * speed)
	if closing > CRASH_SPEED:
		impact = closing
		# Un vehicule lourd encaisse : il rebondit peu et repart vite
		speed *= -0.4 * (1.0 - float(GlobalGame.VEHICLES[kind].crash_keep))
		_kick(hit.get_normal(), closing)
		if take_crash():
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
	$Sprite.rotation = heading + PI / 2
	$Shadow.rotation = heading + PI / 2


## Gare le vehicule a cette place
func park(at: Vector2) -> void:
	position = at
	speed = 0.0
	heading = PI / 2
	steering = 0.0
	slip = 0.0
	knock = Vector2.ZERO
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
