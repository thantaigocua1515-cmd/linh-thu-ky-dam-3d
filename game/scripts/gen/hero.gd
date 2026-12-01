class_name GenHero
## Code-built hero characters (hero_nam / hero_nu). Faces -Z. Height ~1.76, hip 0.95.

static func make(id: String) -> Node3D:
	var k = GenKit.new(id)
	var f = id == "hero_nu"
	var pal = {
		"skin": GenKit.col("#f4cfb2"), "skin2": GenKit.col("#e8a890"),
		"robe": GenKit.col("#f08aa8") if f else GenKit.col("#1f9f93"),
		"robe2": GenKit.col("#fff4f6") if f else GenKit.col("#e9f4ea"),
		"dark": GenKit.col("#8a2f5a") if f else GenKit.col("#0d4f54"),
		"trim": GenKit.col("#ffc94a"),
		"hair": GenKit.col("#3a2850") if f else GenKit.col("#20181a"),
		"pants": GenKit.col("#f8e8ee") if f else GenKit.col("#2a3440"),
		"boot": GenKit.col("#5a2a3a") if f else GenKit.col("#3a2418"),
		"accent": GenKit.col("#c64ad8") if f else GenKit.col("#d8302a"),
		"iris": GenKit.col("#b05ae0") if f else GenKit.col("#3a8a6a"),
	}
	build(k, pal, f)
	anims(k)
	var n = k.build()
	k.meta["hip"] = [0, 0.95, 0]
	n.set_meta("gen", k.meta)
	return n


