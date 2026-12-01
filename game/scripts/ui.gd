extends CanvasLayer
## HUD, menus, touch controls. All built in code, Vietnamese text.

var g
var font: Font
var fontb: Font
var root: Control
var hud_c: Control
var hp_bar: ProgressBar
var xp_bar: ProgressBar
var name_l: Label
var gold_l: Label
var clock_l: Label
var biome_l: Label
var prompt_b: Button
var toasts: VBoxContainer
var banner_box: PanelContainer
var banner_t: Label
var banner_s: Label
var banner_time = 0.0
var cards: VBoxContainer
var skill_btns: Array = []
var modal: Control
var modal_name = ""
var modal_arg = null
var joy: Control
var joy_knob: Control
var joy_id = -1
var joy_c = Vector2.ZERO
var cam_id = -1
var cam_last = Vector2.ZERO
var mini_map: TextureRect
var mini_dot: Control
var touch = false

const C_BG := Color(0.09, 0.07, 0.06, 0.86)
const C_EDGE := Color(0.72, 0.56, 0.32)
const C_TXT := Color(0.96, 0.92, 0.84)
const C_GOLD := Color(1.0, 0.82, 0.4)


func _ready() -> void:
	layer = 10
	font = load("res://assets/fonts/BeVietnamPro-SemiBold.ttf")
	fontb = load("res://assets/fonts/BeVietnamPro-Bold.ttf")
	touch = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th = Theme.new()
	th.default_font = font
	th.default_font_size = 17
	th.set_color("font_color", "Label", C_TXT)
	th.set_color("font_color", "Button", C_TXT)
	th.set_stylebox("normal", "Button", _sb(Color(0.2, 0.14, 0.09, 0.95), C_EDGE, 8))
	th.set_stylebox("hover", "Button", _sb(Color(0.3, 0.21, 0.12, 0.95), C_GOLD, 8))
	th.set_stylebox("pressed", "Button", _sb(Color(0.4, 0.27, 0.12, 0.95), C_GOLD, 8))
	th.set_stylebox("disabled", "Button", _sb(Color(0.15, 0.13, 0.12, 0.8), Color(0.35, 0.3, 0.25), 8))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_stylebox("panel", "PanelContainer", _sb(C_BG, C_EDGE, 12))
	th.set_stylebox("normal", "LineEdit", _sb(Color(0.05, 0.04, 0.03, 0.9), C_EDGE, 6))
	root.theme = th
	add_child(root)
	toasts = VBoxContainer.new()
	toasts.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toasts.position = Vector2(-260, 92); toasts.size = Vector2(520, 10)
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	root.add_child(toasts)
	banner_box = PanelContainer.new()
	banner_box.set_anchors_preset(Control.PRESET_CENTER)
	banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bv = VBoxContainer.new(); banner_box.add_child(bv)
	banner_t = _lbl("", 34, C_GOLD, true); banner_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; bv.add_child(banner_t)
	banner_s = _lbl("", 18); banner_s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; banner_s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; banner_s.custom_minimum_size.x = 420; bv.add_child(banner_s)
	banner_box.visible = false
	root.add_child(banner_box)
	GS.toast.connect(func(t, k): toast(t, k))


func _sb(bg: Color, edge: Color, r := 10, w := 2) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = bg; s.border_color = edge
	s.set_border_width_all(w); s.set_corner_radius_all(r)
	s.content_margin_left = 12; s.content_margin_right = 12; s.content_margin_top = 8; s.content_margin_bottom = 8
	s.shadow_color = Color(0, 0, 0, 0.35); s.shadow_size = 4
	return s


func _lbl(t: String, size := 17, col := C_TXT, bold := false) -> Label:
	var l = Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 4)
	if bold: l.add_theme_font_override("font", fontb)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _btn(t: String, f: Callable, size := 17, minw := 0.0) -> Button:
	var b = Button.new()
	b.text = t
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(f)
	b.focus_mode = Control.FOCUS_NONE
	if minw > 0: b.custom_minimum_size.x = minw
	if touch: b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, 44)
	return b


func _bar(col: Color, h := 14.0, w := 220.0) -> ProgressBar:
	var p = ProgressBar.new()
	p.show_percentage = false
	p.custom_minimum_size = Vector2(w, h)
	var bg = StyleBoxFlat.new(); bg.bg_color = Color(0.05, 0.04, 0.03, 0.9); bg.set_corner_radius_all(4); bg.border_color = Color(0.3, 0.24, 0.16); bg.set_border_width_all(1)
	var fg = StyleBoxFlat.new(); fg.bg_color = col; fg.set_corner_radius_all(4)
	p.add_theme_stylebox_override("background", bg)
	p.add_theme_stylebox_override("fill", fg)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


