shader_type spatial;

uniform float wetness = 0.0;
uniform float snow = 0.0;
varying vec3 world_position;

float random_cell(vec2 at) {
	return fract(sin(dot(at, vec2(127.1, 311.7))) * 43758.5453);
}

float variation(vec2 at) {
	vec2 cell = floor(at);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(at));
	return mix(mix(random_cell(cell), random_cell(cell + vec2(1.0, 0.0)), f.x),
		mix(random_cell(cell + vec2(0.0, 1.0)), random_cell(cell + vec2(1.0)), f.x), f.y);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 ground = world_position.xz;
	float patch = variation(ground * 0.19);
	float gravel = random_cell(floor(ground * 68.0));
	float grain = mix(gravel, 0.5, smoothstep(0.025, 0.11, length(fwidth(ground))));
	vec3 asphalt = vec3(0.050, 0.058, 0.066) * (0.77 + 0.30 * patch + 0.25 * grain);
	float damp = wetness * mix(0.57, 0.95, patch);
	ALBEDO = mix(asphalt * (1.0 - damp * 0.46), vec3(0.35, 0.40, 0.46), snow * 0.53);
	SPECULAR = mix(0.32, 0.64, damp);
	ROUGHNESS = mix(0.89, 0.21, damp);
}
