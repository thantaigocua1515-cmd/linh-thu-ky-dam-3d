extends SceneTree
## godot --path game -s res://tools/world_shot.gd -- <quality> <out_prefix> [t]

func _init() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var q := int(a[0]) if a.size() > 0 else 2
	var out: String = a[1] if a.size() > 1 else "/tmp/w"
	var root := Node3D.new()
	get_root().add_child(root)
	var atmo := Atmo.new()
	root.add_child(atmo)
	atmo.setup(q)
	atmo.t = float(a[2]) if a.size() > 2 else 0.36
	atmo.apply()
	var t0 := Time.get_ticks_msec()
	var w := World.new()
	root.add_child(w)
	w.build(q)
	print("WORLD BUILT ms=", Time.get_ticks_msec() - t0)
	var cam := Camera3D.new()
	cam.far = 600
	root.add_child(cam)
	var shots := [
		["town", Vector3(0, 0, 6), Vector3(0, 9, 26)],
		["townhigh", Vector3(0, 0, 0), Vector3(30, 55, 70)],
		["bamboo", Vector3(-30, 0, -120), Vector3(-30, 6, -100)],
		["swamp", Vector3(130, 0, 20), Vector3(110, 6, 30)],
		["volcano", Vector3(-120, 0, 120), Vector3(-90, 10, 95)],
		["map", Vector3(0, 0, 0), Vector3(0, 380, 1)],
	]
	for s in shots:
		var tgt: Vector3 = s[1]
		var pos: Vector3 = s[2]
		tgt.y = w.height(tgt.x, tgt.z) + 1.5
		pos.y += w.height(pos.x, pos.z)
		cam.position = pos
		cam.look_at(tgt)
		w.set_grass_center(tgt)
		atmo.set_biome(w.biome_at(tgt.x, tgt.z))
		for i in 3:
			atmo.update(0.5, tgt)
		for i in 8:
			await process_frame
		get_root().get_texture().get_image().save_png("%s_%s.png" % [out, s[0]])
		print("SHOT ", s[0], " biome=", w.biome_at(tgt.x, tgt.z), " kind=", w.terrain_kind(tgt.x, tgt.z))
	quit()
