class_name World
extends Node3D
## Overworld: heightfield terrain (town + 3 biomes), water/lava, grass, props, landmarks.

const HALF := 240.0
const TOWN_R := 44.0
const WATER_Y := -0.35
const SPOTS := {
	"shop": Vector3(-15, 0, -4), "incubator": Vector3(14, 0, -6), "sanct": Vector3(0, 0, 24), "arena": Vector3(18, 0, 12),
	"market": Vector3(-18, 0, 12), "elder": Vector3(0, 0, -14), "spawn": Vector3(0, 0, 6),
	"portal_bamboo": Vector3(-36, 0, -176), "portal_swamp": Vector3(176, 0, 26), "portal_volcano": Vector3(-96, 0, 118),
}
const VOLCANO := Vector2(-140, 150)

var n_base := FastNoiseLite.new()
var n_det := FastNoiseLite.new()
var n_pond := FastNoiseLite.new()
var n_lava := FastNoiseLite.new()
var res: int
var cell: float
var H: PackedFloat32Array
var W: PackedColorArray  # biome weights r=bamboo g=swamp b=volcano a=town
var blockers := {}  # Vector2i cell -> Array of Vector3(x, z, r)
var quality := 2
var terrain_mat: ShaderMaterial
var grass_mat: ShaderMaterial
var height_tex: ImageTexture
var water_mat: ShaderMaterial
var lava_mat: ShaderMaterial
var props_root: Node3D
var interactables := []  # {pos, r, kind, name}
var _rng := RandomNumberGenerator.new()


func build(q: int) -> void:
	quality = q
	_rng.seed = 7741
	n_base.seed = 11; n_base.frequency = 0.006; n_base.fractal_octaves = 5; n_base.fractal_type = FastNoiseLite.FRACTAL_FBM
	n_det.seed = 23; n_det.frequency = 0.05; n_det.fractal_octaves = 3
	n_pond.seed = 5; n_pond.frequency = 0.022; n_pond.fractal_octaves = 2
	n_lava.seed = 9; n_lava.frequency = 0.012; n_lava.fractal_type = FastNoiseLite.FRACTAL_RIDGED; n_lava.fractal_octaves = 2
	res = 240 if q >= 1 else 160
	cell = HALF * 2.0 / res
	_bake()
	_build_terrain()
	_build_liquids()
	_build_grass()
	props_root = Node3D.new()
	add_child(props_root)
	Props.populate(self)


# ------------------------------------------------------------ biome + height model
func weights(x: float, z: float) -> Color:
	var d := Vector2(x, z).length()
	var a := rad_to_deg(atan2(x, -z))  # 0 = north (-z), 90 = east
	var wb := _sector(a, -115.0, 25.0)
	var ws := _sector(a, 25.0, 140.0)
	var wv := maxf(0.0, 1.0 - wb - ws)
	var t := 1.0 - smoothstep(TOWN_R - 8.0, TOWN_R + 10.0, d)
	var k := 1.0 - t
	return Color(wb * k, ws * k, wv * k, t)


func _sector(a: float, lo: float, hi: float) -> float:
	var bw := 16.0
	return smoothstep(lo - bw, lo + bw, a) * (1.0 - smoothstep(hi - bw, hi + bw, a))


func biome_at(x: float, z: float) -> String:
	var w := weights(x, z)
	if w.a > 0.5: return "town"
	if w.r >= w.g and w.r >= w.b: return "bamboo"
	if w.g >= w.b: return "swamp"
	return "volcano"


func _raw_h(x: float, z: float) -> float:
	var w := weights(x, z)
	var d := Vector2(x, z).length()
	var b := n_base.get_noise_2d(x, z)
	var det := n_det.get_noise_2d(x, z)
	var hb := 1.2 + b * 9.0 + det * 0.6 + maxf(0.0, n_base.get_noise_2d(x * 2.3, z * 2.3)) * 7.0
	var hs := 0.25 + b * 1.6 + det * 0.25
	var pond := n_pond.get_noise_2d(x, z)
	hs -= smoothstep(0.05, 0.3, pond) * 1.6
	var hv := 1.0 + b * 6.0 + det * 0.9
	var lv := n_lava.get_noise_2d(x, z)
	hv -= smoothstep(0.72, 0.9, lv) * 2.4
	var vd := Vector2(x, z).distance_to(VOLCANO)
	hv += 42.0 * exp(-pow(vd / 46.0, 2.0)) - 26.0 * exp(-pow(vd / 13.0, 2.0))
	var ht := 0.12 + det * 0.05
	var h := hb * w.r + hs * w.g + hv * w.b + ht * w.a
	# keep non-liquid biomes above the liquid planes
	h = maxf(h, lerpf(-2.0, 0.08, clampf(w.r + w.a, 0.0, 1.0)))
	# world rim mountains
	h += pow(smoothstep(HALF - 40.0, HALF - 4.0, maxf(absf(x), absf(z))), 1.6) * 30.0 * (0.7 + 0.3 * b)
	# roads (flatten)
	var rd := road(x, z)
	if rd > 0.0 and d > TOWN_R - 10.0:
		h = lerpf(h, maxf(h * 0.4, 0.15), rd * 0.85)
	return h


