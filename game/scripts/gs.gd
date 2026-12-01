extends Node
## Game state: save data, local persistence (user:// → IndexedDB on web) and online cloud sync.

signal changed
signal toast(text: String, kind: String)

const PATH := "user://ltkd3d_save.json"
const DEFAULT_API := "https://linh-thu-ky-dam-3d.vercel.app/api/game"
var s: Dictionary = {}
var settings := {"quality": 2, "music": 0.6, "sfx": 0.8, "shake": true, "api": ""}
var online := false
var store := ""
var _dirty_t := 0.0
var _http_busy := 0


func _ready() -> void:
	if OS.has_feature("web"):
		settings.quality = 0
	var cf := ConfigFile.new()
	if cf.load("user://settings.cfg") == OK:
		for k in settings:
			settings[k] = cf.get_value("s", k, settings[k])


func save_settings() -> void:
	var cf := ConfigFile.new()
	for k in settings:
		cf.set_value("s", k, settings[k])
	cf.save("user://settings.cfg")


func rid() -> String:
	return "%08x%08x" % [randi(), randi()]


func has_save() -> bool:
	return FileAccess.file_exists(PATH)


func new_game(name: String, hero: String) -> void:
	var starter := DB.make_beast("linhho", 3, 0.6)
	var mount := DB.make_beast("truchung", 3, 0.3)
	s = {
		"v": 3, "name": name, "hero": hero, "id": rid(), "token": rid() + rid(), "gold": 300, "lvl": 1, "xp": 0,
		"res": {"linhThao": 5, "thuyChau": 0, "hoaTinh": 0, "khoangThach": 0, "phongVu": 0, "docDich": 0, "quangTinh": 0},
		"bag": {"phu": 8, "phuCao": 1, "qua": 3, "danHoi": 2, "cuonVe": 1, "ruongGo": 1, "phuMoc": 2},
		"gear": [], "eggs": [{"id": rid(), "el": "any", "tier": 1}],
		"beasts": [starter, mount], "mount": mount.uid, "fighters": [starter.uid],
		"sanct": [], "sanctSlots": 3, "sanctTick": now(), "incub": [], "incubSlots": 1,
		"dex": {"linhho": {"seen": 1, "caught": 1}, "truchung": {"seen": 1, "caught": 1}},
		"clears": {}, "rating": 1000, "wins": 0, "losses": 0, "tutorial": 0, "created": now(),
		"pos": [0, 0, 6], "time": 0.32, "playT": 0.0,
	}
	write_local()


func now() -> float:
	return Time.get_unix_time_from_system()


func load_local() -> bool:
	if not has_save():
		return false
	var t := FileAccess.open(PATH, FileAccess.READ).get_as_text()
	var d = JSON.parse_string(t)
	if d is Dictionary and d.has("beasts"):
		s = d
		_fix_types()
		return true
	return false


func _fix_types() -> void:
	# JSON numbers come back as float; normalise ints used as indices/levels
	s.lvl = int(s.lvl)
	for b in s.beasts:
		b.lvl = int(b.lvl); b.nature = int(b.nature)
	for k in s.bag.keys():
		s.bag[k] = int(s.bag[k])


func write_local() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(s))


func dirty() -> void:
	_dirty_t = 1.5
	changed.emit()


func _process(dt: float) -> void:
	if _dirty_t > 0.0:
		_dirty_t -= dt
		if _dirty_t <= 0.0:
			write_local()


func say(t: String, kind := "") -> void:
	toast.emit(t, kind)


# ---------------- inventory helpers ----------------
func count(id: String) -> int:
	return int(s.bag.get(id, 0))


func add_item(id: String, n := 1) -> void:
	s.bag[id] = count(id) + n
	if s.bag[id] <= 0:
		s.bag.erase(id)
	dirty()


func beast(uid: String) -> Dictionary:
	for b in s.beasts:
		if b.uid == uid:
			return b
	return {}


func fighters() -> Array:
	var out := []
	for u in s.fighters:
		var b := beast(u)
		if not b.is_empty():
			out.append(b)
	return out


func dex_mark(spid: String, caught := false) -> void:
	var e: Dictionary = s.dex.get(spid, {"seen": 0, "caught": 0})
	if caught: e.caught = int(e.caught) + 1
	else: e.seen = int(e.seen) + 1
	s.dex[spid] = e


# ---------------- online (Redis-backed /api/game) ----------------
func api_url() -> String:
	if settings.api != "":
		return settings.api
	if OS.has_feature("web"):
		var origin = JavaScriptBridge.eval("location.origin", true)
		if origin is String and origin.begins_with("http"):
			return origin + "/api/game"
	return DEFAULT_API


