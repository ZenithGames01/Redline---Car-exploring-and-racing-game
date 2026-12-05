shader_type spatial;
render_mode cull_disabled;
varying vec2 harbor;
void vertex() {
	harbor = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}
void fragment() {
	float a = sin(dot(harbor, vec2(0.85, 0.44)) + TIME * 0.77);
	float b = sin(dot(harbor, vec2(-0.27, 1.13)) + TIME * 0.91);
	float c = sin(dot(harbor, vec2(0.025, 0.074)) + TIME * 0.29);
	NORMAL_MAP = vec3(0.5 + a * 0.09, 0.5 + b * 0.06, 0.99);
	ALBEDO = mix(vec3(0.047, 0.126, 0.151), vec3(0.078, 0.196, 0.205), 0.5 + 0.5*c);
	ROUGHNESS = 0.31;
	METALLIC = 0.33;
}
