extends Node3D
## Runtime: world, hero, camera, companions, mount, wild spawns, AI, capture, rewards. Port of Game.ts.

const BOSS := {"bamboo": "boss_truc", "swamp": "boss_dam", "volcano": "boss_lua"}
const DUN_LV := {"bamboo": 7, "swamp": 15, "volcano": 23}

var quality = 2
var world: World
var atmo: Atmo
var vfx: Vfx
var combat: Combat
var ui
var modes
var hero: Unit
var cam: Camera3D
var cam_yaw = 0.0
var cam_pitch = -0.32
var cam_dist = 9.0
var cam_pos = Vector3.ZERO
var allies: Array = []   # fighter Units
var mount_u: Unit = null
var riding = false
var wilds: Array = []
var enemies: Array = []  # dungeon/arena foes
var hero_cds: Array = []
var hero_target: Unit = null
var biome = "town"
var mode = "world"  # world | dungeon | duel
var spawn_t = 0.0
var save_t = 0.0
var cloud_t = 0
var lure_t = 0.0
var speed_t = 0.0
var capturing = false
var move_in = Vector2.ZERO
var touch_cam = Vector2.ZERO
var paused = false
var _rmb = false
var _prompt_key = ""


func _ready() -> void:
	quality = int(GS.settings.quality)
	if OS.has_feature("web") or OS.has_feature("mobile"): quality = mini(quality, 1)
	_inputs()
	atmo = Atmo.new(); add_child(atmo); atmo.setup(quality)
	vfx = Vfx.new(); add_child(vfx); vfx.setup(quality)
	world = World.new(); add_child(world); world.build(quality)
	combat = Combat.new(self)
	modes = preload("res://scripts/modes.gd").new(self)
	cam = Camera3D.new(); cam.far = 700.0; cam.fov = 62.0; add_child(cam); cam.current = true
	ui = preload("res://scripts/ui.gd").new(); ui.g = self; add_child(ui)
	if not GS.load_local():
		ui.title()
		paused = true
	else:
		start()


func start() -> void:
	paused = false
	atmo.t = float(GS.s.get("time", 0.32))
	hero = Unit.new(); add_child(hero)
	hero.setup_hero(GS.s.hero, GS.s.lvl)
	var p: Array = GS.s.get("pos", [0, 0, 6])
	hero.position = Vector3(p[0], ground_h(p[0], p[2]), p[2])
	if tkind(hero.position.x, hero.position.z) != "ground": hero.position = world.SPOTS.spawn
	cam_pos = hero.position
	hero_cds = []
	for sk in DB.hero_skills: hero_cds.append(0.0)
	spawn_team()
	GS.sanct_tick()
	ui.hud()
	_cloud_boot()


func _cloud_boot() -> void:
	if OS.get_environment("LTKD_OFFLINE") != "": return
	if await GS.cloud_load():
		ui.toast("Đã tải bản lưu mới hơn từ máy chủ", "good")
		discard(hero); hero = null
		start()
	elif GS.online:
		ui.toast("Đã kết nối máy chủ (%s)" % GS.store)


func _inputs() -> void:
	var map = {"move_f": [KEY_W, KEY_UP], "move_b": [KEY_S, KEY_DOWN], "move_l": [KEY_A, KEY_LEFT], "move_r": [KEY_D, KEY_RIGHT],
		"sprint": [KEY_SHIFT], "attack": [KEY_J, KEY_SPACE], "capture": [KEY_F], "ride": [KEY_R], "skill_q": [KEY_Q], "skill_e": [KEY_E],
		"menu_team": [KEY_TAB, KEY_T], "menu_bag": [KEY_I, KEY_B], "menu_map": [KEY_M], "menu_dex": [KEY_K], "pause": [KEY_ESCAPE], "help": [KEY_H]}
	for i in 8: map["hs%d" % (i + 1)] = [KEY_1 + i]
	for a in map:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
			for k in map[a]:
				var e = InputEventKey.new(); e.physical_keycode = k; InputMap.action_add_event(a, e)
	var pads = {"attack": JOY_BUTTON_X, "capture": JOY_BUTTON_Y, "ride": JOY_BUTTON_B, "skill_q": JOY_BUTTON_LEFT_SHOULDER, "skill_e": JOY_BUTTON_RIGHT_SHOULDER, "menu_team": JOY_BUTTON_BACK, "pause": JOY_BUTTON_START}
	for a in pads:
		var e = InputEventJoypadButton.new(); e.button_index = pads[a]; InputMap.action_add_event(a, e)


# Units can still be captured by queued combat lambdas; free them only after those expire.
func discard(u) -> void:
	if u == null or not is_instance_valid(u): return
	u.dead = true
	u.visible = false
	u.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().create_timer(2.5).timeout.connect(u.queue_free)


# ---------------- team ----------------
func spawn_team() -> void:
	for a in allies: discard(a)
	allies = []
	for uid in GS.s.fighters:
		var b = GS.beast(uid)
		if b.is_empty(): continue
		var u = Unit.new(); add_child(u)
		u.setup_beast(b, "ally")
		u.position = resolve_p(hero.position + Vector3(randf_range(-2, 2), 0, 2.5), u.radius)
		u.died.connect(_on_died)
		allies.append(u)
	if riding: dismount(true)


func team_units() -> Array:
	var out = allies.duplicate()
	if mount_u: out.append(mount_u)
	return out


func foes_of(u: Unit) -> Array:
	if u.side == "hero" or u.side == "ally":
		return enemies if mode != "world" else wilds
	return team_units() + ([hero] if mode != "duel" else [])


func allies_of(u: Unit) -> Array:
	if u.side == "hero" or u.side == "ally": return team_units() + [hero]
	return enemies if mode != "world" else wilds


