extends RefCounted

## 棋力塔题库 — 从 data/tsumego.json 加载
## 来源: sanderland/tsumego (MIT License), 12000+ 死活题+手筋题
## 完成题目获得银两，提升棋魂

# 棋魂等级定义：棋力点数 → 等级 → humanSL profile
static func get_qihun_levels():
	return [
		{"level": 0, "name": "初学", "min_points": 0, "profile": "preaz_15k", "threshold": 0.15, "power": 10},
		{"level": 1, "name": "入门", "min_points": 30, "profile": "preaz_10k", "threshold": 0.13, "power": 20},
		{"level": 2, "name": "初级", "min_points": 70, "profile": "preaz_5k", "threshold": 0.12, "power": 30},
		{"level": 3, "name": "中级", "min_points": 120, "profile": "preaz_1k", "threshold": 0.10, "power": 40},
		{"level": 4, "name": "上级", "min_points": 180, "profile": "preaz_1d", "threshold": 0.09, "power": 50},
		{"level": 5, "name": "高段", "min_points": 250, "profile": "preaz_3d", "threshold": 0.08, "power": 70},
		{"level": 6, "name": "棋圣", "min_points": 330, "profile": "preaz_5d", "threshold": 0.07, "power": 85},
	]


static func get_qihun_level(points):
	var levels = get_qihun_levels()
	var result = levels[0]
	for lv in levels:
		if points >= lv["min_points"]:
			result = lv
	return result


# 战力映射: humanSL profile → 0-100 战力值
static func profile_to_power(profile):
	var map = {
		"preaz_20k": 5, "preaz_18k": 8, "preaz_15k": 10,
		"preaz_12k": 15, "preaz_10k": 20, "preaz_8k": 25,
		"preaz_5k": 30, "preaz_3k": 35, "preaz_1k": 40,
		"preaz_1d": 50, "preaz_2d": 60, "preaz_3d": 70,
		"preaz_5d": 85, "preaz_7d": 92, "preaz_9d": 100,
	}
	return map.get(profile, 0)


# ============================================================
# 题库 — 从 JSON 加载
# ============================================================
static var _cached_problems = null
static var _by_tower = {}

static func _load_problems():
	if _cached_problems != null:
		return _cached_problems
	var file = FileAccess.open("res://data/tsumego.json", FileAccess.READ)
	if file == null:
		push_error("无法打开 data/tsumego.json")
		_cached_problems = []
		return _cached_problems
	var text = file.get_as_text()
	file.close()
	var json = JSON.new()
	var err = json.parse(text)
	if err != OK:
		push_error("tsumego.json 解析失败: " + json.get_error_message())
		_cached_problems = []
		return _cached_problems
	_cached_problems = json.data
	return _cached_problems


static func get_all_problems():
	return _load_problems()


static func get_problem(id):
	for p in get_all_problems():
		if p["id"] == id:
			return p
	return null


static func get_problems_by_tower(tower_key):
	if _by_tower.has(tower_key):
		return _by_tower[tower_key]
	var all = _load_problems()
	var result = []
	for p in all:
		if p.get("tower", "") == tower_key:
			result.append(p)
	_by_tower[tower_key] = result
	return result
