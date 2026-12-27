class_name GpsHud
extends Control

## GPS du step 3 : sous le panneau des feux, une epingle et la touche qui rouvre la carte ;
## en permanence, une fleche au bord du vehicule vers la destination, avec la
## distance par les rues.

const ICON_POS := Vector2(6, 48)
# Fleche : ecart au vehicule (pixels d'ecran), demi-longueur et demi-largeur
const ARROW_RADIUS := 30.0
const ARROW_LENGTH := 7.0
const ARROW_WIDTH := 6.0
# Ecart entre la pointe de la fleche et le texte de la distance
const DISTANCE_GAP := 3.0
# Pixels du monde pour un metre affiche
const PIXELS_PER_METER := 4.0

## Aide du bas de l'ecran : visible, fleche et distance restent au-dessus
var hint: Control

var _arrow := Vector2.ZERO
var _direction := Vector2.ZERO
var _key: Label
var _distance: Label


func _ready() -> void:
	_key = _label(ICON_POS + Vector2(10, -6), HORIZONTAL_ALIGNMENT_LEFT)
	_distance = _label(Vector2.ZERO, HORIZONTAL_ALIGNMENT_CENTER)


func _label(at: Vector2, alignment: HorizontalAlignment) -> Label:
	var label := Ui.label("", 8, Ui.COLOR_GOLD)
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 3)
	label.horizontal_alignment = alignment
	label.position = at
	label.size.x = 64
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label


## direction nulle : pas de fleche
func refresh(at := Vector2.ZERO, direction := Vector2.ZERO, distance := 0.0) -> void:
	_direction = direction
	if GlobalInput.last_device == GlobalInput.Device.TOUCH:
		_key.text = ""
	else:
		_key.text = GlobalInput.action_label("gps", GlobalInput.last_device)
	_distance.visible = direction != Vector2.ZERO
	if _distance.visible:
		_distance.text = tr("CITY_GPS_DISTANCE") % roundi(distance / PIXELS_PER_METER)
		_place(at)
	queue_redraw()


func _draw() -> void:
	# Epingle
	var color := Ui.COLOR_GOLD
	draw_rect(Rect2(ICON_POS + Vector2(1, 0), Vector2(5, 1)), color)
	draw_rect(Rect2(ICON_POS + Vector2(0, 1), Vector2(7, 4)), color)
	draw_rect(Rect2(ICON_POS + Vector2(1, 5), Vector2(5, 1)), color)
	draw_rect(Rect2(ICON_POS + Vector2(2, 6), Vector2(3, 2)), color)
	draw_rect(Rect2(ICON_POS + Vector2(3, 8), Vector2(1, 1)), color)
	draw_rect(Rect2(ICON_POS + Vector2(2, 2), Vector2(3, 2)), Ui.COLOR_OUTLINE)
	if _direction != Vector2.ZERO:
		var center := _arrow
		_draw_arrow(center, ARROW_LENGTH + 2.0, ARROW_WIDTH + 2.0, Ui.COLOR_OUTLINE)
		_draw_arrow(center, ARROW_LENGTH, ARROW_WIDTH, Ui.COLOR_GOLD)


## Pose la fleche puis la distance au-dela de sa pointe, a l'ecart selon la
## taille reelle du texte ; les deux sont ramenees ensemble dans l'ecran,
## au-dessus de l'aide
func _place(at: Vector2) -> void:
	_distance.size = _distance.get_combined_minimum_size()
	var half := _distance.size / 2.0
	var reach := absf(_direction.x) * half.x + absf(_direction.y) * half.y
	_arrow = (at + _direction * ARROW_RADIUS).round()
	var center := _arrow + _direction * (ARROW_LENGTH + DISTANCE_GAP + reach)
	_distance.position = (center - half).round()
	var bounds := arrow_rect().merge(Rect2(_distance.position, _distance.size))
	var screen := Ui.SCREEN
	if hint != null and hint.visible:
		screen.y = hint.position.y
	var shift := bounds.position.clamp(Vector2.ZERO, screen - bounds.size) - bounds.position
	_arrow += shift
	_distance.position += shift


## Emprise de la fleche, contour compris
func arrow_rect() -> Rect2:
	var reach := ARROW_LENGTH + 2.0
	return Rect2(_arrow - Vector2(reach, reach), Vector2(reach, reach) * 2.0)


## Triangle pointe vers _direction, rempli pixel par pixel
func _draw_arrow(center: Vector2, length: float, width: float, color: Color) -> void:
	var reach := int(maxf(length, width)) + 1
	for x in range(-reach, reach + 1):
		for y in range(-reach, reach + 1):
			var along := Vector2(x, y).dot(_direction)
			var across := absf(Vector2(x, y).dot(_direction.orthogonal()))
			if absf(along) <= length and across <= width * (length - along) / (2.0 * length):
				draw_rect(Rect2(center + Vector2(x, y), Vector2.ONE), color)