# ---------------- title ----------------
func title() -> void:
	var m = _modal("Linh Thú Kỳ Đàm", false, 300.0)
	var v: VBoxContainer = m.get_meta("body")
	v.add_child(_lbl("Săn bắt · Thu phục · Nuôi dưỡng · Cưỡi linh thú", 18, C_GOLD))
	v.add_child(_lbl("Tên tu sĩ:"))
	var le = LineEdit.new(); le.text = "Tu Sĩ"; le.max_length = 16; le.custom_minimum_size = Vector2(300, 40)
	v.add_child(le)
	var h = HBoxContainer.new(); v.add_child(h)
	var pick = ["nam"]
	var bn = _btn("Nam tu sĩ", func(): pick[0] = "nam"; toast("Chọn: Nam tu sĩ"), 18, 150)
	var bf = _btn("Nữ tu sĩ", func(): pick[0] = "nu"; toast("Chọn: Nữ tu sĩ"), 18, 150)
	h.add_child(bn); h.add_child(bf)
	v.add_child(_btn("Bắt đầu hành trình", func():
		GS.new_game(le.text.strip_edges() if le.text.strip_edges() != "" else "Tu Sĩ", pick[0])
		close(); g.start(), 20))
	v.add_child(_lbl("Bản desktop: Forward+ · Bản web: đồ họa giảm", 13, Color(0.7, 0.66, 0.6)))


# ---------------- HUD ----------------
func hud() -> void:
	if hud_c: hud_c.queue_free()
	hud_c = Control.new(); hud_c.set_anchors_preset(Control.PRESET_FULL_RECT); hud_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud_c)
	root.move_child(hud_c, 0)
	var tl = PanelContainer.new(); tl.position = Vector2(12, 12); hud_c.add_child(tl)
	var tv = VBoxContainer.new(); tl.add_child(tv)
	name_l = _lbl("", 18, C_GOLD, true); tv.add_child(name_l)
	hp_bar = _bar(Color(0.86, 0.3, 0.26)); tv.add_child(hp_bar)
	xp_bar = _bar(Color(0.45, 0.7, 1.0), 6); tv.add_child(xp_bar)
	gold_l = _lbl(""); tv.add_child(gold_l)
	var tr = PanelContainer.new(); tr.set_anchors_preset(Control.PRESET_TOP_RIGHT); tr.position = Vector2(-212, 12); tr.custom_minimum_size = Vector2(200, 0); hud_c.add_child(tr)
	var rv = VBoxContainer.new(); tr.add_child(rv)
	clock_l = _lbl("", 16); rv.add_child(clock_l)
	biome_l = _lbl("", 16, C_GOLD); rv.add_child(biome_l)
	mini_map = TextureRect.new(); mini_map.custom_minimum_size = Vector2(176, 176); mini_map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mini_map.texture = _minimap_tex(); mini_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rv.add_child(mini_map)
	mini_dot = ColorRect.new(); (mini_dot as ColorRect).color = Color(1, 0.95, 0.4); mini_dot.size = Vector2(6, 6); mini_map.add_child(mini_dot)
	var mb = GridContainer.new(); mb.columns = 3; rv.add_child(mb)
	for e in [["Linh Thú", "team"], ["Túi Đồ", "bag"], ["Bản Đồ", "map"], ["Đồ Giám", "dex"], ["Cưỡi", "_ride"], ["Menu", "pause"]]:
		var k: String = e[1]
		mb.add_child(_btn(e[0], func(): if k == "_ride": g.toggle_ride() else: open(k), 13))
	cards = VBoxContainer.new(); cards.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); cards.position = Vector2(12, -250); hud_c.add_child(cards)
	var sb = HBoxContainer.new(); sb.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); sb.position = Vector2(-300, -76); hud_c.add_child(sb)
	skill_btns = []
	for i in DB.hero_skills.size():
		var sk: Dictionary = DB.hero_skills[i]
		var b = _btn(str(i + 1), func(): g.hero_skill(i), 15)
		b.custom_minimum_size = Vector2(66, 62)
		b.tooltip_text = "%s (Lv%d)\n%s" % [sk.name, sk.unlock, sk.desc]
		b.clip_text = true
		sb.add_child(b)
		skill_btns.append(b)
	prompt_b = _btn("", func(): g.context_action(), 18)
	prompt_b.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); prompt_b.position = Vector2(-200, -140); prompt_b.custom_minimum_size = Vector2(400, 44)
	prompt_b.visible = false
	hud_c.add_child(prompt_b)
	if touch: _touch_controls()
	else:
		var hint = _lbl("WASD di chuyển · Chuột phải xoay · Space/Chuột trái đánh · 1–8 công pháp · Q/E kỹ năng thú · F thu phục/tương tác · R cưỡi · Tab/I/M/K menu", 13, Color(0.85, 0.8, 0.7))
		hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); hint.position = Vector2(-430, -24)
		hud_c.add_child(hint)


func _minimap_tex() -> ImageTexture:
	var n = 128
	var img = Image.create(n, n, false, Image.FORMAT_RGB8)
	var w: World = g.world
	for y in n:
		for x in n:
			var wx = (float(x) / n - 0.5) * World.HALF * 2.0
			var wz = (float(y) / n - 0.5) * World.HALF * 2.0
			var k = w.terrain_kind(wx, wz)
			var c = Color(0.3, 0.3, 0.3)
			match w.biome_at(wx, wz):
				"town": c = Color(0.62, 0.55, 0.42)
				"bamboo": c = Color(0.28, 0.45, 0.22)
				"swamp": c = Color(0.25, 0.32, 0.28)
				"volcano": c = Color(0.35, 0.22, 0.18)
			if k == "water": c = Color(0.18, 0.3, 0.38)
			elif k == "lava": c = Color(0.85, 0.35, 0.1)
			elif k == "wall": c = c.darkened(0.4)
			if w.road(wx, wz) > 0.5: c = c.lerp(Color(0.7, 0.6, 0.45), 0.6)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


