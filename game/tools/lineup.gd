extends SceneTree
## godot --path game -s res://tools/lineup.gd -- <out.png> <anim> <t> <yaw> id1 id2 ...

func _init() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	var anim: String = a[1]
	var tt := float(a[2])
	var yaw := deg_to_rad(float(a[3]))
	var ids := a.slice(4)
	var root := Node3D.new()
	get_root().add_child(root)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.35, 0.55, 0.85); sm.sky_horizon_color = Color(0.75, 0.82, 0.9)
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
	root.add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(60, 60)
	g.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.33, 0.42, 0.28); gm.roughness = 0.95
	g.material_override = gm
	root.add_child(g)
	var x := 0.0
	var maxh := 0.0
	for id in ids:
		var scn: PackedScene = load("res://assets/models/%s.glb" % id)
		var inst: Node3D = scn.instantiate()
		root.add_child(inst)
		CreatureMat.apply(inst, CreatureMat.make())
		var aabb := AABB()
		for c in inst.find_children("*", "MeshInstance3D", true, false):
			aabb = aabb.merge((c as MeshInstance3D).get_aabb()) if aabb.size != Vector3.ZERO else (c as MeshInstance3D).get_aabb()
		x += aabb.size.x * 0.5 + 0.35
		inst.position = Vector3(x, 0, 0)
		x += aabb.size.x * 0.5 + 0.35
		maxh = maxf(maxh, aabb.size.y)
		inst.rotation.y = yaw
		var ap: AnimationPlayer = inst.find_children("*", "AnimationPlayer", true, false)[0]
		ap.play(anim)
		ap.seek(tt * ap.current_animation_length, true)
		ap.pause()
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 30
	var ctr := Vector3(x * 0.5, maxh * 0.45, 0)
	cam.look_at_from_position(ctr + Vector3(0, x * 0.18, x * 0.9), ctr)
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	get_root().get_texture().get_image().save_png(out)
	print("SAVED ", out)
	quit()
