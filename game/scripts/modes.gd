extends RefCounted
## Dungeon (Bí Cảnh) waves + boss, and Arena duel. Runs in an instanced arena far from the overworld.

const DUN_LV := {"bamboo": 7, "swamp": 15, "volcano": 23}
const BOSS := {"bamboo": "boss_truc", "swamp": "boss_dam", "volcano": "boss_lua"}
const TIER := {"bamboo": 1, "swamp": 2, "volcano": 3}

var g
var center = Vector3(1200, 0, 0)
var floor_y = 0.0
var R = 24.0
var arena: Node3D
var dkey = ""
var wave = 0
var wave_t = 0.0
var active = false
var duel_t = 0.0
var countdown = 0.0
var opp_name = ""
var opp_id = ""
var _ret = Vector3.ZERO


func _init(main) -> void:
	g = main


func _build(style: String) -> void:
	if arena: arena.queue_free()
	arena = Node3D.new()
	g.add_child(arena)
	arena.position = center
	var col = {"bamboo": Color(0.32, 0.38, 0.26), "swamp": Color(0.22, 0.26, 0.24), "volcano": Color(0.22, 0.16, 0.13), "arena": Color(0.46, 0.4, 0.33)}.get(style, Color(0.4, 0.38, 0.33))
	var floor = MeshInstance3D.new()
	var cm = CylinderMesh.new(); cm.top_radius = R + 2; cm.bottom_radius = R + 4; cm.height = 2.0; cm.radial_segments = 64
	floor.mesh = cm
	var m = StandardMaterial3D.new()
	m.albedo_color = col; m.roughness = 0.9
	var ns = Tex.noise_set()
	m.albedo_texture = ns.cell; m.uv1_scale = Vector3(6, 6, 6)
	m.normal_enabled = true; m.normal_texture = ns.nrm
	floor.material_override = m
	floor.position.y = -1.0
	arena.add_child(floor)
	var ring = {"arena": "ring"}.get(style, "")
	if ring != "":
		Props.place_local(arena, "ring", Vector3.ZERO, 0.0, R / 9.0)
	for i in 12:
		var a = TAU * i / 12.0
		var p = Vector3(cos(a), 0, sin(a)) * (R + 1.5)
		var nm = "lantern" if i % 3 == 0 else ({"bamboo": "bamboo", "swamp": "tree_swamp", "volcano": "rock_lava", "arena": "wall"}.get(style, "rock_a"))
		Props.place_local(arena, nm, p, -a + PI * 0.5, 1.6 if nm == "wall" else 1.0)
	if style != "arena":
		Props.place_local(arena, "altar", Vector3(0, 0, -R + 3), 0.0, 1.3)
	var l = OmniLight3D.new(); l.omni_range = R * 2.0; l.light_energy = 0.6
	l.light_color = {"volcano": Color(1, 0.55, 0.3), "swamp": Color(0.6, 1, 0.7)}.get(style, Color(1, 0.9, 0.75))
	l.position = Vector3(0, 10, 0)
	arena.add_child(l)


func _enter(style: String) -> void:
	_ret = g.hero.position
	if g.riding: g.dismount(true)
	for w in g.wilds: w.queue_free()
	g.wilds = []
	_build(style)
	g.hero.position = center + Vector3(0, 0, R * 0.55)
	g.cam_yaw = 0.0
	g.cam_pos = g.hero.position
	for i in g.allies.size():
		var a: Unit = g.allies[i]
		if a.dead: a.revive(0.5)
		a.hp = a.st.hp
		a.position = g.hero.position + Vector3(-2 + i * 4, 0, -2)
	g.hero.hp = g.hero.st.hp


func start_dungeon(key: String) -> void:
	dkey = key
	g.mode = "dungeon"
	g.biome = key
	_enter(key)
	wave = 0
	wave_t = 2.0
	active = true
	g.ui.banner("Bí Cảnh " + DB.BIOME_NAME[key], "3 đợt linh thú + trùm · Lv%d+" % DUN_LV[key])