func _touch_controls() -> void:
	joy = Control.new(); joy.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); joy.position = Vector2(40, -230); joy.size = Vector2(180, 180)
	var ring = Panel.new(); ring.add_theme_stylebox_override("panel", _sb(Color(0, 0, 0, 0.25), Color(1, 1, 1, 0.35), 90)); ring.size = Vector2(180, 180); ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy.add_child(ring)
	joy_knob = Panel.new(); joy_knob.add_theme_stylebox_override("panel", _sb(Color(1, 0.9, 0.7, 0.45), Color(1, 1, 1, 0.6), 36)); joy_knob.size = Vector2(72, 72); joy_knob.position = Vector2(54, 54); joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy.add_child(joy_knob)
	joy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_c.add_child(joy)
	cards.position = Vector2(12, -420)
	var acts = VBoxContainer.new(); acts.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); acts.position = Vector2(-150, -330); hud_c.add_child(acts)
	for e in [["Đánh", func(): g.do_attack()], ["Thu phục", func(): g.context_action()], ["Cưỡi", func(): g.toggle_ride()]]:
		var b = _btn(e[0], e[1], 18); b.custom_minimum_size = Vector2(130, 64); acts.add_child(b)


func _input(e: InputEvent) -> void:
	if not touch or hud_c == null or modal != null: return
	var vs = root.get_viewport_rect().size
	if e is InputEventScreenTouch:
		if e.pressed:
			if e.position.x < vs.x * 0.4 and e.position.y > vs.y * 0.4 and joy_id < 0:
				joy_id = e.index; joy_c = e.position
				joy.global_position = e.position - Vector2(90, 90)
			elif e.position.x > vs.x * 0.4 and cam_id < 0:
				cam_id = e.index; cam_last = e.position
		else:
			if e.index == joy_id:
				joy_id = -1; g.move_in = Vector2.ZERO; joy_knob.position = Vector2(54, 54)
			if e.index == cam_id: cam_id = -1
	elif e is InputEventScreenDrag:
		if e.index == joy_id:
			var d: Vector2 = (e.position - joy_c).limit_length(70.0)
			g.move_in = d / 70.0
			joy_knob.position = Vector2(54, 54) + d
		elif e.index == cam_id:
			g.touch_cam += e.position - cam_last
			cam_last = e.position


func _process(dt: float) -> void:
	if banner_time > 0.0:
		banner_time -= dt
		banner_box.modulate.a = clampf(banner_time, 0.0, 1.0)
		if banner_time <= 0.0: banner_box.visible = false
	if hud_c == null or g.hero == null: return
	var h: Unit = g.hero
	name_l.text = "%s · Tu vi Lv%d" % [GS.s.name, GS.s.lvl]
	hp_bar.max_value = h.st.hp; hp_bar.value = h.hp
	xp_bar.max_value = DB.xp_need(int(GS.s.lvl)) * 2; xp_bar.value = int(GS.s.xp)
	gold_l.text = "Linh thạch: %d   Bùa: %d" % [int(GS.s.gold), GS.count("phu") + GS.count("phuCao") + GS.count("phuThan")]
	clock_l.text = "%s · %s" % [g.atmo.clock_text(), {"clear": "Quang đãng", "rain": "Mưa", "ash": "Tro bụi", "mist": "Sương mù"}.get(g.atmo.weather, "")]
	biome_l.text = DB.BIOME_NAME.get(g.biome, "Bí Cảnh") if g.mode == "world" else ("Bí Cảnh · Đợt %d/4" % g.modes.wave if g.mode == "dungeon" else "Đấu Trường · %ds" % int(g.modes.duel_t))
	var p: Vector3 = h.position
	mini_dot.position = Vector2((p.x / (World.HALF * 2.0) + 0.5) * 176.0 - 3.0, (p.z / (World.HALF * 2.0) + 0.5) * 176.0 - 3.0)
	for i in skill_btns.size():
		var sk: Dictionary = DB.hero_skills[i]
		var b: Button = skill_btns[i]
		var locked = int(sk.unlock) > int(GS.s.lvl)
		var cd: float = g.hero_cds[i]
		b.disabled = locked
		b.text = ("%d\nLv%d" % [i + 1, sk.unlock]) if locked else ("%d\n%.0fs" % [i + 1, cd] if cd > 0.0 else "%d\n%s" % [i + 1, sk.name.split(" ")[0]])
	_cards()


