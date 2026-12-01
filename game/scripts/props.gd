class_name Props
## Scatter Blender props over the world (chunked MultiMesh for nature, instances for buildings).

const CHUNK := 48.0
static var _mesh_cache := {}
static var mat: ShaderMaterial


static func mesh(name: String) -> Mesh:
	if _mesh_cache.has(name):
		return _mesh_cache[name]
	var ps: PackedScene = load("res://assets/props/%s.glb" % name)
	var root := ps.instantiate()
	var mi := root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var m: Mesh = mi.mesh
	root.free()
	_mesh_cache[name] = m
	return m


static func material() -> ShaderMaterial:
	if mat == null:
		mat = CreatureMat.make({"detail_scale": 3.0, "detail_strength": 0.7})
	return mat


## static single prop with collision blocker
static func place(w: World, name: String, p: Vector3, yaw := 0.0, s := 1.0, block := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(name)
	mi.material_override = material()
	w.props_root.add_child(mi)
	p.y = w.height(p.x, p.z) if p.y == 0.0 else p.y
	mi.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), p)
	if block > 0.0:
		w.add_blocker(p.x, p.z, block * s)
	return mi


static func place_local(parent: Node3D, name: String, p: Vector3, yaw := 0.0, s := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(name)
	mi.material_override = material()
	parent.add_child(mi)
	mi.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), p)
	return mi


