extends SceneTree
## godot --path game -s res://tools/genview.gd -- <out.png> <anim> <t> <yaw> <dist_mul> id1 id2 ...

func _init() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	var anim: String = a[1]
	var tt := float(a[2])
	var yaw := deg_to_rad(float(a[3]))
	var dm := float(a[4])
	var ids := a.slice(5)
	var root := Node3D.new()
	get_root().add_child(root)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.35, 0.55, 0.85); sm.sky_horizon_color = Color(0.75, 0.82, 0.9)
	sky.sky_material = sm
	e.background_mode = Environment.BG_SKY; e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.ssao_enabled = true
	e.glow_enabled = true; e.glow_intensity = 0.35; e.glow_hdr_threshold = 1.2
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 30, 0); sun.light_energy = 1.5; sun.shadow_enabled = true
	root.add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(60, 60)
	g.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.33, 0.42, 0.28); gm.roughness = 0.95
	g.material_override = gm
	root.add_child(g)
	var x := 0.0
	var maxh := 0.0
	var ride := OS.get_environment("GV_RIDE")
	if ride != "":
		var pr := ride.split(":")
		var mount: Node3D = GenBeasts.make(pr[1])
		var hero: Node3D = GenHero.make(pr[0])
		root.add_child(mount)
		mount.add_child(hero)
		CreatureMat.apply(mount, CreatureMat.make_toon())
		CreatureMat.apply(hero, CreatureMat.make_toon())
		var mm: Dictionary = mount.get_meta("gen")
		var seat: Array = mm.seat
		hero.position = Vector3(seat[0], seat[1], seat[2]) - Vector3(0, 0.95 - 0.12, 0)
		mount.rotation.y = yaw
		x = maxf(mm.width, mm.length * absf(sin(yaw)) + mm.width * absf(cos(yaw))) + 0.6
		mount.position = Vector3(x * 0.5, 0, 0)
		maxh = seat[1] + 0.95
		(mount.get_node("AnimationPlayer") as AnimationPlayer).play(anim)
		(hero.get_node("AnimationPlayer") as AnimationPlayer).play("ride_run" if anim == "run" else "ride")
		ids = []
	for id in ids:
		var t0 := Time.get_ticks_msec()
		var inst: Node3D = GenBeasts.make(id) if not id.begins_with("hero") else GenHero.make(id)
		print(id, " built ms=", Time.get_ticks_msec() - t0, " meta=", inst.get_meta("gen"))
		root.add_child(inst)
		CreatureMat.apply(inst, CreatureMat.make_toon())
		var gmeta: Dictionary = inst.get_meta("gen")
		var w: float = maxf(gmeta.width, gmeta.length * absf(sin(yaw)) + gmeta.width * absf(cos(yaw)))
		x += w * 0.5 + 0.3
		inst.position = Vector3(x, 0, 0)
		x += w * 0.5 + 0.3
		maxh = maxf(maxh, gmeta.height)
		inst.rotation.y = yaw
		var ap: AnimationPlayer = inst.get_node("AnimationPlayer")
		ap.play(anim)
		ap.seek(tt * ap.current_animation_length, true)
		ap.pause()
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 30
	var vp := get_root().get_visible_rect().size
	var tv := tan(deg_to_rad(cam.fov * 0.5))
	var dist := maxf(maxh * 0.62 / tv, x * 0.55 / (tv * vp.x / vp.y)) * 1.15 * dm
	var cy := float(OS.get_environment("GV_CY")) if OS.get_environment("GV_CY") != "" else 0.45
	var ctr := Vector3(x * 0.5, maxh * cy, 0)
	cam.look_at_from_position(ctr + Vector3(0, 0.32, 0.95).normalized() * dist, ctr)
	var nf := int(OS.get_environment("GV_FRAMES")) if OS.get_environment("GV_FRAMES") != "" else 0
	if nf <= 0:
		for i in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		get_root().get_texture().get_image().save_png(out)
		print("SAVED ", out)
		quit()
		return
	var aps := root.find_children("AnimationPlayer", "AnimationPlayer", true, false)
	for f in nf:
		for ap in aps:
			ap.seek(float(f) / nf * ap.current_animation_length, true)
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		get_root().get_texture().get_image().save_png(out % f)
	print("SAVED ", out)
	quit()
