class_name Busted
extends CanvasLayer

## Arrestation au step 3 : la scene (HUD compris) passe en gris, une voiture de
## police rejoint le vehicule, puis GAME OVER. Police et texte sont dessines
## au-dessus du voile, donc en couleur.

signal finished

const ARRIVAL := 1.8
const HOLD := 2.2
# Depart hors ecran et arret pres du vehicule, depuis le centre de celui-ci
const START_DISTANCE := 500.0
const STOP_DISTANCE := 26.0
const BLINK := 0.18

# Position du vehicule arrete, en coordonnees d'ecran
var target := Vector2.ZERO
var _from := Vector2.DOWN
var _time := 0.0
var _police: Sprite2D
var _title: Label
var _done := false


func _init(vehicle_at := Vector2.ZERO, came_from := Vector2.DOWN) -> void:
	layer = 16
	target = vehicle_at
	_from = came_from


func _ready() -> void:
	var veil := ColorRect.new()
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	var material := ShaderMaterial.new()
	material.shader = load("res://src/Levels/City/greyscale.gdshader")
	veil.material = material
	add_child(veil)
	_police = Sprite2D.new()
	_police.texture = load("res://src/Levels/City/police.png")
	_police.hframes = 2
	# Meme echelle que le monde vu par la camera
	_police.scale = Vector2(City.ZOOM, City.ZOOM)
	# Le sprite regarde vers le haut : nez vers le vehicule
	_police.rotation = (-_from).angle() + PI / 2
	add_child(_police)
	_title = Ui.title("BUSTED", 24, Ui.COLOR_RED)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.size = Vector2(480, 32)
	# Du cote oppose au vehicule, pour ne pas le cacher
	_title.position = Vector2(0, 60 if target.y > 135 else 180)
	_title.visible = false
	add_child(_title)
	advance(0.0)


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	_time += delta
	var frame := int(_time / BLINK) % 2
	if frame != _police.frame:
		_police.frame = frame
		if _time < ARRIVAL:
			GlobalAudio.play_sfx("tick")
	var t := ease(clampf(_time / ARRIVAL, 0.0, 1.0), 0.4)
	_police.position = (target + _from * lerpf(START_DISTANCE, STOP_DISTANCE * City.ZOOM, t)).round()
	if _time >= ARRIVAL and !_title.visible:
		_title.visible = true
		GlobalAudio.play_jingle("game_over")
	if _time >= ARRIVAL + HOLD and !_done:
		_done = true
		finished.emit()


func police_position() -> Vector2:
	return _police.position


func title_visible() -> bool:
	return _title.visible