func _spawn_wave() -> void:
	wave += 1
	var base: int = DUN_LV[dkey] + wave - 1
	if wave == 4:
		var bu: Unit = g.spawn_wild(BOSS[dkey], DUN_LV[dkey] + 4, center + Vector3(0, 0, -R * 0.5), "enemy")
		bu.show_bars(true)
		g.vfx.pillar(bu.position, 3.0, 14.0, bu.element, 1.2)
		g.vfx.kick(0.4)
		g.ui.banner("Trùm xuất hiện", DB.bname(bu.beast))
		for i in 2: _add(base, i)
		return
	var n = 2 + wave
	for i in n: _add(base + (3 if wave == 3 and i == 0 else 0), i)
	g.ui.toast("Đợt %d/3" % wave, "warn")


func _add(lv: int, i: int) -> void:
	var pool = []
	for id in DB.biome_species(dkey):
		if not DB.sp(id).get("boss", false): pool.append(id)
	var a = TAU * randf()
	var p = center + Vector3(cos(a) * R * 0.6, 0, -absf(sin(a)) * R * 0.6)
	var u: Unit = g.spawn_wild(pool[randi() % pool.size()], lv, p, "enemy")
	g.vfx.ground(u.position, 2.0, 0, u.element, 1.0)


func start_duel(opp: Dictionary) -> void:
	g.mode = "duel"
	g.biome = "town"
	dkey = ""
	_enter("arena")
	g.hero.position = center + Vector3(R * 0.8, 0, R * 0.4)
	g.hero.invuln = 999.0
	opp_name = str(opp.get("name", "Tán Tu"))
	opp_id = str(opp.get("id", ""))
	var team: Array = opp.get("team", [])
	if team.is_empty():
		var avg = 0
		for a in g.allies: avg += int(a.beast.lvl)
		avg = maxi(1, avg / maxi(1, g.allies.size()))
		var ids = []
		for id in DB.species:
			if not DB.species[id].get("boss", false): ids.append(id)
		for i in 3: team.append(DB.make_beast(ids[randi() % ids.size()], avg))
	for i in mini(3, team.size()):
		var b: Dictionary = team[i].duplicate(true)
		var u = Unit.new(); g.add_child(u)
		u.setup_beast(b, "enemy")
		u.position = center + Vector3(-3 + i * 3, 0, -R * 0.45)
		u.died.connect(g._on_died)
		u.aggro = true
		u.yaw = PI
		g.enemies.append(u)
	for i in g.allies.size():
		g.allies[i].position = center + Vector3(-2 + i * 4, 0, R * 0.35)
	countdown = 3.5
	duel_t = 90.0
	active = true
	g.ui.banner("Đấu Trường", "Đối thủ: %s" % opp_name)


func update(dt: float) -> void:
	if g.mode == "world" or not active: return
	_update_enemies(dt)
	if g.mode == "dungeon":
		var alive = 0
		for e in g.enemies: if not e.dead: alive += 1
		if alive == 0:
			wave_t -= dt
			if wave_t <= 0.0:
				if wave >= 4: _dungeon_win(); return
				_spawn_wave()
				wave_t = 3.0
	elif g.mode == "duel":
		if countdown > 0.0:
			countdown -= dt
			g.ui.prompt("Bắt đầu sau %d" % ceili(countdown))
			return
		duel_t -= dt
		var mine = 0.0; var theirs = 0.0; var ma = 0; var ta = 0
		for a in g.allies:
			if not a.dead: ma += 1; mine += a.hp / a.st.hp
		for e in g.enemies:
			if not e.dead: ta += 1; theirs += e.hp / e.st.hp
		if ta == 0: _duel_end(true)
		elif ma == 0: _duel_end(false)
		elif duel_t <= 0.0: _duel_end(mine >= theirs)


func _update_enemies(dt: float) -> void:
	var foes: Array = g.team_units() + ([g.hero] if g.mode == "dungeon" else [])
	for i in range(g.enemies.size() - 1, -1, -1):
		var e: Unit = g.enemies[i]
		if e.dead:
			e.death_t += dt
			e.set_dissolve(clampf((e.death_t - 0.9) / 1.0, 0.0, 1.0))
			if e.death_t > 2.0: e.visible = false
			if e.death_t > 4.0: e.queue_free(); g.enemies.remove_at(i)
			continue
		if e.stun > 0.0 or (g.mode == "duel" and countdown > 0.0):
			e.vel = Vector3.ZERO; e.tick(dt, floor_y); continue
		var t: Unit = e.target
		if t == null or not is_instance_valid(t) or t.dead or randf() < dt * 0.3:
			t = g.nearest_foe(e.position, 99.0, foes)
			e.target = t
		if t:
			var rng: float = (float(e.sp.get("range", 6.0)) if e.sp.get("ranged", false) else e.radius + t.radius + 1.2)
			var d = e.position.distance_to(t.position)
			g._steer(e, t.position, rng * 0.85, dt, e.move_speed())
			if d <= rng and e.atk_cd <= 0.0:
				e.atk_cd = 1.0 / maxf(0.3, float(e.sp.get("attackRate", 1.0))) * (1.0 if g.mode == "duel" else 1.2)
				g.combat.basic(e, t)
			var k = e.ready_skill(true)
			if k >= 0 and d < 12.0 and randf() < dt * (1.5 if e.is_boss else 0.8):
				e.use_skill(k, 1.0 if g.mode == "duel" else 1.3)
				g.combat.cast(e, e.skills[k], t, int(e.beast.lvl))
			if e.vel.length() < 0.3: e.face(t.position.x - e.position.x, t.position.z - e.position.z)
		e.tick(dt, floor_y)


