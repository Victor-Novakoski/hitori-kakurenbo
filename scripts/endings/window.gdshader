shader_type spatial;
render_mode unshaded, cull_disabled;
// As janelas da rua: vidro escuro da manhã, ou uma TV fora do ar lá dentro. Cada
// uma acende na sua vez, conforme lit vai de 0 a 1, e todas piscam juntas.

uniform float lit : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	// A parte inteira do UV diz qual janela é.
	float turn = hash(vec2(floor(UV.x), 3.0));
	float tick = floor(TIME * 24.0);
	float grain = hash(floor(UV * vec2(90.0, 64.0)) + tick * 1.37);
	float beat = 0.75 + 0.25 * hash(vec2(floor(TIME * 9.0), 1.0));
	float curtain = 0.55 + 0.45 * smoothstep(0.0, 0.25, UV.y);
	vec3 glass = mix(vec3(0.05, 0.06, 0.075), vec3(0.16, 0.16, 0.17), 1.0 - UV.y);
	vec3 screen = vec3(0.55, 0.68, 0.85) * mix(0.35, 1.0, grain) * beat * curtain;
	ALBEDO = mix(glass, screen, step(turn, lit - 0.001));
}
