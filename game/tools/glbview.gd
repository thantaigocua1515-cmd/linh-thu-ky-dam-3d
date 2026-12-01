extends SceneTree
## godot --path game -s res://tools/glbview.gd -- <out.png|out_%02d.png> <yaw> <t> path|anim|height ...
## GV_FRAMES=n renders an animation strip.

func _aabb(n: Node, acc: Array) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var xf := mi.global_transform
		if mi.skin:
			xf = Transform3D.IDENTITY
		var b: AABB = xf * mi.get_aabb()
		acc[0] = b if acc[0] == null else (acc[0] as AABB).merge(b)
	for c in n.get_children():
		_aabb(c, acc)

func _init() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	var yaw := deg_to_rad(float(a[1]))
	var tt := float(a[2])
	var specs := a.slice(3)
	var root := Node3D.new()
	get_root().add_child(root)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.35, 0.55, 0.85); sm.sky_horizon_color = Color(0.75, 0.82, 0.9)
	sky.sky_material = sm
	e.background_mode = Environment.BG_SKY; e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.ssao_enabled = true
	e.glow_enabled = true; e.glow_intensity = 0.3; e.glow_hdr_threshold = 1.2
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 30, 0); sun.light_energy = 1.6; sun.shadow_enabled = true
	root.add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(60, 60)
	g.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.33, 0.42, 0.28); gm.roughness = 0.95
	g.material_override = gm
	root.add_child(g)
	var x := 0.0
	var maxh := 0.0
	var aps: Array = []
	var holders: Array = []
	for sp in specs:
		var p: PackedStringArray = sp.split("|")
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		var t0 := Time.get_ticks_msec()
		if doc.append_from_file(p[0], st) != OK:
			push_error("load fail " + p[0]); continue
		var inst: Node3D = doc.generate_scene(st)
		print(p[0], " load ms=", Time.get_ticks_msec() - t0)
		var holder := Node3D.new()
		root.add_child(holder)
		holders.append(holder)
		holder.add_child(inst)
		var ap: AnimationPlayer = inst.find_children("*", "AnimationPlayer", true, false)[0] if inst.find_children("*", "AnimationPlayer", true, false).size() > 0 else null
		if ap:
			print("  anims ", ap.get_animation_list())
			ap.play(p[1])
			ap.seek(tt * ap.current_animation_length, true)
			aps.append(ap)
		var acc := [null]
		_aabb(inst, acc)
		var bb: AABB = acc[0]
		print("  aabb ", bb, " ", inst.find_children("*","MeshInstance3D",true,false).map(func(m): return [m.name, m.global_transform.basis.get_scale(), m.get_aabb().size]))
		var s := float(p[2]) / bb.size.y
		inst.scale = Vector3.ONE * s
		inst.position = Vector3(-bb.get_center().x * s, -bb.position.y * s, -bb.get_center().z * s)
		holder.rotation.y = yaw
		var w := maxf(bb.size.x, bb.size.z) * s
		x += w * 0.5 + 0.2
		holder.position = Vector3(x, 0, 0)
		x += w * 0.5 + 0.2
		maxh = maxf(maxh, float(p[2]))
	var rd := OS.get_environment("GV_RIDE")
	if rd != "" and holders.size() >= 2:
		var o := rd.split_floats(",")
		var mount: Node3D = holders[1]
		holders[0].rotation.y = mount.rotation.y + deg_to_rad(o[3])
		holders[0].position = mount.position + mount.basis * Vector3(o[0], o[1], o[2])
		x = mount.position.x * 2.0
		maxh = maxf(maxh, o[1] + 1.4)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 30
	var vp := get_root().get_visible_rect().size
	var tv := tan(deg_to_rad(cam.fov * 0.5))
	var dist := maxf(maxh * 0.62 / tv, x * 0.55 / (tv * vp.x / vp.y)) * 1.12
	var ctr := Vector3(x * 0.5, maxh * 0.47, 0)
	cam.look_at_from_position(ctr + Vector3(0, 0.3, 0.95).normalized() * dist, ctr)
	var nf := int(OS.get_environment("GV_FRAMES")) if OS.get_environment("GV_FRAMES") != "" else 0
	if nf <= 0:
		for ap in aps: ap.pause()
		for i in 6: await process_frame
		await RenderingServer.frame_post_draw
		get_root().get_texture().get_image().save_png(out)
		print("SAVED ", out); quit(); return
	for ap in aps: ap.pause()
	for f in nf:
		for ap in aps:
			ap.seek(float(f) / nf * ap.current_animation_length, true)
		for i in 3: await process_frame
		await RenderingServer.frame_post_draw
		get_root().get_texture().get_image().save_png(out % f)
	print("SAVED ", out); quit()
