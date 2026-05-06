extends RefCounted

## 棋魂卡系统数据 — 51张卡, 5个稀有度(白绿蓝紫金)
## 装备棋魂卡决定"求助棋魂"和"棋魂托管"的AI强度
## 棋魂卡可升级(碎片), 升级提升战力加成

const FRAGMENTS_REQUIRED = 10
const GACHA_SINGLE_PRICE = 100
const GACHA_TEN_PRICE = 900

const MAX_CARD_LEVEL = 10
const UPGRADE_COSTS = [3, 4, 5, 6, 8, 10, 12, 15, 20]  # lv1→2 ~ lv9→10
const SPIRIT_COSTS = [10, 20, 30, 50, 80, 120, 180, 260, 400]  # lv1→2 ~ lv9→10 所需精魄
const FRAGMENT_SPIRIT_VALUE = {"white": 2, "green": 5, "blue": 10, "purple": 25, "gold": 50}

static var _cached = null

static func get_all_cards():
	if _cached != null:
		return _cached
	_cached = []
	_cached.append_array(_white_cards())
	_cached.append_array(_green_cards())
	_cached.append_array(_blue_cards())
	_cached.append_array(_purple_cards())
	_cached.append_array(_gold_cards())
	return _cached

static func get_card(id):
	for c in get_all_cards():
		if c["id"] == id:
			return c
	return null

static func get_card_by_fragment(frag_id):
	for c in get_all_cards():
		if c["fragment_id"] == frag_id:
			return c
	return null

static func get_cards_by_tier(tier):
	var result = []
	for c in get_all_cards():
		if c["tier"] == tier:
			result.append(c)
	return result

static func get_tier_color(tier):
	match tier:
		"white": return Color(0.6, 0.6, 0.6)
		"green": return Color(0.2, 0.65, 0.2)
		"blue": return Color(0.2, 0.4, 0.85)
		"purple": return Color(0.6, 0.2, 0.8)
		"gold": return Color(0.85, 0.65, 0.1)
	return Color(0.5, 0.5, 0.5)

static func get_tier_name(tier):
	match tier:
		"white": return "白"
		"green": return "绿"
		"blue": return "蓝"
		"purple": return "紫"
		"gold": return "金"
	return "?"

static func get_attr_name(key):
	match key:
		"opening": return "布局"
		"midgame": return "中盘"
		"endgame": return "官子"
		"calc": return "计算"
		"creativity": return "灵性"
	return key

static func get_attr_color(key):
	match key:
		"opening": return Color(0.3, 0.55, 0.75)
		"midgame": return Color(0.75, 0.35, 0.25)
		"endgame": return Color(0.25, 0.6, 0.35)
		"calc": return Color(0.6, 0.45, 0.15)
		"creativity": return Color(0.55, 0.3, 0.7)
	return Color(0.5, 0.5, 0.5)

const ATTR_KEYS = ["opening", "midgame", "endgame", "calc", "creativity"]

## 获取卡牌在指定等级下的5项属性 (Lv1~Lv10, 线性插值)
## 每张卡 attrs=Lv1值, attrs_max=Lv10值, 不同属性成长速率不同
static func get_attrs_at_level(card, level):
	if not card.has("attrs"):
		return {}
	if not card.has("attrs_max") or level <= 1:
		return card["attrs"].duplicate()
	if level >= MAX_CARD_LEVEL:
		return card["attrs_max"].duplicate()
	var result = {}
	var t = (level - 1) / float(MAX_CARD_LEVEL - 1)
	for key in card["attrs"]:
		var v1 = card["attrs"][key]
		var v10 = card["attrs_max"].get(key, v1)
		result[key] = mini(99, int(v1 + (v10 - v1) * t + 0.5))
	return result


# ============================================================
# 升级系统
# ============================================================
static func get_upgrade_cost(current_level):
	if current_level < 1 or current_level >= MAX_CARD_LEVEL:
		return -1
	return UPGRADE_COSTS[current_level - 1]

static func get_level_power_bonus(card, level):
	var per_level = 0
	match card["tier"]:
		"white", "green": per_level = 1
		"blue", "purple": per_level = 1
		"gold": per_level = 2
	return card["power_bonus"] + (level - 1) * per_level

static func get_spirit_cost(current_level):
	if current_level < 1 or current_level >= MAX_CARD_LEVEL:
		return -1
	return SPIRIT_COSTS[current_level - 1]

static func get_fragment_spirit_value(tier):
	return FRAGMENT_SPIRIT_VALUE.get(tier, 2)


# ============================================================
# 出战次数系统
# ============================================================
static func get_base_charges(tier, board_size):
	# Gold Lv1 基础: 9路=3, 13路=5, 19路=10
	# 低品质卡次数更多（补偿较弱的建议质量）
	var table = {
		"gold":   [3, 5, 10],
		"purple": [5, 8, 14],
		"blue":   [7, 11, 18],
		"green":  [10, 15, 25],
		"white":  [15, 20, 35],
	}
	var idx = 0
	if board_size >= 19: idx = 2
	elif board_size >= 13: idx = 1
	return table.get(tier, [10, 15, 25])[idx]

