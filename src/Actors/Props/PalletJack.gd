class_name PalletJack
extends Node2D

## Transpalette pousse par Gordon au step 2 : porte au plus 3 colis empiles
## sur ses fourches, puis les decharge dans un vehicule gare a cote.

const SCENE := "res://src/Actors/Props/PalletJack.tscn"
const CAPACITY := 3

var boxes: Array[Box] = []

@onready var _sprite: Sprite2D = $Sprite


static func create() -> PalletJack:
	return load(SCENE).instantiate()


func add_box(box: Box) -> bool:
	if boxes.size() >= CAPACITY:
		return false
	# Le colis devient enfant du transpalette : il suit ses deplacements et
	# passe dans le bon ordre de tri en Y (devant le transpalette, entre
	# Gordon et les vehicules)
	if box.get_parent() != self:
		if box.get_parent() != null:
			box.get_parent().remove_child(box)
		add_child(box)
	boxes.append(box)
	box.visible = true
	box.position = Vector2.ZERO
	_refresh_stack()
	Ui.pop(_sprite, 1.15, 0.2)
	return true


func is_full() -> bool:
	return boxes.size() >= CAPACITY


func is_empty() -> bool:
	return boxes.is_empty()


## Transfere autant de colis que le vehicule peut en prendre ; renvoie le nombre
func unload_into(vehicle: Vehicle) -> int:
	var count := 0
	for box in boxes.duplicate():
		if !vehicle.load_box(box):
			break
		boxes.erase(box)
		count += 1
	_refresh_stack()
	return count


func _refresh_stack() -> void:
	for i in boxes.size():
		boxes[i].position = _stack_slot(i)
		boxes[i].z_index = i


## Place du colis i sur les fourches (coordonnees locales du transpalette) :
## petit decalage lateral et 9 px visibles par colis pour lire la pile
func _stack_slot(i: int) -> Vector2:
	return Vector2(float(i) * 3.0 - 3.0, -22.0 - 9.0 * i)
