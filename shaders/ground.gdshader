shader_type spatial;
// O chão de fora: terra batida, musgo e, embaixo do beiral, a faixa de cascalho onde a
// chuva cai. Escurece ao encostar na casa, para ela pesar no chão.

uniform vec3 soil_color : source_color = vec3(0.17, 0.145, 0.105);
uniform vec3 moss_color : source_color = vec3(0.11, 0.155, 0.075);
uniform vec3 gravel_color : source_color = vec3(0.4, 0.4, 0.385);
// Largura do cascalho, da parede para fora. Zero onde ele não existe.
uniform float gravel_width = 0.85;

// A casa vista de cima, em metros: meio e metade do tamanho. A planta é a de
// tools/house_plan.gd (meio ken = 0,91 m).
const vec4 HOUSE[4] = {
	vec4(5.005, -2.73, 6.825, 2.73),
	vec4(5.915, 2.275, 6.825, 2.275),
	vec4(13.468, 2.275, 0.728, 0.455),
	vec4(-1.5925, 4.7775, 0.6825, 1.1375)
};

varying vec3 world_position;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	float total = 0.0;
	float weight = 0.5;
	for (int i = 0; i < 4; i++) {
		total += value_noise(p) * weight;
		p = p * 2.03 + 17.1;
		weight *= 0.5;
	}
	return total;
}

float to_house(vec2 p) {
	float best = 100.0;
	for (int i = 0; i < 4; i++) {
		vec2 d = abs(p - HOUSE[i].xy) - HOUSE[i].zw;
		best = min(best, length(max(d, 0.0)) + min(max(d.x, d.y), 0.0));
	}
	return best;
}

// Seixos: x é a altura de cada um, y é a cor.
vec2 pebbles(vec2 p) {
	vec2 cell = floor(p);
	vec2 inside = fract(p);
	float near = 1.0;
	float tint = 0.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 other = vec2(float(x), float(y));
			float seed = hash(cell + other);
			vec2 middle = other + vec2(seed, hash(cell + other + 31.7));
			// Cada seixo tem o seu tamanho.
			float far = length(inside - middle) * mix(1.5, 0.85, fract(seed * 7.3));
			if (far < near) {
				near = far;
				tint = seed;
			}
		}
	}
	return vec2(1.0 - smoothstep(0.15, 0.62, near), tint);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_position.xz;
	float wall = to_house(p);
	float rock = fbm(p * 9.0) * 0.6 + fbm(p * 45.0) * 0.4;
	float patches = fbm(p * 0.75 + 4.0);
	float moss = smoothstep(0.38, 0.56, patches + (fbm(p * 6.0) - 0.47) * 0.35);
	vec3 color = mix(soil_color * mix(0.5, 1.35, rock), moss_color * mix(0.55, 1.3, fbm(p * 28.0)), moss);
	float height = rock * 0.012 + moss * fbm(p * 34.0) * 0.012;
	float gravel = gravel_width > 0.0 ? 1.0 - smoothstep(gravel_width - 0.03, gravel_width + 0.03, wall) : 0.0;
	if (gravel > 0.0) {
		vec2 stone = pebbles(p * 27.0 + fbm(p * 5.0));
		// De longe os seixos somem numa cor só, em vez de cintilar.
		float close = 1.0 - smoothstep(0.25, 0.9, fwidth(p.x * 21.0) + fwidth(p.y * 21.0));
		vec3 bed = gravel_color * mix(0.62, mix(0.34, 0.95, stone.x) * mix(0.65, 1.2, stone.y), close) * mix(0.75, 1.1, patches * 1.6);
		color = mix(color, bed, gravel);
		height = mix(height, stone.x * 0.012 * close, gravel);
	}
	color *= mix(0.45, 1.0, smoothstep(0.0, 0.28, wall));
	vec3 across = dFdx(VERTEX);
	vec3 down = dFdy(VERTEX);
	vec3 r1 = cross(down, NORMAL);
	vec3 r2 = cross(NORMAL, across);
	float det = dot(across, r1);
	vec3 slope = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
	NORMAL = normalize(abs(det) * NORMAL - clamp(slope, vec3(-abs(det)), vec3(abs(det))));
	ALBEDO = color;
	ROUGHNESS = 0.95;
	SPECULAR = 0.3;
}
