class_name ActorSprite3D
extends Node3D

## Vehicule vu par la ville 3D (conduit, gare ou en circulation) : son sprite a plat au-dessus du sol, et son
## ombre. Il recopie un noeud 2D de la simulation (place par City3D.sync).

# Bas : la perspective ne doit pas ecarter le sprite de sa collision
const HEIGHT := 2.0
const SHADOW_HEIGHT := 0.3
const SHADOW_OFFSET := Vector2(2.0, 2.0)
const SHADOW_ALPHA := 0.4
# Vehicules : ombre plus marquee, et d'autant plus longue (en x et en y) que le vehicule est haut.
# SHADOW_OFFSET et SHADOW_ALPHA restent ceux de Gordon
const VEHICLE_SHADOW_ALPHA := 0.5
const SHADOW_LENGTHS := {"scooter": 2.0, "car": 3.0, "ecar": 3.0, "truck_med": 4.5, "truck_big": 5.5}
# Sans type (circulation, parkings) : une voiture
const SHADOW_LENGTH := 3.0
const SHADER := preload("res://src/Levels/City/View3D/sprite.gdshader")

var source: Node2D
var shadow_offset := Vector2.ONE * SHADOW_LENGTH
var _material := ShaderMaterial.new()
var _body := MeshInstance3D.new()
var _shadow := MeshInstance3D.new()
var _shadow_material := StandardMaterial3D.new()
# Centre de la partie affichee, en pixels de l'image ; bosses deja envoyees au shader
var _center := Vector2.ZERO
var _dents: Array[Vector3] = []


func _init(of: Node2D, texture: Texture2D, region: Rect2, height := HEIGHT) -> void:
	source = of
	_center = region.get_center()
	if of is CityVehicle:
		shadow_offset = Vector2.ONE * SHADOW_LENGTHS.get((of as CityVehicle).kind, SHADOW_LENGTH)
	var full := texture.get_size()
	var mesh := PlaneMesh.new()
	mesh.size = region.size * CityVehicle.SPRITE_SCALE
	_build_body(mesh, texture, region, height)
	_build_shadow(mesh, texture, region)


## Le vehicule lui-meme, a plat
func _build_body(mesh: PlaneMesh, texture: Texture2D, region: Rect2, height: float) -> void:
	var full := texture.get_size()
	_material.shader = SHADER
	_material.set_shader_parameter("tex", texture)
	_material.set_shader_parameter("region", Vector4(region.position.x / full.x, region.position.y / full.y,
			region.size.x / full.x, region.size.y / full.y))
	_body.mesh = mesh
	_body.material_override = _material
	_body.position.y = height
	add_child(_body)


## Ombre : la meme forme en noir ; son decalage ne tourne pas avec le vehicule
func _build_shadow(mesh: PlaneMesh, texture: Texture2D, region: Rect2) -> void:
	var full := texture.get_size()
	_shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_shadow_material.texture_repeat = false
	_shadow_material.albedo_texture = texture
	_shadow_material.albedo_color = Color(0, 0, 0, VEHICLE_SHADOW_ALPHA)
	_shadow_material.uv1_scale = Vector3(region.size.x / full.x, region.size.y / full.y, 1.0)
	_shadow_material.uv1_offset = Vector3(region.position.x / full.x, region.position.y / full.y, 0.0)
	_shadow.mesh = mesh
	_shadow.material_override = _shadow_material
	add_child(_shadow)


## Teinte de l'heure ; l'ombre noire n'en depend pas
func set_tint(tint: Color) -> void:
	_material.set_shader_parameter("tint", tint)


## Fondu du vehicule parti
func _set_body(fade: float) -> void:
	_material.set_shader_parameter("fade", fade)


## Recopie le noeud 2D ; angle : orientation 2D, l'avant du sprite vers -Z
func follow(angle: float) -> void:
	var fade := 1.0 - source.modulate.a
	visible = source.visible
	_set_body(fade)
	_shadow_material.albedo_color.a = VEHICLE_SHADOW_ALPHA * (1.0 - fade)
	place(source.position, angle)
	if source is CityVehicle:
		_show_dents((source as CityVehicle).dents)


## Envoie les bosses au materiau, seulement quand elles changent
func _show_dents(dents: Array[Vector3]) -> void:
	if dents == _dents:
		return
	_dents.assign(dents)
	var pixels := PackedVector4Array()
	for dent in dents:
		var at := _center + Vector2(dent.x, dent.y) / CityVehicle.SPRITE_SCALE
		pixels.append(Vector4(at.x, at.y, dent.z / CityVehicle.SPRITE_SCALE, 0.0))
	pixels.resize(CityVehicle.DENT_MAX)
	_material.set_shader_parameter("dents", pixels)
	_material.set_shader_parameter("dent_count", dents.size())


## Pose le sprite et son ombre ; sert seul aux voitures de parking, sans noeud 2D
func place(world: Vector2, angle: float) -> void:
	var at := Vector3(world.x, 0.0, world.y)
	var jumped := position.distance_to(at) > City3D.TELEPORT
	position = at
	rotation.y = -angle
	# Le decalage est donne dans le monde : on le ramene dans le repere tourne
	_shadow.position = Basis(Vector3.UP, angle) * Vector3(shadow_offset.x, 0.0, shadow_offset.y) \
			+ Vector3(0.0, SHADOW_HEIGHT, 0.0)
	if jumped:
		reset_physics_interpolation()
