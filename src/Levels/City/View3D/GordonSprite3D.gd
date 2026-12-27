class_name GordonSprite3D
extends Node3D

## Gordon a pied vu par la ville 3D : son image en cours a plat, tournee vers sa
## marche, son ombre et le carton qu'il porte devant lui. Il recopie un CityGordon.

# Au-dessus des vehicules
const HEIGHT := 3.0
const SHADOW_HEIGHT := 0.3
const SHADOW_SIZE := Vector2i(11, 11)
const CARTON_SIZE := 8.0
# Centre du carton devant celui de Gordon, dans ses mains
const CARTON_OFFSET := -9.0

var source: CityGordon
var body := MeshInstance3D.new()
var carton := MeshInstance3D.new()
var shadow := MeshInstance3D.new()
var _material := ShaderMaterial.new()
var _carton_material := ShaderMaterial.new()


func _init(of: CityGordon) -> void:
	source = of
	visible = false
	_material.shader = ActorSprite3D.SHADER
	var sheet := source.get_node("Sprite") as Sprite2D
	var plane := PlaneMesh.new()
	# Une image de la planche, a l'echelle du sprite 2D
	plane.size = sheet.texture.get_size() / Vector2(sheet.hframes, sheet.vframes) * sheet.scale
	body.mesh = plane
	_material.set_shader_parameter("tex", Cosmetics.outfit_texture(sheet.texture))
	body.material_override = _material
	body.position.y = HEIGHT
	add_child(body)

	_carton_material.shader = ActorSprite3D.SHADER
	_carton_material.set_shader_parameter("tex", load(CustomerMarker3D.DIR + "carton.png"))
	var box := PlaneMesh.new()
	box.size = Vector2.ONE * CARTON_SIZE
	carton.mesh = box
	carton.material_override = _carton_material
	carton.position = Vector3(0.0, HEIGHT + 0.1, CARTON_OFFSET)
	add_child(carton)

	CustomerMarker3D.flat(shadow, _shadow_texture(), Vector2(SHADOW_SIZE), SHADOW_HEIGHT) \
			.albedo_color = Color(0, 0, 0, ActorSprite3D.SHADOW_ALPHA)
	add_child(shadow)


## Disque en pixels du jeu
static func _shadow_texture() -> ImageTexture:
	var image := Image.create_empty(SHADOW_SIZE.x, SHADOW_SIZE.y, false, Image.FORMAT_RGBA8)
	var half := Vector2(SHADOW_SIZE) / 2.0
	for x in SHADOW_SIZE.x:
		for y in SHADOW_SIZE.y:
			if ((Vector2(x + 0.5, y + 0.5) - half) / half).length_squared() <= 1.0:
				image.set_pixel(x, y, Color.WHITE)
	return ImageTexture.create_from_image(image)


## Teinte de l'heure ; l'ombre noire n'en depend pas
func set_tint(tint: Color) -> void:
	_material.set_shader_parameter("tint", tint)
	_carton_material.set_shader_parameter("tint", tint)


## shown : Gordon est a pied
func sync(shown: bool) -> void:
	var appeared := shown and !visible
	visible = shown
	if !shown:
		return
	_copy_frame()
	rotation.y = -(source.heading + PI / 2)
	# Le decalage de l'ombre est donne dans le monde : il ne tourne pas
	var offset := ActorSprite3D.SHADOW_OFFSET
	shadow.position = Basis(Vector3.UP, -rotation.y) * Vector3(offset.x, 0.0, offset.y) \
			+ Vector3(0.0, SHADOW_HEIGHT, 0.0)
	carton.visible = source.carrying and source.pose == CityGordon.Pose.WALK
	var at := Vector3(source.position.x, 0.0, source.position.y)
	var jumped := appeared or position.distance_to(at) > City3D.TELEPORT
	position = at
	if jumped:
		reset_physics_interpolation()


## Planche et case du sprite 2D : marche (ligne selon le colis) ou chute
func _copy_frame() -> void:
	var sheet := source.get_node("Sprite") as Sprite2D
	_material.set_shader_parameter("tex", Cosmetics.outfit_texture(sheet.texture))
	var cell := Vector2.ONE / Vector2(sheet.hframes, sheet.vframes)
	var at := Vector2(sheet.frame_coords) * cell
	_material.set_shader_parameter("region", Vector4(at.x, at.y, cell.x, cell.y))
