class_name TrafficLights3D
extends Node3D

## Feux de la ville 3D, un par arrivee des carrefours equipes : sur la voie
## d'arrivee une bande a la couleur du feu (ligne d'arret et rappel pale), et
## au-dessus de cette voie un boitier horizontal suspendu a l'americaine, au
## bout d'une potence plantee au coin du trottoir. Il fait face au conducteur :
## incline vers lui (TILT), avec son epaisseur, une visiere par lampe et un
## faisceau de la lampe allumee vers les vehicules qui arrivent.

const DIR := "res://src/Levels/City/View3D/"
const POLE_HEIGHT := 22.0
const POLE_WIDTH := 3.0
const ARM_WIDTH := 2.5
## Taille du boitier : en travers de la voie, puis dans le sens de marche
const CASING := Vector2(18.0, 8.0)
## Inclinaison de la face vers le conducteur : 0 = face au ciel, PI / 2 = debout
## (invisible pour la camera, a la verticale)
const TILT := deg_to_rad(42.0)
const CASING_DEPTH := 6.0
# Lampes : ecart entre deux, et visiere (largeur, epaisseur, avancee)
const LAMP_STEP := 5.0
const VISOR := Vector3(4.5, 2.5, 1.0)
# Faisceau : meme largeur a la lampe et au sol, au bout du rappel pale, et
# centre sur le boitier : aucun bord en biais sur la chaussee
const BEAM_WIDTH := 14.0
const BEAM_ALPHA := 0.25
# Distance au centre du carrefour, sens de marche : ligne d'arret, puis potence
# et boitier au-dessus du passage pieton
const STOP_BACK := 52.5
const ARM_BACK := 42.0
# Ecarts a droite de l'axe : milieu de la voie (bande et boitier) et poteau
const BAND_SIDE := 18.0
const POLE_SIDE := 44.0
# Ombre portee au sol : elle montre que la potence est en l'air
const SHADOW_HEIGHT := 0.2
const SHADOW_OFFSET := Vector3(3.0, 0.0, 3.0)
const SHADOW_ALPHA := 0.3
## Taille des bandes : en travers de la voie, puis dans le sens de marche
const BAND := Vector2(32.0, 6.0)
const GLOW := Vector2(32.0, 18.0)
const BAND_HEIGHT := 0.35
const BAND_ALPHA := 0.9
const GLOW_ALPHA := 0.16
## Sens de marche vers le carrefour, pour chacune des quatre arrivees
const DIRS: Array[Vector2] = [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]
# Dans l'ordre de City.LightState
const TEXTURES: Array[String] = ["light-red.png", "light-orange.png", "light-green.png"]

## Un dictionnaire par feu : idx, dir, north_south, state, face, band, glow, beam,
## pole
var lights: Array[Dictionary] = []
var _city: City
var _faces: Array[ShaderMaterial] = []
var _bands: Array[StandardMaterial3D] = []
var _glows: Array[StandardMaterial3D] = []
var _beams: Array[ArrayMesh] = []


## Pieds des poteaux, dans le monde : un par arrivee des carrefours equipes
static func pole_spots() -> Array[Vector2]:
	var spots: Array[Vector2] = []
	for i in CityLayout.GRID:
		for j in CityLayout.GRID:
			var idx := Vector2i(i, j)
			if !CityLayout.has_lights(idx):
				continue
			for dir in DIRS:
				spots.append(pole_spot(idx, dir))
	return spots


