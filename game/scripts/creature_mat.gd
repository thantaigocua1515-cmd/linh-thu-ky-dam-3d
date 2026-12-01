class_name CreatureMat
## Shared material builder for creatures/characters (toon shader + optional inverted-hull outline).

static var _shader: Shader
static var _toon: Shader
static var _outline: Shader
static var _nh: NoiseTexture2D
static var _nn: NoiseTexture2D
static var outline := true


static func detail() -> Array:
	if _nh == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_CELLULAR
		n.frequency = 0.045
		n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		n.fractal_type = FastNoiseLite.FRACTAL_FBM
		n.fractal_octaves = 3
		_nh = NoiseTexture2D.new()
		_nh.width = 256; _nh.height = 256; _nh.seamless = true; _nh.noise = n; _nh.generate_mipmaps = true
		_nn = NoiseTexture2D.new()
		_nn.width = 256; _nn.height = 256; _nn.seamless = true; _nn.noise = n; _nn.as_normal_map = true
		_nn.bump_strength = 6.0; _nn.generate_mipmaps = true
	return [_nh, _nn]


## Legacy PBR material for Blender-exported glb models.
static func make(params: Dictionary = {}) -> ShaderMaterial:
	if _shader == null:
		_shader = load("res://shaders/creature.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _shader
	var d := detail()
	m.set_shader_parameter("detail_h", d[0])
	m.set_shader_parameter("detail_n", d[1])
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


static func make_toon(params: Dictionary = {}, line := 0.012) -> ShaderMaterial:
	if _toon == null:
		_toon = load("res://shaders/toon.gdshader")
		_outline = load("res://shaders/outline.gdshader")
	var d := detail()
	var m := ShaderMaterial.new()
	m.shader = _toon
	m.set_shader_parameter("detail_h", d[0])
	for k in params:
		if k != "emit_energy" or true: m.set_shader_parameter(k, params[k])
	if outline and line > 0.0:
		var o := ShaderMaterial.new()
		o.shader = _outline
		o.set_shader_parameter("detail_h", d[0])
		o.set_shader_parameter("width", line)
		if params.has("hue_shift"): o.set_shader_parameter("hue_shift", params.hue_shift)
		m.next_pass = o
	return m


static func setp(m: ShaderMaterial, k: String, v) -> void:
	if m == null: return
	m.set_shader_parameter(k, v)
	if m.next_pass and k in ["dissolve", "fade", "hue_shift"]:
		(m.next_pass as ShaderMaterial).set_shader_parameter(k, v)


static func apply(root: Node, mat: ShaderMaterial) -> void:
	for c in root.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for i in mi.get_surface_override_material_count():
			mi.set_surface_override_material(i, mat)
