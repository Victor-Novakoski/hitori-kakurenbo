shader_type spatial;
render_mode unshaded, cull_disabled;
// As janelas da rua: cortina atrás do vidro que reflete o céu, ou uma TV fora do ar lá
// dentro. Cada uma acende na sua vez, conforme lit vai de 0 a 1, e todas piscam juntas.

uniform float lit : hint_range(0.0, 1.0) = 0.0;
// O céu refletido, da noite (0) à manhã (1).
uniform float day : hint_range(0.0, 1.0) = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	// A parte inteira do UV diz qual janela é.
	float number = floor(UV.x);
	vec2 at = vec2(fract(UV.x), UV.y);
	float turn = hash(vec2(number, 3.0));
	float tick = floor(TIME * 24.0);
	float grain = hash(floor(UV * vec2(90.0, 64.0)) + tick * 1.37);
	float beat = 0.75 + 0.25 * hash(vec2(floor(TIME * 9.0), 1.0));
	// Duas cortinas, mais ou menos fechadas, com pregas.
	float gap = hash(vec2(number, 8.0)) * 0.24;
	float drawn = smoothstep(gap, gap + 0.012, abs(at.x - 0.5 + (hash(vec2(number, 5.0)) - 0.5) * 0.3));
	float pleats = 0.5 + 0.5 * sin(at.x * 70.0 + sin(at.x * 19.0 + number) * 4.0 + at.y * 0.8);
	pleats = mix(0.5, pleats, 0.55);
	vec3 dye = mix(vec3(0.05, 0.044, 0.036), vec3(0.022, 0.027, 0.034), hash(vec2(number, 6.0)));
	vec3 inside = mix(vec3(0.008, 0.009, 0.012), dye * mix(0.45, 1.0, pleats) * mix(1.0, 0.7, at.y), drawn);
	// O vidro não é liso: o céu refletido ondula, e cada folha pende para um lado.
	vec3 view = normalize(VIEW);
	vec3 face = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 bent = normalize(face + vec3(noise(vec2(UV.x * 5.0, UV.y * 3.0)) - 0.5, noise(vec2(UV.x * 4.0 + 7.0, UV.y * 3.0)) - 0.5, 0.0) * 0.05);
	vec3 seen = (INV_VIEW_MATRIX * vec4(reflect(-view, bent), 0.0)).xyz;
	vec3 sky = mix(vec3(0.5, 0.4, 0.36), vec3(0.2, 0.26, 0.38), smoothstep(0.0, 0.7, seen.y + noise(seen.xy * 5.0) * 0.2));
	// Os telhados e os fios do lado de cá.
	sky = mix(vec3(0.045, 0.045, 0.055), sky, smoothstep(0.10, 0.14, seen.y + noise(vec2(seen.x * 7.0, 2.0)) * 0.12));
	float mirror = 0.10 + 0.90 * pow(1.0 - clamp(dot(view, bent), 0.0, 1.0), 4.0);
	vec3 shine = sky * mirror * 1.1 * mix(0.12, 1.0, day);
	vec3 glass = inside * mix(0.12, 1.0, day) + shine;
	// Pela fresta a TV aparece inteira; através do pano, filtrada pelas pregas.
	vec3 screen = vec3(0.55, 0.68, 0.85) * mix(0.35, 1.0, grain) * beat * mix(1.15, mix(0.7, 1.05, pleats), drawn);
	ALBEDO = mix(glass, screen + shine * 0.3, step(turn, lit - 0.001));
}