var _card_sig = ""
func _cards() -> void:
	var sig = str(g.allies.size())
	if sig != _card_sig or cards.get_child_count() != g.allies.size():
		_card_sig = sig
		for c in cards.get_children(): c.queue_free()
		for i in g.allies.size():
			var b = Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(250, 58)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.pressed.connect(func(): g.beast_skill(i))
			b.add_theme_font_size_override("font_size", 14)
			var bar = _bar(Color(0.36, 0.9, 0.5), 6, 220); bar.position = Vector2(14, 46); bar.name = "hp"
			b.add_child(bar)
			cards.add_child(b)
	for i in g.allies.size():
		var a: Unit = g.allies[i]
		if i >= cards.get_child_count(): break
		var b: Button = cards.get_child(i)
		var k = a.ready_skill(false)
		var key = "Q" if i == 0 else "E"
		b.text = "[%s] %s Lv%d · %s" % [key, DB.bname(a.beast), a.beast.lvl, ("Kiệt sức %ds" % ceili(a.revive_t)) if a.dead else (a.skills[k].name if k >= 0 else "hồi chiêu")]
		var bar: ProgressBar = b.get_node("hp")
		bar.max_value = a.st.hp; bar.value = a.hp


func skill_flash(_i: int) -> void:
	pass


func prompt(t: String) -> void:
	if prompt_b == null: return
	prompt_b.visible = t != ""
	prompt_b.text = t


func toast(t: String, kind := "") -> void:
	var col = {"warn": Color(1, 0.6, 0.5), "gold": C_GOLD, "good": Color(0.6, 1, 0.65), "loot": Color(0.95, 0.88, 0.7), "skill": Color(0.7, 0.85, 1)}.get(kind, C_TXT)
	var p = PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.06, 0.05, 0.78), Color(col, 0.6), 8, 1))
	var l = _lbl(t, 15, col); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 480
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toasts.add_child(p)
	while toasts.get_child_count() > 5: toasts.get_child(0).free()
	var tw = p.create_tween()
	tw.tween_interval(3.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)


func banner(t: String, s := "") -> void:
	banner_t.text = t; banner_s.text = s
	banner_box.visible = true
	banner_box.modulate.a = 1.0
	banner_box.position = root.get_viewport_rect().size * Vector2(0.5, 0.28) - banner_box.size * 0.5
	banner_box.reset_size()
	await get_tree().process_frame
	banner_box.position = root.get_viewport_rect().size * Vector2(0.5, 0.26) - banner_box.size * 0.5
	banner_time = 3.0


func result(t: String, lines: Array, done: Callable) -> void:
	var m = _modal(t, false)
	var v: VBoxContainer = m.get_meta("body")
	for l in lines: v.add_child(_lbl("• " + str(l), 17))
	v.add_child(_btn("Trở về", func(): close(); done.call(), 18))


# ---------------- modal menus ----------------
func _modal(title_t: String, closable := true, max_h := 620.0) -> PanelContainer:
	close()
	g.paused = g.hero != null and true
	modal = Control.new(); modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim = ColorRect.new(); dim.color = Color(0, 0, 0, 0.45); dim.set_anchors_preset(Control.PRESET_FULL_RECT); modal.add_child(dim)
	root.add_child(modal)
	var vs = root.get_viewport_rect().size
	var p = PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(Color(0.12, 0.09, 0.07, 0.96), C_EDGE, 14, 3))
	var w = minf(760.0, vs.x - 24.0); var h = minf(max_h, vs.y - 24.0)
	p.position = (vs - Vector2(w, h)) * 0.5; p.size = Vector2(w, h)
	modal.add_child(p)
	var outer = VBoxContainer.new(); p.add_child(outer)
	var top = HBoxContainer.new(); outer.add_child(top)
	var tl = _lbl(title_t, 24, C_GOLD, true); tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(tl)
	if closable: top.add_child(_btn("Đóng ✕", close, 15))
	var sc = ScrollContainer.new(); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(sc)
	var body = VBoxContainer.new(); body.size_flags_horizontal = Control.SIZE_EXPAND_FILL; body.add_theme_constant_override("separation", 8)
	sc.add_child(body)
	p.set_meta("body", body)
	return p


func close() -> void:
	if modal: modal.queue_free()
	modal = null
	modal_name = ""
	root.get_viewport().gui_release_focus()
	if g and g.hero: g.paused = false


func refresh() -> void:
	if modal_name != "": open(modal_name, modal_arg)


func open(n: String, arg = null) -> void:
	if g.hero == null: return
	if modal_name == n and arg == modal_arg and modal != null and not _reopen:
		close(); return
	var titles = {"team": "Linh Thú", "bag": "Túi Đồ", "shop": "Tiệm Tạp Hóa", "incubator": "Lò Ấp Trứng", "sanct": "Linh Viên", "market": "Chợ Linh Thú",
		"arena": "Đấu Trường", "elder": "Trưởng Lão", "dungeon": "Bí Cảnh", "map": "Bản Đồ", "dex": "Đồ Giám", "help": "Hướng Dẫn", "pause": "Tạm Dừng"}
	var m = _modal(titles.get(n, n))
	modal_name = n; modal_arg = arg
	var v: VBoxContainer = m.get_meta("body")
	call("_m_" + n, v, arg)