# ---------------- mount ----------------
func toggle_ride() -> void:
	if riding: dismount(); return
	if mode != "world": ui.toast("Không thể cưỡi trong phụ bản/đấu trường"); return
	var b = GS.beast(GS.s.get("mount", ""))
	if b.is_empty(): ui.toast("Chưa chọn thú cưỡi (menu Linh Thú)"); return
	var spd: Dictionary = DB.sp(b.sp)
	if spd.get("mount") == null: ui.toast("%s không cưỡi được" % DB.bname(b)); return
	mount_u = Unit.new(); add_child(mount_u)
	mount_u.setup_beast(b, "ally")
	mount_u.show_bars(false)
	mount_u.position = hero.position
	mount_u.yaw = hero.yaw
	mount_u.died.connect(_on_died)
	mount_u.rider = hero
	hero.riding_on = mount_u
	riding = true
	vfx.burst(hero.position + Vector3(0, 1, 0), Vfx.pal(mount_u.element)[1], 30, 4.0, 0.3, 0.7, 1.0, 1.2, true, 1)
	vfx.ground(hero.position, 2.5, 7, mount_u.element, 0.8)
	ui.toast("Cưỡi %s" % DB.bname(b))


func dismount(silent := false) -> void:
	if mount_u:
		vfx.burst(mount_u.position + Vector3(0, 1, 0), Vfx.pal(mount_u.element)[1], 20, 3.0, 0.3, 0.6, 1.0, 1.0, true, 1)
		discard(mount_u)
	mount_u = null
	riding = false
	if hero:
		hero.riding_on = null
		hero.position.y = ground_h(hero.position.x, hero.position.z)
	if not silent: ui.toast("Xuống thú")


func mount_terrain() -> String:
	if not riding or mount_u == null: return ""
	var m = mount_u.sp.get("mount")
	return str(m.terrain) if m is Dictionary and m.terrain != null else ""


# ---------------- loop ----------------
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_RIGHT: _rmb = e.pressed
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed: cam_dist = maxf(3.5, cam_dist * 0.9)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed: cam_dist = minf(24.0, cam_dist * 1.1)
		elif e.button_index == MOUSE_BUTTON_LEFT and e.pressed and not paused: do_attack()
	elif e is InputEventMouseMotion and _rmb:
		cam_yaw -= e.relative.x * 0.006
		cam_pitch = clampf(cam_pitch - e.relative.y * 0.004, -1.2, 0.15)
	if paused or hero == null: return
	if e.is_action_pressed("attack"): do_attack()
	elif e.is_action_pressed("capture"): context_action()
	elif e.is_action_pressed("ride"): toggle_ride()
	elif e.is_action_pressed("skill_q"): beast_skill(0)
	elif e.is_action_pressed("skill_e"): beast_skill(1)
	elif e.is_action_pressed("menu_team"): ui.open("team")
	elif e.is_action_pressed("menu_bag"): ui.open("bag")
	elif e.is_action_pressed("menu_map"): ui.open("map")
	elif e.is_action_pressed("menu_dex"): ui.open("dex")
	elif e.is_action_pressed("help"): ui.open("help")
	elif e.is_action_pressed("pause"): ui.open("pause")
	else:
		for i in 8:
			if e.is_action_pressed("hs%d" % (i + 1)): hero_skill(i)


func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	if hero == null or paused:
		atmo.update(dt * 0.2, cam.global_position if cam else Vector3.ZERO)
		if hero == null and cam:
			cam_yaw += dt * 0.05
			cam.global_position = Vector3(sin(cam_yaw) * 60, 30, cos(cam_yaw) * 60)
			cam.look_at(Vector3(0, 4, 0))
		return
	if vfx.hitstop > 0.0:
		vfx.hitstop -= dt
		dt *= 0.08
	GS.s.playT = float(GS.s.get("playT", 0)) + dt
	lure_t = maxf(0, lure_t - dt); speed_t = maxf(0, speed_t - dt)
	_move_hero(dt)
	_update_allies(dt)
	_update_mount(dt)
	if mode == "world":
		_update_wilds(dt)
		spawn_t -= dt
		if spawn_t <= 0.0: spawn_t = 0.35; _try_spawn()
	modes.update(dt)
	combat.update(dt)
	_status_tick(dt)
	hero.tick(dt, ground_h(hero.position.x, hero.position.z))
	for i in hero_cds.size(): hero_cds[i] -= dt
	var nb = world.biome_at(hero.position.x, hero.position.z) if mode == "world" else biome
	if nb != biome:
		biome = nb
		ui.banner(DB.BIOME_NAME.get(biome, biome), "Linh thú Lv %d–%d" % [level_at(hero.position), level_at(hero.position) + 2] if biome != "town" else "An toàn")
	atmo.set_biome(biome)
	atmo.update(dt, hero.position)
	world.set_grass_center(hero.position)
	_camera(dt)
	_prompt()
	save_t += dt
	if save_t > 15.0:
		save_t = 0.0
		snapshot()
		GS.write_local()
		GS.sanct_tick()
		cloud_t += 1
		if cloud_t >= 4:
			cloud_t = 0
			GS.cloud_save()


func snapshot() -> void:
	if mode == "world": GS.s.pos = [hero.position.x, 0, hero.position.z]
	GS.s.time = atmo.t


func level_at(p: Vector3) -> int:
	var r = maxf(0.0, Vector2(p.x, p.z).length() - World.TOWN_R)
	match world.biome_at(p.x, p.z):
		"bamboo": return maxi(1, roundi(1 + r / 13.0))
		"swamp": return maxi(1, roundi(8 + r / 12.0))
		"volcano": return maxi(1, roundi(15 + r / 11.0))
	return 1


func _input_dir() -> Vector2:
	var v = Input.get_vector("move_l", "move_r", "move_f", "move_b")
	var jv = Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if jv.length() > 0.2: v = jv
	if move_in.length() > 0.05: v = move_in
	return v.limit_length(1.0)


