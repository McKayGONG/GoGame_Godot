extends RefCounted

## 任务系统数据 — 40个任务，4个分类
## 任务自动解锁，条件满足时自动完成，发放银两奖励

const SUB_MAIN = "主线"
const SUB_TRAINING = "修行"
const SUB_BATTLE = "对弈"
const SUB_EXPLORE = "探索"

static var _cached = null

static func get_all_quests():
	if _cached != null:
		return _cached
	_cached = []
	_cached.append_array(_main_quests())
	_cached.append_array(_training_quests())
	_cached.append_array(_battle_quests())
	_cached.append_array(_explore_quests())
	return _cached


static func get_quest(id):
	for q in get_all_quests():
		if q["id"] == id:
			return q
	return null


static func get_subcategories():
	return [SUB_MAIN, SUB_TRAINING, SUB_BATTLE, SUB_EXPLORE]


static func get_quests_by_sub(sub):
	var result = []
	for q in get_all_quests():
		if q.get("sub", "") == sub:
			result.append(q)
	return result


# ============================================================
# 主线任务 (15个)
# ============================================================
static func _main_quests():
	return [
		{
			"id": "q_first_step", "title": "初入江湖",
			"desc": "完成第一章，击败过百龄",
			"icon": "🏁", "sub": SUB_MAIN, "reward_gold": 50,
			"check_type": "chapter_complete", "check_target": "ch1",
			"reward_fragments": [{"id": "frag_guobailing", "amount": 2}],
		},
		{
			"id": "q_disciple", "title": "拜师学棋",
			"desc": "击败徐星友，崭露头角",
			"icon": "📖", "sub": SUB_MAIN, "reward_gold": 80,
			"check_type": "chapter_complete", "check_target": "ch2",
			"reward_fragments": [{"id": "frag_xuxingyou", "amount": 2}],
		},
		{
			"id": "q_saint_puzzle", "title": "圣贤残局",
			"desc": "破解黄龙士残局",
			"icon": "🧩", "sub": SUB_MAIN, "reward_gold": 100,
			"check_type": "chapter_complete", "check_target": "ch2_boss",
		},
		{
			"id": "q_blood_tears", "title": "血泪之路",
			"desc": "完成血泪篇，在黄龙士让三子局中三战全胜",
			"icon": "🩸", "sub": SUB_MAIN, "reward_gold": 150,
			"check_type": "chapter_complete", "check_target": "ch2_danghu",
			"reward_fragments": [{"id": "frag_huanglongshi", "amount": 3}],
		},
		{
			"id": "q_frontier", "title": "塞外风云",
			"desc": "完成木兰围场，面对康熙帝的棋局",
			"icon": "🏔", "sub": SUB_MAIN, "reward_gold": 100,
			"check_type": "chapter_complete", "check_target": "ch2_kangxi",
		},
		{
			"id": "q_danghu_legend", "title": "当湖传说",
			"desc": "完成当湖十局，在棋坛留下传说",
			"icon": "🌊", "sub": SUB_MAIN, "reward_gold": 200,
			"check_type": "chapter_complete", "check_target": "ch3",
			"reward_fragments": [{"id": "frag_fanxiping", "amount": 2}, {"id": "frag_shixiangxia", "amount": 2}],
		},
		{
			"id": "q_imperial_game", "title": "御书房棋局",
			"desc": "完成乾隆御书房对弈",
			"icon": "🏛", "sub": SUB_MAIN, "reward_gold": 100,
			"check_type": "chapter_complete", "check_target": "ch3_qianlong",
		},
		{
			"id": "q_search_master", "title": "江湖寻踪",
			"desc": "寻访范西屏，完成江湖寻踪",
			"icon": "🔍", "sub": SUB_MAIN, "reward_gold": 120,
			"check_type": "chapter_complete", "check_target": "ch3_search",
		},
		{
			"id": "q_imperial_victory", "title": "御前大胜",
			"desc": "在御前展现棋艺，大获全胜",
			"icon": "👑", "sub": SUB_MAIN, "reward_gold": 150,
			"check_type": "chapter_complete", "check_target": "ch3_yubi",
		},
		{
			"id": "q_wheel_war", "title": "车轮大战",
			"desc": "完成中日车轮战，以一敌三",
			"icon": "🎡", "sub": SUB_MAIN, "reward_gold": 200,
			"check_type": "chapter_complete", "check_target": "ch3_japan_triple",
		},
		{
			"id": "q_china_vs_japan", "title": "中日对决",
			"desc": "完成中日对决终战",
			"icon": "⚔", "sub": SUB_MAIN, "reward_gold": 200,
			"check_type": "chapter_complete", "check_target": "ch3_japan",
			"reward_fragments": [{"id": "frag_dosaku", "amount": 3}],
		},
		{
			"id": "q_final_chapter", "title": "天地大同",
			"desc": "完成最终章，领悟棋之大道",
			"icon": "🌟", "sub": SUB_MAIN, "reward_gold": 300,
			"check_type": "chapter_complete", "check_target": "ch4",
		},
		{
			"id": "q_japan_complete", "title": "东瀛全胜",
			"desc": "击败所有日本棋圣",
			"icon": "🗾", "sub": SUB_MAIN, "reward_gold": 500,
			"check_type": "chapters_all",
			"check_target": ["jp1", "jp2", "jp3", "jp4", "jp5"],
			"reward_fragments": [{"id": "frag_shusaku", "amount": 3}, {"id": "frag_wuqingyuan", "amount": 2}],
		},
		{
			"id": "q_china_complete", "title": "中原全胜",
			"desc": "完成所有中原主线章节",
			"icon": "🏯", "sub": SUB_MAIN, "reward_gold": 500,
			"check_type": "chapters_all",
			"check_target": ["ch1", "ch2", "ch2_boss", "ch2_danghu", "ch2_kangxi",
				"ch3", "ch3_qianlong", "ch3_search", "ch3_yubi",
				"ch3_japan_triple", "ch3_japan", "ch4"],
		},
		{
			"id": "q_grand_master", "title": "棋道圆满",
			"desc": "完成全部主线与日本副本，棋道已至巅峰",
			"icon": "🏆", "sub": SUB_MAIN, "reward_gold": 1000,
			"check_type": "quest_all",
			"check_target": ["q_china_complete", "q_japan_complete"],
		},
	]


