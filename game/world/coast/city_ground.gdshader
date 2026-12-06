shader_type spatial;
varying vec2 earth;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(19.1, 37.32))) * 357.243);
}

void vertex() {
	earth = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 tile = earth * 0.15;
	vec2 u = smoothstep(vec2(0.0), vec2(1.0), fract(tile));
	vec2 at = floor(tile);
	float grain = mix(mix(hash(at), hash(at + vec2(1.0, 0.0)), u.x),
		mix(hash(at + vec2(0.0, 1.0)), hash(at + 1.0), u.x), u.y);
	ALBEDO = COLOR.rgb * (0.88 + grain * 0.18);
	ROUGHNESS = 0.94;
}