func _move_hero(dt: float) -> void:
	var v = _input_dir()
	var rs = Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if rs.length() > 0.2:
		cam_yaw -= rs.x * dt * 2.5
		cam_pitch = clampf(cam_pitch - rs.y * dt * 1.5, -1.2, 0.15)
	cam_yaw -= touch_cam.x * 0.006; cam_pitch = clampf(cam_pitch - touch_cam.y * 0.004, -1.2, 0.15); touch_cam = Vector2.ZERO
	if hero.dead or capturing or (mode == "duel"):
		hero.vel = Vector3.ZERO
		return
	var fwd = Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	var right = Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
	var dir = right * v.x - fwd * v.y
	var spd: float = hero.st.spd
	if riding and mount_u: spd = mount_u.st.spd * float(mount_u.sp.mount.speed) * 1.4
	if Input.is_action_pressed("sprint") and not riding: spd *= 1.35
	if hero.slow > 0: spd *= 0.6
	if speed_t > 0: spd *= 1.4
	var p = hero.position
	var kind = tkind(p.x, p.z)
	var mt = mount_terrain()
	if kind == "water" and mt != "water" and mt != "fly": spd *= 0.55
	var target_v = dir * spd
	hero.vel = hero.vel.lerp(target_v, minf(1.0, dt * (8.0 if dir.length() > 0.05 else 10.0)))
	if hero.vel.length() > 0.05:
		var np = p + hero.vel * dt
		var nk = tkind(np.x, np.z)
		var blocked = (nk == "lava" and mt != "lava" and mt != "fly") or (nk == "wall" and mt != "fly")
		if blocked:
			hero.vel *= 0.0
		else:
			np = resolve_p(np, 0.8 if riding else 0.45)
			hero.position = Vector3(np.x, p.y, np.z)
		if dir.length() > 0.05: hero.face(dir.x, dir.z)
	if riding and mount_u:
		mount_u.vel = hero.vel
		mount_u.yaw = hero.yaw


func _update_mount(dt: float) -> void:
	if not riding or mount_u == null: return
	mount_u.position.x = hero.position.x; mount_u.position.z = hero.position.z
	mount_u.tick(dt, ground_h(hero.position.x, hero.position.z) + (0.8 if mount_terrain() == "fly" else 0.0))
	var seat: Array = mount_u.meta.get("seat", [0, mount_u.height * 0.65, 0])
	var hip: float = float(DB.meta.get("hero_" + str(GS.s.hero), {}).get("hip", [0, 0.95, 0])[1])
	var sp = mount_u.global_transform * Vector3(seat[0], seat[1], seat[2])
	hero.position = sp - Vector3(0, hip - 0.12, 0)
	hero.rotation.y = mount_u.rotation.y


func _camera(dt: float) -> void:
	var focus = hero.position + Vector3(0, 1.6 if not riding else 2.4, 0)
	cam_pos = cam_pos.lerp(focus, minf(1.0, dt * 9.0))
	var d = cam_dist * (1.25 if riding else 1.0)
	var off = Vector3(sin(cam_yaw) * cos(cam_pitch), -sin(cam_pitch), cos(cam_yaw) * cos(cam_pitch)) * d
	var cp = cam_pos + off
	if mode == "world":
		for i in range(2, 10):
			var sp: Vector3 = cam_pos + off * (i / 9.0)
			if sp.y < ground_h(sp.x, sp.z) + 4.0 and world.resolve(sp, 0.35).distance_squared_to(sp) > 1e-4:
				cp = cam_pos + off * maxf(0.3, (i - 1.5) / 9.0)
				break
	var gh = ground_h(cp.x, cp.z) + 0.8
	if cp.y < gh: cp.y = gh
	var sh = vfx.shake * (1.0 if GS.settings.shake else 0.0)
	cp += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * sh * 0.35
	cam.global_position = cp
	cam.look_at(cam_pos, Vector3.UP)


# ---------------- combat input ----------------
func nearest_foe(p: Vector3, r: float, list: Array) -> Unit:
	var best: Unit = null
	var bd = r
	for u in list:
		if u.dead: continue
		var d: float = u.global_position.distance_to(p)
		if d < bd: bd = d; best = u
	return best


func pick_target() -> Unit:
	var list: Array = enemies if mode != "world" else wilds
	if hero_target and is_instance_valid(hero_target) and not hero_target.dead and hero_target.global_position.distance_to(hero.position) < 13.0:
		return hero_target
	hero_target = nearest_foe(hero.position, 12.0, list)
	return hero_target


func do_attack() -> void:
	if hero.dead or capturing or mode == "duel" or hero.atk_cd > 0.0: return
	var t = pick_target()
	if t == null: ui.toast("Không có mục tiêu gần"); return
	hero.atk_cd = 0.38
	combat.basic(hero, t)
	_aggro(t)


func hero_skill(i: int) -> void:
	if hero.dead or capturing or mode == "duel": return
	var sk: Dictionary = DB.hero_skills[i]
	if int(sk.unlock) > int(GS.s.lvl): ui.toast("Mở ở Lv%d" % int(sk.unlock)); return
	if hero_cds[i] > 0.0: return
	var t = pick_target()
	var support: bool = sk.kind in ["heal", "shield", "buff"]
	if t == null and not support: ui.toast("Không có mục tiêu gần"); return
	hero_cds[i] = Unit.skill_cd_of(sk, int(GS.s.lvl))
	if sk.kind == "heal": hero.slow = 0.0; hero.poison = 0.0
	var s2 = sk.duplicate(); s2.el = sk.get("el", "Kim")
	combat.cast(hero, s2, t, int(GS.s.lvl))
	if t: _aggro(t)
	ui.skill_flash(i)


func beast_skill(i: int) -> void:
	if i >= allies.size(): return
	var a: Unit = allies[i]
	if a.dead: ui.toast("%s đã kiệt sức" % DB.bname(a.beast)); return
	var k = a.ready_skill(false)
	if k < 0: ui.toast("Kỹ năng đang hồi"); return
	var t = pick_target()
	var sk: Dictionary = a.skills[k]
	if t == null and not (sk.kind in ["heal", "shield", "buff"]): ui.toast("Không có mục tiêu gần"); return
	a.use_skill(k)
	combat.cast(a, sk, t, int(a.beast.lvl))
	ui.toast("%s: %s" % [DB.bname(a.beast), sk.name], "skill")
	if t: _aggro(t)


