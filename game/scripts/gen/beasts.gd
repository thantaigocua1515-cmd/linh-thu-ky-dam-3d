class_name GenBeasts
## Species definitions for code-built creatures.

static func make(id: String) -> Node3D:
	var k = GenKit.new(id)
	match id:
		"linhho": linhho(k)
		"hoakylan": hoakylan(k)
		"loiung": loiung(k)
		"thuymang": thuymang(k)
		_: return null
	var n = k.build()
	n.set_meta("gen", k.meta)
	return n


static func two(a: Color, b: Color, lo := -0.25, hi := -0.75) -> Callable:
	return func(t, ang, p): return a.lerp(b, smoothstep(lo, hi, sin(ang)))


## Generic mammal head. hp: skull Vector3 radii, snout len/radius, ears [len, width, tilt], eye, nose colors.
static func head(k: GenKit, hp: Dictionary) -> void:
	var c = k.bp("head")
	var sk: Vector3 = hp.skull
	var cf: Callable = hp.col
	var bl = ["head"]
	k.blob(c + Vector3(0, sk.y * 0.15, 0), sk, {"col": cf, "bones": bl, "rings": 14, "seg": 22})
	# cheeks
	if hp.get("cheek", 0.0) > 0.0:
		for s in [1.0, -1.0]:
			k.spike(c + Vector3(s * sk.x * 0.7, -sk.y * 0.25, sk.z * 0.1), Vector3(s, -0.5, 0.35), hp.cheek, Vector2(sk.y * 0.35, sk.y * 0.22), {"col": hp.get("cheek_col", hp.col), "bones": bl, "bend": Vector3(0, -0.02, 0.03)})
	# snout
	var sl: float = hp.snout_len
	var sr: Vector2 = hp.snout_r
	var s0 = c + Vector3(0, -sk.y * 0.2, -sk.z * 0.45)
	var s1 = c + Vector3(0, -sk.y * 0.32 + hp.get("snout_drop", 0.0), -sk.z * 0.6 - sl)
	k.loft([s0, s0.lerp(s1, 0.55) + Vector3(0, sr.y * 0.15, 0), s1], [sr * 1.35, sr * 1.05, sr * 0.72],
		{"rings": 12, "seg": 18, "col": hp.get("snout_col", cf), "bones": bl, "cap0": 0.6, "cap1": 0.7})
	k.blob(s1 + Vector3(0, sr.y * 0.35, -sr.y * 0.45), Vector3(sr.x * 0.45, sr.y * 0.33, sr.y * 0.3), {"col": hp.get("nose", Color(0.08, 0.06, 0.08)), "mat": GenKit.SKIN, "bones": bl, "rings": 6, "seg": 10, "ol": 0.5})
	# jaw
	k.loft([s0 + Vector3(0, -sr.y * 0.7, 0.03), s1 + Vector3(0, -sr.y * 0.75, sr.y * 0.4)], [sr * Vector2(1.0, 0.5), sr * Vector2(0.55, 0.35)],
		{"rings": 6, "seg": 14, "col": hp.get("jaw_col", hp.get("snout_col", cf)), "bones": bl, "cap0": 0.5, "cap1": 0.8})
	# eyes
	var er: float = hp.eye_r
	for s in [1.0, -1.0]:
		var ep = c + Vector3(s * sk.x * hp.get("eye_x", 0.55), sk.y * hp.get("eye_y", 0.12), -sk.z * 0.78)
		var gz = Vector3(s * hp.get("eye_side", 0.55), 0.05, -1.0).normalized()
		k.blob(ep - gz * er * 0.15 + Vector3(0, er * 0.55, 0), Vector3(er * 1.25, er * 0.35, er * 0.8), {"col": hp.get("brow", cf.call(0.5, PI * 0.5, ep)), "bones": bl, "axis": gz, "rings": 6, "seg": 12, "ol": 0.4})
		k.eye(ep, Vector3(er, er * 1.05, er * 0.7), gz, hp.iris, bl, hp.get("slit", false))
	# ears
	if hp.has("ears"):
		var e: Array = hp.ears
		for s in [1.0, -1.0]:
			var b = c + Vector3(s * sk.x * 0.55, sk.y * 0.8, sk.z * 0.2)
			var d = Vector3(s * e[2], 1.0, 0.15).normalized()
			k.spike(b, d, e[0], Vector2(e[1], e[1] * 0.45), {"col": hp.get("ear_col", cf), "bones": ["head", "ear" + ("_L" if s > 0 else "_R")], "bend": Vector3(s * 0.01, 0, 0.03), "w": 0.8, "seg": 12, "rings": 9})
			k.spike(b + Vector3(0, 0, -e[1] * 0.18) + d * e[0] * 0.08, d, e[0] * 0.78, Vector2(e[1] * 0.62, e[1] * 0.2), {"col": hp.get("ear_in", Color(1, 0.75, 0.8)), "mat": GenKit.SKIN, "bones": ["head", "ear" + ("_L" if s > 0 else "_R")], "bend": Vector3(s * 0.01, 0, 0.02), "w": 0.8, "seg": 10, "rings": 8, "ol": 0.0})


