extends SceneTree

## Genere les sprites des vehicules :
## - vue du dessus (-sans suffixe) : conduite en ville au step 3 ;
## - vue de profil vers la droite (-side) : colonne de quai du step 2,
##   a l'echelle de Gordon (frame 32x32), cul vers l'allee de chargement.
##   godot --headless --script tools/vehicleSprites.gd
## puis godot --headless --path . --import pour les nouveaux PNG.

const Recolor := preload("res://src/Actors/Props/Vehicle/Recolor.gd")
const OUT := Color8(35, 39, 54)
const WIN := Color8(170, 200, 215)
const WHEEL := Color8(30, 32, 40)

const BODY := {
	"truck_big": [Color8(217, 77, 77), Color8(235, 120, 110), Color8(170, 50, 55)],
	"truck_med": [Color8(89, 140, 217), Color8(130, 175, 235), Color8(60, 100, 170)],
	"car": [Color8(89, 191, 115), Color8(130, 215, 150), Color8(60, 140, 85)],
	"scooter": [Color8(255, 214, 92), Color8(255, 235, 150), Color8(210, 165, 60)],
}

const SIZES := {
	"scooter": Vector2i(14, 24),
	"car": Vector2i(18, 30),
	"truck_med": Vector2i(24, 40),
	"truck_big": Vector2i(28, 50),
	"scooter-side": Vector2i(30, 16),
	"car-side": Vector2i(44, 20),
	"truck_med-side": Vector2i(56, 24),
	"truck_big-side": Vector2i(70, 28),
}

