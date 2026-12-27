class_name FloorItem
extends Node2D

## Produit pose ou lance par terre. Dans l'entrepot il disparait apres
## `lifetime` secondes (0 = jamais, zone de test des touches).

signal expired

const SCENE := "res://src/Actors/Props/FloorItem.tscn"
const BLINK_TIME := 5.0

var product := ""
var lifetime := 0.0
# Journee d'inspection : temps passe au sol, et amende deja comptee
var age := 0.0
var fined := false

@onready var icon: Sprite2D = $Icon


static func create(p: String) -> FloorItem:
	var item: FloorItem = load(SCENE).instantiate()
	item.product = p
	return item


func _ready() -> void:
	icon.texture = Ui.product_texture(product)
	set_process(lifetime > 0.0)


func _process(delta: float) -> void:
	lifetime -= delta
	if lifetime < BLINK_TIME:
		icon.visible = fmod(lifetime, 0.3) > 0.12
	if lifetime <= 0.0:
		set_process(false)
		expire()


## Retire le produit et previent la scene
func expire() -> void:
	expired.emit()
	queue_free()
