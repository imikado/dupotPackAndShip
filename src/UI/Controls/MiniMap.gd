class_name MiniMap
extends Control

## Mini-carte de la ville, carree comme elle : grille de rues et depot (carre
## creux bleu). Step 2 : le colis porte clignote en or. Step 3 : un repere
## par client (clignotant si `blink`, eteint une fois livre), la position du
## joueur en blanc avec son cap, et un zoom continu qui se resserre a
## l'approche du client le plus proche. Aucun itineraire : au joueur de
## choisir son chemin.

const SIZE := Vector2(64, 64)
# Marge interieure du cadre : la ville entiere tient dans le carre restant
const INSET := 4.0
# Zoom : plus petite portion de ville montree (x3), part de la vue gardee
# entre vehicule et client de chaque bord, vitesse de lissage
const MIN_SPAN := 1.0 / 3.0
const ZOOM_MARGIN := 0.15
const ZOOM_SMOOTH := 4.0
const FULL_VIEW := Rect2(0, 0, 1, 1)
const DEPOT_COLOR := Color(0.35, 0.85, 1.0)
const ROAD := Color(0.16, 0.2, 0.34)
const BG := Color(0.03, 0.05, 0.14, 0.85)
const DONE := Color(0.27, 0.29, 0.38)

# Reglables avant l'ajout a l'arbre : taille, rues (abscisses normalisees,
# les memes en x et en y) et position du depot (ceux de la ville par defaut)
var map_size := SIZE
var grid: Array[float] = CityLayout.grid_lines()
var depot := CityLayout.depot_map_pos()
# Step 2 : colis a charger
var boxes: Array[Box] = []
var carried: Box = null
# Step 2 : frontieres des quatre quartiers (bonus de tournee groupee)
var show_quarters := false
# Step 2 : colis deja charges {address: Vector2, color: couleur du vehicule},
# gardes apres le depart du vehicule
var loaded: Array[Dictionary] = []
# Step 3 : clients {pos: Vector2 normalise, color: Color, done: bool, blink: bool}
var marks: Array[Dictionary] = []
# Step 3 : position du joueur et cap (radians)
var player := Vector2(-1, -1)
var heading := 0.0
# Portion de la ville affichee (carre en coordonnees normalisees)
var view := FULL_VIEW

var _blink := 0.0


## Step 2 : memorise l'adresse d'un colis charge, a la couleur du vehicule
func add_loaded(address: Vector2, color: Color) -> void:
	loaded.append({"address": address, "color": color})
	queue_redraw()


func _ready() -> void:
	custom_minimum_size = map_size
	size = map_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_blink += delta
	update_view(delta)
	if carried != null or player.x >= 0.0 or marks.any(func(m): return m.get("blink", false)):
		queue_redraw()


## Portion a montrer : toute la ville sans joueur ni client a livrer, sinon
## un carre autour du joueur et du client le plus proche, d'autant plus serre
## qu'ils sont proches, sans deborder de la ville
static func target_view(from: Vector2, clients: Array[Dictionary]) -> Rect2:
	if from.x < 0.0:
		return FULL_VIEW
	var nearest := Vector2.INF
	for client in clients:
		if !client.done and from.distance_squared_to(client.pos) < from.distance_squared_to(nearest):
			nearest = client.pos
	if nearest == Vector2.INF:
		return FULL_VIEW
	var gap := (nearest - from).abs()
	var span := clampf(maxf(gap.x, gap.y) / (1.0 - 2.0 * ZOOM_MARGIN), MIN_SPAN, 1.0)
	var half := Vector2(span, span) / 2.0
	var center := ((from + nearest) / 2.0).clamp(half, Vector2.ONE - half)
	return Rect2(center - half, half * 2.0)


