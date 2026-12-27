class_name ShopCatalog
extends RefCounted

## Catalogue de la boutique : id, emplacement (card, vehicle, outfit, paint,
## horn, decor), prix en monnaie du portefeuille, cle du nom. Une carte ou un
## vehicule achete est seulement debloque (rien a equiper) ; les autres s'equipent.

enum State { BUY, EQUIP, EQUIPPED, OWNED }

const ITEMS: Array[Dictionary] = [
	{"id": "bribe", "slot": "card", "price": 60, "name": "CARD_BRIBE"},
	{"id": "shepherd", "slot": "card", "price": 90, "name": "CARD_SHEPHERD"},
	{"id": "luxury", "slot": "card", "price": 120, "name": "CARD_LUXURY"},
	{"id": "eager_trex", "slot": "card", "price": 120, "name": "CARD_EAGER_TREX"},
	{"id": "ecar", "slot": "vehicle", "price": 200, "name": "VEHICLE_ECAR"},
	{"id": "outfit_red", "slot": "outfit", "price": 40, "name": "SHOP_OUTFIT_RED"},
	{"id": "outfit_gold", "slot": "outfit", "price": 80, "name": "SHOP_OUTFIT_GOLD"},
	{"id": "paint_violet", "slot": "paint", "price": 40, "name": "SHOP_PAINT_VIOLET"},
	{"id": "paint_gold", "slot": "paint", "price": 60, "name": "SHOP_PAINT_GOLD"},
	{"id": "horn_duck", "slot": "horn", "price": 30, "name": "SHOP_HORN_DUCK"},
	{"id": "horn_train", "slot": "horn", "price": 50, "name": "SHOP_HORN_TRAIN"},
	{"id": "decor_plant", "slot": "decor", "price": 30, "name": "SHOP_DECOR_PLANT"},
	{"id": "decor_poster", "slot": "decor", "price": 50, "name": "SHOP_DECOR_POSTER"},
]

const STATE_KEYS := {
	State.BUY: "SHOP_BUY",
	State.EQUIP: "SHOP_EQUIP",
	State.EQUIPPED: "SHOP_EQUIPPED",
	State.OWNED: "SHOP_OWNED",
}


## {} si l'id n'est pas au catalogue
static func item(id: String) -> Dictionary:
	for entry in ITEMS:
		if entry.id == id:
			return entry
	return {}


static func state(slot: String, id: String) -> State:
	if !GlobalProgress.is_unlocked(id):
		return State.BUY
	if slot == "card" or slot == "vehicle":
		return State.OWNED
	return State.EQUIPPED if GlobalProgress.equipped.get(slot, "") == id else State.EQUIP


## Debite puis debloque ; false (rien ne change) si deja achete, inconnu ou trop cher
static func buy(id: String) -> bool:
	var entry := item(id)
	if entry.is_empty() or GlobalProgress.is_unlocked(id) or !GlobalProgress.spend(entry.price):
		return false
	GlobalProgress.unlock(id)
	return true
