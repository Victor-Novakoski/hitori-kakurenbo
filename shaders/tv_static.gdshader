shader_type spatial;
render_mode unshaded;

uniform float unrest : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	float tick = floor(TIME * 24.0);
	vec2 cell = floor(UV * vec2(150.0, 110.0));
	float grain = hash(cell + tick * 1.37);
	float band = smoothstep(0.35, 0.0, abs(fract(UV.y + TIME * 0.25) - 0.5)) * unrest;
	ALBEDO = vec3(0.62, 0.75, 0.9) * mix(grain, grain * 0.2, band);
}
