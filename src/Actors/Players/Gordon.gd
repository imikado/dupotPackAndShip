class_name Gordon
extends CharacterBody2D

## Gordon vu de dessus : se deplace dans l'entrepot et porte un produit a la fois.
## Bonus : cafe (boost) ; glisse dans les flaques (slippery).
## Lancer : maintenir la touche remplit une jauge, le produit part plus loin
## au relachement (signal throw_released, la scene decide ou il atterrit).

signal throw_released(distance: float)

const SPEED := 95.0
const ACCEL := 900.0
# Dash : courte pointe de vitesse, puis temps de recharge
const DASH_SPEED := 300.0
const DASH_TIME := 0.16
const DASH_COOLDOWN := 0.5
# Lancer : distance d'un appui bref, distance a pleine jauge, temps de charge
const THROW_MIN := 64.0
const THROW_MAX := 180.0
const THROW_CHARGE_TIME := 0.8
# Gordon ralentit pendant qu'il vise
const CHARGE_SPEED_FACTOR := 0.6
# Cafe : vitesse multipliee (marche et dash)
const BOOST_FACTOR := 1.5
# Flaque : acceleration tres faible, Gordon glisse
# Glisse dans une flaque : on garde son elan, on ne se dirige qu'a peine,
# et ca continue un peu apres la sortie (semelles mouillees)
const SLIP_STEER := 160.0
const SLIP_DRAG := 0.5
# Hors de la flaque, on freine plus vite (pas d'arret sec a la fin)
const SLIP_AFTER_DRAG := 0.08
const SLIP_MAX_FACTOR := 1.35
const SLIP_MIN_SPEED := 55.0
const SLIP_AFTER := 0.7
const SLIP_WOBBLE := 0.22

## Produit du dessus ("" si rien) ; carried_list contient toute la pile
var carried := ""
var carried_list: Array[String] = []
var carry_capacity := 1
var boost_time := 0.0
# Sac a dos : temps restant, Gordon porte BACKPACK_CAPACITY produits
var backpack_time := 0.0
# Tenue des produits devant Gordon, selon l'animation affichee (centres,
# origine aux pieds, regard a droite ; x inverses si le sprite est retourne).
# "one" : un produit [Carry] ; "two" : [Carry, CarrySecond]
const HOLD_FRONT := {
	"one": [Vector2(-1, -8)], "one_paws": [Vector2(-8, -7), Vector2(6, -7)],
	"two": [Vector2(6, -8), Vector2(-8, -8)], "two_paws": [Vector2(-15, -7), Vector2(13, -7)],
}
const HOLD_POSES := {
	"idle": HOLD_FRONT,
	"walk_down": HOLD_FRONT,
	"walk_right": {
		"one": [Vector2(8, -8)], "one_paws": [Vector2(3, -5)],
		"two": [Vector2(9, -8), Vector2(-3, -8)], "two_paws": [Vector2(3, -5)],
	},
	# De dos : le produit depasse sur le cote, pattes cachees
	"walk_up": {
		"one": [Vector2(10, -8)], "one_paws": [],
		"two": [Vector2(10, -8), Vector2(-10, -8)], "two_paws": [],
	},
}
const BOOST_TINT := Color(1.15, 1.1, 0.9)
var slippery := false:
	set(value):
		if value and !slippery:
			_enter_puddle()
		slippery = value
# Journee de verglas : sol glissant partout (sans plouf) et lancers plus longs
const ICE_THROW := 1.1
var icy := false
# Temps de glisse restant apres la sortie de la flaque
var _slip_time := 0.0
var _wobble := 0.0
var facing := Vector2.DOWN
var frozen := false
# Dash coupe au step 2 (quai) : rien a courir entre la file et les camions
var dash_enabled := true
# Colis du quai en main : il n'est pas sur la pile mais se lance aussi
var holds_load := false
# Charge lourde (colis geant au quai) : facteur sur la vitesse
var carry_factor := 1.0
# Cartes d'amelioration (apply_upgrades) : vitesse et mains sans sac a dos
var speed_factor := 1.0
var base_capacity := 1

var _dash_time := 0.0
var _dash_cooldown := 0.0
var _dash_dir := Vector2.DOWN
var _ghost_timer := 0.0
var _charging := false
var throw_charge := 0.0

const SCENE := "res://src/Actors/Players/Gordon.tscn"