var _reopen = false
func _re() -> void:
	_reopen = true
	refresh()
	_reopen = false


func _row(v: Control, cols: Array) -> HBoxContainer:
	var h = HBoxContainer.new(); h.add_theme_constant_override("separation", 8)
	for c in cols:
		if c is String:
			var l = _lbl(c, 15); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 200
			h.add_child(l)
		else: h.add_child(c)
	v.add_child(h)
	return h


func _m_team(v: VBoxContainer, _a) -> void:
	v.add_child(_lbl("Xuất chiến tối đa 2 · Thú cưỡi 1 · Linh Viên nuôi để sản xuất tài nguyên", 14, C_GOLD))
	for b in GS.s.beasts:
		var sp: Dictionary = DB.sp(b.sp)
		var st = DB.stats(b)
		var gr = DB.grade(b)
		var role = []
		if GS.s.fighters.has(b.uid): role.append("Xuất chiến")
		if GS.s.mount == b.uid: role.append("Thú cưỡi")
		if GS.s.sanct.has(b.uid): role.append("Linh Viên")
		var sks = []
		for sk in DB.skills.get(b.sp, []):
			sks.append(("✓ " if int(sk.unlock) <= int(b.lvl) else "Lv%d " % int(sk.unlock)) + sk.name)
		var info = "%s%s Lv%d · %s · %s %s\nMáu %d · Công %d · Thủ %d · Tốc %.1f · Bạo %d%%\nTư chất %s · %s · Thiên phú %s%s\nKỹ năng: %s" % [
			DB.bname(b), " ✦" if b.shiny else "", b.lvl, sp.element, DB.RARITY_NAME[int(sp.rarity)], ("[" + ", ".join(role) + "]") if role.size() else "",
			st.hp, st.atk, st.def, st.spd, roundi(st.crit * 100), gr[0], DB.natures[int(b.nature)].name, _pname(b.passive),
			("\nLinh khí: %s (%s)" % [b.gear.name, DB.bonus_text(b.gear.bonus)]) if b.get("gear") is Dictionary and not b.gear.is_empty() else "", ", ".join(sks)]
		var uid: String = b.uid
		var fb = _btn("Nghỉ" if GS.s.fighters.has(uid) else "Xuất chiến", func():
			if GS.s.fighters.has(uid): GS.s.fighters.erase(uid)
			elif GS.s.fighters.size() < 2: GS.s.fighters.append(uid); GS.s.sanct.erase(uid)
			else: toast("Đã đủ 2 linh thú xuất chiến"); return
			GS.dirty(); g.spawn_team(); _re(), 14)
		var mb = _btn("Cưỡi", func():
			if sp.get("mount") == null: toast("%s không cưỡi được" % DB.bname(b)); return
			GS.s.mount = uid; GS.dirty(); if g.riding: g.dismount(true)
			_re(), 14)
		mb.disabled = sp.get("mount") == null
		var col = VBoxContainer.new(); col.add_child(fb); col.add_child(mb)
		if b.get("gear") is Dictionary and not b.gear.is_empty(): col.add_child(_btn("Tháo đồ", func(): GS.unequip(uid); g.spawn_team(); _re(), 13))
		_row(v, [info, col])
		v.add_child(HSeparator.new())


func _pname(id) -> String:
	for p in DB.passives: if p.id == id: return p.name
	return "—"


func _m_bag(v: VBoxContainer, _a) -> void:
	v.add_child(_lbl("Linh thạch %d · Tài nguyên: %s" % [GS.s.gold, _res_text()], 14, C_GOLD))
	var cats = {}
	for id in GS.s.bag:
		if int(GS.s.bag[id]) <= 0 or not DB.items.has(id): continue
		var c: String = DB.items[id].cat
		if not cats.has(c): cats[c] = []
		cats[c].append(id)
	for c in cats:
		v.add_child(_lbl(DB.CAT_NAME.get(c, c), 18, C_GOLD, true))
		for id in cats[c]:
			var it: Dictionary = DB.items[id]
			var iid: String = id
			var ub = _btn("Dùng", func(): if g.use_item(iid): _re(), 14)
			ub.disabled = c in ["phu", "vat"]
			var sb = _btn("Bán %d" % DB.sell_price(id), func(): GS.sell_item(iid, 1); _re(), 14)
			_row(v, ["%s ×%d — %s" % [it.name, GS.count(id), it.desc], ub, sb])
	if GS.s.gear.size():
		v.add_child(_lbl("Linh Khí", 18, C_GOLD, true))
		for gr in GS.s.gear:
			var gid: String = gr.uid
			var eq = _btn("Trang bị", func():
				if GS.s.fighters.is_empty(): toast("Cần linh thú xuất chiến"); return
				var target: String = GS.s.fighters[0]
				GS.equip(gid, target); g.spawn_team(); toast("Đã trang bị cho %s" % DB.bname(GS.beast(target)), "good"); _re(), 14)
			var sl = _btn("Bán %d" % (30 * int(gr.rarity) * int(gr.rarity) + int(gr.lvl) * 4), func(): GS.sell_gear(gid); _re(), 14)
			_row(v, ["[%s] %s Lv%d — %s" % [DB.RARITY_NAME[int(gr.rarity)], gr.name, gr.lvl, DB.bonus_text(gr.bonus)], eq, sl])
	v.add_child(_lbl("Linh trứng: %d (mang tới Lò Ấp trong thành)" % GS.s.eggs.size(), 15))


