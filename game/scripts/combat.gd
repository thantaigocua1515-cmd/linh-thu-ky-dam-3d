class_name Combat
extends RefCounted
## Port of Combat.ts: damage formula, statuses, projectiles, 12 skill kinds with 5-beat VFX.

var g  # Main
var vfx: Vfx
var shots: Array = []
var _q: Array = []


func _init(main) -> void:
	g = main
	vfx = main.vfx


func _ok(u) -> bool:
	return u != null and is_instance_valid(u) and not u.dead


func later(t: float, f: Callable) -> void:
	_q.append({"t": t, "f": f})


func damage(a: Unit, t: Unit, power: float, el := "", crit_ok := true) -> float:
	if t == null or not _ok(t) or t.invuln > 0.0: return 0.0
	if el == "": el = a.element
	var atk: float = a.st.atk
	if a.passive == "cuong" and a.hp < a.st.hp * 0.5: atk *= 1.2
	if a.buff > 0.0: atk *= 1.25
	var df: float = t.st.def * (0.8 if a.passive == "xuyen" else 1.0)
	var d: float = atk * (60.0 / (60.0 + df * 2.2)) * power * DB.elem_mult(el, t.element)
	var crit: bool = crit_ok and randf() < float(a.st.get("crit", 0.05))
	if crit: d *= 1.7
	if t.passive == "giap": d *= 0.9
	if t.is_hero: d *= 0.55
	d = maxf(1.0, roundf(d * randf_range(0.9, 1.1)))
	var shown = d
	if t.shield > 0.0:
		var ab = minf(t.shield, d)
		t.shield -= ab
		d -= ab
	t.set_hp(t.hp - d)
	if a.passive == "hut": heal(a, shown * 0.08, false)
	t.flash()
	var adv = DB.elem_mult(el, t.element)
	var col = Color(1, 0.95, 0.8)
	if t.side == "ally" or t.is_hero: col = Color(1, 0.45, 0.4)
	elif adv > 1.0: col = Color(1, 0.75, 0.3)
	elif adv < 1.0: col = Color(0.7, 0.75, 0.8)
	vfx.number(t.at(1.05), ("%d!" if crit else "%d") % int(shown), col, crit)
	vfx.burst(t.at(0.55), Vfx.pal(el)[1], 10 if not crit else 22, 5.0, 0.22, 0.45, -6.0)
	if crit: vfx.kick(0.25, 0.07)
	g.on_hit(t, a, shown)
	if t.hp <= 0.0 and _ok(t):
		t.die()
	return shown


func heal(t: Unit, amt: float, show := true) -> void:
	if not _ok(t): return
	var v = roundf(minf(amt, t.st.hp - t.hp))
	t.set_hp(t.hp + amt)
	if show and v >= 1.0:
		vfx.number(t.at(1.0), "+%d" % int(v), Color(0.5, 1, 0.55))


func status(t: Unit, s: String) -> void:
	if not _ok(t): return
	match s:
		"poison": t.poison = maxf(t.poison, 4.0)
		"burn": t.poison = maxf(t.poison, 3.0)
		"slow": t.slow = maxf(t.slow, 3.0)
		"stun": t.stun = maxf(t.stun, 0.9)


func _apply(a: Unit, t: Unit, pw: float, sk: Dictionary) -> void:
	damage(a, t, pw, sk.get("el", a.element))
	if sk.has("status") and _ok(t): status(t, sk.status)


func foes_near(a: Unit, p: Vector3, r: float) -> Array:
	var out = []
	for f in g.foes_of(a):
		if _ok(f) and Vector2(f.global_position.x - p.x, f.global_position.z - p.z).length() <= r + f.radius:
			out.append(f)
	return out


func allies_near(a: Unit, p: Vector3, r: float) -> Array:
	var out = []
	for f in g.allies_of(a):
		if _ok(f) and f.global_position.distance_to(p) <= r + f.radius:
			out.append(f)
	return out


