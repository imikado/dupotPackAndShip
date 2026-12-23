class_name Vehicle
extends StaticBody2D

## Vehicule de livraison gare au quai du step 2 : vu de profil (vers la
## droite, cul vers l'allee de chargement), on y charge les colis apportes
## a la main ou au transpalette. Capacite (colis)
## selon le type (GlobalGame.VEHICLES).

# Une scene par type de vehicule (sprites de profil animes)
const SCENES := {
	"car": "res://src/Actors/Props/Car.tscn",
	"truck_big": "res://src/Actors/Props/BigTruck.tscn",
	"truck_med": "res://src/Actors/Props/Truck.tscn",
	"scooter": "res://src/Actors/Props/Scooter.tscn",
}
static var _sizes := {}

# Emprise du vehicule (px du jeu), reglee dans chaque scene
@export var body_size := Vector2.ZERO

var kind := "truck_med"
var capacity := 4
# Colis charges (invisibles, a l'interieur du vehicule)
var loaded: Array[Box] = []

@onready var _sprite: Node2D = $Sprite
@onready var _collision: CollisionShape2D = $Collision
@onready var _label: Label = $LoadLabel


static func create(vehicle_kind := "car") -> Vehicle:
	return load(SCENES[vehicle_kind]).instantiate()


## Taille (largeur, hauteur) d un type de vehicule, sans le garer
static func size_of(vehicle_kind: String) -> Vector2:
	if !_sizes.has(vehicle_kind):
		var scene: Vehicle = load(SCENES[vehicle_kind]).instantiate()
		_sizes[vehicle_kind] = scene.body_size
		scene.free()
	return _sizes[vehicle_kind]


## A appeler avant add_child : choisit le sprite et les caracteristiques
func setup(vehicle_kind: String) -> void:
	kind = vehicle_kind
	capacity = GlobalGame.VEHICLES[kind].capacity


func _ready() -> void:
	_label.position = Vector2(-24, -body_size.y - 12)
	# Repere de couleur : fait le lien avec les points de la mini-carte
	# (enfant de l'etiquette, masque avec elle au depart)
	var swatch := ColorRect.new()
	swatch.name = "Swatch"
	swatch.color = GlobalGame.VEHICLES[kind].color
	swatch.position = Vector2(7, 4)
	swatch.size = Vector2(4, 4)
	swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_child(swatch)
	_refresh_label()


func get_width() -> float:
	return body_size.x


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
