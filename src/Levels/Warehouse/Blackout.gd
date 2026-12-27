extends Node2D

## Panne de courant : obscurite sur l'entrepot, halo de lampe autour de Gordon
## (par paliers, en pixels du jeu). La bande du tapis reste peu assombrie : les
## cartons et leurs bulles se lisent toujours. Son bord est adouci par paliers :
## l'alpha de chaque bande de `_draw` plafonne l'obscurite. Le HUD (CanvasLayer) n'est pas touche.

# Haut de la bande du tapis (bulles des cartons comprises)
const BELT_TOP := 176.0
const LAMP_OFFSET := Vector2(0, -12)
const MARGIN := 16.0
# Obscurite maximale : au-dessus du bord, par paliers, puis sur le tapis
const DARK := 0.94
const FADE: Array[float] = [0.8, 0.65, 0.5, 0.35]
const FADE_HEIGHT := 8.0
const BELT_DARK := 0.2

const CODE := """
shader_type canvas_item;
uniform vec2 lamp;
varying vec2 point;

void vertex() {
	point = VERTEX;
}

void fragment() {
	vec2 pixel = floor(point) + 0.5;
	float d = distance(pixel, lamp);
	float a = d < 38.0 ? 0.0 : (d < 48.0 ? 0.4 : (d < 58.0 ? 0.7 : 1.0));
	// COLOR.a : plafond de la bande dessinee
	a = min(a, COLOR.a);
	COLOR = vec4(0.02, 0.02, 0.07, a);
}
"""

var target: Node2D = null


func _ready() -> void:
	# Sous Gordon et les textes flottants (z 30), au-dessus du reste
	z_index = 28
	var shader := Shader.new()
	shader.code = CODE
	var mat := ShaderMaterial.new()
	mat.shader = shader
	material = mat
	_follow()


func _process(_delta: float) -> void:
	_follow()


func _follow() -> void:
	(material as ShaderMaterial).set_shader_parameter("lamp", target.position + LAMP_OFFSET)


func _draw() -> void:
	var fade_top := BELT_TOP - FADE.size() * FADE_HEIGHT
	_band(-MARGIN, fade_top, DARK)
	for i in FADE.size():
		_band(fade_top + i * FADE_HEIGHT, fade_top + (i + 1) * FADE_HEIGHT, FADE[i])
	_band(BELT_TOP, 270 + MARGIN, BELT_DARK)


func _band(top: float, bottom: float, alpha: float) -> void:
	draw_rect(Rect2(-MARGIN, top, 480 + MARGIN * 2, bottom - top), Color(1, 1, 1, alpha))