## call("presence", {...}) → Dictionary (ok=false, err="offline" on failure)
func call_api(a: String, extra := {}) -> Dictionary:
	var h := HTTPRequest.new()
	h.timeout = 8.0
	add_child(h)
	var body := {"a": a, "id": s.get("id", ""), "token": s.get("token", ""), "name": s.get("name", "")}
	body.merge(extra, true)
	var err := h.request(api_url(), ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		h.queue_free()
		online = false
		return {"ok": false, "err": "offline"}
	var r: Array = await h.request_completed
	h.queue_free()
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] >= 500:
		online = false
		return {"ok": false, "err": "offline"}
	var jp := JSON.new()
	var j = jp.data if jp.parse((r[3] as PackedByteArray).get_string_from_utf8()) == OK else null
	if not (j is Dictionary):
		online = false
		return {"ok": false, "err": "offline"}
	online = true
	return j


func cloud_save() -> void:
	if s.is_empty():
		return
	var r := await call_api("save", {"save": s})
	if r.get("ok", false):
		store = str(r.get("store", store))
		var team := fighters()
		if team.size(): call_api("defense", {"team": team, "lvl": int(s.get("lvl", 1))})


## pull a newer cloud save for this id (used on boot)
func cloud_load() -> bool:
	var r := await call_api("load")
	if r.get("ok", false) and r.get("save") is Dictionary:
		var cs: Dictionary = r.save
		if float(cs.get("playT", 0)) > float(s.get("playT", 0)) + 5.0:
			s = cs
			_fix_types()
			write_local()
			return true
	return false


const ERR_TEXT := {
	"offline": "Mất kết nối máy chủ", "gone": "Linh thú này đã được bán hoặc gỡ", "gold": "Không đủ vàng",
	"self": "Không thể mua của chính mình", "private": "Giao dịch này dành cho người khác", "auth": "Lỗi định danh",
	"full": "Chợ đã đầy", "owner": "Không phải của bạn", "team": "Đội hình trống", "opp": "Đối thủ không còn",
}


# ---------------- beasts / sanctuary / eggs / items ----------------
func add_beast(b: Dictionary) -> void:
	b.erase("hp")
	s.beasts.append(b)
	if s.fighters.size() < 2:
		s.fighters.append(b.uid)
	dirty()


func release(uid: String) -> void:
	var b := beast(uid)
	if b.is_empty() or s.beasts.size() <= 1: return
	var r: String = str(DB.sp(b.sp).get("produce", "linhThao"))
	s.res[r] = int(s.res.get(r, 0)) + 3 + int(b.lvl)
	s.beasts.erase(b)
	s.fighters.erase(uid)
	s.sanct.erase(uid)
	if s.get("mount", "") == uid: s.mount = ""
	dirty()


func sanct_rate(b: Dictionary) -> float:
	var sp: Dictionary = DB.sp(b.sp)
	return (0.8 + int(b.lvl) * 0.06) * (1.0 + 0.25 * (int(sp.rarity) - 1)) * (1.25 if b.passive == "phu" else 1.0) * (1.5 if b.shiny else 1.0)


## credit sanctuary production since last tick (per minute, capped 8h)
func sanct_tick() -> Dictionary:
	var got := {}
	if s.is_empty(): return got
	var mins: float = minf(480.0, (now() - float(s.get("sanctTick", now()))) / 60.0)
	s.sanctTick = now()
	if not s.has("sanctAcc"): s.sanctAcc = {}
	for uid in s.sanct:
		var b := beast(uid)
		if b.is_empty(): continue
		var r: String = str(DB.sp(b.sp).get("produce", "linhThao"))
		var acc: float = float(s.sanctAcc.get(uid, 0.0)) + sanct_rate(b) * mins
		var whole := int(acc)
		s.sanctAcc[uid] = acc - whole
		if whole > 0:
			s.res[r] = int(s.res.get(r, 0)) + whole
			got[r] = int(got.get(r, 0)) + whole
	return got


func upgrade_sanct() -> String:
	var n: int = int(s.sanctSlots) - 2
	if n > 8: return "Linh Viên đã tối đa"
	var cost := {"gold": 250 * n, "khoangThach": 8 * n, "linhThao": 6 * n}
	if not pay(cost): return "Không đủ nguyên liệu"
	s.sanctSlots = int(s.sanctSlots) + 1
	dirty()
	return ""


func upgrade_incub() -> String:
	var n: int = int(s.incubSlots)
	if n >= 4: return "Lò ấp đã tối đa"
	if not pay({"gold": 400 * n, "hoaTinh": 10 * n, "quangTinh": 4 * n}): return "Không đủ nguyên liệu"
	s.incubSlots = n + 1
	dirty()
	return ""


func pay(cost: Dictionary) -> bool:
	for k in cost:
		var have: int = int(s.gold) if k == "gold" else int(s.res.get(k, 0))
		if have < int(cost[k]): return false
	for k in cost:
		if k == "gold": s.gold = int(s.gold) - int(cost[k])
		else: s.res[k] = int(s.res[k]) - int(cost[k])
	return true


