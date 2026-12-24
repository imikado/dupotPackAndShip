shader_type spatial;
render_mode unshaded, cull_front;

// Contour du vehicule conduit : copie agrandie du modele, faces arriere seules
uniform vec4 color : source_color = vec4(1.0);
uniform float fade : hint_range(0.0, 1.0) = 0.0;

const float BAYER[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };

void fragment() {
	ivec2 cell = ivec2(FRAGCOORD.xy) % 4;
	if ((BAYER[cell.y * 4 + cell.x] + 0.5) / 16.0 < fade) {
		discard;
	}
	ALBEDO = color.rgb;
}