## 0..1 road mask: three roads from the town gates outward
func road(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := 99.0
	for dst in [SPOTS.portal_bamboo, SPOTS.portal_swamp, SPOTS.portal_volcano]:
		var e := Vector2(dst.x, dst.z)
		var wob := Vector2(n_base.get_noise_2d(x * 0.5, z * 0.5), 0.0) * 14.0
		best = minf(best, _seg_dist(p + wob, Vector2.ZERO, e))
	return 1.0 - smoothstep(1.6, 3.6, best)


func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _bake() -> void:
	var n := res + 1
	H.resize(n * n)
	W.resize(n * n)
	for j in n:
		for i in n:
			var x := -HALF + i * cell
			var z := -HALF + j * cell
			H[j * n + i] = _raw_h(x, z)
			W[j * n + i] = weights(x, z)
	var img := Image.create(n, n, false, Image.FORMAT_RGBAF)
	for j in n:
		for i in n:
			var w := W[j * n + i]
			var r := road(-HALF + i * cell, -HALF + j * cell)
			img.set_pixel(i, j, Color(H[j * n + i], w.r + w.a * 0.7 - r, w.g, w.b))
	height_tex = ImageTexture.create_from_image(img)


func height(x: float, z: float) -> float:
	var n := res + 1
	var fx := clampf((x + HALF) / cell, 0.0, res - 0.001)
	var fz := clampf((z + HALF) / cell, 0.0, res - 0.001)
	var i := int(fx); var j := int(fz)
	var tx := fx - i; var tz := fz - j
	var a := H[j * n + i]; var b := H[j * n + i + 1]
	var c := H[(j + 1) * n + i]; var d := H[(j + 1) * n + i + 1]
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)


func normal(x: float, z: float) -> Vector3:
	var e := 0.8
	return Vector3(height(x - e, z) - height(x + e, z), 2.0 * e, height(x, z - e) - height(x, z + e)).normalized()


## 'ground' | 'water' | 'lava' | 'wall'
func terrain_kind(x: float, z: float) -> String:
	if maxf(absf(x), absf(z)) > HALF - 12.0:
		return "wall"
	var h := height(x, z)
	if h < WATER_Y + 0.05:
		var w := weights(x, z)
		return "water" if w.g >= w.b else "lava"
	if normal(x, z).y < 0.62:
		return "wall"
	return "ground"


# ------------------------------------------------------------ meshes
func _build_terrain() -> void:
	var n := res + 1
	var verts := PackedVector3Array(); verts.resize(n * n)
	var norms := PackedVector3Array(); norms.resize(n * n)
	var cols := PackedColorArray(); cols.resize(n * n)
	var uvs := PackedVector2Array(); uvs.resize(n * n)
	for j in n:
		for i in n:
			var k := j * n + i
			var x := -HALF + i * cell
			var z := -HALF + j * cell
			verts[k] = Vector3(x, H[k], z)
			var hl := H[k - 1] if i > 0 else H[k]
			var hr := H[k + 1] if i < res else H[k]
			var hu := H[k - n] if j > 0 else H[k]
			var hd := H[k + n] if j < res else H[k]
			norms[k] = Vector3(hl - hr, 2.0 * cell, hu - hd).normalized()
			cols[k] = W[k]
			var lavaheat := 0.0
			if W[k].b > 0.3:
				lavaheat = clampf((WATER_Y + 1.2 - H[k]) / 1.4, 0.0, 1.0) * W[k].b
				var vd := Vector2(x, z).distance_to(VOLCANO)
				lavaheat = maxf(lavaheat, (1.0 - smoothstep(10.0, 18.0, vd)) * smoothstep(20.0, 30.0, H[k]))
			uvs[k] = Vector2(road(x, z), lavaheat)
	var idx := PackedInt32Array(); idx.resize(res * res * 6)
	var t := 0
	for j in res:
		for i in res:
			var a := j * n + i
			idx[t] = a; idx[t + 1] = a + 1; idx[t + 2] = a + n
			idx[t + 3] = a + 1; idx[t + 4] = a + n + 1; idx[t + 5] = a + n
			t += 6
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	terrain_mat = ShaderMaterial.new()
	terrain_mat.shader = load("res://shaders/terrain.gdshader")
	var tx := Tex.noise_set()
	terrain_mat.set_shader_parameter("n_cell", tx.cell)
	terrain_mat.set_shader_parameter("n_fbm", tx.fbm)
	terrain_mat.set_shader_parameter("n_nrm", tx.nrm)
	m.surface_set_material(0, terrain_mat)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.name = "Terrain"
	if quality < 2: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_liquids() -> void:
	var tx := Tex.noise_set()
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://shaders/water.gdshader")
	water_mat.set_shader_parameter("n_nrm", tx.nrm)
	water_mat.set_shader_parameter("n_fbm", tx.fbm)
	var wp := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(260, 300); pm.subdivide_width = 64; pm.subdivide_depth = 64
	wp.mesh = pm
	wp.material_override = water_mat
	wp.position = Vector3(125, WATER_Y, -10)
	wp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wp)
	lava_mat = ShaderMaterial.new()
	lava_mat.shader = load("res://shaders/lava.gdshader")
	lava_mat.set_shader_parameter("n_fbm", tx.fbm)
	lava_mat.set_shader_parameter("n_cell", tx.cell)
	var lp := MeshInstance3D.new()
	var lm := PlaneMesh.new(); lm.size = Vector2(280, 260)
	lp.mesh = lm
	lp.material_override = lava_mat
	lp.position = Vector3(-110, WATER_Y - 0.1, 105)
	lp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lp)
	# crater lava lake
	var cp := MeshInstance3D.new()
	var cm := PlaneMesh.new(); cm.size = Vector2(30, 30)
	cp.mesh = cm
	cp.material_override = lava_mat
	cp.position = Vector3(VOLCANO.x, height(VOLCANO.x, VOLCANO.y) + 1.2, VOLCANO.y)
	add_child(cp)
	var l := OmniLight3D.new()
	l.light_color = Color(1, 0.45, 0.15); l.light_energy = 6; l.omni_range = 40
	l.position = cp.position + Vector3(0, 6, 0)
	add_child(l)


