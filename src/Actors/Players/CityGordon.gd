class_name CityGordon
extends CharacterBody2D

## Gordon a pied en ville (step 3), vu a la verticale comme dans GTA 1 :
## position = son centre, tourne vers sa marche. Seuls les immeubles l'arretent
## ici ; les vehicules sont geres par City.

const SCENE := "res://src/Actors/Players/CityGordon.tscn"
const RADIUS := 4.0
# Chute du scooter : images a terre et se relevant de sa planche
const WALK_SHEET := preload("res://src/Actors/Players/Gordon/city-walk.png")
const SCOOTER_SHEET := preload("res://src/Actors/Players/Gordon/city-scooter.png")

enum Pose { WALK, THROWN, DOWN, RISING }
const SPEED := 70.0

# Vitesse de rotation (rad/s) et images de marche par seconde
const TURN := 14.0
const WALK_FPS := 8.0

# Un colis dans les bras : ligne 2 de la planche
var carrying := false:
	set(value):
		carrying = value
		_show_frame()
# Cap en radians, 0 = est, comme CityVehicle.heading
var heading := 0.0:
	set(value):
		heading = value
		_show_frame()
var pose := Pose.WALK:
	set(value):
		pose = value
		_show_frame()
# Image de marche, 0 a l'arret
var frame := 0
var _walk_time := 0.0

@onready var _sprite: Sprite2D = $Sprite


static func create() -> CityGordon:
	return (load(SCENE) as PackedScene).instantiate()


func _ready() -> void:
	_sprite.material = Cosmetics.outfit_material()
	_show_frame()


## Une image de marche : input de longueur 1 au plus
func walk(delta: float, input: Vector2) -> void:
	velocity = input.limit_length(1.0) * SPEED
	var hit := move_and_collide(velocity * delta)
	if hit:
		move_and_collide(hit.get_remainder().slide(hit.get_normal()))
	_animate(delta, input)


func _animate(delta: float, input: Vector2) -> void:
	if input.length() < 0.1:
		_walk_time = 0.0
		frame = 0
	else:
		_walk_time += delta
		frame = int(_walk_time * WALK_FPS) % 4
		heading = rotate_toward(heading, input.angle(), TURN * delta)
	_show_frame()


func _show_frame() -> void:
	if _sprite == null:
		return
	var walking := pose == Pose.WALK
	var sheet: Texture2D = WALK_SHEET if walking else SCOOTER_SHEET
	if _sprite.texture != sheet:
		# La case doit rester valable pendant le changement de planche
		_sprite.frame = 0
		_sprite.texture = sheet
		_sprite.hframes = 4 if walking else 3
		_sprite.vframes = 2 if walking else 1
	if walking:
		_sprite.frame_coords = Vector2i(frame, int(carrying))
	else:
		_sprite.frame_coords = Vector2i(2 if pose == Pose.RISING else 1, 0)
	# Le haut de l'image est l'avant
	_sprite.rotation = heading + PI / 2
