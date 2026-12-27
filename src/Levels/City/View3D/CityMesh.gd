class_name CityMesh
extends RefCounted

## Volumes de la ville, construits depuis les donnees de la
## ville jouee (CityVariant) : un mesh par texture.

const DIR := "res://src/Levels/City/View3D/"
const SHADER := preload("res://src/Levels/City/View3D/ps1.gdshader")

const WALLS := 8
const SHOPS := 4
## Hauteur du rez-de-chaussee et cote d'une texture de mur
const GROUND_FLOOR := 12.0
const TILE := 48.0

# Une teinte par orientation : la PS1 n'eclaire pas, les sommets sont colores
const TINT_SOUTH := Color(1.0, 1.0, 1.0)
const TINT_WEST := Color(0.85, 0.85, 0.88)
const TINT_EAST := Color(0.68, 0.68, 0.75)
const TINT_NORTH := Color(0.5, 0.5, 0.6)

enum Side { SOUTH, NORTH, EAST, WEST }


## Les meshes des immeubles : murs, vitrines puis toits (13 au plus)
static func build_buildings(level: int) -> Array[MeshInstance3D]:
	var walls: Array[SurfaceTool] = []
	var shops: Array[SurfaceTool] = []
	for i in WALLS:
		walls.append(_surface())
	for i in SHOPS:
		shops.append(_surface())
	var roofs := _surface()
	var atlas := CityVariant.roofs(level)
	var atlas_size := atlas.get_size()

	var buildings: Array = CityVariant.blocks(level)["BUILDINGS"]
	for block: Dictionary in buildings:
		var rect: Rect2 = block["rect"]
		var height: float = block["height"]
		var region: Rect2 = block["roof"]
		var x0 := rect.position.x
		var z0 := rect.position.y
		var x1 := rect.end.x
		var z1 := rect.end.y
		quad(roofs, Vector3(x0, height, z0), Vector3(x1, height, z0), Vector3(x1, height, z1), Vector3(x0, height, z1),
			region.position / atlas_size, region.end / atlas_size, Color.WHITE)
		for side: int in Side.values():
			if is_hidden(block, side, buildings):
				continue
			var width := rect.size.x if side == Side.SOUTH or side == Side.NORTH else rect.size.y
			# Les murs sont cales sur le haut : la derniere rangee de fenetres est entiere
			_face(walls[block["wall"]], rect, side, height, GROUND_FLOOR, Vector2(width / TILE, (height - GROUND_FLOOR) / TILE))
			_face(shops[block["shop"]], rect, side, GROUND_FLOOR, 0.0, Vector2(width / TILE, 1.0))

	var meshes: Array[MeshInstance3D] = []
	for i in WALLS:
		_commit(meshes, walls[i], "Wall%d" % i, load(DIR + "wall-%d.png" % i))
	for i in SHOPS:
		_commit(meshes, shops[i], "Shop%d" % i, load(DIR + "shop-%d.png" % i))
	_commit(meshes, roofs, "Roofs", atlas)
	return meshes


## Mur mitoyen : tout le cote est colle a un voisin au moins aussi haut
static func is_hidden(block: Dictionary, side: int, buildings: Array) -> bool:
	var rect: Rect2 = block["rect"]
	var height: float = block["height"]
	for other: Dictionary in buildings:
		var next: Rect2 = other["rect"]
		if next == rect or float(other["height"]) < height:
			continue
		var covers_x := next.position.x <= rect.position.x and next.end.x >= rect.end.x
		var covers_z := next.position.y <= rect.position.y and next.end.y >= rect.end.y
		match side:
			Side.SOUTH:
				if covers_x and next.position.y == rect.end.y:
					return true
			Side.NORTH:
				if covers_x and next.end.y == rect.position.y:
					return true
			Side.EAST:
				if covers_z and next.position.x == rect.end.x:
					return true
			Side.WEST:
				if covers_z and next.end.x == rect.position.x:
					return true
	return false


## Coins vus de face : a haut-gauche, b haut-droite, c bas-droite, d bas-gauche
static func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, u0: Vector2, u1: Vector2, color: Color) -> void:
	var points: Array[Vector3] = [a, b, c, a, c, d]
	var uvs: Array[Vector2] = [u0, Vector2(u1.x, u0.y), u1, u0, u1, Vector2(u0.x, u1.y)]
	for i in 6:
		st.set_color(color)
		st.set_uv(uvs[i])
		st.add_vertex(points[i])


## Une facade de l'emprise, entre les hauteurs t (haut) et b (bas)
static func _face(st: SurfaceTool, rect: Rect2, side: int, t: float, b: float, u1: Vector2) -> void:
	var x0 := rect.position.x
	var z0 := rect.position.y
	var x1 := rect.end.x
	var z1 := rect.end.y
	match side:
		Side.SOUTH:
			quad(st, Vector3(x0, t, z1), Vector3(x1, t, z1), Vector3(x1, b, z1), Vector3(x0, b, z1), Vector2.ZERO, u1, TINT_SOUTH)
		Side.NORTH:
			quad(st, Vector3(x1, t, z0), Vector3(x0, t, z0), Vector3(x0, b, z0), Vector3(x1, b, z0), Vector2.ZERO, u1, TINT_NORTH)
		Side.EAST:
			quad(st, Vector3(x1, t, z1), Vector3(x1, t, z0), Vector3(x1, b, z0), Vector3(x1, b, z1), Vector2.ZERO, u1, TINT_EAST)
		Side.WEST:
			quad(st, Vector3(x0, t, z0), Vector3(x0, t, z1), Vector3(x0, b, z1), Vector3(x0, b, z0), Vector2.ZERO, u1, TINT_WEST)


static func _surface() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _commit(meshes: Array[MeshInstance3D], st: SurfaceTool, node_name: String, texture: Texture2D) -> void:
	var mesh := st.commit()
	# Aucune face : pas de noeud
	if mesh.get_surface_count() == 0:
		return
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("tex", texture)
	material.set_shader_parameter("snap", 1.0)
	material.set_shader_parameter("affine", 1.0)
	mesh.surface_set_material(0, material)
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	meshes.append(instance)
