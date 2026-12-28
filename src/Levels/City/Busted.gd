class_name Busted
extends CanvasLayer

## Arrestation au step 3 : la scene (HUD compris) passe en gris, une voiture de
## police rejoint le vehicule et affiche l'amende, puis la tournee reprend. Police et texte sont dessines
## au-dessus du voile, donc en couleur.

signal finished

const ARRIVAL := 1.2
const HOLD := 1.4
# Depart hors ecran, depuis le centre du vehicule
const START_DISTANCE := 500.0
# Pixels pleins d'une image de police.png : ceux de la voiture
const POLICE_BODY := Vector2(54, 80)
const BLINK := 0.18

# Position du vehicule arrete, en coordonnees d'ecran
var target := Vector2.ZERO
# Sanction affichee sous le titre, deja traduite (a regler avant l'ajout)
var note := ""
var _note_label: Label
var _from := Vector2.DOWN
# Zoom de la camera au moment de l'arrestation
var _zoom := City.ZOOM
# Arret : distance entre les centres, en px du monde
var _stop := 0.0
var _time := 0.0
var _police: Sprite2D
var _title: Label
var _done := false


func _init(vehicle_at := Vector2.ZERO, came_from := Vector2.DOWN, zoom := City.ZOOM, stop := 30.0) -> void:
	layer = 16
	target = vehicle_at
	_from = came_from
	_zoom = zoom
	_stop = stop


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
	# La taille d'une voiture a l'ecran, au zoom de la camera
	_police.scale = City.body_half("car") * 2.0 / POLICE_BODY * _zoom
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
	_note_label = Ui.label(note, 8, Ui.COLOR_TEXT)
	_note_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note_label.size = Vector2(480, 16)
	_note_label.position = _title.position + Vector2(0, 32)
	_note_label.visible = false
	add_child(_note_label)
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
	_police.position = (target + _from * lerpf(START_DISTANCE, _stop * _zoom, t)).round()
	if _time >= ARRIVAL and !_title.visible:
		_title.visible = true
		_note_label.visible = true
		GlobalAudio.play_sfx("game_over")
	if _time >= ARRIVAL + HOLD and !_done:
		_done = true
		finished.emit()


## Taille de la carrosserie de la police a l'ecran
func police_size() -> Vector2:
	return POLICE_BODY * _police.scale


func police_position() -> Vector2:
	return _police.position


func title_visible() -> bool:
	return _title.visible
