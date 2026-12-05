shader_type sky;

uniform vec3 horizon : source_color = vec3(0.79, 0.68, 0.58);
uniform vec3 zenith : source_color = vec3(0.15, 0.31, 0.58);
uniform float daylight = 1.0;
uniform float overcast = 0.25;

float cell_noise(vec2 at) {
	return fract(sin(dot(at, vec2(44.1, 76.5))) * 43758.5);
}

float cloud_noise(vec2 at) {
	vec2 cell = floor(at);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(at));
	return mix(mix(cell_noise(cell), cell_noise(cell + vec2(1.0, 0.0)), f.x),
		mix(cell_noise(cell + vec2(0.0, 1.0)), cell_noise(cell + vec2(1.0)), f.x), f.y);
}

void sky() {
	float height = max(EYEDIR.y, 0.0);
	vec3 gradient = mix(horizon, zenith, pow(height, 0.57));
	vec2 projection = EYEDIR.xz * (2.2 / max(0.13, height));
	float shape = cloud_noise(projection) * 0.63 + cloud_noise(projection * 2.1) * 0.26
		+ cloud_noise(projection * 4.65) * 0.11;
	float cloud = smoothstep(0.58 - overcast * 0.26, 0.74, shape) * smoothstep(0.03, 0.25, height);
	vec3 cloud_color = mix(vec3(0.045, 0.065, 0.115), vec3(0.70, 0.77, 0.87), daylight);
	float sun_distance = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	vec3 glare = LIGHT0_COLOR * (pow(sun_distance, 22.0) * 0.21
		+ smoothstep(0.9996, 0.9999, sun_distance) * 2.7) * LIGHT0_ENERGY;
	vec3 above = mix(gradient, cloud_color, cloud * 0.85) + glare * (1.0 - cloud * 0.9);
	COLOR = mix(horizon * 0.34, above, smoothstep(-0.24, 0.02, EYEDIR.y));
}
