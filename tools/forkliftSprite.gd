extends SceneTree

## Genere les sprites du chariot elevateur du step 2, cage ouverte (Gordon se
## dessine derriere) : profil vers la droite 44x40, dos (monte) et face
## (descend) 32x44. Look monstre-truck : roues enormes, gros pots chromes.
##   godot --headless --script tools/forkliftSprite.gd
## puis godot --headless --path . --import pour le nouveau PNG.

const OUT := Color8(35, 39, 54)
const DIR := "res://src/Actors/Props/Forklift/"

const COLORS := {
	"o": OUT,
	"c": Color8(190, 60, 220),  # carrosserie violette
	"C": Color8(255, 120, 200),  # rose bonbon
	"d": Color8(120, 30, 150),  # fonce
	"y": Color8(255, 220, 40),  # flammes jaunes
	"f": Color8(255, 130, 20),  # flammes orange
	"g": Color8(240, 190, 50),  # jantes dorees
	"G": Color8(255, 240, 160),  # moyeu clair
	"m": Color8(120, 128, 145),  # mat et fourches
	"M": Color8(185, 195, 210),  # chrome
	"w": Color8(255, 255, 255),  # reflet
	"k": Color8(30, 32, 40),  # pneus
	"r": Color8(232, 59, 59),  # feux
}

# Rectangles (char, x, y, w, h)
const RECTS := [
	# Deux pots chromes en col de cygne, embout evase ouvert en haut
	["o", 0, 5, 7, 3], ["k", 1, 5, 5, 1], ["M", 1, 6, 5, 1],
	["o", 1, 7, 5, 18], ["M", 2, 7, 3, 17], ["m", 4, 7, 1, 17], ["w", 2, 8, 1, 8],
	["o", 7, 11, 7, 3], ["k", 8, 11, 5, 1], ["M", 8, 12, 5, 1],
	["o", 8, 13, 5, 12], ["M", 9, 13, 3, 11], ["m", 11, 13, 1, 11], ["w", 9, 14, 1, 6],
	# Cage de protection : toit et deux montants
	["o", 14, 3, 20, 3], ["C", 15, 4, 18, 1],
	["o", 14, 5, 3, 16], ["d", 15, 5, 1, 16],
	["o", 31, 5, 3, 16], ["d", 32, 5, 1, 16],
	# Caisse surelevee, flammes sur le flanc
	["o", 5, 20, 30, 11], ["c", 6, 21, 28, 9], ["C", 6, 21, 28, 1], ["d", 6, 29, 28, 1],
	["y", 8, 25, 6, 2], ["f", 8, 27, 4, 1], ["y", 14, 24, 5, 2], ["f", 14, 26, 3, 1],
	["y", 19, 25, 4, 1], ["f", 19, 26, 2, 1],
	# Mat vertical
	["o", 34, 3, 4, 33], ["m", 35, 4, 2, 31], ["M", 35, 4, 1, 31],
	# Deux fourches basses
	["o", 38, 31, 6, 3], ["m", 38, 32, 5, 1],
	["o", 38, 34, 6, 3], ["M", 38, 35, 5, 1],
	# Roues enormes 14 px : pneu a crampons, jante doree, moyeu clair
	["o", 7, 26, 15, 14], ["k", 8, 27, 13, 12], ["k", 7, 26, 1, 1],
	["o", 6, 29, 1, 2], ["o", 22, 33, 1, 2], ["o", 12, 25, 3, 1], 
	["g", 10, 29, 7, 7], ["G", 12, 31, 3, 3], ["d", 13, 32, 1, 1], ["g", 13, 28, 1, 1], ["g", 13, 36, 1, 1],
	["o", 22, 26, 15, 14], ["k", 23, 27, 13, 12],
	["o", 21, 29, 1, 2], ["o", 37, 33, 1, 2], ["o", 27, 25, 3, 1],
	["g", 25, 29, 7, 7], ["G", 27, 31, 3, 3], ["d", 28, 32, 1, 1], ["g", 28, 28, 1, 1], ["g", 28, 36, 1, 1],
]


