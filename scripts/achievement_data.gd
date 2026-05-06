extends RefCounted

## 成就系统数据 — 100个成就，8个分类

# 分类常量
const CAT_OPPONENT = "opponent"
const CAT_MILESTONE = "milestone"

# 子分类（用于面板分组显示）
const SUB_OPPONENT = "对手收集"
const SUB_FIRST = "初次里程碑"
const SUB_COUNT = "对局统计"
const SUB_FEAT = "对局壮举"
const SUB_TOWER = "棋力塔"
const SUB_SOUL = "棋魂成长"
const SUB_ECONOMY = "经济"
const SUB_SPECIAL = "特殊"

static var _cached = null

static func get_all_achievements():
	if _cached != null:
		return _cached
	_cached = []
	_cached.append_array(_opponent_achievements())
	_cached.append_array(_first_milestones())
	_cached.append_array(_count_achievements())
	_cached.append_array(_feat_achievements())
	_cached.append_array(_tower_achievements())
	_cached.append_array(_soul_achievements())
	_cached.append_array(_economy_achievements())
	_cached.append_array(_special_achievements())
	return _cached


static func get_achievement(id):
	for a in get_all_achievements():
		if a["id"] == id:
			return a
	return null


static func get_subcategories():
	return [SUB_OPPONENT, SUB_FIRST, SUB_COUNT, SUB_FEAT, SUB_TOWER, SUB_SOUL, SUB_ECONOMY, SUB_SPECIAL]


static func get_achievements_by_sub(sub):
	var result = []
	for a in get_all_achievements():
		if a.get("sub", "") == sub:
			result.append(a)
	return result


# ============================================================
# A. 对手收集 (20个)
# ============================================================
static func _opponent_achievements():
	return [
		{"id": "meet_guobailing", "title": "初见过百龄", "desc": "完成第一章", "category": CAT_OPPONENT, "sub": SUB_OPPONENT, "icon": "\u2694"},
		{"id": "meet_xuxingyou", "title": "徐星友弟子", "desc": "完成第二章", "category": CAT_OPPONENT, "sub": SUB_OPPONENT, "icon": "\u2694"},
		{"id": "meet_huanglongshi", "title": "棋圣之影", "desc": "完成黄龙士残局", "category": CAT_OPPONENT, "sub": SUB_OPPONENT, "icon": "\u2694"},
		{"id": "meet_xuelei", "title": "血泪十局", "desc": "完成血泪篇", "category": CAT_OPPONENT, "sub": SUB_OPPONENT, "icon": "\u2694"},
		{"id": "meet_kangxi", "title": "围场弈棋", "desc": "完成康熙与仁福", "category": CAT_OPPONENT, "sub": SUB_OPPONENT, "icon": "\u2694"},
		{"id": "meet_danghu", "title": "当湖传奇", "desc": "完成当湖十局", "category": CAT_OPPONENT, "sub": SUB_OPPONENT, "icon": "\u2694"},
		{"id": "meet_qianlong", "title": "御书房和棋", "desc": "完成乾隆与施襄夏", "category": CAT_OPPONENT, "sub": SUB_OPPONENT, "icon": "\u2694"},
		{"id": "meet_fanxiping_search", "title": "牢中识英", "desc": "找到范西屏", "category": CAT_OPPONENT, "sub": SUB_OPPONENT, "icon": "\u2694"},
		{"id": "meet_yubi", "title": "棋盘论治", "desc": "范西屏御前大胜", "category": CAT_OPPONENT, "sub": SUB_OPPONENT, "icon": "\u2694"},
		{"id": "meet_japan_triple", "title": "车轮战胜", "desc": "完成中日车轮战", "category": CAT_OPPONENT, "sub": SUB_OPPONENT, "icon": "\u2694"},
		{"id": "meet_japan", "title": "中日国手", "desc": "完成中日对决", "category": CAT_OPPONENT, "sub": SUB_OPPONENT, "icon": "\u2694"},
		{"id": "meet_qihun", "title": "超越棋魂", "desc": "完成第四章", "category": CAT_OPPONENT, "sub": SUB_OPPONENT, "icon": "\u2694"},
		{"id": "meet_dosaku", "title": "棋圣道策", "desc": "击败本因坊道策", "category": CAT_OPPONENT, "sub": SUB_OPPONENT, "icon": "\u2694"},
		{"id": "meet_jouwa", "title": "名人丈和", "desc": "击败本因坊丈和", "category": CAT_OPPONENT, "sub": SUB_OPPONENT, "icon": "\u2694"},
		{"id": "meet_inseki", "title": "幻庵因碩", "desc": "击败幻庵因碩", "category": CAT_OPPONENT, "sub": SUB_OPPONENT, "icon": "\u2694"},
		{"id": "meet_shusaku", "title": "不败秀策", "desc": "击败本因坊秀策", "category": CAT_OPPONENT, "sub": SUB_OPPONENT, "icon": "\u2694"},
		{"id": "meet_goseigen", "title": "昭和棋圣", "desc": "击败吴清源", "category": CAT_OPPONENT, "sub": SUB_OPPONENT, "icon": "\u2694"},
		{"id": "all_china", "title": "中原全胜", "desc": "完成所有中国篇章", "category": CAT_OPPONENT, "sub": SUB_OPPONENT, "icon": "\u2694"},
		{"id": "all_japan", "title": "东瀛全胜", "desc": "完成所有日本篇章", "category": CAT_OPPONENT, "sub": SUB_OPPONENT, "icon": "\u2694"},
		{"id": "all_chapters", "title": "棋道大成", "desc": "通关全部篇章", "category": CAT_OPPONENT, "sub": SUB_OPPONENT, "icon": "\u2694"},
	]


