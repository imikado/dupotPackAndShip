shader_type spatial;
render_mode unshaded, cull_back;

// Sprite de vehicule pose a plat dans la ville 3D
uniform sampler2D tex : source_color, filter_nearest, repeat_disable;
// Partie affichee, en UV : position (xy) et taille (zw)
uniform vec4 region = vec4(0.0, 0.0, 1.0, 1.0);
// Heure de la journee : teinte le vehicule
uniform vec4 tint : source_color = vec4(1.0);
// 0 = visible, 1 = disparu : trame de pixels jetes, sans transparence
uniform float fade : hint_range(0.0, 1.0) = 0.0;

const float BAYER[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };

void fragment() {
	ivec2 cell = ivec2(FRAGCOORD.xy) % 4;
	if ((BAYER[cell.y * 4 + cell.x] + 0.5) / 16.0 < fade) {
		discard;
	}
	vec2 uv = region.xy + UV * region.zw;
	vec4 c = textureLod(tex, uv, 0.0);
	if (c.a < 0.5) {
		discard;
	}
	ALBEDO = c.rgb * tint.rgb;
}