func enemy_down(u: Unit) -> void:
	if g.mode == "dungeon":
		g.gain_xp(6 + int(u.beast.lvl) * 3)
		GS.s.gold = int(GS.s.gold) + 5 + int(u.beast.lvl)


func _dungeon_win() -> void:
	active = false
	var tier: int = TIER[dkey]
	var first: bool = int(GS.s.clears.get(dkey, 0)) == 0
	GS.s.clears[dkey] = int(GS.s.clears.get(dkey, 0)) + 1
	var gold = 150 * tier * (2 if first else 1)
	GS.s.gold = int(GS.s.gold) + gold
	var el: String = {"bamboo": "Mộc", "swamp": "Độc", "volcano": "Hỏa"}[dkey]
	GS.s.eggs.append({"id": GS.rid(), "el": el, "tier": 3 if (first or randf() < 0.3) else 2})
	var chest = "ruongThien" if first else ("ruongNgoc" if tier >= 3 else "ruongDong")
	GS.add_item(chest, 1)
	var gear = DB.roll_gear(mini(5, tier + 1 + (1 if first else 0)), DUN_LV[dkey] + 4)
	GS.s.gear.append(gear)
	var res: String = {"bamboo": "linhThao", "swamp": "docDich", "volcano": "hoaTinh"}[dkey]
	GS.s.res[res] = int(GS.s.res.get(res, 0)) + 12 * tier
	GS.s.res.quangTinh = int(GS.s.res.get("quangTinh", 0)) + 2 * tier
	g.gain_xp(120 * tier)
	g.vfx.pillar(g.hero.position, 2.0, 12.0, "Quang", 1.5)
	g.ui.result("Chinh phục Bí Cảnh!", ["+%d linh thạch" % gold, "Linh Trứng %s" % el, DB.items[chest].name, gear.name, "+%d %s, +%d Quang Tinh" % [12 * tier, DB.res_name.get(res, res), 2 * tier]], func(): exit())
	GS.dirty()


func _duel_end(win: bool) -> void:
	active = false
	var dr = 0
	if win:
		GS.s.wins = int(GS.s.wins) + 1; dr = 25
		GS.s.gold = int(GS.s.gold) + 120
	else:
		GS.s.losses = int(GS.s.losses) + 1; dr = -15
	GS.s.rating = maxi(0, int(GS.s.rating) + dr)
	GS.call_api("duel", {"opp": opp_id, "win": win})
	g.ui.result("Thắng!" if win else "Thua", ["Điểm đấu: %d (%+d)" % [GS.s.rating, dr]] + (["+120 linh thạch"] if win else []), func(): exit())
	GS.dirty()


func fail(msg: String) -> void:
	if not active: return
	active = false
	g.ui.result("Thất bại", [msg], func(): exit())


func exit() -> void:
	active = false
	for e in g.enemies: e.queue_free()
	g.enemies = []
	g.mode = "world"
	g.hero.invuln = 2.0
	g.hero.position = _ret if _ret != Vector3.ZERO else World.SPOTS.spawn
	g.hero.hp = maxf(g.hero.hp, g.hero.st.hp * 0.5)
	for a in g.allies:
		if a.dead: a.revive(0.5)
		a.position = g.resolve_p(g.hero.position + Vector3(1.5, 0, 2), a.radius)
		a.target = null
	g.cam_pos = g.hero.position
	if arena: arena.queue_free(); arena = null
	g.biome = ""
	GS.write_local()
