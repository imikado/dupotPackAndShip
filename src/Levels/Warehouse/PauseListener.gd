extends Node

## Ecoute la touche pause meme quand l'arbre est en pause (process ALWAYS
## dans la scene)

signal toggled


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		toggled.emit()
