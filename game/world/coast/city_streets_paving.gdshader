shader_type spatial;

uniform float wetness = 0.0;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	bool curb = UV.y < 0.25;
	vec2 grid = vec2(UV.x / (curb ? 1.0 : 1.72), (UV.y - 0.25) / 0.77);
	grid.x += curb ? 0.0 : mod(floor(grid.y), 2.0) * 0.5;
	vec2 edge = min(fract(grid), 1.0 - fract(grid));
	vec2 pixels = max(vec2(0.001), fwidth(grid));
	vec2 joint = 1.0 - smoothstep(vec2(0.006), vec2(0.006) + pixels, edge);
	float fade = 1.0 - smoothstep(0.08, 0.5, length(pixels));
	float shade = 0.92 + 0.12 * hash21(floor(grid));
	float groove = curb ? joint.x : max(joint.x, joint.y);
	vec3 slab = curb ? vec3(0.41, 0.413, 0.39) : vec3(0.32, 0.31, 0.285);
	ALBEDO = slab * shade * (1.0 - groove * fade * 0.32) * (1.0 - wetness * 0.24);
	ROUGHNESS = mix(0.91, 0.57, wetness);
}