var _boost_trail := 0.0
# Noeuds de Gordon.tscn (origine aux pieds : le tri en Y se fait sur les pieds)
@onready var _sprite: AnimatedSprite2D = $Sprite
# Produits tenus : derriere le corps de dos, devant sinon
@onready var _hands: Node2D = $Hands
# Produit du dessus (carried), dessine devant
@onready var _carry: Sprite2D = $Hands/Carry
# Sac a dos : le premier pris, dans l'autre main
@onready var _carry_second: Sprite2D = $Hands/CarrySecond
@onready var _paws: Node2D = $Hands/Paws
@onready var _gauge: Node2D = $ThrowGauge


## Gordon pret a ajouter a la scene
static func create() -> Gordon:
	return load(SCENE).instantiate()


func _ready() -> void:
	# couche 2 : mouton endormi (on peut le traverser en dash)
	set_collision_mask_value(2, true)
	_sprite.material = Cosmetics.outfit_material()
	_sprite.play("idle")


func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if !frozen:
		input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if Input.is_action_just_pressed("dash") and dash_enabled:
			_start_dash(input)
	_update_throw(delta)
	_update_bonuses(delta)
	set_collision_mask_value(2, _dash_time <= 0.0)
	var boost := BOOST_FACTOR if boost_time > 0.0 else 1.0
	var speed := SPEED * boost * carry_factor * speed_factor * (CHARGE_SPEED_FACTOR if _charging else 1.0)
	_dash_cooldown = max(0.0, _dash_cooldown - delta)
	if _dash_time > 0.0:
		_dash_time -= delta
		velocity = _dash_dir * DASH_SPEED * boost
		_ghost_timer -= delta
		if _ghost_timer <= 0.0:
			_ghost_timer = 0.04
			_spawn_ghost(Color(0.6, 0.8, 1.6, 0.6))
		if _dash_time <= 0.0:
			velocity = _dash_dir * SPEED * boost
	else:
		if slippery or icy:
			_slip_time = SLIP_AFTER
		else:
			_slip_time = maxf(0.0, _slip_time - delta)
		if _slip_time > 0.0:
			_slide(input, speed, delta)
		else:
			velocity = velocity.move_toward(input * speed, ACCEL * delta)
	var before := velocity
	move_and_slide()
	# Glissade contre un mur ou une etagere : on rebondit un peu
	if _slip_time > 0.0 and get_slide_collision_count() > 0:
		var normal := get_slide_collision(0).get_normal()
		velocity = before.bounce(normal) * 0.5
	_update_wobble(delta)
	_animate(input if _slip_time <= 0.0 else velocity / maxf(speed, 1.0))


# Sur le mouille : l'elan est conserve, la direction ne fait que l'infléchir
func _slide(input: Vector2, speed: float, delta: float) -> void:
	velocity += input * SLIP_STEER * delta
	if input.length() < 0.1:
		velocity *= pow(SLIP_DRAG if slippery or icy else SLIP_AFTER_DRAG, delta)
	velocity = velocity.limit_length(speed * SLIP_MAX_FACTOR)


# Entree dans la flaque : on est lance, plouf, gouttes
func _enter_puddle() -> void:
	if velocity.length() < SLIP_MIN_SPEED:
		velocity = (velocity.normalized() if velocity.length() > 1.0 else facing) * SLIP_MIN_SPEED
	GlobalAudio.play_sfx("action", 0.15, -2.0, 1.6)
	_splash()


func _splash() -> void:
	var parent := get_parent()
	if parent == null:
		return
	for i in 10:
		var drop := ColorRect.new()
		drop.size = Vector2(2, 2) if i % 3 else Vector2(1, 1)
		drop.color = Color(0.55, 0.78, 1.0) if i % 2 else Color(0.85, 0.95, 1.0)
		drop.position = position + Vector2(randf_range(-5, 5), -2)
		drop.z_index = 25
		drop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(drop)
		var end := drop.position + Vector2(randf_range(-14, 14), randf_range(-3, 4))
		var peak := randf_range(8, 16)
		var start := drop.position
		var tween := drop.create_tween()
		tween.tween_method(func(t: float): drop.position = start.lerp(end, t) + Vector2(0, -peak * 4.0 * t * (1.0 - t)), 0.0, 1.0, randf_range(0.3, 0.45))
		tween.parallel().tween_property(drop, "modulate:a", 0.0, 0.2).set_delay(0.2)
		tween.tween_callback(drop.queue_free)


# Gordon chancelle tant qu'il glisse
func _update_wobble(delta: float) -> void:
	if _slip_time > 0.0:
		_wobble += delta * 14.0
		_sprite.rotation = sin(_wobble) * SLIP_WOBBLE * clampf(velocity.length() / SPEED, 0.4, 1.0)
	elif _sprite.rotation != 0.0:
		_sprite.rotation = move_toward(_sprite.rotation, 0.0, delta * 3.0)