const EGG_DUR := [0, 90, 200, 420]

func incubate(egg_id: String) -> String:
	if s.incub.size() >= int(s.incubSlots): return "Lò ấp đã đầy"
	for e in s.eggs:
		if e.id == egg_id:
			s.eggs.erase(e)
			s.incub.append({"egg": e, "start": now(), "dur": EGG_DUR[clampi(int(e.tier), 1, 3)]})
			dirty()
			return ""
	return "Không tìm thấy trứng"


func incub_left(slot: Dictionary) -> float:
	return maxf(0.0, float(slot.start) + float(slot.dur) - now())


func speed_hatch(i: int) -> String:
	var sl: Dictionary = s.incub[i]
	var c := int(ceil(incub_left(sl) / 30.0))
	if int(s.res.get("quangTinh", 0)) < c: return "Cần %d Quang Tinh" % c
	s.res.quangTinh = int(s.res.quangTinh) - c
	sl.start = now() - float(sl.dur)
	dirty()
	return ""


func hatch(i: int) -> Dictionary:
	var sl: Dictionary = s.incub[i]
	if incub_left(sl) > 0.0: return {}
	var e: Dictionary = sl.egg
	var tier := int(e.tier)
	var pool := []
	var tot := 0.0
	for id in DB.species:
		var sp: Dictionary = DB.species[id]
		if sp.get("boss", false) or float(sp.get("catchRate", 0)) <= 0.0: continue
		if e.el != "any" and sp.element != e.el: continue
		var w := 1.0 / pow(float(sp.rarity), 0.6 if tier == 3 else 1.3)
		pool.append([id, w]); tot += w
	if pool.is_empty(): return {}
	var r := randf() * tot
	var pick: String = pool[0][0]
	for p in pool:
		r -= p[1]
		if r <= 0.0: pick = p[0]; break
	var b := DB.make_beast(pick, 1 + tier * 2, float(tier - 1))
	s.incub.remove_at(i)
	add_beast(b)
	dex_mark(pick, true)
	return b


func sell_res(k: String, n: int) -> int:
	n = mini(n, int(s.res.get(k, 0)))
	var price := 6 if k == "quangTinh" else (4 if k in ["hoaTinh", "docDich"] else 3)
	s.res[k] = int(s.res[k]) - n
	s.gold = int(s.gold) + n * price
	dirty()
	return n * price


func buy(id: String, n := 1) -> String:
	var it: Dictionary = DB.items[id]
	var c := int(it.price) * n
	if int(s.gold) < c: return "Không đủ linh thạch"
	s.gold = int(s.gold) - c
	add_item(id, n)
	return ""


func sell_item(id: String, n := 1) -> int:
	n = mini(n, count(id))
	var g := DB.sell_price(id) * n
	add_item(id, -n)
	s.gold = int(s.gold) + g
	return g


func sell_gear(gid: String) -> int:
	for gr in s.gear:
		if gr.uid == gid:
			var v := 30 * int(gr.rarity) * int(gr.rarity) + int(gr.lvl) * 4
			s.gear.erase(gr)
			s.gold = int(s.gold) + v
			dirty()
			return v
	return 0


func equip(gid: String, uid: String) -> void:
	var b := beast(uid)
	var gr: Dictionary = {}
	for x in s.gear:
		if x.uid == gid: gr = x
	if b.is_empty() or gr.is_empty(): return
	s.gear.erase(gr)
	if b.get("gear") is Dictionary and not b.gear.is_empty(): s.gear.append(b.gear)
	b.gear = gr
	dirty()


func unequip(uid: String) -> void:
	var b := beast(uid)
	if b.is_empty() or not (b.get("gear") is Dictionary) or b.gear.is_empty(): return
	s.gear.append(b.gear)
	b.erase("gear")
	dirty()


func open_chest(tier: int) -> Array:
	var got := []
	var pool := []
	for it in DB.item_list:
		if it.cat in ["ruong", "vat"]: continue
		var r := int(it.rarity)
		if r >= mini(tier, 3) - 1 and r <= tier + 1: pool.append(it.id)
	for i in 2 + tier:
		var id: String = pool[randi() % pool.size()]
		var n := 5 if id == "phu" else 1
		add_item(id, n)
		got.append("%s ×%d" % [DB.items[id].name, n])
	var gold := 40 * tier * tier + randi() % 60
	s.gold = int(s.gold) + gold
	got.append("%d linh thạch" % gold)
	if randf() < [0.0, 0.25, 0.6, 0.9, 1.0][clampi(tier, 0, 4)]:
		var gr := DB.roll_gear(mini(5, tier + (1 if randf() < 0.3 else 0)), int(s.lvl) + 2)
		s.gear.append(gr)
		got.append(gr.name)
	dirty()
	return got
