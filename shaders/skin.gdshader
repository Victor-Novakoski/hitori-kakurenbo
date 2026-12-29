shader_type spatial;
// Pele e unha, sem imagens. A cor vem dos vértices; os vincos das juntas (UV) e as
// cutículas (UV2) vêm de detail(), em tools/blender/ritual.py.

uniform vec3 base_color : source_color = vec3(1.0);
uniform float base_roughness : hint_range(0.0, 1.0) = 0.58;
uniform bool nail = false;
// Pele molhada: brilha em manchas e gotas, não por inteiro.
uniform float wet : hint_range(0.0, 1.0) = 0.0;

// Altura da água, no mundo. A pele escurece até sumir nela, em vez de acabar num corte.
uniform float water_height = -100.0;

varying vec3 spot;
varying float world_height;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float value_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
			mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fold(float along, float at, float width) {
	float away = (along - at) / width;
	return exp(-away * away);
}

void vertex() {
	spot = VERTEX + 1.0;
	world_height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	// De longe, o miúdo some antes de virar chuvisco.
	float size = length(fwidth(spot));
	float near = 1.0 - smoothstep(0.0003, 0.0011, size);
	float broad = value_noise(spot * 90.0);
	float height = 0.0;
	vec3 color = COLOR.rgb * base_color;
	float rough = base_roughness;
	if (nail) {
		rough += (broad - 0.5) * 0.12;
	} else {
		float pores = value_noise(spot * 1500.0) * 0.6 + value_noise(spot * 2900.0) * 0.4;
		float along = UV.x + (value_noise(spot * 420.0) - 0.5) * 1.1;
		float creases = (fold(along, -2.7, 0.28) * 0.7 + fold(along, -0.9, 0.24) + fold(along, 0.8, 0.26) * 0.9 + fold(along, 2.9, 0.28) * 0.6) * clamp(UV.y, 0.0, 1.0);
		float cuticle = smoothstep(0.35, 1.0, UV2.x);
		height = (pores * 0.00009 - creases * 0.00022) * near;
		color *= mix(0.9, 1.08, broad) * mix(1.0, mix(0.9, 1.06, pores), near);
		color *= mix(vec3(1.0), vec3(0.74, 0.6, 0.56), clamp(creases * 0.7, 0.0, 1.0) * mix(0.35, 1.0, near));
		color *= mix(vec3(1.0), vec3(0.9, 0.76, 0.72), cuticle);
		rough += (broad - 0.5) * 0.14 + creases * 0.1;
	}
	if (wet > 0.0) {
		float film = smoothstep(0.52, 0.72, value_noise(spot * 130.0) * 0.65 + value_noise(spot * 420.0) * 0.35);
		rough = mix(rough, mix(rough, 0.24, film), wet);
		color *= mix(1.0, 0.9, wet * film);
	}
	vec3 across = dFdx(VERTEX);
	vec3 down = dFdy(VERTEX);
	vec3 r1 = cross(down, NORMAL);
	vec3 r2 = cross(NORMAL, across);
	float det = dot(across, r1);
	vec3 slope = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
	NORMAL = normalize(abs(det) * NORMAL - clamp(slope, vec3(-abs(det)), vec3(abs(det))));
	float dry = smoothstep(0.015, 0.17, world_height - water_height);
	color *= dry;
	ALBEDO = color;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	SPECULAR = (nail ? 0.45 : 0.32) * dry;
	SSS_STRENGTH = nail ? 0.05 : 0.12;
}
