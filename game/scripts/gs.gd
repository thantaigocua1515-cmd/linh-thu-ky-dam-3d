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
	var j = JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())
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
