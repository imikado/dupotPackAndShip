class_name CityLayout
extends RefCounted

## Geometrie de la ville, source unique partagee par la ville (City) et la
## mini-carte (MiniMap, steps 2 et 3).

const GRID := 6
const CELL := 160.0
const MARGIN := 72.0
const WORLD_SIZE := MARGIN * 2.0 + CELL * (GRID - 1)
# Cour du depot, au-dessus de la rue du bas
const DEPOT := Vector2(192.0, 816.0)
# Porte d'un client par rapport a son carrefour (1re place libre)
const CUSTOMER_OFFSET := Vector2(56, 32)


static func inter(idx: Vector2i) -> Vector2:
	return Vector2(MARGIN + idx.x * CELL, MARGIN + idx.y * CELL)


## Adresse d'un carrefour tire au sort, tous equiprobables
static func random_address() -> Vector2:
	return Vector2(randi() % GRID, randi() % GRID) / float(GRID - 1)


## Intersection desservie par un client (adresse normalisee 0-1)
static func customer_inter(address: Vector2) -> Vector2i:
	return Vector2i(clampi(roundi(address.x * (GRID - 1)), 0, GRID - 1), clampi(roundi(address.y * (GRID - 1)), 0, GRID - 1))


## Position normalisee sur la carte du client d'une adresse
static func customer_map_pos(address: Vector2) -> Vector2:
	return (inter(customer_inter(address)) + CUSTOMER_OFFSET) / WORLD_SIZE


static func depot_map_pos() -> Vector2:
	return DEPOT / WORLD_SIZE


## Rues, en abscisses normalisees (les memes en x et en y)
static func grid_lines() -> Array[float]:
	var lines: Array[float] = []
	for i in GRID:
		lines.append((MARGIN + i * CELL) / WORLD_SIZE)
	return lines
