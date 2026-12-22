class_name MiniMap
extends Control

## Mini-carte de la ville : mini representation de la grille de rues avec
## l'entrepot (carre or). Step 2 : un point rouge par colis restant a
## charger, le colis porte clignote en or. Step 3 : repere par client
## (couleur de son vehicule, grise une fois livre), itineraire GPS en or,
## position du joueur en blanc. Cliquable / tactile pour choisir une
## destination (signal pressed_at, coordonnees normalisees 0-1).

signal pressed_at(norm: Vector2)

const SIZE := Vector2(92, 62)
# Marge interieure du cadre : les adresses sont mappees dans SIZE - 2*INSET
const INSET := 4.0
const WAREHOUSE_POS := Vector2(0.05, 0.95)
const ROAD := Color(0.16, 0.2, 0.34)
const BG := Color(0.03, 0.05, 0.14, 0.85)

# Step 2 : colis a charger
var boxes: Array[Box] = []
var carried: Box = null
# Step 3 : clients {pos: Vector2 normalise, color: Color, done: bool}
var marks: Array[Dictionary] = []
# Step 3 : itineraire GPS (points normalises) et position du joueur
var route: Array[Vector2] = []
var player := Vector2(-1, -1)

var _blink := 0.0


func _ready() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	_blink += get_process_delta_time()
	if carried != null or player.x >= 0.0:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pressed_at.emit(address_at(event.position))
	elif event is InputEventScreenTouch and event.pressed:
		pressed_at.emit(address_at(event.position))


## Adresse (0-1) sous un pixel de la carte : l'inverse de _map_pos, pour que
## le clic tombe sur le batiment dessine et non a cote
func address_at(pixel: Vector2) -> Vector2:
	return (pixel - Vector2(INSET, INSET)) / (SIZE - Vector2(INSET * 2.0, INSET * 2.0))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), BG)
	for i in range(1, 4):
		var x := float(SIZE.x) * i / 4.0
		draw_rect(Rect2(Vector2(x - 1, 2), Vector2(2, SIZE.y - 4)), ROAD)
		var y := float(SIZE.y) * i / 4.0
		draw_rect(Rect2(Vector2(2, y - 1), Vector2(SIZE.x - 4, 2)), ROAD)
	draw_rect(Rect2(_map_pos(WAREHOUSE_POS) - Vector2(2, 2), Vector2(5, 5)), Ui.COLOR_GOLD)
	# Itineraire GPS : segments axes par axes (la grille est orthogonale)
	for i in range(route.size() - 1):
		var a := _map_pos(route[i])
		var b := _map_pos(route[i + 1])
		if abs(a.x - b.x) < 0.5:
			draw_rect(Rect2(Vector2(a.x - 1, minf(a.y, b.y)), Vector2(2, absf(a.y - b.y) + 1)), Ui.COLOR_GOLD)
		else:
			draw_rect(Rect2(Vector2(minf(a.x, b.x), a.y - 1), Vector2(absf(a.x - b.x) + 1, 2)), Ui.COLOR_GOLD)
	for mark in marks:
		var p := _map_pos(mark.pos)
		var color: Color = mark.color if !mark.done else Color(0.35, 0.38, 0.5)
		draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), color)
	for box in boxes:
		if !is_instance_valid(box) or box == carried:
			continue
		var p := _map_pos(box.address)
		draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), Ui.COLOR_RED)
	# Colis porte : son adresse clignote en or meme si la file n'est pas
	# montee sur la carte (jeu sur la memoire) : le joueur repartit ses
	# colis par vehicule avant la livraison du step 3
	if carried != null and is_instance_valid(carried):
		var p := _map_pos(carried.address)
		if fmod(_blink, 0.6) < 0.3:
			draw_rect(Rect2(p - Vector2(2, 2), Vector2(5, 5)), Ui.COLOR_GOLD)
	if player.x >= 0.0:
		var p := _map_pos(player)
		draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), Color.WHITE)
	draw_rect(Rect2(Vector2.ZERO, SIZE), Ui.COLOR_OUTLINE, false, 1.0)


func _map_pos(address: Vector2) -> Vector2:
	return Vector2(INSET + address.x * (SIZE.x - INSET * 2.0), INSET + address.y * (SIZE.y - INSET * 2.0))
