shader_type spatial;
// Superfícies da casa sem imagens: o desenho vem da posição no mundo.

uniform vec3 base_color : source_color = vec3(0.4);
uniform float base_roughness : hint_range(0.0, 1.0) = 0.9;
// 0 parede, 1 madeira, 2 tatame, 3 assoalho, 4 azulejo, 5 pedra e terra, 6 tecido,
// 7 plástico, ferro e laca encardidos, 8 reboco de fora, 9 blocos de concreto,
// 10 tábuas de fora deitadas
uniform int kind = 0;
// Meia largura da faixa entre os tatames; zero onde a faixa é uma peça à parte.
uniform float mat_band = 0.035;

varying vec3 world_position;
varying vec3 world_normal;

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

float line(float value, float width) {
	float distance_to_line = abs(fract(value + 0.5) - 0.5);
	float blur = fwidth(value);
	return 1.0 - smoothstep(width, width + blur + 0.001, distance_to_line);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 facing = abs(world_normal);
	vec2 uv = facing.y > facing.x && facing.y > facing.z ? world_position.xz : (facing.x > facing.z ? world_position.zy : world_position.xy);
	bool upright = facing.y < 0.5;
	float shade = 1.0;
	float height = 0.0;
	float rough = base_roughness;
	if (kind == 0) {
		float stain = fbm(uv * vec2(1.3, 0.5) + 3.0);
		float grit = fbm(uv * 38.0);
		shade = mix(0.72, 1.1, stain) * mix(0.92, 1.06, grit);
		if (upright) {
			shade *= mix(0.55, 1.0, smoothstep(0.0, 0.5, world_position.y + stain * 0.3));
			shade *= mix(1.0, 0.7, smoothstep(2.0, 2.4, world_position.y + stain * 0.2));
		}
		height = grit * 0.0016;
	} else if (kind == 1) {
		vec2 grain_uv = upright ? uv.yx : uv;
		float grain = fbm(vec2(grain_uv.x * 2.0, grain_uv.y * 55.0));
		shade = mix(0.6, 1.35, grain);
		rough = base_roughness - grain * 0.15;
		height = grain * 0.001;
	} else if (kind == 2) {
		vec2 mat_uv = uv / vec2(1.8, 0.9);
		mat_uv.x += 0.5 * mod(floor(mat_uv.y), 2.0);
		float border = mat_band > 0.0 ? line(mat_uv.y, mat_band) : 0.0;
		float weave = 0.5 + 0.5 * sin(uv.y * 900.0) * (1.0 - smoothstep(0.2, 1.2, fwidth(uv.y * 143.0)));
		shade = mix(0.82, 1.1, weave) * mix(0.8, 1.1, fbm(uv * vec2(3.0, 40.0)));
		shade = mix(shade, 0.16, border);
		height = weave * 0.0006 + border * 0.002;
	} else if (kind == 3) {
		float board = uv.y / 0.13;
		float grain = fbm(vec2(uv.x * 1.6 + hash(vec2(floor(board), 3.0)) * 20.0, uv.y * 60.0));
		shade = mix(0.65, 1.25, grain) * mix(0.75, 1.15, hash(vec2(floor(board), 7.0)));
		float gap = line(board, 0.03);
		shade = mix(shade, 0.15, gap);
		rough = base_roughness - 0.12 + fbm(uv * 2.0) * 0.35;
		height = grain * 0.0006 - gap * 0.003;
	} else if (kind == 4) {
		vec2 cell = uv / 0.16;
		float grout = max(line(cell.x, 0.02), line(cell.y, 0.02));
		shade = mix(0.85, 1.1, hash(floor(cell + 0.5))) * mix(0.7, 1.05, fbm(uv * 1.7));
		shade = mix(shade, 0.35, grout);
		rough = mix(base_roughness, 0.95, grout);
		height = -grout * 0.002;
	} else if (kind == 5) {
		float rock = fbm(uv * 9.0) * 0.6 + fbm(uv * 45.0) * 0.4;
		shade = mix(0.45, 1.4, rock);
		height = rock * 0.012;
	} else if (kind == 7) {
		float grime = fbm(uv * 7.0) * 0.7 + fbm(uv * 60.0) * 0.3;
		shade = mix(1.12, 0.55, smoothstep(0.35, 0.8, grime));
		shade *= facing.y > 0.7 ? 0.85 : 1.0;
		rough = base_roughness + (grime - 0.45) * 0.5;
	} else if (kind == 8 || kind == 10) {
		// A chuva escorre de cima e respinga embaixo.
		float grit = fbm(uv * 55.0);
		float runs = fbm(vec2(uv.x * 7.0, uv.y * 0.45));
		shade = mix(0.7, 1.12, fbm(uv * vec2(1.1, 0.6) + 9.0)) * mix(0.86, 1.06, grit) * mix(1.06, 0.74, smoothstep(0.42, 0.72, runs));
		shade *= mix(0.5, 1.0, smoothstep(0.05, 0.75, world_position.y + runs * 0.4));
		height = grit * 0.002;
		if (kind == 10 && upright) {
			float board = fract(world_position.y / 0.18);
			float lap = 1.0 - smoothstep(0.0, 0.07, board);
			shade *= mix(1.0, 0.45, lap) * mix(0.9, 1.08, hash(vec2(floor(world_position.y / 0.18), 5.0)));
			height += (1.0 - board) * 0.012;
		}
	} else if (kind == 9) {
		float row = world_position.y / 0.2;
		vec2 cell = vec2(uv.x / 0.4 + 0.5 * mod(floor(row), 2.0), row);
		float joint = upright ? max(line(cell.x, 0.012), line(cell.y, 0.024)) : 0.0;
		float rock = fbm(uv * 40.0);
		shade = mix(0.75, 1.2, rock) * mix(0.8, 1.12, hash(floor(cell + vec2(0.5, 0.0)))) * mix(0.55, 1.08, fbm(uv * vec2(3.0, 1.2)));
		shade *= mix(0.55, 1.0, smoothstep(0.0, 0.45, world_position.y + rock * 0.2)) * mix(1.0, 0.6, joint);
		height = rock * 0.004 - joint * 0.004;
	} else {
		float thread = fbm(uv * 120.0);
		shade = mix(0.85, 1.08, thread) * mix(0.7, 1.08, fbm(uv * 3.5));
		height = fbm(uv * 6.0) * 0.006;
	}
	vec3 across = dFdx(VERTEX);
	vec3 down = dFdy(VERTEX);
	vec3 r1 = cross(down, NORMAL);
	vec3 r2 = cross(NORMAL, across);
	float det = dot(across, r1);
	vec3 slope = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
	NORMAL = normalize(abs(det) * NORMAL - clamp(slope, vec3(-abs(det)), vec3(abs(det))));
	ALBEDO = base_color * shade;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	SPECULAR = 0.35;
}
