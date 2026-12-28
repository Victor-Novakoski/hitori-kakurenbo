shader_type spatial;
// Algodão cru do boneco visto de perto. O desenho vem do UV, em metros, e não da
// posição: o pano estica com o arroz sem a trama escorregar.

uniform vec3 clean_color : source_color = vec3(0.44, 0.36, 0.25);
uniform vec3 dirty_color : source_color = vec3(0.17, 0.115, 0.07);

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

void fragment() {
	// Fios de 0,9 mm, tortos; de longe somem para não cintilar.
	vec2 threads = UV * 1100.0 + 1.6 * vec2(fbm(UV * 60.0), fbm(UV * 60.0 + 9.0));
	float far = smoothstep(0.25, 0.9, max(fwidth(threads.x), fwidth(threads.y)));
	vec2 wave = abs(sin(threads * PI));
	float over = step(0.5, fract((floor(threads.x) + floor(threads.y)) * 0.5));
	float weave = mix(mix(wave.x, wave.y, over), 0.62, far);
	float grime = fbm(UV * 16.0) * 0.75 + fbm(UV * 75.0) * 0.35;
	float stain = smoothstep(0.42, 0.72, grime);
	float edge = exp(-pow((fbm(UV * 11.0 + 4.0) - 0.5) / 0.018, 2.0));
	ALBEDO = mix(clean_color, dirty_color, clamp(stain * 0.75 + edge * 0.3, 0.0, 1.0)) * mix(0.55, 1.12, weave);
	ROUGHNESS = 1.0;
	SPECULAR = 0.2;
	vec3 across = dFdx(VERTEX);
	vec3 down = dFdy(VERTEX);
	vec3 r1 = cross(down, NORMAL);
	vec3 r2 = cross(NORMAL, across);
	float det = dot(across, r1);
	float height = weave * 0.00022 * (1.0 - far) + fbm(UV * 45.0) * 0.0022;
	vec3 slope = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
	NORMAL = normalize(abs(det) * NORMAL - clamp(slope, vec3(-abs(det)), vec3(abs(det))));
}