# ============================================================
# B. 初次里程碑 (10个)
# ============================================================
static func _first_milestones():
	return [
		{"id": "first_stone", "title": "第一颗子", "desc": "落下第一颗棋子", "category": CAT_MILESTONE, "sub": SUB_FIRST, "icon": "\u25cf"},
		{"id": "first_capture", "title": "初次提子", "desc": "第一次吃掉对方的棋子", "category": CAT_MILESTONE, "sub": SUB_FIRST, "icon": "\u2716"},
		{"id": "first_win", "title": "初胜", "desc": "赢得第一局对弈", "category": CAT_MILESTONE, "sub": SUB_FIRST, "icon": "\u2728"},
		{"id": "first_loss", "title": "败不馁", "desc": "输掉第一局对弈", "category": CAT_MILESTONE, "sub": SUB_FIRST, "icon": "\u2728"},
		{"id": "first_resign", "title": "认输之道", "desc": "第一次主动认输", "category": CAT_MILESTONE, "sub": SUB_FIRST, "icon": "\u2728"},
		{"id": "first_pass", "title": "虚手一着", "desc": "第一次虚手", "category": CAT_MILESTONE, "sub": SUB_FIRST, "icon": "\u2728"},
		{"id": "first_intervene", "title": "棋魂介入", "desc": "第一次使用求助棋魂", "category": CAT_MILESTONE, "sub": SUB_FIRST, "icon": "\u2728"},
		{"id": "first_autopilot", "title": "棋魂托管", "desc": "第一次使用棋魂托管", "category": CAT_MILESTONE, "sub": SUB_FIRST, "icon": "\u2728"},
		{"id": "first_tsumego", "title": "死活入门", "desc": "解出第一道死活题", "category": CAT_MILESTONE, "sub": SUB_FIRST, "icon": "\ud83d\udcd6"},
		{"id": "first_gambling", "title": "初入赌局", "desc": "完成第一局彩棋", "category": CAT_MILESTONE, "sub": SUB_FIRST, "icon": "\u2728"},
	]


