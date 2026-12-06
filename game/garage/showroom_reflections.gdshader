shader_type sky;

float panel(vec3 direction, vec3 forward, float width, float height) {
	vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)));
	vec3 up = normalize(cross(right, forward));
	float x = 1.0 - smoothstep(width - 0.025, width, abs(dot(direction, right)));
	float y = 1.0 - smoothstep(height - 0.025, height, abs(dot(direction, up)));
	return x * y * step(0.0, dot(direction, forward));
}

void sky() {
	vec3 key = normalize(vec3(-0.54, 0.65, -0.54));
	vec3 rim = normalize(vec3(0.63, 0.51, 0.58));
	vec3 fill = normalize(vec3(-0.84, 0.21, 0.48));
	float key_light = panel(EYEDIR, key, 0.47, 0.18);
	float rim_light = panel(EYEDIR, rim, 0.55, 0.14);
	float fill_light = panel(EYEDIR, fill, 0.29, 0.20);
	COLOR = vec3(0.15, 0.18, 0.24)
		+ key_light * vec3(2.3, 2.17, 1.98)
		+ rim_light * vec3(1.49, 1.68, 2.09)
		+ fill_light * vec3(0.70, 0.73, 0.80);
}
