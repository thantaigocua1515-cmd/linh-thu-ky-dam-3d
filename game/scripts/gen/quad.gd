class_name GenQuad
## Quadruped template: skeleton, body/neck/legs/paws, and IK foot-planted locomotion anims.

const SIDES := [["_L", 1.0], ["_R", -1.0]]


## P keys: H (shoulder/hip height), L (pelvis->chest), br Vector2 body radius, wx leg x offset, leg (thigh radius),
## col, belly, sock, paw (colors), hoof bool, neck Vector3 (head offset from chest), nr neck radius, mat
static func build(k: GenKit, P: Dictionary) -> void:
	var H: float = P.H
	var L: float = P.L
	var br: Vector2 = P.br
	var wx: float = P.get("wx", br.x * 0.62)
	var zp = L * 0.5
	var zc = -L * 0.5
	var fr: float = P.get("fr", H * 0.06)
	k.bone("root", Vector3.ZERO)
	k.bone("pelvis", Vector3(0, H, zp), "root")
	k.bone("spine", Vector3(0, H * 1.02, 0), "pelvis")
	k.bone("chest", Vector3(0, H * 1.03, zc), "spine")
	var nk: Vector3 = P.neck
	k.bone("neck", Vector3(0, H * 1.03 + br.y * 0.35, zc - br.y * 0.35), "chest")
	k.bone("head", Vector3(0, H * 1.03, zc) + nk, "neck")
	var kn: float = P.get("knee", 1.0)
	for sd in SIDES:
		var s: String = sd[0]
		var x: float = wx * sd[1]
		k.bone("hip" + s, Vector3(x, H * 0.97, zp + br.y * 0.1), "pelvis")
		k.bone("knee" + s, Vector3(x, H * 0.56, zp - H * 0.15 * kn), "hip" + s)
		k.bone("hock" + s, Vector3(x, H * 0.27, zp + H * 0.11 * kn), "knee" + s)
		k.bone("hfoot" + s, Vector3(x, fr, zp + H * 0.02), "hock" + s, Vector3(x, fr * 0.6, zp - H * 0.12))
		k.bone("sh" + s, Vector3(x, H * 0.95, zc + br.y * 0.15), "chest")
		k.bone("elbow" + s, Vector3(x, H * 0.58, zc + H * 0.1 * kn), "sh" + s)
		k.bone("wrist" + s, Vector3(x, H * 0.2, zc + H * 0.04), "elbow" + s)
		k.bone("ffoot" + s, Vector3(x, fr, zc - H * 0.0), "wrist" + s, Vector3(x, fr * 0.6, zc - H * 0.13))
	P["zp"] = zp; P["zc"] = zc; P["fr"] = fr; P["wx"] = wx


static func body(k: GenKit, P: Dictionary, colfn = null) -> void:
	var H: float = P.H
	var br: Vector2 = P.br
	var zp: float = P.zp
	var zc: float = P.zc
	var c0: Color = P.col
	var cb: Color = P.belly
	var cf = colfn if colfn != null else func(t, a, p):
		return c0.lerp(cb, smoothstep(-0.25, -0.75, sin(a)))
	var cs: Array = P.get("body_shape", [Vector3(1.0, 0.82, 0.85), Vector3(1.0, 1.0, 1.0), Vector3(0.0, 0.88, 0.9), Vector3(1.0, 1.12, 1.14), Vector3(1.0, 0.8, 0.95)])
	var pts = [Vector3(0, H * 1.02, zp + br.y * 0.95), Vector3(0, H * 1.0, zp), Vector3(0, H * 0.98, 0), Vector3(0, H * 1.0 - br.y * 0.1, zc), Vector3(0, H * 1.03, zc - br.y * 0.75)]
	var rads = []
	for i in 5: rads.append(Vector2(br.x * cs[i].y, br.y * cs[i].z))
	k.loft(pts, rads, {"rings": 26, "seg": 22, "col": cf, "mat": P.get("mat", GenKit.FUR), "bones": ["pelvis", "spine", "chest"], "cap0": 0.9, "cap1": 0.6})