func _res_text() -> String:
	var parts = []
	for k in GS.s.res:
		if int(GS.s.res[k]) > 0: parts.append("%s %d" % [DB.res_name.get(k, k), GS.s.res[k]])
	return ", ".join(parts) if parts.size() else "trống"


var shop_cat = "phu"
func _m_shop(v: VBoxContainer, _a) -> void:
	v.add_child(_lbl("Linh thạch: %d" % GS.s.gold, 16, C_GOLD))
	var tabs = HBoxContainer.new(); v.add_child(tabs)
	for c in ["phu", "dan", "qua", "cuon", "ruong", "trung"]:
		var cc: String = c
		var b = _btn(DB.CAT_NAME[c], func(): shop_cat = cc; _re(), 14)
		b.disabled = c == shop_cat
		tabs.add_child(b)
	for it in DB.item_list:
		if it.cat != shop_cat or int(it.get("price", 0)) <= 0: continue
		var iid: String = it.id
		var b1 = _btn("Mua %d" % it.price, func(): var e = GS.buy(iid); toast(e if e != "" else "Đã mua %s" % DB.items[iid].name, "warn" if e != "" else "good"); _re(), 14)
		var b5 = _btn("×5", func(): var e = GS.buy(iid, 5); toast(e if e != "" else "Đã mua 5 %s" % DB.items[iid].name, "warn" if e != "" else "good"); _re(), 14)
		_row(v, ["[%s] %s (có %d) — %s" % [DB.RARITY_NAME[int(it.rarity)], it.name, GS.count(iid), it.desc], b1, b5])
	v.add_child(_lbl("Bán tài nguyên", 18, C_GOLD, true))
	for k in GS.s.res:
		if int(GS.s.res[k]) <= 0: continue
		var kk: String = k
		_row(v, ["%s ×%d" % [DB.res_name.get(k, k), GS.s.res[k]], _btn("Bán hết", func(): toast("+%d linh thạch" % GS.sell_res(kk, 9999), "gold"); _re(), 14)])


func _m_incubator(v: VBoxContainer, _a) -> void:
	v.add_child(_lbl("Ô ấp: %d/%d" % [GS.s.incub.size(), GS.s.incubSlots], 16, C_GOLD))
	for i in GS.s.incub.size():
		var sl: Dictionary = GS.s.incub[i]
		var left = GS.incub_left(sl)
		var ii = i
		if left <= 0.0:
			_row(v, ["Trứng %s bậc %d — đã sẵn sàng!" % [sl.egg.el, sl.egg.tier], _btn("Nở trứng", func():
				var b = GS.hatch(ii)
				if b.size():
					banner("Linh thú chào đời!", "%s%s Lv%d" % [DB.bname(b), " ✦" if b.shiny else "", b.lvl])
					g.vfx.pillar(g.hero.position + Vector3(0, 0, -2), 1.2, 6.0, DB.sp(b.sp).element, 1.2)
					if GS.s.fighters.has(b.uid): g.spawn_team()
				_re(), 15)])
		else:
			_row(v, ["Trứng %s bậc %d — còn %ds" % [sl.egg.el, sl.egg.tier, int(left)], _btn("Tăng tốc (%d Quang Tinh)" % ceili(left / 30.0), func(): var e = GS.speed_hatch(ii); if e != "": toast(e, "warn"); _re(), 14)])
	v.add_child(_lbl("Trứng trong kho", 18, C_GOLD, true))
	for e in GS.s.eggs:
		var eid: String = e.id
		_row(v, ["Linh Trứng %s · bậc %d · ấp %ds" % ["Ngẫu nhiên" if e.el == "any" else e.el, e.tier, GS.EGG_DUR[clampi(int(e.tier), 1, 3)]], _btn("Đặt vào lò", func(): var er = GS.incubate(eid); if er != "": toast(er, "warn"); _re(), 14)])
	var n: int = int(GS.s.incubSlots)
	_row(v, ["Mở rộng lò: %d linh thạch, %d Hỏa Tinh, %d Quang Tinh" % [400 * n, 10 * n, 4 * n], _btn("Nâng cấp", func(): var er = GS.upgrade_incub(); toast(er if er != "" else "Đã mở thêm ô ấp", "warn" if er != "" else "good"); _re(), 14)])