func _build_grass() -> void:
	var count: int = [8000, 15000, 42000, 60000][clampi(quality, 0, 3)]
	var blade := _blade_mesh()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = blade
	mm.instance_count = count
	var ext := 34.0 if quality < 2 else 44.0
	for i in count:
		var t := Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * (0.7 + randf() * 0.6)), Vector3(randf_range(-ext, ext), 0, randf_range(-ext, ext)))
		mm.set_instance_transform(i, t)
		mm.set_instance_custom_data(i, Color(randf(), randf(), randf(), 1))
	grass_mat = ShaderMaterial.new()
	grass_mat.shader = load("res://shaders/grass.gdshader")
	grass_mat.set_shader_parameter("hmap", height_tex)
	grass_mat.set_shader_parameter("half", HALF)
	grass_mat.set_shader_parameter("ext", ext)
	grass_mat.set_shader_parameter("n_fbm", Tex.noise_set().fbm)
	var g := MultiMeshInstance3D.new()
	g.multimesh = mm
	g.material_override = grass_mat
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.custom_aabb = AABB(Vector3(-HALF, -10, -HALF), Vector3(HALF * 2, 60, HALF * 2))
	g.name = "Grass"
	add_child(g)


func _blade_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:  # 3 crossed blades per tuft
		var a := k * PI / 3.0 + 0.3
		var dx := Vector3(cos(a), 0, sin(a)) * 0.06
		var off := Vector3(cos(a + 1.7), 0, sin(a + 1.7)) * 0.08
		var pts := [off - dx, off + dx, off - dx * 0.6 + Vector3(0, 0.25, 0), off + dx * 0.6 + Vector3(0, 0.25, 0), off + Vector3(0.04, 0.5, 0.02)]
		var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(0.1, 0.5), Vector2(0.9, 0.5), Vector2(0.5, 1)]
		for tri in [[0, 1, 2], [1, 3, 2], [2, 3, 4]]:
			for v in tri:
				st.set_normal(Vector3.UP)
				st.set_uv(uv[v])
				st.add_vertex(pts[v])
	return st.commit()


func set_grass_center(p: Vector3) -> void:
	grass_mat.set_shader_parameter("center", Vector2(p.x, p.z))


# ------------------------------------------------------------ blockers
func add_blocker(x: float, z: float, r: float) -> void:
	var c := Vector2i(floori(x / 8.0), floori(z / 8.0))
	if not blockers.has(c):
		blockers[c] = []
	blockers[c].append(Vector3(x, z, r))


## push point out of props; returns corrected xz
func resolve(p: Vector3, r: float) -> Vector3:
	var c := Vector2i(floori(p.x / 8.0), floori(p.z / 8.0))
	for dj in range(-1, 2):
		for di in range(-1, 2):
			var arr = blockers.get(c + Vector2i(di, dj))
			if arr == null: continue
			for b in arr:
				var dx: float = p.x - b.x
				var dz: float = p.z - b.y
				var rr: float = b.z + r
				var d2 := dx * dx + dz * dz
				if d2 < rr * rr and d2 > 1e-6:
					var d := sqrt(d2)
					p.x = b.x + dx / d * rr
					p.z = b.y + dz / d * rr
	return p


func random_ground(center: Vector3, rmin: float, rmax: float, want_biome := "") -> Vector3:
	for i in 24:
		var a := randf() * TAU
		var r := randf_range(rmin, rmax)
		var p := center + Vector3(cos(a) * r, 0, sin(a) * r)
		if terrain_kind(p.x, p.z) != "ground": continue
		var b := biome_at(p.x, p.z)
		if b == "town": continue
		if want_biome != "" and b != want_biome: continue
		p.y = height(p.x, p.z)
		return p
	return Vector3.INF