static func ear_bones(k: GenKit, sk: Vector3, len: float) -> void:
	var c = k.bp("head")
	for s in [1.0, -1.0]:
		k.bone("ear" + ("_L" if s > 0 else "_R"), c + Vector3(s * sk.x * 0.55, sk.y * 0.8, sk.z * 0.2), "head", c + Vector3(s * sk.x * 0.8, sk.y * 0.8 + len, sk.z * 0.25))


## Tail chain of n bones from pelvis along pts; returns bone names.
static func tail_chain(k: GenKit, tag: String, pts: Array) -> Array:
	var out = []
	var par = "pelvis"
	for i in pts.size():
		var n = "tail%s%d" % [tag, i + 1]
		k.bone(n, pts[i], par)
		out.append(n)
		par = n
	return out


static func linhho(k: GenKit) -> void:
	var fur = GenKit.col("#7fdcff")
	var deep = GenKit.col("#3a8fd6")
	var white = GenKit.col("#f2fbff")
	var P = {"H": 0.5, "L": 0.4, "br": Vector2(0.16, 0.18), "leg": 0.072, "col": fur, "belly": white, "neck": Vector3(0, 0.3, -0.2), "stride": 0.3}
	GenQuad.build(k, P)
	var sk = Vector3(0.17, 0.15, 0.16)
	ear_bones(k, sk, 0.2)
	var zp: float = P.zp
	var tails = []
	for i in 3:
		var sx = (i - 1) * 0.11
		tails.append(tail_chain(k, str(i), [Vector3(sx, 0.56, zp + 0.18), Vector3(sx * 2.2, 0.62, zp + 0.38), Vector3(sx * 3.6, 0.78, zp + 0.55), Vector3(sx * 4.6, 0.98, zp + 0.62)]))
	var body = func(t, a, p):
		var c: Color = fur.lerp(white, smoothstep(-0.2, -0.7, sin(a)))
		return c.lerp(deep, smoothstep(0.75, 0.98, sin(a)) * 0.6)
	GenQuad.body(k, P, body)
	var ch = k.bp("chest")
	k.blob(ch + Vector3(0, 0.03, -0.12), Vector3(0.13, 0.15, 0.11), {"col": white, "bones": ["chest", "neck"], "axis": Vector3(0, -0.5, -1), "mod": func(t, a): return 1.0 + 0.1 * sin(a * 6.0) * smoothstep(0.4, 1.0, t)})
	GenQuad.neck(k, P, 0.11, 0.1, two(fur, white, -0.2, -0.6))
	var legc = func(t, a, p): return fur.lerp(deep, smoothstep(0.35, 0.75, 1.0 - p.y / 0.5) * 0.85)
	GenQuad.legs(k, P, legc, func(t, a, p): return deep.darkened(0.15))
	head(k, {"skull": sk, "col": two(fur, white, -0.35, -0.85), "snout_len": 0.13, "snout_r": Vector2(0.065, 0.055), "snout_col": two(fur, white, 0.1, -0.5), "jaw_col": white,
		"eye_r": 0.034, "iris": GenKit.col("#ffd34a"), "slit": true, "ears": [0.2, 0.075, 0.25], "ear_col": two(fur, deep, 0.2, 0.9), "ear_in": GenKit.col("#ffd0e8"), "cheek": 0.07, "cheek_col": white, "nose": GenKit.col("#20283a")})
	# forehead mark
	var hc = k.bp("head")
	k.spike(hc + Vector3(0, 0.08, -0.13), Vector3(0, 1, -0.5), 0.07, Vector2(0.018, 0.008), {"col": GenKit.col("#c8f6ff"), "emit": 1.2, "bones": ["head"], "ol": 0.0})
	# tails: plush, glowing tips
	for tb in tails:
		var pts = [k.bp("pelvis") + Vector3(0, 0.03, 0.12)]
		for b in tb: pts.append(k.bp(b))
		var tip: Vector3 = pts[pts.size() - 1]
		var dir: Vector3 = (tip - pts[pts.size() - 2]).normalized()
		pts.append(tip + dir * 0.14)
		var tc = func(t, a, p): return [fur.lerp(white, smoothstep(0.6, 0.85, t)), smoothstep(0.8, 1.0, t) * 0.8]
		k.loft(pts, [0.035, 0.06, 0.08, 0.085, 0.07, 0.015], {"rings": 26, "seg": 16, "col": tc, "bones": tb + ["pelvis"], "cap1": 0.5, "up": Vector3.FORWARD,
			"mod": func(t, a): return 1.0 + 0.12 * sin(a * 7.0 + t * 30.0) * smoothstep(0.1, 0.4, t)})
	k.meta["seat"] = [0.0, k.top_at(0.0, 0.0) , 0.0]
	k.meta["seat_bone"] = "spine"
	GenQuad.anims(k, P)