static func populate(w: World) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	_town(w, rng)
	var dens := 1.0 if w.quality >= 2 else (0.65 if w.quality == 1 else 0.4)
	# name -> [biome, count, scale min, max, blocker radius, slope max]
	var table := [
		["bamboo", "bamboo", 520, 0.8, 1.25, 0.7],
		["tree_broad", "bamboo", 70, 0.9, 1.3, 1.0],
		["tree_pine", "bamboo", 50, 0.9, 1.4, 0.9],
		["tree_sakura", "bamboo", 24, 0.9, 1.2, 0.9],
		["rock_moss", "bamboo", 90, 0.6, 1.6, 1.0],
		["crystal_g", "bamboo", 26, 0.8, 1.3, 0.5],
		["mushroom", "bamboo", 60, 0.8, 1.4, 0.0],
		["tree_swamp", "swamp", 150, 0.9, 1.5, 1.0],
		["reeds", "swamp", 320, 0.8, 1.4, 0.0],
		["mushroom", "swamp", 140, 0.9, 1.8, 0.0],
		["rock_moss", "swamp", 60, 0.6, 1.4, 1.0],
		["crystal_p", "swamp", 30, 0.8, 1.4, 0.5],
		["tree_dead", "volcano", 90, 0.8, 1.4, 0.6],
		["rock_lava", "volcano", 240, 0.6, 2.4, 1.1],
		["rock_a", "volcano", 80, 0.8, 2.0, 1.0],
		["crystal_o", "volcano", 40, 0.8, 1.6, 0.5],
	]
	var buckets := {}  # name|chunk -> Array[Transform3D]
	for row in table:
		var n: String = row[0]
		var want: String = row[1]
		var cnt := int(row[2] * dens)
		var placed := 0
		var tries := 0
		while placed < cnt and tries < cnt * 12:
			tries += 1
			var x := rng.randf_range(-World.HALF + 6, World.HALF - 6)
			var z := rng.randf_range(-World.HALF + 6, World.HALF - 6)
			if w.biome_at(x, z) != want: continue
			if w.terrain_kind(x, z) != "ground": continue
			if w.road(x, z) > 0.2: continue
			if w.normal(x, z).y < 0.82 and n != "rock_lava": continue
			var bad := false
			for k in World.SPOTS:
				var sp: Vector3 = World.SPOTS[k]
				if Vector2(sp.x - x, sp.z - z).length() < 9.0:
					bad = true
			if bad: continue
			var s := rng.randf_range(row[3], row[4])
			var p := Vector3(x, w.height(x, z) - 0.05, z)
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s)
			var key := "%s|%d|%d" % [n, floori(x / CHUNK), floori(z / CHUNK)]
			if not buckets.has(key):
				buckets[key] = []
			buckets[key].append(Transform3D(b, p))
			if row[5] > 0.0:
				w.add_blocker(x, z, row[5] * s)
			placed += 1
	# lily pads on water
	for i in int(160 * dens):
		var x := rng.randf_range(40, World.HALF - 6)
		var z := rng.randf_range(-World.HALF + 6, World.HALF - 6)
		if w.terrain_kind(x, z) != "water": continue
		var key := "lily|%d|%d" % [floori(x / CHUNK), floori(z / CHUNK)]
		if not buckets.has(key): buckets[key] = []
		buckets[key].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(x, World.WATER_Y + 0.03, z)))
	var vis := 150.0 if w.quality >= 2 else (80.0 if w.quality == 1 else 60.0)
	for key in buckets:
		var parts: PackedStringArray = key.split("|")
		var arr: Array = buckets[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh(parts[0])
		mm.instance_count = arr.size()
		for i in arr.size():
			mm.set_instance_transform(i, arr[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = material()
		var small := parts[0] in ["mushroom", "reeds", "lily", "crystal_g", "crystal_p", "crystal_o"]
		mmi.visibility_range_end = vis * (0.55 if small else 1.0)
		mmi.visibility_range_end_margin = 10.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF if w.quality >= 2 else GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		if small or w.quality == 0 or (w.quality == 1 and parts[0] in ["bamboo", "rock_moss", "rock_lava", "rock_a"]):
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.props_root.add_child(mmi)


static func _town(w: World, rng: RandomNumberGenerator) -> void:
	var S: Dictionary = World.SPOTS
	place(w, "pagoda", Vector3(0, 0, -26), 0.0, 1.2, 6.0)
	place(w, "stall", S.shop + Vector3(0, 0, -2), PI * 0.5, 1.3, 2.2)
	place(w, "house", S.shop + Vector3(-7, 0, -2), PI * 0.5, 1.0, 4.0)
	place(w, "altar", S.incubator, 0.0, 1.0, 0.0)
	place(w, "board", S.market + Vector3(-2, 0, 0), PI * 0.5, 1.2, 1.4)
	place(w, "stall", S.market + Vector3(-3, 0, 4), PI * 0.5, 1.0, 2.0)
	for i in 10:  # arena ring
		var a := i / 10.0 * TAU
		place(w, "ring", S.arena + Vector3(cos(a), 0, sin(a)) * 8.5, -a + PI * 0.5, 1.0, 0.0)
	for i in 8:  # sanctuary fence
		var a := i / 8.0 * TAU
		place(w, "fence", S.sanct + Vector3(cos(a), 0, sin(a)) * 9.0, -a + PI * 0.5, 1.0, 0.0)
	# houses ring
	for i in 9:
		var a := -PI * 0.5 + (i - 4) * 0.34 + PI
		var p := Vector3(cos(a), 0, sin(a)) * 33.0
		if i == 4: continue
		place(w, "house", p, -a - PI * 0.5, rng.randf_range(0.9, 1.2), 4.2)
	for i in 6:
		var a := (i - 2.5) * 0.4
		place(w, "house", Vector3(cos(a), 0, sin(a)) * 32.0 + Vector3(4, 0, 0), -a - PI * 0.5, 1.0, 4.2)
	# town wall with 3 gates toward the portals
	var gates := []
	for k in ["portal_bamboo", "portal_swamp", "portal_volcano"]:
		var d: Vector3 = S[k]
		gates.append(atan2(d.z, d.x))
	var n := 34
	for i in n:
		var a := i / float(n) * TAU
		var near_gate := false
		for g in gates:
			if absf(wrapf(a - g, -PI, PI)) < 0.12: near_gate = true
		var p := Vector3(cos(a), 0, sin(a)) * (World.TOWN_R + 2.0)
		if near_gate: continue
		place(w, "wall", p, -a + PI * 0.5, 1.02, 0.0)
	for g in gates:
		var p := Vector3(cos(g), 0, sin(g)) * (World.TOWN_R + 2.0)
		place(w, "gate", p, -g + PI * 0.5, 1.0, 0.0)
		for sd in [-1.0, 1.0]:
			var q: Vector3 = p + Vector3(-sin(g), 0, cos(g)) * 3.2 * sd
			w.add_blocker(q.x, q.z, 0.6)
	# wall collision as dense blocker ring (gaps at gates)
	for i in 200:
		var a := i / 200.0 * TAU
		var gap := false
		for g in gates:
			if absf(wrapf(a - g, -PI, PI)) < 0.055: gap = true
		if gap: continue
		var p := Vector3(cos(a), 0, sin(a)) * (World.TOWN_R + 2.0)
		w.add_blocker(p.x, p.z, 1.0)
	# lanterns along plaza and roads
	for i in 12:
		var a := i / 12.0 * TAU
		var p := Vector3(cos(a), 0, sin(a)) * 11.0
		place(w, "lantern", p, a, 1.0, 0.4)
		w.interactables.append({"pos": p + Vector3(0, 1.8, 0), "kind": "light"})
	for k in ["portal_bamboo", "portal_swamp", "portal_volcano"]:
		var d: Vector3 = S[k]
		place(w, "portal", d, atan2(d.x, d.z), 1.0, 0.0)
		for sd in [-1.0, 1.0]:
			var side: Vector3 = Vector3(d.z, 0, -d.x).normalized() * 2.8 * sd
			w.add_blocker(d.x + side.x, d.z + side.z, 0.7)
	for t in 14:  # sakura & pines inside town
		var a := rng.randf() * TAU
		var r := rng.randf_range(18, 28)
		var p := Vector3(cos(a), 0, sin(a)) * r
		var ok := true
		for k in S:
			if (S[k] as Vector3).distance_to(p) < 9.0: ok = false
		if ok:
			place(w, "tree_sakura" if t % 2 == 0 else "tree_broad2", p, rng.randf() * TAU, rng.randf_range(0.8, 1.1), 0.6)
