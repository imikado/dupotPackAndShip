class_name CityLayout
extends RefCounted

## Geometrie de la ville, source unique partagee par la ville (City) et la
## mini-carte (MiniMap, steps 2 et 3).

const GRID := 4
const CELL := 400.0
const MARGIN := 84.0
const WORLD_SIZE := MARGIN * 2.0 + CELL * (GRID - 1)
# Cour du depot, au-dessus de la rue du bas
const DEPOT := Vector2(216.0, 1216.0)
# Emprise de cette cour : aucun client dedans
const DEPOT_YARD := Rect2(120.0, 1136.0, 112.0, 112.0)
# Porte d'un client par rapport a son carrefour (1re place libre)
const CUSTOMER_OFFSET := Vector2(120, 44)
# Colis d'un cycle au-dela desquels les adresses couvrent un quartier de plus
const FEW_BOXES := 8


static func inter(idx: Vector2i) -> Vector2:
	return Vector2(MARGIN + idx.x * CELL, MARGIN + idx.y * CELL)


## Feux : un carrefour sur deux, aucun aux coins de la grille
static func has_lights(idx: Vector2i) -> bool:
	var corner := (idx.x == 0 or idx.x == GRID - 1) and (idx.y == 0 or idx.y == GRID - 1)
	return (idx.x + idx.y) % 2 == 0 and !corner


## Porte d'un carrefour ; vers l'ouest dans la derniere colonne, pour rester
## dans le monde
static func door(idx: Vector2i) -> Vector2:
	var offset := CUSTOMER_OFFSET
	if idx.x == GRID - 1:
		offset.x = -offset.x
	return inter(idx) + offset


## Distance par les rues : chaque point rejoint sa rue la plus proche ; entre
## deux rues paralleles, on passe par la meilleure rue de travers
static func street_distance(from: Vector2, to: Vector2) -> float:
	var a := nearest_street_point(from)
	var b := nearest_street_point(to)
	var best := from.distance_to(a) + to.distance_to(b)
	var a_horizontal := is_equal_approx(a.y, _nearest_line(a.y))
	var b_horizontal := is_equal_approx(b.y, _nearest_line(b.y))
	var gap := (b - a).abs()
	if a_horizontal and b_horizontal and !is_equal_approx(a.y, b.y):
		return best + gap.y + _detour(a.x, b.x)
	if !a_horizontal and !b_horizontal and !is_equal_approx(a.x, b.x):
		return best + gap.x + _detour(a.y, b.y)
	return best + gap.x + gap.y


## Point de la rue la plus proche
static func nearest_street_point(pos: Vector2) -> Vector2:
	var limit := Vector2.ONE * (MARGIN + (GRID - 1) * CELL)
	var inside := pos.clamp(Vector2.ONE * MARGIN, limit)
	var line := Vector2(_nearest_line(pos.x), _nearest_line(pos.y))
	if absf(pos.x - line.x) < absf(pos.y - line.y):
		return Vector2(line.x, inside.y)
	return Vector2(inside.x, line.y)


static func _nearest_line(value: float) -> float:
	return MARGIN + clampi(roundi((value - MARGIN) / CELL), 0, GRID - 1) * CELL


## Trajet le long d'un axe en passant par la meilleure rue de travers
static func _detour(a: float, b: float) -> float:
	var best := INF
	for i in GRID:
		var line := MARGIN + i * CELL
		best = minf(best, absf(a - line) + absf(b - line))
	return best


## Adresse d'un carrefour tire au sort, tous equiprobables
static func random_address() -> Vector2:
	return Vector2(randi() % GRID, randi() % GRID) / float(GRID - 1)


## Quartiers desservis par un cycle : 2 jusqu'a FEW_BOXES colis, 3 au-dela
static func quarter_count(boxes: int) -> int:
	return 2 if boxes <= FEW_BOXES else 3


## Adresse tiree dans les quartiers donnes, hors des adresses deja prises tant
## qu'il en reste une libre
static func random_address_in(quarters: Array[Vector2i], taken: Array[Vector2] = []) -> Vector2:
	var all: Array[Vector2] = []
	var free: Array[Vector2] = []
	for x in GRID:
		for y in GRID:
			var address := Vector2(x, y) / float(GRID - 1)
			if quarter(address) in quarters:
				all.append(address)
				if !(address in taken):
					free.append(address)
	return free.pick_random() if !free.is_empty() else all.pick_random()


## Adresses d'un cycle, regroupees dans quelques quartiers tires au sort
static func draw_addresses(boxes: int) -> Array[Vector2]:
	var quarters: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
	quarters.shuffle()
	quarters.resize(quarter_count(boxes))
	var addresses: Array[Vector2] = []
	for i in boxes:
		addresses.append(random_address_in(quarters, addresses))
	return addresses


## Intersection desservie par un client (adresse normalisee 0-1)
static func customer_inter(address: Vector2) -> Vector2i:
	return Vector2i(clampi(roundi(address.x * (GRID - 1)), 0, GRID - 1), clampi(roundi(address.y * (GRID - 1)), 0, GRID - 1))


## Quartier (0-1, 0-1) d'une adresse : la ville est coupee en quatre
static func quarter(address: Vector2) -> Vector2i:
	return customer_inter(address) / (GRID / 2)


## Position normalisee sur la carte du client d'une adresse
static func customer_map_pos(address: Vector2) -> Vector2:
	return door(customer_inter(address)) / WORLD_SIZE


static func depot_map_pos() -> Vector2:
	return DEPOT / WORLD_SIZE


## Rues, en abscisses normalisees (les memes en x et en y)
static func grid_lines() -> Array[float]:
	var lines: Array[float] = []
	for i in GRID:
		lines.append((MARGIN + i * CELL) / WORLD_SIZE)
	return lines