# ---------- projectiles ----------
func shoot(a: Unit, t: Unit, power: float, speed := 16.0, el := "", sk := {}, size := 0.35, sword := false) -> void:
	if el == "": el = a.element
	var n = Node3D.new()
	g.add_child(n)
	n.global_position = a.at(0.6) + a.global_basis.z * -0.3
	var core = vfx.glow_ball(size * 2.2, el)
	n.add_child(core)
	if sword:
		var b = MeshInstance3D.new()
		var bm = BoxMesh.new(); bm.size = Vector3(0.06, 0.05, 0.9)
		b.mesh = bm
		var m = StandardMaterial3D.new()
		m.albedo_color = Color(0.85, 0.9, 1.0); m.metallic = 0.9; m.roughness = 0.2
		m.emission_enabled = true; m.emission = Vfx.pal(el)[1]; m.emission_energy_multiplier = 0.6
		b.material_override = m
		n.add_child(b)
	var tr = vfx.trail_emitter(el, size * 0.8)
	n.add_child(tr)
	shots.append({"n": n, "a": a, "t": t, "pw": power, "sp": speed, "el": el, "sk": sk, "life": 3.0, "tr": tr})


func _update_shots(dt: float) -> void:
	for i in range(shots.size() - 1, -1, -1):
		var s: Dictionary = shots[i]
		var n = s.n
		s.life -= dt
		if not is_instance_valid(n):
			shots.remove_at(i); continue
		var t: Unit = s.t
		if t == null or not is_instance_valid(t) or not _ok(t) or s.life <= 0.0:
			n.queue_free(); shots.remove_at(i); continue
		var to: Vector3 = t.at(0.5) - n.global_position
		var d = to.length()
		var step: float = s.sp * dt
		if d <= step + 0.3:
			_apply(s.a, t, s.pw, s.sk)
			vfx.burst(t.at(0.5), Vfx.pal(s.el)[2], 14, 4.0, 0.25, 0.35, -3.0, 0.2, false, 1)
			vfx.light(t.at(0.5), Vfx.pal(s.el)[1], 1.6, 5.0, 0.2)
			n.queue_free(); shots.remove_at(i); continue
		var dir = to / d
		n.global_position += dir * step
		if dir.length() > 0.1: n.look_at(n.global_position + dir, Vector3.UP)


func update(dt: float) -> void:
	for i in range(_q.size() - 1, -1, -1):
		_q[i].t -= dt
		if _q[i].t <= 0.0:
			var f: Callable = _q[i].f
			_q.remove_at(i)
			f.call()
	_update_shots(dt)


# ---------- basic attacks ----------
func basic(a: Unit, t: Unit) -> void:
	a.face(t.global_position.x - a.global_position.x, t.global_position.z - a.global_position.z)
	if a.is_hero:
		a.play("attack", 0.35, 1.4)
		later(0.12, func(): if is_instance_valid(t): shoot(a, t, 1.0, 24.0, "Kim", {}, 0.22, true))
	elif a.sp.get("ranged", false):
		a.lunge()
		later(0.18, func(): if is_instance_valid(t) and _ok(a): shoot(a, t, 1.0, 14.0))
	else:
		a.lunge()
		later(0.2, func():
			if not is_instance_valid(t) or not _ok(a) or not _ok(t): return
			if a.global_position.distance_to(t.global_position) <= a.radius + t.radius + 2.2:
				vfx.slash(a.global_position, (t.global_position - a.global_position).normalized(), a.radius + 0.6, a.element)
				damage(a, t, 1.0))


# ---------- skills ----------
func cast(a: Unit, sk: Dictionary, t: Unit, lvl: int) -> void:
	var pw = Unit.skill_power(sk, lvl)
	var el: String = sk.get("el", a.element)
	var big: bool = int(sk.get("unlock", 1)) >= 25 or sk.get("ult", false) == true
	var r: float = float(sk.get("radius", 3.0)) * (1.3 if big else 1.0)
	var tp: Vector3 = t.global_position if t else a.global_position + -a.global_basis.z * 4.0
	if t: a.face(tp.x - a.global_position.x, tp.z - a.global_position.z)
	a.cast_anim()
	# beat 1: anticipation — bagua sigil + converging motes under caster
	vfx.ground(a.global_position, a.radius + 1.2, 0, el, 0.55, -0.2, 2.5, a)
	vfx.burst(a.at(0.5), Vfx.pal(el)[1], 18, -3.0, 0.18, 0.4, 0.0, 2.2, false, 1)
	if g.has_method("on_cast"): g.on_cast(a, sk)
	var wind = 0.32 if not big else 0.5
	if big:
		vfx.pillar(a.global_position, a.radius + 0.4, 6.0, el, 0.6)
		vfx.kick(0.15)
	var kind: String = sk.kind
	match kind:
		"nova": later(wind + 0.06, func(): _nova(a, pw, el, r, sk, big))
		"bolt": later(wind, func(): _bolt(a, t, pw, el, sk))
		"strike":
			vfx.ground(tp, r, 0, el, wind + 0.3, 0.0, 1.5)
			later(wind + 0.22, func(): _strike(a, tp, pw, el, r, sk, big))
		"beam": later(wind, func(): _beam(a, tp, pw, el, r, sk))
		"vortex":
			vfx.ground(tp, r, 0, el, wind, 0.0, -2.0)
			later(wind, func(): _vortex(a, tp, pw, el, r, sk))
		"quake": later(wind, func(): _quake(a, tp, pw, el, r, sk))
		"buff": later(wind, func(): _buff(a, el, r))
		"heal": later(wind, func(): _heal(a, pw, el, r, sk))
		"shield": later(wind, func(): _shield(a, pw, el, r))
		"dash": later(wind * 0.7, func(): _dash(a, tp, pw, el, r, sk))
		"rain":
			vfx.ground(tp, r * 1.5, 0, el, wind + 1.2, 0.0, 1.0)
			later(wind, func(): _rain(a, tp, pw, el, r, sk))
		"chain": later(wind, func(): _chain(a, t, pw, el, sk))
		_: later(wind, func(): _nova(a, pw, el, r, sk, big))


