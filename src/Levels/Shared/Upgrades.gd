class_name Upgrades
extends RefCounted

## Cartes d'amelioration : une amelioration au choix entre deux cycles, valable
## jusqu'a la fin de la partie (GlobalGame.upgrades, has_upgrade). Ici les
## donnees et les reglages ; chaque effet est applique la ou vit la regle.
## name / effect : cles de traduction (effect : 3 lignes courtes au plus) ;
## icon : texture existante (region : cadre d'une planche ; frames : premiere
## image d'une bande ; trim : sans les marges vides) ; locked : carte a
## debloquer avant de pouvoir etre tiree.

const SNEAKERS_SPEED := 1.15
const BIG_BAG_SPEED := 0.9
const GOLDEN_ARM_BONUS := 3
const STRONG_COFFEE_TIME := 2.0
const LUXURY_GOLD_CHANCE := 2.0
const LUXURY_NORMAL_CA := 0.8
const CAREFUL_CA := 2
const CAREFUL_CHANCE := 2.0
const SHEPHERD_POINTS := 15
const SHEPHERD_RADIUS := 28.0
const SHEPHERD_SHEEP := 2
const SPORT_TIRES := 1.2
const BRIBE_FAULTS := 1
const BRIBE_CUT := 0.10

const PROPS := "res://src/Actors/Props/"

const CARDS := {
	"sneakers": {"name": "CARD_SNEAKERS", "effect": "CARD_SNEAKERS_FX", "icon": "res://src/UI/Controls/Touch/Jump.png", "locked": false},
	"big_bag": {"name": "CARD_BIG_BAG", "effect": "CARD_BIG_BAG_FX", "icon": PROPS + "PowerUp/powerup-backpack.png", "locked": false},
	"golden_arm": {"name": "CARD_GOLDEN_ARM", "effect": "CARD_GOLDEN_ARM_FX", "icon": "res://src/UI/Controls/Touch/Arrow.png", "locked": false},
	"strong_coffee": {"name": "CARD_STRONG_COFFEE", "effect": "CARD_STRONG_COFFEE_FX", "icon": PROPS + "PowerUp/powerup-coffee.png", "locked": false},
	"luxury": {"name": "CARD_LUXURY", "effect": "CARD_LUXURY_FX", "icon": PROPS + "Box/box-gold.png", "frames": 4, "locked": true},
	"careful": {"name": "CARD_CAREFUL", "effect": "CARD_CAREFUL_FX", "icon": PROPS + "Box/fragile.png", "locked": false},
	"eager_trex": {"name": "CARD_EAGER_TREX", "effect": "CARD_EAGER_TREX_FX", "icon": PROPS + "TRex/cart.png", "locked": true},
	"shepherd": {"name": "CARD_SHEPHERD", "effect": "CARD_SHEPHERD_FX", "icon": PROPS + "Sheep/sheep.png", "region": Rect2(0, 0, 32, 24), "locked": true},
	"sport_tires": {"name": "CARD_SPORT_TIRES", "effect": "CARD_SPORT_TIRES_FX", "icon": PROPS + "Vehicle/vehicle-car.png", "locked": false},
	"bribe": {"name": "CARD_BRIBE", "effect": "CARD_BRIBE_FX", "icon": "res://src/Levels/City/police.png", "frames": 2, "locked": true},
}


static func icon(id: String) -> Texture2D:
	var card: Dictionary = CARDS[id]
	var texture: Texture2D = load(card.icon)
	var region := Rect2(Vector2.ZERO, texture.get_size())
	if card.has("region"):
		region = card.region
	elif card.has("frames"):
		region.size.x /= card.frames
	elif card.has("trim"):
		region = Rect2(texture.get_image().get_used_rect())
	else:
		return texture
	var atlas := AtlasTexture.new()
	atlas.atlas = texture
	atlas.region = region
	return atlas


## Jusqu'a count cartes distinctes, ni possedees ni verrouillees (unlocked :
## cartes debloquees par le joueur) ; rng impose le hasard dans un test
static func draw(count: int, owned: Array, unlocked: Array = [], rng: RandomNumberGenerator = null) -> Array[String]:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var pool: Array[String] = []
	for id: String in CARDS:
		if !owned.has(id) and (!CARDS[id].locked or unlocked.has(id)):
			pool.append(id)
	var picked: Array[String] = []
	while picked.size() < count and !pool.is_empty():
		picked.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	return picked
