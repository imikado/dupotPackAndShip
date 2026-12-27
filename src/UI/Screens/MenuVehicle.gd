class_name MenuVehicle
extends Node2D

## Camion du titre (MenuTruck.tscn, tourne vers la droite). L'origine est le
## coin haut gauche du vehicule.

## Decalage vertical de la caisse dans chaque image (vibration du moteur)
@export var bob: Array[float] = [0.0]
@export var fps_driving := 12.0
@export var fps_parked := 5.0

var driving := false
var _phase := 0.0
@onready var _sprite: Sprite2D = %Sprite
# Decor porte par la caisse, qui suit les vibrations de la caisse
@onready var _sign: Node2D = %Sign
@onready var _sign_y: float = _sign.position.y


func _process(delta: float) -> void:
	_phase = fmod(_phase + delta * (fps_driving if driving else fps_parked), bob.size())
	_sprite.frame = int(_phase)
	_sign.position.y = _sign_y + bob[_sprite.frame]
