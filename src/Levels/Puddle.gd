class_name Puddle
extends Node2D

## Flaque au sol (evenement) : Gordon y glisse (Gordon.slippery). Apparait
## en fondu, disparait apres GlobalGame.PUDDLE_TIME (signal finished).
## A ajouter dans une couche sol (apres le sol, avant le monde trie en Y), dans
## le meme repere que Gordon : contains() compare a position.

signal finished

const RADIUS := Vector2(18, 7)
const FADE := 0.4

const SCENE := "res://src/Levels/Puddle.tscn"

var _done := false


static func create() -> Puddle:
	return load(SCENE).instantiate()


func _ready() -> void:
	modulate.a = 0.0
	scale = Vector2(0.4, 0.4)
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 1.0, FADE)
	tween.parallel().tween_property(self, "scale", Vector2.ONE, FADE).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(maxf(0.0, GlobalGame.PUDDLE_TIME - 2.0 * FADE))
	tween.tween_callback(func(): _done = true)
	tween.tween_property(self, "modulate:a", 0.0, FADE)
	tween.tween_callback(func():
		finished.emit()
		queue_free())


## Le point (pieds de Gordon) est-il dans l'ellipse de la flaque ?
func contains(point: Vector2) -> bool:
	if _done:
		return false
	var d := (point - position) / RADIUS
	return d.length_squared() <= 1.0
