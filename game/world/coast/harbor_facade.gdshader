shader_type spatial;

uniform vec3 wall_color : source_color = vec3(0.46, 0.49, 0.52);
uniform vec2 grid = vec2(7.0, 5.0);
uniform float variation = 0.0;
uniform float window_glow = 0.0;

void fragment() {
	vec2 tiled = UV * grid;
	vec2 cell = floor(tiled);
	vec2 local = fract(tiled);
	float seed = fract(sin(dot(cell + variation, vec2(13.41, 37.61))) * 43758.5);
	float glass = step(0.11, local.x) * step(local.x, 0.88)
		* step(0.15, local.y) * step(local.y, 0.78);
	float frame = step(0.05, local.x) * step(local.x, 0.94)
		* step(0.11, local.y) * step(local.y, 0.83);
	float column = step(0.47, local.x) * step(local.x, 0.52);
	float grain = fract(sin(dot(floor(UV * grid * 124.0), vec2(73.8, 41.3))) * 8369.2);
	vec3 pane = mix(vec3(0.036, 0.056, 0.079), vec3(0.27, 0.45, 0.58),
		clamp(0.35 * seed + 0.70 * local.y, 0.0, 1.0));
	float interior = step(0.84, seed) * glass * (1.0 - column);
	ALBEDO = mix(wall_color * (0.88 + grain * 0.15), vec3(0.18, 0.22, 0.25), frame);
	ALBEDO = mix(ALBEDO, pane * (1.0 - 0.45 * column), glass);
	METALLIC = 0.34 * glass;
	ROUGHNESS = mix(0.85, 0.18, glass);
	EMISSION = vec3(0.71, 0.39, 0.12) * interior * window_glow * 0.34;
}