# ============================================================
# 修行任务 (8个)
# ============================================================
static func _training_quests():
	return [
		{
			"id": "q_tower_begin", "title": "初涉棋力塔",
			"desc": "在棋力塔中解答10道死活题",
			"icon": "📝", "sub": SUB_TRAINING, "reward_gold": 50,
			"check_type": "tsumego_gte", "check_target": 10,
		},
		{
			"id": "q_tower_50", "title": "小有所成",
			"desc": "在棋力塔中解答50道死活题",
			"icon": "📝", "sub": SUB_TRAINING, "reward_gold": 100,
			"check_type": "tsumego_gte", "check_target": 50,
			"reward_fragments": [{"id": "frag_hutietou", "amount": 2}],
		},
		{
			"id": "q_tower_100", "title": "百题大关",
			"desc": "在棋力塔中解答100道死活题",
			"icon": "📝", "sub": SUB_TRAINING, "reward_gold": 150,
			"check_type": "tsumego_gte", "check_target": 100,
			"reward_fragments": [{"id": "frag_chenglanru", "amount": 2}],
		},
		{
			"id": "q_tower_500", "title": "死活达人",
			"desc": "在棋力塔中解答500道死活题",
			"icon": "📝", "sub": SUB_TRAINING, "reward_gold": 300,
			"check_type": "tsumego_gte", "check_target": 500,
			"reward_fragments": [{"id": "frag_anyizhizhe", "amount": 3}],
		},
		{
			"id": "q_tower_1000", "title": "千题宗师",
			"desc": "在棋力塔中解答1000道死活题",
			"icon": "📝", "sub": SUB_TRAINING, "reward_gold": 500,
			"check_type": "tsumego_gte", "check_target": 1000,
		},
		{
			"id": "q_soul_awaken", "title": "棋魂初醒",
			"desc": "棋魂升到进阶(棋感3级)",
			"icon": "🌙", "sub": SUB_TRAINING, "reward_gold": 100,
			"check_type": "soul_level_gte", "check_target": 3,
		},
		{
			"id": "q_soul_master", "title": "棋魂大成",
			"desc": "棋魂升到高级(棋感6级)",
			"icon": "🌙", "sub": SUB_TRAINING, "reward_gold": 300,
			"check_type": "soul_level_gte", "check_target": 6,
		},
		{
			"id": "q_power_50", "title": "力量觉醒",
			"desc": "总战力达到50",
			"icon": "💪", "sub": SUB_TRAINING, "reward_gold": 200,
			"check_type": "power_gte", "check_target": 50,
		},
	]


