extends RefCounted


func apply(hour: float, sun: DirectionalLight3D, atmosphere: Environment) -> void:
	var arc := sin((hour - 6.0) * TAU / 24.0)
	var daylight := smoothstep(-0.18, 0.26, arc)
	var noon := smoothstep(0.13, 0.8, arc)
	var sky := atmosphere.sky.sky_material as ProceduralSkyMaterial
	var sky_color := Color("#18253f").lerp(Color("#627b9d"), daylight)
	sky.sky_top_color = sky_color.lerp(Color("#527cab"), noon)
	var horizon := Color("#394967").lerp(Color("#d89a78"), daylight)
	sky.sky_horizon_color = horizon.lerp(Color("#bbcede"), noon)
	sky.ground_horizon_color = sky.sky_horizon_color.darkened(0.27)
	atmosphere.fog_light_color = sky.sky_horizon_color.lerp(Color("#536c83"), 0.3)
	atmosphere.ambient_light_energy = lerpf(0.53, 0.83, daylight)
	sun.light_energy = lerpf(0.04, 1.35, daylight)
	sun.light_color = Color("#ffc59a").lerp(Color("#fbf3dc"), noon)
	sun.rotation_degrees = Vector3(-maxf(8.0, arc * 66.0), remap(hour, 0, 24, 155, -155), 0)
