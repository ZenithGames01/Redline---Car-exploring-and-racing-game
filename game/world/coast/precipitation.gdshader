shader_type canvas_item;
render_mode unshaded;

uniform float intensity = 0.0;
uniform bool snowfall = false;

float noise(vec2 seed) {
	return fract(sin(dot(seed, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float ratio = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	uv.x *= ratio;
	vec2 grid = snowfall ? vec2(35.0, 29.0) : vec2(92.0, 21.0);
	float fall = snowfall ? 0.29 : 2.8;
	uv.x -= uv.y * (snowfall ? 0.22 : -0.24) + TIME * 0.04;
	uv.y -= TIME * fall;
	vec2 cell = floor(uv * grid);
	vec2 sub = fract(uv * grid);
	float seed = noise(cell);
	vec2 middle = vec2(0.2 + 0.6 * seed, 0.25 + 0.5 * noise(cell.yx + 5.0));
	vec2 drop = abs(sub - middle);
	float fleck = 1.0 - smoothstep(0.045, 0.11, length(drop));
	float streak = (1.0 - smoothstep(0.015, 0.11, drop.x))
		* (1.0 - smoothstep(0.06, 0.39, drop.y));
	float alpha = (snowfall ? fleck * 0.72 : streak * 0.26) * intensity * step(0.57, seed);
	COLOR = vec4(vec3(0.82, 0.91, 1.0), alpha);
}
