class_name CityGordon
extends CharacterBody2D

## Gordon a pied en ville (step 3), vu a la verticale comme dans GTA 1 :
## position = son centre, tourne vers sa marche. Seuls les immeubles l'arretent
## ici ; les vehicules sont geres par City.

const SCENE := "res://src/Actors/Players/CityGordon.tscn"
const RADIUS := 4.0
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
# Image de marche, 0 a l'arret
var frame := 0
var _walk_time := 0.0

@onready var _sprite: Sprite2D = $Sprite


static func create() -> CityGordon:
	return (load(SCENE) as PackedScene).instantiate()


func _ready() -> void:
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
	_sprite.frame_coords = Vector2i(frame, int(carrying))
	# Le haut de l'image est l'avant
	_sprite.rotation = heading + PI / 2
