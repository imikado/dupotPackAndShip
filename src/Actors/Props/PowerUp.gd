class_name PowerUp
extends Node2D

## Bonus pose au sol (cafe, gants, horloge, coeur) : flotte et scintille,
## clignote ses 3 dernieres secondes puis disparait (signal expired).
## Origine au sol, pour le tri en Y du monde.

signal expired

const BLINK_TIME := 3.0

const SCENE := "res://src/Actors/Props/PowerUp.tscn"

var kind := ""
var _life := 0.0
var _collected := false

@onready var _halo: Node2D = $Halo
@onready var _icon: Sprite2D = $Icon


## Bonus pret a ajouter a la scene (k = coffee, clock, heart)
static func create(k: String) -> PowerUp:
	var powerup: PowerUp = load(SCENE).instantiate()
	powerup.kind = k
	return powerup


func _ready() -> void:
	_life = GlobalGame.POWERUP_LIFETIME
	_icon.texture = load("res://src/Actors/Props/PowerUp/powerup-%s.png" % kind)
	var rest := _icon.position.y
	var bob := _icon.create_tween().set_loops()
	bob.tween_property(_icon, "position:y", rest - 3.0, 0.4).set_trans(Tween.TRANS_SINE)
	bob.tween_property(_icon, "position:y", rest, 0.4).set_trans(Tween.TRANS_SINE)
	Ui.pop(_icon, 1.8, 0.35)


func _process(delta: float) -> void:
	if _collected:
		return
	_life -= delta
	_halo.pulse = sin(_life * 6.0) * 1.5
	# Petit eclat blanc regulier sur l'icone
	_icon.modulate = Color(1.6, 1.6, 1.6) if fmod(_life, 1.2) < 0.08 else Color.WHITE
	if _life < BLINK_TIME:
		visible = fmod(_life, 0.25) > 0.1
	if _life <= 0.0:
		_collected = true
		expired.emit()
		queue_free()


## Ramasse : rebond puis disparition
func collect() -> void:
	if _collected:
		return
	_collected = true
	visible = true
	_halo.visible = false
	var tween := create_tween().set_parallel()
	tween.tween_property(_icon, "scale", Vector2(2, 2), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_icon, "position:y", _icon.position.y - 10.0, 0.2)
	tween.tween_property(_icon, "modulate:a", 0.0, 0.2).set_delay(0.1)
	tween.chain().tween_callback(queue_free)
