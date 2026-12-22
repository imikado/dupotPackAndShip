class_name Vehicle
extends StaticBody2D

## Vehicule de livraison gare au quai du step 2 : vu de profil (vers la
## droite, cul vers l'allee de chargement), on y charge les colis apportes
## a la main ou au transpalette. Capacite (colis) et agilite (conduite en
## ville, step 3) selon le type (GlobalGame.VEHICLES).

const SCENE := "res://src/Actors/Props/Vehicle.tscn"

var kind := "truck_med"
var capacity := 4
var agility := 1.0
# Colis charges (invisibles, a l'interieur du vehicule)
var loaded: Array[Box] = []

@onready var _sprite: Sprite2D = $Sprite
@onready var _collision: CollisionShape2D = $Collision
@onready var _label: Label = $LoadLabel


static func create() -> Vehicle:
	return load(SCENE).instantiate()


## A appeler avant add_child : choisit le sprite et les caracteristiques
func setup(vehicle_kind: String) -> void:
	kind = vehicle_kind
	var info: Dictionary = GlobalGame.VEHICLES[kind]
	capacity = info.capacity
	agility = info.agility


func _ready() -> void:
	_sprite.texture = load("res://src/Actors/Props/Vehicle/vehicle-%s-side.png" % kind)
	var size := _sprite.texture.get_size()
	_sprite.position = Vector2(0, -size.y / 2.0)
	_label.position = Vector2(-24, -size.y - 12)
	var shadow := get_node_or_null("Shadow") as PixelEllipse
	if shadow:
		shadow.radius = Vector2(size.x / 2.0 - 3.0, 3)
	# Collision : une bande au bas du vehicule, comme les armoires
	var rect := RectangleShape2D.new()
	rect.size = Vector2(size.x - 6, 14)
	_collision.shape = rect
	_collision.position = Vector2(0, -7)
	_refresh_label()


func get_width() -> float:
	return _sprite.texture.get_size().x


func is_full() -> bool:
	return loaded.size() >= capacity


## Charge le colis s'il reste de la place (le colis disparait dans le vehicule)
func load_box(box: Box) -> bool:
	if is_full():
		return false
	loaded.append(box)
	box.visible = false
	_refresh_label()
	Ui.pop(_sprite, 1.15, 0.2)
	return true


## Chiffre d'affaires des colis charges
func ca_loaded() -> int:
	var total := 0
	for box in loaded:
		total += box.ca
	return total


## Active ou coupe la collision (coupee pendant l'entree et le depart pour
## ne pas bloquer Gordon sur le trajet)
func set_solid(on: bool) -> void:
	_collision.set_deferred("disabled", !on)


## Vehicule plein : il roule vers l'avant et sort de l'ecran par la droite
## (deja en vue de profil)
func depart_right() -> void:
	set_solid(false)
	_label.visible = false
	var tween := create_tween()
	tween.tween_property(self, "position:x", 500.0 + get_width(), 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)


func _refresh_label() -> void:
	_label.text = "%d/%d" % [loaded.size(), capacity]
	_label.add_theme_color_override("font_color", Ui.COLOR_GOLD if is_full() else Ui.COLOR_TEXT)