static func neck(k: GenKit, P: Dictionary, r0: float, r1: float, colfn) -> void:
	var a = k.bp("neck") + Vector3(0, -P.br.y * 0.25, P.br.y * 0.3)
	var b = k.bp("head")
	var m = a.lerp(b, 0.5) + Vector3(0, 0, -0.02)
	k.loft([a, m, b], [r0, (r0 + r1) * 0.5, r1], {"rings": 12, "seg": 18, "col": colfn, "mat": P.get("mat", GenKit.FUR), "bones": ["chest", "neck", "head"], "up": Vector3.FORWARD, "cap0": 0.5, "cap1": 0.8})


static func legs(k: GenKit, P: Dictionary, legfn, pawfn) -> void:
	var lr: float = P.leg
	for sd in GenQuad.SIDES:
		var s: String = sd[0]
		var hb = ["pelvis", "hip" + s, "knee" + s, "hock" + s, "hfoot" + s]
		var hip = k.bp("hip" + s)
		k.loft([hip + Vector3(0, lr * 0.9, -lr * 0.1), hip, k.bp("knee" + s), k.bp("hock" + s), k.bp("hfoot" + s) + Vector3(0, P.fr * 0.4, 0)],
			[Vector2(lr * 0.95, lr * 1.25), Vector2(lr * 0.95, lr * 1.3), Vector2(lr * 0.62, lr * 0.75), Vector2(lr * 0.36, lr * 0.42), Vector2(lr * 0.4, lr * 0.45)],
			{"rings": 22, "seg": 14, "col": legfn, "mat": P.get("mat", GenKit.FUR), "bones": hb, "up": Vector3.FORWARD, "cap0": 0.8, "cap1": 0.5})
		var fb = ["chest", "sh" + s, "elbow" + s, "wrist" + s, "ffoot" + s]
		var sh = k.bp("sh" + s)
		k.loft([sh + Vector3(0, lr * 0.9, 0), sh, k.bp("elbow" + s), k.bp("wrist" + s), k.bp("ffoot" + s) + Vector3(0, P.fr * 0.4, 0)],
			[Vector2(lr * 0.85, lr * 1.1), Vector2(lr * 0.8, lr * 1.0), Vector2(lr * 0.52, lr * 0.6), Vector2(lr * 0.36, lr * 0.4), Vector2(lr * 0.4, lr * 0.44)],
			{"rings": 22, "seg": 14, "col": legfn, "mat": P.get("mat", GenKit.FUR), "bones": fb, "up": Vector3.FORWARD, "cap0": 0.8, "cap1": 0.5})
		for f in [["hfoot" + s, "hock" + s], ["ffoot" + s, "wrist" + s]]:
			paw(k, P, k.bp(f[0]), [f[1], f[0]], pawfn)


static func paw(k: GenKit, P: Dictionary, at: Vector3, bl: Array, pawfn) -> void:
	var lr: float = P.leg
	if P.get("hoof", false):
		k.loft([at + Vector3(0, P.fr * 0.9, 0.0), at + Vector3(0, -P.fr * 0.6, -lr * 0.12)], [Vector2(lr * 0.45, lr * 0.5), Vector2(lr * 0.58, lr * 0.66)],
			{"rings": 4, "seg": 14, "col": pawfn, "mat": GenKit.HORN, "bones": bl, "up": Vector3.FORWARD, "cap0": 0.3, "cap1": 0.15})
		return
	k.blob(at + Vector3(0, -P.fr * 0.15, -lr * 0.18), Vector3(lr * 0.56, P.fr * 0.95, lr * 0.75), {"col": pawfn, "bones": bl, "rings": 8, "seg": 14})
	for i in 3:
		var x = (i - 1) * lr * 0.3
		k.blob(at + Vector3(x, -P.fr * 0.3, -lr * 0.78), Vector3(lr * 0.2, P.fr * 0.6, lr * 0.24), {"col": pawfn, "bones": bl, "rings": 6, "seg": 10, "ol": 0.6})