## Poteau de l'arrivee de sens dir : avant le carrefour, a droite de la voie
static func pole_spot(idx: Vector2i, dir: Vector2) -> Vector2:
	return CityLayout.inter(idx) - dir * ARM_BACK - dir.orthogonal() * POLE_SIDE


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
		_beams.append(_beam_mesh(lamp))

	var pole := BoxMesh.new()
	pole.size = Vector3(POLE_WIDTH, POLE_HEIGHT, POLE_WIDTH)
	# La potence s'arrete au flanc du boitier, pour ne pas barrer les lampes
	var arm_end := BAND_SIDE + CASING.x / 2.0 - 1.0
	var arm := BoxMesh.new()
	arm.size = Vector3(POLE_SIDE - arm_end, ARM_WIDTH, ARM_WIDTH)
	var casing := BoxMesh.new()
	casing.size = Vector3(CASING.x, CASING_DEPTH, CASING.y)
	# Dessus du boitier, eclaire par le ciel : il donne l'epaisseur
	var roof := BoxMesh.new()
	roof.size = Vector3(CASING.x, CASING_DEPTH, 1.0)
	var visor := BoxMesh.new()
	visor.size = VISOR
	var colors: GDScript = load("res://src/Levels/City/TrafficLights.gd")
	var dark := ShaderMaterial.new()
	dark.shader = CityMesh.SHADER
	dark.set_shader_parameter("tint", colors.DARK)
	var metal := ShaderMaterial.new()
	metal.shader = CityMesh.SHADER
	metal.set_shader_parameter("tint", colors.METAL)
	var roof_paint := ShaderMaterial.new()
	roof_paint.shader = CityMesh.SHADER
	roof_paint.set_shader_parameter("tint", colors.ROOF)
	var visor_paint := ShaderMaterial.new()
	visor_paint.shader = CityMesh.SHADER
	visor_paint.set_shader_parameter("tint", colors.VISOR)
	var beam_light := _flat_material(Color.WHITE)
	beam_light.vertex_color_use_as_albedo = true
	beam_light.cull_mode = BaseMaterial3D.CULL_DISABLED
	var top := PlaneMesh.new()
	top.size = CASING
	var shadow := _flat_material(Color(0.0, 0.0, 0.0, SHADOW_ALPHA))
	var arm_shadow := PlaneMesh.new()
	arm_shadow.size = Vector2(arm.size.x, ARM_WIDTH)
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
				var foot := pole_spot(idx, dir)
				var hang := p - dir * ARM_BACK
				var at := hang + right * BAND_SIDE
				var mid := hang + right * (POLE_SIDE + arm_end) / 2.0
				var line := stop + right * BAND_SIDE
				var back := line - dir * (BAND.y + GLOW.y) / 2.0
				_add(arm, metal, Vector3(mid.x, POLE_HEIGHT - 3.0, mid.y), yaw)
				# Boitier : reperes de la face, x a droite, y vers le
				# conducteur, z vers le bas
				var pivot := Vector3(at.x, POLE_HEIGHT, at.y)
				var tilted := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, TILT)
				_add(casing, dark, pivot + tilted * Vector3(0.0, -CASING_DEPTH / 2.0 - 0.1, 0.0), yaw, TILT)
				_add(roof, roof_paint, pivot + tilted * Vector3(0.0, -CASING_DEPTH / 2.0, -CASING.y / 2.0), yaw, TILT)
				for k in TEXTURES.size():
					_add(visor, visor_paint, pivot + tilted * Vector3((k - 1) * LAMP_STEP, VISOR.y / 2.0, -CASING.y / 2.0 + 1.0), yaw, TILT)
				_add(arm_shadow, shadow, Vector3(mid.x, SHADOW_HEIGHT, mid.y) + SHADOW_OFFSET, yaw)
				_add(top, shadow, Vector3(at.x, SHADOW_HEIGHT, at.y) + SHADOW_OFFSET, yaw)
				lights.append({
					"idx": idx,
					"dir": dir,
					"north_south": dir.x == 0.0,
					"state": -1,
					"pole": _add(pole, metal, Vector3(foot.x, POLE_HEIGHT / 2.0, foot.y), yaw),
					"face": _add(top, null, pivot, yaw, TILT),
					"band": _add(band, null, Vector3(line.x, BAND_HEIGHT, line.y), yaw),
					"glow": _add(glow, null, Vector3(back.x, BAND_HEIGHT, back.y), yaw),
					"beam": _add(_beams[0], beam_light, pivot, yaw),
				})
	sync()


## Faisceau a la couleur du feu : de la face du boitier au sol devant le
## vehicule arrete, de plus en plus pale
func _beam_mesh(lamp: Color) -> ArrayMesh:
	var far := STOP_BACK - ARM_BACK + BAND.y / 2.0 + GLOW.y
	var near := Vector3(0.0, 1.0, 1.0)
	var ground := 1.0 - POLE_HEIGHT
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([
		near - Vector3(BEAM_WIDTH / 2.0, 0.0, 0.0), near + Vector3(BEAM_WIDTH / 2.0, 0.0, 0.0),
		Vector3(BEAM_WIDTH / 2.0, ground, far), Vector3(-BEAM_WIDTH / 2.0, ground, far)])
	var bright := Color(lamp, BEAM_ALPHA)
	var pale := Color(lamp, 0.0)
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray([bright, bright, pale, pale])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _flat_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	return material


func _add(mesh: Mesh, material: Material, at: Vector3, yaw: float, tilt := 0.0) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.rotation = Vector3(tilt, yaw, 0.0)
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
		(light.beam as MeshInstance3D).mesh = _beams[state]
