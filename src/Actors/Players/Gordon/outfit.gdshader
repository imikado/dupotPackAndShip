shader_type canvas_item;

// Tenue de Gordon : remplace quatre teintes exactes, le reste est inchange
uniform vec4 from_0 : source_color;
uniform vec4 to_0 : source_color;
uniform vec4 from_1 : source_color;
uniform vec4 to_1 : source_color;
uniform vec4 from_2 : source_color;
uniform vec4 to_2 : source_color;
uniform vec4 from_3 : source_color;
uniform vec4 to_3 : source_color;

void fragment() {
	vec3 base = texture(TEXTURE, UV).rgb;
	if (distance(base, from_0.rgb) < 0.01) {
		COLOR.rgb *= to_0.rgb / max(base, vec3(0.001));
	}
	else if (distance(base, from_1.rgb) < 0.01) {
		COLOR.rgb *= to_1.rgb / max(base, vec3(0.001));
	}
	else if (distance(base, from_2.rgb) < 0.01) {
		COLOR.rgb *= to_2.rgb / max(base, vec3(0.001));
	}
	else if (distance(base, from_3.rgb) < 0.01) {
		COLOR.rgb *= to_3.rgb / max(base, vec3(0.001));
	}
}
