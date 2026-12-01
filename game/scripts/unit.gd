class_name Unit
extends Node3D
## Any combatant: hero, ally beast, wild beast, dungeon enemy. Owns model, anims, stats, statuses, skills.

signal died(u: Unit)

var beast: Dictionary = {}
var sp: Dictionary = {}
var side = "wild"  # hero | ally | wild | enemy
var st: Dictionary = {}
var hp = 1.0
var element = "Kim"
var passive = ""
var is_hero = false
var is_boss = false
var dead = false
var radius = 0.6
var height = 1.5
var fly = 0.0
var meta: Dictionary = {}
# statuses
var poison = 0.0
var slow = 0.0
var stun = 0.0
var buff = 0.0
var shield = 0.0
var invuln = 0.0
# ai
var aggro = false
var home = Vector3.ZERO
var wander_to = Vector3.ZERO
var wander_t = 0.0
var atk_cd = 0.0
var skill_cd = 0.0
var skills: Array = []
var cds: Array = []
var cd_max: Array = []
var target: Unit = null
var vel = Vector3.ZERO
var yaw = 0.0
var revive_t = -1.0
var death_t = 0.0
var spawn_t = 0.0
# visuals
var model: Node3D
var ap: AnimationPlayer
var mat: ShaderMaterial
var _anim = ""
var _lock = 0.0
var _hurt = 0.0
var label: Label3D
var bar: MeshInstance3D
var bar_mat: ShaderMaterial
var rider: Unit = null
var riding_on: Unit = null

static var _models = {}


static func load_model(id: String) -> PackedScene:
	if not _models.has(id):
		_models[id] = load("res://assets/models/%s.glb" % id)
	return _models[id]


func setup_beast(b: Dictionary, s: String) -> void:
	beast = b
	side = s
	sp = DB.sp(b.sp)
	element = sp.element
	passive = str(b.passive)
	is_boss = sp.get("boss", false) == true
	st = DB.stats(b)
	hp = st.hp
	meta = DB.meta.get(b.sp, {})
	height = float(meta.get("height", sp.size * 0.8))
	radius = clampf(float(meta.get("width", 0.6)) * 0.6 + float(meta.get("length", 1.0)) * 0.18, 0.4, 3.0)
	fly = 0.6 if sp.get("fly", false) == true and not is_boss else 0.0
	_build_model(b.sp, b.get("shiny", false), float(b.get("hue", 0.0)))
	refresh_skills()
	_build_bars()


func setup_hero(key: String, lvl: int) -> void:
	is_hero = true
	side = "hero"
	element = "Kim"
	passive = "hero"
	st = DB.hero_stats(lvl)
	hp = st.hp
	height = 1.76
	radius = 0.45
	_build_model("hero_" + key, false, 0.0)


func set_level(lvl: int) -> void:
	var f = hp / st.hp
	st = DB.hero_stats(lvl)
	hp = st.hp * f


func restat() -> void:
	var f = hp / maxf(1.0, st.hp)
	st = DB.stats(beast)
	hp = st.hp * f


func _build_model(id: String, shiny: bool, hue: float) -> void:
	model = load_model(id).instantiate()
	add_child(model)
	mat = CreatureMat.make({"hue_shift": (hue + 0.5) if shiny else 0.0, "emit_energy": 1.2})
	CreatureMat.apply(model, mat)
	var aps = model.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0:
		ap = aps[0]
		for n in ["idle", "walk", "run", "ride", "fly"]:
			if ap.has_animation(n):
				ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		ap.playback_default_blend_time = 0.18
		play("idle")
	for m in model.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _build_bars() -> void:
	label = Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = true
	label.pixel_size = 0.0011
	label.font_size = 26
	label.outline_size = 8
	label.font = load("res://assets/fonts/BeVietnamPro-SemiBold.ttf")
	label.render_priority = 2
	var col = Color(1, 1, 1)
	if beast.get("shiny", false): col = Color(1, 0.7, 0.96)
	elif side == "enemy" or sp.get("aggressive", false): col = Color(1, 0.62, 0.55)
	label.modulate = col
	label.text = ("Lv%d " % int(beast.lvl) if side != "ally" else "") + DB.bname(beast) + (" ✦" if beast.get("shiny", false) else "")
	add_child(label)
	bar = MeshInstance3D.new()
	var q = QuadMesh.new()
	q.size = Vector2(1.0, 0.1)
	bar.mesh = q
	bar_mat = ShaderMaterial.new()
	bar_mat.shader = preload("res://shaders/hpbar.gdshader")
	bar_mat.set_shader_parameter("col", Color(0.36, 1, 0.54) if side == "ally" else (Color(1, 0.35, 0.29) if side == "enemy" else Color(1, 0.8, 0.29)))
	bar_mat.render_priority = 1
	bar.material_override = bar_mat
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bar)
	var top = height + fly + 0.35
	bar.position.y = top
	label.position.y = top + 0.2
	show_bars(side != "ally")


func show_bars(v: bool) -> void:
	if label: label.visible = v
	if bar: bar.visible = v


