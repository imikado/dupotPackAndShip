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


## Adresse d'un carrefour tire au sort, tous equiprobables
static func random_address() -> Vector2:
	return Vector2(randi() % GRID, randi() % GRID) / float(GRID - 1)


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