# Rectangles (char, x, y, w, h) ; chars : o outline, c carrosserie, C clair,
# d fonce, w vitre, k roue/noir
const RECTS := {
	"scooter": [
		["o", 3, 0, 8, 1], ["k", 2, 1, 2, 2], ["c", 4, 1, 6, 2], ["k", 10, 1, 2, 2],
		["o", 4, 3, 1, 19], ["o", 9, 3, 1, 19],
		["k", 5, 3, 4, 2], ["c", 5, 5, 4, 14], ["C", 5, 5, 1, 14],
		["d", 5, 10, 4, 5], ["k", 5, 19, 4, 3], ["o", 4, 22, 6, 1],
	],
	"car": [
		["o", 4, 0, 10, 1], ["o", 2, 1, 1, 27], ["o", 15, 1, 1, 27], ["o", 2, 28, 14, 1],
		["c", 3, 2, 12, 26], ["C", 3, 2, 2, 26],
		["d", 4, 4, 10, 1], ["w", 4, 6, 10, 3], ["d", 4, 19, 10, 1], ["w", 4, 21, 10, 2], ["d", 4, 24, 10, 1],
		["k", 1, 6, 2, 5], ["k", 15, 6, 2, 5], ["k", 1, 19, 2, 5], ["k", 15, 19, 2, 5],
	],
	"truck_med": [
		["o", 4, 0, 16, 1], ["o", 2, 1, 1, 38], ["o", 21, 1, 1, 38], ["o", 2, 39, 20, 1],
		["c", 3, 2, 18, 10], ["C", 3, 2, 2, 10], ["w", 5, 4, 14, 3],
		["d", 3, 12, 18, 1],
		["c", 3, 13, 18, 26], ["C", 3, 13, 2, 26],
		["d", 4, 18, 16, 1], ["d", 4, 24, 16, 1], ["d", 4, 30, 16, 1],
		["k", 1, 6, 2, 6], ["k", 21, 6, 2, 6], ["k", 1, 28, 2, 7], ["k", 21, 28, 2, 7],
	],
	"truck_big": [
		["o", 5, 0, 18, 1], ["o", 2, 1, 1, 48], ["o", 25, 1, 1, 48], ["o", 2, 49, 24, 1],
		["c", 3, 2, 22, 11], ["C", 3, 2, 2, 11], ["w", 6, 4, 16, 3],
		["d", 3, 13, 22, 1],
		["c", 3, 14, 22, 35], ["C", 3, 14, 2, 35],
		["d", 4, 20, 20, 1], ["d", 4, 27, 20, 1], ["d", 4, 34, 20, 1], ["d", 4, 41, 20, 1],
		["k", 1, 6, 2, 6], ["k", 25, 6, 2, 6], ["k", 1, 30, 2, 7], ["k", 25, 30, 2, 7], ["k", 1, 39, 2, 7], ["k", 25, 39, 2, 7],
	],
	"scooter-side": [
		# Coffre de livraison a l'arriere (gauche)
		["o", 2, 2, 9, 1], ["o", 2, 3, 1, 6], ["o", 10, 3, 1, 6],
		["c", 3, 3, 7, 6], ["C", 3, 3, 7, 1], ["d", 3, 7, 7, 1],
		# Selle, tablier, garde-boue avant
		["d", 11, 7, 6, 2],
		["c", 2, 9, 24, 2], ["C", 2, 9, 24, 1],
		["c", 22, 4, 3, 5], ["C", 22, 4, 1, 5], ["d", 23, 9, 2, 2],
		["k", 20, 3, 7, 1], ["w", 25, 6, 2, 2],
		# Roues
		["k", 3, 11, 6, 5], ["k", 21, 11, 6, 5],
	],
	"car-side": [
		# Habitacle : pavillon, vitres, monteur central
		["o", 11, 2, 19, 1], ["o", 10, 3, 1, 5], ["o", 30, 3, 1, 5],
		["w", 11, 3, 19, 5], ["c", 19, 3, 2, 5],
		# Caisse : eclaire en haut, ombre en bas, phare et feu
		["c", 2, 8, 40, 6], ["C", 2, 8, 40, 1], ["d", 2, 13, 40, 1],
		["w", 39, 9, 2, 2], ["d", 3, 9, 2, 2],
		["o", 1, 12, 2, 2], ["o", 41, 12, 2, 2],
		# Roues avec moyeu
		["k", 6, 13, 8, 6], ["C", 9, 15, 2, 2],
		["k", 29, 13, 8, 6], ["C", 32, 15, 2, 2],
	],
	"truck_med-side": [
		# Caisse a l'arriere : nervures verticales
		["o", 1, 1, 34, 1], ["o", 1, 2, 1, 13], ["o", 34, 2, 1, 13],
		["c", 2, 2, 32, 13], ["C", 2, 2, 32, 1], ["d", 2, 13, 32, 2],
		["d", 8, 4, 1, 8], ["d", 14, 4, 1, 8], ["d", 20, 4, 1, 8], ["d", 26, 4, 1, 8],
		# Cabine a l'avant (droite) : vitre, phare
		["o", 36, 3, 18, 1], ["o", 36, 4, 1, 11], ["o", 54, 4, 1, 11],
		["c", 37, 4, 17, 11], ["C", 37, 4, 17, 1],
		["w", 41, 5, 10, 5], ["C", 51, 11, 2, 2],
		# Chassis puis roues
		["d", 1, 15, 54, 2], ["o", 1, 17, 54, 1],
		["k", 5, 16, 9, 7], ["k", 16, 16, 9, 7], ["k", 40, 16, 9, 7],
	],
	"truck_big-side": [
		# Caisse a l'arriere : nervures verticales
		["o", 1, 1, 46, 1], ["o", 1, 2, 1, 16], ["o", 46, 2, 1, 16],
		["c", 2, 2, 44, 16], ["C", 2, 2, 44, 1], ["d", 2, 16, 44, 2],
		["d", 9, 4, 1, 11], ["d", 16, 4, 1, 11], ["d", 23, 4, 1, 11], ["d", 30, 4, 1, 11], ["d", 37, 4, 1, 11],
		# Cabine a l'avant (droite) : vitre, phare
		["o", 48, 4, 20, 1], ["o", 48, 5, 1, 13], ["o", 68, 5, 1, 13],
		["c", 49, 5, 19, 13], ["C", 49, 5, 19, 1],
		["w", 53, 7, 11, 6], ["C", 65, 13, 3, 3],
		# Chassis puis roues (double essieu arriere)
		["d", 1, 18, 68, 2], ["o", 1, 20, 68, 1],
		["k", 6, 19, 11, 8], ["k", 19, 19, 11, 8], ["k", 51, 19, 11, 8],
	],
}


func _initialize() -> void:
	for key in RECTS:
		var kind: String = key.replace("-side", "")
		var size: Vector2i = SIZES[key]
		var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		var cols := {"o": OUT, "w": WIN, "k": WHEEL, "c": BODY[kind][0], "C": BODY[kind][1], "d": BODY[kind][2]}
		for r in RECTS[key]:
			for yy in range(r[2], mini(size.y, r[2] + r[4])):
				for xx in range(r[1], mini(size.x, r[1] + r[3])):
					img.set_pixel(xx, yy, cols[r[0]])
		var path := "/home/mika/code/github/godot/v4/dupotPackAndShip/src/Actors/Props/Vehicle/vehicle-%s.png" % key
		var err := img.save_png(path)
		print("saved %s err=%d size=%dx%d" % [path, err, size.x, size.y])
	_electric_car()
	quit()


## Voiture electrique : les sprites de la voiture, repeints en turquoise
func _electric_car() -> void:
	var dir := ProjectSettings.globalize_path("res://src/Actors/Props/Vehicle/")
	DirAccess.make_dir_absolute(dir + "ecar")
	for side in ["up", "right"]:
		var source := Image.load_from_file(dir + "car/car_idle_%s.png" % side)
		var path := dir + "ecar/ecar_idle_%s.png" % side
		print("saved %s err=%d" % [path, Recolor.repaint(source, 0.47, 0.95, 1.9).save_png(path)])