## Rapproche la vue de sa cible ; le joueur n'en sort jamais (changement de
## vehicule)
func update_view(delta: float) -> void:
	var target := target_view(player, marks)
	var weight := 1.0 - exp(-ZOOM_SMOOTH * delta)
	var next := Rect2(view.position.lerp(target.position, weight), view.size.lerp(target.size, weight))
	if player.x >= 0.0:
		var pad := next.size * 0.05
		next.position = next.position.clamp(player - next.size + pad, player - pad)
	if !next.is_equal_approx(view):
		view = next
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, map_size), BG)
	var city_from := _map_pos(Vector2.ZERO)
	var city_to := _map_pos(Vector2.ONE)
	# Largeur des rues a l'echelle de la vue
	var road := maxf(2.0, roundf(City.ROAD_W / City.WORLD_SIZE * _side() / view.size.x))
	for line in grid:
		var p := (_map_pos(Vector2(line, line)) - Vector2(road, road) / 2.0).round()
		_box(Rect2(p.x, city_from.y, road, city_to.y - city_from.y), ROAD)
		_box(Rect2(city_from.x, p.y, city_to.x - city_from.x, road), ROAD)
	if show_quarters:
		var middle := _map_pos(Vector2(0.5, 0.5)).round()
		_box(Rect2(middle.x, city_from.y, 1, city_to.y - city_from.y), Ui.COLOR_DIM)
		_box(Rect2(city_from.x, middle.y, city_to.x - city_from.x, 1), Ui.COLOR_DIM)
	# Depot : carre creux, les clients sont pleins
	var d := _map_pos(depot).round()
	_box(Rect2(d + Vector2(-3, -3), Vector2(7, 2)), DEPOT_COLOR)
	_box(Rect2(d + Vector2(-3, 2), Vector2(7, 2)), DEPOT_COLOR)
	_box(Rect2(d + Vector2(-3, -1), Vector2(2, 3)), DEPOT_COLOR)
	_box(Rect2(d + Vector2(2, -1), Vector2(2, 3)), DEPOT_COLOR)
	var on := fmod(_blink, 0.6) < 0.4
	for mark in marks:
		var color: Color = DONE if mark.done else mark.color
		if !mark.done and mark.get("blink", false) and !on:
			color = color.darkened(0.55)
		_dot(mark.pos, color)
	for box in boxes:
		if !is_instance_valid(box) or box == carried:
			continue
		_dot(CityLayout.customer_map_pos(box.address), Ui.COLOR_RED)
	for entry in loaded:
		_dot(CityLayout.customer_map_pos(entry.address), entry.color)
	# Colis porte : son adresse clignote en or meme si la file n'est pas
	# montee sur la carte (jeu sur la memoire)
	if carried != null and is_instance_valid(carried):
		var p := _map_pos(CityLayout.customer_map_pos(carried.address)).round()
		if fmod(_blink, 0.6) < 0.3:
			_box(Rect2(p - Vector2(3, 3), Vector2(7, 7)), Color.WHITE)
			_box(Rect2(p - Vector2(2, 2), Vector2(5, 5)), Ui.COLOR_GOLD)
	if player.x >= 0.0:
		var p := _map_pos(player).round()
		_box(Rect2(p - Vector2(1, 1), Vector2(3, 3)), Color.WHITE)
		_box(Rect2((p + Vector2.from_angle(heading) * 3.0).round(), Vector2(1, 1)), Color.WHITE)
	draw_rect(Rect2(Vector2.ZERO, map_size), Ui.COLOR_OUTLINE, false, 1.0)


func _dot(address: Vector2, color: Color) -> void:
	_box(Rect2(_map_pos(address).round() - Vector2(1, 1), Vector2(3, 3)), color)


## Rectangle rogne a l'interieur du cadre
func _box(rect: Rect2, color: Color) -> void:
	var clipped := rect.intersection(Rect2(Vector2.ONE, map_size - Vector2(2, 2)))
	if clipped.has_area():
		draw_rect(clipped, color)


## Cote du carre utile : la ville est carree, quel que soit le cadre
func _side() -> float:
	return minf(map_size.x, map_size.y) - INSET * 2.0


func _map_pos(address: Vector2) -> Vector2:
	var side := _side()
	return (map_size - Vector2(side, side)) / 2.0 + (address - view.position) / view.size * side
