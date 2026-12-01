class_name CreatureMat
## Shared material builder for Blender-exported creatures/characters.

static var _shader: Shader
static var _nh: NoiseTexture2D
static var _nn: NoiseTexture2D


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


static func apply(root: Node, mat: ShaderMaterial) -> void:
	for c in root.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for i in mi.get_surface_override_material_count():
			mi.set_surface_override_material(i, mat)
