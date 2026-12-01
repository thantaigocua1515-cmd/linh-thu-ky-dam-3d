class_name GenKit
extends RefCounted
## Code-built skinned models: bones + lofted/ellipsoid parts -> Skeleton3D + ArrayMesh + baked procedural AnimationPlayer.
## Convention: model faces -Z, +Y up, +X is the model's left side ("_L").

const FUR := 0
const SCALE := 1
const HORN := 2
const EYE := 3
const CLOTH := 4
const SKIN := 5
const METAL := 6
const LEAF := 7
const FEATHER := 8
const EYE_SLIT := 9
const FLAME := 10
const HAIR := 11
const FPS := 30.0

var id = ""
var bones: Array = []
var bidx = {}
var V = PackedVector3Array()
var N = PackedVector3Array()
var C = PackedColorArray()
var U = PackedVector2Array()
var U2 = PackedVector2Array()
var IDX = PackedInt32Array()
var parts: Array = []  # {s, e, bones, pow}
var meta = {}
var anims: Array = []


class Pose:
	var q = {}
	var p = {}
	func rot(b: String, axis: Vector3, a: float) -> void:
		if absf(a) < 1e-6: return
		q[b] = Quaternion(axis.normalized(), a) * q.get(b, Quaternion.IDENTITY)
	func rx(b: String, a: float) -> void: rot(b, Vector3.RIGHT, a)
	func ry(b: String, a: float) -> void: rot(b, Vector3.UP, a)
	func rz(b: String, a: float) -> void: rot(b, Vector3.BACK, a)
	func move(b: String, v: Vector3) -> void: p[b] = p.get(b, Vector3.ZERO) + v


func _init(n := "") -> void:
	id = n


static func col(h: String) -> Color:
	return Color.html(h)


func bone(n: String, pos: Vector3, parent := "", tail = null) -> String:
	bidx[n] = bones.size()
	bones.append({"name": n, "parent": int(bidx[parent]) if parent != "" else -1, "pos": pos, "tail": tail})
	return n


func has_bone(n: String) -> bool:
	return bidx.has(n)


func bp(n: String) -> Vector3:
	return bones[bidx[n]].pos


func _tail(i: int) -> Vector3:
	var b = bones[i]
	if b.tail != null: return b.tail
	for j in bones.size():
		if bones[j].parent == i: return bones[j].pos
	if b.parent >= 0:
		return b.pos + (b.pos - bones[b.parent].pos) * 0.4
	return b.pos + Vector3(0, 0.05, 0)


# ---------------------------------------------------------------- geometry
static func _cr(p0, p1, p2, p3, t: float):
	var t2 = t * t
	var t3 = t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


static func spline(pts: Array, n: int, closed := false) -> Array:
	var out = []
	var m = pts.size()
	if m == 1:
		for i in n: out.append(pts[0])
		return out
	var segs = m if closed else m - 1
	for s in n:
		var u = float(s) / (n if closed else (n - 1)) * segs
		var i = mini(int(floor(u)), segs - 1)
		var f = u - i
		var g = func(k: int):
			if closed: return pts[posmod(k, m)]
			return pts[clampi(k, 0, m - 1)]
		var a = g.call(i - 1)
		var b = g.call(i)
		var c = g.call(i + 1)
		var d = g.call(i + 2)
		if not closed and i == 0: a = b + (b - c) * 0.0 + (b - c)
		if not closed and i + 1 == m - 1: d = c + (c - b)
		out.append(_cr(a, b, c, d, f))
	return out


func _begin(bl: Array, wpow: float) -> int:
	parts.append({"s": V.size(), "bones": bl, "pow": wpow, "i0": IDX.size()})
	return V.size()


func _end() -> void:
	var pr = parts[parts.size() - 1]
	pr["e"] = V.size()
	var s: int = pr.s
	for i in range(s, V.size()): N[i] = Vector3.ZERO
	var i0: int = pr.i0
	for k in range((IDX.size() - i0) / 3):
		var a = IDX[i0 + k * 3]
		var b = IDX[i0 + k * 3 + 1]
		var c = IDX[i0 + k * 3 + 2]
		# emitted clockwise (Godot front face): outward normal = (c-a) x (b-a)
		var fn = (V[c] - V[a]).cross(V[b] - V[a])
		N[a] += fn; N[b] += fn; N[c] += fn
	for i in range(s, V.size()):
		N[i] = N[i].normalized() if N[i].length_squared() > 1e-14 else Vector3.UP


func _tri(a: int, b: int, c: int) -> void:
	# a,b,c counter-clockwise seen from outside -> emit clockwise
	IDX.append(a); IDX.append(c); IDX.append(b)


