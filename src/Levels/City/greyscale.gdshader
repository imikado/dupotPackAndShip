shader_type canvas_item;

// Voile de l'arrestation : ce qui est dessine dessous passe en gris assombri

uniform sampler2D screen : hint_screen_texture, filter_nearest;

void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	float grey = dot(c, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(vec3(grey * 0.75), 1.0);
}
