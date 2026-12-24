class_name Forklift
extends Node2D

## Chariot elevateur du step 2 : porte au plus 3 colis empiles
## sur ses fourches, puis les decharge dans un vehicule gare a cote.

const SCENE := "res://src/Actors/Props/Forklift.tscn"
const CAPACITY := 3

# Position du conducteur dans la cabine : profil (tourne vers la droite), dos, face
const DRIVER_SIDE := Vector2(-4, -19)
const DRIVER_UP := Vector2(0, -21)
const DRIVER_DOWN := Vector2(0, -23)
# Part de l'image de Gordon visible au volant (tete et epaules)
const DRIVER_SIZE := Vector2(32, 23)
# En diagonale, l'autre axe doit dominer d'autant pour faire tourner l'engin
const TURN_BIAS := 1.2

const TEX_SIDE := preload("res://src/Actors/Props/Forklift/forklift.png")
const TEX_UP := preload("res://src/Actors/Props/Forklift/forklift-up.png")
const TEX_DOWN := preload("res://src/Actors/Props/Forklift/forklift-down.png")
const GORDON_FRAMES := preload("res://src/Actors/Players/Gordon/gordon_frames.tres")

# Emprise solide a l'arret, relative a la position : tout l'engin, fourches
# comprises, sauf le haut de la cage (tri en Y). De profil (cf. Forklift.tscn)
# puis de dos ou de face
const SOLID_RECT := Rect2(-20, -26, 40, 26)
const SOLID_RECT_VERTICAL := Rect2(-13, -30, 26, 30)

var boxes: Array[Box] = []
## Direction des fourches : RIGHT, LEFT, UP ou DOWN (cf. set_heading)
var heading := Vector2.RIGHT
# Image du conducteur de profil (celle de la scene)
var _driver_side: Texture2D

@onready var _sprite: Sprite2D = $Sprite
@onready var _driver: Sprite2D = $Driver
@onready var _collision: CollisionShape2D = $Body/Collision
@onready var _shadow: PixelEllipse = $Shadow


func _ready() -> void:
	_driver_side = _driver.texture
	# forme propre a ce chariot : elle change avec le sens
	_collision.shape = _collision.shape.duplicate()


static func create() -> Forklift:
	return load(SCENE).instantiate()


func add_box(box: Box) -> bool:
	if is_full() or blocks_stack():
		return false
	# Le colis devient enfant du chariot : il suit ses deplacements et
	# passe dans le bon ordre de tri en Y (devant le chariot, entre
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


## Un colis fragile au sommet : rien ne se pose dessus
func blocks_stack() -> bool:
	return !boxes.is_empty() and boxes[-1].kind == GlobalGame.OrderKind.FRAGILE


## Oriente l'engin, ses colis et son emprise selon l'axe dominant de dir
## (nul : ne change rien ; diagonale : garde l'axe actuel, sans clignoter)
func set_heading(dir: Vector2) -> void:
	if dir == Vector2.ZERO:
		return
	var vertical := heading.x == 0.0
	if vertical:
		vertical = absf(dir.x) <= absf(dir.y) * TURN_BIAS
	else:
		vertical = absf(dir.y) > absf(dir.x) * TURN_BIAS
	var next := Vector2(0, signf(dir.y)) if vertical else Vector2(signf(dir.x), 0)
	if next == heading:
		return
	heading = next
	_refresh_heading()


func _refresh_heading() -> void:
	var vertical := heading.x == 0.0
	var left := heading == Vector2.LEFT
	if vertical:
		_sprite.texture = TEX_UP if heading == Vector2.UP else TEX_DOWN
		_driver.texture = _driver_view("walk_up" if heading == Vector2.UP else "idle")
		_driver.position = DRIVER_UP if heading == Vector2.UP else DRIVER_DOWN
	else:
		_sprite.texture = TEX_SIDE
		_driver.texture = _driver_side
		_driver.position = Vector2(DRIVER_SIDE.x * heading.x, DRIVER_SIDE.y)
	_sprite.flip_h = left
	_driver.flip_h = left
	_sprite.position.y = -_sprite.texture.get_height() / 2.0
	_shadow.radius = Vector2(13 if vertical else 18, 3)
	var rect := _local_solid_rect()
	(_collision.shape as RectangleShape2D).size = rect.size
	_collision.position = rect.get_center()
	_refresh_stack()


# Premiere image de l'animation de Gordon, coupee aux epaules
func _driver_view(anim: String) -> AtlasTexture:
	var frame := GORDON_FRAMES.get_frame_texture(anim, 0) as AtlasTexture
	var view := AtlasTexture.new()
	view.atlas = frame.atlas
	view.region = Rect2(frame.region.position, DRIVER_SIZE)
	return view


func _local_solid_rect() -> Rect2:
	return SOLID_RECT_VERTICAL if heading.x == 0.0 else SOLID_RECT


## Affiche ou cache Gordon au volant
func set_driver(on: bool) -> void:
	_driver.visible = on


## Emprise solide en coordonnees du parent
func solid_rect() -> Rect2:
	var rect := _local_solid_rect()
	return Rect2(position + rect.position, rect.size)


## Solide a l'arret ; coupe au volant (Gordon est au meme point)
func set_solid(on: bool) -> void:
	_collision.set_deferred("disabled", !on)


## Choc : la pile tremble (le sprite seul, la position reste au jeu)
func bump() -> void:
	Ui.shake(_sprite, 3.0, 0.25)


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


# De dos, la pile passe derriere l'engin (avant le conducteur dans l'arbre) ;
# sinon devant. Pas de z_index negatif : le sol la cacherait
func _refresh_stack() -> void:
	var behind := heading == Vector2.UP
	for i in boxes.size():
		var box := boxes[i]
		box.position = _stack_slot(i)
		box.z_index = 0 if behind else i
		move_child(box, -1)
		if behind:
			move_child(box, _driver.get_index())


## Place du colis i sur les fourches (coordonnees locales du chariot) :
## a l'avant de l'engin, quelques px visibles par colis (reduit) pour lire la pile
func _stack_slot(i: int) -> Vector2:
	if heading == Vector2.UP:
		return Vector2(0, -38.0 - 7.0 * i)
	if heading == Vector2.DOWN:
		return Vector2(0, 1.0 - 6.0 * i)
	return Vector2(16.0 * heading.x, -10.0 - 7.0 * i)
