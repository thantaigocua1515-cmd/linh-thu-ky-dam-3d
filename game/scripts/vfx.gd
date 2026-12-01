class_name Vfx
extends Node3D
## Pooled VFX: ground sigils, pillars, beams, shockwaves, domes, lightning, sparks, numbers, lights.

const PAL := {
	"Kim": [Color(0.45, 0.36, 0.12), Color(1.0, 0.82, 0.36), Color(1.0, 0.97, 0.8)],
	"Mộc": [Color(0.08, 0.3, 0.1), Color(0.36, 0.9, 0.38), Color(0.86, 1.0, 0.7)],
	"Thủy": [Color(0.04, 0.16, 0.42), Color(0.25, 0.62, 1.0), Color(0.82, 0.95, 1.0)],
	"Hỏa": [Color(0.42, 0.06, 0.02), Color(1.0, 0.38, 0.1), Color(1.0, 0.88, 0.55)],
	"Thổ": [Color(0.3, 0.18, 0.08), Color(0.85, 0.56, 0.26), Color(1.0, 0.86, 0.6)],
	"Lôi": [Color(0.2, 0.1, 0.45), Color(0.62, 0.5, 1.0), Color(0.92, 0.9, 1.0)],
	"Phong": [Color(0.06, 0.3, 0.28), Color(0.45, 0.95, 0.82), Color(0.88, 1.0, 0.96)],
	"Độc": [Color(0.24, 0.05, 0.3), Color(0.7, 0.3, 0.9), Color(0.75, 1.0, 0.5)],
	"Quang": [Color(0.42, 0.34, 0.1), Color(1.0, 0.9, 0.55), Color(1.0, 1.0, 0.92)],
}

var quality = 2
var shake = 0.0
var hitstop = 0.0
var _items: Array = []
var _emit: Array = []
var _ei = 0
var _lights: Array = []
var _li = 0
var _plane = PlaneMesh.new()
var _quad = QuadMesh.new()
var _cyl = CylinderMesh.new()
var _sph = SphereMesh.new()
var _box = BoxMesh.new()
var _shader = preload("res://shaders/fx.gdshader")
var _pshader = preload("res://shaders/fx_particle.gdshader")
var _ramp: GradientTexture1D
var _shrink: CurveTexture
var _font: Font


static func pal(el: String) -> Array:
	return PAL.get(el, PAL["Kim"])


func setup(q: int) -> void:
	quality = q
	_plane.size = Vector2(2, 2)
	_quad.size = Vector2(1, 1)
	_cyl.top_radius = 1.0; _cyl.bottom_radius = 1.0; _cyl.height = 1.0
	_cyl.cap_top = false; _cyl.cap_bottom = false; _cyl.radial_segments = 24; _cyl.rings = 1
	_sph.radius = 1.0; _sph.height = 2.0; _sph.radial_segments = 32; _sph.rings = 16
	_font = load("res://assets/fonts/BeVietnamPro-Bold.ttf")
	var g = Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.6, Color(1, 1, 1, 0.8))
	_ramp = GradientTexture1D.new(); _ramp.gradient = g
	var c = Curve.new(); c.add_point(Vector2(0, 1)); c.add_point(Vector2(1, 0.1))
	_shrink = CurveTexture.new(); _shrink.curve = c
	var n = 16 if q <= 1 else 32
	for i in n:
		_emit.append(_new_emitter())
	if q >= 2:
		for i in 6:
			var l = OmniLight3D.new()
			l.visible = false
			l.shadow_enabled = false
			add_child(l)
			_lights.append({"l": l, "life": 0.0, "age": 0.0, "e": 0.0})