func _aggro(t: Unit) -> void:
	if t.side == "wild": t.aggro = true


func on_hit(t: Unit, a: Unit, _dmg: float) -> void:
	if t.side == "wild":
		t.aggro = true
		for w in wilds:
			if w != t and not w.dead and w.beast.sp == t.beast.sp and w.global_position.distance_to(t.global_position) < 9.0:
				w.aggro = true
		if a.side != "wild" and (t.target == null or randf() < 0.3): t.target = a


func _on_died(u: Unit) -> void:
	if u == hero: return
	if u.side == "wild": _wild_defeated(u)
	elif u.side == "enemy": modes.enemy_down(u)
	elif u.side == "ally":
		u.revive_t = 20.0
		ui.toast("%s kiệt sức" % DB.bname(u.beast), "warn")
		if u == mount_u: dismount(true)


func _status_tick(dt: float) -> void:
	var all = [hero] + allies + wilds + enemies
	for u in all:
		if u.dead or u.poison <= 0.0: continue
		u.poison -= dt
		u.set_meta("pt", float(u.get_meta("pt", 0.0)) + dt)
		if float(u.get_meta("pt")) >= 1.0:
			u.set_meta("pt", 0.0)
			var d = maxf(1.0, roundf(u.st.hp * 0.03))
			u.set_hp(u.hp - d)
			vfx.number(u.at(1.0), "%d" % int(d), Color(0.7, 0.4, 1.0))
			vfx.burst(u.at(0.6), Color(0.6, 0.3, 0.9), 6, 1.5, 0.2, 0.6, 1.0, u.radius)
			if u.hp <= 0.0:
				if u == hero: hero_down()
				else: u.die()
	# hero regen / poison water
	if not hero.dead:
		var k = tkind(hero.position.x, hero.position.z)
		if k == "water" and biome == "swamp" and mount_terrain() != "water" and mount_terrain() != "fly":
			hero.set_hp(hero.hp - hero.st.hp * 0.04 * dt)
			if hero.hp <= 0.0: hero_down()
		elif nearest_foe(hero.position, 14.0, wilds + enemies) == null:
			hero.set_hp(hero.hp + hero.st.hp * 0.015 * dt)
		if hero.hp <= 0.0 and not hero.dead: hero_down()


func hero_down() -> void:
	if hero.dead: return
	if mode != "world":
		modes.fail("Bạn đã gục ngã")
		hero.hp = hero.st.hp * 0.5
		return
	var lost = int(GS.s.gold * 0.1)
	GS.s.gold -= lost
	ui.banner("Gục ngã", "Mất %d linh thạch, hồi sinh tại thành" % lost)
	if riding: dismount(true)
	hero.position = world.SPOTS.spawn
	hero.hp = hero.st.hp
	hero.invuln = 3.0
	for w in wilds: w.aggro = false; w.target = null
	vfx.ground(hero.position, 2.5, 7, "Quang", 1.5)


# ---------------- allies AI ----------------
func _update_allies(dt: float) -> void:
	var foes: Array = enemies if mode != "world" else wilds
	for i in allies.size():
		var a: Unit = allies[i]
		if a.dead:
			a.death_t += dt
			a.set_dissolve(clampf((a.death_t - 1.0) / 1.0, 0.0, 1.0))
			if a.death_t > 2.0: a.visible = false
			if mode == "world":
				a.revive_t -= dt
				if a.revive_t <= 0.0:
					a.revive(0.5)
					a.position = resolve_p(hero.position + Vector3(1.5, 0, 2), a.radius)
					vfx.ground(a.position, 2.0, 7, a.element, 1.0)
			continue
		if a.stun > 0.0:
			a.vel = Vector3.ZERO
			a.tick(dt, ground_h(a.position.x, a.position.z)); continue
		var t: Unit = a.target
		if t == null or not is_instance_valid(t) or t.dead or t.global_position.distance_to(hero.position) > 18.0:
			t = null
			if hero_target and is_instance_valid(hero_target) and not hero_target.dead and (hero_target.aggro or mode != "world"):
				t = hero_target
			else:
				for f in foes:
					if f.dead: continue
					if (f.aggro or mode != "world") and f.global_position.distance_to(hero.position) < 14.0:
						t = f; break
			a.target = t
		var goal: Vector3
		var stop = 0.6
		if t:
			var rng: float = (float(a.sp.get("range", 6.0)) if a.sp.get("ranged", false) else a.radius + t.radius + 1.2)
			goal = t.global_position
			stop = rng * 0.85
			var d = a.global_position.distance_to(t.global_position)
			if d <= rng and a.atk_cd <= 0.0 and mode != "duel_wait":
				a.atk_cd = 1.0 / maxf(0.3, float(a.sp.get("attackRate", 1.0)))
				combat.basic(a, t)
			var k = a.ready_skill(true)
			if k >= 0 and d <= 12.0 and randf() < dt * 2.0:
				a.use_skill(k)
				combat.cast(a, a.skills[k], t, int(a.beast.lvl))
		else:
			var side = -1.0 if i % 2 == 0 else 1.0
			var back = Vector3(sin(hero.rotation.y), 0, cos(hero.rotation.y))
			var right = Vector3(cos(hero.rotation.y), 0, -sin(hero.rotation.y))
			goal = hero.position + back * (2.6 + i * 0.8) + right * side * 2.0
			stop = 0.5
		_steer(a, goal, stop, dt, a.move_speed() * (1.6 if goal.distance_to(a.position) > 8.0 else 1.0))
		if t and a.vel.length() < 0.3: a.face(t.global_position.x - a.position.x, t.global_position.z - a.position.z)
		if a.position.distance_to(hero.position) > 40.0 and mode == "world":
			a.position = resolve_p(hero.position + Vector3(2, 0, 2), a.radius)
		a.tick(dt, ground_h(a.position.x, a.position.z))


