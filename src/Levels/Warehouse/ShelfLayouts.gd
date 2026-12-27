class_name ShelfLayouts
extends RefCounted

## Plans des armoires de l'entrepot, un par niveau, en boucle (le 1er est celui
## de Warehouse.tscn). Rangees aux memes ordonnees partout (les allees du
## T-Rex et des moutons restent libres), au moins 96 px entre deux centres
## d'une rangee (32 px de passage pour Gordon), et chaque produit de base garde
## une armoire en haut et une en bas (meme stock de depart).

const TOP_Y := 100.0
const BOTTOM_Y := 180.0

# Couloir de mouton : distance minimale au centre d'une armoire (demi-armoire
# et demi-mouton) et abscisses extremes (pas de couloir colle aux murs)
const CORRIDOR_MARGIN := 44
const CORRIDOR_RANGE := Vector2i(60, 420)

## Nom du noeud d'armoire (Warehouse.tscn) -> position
const PLANS: Array[Dictionary] = [
	{
		"ShelfCameraTop": Vector2(80, TOP_Y), "ShelfUsbkeyTop": Vector2(200, TOP_Y),
		"ShelfTabletTop": Vector2(320, TOP_Y), "ShelfHeadphones": Vector2(440, TOP_Y),
		"ShelfCameraBottom": Vector2(80, BOTTOM_Y), "ShelfUsbkeyBottom": Vector2(200, BOTTOM_Y),
		"ShelfTabletBottom": Vector2(320, BOTTOM_Y),
	},
	{
		"ShelfUsbkeyTop": Vector2(64, TOP_Y), "ShelfTabletTop": Vector2(176, TOP_Y),
		"ShelfHeadphones": Vector2(328, TOP_Y), "ShelfCameraTop": Vector2(440, TOP_Y),
		"ShelfTabletBottom": Vector2(64, BOTTOM_Y), "ShelfCameraBottom": Vector2(176, BOTTOM_Y),
		"ShelfUsbkeyBottom": Vector2(328, BOTTOM_Y),
	},
	{
		"ShelfTabletTop": Vector2(56, TOP_Y), "ShelfCameraTop": Vector2(168, TOP_Y),
		"ShelfUsbkeyTop": Vector2(312, TOP_Y),
		"ShelfCameraBottom": Vector2(56, BOTTOM_Y), "ShelfUsbkeyBottom": Vector2(168, BOTTOM_Y),
		"ShelfTabletBottom": Vector2(312, BOTTOM_Y), "ShelfHeadphones": Vector2(424, BOTTOM_Y),
	},
	{
		"ShelfHeadphones": Vector2(88, TOP_Y), "ShelfTabletTop": Vector2(232, TOP_Y),
		"ShelfCameraTop": Vector2(344, TOP_Y), "ShelfUsbkeyTop": Vector2(448, TOP_Y),
		"ShelfUsbkeyBottom": Vector2(88, BOTTOM_Y), "ShelfCameraBottom": Vector2(232, BOTTOM_Y),
		"ShelfTabletBottom": Vector2(344, BOTTOM_Y),
	},
]


static func plan_index(level: int) -> int:
	return posmod(level - 1, PLANS.size())


## Place les armoires selon le plan du niveau ; a appeler avant fill_start()
## (la rangee suit la position)
static func apply(level: int, shelves: Array[Shelf]) -> void:
	var plan: Dictionary = PLANS[plan_index(level)]
	for shelf in shelves:
		var key := String(shelf.name)
		if plan.has(key):
			shelf.position = plan[key]
			shelf.row = Shelf.Row.TOP if shelf.position.y == TOP_Y else Shelf.Row.BOTTOM


## Couloirs verticaux des moutons : milieu de chaque bande libre d'armoires
static func corridors_for(shelves: Array[Shelf]) -> Array:
	var corridors := []
	var start := -1
	for x in range(CORRIDOR_RANGE.x, CORRIDOR_RANGE.y + 2):
		var free := x <= CORRIDOR_RANGE.y and shelves.all(
				func(s: Shelf): return absf(s.position.x - x) >= CORRIDOR_MARGIN)
		if free and start < 0:
			start = x
		elif !free and start >= 0:
			corridors.append((start + x - 1) / 2.0)
			start = -1
	return corridors