func _nova(a: Unit, pw: float, el: String, r: float, sk: Dictionary, big: bool) -> void:
	if not _ok(a): return
	var p = a.global_position
	vfx.shockwave(p, r, el, 0.5)
	vfx.ground(p, r * 0.9, 1, el, 0.5, 0.3)
	vfx.burst(p + Vector3(0, 0.5, 0), Vfx.pal(el)[1], 40, r * 3.0, 0.3, 0.6, -2.0, 0.5)
	vfx.light(p + Vector3(0, 1.5, 0), Vfx.pal(el)[1], 3.0, r * 2.5, 0.4)
	vfx.kick(0.3 if big else 0.18, 0.05)
	for f in foes_near(a, p, r): _apply(a, f, pw, sk)
	vfx.ground(p, r * 0.8, 5, el, 1.6, 0.0, 0.0, null, 0.5)


func _bolt(a: Unit, t: Unit, pw: float, el: String, sk: Dictionary) -> void:
	if not _ok(a): return
	var n: int = int(sk.get("hits", 1))
	var targets = []
	if t and _ok(t): targets.append(t)
	for f in foes_near(a, a.global_position, 14.0):
		if not targets.has(f): targets.append(f)
	if targets.is_empty(): return
	var each = pw / maxf(1.0, n * 0.75) if n > 1 else pw
	for i in n:
		var tt: Unit = targets[i % targets.size()]
		later(i * 0.09, func(): if _ok(a) and is_instance_valid(tt): shoot(a, tt, each, 18.0 if a.is_hero else 15.0, el, sk, 0.4, a.is_hero))


func _strike(a: Unit, p: Vector3, pw: float, el: String, r: float, sk: Dictionary, big: bool) -> void:
	vfx.pillar(p, r * 0.45, 14.0, el, 0.45, true)
	vfx.shockwave(p, r * 1.2, el)
	vfx.ground(p, r, 5, el, 1.8, 0.0, 0.0, null, 0.7)
	vfx.burst(p + Vector3(0, 0.3, 0), Vfx.pal(el)[1], 36, 8.0, 0.28, 0.7, -9.0, r * 0.4, true)
	vfx.burst(p, Vfx.pal(el)[0].lightened(0.3), 16, 6.0, 0.4, 0.9, -14.0, r * 0.3, true)
	vfx.light(p + Vector3(0, 2, 0), Vfx.pal(el)[2], 4.0, r * 3.0, 0.35)
	vfx.kick(0.35 if big else 0.22, 0.06)
	var n: int = int(sk.get("hits", 1))
	for f in foes_near(a, p, r):
		for i in n:
			later(i * 0.12, func(): if is_instance_valid(f) and _ok(f) and _ok(a): _apply(a, f, pw / n, sk))