func can_walk(u: Unit, p: Vector3) -> bool:
	var k = tkind(p.x, p.z)
	if k == "ground": return true
	if u.fly > 0.0 or u.is_boss: return k != "wall" or u.fly > 0.0
	var m = u.sp.get("mount")
	var tr: String = str(m.terrain) if m is Dictionary and m.terrain != null else ""
	if k == "water": return tr == "water" or u.side == "ally"
	if k == "lava": return tr == "lava" or u.element == "Hỏa"
	return false


func _steer(u: Unit, goal: Vector3, stop: float, dt: float, spd: float) -> void:
	var d = Vector3(goal.x - u.position.x, 0, goal.z - u.position.z)
	var L = d.length()
	var want = Vector3.ZERO
	if L > stop:
		want = d / L * spd * clampf((L - stop) / 1.5, 0.3, 1.0)
	u.vel = u.vel.lerp(want, minf(1.0, dt * 6.0))
	if u.vel.length() > 0.05:
		var np: Vector3 = u.position + u.vel * dt
		if can_walk(u, np):
			np = resolve_p(np, u.radius)
			u.position.x = np.x; u.position.z = np.z
		else:
			u.vel *= 0.3
		u.face(u.vel.x, u.vel.z)


# ---------------- wilds ----------------
func _try_spawn() -> void:
	var alive = 0
	for w in wilds: if not w.dead: alive += 1
	if alive >= (18 if quality >= 1 else 12): return
	var p = world.random_ground(hero.position, 20.0, 42.0)
	if p == Vector3.INF or Vector2(p.x, p.z).length() < World.TOWN_R + 5.0: return
	var b = world.biome_at(p.x, p.z)
	if b == "town": return
	var pool = []
	var tot = 0.0
	for id in DB.biome_species(b):
		var s: Dictionary = DB.sp(id)
		if s.get("boss", false): continue
		var wgt = pow(1.0 / float(s.rarity), 0.4 if lure_t > 0 else 1.5) * (3.0 if atmo.is_night() and s.element == "Quang" else 1.0)
		pool.append([id, wgt]); tot += wgt
	if pool.is_empty(): return
	var r = randf() * tot
	var pick: String = pool[0][0]
	for e in pool:
		r -= e[1]
		if r <= 0.0: pick = e[0]; break
	var lv = maxi(1, level_at(p) + randi_range(-1, 1))
	var n = 2 if DB.sp(pick).get("aggressive", false) and randf() < 0.4 else 1
	for i in n:
		var q = resolve_p(p + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), 1.0)
		spawn_wild(pick, lv, q)


func spawn_wild(id: String, lv: int, p: Vector3, side := "wild") -> Unit:
	var b = DB.make_beast(id, lv)
	var u = Unit.new(); add_child(u)
	u.setup_beast(b, side)
	u.position = Vector3(p.x, ground_h(p.x, p.z), p.z)
	u.home = u.position
	u.yaw = randf() * TAU
	u.died.connect(_on_died)
	u.spawn_t = 0.0
	if side == "wild":
		wilds.append(u)
		GS.dex_mark(id, false)
		if b.shiny: ui.toast("Cảm nhận linh khí dị thường: %s ✦ xuất hiện!" % DB.bname(b), "gold")
	else:
		enemies.append(u)
		u.aggro = true
	return u


func _update_wilds(dt: float) -> void:
	for i in range(wilds.size() - 1, -1, -1):
		var w: Unit = wilds[i]
		if w.dead:
			w.death_t += dt
			w.set_dissolve(clampf((w.death_t - 0.9) / 1.0, 0.0, 1.0))
			if w.death_t > 2.0: w.visible = false
			if w.death_t > 4.0:
				discard(w); wilds.remove_at(i)
			continue
		var dh = w.position.distance_to(hero.position)
		if dh > 62.0 and not w.aggro:
			discard(w); wilds.remove_at(i); continue
		var in_town = Vector2(hero.position.x, hero.position.z).length() < World.TOWN_R
		if not w.aggro and w.sp.get("aggressive", false) and dh < 6.5 and not in_town and hero.invuln <= 0.0 and not riding:
			w.aggro = true
			ui.toast("%s tấn công!" % DB.bname(w.beast), "warn")
		if w.aggro and (w.position.distance_to(w.home) > 26.0 or Vector2(w.position.x, w.position.z).length() < World.TOWN_R):
			w.aggro = false; w.target = null; w.hp = w.st.hp
		if w.stun > 0.0 or capturing and w == _cap_target:
			w.vel = Vector3.ZERO; w.tick(dt, ground_h(w.position.x, w.position.z)); continue
		if w.aggro:
			var t: Unit = w.target
			if t == null or not is_instance_valid(t) or t.dead: t = hero if not hero.dead else null
			for a in allies:
				if not a.dead and a.position.distance_to(w.position) < (t.position.distance_to(w.position) if t else 99.0) - 2.0 and randf() < 0.02: t = a
			w.target = t
			if t:
				var rng: float = (float(w.sp.get("range", 6.0)) if w.sp.get("ranged", false) else w.radius + t.radius + 1.2)
				var d = w.position.distance_to(t.position)
				_steer(w, t.position, rng * 0.85, dt, w.move_speed())
				if d <= rng and w.atk_cd <= 0.0:
					w.atk_cd = 1.0 / maxf(0.3, float(w.sp.get("attackRate", 1.0))) * 1.25
					if t == hero and hero.invuln > 0.0: pass
					else: combat.basic(w, t)
				var k = w.ready_skill(true)
				if k >= 0 and d < 10.0 and randf() < dt * 0.8:
					w.use_skill(k, 1.4)
					combat.cast(w, w.skills[k], t, int(w.beast.lvl))
				if w.vel.length() < 0.3: w.face(t.position.x - w.position.x, t.position.z - w.position.z)
		else:
			w.hp = minf(w.st.hp, w.hp + w.st.hp * 0.02 * dt)
			w.wander_t -= dt
			if w.wander_t <= 0.0:
				w.wander_t = randf_range(2.5, 6.5)
				w.wander_to = w.home + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5)) if randf() < 0.7 else w.position
			_steer(w, w.wander_to, 0.4, dt, w.move_speed() * 0.35)
		w.tick(dt, ground_h(w.position.x, w.position.z))