func _m_sanct(v: VBoxContainer, _a) -> void:
	var got = GS.sanct_tick()
	if got.size():
		var t = []
		for k in got: t.append("+%d %s" % [got[k], DB.res_name.get(k, k)])
		toast("Thu hoạch: " + ", ".join(t), "gold")
	v.add_child(_lbl("Ô nuôi: %d/%d · Tài nguyên: %s" % [GS.s.sanct.size(), GS.s.sanctSlots, _res_text()], 15, C_GOLD))
	for b in GS.s.beasts:
		var uid: String = b.uid
		var inside: bool = GS.s.sanct.has(uid)
		var bt = _btn("Đưa ra" if inside else "Đưa vào", func():
			if inside: GS.s.sanct.erase(uid)
			elif GS.s.sanct.size() >= int(GS.s.sanctSlots): toast("Linh Viên đã đầy", "warn"); return
			else:
				GS.s.sanct.append(uid); GS.s.fighters.erase(uid); g.spawn_team()
			GS.dirty(); _re(), 14)
		var rel = _btn("Phóng sinh", func(): GS.release(uid); g.spawn_team(); _re(), 13)
		_row(v, ["%s Lv%d — %s %.1f/phút%s" % [DB.bname(b), b.lvl, DB.res_name.get(DB.sp(b.sp).produce, ""), GS.sanct_rate(b), " (đang nuôi)" if inside else ""], bt, rel])
	var n: int = int(GS.s.sanctSlots) - 2
	_row(v, ["Mở rộng: %d linh thạch, %d Khoáng Thạch, %d Linh Thảo" % [250 * n, 8 * n, 6 * n], _btn("Nâng cấp", func(): var er = GS.upgrade_sanct(); toast(er if er != "" else "Linh Viên mở rộng", "warn" if er != "" else "good"); _re(), 14)])


func _m_dungeon(v: VBoxContainer, key) -> void:
	var k: String = key if key is String else "bamboo"
	v.add_child(_lbl("Bí Cảnh %s · Lv%d+ · Đã chinh phục: %d" % [DB.BIOME_NAME[k], g.modes.DUN_LV[k], int(GS.s.clears.get(k, 0))], 17, C_GOLD))
	v.add_child(_lbl("3 đợt linh thú và trùm %s. Không thể cưỡi hay thu phục. Thắng nhận trứng hiếm, bảo rương, linh khí.\nLần đầu chinh phục nhận thưởng gấp đôi và Thiên Bảo Rương." % DB.bname({"sp": g.modes.BOSS[k]}), 15))
	v.add_child(_btn("Tiến vào", func(): close(); g.modes.start_dungeon(k), 18))


func _m_arena(v: VBoxContainer, _a) -> void:
	v.add_child(_lbl("Điểm đấu %d · Thắng %d · Thua %d" % [GS.s.rating, GS.s.wins, GS.s.losses], 17, C_GOLD))
	v.add_child(_lbl("Đội xuất chiến đấu với đội linh thú của người chơi khác (máy chủ) hoặc tán tu ngẫu nhiên. 90 giây.", 15))
	v.add_child(_btn("Đấu tán tu (ngẫu nhiên)", func(): close(); g.modes.start_duel({}), 17))
	var box = VBoxContainer.new(); v.add_child(box)
	box.add_child(_lbl("Đang tải đối thủ trực tuyến…", 14))
	var r: Dictionary = await GS.call_api("opponents")
	if not is_instance_valid(box): return
	for c in box.get_children(): c.queue_free()
	if not r.get("ok", false):
		box.add_child(_lbl(GS.ERR_TEXT.get(r.get("err", "offline"), "Máy chủ không phản hồi"), 14, Color(1, 0.6, 0.5)))
		return
	for o in r.get("list", []):
		var oo: Dictionary = o
		_row(box, ["%s · điểm %d · %d linh thú" % [o.name, int(o.get("rating", 1000)), o.get("team", []).size()], _btn("Khiêu chiến", func(): close(); g.modes.start_duel(oo), 14)])


func _m_market(v: VBoxContainer, _a) -> void:
	v.add_child(_lbl("Mua bán linh thú với người chơi khác. Linh thạch: %d" % GS.s.gold, 15, C_GOLD))
	var box = VBoxContainer.new(); v.add_child(box)
	box.add_child(_lbl("Đang tải chợ…", 14))
	var r: Dictionary = await GS.call_api("market")
	if not is_instance_valid(box): return
	for c in box.get_children(): c.queue_free()
	if not r.get("ok", false):
		box.add_child(_lbl(GS.ERR_TEXT.get(r.get("err", "offline"), "Máy chủ không phản hồi"), 14, Color(1, 0.6, 0.5)))
	else:
		for l in r.get("list", []):
			var ll: Dictionary = l
			var b: Dictionary = l.beast
			_row(box, ["%s Lv%d · %s · giá %d (người bán %s)" % [DB.bname(b), b.lvl, DB.grade(b)[0], l.price, l.get("sellerName", "?")], _btn("Mua", func():
				var rr: Dictionary = await GS.call_api("buy", {"lid": ll.lid, "gold": int(GS.s.gold)})
				if rr.get("ok", false):
					GS.s.gold = int(GS.s.gold) - int(ll.price); var nb: Dictionary = rr.beast; GS.add_beast(nb); toast("Đã mua %s" % DB.bname(nb), "good")
				else: toast(GS.ERR_TEXT.get(rr.get("err", ""), "Lỗi"), "warn")
				_re(), 14)])
	v.add_child(_lbl("Rao bán linh thú của bạn", 18, C_GOLD, true))
	for b in GS.s.beasts:
		if GS.s.fighters.has(b.uid) or GS.s.mount == b.uid: continue
		var bb: Dictionary = b
		var price = DB.value(b)
		_row(v, ["%s Lv%d · giá đề xuất %d" % [DB.bname(b), b.lvl, price], _btn("Rao bán", func():
			var rr: Dictionary = await GS.call_api("list", {"beast": bb, "price": price})
			if rr.get("ok", false): GS.s.beasts.erase(bb); GS.s.sanct.erase(bb.uid); GS.dirty(); toast("Đã rao bán", "good")
			else: toast(GS.ERR_TEXT.get(rr.get("err", ""), "Lỗi"), "warn")
			_re(), 14)])