# Durees des bonus ; traînee doree tant que le cafe agit
func _update_bonuses(delta: float) -> void:
	if backpack_time > 0.0:
		backpack_time = maxf(0.0, backpack_time - delta)
		if backpack_time == 0.0:
			carry_capacity = base_capacity
	if boost_time > 0.0:
		boost_time = maxf(0.0, boost_time - delta)
		_boost_trail -= delta
		if _boost_trail <= 0.0 and velocity.length() > 20.0:
			_boost_trail = 0.08
			_spawn_ghost(Color(1.6, 1.3, 0.5, 0.45))
		if boost_time == 0.0:
			_sprite.modulate = _base_tint()


## Cartes d'amelioration de l'entrepot (baskets, grand sac)
func apply_upgrades() -> void:
	speed_factor = 1.0
	base_capacity = 1
	if GlobalGame.has_upgrade("sneakers"):
		speed_factor *= Upgrades.SNEAKERS_SPEED
	if GlobalGame.has_upgrade("big_bag"):
		speed_factor *= Upgrades.BIG_BAG_SPEED
		base_capacity = GlobalGame.BACKPACK_CAPACITY
	carry_capacity = GlobalGame.BACKPACK_CAPACITY if backpack_time > 0.0 else base_capacity


## Bouscule (T-Rex presse) : l'elan retombe tout seul
func bump(push: Vector2) -> void:
	velocity = push
	hurt_flash()


## Cafe : Gordon va plus vite pendant duration secondes
func boost(duration: float) -> void:
	boost_time = maxf(boost_time, duration)
	_sprite.modulate = _base_tint()
	Ui.pop(_sprite, 1.3)


func _update_throw(delta: float) -> void:
	if frozen or !(is_carrying() or holds_load):
		_cancel_charge()
		return
	if !_charging and Input.is_action_just_pressed("throw"):
		_charging = true
		throw_charge = 0.0
	if !_charging:
		return
	if Input.is_action_pressed("throw"):
		throw_charge = minf(1.0, throw_charge + delta / THROW_CHARGE_TIME)
		_gauge.queue_redraw()
		return
	var distance := get_throw_distance()
	_cancel_charge()
	throw_released.emit(distance)


func _cancel_charge() -> void:
	if _charging:
		_charging = false
		throw_charge = 0.0
		_gauge.queue_redraw()


func is_charging() -> bool:
	return _charging


func get_throw_distance() -> float:
	return lerpf(THROW_MIN, THROW_MAX, throw_charge) * (ICE_THROW if icy else 1.0)


func is_dashing() -> bool:
	return _dash_time > 0.0


func _start_dash(input: Vector2) -> void:
	if _dash_cooldown > 0.0:
		return
	_dash_dir = input.normalized() if input.length() > 0.1 else facing
	_dash_time = DASH_TIME
	_dash_cooldown = DASH_COOLDOWN + DASH_TIME
	_ghost_timer = 0.0
	GlobalAudio.play_sfx("ui_move", 0.1, -2.0, 0.7)


# Silhouette qui s'efface derriere Gordon pendant le dash
func _spawn_ghost(tint: Color) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var ghost := Sprite2D.new()
	ghost.texture = _sprite.sprite_frames.get_frame_texture(_sprite.animation, _sprite.frame)
	ghost.flip_h = _sprite.flip_h
	# Origine aux pieds, comme Gordon, pour le tri en Y
	# un pixel plus haut : dessinee derriere Gordon
	ghost.position = position - Vector2(0, 1)
	ghost.offset = _sprite.position + Vector2(0, 1)
	# Gordon est reduit au quai : la silhouette aussi
	ghost.scale = scale
	ghost.modulate = tint
	ghost.material = _sprite.material
	parent.add_child(ghost)
	var tween := ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, 0.2)
	tween.tween_callback(ghost.queue_free)


func _animate(input: Vector2) -> void:
	_play_animation(input)
	_place_hands()


func _play_animation(input: Vector2) -> void:
	if is_dashing():
		input = _dash_dir
	if input.length() < 0.1:
		if facing == Vector2.UP:
			_sprite.play("walk_up")
			_sprite.stop()
			_sprite.frame = 0
		else:
			_sprite.play("idle")
		return
	# La direction dominante choisit l'animation
	if abs(input.x) >= abs(input.y):
		facing = Vector2.RIGHT if input.x > 0 else Vector2.LEFT
		_sprite.play("walk_right")
		_sprite.flip_h = input.x < 0
	else:
		facing = Vector2.DOWN if input.y > 0 else Vector2.UP
		_sprite.play("walk_down" if input.y > 0 else "walk_up")