func _wild_defeated(u: Unit) -> void:
	var lv = int(u.beast.lvl)
	var r = int(u.sp.rarity)
	var gold = roundi((4 + lv * 2) * (1 + (r - 1) * 0.5))
	GS.s.gold += gold
	var res: String = str(u.sp.get("produce", "linhThao"))
	var rc = randi_range(1, 2)
	GS.s.res[res] = int(GS.s.res.get(res, 0)) + rc
	var drops = ["+%d linh thạch" % gold, "+%d %s" % [rc, DB.res_name.get(res, res)]]
	gain_xp(8 + lv * 4 * r)
	if randf() < 0.09 + r * 0.02:
		var tier = 3 if randf() < 0.08 * r else (2 if randf() < 0.3 else 1)
		GS.s.eggs.append({"id": GS.rid(), "el": u.element, "tier": tier})
		drops.append("Linh Trứng %s" % u.element)
	var mats = {"bamboo": "ngocTruc", "swamp": "docNang", "volcano": "hoaTam"}
	if randf() < 0.35 and mats.has(biome) and DB.items.has(mats[biome]):
		GS.add_item(mats[biome], 1); drops.append(DB.items[mats[biome]].name)
	if biome == "volcano" and randf() < 0.012 * r and DB.items.has("vayRong"):
		GS.add_item("vayRong", 1); drops.append(DB.items.vayRong.name)
	if randf() < 0.15:
		var pool = []
		for it in DB.item_list:
			if int(it.get("price", 0)) > 0 and int(it.rarity) <= mini(3, r) and it.cat != "ruong": pool.append(it.id)
		if pool.size():
			var id: String = pool[randi() % pool.size()]
			GS.add_item(id, 1); drops.append(DB.items[id].name)
	if randf() < 0.06 and DB.items.has("tuiVang"): GS.add_item("tuiVang", 1); drops.append(DB.items.tuiVang.name)
	if randf() < 0.03 + 0.01 * r:
		var ch = "ruongNgoc" if r >= 4 else ("ruongDong" if r >= 3 else "ruongGo")
		GS.add_item(ch, 1); drops.append(DB.items[ch].name)
	if randf() < 0.025 * r:
		var gr = clampi(r - 1 + (1 if randf() < 0.2 else 0), 1, 5)
		var gear = DB.roll_gear(gr, lv)
		GS.s.gear.append(gear); drops.append(gear.name)
	vfx.burst(u.at(0.5), Color(1, 0.85, 0.4), 24, 4.0, 0.2, 1.0, -3.0, 0.5, true, 1)
	ui.toast("Hạ %s · %s" % [DB.bname(u.beast), ", ".join(drops)], "loot")
	GS.dirty()


func gain_xp(n: int, hero_too := true) -> void:
	if hero_too:
		GS.s.xp = int(GS.s.xp) + n
		while int(GS.s.xp) >= DB.xp_need(int(GS.s.lvl)) * 2:
			GS.s.xp = int(GS.s.xp) - DB.xp_need(int(GS.s.lvl)) * 2
			GS.s.lvl = int(GS.s.lvl) + 1
			hero.set_level(GS.s.lvl)
			vfx.pillar(hero.position, 1.2, 6.0, "Quang", 1.2)
			ui.banner("Đột phá cảnh giới", "Tu vi Lv%d" % GS.s.lvl)
			for sk in DB.hero_skills:
				if int(sk.unlock) == int(GS.s.lvl): ui.toast("Lĩnh ngộ công pháp: %s" % sk.name, "gold")
	var mates = allies.duplicate()
	for a in mates: _beast_xp(a.beast, int(n * 0.8), a)
	var mb = GS.beast(GS.s.get("mount", ""))
	if not mb.is_empty() and not GS.s.fighters.has(mb.uid): _beast_xp(mb, int(n * 0.5), mount_u)


func _beast_xp(b: Dictionary, n: int, u: Unit) -> void:
	if int(b.lvl) >= 60: return
	b.xp = int(b.get("xp", 0)) + n
	while int(b.xp) >= DB.xp_need(int(b.lvl)) and int(b.lvl) < 60:
		b.xp = int(b.xp) - DB.xp_need(int(b.lvl))
		b.lvl = int(b.lvl) + 1
		ui.toast("%s lên Lv%d" % [DB.bname(b), b.lvl], "gold")
		if u and is_instance_valid(u):
			u.restat()
			u.hp = maxf(u.hp, u.st.hp * 0.6)
			vfx.pillar(u.position, u.radius + 0.4, 4.0, u.element, 1.0)
			for nm in u.refresh_skills(): ui.banner("Lĩnh ngộ kỹ năng", "%s · %s" % [DB.bname(b), nm])


# ---------------- capture ----------------
var _cap_target: Unit = null

func context_action() -> void:
	if capturing or hero.dead: return
	var w = nearest_foe(hero.position, 9.0, wilds) if mode == "world" else null
	if w: try_capture(w); return
	if _prompt_key != "": interact(_prompt_key)


func pick_talisman(u: Unit) -> String:
	var r = int(u.sp.rarity)
	var el = u.element
	var cands = []
	for it in DB.item_list:
		var fx: Dictionary = it.get("fx", {})
		if fx.get("t") == "catch" and fx.has("el") and (fx.el == el) and int(GS.s.bag.get(it.id, 0)) > 0: cands.append(it.id)
	if cands.size() and not (r >= 4 and int(GS.s.bag.get("phuThan", 0)) > 0): return cands[0]
	var order = ["phuThan", "phuCao", "phu", "phuCao", "phuThan"] if r >= 4 else (["phuCao", "phu", "phuThan"] if r >= 3 else ["phu", "phuCao", "phuThan"])
	for id in order:
		if int(GS.s.bag.get(id, 0)) > 0: return id
	return ""


