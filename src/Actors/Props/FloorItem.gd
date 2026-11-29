class_name FloorItem
extends Node2D

## Produit pose ou lance par terre, a ramasser plus tard (origine au sol)

const SCENE := "res://src/Actors/Props/FloorItem.tscn"

var product := ""

@onready var icon: Sprite2D = $Icon


static func create(p: String) -> FloorItem:
	var item: FloorItem = load(SCENE).instantiate()
	item.product = p
	return item


func _ready() -> void:
	icon.texture = Ui.product_texture(product)
