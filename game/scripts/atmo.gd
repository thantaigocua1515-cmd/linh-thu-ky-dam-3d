class_name Atmo
extends Node3D
## Sky, sun/moon, fog, day-night cycle, weather and biome tint.

const DAY_LEN := 720.0  # seconds per in-game day
var env: Environment
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var sky_mat: ProceduralSkyMaterial
var t := 0.30  # 0..1 day fraction (0.25 sunrise, 0.5 noon, 0.75 dusk)
var weather := "clear"  # clear | rain | ash | mist
var _wk := 0.0  # weather intensity
var _wtimer := 90.0
var quality := 2
var rain: GPUParticles3D
var biome := "town"
var _btint := Color(1, 1, 1)
var _bfog := 0.0


func setup(q: int) -> void:
	quality = q
	var we := WorldEnvironment.new()
	env = Environment.new()
	var sky := Sky.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sun_angle_max = 8.0
	sky_mat.sun_curve = 0.08
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128 if q < 2 else Sky.RADIANCE_SIZE_256
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.4
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_light_color = Color(0.7, 0.78, 0.85)
	env.fog_density = 0.0035
	env.fog_aerial_perspective = 0.5
	env.fog_sky_affect = 0.25
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.05
	env.adjustment_contrast = 1.04
	if q >= 2:
		env.ssao_enabled = true
		env.ssao_radius = 1.4
		env.ssao_intensity = 1.6
		env.ssil_enabled = q >= 3
		env.sdfgi_enabled = q >= 3
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.006
		env.volumetric_fog_anisotropy = 0.55
		env.volumetric_fog_length = 90.0
		env.ssr_enabled = q >= 3
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q >= 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 120.0 if q >= 2 else 60.0
	sun.shadow_blur = 1.2
	sun.light_angular_distance = 0.6
	add_child(sun)
	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.55, 0.65, 0.95)
	moon.shadow_enabled = q >= 2
	moon.directional_shadow_max_distance = 50.0
	add_child(moon)
	rain = GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(26, 1, 26)
	pm.direction = Vector3(0.1, -1, 0)
	pm.spread = 3.0
	pm.initial_velocity_min = 22.0
	pm.initial_velocity_max = 28.0
	pm.gravity = Vector3(0, -9.8, 0)
	rain.process_material = pm
	var dm := QuadMesh.new()
	dm.size = Vector2(0.025, 0.7)
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_color = Color(0.75, 0.82, 0.95, 0.35)
	rm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	rm.billboard_keep_scale = true
	dm.material = rm
	rain.draw_pass_1 = dm
	rain.amount = [600, 1500, 3500, 5000][clampi(q, 0, 3)]
	rain.lifetime = 1.2
	rain.visibility_aabb = AABB(Vector3(-30, -40, -30), Vector3(60, 50, 60))
	rain.emitting = false
	add_child(rain)
	apply()


func set_biome(b: String) -> void:
	biome = b


func update(dt: float, focus: Vector3) -> void:
	t = fmod(t + dt / DAY_LEN, 1.0)
	_wtimer -= dt
	if _wtimer <= 0.0:
		_wtimer = randf_range(80.0, 200.0)
		var r := randf()
		weather = "clear" if r < 0.55 else ("rain" if r < 0.8 else "mist")
	var want_rain := weather == "rain" and biome != "volcano"
	_wk = move_toward(_wk, 1.0 if weather != "clear" else 0.0, dt * 0.12)
	rain.emitting = want_rain and _wk > 0.3
	rain.global_position = focus + Vector3(0, 18, 0)
	var tint := {"town": Color(1, 1, 1), "bamboo": Color(0.92, 1.0, 0.9), "swamp": Color(0.82, 0.92, 0.85), "volcano": Color(1.0, 0.78, 0.66)}
	var fog := {"town": 0.0, "bamboo": 0.003, "swamp": 0.012, "volcano": 0.008}
	_btint = _btint.lerp(tint.get(biome, Color.WHITE), dt * 0.8)
	_bfog = lerpf(_bfog, fog.get(biome, 0.0), dt * 0.8)
	apply()


func daylight() -> float:
	return clampf(sin((t - 0.25) * TAU) * 2.2 + 0.25, 0.0, 1.0)


func is_night() -> bool:
	return daylight() < 0.2


func clock_text() -> String:
	var m := int(t * 1440.0)
	return "%02d:%02d" % [m / 60, m % 60]


func apply() -> void:
	var ang := (t - 0.25) * TAU  # 0 at sunrise
	var el := sin(ang)
	var dl := daylight()
	sun.rotation = Vector3(-maxf(asin(clampf(el, -1, 1)), 0.05), PI * 0.2 + ang * 0.25, 0)
	var warm := 1.0 - smoothstep(0.15, 0.55, el)
	var sc := Color(1.0, 0.96, 0.88).lerp(Color(1.0, 0.62, 0.36), warm) * _btint
	sun.light_color = sc
	sun.light_energy = dl * (1.55 - 0.7 * _wk) 
	sun.visible = dl > 0.01
	moon.rotation = Vector3(-0.9, -0.6, 0)
	moon.light_energy = (1.0 - dl) * 0.22
	moon.visible = dl < 0.6
	var top_day := Color(0.24, 0.45, 0.78)
	var hor_day := Color(0.68, 0.78, 0.88)
	var top_n := Color(0.02, 0.03, 0.08)
	var hor_n := Color(0.07, 0.08, 0.15)
	var hor_dusk := Color(0.95, 0.55, 0.32)
	var grey := Color(0.45, 0.5, 0.55)
	var top := top_n.lerp(top_day, dl).lerp(grey * 0.8, _wk * 0.6)
	var hor := hor_n.lerp(hor_day, dl).lerp(hor_dusk, warm * dl * 0.9).lerp(grey, _wk * 0.5)
	sky_mat.sky_top_color = top * _btint
	sky_mat.sky_horizon_color = hor * _btint
	sky_mat.ground_horizon_color = hor * 0.8
	sky_mat.ground_bottom_color = Color(0.1, 0.1, 0.1) * (0.3 + dl)
	sky_mat.sky_energy_multiplier = 0.25 + dl * 0.85
	env.ambient_light_energy = 0.35 + dl * 0.6
	env.fog_light_color = hor.lerp(Color(0.45, 0.45, 0.42), _bfog * 30.0)
	env.fog_density = 0.0025 + _bfog + _wk * (0.006 if weather == "mist" else 0.003)
	if quality >= 2:
		env.volumetric_fog_density = 0.004 + _bfog * 1.5 + _wk * 0.01
		env.volumetric_fog_albedo = hor
	env.tonemap_exposure = 1.0 + (1.0 - dl) * 0.25
