shader_type spatial;
render_mode depth_draw_never, shadows_disabled;
// Escorrido de chuva na parede: forte em cima, some para baixo e para os lados.
// A parte inteira do UV sorteia o desenho.

uniform vec3 color : source_color = vec3(0.12, 0.105, 0.09);

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}

float noise(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}

void fragment() {
	float seed = floor(UV.x);
	vec2 at = vec2(fract(UV.x), UV.y);
	float thread = noise(at.x * 9.0 + seed * 13.0) * 0.65 + noise(at.x * 27.0 + seed * 7.0) * 0.35;
	float reach = 1.0 - smoothstep(thread * 0.75, thread * 0.75 + 0.35, at.y);
	float sides = smoothstep(0.0, 0.25, at.x) * (1.0 - smoothstep(0.75, 1.0, at.x));
	ALBEDO = color;
	ROUGHNESS = 1.0;
	ALPHA = reach * sides * 0.55 * mix(0.5, 1.0, thread);
}
