extends Node
## Static game data (ported 1:1 from the original TypeScript data) + beast math.

var D: Dictionary
var species: Dictionary = {}
var skills: Dictionary = {}
var hero_skills: Array = []
var unlocks: Array = []
var items: Dictionary = {}
var item_list: Array = []
var natures: Array = []
var passives: Array = []
var elem_col: Dictionary = {}
var res_name: Dictionary = {}
var res_col: Dictionary = {}
var meta: Dictionary = {}

const STRONG := {
	"Kim": ["Mộc", "Quang"], "Mộc": ["Thổ", "Thủy"], "Thủy": ["Hỏa", "Thổ"], "Hỏa": ["Kim", "Mộc", "Độc"],
	"Thổ": ["Thủy", "Lôi", "Hỏa"], "Lôi": ["Thủy", "Phong"], "Phong": ["Độc", "Mộc"], "Độc": ["Mộc", "Thủy"], "Quang": ["Độc", "Lôi"],
}
const RARITY_NAME := ["", "Phàm", "Lương", "Linh", "Huyền", "Thiên"]
const RARITY_COL := ["#ffffff", "#c8c8c8", "#6fe38a", "#4fb8ff", "#b07bff", "#ffcf4a"]
const CAT_NAME := {"phu": "Bùa Chú", "dan": "Đan Dược", "qua": "Linh Quả", "cuon": "Quyển Trục", "ruong": "Bảo Rương", "trung": "Linh Trứng", "vat": "Nguyên Liệu"}
const STAT_NAME := {"hp": "Máu", "atk": "Công", "def": "Thủ", "spd": "Tốc", "crit": "Bạo"}
const GEAR_BASE := {
	"chuong": {"name": ["Linh Đang", "Thanh Âm Linh", "Vạn Hồn Chuông"], "main": "crit", "sub": ["atk", "spd"]},
	"phu": {"name": ["Hộ Thân Phù", "Bình An Ngọc Bội", "Huyền Vũ Giáp"], "main": "def", "sub": ["hp", "def"]},
	"trao": {"name": ["Thiết Trảo Sáo", "Liệt Diễm Trảo", "Thiên Lang Nha"], "main": "atk", "sub": ["crit", "atk"]},
	"hoan": {"name": ["Phong Hoàn", "Truy Vân Cước Hoàn", "Thần Hành Kim Hoàn"], "main": "spd", "sub": ["hp", "spd"]},
}
const GEAR_PREFIX := ["", "Thô", "Tinh Luyện", "Huyền Thiết", "Địa Linh", "Thiên Cơ"]
const GEAR_MAIN := {"hp": 40.0, "atk": 6.0, "def": 5.0, "spd": 0.35, "crit": 0.035}
const SELL_SPECIAL := {"vayRong": 120, "longVu": 110, "nanhSoi": 20, "tinhThe": 45, "docNang": 18, "hoaTam": 130, "ngocTruc": 40, "tuiVang": 20, "ruongThien": 600}
const BIOME_NAME := {"town": "Thanh Vân Thành", "bamboo": "Trúc Lâm", "swamp": "Độc Chiểu", "volcano": "Hỏa Diệm Sơn"}


func _ready() -> void:
	var f := FileAccess.open("res://data/ltkd_data.json", FileAccess.READ)
	D = JSON.parse_string(f.get_as_text())
	for s in D.species:
		species[s.id] = s
		var mf := "res://assets/models/%s.json" % s.id
		if FileAccess.file_exists(mf):
			meta[s.id] = JSON.parse_string(FileAccess.open(mf, FileAccess.READ).get_as_text())
	skills = D.skills
	hero_skills = D.heroSkills
	unlocks = D.unlocks
	for it in D.items:
		items[it.id] = it
		item_list.append(it)
	natures = D.natures
	passives = D.passives
	elem_col = D.elementColor
	res_name = D.resourceName
	res_col = D.resourceColor


func sp(id: String) -> Dictionary:
	return species.get(id, {})


func ecol(el: String) -> Color:
	return Color(elem_col.get(el, "#ffffff"))


func elem_mult(a: String, d: String) -> float:
	if STRONG.get(a, []).has(d):
		return 1.5
	if STRONG.get(d, []).has(a):
		return 0.7
	return 1.0


func uid() -> String:
	return "%x%x" % [randi(), Time.get_ticks_usec() & 0xfffff]


func make_beast(spid: String, lvl: int, bonus := 0.0) -> Dictionary:
	var iv := {}
	for k in ["hp", "atk", "def", "spd", "crit"]:
		iv[k] = mini(31, int(randf() * 32 + bonus * randf() * 10))
	return {
		"uid": uid(), "sp": spid, "lvl": lvl, "xp": 0, "iv": iv,
		"nature": randi() % natures.size(), "passive": passives[randi() % passives.size()].id,
		"shiny": randf() < 1.0 / 40.0 + bonus * 0.02, "hue": randf() * 0.6 - 0.3, "born": Time.get_unix_time_from_system(),
	}