func _new_emitter() -> GPUParticles3D:
	var p = GPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 0.92
	p.local_coords = false
	p.amount = 24
	var m = ParticleProcessMaterial.new()
	m.color_ramp = _ramp
	m.scale_curve = _shrink
	m.direction = Vector3(0, 1, 0)
	m.spread = 180.0
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.damping_min = 1.0; m.damping_max = 3.0
	p.process_material = m
	var dm = QuadMesh.new()
	dm.size = Vector2(0.3, 0.3)
	var sm = ShaderMaterial.new()
	sm.shader = _pshader
	dm.material = sm
	p.draw_pass_1 = dm
	p.visibility_aabb = AABB(Vector3(-12, -4, -12), Vector3(24, 20, 24))
	add_child(p)
	return p


## sparks/embers/debris
func burst(pos: Vector3, col: Color, n := 24, speed := 6.0, size := 0.3, life := 0.7, grav := -4.0, radius := 0.3, up := false, shape := 0) -> void:
	if _emit.is_empty(): return
	if quality <= 1: n = maxi(4, n / 2)
	var p: GPUParticles3D = _emit[_ei]
	_ei = (_ei + 1) % _emit.size()
	var m: ParticleProcessMaterial = p.process_material
	p.global_position = pos
	p.amount = clampi(n, 2, 96)
	p.lifetime = life
	m.color = col
	m.initial_velocity_min = speed * 0.35
	m.initial_velocity_max = speed
	m.gravity = Vector3(0, grav, 0)
	m.emission_sphere_radius = radius
	m.spread = 40.0 if up else 180.0
	m.scale_min = 0.6; m.scale_max = 1.4
	(p.draw_pass_1 as QuadMesh).size = Vector2(size, size)
	((p.draw_pass_1 as QuadMesh).material as ShaderMaterial).set_shader_parameter("shape", shape)
	p.restart()
	p.emitting = true


func _mat(mode: int, el: String, glow := 1.2) -> ShaderMaterial:
	var m = ShaderMaterial.new()
	m.shader = _shader
	var c = pal(el)
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("col", c[1] * 0.75)
	m.set_shader_parameter("core", c[2])
	m.set_shader_parameter("glow", glow)
	m.set_shader_parameter("seed", randf())
	var ns = Tex.noise_set()
	m.set_shader_parameter("n_cell", ns.cell)
	m.set_shader_parameter("n_fbm", ns.fbm)
	return m


func _add(mesh: Mesh, m: ShaderMaterial, life: float, xf: Transform3D, data := {}) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_transform = xf
	var it = {"n": mi, "m": m, "life": life, "age": 0.0}
	it.merge(data)
	_items.append(it)
	return mi


## ground sigil: mode 0 telegraph, 1 glow, 2 shockwave, 5 cracks, 6 vortex, 7 lotus
func ground(pos: Vector3, r: float, mode: int, el: String, life: float, grow := 0.0, spin := 0.0, follow: Node3D = null, alpha := 1.0) -> MeshInstance3D:
	var m = _mat(mode, el, 1.0)
	m.set_shader_parameter("alpha", alpha)
	var xf = Transform3D(Basis().scaled(Vector3(r, 1, r)), pos + Vector3(0, 0.08, 0))
	return _add(_plane, m, life, xf, {"r": r, "grow": grow, "spin": spin, "follow": follow, "flat": true})


func shockwave(pos: Vector3, r: float, el: String, life := 0.45) -> void:
	ground(pos, r, 2, el, life)
	if quality >= 2:
		var m = _mat(2, el, 0.6)
		var xf = Transform3D(Basis().scaled(Vector3(r * 0.8, 1, r * 0.8)).rotated(Vector3.RIGHT, PI * 0.5), pos + Vector3(0, 1.0, 0))
		_add(_plane, m, life * 0.8, xf, {"bill": true, "r": r * 0.8})


func pillar(pos: Vector3, r: float, h: float, el: String, life: float, fall := false) -> void:
	var m = _mat(3, el, 1.3)
	var xf = Transform3D(Basis().scaled(Vector3(r, h, r)), pos + Vector3(0, h * 0.5, 0))
	_add(_cyl, m, life, xf, {"r": r, "h": h, "pillar": true, "fall": fall, "base": pos})


