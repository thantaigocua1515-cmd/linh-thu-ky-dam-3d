class_name Tex
## Shared procedural noise textures (generated once, seamless).

static var _set: Dictionary = {}


static func noise_set() -> Dictionary:
	if not _set.is_empty():
		return _set
	var c := FastNoiseLite.new()
	c.noise_type = FastNoiseLite.TYPE_CELLULAR
	c.frequency = 0.04
	c.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	c.fractal_type = FastNoiseLite.FRACTAL_FBM
	c.fractal_octaves = 2
	var f := FastNoiseLite.new()
	f.frequency = 0.012
	f.fractal_octaves = 5
	_set.cell = _mk(c, false, 256)
	_set.fbm = _mk(f, false, 256)
	_set.nrm = _mk(f, true, 256)
	return _set


static func _mk(n: FastNoiseLite, nrm: bool, size: int) -> NoiseTexture2D:
	var t := NoiseTexture2D.new()
	t.width = size; t.height = size; t.seamless = true; t.noise = n
	t.generate_mipmaps = true
	if nrm:
		t.as_normal_map = true
		t.bump_strength = 4.0
	return t
