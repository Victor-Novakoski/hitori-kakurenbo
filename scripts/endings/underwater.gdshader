shader_type canvas_item;
// O mundo visto de dentro da água: ondula devagar, azula e escurece nas bordas.

uniform sampler2D screen : hint_screen_texture, filter_linear;

void fragment() {
	vec2 wave = vec2(
		sin(SCREEN_UV.y * 9.0 + TIME * 0.9) + 0.6 * sin(SCREEN_UV.y * 23.0 - TIME * 1.4),
		sin(SCREEN_UV.x * 8.0 - TIME * 0.7) + 0.6 * sin(SCREEN_UV.x * 19.0 + TIME * 1.1)) * 0.0055;
	vec3 color = vec3(0.0);
	for (int i = -1; i <= 1; i++) {
		color += texture(screen, SCREEN_UV + wave * (1.0 + 0.35 * float(i))).rgb;
	}
	float edge = smoothstep(0.95, 0.25, distance(SCREEN_UV, vec2(0.5)));
	COLOR = vec4(color / 3.0 * vec3(0.5, 0.78, 0.86) * mix(0.25, 1.15, edge) + vec3(0.002, 0.006, 0.008), 1.0);
}
