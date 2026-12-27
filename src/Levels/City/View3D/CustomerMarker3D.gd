class_name CustomerMarker3D
extends Node3D

## Client vu par la ville 3D : anneau or qui pulse et fleche qui rebondit la ou
## poser le colis ; une fois livre, le carton et une coche verte. Il recopie un
## CustomerMarker 2D (visible et done).

const DIR := "res://src/Levels/City/View3D/"
const BOX_SIZE := 10.0
const GROUND_HEIGHT := 0.4
const ARROW_LOW := 18.0
const ARROW_HIGH := 24.0
# La fleche est au nord du carton : sa pointe le designe sans le cacher
const ARROW_OFFSET := -10.0
# Anneau d'un client a livrer a pied (fragile, geant) : rouge et carre
const ON_FOOT_TINT := Color(1.0, 0.35, 0.35)

var source: CustomerMarker
var box := MeshInstance3D.new()
var ring := MeshInstance3D.new()
var arrow := MeshInstance3D.new()
var check := MeshInstance3D.new()


func _init(of: CustomerMarker) -> void:
	source = of
	position = Vector3(of.position.x, 0.0, of.position.y)

	box.mesh = _box_mesh()
	var cardboard := ShaderMaterial.new()
	cardboard.shader = CityMesh.SHADER
	cardboard.set_shader_parameter("tex", load(DIR + "carton.png"))
	box.material_override = cardboard
	add_child(box)

	flat(ring, load(DIR + "ring.png"), Vector2(24, 24), GROUND_HEIGHT)
	add_child(ring)
	if of.on_foot:
		(ring.material_override as StandardMaterial3D).albedo_color = ON_FOOT_TINT
		# Un second anneau a 45 degres : la forme change aussi
		var second := MeshInstance3D.new()
		second.mesh = ring.mesh
		second.material_override = ring.material_override
		second.rotation.y = PI / 4
		ring.add_child(second)
	# La coche est posee sur le carton
	flat(check, load(DIR + "check.png"), Vector2(8, 6), BOX_SIZE + GROUND_HEIGHT)
	add_child(check)
	setup_arrow(arrow)
	add_child(arrow)


## Fleche qui montre une cible au sud d'elle
static func setup_arrow(instance: MeshInstance3D) -> void:
	var material := flat(instance, load(DIR + "arrow.png"), Vector2(11, 12), ARROW_LOW)
	instance.position.z = ARROW_OFFSET
	# Toujours visible : dessinee apres le reste, sans test de profondeur
	material.no_depth_test = true
	material.render_priority = 1


static func bounce(time: float) -> float:
	return lerpf(ARROW_LOW, ARROW_HIGH, absf(sin(time * 4.0)))


## Un sprite a plat, face au ciel
static func flat(instance: MeshInstance3D, texture: Texture2D, size: Vector2, height: float) -> StandardMaterial3D:
	var mesh := PlaneMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.texture_repeat = false
	material.albedo_texture = texture
	instance.mesh = mesh
	instance.material_override = material
	instance.position.y = height
	return material


static func _box_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := BOX_SIZE / 2.0
	var rect := Rect2(-half, -half, BOX_SIZE, BOX_SIZE)
	CityMesh.quad(st, Vector3(-half, BOX_SIZE, -half), Vector3(half, BOX_SIZE, -half),
			Vector3(half, BOX_SIZE, half), Vector3(-half, BOX_SIZE, half), Vector2.ZERO, Vector2.ONE, Color.WHITE)
	for side: int in CityMesh.Side.values():
		CityMesh._face(st, rect, side, BOX_SIZE, 0.0, Vector2.ONE)
	return st.commit()


## time : horloge de la simulation, qui anime l'anneau et la fleche
func sync(time: float) -> void:
	visible = source.visible
	box.visible = source.done
	ring.visible = !source.done
	arrow.visible = !source.done
	check.visible = source.done
	if !visible or source.done:
		return
	var pulse := 1.0 + 0.25 * fmod(time * 1.5, 1.0)
	ring.scale = Vector3(pulse, 1.0, pulse)
	arrow.position.y = bounce(time)