func _vert(p: Vector3, o: Dictionary, t: float, ang: float, extra := Vector2.ZERO) -> void:
	V.append(p)
	N.append(Vector3.UP)
	var c = o.get("col", Color.WHITE)
	var emit: float = o.get("emit", 0.0)
	var mat: float = o.get("mat", FUR)
	if c is Callable:
		c = c.call(t, ang, p)
		if c is Array:
			if c.size() > 1: emit = c[1]
			if c.size() > 2: mat = c[2]
			c = c[0]
	var cc: Color = c
	var lc = cc.srgb_to_linear()
	lc.a = o.get("ol", 1.0)
	C.append(lc)
	U.append(Vector2(emit, mat))
	U2.append(extra)


## rings: Array of {c, s, u, r: Vector2, t}; poles optional
func _emit(rings: Array, o: Dictionary, pole0 = null, pole1 = null, closed := false) -> void:
	var seg: int = o.get("seg", 14)
	var mod = o.get("mod", null)
	var tw: float = o.get("twist", 0.0)
	var sq: float = o.get("sq", 2.0)
	var eye = o.get("eye", null)
	var base = _begin(o.get("bones", []), o.get("wpow", 5.0))
	for ri in rings.size():
		var r = rings[ri]
		for j in seg:
			var a = TAU * j / seg + tw * r.t
			var ca = cos(a)
			var sa = sin(a)
			if sq != 2.0:
				ca = signf(ca) * pow(absf(ca), 2.0 / sq)
				sa = signf(sa) * pow(absf(sa), 2.0 / sq)
			var m = 1.0
			if mod != null: m = mod.call(r.t, a)
			var p: Vector3 = r.c + r.s * ca * r.r.x * m + r.u * sa * r.r.y * m
			var ex = Vector2.ZERO
			if eye != null:
				ex = Vector2((p - eye.c).dot(eye.s) / eye.rx, (p - eye.c).dot(eye.u) / eye.ry)
			_vert(p, o, r.t, a, ex)
	var nr = rings.size()
	var lim = nr if closed else nr - 1
	for i in lim:
		var i2 = (i + 1) % nr
		for j in seg:
			var j2 = (j + 1) % seg
			var a = base + i * seg + j
			var b = base + i * seg + j2
			var c = base + i2 * seg + j
			var d = base + i2 * seg + j2
			_tri(a, c, b)
			_tri(b, c, d)
	if pole0 != null:
		var pi = V.size()
		_vert(pole0, o, 0.0, 0.0, Vector2.ZERO if eye == null else Vector2((pole0 - eye.c).dot(eye.s) / eye.rx, (pole0 - eye.c).dot(eye.u) / eye.ry))
		for j in seg: _tri(pi, base + j, base + (j + 1) % seg)
	if pole1 != null:
		var qi = V.size()
		_vert(pole1, o, 1.0, 0.0, Vector2.ZERO if eye == null else Vector2((pole1 - eye.c).dot(eye.s) / eye.rx, (pole1 - eye.c).dot(eye.u) / eye.ry))
		var lb = base + (nr - 1) * seg
		for j in seg: _tri(qi, lb + (j + 1) % seg, lb + j)
	_end()


