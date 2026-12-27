class_name ScooterSprite3D
extends ActorSprite3D

## Scooter du joueur vu par la ville 3D : vu de dessus, Gordon assis dessus
## quand il le conduit ; couche (CityVehicle.fallen), son profil les remplace.

# Gordon par-dessus le scooter
const RIDER_HEIGHT := 3.0
# Centre de Gordon derriere celui du scooter : ses pattes sur le guidon
const RIDER_OFFSET := 2.0

var rider := MeshInstance3D.new()
var lying := MeshInstance3D.new()
var lying_shadow := MeshInstance3D.new()
var _rider_material := ShaderMaterial.new()
var _lying_material := ShaderMaterial.new()
var _lying_shadow_material: StandardMaterial3D


func _init(of: CityVehicle, texture: Texture2D, region: Rect2) -> void:
	super(of, texture, region)
	var sheet := CityGordon.SCOOTER_SHEET
	var cell := Vector2(sheet.get_width() / 3.0, sheet.get_height())
	var seat := PlaneMesh.new()
	# Meme echelle que Gordon a pied
	seat.size = cell * CityVehicle.SPRITE_SCALE
	_rider_material.shader = SHADER
	_rider_material.set_shader_parameter("tex", Cosmetics.outfit_texture(sheet))
	_rider_material.set_shader_parameter("region", Vector4(0.0, 0.0, 1.0 / 3.0, 1.0))
	rider.mesh = seat
	rider.material_override = _rider_material
	rider.position = Vector3(0.0, RIDER_HEIGHT, RIDER_OFFSET)
	rider.visible = false
	add_child(rider)

	var side := CityVehicle.fallen_texture_of(of.kind)
	var part := CityVehicle.FALLEN_REGION
	var full := side.get_size()
	var mesh := PlaneMesh.new()
	mesh.size = part.size * CityVehicle.SPRITE_SCALE
	_lying_material.shader = SHADER
	_lying_material.set_shader_parameter("tex", side)
	_lying_material.set_shader_parameter("region", Vector4(part.position.x / full.x,
			part.position.y / full.y, part.size.x / full.x, part.size.y / full.y))
	lying.mesh = mesh
	lying.material_override = _lying_material
	lying.position.y = HEIGHT
	# Le profil a l'avant a droite, le vehicule l'a vers -Z
	lying.rotation.y = PI / 2
	lying.visible = false
	add_child(lying)
	_lying_shadow_material = _shadow_material.duplicate()
	_lying_shadow_material.albedo_texture = side
	_lying_shadow_material.uv1_scale = Vector3(part.size.x / full.x, part.size.y / full.y, 1.0)
	_lying_shadow_material.uv1_offset = Vector3(part.position.x / full.x, part.position.y / full.y, 0.0)
	lying_shadow.mesh = mesh
	lying_shadow.material_override = _lying_shadow_material
	lying_shadow.rotation.y = PI / 2
	lying_shadow.visible = false
	add_child(lying_shadow)


func set_tint(tint: Color) -> void:
	super(tint)
	_rider_material.set_shader_parameter("tint", tint)
	_lying_material.set_shader_parameter("tint", tint)


func _set_body(fade: float) -> void:
	super(fade)
	_rider_material.set_shader_parameter("fade", fade)
	_lying_material.set_shader_parameter("fade", fade)


func place(world: Vector2, angle: float) -> void:
	super(world, angle)
	lying_shadow.position = _shadow.position
	_lying_shadow_material.albedo_color = _shadow_material.albedo_color


## Apres follow : on_board, Gordon n'est pas a pied
func ride(on_board: bool) -> void:
	var vehicle := source as CityVehicle
	var down := vehicle.fallen
	_body.visible = !down
	_shadow.visible = !down
	lying.visible = down
	lying_shadow.visible = down
	rider.visible = on_board and !down and vehicle.state == CityVehicle.State.DRIVEN