static func hoakylan(k: GenKit) -> void:
	var red = GenKit.col("#e8442a")
	var dark = GenKit.col("#7a1a14")
	var gold = GenKit.col("#ffc24a")
	var cream = GenKit.col("#ffe2b0")
	var P = {"H": 0.95, "L": 0.62, "br": Vector2(0.24, 0.28), "leg": 0.085, "col": red, "belly": cream, "neck": Vector3(0, 0.55, -0.32), "stride": 0.55, "hoof": true, "mat": GenKit.SCALE,
		"body_shape": [Vector3(1, 0.8, 0.8), Vector3(1, 1.0, 1.0), Vector3(0, 0.85, 0.9), Vector3(1, 1.15, 1.12), Vector3(1, 0.85, 0.95)]}
	GenQuad.build(k, P)
	var sk = Vector3(0.15, 0.14, 0.2)
	ear_bones(k, sk, 0.12)
	var zp: float = P.zp
	var tb = tail_chain(k, "", [Vector3(0, 1.0, zp + 0.3), Vector3(0, 0.85, zp + 0.55), Vector3(0, 0.62, zp + 0.72), Vector3(0, 0.5, zp + 0.9)])
	var bodyc = func(t, a, p):
		var c: Color = red.lerp(cream, smoothstep(-0.3, -0.75, sin(a)))
		return c.lerp(dark, smoothstep(0.7, 1.0, sin(a)) * 0.5)
	GenQuad.body(k, P, bodyc)
	k.meta["seat"] = [0.0, k.top_at(0.0, 0.0), 0.0]
	GenQuad.neck(k, P, 0.17, 0.12, func(t, a, p): return red.lerp(cream, smoothstep(-0.2, -0.7, sin(a))))
	var legc = func(t, a, p): return red.lerp(dark, smoothstep(0.45, 0.75, 1.0 - p.y / 0.95))
	GenQuad.legs(k, P, legc, func(t, a, p): return GenKit.col("#3a2418"))
	# fetlock flame tufts
	for s0 in ["_L", "_R"]:
		for b in ["hock" + s0, "wrist" + s0]:
			var bpos = k.bp(b)
			for j in 3:
				k.spike(bpos + Vector3((j - 1) * 0.03, -0.02, 0.05), Vector3((j - 1) * 0.3, 0.2, 1.0), 0.16, 0.03, {"col": gold, "emit": 1.0, "mat": GenKit.FLAME, "bones": [b], "bend": Vector3(0, 0.06, 0), "ol": 0.0})
	head(k, {"skull": sk, "col": func(t, a, p): return red.lerp(cream, smoothstep(-0.4, -0.85, sin(a))), "snout_len": 0.2, "snout_r": Vector2(0.075, 0.07), "snout_col": func(t, a, p): return red.lerp(cream, smoothstep(0.1, -0.5, sin(a))),
		"eye_r": 0.036, "iris": GenKit.col("#ffcf3a"), "slit": true, "ears": [0.12, 0.06, 0.9], "ear_col": func(t, a, p): return red, "ear_in": gold, "nose": dark, "eye_side": 0.8, "eye_x": 0.6})
	var hc = k.bp("head")
	# antlers
	for s0 in [1.0, -1.0]:
		var b = hc + Vector3(s0 * 0.07, 0.14, 0.02)
		k.loft([b, b + Vector3(s0 * 0.05, 0.14, 0.06), b + Vector3(s0 * 0.07, 0.27, 0.14), b + Vector3(s0 * 0.05, 0.36, 0.26)], [0.028, 0.022, 0.016, 0.004], {"col": gold, "mat": GenKit.HORN, "emit": 0.25, "bones": ["head"], "cap1": 0.0, "seg": 10})
		k.spike(b + Vector3(s0 * 0.055, 0.17, 0.08), Vector3(s0 * 0.3, 0.5, -0.8), 0.12, 0.013, {"col": gold, "mat": GenKit.HORN, "emit": 0.25, "bones": ["head"]})
		# whiskers
		k.spike(hc + Vector3(s0 * 0.07, -0.08, -0.34), Vector3(s0, -0.3, 0.2), 0.22, 0.008, {"col": gold, "bones": ["head"], "bend": Vector3(0, -0.06, 0.08), "ol": 0.0})
	# flame mane along neck & back
	var mane = [[k.bp("head") + Vector3(0, 0.12, 0.12), "head"], [k.bp("neck").lerp(k.bp("head"), 0.6) + Vector3(0, 0.1, 0.06), "neck"], [k.bp("neck") + Vector3(0, 0.12, 0.02), "neck"], [k.bp("chest") + Vector3(0, 0.27, 0.05), "chest"], [k.bp("spine") + Vector3(0, 0.26, 0), "spine"]]
	for i in mane.size():
		var m = mane[i]
		for j in 3:
			k.spike(m[0] + Vector3((j - 1) * 0.04, 0, j * 0.03), Vector3((j - 1) * 0.35, 0.8, 0.9), 0.3 - i * 0.03, Vector2(0.035, 0.012), {"col": func(t, a, p): return [gold.lerp(GenKit.col("#ff6a1a"), t).lerp(red, 0.3), 0.15 + t * 0.35], "mat": GenKit.FLAME, "bones": [m[1]], "bend": Vector3(0, 0.04, 0.12), "ol": 0.25})
	# tail: flame plume
	var pts = [k.bp("pelvis") + Vector3(0, 0.05, 0.2)]
	for b in tb: pts.append(k.bp(b))
	k.loft(pts, [0.07, 0.06, 0.05, 0.04, 0.03], {"col": red, "mat": GenKit.SCALE, "bones": tb + ["pelvis"], "rings": 18, "seg": 12})
	var tip = k.bp(tb[3])
	for j in 5:
		var a0 = (j - 2) * 0.4
		k.spike(tip + Vector3(sin(a0) * 0.03, 0, 0), Vector3(sin(a0) * 0.4, 0.3 + cos(a0) * 0.3, 1.0), 0.32, 0.05, {"col": func(t, a, p): return [gold.lerp(GenKit.col("#ff5a1a"), t), 0.2 + t * 0.4], "mat": GenKit.FLAME, "bones": [tb[3]], "bend": Vector3(0, 0.1, 0.05), "ol": 0.2})
	k.meta["seat_bone"] = "spine"
	GenQuad.anims(k, P)