static func get_charge_per_level(board_size):
	if board_size >= 19: return 3
	elif board_size >= 13: return 2
	return 1


# ============================================================
# 白卡 (x12) — preaz_15k~12k, +0~3战力
# ============================================================
static func _white_cards():
	return [
		{
			"id": "card_xiaoqitong", "name": "小棋童",
			"desc": "初入棋道的小学徒，虽然棋力稚嫩，但满怀热情",
			"icon": "👶", "tier": "white",
			"profile": "preaz_15k", "power_bonus": 0,
			"fragment_id": "frag_xiaoqitong",
			"attrs": {"opening": 5, "midgame": 5, "endgame": 5, "calc": 4, "creativity": 6},
			"attrs_max": {"opening": 48, "midgame": 48, "endgame": 48, "calc": 44, "creativity": 58},
		},
		{
			"id": "card_jiebianqike", "name": "街边棋客",
			"desc": "常年在街头摆棋摊的老手，实战经验丰富",
			"icon": "🧓", "tier": "white",
			"profile": "preaz_12k", "power_bonus": 2,
			"fragment_id": "frag_jiebianqike",
			"attrs": {"opening": 4, "midgame": 8, "endgame": 5, "calc": 5, "creativity": 3},
			"attrs_max": {"opening": 42, "midgame": 66, "endgame": 50, "calc": 50, "creativity": 42},
		},
		{
			"id": "card_chaguanqiyou", "name": "茶馆棋友",
			"desc": "茶馆里的棋友，边品茶边对弈，悠然自得",
			"icon": "🍵", "tier": "white",
			"profile": "preaz_12k", "power_bonus": 2,
			"fragment_id": "frag_chaguanqiyou",
			"attrs": {"opening": 6, "midgame": 4, "endgame": 5, "calc": 3, "creativity": 7},
			"attrs_max": {"opening": 54, "midgame": 40, "endgame": 50, "calc": 40, "creativity": 66},
		},
		{
			"id": "card_shanyeqiaofu", "name": "山野樵夫",
			"desc": "山中砍柴的樵夫，闲时与友人对弈消遣",
			"icon": "🪓", "tier": "white",
			"profile": "preaz_15k", "power_bonus": 1,
			"fragment_id": "frag_shanyeqiaofu",
			"attrs": {"opening": 3, "midgame": 4, "endgame": 3, "calc": 2, "creativity": 10},
			"attrs_max": {"opening": 40, "midgame": 44, "endgame": 38, "calc": 32, "creativity": 76},
		},
		{
			"id": "card_siyuanxiaoseng", "name": "寺院小僧",
			"desc": "寺院中学棋的小和尚，在棋中参悟禅机",
			"icon": "🙏", "tier": "white",
			"profile": "preaz_15k", "power_bonus": 1,
			"fragment_id": "frag_siyuanxiaoseng",
			"attrs": {"opening": 6, "midgame": 3, "endgame": 4, "calc": 4, "creativity": 8},
			"attrs_max": {"opening": 52, "midgame": 36, "endgame": 42, "calc": 42, "creativity": 68},
		},
		{
			"id": "card_shuyuanxuesheng", "name": "书院学生",
			"desc": "书院读书之余学棋的学生，棋中见才思",
			"icon": "📚", "tier": "white",
			"profile": "preaz_12k", "power_bonus": 2,
			"fragment_id": "frag_shuyuanxuesheng",
			"attrs": {"opening": 6, "midgame": 3, "endgame": 4, "calc": 8, "creativity": 4},
			"attrs_max": {"opening": 52, "midgame": 40, "endgame": 44, "calc": 66, "creativity": 48},
		},
		{
			"id": "card_dukouchuanfu", "name": "渡口船夫",
			"desc": "渡口摆渡人，与旅客边下棋边等船",
			"icon": "🚣", "tier": "white",
			"profile": "preaz_12k", "power_bonus": 1,
			"fragment_id": "frag_dukouchuanfu",
			"attrs": {"opening": 4, "midgame": 7, "endgame": 4, "calc": 4, "creativity": 3},
			"attrs_max": {"opening": 40, "midgame": 60, "endgame": 46, "calc": 42, "creativity": 38},
		},
		{
			"id": "card_junzhongxiaozu", "name": "军中小卒",
			"desc": "军营中学棋解闷的士兵，棋风粗犷",
			"icon": "🪖", "tier": "white",
			"profile": "preaz_15k", "power_bonus": 1,
			"fragment_id": "frag_junzhongxiaozu",
			"attrs": {"opening": 2, "midgame": 9, "endgame": 2, "calc": 6, "creativity": 4},
			"attrs_max": {"opening": 30, "midgame": 70, "endgame": 28, "calc": 54, "creativity": 42},
		},
		{
			"id": "card_yaopuxuetu", "name": "药铺学徒",
			"desc": "药铺的学徒，调药闲暇时摆上棋盘",
			"icon": "🧪", "tier": "white",
			"profile": "preaz_12k", "power_bonus": 2,
			"fragment_id": "frag_yaopuxuetu",
			"attrs": {"opening": 4, "midgame": 3, "endgame": 7, "calc": 7, "creativity": 3},
			"attrs_max": {"opening": 40, "midgame": 38, "endgame": 62, "calc": 62, "creativity": 38},
		},
		{
			"id": "card_cunkoulaoweng", "name": "村口老翁",
			"desc": "村头大树下对弈半生的老者，阅历深厚",
			"icon": "🧙", "tier": "white",
			"profile": "preaz_12k", "power_bonus": 3,
			"fragment_id": "frag_cunkoulaoweng",
			"attrs": {"opening": 7, "midgame": 3, "endgame": 8, "calc": 6, "creativity": 3},
			"attrs_max": {"opening": 56, "midgame": 40, "endgame": 68, "calc": 52, "creativity": 42},
		},
		{
			"id": "card_qianlong", "name": "乾隆",
			"desc": "清高宗，风雅自诩，棋力平平却自得其乐",
			"icon": "🏮", "tier": "white",
			"profile": "preaz_15k", "power_bonus": 1,
			"fragment_id": "frag_qianlong",
			"attrs": {"opening": 7, "midgame": 3, "endgame": 5, "calc": 3, "creativity": 9},
			"attrs_max": {"opening": 50, "midgame": 36, "endgame": 42, "calc": 36, "creativity": 58},
		},
		{
			"id": "card_lintieyuanfang", "name": "林铁元坊",
			"desc": "林家棋士，棋风稳健，官子功夫扎实",
			"icon": "🌳", "tier": "white",
			"profile": "preaz_12k", "power_bonus": 3,
			"fragment_id": "frag_lintieyuanfang",
			"attrs": {"opening": 12, "midgame": 10, "endgame": 14, "calc": 10, "creativity": 8},
			"attrs_max": {"opening": 48, "midgame": 42, "endgame": 58, "calc": 50, "creativity": 52},
		},
	]


