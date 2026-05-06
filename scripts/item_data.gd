extends RefCounted

## 装备系统数据 — 30件装备, 4种类型, 4个稀有度
## 棋力塔里程碑掉落, 装备后增加战力

const MAX_EQUIP_LEVEL = 4
const EQUIP_UPGRADE_COSTS = [10, 25, 50]  # iron: Lv1→2, 2→3, 3→4
const DISASSEMBLE_IRON = {"common": 5, "fine": 10, "rare": 20, "legendary": 40}

static var _cached = null

static func get_all_items():
	if _cached != null:
		return _cached
	_cached = []
	_cached.append_array(_tower_tsumego_beginner())
	_cached.append_array(_tower_tsumego_intermediate())
	_cached.append_array(_tower_tsumego_advanced())
	_cached.append_array(_tower_tesuji())
	_cached.append_array(_tower_tesuji_encyclopedia())
	return _cached

static func get_item(id):
	for item in get_all_items():
		if item["id"] == id:
			return item
	return null

static func get_items_by_source(tower_key, floor_num):
	var result = []
	for item in get_all_items():
		if item["source_tower"] == tower_key and item["source_floor"] == floor_num:
			result.append(item)
	return result

static func get_rarity_color(rarity):
	match rarity:
		"common": return Color(0.5, 0.5, 0.5)
		"fine": return Color(0.2, 0.6, 0.2)
		"rare": return Color(0.2, 0.4, 0.8)
		"legendary": return Color(0.8, 0.6, 0.1)
	return Color(0.5, 0.5, 0.5)

static func get_rarity_name(rarity):
	match rarity:
		"common": return "普通"
		"fine": return "精良"
		"rare": return "稀有"
		"legendary": return "传说"
	return "未知"

static func get_type_name(item_type):
	match item_type:
		"hat": return "帽子"
		"clothes": return "衣服"
		"fan": return "折扇"
		"accessory": return "饰品"
	return "未知"

static func get_type_icon(item_type):
	match item_type:
		"hat": return "👒"
		"clothes": return "👘"
		"fan": return "🪭"
		"accessory": return "💎"
	return "📦"

static func get_equip_upgrade_cost(current_level):
	if current_level < 1 or current_level >= MAX_EQUIP_LEVEL:
		return -1
	return EQUIP_UPGRADE_COSTS[current_level - 1]

static func get_disassemble_iron(rarity, equip_level):
	var base = DISASSEMBLE_IRON.get(rarity, 5)
	return base + (equip_level - 1) * 5

static func get_equipment_attr_bonus(item, level = 1):
	var val = 0
	match item["rarity"]:
		"common": val = 2
		"fine": val = 3
		"rare": val = 4
		"legendary": val = 5
	val += (level - 1)
	var bonuses = {}
	match item["type"]:
		"hat": bonuses = {"opening": val, "calc": val}
		"clothes": bonuses = {"midgame": val, "endgame": val}
		"fan": bonuses = {"midgame": val, "creativity": val}
		"accessory": bonuses = {"calc": val, "creativity": val}
	return bonuses


# ============================================================
# 死活·入门 (tsumego_beginner) — 6件
# ============================================================
static func _tower_tsumego_beginner():
	return [
		{
			"id": "item_tb_10", "name": "粗布方巾",
			"desc": "初学者常戴的方巾，朴素无华",
			"icon": "👒", "type": "hat", "rarity": "common",
			"power_bonus": 1, "source_tower": "tsumego_beginner", "source_floor": 10,
		},
		{
			"id": "item_tb_20", "name": "棉布长衫",
			"desc": "寻常学子的衣裳，干净整洁",
			"icon": "👘", "type": "clothes", "rarity": "common",
			"power_bonus": 2, "source_tower": "tsumego_beginner", "source_floor": 20,
		},
		{
			"id": "item_tb_30", "name": "竹扇",
			"desc": "用青竹制成的折扇，清风徐来",
			"icon": "🪭", "type": "fan", "rarity": "fine",
			"power_bonus": 2, "source_tower": "tsumego_beginner", "source_floor": 30,
		},
		{
			"id": "item_tb_50", "name": "木珠手串",
			"desc": "沉香木珠，凝神静气",
			"icon": "📿", "type": "accessory", "rarity": "fine",
			"power_bonus": 3, "source_tower": "tsumego_beginner", "source_floor": 50,
		},
		{
			"id": "item_tb_80", "name": "青竹冠",
			"desc": "竹节编织，隐有棋理",
			"icon": "👒", "type": "hat", "rarity": "rare",
			"power_bonus": 4, "source_tower": "tsumego_beginner", "source_floor": 80,
		},
		{
			"id": "item_tb_100", "name": "过百龄棋衣",
			"desc": "相传为过百龄亲手缝制的棋衣",
			"icon": "🥋", "type": "clothes", "rarity": "legendary",
			"power_bonus": 6, "source_tower": "tsumego_beginner", "source_floor": 100,
		},
	]