# ============================================================
# C. 对局统计 (12个)
# ============================================================
static func _count_achievements():
	return [
		{"id": "games_10", "title": "十局之约", "desc": "完成10局对弈", "category": CAT_MILESTONE, "sub": SUB_COUNT, "icon": "\u2728"},
		{"id": "games_30", "title": "三十盘棋", "desc": "完成30局对弈", "category": CAT_MILESTONE, "sub": SUB_COUNT, "icon": "\u2728"},
		{"id": "games_50", "title": "半百对弈", "desc": "完成50局对弈", "category": CAT_MILESTONE, "sub": SUB_COUNT, "icon": "\u2728"},
		{"id": "games_100", "title": "百局磨练", "desc": "完成100局对弈", "category": CAT_MILESTONE, "sub": SUB_COUNT, "icon": "\u2728"},
		{"id": "wins_10", "title": "十胜将军", "desc": "赢得10局对弈", "category": CAT_MILESTONE, "sub": SUB_COUNT, "icon": "\u2728"},
		{"id": "wins_30", "title": "三十胜", "desc": "赢得30局对弈", "category": CAT_MILESTONE, "sub": SUB_COUNT, "icon": "\u2728"},
		{"id": "wins_50", "title": "五十胜手", "desc": "赢得50局对弈", "category": CAT_MILESTONE, "sub": SUB_COUNT, "icon": "\u2728"},
		{"id": "streak_3", "title": "三连胜", "desc": "连赢3局", "category": CAT_MILESTONE, "sub": SUB_COUNT, "icon": "\u2728"},
		{"id": "streak_5", "title": "五连胜", "desc": "连赢5局", "category": CAT_MILESTONE, "sub": SUB_COUNT, "icon": "\u2728"},
		{"id": "streak_10", "title": "十连胜", "desc": "连赢10局", "category": CAT_MILESTONE, "sub": SUB_COUNT, "icon": "\u2728"},
		{"id": "never_resign", "title": "不屈之心", "desc": "赢20局且从未认输", "category": CAT_MILESTONE, "sub": SUB_COUNT, "icon": "\u2728"},
		{"id": "win_both_colors", "title": "黑白皆胜", "desc": "执黑执白各赢至少一局", "category": CAT_MILESTONE, "sub": SUB_COUNT, "icon": "\u2728"},
	]


# ============================================================
# D. 对局壮举 (15个)
# ============================================================
static func _feat_achievements():
	return [
		{"id": "hundred_moves", "title": "百手棋", "desc": "一局对弈超过100手", "category": CAT_MILESTONE, "sub": SUB_FEAT, "icon": "\u2728"},
		{"id": "two_hundred_moves", "title": "双百之局", "desc": "一局对弈超过200手", "category": CAT_MILESTONE, "sub": SUB_FEAT, "icon": "\u2728"},
		{"id": "three_hundred_moves", "title": "长局之冠", "desc": "一局对弈超过300手", "category": CAT_MILESTONE, "sub": SUB_FEAT, "icon": "\u2728"},
		{"id": "big_capture", "title": "大杀四方", "desc": "单局提子10颗以上", "category": CAT_MILESTONE, "sub": SUB_FEAT, "icon": "\ud83d\udca5"},
		{"id": "massive_capture", "title": "屠龙勇士", "desc": "单局提子30颗以上", "category": CAT_MILESTONE, "sub": SUB_FEAT, "icon": "\ud83d\udca5"},
		{"id": "capture_100", "title": "百子之战", "desc": "累计提子100颗", "category": CAT_MILESTONE, "sub": SUB_FEAT, "icon": "\ud83d\udca5"},
		{"id": "capture_500", "title": "五百提子", "desc": "累计提子500颗", "category": CAT_MILESTONE, "sub": SUB_FEAT, "icon": "\ud83d\udca5"},
		{"id": "capture_1000", "title": "千子之将", "desc": "累计提子1000颗", "category": CAT_MILESTONE, "sub": SUB_FEAT, "icon": "\ud83d\udca5"},
		{"id": "stones_1000", "title": "千手棋士", "desc": "累计落子1000颗", "category": CAT_MILESTONE, "sub": SUB_FEAT, "icon": "\u25cf"},
		{"id": "stones_5000", "title": "五千落子", "desc": "累计落子5000颗", "category": CAT_MILESTONE, "sub": SUB_FEAT, "icon": "\u25cf"},
		{"id": "stones_10000", "title": "万手之境", "desc": "累计落子10000颗", "category": CAT_MILESTONE, "sub": SUB_FEAT, "icon": "\u25cf"},
		{"id": "close_win", "title": "险胜", "desc": "赢棋且差距3目以内", "category": CAT_MILESTONE, "sub": SUB_FEAT, "icon": "\u2728"},
		{"id": "win_as_white", "title": "执白胜", "desc": "以执白身份获胜", "category": CAT_MILESTONE, "sub": SUB_FEAT, "icon": "\u25cb"},
		{"id": "win_all_sizes", "title": "全尺寸棋手", "desc": "在9/13/19路棋盘各赢一局", "category": CAT_MILESTONE, "sub": SUB_FEAT, "icon": "\u2728"},
		{"id": "opponent_resign", "title": "对手弃子", "desc": "对手认输", "category": CAT_MILESTONE, "sub": SUB_FEAT, "icon": "\u2728"},
	]