# ============================================================
# 绿卡 (x15) — preaz_10k~7k, +4~6战力
# ============================================================
static func _green_cards():
	return [
		{
			"id": "card_hutietou", "name": "胡铁头",
			"desc": "扬州彩棋馆主人，以棋赌为生，铁头功名不虚传",
			"icon": "🎲", "tier": "green",
			"profile": "preaz_7k", "power_bonus": 6,
			"fragment_id": "frag_hutietou",
			"attrs": {"opening": 8, "midgame": 18, "endgame": 7, "calc": 12, "creativity": 15},
			"attrs_max": {"opening": 48, "midgame": 80, "endgame": 44, "calc": 60, "creativity": 72},
		},
		{
			"id": "card_zhoudonghou", "name": "周东侯",
			"desc": "明末棋手，与过百龄齐名，棋风刚猛凌厉",
			"icon": "🗡", "tier": "green",
			"profile": "preaz_10k", "power_bonus": 4,
			"fragment_id": "frag_zhoudonghou",
			"attrs": {"opening": 10, "midgame": 16, "endgame": 6, "calc": 14, "creativity": 9},
			"attrs_max": {"opening": 52, "midgame": 78, "endgame": 42, "calc": 68, "creativity": 52},
		},
		{
			"id": "card_wanghannian", "name": "汪汉年",
			"desc": "清初棋手，黄龙士同门师弟，善于攻杀",
			"icon": "🔥", "tier": "green",
			"profile": "preaz_7k", "power_bonus": 5,
			"fragment_id": "frag_wanghannian",
			"attrs": {"opening": 7, "midgame": 18, "endgame": 8, "calc": 14, "creativity": 12},
			"attrs_max": {"opening": 42, "midgame": 78, "endgame": 50, "calc": 68, "creativity": 60},
		},
		{
			"id": "card_fanshixun", "name": "范世勋",
			"desc": "范西屏之父，家学渊源，棋风稳健朴实",
			"icon": "🏠", "tier": "green",
			"profile": "preaz_10k", "power_bonus": 4,
			"fragment_id": "frag_fanshixun",
			"attrs": {"opening": 16, "midgame": 8, "endgame": 12, "calc": 12, "creativity": 7},
			"attrs_max": {"opening": 72, "midgame": 48, "endgame": 62, "calc": 60, "creativity": 44},
		},
		{
			"id": "card_hanxueyuan", "name": "韩学元",
			"desc": "清代蜀中高手，闻名西南棋坛",
			"icon": "🏔", "tier": "green",
			"profile": "preaz_7k", "power_bonus": 5,
			"fragment_id": "frag_hanxueyuan",
			"attrs": {"opening": 12, "midgame": 12, "endgame": 12, "calc": 12, "creativity": 12},
			"attrs_max": {"opening": 60, "midgame": 60, "endgame": 60, "calc": 58, "creativity": 56},
		},
		{
			"id": "card_bianliyan", "name": "卞立言",
			"desc": "清代棋手，善于模仿他人棋风，变化多端",
			"icon": "🎭", "tier": "green",
			"profile": "preaz_10k", "power_bonus": 5,
			"fragment_id": "frag_bianliyan",
			"attrs": {"opening": 8, "midgame": 12, "endgame": 7, "calc": 8, "creativity": 22},
			"attrs_max": {"opening": 48, "midgame": 58, "endgame": 42, "calc": 48, "creativity": 82},
		},
		{
			"id": "card_wuruizheng", "name": "吴瑞征",
			"desc": "清末棋手，有棋谱流传于世",
			"icon": "📖", "tier": "green",
			"profile": "preaz_7k", "power_bonus": 6,
			"fragment_id": "frag_wuruizheng",
			"attrs": {"opening": 14, "midgame": 14, "endgame": 14, "calc": 14, "creativity": 14},
			"attrs_max": {"opening": 64, "midgame": 66, "endgame": 64, "calc": 64, "creativity": 62},
		},
		{
			"id": "card_qianchangze", "name": "钱长泽",
			"desc": "清代棋手，施襄夏同乡，浙西棋坛名手",
			"icon": "🌾", "tier": "green",
			"profile": "preaz_10k", "power_bonus": 4,
			"fragment_id": "frag_qianchangze",
			"attrs": {"opening": 14, "midgame": 9, "endgame": 12, "calc": 10, "creativity": 8},
			"attrs_max": {"opening": 68, "midgame": 52, "endgame": 60, "calc": 54, "creativity": 46},
		},
		{
			"id": "card_baoyizhong", "name": "鲍一中",
			"desc": "明代永嘉派代表，弈风洒脱不羁",
			"icon": "🌬", "tier": "green",
			"profile": "preaz_7k", "power_bonus": 5,
			"fragment_id": "frag_baoyizhong",
			"attrs": {"opening": 9, "midgame": 14, "endgame": 6, "calc": 8, "creativity": 20},
			"attrs_max": {"opening": 50, "midgame": 62, "endgame": 38, "calc": 46, "creativity": 78},
		},
		{
			"id": "card_yanlun", "name": "颜伦",
			"desc": "明代新安派代表，棋风稳健，以守见长",
			"icon": "🛡", "tier": "green",
			"profile": "preaz_10k", "power_bonus": 4,
			"fragment_id": "frag_yanlun",
			"attrs": {"opening": 9, "midgame": 8, "endgame": 16, "calc": 14, "creativity": 7},
			"attrs_max": {"opening": 48, "midgame": 44, "endgame": 72, "calc": 66, "creativity": 44},
		},
		{
			"id": "card_kangxi", "name": "康熙",
			"desc": "清圣祖，文武兼备，棋中见帝王气度",
			"icon": "👑", "tier": "green",
			"profile": "preaz_10k", "power_bonus": 5,
			"fragment_id": "frag_kangxi",
			"attrs": {"opening": 14, "midgame": 8, "endgame": 12, "calc": 10, "creativity": 14},
			"attrs_max": {"opening": 60, "midgame": 44, "endgame": 56, "calc": 52, "creativity": 60},
		},
		{
			"id": "card_anyisuanying", "name": "安井算英",
			"desc": "安井家棋士，均衡发展，以稳取胜",
			"icon": "🔷", "tier": "green",
			"profile": "preaz_10k", "power_bonus": 4,
			"fragment_id": "frag_anyisuanying",
			"attrs": {"opening": 14, "midgame": 12, "endgame": 16, "calc": 14, "creativity": 10},
			"attrs_max": {"opening": 55, "midgame": 52, "endgame": 60, "calc": 56, "creativity": 52},
		},
		{
			"id": "card_jingshangyinda", "name": "井上因达",
			"desc": "井上家棋士，中盘战斗力强，有自己的骄傲",
			"icon": "🟢", "tier": "green",
			"profile": "preaz_10k", "power_bonus": 4,
			"fragment_id": "frag_jingshangyinda",
			"attrs": {"opening": 12, "midgame": 16, "endgame": 10, "calc": 14, "creativity": 12},
			"attrs_max": {"opening": 50, "midgame": 65, "endgame": 45, "calc": 55, "creativity": 60},
		},
		{
			"id": "card_linmenru", "name": "林门入",
			"desc": "林家初代，布局深远，为百年后着想",
			"icon": "🌲", "tier": "green",
			"profile": "preaz_7k", "power_bonus": 5,
			"fragment_id": "frag_linmenru",
			"attrs": {"opening": 16, "midgame": 12, "endgame": 14, "calc": 12, "creativity": 14},
			"attrs_max": {"opening": 68, "midgame": 52, "endgame": 56, "calc": 55, "creativity": 59},
		},
		{
			"id": "card_anyixianjiao", "name": "安井仙角",
			"desc": "安井家中兴之祖，计算精准，每手都有意义",
			"icon": "🔹", "tier": "green",
			"profile": "preaz_7k", "power_bonus": 6,
			"fragment_id": "frag_anyixianjiao",
			"attrs": {"opening": 18, "midgame": 14, "endgame": 16, "calc": 16, "creativity": 12},
			"attrs_max": {"opening": 58, "midgame": 60, "endgame": 62, "calc": 72, "creativity": 58},
		},
	]