# ============================================================
# 死活·进阶 (tsumego_intermediate) — 6件
# ============================================================
static func _tower_tsumego_intermediate():
	return [
		{
			"id": "item_ti_10", "name": "儒生帽",
			"desc": "读书人的方正小帽",
			"icon": "👒", "type": "hat", "rarity": "common",
			"power_bonus": 1, "source_tower": "tsumego_intermediate", "source_floor": 10,
		},
		{
			"id": "item_ti_20", "name": "白绸折扇",
			"desc": "绸面折扇，上书「观棋不语」",
			"icon": "🪭", "type": "fan", "rarity": "common",
			"power_bonus": 2, "source_tower": "tsumego_intermediate", "source_floor": 20,
		},
		{
			"id": "item_ti_30", "name": "素纱衣",
			"desc": "薄纱轻衫，夏日弈棋不闷热",
			"icon": "👘", "type": "clothes", "rarity": "fine",
			"power_bonus": 3, "source_tower": "tsumego_intermediate", "source_floor": 30,
		},
		{
			"id": "item_ti_50", "name": "翠玉坠",
			"desc": "小巧翠玉，温润剔透",
			"icon": "💎", "type": "accessory", "rarity": "fine",
			"power_bonus": 3, "source_tower": "tsumego_intermediate", "source_floor": 50,
		},
		{
			"id": "item_ti_80", "name": "墨玉冠",
			"desc": "黑如子、润如玉的发冠",
			"icon": "👒", "type": "hat", "rarity": "rare",
			"power_bonus": 5, "source_tower": "tsumego_intermediate", "source_floor": 80,
		},
		{
			"id": "item_ti_100", "name": "徐星友佩玉",
			"desc": "徐星友随身佩戴的上古暖玉",
			"icon": "🔮", "type": "accessory", "rarity": "legendary",
			"power_bonus": 7, "source_tower": "tsumego_intermediate", "source_floor": 100,
		},
	]


# ============================================================
# 死活·高段 (tsumego_advanced) — 6件
# ============================================================
static func _tower_tsumego_advanced():
	return [
		{
			"id": "item_ta_10", "name": "布鞋",
			"desc": "千层底布鞋，走遍天下棋馆",
			"icon": "👟", "type": "accessory", "rarity": "common",
			"power_bonus": 1, "source_tower": "tsumego_advanced", "source_floor": 10,
		},
		{
			"id": "item_ta_20", "name": "绣纹长衫",
			"desc": "袖口绣有棋盘纹路的长衫",
			"icon": "👘", "type": "clothes", "rarity": "common",
			"power_bonus": 2, "source_tower": "tsumego_advanced", "source_floor": 20,
		},
		{
			"id": "item_ta_30", "name": "檀木扇",
			"desc": "檀香木骨折扇，一展即有幽香",
			"icon": "🪭", "type": "fan", "rarity": "fine",
			"power_bonus": 3, "source_tower": "tsumego_advanced", "source_floor": 30,
		},
		{
			"id": "item_ta_50", "name": "黑白玉佩",
			"desc": "黑白两色和田玉，形如棋子",
			"icon": "⚫", "type": "accessory", "rarity": "rare",
			"power_bonus": 4, "source_tower": "tsumego_advanced", "source_floor": 50,
		},
		{
			"id": "item_ta_80", "name": "棋圣纱冠",
			"desc": "据传黄龙士年少时所戴",
			"icon": "👒", "type": "hat", "rarity": "rare",
			"power_bonus": 5, "source_tower": "tsumego_advanced", "source_floor": 80,
		},
		{
			"id": "item_ta_100", "name": "黄龙士墨袍",
			"desc": "棋圣黄龙士的墨色长袍，气场非凡",
			"icon": "🥋", "type": "clothes", "rarity": "legendary",
			"power_bonus": 8, "source_tower": "tsumego_advanced", "source_floor": 100,
		},
	]