## Ajoute un produit sur la pile (le dessus si Gordon en porte deja un)
func take(product: String) -> void:
	carried_list.append(product)
	_refresh_carry()
	Ui.pop(_carry, 1.6)


## Sac a dos : porte 2 produits pendant duration secondes
func equip_backpack(duration: float) -> void:
	backpack_time = maxf(backpack_time, duration)
	carry_capacity = GlobalGame.BACKPACK_CAPACITY
	Ui.pop(_sprite, 1.3)


## Retire un produit precis de la pile (le plus haut s'il y en a deux)
func drop_product(product: String) -> bool:
	var index := carried_list.rfind(product)
	if index == -1:
		return false
	carried_list.remove_at(index)
	_refresh_carry()
	return true


## Retire le produit du dessus
func drop() -> void:
	if !carried_list.is_empty():
		carried_list.pop_back()
	_refresh_carry()


func _refresh_carry() -> void:
	carried = "" if carried_list.is_empty() else carried_list[-1]
	_carry_second.visible = carried_list.size() > 1
	if carried_list.size() > 0:
		_carry.texture = Ui.product_texture(carried)
	if carried_list.size() > 1:
		_carry_second.texture = Ui.product_texture(carried_list[0])
	_place_hands()


# Place produits et pattes d'apres l'animation affichee (pas facing : a l'arret
# apres une marche de cote, le sprite est de face)
func _place_hands() -> void:
	_hands.visible = !carried_list.is_empty()
	if !_hands.visible:
		return
	var pose := _hold_pose()
	var key := "two" if carried_list.size() > 1 else "one"
	var mirror := _hold_mirror()
	var centers: Array = pose[key]
	_carry.position = centers[0] * mirror
	if centers.size() > 1:
		_carry_second.position = centers[1] * mirror
	var paws: Array[Vector2] = []
	for point: Vector2 in pose[key + "_paws"]:
		paws.append(point * mirror)
	_paws.points = paws
	_order_hands(is_seen_from_behind())
	_hands.position.y = _step_bob()


func _hold_pose() -> Dictionary:
	return HOLD_POSES.get(String(_sprite.animation), HOLD_FRONT)


func _hold_mirror() -> Vector2:
	return Vector2(-1, 1) if _sprite.flip_h else Vector2.ONE


# Balancement de marche
func _step_bob() -> float:
	var step := _sprite.is_playing() and String(_sprite.animation).begins_with("walk") and _sprite.frame % 4 < 2
	return -1.0 if step else 0.0


## Gordon vu de dos : ce qu'il tient passe derriere lui
func is_seen_from_behind() -> bool:
	return String(_sprite.animation) == "walk_up"


## Centre d'un objet tenu a une place (origine aux pieds, avant echelle) : sert
## au colis du quai, qui n'est pas un enfant de Gordon
func get_hold_point() -> Vector2:
	var centers: Array = _hold_pose()["one"]
	return centers[0] * _hold_mirror() + Vector2(0, _step_bob())


## Pattes posees sur cet objet, relatives a son centre (vide de dos)
func get_hold_paws() -> Array[Vector2]:
	var pose := _hold_pose()
	var centers: Array = pose["one"]
	var paws: Array[Vector2] = []
	for point: Vector2 in pose["one_paws"]:
		paws.append((point - centers[0]) * _hold_mirror())
	return paws


# De dos, les mains passent derriere le corps (mais restent devant l'ombre)
func _order_hands(behind: bool) -> void:
	var hands := _hands.get_index()
	var body := _sprite.get_index()
	if (hands < body) == behind:
		return
	# Echanger les deux voisins : Hands passe juste avant ou juste apres Sprite
	move_child(_hands, body)


func is_carrying() -> bool:
	return carried != ""


func can_take() -> bool:
	return carried_list.size() < carry_capacity


func carry_count() -> int:
	return carried_list.size()


## Position du produit du dessus (depart des lancers)
func get_carry_position() -> Vector2:
	return _carry.global_position


# Teinte doree tant que le cafe agit, sinon normale
func _base_tint() -> Color:
	return BOOST_TINT if boost_time > 0.0 else Color.WHITE


func hurt_flash() -> void:
	var tween := create_tween()
	for i in 3:
		tween.tween_property(_sprite, "modulate", Color(1.8, 0.6, 0.6), 0.06)
		tween.tween_property(_sprite, "modulate", _base_tint(), 0.06)
	# Le cafe a pu finir pendant le clignotement
	tween.tween_callback(func(): _sprite.modulate = _base_tint())