# ============================================================
# 蓝卡 (x13) — preaz_5k~3k, +7~9战力
# ============================================================
static func _blue_cards():
	return [
		{
			"id": "card_xuxingyou", "name": "徐星友",
			"desc": "黄龙士高徒，血泪篇中从让三子到分先，棋力飞跃",
			"icon": "⭐", "tier": "blue",
			"profile": "preaz_5k", "power_bonus": 8,
			"fragment_id": "frag_xuxingyou",
			"attrs": {"opening": 18, "midgame": 20, "endgame": 18, "calc": 24, "creativity": 16},
			"attrs_max": {"opening": 68, "midgame": 72, "endgame": 68, "calc": 80, "creativity": 62},
		},
		{
			"id": "card_zhouxiaosong", "name": "周小松",
			"desc": "晚清第一国手，棋风缜密，被誉为棋坛大家",
			"icon": "🌲", "tier": "blue",
			"profile": "preaz_3k", "power_bonus": 9,
			"fragment_id": "frag_zhouxiaosong",
			"attrs": {"opening": 18, "midgame": 20, "endgame": 28, "calc": 24, "creativity": 14},
			"attrs_max": {"opening": 62, "midgame": 68, "endgame": 84, "calc": 78, "creativity": 56},
		},
		{
			"id": "card_genanyinshuo", "name": "幻庵因碩",
			"desc": "井上家棋士，渡海之梦未竟，一生坎坷",
			"icon": "🌊", "tier": "blue",
			"profile": "preaz_3k", "power_bonus": 9,
			"fragment_id": "frag_genanyinshuo",
			"attrs": {"opening": 20, "midgame": 24, "endgame": 18, "calc": 20, "creativity": 22},
			"attrs_max": {"opening": 70, "midgame": 78, "endgame": 66, "calc": 70, "creativity": 76},
		},
		{
			"id": "card_linyuanmei", "name": "林元美",
			"desc": "日本中坚棋手，中日对决中代表日方出战",
			"icon": "🎌", "tier": "blue",
			"profile": "preaz_5k", "power_bonus": 8,
			"fragment_id": "frag_linyuanmei",
			"attrs": {"opening": 20, "midgame": 20, "endgame": 18, "calc": 20, "creativity": 16},
			"attrs_max": {"opening": 70, "midgame": 72, "endgame": 66, "calc": 72, "creativity": 60},
		},
		{
			"id": "card_anyizhizhe", "name": "安井知哲",
			"desc": "安井家高手，棋风犀利，擅长中盘战斗",
			"icon": "⚔", "tier": "blue",
			"profile": "preaz_3k", "power_bonus": 9,
			"fragment_id": "frag_anyizhizhe",
			"attrs": {"opening": 14, "midgame": 28, "endgame": 14, "calc": 24, "creativity": 18},
			"attrs_max": {"opening": 56, "midgame": 82, "endgame": 54, "calc": 76, "creativity": 64},
		},
		{
			"id": "card_guobailing", "name": "过百龄",
			"desc": "明末第一国手，著有《官子谱》，棋风精妙绝伦",
			"icon": "📜", "tier": "blue",
			"profile": "preaz_5k", "power_bonus": 8,
			"fragment_id": "frag_guobailing",
			"attrs": {"opening": 18, "midgame": 16, "endgame": 28, "calc": 22, "creativity": 18},
			"attrs_max": {"opening": 64, "midgame": 58, "endgame": 86, "calc": 74, "creativity": 64},
		},
		{
			"id": "card_liangweijin", "name": "梁魏今",
			"desc": "清初四大家之一，棋风稳健，善于布局经营",
			"icon": "🏛", "tier": "blue",
			"profile": "preaz_5k", "power_bonus": 7,
			"fragment_id": "frag_liangweijin",
			"attrs": {"opening": 26, "midgame": 14, "endgame": 18, "calc": 18, "creativity": 14},
			"attrs_max": {"opening": 82, "midgame": 56, "endgame": 64, "calc": 66, "creativity": 54},
		},
		{
			"id": "card_chenglanru", "name": "程兰如",
			"desc": "清初四大家之一，棋风灵动，善于攻杀变化",
			"icon": "🌿", "tier": "blue",
			"profile": "preaz_3k", "power_bonus": 8,
			"fragment_id": "frag_chenglanru",
			"attrs": {"opening": 14, "midgame": 22, "endgame": 14, "calc": 18, "creativity": 28},
			"attrs_max": {"opening": 56, "midgame": 72, "endgame": 58, "calc": 66, "creativity": 82},
		},
		{
			"id": "card_chenzixian", "name": "陈子仙",
			"desc": "清末名手，与周小松齐名，棋力精深",
			"icon": "🌙", "tier": "blue",
			"profile": "preaz_3k", "power_bonus": 9,
			"fragment_id": "frag_chenzixian",
			"attrs": {"opening": 18, "midgame": 22, "endgame": 20, "calc": 28, "creativity": 14},
			"attrs_max": {"opening": 64, "midgame": 74, "endgame": 68, "calc": 84, "creativity": 56},
		},
		{
			"id": "card_zhoulanyu", "name": "周懒予",
			"desc": "清初棋手，天赋极高但棋力不稳，人称懒仙",
			"icon": "💤", "tier": "blue",
			"profile": "preaz_5k", "power_bonus": 7,
			"fragment_id": "frag_zhoulanyu",
			"attrs": {"opening": 16, "midgame": 18, "endgame": 14, "calc": 14, "creativity": 28},
			"attrs_max": {"opening": 60, "midgame": 66, "endgame": 54, "calc": 54, "creativity": 82},
		},
		{
			"id": "card_jingshangchunce", "name": "井上春策",
			"desc": "井上家棋士，与秀和的对局成为传说",
			"icon": "🟩", "tier": "blue",
			"profile": "preaz_5k", "power_bonus": 7,
			"fragment_id": "frag_jingshangchunce",
			"attrs": {"opening": 16, "midgame": 18, "endgame": 14, "calc": 18, "creativity": 14},
			"attrs_max": {"opening": 64, "midgame": 68, "endgame": 62, "calc": 66, "creativity": 65},
		},
		{
			"id": "card_jingshangdaojie", "name": "井上道节",
			"desc": "井上家初代，棋道深不可测",
			"icon": "🏔", "tier": "blue",
			"profile": "preaz_3k", "power_bonus": 8,
			"fragment_id": "frag_jingshangdaojie",
			"attrs": {"opening": 22, "midgame": 24, "endgame": 20, "calc": 22, "creativity": 18},
			"attrs_max": {"opening": 65, "midgame": 76, "endgame": 62, "calc": 70, "creativity": 67},
		},
		{
			"id": "card_anyisuanzhi", "name": "安井算知",
			"desc": "安井家名手，与道策争夺名人之位",
			"icon": "🗡", "tier": "blue",
			"profile": "preaz_3k", "power_bonus": 9,
			"fragment_id": "frag_anyisuanzhi",
			"attrs": {"opening": 24, "midgame": 22, "endgame": 18, "calc": 26, "creativity": 16},
			"attrs_max": {"opening": 72, "midgame": 70, "endgame": 68, "calc": 78, "creativity": 72},
		},
	]


