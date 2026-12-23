class_name MiniMap
extends Control

## Mini-carte de la ville : mini representation de la grille de rues avec
## le depot (carre or). Step 2 : le colis porte clignote en or. Step 3 : un
## repere par client (clignotant si `blink`, eteint une fois livre) et la
## position du joueur en blanc avec son cap. Aucun itineraire : au joueur
## de choisir son chemin.

const SIZE := Vector2(92, 62)
# Marge interieure du cadre : les adresses sont mappees dans map_size - 2*INSET
const INSET := 4.0
const WAREHOUSE_POS := Vector2(0.05, 0.95)
const ROAD := Color(0.16, 0.2, 0.34)
const BG := Color(0.03, 0.05, 0.14, 0.85)
const DONE := Color(0.27, 0.29, 0.38)

# Reglables avant l'ajout a l'arbre : taille, rues (abscisses normalisees,
# les memes en x et en y) et position du depot
var map_size := SIZE
var grid: Array[float] = [0.25, 0.5, 0.75]
var depot := WAREHOUSE_POS
# Step 2 : colis a charger
var boxes: Array[Box] = []
var carried: Box = null
# Step 3 : clients {pos: Vector2 normalise, color: Color, done: bool, blink: bool}
var marks: Array[Dictionary] = []
# Step 3 : position du joueur et cap (radians)
var player := Vector2(-1, -1)
var heading := 0.0

var _blink := 0.0


func _ready() -> void:
	custom_minimum_size = map_size
	size = map_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_blink += delta
	if carried != null or player.x >= 0.0:
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, map_size), BG)
	for line in grid:
		var p := _map_pos(Vector2(line, line)).round()
		draw_rect(Rect2(Vector2(p.x - 1, 2), Vector2(2, map_size.y - 4)), ROAD)
		draw_rect(Rect2(Vector2(2, p.y - 1), Vector2(map_size.x - 4, 2)), ROAD)
	draw_rect(Rect2(_map_pos(depot) - Vector2(2, 2), Vector2(5, 5)), Ui.COLOR_GOLD)
	var on := fmod(_blink, 0.6) < 0.4
	for mark in marks:
		var p := _map_pos(mark.pos)
		var color: Color = DONE if mark.done else mark.color
		if !mark.done and mark.get("blink", false) and !on:
			color = color.darkened(0.55)
		draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), color)
	for box in boxes:
		if !is_instance_valid(box) or box == carried:
			continue
		var p := _map_pos(box.address)
		draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), Ui.COLOR_RED)
	# Colis porte : son adresse clignote en or meme si la file n'est pas
	# montee sur la carte (jeu sur la memoire)
	if carried != null and is_instance_valid(carried):
		var p := _map_pos(carried.address)
		if fmod(_blink, 0.6) < 0.3:
			draw_rect(Rect2(p - Vector2(2, 2), Vector2(5, 5)), Ui.COLOR_GOLD)
	if player.x >= 0.0:
		var p := _map_pos(player)
		draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), Color.WHITE)
		var nose := (p + Vector2.from_angle(heading) * 3.0).round()
		draw_rect(Rect2(nose, Vector2(1, 1)), Color.WHITE)
	draw_rect(Rect2(Vector2.ZERO, map_size), Ui.COLOR_OUTLINE, false, 1.0)


func _map_pos(address: Vector2) -> Vector2:
	return Vector2(INSET, INSET) + address * (map_size - Vector2(INSET * 2.0, INSET * 2.0))
