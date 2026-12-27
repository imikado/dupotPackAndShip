class_name CityLife3D
extends Node3D

## Vue 3D de CityLife : objets a percuter, mouton et marques des raccourcis.
## Affichage seul.

const HEIGHT := 2.5
const BIN_SCALE := 1.8
const BOX_SCALE := 0.7
const SHEEP_SIZE := Vector2(19.2, 14.4)
const SHEEP_FRAME := Vector2(32, 24)
const SHEEP_SHEET := "res://src/Actors/Props/Sheep/sheep.png"
const MARK_STEP := 24.0
const MARK_SIZE := Vector2i(7, 9)
const MARK_HEIGHT := 0.5

var objects: Array[Node3D] = []
var sheep := MeshInstance3D.new()
var _sheep_material: StandardMaterial3D
var _cardboard := ShaderMaterial.new()
var _bin_material := ShaderMaterial.new()
var _marks: Array[StandardMaterial3D] = []
var _tint := Color.WHITE
var _life: CityLife


func _init(life: CityLife, level: int) -> void:
	_life = life
	_cardboard.shader = CityMesh.SHADER
	_cardboard.set_shader_parameter("tex", load(CustomerMarker3D.DIR + "carton.png"))
	_bin_material.shader = CityMesh.SHADER
	var carton := CustomerMarker3D._box_mesh()
	var bin := CityProps.mesh_of("bin")
	for object in life.objects:
		var node := Node3D.new()
		node.position = Vector3(object.pos.x, 0.0, object.pos.y)
		if object.kind == "bin":
			_add_mesh(node, bin, _bin_material, Vector3.ZERO, BIN_SCALE)
		else:
			# Trois cartons en pile
			for offset: Vector3 in [Vector3(-3, 0, 0), Vector3(3, 0, 1), Vector3(0, 6, 0)]:
				_add_mesh(node, carton, _cardboard, offset, BOX_SCALE)
		add_child(node)
		objects.append(node)
	var mark := _mark_texture()
	for line in CityLife.shortcuts(level):
		var x := line[0].x + MARK_STEP / 2.0
		while x < line[1].x:
			var instance := MeshInstance3D.new()
			_marks.append(CustomerMarker3D.flat(instance, mark, Vector2(MARK_SIZE), MARK_HEIGHT))
			instance.position = Vector3(x, MARK_HEIGHT, line[0].y)
			add_child(instance)
			x += MARK_STEP
	_sheep_material = CustomerMarker3D.flat(sheep, load(SHEEP_SHEET), SHEEP_SIZE, HEIGHT)
	sheep.visible = false
	add_child(sheep)


func set_tint(tint: Color) -> void:
	_tint = tint
	_cardboard.set_shader_parameter("tint", tint)
	_bin_material.set_shader_parameter("tint", tint)
	_sheep_material.albedo_color = tint
	for material in _marks:
		material.albedo_color = tint


func sync(time: float) -> void:
	for i in objects.size():
		objects[i].visible = !_life.objects[i].smashed
	var appeared := !sheep.visible
	sheep.visible = _life.sheep_state != CityLife.Sheep.NONE
	if !sheep.visible:
		return
	var way := _life.sheep_to - _life.sheep_pos
	var step := int(time * 6.0) % 2
	# Planche : profil (0-1), de face (6-7), de dos (8-9)
	var frame := step
	if absf(way.y) > absf(way.x):
		frame = (6 if way.y > 0.0 else 8) + step
	var image := _sheep_material.albedo_texture.get_size()
	var width := SHEEP_FRAME.x / image.x
	var flipped := frame < 2 and way.x < 0.0
	_sheep_material.uv1_scale = Vector3(-width if flipped else width, SHEEP_FRAME.y / image.y, 1.0)
	_sheep_material.uv1_offset = Vector3((frame + int(flipped)) * width, 0.0, 0.0)
	var lift := _life.hop_height()
	sheep.position = Vector3(_life.sheep_pos.x, HEIGHT + lift, _life.sheep_pos.y - lift)
	if appeared:
		sheep.reset_physics_interpolation()


func _add_mesh(parent: Node3D, mesh: Mesh, material: Material, at: Vector3, size: float) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.scale = Vector3.ONE * size
	parent.add_child(instance)


## Chevron en pixels du jeu, vers l'est
static func _mark_texture() -> ImageTexture:
	var image := Image.create_empty(MARK_SIZE.x, MARK_SIZE.y, false, Image.FORMAT_RGBA8)
	var middle := MARK_SIZE.y / 2
	for y in MARK_SIZE.y:
		for x in 3:
			image.set_pixel(x + middle - absi(y - middle), y, Ui.COLOR_GOLD)
	return ImageTexture.create_from_image(image)