func _beam(a: Unit, tp: Vector3, pw: float, el: String, r: float, sk: Dictionary) -> void:
	if not _ok(a): return
	var o = a.at(0.55)
	var d = Vector3(tp.x - o.x, 0, tp.z - o.z)
	var L = minf(11.0, d.length() + 2.5)
	var dir = d.normalized() if d.length() > 0.1 else -a.global_basis.z
	var e = o + dir * L
	vfx.beam(o, e, maxf(0.35, r * 0.25), el, 0.55)
	vfx.burst(e, Vfx.pal(el)[1], 24, 6.0, 0.3, 0.5, -4.0, 0.5)
	vfx.light(e, Vfx.pal(el)[1], 3.0, 6.0, 0.5)
	for i in 5:
		var gp = a.global_position + dir * (L * (i + 0.5) / 5.0)
		vfx.ground(gp, 0.9, 5, el, 1.4, 0.0, 0.0, null, 0.5)
	vfx.kick(0.18)
	var n: int = int(sk.get("hits", 1))
	for f in g.foes_of(a):
		if not _ok(f): continue
		var rel: Vector3 = f.global_position - a.global_position
		var along = rel.dot(dir)
		var off = (rel - dir * along).length()
		if along > -0.5 and along < L and off < maxf(1.0, r * 0.4) + f.radius:
			for i in n:
				later(i * 0.1, func(): if is_instance_valid(f) and _ok(f) and _ok(a): _apply(a, f, pw / n, sk))


func _vortex(a: Unit, p: Vector3, pw: float, el: String, r: float, sk: Dictionary) -> void:
	vfx.ground(p, r, 6, el, 1.6, 0.0, 4.0)
	vfx.pillar(p, r * 0.25, 3.5, el, 1.5)
	for i in 12:
		later(i * 0.12, func():
			if not _ok(a): return
			vfx.burst(p + Vector3(0, 0.5, 0), Vfx.pal(el)[1], 6, -5.0, 0.2, 0.4, 2.0, r, false, 1)
			for f in foes_near(a, p, r):
				if f.is_boss: continue
				var dv: Vector3 = p - f.global_position
				dv.y = 0
				f.global_position += dv * 0.16
				f.slow = maxf(f.slow, 0.5)
			if i % 3 == 2:
				for f in foes_near(a, p, r): _apply(a, f, pw / 5.0, sk))
	later(1.5, func():
		vfx.shockwave(p, r * 1.3, el)
		vfx.burst(p + Vector3(0, 0.8, 0), Vfx.pal(el)[2], 40, 9.0, 0.3, 0.6, -6.0, 0.5)
		vfx.kick(0.25, 0.05)
		if _ok(a):
			for f in foes_near(a, p, r): _apply(a, f, pw / 3.0, sk))


func _quake(a: Unit, tp: Vector3, pw: float, el: String, r: float, sk: Dictionary) -> void:
	var o = a.global_position
	var d = Vector3(tp.x - o.x, 0, tp.z - o.z)
	var dir = d.normalized() if d.length() > 0.1 else -a.global_basis.z
	var side = dir.cross(Vector3.UP)
	var steps = maxi(3, roundi(r / 1.8)) + 2
	var hit = {}
	vfx.kick(0.3)
	for i in steps:
		later(i * 0.08, func():
			var p: Vector3 = o + dir * (1.2 + i * 1.9) + side * (0.6 if i % 2 == 0 else -0.6)
			p.y = g.ground_h(p.x, p.z)
			vfx.ground(p, 1.5, 5, el, 2.0, 0.0, 0.0, null, 0.9)
			vfx.burst(p, Vfx.pal(el)[0].lightened(0.35), 12, 7.0, 0.45, 0.9, -16.0, 0.5, true)
			vfx.burst(p, Vfx.pal(el)[1], 10, 4.0, 0.22, 0.5, -3.0, 0.6, true, 1)
			vfx.kick(0.12)
			if not _ok(a): return
			for f in foes_near(a, p, 1.8):
				if not hit.has(f):
					hit[f] = true
					_apply(a, f, pw, sk))


func _buff(a: Unit, el: String, r: float) -> void:
	for f in allies_near(a, a.global_position, maxf(r, 6.0)) + [a]:
		if not _ok(f): continue
		f.buff = 8.0
		vfx.pillar(f.global_position, f.radius + 0.3, 3.0, el, 0.9)
		vfx.burst(f.global_position, Vfx.pal(el)[2], 16, 3.0, 0.2, 1.0, 2.5, f.radius, true, 1)
		vfx.number(f.at(1.1), "Công +25%", Color(1, 0.8, 0.4))