static func loiung(k: GenKit) -> void:
	var pur = GenKit.col("#8a5ae8")
	var deep = GenKit.col("#3a2680")
	var light = GenKit.col("#e8dcff")
	var gold = GenKit.col("#ffd34a")
	var cy = GenKit.col("#9ff0ff")
	var H = 0.55
	k.bone("root", Vector3.ZERO)
	k.bone("pelvis", Vector3(0, H, 0.18), "root")
	k.bone("chest", Vector3(0, H + 0.12, -0.12), "pelvis")
	k.bone("neck", Vector3(0, H + 0.24, -0.26), "chest")
	k.bone("head", Vector3(0, H + 0.36, -0.32), "neck")
	k.bone("tail1", Vector3(0, H - 0.02, 0.38), "pelvis")
	k.bone("tail2", Vector3(0, H - 0.06, 0.62), "tail1")
	for sd in GenQuad.SIDES:
		var s: String = sd[0]
		var x: float = sd[1]
		k.bone("wing1" + s, Vector3(x * 0.14, H + 0.2, -0.1), "chest")
		k.bone("wing2" + s, Vector3(x * 0.5, H + 0.24, -0.04), "wing1" + s)
		k.bone("wing3" + s, Vector3(x * 0.86, H + 0.22, 0.04), "wing2" + s, Vector3(x * 1.2, H + 0.18, 0.16))
		k.bone("thigh" + s, Vector3(x * 0.08, H - 0.08, 0.12), "pelvis")
		k.bone("shin" + s, Vector3(x * 0.09, H - 0.28, 0.02), "thigh" + s)
		k.bone("foot" + s, Vector3(x * 0.09, 0.04, 0.08), "shin" + s, Vector3(x * 0.09, 0.0, -0.06))
	var bodyc = func(t, a, p):
		var c: Color = pur.lerp(light, smoothstep(-0.2, -0.8, sin(a)))
		return c.lerp(deep, smoothstep(0.6, 1.0, sin(a)) * 0.5)
	k.loft([Vector3(0, H - 0.02, 0.4), Vector3(0, H + 0.02, 0.2), Vector3(0, H + 0.12, -0.08), Vector3(0, H + 0.24, -0.24), Vector3(0, H + 0.34, -0.3)], [Vector2(0.09, 0.08), Vector2(0.17, 0.17), Vector2(0.2, 0.21), Vector2(0.12, 0.12), Vector2(0.1, 0.1)],
		{"rings": 24, "seg": 20, "col": bodyc, "mat": GenKit.FEATHER, "bones": ["pelvis", "chest", "neck", "head"], "up": Vector3.FORWARD})
	var hc = k.bp("head")
	k.blob(hc + Vector3(0, 0.02, 0), Vector3(0.11, 0.1, 0.12), {"col": bodyc, "mat": GenKit.FEATHER, "bones": ["head"], "rings": 12, "seg": 20})
	# hooked beak
	k.loft([hc + Vector3(0, 0.02, -0.08), hc + Vector3(0, 0.0, -0.17), hc + Vector3(0, -0.04, -0.23), hc + Vector3(0, -0.09, -0.22)], [Vector2(0.045, 0.045), Vector2(0.035, 0.035), Vector2(0.02, 0.02), Vector2(0.004, 0.004)], {"col": gold, "mat": GenKit.HORN, "bones": ["head"], "cap1": 0.0, "seg": 12})
	for s0 in [1.0, -1.0]:
		var ep = hc + Vector3(s0 * 0.075, 0.03, -0.06)
		var gz = Vector3(s0 * 0.75, 0.0, -0.7).normalized()
		k.blob(ep + Vector3(0, 0.03, 0.01), Vector3(0.04, 0.012, 0.03), {"col": deep, "bones": ["head"], "axis": gz, "rings": 6, "seg": 10})
		k.eye(ep, Vector3(0.028, 0.03, 0.02), gz, cy, ["head"])
		# crest
		for j in 3:
			k.spike(hc + Vector3(s0 * 0.03 * j / 2.0, 0.08, 0.04 + j * 0.03), Vector3(s0 * 0.2, 0.5, 1.0), 0.22 - j * 0.04, Vector2(0.025, 0.012), {"col": func(t, a, p): return [light.lerp(cy, t), t * 0.9], "mat": GenKit.FEATHER, "bones": ["head"], "bend": Vector3(0, 0.05, 0.03)})
	# wings: layered feather blades
	for sd in GenQuad.SIDES:
		var s: String = sd[0]
		var x: float = sd[1]
		var w1 = k.bp("wing1" + s)
		var w2 = k.bp("wing2" + s)
		var w3 = k.bp("wing3" + s)
		var tipp = Vector3(x * 1.2, H + 0.18, 0.16)
		k.loft([w1, w2, w3, tipp], [Vector2(0.05, 0.04), Vector2(0.06, 0.03), Vector2(0.04, 0.02), Vector2(0.01, 0.01)], {"col": pur, "mat": GenKit.FEATHER, "bones": ["chest", "wing1" + s, "wing2" + s, "wing3" + s], "up": Vector3.UP, "seg": 10, "rings": 16})
		for j in 9:
			var u = j / 8.0
			var base = w1.lerp(w2, minf(u * 2.0, 1.0)) if u < 0.5 else w2.lerp(w3, (u - 0.5) * 2.0)
			var bl = ["wing1" + s] if u < 0.35 else (["wing2" + s] if u < 0.7 else ["wing3" + s])
			var ln = lerpf(0.22, 0.42, u)
			k.spike(base + Vector3(0, -0.01, 0.02), Vector3(x * u * 0.5, -0.05, 1.0), ln, Vector2(0.06, 0.008), {"col": func(t, a, p): return [pur.lerp(cy if u > 0.6 else deep, t * 0.8), t * t * (0.9 if u > 0.6 else 0.0)], "mat": GenKit.FEATHER, "bones": bl, "bend": Vector3(x * 0.05 * u, 0, 0), "seg": 8, "w": 1.4, "up": Vector3.UP})
		for j in 5:
			var u = j / 4.0
			var base = w1.lerp(w3, u) + Vector3(0, 0.02, -0.02)
			k.spike(base, Vector3(x * 0.2, -0.02, 1.0), 0.16, Vector2(0.06, 0.012), {"col": light, "mat": GenKit.FEATHER, "bones": ["wing1" + s] if u < 0.4 else ["wing2" + s], "seg": 8, "w": 1.3, "up": Vector3.UP, "ol": 0.4})
		# legs + talons
		k.loft([k.bp("thigh" + s) + Vector3(0, 0.06, 0), k.bp("thigh" + s), k.bp("shin" + s), k.bp("foot" + s)], [0.075, 0.06, 0.025, 0.022], {"col": func(t, a, p): return light if t < 0.35 else gold, "mat": GenKit.SCALE, "bones": ["pelvis", "thigh" + s, "shin" + s, "foot" + s], "up": Vector3.FORWARD, "seg": 10})
		for j in 3:
			k.spike(k.bp("foot" + s), Vector3((j - 1) * 0.5, -0.2, -1.0), 0.09, 0.014, {"col": gold, "mat": GenKit.HORN, "bones": ["foot" + s], "bend": Vector3(0, -0.03, 0)})
	# tail fan
	for j in 7:
		var a0 = (j - 3) * 0.22
		k.spike(k.bp("tail1"), Vector3(sin(a0), -0.12, cos(a0)), 0.5 - absf(j - 3) * 0.05, Vector2(0.06, 0.01), {"col": func(t, a, p): return [pur.lerp(cy, smoothstep(0.5, 1.0, t)), smoothstep(0.6, 1.0, t)], "mat": GenKit.FEATHER, "bones": ["tail1", "tail2"], "seg": 8, "w": 1.4, "up": Vector3.UP})
	k.meta["seat"] = [0.0, H + 0.2, 0.05]
	k.meta["seat_bone"] = "chest"
	var flap = func(Q: GenKit.Pose, ph: float, amp: float):
		for sd in GenQuad.SIDES:
			var s: String = sd[0]
			var x: float = sd[1]
			var w = sin(TAU * ph)
			Q.rz("wing1" + s, x * (amp * w))
			Q.rz("wing2" + s, x * (amp * 0.6 * sin(TAU * ph - 0.6)))
			Q.rz("wing3" + s, x * (amp * 0.4 * sin(TAU * ph - 1.2)))
			Q.ry("wing1" + s, x * -0.15 * cos(TAU * ph))
	var tuck = func(Q: GenKit.Pose, f: float):
		for sd in GenQuad.SIDES:
			var s: String = sd[0]
			var x: float = sd[1]
			Q.ry("wing1" + s, x * -1.25 * f); Q.rz("wing1" + s, x * -0.35 * f)
			Q.ry("wing2" + s, x * 2.2 * f); Q.rz("wing2" + s, x * 0.2 * f)
			Q.ry("wing3" + s, x * -1.6 * f)
	var legs_hang = func(Q: GenKit.Pose, f: float):
		for s in ["_L", "_R"]:
			Q.rx("thigh" + s, -1.1 * f); Q.rx("shin" + s, -0.5 * f)
	k.anim("idle", 2.0, func(t: float, Q: GenKit.Pose):
		var b = sin(TAU * t)
		tuck.call(Q, 1.0)
		Q.move("pelvis", Vector3(0, -0.01 * b, 0)); Q.rx("neck", 0.05 * b); Q.ry("head", 0.3 * sin(TAU * t) * sin(PI * t)); Q.ry("tail1", 0.05 * b))
	for g in [["walk", 0.8, 0.04], ["run", 0.5, 0.06]]:
		k.anim(g[0], g[1], func(t: float, Q: GenKit.Pose):
			tuck.call(Q, 0.9)
			for sd in GenQuad.SIDES:
				var ph = t + (0.0 if sd[0] == "_L" else 0.5)
				var u = sin(TAU * ph)
				Q.rx("thigh" + sd[0], -0.45 * u); Q.rx("shin" + sd[0], 0.3 * maxf(0.0, -cos(TAU * ph)))
			Q.move("pelvis", Vector3(0, -g[2] * absf(cos(TAU * t)), 0)); Q.rz("pelvis", 0.06 * sin(TAU * t)); Q.rx("neck", 0.15 * sin(TAU * t * 2.0)))
	k.anim("fly", 0.7, func(t: float, Q: GenKit.Pose):
		flap.call(Q, t, 0.75)
		legs_hang.call(Q, 1.0)
		Q.rx("pelvis", -0.08); Q.move("pelvis", Vector3(0, 0.05 * sin(TAU * t + 2.0), 0)); Q.rx("tail1", 0.1 * sin(TAU * t)))
	k.anim("attack", 0.7, func(t: float, Q: GenKit.Pose):
		var wind = smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(0.3, 0.45, t))
		var hit = smoothstep(0.3, 0.45, t) * (1.0 - smoothstep(0.6, 1.0, t))
		flap.call(Q, 0.25 + wind * 0.0, 0.9 * wind - 0.5 * hit)
		Q.rx("pelvis", -0.3 * wind + 0.35 * hit); Q.move("pelvis", Vector3(0, 0.1 * wind, -0.2 * hit)); Q.rx("neck", 0.4 * hit); Q.rx("head", 0.2 * hit)
		for s in ["_L", "_R"]: Q.rx("thigh" + s, -1.1 * hit), false)
	k.anim("cast", 1.0, func(t: float, Q: GenKit.Pose):
		var up = smoothstep(0.0, 0.4, t) * (1.0 - smoothstep(0.7, 1.0, t))
		flap.call(Q, 0.25, 0.9 * up)
		Q.rx("pelvis", -0.35 * up); Q.rx("neck", -0.3 * up); Q.rx("head", -0.2 * up), false)
	k.anim("hurt", 0.4, func(t: float, Q: GenKit.Pose):
		var h = sin(PI * minf(1.0, t * 1.4))
		tuck.call(Q, 1.0 - h * 0.6)
		Q.move("pelvis", Vector3(0, 0, 0.1 * h)); Q.rx("pelvis", 0.15 * h); Q.rz("head", 0.3 * h), false)
	k.anim("die", 1.2, func(t: float, Q: GenKit.Pose):
		var f = smoothstep(0.0, 0.8, t)
		tuck.call(Q, 1.0 - f * 0.5)
		Q.rz("root", f * 1.4); Q.move("root", Vector3(0, 0.15 * f, 0)); Q.move("pelvis", Vector3(0, -0.5 * f, 0)); Q.rx("neck", 0.5 * f), false)


