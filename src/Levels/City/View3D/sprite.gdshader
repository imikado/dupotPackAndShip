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

// Bosses : centre (xy) et rayon (z) en pixels de l'image ; 0 : vehicule intact
uniform vec4 dents[8];
uniform int dent_count = 0;

// Bruit fixe par pixel de l'image
float grain(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// Tole enfoncee : creux sombre au bord irregulier, pli clair et rayures
vec3 dented(vec3 color, vec2 px) {
	for (int i = 0; i < dent_count; i++) {
		vec2 off = px - dents[i].xy;
		float r = dents[i].z;
		// Bord casse par blocs de 2 px
		float d = length(off) + (grain(floor(px / 2.0)) - 0.5) * r * 0.7;
		if (d >= r) {
			continue;
		}
		// Deux rayures en diagonale, d'un pixel de large
		float line = floor(off.x) - floor(off.y);
		if ((line == 0.0 || line == -5.0) && d < r * 0.8) {
			return vec3(0.75, 0.75, 0.72);
		}
		if (d > r - 1.5 && off.x + off.y > 0.0) {
			return mix(color, vec3(0.8), 0.45);
		}
		return color * (d < r * 0.5 ? 0.2 : 0.42);
	}
	return color;
}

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
	vec3 color = c.rgb;
	if (dent_count > 0) {
		color = dented(color, floor(uv * vec2(textureSize(tex, 0))) + 0.5);
	}
	ALBEDO = color * tint.rgb;
}
