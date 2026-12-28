shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float tilt = 0.0;

float circle(vec2 p, vec2 c, float r) {
	return length(p - c) - r;
}

float capsule(vec2 p, vec2 a, vec2 b, float r) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0)) - r;
}

void fragment() {
	vec2 p = vec2(UV.x - 0.5, 1.0 - UV.y);
	vec2 neck = vec2(0.0, 0.62);
	vec2 q = p - neck;
	q = mat2(vec2(cos(tilt), sin(tilt)), vec2(-sin(tilt), cos(tilt))) * q + neck;
	float d = circle(q, vec2(0.0, 0.78), 0.17);
	d = min(d, capsule(p, vec2(0.0, 0.32), vec2(0.0, 0.55), 0.13));
	d = min(d, capsule(p, vec2(-0.1, 0.52), vec2(-0.25, 0.3), 0.045));
	d = min(d, capsule(p, vec2(0.1, 0.52), vec2(0.25, 0.3), 0.045));
	d = min(d, capsule(p, vec2(-0.08, 0.05), vec2(-0.07, 0.3), 0.055));
	d = min(d, capsule(p, vec2(0.08, 0.05), vec2(0.07, 0.3), 0.055));
	ALBEDO = vec3(0.004, 0.006, 0.01);
	ALPHA = (1.0 - smoothstep(-0.015, 0.03, d)) * 0.93;
}