static func thuymang(k: GenKit) -> void:
	var blue = GenKit.col("#2f8fe0")
	var deep = GenKit.col("#123c7a")
	var pale = GenKit.col("#c8f0ff")
	var fin = GenKit.col("#6fe8ff")
	var n = 12
	var len = 2.6
	k.bone("root", Vector3.ZERO)
	var chain = []
	var par = "root"
	var pts = []
	for i in n:
		var z = -0.5 + i * len / (n - 1)
		var y = 0.2 + 0.32 * exp(-pow((i - 0.0) / 2.2, 2.0)) * 1.6
		var nm = "head" if i == 0 else "seg%d" % i
		if i == 0: y = 0.75
		elif i == 1: y = 0.55
		pts.append(Vector3(0, y, z))
	# bones from tail to head so head is a child chain end? keep pelvis-like root at mid
	for i in n:
		var nm = "s%d" % i
		k.bone(nm, pts[i], par)
		chain.append(nm)
		par = nm
	k.bone("head", pts[0] + Vector3(0, 0.05, -0.12), "s0")
	var rads = []
	for i in n:
		var u = float(i) / (n - 1)
		var r = lerpf(0.16, 0.025, pow(u, 1.3)) * (1.0 + 0.25 * sin(PI * minf(1.0, u * 2.5)))
		rads.append(Vector2(r * 1.1, r * 0.9))
	var bc = func(t, a, p):
		var c: Color = blue.lerp(pale, smoothstep(-0.2, -0.75, sin(a)))
		c = c.lerp(deep, smoothstep(0.5, 0.95, sin(a)) * 0.7)
		var band = smoothstep(0.85, 1.0, sin(t * 60.0)) * smoothstep(0.2, 0.9, sin(a))
		return [c.lerp(fin, band * 0.7), band * 0.6]
	k.loft(pts, rads, {"rings": 64, "seg": 18, "col": bc, "mat": GenKit.SCALE, "bones": chain, "up": Vector3.UP, "cap0": 0.6, "cap1": 0.0, "wpow": 4.0})
	# dorsal fin
	for i in range(2, n - 2):
		var u = float(i) / (n - 1)
		k.spike(pts[i] + Vector3(0, rads[i].y * 0.8, 0), Vector3(0, 1, 0.5), 0.16 * (1.0 - u) + 0.05, Vector2(0.008, 0.05), {"col": func(t, a, p): return [fin, t * 0.5], "bones": [chain[i]], "bend": Vector3(0, 0, 0.05), "w": 1.4, "seg": 8})
	var hc = k.bp("head")
	k.blob(hc, Vector3(0.15, 0.11, 0.2), {"col": func(t, a, p): return blue.lerp(pale, smoothstep(-0.2, -0.7, sin(a))), "mat": GenKit.SCALE, "bones": ["head"], "rings": 12, "seg": 20})
	k.loft([hc + Vector3(0, -0.02, -0.12), hc + Vector3(0, -0.04, -0.3)], [Vector2(0.11, 0.07), Vector2(0.07, 0.045)], {"col": func(t, a, p): return blue.lerp(pale, smoothstep(0.0, -0.6, sin(a))), "mat": GenKit.SCALE, "bones": ["head"], "cap1": 0.8, "seg": 16})
	for s0 in [1.0, -1.0]:
		var ep = hc + Vector3(s0 * 0.1, 0.05, -0.1)
		var gz = Vector3(s0 * 0.8, 0.15, -0.6).normalized()
		k.blob(ep + Vector3(0, 0.03, 0.01), Vector3(0.045, 0.015, 0.035), {"col": deep, "bones": ["head"], "axis": gz, "rings": 6, "seg": 10})
		k.eye(ep, Vector3(0.032, 0.03, 0.022), gz, GenKit.col("#ffe14a"), ["head"], true)
		# frills
		for j in 3:
			k.spike(hc + Vector3(s0 * 0.12, 0.02 - j * 0.04, 0.08), Vector3(s0, 0.3 - j * 0.3, 0.8), 0.22 - j * 0.04, Vector2(0.06, 0.01), {"col": func(t, a, p): return [fin.lerp(pale, t), t * 0.7], "bones": ["head"], "w": 1.4, "seg": 8, "up": Vector3.FORWARD})
		k.spike(hc + Vector3(s0 * 0.05, 0.1, 0.0), Vector3(s0 * 0.2, 0.5, 1.0), 0.18, 0.02, {"col": pale, "mat": GenKit.HORN, "emit": 0.2, "bones": ["head"]})
	# tail fin
	var tl = pts[n - 1]
	k.spike(tl, Vector3(0, 0.6, 1.0), 0.32, Vector2(0.01, 0.12), {"col": func(t, a, p): return [fin, 0.3 + t * 0.5], "bones": [chain[n - 1]], "w": 1.6, "seg": 8})
	k.spike(tl, Vector3(0, -0.4, 1.0), 0.22, Vector2(0.01, 0.09), {"col": func(t, a, p): return [fin, 0.3 + t * 0.5], "bones": [chain[n - 1]], "w": 1.6, "seg": 8})
	k.meta["seat"] = [0.0, pts[3].y + rads[3].y, pts[3].z]
	k.meta["seat_bone"] = "s3"
	var wave = func(Q: GenKit.Pose, t: float, amp: float, rise: float, sp: float):
		for i in n:
			var u = float(i) / (n - 1)
			Q.ry(chain[i], amp * (0.3 + u) * sin(TAU * (t * sp - u * 1.2)) * (0.4 if i == 0 else 1.0))
		Q.rx("s0", rise)
		Q.ry("head", -amp * 0.6 * sin(TAU * t * sp))
	k.anim("idle", 2.4, func(t: float, Q: GenKit.Pose):
		wave.call(Q, t, 0.08, -0.04 * sin(TAU * t), 1.0); Q.rx("head", 0.08 * sin(TAU * t)))
	k.anim("walk", 1.2, func(t: float, Q: GenKit.Pose): wave.call(Q, t, 0.22, 0.0, 1.0))
	k.anim("run", 0.7, func(t: float, Q: GenKit.Pose): wave.call(Q, t, 0.28, 0.1, 1.0))
	k.anim("attack", 0.7, func(t: float, Q: GenKit.Pose):
		var wind = smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(0.3, 0.42, t))
		var hit = smoothstep(0.3, 0.42, t) * (1.0 - smoothstep(0.6, 1.0, t))
		wave.call(Q, t, 0.06, 0.0, 1.0)
		Q.rx("s0", -0.5 * wind + 0.5 * hit); Q.rx("s1", -0.3 * wind + 0.2 * hit); Q.move("s0", Vector3(0, 0.1 * wind, -0.35 * hit)); Q.rx("head", 0.3 * hit), false)
	k.anim("cast", 1.0, func(t: float, Q: GenKit.Pose):
		var up = smoothstep(0.0, 0.4, t) * (1.0 - smoothstep(0.7, 1.0, t))
		wave.call(Q, t, 0.1, 0.0, 2.0)
		Q.rx("s0", -0.6 * up); Q.rx("s1", -0.3 * up); Q.rx("head", -0.3 * up), false)
	k.anim("hurt", 0.4, func(t: float, Q: GenKit.Pose):
		var h = sin(PI * minf(1.0, t * 1.4))
		Q.rx("s0", -0.3 * h); Q.ry("s1", 0.4 * h); Q.rz("head", 0.3 * h), false)
	k.anim("die", 1.2, func(t: float, Q: GenKit.Pose):
		var f = smoothstep(0.0, 0.8, t)
		Q.rz("root", f * 1.3); Q.move("root", Vector3(0, 0.1 * f, 0)); Q.rx("s0", 0.6 * f); Q.rx("s1", 0.3 * f), false)