static func build(k: GenKit, c: Dictionary, female: bool) -> void:
	var sh = 0.17 if female else 0.19
	k.bone("root", Vector3.ZERO)
	k.bone("hips", Vector3(0, 0.95, 0), "root")
	k.bone("spine", Vector3(0, 1.1, 0.0), "hips")
	k.bone("chest", Vector3(0, 1.3, 0.0), "spine")
	k.bone("neck", Vector3(0, 1.48, 0.0), "chest")
	k.bone("head", Vector3(0, 1.56, -0.01), "neck", Vector3(0, 1.78, -0.01))
	for sd in GenQuad.SIDES:
		var s: String = sd[0]
		var x: float = sd[1]
		k.bone("arm" + s, Vector3(x * sh, 1.42, 0.0), "chest")
		k.bone("fore" + s, Vector3(x * (sh + 0.05), 1.16, 0.0), "arm" + s)
		k.bone("hand" + s, Vector3(x * (sh + 0.08), 0.93, -0.01), "fore" + s, Vector3(x * (sh + 0.09), 0.84, -0.02))
		k.bone("thigh" + s, Vector3(x * 0.095, 0.92, 0.0), "hips")
		k.bone("shin" + s, Vector3(x * 0.1, 0.5, -0.005), "thigh" + s)
		k.bone("foot" + s, Vector3(x * 0.1, 0.08, 0.02), "shin" + s, Vector3(x * 0.1, 0.03, -0.12))
	var up = Vector3.FORWARD
	# legs (mostly hidden by robe below knee on female)
	for sd in GenQuad.SIDES:
		var s: String = sd[0]
		var th = k.bp("thigh" + s)
		k.loft([th + Vector3(0, 0.06, 0), th, k.bp("shin" + s), k.bp("foot" + s) + Vector3(0, 0.06, 0)], [0.085, 0.08, 0.05, 0.04], {"col": c.pants, "mat": GenKit.CLOTH, "bones": ["hips", "thigh" + s, "shin" + s], "up": up, "seg": 12, "rings": 16})
		# boot
		var fp = k.bp("foot" + s)
		k.loft([k.bp("shin" + s).lerp(fp, 0.55), fp + Vector3(0, 0.02, 0.0), fp + Vector3(0, -0.03, -0.1), fp + Vector3(0, -0.04, -0.16)], [Vector2(0.048, 0.05), Vector2(0.05, 0.055), Vector2(0.045, 0.035), Vector2(0.03, 0.02)],
			{"col": func(t, a, p): return c.boot.lerp(c.trim, 0.6) if t < 0.08 else c.boot, "mat": GenKit.SKIN, "bones": ["shin" + s, "foot" + s], "up": Vector3.UP, "seg": 12, "rings": 14, "cap1": 0.6})
	# torso
	var tor = [Vector3(0, 0.9, 0.0), Vector3(0, 1.02, 0.0), Vector3(0, 1.18, -0.005), Vector3(0, 1.33, -0.01), Vector3(0, 1.44, 0.0), Vector3(0, 1.5, 0.0)]
	var tr = [Vector2(0.15, 0.1), Vector2(0.14, 0.095), Vector2(0.14, 0.1), Vector2(0.17 if not female else 0.15, 0.11), Vector2(0.17 if not female else 0.15, 0.1), Vector2(0.06, 0.06)]
	var collar = func(t, a, p):
		# crossed collar: robe2 inner V with gold trim
		var x: float = p.x
		var front = p.z < 0.0
		var vline = 1.48 - absf(x) * 2.6
		if front and p.y > vline - 0.12 and p.y > 1.12: return c.robe2
		if p.y > vline and front and p.y > 1.12: return c.robe2
		if p.y > 0.97 and p.y < 1.05: return c.dark
		return c.robe
	k.loft(tor, tr, {"col": collar, "mat": GenKit.CLOTH, "bones": ["hips", "spine", "chest", "neck"], "seg": 36, "rings": 40, "up": up, "cap0": -1.0, "cap1": 0.3})
	for s0 in [1.0, -1.0]:
		k.loft([Vector3(s0 * 0.075, 1.49, -0.045), Vector3(s0 * 0.05, 1.4, -0.105), Vector3(-s0 * 0.0, 1.27, -0.118), Vector3(-s0 * 0.06, 1.12, -0.108)], [0.012, 0.012, 0.012, 0.01], {"col": c.trim, "mat": GenKit.CLOTH, "bones": ["chest", "spine"], "seg": 8, "rings": 14, "ol": 0.4})
	if female:
		k.blob(Vector3(0, 1.31, -0.07), Vector3(0.12, 0.07, 0.06), {"col": collar, "mat": GenKit.CLOTH, "bones": ["chest"], "axis": Vector3(0, -0.3, -1)})
	# belt + trim + jade pendant
	k.loft([Vector3(0, 0.99, 0), Vector3(0, 1.05, 0)], [Vector2(0.158, 0.108), Vector2(0.155, 0.105)], {"col": c.dark, "mat": GenKit.CLOTH, "bones": ["hips", "spine"], "seg": 22, "rings": 4, "up": up, "cap0": -1.0, "cap1": -1.0})
	for y in [0.99, 1.05]:
		k.loft([Vector3(0, y, 0), Vector3(0, y + 0.008, 0)], [Vector2(0.162, 0.112), Vector2(0.162, 0.112)], {"col": c.trim, "mat": GenKit.METAL, "bones": ["hips", "spine"], "seg": 22, "rings": 2, "up": up, "cap0": -1.0, "cap1": -1.0, "ol": 0.3})
	k.blob(Vector3(0.06, 0.95, -0.115), Vector3(0.025, 0.035, 0.012), {"col": GenKit.col("#5ae0a0"), "mat": GenKit.HORN, "emit": 0.3, "bones": ["hips"]})
	k.spike(Vector3(0.06, 0.92, -0.115), Vector3(0, -1, -0.1), 0.14, 0.012, {"col": c.accent, "bones": ["hips", "thigh_L"], "ol": 0.3})
	# robe skirt: front/back panels + side flaps (split so legs can stride/sit)
	var hem = 0.28 if female else 0.42
	var skirt_c = func(t, a, p): return c.trim if t > 0.94 else (c.robe if t < 0.9 else c.dark)
	for sd in GenQuad.SIDES:
		var s: String = sd[0]
		var x: float = sd[1]
		for fb in [-1.0, 1.0]:
			var pts = [Vector3(x * 0.07, 0.99, fb * 0.07), Vector3(x * 0.1, 0.8, fb * 0.1), Vector3(x * 0.12, 0.6, fb * 0.12), Vector3(x * 0.13, hem, fb * 0.13)]
			k.loft(pts, [Vector2(0.095, 0.04), Vector2(0.115, 0.04), Vector2(0.13, 0.04), Vector2(0.14, 0.04)], {"col": skirt_c, "mat": GenKit.CLOTH, "bones": ["hips", "thigh" + s, "shin" + s], "up": Vector3(0, 0, fb), "seg": 12, "rings": 14, "sq": 3.0, "cap0": -1.0, "cap1": 0.15, "wpow": 3.0})
	# arms: hanfu sleeves widening to the wrist, hands
	for sd in GenQuad.SIDES:
		var s: String = sd[0]
		var x: float = sd[1]
		var a0 = k.bp("arm" + s)
		var a1 = k.bp("fore" + s)
		var a2 = k.bp("hand" + s)
		k.loft([a0 + Vector3(-x * 0.03, 0.03, 0), a0, a1, a2 + Vector3(0, 0.05, 0)], [0.06, 0.058, 0.07, 0.11], {"col": func(t, a, p): return c.trim if t > 0.93 else (c.robe2 if t > 0.86 else c.robe), "mat": GenKit.CLOTH, "bones": ["chest", "arm" + s, "fore" + s], "up": up, "seg": 16, "rings": 18, "cap0": 0.8, "cap1": -1.0})
		var hp = a2 + Vector3(0, -0.015, 0)
		k.blob(hp, Vector3(0.032, 0.055, 0.042), {"col": c.skin, "mat": GenKit.SKIN, "bones": ["hand" + s], "axis": Vector3(0, -1, 0), "up": Vector3.FORWARD})
		k.spike(hp + Vector3(0, 0.0, -0.03), Vector3(x * 0.2, -0.6, -1.0), 0.05, 0.013, {"col": c.skin, "mat": GenKit.SKIN, "bones": ["hand" + s], "cap0": 0.8})
	# talisman in right hand
	var hr = k.bp("hand_R") + Vector3(0, -0.1, -0.03)
	k.loft([hr + Vector3(0, 0.07, 0), hr + Vector3(0, -0.07, 0)], [Vector2(0.035, 0.004), Vector2(0.035, 0.004)], {"col": func(t, a, p): return [GenKit.col("#ffe68a") if absf(p.x - hr.x) > 0.02 else GenKit.col("#d83a2a"), 0.9], "mat": GenKit.CLOTH, "bones": ["hand_R"], "up": Vector3.FORWARD, "seg": 8, "rings": 3, "sq": 6.0, "cap0": 0.0, "cap1": 0.0, "ol": 0.0})
	# neck + head
	k.loft([Vector3(0, 1.44, 0.0), Vector3(0, 1.56, 0.0)], [0.045, 0.045], {"col": c.skin, "mat": GenKit.SKIN, "bones": ["neck", "head"], "seg": 12, "up": up})
	head(k, c, female)


