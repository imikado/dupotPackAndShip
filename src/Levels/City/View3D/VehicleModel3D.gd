class_name VehicleModel3D
extends ActorSprite3D

## Vehicule en volume (tools/blender/vehicles.py), habille de son sprite en
## projection verticale. L'ombre plate reste celle d'ActorSprite3D.

const MODELS := CityProps.MODELS
const PS1 := preload("res://src/Levels/City/View3D/ps1.gdshader")
const OUTLINE := preload("res://src/Levels/City/View3D/outline.gdshader")
# Debord du contour or, en unites du monde
const OUTLINE_SIZE := 1.0

var body: MeshInstance3D
var outline: MeshInstance3D
var _mesh: Mesh
var _uv_rect: Rect2


## Le volume du modele, ou le sprite a plat si le .glb manque.
## body_px : carrosserie dans la texture, couverte par les UV du modele.
static func create(of: Node2D, model: String, texture: Texture2D, region: Rect2, body_px: Rect2,
		height := ActorSprite3D.HEIGHT) -> ActorSprite3D:
	var mesh := CityProps.mesh_of(model)
	if mesh == null:
		return ActorSprite3D.new(of, texture, region, height)
	var actor := VehicleModel3D.new(of, texture, region, height)
	actor._dress(mesh, texture, body_px)
	return actor


# Le sprite a plat n'est pas construit : le volume arrive par _dress
func _build_body(_plane: PlaneMesh, _texture: Texture2D, _region: Rect2, _height: float) -> void:
	pass


func _dress(mesh: Mesh, texture: Texture2D, body_px: Rect2) -> void:
	_mesh = mesh
	var full := texture.get_size()
	_uv_rect = Rect2(body_px.position / full, body_px.size / full)
	_material.shader = PS1
	_material.set_shader_parameter("tex", texture)
	_material.set_shader_parameter("uv_rect", Vector4(_uv_rect.position.x, _uv_rect.position.y,
			_uv_rect.size.x, _uv_rect.size.y))
	body = MeshInstance3D.new()
	body.mesh = mesh
	body.material_override = _material
	add_child(body)

	# Contour : la coque agrandie, dont on ne voit que l'interieur
	var size := mesh.get_aabb().size
	var material := ShaderMaterial.new()
	material.shader = OUTLINE
	material.set_shader_parameter("color", Ui.COLOR_GOLD)
	outline = MeshInstance3D.new()
	outline.mesh = mesh
	outline.material_override = material
	outline.scale = Vector3(1.0 + 2.0 * OUTLINE_SIZE / size.x, 1.0, 1.0 + 2.0 * OUTLINE_SIZE / size.z)
	outline.visible = false
	add_child(outline)


func _set_body(fade: float) -> void:
	_material.set_shader_parameter("fade", fade)
