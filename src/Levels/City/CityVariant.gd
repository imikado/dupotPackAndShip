class_name CityVariant
extends RefCounted

## Ville jouee a un niveau : trois villes en rotation, memes rues et depot.
## Rien n'est precharge : seuls les fichiers de la ville jouee sont lus.

const COUNT := 3
const DIR := "res://src/Levels/City/"


## 0 = la ville d'origine, puis Variant1 et Variant2
static func index(level: int) -> int:
	return posmod(level - 1, COUNT)


## Constantes du script de donnees (BUILDINGS, TREES, FURNITURE, PARKED)
static func blocks(level: int) -> Dictionary:
	var i := index(level)
	var path := DIR + ("View3D/CityBlocks.gd" if i == 0 else "Variant%d/CityBlocks%d.gd" % [i, i])
	return (load(path) as Script).get_script_constant_map()


## Sol de la vue 3D
static func ground(level: int) -> Texture2D:
	return load(_dir_3d(level) + "ground.png")


## Atlas des toits de la vue 3D
static func roofs(level: int) -> Texture2D:
	return load(_dir_3d(level) + "roofs.png")


## Decor 2D : les collisions des immeubles
static func decor(level: int) -> PackedScene:
	var i := index(level)
	return load(DIR + ("CityDecor.tscn" if i == 0 else "Variant%d/CityDecor.tscn" % i))


static func _dir_3d(level: int) -> String:
	var i := index(level)
	return DIR + ("View3D/" if i == 0 else "Variant%d/" % i)