# ============================================================
# 手筋 (tesuji) — 6件
# ============================================================
static func _tower_tesuji():
	return [
		{
			"id": "item_te_10", "name": "麻布巾",
			"desc": "粗麻编织的头巾，透气耐用",
			"icon": "👒", "type": "hat", "rarity": "common",
			"power_bonus": 1, "source_tower": "tesuji", "source_floor": 10,
		},
		{
			"id": "item_te_20", "name": "藏青短衫",
			"desc": "藏青色短打，利于行走江湖",
			"icon": "👘", "type": "clothes", "rarity": "common",
			"power_bonus": 2, "source_tower": "tesuji", "source_floor": 20,
		},
		{
			"id": "item_te_30", "name": "虎骨扇",
			"desc": "扇面画有猛虎下山，气势凌人",
			"icon": "🪭", "type": "fan", "rarity": "fine",
			"power_bonus": 2, "source_tower": "tesuji", "source_floor": 30,
		},
		{
			"id": "item_te_50", "name": "银丝护腕",
			"desc": "银丝编织护腕，执子更稳",
			"icon": "⛓️", "type": "accessory", "rarity": "fine",
			"power_bonus": 3, "source_tower": "tesuji", "source_floor": 50,
		},
		{
			"id": "item_te_80", "name": "诗书扇",
			"desc": "扇面题有范西屏手书棋诗",
			"icon": "🪭", "type": "fan", "rarity": "rare",
			"power_bonus": 5, "source_tower": "tesuji", "source_floor": 80,
		},
		{
			"id": "item_te_100", "name": "范西屏鹤氅",
			"desc": "范西屏云游四方时的鹤氅，飘逸出尘",
			"icon": "🥋", "type": "clothes", "rarity": "legendary",
			"power_bonus": 7, "source_tower": "tesuji", "source_floor": 100,
		},
	]


# ============================================================
# 手筋百科 (tesuji_encyclopedia) — 6件
# ============================================================
static func _tower_tesuji_encyclopedia():
	return [
		{
			"id": "item_tk_10", "name": "草编帽",
			"desc": "编织精巧的草帽，遮阳又风雅",
			"icon": "👒", "type": "hat", "rarity": "common",
			"power_bonus": 2, "source_tower": "tesuji_encyclopedia", "source_floor": 10,
		},
		{
			"id": "item_tk_20", "name": "棋枰香囊",
			"desc": "棋盘形状的香囊，安神定志",
			"icon": "🧿", "type": "accessory", "rarity": "common",
			"power_bonus": 2, "source_tower": "tesuji_encyclopedia", "source_floor": 20,
		},
		{
			"id": "item_tk_30", "name": "水墨长衫",
			"desc": "衣襟上有水墨山水画的长衫",
			"icon": "👘", "type": "clothes", "rarity": "fine",
			"power_bonus": 3, "source_tower": "tesuji_encyclopedia", "source_floor": 30,
		},
		{
			"id": "item_tk_50", "name": "山水扇",
			"desc": "扇面绘有施襄夏笔下的山水",
			"icon": "🪭", "type": "fan", "rarity": "rare",
			"power_bonus": 4, "source_tower": "tesuji_encyclopedia", "source_floor": 50,
		},
		{
			"id": "item_tk_80", "name": "棋仙玉佩",
			"desc": "据说佩戴者能看穿棋局迷雾",
			"icon": "💎", "type": "accessory", "rarity": "rare",
			"power_bonus": 5, "source_tower": "tesuji_encyclopedia", "source_floor": 80,
		},
		{
			"id": "item_tk_100", "name": "施襄夏儒冠",
			"desc": "施襄夏的儒士冠，温文而有锋芒",
			"icon": "👒", "type": "hat", "rarity": "legendary",
			"power_bonus": 7, "source_tower": "tesuji_encyclopedia", "source_floor": 100,
		},
	]