# ---------------------------------------------------------------- locomotion
static func _r2(v: Vector2, th: float) -> Vector2:
	# v = (z, y); rotation about +X by th
	return Vector2(v.y * sin(th) + v.x * cos(th), v.y * cos(th) - v.x * sin(th))


static func _ang(v: Vector2) -> float:
	return atan2(v.x, -v.y)


## 2-bone IK in the sagittal plane. Returns [upper global pitch, lower global pitch] (rotation about X relative to rest).
static func _ik(hip: Vector2, tgt: Vector2, a: float, b: float, ru: Vector2, rl: Vector2, knee_fwd: bool) -> Array:
	var d = tgt - hip
	var dist = clampf(d.length(), absf(a - b) + 1e-3, (a + b) * 0.999)
	var dn = d.normalized()
	var ca = clampf((a * a + dist * dist - b * b) / (2.0 * a * dist), -1.0, 1.0)
	var al = acos(ca)
	var base = _ang(dn)
	var u1 = base + al
	var u2 = base - al
	var k1 = hip + Vector2(sin(u1), -cos(u1)) * a
	var k2 = hip + Vector2(sin(u2), -cos(u2)) * a
	var kk = k1 if ((k1.x < k2.x) == knee_fwd) else k2
	var ga = -(_ang(kk - hip) - _ang(ru))
	var gb = -(_ang(hip + dn * dist - kk) - _ang(rl))
	return [ga, gb]


static func _zy(v: Vector3) -> Vector2:
	return Vector2(v.z, v.y)


## Solve one leg chain [b0,b1,b2,b3]: b0 upper, b1 lower, b2 metapodial, b3 foot. foot target in model zy space.
static func leg_ik(k: GenKit, P: GenKit.Pose, ch: Array, parent_pitch: float, root_zy: Vector2, root_rest: Vector2, foot: Vector2, meta_extra: float, toe: float, knee_fwd: bool, pitch_off := 0.0) -> void:
	var p0 = _zy(k.bp(ch[0]))
	var p1 = _zy(k.bp(ch[1]))
	var p2 = _zy(k.bp(ch[2]))
	var p3 = _zy(k.bp(ch[3]))
	var hip = root_zy + _r2(p0 - root_rest, parent_pitch)
	var mrest = p3 - p2
	var gm = meta_extra
	var mv = _r2(mrest, gm)
	var tgt = foot - mv
	var r = _ik(hip, tgt, (p1 - p0).length(), (p2 - p1).length(), p1 - p0, p2 - p1, knee_fwd)
	P.rx(ch[0], r[0] - parent_pitch + pitch_off)
	P.rx(ch[1], r[1] - r[0])
	P.rx(ch[2], gm - r[1])
	P.rx(ch[3], toe - gm)