# ============================================================
# E. 棋力塔 (15个)
# ============================================================
static func _tower_achievements():
	return [
		{"id": "tsumego_10", "title": "死活十题", "desc": "累计解出10道题", "category": CAT_MILESTONE, "sub": SUB_TOWER, "icon": "\ud83d\udcd6"},
		{"id": "tsumego_50", "title": "五十道题", "desc": "累计解出50道题", "category": CAT_MILESTONE, "sub": SUB_TOWER, "icon": "\ud83d\udcd6"},
		{"id": "tsumego_100", "title": "百题高手", "desc": "累计解出100道题", "category": CAT_MILESTONE, "sub": SUB_TOWER, "icon": "\ud83d\udcd6"},
		{"id": "tsumego_500", "title": "五百精进", "desc": "累计解出500道题", "category": CAT_MILESTONE, "sub": SUB_TOWER, "icon": "\ud83d\udcd6"},
		{"id": "tsumego_1000", "title": "千题大师", "desc": "累计解出1000道题", "category": CAT_MILESTONE, "sub": SUB_TOWER, "icon": "\ud83d\udcd6"},
		{"id": "tower_beginner_clear", "title": "入门塔通关", "desc": "完成死活入门全部层", "category": CAT_MILESTONE, "sub": SUB_TOWER, "icon": "\ud83c\udfc6"},
		{"id": "tower_intermediate_clear", "title": "进阶塔通关", "desc": "完成死活进阶全部层", "category": CAT_MILESTONE, "sub": SUB_TOWER, "icon": "\ud83c\udfc6"},
		{"id": "tower_advanced_clear", "title": "高段塔通关", "desc": "完成死活高段全部层", "category": CAT_MILESTONE, "sub": SUB_TOWER, "icon": "\ud83c\udfc6"},
		{"id": "tower_tesuji_clear", "title": "手筋塔通关", "desc": "完成手筋全部层", "category": CAT_MILESTONE, "sub": SUB_TOWER, "icon": "\ud83c\udfc6"},
		{"id": "tower_encyclopedia_clear", "title": "百科塔通关", "desc": "完成手筋百科全部层", "category": CAT_MILESTONE, "sub": SUB_TOWER, "icon": "\ud83c\udfc6"},
		{"id": "tower_all_clear", "title": "五塔全通", "desc": "通关全部五座塔", "category": CAT_MILESTONE, "sub": SUB_TOWER, "icon": "\ud83c\udfc6"},
		{"id": "tower_milestone_10", "title": "十层之上", "desc": "任意一座塔达到第10层", "category": CAT_MILESTONE, "sub": SUB_TOWER, "icon": "\u2b50"},
		{"id": "tower_milestone_50", "title": "五十层攀登者", "desc": "任意一座塔达到第50层", "category": CAT_MILESTONE, "sub": SUB_TOWER, "icon": "\u2b50"},
		{"id": "tower_milestone_100", "title": "百层勇者", "desc": "任意一座塔达到第100层", "category": CAT_MILESTONE, "sub": SUB_TOWER, "icon": "\u2b50"},
		{"id": "tower_total_100", "title": "综合百层", "desc": "所有塔累计通关100层", "category": CAT_MILESTONE, "sub": SUB_TOWER, "icon": "\u2b50"},
	]


# ============================================================
# F. 棋魂成长 (12个)
# ============================================================
static func _soul_achievements():
	return [
		{"id": "qihun_lv1", "title": "初学者", "desc": "棋感达到1级", "category": CAT_MILESTONE, "sub": SUB_SOUL, "icon": "\u2b50"},
		{"id": "qihun_lv3", "title": "棋力精进", "desc": "棋感达到3级", "category": CAT_MILESTONE, "sub": SUB_SOUL, "icon": "\u2b50"},
		{"id": "qihun_lv5", "title": "棋道进阶", "desc": "棋感达到5级", "category": CAT_MILESTONE, "sub": SUB_SOUL, "icon": "\u2b50"},
		{"id": "qihun_lv6", "title": "棋圣之路", "desc": "棋感达到6级", "category": CAT_MILESTONE, "sub": SUB_SOUL, "icon": "\u2b50"},
		{"id": "qihun_lv8", "title": "高段之力", "desc": "棋感达到8级", "category": CAT_MILESTONE, "sub": SUB_SOUL, "icon": "\u2b50"},
		{"id": "qihun_lv10", "title": "棋仙之境", "desc": "棋感满级", "category": CAT_MILESTONE, "sub": SUB_SOUL, "icon": "\ud83c\udfc6"},
		{"id": "power_30", "title": "战力三十", "desc": "综合战力达到30", "category": CAT_MILESTONE, "sub": SUB_SOUL, "icon": "\u2728"},
		{"id": "power_50", "title": "半百战力", "desc": "综合战力达到50", "category": CAT_MILESTONE, "sub": SUB_SOUL, "icon": "\u2728"},
		{"id": "power_80", "title": "八十战力", "desc": "综合战力达到80", "category": CAT_MILESTONE, "sub": SUB_SOUL, "icon": "\u2728"},
		{"id": "power_100", "title": "满分战力", "desc": "综合战力达到100", "category": CAT_MILESTONE, "sub": SUB_SOUL, "icon": "\u2728"},
		{"id": "all_attrs_5", "title": "广纳棋魂", "desc": "拥有5张以上棋魂卡", "category": CAT_MILESTONE, "sub": SUB_SOUL, "icon": "\u2728"},
		{"id": "all_attrs_max", "title": "至善至美", "desc": "将一张棋魂卡升到满级", "category": CAT_MILESTONE, "sub": SUB_SOUL, "icon": "\ud83c\udfc6"},
	]


