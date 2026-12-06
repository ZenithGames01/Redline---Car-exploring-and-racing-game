shader_type spatial;

uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float extra_detail : hint_range(0.0, 1.0) = 0.0;

// All dimensions for the ground floor and upper storeys are in metres. Widths
// are fit to a whole number of bays on each individual footprint edge.
float window_mask(vec2 st, vec2 lo, vec2 hi, vec2 pixel) {
	vec2 inner = smoothstep(lo - pixel, lo + pixel, st)
		* (1.0 - smoothstep(hi - pixel, hi + pixel, st));
	return inner.x * inner.y;
}

float cell_random(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * vec3(0.1031, 0.11369, 0.13787));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	float family = UV2.x;
	float seed = floor(UV2.y + 0.5);
	if (family > 3.5) {
		vec2 repeat_uv = fract(UV + seed * 0.031);
		vec2 pixel = max(fwidth(UV), vec2(0.0003));
		float seams = 1.0 - window_mask(repeat_uv, vec2(0.012), vec2(0.988), pixel);
		ALBEDO = COLOR.rgb * (1.0 - 0.13 * seams);
		ROUGHNESS = 0.88;
	} else {
		bool office = family > 0.5 && family < 1.5;
		bool brick = family > 1.5 && family < 2.5;
		bool apartment = family > 2.5;
		bool street = UV.y < 3.5;
		float storey = office ? 3.6 : (apartment ? 3.12 : 3.24);
		float course = (UV.y - 3.5) / storey;
		vec2 tiles = vec2(UV.x, street ? UV.y / 3.5 : course);
		vec2 tile = fract(tiles);
		vec2 aa = max(fwidth(vec2(UV.x, UV.y / storey)) * 0.65, vec2(0.0005));
		vec2 id = vec2(floor(UV.x) + seed, street ? -1.0 : floor(course));
		float variation = cell_random(id);
		vec2 inset = street ? vec2(0.09, 0.13) : (office ? vec2(0.025, 0.065) :
			(brick ? vec2(0.18, 0.17) : vec2(0.14, 0.17)));
		vec2 top = street ? vec2(0.91, 0.78) : (office ? vec2(0.975, 0.93) : vec2(1.0 - inset.x, 0.83));
		float reveal = window_mask(tile, inset - vec2(0.035), top + vec2(0.035), aa);
		float glass = window_mask(tile, inset, top, aa);
		float mullion = 1.0 - smoothstep(0.012 - aa.x, 0.022 + aa.x, abs(tile.x - 0.5));
		float transom = 1.0 - smoothstep(0.018 - aa.y, 0.026 + aa.y, abs(tile.y - (street ? 0.62 : 0.64)));
		glass *= 1.0 - max(mullion, transom) * 0.94;
		float trim = window_mask(tile, vec2(inset.x - 0.045, inset.y - 0.07),
			vec2(top.x + 0.045, inset.y - 0.013), aa);
		float belt = 1.0 - smoothstep(0.045 - aa.y, 0.055 + aa.y, abs(tile.y - 0.04));
		vec3 wall = COLOR.rgb;
		if (brick) {
			// Running bond at street view. The derivative filter fades out fine mortar at distance.
			vec2 brick_uv = vec2(UV.x * 12.0, UV.y * 7.2);
			brick_uv.x += mod(floor(brick_uv.y), 2.0) * 0.5;
			vec2 mortar = min(fract(brick_uv), 1.0 - fract(brick_uv));
			float edge = 1.0 - smoothstep(0.025, 0.12, min(mortar.x, mortar.y));
			float filter_weight = 1.0 - smoothstep(0.12, 0.6, fwidth(UV.y) * 7.2);
			wall *= 1.0 + (edge * 0.16 - 0.045) * filter_weight;
		}
		wall *= 1.0 + 0.13 * trim - 0.075 * belt;
		if (street && tile.y > 0.84) {
			wall *= 0.78;
		}
		float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		float blind = step(0.70, variation) * smoothstep(0.56, 0.60, tile.y + variation * 0.22);
		float reflection = clamp(0.16 + tile.y * 0.26 + variation * 0.38 + fresnel * 0.52, 0.0, 1.0);
		vec3 pane = mix(vec3(0.13, 0.19, 0.22), vec3(0.50, 0.62, 0.65), reflection);
		pane = mix(pane, vec3(0.64, 0.60, 0.51), 0.64 * blind);
		float near_detail = 1.0 - smoothstep(0.13, 0.53, max(aa.x, aa.y));
		vec3 frame = mix(wall * 0.63, vec3(0.22, 0.26, 0.27), office ? 0.85 : 0.56);
		vec3 finish = mix(mix(wall, frame, reveal), pane, glass);
		ALBEDO = mix(mix(wall, vec3(0.38, 0.46, 0.47), office ? 0.72 : 0.27), finish, near_detail);
		ROUGHNESS = mix(0.82, 0.31 - 0.095 * extra_detail, glass * near_detail);
		METALLIC = glass * (0.09 + 0.12 * extra_detail);
		float lit = step(street ? 0.32 : 0.73, variation);
		EMISSION = vec3(0.90, 0.65, 0.38) * lit * night * glass * (0.48 + 0.26 * variation);
	}
}
