class_name PowerUp
extends Node2D

## Bonus pose au sol (cafe, gants, horloge, coeur) : flotte et scintille,
## clignote ses 3 dernieres secondes puis disparait (signal expired).
## Origine au sol, pour le tri en Y du monde.

signal expired

const BLINK_TIME := 3.0

var kind := ""
var _icon: Sprite2D
var _halo: Halo
var _life := 0.0
var _collected := false


# Halo dore pulse derriere l'icone et ombre au sol
class Halo extends Node2D:
	var pulse := 0.0

	func _draw() -> void:
		Ui.draw_pixel_ellipse(self, Vector2(0, -1), 6.0, 2.5, Color(0, 0, 0, 0.35))
		var r := roundf(9.0 + pulse)
		Ui.draw_pixel_ellipse(self, Vector2(0, -11), r - 1.0, r - 1.0, Color(Ui.COLOR_GOLD, 0.18))
		Ui.draw_pixel_ellipse(self, Vector2(0, -11), r, r, Color(Ui.COLOR_GOLD, 0.5), true)


func _init(k: String) -> void:
	kind = k


func _ready() -> void:
	_life = GlobalGame.POWERUP_LIFETIME
	_halo = Halo.new()
	add_child(_halo)
	_icon = Sprite2D.new()
	_icon.texture = load("res://src/Actors/Props/PowerUp/powerup-%s.png" % kind)
	_icon.position = Vector2(0, -11)
	_icon.material = Ui.actor_outline("pickup")
	add_child(_icon)
	var bob := _icon.create_tween().set_loops()
	bob.tween_property(_icon, "position:y", -14.0, 0.4).set_trans(Tween.TRANS_SINE)
	bob.tween_property(_icon, "position:y", -11.0, 0.4).set_trans(Tween.TRANS_SINE)
	Ui.pop(_icon, 1.8, 0.35)


func _process(delta: float) -> void:
	if _collected:
		return
	_life -= delta
	_halo.pulse = sin(_life * 6.0) * 1.5
	_halo.queue_redraw()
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