# ============================================================
# G. 经济 (8个)
# ============================================================
static func _economy_achievements():
	return [
		{"id": "gold_100", "title": "小有积蓄", "desc": "累计获得100银两", "category": CAT_MILESTONE, "sub": SUB_ECONOMY, "icon": "\u2728"},
		{"id": "gold_500", "title": "腰缠百贯", "desc": "累计获得500银两", "category": CAT_MILESTONE, "sub": SUB_ECONOMY, "icon": "\u2728"},
		{"id": "gold_1000", "title": "千金之富", "desc": "累计获得1000银两", "category": CAT_MILESTONE, "sub": SUB_ECONOMY, "icon": "\u2728"},
		{"id": "gold_5000", "title": "富可敌国", "desc": "累计获得5000银两", "category": CAT_MILESTONE, "sub": SUB_ECONOMY, "icon": "\u2728"},
		{"id": "gambling_win", "title": "赌棋获胜", "desc": "彩棋馆赢一局", "category": CAT_MILESTONE, "sub": SUB_ECONOMY, "icon": "\u2728"},
		{"id": "gambling_profit_100", "title": "百两赢家", "desc": "彩棋累计净赚100银两", "category": CAT_MILESTONE, "sub": SUB_ECONOMY, "icon": "\u2728"},
		{"id": "gambling_profit_500", "title": "赌神", "desc": "彩棋累计净赚500银两", "category": CAT_MILESTONE, "sub": SUB_ECONOMY, "icon": "\u2728"},
		{"id": "upgrade_first", "title": "首次升级", "desc": "第一次升级棋魂卡", "category": CAT_MILESTONE, "sub": SUB_ECONOMY, "icon": "\u2728"},
	]


# ============================================================
# H. 特殊 (8个)
# ============================================================
static func _special_achievements():
	return [
		{"id": "choose_fanxiping", "title": "灵动之风", "desc": "选择范西屏为师", "category": CAT_MILESTONE, "sub": SUB_SPECIAL, "icon": "\u2728"},
		{"id": "choose_shixiangxia", "title": "缜密之道", "desc": "选择施襄夏为师", "category": CAT_MILESTONE, "sub": SUB_SPECIAL, "icon": "\u2728"},
		{"id": "kangxi_yield", "title": "以退为进", "desc": "康熙关选择示弱并获胜", "category": CAT_MILESTONE, "sub": SUB_SPECIAL, "icon": "\u2728"},
		{"id": "kangxi_fight", "title": "当仁不让", "desc": "康熙关选择全力并获胜", "category": CAT_MILESTONE, "sub": SUB_SPECIAL, "icon": "\u2728"},
		{"id": "ren_pattern", "title": "以人为本", "desc": "御前大胜中完成人字", "category": CAT_MILESTONE, "sub": SUB_SPECIAL, "icon": "\u2728"},
		{"id": "yubi_govern", "title": "进谏治国", "desc": "御前大胜后选择进谏", "category": CAT_MILESTONE, "sub": SUB_SPECIAL, "icon": "\u2728"},
		{"id": "controlled_loss", "title": "大巧若拙", "desc": "成功让皇帝赢1-5目", "category": CAT_MILESTONE, "sub": SUB_SPECIAL, "icon": "\u2728"},
		{"id": "completionist", "title": "完美主义", "desc": "解锁99个其他成就", "category": CAT_MILESTONE, "sub": SUB_SPECIAL, "icon": "\ud83c\udfc6"},
	]