# ============================================================
# 紫卡 (x7) — preaz_1k~1d, +12~15战力
# ============================================================
static func _purple_cards():
	return [
		{
			"id": "card_fanxiping", "name": "范西屏",
			"desc": "棋仙，如羚羊挂角，灵动飘逸，当湖十局名震天下",
			"icon": "🦌", "tier": "purple",
			"profile": "preaz_1k", "power_bonus": 12,
			"fragment_id": "frag_fanxiping",
			"attrs": {"opening": 20, "midgame": 28, "endgame": 18, "calc": 22, "creativity": 32},
			"attrs_max": {"opening": 72, "midgame": 88, "endgame": 70, "calc": 78, "creativity": 96},
		},
		{
			"id": "card_shixiangxia", "name": "施襄夏",
			"desc": "如老僧入定，缜密精深，与范西屏并称棋坛双璧",
			"icon": "🧘", "tier": "purple",
			"profile": "preaz_1k", "power_bonus": 12,
			"fragment_id": "frag_shixiangxia",
			"attrs": {"opening": 24, "midgame": 22, "endgame": 28, "calc": 32, "creativity": 16},
			"attrs_max": {"opening": 78, "midgame": 76, "endgame": 88, "calc": 96, "creativity": 62},
		},
		{
			"id": "card_dosaku", "name": "本因坊道策",
			"desc": "日本棋圣，创立手割分析法，开启近代围棋",
			"icon": "🏯", "tier": "purple",
			"profile": "preaz_1d", "power_bonus": 14,
			"fragment_id": "frag_dosaku",
			"attrs": {"opening": 32, "midgame": 24, "endgame": 20, "calc": 28, "creativity": 22},
			"attrs_max": {"opening": 92, "midgame": 80, "endgame": 74, "calc": 88, "creativity": 72},
		},
		{
			"id": "card_jowa", "name": "本因坊丈和",
			"desc": "名人之争，棋坛霸主，赤星因彻血吐之局",
			"icon": "👹", "tier": "purple",
			"profile": "preaz_1d", "power_bonus": 15,
			"fragment_id": "frag_jowa",
			"attrs": {"opening": 22, "midgame": 34, "endgame": 22, "calc": 28, "creativity": 24},
			"attrs_max": {"opening": 72, "midgame": 92, "endgame": 72, "calc": 84, "creativity": 78},
		},
		{
			"id": "card_shuwa", "name": "本因坊秀和",
			"desc": "幕末本因坊家主，丈和后继，棋风绵密深远",
			"icon": "🎎", "tier": "purple",
			"profile": "preaz_1k", "power_bonus": 13,
			"fragment_id": "frag_shuwa",
			"attrs": {"opening": 26, "midgame": 24, "endgame": 26, "calc": 26, "creativity": 22},
			"attrs_max": {"opening": 82, "midgame": 78, "endgame": 82, "calc": 82, "creativity": 72},
		},
		{
			"id": "card_akaboshi", "name": "赤星因彻",
			"desc": "吐血之局的悲剧英雄，燃尽生命的一局棋",
			"icon": "💔", "tier": "purple",
			"profile": "preaz_1k", "power_bonus": 12,
			"fragment_id": "frag_akaboshi",
			"attrs": {"opening": 20, "midgame": 30, "endgame": 16, "calc": 24, "creativity": 26},
			"attrs_max": {"opening": 72, "midgame": 88, "endgame": 62, "calc": 78, "creativity": 84},
		},
		{
			"id": "card_xicun", "name": "西村",
			"desc": "日本使团首席，棋风凌厉，车轮战中最强的对手",
			"icon": "⚡", "tier": "purple",
			"profile": "preaz_1d", "power_bonus": 14,
			"fragment_id": "frag_xicun",
			"attrs": {"opening": 26, "midgame": 30, "endgame": 22, "calc": 28, "creativity": 24},
			"attrs_max": {"opening": 80, "midgame": 92, "endgame": 74, "calc": 86, "creativity": 78},
		},
	]