# ============================================================
# 对弈任务 (9个)
# ============================================================
static func _battle_quests():
	return [
		{
			"id": "q_10_games", "title": "十战之后",
			"desc": "完成10局对弈",
			"icon": "⚔", "sub": SUB_BATTLE, "reward_gold": 80,
			"check_type": "stat_gte",
			"check_target": {"key": "total_games", "value": 10},
		},
		{
			"id": "q_50_games", "title": "百战老将",
			"desc": "完成50局对弈",
			"icon": "⚔", "sub": SUB_BATTLE, "reward_gold": 200,
			"check_type": "stat_gte",
			"check_target": {"key": "total_games", "value": 50},
		},
		{
			"id": "q_10_wins", "title": "十胜将军",
			"desc": "赢得10场对弈",
			"icon": "🏅", "sub": SUB_BATTLE, "reward_gold": 100,
			"check_type": "stat_gte",
			"check_target": {"key": "total_wins", "value": 10},
		},
		{
			"id": "q_30_wins", "title": "常胜不败",
			"desc": "赢得30场对弈",
			"icon": "🏅", "sub": SUB_BATTLE, "reward_gold": 200,
			"check_type": "stat_gte",
			"check_target": {"key": "total_wins", "value": 30},
			"reward_fragments": [{"id": "frag_liangweijin", "amount": 3}],
		},
		{
			"id": "q_streak_3", "title": "三连胜",
			"desc": "连续赢得3局对弈",
			"icon": "🔥", "sub": SUB_BATTLE, "reward_gold": 80,
			"check_type": "stat_gte",
			"check_target": {"key": "best_streak", "value": 3},
		},
		{
			"id": "q_streak_5", "title": "五连胜",
			"desc": "连续赢得5局对弈",
			"icon": "🔥", "sub": SUB_BATTLE, "reward_gold": 150,
			"check_type": "stat_gte",
			"check_target": {"key": "best_streak", "value": 5},
			"reward_fragments": [{"id": "frag_genanyinshuo", "amount": 2}],
		},
		{
			"id": "q_all_sizes", "title": "全能棋手",
			"desc": "在9路、13路、19路棋盘各赢一局",
			"icon": "🎯", "sub": SUB_BATTLE, "reward_gold": 100,
			"check_type": "win_all_sizes", "check_target": null,
		},
		{
			"id": "q_both_colors", "title": "黑白双修",
			"desc": "执黑和执白各赢一局",
			"icon": "⚫", "sub": SUB_BATTLE, "reward_gold": 80,
			"check_type": "win_both_colors", "check_target": null,
		},
		{
			"id": "q_first_gamble", "title": "初入赌场",
			"desc": "在扬州彩棋馆完成一局赌棋",
			"icon": "🎲", "sub": SUB_BATTLE, "reward_gold": 50,
			"check_type": "stat_gte",
			"check_target": {"key": "gambling_games", "value": 1},
		},
	]


# ============================================================
# 探索任务 (8个)
# ============================================================
static func _explore_quests():
	return [
		{
			"id": "q_save_5", "title": "棋谱收藏",
			"desc": "保存5局棋谱记录",
			"icon": "📜", "sub": SUB_EXPLORE, "reward_gold": 100,
			"check_type": "records_gte", "check_target": 5,
		},
		{
			"id": "q_save_20", "title": "棋谱大师",
			"desc": "保存20局棋谱记录",
			"icon": "📜", "sub": SUB_EXPLORE, "reward_gold": 200,
			"check_type": "records_gte", "check_target": 20,
		},
		{
			"id": "q_ach_20", "title": "成就猎人",
			"desc": "解锁20个成就",
			"icon": "🏆", "sub": SUB_EXPLORE, "reward_gold": 150,
			"check_type": "achievements_gte", "check_target": 20,
		},
		{
			"id": "q_ach_50", "title": "成就收集家",
			"desc": "解锁50个成就",
			"icon": "🏆", "sub": SUB_EXPLORE, "reward_gold": 300,
			"check_type": "achievements_gte", "check_target": 50,
		},
		{
			"id": "q_gold_500", "title": "小有积蓄",
			"desc": "累积获得500银两",
			"icon": "💰", "sub": SUB_EXPLORE, "reward_gold": 100,
			"check_type": "gold_earned_gte", "check_target": 500,
		},
		{
			"id": "q_gold_2000", "title": "腰缠万贯",
			"desc": "累积获得2000银两",
			"icon": "💰", "sub": SUB_EXPLORE, "reward_gold": 200,
			"check_type": "gold_earned_gte", "check_target": 2000,
		},
		{
			"id": "q_gamble_profit", "title": "赌神",
			"desc": "赌棋累积盈利达到500银两",
			"icon": "🎲", "sub": SUB_EXPLORE, "reward_gold": 300,
			"check_type": "gambling_profit_gte", "check_target": 500,
		},
		{
			"id": "q_unlock_japan", "title": "东渡扶桑",
			"desc": "解锁日本副本，踏上东渡之旅",
			"icon": "⛵", "sub": SUB_EXPLORE, "reward_gold": 200,
			"check_type": "chapter_complete", "check_target": "ch3_japan",
		},
	]