func catch_chance(u: Unit, mult: float) -> float:
	var f = u.hp / float(u.st.hp)
	var c: float = float(u.sp.catchRate) * mult * (1.6 - 1.4 * f) * (1.25 if (u.poison > 0 or u.slow > 0 or u.stun > 0) else 1.0)
	if f > 0.6: c *= 0.35
	if u.beast.shiny: c *= 0.8
	return clampf(c, 0.03, 0.97)


func try_capture(u: Unit) -> void:
	if u.is_boss: ui.toast("Không thể thu phục trùm"); return
	var tal = pick_talisman(u)
	if tal == "": ui.toast("Hết bùa thu phục! Mua ở tiệm", "warn"); return
	GS.s.bag[tal] = int(GS.s.bag[tal]) - 1
	var it: Dictionary = DB.items[tal]
	var mult: float = float(it.fx.get("m", 1.0))
	var chance = catch_chance(u, mult)
	var ok = randf() < chance
	capturing = true
	_cap_target = u
	hero.face(u.position.x - hero.position.x, u.position.z - hero.position.z)
	hero.play("capture", 1.0)
	ui.toast("Ném %s (%d%%)" % [it.name, roundi(chance * 100)], "skill")
	# talisman card
	var card = MeshInstance3D.new()
	var qm = QuadMesh.new(); qm.size = Vector2(0.35, 0.55)
	card.mesh = qm
	var cm = StandardMaterial3D.new()
	cm.albedo_color = Color(0.95, 0.85, 0.5); cm.emission_enabled = true; cm.emission = Color(1, 0.75, 0.3); cm.emission_energy_multiplier = 0.8
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	card.material_override = cm
	add_child(card)
	var a0 = hero.at(0.8)
	var el = u.element
	var tw = create_tween()
	tw.tween_method(func(k: float):
		if not is_instance_valid(u): return
		var b = u.at(0.6)
		card.global_position = a0.lerp(b, k) + Vector3(0, sin(k * PI) * 2.2, 0)
		card.rotation = Vector3(k * 9.0, k * 14.0, 0), 0.0, 1.0, 0.45)
	tw.tween_callback(func():
		if not is_instance_valid(u): return
		vfx.ground(u.position, u.radius + 1.4, 0, el, 3.0, 0.0, 3.0)
		vfx.pillar(u.position, u.radius + 0.5, 4.0, "Quang", 0.6)
		vfx.burst(u.at(0.5), Color(1, 0.85, 0.5), 30, -4.0, 0.25, 0.5, 0.0, 2.0, false, 1))
	tw.tween_method(func(k: float): if is_instance_valid(u): u.set_dissolve(k * 0.95), 0.0, 1.0, 0.55)
	var shakes = 3 if ok else 1 + int(chance * 3)
	for i in shakes:
		tw.tween_callback(func():
			if not is_instance_valid(u): return
			card.global_position = u.position + Vector3(0, 0.4, 0)
			vfx.burst(card.global_position, Color(1, 0.8, 0.4), 8, 2.0, 0.2, 0.4, -2.0)
			vfx.kick(0.05))
		tw.tween_property(card, "rotation:z", 0.5, 0.15)
		tw.tween_property(card, "rotation:z", -0.5, 0.3)
		tw.tween_property(card, "rotation:z", 0.0, 0.15)
	tw.tween_callback(func(): _capture_done(u, ok, tal, card))


func _capture_done(u: Unit, ok: bool, tal: String, card: Node3D) -> void:
	capturing = false
	_cap_target = null
	card.queue_free()
	if not is_instance_valid(u): return
	if ok:
		var b: Dictionary = u.beast
		if tal == "phuThan":
			for k in b.iv: b.iv[k] = maxi(20, int(b.iv[k]))
		b.hp = null
		GS.add_beast(b)
		GS.dex_mark(b.sp, true)
		vfx.burst(u.at(0.5), Color(1, 0.9, 0.5), 50, 6.0, 0.28, 1.0, -2.0, 0.6, true, 1)
		vfx.shockwave(u.position, 4.0, "Quang")
		vfx.light(u.at(0.5), Color(1, 0.85, 0.5), 3.0, 8.0, 0.6)
		gain_xp(10 + int(b.lvl) * 3 * int(u.sp.rarity))
		if b.shiny or int(u.sp.rarity) >= 4: ui.banner("Thu phục thành công!", DB.bname(b) + (" ✦" if b.shiny else ""))
		else: ui.toast("Thu phục %s Lv%d!" % [DB.bname(b), b.lvl], "gold")
		wilds.erase(u)
		discard(u)
		if GS.s.fighters.size() < 2 and GS.s.fighters.has(b.uid): spawn_team()
	else:
		u.set_dissolve(0.0)
		u.aggro = true
		vfx.burst(u.at(0.5), Color(0.9, 0.3, 0.3), 20, 5.0, 0.25, 0.5, -4.0)
		ui.toast("%s thoát khỏi bùa!" % DB.bname(u.beast), "warn")
	GS.dirty()


# ---------------- interactions ----------------
const SPOT_NAME := {"shop": "Tiệm Tạp Hóa", "incubator": "Lò Ấp Trứng", "sanct": "Linh Viên", "arena": "Đấu Trường", "market": "Chợ Linh Thú", "elder": "Trưởng Lão",
	"portal_bamboo": "Bí Cảnh Trúc Lâm", "portal_swamp": "Bí Cảnh Độc Chiểu", "portal_volcano": "Bí Cảnh Hỏa Diệm"}

func _prompt() -> void:
	var key = ""
	var txt = ""
	if mode == "world" and not capturing:
		var w = nearest_foe(hero.position, 9.0, wilds)
		if w and not w.is_boss:
			var tal = pick_talisman(w)
			txt = "[F] Thu phục %s · %d%%" % [DB.bname(w.beast), roundi(catch_chance(w, float(DB.items[tal].fx.get("m", 1.0))) * 100)] if tal != "" else "Hết bùa thu phục"
			key = "capture"
		else:
			for k in World.SPOTS:
				if k == "spawn": continue
				var p: Vector3 = World.SPOTS[k]
				if Vector2(p.x - hero.position.x, p.z - hero.position.z).length() < (6.0 if k.begins_with("portal") else 4.5):
					key = k; txt = "[F] %s" % SPOT_NAME.get(k, k); break
	if key != "capture": _prompt_key = key
	ui.prompt(txt)


