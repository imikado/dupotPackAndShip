class_name Vehicle
extends StaticBody2D

## Vehicule de livraison gare au quai du step 2 : vu de profil (vers la
## droite, cul vers l'allee de chargement), on y charge les colis apportes
## a la main ou au chariot. Capacite (colis)
## selon le type (GlobalGame.VEHICLES).

# Une scene par type de vehicule (sprites de profil animes)
const SCENES := {
	"car": "res://src/Actors/Props/Car.tscn",
	"ecar": "res://src/Actors/Props/ECar.tscn",
	"truck_big": "res://src/Actors/Props/BigTruck.tscn",
	"truck_med": "res://src/Actors/Props/Truck.tscn",
	"scooter": "res://src/Actors/Props/Scooter.tscn",
}
static var _sizes := {}
# Jour entre le bas des chiffres du compteur et le haut de la caisse (le
# dessin depasse body_size de 2 px au plus)
const LABEL_GAP := 3.0
# Porte la regle de la tournee groupee (route_bonus)
const DOCK_SCRIPT := "res://src/Levels/LoadingDock.gd"

# Emprise du vehicule (px du jeu), reglee dans chaque scene
@export var body_size := Vector2.ZERO

var kind := "truck_med"
var capacity := 4
# Colis charges (invisibles, a l'interieur du vehicule)
var loaded: Array[Box] = []
# Vehicule presse (quai) : duree accordee, temps restant et jauge
var hurry_total := 0.0
var hurry_left := 0.0
var _hurry_bar: PixelBar = null
# Indicateur du quartier dominant (enfant de l'etiquette)
var _quarters: QuarterIcon = null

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
	Cosmetics.paint_sprite(_sprite)
	_place_label(1.0)
	# Repere de couleur : fait le lien avec les points de la mini-carte
	# (enfant de l'etiquette, masque avec elle au depart)
	var swatch := ColorRect.new()
	swatch.name = "Swatch"
	swatch.color = GlobalGame.VEHICLES[kind].color
	swatch.position = Vector2(7, 4)
	swatch.size = Vector2(4, 4)
	swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_child(swatch)
	# Quartier dominant, a droite du « n/cap »
	_quarters = QuarterIcon.new()
	_quarters.name = "Quarters"
	_quarters.position = Vector2(38, 2)
	_quarters.size = Vector2(9, 9)
	_quarters.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_child(_quarters)
	_refresh_label()


## Au quai dezoome : agrandit l'etiquette pour qu'elle reste lisible
## (a appeler apres add_child)
func set_text_scale(value: float) -> void:
	_place_label(value)


# Les chiffres de la police vont de 2 a 12 px sous le point de pose
func _place_label(value: float) -> void:
	_label.scale = Vector2.ONE * value
	_label.position = Vector2(-24 * value, -body_size.y - LABEL_GAP - 12 * value)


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


## Le vehicule est presse : jauge au-dessus de l'etiquette pendant `seconds`
func start_hurry(seconds: float) -> void:
	hurry_total = seconds
	hurry_left = seconds
	if _hurry_bar == null:
		_hurry_bar = PixelBar.new()
		_hurry_bar.show_numbers = false
		_hurry_bar.segment_size = 0.0
		_hurry_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# 1 px au-dessus des chiffres du compteur
		_hurry_bar.position = Vector2(-12, _label.position.y + 2 * _label.scale.y - 5)
		_hurry_bar.size = Vector2(24, 4)
		add_child(_hurry_bar)
	_hurry_bar.max_value = seconds
	_hurry_bar.value = seconds


func tick_hurry(delta: float) -> void:
	if hurry_left <= 0.0:
		return
	hurry_left = maxf(0.0, hurry_left - delta)
	_hurry_bar.value = hurry_left
	if hurry_left == 0.0:
		_hurry_bar.queue_free()
		_hurry_bar = null


func is_hurried() -> bool:
	return hurry_left > 0.0


## Active ou coupe la collision (coupee pendant l'entree et le depart pour
## ne pas bloquer Gordon sur le trajet)
func set_solid(on: bool) -> void:
	_collision.set_deferred("disabled", !on)


## Vehicule plein : il roule vers l'avant et sort de l'ecran par la droite
## (deja en vue de profil)
func depart_right(exit_x := 500.0) -> void:
	set_solid(false)
	_label.visible = false
	if _hurry_bar != null:
		_hurry_bar.visible = false
	var tween := create_tween()
	tween.tween_property(self, "position:x", exit_x + get_width(), 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)


func _refresh_label() -> void:
	_label.text = "%d/%d" % [loaded.size(), capacity]
	_label.add_theme_color_override("font_color", Ui.COLOR_GOLD if is_full() else Ui.COLOR_TEXT)
	_refresh_quarters()


## Quartier le plus demande par les colis charges (egalite : le premier
## charge), dore si le bonus de tournee groupee est acquis
func _refresh_quarters() -> void:
	_quarters.visible = !loaded.is_empty()
	var addresses: Array[Vector2] = []
	var counts := {}
	for box in loaded:
		addresses.append(box.address)
		var q := CityLayout.quarter(box.address)
		counts[q] = int(counts.get(q, 0)) + 1
	var best := 0
	for address in addresses:
		var q := CityLayout.quarter(address)
		if counts[q] > best:
			best = counts[q]
			_quarters.dominant = q
	_quarters.grouped = load(DOCK_SCRIPT).route_bonus(addresses) > 0
	_quarters.queue_redraw()


## Les 4 quartiers de la ville en 2x2, le dominant allume
class QuarterIcon extends Control:
	var dominant := Vector2i.ZERO
	var grouped := false


	func _draw() -> void:
		for x in 2:
			for y in 2:
				var color := Ui.COLOR_OUTLINE
				if Vector2i(x, y) == dominant:
					color = Ui.COLOR_GOLD if grouped else Ui.COLOR_DIM
				draw_rect(Rect2(Vector2(x, y) * 5.0, Vector2(4, 4)), color)