func refresh_skills() -> Array:
	var prev = {}
	for k in skills: prev[k.id] = true
	var old = {}
	for i in skills.size(): old[skills[i].id] = cds[i]
	var lv = 99 if is_boss else int(beast.lvl)
	skills = []
	for sk in DB.skills.get(beast.sp, []):
		if int(sk.unlock) <= lv: skills.append(sk)
	cds = []
	cd_max = []
	var learned = []
	for sk in skills:
		cds.append(old.get(sk.id, 0.0))
		cd_max.append(skill_cd_of(sk, int(beast.lvl)) * (0.88 if passive == "toc" else 1.0))
		if not prev.is_empty() and not prev.has(sk.id): learned.append(sk.name)
	return learned


static func skill_cd_of(sk: Dictionary, lvl: int) -> float:
	return float(sk.cd) * maxf(0.7, 1.0 - maxf(0, lvl - int(sk.unlock)) * 0.008)


static func skill_power(sk: Dictionary, lvl: int) -> float:
	return float(sk.power) * (1.0 + maxf(0, lvl - int(sk.unlock)) * 0.03)


func ready_skill(auto: bool) -> int:
	if skill_cd > 0.0 or skills.is_empty(): return -1
	var top = skills.size() - 1 if (auto and side == "ally" and not is_boss) else skills.size()
	var order = range(skills.size())
	if auto and side != "ally": order.shuffle()
	else: order.reverse()
	for i in order:
		if i < top and cds[i] <= 0.0: return i
	return -1


func use_skill(i: int, mult := 1.0) -> void:
	cds[i] = cd_max[i] * mult
	skill_cd = 0.8


func cd_frac() -> float:
	var best = 1.0
	for i in cds.size(): best = minf(best, maxf(0.0, cds[i]) / cd_max[i])
	return best if cds.size() else 1.0


func move_speed() -> float:
	return float(st.spd) * (0.55 if slow > 0.0 else 1.0) * (0.8 if is_boss else 1.0)


func alive() -> bool:
	return not dead


func set_hp(v: float) -> void:
	hp = clampf(v, 0.0, float(st.hp))


func play(n: String, lock := 0.0, speed := 1.0) -> void:
	if ap == null: return
	if not ap.has_animation(n):
		if n == "run" and ap.has_animation("walk"): n = "walk"
		elif n == "cast" and ap.has_animation("attack"): n = "attack"
		else: return
	if _lock > 0.0 and lock <= 0.0: return
	if lock > 0.0:
		_lock = lock
		ap.play(n, 0.08, speed)
		ap.seek(0.0, true)
		_anim = n
		return
	if _anim != n:
		ap.play(n, -1, speed)
		_anim = n
	ap.speed_scale = speed


func flash() -> void:
	_hurt = 1.0
	if not is_hero and _lock <= 0.0 and randf() < 0.5:
		play("hurt", 0.25)


func face(dx: float, dz: float) -> void:
	if absf(dx) + absf(dz) > 1e-3:
		yaw = atan2(-dx, -dz)


func lunge() -> void:
	play("attack", 0.45, 1.2)


func cast_anim() -> void:
	play("cast", 0.6)


## visual + status tick. ground: terrain height under unit
func tick(dt: float, ground: float) -> void:
	atk_cd -= dt
	skill_cd -= dt
	for i in cds.size(): cds[i] -= dt
	_lock -= dt
	invuln = maxf(0.0, invuln - dt)
	buff = maxf(0.0, buff - dt)
	slow = maxf(0.0, slow - dt)
	stun = maxf(0.0, stun - dt)
	_hurt = maxf(0.0, _hurt - dt * 6.0)
	if mat:
		mat.set_shader_parameter("hurt", _hurt)
	var spd = Vector2(vel.x, vel.z).length()
	if riding_on == null:
		position = Vector3(position.x, ground + fly + (sin(Time.get_ticks_msec() * 0.003 + radius) * 0.12 if fly > 0.0 else 0.0), position.z)
	rotation.y = lerp_angle(rotation.y, yaw, minf(1.0, dt * 10.0))
	if dead:
		return
	if riding_on:
		play("ride_run" if spd > 3.0 else "ride")
	elif rider:
		play("run" if spd > 3.0 else ("walk" if spd > 0.4 else "idle"), 0.0, clampf(spd / 6.0, 0.7, 1.5) if spd > 0.4 else 1.0)
	else:
		var run = spd > move_speed() * 0.65
		play(("run" if run else "walk") if spd > 0.35 else "idle", 0.0, clampf(spd / (move_speed() * (1.0 if run else 0.5)), 0.6, 1.6) if spd > 0.35 else 1.0)
	if bar_mat:
		bar_mat.set_shader_parameter("v", hp / float(st.hp))
		bar_mat.set_shader_parameter("sh", minf(1.0, shield / float(st.hp)))


func die() -> void:
	dead = true
	death_t = 0.0
	_lock = 0.0
	play("die", 2.0)
	show_bars(false)
	died.emit(self)


func revive(frac: float) -> void:
	dead = false
	visible = true
	hp = float(st.hp) * frac
	poison = 0.0; slow = 0.0; stun = 0.0
	_lock = 0.0
	if mat: mat.set_shader_parameter("dissolve", 0.0)
	play("idle")
	show_bars(side != "ally")


func set_dissolve(k: float) -> void:
	if mat: mat.set_shader_parameter("dissolve", k)


func at(h := 0.5) -> Vector3:
	return global_position + Vector3(0, height * h, 0)