static func _frame(t: Vector3, up: Vector3) -> Array:
	var s = t.cross(up)
	if s.length_squared() < 1e-6:
		s = t.cross(Vector3.FORWARD if absf(t.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT)
	s = s.normalized()
	return [s, s.cross(t).normalized()]


## Lofted tube along a smooth curve through pts. rad: floats or Vector2(rx, ry) per point.
## o: rings, seg, up (frame hint), cap0/cap1 (0 flat .. 1 hemisphere, -1 open), col (Color|Callable(t,a,p)), mat, emit,
##    bones (weight candidates), mod (Callable(t,a)->radius mult), closed, prof (Callable(t)->Vector2 mult), ol (outline)
func loft(pts: Array, rad: Array, o: Dictionary = {}) -> void:
	var closed: bool = o.get("closed", false)
	var nr: int = o.get("rings", maxi(6, pts.size() * 5))
	var cs = spline(pts, nr, closed)
	var rv = []
	for r in rad: rv.append(Vector2(r, r) if (r is float or r is int) else r)
	var rs = spline(rv, nr, closed)
	var prof = o.get("prof", null)
	var up: Vector3 = o.get("up", Vector3.UP)
	var rings = []
	var prev_s = Vector3.ZERO
	for i in nr:
		var a: Vector3 = cs[posmod(i - 1, nr)] if (closed or i > 0) else cs[i]
		var b: Vector3 = cs[(i + 1) % nr] if (closed or i < nr - 1) else cs[i]
		var tg = (b - a).normalized()
		var s: Vector3
		var u: Vector3
		if i == 0:
			var f = _frame(tg, up)
			s = f[0]; u = f[1]
		else:
			s = (prev_s - tg * prev_s.dot(tg)).normalized()
			u = s.cross(tg).normalized()
		prev_s = s
		var t = float(i) / (nr - 1 if not closed else nr)
		var r: Vector2 = rs[i]
		r = Vector2(maxf(r.x, 0.0005), maxf(r.y, 0.0005))
		if prof != null: r *= prof.call(t)
		rings.append({"c": cs[i], "s": s, "u": u, "r": r, "t": t, "tg": tg})
	if closed:
		_emit(rings, o, null, null, true)
		return
	var p0 = null
	var p1 = null
	var cap0: float = o.get("cap0", 1.0)
	var cap1: float = o.get("cap1", 1.0)
	var cn: int = o.get("capn", 3)
	if cap0 >= 0.0:
		var r0 = rings[0]
		var rc: float = (r0.r.x + r0.r.y) * 0.5 * cap0
		var pre = []
		for k in range(cn, 0, -1):
			var an = PI * 0.5 * k / (cn + 1)
			pre.append({"c": r0.c - r0.tg * rc * sin(an), "s": r0.s, "u": r0.u, "r": r0.r * cos(an), "t": 0.0, "tg": r0.tg})
		rings = pre + rings
		p0 = r0.c - r0.tg * rc
	if cap1 >= 0.0:
		var r1 = rings[rings.size() - 1]
		var rc: float = (r1.r.x + r1.r.y) * 0.5 * cap1
		for k in range(1, cn + 1):
			var an = PI * 0.5 * k / (cn + 1)
			rings.append({"c": r1.c + r1.tg * rc * sin(an), "s": r1.s, "u": r1.u, "r": r1.r * cos(an), "t": 1.0, "tg": r1.tg})
		p1 = r1.c + r1.tg * rc
	_emit(rings, o, p0, p1)


## Ellipsoid. r = (side, up, along-axis) radii. axis: direction of the long/forward axis; o.up frame hint.
func blob(c: Vector3, r: Vector3, o: Dictionary = {}) -> void:
	var axis: Vector3 = o.get("axis", Vector3.FORWARD).normalized()
	var f = _frame(axis, o.get("up", Vector3.UP if absf(axis.y) < 0.9 else Vector3.FORWARD))
	var nr: int = o.get("rings", 10)
	var rings = []
	for k in range(1, nr):
		var th = PI * k / nr
		rings.append({"c": c - axis * cos(th) * r.z, "s": f[0], "u": f[1], "r": Vector2(r.x, r.y) * sin(th), "t": float(k) / nr, "tg": axis})
	if o.get("eye_uv", false):
		o = o.duplicate()
		o["eye"] = {"c": c, "s": f[0], "u": f[1], "rx": r.x, "ry": r.y}
	_emit(rings, o, c - axis * r.z, c + axis * r.z)


## Eye: front of the ellipsoid faces `gaze`; shader draws iris/pupil/highlights from UV2.
func eye(c: Vector3, r: Vector3, gaze: Vector3, iris: Color, bones_: Array, slit := false) -> void:
	blob(c, r, {"axis": -gaze, "up": Vector3.UP, "eye_uv": true, "col": iris, "mat": EYE_SLIT if slit else EYE, "bones": bones_, "rings": 10, "seg": 16, "ol": 0.35})


## Bunch of tapered spikes (fur tufts, flames, feathers, spines) fanning from base along dirs.
func spike(base: Vector3, dir: Vector3, length: float, r0: Variant, o: Dictionary = {}) -> void:
	var bend: Vector3 = o.get("bend", Vector3.ZERO)
	var rr = r0 if r0 is Vector2 else Vector2(r0, r0)
	var d = dir.normalized()
	var pts = [base, base + d * length * 0.35 + bend * 0.15, base + d * length * 0.7 + bend * 0.55, base + d * length + bend]
	var w: float = o.get("w", 1.0)
	loft(pts, [rr, rr * (0.85 * w + 0.15), rr * (0.5 * w + 0.1), rr * 0.04], o.merged({"rings": o.get("rings", 8), "seg": o.get("seg", 8), "cap1": 0.0, "cap0": o.get("cap0", 0.6)}, true))


# ---------------------------------------------------------------- animation
func anim(n: String, length: float, fn: Callable, loop := true) -> void:
	anims.append({"name": n, "len": length, "fn": fn, "loop": loop})


func _bake(lib: AnimationLibrary) -> void:
	var all_r = {}
	var all_p = {}
	var baked = []
	for a in anims:
		var nk = maxi(2, int(ceil(a.len * FPS)) + 1)
		var poses = []
		for k in nk:
			var P = Pose.new()
			a.fn.call(float(k) / (nk - 1), P)
			poses.append(P)
			for b in P.q: all_r[b] = true
			for b in P.p: all_p[b] = true
		baked.append([a, nk, poses])
	for e in baked:
		var a = e[0]
		var nk: int = e[1]
		var poses: Array = e[2]
		var an = Animation.new()
		an.length = a.len
		an.loop_mode = Animation.LOOP_LINEAR if a.loop else Animation.LOOP_NONE
		for b in all_r:
			if not bidx.has(b): continue
			var tr = an.add_track(Animation.TYPE_ROTATION_3D)
			an.track_set_path(tr, "Skeleton3D:" + b)
			for k in nk:
				an.rotation_track_insert_key(tr, a.len * k / (nk - 1), (poses[k].q.get(b, Quaternion.IDENTITY) as Quaternion).normalized())
		for b in all_p:
			if not bidx.has(b): continue
			var bi: int = bidx[b]
			var rest: Vector3 = bones[bi].pos - (bones[bones[bi].parent].pos if bones[bi].parent >= 0 else Vector3.ZERO)
			var tr = an.add_track(Animation.TYPE_POSITION_3D)
			an.track_set_path(tr, "Skeleton3D:" + b)
			for k in nk:
				an.position_track_insert_key(tr, a.len * k / (nk - 1), rest + poses[k].p.get(b, Vector3.ZERO))
		lib.add_animation(a.name, an)


# ---------------------------------------------------------------- build
static func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab = b - a
	var l2 = ab.length_squared()
	if l2 < 1e-10: return p.distance_to(a)
	var t = clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


func build() -> Node3D:
	var tails = []
	for i in bones.size(): tails.append(_tail(i))
	var BI = PackedInt32Array()
	var BW = PackedFloat32Array()
	BI.resize(V.size() * 4)
	BW.resize(V.size() * 4)
	for pr in parts:
		var bl: Array = []
		for n in pr.bones:
			if bidx.has(n): bl.append(bidx[n])
		if bl.is_empty(): bl = [0]
		var pw: float = pr.pow
		for vi in range(pr.s, pr.e):
			var ws = []
			for bi in bl:
				var d = _seg_dist(V[vi], bones[bi].pos, tails[bi])
				ws.append([1.0 / pow(d + 0.004, pw), bi])
			ws.sort_custom(func(x, y): return x[0] > y[0])
			var tot = 0.0
			for k in mini(4, ws.size()): tot += ws[k][0]
			for k in 4:
				if k < ws.size():
					BI[vi * 4 + k] = ws[k][1]
					BW[vi * 4 + k] = ws[k][0] / tot
				else:
					BI[vi * 4 + k] = 0
					BW[vi * 4 + k] = 0.0
	var root = Node3D.new()
	root.name = id
	var sk = Skeleton3D.new()
	sk.name = "Skeleton3D"
	root.add_child(sk)
	sk.owner = root
	for b in bones: sk.add_bone(b.name)
	for i in bones.size():
		var b = bones[i]
		sk.set_bone_parent(i, b.parent)
		var lp: Vector3 = b.pos - (bones[b.parent].pos if b.parent >= 0 else Vector3.ZERO)
		sk.set_bone_rest(i, Transform3D(Basis(), lp))
	sk.reset_bone_poses()
	var skin = Skin.new()
	for i in bones.size(): skin.add_named_bind(bones[i].name, Transform3D(Basis(), -bones[i].pos))
	var arr = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_COLOR] = C
	arr[Mesh.ARRAY_TEX_UV] = U
	arr[Mesh.ARRAY_TEX_UV2] = U2
	arr[Mesh.ARRAY_BONES] = BI
	arr[Mesh.ARRAY_WEIGHTS] = BW
	arr[Mesh.ARRAY_INDEX] = IDX
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var bb = mesh.get_aabb()
	mesh.custom_aabb = bb.grow(maxf(bb.size.x, maxf(bb.size.y, bb.size.z)) * 0.35)
	var mi = MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = mesh
	mi.skin = skin
	sk.add_child(mi)
	mi.owner = root
	mi.skeleton = NodePath("..")
	var ap = AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	ap.owner = root
	var lib = AnimationLibrary.new()
	_bake(lib)
	ap.add_animation_library("", lib)
	meta["height"] = bb.end.y
	meta["length"] = bb.size.z
	meta["width"] = bb.size.x
	meta["tris"] = IDX.size() / 3
	return root


## Top surface height above a point (for mount seats).
func top_at(x: float, z: float, rad := 0.12) -> float:
	var best = 0.0
	for v in V:
		if absf(v.x - x) < rad and absf(v.z - z) < rad: best = maxf(best, v.y)
	return best