func _m_elder(v: VBoxContainer, _a) -> void:
	v.add_child(_lbl("Trưởng Lão: “Hãy làm yếu linh thú rồi dùng bùa thu phục. Linh thú hệ khắc chế gây thêm 50% sát thương. Ba bí cảnh ở rìa bản đồ cất giữ trùm và báu vật.”", 16))
	var caught = 0
	for k in GS.s.dex: if int(GS.s.dex[k].caught) > 0: caught += 1
	v.add_child(_lbl("Đồ giám: %d/18 loài đã thu phục" % caught, 15, C_GOLD))
	if int(GS.s.get("tutorial", 0)) == 0:
		v.add_child(_btn("Nhận quà tân thủ (5 bùa, 2 đan)", func(): GS.add_item("phu", 5); GS.add_item("danHoi", 2); GS.s.tutorial = 1; toast("Đã nhận quà", "good"); _re(), 15))
	v.add_child(_btn("Lưu đám mây ngay", func(): await GS.cloud_save(); toast("Đã lưu lên máy chủ (%s)" % GS.store if GS.online else "Máy chủ không phản hồi"), 15))


func _m_map(v: VBoxContainer, _a) -> void:
	var t = TextureRect.new(); t.texture = mini_map.texture; t.custom_minimum_size = Vector2(440, 440); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	v.add_child(t)
	v.add_child(_lbl("Trung tâm: Thanh Vân Thành · Bắc: Trúc Lâm · Đông: Độc Chiểu · Tây Nam: Hỏa Diệm Sơn. Cổng bí cảnh ở cuối mỗi con đường.", 15))


func _m_dex(v: VBoxContainer, _a) -> void:
	for id in DB.species:
		var sp: Dictionary = DB.species[id]
		var e: Dictionary = GS.s.dex.get(id, {})
		var seen = int(e.get("seen", 0)) > 0 or int(e.get("caught", 0)) > 0
		_row(v, ["%s — %s · %s · %s · đã thu phục %d" % [sp.name if seen else "???", sp.element, DB.RARITY_NAME[int(sp.rarity)], DB.BIOME_NAME.get(sp.biome, sp.biome), int(e.get("caught", 0))] + ("\n" + sp.desc if seen else "")])


func _m_help(v: VBoxContainer, _a) -> void:
	for l in ["Di chuyển: WASD/phím mũi tên hoặc cần điều khiển ảo.", "Xoay camera: giữ chuột phải hoặc vuốt nửa phải màn hình. Lăn chuột để phóng to.",
		"Đánh thường: Space/chuột trái. Công pháp: phím 1–8 (mở dần theo tu vi).", "Kỹ năng linh thú: Q/E hoặc chạm thẻ linh thú.",
		"Thu phục: làm yếu linh thú dưới 60% máu rồi bấm F. Gây độc/chậm/choáng tăng tỉ lệ.", "Cưỡi: R. Chọn thú cưỡi trong menu Linh Thú.",
		"Trong thành: Tiệm, Lò Ấp, Linh Viên, Chợ, Đấu Trường, Trưởng Lão — đến gần và bấm F."]:
		v.add_child(_lbl("• " + l, 15))


func _m_pause(v: VBoxContainer, _a) -> void:
	v.add_child(_btn("Tiếp tục", close, 18))
	var q = HBoxContainer.new(); v.add_child(q)
	q.add_child(_lbl("Chất lượng (cần khởi động lại):"))
	for i in 4:
		var ii = i
		var b = _btn(["Thấp", "Vừa", "Cao", "Cực cao"][i], func(): GS.settings.quality = ii; GS.save_settings(); _re(), 14)
		b.disabled = int(GS.settings.quality) == i
		q.add_child(b)
	v.add_child(_btn("Rung màn hình: %s" % ("Bật" if GS.settings.shake else "Tắt"), func(): GS.settings.shake = not GS.settings.shake; GS.save_settings(); _re(), 15))
	v.add_child(_btn("Hướng dẫn", func(): open("help"), 15))
	v.add_child(_btn("Lưu game", func(): g.snapshot(); GS.write_local(); toast("Đã lưu", "good"), 15))
	v.add_child(_btn("Lưu & đồng bộ máy chủ", func(): g.snapshot(); GS.write_local(); await GS.cloud_save(); toast("Đã đồng bộ (%s)" % GS.store if GS.online else "Máy chủ không phản hồi"), 15))
