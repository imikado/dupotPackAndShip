class_name CityProps
extends Node3D

## Arbres et mobilier de la ville 3D (tools/blender/props.py) : un MultiMesh par
## type, rempli depuis les donnees
## de la ville jouee (CityVariant). Aucune collision, comme dans le decor 2D.

const MODELS := "res://src/Levels/City/View3D/Models/%s.glb"
# Rayon du modele "tree_big" : les arbres des parcs sont mis a son echelle
const TREE_RADIUS := 11.0
# Du pied du lampadaire a la verticale de sa tete (props.py)
const LAMP_REACH := 3.0
# Rien a moins de cette distance d'un poteau de feu : il le generait
const POLE_CLEARANCE := 24.0
const HALO_SIZE := 22.0
const HALO_HEIGHT := 0.2
const HALO_ALPHA := 0.3

## Donnees de la ville (CityVariant.blocks), posees avant l'ajout a l'arbre
var data := {}
var _material := ShaderMaterial.new()
var _halo_material := StandardMaterial3D.new()
var _halos: MultiMeshInstance3D


func _init() -> void:
	# Immobiles : rien a interpoler
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	# Sans texture : la couleur vient des sommets
	_material.shader = CityMesh.SHADER
	var placed := transforms(data)
	for kind: String in placed:
		_add_multimesh(kind, mesh_of(kind), placed[kind], _material)

	_halo_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_halo_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_halo_material.texture_repeat = false
	_halo_material.albedo_texture = load(CityMesh.DIR + "halo.png")
	var ground := PlaneMesh.new()
	ground.size = Vector2(HALO_SIZE, HALO_SIZE)
	var spots: Array[Transform3D] = []
	for lamp: Transform3D in placed.lamp:
		var head := lamp * Vector3(0.0, 0.0, -LAMP_REACH)
		spots.append(Transform3D(Basis.IDENTITY, Vector3(head.x, HALO_HEIGHT, head.z)))
	_halos = _add_multimesh("halo", ground, spots, _halo_material)
	set_daylight(Color.WHITE, 0.0)


## Maillage d'un .glb de Models/, null s'il manque
static func mesh_of(model: String) -> Mesh:
	var path := MODELS % model
	if !ResourceLoader.exists(path):
		return null
	var scene := (load(path) as PackedScene).instantiate()
	var found := scene.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = null if found.is_empty() else (found[0] as MeshInstance3D).mesh
	scene.free()
	return mesh


## Teinte de l'heure ; les halos des lampadaires ne s'allument qu'avec la nuit
func set_daylight(tint: Color, night: float) -> void:
	_material.set_shader_parameter("tint", tint)
	_halo_material.albedo_color = Color(Ui.COLOR_GOLD, HALO_ALPHA * night)
	_halos.visible = night > 0.0


## Placement de chaque objet, par nom de modele (ville du niveau 1 par defaut)
static func transforms(city: Dictionary = {}) -> Dictionary:
	if city.is_empty():
		city = CityVariant.blocks(1)
	var out := {}
	for kind in ["tree_big", "tree", "lamp", "bench", "bin", "hydrant"]:
		var list: Array[Transform3D] = []
		out[kind] = list
	var poles := TrafficLights3D.pole_spots()
	for tree: Dictionary in city["TREES"]:
		var pos: Vector2 = tree["pos"]
		if hides_pole(pos, poles):
			continue
		var size: float = tree["radius"] / TREE_RADIUS
		out.tree_big.append(Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3(pos.x, 0.0, pos.y)))
	for item: Dictionary in city["FURNITURE"]:
		var kind: String = item["kind"]
		var pos: Vector2 = item["pos"]
		if hides_pole(pos, poles):
			continue
		var basis := Basis.IDENTITY
		if kind == "lamp" or kind == "bench":
			var toward := to_street(pos)
			basis = Basis.looking_at(Vector3(toward.x, 0.0, toward.y))
		out[kind].append(Transform3D(basis, Vector3(pos.x, 0.0, pos.y)))
	return out


static func hides_pole(pos: Vector2, poles: Array[Vector2]) -> bool:
	return poles.any(func(c: Vector2): return c.distance_to(pos) < POLE_CLEARANCE)


## Ecart au plus proche axe de rue, sur un seul des deux axes
static func to_street(pos: Vector2) -> Vector2:
	var last := Vector2.ONE * (CityLayout.GRID - 1)
	var idx := ((pos - Vector2.ONE * CityLayout.MARGIN) / CityLayout.CELL).round().clamp(Vector2.ZERO, last)
	var gap := Vector2.ONE * CityLayout.MARGIN + idx * CityLayout.CELL - pos
	return Vector2(gap.x, 0.0) if absf(gap.x) < absf(gap.y) else Vector2(0.0, gap.y)


func _add_multimesh(node_name: String, mesh: Mesh, at: Array[Transform3D], material: Material) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = at.size()
	for i in at.size():
		multimesh.set_instance_transform(i, at[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multimesh
	instance.material_override = material
	add_child(instance)
	return instance
