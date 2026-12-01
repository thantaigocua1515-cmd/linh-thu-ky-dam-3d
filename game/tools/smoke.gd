extends Node
## Automated gameplay smoke test: drives every core system and prints results.

var m
var shots := OS.get_environment("SMOKE_SHOTS") != ""
var shot_dir := "res://../artifacts/smoke/"


func _ready() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://ltkd3d_save.json"))
	if OS.get_environment("SMOKE_Q") != "": GS.settings.quality = int(OS.get_environment("SMOKE_Q"))
	m = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	await _w(0.3)
	GS.new_game("Kiểm Thử", OS.get_environment("SMOKE_HERO") if OS.get_environment("SMOKE_HERO") != "" else "nam")
	m.ui.close()
	m.start()
	print("[smoke] started, hero at ", m.hero.position, " allies ", m.allies.size())
	await _shot("01_town")
	GS.s.gold = 99999
	GS.add_item("phu", 20); GS.add_item("phuThan", 5)
	# movement
	m.move_in = Vector2(0, -1)
	var p0: Vector3 = m.hero.position
	await _w(2.0)
	m.move_in = Vector2.ZERO
	print("[smoke] moved ", p0.distance_to(m.hero.position), " m")
	# combat: spawn wild, basic attack (outside town — wilds reset inside town)
	var bp := Vector3(-30, 0, -110)
	m.hero.position = m.resolve_p(Vector3(bp.x, m.ground_h(bp.x, bp.z), bp.z), 0.5)
	m.cam_pos = m.hero.position
	for a in m.allies: a.position = m.hero.position + Vector3(1.5, 0, 2)
	await _w(0.5)
	var w = m.spawn_wild("linhho", 3, m.hero.position + Vector3(0, 0, -6))
	await _w(0.5)
	for i in 4:
		m.do_attack(); await _w(0.6)
	print("[smoke] wild hp after attacks ", w.hp, "/", w.st.hp)
	await _shot("02_combat")
	# hero skills
	GS.s.lvl = 20; m.hero.set_level(20)
	for i in 8:
		if not is_instance_valid(w) or w.dead:
			w = m.spawn_wild("thanhloc", 20, m.hero.position + Vector3(0, 0, -6))
			await _w(0.2)
		m.hero_cds[i] = 0.0
		m.hero_target = w
		m.hero_skill(i)
		await _w(1.3)
		if i == 3: await _shot("03_skill")
	print("[smoke] hero skills ok")
	# every creature skill kind
	var kinds := {}
	for spid in DB.skills:
		for sk in DB.skills[spid]:
			if not kinds.has(sk.kind): kinds[sk.kind] = sk
	for k in kinds:
		m.hero.position = m.resolve_p(Vector3(bp.x, m.ground_h(bp.x, bp.z), bp.z), 0.5)
		var t = m.spawn_wild("docthiem", 10, m.hero.position + Vector3(randf_range(-1, 1), 0, -3.5))
		await _w(0.1)
		var caster: Unit = m.hero
		m.hero.hp = m.hero.st.hp
		m.combat.cast(caster, kinds[k], t, 30)
		await _w(1.6)
		print("[smoke] kind ", k, " target hp ", snappedf(t.hp, 0.1), "/", t.st.hp)
		if k in ["vortex", "rain", "quake", "beam"]: await _shot("04_kind_" + k)
	for s in ["poison", "burn", "slow", "stun"]:
		var t2 = m.spawn_wild("linhho", 5, m.hero.position + Vector3(2, 0, -5))
		m.combat.status(t2, s)
	await _w(2.0)
	# beast skills
	for i in m.allies.size():
		m.beast_skill(i); await _w(1.0)
	# capture
	for x in m.wilds.duplicate():
		if is_instance_valid(x): x.queue_free()
	m.wilds = []
	var before: int = GS.s.beasts.size()
	var cap = m.spawn_wild("thuymang", 4, m.hero.position + Vector3(0, 0, -4))
	await _w(0.3)
	cap.hp = cap.st.hp * 0.05; cap.stun = 3.0
	print("[smoke] catch chance ", m.catch_chance(cap, 1.0))
	var tries := 0
	while GS.s.beasts.size() == before and tries < 8:
		if not is_instance_valid(cap) or cap.dead:
			cap = m.spawn_wild("thuymang", 4, m.hero.position + Vector3(0, 0, -4)); await _w(0.2)
		cap.hp = cap.st.hp * 0.05; cap.stun = 3.0
		m.try_capture(cap)
		await _w(0.9)
		if tries == 0: await _shot("05_capture")
		await _w(3.0)
		tries += 1
	print("[smoke] capture tries ", tries, " beasts ", before, " -> ", GS.s.beasts.size())
	# mount
	var mb := ""
	for b in GS.s.beasts:
		if DB.sp(b.sp).get("mount") != null: mb = b.uid
	if mb == "":
		var nb := DB.make_beast("hoakylan", 10); GS.add_beast(nb); mb = nb.uid
	GS.s.mount = mb
	m.toggle_ride()
	print("[smoke] riding ", m.riding)
	m.move_in = Vector2(0.5, -1)
	await _w(1.5)
	await _shot("06_ride")
	m.move_in = Vector2.ZERO
	m.dismount()
	print("[smoke] dismounted ", not m.riding)
	# items
	for id in ["danHoi", "danDai", "quaLinh", "ruongDong", "ruongNgoc", "cuonThanh"]:
		if DB.items.has(id):
			GS.add_item(id, 1)
			print("[smoke] use ", id, " -> ", m.use_item(id))
	# eggs
	GS.s.eggs.append({"id": GS.rid(), "el": "Hỏa", "tier": 1})
	GS.s.res["quangTinh"] = 999
	print("[smoke] incubate '", GS.incubate(GS.s.eggs[0].id), "'")
	print("[smoke] speed '", GS.speed_hatch(0), "'")
	var hb := GS.hatch(0)
	print("[smoke] hatched ", DB.bname(hb) if hb.size() else "none")
	# sanctuary
	GS.s.sanct.append(GS.s.beasts[-1].uid)
	GS.s.sanctTick = GS.now() - 600
	print("[smoke] sanct ", GS.sanct_tick())
	# menus
	for n in ["team", "bag", "shop", "incubator", "sanct", "dungeon", "map", "dex", "help", "pause", "elder"]:
		m.ui.open(n, "bamboo" if n == "dungeon" else null)
		await _w(0.15)
		if n in ["team", "bag", "shop"]: await _shot("07_menu_" + n)
		m.ui.close()
	print("[smoke] menus ok")
	# dungeon
	m.modes.start_dungeon("bamboo")
	await _w(2.5)
	await _shot("08_dungeon")
	var guard := 0
	while m.modes.active and guard < 40:
		for e in m.enemies:
			if not e.dead: m.combat.damage(m.hero, e, 999999.0)
		await _w(1.0)
		guard += 1
	print("[smoke] dungeon wave ", m.modes.wave, " clears ", GS.s.clears)
	await _shot("09_dungeon_result")
	m.ui.close(); m.modes.exit()
	await _w(0.5)
	# duel
	m.modes.start_duel({})
	await _w(5.0)
	await _shot("10_duel")
	for e in m.enemies: m.combat.damage(m.allies[0] if m.allies.size() else m.hero, e, 999999.0)
	await _w(3.0)
	print("[smoke] duel rating ", GS.s.rating, " wins ", GS.s.wins)
	m.ui.close(); m.modes.exit()
	# biomes
	for b in ["bamboo", "swamp", "volcano"]:
		var pp: Vector3 = {"bamboo": Vector3(-20, 0, -120), "swamp": Vector3(120, 0, 30), "volcano": Vector3(-110, 0, 120)}[b]
		m.hero.position = m.resolve_p(Vector3(pp.x, m.ground_h(pp.x, pp.z), pp.z), 0.5)
		m.cam_pos = m.hero.position
		m.spawn_t = 0.0
		await _w(4.0)
		print("[smoke] biome ", m.biome, " wilds ", m.wilds.size())
		await _shot("11_biome_" + b)
	# save/load
	m.snapshot(); GS.write_local()
	var n_b: int = GS.s.beasts.size()
	print("[smoke] reload ", GS.load_local(), " beasts ", GS.s.beasts.size() == n_b)
	print("SMOKE OK")
	get_tree().quit()


func _w(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _shot(n: String) -> void:
	if not shots: return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(shot_dir))
	img.save_jpg(ProjectSettings.globalize_path(shot_dir + n + ".jpg"), 0.85)
