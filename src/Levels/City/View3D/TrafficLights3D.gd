class_name TrafficLights3D
extends Node3D

## Feux de la ville 3D, un par arrivee des carrefours equipes : sur la voie
## d'arrivee une bande a la couleur du feu (ligne d'arret et rappel pale), et a
## droite de cette voie un boitier couche face au ciel (lisible de dessus).

const DIR := "res://src/Levels/City/View3D/"
const POLE_HEIGHT := 10.0
const CASING := Vector2(11.0, 26.0)
# Distance au centre du carrefour, sens de marche, de la bande et du boitier
const STOP_BACK := 52.5
# Ecarts a droite de l'axe : milieu de la voie et boitier sur le trottoir
const BAND_SIDE := 18.0
const CASING_SIDE := 44.0
## Taille des bandes : en travers de la voie, puis dans le sens de marche
const BAND := Vector2(32.0, 6.0)
const GLOW := Vector2(32.0, 26.0)
const BAND_HEIGHT := 0.35
const BAND_ALPHA := 0.9
const GLOW_ALPHA := 0.35
## Sens de marche vers le carrefour, pour chacune des quatre arrivees
const DIRS: Array[Vector2] = [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]
# Dans l'ordre de City.LightState
const TEXTURES: Array[String] = ["light-red.png", "light-orange.png", "light-green.png"]

## Un dictionnaire par feu : idx, dir, north_south, state, face, band, glow
var lights: Array[Dictionary] = []
var _city: City
var _faces: Array[ShaderMaterial] = []
var _bands: Array[StandardMaterial3D] = []
var _glows: Array[StandardMaterial3D] = []


## Pieds des boitiers, dans le monde : un par arrivee des carrefours equipes
static func casing_spots() -> Array[Vector2]:
	var spots: Array[Vector2] = []
	for i in CityLayout.GRID:
		for j in CityLayout.GRID:
			var idx := Vector2i(i, j)
			if !CityLayout.has_lights(idx):
				continue
			for dir in DIRS:
				spots.append(casing_spot(idx, dir))
	return spots


## Boitier de l'arrivee de sens dir : avant le carrefour, a droite de la voie
static func casing_spot(idx: Vector2i, dir: Vector2) -> Vector2:
	return CityLayout.inter(idx) - dir * STOP_BACK - dir.orthogonal() * CASING_SIDE


func setup(city: City) -> void:
	_city = city
	for k in TEXTURES.size():
		var face := ShaderMaterial.new()
		face.shader = CityMesh.SHADER
		face.set_shader_parameter("tex", load(DIR + TEXTURES[k]))
		_faces.append(face)
		var lamp: Color = load("res://src/Levels/City/TrafficLights.gd").LAMPS[k]
		_bands.append(_flat_material(Color(lamp, BAND_ALPHA)))
		_glows.append(_flat_material(Color(lamp, GLOW_ALPHA)))

	var pole := BoxMesh.new()
	pole.size = Vector3(2.0, POLE_HEIGHT, 2.0)
	var casing := BoxMesh.new()
	casing.size = Vector3(CASING.x, 1.5, CASING.y)
	var dark := ShaderMaterial.new()
	dark.shader = CityMesh.SHADER
	dark.set_shader_parameter("tint", load("res://src/Levels/City/TrafficLights.gd").DARK)
	var top := PlaneMesh.new()
	top.size = CASING
	var band := PlaneMesh.new()
	band.size = BAND
	var glow := PlaneMesh.new()
	glow.size = GLOW

	for i in City.GRID:
		for j in City.GRID:
			var idx := Vector2i(i, j)
			if !CityLayout.has_lights(idx):
				continue
			var p := city.inter(idx)
			for dir in DIRS:
				# Cote droit du conducteur, comme TrafficCar._lane_offset
				var right := -dir.orthogonal()
				# Le haut des meshes (le rouge) pointe au loin du conducteur
				var yaw := atan2(-dir.x, -dir.y)
				var stop := p - dir * STOP_BACK
				var at := casing_spot(idx, dir)
				var line := stop + right * BAND_SIDE
				var back := line - dir * (BAND.y + GLOW.y) / 2.0
				_add(pole, dark, Vector3(at.x, POLE_HEIGHT / 2.0, at.y), yaw)
				_add(casing, dark, Vector3(at.x, POLE_HEIGHT - 0.8, at.y), yaw)
				lights.append({
					"idx": idx,
					"dir": dir,
					"north_south": dir.x == 0.0,
					"state": -1,
					"face": _add(top, null, Vector3(at.x, POLE_HEIGHT, at.y), yaw),
					"band": _add(band, null, Vector3(line.x, BAND_HEIGHT, line.y), yaw),
					"glow": _add(glow, null, Vector3(back.x, BAND_HEIGHT, back.y), yaw),
				})
	sync()


func _flat_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	return material


func _add(mesh: Mesh, material: Material, at: Vector3, yaw: float) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.rotation.y = yaw
	add_child(instance)
	return instance


## Le materiau n'est change que quand l'etat du feu change
func sync() -> void:
	for light in lights:
		var state: int = _city.light_state(light.idx, light.north_south)
		if state == light.state:
			continue
		light.state = state
		(light.face as MeshInstance3D).material_override = _faces[state]
		(light.band as MeshInstance3D).material_override = _bands[state]
		(light.glow as MeshInstance3D).material_override = _glows[state]