func stats(b: Dictionary) -> Dictionary:
	var s: Dictionary = species[b.sp]
	var n: Dictionary = natures[int(b.nature)]
	var g: float = 1.0 + (b.lvl - 1) * 0.085
	var sh := 1.1 if b.get("shiny", false) else 1.0
	var out := {}
	for k in s.base:
		var v: float = s.base[k] * (1.0 + b.iv[k] / 62.0)
		if k != "spd" and k != "crit":
			v *= g * sh
		elif k == "spd":
			v *= 1.0 + (b.lvl - 1) * 0.006
		else:
			v += b.lvl * 0.002
		if n.up == k: v *= 1.1
		if n.down == k: v *= 0.9
		out[k] = v if (k == "crit" or k == "spd") else roundf(v)
	if b.passive == "menh":
		out.crit += 0.06
	if b.has("gear") and b.gear is Dictionary and b.gear.has("bonus"):
		for k in b.gear.bonus:
			out[k] = out[k] + b.gear.bonus[k]
	return out


func iv_total(b: Dictionary) -> int:
	var t := 0
	for k in b.iv: t += int(b.iv[k])
	return t


func grade(b: Dictionary) -> Array:
	var t := iv_total(b) / 155.0
	if t > 0.86: return ["SS", Color("#ff6ad5")]
	if t > 0.74: return ["S", Color("#ffcf4a")]
	if t > 0.58: return ["A", Color("#b07bff")]
	if t > 0.42: return ["B", Color("#4fb8ff")]
	if t > 0.26: return ["C", Color("#6fe38a")]
	return ["D", Color("#b8b8b8")]


func power(b: Dictionary) -> int:
	var s := stats(b)
	return int(round(s.hp * 0.6 + s.atk * 4 + s.def * 3 + s.spd * 12 + s.crit * 300))


func xp_need(lvl: int) -> int:
	return int(round(30.0 * pow(lvl, 1.55)))


func bname(b: Dictionary) -> String:
	var nk: String = str(b.get("nick", ""))
	return nk if nk != "" else species[b.sp].name


func value(b: Dictionary) -> int:
	return int(round(power(b) * (4.0 if b.shiny else 1.0) * (1.0 + species[b.sp].rarity * 0.35) * 0.6))


## skills unlocked for a beast (each has unlock level)
func beast_skills(b: Dictionary) -> Array:
	var out := []
	for sk in skills.get(b.sp, []):
		if int(sk.unlock) <= int(b.lvl):
			out.append(sk)
	return out


func skill_scale(lvl: int, sk: Dictionary) -> float:
	return 1.0 + maxf(0, lvl - int(sk.get("unlock", 1))) * 0.025


func roll_gear(rarity: int, lvl: int, slot := "") -> Dictionary:
	var slots := GEAR_BASE.keys()
	var s: String = slot if slot != "" else slots[randi() % slots.size()]
	var base: Dictionary = GEAR_BASE[s]
	var k := (0.6 + rarity * 0.55) * (1.0 + lvl * 0.03)
	var bonus := {}
	var add := func(st: String, m: float) -> void:
		var v: float = GEAR_MAIN[st] * k * m * (0.85 + randf() * 0.3)
		v = snappedf(v, 0.001) if (st == "crit" or st == "spd") else roundf(v)
		bonus[st] = bonus.get(st, 0.0) + v
	add.call(base.main, 1.0)
	for i in mini(2, rarity - 1):
		add.call(base.sub[randi() % base.sub.size()], 0.5)
	if rarity >= 4:
		add.call(["hp", "atk", "def"][randi() % 3], 0.4)
	var nm: String = "%s %s" % [GEAR_PREFIX[rarity], base.name[mini(2, (rarity - 1) / 2)]]
	return {"uid": uid(), "slot": s, "rarity": rarity, "name": nm, "bonus": bonus, "lvl": lvl}


func bonus_text(b: Dictionary) -> String:
	var parts := []
	for k in b:
		var v = b[k]
		if k == "crit": parts.append("+%d%% %s" % [roundi(v * 100), STAT_NAME[k]])
		elif k == "spd": parts.append("+%.2f %s" % [v, STAT_NAME[k]])
		else: parts.append("+%d %s" % [v, STAT_NAME[k]])
	return " · ".join(parts)


func sell_price(id: String) -> int:
	var d: Dictionary = items[id]
	if d.price > 0:
		return int(round(d.price * 0.35))
	return SELL_SPECIAL.get(id, 10)


func biome_species(biome: String) -> Array:
	var out := []
	for s in D.species:
		if s.biome == biome and not s.get("boss", false):
			out.append(s.id)
	return out


func boss_of(biome: String) -> String:
	for s in D.species:
		if s.biome == biome and s.get("boss", false):
			return s.id
	return ""


func hero_stats(lvl: int) -> Dictionary:
	return {"hp": 220.0 + lvl * 34.0, "atk": 16.0 + lvl * 3.4, "def": 8.0 + lvl * 1.6, "spd": 6.2, "crit": 0.08 + lvl * 0.002}