# De dos : mat et bouts de fourches au-dessus de la cage, 2 embouts chromes
# au-dessus des epaules, gros feux rouges, roues geantes sur les cotes
const RECTS_UP := [
	# Embouts des pots (evases)
	["o", 3, 0, 7, 3], ["k", 4, 1, 5, 1], ["o", 4, 2, 5, 9], ["M", 5, 3, 3, 8], ["w", 5, 4, 1, 5],
	["o", 22, 0, 7, 3], ["k", 23, 1, 5, 1], ["o", 23, 2, 5, 9], ["M", 24, 3, 3, 8], ["w", 24, 4, 1, 5],
	# Mat et bouts des fourches
	["o", 9, 10, 4, 4], ["m", 10, 11, 2, 2], ["o", 19, 10, 4, 4], ["m", 20, 11, 2, 2],
	# Cage ouverte : toit et deux montants
	["o", 5, 13, 22, 3], ["C", 6, 14, 20, 1],
	["o", 5, 15, 3, 14], ["d", 6, 15, 1, 14],
	["o", 24, 15, 3, 14], ["d", 25, 15, 1, 14],
	# Contrepoids, flammes, feux
	["o", 6, 26, 20, 14], ["c", 7, 27, 18, 12], ["C", 7, 27, 18, 2],
	["y", 9, 31, 4, 2], ["f", 9, 33, 3, 1], ["y", 19, 31, 4, 2], ["f", 20, 33, 3, 1],
	["o", 8, 35, 5, 3], ["r", 9, 36, 3, 1], ["o", 19, 35, 5, 3], ["r", 20, 36, 3, 1],
	# Roues geantes sur les cotes, crampons et jante doree
	["o", 0, 28, 7, 16], ["k", 1, 29, 5, 14], ["g", 3, 33, 2, 6], ["o", 0, 31, 1, 2], ["o", 0, 37, 1, 2],
	["o", 25, 28, 7, 16], ["k", 26, 29, 5, 14], ["g", 27, 33, 2, 6], ["o", 31, 31, 1, 2], ["o", 31, 37, 1, 2],
]

# De face : cage, caisse, mat a deux montants, fourches vers le bas, embouts
# qui depassent derriere la cage
const RECTS_DOWN := [
	# Embouts derriere la cage
	["o", 0, 0, 7, 3], ["k", 1, 1, 5, 1], ["o", 1, 2, 5, 9], ["M", 2, 3, 3, 8], ["w", 2, 4, 1, 5],
	["o", 25, 0, 7, 3], ["k", 26, 1, 5, 1], ["o", 26, 2, 5, 9], ["M", 27, 3, 3, 8], ["w", 27, 4, 1, 5],
	# Cage
	["o", 4, 8, 24, 4], ["C", 5, 9, 22, 1], ["c", 5, 10, 22, 1],
	["o", 4, 11, 3, 16], ["d", 5, 11, 1, 16],
	["o", 25, 11, 3, 16], ["d", 26, 11, 1, 16],
	# Roues geantes
	["o", 0, 24, 7, 16], ["k", 1, 25, 5, 14], ["g", 3, 29, 2, 6], ["o", 0, 27, 1, 2], ["o", 0, 33, 1, 2],
	["o", 25, 24, 7, 16], ["k", 26, 25, 5, 14], ["g", 27, 29, 2, 6], ["o", 31, 27, 1, 2], ["o", 31, 33, 1, 2],
	# Caisse, flammes et phares
	["o", 5, 22, 22, 11], ["c", 6, 23, 20, 9], ["C", 6, 23, 20, 2], ["d", 6, 30, 20, 2],
	["y", 8, 28, 3, 2], ["y", 21, 28, 3, 2], ["f", 8, 30, 2, 1], ["f", 22, 30, 2, 1],
	["y", 7, 26, 3, 2], ["y", 22, 26, 3, 2],
	# Mat devant : deux montants et traverses
	["o", 7, 19, 4, 15], ["m", 8, 20, 2, 13], ["M", 8, 20, 1, 13],
	["o", 21, 19, 4, 15], ["m", 22, 20, 2, 13], ["M", 22, 20, 1, 13],
	["o", 10, 26, 12, 4], ["m", 10, 27, 12, 2],
	# Fourches
	["o", 7, 32, 5, 12], ["M", 8, 32, 3, 11], ["m", 10, 32, 1, 11],
	["o", 20, 32, 5, 12], ["M", 21, 32, 3, 11], ["m", 23, 32, 1, 11],
]


func _init() -> void:
	_save("forklift.png", Vector2i(44, 40), RECTS)
	_save("forklift-up.png", Vector2i(32, 44), RECTS_UP)
	_save("forklift-down.png", Vector2i(32, 44), RECTS_DOWN)
	quit()


func _save(file: String, size: Vector2i, rects: Array) -> void:
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for r in rects:
		image.fill_rect(Rect2i(r[1], r[2], r[3], r[4]), COLORS[r[0]])
	image.save_png(DIR + file)
