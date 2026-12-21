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
	boxes.append(box)
	box.visible = true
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


## Place du colis i sur les fourches (petite pile, comme au quai)
func _stack_slot(i: int) -> Vector2:
	return position + Vector2(float(i % 2) * 2.0, -16.0 - 6.0 * i)