func beam(a: Vector3, b: Vector3, w: float, el: String, life: float) -> void:
	var m = _mat(3, el, 1.4)
	var d = b - a
	var L = d.length()
	if L < 0.01: return
	var y = d / L
	var x = y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	var z = x.cross(y)
	var xf = Transform3D(Basis(x * w, y * L, z * w), (a + b) * 0.5)
	_add(_cyl, m, life, xf, {"beam": true, "w": w})
	# inner core
	var m2 = _mat(4, el, 1.0)
	m2.set_shader_parameter("col", pal(el)[2] * 0.5)
	_add(_cyl, m2, life * 0.8, Transform3D(Basis(x * w * 0.3, y * L, z * w * 0.3), (a + b) * 0.5), {"beam": true, "w": w * 0.3})


func dome(follow: Node3D, r: float, el: String, life: float) -> MeshInstance3D:
	var m = _mat(8, el, 0.8)
	m.set_shader_parameter("col", pal(el)[1] * 0.35)
	return _add(_sph, m, life, Transform3D(Basis().scaled(Vector3.ONE * r), follow.global_position), {"follow": follow, "dome": true, "r": r})


func glow_ball(r: float, el: String) -> MeshInstance3D:
	var m = _mat(1, el, 1.6)
	m.set_shader_parameter("billboard", true)
	var mi = MeshInstance3D.new()
	mi.mesh = _quad
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3.ONE * r
	return mi


func trail_emitter(el: String, size := 0.25) -> GPUParticles3D:
	var p = _new_emitter()
	remove_child(p)
	p.one_shot = false
	p.explosiveness = 0.0
	p.amount = 20 if quality >= 2 else 8
	p.lifetime = 0.45
	var m: ParticleProcessMaterial = p.process_material
	m.color = pal(el)[1]
	m.initial_velocity_min = 0.2; m.initial_velocity_max = 1.2
	m.gravity = Vector3(0, 0.5, 0)
	m.emission_sphere_radius = size * 0.4
	(p.draw_pass_1 as QuadMesh).size = Vector2(size, size)
	p.emitting = true
	return p


## jagged lightning between points
func lightning(a: Vector3, b: Vector3, el: String, life := 0.25, w := 0.07) -> void:
	var pts = [a]
	var n = 8
	var d = b - a
	var side = d.cross(Vector3.UP).normalized()
	for i in range(1, n):
		var k = float(i) / n
		pts.append(a + d * k + side * randf_range(-0.5, 0.5) * d.length() * 0.08 + Vector3(0, randf_range(-0.3, 0.3), 0))
	pts.append(b)
	var m = _mat(4, el, 1.0)
	m.set_shader_parameter("col", pal(el)[1])
	for i in range(pts.size() - 1):
		_seg(pts[i], pts[i + 1], w, m, life)
		if quality >= 2 and randf() < 0.35:
			var q: Vector3 = pts[i] + (pts[i + 1] - pts[i]) * 0.5
			_seg(q, q + Vector3(randf_range(-1, 1), randf_range(-0.6, 0.4), randf_range(-1, 1)), w * 0.5, m, life * 0.7)


func _seg(a: Vector3, b: Vector3, w: float, m: ShaderMaterial, life: float) -> void:
	var d = b - a
	var L = d.length()
	if L < 0.01: return
	var y = d / L
	var x = y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	var z = x.cross(y)
	_add(_box, m, life, Transform3D(Basis(x * w, y * L, z * w), (a + b) * 0.5), {"flick": true})


## crescent slash / streak (flat arc made of segments)
func slash(pos: Vector3, fwd: Vector3, r: float, el: String, life := 0.22) -> void:
	var m = _mat(4, el, 0.8)
	m.set_shader_parameter("col", pal(el)[1] * 0.9)
	var side = fwd.cross(Vector3.UP).normalized()
	var prev = Vector3.ZERO
	for i in 9:
		var a = lerpf(-1.1, 1.1, i / 8.0)
		var p = pos + (fwd * cos(a) + side * sin(a)) * r + Vector3(0, 0.9 + sin(a) * 0.25, 0)
		if i > 0: _seg(prev, p, 0.12 * (1.0 - absf(a) / 1.3) + 0.02, m, life)
		prev = p