static func head(k: GenKit, c: Dictionary, female: bool) -> void:
	var hc = Vector3(0, 1.66, -0.01)
	var bl = ["head"]
	var face = func(t, a, p):
		var blush = smoothstep(0.035, 0.0, Vector2(absf(p.x) - 0.06, p.y - 1.625).length()) * float(p.z < -0.06)
		return c.skin.lerp(c.skin2, blush * 0.8)
	k.blob(hc, Vector3(0.1, 0.112, 0.104), {"col": face, "mat": GenKit.SKIN, "bones": bl, "rings": 16, "seg": 24, "axis": Vector3.UP, "up": Vector3.FORWARD})
	# jaw/chin
	k.blob(hc + Vector3(0, -0.06, -0.03), Vector3(0.075, 0.07, 0.075), {"col": face, "mat": GenKit.SKIN, "bones": bl, "rings": 10, "seg": 20})
	# nose, mouth
	k.spike(hc + Vector3(0, -0.01, -0.1), Vector3(0, -0.6, -0.5), 0.028, 0.012, {"col": c.skin, "mat": GenKit.SKIN, "bones": bl, "ol": 0.3})
	k.blob(hc + Vector3(0, -0.065, -0.093), Vector3(0.02, 0.004, 0.006), {"col": GenKit.col("#b0505a"), "mat": GenKit.SKIN, "bones": bl, "ol": 0.0})
	# eyes + brows + ears
	for s0 in [1.0, -1.0]:
		var ep = hc + Vector3(s0 * 0.04, 0.0, -0.092)
		var gz = Vector3(s0 * 0.3, 0.0, -1.0).normalized()
		k.eye(ep, Vector3(0.022, 0.03 if female else 0.026, 0.014), gz, c.iris, bl)
		k.blob(ep + Vector3(0, 0.028 if female else 0.024, 0.0), Vector3(0.026, 0.006, 0.01), {"col": GenKit.col("#1a1014"), "mat": GenKit.SKIN, "bones": bl, "ol": 0.0})
		k.loft([ep + Vector3(-s0 * 0.015, 0.045, 0.0), ep + Vector3(s0 * 0.02, 0.05 if female else 0.047, 0.004)], [0.005, 0.003], {"col": c.hair, "bones": bl, "seg": 6, "ol": 0.0})
		k.blob(hc + Vector3(s0 * 0.105, -0.01, 0.0), Vector3(0.016, 0.03, 0.02), {"col": c.skin, "mat": GenKit.SKIN, "bones": bl})
	# hair cap
	var hh = c.hair
	var hairc = func(t, a, p): return hh.lightened(0.12 * smoothstep(1.7, 1.78, p.y))
	k.blob(hc + Vector3(0, 0.032, 0.03), Vector3(0.117, 0.112, 0.112), {"col": hairc, "mat": GenKit.HAIR, "bones": bl, "rings": 14, "seg": 24, "axis": Vector3.UP, "up": Vector3.FORWARD})
	# bangs
	for i in 7:
		var u = (i - 3) / 3.0
		k.spike(hc + Vector3(u * 0.075, 0.1 - absf(u) * 0.02, -0.07 + absf(u) * 0.02), Vector3(u * 0.4, -1.0, -0.5), 0.045 + (0.07 if absf(u) > 0.9 else 0.0), Vector2(0.03, 0.01), {"col": hh, "mat": GenKit.HAIR, "bones": bl, "bend": Vector3(u * 0.02, 0, -0.03), "up": Vector3.FORWARD})
	if female:
		# side locks, long back hair, twin buns with flowers
		for s0 in [1.0, -1.0]:
			k.spike(hc + Vector3(s0 * 0.1, 0.04, -0.04), Vector3(s0 * 0.1, -1.0, -0.1), 0.26, Vector2(0.03, 0.015), {"col": hh, "mat": GenKit.HAIR, "bones": ["head", "neck"], "bend": Vector3(0, 0, -0.02), "up": Vector3.RIGHT})
			var bp = hc + Vector3(s0 * 0.08, 0.12, 0.04)
			k.blob(bp, Vector3(0.05, 0.05, 0.05), {"col": hairc, "mat": GenKit.HAIR, "bones": bl})
			for j in 5:
				var a = TAU * j / 5.0
				k.blob(bp + Vector3(s0 * 0.04, 0.02 + sin(a) * 0.02, cos(a) * 0.02), Vector3(0.014, 0.014, 0.006), {"col": GenKit.col("#ffd0e8"), "bones": bl, "axis": Vector3(s0, 0, 0), "ol": 0.4})
			k.blob(bp + Vector3(s0 * 0.046, 0.02, 0), Vector3(0.007, 0.007, 0.007), {"col": c.trim, "emit": 0.4, "bones": bl})
		for i in 7:
			var u = (i - 3) / 3.0
			k.loft([hc + Vector3(u * 0.08, 0.06, 0.08), hc + Vector3(u * 0.1, -0.1, 0.12), hc + Vector3(u * 0.11, -0.32, 0.1), hc + Vector3(u * 0.09, -0.52, 0.11)], [Vector2(0.035, 0.02), Vector2(0.04, 0.022), Vector2(0.035, 0.018), Vector2(0.008, 0.005)],
				{"col": hairc, "mat": GenKit.HAIR, "bones": ["head", "neck", "chest"], "up": Vector3.BACK, "seg": 10, "rings": 14, "cap1": 0.0, "wpow": 3.0})
	else:
		# top bun, gold crown, jade pin, red headband ribbons
		var bp = hc + Vector3(0, 0.13, 0.02)
		k.blob(bp, Vector3(0.045, 0.045, 0.045), {"col": hairc, "mat": GenKit.HAIR, "bones": bl})
		k.loft([bp + Vector3(0, -0.02, 0), bp + Vector3(0, 0.05, 0)], [Vector2(0.05, 0.035), Vector2(0.035, 0.03)], {"col": c.trim, "mat": GenKit.METAL, "bones": bl, "up": Vector3.FORWARD, "seg": 12, "cap0": -1.0, "cap1": 0.3})
		k.loft([bp + Vector3(-0.1, 0.02, 0), bp + Vector3(0.1, 0.02, 0)], [0.007, 0.007], {"col": GenKit.col("#5ae0a0"), "mat": GenKit.HORN, "emit": 0.25, "bones": bl, "seg": 8})
		k.loft([hc + Vector3(0, 0.07, 0), hc + Vector3(0, 0.08, 0)], [Vector2(0.121, 0.122), Vector2(0.121, 0.122)], {"col": c.accent, "mat": GenKit.CLOTH, "bones": bl, "up": Vector3.FORWARD, "seg": 24, "rings": 2, "cap0": -1.0, "cap1": -1.0})
		for s0 in [1.0, -1.0]:
			k.spike(hc + Vector3(s0 * 0.03, 0.06, 0.12), Vector3(s0 * 0.3, -0.5, 1.0), 0.3, Vector2(0.025, 0.004), {"col": c.accent, "mat": GenKit.CLOTH, "bones": ["head", "neck"], "bend": Vector3(s0 * 0.03, -0.08, 0.02), "w": 1.4, "seg": 8, "up": Vector3.UP})
		k.spike(hc + Vector3(0, 0.02, 0.1), Vector3(0, -1, 0.2), 0.2, Vector2(0.05, 0.02), {"col": hh, "mat": GenKit.HAIR, "bones": ["head", "neck"], "up": Vector3.BACK})