## Body state -> leg solve. st: {bob, pitch, spine, chest, lunge(z), feet: {name: [dz, lift, meta, toe]}}
static func pose_body(k: GenKit, P: GenKit.Pose, st: Dictionary) -> void:
	var pel = _zy(k.bp("pelvis"))
	var pel_g = pel + Vector2(st.get("dz", 0.0), st.get("bob", 0.0))
	var pp: float = st.get("pitch", 0.0)
	var sp: float = st.get("spine", 0.0)
	var cp: float = st.get("chest", 0.0)
	P.move("pelvis", Vector3(0, st.get("bob", 0.0), st.get("dz", 0.0)))
	P.rx("pelvis", pp)
	P.rx("spine", sp)
	P.rx("chest", cp)
	if st.has("roll"): P.rz("pelvis", st.roll)
	if st.has("yaw"): P.ry("pelvis", st.yaw)
	var spn = _zy(k.bp("spine"))
	var chs = _zy(k.bp("chest"))
	var spn_g = pel_g + _r2(spn - pel, pp)
	var chs_g = spn_g + _r2(chs - spn, pp + sp)
	var feet: Dictionary = st.get("feet", {})
	for sd in GenQuad.SIDES:
		var s: String = sd[0]
		var fh = feet.get("h" + s, [0.0, 0.0, 0.0, 0.0])
		var ff = feet.get("f" + s, [0.0, 0.0, 0.0, 0.0])
		var hf = _zy(k.bp("hfoot" + s)) + Vector2(fh[0], fh[1])
		var fF = _zy(k.bp("ffoot" + s)) + Vector2(ff[0], ff[1])
		leg_ik(k, P, ["hip" + s, "knee" + s, "hock" + s, "hfoot" + s], pp, pel_g, pel, hf, fh[2], fh[3], true)
		leg_ik(k, P, ["sh" + s, "elbow" + s, "wrist" + s, "ffoot" + s], pp + sp + cp, chs_g, chs, fF, ff[2], ff[3], false)


## Foot cycle: u phase 0..1, duty stance fraction, stride S, lift height. Returns [dz, lift, meta, toe]
static func cycle(u: float, duty: float, S: float, lift: float, hind: bool) -> Array:
	u = fposmod(u, 1.0)
	if u < duty:
		var f = u / duty
		return [-S * 0.5 + S * f, 0.0, (0.15 if hind else -0.1) * (f - 0.5), 0.0]
	var s = (u - duty) / (1.0 - duty)
	var e = s * s * (3.0 - 2.0 * s)
	var arc = sin(PI * s)
	var lf = lift * arc
	if hind: return [S * 0.5 - S * e, lf, 0.55 * arc, 0.4 * arc]
	return [S * 0.5 - S * e, lf, 0.9 * arc, 1.3 * arc]


static func tails(k: GenKit) -> Array:
	var out = []
	for b in k.bones:
		if b.name.begins_with("tail"): out.append(b.name)
	return out


static func sway_tails(k: GenKit, P: GenKit.Pose, t: float, amp: float, lift := 0.0, speed := 1.0) -> void:
	for n in tails(k):
		var d = int(n.substr(n.length() - 1)) if n.substr(n.length() - 1).is_valid_int() else 1
		var g = float(hash(n.substr(0, n.length() - 1)) % 7) * 0.13
		P.ry(n, amp * sin(TAU * (t * speed - d * 0.11 + g)))
		P.rx(n, lift * sin(TAU * (t * speed * 2.0 - d * 0.1 + g)))