func interact(k: String) -> void:
	if k.begins_with("portal_"): ui.open("dungeon", k.substr(7)); return
	ui.open(k)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if hero and GS.s.size():
			snapshot(); GS.write_local()


# ---------------- items ----------------
func use_item(id: String, target_uid := "") -> bool:
	if GS.count(id) <= 0: return false
	var it: Dictionary = DB.items[id]
	var fx: Dictionary = it.get("fx", {})
	var live = []
	for a in team_units(): if not a.dead: live.append(a)
	var all: Array = live + [hero]
	var ok = true
	var el = "Mộc"
	match str(fx.get("t", "")):
		"healTeam":
			for u in all: combat.heal(u, u.st.hp * float(fx.v))
		"healHero": combat.heal(hero, hero.st.hp * float(fx.v))
		"revive":
			var any = false
			for a in allies:
				if a.dead: a.revive(float(fx.v)); a.position = resolve_p(hero.position + Vector3(1.5, 0, 1.5), a.radius); any = true
			if not any: ui.toast("Không có linh thú nào kiệt sức"); ok = false
			el = "Quang"
		"buff":
			for u in all: u.buff = maxf(u.buff, float(fx.v))
			el = "Kim"
		"shield":
			for u in all:
				u.shield = maxf(u.shield, u.st.hp * float(fx.v))
				vfx.dome(u, u.radius + u.height * 0.5 + 0.2, "Thủy", 5.0)
			el = "Thủy"
		"cleanse":
			for u in all: u.poison = 0; u.slow = 0; u.stun = 0; combat.heal(u, u.st.hp * 0.3)
		"cdReset":
			for a in live:
				for i in a.cds.size(): a.cds[i] = 0.0
				a.skill_cd = 0.0
			el = "Lôi"
		"xp":
			for a in allies: _beast_xp(a.beast, int(fx.v), a)
			el = "Quang"
		"iv", "nature", "passive":
			var b = GS.beast(target_uid if target_uid != "" else (GS.s.fighters[0] if GS.s.fighters.size() else ""))
			if b.is_empty(): ui.toast("Cần một linh thú"); return false
			if fx.t == "iv":
				var ks: Array = b.iv.keys()
				for i in int(fx.v):
					var k: String = ks[randi() % ks.size()]
					b.iv[k] = mini(31, int(b.iv[k]) + 1 + randi() % 3)
				ui.toast("%s: tiềm năng tăng" % DB.bname(b), "good")
			elif fx.t == "nature":
				b.nature = randi() % DB.natures.size()
				ui.toast("%s: tính cách %s" % [DB.bname(b), DB.natures[b.nature].name], "good")
			else:
				var ps: Array = DB.passives
				b.passive = ps[randi() % ps.size()].id
				for p in ps: if p.id == b.passive: ui.toast("%s: thiên phú %s" % [DB.bname(b), p.name], "good")
			for a in allies: if a.beast.uid == b.uid: a.restat(); a.passive = str(b.passive)
		"speed":
			speed_t = float(fx.v); ui.toast("Tốc độ +40%% trong %ds" % int(fx.v), "good"); el = "Phong"
		"home":
			if mode != "world": ui.toast("Không dùng được ở đây"); return false
			if riding: dismount(true)
			hero.position = World.SPOTS.spawn; el = "Quang"
		"gold":
			var gg = roundi(float(fx.v) * randf_range(0.7, 1.5)); GS.s.gold += gg; ui.toast("+%d linh thạch" % gg, "gold"); el = "Kim"
		"chest":
			var got = GS.open_chest(int(fx.tier)); ui.banner("Mở %s" % it.name, ", ".join(got)); el = "Kim"
		"egg":
			GS.s.eggs.append({"id": GS.rid(), "el": fx.el, "tier": int(fx.tier)}); ui.toast("Trứng đã vào kho — mang tới Lò Ấp", "good")
		"lure":
			lure_t = float(fx.v); ui.toast("Linh thú hiếm xuất hiện nhiều hơn trong %d phút" % roundi(float(fx.v) / 60.0), "good")
		"sanct":
			GS.s.sanctTick = float(GS.s.sanctTick) - float(fx.v) * 3600.0; ui.toast("Linh Viên tăng tốc %d giờ" % int(fx.v), "good")
		"catch":
			ui.toast("Bùa tự dùng khi thu phục (phím F)"); return false
		_:
			if it.cat == "qua":
				for u in all: combat.heal(u, u.st.hp * 0.5)
			else:
				ui.toast("Vật phẩm này không dùng trực tiếp"); return false
	if ok:
		GS.add_item(id, -1)
		vfx.ground(hero.position, 2.6, 7, el, 1.0, 0.1, 1.0)
		vfx.burst(hero.position + Vector3(0, 0.5, 0), Vfx.pal(el)[2], 24, 3.0, 0.22, 1.0, 2.5, 1.2, true, 1)
	return ok


# ---------------- ground queries (world or instanced arena) ----------------
func ground_h(x: float, z: float) -> float:
	if mode != "world": return modes.floor_y
	return world.height(x, z)


func tkind(x: float, z: float) -> String:
	if mode != "world":
		return "ground" if Vector2(x - modes.center.x, z - modes.center.z).length() < modes.R else "wall"
	return world.terrain_kind(x, z)


func resolve_p(p: Vector3, r: float) -> Vector3:
	if mode != "world":
		var d = Vector2(p.x - modes.center.x, p.z - modes.center.z)
		if d.length() > modes.R - r: d = d.normalized() * (modes.R - r)
		return Vector3(modes.center.x + d.x, p.y, modes.center.z + d.y)
	return world.resolve(p, r)
