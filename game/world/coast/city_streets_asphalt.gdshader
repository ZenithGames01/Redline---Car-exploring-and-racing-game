shader_type spatial;

uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform float snow : hint_range(0.0, 1.0) = 0.0;
uniform bool detail = false;
varying vec2 ground;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float noise_at(vec2 p) {
	vec2 t = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	vec2 b = floor(p);
	return mix(mix(hash21(b), hash21(b + vec2(1., 0.)), t.x),
		mix(hash21(b + vec2(0., 1.)), hash21(b + vec2(1.)), t.x), t.y);
}

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float patch = noise_at(ground * 0.16);
	float grain = hash21(floor(ground * 39.0));
	float visible_grain = 1.0 - smoothstep(0.022, 0.11, length(fwidth(ground)));
	float tone = 0.86 + 0.22 * patch + (grain - 0.5) * visible_grain * 0.22;
	if (detail) {
		tone += (noise_at(ground * 1.47) - 0.5) * 0.12 * visible_grain;
	}
	vec3 tar = vec3(0.069, 0.074, 0.077) * tone;
	float damp = wetness * (0.55 + patch * 0.45);
	ALBEDO = mix(tar * (1.0 - damp * 0.5), vec3(0.36, 0.39, 0.41), snow * 0.58);
	ROUGHNESS = mix(0.93, 0.26, damp);
	SPECULAR = mix(0.27, 0.60, damp);
}