# ============================================================
# 金卡 (x4) — preaz_3d~7d, +18~25战力
# ============================================================
static func _gold_cards():
	return [
		{
			"id": "card_huanglongshi", "name": "黄龙士",
			"desc": "棋圣，血泪篇传世，棋力深不可测",
			"icon": "🐉", "tier": "gold",
			"profile": "preaz_3d", "power_bonus": 18,
			"fragment_id": "frag_huanglongshi",
			"attrs": {"opening": 26, "midgame": 34, "endgame": 24, "calc": 38, "creativity": 28},
			"attrs_max": {"opening": 84, "midgame": 96, "endgame": 82, "calc": 99, "creativity": 90},
		},
		{
			"id": "card_shusaku", "name": "本因坊秀策",
			"desc": "不败棋圣，御城棋十六连胜，小目一间开创一代棋风",
			"icon": "🏆", "tier": "gold",
			"profile": "preaz_5d", "power_bonus": 20,
			"fragment_id": "frag_shusaku",
			"attrs": {"opening": 38, "midgame": 28, "endgame": 30, "calc": 34, "creativity": 22},
			"attrs_max": {"opening": 98, "midgame": 84, "endgame": 86, "calc": 92, "creativity": 74},
		},
		{
			"id": "card_wuqingyuan", "name": "吴清源",
			"desc": "昭和棋圣，十番棋横扫日本棋坛，新布局革命先驱",
			"icon": "🌟", "tier": "gold",
			"profile": "preaz_7d", "power_bonus": 25,
			"fragment_id": "frag_wuqingyuan",
			"attrs": {"opening": 36, "midgame": 32, "endgame": 26, "calc": 32, "creativity": 40},
			"attrs_max": {"opening": 96, "midgame": 90, "endgame": 82, "calc": 92, "creativity": 99},
		},
		{
			"id": "card_shuei", "name": "本因坊秀栄",
			"desc": "明治棋圣，中兴本因坊家，近代棋坛奠基者",
			"icon": "🎋", "tier": "gold",
			"profile": "preaz_3d", "power_bonus": 18,
			"fragment_id": "frag_shuei",
			"attrs": {"opening": 28, "midgame": 30, "endgame": 32, "calc": 30, "creativity": 22},
			"attrs_max": {"opening": 82, "midgame": 86, "endgame": 92, "calc": 86, "creativity": 72},
		},
	]


