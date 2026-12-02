shader_type sky;

uniform vec4 zenith : source_color = vec4(0.27, 0.55, 0.73, 1.0);
uniform vec4 horizon : source_color = vec4(0.88, 0.75, 0.57, 1.0);
uniform sampler2D forest : source_color, filter_linear, repeat_enable;
uniform float forest_amount = 0.0;

void sky() {
	float elevation = EYEDIR.y;
	vec3 sky_tint = mix(horizon.rgb, zenith.rgb, smoothstep(-0.05, 0.55, elevation));
	sky_tint *= mix(0.74, 1.0, smoothstep(-0.32, 0.02, elevation));
	if (forest_amount > 0.0) {
		vec3 hdr = texture(forest, SKY_COORDS).rgb;
		vec3 forest_color = hdr / (hdr + vec3(0.8));
		float near_horizon = smoothstep(-0.25, -0.03, elevation)
			* (1.0 - smoothstep(0.14, 0.47, elevation));
		sky_tint = mix(sky_tint, forest_color, forest_amount * near_horizon);
	}
	COLOR = sky_tint;
}
