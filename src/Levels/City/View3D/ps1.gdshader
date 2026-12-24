shader_type spatial;
render_mode unshaded, cull_back;

uniform sampler2D tex : source_color, filter_nearest, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
// Partie de la texture couverte par les UV (0 a 1) : position (xy) et taille (zw)
uniform vec4 uv_rect = vec4(0.0, 0.0, 1.0, 1.0);
// 0 = visible, 1 = disparu : trame de pixels jetes, comme sprite.gdshader
uniform float fade : hint_range(0.0, 1.0) = 0.0;
// Tremblement des sommets de la PS1 : cale sur la grille du rendu
uniform vec2 snap_res = vec2(720.0, 405.0);
uniform float snap = 0.0;
// Textures non corrigees en perspective, comme sur PS1 (0 = correct)
uniform float affine = 0.0;
// Nuit : les fenetres allumees echappent a la teinte et a l'ombrage (0 a 1).
// Reserve aux murs et aux vitrines
uniform float night : hint_range(0.0, 1.0) = 0.0;
// LIT de tools/citySprites.py
const vec3 LIT = vec3(250.0, 214.0, 124.0) / 255.0;
varying vec3 auv;

const float BAYER[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };

void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (snap > 0.5) {
		clip.xy = round(clip.xy / clip.w * snap_res * 0.5) / (snap_res * 0.5) * clip.w;
	}
	float k = mix(1.0, clip.w, affine);
	auv = vec3(UV * k, k);
	POSITION = clip;
}

void fragment() {
	ivec2 cell = ivec2(FRAGCOORD.xy) % 4;
	if ((BAYER[cell.y * 4 + cell.x] + 0.5) / 16.0 < fade) {
		discard;
	}
	vec4 texel = texture(tex, uv_rect.xy + auv.xy / auv.z * uv_rect.zw);
	vec3 c = texel.rgb * COLOR.rgb * tint.rgb;
	if (distance(texel.rgb, LIT) < 0.02) {
		c = mix(c, texel.rgb, night);
	}
	ALBEDO = c;
}