# ---------------------------------------------------------------- animation
static func walkpose(Q: GenKit.Pose, t: float, amp: float, lean: float, bob: float) -> void:
	for sd in GenQuad.SIDES:
		var s: String = sd[0]
		var ph = TAU * (t + (0.0 if s == "_L" else 0.5))
		var sw = sin(ph)
		Q.rx("thigh" + s, amp * sw - lean * 0.4)
		Q.rx("shin" + s, -amp * 1.5 * maxf(0.0, cos(ph + 0.5)) - 0.05)
		Q.rx("foot" + s, 0.3 * amp * maxf(0.0, -sw))
		Q.rx("arm" + s, -amp * 0.7 * sw)
		Q.rz("arm" + s, sd[1] * 0.12)
		Q.rx("fore" + s, 0.15 + amp * 0.5 * maxf(0.0, -sw))
	Q.move("hips", Vector3(0, -bob * absf(cos(TAU * t * 1.0)), 0))
	Q.ry("hips", 0.08 * amp * sin(TAU * t))
	Q.ry("chest", -0.14 * amp * sin(TAU * t))
	Q.rx("spine", lean)


static func sitpose(Q: GenKit.Pose, bounce: float) -> void:
	for sd in GenQuad.SIDES:
		var s: String = sd[0]
		Q.rx("thigh" + s, 1.25)
		Q.rz("thigh" + s, sd[1] * 0.35)
		Q.rx("shin" + s, -1.35)
		Q.rx("arm" + s, 0.7)
		Q.rz("arm" + s, sd[1] * 0.08)
		Q.rx("fore" + s, 0.8)
	Q.move("hips", Vector3(0, bounce, 0))


