shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled;

uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform float focus = 8.0;
uniform float aperture = 0.0;
uniform int look_index = 0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float depth = texture(scene_depth, SCREEN_UV).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec3 clip = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
	#else
		vec3 clip = vec3(SCREEN_UV * 2.0 - 1.0, depth);
	#endif
	vec4 view = INV_PROJECTION_MATRIX * vec4(clip, 1.0);
	float distance_to_camera = max(0.1, -view.z / view.w);
	float blur = aperture * 3.0 * abs(distance_to_camera - focus) / max(distance_to_camera, focus);
	vec3 color = textureLod(scene_color, SCREEN_UV, blur).rgb;
	if (look_index == 1) {
		color = pow(max(color, vec3(0.0)), vec3(0.92, 1.02, 1.17));
	} else if (look_index == 2) {
		color = pow(max(color, vec3(0.0)), vec3(1.08, 0.98, 0.89));
	} else if (look_index == 3) {
		color = vec3(dot(color, vec3(0.2126, 0.7152, 0.0722)));
	}
	ALBEDO = color;
	ALPHA = 1.0;
}