func light(pos: Vector3, col: Color, energy := 2.0, rng := 7.0, life := 0.35) -> void:
	if _lights.is_empty(): return
	var it: Dictionary = _lights[_li]
	_li = (_li + 1) % _lights.size()
	var l: OmniLight3D = it.l
	l.global_position = pos
	l.light_color = col
	l.omni_range = rng
	l.light_energy = energy
	l.visible = true
	it.life = life; it.age = 0.0; it.e = energy


func number(pos: Vector3, txt: String, col: Color, big := false) -> void:
	var l = Label3D.new()
	l.text = txt
	l.font = _font
	l.font_size = 46 if big else 32
	l.outline_size = 10
	l.outline_modulate = Color(0.08, 0.04, 0.02, 0.9)
	l.modulate = col
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0012
	l.render_priority = 5
	add_child(l)
	l.global_position = pos + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3))
	_items.append({"n": l, "life": 0.9 if not big else 1.2, "age": 0.0, "num": true, "vy": 2.6})


func kick(s: float, stop := 0.0) -> void:
	shake = maxf(shake, s)
	hitstop = maxf(hitstop, stop)


func _process(dt: float) -> void:
	shake = maxf(0.0, shake - dt * 2.5)
	for i in range(_items.size() - 1, -1, -1):
		var it: Dictionary = _items[i]
		it.age += dt
		var k: float = it.age / it.life
		var n: Node3D = it.n
		if k >= 1.0 or not is_instance_valid(n):
			if is_instance_valid(n): n.queue_free()
			_items.remove_at(i)
			continue
		if it.has("num"):
			n.position.y += it.vy * dt
			it.vy *= 0.94
			(n as Label3D).modulate.a = 1.0 - k * k
			(n as Label3D).outline_modulate.a = 0.9 * (1.0 - k * k)
			continue
		var m: ShaderMaterial = it.m
		m.set_shader_parameter("t", k)
		var f = it.get("follow")
		if f != null and is_instance_valid(f):
			n.global_position = (f as Node3D).global_position + (Vector3(0, 0.08, 0) if it.has("flat") else Vector3(0, (f as Node3D).get("height") * 0.5 if (f as Node3D).get("height") != null else 0.8, 0))
		if it.has("flat"):
			var r: float = it.r * (1.0 + it.grow * k)
			n.basis = Basis(Vector3.UP, it.spin * it.age).scaled(Vector3(r, 1, r))
		elif it.has("pillar"):
			var w: float = it.r * (1.0 - k * 0.6) * (minf(1.0, k * 8.0) if it.fall else 1.0)
			n.basis = Basis().scaled(Vector3(w, it.h, w))
		elif it.has("beam"):
			var s = 1.0 - k * 0.8
			n.basis = Basis(n.basis.x.normalized() * it.w * s, n.basis.y, n.basis.z.normalized() * it.w * s)
		elif it.has("dome"):
			n.basis = Basis().scaled(Vector3.ONE * it.r * (1.0 + 0.03 * sin(it.age * 6.0)))
		elif it.has("bill"):
			var cam = get_viewport().get_camera_3d()
			if cam:
				var r2: float = it.r * (0.4 + k)
				n.look_at(cam.global_position, Vector3.UP)
				n.rotate_object_local(Vector3.RIGHT, PI * 0.5)
				n.scale = Vector3(r2, 1, r2)
		elif it.has("flick"):
			n.visible = randf() > 0.2
	for it in _lights:
		if it.life > 0.0:
			it.age += dt
			var l: OmniLight3D = it.l
			l.light_energy = it.e * maxf(0.0, 1.0 - it.age / it.life)
			if it.age >= it.life:
				it.life = 0.0
				l.visible = false
