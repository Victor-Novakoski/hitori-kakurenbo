shader_type canvas_item;
// Grão de filme e bordas escuras por cima da imagem do jogo.

uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float grain = 0.05;
uniform float vignette = 0.55;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 from_center = SCREEN_UV - 0.5;
	vec2 shift = from_center * 0.0025;
	vec3 color = vec3(texture(screen, SCREEN_UV + shift).r, texture(screen, SCREEN_UV).g, texture(screen, SCREEN_UV - shift).b);
	color += (hash(FRAGCOORD.xy + fract(TIME) * 100.0) - 0.5) * grain;
	color *= 1.0 - dot(from_center, from_center) * vignette;
	COLOR = vec4(color, 1.0);
}