func _heal(a: Unit, pw: float, el: String, r: float, sk: Dictionary) -> void:
	var p = a.global_position
	vfx.ground(p, maxf(r, 4.0), 7, "Mộc" if el == "Độc" else el, 1.4, 0.1, 0.8)
	var list = allies_near(a, p, maxf(r, 7.0))
	if not list.has(a): list.append(a)
	for f in list:
		heal(f, f.st.hp * pw)
		if pw > 0.5: f.poison = 0.0
		vfx.burst(f.global_position, Color(0.55, 1.0, 0.6), 18, 2.5, 0.22, 1.1, 3.0, f.radius, true, 1)
	if sk.has("status"):
		for f in foes_near(a, p, r): _apply(a, f, 1.6 + pw, sk)


func _shield(a: Unit, pw: float, el: String, r: float) -> void:
	var list = allies_near(a, a.global_position, maxf(r, 6.0))
	if not list.has(a): list.append(a)
	for f in list:
		f.shield = maxf(f.shield, f.st.hp * pw * 0.6)
		if pw >= 1.0: heal(f, f.st.hp * 0.25)
		vfx.dome(f, f.radius + f.height * 0.5 + 0.2, el, 5.0)
		vfx.ground(f.global_position, f.radius + 1.0, 7, el, 0.8, 0.0, 1.0, f)


func _dash(a: Unit, tp: Vector3, pw: float, el: String, r: float, sk: Dictionary) -> void:
	if not _ok(a): return
	var o = a.global_position
	var d = Vector3(tp.x - o.x, 0, tp.z - o.z)
	var L = minf(9.0, d.length() + 2.5)
	var dir = d.normalized() if d.length() > 0.1 else -a.global_basis.z
	a.lunge()
	var hit = {}
	for i in 8:
		later(i * 0.03, func():
			if not _ok(a): return
			var p: Vector3 = g.resolve_p(o + dir * L * (i + 1) / 8.0, a.radius)
			a.global_position = Vector3(p.x, a.global_position.y, p.z)
			vfx.ground(a.global_position, 0.9, 5, el, 1.0, 0.0, 0.0, null, 0.6)
			vfx.burst(a.at(0.5), Vfx.pal(el)[1], 6, 2.0, 0.3, 0.35, 0.0, a.radius)
			for f in foes_near(a, a.global_position, r * 0.6 + 0.8):
				if not hit.has(f):
					hit[f] = true
					_apply(a, f, pw, sk)
					vfx.slash(f.global_position, dir, f.radius + 0.8, el))
	later(0.26, func(): vfx.shockwave(a.global_position, 2.5, el, 0.3))


func _rain(a: Unit, p: Vector3, pw: float, el: String, r: float, sk: Dictionary) -> void:
	var n: int = int(sk.get("hits", 8))
	var R = r * 1.5
	for i in n:
		later(0.1 + i * 0.11, func():
			var q = p + Vector3(randf_range(-R, R), 0, randf_range(-R, R))
			q.y = g.ground_h(q.x, q.z)
			vfx.beam(q + Vector3(randf_range(-2, 2), 12, randf_range(-2, 2)), q, 0.22, el, 0.18)
			later(0.12, func():
				vfx.shockwave(q, 1.8, el, 0.3)
				vfx.burst(q, Vfx.pal(el)[1], 10, 5.0, 0.25, 0.45, -8.0, 0.3, true)
				vfx.ground(q, 1.0, 5, el, 1.2, 0.0, 0.0, null, 0.6)
				vfx.kick(0.06)
				if not _ok(a): return
				for f in foes_near(a, q, 1.6): _apply(a, f, pw / (n * 0.45), sk)))


func _chain(a: Unit, t: Unit, pw: float, el: String, sk: Dictionary) -> void:
	if not _ok(a): return
	var cur: Unit = t if t and _ok(t) else null
	if cur == null:
		var fs = foes_near(a, a.global_position, 12.0)
		if fs.is_empty(): return
		cur = fs[0]
	var from = a.at(0.7)
	var hit = []
	for i in 5:
		if cur == null: break
		hit.append(cur)
		var tgt = cur
		var f0 = from
		var k = i
		later(i * 0.09, func():
			if not _ok(tgt) or not _ok(a): return
			vfx.lightning(f0, tgt.at(0.5), el, 0.22)
			vfx.light(tgt.at(0.5), Vfx.pal(el)[2], 2.5, 6.0, 0.15)
			_apply(a, tgt, pw * (1.0 - k * 0.12), sk))
		from = cur.at(0.5)
		var best: Unit = null
		var bd = 7.0
		for f in g.foes_of(a):
			if not _ok(f) or hit.has(f): continue
			var dd: float = f.global_position.distance_to(cur.global_position)
			if dd < bd: bd = dd; best = f
		cur = best