# ============================================================
# 棋力塔碎片掉落表 — 每座塔每10层掉1碎片
# ============================================================
static var _drop_table = null

static func get_fragment_drop(tower_key, floor_num):
	if _drop_table == null:
		_drop_table = _build_drop_table()
	var key = "%s_%d" % [tower_key, floor_num]
	return _drop_table.get(key, "")

static func _build_drop_table():
	return {
		# 死活·入门: 白/绿碎片
		"tsumego_beginner_10": "frag_shanyeqiaofu",
		"tsumego_beginner_20": "frag_siyuanxiaoseng",
		"tsumego_beginner_30": "frag_shuyuanxuesheng",
		"tsumego_beginner_40": "frag_dukouchuanfu",
		"tsumego_beginner_50": "frag_zhoudonghou",
		"tsumego_beginner_60": "frag_wanghannian",
		"tsumego_beginner_70": "frag_hutietou",
		"tsumego_beginner_80": "frag_baoyizhong",
		"tsumego_beginner_90": "frag_yanlun",
		"tsumego_beginner_100": "frag_fanshixun",
		# 死活·进阶: 绿/蓝碎片
		"tsumego_intermediate_10": "frag_hanxueyuan",
		"tsumego_intermediate_20": "frag_bianliyan",
		"tsumego_intermediate_30": "frag_wuruizheng",
		"tsumego_intermediate_40": "frag_qianchangze",
		"tsumego_intermediate_50": "frag_guobailing",
		"tsumego_intermediate_60": "frag_xuxingyou",
		"tsumego_intermediate_70": "frag_liangweijin",
		"tsumego_intermediate_80": "frag_chenglanru",
		"tsumego_intermediate_90": "frag_zhoulanyu",
		"tsumego_intermediate_100": "frag_chenzixian",
		# 死活·高段: 蓝/紫碎片
		"tsumego_advanced_10": "frag_linyuanmei",
		"tsumego_advanced_20": "frag_anyizhizhe",
		"tsumego_advanced_30": "frag_zhouxiaosong",
		"tsumego_advanced_40": "frag_genanyinshuo",
		"tsumego_advanced_50": "frag_fanxiping",
		"tsumego_advanced_60": "frag_shixiangxia",
		"tsumego_advanced_70": "frag_akaboshi",
		"tsumego_advanced_80": "frag_shuwa",
		"tsumego_advanced_90": "frag_dosaku",
		"tsumego_advanced_100": "frag_huanglongshi",
		# 手筋: 绿/蓝/紫碎片
		"tesuji_10": "frag_hutietou",
		"tesuji_20": "frag_baoyizhong",
		"tesuji_30": "frag_guobailing",
		"tesuji_40": "frag_xuxingyou",
		"tesuji_50": "frag_chenglanru",
		"tesuji_60": "frag_zhouxiaosong",
		"tesuji_70": "frag_fanxiping",
		"tesuji_80": "frag_shixiangxia",
		"tesuji_90": "frag_jowa",
		"tesuji_100": "frag_huanglongshi",
		# 手筋百科: 蓝/紫/金碎片
		"tesuji_encyclopedia_10": "frag_anyizhizhe",
		"tesuji_encyclopedia_20": "frag_genanyinshuo",
		"tesuji_encyclopedia_30": "frag_chenzixian",
		"tesuji_encyclopedia_40": "frag_dosaku",
		"tesuji_encyclopedia_50": "frag_jowa",
		"tesuji_encyclopedia_60": "frag_shuwa",
		"tesuji_encyclopedia_70": "frag_huanglongshi",
		"tesuji_encyclopedia_80": "frag_shuei",
		"tesuji_encyclopedia_90": "frag_shusaku",
		"tesuji_encyclopedia_100": "frag_wuqingyuan",
	}


