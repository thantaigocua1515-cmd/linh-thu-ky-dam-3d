extends SceneTree
## godot --path game -s res://tools/preview.gd -- <model> <anim> <time> <out.png> [yaw] [dist]

func _init() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var model: String = a[0]
	var anim: String = a[1] if a.size() > 1 else "idle"
	var tt: float = float(a[2]) if a.size() > 2 else 0.3
	var out: String = a[3] if a.size() > 3 else "/tmp/prev.png"
	var yaw: float = float(a[4]) if a.size() > 4 else 35.0
	var dist: float = float(a[5]) if a.size() > 5 else 3.0
	var root := Node3D.new()
	get_root().add_child(root)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.35, 0.55, 0.85); sm.sky_horizon_color = Color(0.75, 0.82, 0.9)
	sm.ground_bottom_color = Color(0.2, 0.22, 0.18); sm.ground_horizon_color = Color(0.6, 0.65, 0.6)
	sky.sky_material = sm
	e.background_mode = Environment.BG_SKY; e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.ambient_light_energy = 0.8
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.ssao_enabled = true
	e.glow_enabled = true; e.glow_intensity = 0.4; e.glow_hdr_threshold = 1.2
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 30, 0); sun.light_energy = 1.6; sun.shadow_enabled = true
	sun.light_color = Color(1.0, 0.95, 0.86)
	root.add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(20, 20)
	g.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.33, 0.42, 0.28); gm.roughness = 0.95
	g.material_override = gm
	root.add_child(g)
	var scn: PackedScene = load(model)
	var inst := scn.instantiate()
	root.add_child(inst)
	CreatureMat.apply(inst, CreatureMat.make())
	var ap: AnimationPlayer = inst.find_children("*", "AnimationPlayer", true, false)[0]
	print("ANIMS ", ap.get_animation_list())
	var aabb := AABB()
	for c in inst.find_children("*", "MeshInstance3D", true, false):
		aabb = (c as MeshInstance3D).get_aabb()
	print("AABB ", aabb)
	var cam := Camera3D.new()
	root.add_child(cam)
	var ctr := aabb.get_center()
	var y := deg_to_rad(yaw)
	cam.fov = 35
	cam.look_at_from_position(ctr + Vector3(sin(y), 0.45, cos(y)).normalized() * dist, ctr)
	var specs: Array = []
	for i in range(6, a.size()):
		specs.append(a[i].split(":"))
	if specs.is_empty():
		specs.append([anim, str(tt), str(yaw)])
	var imgs: Array[Image] = []
	for sp in specs:
		var yy := deg_to_rad(float(sp[2]))
		cam.look_at_from_position(ctr + Vector3(sin(yy), 0.35, cos(yy)).normalized() * dist, ctr)
		ap.play(sp[0])
		ap.seek(float(sp[1]) * ap.current_animation_length, true)
		ap.pause()
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		imgs.append(get_root().get_texture().get_image())
	var w := imgs[0].get_width(); var h := imgs[0].get_height()
	var cols: int = mini(imgs.size(), 4)
	var rows: int = ceili(imgs.size() / float(cols))
	var sheet := Image.create(w * cols / 2, h * rows / 2, false, imgs[0].get_format())
	for i in imgs.size():
		imgs[i].resize(w / 2, h / 2)
		sheet.blit_rect(imgs[i], Rect2i(0, 0, w / 2, h / 2), Vector2i((i % cols) * w / 2, (i / cols) * h / 2))
	sheet.save_png(out)
	print("SAVED ", out)
	quit()
