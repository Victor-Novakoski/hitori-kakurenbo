shader_type sky;
// Céu parado de propósito: usar TIME refaria a luz do céu a cada quadro.

uniform vec3 moon_direction = vec3(0.305, 0.841, 0.446);
uniform vec3 low_color : source_color = vec3(0.09, 0.12, 0.2);
uniform vec3 high_color : source_color = vec3(0.02, 0.03, 0.07);

float hash(vec3 p) {
	p = fract(p * vec3(123.34, 456.21, 289.17));
	p += dot(p, p.yzx + 45.32);
	return fract((p.x + p.y) * p.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(vec3(i, 1.0)), hash(vec3(i + vec2(1, 0), 1.0)), f.x), mix(hash(vec3(i + vec2(0, 1), 1.0)), hash(vec3(i + vec2(1, 1), 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float total = 0.0;
	float weight = 0.5;
	for (int i = 0; i < 5; i++) {
		total += value_noise(p) * weight;
		p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.03 + 17.1;
		weight *= 0.5;
	}
	return total;
}

float stars(vec3 direction, float scale, float rarity) {
	vec3 spot = direction * scale;
	vec3 cell = floor(spot);
	float chance = hash(cell);
	vec3 center = vec3(hash(cell + 3.1), hash(cell + 7.7), hash(cell + 13.3)) * 0.6 + 0.2;
	return smoothstep(0.16, 0.0, length(fract(spot) - center)) * step(rarity, chance) * mix(0.3, 1.0, hash(cell + 21.0));
}

void sky() {
	vec3 moon = normalize(moon_direction);
	float up = max(EYEDIR.y, 0.0);
	vec3 color = mix(low_color, high_color, smoothstep(0.0, 0.7, up));
	vec2 plane = EYEDIR.xz / (up + 0.25);
	float cloud = smoothstep(0.42, 0.78, fbm(plane * 1.7 + 4.0) + 0.12 * fbm(plane * 7.0));
	float near = max(dot(EYEDIR, moon), 0.0);
	color += (stars(EYEDIR, 90.0, 0.985) + 0.6 * stars(EYEDIR, 150.0, 0.98)) * vec3(0.8, 0.87, 1.0) * (1.0 - cloud) * smoothstep(0.05, 0.3, up);
	// Lua cheia, com manchas, e a claridade em volta.
	vec3 side = normalize(cross(moon, vec3(0.0, 1.0, 0.0)));
	vec2 face = vec2(dot(EYEDIR, side), dot(EYEDIR, cross(side, moon))) / 0.045;
	float disc = smoothstep(1.0, 0.94, length(face)) * step(0.0, dot(EYEDIR, moon));
	vec3 surface = vec3(0.5, 0.48, 0.42) * mix(0.35, 1.1, smoothstep(0.3, 0.65, fbm(face * 1.6 + 9.0)));
	color = mix(color, surface, disc * (1.0 - cloud * 0.75));
	color += vec3(0.32, 0.38, 0.5) * (pow(near, 60.0) * 0.35 * (1.0 - disc * 0.8) + pow(near, 700.0) * 0.25 * (1.0 - disc));
	// Nuvens finas, prateadas perto da lua.
	color = mix(color, vec3(0.05, 0.062, 0.1) + vec3(0.4, 0.45, 0.55) * pow(near, 14.0) * 0.6, cloud * 0.75 * (1.0 - disc * 0.5));
	COLOR = color;
}