static func anims(k: GenKit, P: Dictionary) -> void:
	var H: float = P.H
	var S: float = P.get("stride", H * 0.55)
	var hx: Callable = P.get("head_anim", func(_t, _P, _kind): pass)
	k.anim("idle", 2.4, func(t: float, Q: GenKit.Pose):
		var b = sin(TAU * t)
		pose_body(k, Q, {"bob": -0.012 * H * (0.5 + 0.5 * b), "chest": 0.01 * b})
		Q.rx("neck", 0.04 * b); Q.ry("head", 0.18 * sin(TAU * t) * sin(PI * t)); Q.rx("head", -0.05 * sin(TAU * t * 2.0))
		sway_tails(k, Q, t, 0.16, 0.05)
		hx.call(t, Q, "idle"))
	for g in [["walk", 1.1, 0.62, 1.0, [0.0, 0.5, 0.25, 0.75], 0.016], ["run", 0.62, 0.4, 1.55, [0.0, 0.5, 0.5, 0.0], 0.05]]:
		var nm: String = g[0]
		var duty: float = g[2]
		var sm: float = g[3]
		var ph: Array = g[4]
		var bobA: float = g[5]
		k.anim(nm, g[1], func(t: float, Q: GenKit.Pose):
			var feet = {}
			feet["h_L"] = cycle(t + ph[0], duty, S * sm, H * 0.14 * sm, true)
			feet["h_R"] = cycle(t + ph[1], duty, S * sm, H * 0.14 * sm, true)
			feet["f_L"] = cycle(t + ph[2], duty, S * sm, H * 0.16 * sm, false)
			feet["f_R"] = cycle(t + ph[3], duty, S * sm, H * 0.16 * sm, false)
			var b2 = cos(TAU * t * 2.0)
			pose_body(k, Q, {"bob": -bobA * H * (0.5 + 0.5 * b2) - (0.03 * H if nm == "run" else 0.0), "pitch": 0.03 * sin(TAU * t * 2.0) * sm, "chest": -0.02 * sin(TAU * t * 2.0), "yaw": 0.03 * sin(TAU * t), "feet": feet})
			Q.rx("neck", 0.05 * b2 * sm); Q.rx("head", -0.04 * b2 * sm)
			sway_tails(k, Q, t * 2.0, 0.12 * sm, 0.08)
			hx.call(t, Q, nm))
	k.anim("attack", 0.75, func(t: float, Q: GenKit.Pose):
		var wind = smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(0.3, 0.45, t))
		var hit = smoothstep(0.3, 0.45, t) * (1.0 - smoothstep(0.55, 1.0, t))
		var dz = wind * H * 0.12 - hit * H * 0.28
		var feet = {"f_L": [hit * -H * 0.25, hit * H * 0.22, hit * 0.4, hit * 0.8], "f_R": [hit * -H * 0.2, hit * H * 0.12, hit * 0.3, hit * 0.6]}
		feet["h_L"] = [0.0, 0.0, 0.0, 0.0]; feet["h_R"] = [0.0, 0.0, 0.0, 0.0]
		pose_body(k, Q, {"dz": dz, "bob": -wind * H * 0.08 + hit * H * 0.04, "pitch": -hit * 0.1 + wind * 0.06, "chest": -hit * 0.08, "feet": feet})
		Q.rx("neck", wind * 0.2 - hit * 0.35); Q.rx("head", -wind * 0.1 + hit * 0.25)
		sway_tails(k, Q, t, 0.1, 0.3 * wind)
		hx.call(t, Q, "attack"), false)
	k.anim("cast", 1.0, func(t: float, Q: GenKit.Pose):
		var up = smoothstep(0.0, 0.45, t) * (1.0 - smoothstep(0.7, 1.0, t))
		pose_body(k, Q, {"pitch": -up * 0.22, "bob": up * H * 0.05, "dz": up * H * 0.08, "feet": {"f_L": [0.0, up * H * 0.3, up * 0.5, up * 0.9], "f_R": [0.0, up * H * 0.3, up * 0.5, up * 0.9]}})
		Q.rx("neck", -up * 0.3); Q.rx("head", -up * 0.15)
		sway_tails(k, Q, t, 0.05, -0.5 * up)
		hx.call(t, Q, "cast"), false)
	k.anim("hurt", 0.4, func(t: float, Q: GenKit.Pose):
		var h = sin(PI * minf(1.0, t * 1.4))
		pose_body(k, Q, {"dz": h * H * 0.12, "bob": -h * H * 0.05, "pitch": h * 0.08, "roll": h * 0.06})
		Q.rx("neck", h * 0.25); Q.rz("head", h * 0.2)
		hx.call(t, Q, "hurt"), false)
	k.anim("die", 1.2, func(t: float, Q: GenKit.Pose):
		var f = smoothstep(0.0, 0.8, t)
		Q.rz("root", f * 1.45)
		Q.move("root", Vector3(0, P.br.x * 0.9 * f, 0))
		pose_body(k, Q, {"bob": -f * H * 0.15})
		for sd in GenQuad.SIDES:
			Q.rx("hip" + sd[0], f * 0.4); Q.rx("sh" + sd[0], -f * 0.3)
		Q.rx("neck", f * 0.3)
		hx.call(t, Q, "die"), false)