static func anims(k: GenKit) -> void:
	k.anim("idle", 2.6, func(t: float, Q: GenKit.Pose):
		var b = sin(TAU * t)
		for sd in GenQuad.SIDES:
			var s: String = sd[0]
			Q.rz("arm" + s, sd[1] * (0.1 + 0.02 * b)); Q.rx("fore" + s, 0.2); Q.rx("thigh" + s, 0.02); Q.rz("thigh" + s, sd[1] * 0.04)
		Q.rx("chest", -0.02 * b); Q.move("hips", Vector3(0, -0.005 * (1.0 + b), 0)); Q.ry("head", 0.12 * sin(TAU * t) * sin(PI * t)))
	k.anim("walk", 1.0, func(t: float, Q: GenKit.Pose): walkpose(Q, t, 0.42, 0.04, 0.03))
	k.anim("run", 0.62, func(t: float, Q: GenKit.Pose):
		walkpose(Q, t, 0.75, 0.22, 0.06)
		for sd in GenQuad.SIDES: Q.rx("fore" + sd[0], 1.1))
	k.anim("attack", 0.7, func(t: float, Q: GenKit.Pose):
		var wind = smoothstep(0.0, 0.35, t) * (1.0 - smoothstep(0.35, 0.5, t))
		var hit = smoothstep(0.35, 0.5, t) * (1.0 - smoothstep(0.65, 1.0, t))
		Q.ry("hips", 0.3 * wind - 0.3 * hit); Q.ry("chest", 0.4 * wind - 0.4 * hit)
		Q.rx("arm_R", -0.6 * wind + 1.5 * hit); Q.rz("arm_R", -0.3 * wind - 0.2 * hit); Q.rx("fore_R", 1.4 * wind + 0.1 * hit)
		Q.rz("arm_L", 0.4 * wind + 0.15); Q.rx("arm_L", 0.4 * hit)
		Q.rx("thigh_L", 0.35 * (wind + hit)); Q.rx("shin_L", -0.3 * (wind + hit)); Q.rx("thigh_R", -0.25 * hit), false)
	k.anim("cast", 1.0, func(t: float, Q: GenKit.Pose):
		var up = smoothstep(0.0, 0.4, t) * (1.0 - smoothstep(0.75, 1.0, t))
		for sd in GenQuad.SIDES:
			var s: String = sd[0]
			Q.rx("arm" + s, 1.1 * up); Q.rz("arm" + s, sd[1] * (0.1 + 0.5 * up)); Q.rx("fore" + s, 0.9 * up)
			Q.rz("thigh" + s, sd[1] * 0.12 * up)
		Q.rx("chest", -0.15 * up); Q.rx("head", -0.15 * up); Q.move("hips", Vector3(0, -0.04 * up, 0)), false)
	k.anim("capture", 0.9, func(t: float, Q: GenKit.Pose):
		var wind = smoothstep(0.0, 0.4, t) * (1.0 - smoothstep(0.4, 0.55, t))
		var thr = smoothstep(0.4, 0.55, t) * (1.0 - smoothstep(0.7, 1.0, t))
		Q.rx("arm_R", -0.9 * wind + 1.8 * thr); Q.rx("fore_R", 1.2 * wind); Q.ry("chest", 0.35 * wind - 0.3 * thr)
		Q.rx("arm_L", 0.6 * thr); Q.rz("arm_L", 0.2)
		Q.rx("thigh_L", 0.4 * thr); Q.rx("shin_L", -0.3 * thr); Q.rx("spine", 0.15 * thr), false)
	k.anim("hurt", 0.45, func(t: float, Q: GenKit.Pose):
		var h = sin(PI * minf(1.0, t * 1.3))
		Q.rx("spine", -0.25 * h); Q.rx("head", -0.25 * h); Q.move("hips", Vector3(0, 0, 0.06 * h))
		for sd in GenQuad.SIDES:
			Q.rz("arm" + sd[0], sd[1] * 0.5 * h); Q.rx("fore" + sd[0], 0.6 * h), false)
	k.anim("die", 1.4, func(t: float, Q: GenKit.Pose):
		var f = smoothstep(0.0, 0.5, t)
		var g = smoothstep(0.35, 0.9, t)
		for sd in GenQuad.SIDES:
			Q.rx("thigh" + sd[0], 0.9 * f * (1.0 - g)); Q.rx("shin" + sd[0], -1.6 * f * (1.0 - g))
			Q.rz("arm" + sd[0], sd[1] * 0.7 * g)
		Q.move("hips", Vector3(0, -0.45 * f - 0.38 * g, 0.2 * g)); Q.rx("hips", -1.45 * g); Q.rx("spine", 0.3 * f * (1.0 - g)), false)
	k.anim("ride", 2.0, func(t: float, Q: GenKit.Pose):
		sitpose(Q, 0.006 * sin(TAU * t)); Q.rx("spine", 0.05))
	k.anim("ride_run", 0.6, func(t: float, Q: GenKit.Pose):
		sitpose(Q, 0.03 * absf(sin(TAU * t))); Q.rx("spine", 0.22 + 0.05 * sin(TAU * t * 2.0)); Q.rx("head", -0.15))