# ============================================================
# 商店数据
# ============================================================
static func get_shop_fragments():
	# 所有可购买碎片, 按tier分组
	var items = []
	for c in get_all_cards():
		var price = _tier_frag_price(c["tier"])
		items.append({
			"fragment_id": c["fragment_id"],
			"name": c["name"] + "碎片",
			"tier": c["tier"],
			"price": price,
		})
	return items

static func _tier_frag_price(tier):
	match tier:
		"white": return 30
		"green": return 80
		"blue": return 200
		"purple": return 500
		"gold": return 1500
	return 100

static func get_shop_equipment():
	# 装备按稀有度定价
	return {
		"common": 100,
		"fine": 250,
		"rare": 500,
		"legendary": 2000,
	}


# ============================================================
# 抽卡加权池
# ============================================================
static func build_gacha_pool():
	var pool = build_gacha_card_pool() + build_gacha_equip_pool()
	return pool

## 棋魂卡池: 碎片 ~95% + 整卡 ~5%
static func build_gacha_card_pool():
	var pool = []
	# 白碎片 35%
	for c in _white_cards():
		pool.append({"type": "fragment", "id": c["fragment_id"], "tier": "white", "weight": 39})
	# 绿碎片 30%
	for c in _green_cards():
		pool.append({"type": "fragment", "id": c["fragment_id"], "tier": "green", "weight": 30})
	# 蓝碎片 20%
	for c in _blue_cards():
		pool.append({"type": "fragment", "id": c["fragment_id"], "tier": "blue", "weight": 20})
	# 紫碎片 10%
	for c in _purple_cards():
		pool.append({"type": "fragment", "id": c["fragment_id"], "tier": "purple", "weight": 17})
	# 金碎片 3%
	for c in _gold_cards():
		pool.append({"type": "fragment", "id": c["fragment_id"], "tier": "gold", "weight": 8})
	# 整卡 2% — 绿卡每张2, 蓝卡每张1
	for c in _green_cards():
		pool.append({"type": "card", "id": c["id"], "tier": "green", "weight": 2})
	for c in _blue_cards():
		pool.append({"type": "card", "id": c["id"], "tier": "blue", "weight": 1})
	return pool

## 装备卡池: 装备 ~80% + 铁块 ~20%
static func build_gacha_equip_pool():
	var pool = []
	var _ItemData = preload("res://scripts/item_data.gd")
	for item in _ItemData.get_all_items():
		if item["rarity"] == "legendary":
			continue
		var w = 0
		match item["rarity"]:
			"common": w = 12
			"fine": w = 8
			"rare": w = 4
		pool.append({"type": "equipment", "id": item["id"], "tier": item["rarity"], "weight": w})
	# 铁块
	pool.append({"type": "iron", "amount": 10, "weight": 20})
	pool.append({"type": "iron", "amount": 25, "weight": 10})
	pool.append({"type": "iron", "amount": 50, "weight": 3})
	return pool
