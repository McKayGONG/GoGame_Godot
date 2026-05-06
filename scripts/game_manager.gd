extends Node

## 全局游戏状态管理（Autoload 单例）

const GoGameScript = preload("res://scripts/go_game.gd")
const StoryDataScript = preload("res://scripts/story_data.gd")
const ProblemDataScript = preload("res://scripts/problem_data.gd")
const AchievementDataScript = preload("res://scripts/achievement_data.gd")
const QuestDataScript = preload("res://scripts/quest_data.gd")
const ItemDataScript = preload("res://scripts/item_data.gd")
const CardDataScript = preload("res://scripts/card_data.gd")
const KataGoScript = preload("res://scripts/katago_engine.gd")
const UITheme = preload("res://scripts/ui_theme.gd")

# KataGo 预热引擎（对话期间提前启动）
var _preloaded_katago = null

# 当前对局的 GoGame 实例
var current_game = null

# 玩家颜色 (1=黑, 2=白)
var player_color = 1

# 对局结果
var last_result = {}

# NPC 名称
var current_npc = "过百龄"

# 游戏模式: "manual" = 手动对弈（默认，可求助棋魂或棋魂托管）
var game_mode = "manual"

# ---- 章节系统 ----
var current_chapter = ""
var chapter_data = null
var completed_chapters = []
var ch3_choice = ""  # "fanxiping" or "shixiangxia"

# ---- 当湖十局 ----
var danghu_game_index = 0        # 当前第几局 (0-9)
var danghu_completed_games = []  # 已完成的局号

# ---- 血泪篇 ----
var xuelei_game_index = 0
var xuelei_completed_games = []

# ---- 棋魂成长系统 ----
var skill_points = 0             # (旧版兼容，迁移用)
var solved_problems = []         # 已完成的题目 ID
var gold = 0                     # 金币
var soul_attrs = {"sense": 0, "calc": 0, "opening": 0, "fighting": 0, "endgame": 0, "creativity": 0}

# ---- 成就系统 ----
var unlocked_achievements = []
var _pending_notifications = []  # 通知队列(成就+任务共用)

# ---- 任务系统 ----
var completed_quests = []

# ---- 玩家名字 ----
var player_name = ""

# ---- 教学关 ----
var tutorial_completed = false

# ---- 剧情选择 ----
var kangxi_choice = ""   # "fight" or "yield"
var yubi_choice = ""      # "plead" / "chess" / "govern"
var ch4_board_size = "19"  # "9" / "13" / "19"
var gambling_tier = "tier1"  # 彩棋难度
var gambling_bet_multi = 1   # 赌注倍率 (1/2/3/5)

# ---- 棋力塔 ----
var tower_progress = {"tsumego_beginner": 0, "tsumego_intermediate": 0, "tsumego_advanced": 0, "tesuji": 0, "tesuji_encyclopedia": 0}
var soul_tower_progress = {"9": 0, "13": 0, "19": 0}  # 棋魂塔: 三塔各自进度
var player_uid = ""  # Firebase 排行榜唯一ID

# ---- 背包与装备 ----
var inventory = []
var card_equipment = {}  # {card_id: {"hat": "", "clothes": "", "fan": "", "accessory": ""}}

# ---- 棋魂卡 ----
var fragments = {}
var owned_cards = ["card_xiaoqitong"]
var active_card = "card_xiaoqitong"  # 同步为 default_battle_cards[0]
var default_battle_cards = ["card_xiaoqitong"]  # 默认出战阵容 (最多3张, 存档)
var battle_presets = [
	{"name": "阵容一", "cards": []},
	{"name": "阵容二", "cards": []},
	{"name": "阵容三", "cards": []},
]
var current_preset_idx = 0
var card_levels = {}  # card_id -> int (1~MAX_CARD_LEVEL)
var battle_cards = []            # 出战棋魂卡 (临时，不存档)
var _current_analysis_card = ""  # 当前分析使用的卡 (临时)
var spirit_essence = 0           # 精魄 (全局资源, 存档)
var auto_decompose = 0           # 0=关, 1=自动分解白色, 2=自动分解白色+绿色
var iron = 0                     # 铁块 (装备升级/分解用)
var equipment_levels = {}        # item_id -> int (1~MAX_EQUIP_LEVEL)

# ---- 全局难度 ----
var game_difficulty = "medium"   # "easy"/"medium"/"hard"/"master"

# ---- 御城碁锦标赛 ----
var oshirogo_round = -1          # -1=未开始, 0-3=当前轮次, 4=已夺冠
var oshirogo_results = []        # [[winner_slot, ...], ...]  每轮胜者slot索引
var oshirogo_best = -1           # 历史最佳轮次 (-1=从未参赛)
var oshirogo_wins = 0            # 历史夺冠次数
var oshirogo_active = false      # 当前是否在御城碁对局中(临时，不存档)
var oshirogo_level = 5           # 锦标赛NPC等级 (1-10)
var oshirogo_pool = "japan"      # "japan" / "all"
var oshirogo_first_completed = false  # 首次夺冠标志
var oshirogo_participants_data = []   # 运行时16人数据(存档)

# ---- 擂台战 ----
var arena_rank = 21              # 玩家当前排名 (21=最底, 1=最顶)
var arena_milestones = {}        # {"top15": true, "top10": true, ...}

# ---- 好友系统 (存档) ----
var friends_list = []       # [uid1, uid2, ...]
var friend_requests = []    # [uid1, uid2, ...]

# ---- 好友系统 (临时) ----
var friends_cache = {}      # {uid: {name, power, last_active}}
var _profile_heartbeat_t = 0.0
var _profile_synced = false

# ---- 好友约战 PvP (临时, 不存档) ----
var pvp_room_code = ""
var pvp_is_host = false
var pvp_opponent_name = ""
var pvp_main_time = 300
var pvp_active = false
var pvp_allow_qihun = true
var pvp_byo_time = 30
var pvp_byo_periods = 3
var pvp_show_taiji = true
var pvp_game_mode = "normal"
var pvp_color_choice = "nigiri"
var pvp_handicap = 0

# ---- 统计数据 ----
var stats = {
	"total_games": 0, "total_wins": 0, "total_losses": 0,
	"total_stones": 0, "total_captures": 0, "total_passes": 0,
	"total_resignations": 0, "total_tsumego": 0,
	"total_hints": 0, "total_autopilot": 0,
	"total_gold_earned": 0, "longest_game": 0,
	"biggest_capture": 0, "best_streak": 0,
	"consecutive_wins": 0, "gambling_games": 0,
	"gambling_profit": 0, "wins_as_black": 0,
	"wins_as_white": 0, "wins_9x9": 0,
	"wins_13x13": 0, "wins_19x19": 0,
}

const _DEFAULT_STATS = {
	"total_games": 0, "total_wins": 0, "total_losses": 0,
	"total_stones": 0, "total_captures": 0, "total_passes": 0,
	"total_resignations": 0, "total_tsumego": 0,
	"total_hints": 0, "total_autopilot": 0,
	"total_gold_earned": 0, "longest_game": 0,
	"biggest_capture": 0, "best_streak": 0,
	"consecutive_wins": 0, "gambling_games": 0,
	"gambling_profit": 0, "wins_as_black": 0,
	"wins_as_white": 0, "wins_9x9": 0,
	"wins_13x13": 0, "wins_19x19": 0,
}

# ---- 对话系统 ----
# intro.gd 从这里读取要显示的页面和结束后去哪
var dialogue_pages = []
var dialogue_next_scene = ""
var dialogue_choice_data = null  # intro.gd 末尾选择按钮数据
var dialogue_themes = []  # per-page 背景主题 (可选)

# ---- 存档 ----
var current_slot = 1
var max_slots = 3

# ---- 音效系统 ----
var _sfx_cache = {}  # name → AudioStreamWAV
var _sfx_players = []  # AudioStreamPlayer 池
var sfx_enabled = true
var sfx_volume = 0.0  # dB

# ---- BGM系统 ----
var _bgm_cache = {}  # name → AudioStreamWAV
var _bgm_player = null  # 当前BGM播放器
var _bgm_player2 = null  # 交叉淡入淡出用
var _current_bgm = ""
var bgm_enabled = true
var bgm_volume = -8.0  # dB (背景音乐比音效小)
var _bgm_fade_tween = null

# ---- 环境音系统 ----
var _ambient_cache = {}  # name → AudioStreamWAV
var _ambient_player = null
var _current_ambient = ""
var _ambient_fade_tween = null
var ambient_volume = -12.0  # dB (比BGM更安静)


func _ready():
	_setup_global_theme()
	_setup_audio()
	# 迁移旧存档（如果存在 save.cfg 则移到 slot 1）
	_migrate_old_save()
	# 读取上次使用的槽位
	var meta = ConfigFile.new()
	if meta.load("user://meta.cfg") == OK:
		current_slot = meta.get_value("meta", "last_slot", 1)
	load_progress()
	preload_katago()


func _process(delta):
	# 玩家资料心跳 (每60秒上传一次在线状态)
	_profile_heartbeat_t += delta
	if _profile_heartbeat_t >= 60.0:
		_profile_heartbeat_t = 0.0
		if player_uid != "":
			FirebaseClient.upload_profile(player_uid, player_name, get_soul_power())


func difficulty_to_npc_level():
	match game_difficulty:
		"easy": return 1
		"medium": return 5
		"hard": return 8
		"master": return 10
	return 5


func _apply_npc_card_difficulty(ch_data):
	# 如果章节NPC有对应卡牌，用全局难度等级计算NPC属性
	var npc_card_id = ch_data.get("npc_card_id", "")
	if npc_card_id == "":
		return
	var card = CardDataScript.get_card(npc_card_id)
	if not card:
		return
	var npc_lv = difficulty_to_npc_level()
	var attrs = CardDataScript.get_attrs_at_level(card, npc_lv)
	ch_data["npc_card_attrs"] = attrs
	ch_data["attrs"] = attrs  # 右侧能力面板显示


func start_chapter(chapter_id):
	current_chapter = chapter_id

	if chapter_id == "ch3":
		chapter_data = StoryDataScript.get_chapter_3(ch3_choice)
	else:
		chapter_data = StoryDataScript.get_chapter(chapter_id)

	if chapter_data == null:
		return

	# 应用全局难度 → NPC卡牌属性
	_apply_npc_card_difficulty(chapter_data)

	current_npc = chapter_data.get("npc_name", "???")

	# 玩家颜色
	var forced_color = chapter_data.get("player_color", 0)
	if forced_color > 0:
		player_color = forced_color
	else:
		player_color = 0  # 未定，由 go_board 猜先决定

	last_result = {}

	# 车轮战：场景自行管理3个game，不创建current_game
	if chapter_data.get("is_triple", false):
		game_mode = "manual"
		current_game = null
		return

	# 创建游戏并设置棋盘大小和贴目
	current_game = GoGameScript.new()
	var bs = chapter_data.get("board_size", 9)
	var k = chapter_data.get("komi", 5.5)
	current_game.reset(bs, k)

	# 残局模式：预置棋子
	if chapter_data.get("is_puzzle", false):
		var pd = chapter_data.get("puzzle_data", {})
		var stones = pd.get("stones", [])
		current_game.setup_position(stones)

	# 默认手动模式
	game_mode = "manual"
	apply_qihun_level()

	# 对话期间预热 KataGo（不阻塞，后台启动+NN推理）
	preload_katago(bs)


## 获取 KataGo 引擎路径（OpenCL GPU 优先，CPU Eigen 兜底）
func get_katago_paths():
	var base = ""
	if OS.has_feature("editor"):
		base = ProjectSettings.globalize_path("res://engines/katago/")
	else:
		base = OS.get_executable_path().get_base_dir() + "/engines/katago/"
	# GPU (OpenCL) 优先，CPU (Eigen) 兜底
	var gpu_exe = base + "katago_opencl.exe"
	var cpu_exe = base + "katago.exe"
	var exe_path = gpu_exe if FileAccess.file_exists(gpu_exe) else cpu_exe
	return {
		"exe": exe_path,
		"cfg": base + "gtp.cfg",
		"model": base + "default_model.bin.gz",
		"human_model": base + "b18c384nbt-humanv0.bin.gz",
	}


## 预热 KataGo 引擎（游戏启动时提前启动，棋盘场景直接复用）
func preload_katago(bs = 9):
	# 已有预热引擎且棋盘大小匹配，跳过
	if _preloaded_katago and _preloaded_katago.is_ready and _preloaded_katago.board_size == bs:
		return
	# 关闭旧的
	if _preloaded_katago and _preloaded_katago.is_ready:
		_preloaded_katago.stop_engine()
		_preloaded_katago = null

	var paths = get_katago_paths()
	if not FileAccess.file_exists(paths.exe) or not FileAccess.file_exists(paths.model):
		return

	var k = KataGoScript.new()
	k.board_size = bs
	if FileAccess.file_exists(paths.human_model):
		k.start_engine(paths.exe, paths.cfg, paths.model, paths.human_model)
	else:
		k.start_engine(paths.exe, paths.cfg, paths.model)
	_preloaded_katago = k


## 取走预热引擎（go_board 调用，取走后 GameManager 不再持有）
func take_preloaded_katago(bs):
	if _preloaded_katago and _preloaded_katago.is_ready and _preloaded_katago.board_size == bs:
		var k = _preloaded_katago
		_preloaded_katago = null
		return k
	# 棋盘大小不匹配，关掉旧的
	if _preloaded_katago:
		_preloaded_katago.stop_engine()
		_preloaded_katago = null
	return null


## 多局对弈模式：开始指定局（当湖十局 / 血泪篇 通用）
func start_danghu_game(index):
	if chapter_data == null:
		return

	# 根据章节设置进度变量
	if current_chapter == "ch2_danghu":
		xuelei_game_index = index
	else:
		danghu_game_index = index

	var games = chapter_data.get("danghu_games", [])
	if index < 0 or index >= games.size():
		print("Invalid danghu game index: ", index)
		return
	var g = games[index]

	# 创建棋局
	var bs = chapter_data.get("board_size", 19)
	var k = chapter_data.get("komi", 7.5)
	current_game = GoGameScript.new()
	current_game.reset(bs, k)

	# 预置棋子（座子 / 让子）— 优先用单局数据，回退到章节数据
	var setup = g.get("setup_stones", chapter_data.get("danghu_setup_stones", []))
	if setup.size() > 0:
		current_game.setup_position(setup)

	# 第一手方
	current_game.current_player = chapter_data.get("danghu_first_player", 2)

	# 回放前N手
	var color_swap = chapter_data.get("danghu_color_swap", false)
	var raw = g["moves"].slice(0, g["takeover_move"])
	var replay = []
	for m in raw:
		if color_swap:
			replay.append([m[0], m[1], 3 - m[2]])
		else:
			replay.append(m)
	current_game.replay_moves(replay)

	# 根据章节确定玩家颜色和对手
	if current_chapter == "ch2_danghu":
		# 血泪篇：玩家固定执黑（徐星友）
		player_color = 1
		current_npc = "黄龙士"
	else:
		# 当湖十局：根据选择确定颜色
		var fan_c = g.get("fan_color", 1)
		if ch3_choice == "fanxiping":
			player_color = fan_c
		else:
			player_color = 3 - fan_c
		current_npc = "施襄夏" if ch3_choice == "fanxiping" else "范西屏"

	game_mode = "manual"
	apply_qihun_level()
	last_result = {}


## 多局模式：完成当前局
func complete_danghu_game():
	var win_required = chapter_data.get("danghu_win_required", 10) if chapter_data else 10
	if current_chapter == "ch2_danghu":
		if not xuelei_completed_games.has(xuelei_game_index):
			xuelei_completed_games.append(xuelei_game_index)
		save_progress()
		return xuelei_completed_games.size() >= win_required
	else:
		if not danghu_completed_games.has(danghu_game_index):
			danghu_completed_games.append(danghu_game_index)
		save_progress()
		return danghu_completed_games.size() >= win_required


## 多局模式：获取下一局索引，-1 表示全部完成
func get_next_danghu_game():
	var total = chapter_data.get("danghu_total", 10) if chapter_data else 10
	var completed = xuelei_completed_games if current_chapter == "ch2_danghu" else danghu_completed_games
	for i in range(total):
		if not completed.has(i):
			return i
	return -1


## 获取当前局索引
func get_current_danghu_index():
	if current_chapter == "ch2_danghu":
		return xuelei_game_index
	return danghu_game_index


func complete_chapter(chapter_id):
	if not completed_chapters.has(chapter_id):
		completed_chapters.append(chapter_id)
	save_progress()
	check_quests()


func is_chapter_unlocked(chapter_id):
	if chapter_id == "ch3":
		return completed_chapters.has("ch2_kangxi")
	if chapter_id == "ch2_danghu":
		return completed_chapters.has("ch2")

	var ch = StoryDataScript.get_chapter(chapter_id)
	if ch == null:
		return false
	var req = ch.get("unlock_after", "")
	if req == "":
		return true
	return completed_chapters.has(req)


func is_chapter_completed(chapter_id):
	return completed_chapters.has(chapter_id)


# ---- 御城碁锦标赛 ----

func start_oshirogo_match(npc_data):
	oshirogo_active = true
	current_chapter = "jp_oshirogo"
	current_npc = npc_data["name"]
	chapter_data = {
		"id": "jp_oshirogo",
		"npc_name": npc_data["name"],
		"difficulty": npc_data.get("difficulty", ""),
		"power": npc_data.get("power", 50),
		"attrs": npc_data.get("attrs", {}),
		"board_size": 19,
		"komi": 7.5,
		"is_puzzle": false,
		"board_lines": npc_data.get("board_lines", []),
		"gold_reward": 0,
	}
	# 卡牌属性模式: NPC用动态AI(同主线)
	if npc_data.has("npc_card_attrs"):
		chapter_data["npc_card_attrs"] = npc_data["npc_card_attrs"]
	player_color = 0  # 猜先

func reset_oshirogo():
	oshirogo_round = -1
	oshirogo_results = []
	oshirogo_active = false
	save_progress()

func advance_oshirogo():
	oshirogo_round += 1
	if oshirogo_round > oshirogo_best:
		oshirogo_best = oshirogo_round
	if oshirogo_round >= 4:
		oshirogo_wins += 1
		if not oshirogo_first_completed:
			oshirogo_first_completed = true
			complete_chapter("jp_oshirogo")
	save_progress()

func eliminate_oshirogo():
	if oshirogo_round > oshirogo_best:
		oshirogo_best = oshirogo_round
	reset_oshirogo()


func _get_save_path(slot):
	return "user://save_%d.cfg" % slot


func save_progress():
	var cfg = ConfigFile.new()
	cfg.set_value("progress", "completed", completed_chapters)
	cfg.set_value("progress", "ch3_choice", ch3_choice)
	cfg.set_value("progress", "danghu_completed", danghu_completed_games)
	cfg.set_value("progress", "danghu_index", danghu_game_index)
	cfg.set_value("progress", "xuelei_completed", xuelei_completed_games)
	cfg.set_value("progress", "xuelei_index", xuelei_game_index)
	cfg.set_value("progress", "gold", gold)
	cfg.set_value("progress", "soul_attrs", soul_attrs)
	cfg.set_value("progress", "solved_problems", solved_problems)
	cfg.set_value("progress", "achievements", unlocked_achievements)
	cfg.set_value("progress", "tutorial_completed", tutorial_completed)
	cfg.set_value("progress", "player_name", player_name)
	cfg.set_value("progress", "kangxi_choice", kangxi_choice)
	cfg.set_value("progress", "yubi_choice", yubi_choice)
	cfg.set_value("progress", "ch4_board_size", ch4_board_size)
	cfg.set_value("progress", "tower_progress", tower_progress)
	cfg.set_value("progress", "soul_tower_progress", soul_tower_progress)
	cfg.set_value("progress", "stats", stats)
	cfg.set_value("progress", "completed_quests", completed_quests)
	cfg.set_value("progress", "inventory", inventory)
	cfg.set_value("progress", "card_equipment", card_equipment)
	cfg.set_value("progress", "fragments", fragments)
	cfg.set_value("progress", "owned_cards", owned_cards)
	cfg.set_value("progress", "active_card", active_card)
	cfg.set_value("progress", "default_battle_cards", default_battle_cards)
	cfg.set_value("progress", "battle_presets", battle_presets)
	cfg.set_value("progress", "current_preset_idx", current_preset_idx)
	cfg.set_value("progress", "card_levels", card_levels)
	cfg.set_value("progress", "spirit_essence", spirit_essence)
	cfg.set_value("progress", "auto_decompose", auto_decompose)
	cfg.set_value("progress", "iron", iron)
	cfg.set_value("progress", "equipment_levels", equipment_levels)
	cfg.set_value("progress", "game_difficulty", game_difficulty)
	cfg.set_value("progress", "oshirogo_round", oshirogo_round)
	cfg.set_value("progress", "oshirogo_results", oshirogo_results)
	cfg.set_value("progress", "oshirogo_best", oshirogo_best)
	cfg.set_value("progress", "oshirogo_wins", oshirogo_wins)
	cfg.set_value("progress", "oshirogo_level", oshirogo_level)
	cfg.set_value("progress", "oshirogo_pool", oshirogo_pool)
	cfg.set_value("progress", "oshirogo_first_completed", oshirogo_first_completed)
	cfg.set_value("progress", "oshirogo_participants_data", oshirogo_participants_data)
	cfg.set_value("progress", "player_uid", player_uid)
	cfg.set_value("progress", "arena_rank", arena_rank)
	cfg.set_value("progress", "arena_milestones", arena_milestones)
	cfg.set_value("progress", "friends_list", friends_list)
	cfg.set_value("progress", "friend_requests", friend_requests)
	cfg.save(_get_save_path(current_slot))
	# 记录当前使用的槽位
	var meta = ConfigFile.new()
	meta.set_value("meta", "last_slot", current_slot)
	meta.save("user://meta.cfg")


func load_progress():
	var path = _get_save_path(current_slot)
	var cfg = ConfigFile.new()
	if cfg.load(path) == OK:
		completed_chapters = cfg.get_value("progress", "completed", [])
		ch3_choice = cfg.get_value("progress", "ch3_choice", "")
		danghu_completed_games = cfg.get_value("progress", "danghu_completed", [])
		danghu_game_index = cfg.get_value("progress", "danghu_index", 0)
		xuelei_completed_games = cfg.get_value("progress", "xuelei_completed", [])
		xuelei_game_index = cfg.get_value("progress", "xuelei_index", 0)
		gold = cfg.get_value("progress", "gold", 0)
		soul_attrs = cfg.get_value("progress", "soul_attrs",
			{"sense": 0, "calc": 0, "opening": 0, "fighting": 0, "endgame": 0, "creativity": 0})
		solved_problems = cfg.get_value("progress", "solved_problems", [])
		unlocked_achievements = cfg.get_value("progress", "achievements", [])
		tutorial_completed = cfg.get_value("progress", "tutorial_completed", false)
		player_name = cfg.get_value("progress", "player_name", "")
		kangxi_choice = cfg.get_value("progress", "kangxi_choice", "")
		yubi_choice = cfg.get_value("progress", "yubi_choice", "")
		ch4_board_size = cfg.get_value("progress", "ch4_board_size", "19")
		tower_progress = cfg.get_value("progress", "tower_progress",
			{"tsumego_beginner": 0, "tsumego_intermediate": 0, "tsumego_advanced": 0, "tesuji": 0, "tesuji_encyclopedia": 0})
		var _stp = cfg.get_value("progress", "soul_tower_progress", {"9": 0, "13": 0, "19": 0})
		if typeof(_stp) == TYPE_INT:
			soul_tower_progress = {"9": mini(_stp, 300), "13": 0, "19": 0}
		else:
			soul_tower_progress = _stp
		var loaded_stats = cfg.get_value("progress", "stats", _DEFAULT_STATS.duplicate())
		# 确保新增字段有默认值
		for key in _DEFAULT_STATS:
			if not loaded_stats.has(key):
				loaded_stats[key] = _DEFAULT_STATS[key]
		stats = loaded_stats
		completed_quests = cfg.get_value("progress", "completed_quests", [])
		inventory = cfg.get_value("progress", "inventory", [])
		# 新装备系统: per-card equipment
		card_equipment = cfg.get_value("progress", "card_equipment", {})
		# 旧存档迁移: equipped → card_equipment
		var old_equipped = cfg.get_value("progress", "equipped", {})
		if card_equipment.is_empty() and not old_equipped.is_empty():
			for slot in ["hat", "clothes", "fan", "accessory"]:
				if not old_equipped.has(slot):
					old_equipped[slot] = ""
			card_equipment[active_card] = old_equipped
		fragments = cfg.get_value("progress", "fragments", {})
		owned_cards = cfg.get_value("progress", "owned_cards", ["card_xiaoqitong"])
		if not owned_cards.has("card_xiaoqitong"):
			owned_cards.insert(0, "card_xiaoqitong")
		# 出战阵容 (新存档有 default_battle_cards, 旧存档用 active_card 迁移)
		default_battle_cards = cfg.get_value("progress", "default_battle_cards", [])
		if default_battle_cards.is_empty():
			var old_active = cfg.get_value("progress", "active_card", "card_xiaoqitong")
			default_battle_cards = [old_active] if owned_cards.has(old_active) else ["card_xiaoqitong"]
		# 确保阵容中的卡仍拥有
		default_battle_cards = default_battle_cards.filter(func(cid): return owned_cards.has(cid))
		if default_battle_cards.is_empty():
			default_battle_cards = ["card_xiaoqitong"]
		_sync_active_card()
		# 预设阵容
		var saved_presets = cfg.get_value("progress", "battle_presets", [])
		if saved_presets.size() == 3:
			battle_presets = saved_presets
		else:
			# 旧存档: 三套预设都用当前阵容初始化
			battle_presets = [
				{"name": "阵容一", "cards": default_battle_cards.duplicate()},
				{"name": "阵容二", "cards": default_battle_cards.duplicate()},
				{"name": "阵容三", "cards": default_battle_cards.duplicate()},
			]
		# 旧存档迁移: 空预设用当前阵容填充
		for p in battle_presets:
			if p.get("cards", []).size() == 0 and default_battle_cards.size() > 0:
				p["cards"] = default_battle_cards.duplicate()
		# 过滤预设中不再拥有的卡
		for p in battle_presets:
			p["cards"] = p.get("cards", []).filter(func(cid): return owned_cards.has(cid))
		current_preset_idx = cfg.get_value("progress", "current_preset_idx", 0)
		if current_preset_idx < 0 or current_preset_idx >= 3:
			current_preset_idx = 0
		card_levels = cfg.get_value("progress", "card_levels", {})
		spirit_essence = cfg.get_value("progress", "spirit_essence", 0)
		auto_decompose = cfg.get_value("progress", "auto_decompose", 0)
		iron = cfg.get_value("progress", "iron", 0)
		equipment_levels = cfg.get_value("progress", "equipment_levels", {})
		game_difficulty = cfg.get_value("progress", "game_difficulty", "medium")
		player_uid = cfg.get_value("progress", "player_uid", "")
		if player_uid == "":
			player_uid = _generate_uid()
			save_progress()
		oshirogo_round = cfg.get_value("progress", "oshirogo_round", -1)
		oshirogo_results = cfg.get_value("progress", "oshirogo_results", [])
		oshirogo_best = cfg.get_value("progress", "oshirogo_best", -1)
		oshirogo_wins = cfg.get_value("progress", "oshirogo_wins", 0)
		oshirogo_level = cfg.get_value("progress", "oshirogo_level", 5)
		oshirogo_pool = cfg.get_value("progress", "oshirogo_pool", "japan")
		oshirogo_first_completed = cfg.get_value("progress", "oshirogo_first_completed", false)
		oshirogo_participants_data = cfg.get_value("progress", "oshirogo_participants_data", [])
		arena_rank = cfg.get_value("progress", "arena_rank", 21)
		arena_milestones = cfg.get_value("progress", "arena_milestones", {})
		friends_list = cfg.get_value("progress", "friends_list", [])
		friend_requests = cfg.get_value("progress", "friend_requests", [])
		# 旧存档迁移：skill_points → gold
		var old_sp = cfg.get_value("progress", "skill_points", 0)
		if old_sp > 0 and gold == 0:
			gold += old_sp * 20
			skill_points = 0
			save_progress()
		apply_qihun_level()
	else:
		_reset_progress()


func _reset_progress():
	completed_chapters = []
	ch3_choice = ""
	danghu_completed_games = []
	danghu_game_index = 0
	xuelei_completed_games = []
	xuelei_game_index = 0
	skill_points = 0
	gold = 0
	soul_attrs = {"sense": 0, "calc": 0, "opening": 0, "fighting": 0, "endgame": 0, "creativity": 0}
	solved_problems = []
	unlocked_achievements = []
	tutorial_completed = false
	player_name = ""
	kangxi_choice = ""
	yubi_choice = ""
	ch4_board_size = "19"
	tower_progress = {"tsumego_beginner": 0, "tsumego_intermediate": 0, "tsumego_advanced": 0, "tesuji": 0, "tesuji_encyclopedia": 0}
	soul_tower_progress = {"9": 0, "13": 0, "19": 0}
	player_uid = _generate_uid()
	stats = _DEFAULT_STATS.duplicate()
	completed_quests = []
	inventory = []
	card_equipment = {}
	fragments = {}
	owned_cards = []
	default_battle_cards = []
	battle_presets = [
		{"name": "阵容一", "cards": []},
		{"name": "阵容二", "cards": []},
		{"name": "阵容三", "cards": []},
	]
	current_preset_idx = 0
	active_card = ""
	card_levels = {}
	spirit_essence = 0
	auto_decompose = 0
	iron = 0
	equipment_levels = {}
	# game_difficulty 不在这里重置，在 new_game_slot 中由调用方设定
	oshirogo_round = -1
	oshirogo_results = []
	oshirogo_best = -1
	oshirogo_wins = 0
	oshirogo_active = false
	oshirogo_level = 5
	oshirogo_pool = "japan"
	oshirogo_first_completed = false
	oshirogo_participants_data = []
	arena_rank = 21
	arena_milestones = {}
	friends_list = []
	friend_requests = []
	friends_cache = {}


func set_save_slot(slot):
	current_slot = slot
	load_progress()


func new_game_slot(slot, p_name = ""):
	current_slot = slot
	_reset_progress()
	player_name = p_name
	save_progress()


func get_slot_info(slot):
	var path = _get_save_path(slot)
	var cfg = ConfigFile.new()
	if cfg.load(path) != OK:
		return null
	var info = {}
	info["completed"] = cfg.get_value("progress", "completed", [])
	info["ch3_choice"] = cfg.get_value("progress", "ch3_choice", "")
	info["danghu_completed"] = cfg.get_value("progress", "danghu_completed", [])
	info["danghu_index"] = cfg.get_value("progress", "danghu_index", 0)
	info["player_name"] = cfg.get_value("progress", "player_name", "")
	info["game_difficulty"] = cfg.get_value("progress", "game_difficulty", "medium")
	return info


func delete_save_slot(slot):
	var path = _get_save_path(slot)
	var global = ProjectSettings.globalize_path(path)
	var dir = DirAccess.open(global.get_base_dir())
	if dir:
		dir.remove(global.get_file())


func has_any_save():
	for i in range(1, max_slots + 1):
		if get_slot_info(i) != null:
			return true
	return false


func _migrate_old_save():
	var old_path = "user://save.cfg"
	var new_path = _get_save_path(1)
	var old_cfg = ConfigFile.new()
	if old_cfg.load(old_path) == OK:
		# 旧存档存在且 slot 1 不存在时，迁移
		var new_cfg = ConfigFile.new()
		if new_cfg.load(new_path) != OK:
			old_cfg.save(new_path)
		# 删除旧存档
		var global = ProjectSettings.globalize_path(old_path)
		var dir = DirAccess.open(global.get_base_dir())
		if dir:
			dir.remove(global.get_file())


func get_opponent_color():
	return 3 - player_color


## 棋感等级 → 数据映射
func _sense_to_data(sense_lv):
	var table = [
		{"profile": "preaz_15k", "threshold": 0.15, "power": 10, "name": "初学"},
		{"profile": "preaz_12k", "threshold": 0.14, "power": 15, "name": "入门"},
		{"profile": "preaz_10k", "threshold": 0.13, "power": 20, "name": "初级"},
		{"profile": "preaz_7k", "threshold": 0.12, "power": 28, "name": "进阶"},
		{"profile": "preaz_5k", "threshold": 0.11, "power": 35, "name": "中级"},
		{"profile": "preaz_3k", "threshold": 0.10, "power": 42, "name": "上级"},
		{"profile": "preaz_1k", "threshold": 0.09, "power": 50, "name": "高级"},
		{"profile": "preaz_1d", "threshold": 0.085, "power": 60, "name": "初段"},
		{"profile": "preaz_3d", "threshold": 0.08, "power": 70, "name": "高段"},
		{"profile": "preaz_5d", "threshold": 0.07, "power": 85, "name": "棋圣"},
		{"profile": "preaz_7d", "threshold": 0.06, "power": 100, "name": "棋仙"},
	]
	var idx = clampi(sense_lv, 0, 10)
	return table[idx]


## 获取当前棋魂等级信息（基于棋感属性）
func get_qihun_level():
	return _sense_to_data(soul_attrs["sense"])


## 获取指定卡的装备dict（自动初始化）
func _get_card_equip(card_id):
	if not card_equipment.has(card_id):
		card_equipment[card_id] = {"hat": "", "clothes": "", "fan": "", "accessory": ""}
	return card_equipment[card_id]

## 查找某装备在哪张卡上，未装备返回 ""
func get_item_equipped_card(item_id):
	for cid in card_equipment:
		var eq = card_equipment[cid]
		for slot in eq:
			if eq[slot] == item_id:
				return cid
	return ""

## 获取装备总战力加成
func get_equipment_power(card_id = ""):
	if card_id == "":
		card_id = active_card
	var eq = _get_card_equip(card_id)
	var total = 0
	for slot in eq:
		var item_id = eq[slot]
		if item_id != "":
			var item = ItemDataScript.get_item(item_id)
			if item:
				total += item["power_bonus"]
	return total

## 获取一张卡的总战力（卡牌战力+装备战力）
func get_card_total_power(card_id):
	var card = CardDataScript.get_card(card_id)
	if not card:
		return 0
	var lv = get_card_level(card_id)
	var card_pw = CardDataScript.get_level_power_bonus(card, lv)
	var equip_pw = get_equipment_power(card_id)
	return card_pw + equip_pw


# ============================================================
# 棋魂卡系统
# ============================================================

## 添加碎片
func add_fragment(frag_id, amount = 1):
	if not fragments.has(frag_id):
		fragments[frag_id] = 0
	fragments[frag_id] += amount
	var card = CardDataScript.get_card_by_fragment(frag_id)
	if card:
		var tier_name = CardDataScript.get_tier_name(card["tier"])
		_pending_notifications.append("获得碎片: %s x%d [%s]" % [card["name"], amount, tier_name])
	# 自动分解 (全部分解匹配稀有度的碎片)
	if auto_decompose > 0 and card:
		var should_decompose = false
		if auto_decompose >= 1 and card["tier"] == "white":
			should_decompose = true
		if auto_decompose >= 2 and card["tier"] == "green":
			should_decompose = true
		if should_decompose:
			var cur = fragments.get(frag_id, 0)
			if cur > 0:
				decompose_fragments(frag_id, cur)
	save_progress()


## 分解碎片 → 精魄
func decompose_fragments(frag_id, amt):
	var cur = fragments.get(frag_id, 0)
	if cur < amt or amt <= 0:
		return 0
	var card = CardDataScript.get_card_by_fragment(frag_id)
	if not card:
		return 0
	var value = CardDataScript.get_fragment_spirit_value(card["tier"])
	var gained = value * amt
	fragments[frag_id] = cur - amt
	if fragments[frag_id] <= 0:
		fragments.erase(frag_id)
	spirit_essence += gained
	save_progress()
	return gained


## 一键分解碎片 → 精魄, tiers=要分解的稀有度数组, 空=全部
func decompose_all_excess(tiers = []):
	var total_gained = 0
	for frag_id in fragments.keys():
		var cur = fragments[frag_id]
		if cur <= 0:
			continue
		var card = CardDataScript.get_card_by_fragment(frag_id)
		if not card:
			continue
		if tiers.size() > 0 and not tiers.has(card["tier"]):
			continue
		total_gained += decompose_fragments(frag_id, cur)
	return total_gained


## 分解卡牌 → 返还碎片 (合成10 + 各级升级碎片)
func decompose_card(card_id):
	if not owned_cards.has(card_id):
		return 0
	var card = CardDataScript.get_card(card_id)
	if not card:
		return 0
	# 计算返还碎片数: 合成10 + 累计升级碎片
	var clv = get_card_level(card_id)
	var refund = CardDataScript.FRAGMENTS_REQUIRED
	for i in range(clv - 1):
		refund += CardDataScript.UPGRADE_COSTS[i]
	# 移除卡牌
	owned_cards.erase(card_id)
	card_levels.erase(card_id)
	# 清理出战阵容
	if default_battle_cards.has(card_id):
		default_battle_cards.erase(card_id)
	# 刷新 active_card
	if active_card == card_id:
		if default_battle_cards.size() > 0:
			active_card = default_battle_cards[0]
		elif owned_cards.size() > 0:
			active_card = owned_cards[0]
		else:
			active_card = "card_xiaoqitong"
	# 清理装备 (卸下到背包，不删除)
	if card_equipment.has(card_id):
		card_equipment.erase(card_id)
	# 返还碎片
	var frag_id = card["fragment_id"]
	fragments[frag_id] = fragments.get(frag_id, 0) + refund
	save_progress()
	return refund


## 按自动分解设置清理已有碎片
func apply_auto_decompose():
	if auto_decompose <= 0:
		return 0
	var total_gained = 0
	for frag_id in fragments.keys():
		var cur = fragments[frag_id]
		if cur <= 0:
			continue
		var card = CardDataScript.get_card_by_fragment(frag_id)
		if not card:
			continue
		var should = false
		if auto_decompose >= 1 and card["tier"] == "white":
			should = true
		if auto_decompose >= 2 and card["tier"] == "green":
			should = true
		if not should:
			continue
		var excess = cur
		if excess > 0:
			total_gained += decompose_fragments(frag_id, excess)
	return total_gained


## 合成棋魂卡 (10碎片 → 1卡)
func synthesize_card(frag_id):
	var required = CardDataScript.FRAGMENTS_REQUIRED
	if fragments.get(frag_id, 0) < required:
		return false
	var card = CardDataScript.get_card_by_fragment(frag_id)
	if card == null or owned_cards.has(card["id"]):
		return false
	fragments[frag_id] -= required
	if fragments[frag_id] <= 0:
		fragments.erase(frag_id)
	owned_cards.append(card["id"])
	var tier_name = CardDataScript.get_tier_name(card["tier"])
	_pending_notifications.append("合成棋魂卡: %s %s [%s卡]" % [card["icon"], card["name"], tier_name])
	save_progress()
	check_quests()
	return true

## 一键合成所有可合成的卡
func synthesize_all():
	var count = 0
	var required = CardDataScript.FRAGMENTS_REQUIRED
	for frag_id in fragments.keys():
		if fragments.get(frag_id, 0) < required:
			continue
		var card = CardDataScript.get_card_by_fragment(frag_id)
		if card == null or owned_cards.has(card["id"]):
			continue
		fragments[frag_id] -= required
		if fragments[frag_id] <= 0:
			fragments.erase(frag_id)
		owned_cards.append(card["id"])
		var tier_name = CardDataScript.get_tier_name(card["tier"])
		_pending_notifications.append("合成棋魂卡: %s %s [%s卡]" % [card["icon"], card["name"], tier_name])
		count += 1
	if count > 0:
		save_progress()
		check_quests()
	return count

## 直接获得整张卡
func add_card(card_id):
	if owned_cards.has(card_id):
		return false
	owned_cards.append(card_id)
	var card = CardDataScript.get_card(card_id)
	if card:
		var tier_name = CardDataScript.get_tier_name(card["tier"])
		_pending_notifications.append("获得棋魂卡: %s %s [%s卡]" % [card["icon"], card["name"], tier_name])
	if owned_cards.size() >= 5:
		unlock_achievement("all_attrs_5")
	save_progress()
	check_quests()
	return true

## 切换出战阵容中的棋魂卡 (加入/移出)
func toggle_battle_card(card_id):
	if not owned_cards.has(card_id):
		return
	if default_battle_cards.has(card_id):
		default_battle_cards.erase(card_id)
	else:
		if default_battle_cards.size() >= 3:
			return
		default_battle_cards.append(card_id)
	_sync_active_card()
	save_progress()

func _sync_active_card():
	if default_battle_cards.size() > 0:
		active_card = default_battle_cards[0]
	else:
		active_card = "card_xiaoqitong"

## 切换到指定预设阵容
func apply_preset(idx):
	if idx < 0 or idx >= battle_presets.size():
		return
	current_preset_idx = idx
	var cards = battle_presets[idx].get("cards", [])
	default_battle_cards = cards.filter(func(cid): return owned_cards.has(cid))
	_sync_active_card()
	save_progress()

## 保存当前阵容到指定预设
func save_preset(idx, cards, preset_name = ""):
	if idx < 0 or idx >= battle_presets.size():
		return
	battle_presets[idx]["cards"] = cards.duplicate()
	if preset_name != "":
		battle_presets[idx]["name"] = preset_name
	save_progress()

## 获取当前装备卡的数据 (出战阵容第一张)
func get_active_card():
	return CardDataScript.get_card(active_card)

## 获取棋魂卡的提示/托管 profile
func get_card_profile():
	var card = get_active_card()
	if card:
		return card["profile"]
	return "preaz_15k"

## 获取棋魂卡等级
func get_card_level(card_id):
	return card_levels.get(card_id, 1)

## 获取装备等级
func get_equipment_level(item_id):
	return equipment_levels.get(item_id, 1)

## 升级装备 (消耗铁块)
func upgrade_equipment(item_id):
	if not inventory.has(item_id):
		return false
	var item = ItemDataScript.get_item(item_id)
	if item == null:
		return false
	var current_lv = get_equipment_level(item_id)
	var cost = ItemDataScript.get_equip_upgrade_cost(current_lv)
	if cost < 0:
		return false
	if iron < cost:
		return false
	iron -= cost
	equipment_levels[item_id] = current_lv + 1
	_pending_notifications.append({"type": "upgrade", "text": "%s 升级到 Lv%d" % [item["name"], current_lv + 1]})
	save_progress()
	return true

## 分解装备 (获得铁块)
func disassemble_equipment(item_id):
	if not inventory.has(item_id):
		return 0
	var item = ItemDataScript.get_item(item_id)
	if item == null:
		return 0
	var equip_lv = get_equipment_level(item_id)
	var gained = ItemDataScript.get_disassemble_iron(item["rarity"], equip_lv)
	# 如果已装备则先卸下
	var eq_card = get_item_equipped_card(item_id)
	if eq_card != "":
		_get_card_equip(eq_card)[item["type"]] = ""
	inventory.erase(item_id)
	equipment_levels.erase(item_id)
	iron += gained
	_pending_notifications.append({"type": "upgrade", "text": "分解 %s → %d铁块" % [item["name"], gained]})
	save_progress()
	return gained

## 获取棋魂卡的战力加成(含等级)
func get_card_power_bonus():
	var card = get_active_card()
	if card:
		var lv = get_card_level(card["id"])
		return CardDataScript.get_level_power_bonus(card, lv)
	return 0

## 升级棋魂卡
func upgrade_card(card_id):
	if not owned_cards.has(card_id):
		return false
	var card = CardDataScript.get_card(card_id)
	if card == null:
		return false
	var current_lv = get_card_level(card_id)
	var cost = CardDataScript.get_upgrade_cost(current_lv)
	if cost < 0:
		return false  # 已满级
	var spirit_cost = CardDataScript.get_spirit_cost(current_lv)
	if spirit_cost > 0 and spirit_essence < spirit_cost:
		return false
	var frag_id = card["fragment_id"]
	var frag_count = fragments.get(frag_id, 0)
	if frag_count < cost:
		return false
	fragments[frag_id] = frag_count - cost
	if spirit_cost > 0:
		spirit_essence -= spirit_cost
	card_levels[card_id] = current_lv + 1
	# 成就触发
	unlock_achievement("upgrade_first")
	var power = get_soul_power()
	if power >= 30: unlock_achievement("power_30")
	if power >= 50: unlock_achievement("power_50")
	if power >= 80: unlock_achievement("power_80")
	if power >= 100: unlock_achievement("power_100")
	if card_levels[card_id] >= CardDataScript.MAX_CARD_LEVEL:
		unlock_achievement("all_attrs_max")
	_pending_notifications.append({"type": "upgrade", "text": "%s 升级到 Lv%d" % [card["name"], card_levels[card_id]]})
	save_progress()
	check_quests()
	return true

## 抽卡 (单抽)
func do_gacha_single(pool_type = "card"):
	if gold < CardDataScript.GACHA_SINGLE_PRICE:
		return null
	gold -= CardDataScript.GACHA_SINGLE_PRICE
	var result = _roll_gacha(pool_type)
	save_progress()
	return result

## 抽卡 (十连)
func do_gacha_ten(pool_type = "card"):
	if gold < CardDataScript.GACHA_TEN_PRICE:
		return null
	gold -= CardDataScript.GACHA_TEN_PRICE
	var results = []
	for i in range(10):
		results.append(_roll_gacha(pool_type))
	save_progress()
	return results

## 内部抽卡逻辑
func _roll_gacha(pool_type = "card"):
	var pool
	if pool_type == "equip":
		pool = CardDataScript.build_gacha_equip_pool()
	else:
		pool = CardDataScript.build_gacha_card_pool()
	var total_weight = 0
	for entry in pool:
		total_weight += entry["weight"]
	var roll = randi() % total_weight
	var cumulative = 0
	for entry in pool:
		cumulative += entry["weight"]
		if roll < cumulative:
			if entry["type"] == "fragment":
				add_fragment(entry["id"])
				return {"type": "fragment", "id": entry["id"], "tier": entry["tier"]}
			elif entry["type"] == "card":
				if owned_cards.has(entry["id"]):
					var card = CardDataScript.get_card(entry["id"])
					if card:
						add_fragment(card["fragment_id"], 3)
						return {"type": "fragment_convert", "id": card["fragment_id"], "tier": entry["tier"], "amount": 3}
				else:
					add_card(entry["id"])
					return {"type": "card", "id": entry["id"], "tier": entry["tier"]}
			elif entry["type"] == "equipment":
				var item_id = entry["id"]
				if inventory.has(item_id):
					# 重复装备 → 转为铁块
					var item = ItemDataScript.get_item(item_id)
					var iron_gained = ItemDataScript.get_disassemble_iron(item["rarity"], 1) if item else 5
					iron += iron_gained
					return {"type": "iron", "amount": iron_gained, "from_duplicate": true}
				else:
					add_item(item_id)
					return {"type": "equipment", "id": item_id, "tier": entry["tier"]}
			elif entry["type"] == "iron":
				iron += entry["amount"]
				return {"type": "iron", "amount": entry["amount"]}
			break
	return {"type": "fragment", "id": "frag_jiebianqike", "tier": "white"}

## 商店购买碎片
func shop_buy_fragment(frag_id, price, amount = 1):
	var total_price = price * amount
	if gold < total_price:
		return false
	gold -= total_price
	add_fragment(frag_id, amount)
	save_progress()
	return true

## 商店购买装备
func shop_buy_equipment(item_id, price):
	if gold < price:
		return false
	if inventory.has(item_id):
		return false
	gold -= price
	add_item(item_id)
	save_progress()
	return true


## 添加物品到背包
func add_item(item_id):
	if not inventory.has(item_id):
		inventory.append(item_id)
		var item = ItemDataScript.get_item(item_id)
		if item:
			var rarity_name = ItemDataScript.get_rarity_name(item["rarity"])
			_pending_notifications.append("获得装备: %s %s [%s]" % [item["icon"], item["name"], rarity_name])
		save_progress()


## 装备物品到指定棋魂卡
func equip_item(item_id, card_id = ""):
	var item = ItemDataScript.get_item(item_id)
	if item == null:
		return false
	if not inventory.has(item_id):
		return false
	if card_id == "":
		card_id = active_card
	# 先从别的卡上卸下
	var old_card = get_item_equipped_card(item_id)
	if old_card != "":
		_get_card_equip(old_card)[item["type"]] = ""
	# 装到目标卡
	_get_card_equip(card_id)[item["type"]] = item_id
	save_progress()
	return true


## 从指定棋魂卡卸下装备
func unequip_item(slot, card_id = ""):
	if card_id == "":
		card_id = active_card
	var eq = _get_card_equip(card_id)
	if eq.has(slot):
		eq[slot] = ""
		save_progress()


## 一键装备：为指定卡选择每个槽位最强装备
func auto_equip_card(card_id):
	var slot_types = ["hat", "clothes", "fan", "accessory"]
	var ceq = _get_card_equip(card_id)
	for slot in slot_types:
		var best_id = ""
		var best_power = -1
		for item_id in inventory:
			var item = ItemDataScript.get_item(item_id)
			if not item or item["type"] != slot:
				continue
			# 跳过已被其他卡装备的物品
			var equipped_card = get_item_equipped_card(item_id)
			if equipped_card != "" and equipped_card != card_id:
				continue
			if item["power_bonus"] > best_power:
				best_power = item["power_bonus"]
				best_id = item_id
		if best_id != "" and ceq[slot] != best_id:
			ceq[slot] = best_id
	save_progress()


## 获取综合战力 = 出战卡全属性平均
func get_soul_power():
	var cards = default_battle_cards
	if cards.size() == 0:
		return 0
	var total = 0
	var count = 0
	for card_id in cards:
		var card = CardDataScript.get_card(card_id)
		if not card or not card.has("attrs"):
			continue
		var lv = get_card_level(card_id)
		var lv_attrs = CardDataScript.get_attrs_at_level(card, lv)
		var eq = _get_card_equip(card_id)
		for akey in CardDataScript.ATTR_KEYS:
			var bv = lv_attrs.get(akey, 50)
			var eb = 0
			for eslot in eq:
				var eid = eq[eslot]
				if eid != "":
					var eitem = ItemDataScript.get_item(eid)
					if eitem:
						var elv = get_equipment_level(eid)
						var ebonus = ItemDataScript.get_equipment_attr_bonus(eitem, elv)
						eb += ebonus.get(akey, 0)
			total += min(99, bv + eb)
			count += 1
	if count == 0:
		return 0
	return roundi(float(total) / count)


func get_arena_lineup_data():
	var lineup = []
	for card_id in default_battle_cards:
		var card = CardDataScript.get_card(card_id)
		if not card:
			continue
		var lv = get_card_level(card_id)
		var attrs = CardDataScript.get_attrs_at_level(card, lv)
		var eq = _get_card_equip(card_id)
		for eslot in eq:
			var eid = eq[eslot]
			if eid != "":
				var eitem = ItemDataScript.get_item(eid)
				if eitem:
					var elv = get_equipment_level(eid)
					var ebonus = ItemDataScript.get_equipment_attr_bonus(eitem, elv)
					for akey in ebonus:
						if attrs.has(akey):
							attrs[akey] = mini(99, attrs[akey] + ebonus[akey])
		lineup.append({
			"card_id": card_id,
			"card_name": card.get("name", ""),
			"card_icon": card.get("icon", ""),
			"card_tier": card.get("tier", "white"),
			"card_level": lv,
			"opening": attrs.get("opening", 0),
			"midgame": attrs.get("midgame", 0),
			"endgame": attrs.get("endgame", 0),
			"calc": attrs.get("calc", 0),
			"creativity": attrs.get("creativity", 0),
		})
	return lineup


func _generate_uid():
	var chars = "abcdefghijklmnopqrstuvwxyz0123456789"
	var uid = ""
	for i in range(16):
		uid += chars[randi() % chars.length()]
	return uid


func get_lineup_for_leaderboard():
	var lineup = []
	for cid in default_battle_cards:
		var card = CardDataScript.get_card(cid)
		if card:
			lineup.append({
				"card_id": cid, "card_name": card["name"],
				"card_icon": card["icon"], "card_tier": card["tier"],
				"card_level": get_card_level(cid),
			})
	return lineup


## 增加金币
func add_gold(amount):
	gold += amount
	if amount > 0:
		stats["total_gold_earned"] += amount
		if stats["total_gold_earned"] >= 100:
			unlock_achievement("gold_100")
		if stats["total_gold_earned"] >= 500:
			unlock_achievement("gold_500")
		if stats["total_gold_earned"] >= 1000:
			unlock_achievement("gold_1000")
		if stats["total_gold_earned"] >= 5000:
			unlock_achievement("gold_5000")
	save_progress()


## 完成一道题（给金币）
func solve_problem(problem_id, points):
	if not solved_problems.has(problem_id):
		solved_problems.append(problem_id)
		gold += points
		apply_qihun_level()
		save_progress()
		return true
	return false


func advance_tower(tower_key, floor_num, bonus_gold, bonus_sense):
	tower_progress[tower_key] = floor_num
	gold += bonus_gold
	if bonus_sense > 0:
		soul_attrs["sense"] = mini(soul_attrs["sense"] + bonus_sense, 10)
	apply_qihun_level()
	save_progress()


## 更新棋魂等级参数（每次进入对局前调用）
func apply_qihun_level():
	pass  # 棋魂等级由 get_qihun_level() 按需获取


## 计算出战卡的次数 (基于卡品质、等级、棋盘大小)
func get_card_charges(card_id, bs):
	var card = CardDataScript.get_card(card_id)
	if not card: return 0
	var lv = get_card_level(card_id)
	var base = CardDataScript.get_base_charges(card["tier"], bs)
	var per_lv = CardDataScript.get_charge_per_level(bs)
	return base + (lv - 1) * per_lv

## 计算对弈精魄奖励 (每张出战卡)
func get_battle_spirit_reward(bs, won):
	if won:
		if bs >= 19: return 8
		elif bs >= 13: return 5
		return 3
	else:
		if bs >= 19: return 3
		elif bs >= 13: return 2
		return 1

## 计算棋魂建议分析等待时长(由当前分析卡等级决定)
func get_analysis_duration(_move_count):
	var cid = _current_analysis_card if _current_analysis_card != "" else active_card
	var card_lv = card_levels.get(cid, 1)
	return 1.7 + card_lv * 0.3


## 计算棋魂建议候选手数量(由棋魂卡等级决定)
func get_analysis_candidates():
	var cid = _current_analysis_card if _current_analysis_card != "" else active_card
	var card_lv = card_levels.get(cid, 1)
	return 3 + card_lv


# 设置对话页面并跳转到对话场景
func show_dialogue(pages, next_scene, themes = []):
	dialogue_pages = pages
	dialogue_next_scene = next_scene
	dialogue_themes = themes
	dialogue_choice_data = null  # 清除旧选择数据，由调用方按需重新设置


## 保存棋谱（SGF 格式）
func save_game_record():
	if current_game == null:
		return ""

	var pn = player_name if player_name != "" else "玩家"
	var npc_name = current_npc
	var black_name = pn if player_color == 1 else npc_name
	var white_name = npc_name if player_color == 1 else pn

	# 结果文本
	var result_text = ""
	var winner = last_result.get("winner", 0)
	var reason = last_result.get("reason", "")
	if reason == "resign":
		result_text = "B+R" if winner == 1 else "W+R"
	elif reason == "score":
		var scores = last_result.get("scores", {})
		var rt = scores.get("result_text", "")
		if rt != "":
			result_text = rt
		else:
			var b = scores.get("black", 0.0)
			var w = scores.get("white", 0.0)
			if b > w:
				result_text = "B+%.1f" % (b - w)
			else:
				result_text = "W+%.1f" % (w - b)

	var sgf = current_game.export_sgf(black_name, white_name, result_text)

	# 保存到文件
	var dir = DirAccess.open("user://")
	if dir and not dir.dir_exists("records"):
		dir.make_dir("records")
	var ts = Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "_")
	var npc_tag = npc_name.replace(" ", "")
	var filename = "user://records/game_%s_%s.sgf" % [npc_tag, ts]
	var file = FileAccess.open(filename, FileAccess.WRITE)
	if file:
		file.store_string(sgf)
		file.close()
		return filename
	return ""


## 棋谱回放数据（供 replay_viewer 读取）
var replay_data = null  # {"board_size", "komi", "move_history", "setup_stones", "info"}
var replay_return_scene = ""  # 回放后返回的场景路径（空=默认行为）


## 加载 SGF 文件到 replay_data
func load_sgf_for_replay(filename):
	var path = "user://records/" + filename
	var file = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var sgf = file.get_as_text()
	file.close()
	replay_data = _parse_sgf(sgf)
	replay_data["filename"] = filename
	return replay_data != null


## 简易 SGF 解析
func _parse_sgf(sgf):
	var data = {
		"board_size": 19,
		"komi": 7.5,
		"move_history": [],
		"setup_stones": [],
		"info": {},
	}
	# 解析属性
	var re_prop = RegEx.new()
	re_prop.compile("(\\w+)\\[([^\\]]*)\\]")
	var matches = re_prop.search_all(sgf)
	for m in matches:
		var key = m.get_string(1)
		var val = m.get_string(2)
		match key:
			"SZ":
				data["board_size"] = int(val)
			"KM":
				data["komi"] = float(val)
			"PB":
				data["info"]["black"] = val
			"PW":
				data["info"]["white"] = val
			"RE":
				data["info"]["result"] = val
			"DT":
				data["info"]["date"] = val
			"B":
				if val == "":
					data["move_history"].append({"x": -1, "y": -1, "color": 1})
				else:
					var pos = _sgf_pos_to_coord(val, data["board_size"])
					if pos.x >= 0:
						data["move_history"].append({"x": pos.x, "y": pos.y, "color": 1})
			"W":
				if val == "":
					data["move_history"].append({"x": -1, "y": -1, "color": 2})
				else:
					var pos = _sgf_pos_to_coord(val, data["board_size"])
					if pos.x >= 0:
						data["move_history"].append({"x": pos.x, "y": pos.y, "color": 2})

	# 解析 AB/AW（支持连续坐标如 AB[aa][bb] 和多组 AB）
	var re_ab = RegEx.new()
	re_ab.compile("AB((?:\\[[a-z][a-z]\\])+)")
	var re_c = RegEx.new()
	re_c.compile("\\[([a-z][a-z])\\]")
	for ab_match in re_ab.search_all(sgf):
		var coords = ab_match.get_string(1)
		for cm in re_c.search_all(coords):
			var pos = _sgf_pos_to_coord(cm.get_string(1), data["board_size"])
			if pos.x >= 0:
				data["setup_stones"].append([pos.x, pos.y, 1])
	var re_aw = RegEx.new()
	re_aw.compile("AW((?:\\[[a-z][a-z]\\])+)")
	for aw_match in re_aw.search_all(sgf):
		var coords = aw_match.get_string(1)
		for cm in re_c.search_all(coords):
			var pos = _sgf_pos_to_coord(cm.get_string(1), data["board_size"])
			if pos.x >= 0:
				data["setup_stones"].append([pos.x, pos.y, 2])

	return data


func _sgf_pos_to_coord(s, sz):
	if s.length() < 2:
		return Vector2i(-1, -1)
	var a = "a".unicode_at(0)
	var col = s.unicode_at(0) - a
	var row = s.unicode_at(1) - a
	if col < 0 or col >= sz or row < 0 or row >= sz:
		return Vector2i(-1, -1)
	return Vector2i(row, col)


## 清除旧棋谱（不兼容旧格式）
func _clear_old_records():
	var dir = DirAccess.open("user://records")
	if dir == null:
		return
	dir.list_dir_begin()
	var fname = dir.get_next()
	while fname != "":
		if fname.ends_with(".sgf"):
			dir.remove(fname)
		fname = dir.get_next()
	dir.list_dir_end()


## 获取已保存的棋谱列表
func get_saved_records():
	var records = []
	var dir = DirAccess.open("user://records")
	if dir == null:
		return records
	dir.list_dir_begin()
	var fname = dir.get_next()
	while fname != "":
		if fname.ends_with(".sgf"):
			records.append(fname)
		fname = dir.get_next()
	dir.list_dir_end()
	records.sort()
	records.reverse()
	return records


## 解锁成就（返回 true 表示新解锁）
func unlock_achievement(id):
	if unlocked_achievements.has(id):
		return false
	unlocked_achievements.append(id)
	var ach = AchievementDataScript.get_achievement(id)
	if ach:
		_pending_notifications.append("成就: " + ach["title"])
	# completionist: 解锁99个后获得第100个
	if id != "completionist" and unlocked_achievements.size() >= 99:
		if not unlocked_achievements.has("completionist"):
			unlocked_achievements.append("completionist")
			var comp = AchievementDataScript.get_achievement("completionist")
			if comp:
				_pending_notifications.append("成就: " + comp["title"])
	save_progress()
	return true


## 检查是否已解锁
func has_achievement(id):
	return unlocked_achievements.has(id)


## 获取待显示的通知（从队列弹出一条）
func get_pending_notification():
	if _pending_notifications.size() == 0:
		return ""
	return _pending_notifications.pop_front()


# ============================================================
# 任务系统
# ============================================================

## 检查所有任务完成状态
func check_quests():
	var any_completed = false
	for q in QuestDataScript.get_all_quests():
		if completed_quests.has(q["id"]):
			continue
		if _check_quest_condition(q):
			_complete_quest(q)
			any_completed = true
	if any_completed:
		save_progress()


func _check_quest_condition(quest):
	var ct = quest["check_type"]
	var tgt = quest.get("check_target", null)
	match ct:
		"chapter_complete":
			return is_chapter_completed(tgt)
		"chapters_all":
			for ch_id in tgt:
				if not is_chapter_completed(ch_id):
					return false
			return true
		"stat_gte":
			return stats.get(tgt["key"], 0) >= tgt["value"]
		"quest_all":
			for qid in tgt:
				if not completed_quests.has(qid):
					return false
			return true
		"power_gte":
			return get_soul_power() >= tgt
		"soul_level_gte":
			return soul_attrs["sense"] >= tgt
		"tsumego_gte":
			return stats.get("total_tsumego", 0) >= tgt
		"gold_earned_gte":
			return stats.get("total_gold_earned", 0) >= tgt
		"achievements_gte":
			return unlocked_achievements.size() >= tgt
		"records_gte":
			return get_saved_records().size() >= tgt
		"win_all_sizes":
			return stats.get("wins_9x9", 0) > 0 and stats.get("wins_13x13", 0) > 0 and stats.get("wins_19x19", 0) > 0
		"win_both_colors":
			return stats.get("wins_as_black", 0) > 0 and stats.get("wins_as_white", 0) > 0
		"gambling_profit_gte":
			return stats.get("gambling_profit", 0) >= tgt
	return false


func _complete_quest(quest):
	completed_quests.append(quest["id"])
	var reward = quest.get("reward_gold", 0)
	if reward > 0:
		gold += reward
		stats["total_gold_earned"] += reward
	var frag_rewards = quest.get("reward_fragments", [])
	for fr in frag_rewards:
		add_fragment(fr["id"], fr.get("amount", 1))
	var frag_text = ""
	if frag_rewards.size() > 0:
		var frag_names = []
		for fr in frag_rewards:
			var card = CardDataScript.get_card_by_fragment(fr["id"])
			var fname = card["name"] if card else fr["id"]
			frag_names.append("%sx%d" % [fname, fr.get("amount", 1)])
		frag_text = " +" + ",".join(frag_names) + "碎片"
	_pending_notifications.append("任务完成: %s (+%d两%s)" % [quest["title"], reward, frag_text])


func _setup_global_theme():
	# 加载字体 (用 load() 兼容导出后的 .fontdata 重映射)
	var font_file = load("res://assets/fonts/LXGWWenKaiLite-Regular.ttf")

	var theme = Theme.new()

	# 全局默认字体
	theme.default_font = font_file
	theme.default_font_size = UITheme.FONT_BODY

	# 为每种控件类型显式设置字体（防止 CanvasLayer 等场景找不到 default_font）
	theme.set_font("font", "Label", font_file)
	theme.set_font("font", "Button", font_file)
	theme.set_font("font", "LineEdit", font_file)
	theme.set_font("font", "TextEdit", font_file)
	theme.set_font("normal_font", "RichTextLabel", font_file)
	theme.set_font("bold_font", "RichTextLabel", font_file)
	theme.set_font("italics_font", "RichTextLabel", font_file)
	theme.set_font("bold_italics_font", "RichTextLabel", font_file)
	theme.set_font("mono_font", "RichTextLabel", font_file)

	# Button 样式 — 使用 UITheme 统一样式
	theme.set_stylebox("normal", "Button", UITheme.make_button_style_normal())
	theme.set_stylebox("hover", "Button", UITheme.make_button_style_hover())
	theme.set_stylebox("pressed", "Button", UITheme.make_button_style_pressed())
	theme.set_stylebox("disabled", "Button", UITheme.make_button_style_disabled())
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())

	theme.set_font_size("font_size", "Button", UITheme.FONT_BODY)
	theme.set_color("font_color", "Button", UITheme.TEXT_INVERSE)
	theme.set_color("font_hover_color", "Button", Color(1, 1, 1))
	theme.set_color("font_pressed_color", "Button", UITheme.TEXT_INVERSE)
	theme.set_color("font_disabled_color", "Button", UITheme.TEXT_SECONDARY)

	# Label 样式
	theme.set_font_size("font_size", "Label", UITheme.FONT_BODY)
	theme.set_color("font_color", "Label", UITheme.TEXT_PRIMARY)

	# LineEdit 样式
	theme.set_stylebox("normal", "LineEdit", UITheme.make_input_style())
	theme.set_font_size("font_size", "LineEdit", UITheme.FONT_BODY)

	# PanelContainer 样式
	theme.set_stylebox("panel", "PanelContainer", UITheme.make_panel_style())

	# 应用为全局主题
	ThemeDB.fallback_font = font_file
	get_tree().root.theme = theme


# ============================================================
# 音效系统
# ============================================================

func _setup_audio():
	# 创建 AudioStreamPlayer 池 (4个，允许同时播放多个音效)
	for i in range(4):
		var p = AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_sfx_players.append(p)

	# BGM播放器 (2个，用于交叉淡入淡出)
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = "Master"
	_bgm_player.volume_db = bgm_volume
	add_child(_bgm_player)
	_bgm_player2 = AudioStreamPlayer.new()
	_bgm_player2.bus = "Master"
	_bgm_player2.volume_db = -80.0
	add_child(_bgm_player2)

	# 预加载所有音效
	var sounds = [
		"stone_place", "stone_capture", "timer_tick", "timer_urgent",
		"victory", "defeat", "button_click", "pass_move",
	]
	for sname in sounds:
		var path = "res://assets/audio/%s.wav" % sname
		var f = FileAccess.open(path, FileAccess.READ)
		if f:
			var bytes = f.get_buffer(f.get_length())
			f.close()
			var stream = _load_wav(bytes)
			if stream:
				_sfx_cache[sname] = stream

	# 预加载BGM
	var bgms = ["bgm_menu", "bgm_game", "bgm_tense"]
	for bname in bgms:
		var path = "res://assets/audio/%s.wav" % bname
		var f = FileAccess.open(path, FileAccess.READ)
		if f:
			var bytes = f.get_buffer(f.get_length())
			f.close()
			var stream = _load_wav(bytes)
			if stream:
				stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
				stream.loop_end = stream.data.size() / 2  # 16bit mono
				_bgm_cache[bname] = stream

	# 环境音播放器
	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.bus = "Master"
	_ambient_player.volume_db = -80.0
	add_child(_ambient_player)

	# 预加载环境音
	var ambients = ["ambient_wind", "ambient_rain", "ambient_waves"]
	for aname in ambients:
		var path = "res://assets/audio/%s.wav" % aname
		var f = FileAccess.open(path, FileAccess.READ)
		if f:
			var bytes = f.get_buffer(f.get_length())
			f.close()
			var stream = _load_wav(bytes)
			if stream:
				stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
				stream.loop_end = stream.data.size() / 2  # 16bit mono
				_ambient_cache[aname] = stream

	# 自动为所有 Button 添加点击音效
	get_tree().node_added.connect(_on_node_added)


func _load_wav(bytes):
	"""手动解析WAV字节 → AudioStreamWAV"""
	if bytes.size() < 44:
		return null
	# 读取WAV头
	var num_channels = bytes.decode_u16(22)
	var sample_rate = bytes.decode_u32(24)
	var bits_per_sample = bytes.decode_u16(34)
	# 找data块
	var data_offset = 44
	var data_size = bytes.decode_u32(40)
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS if bits_per_sample == 16 else AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = sample_rate
	stream.stereo = num_channels == 2
	stream.data = bytes.slice(data_offset, data_offset + data_size)
	return stream


## 播放音效
func play_sfx(sound_name):
	if not sfx_enabled:
		return
	var stream = _sfx_cache.get(sound_name, null)
	if stream == null:
		return
	# 找一个空闲的player
	for p in _sfx_players:
		if not p.playing:
			p.stream = stream
			p.volume_db = sfx_volume
			p.play()
			return
	# 全部在用，用第一个覆盖
	_sfx_players[0].stream = stream
	_sfx_players[0].volume_db = sfx_volume
	_sfx_players[0].play()


func _on_node_added(node):
	if node is Button:
		node.pressed.connect(_on_any_button_click)


func _on_any_button_click():
	play_sfx("button_click")


## 播放BGM（带交叉淡入淡出）
func play_bgm(bgm_name):
	if not bgm_enabled:
		return
	if bgm_name == _current_bgm and _bgm_player.playing:
		return
	var stream = _bgm_cache.get(bgm_name, null)
	if stream == null:
		return

	_current_bgm = bgm_name

	# 停掉旧的fade tween
	if _bgm_fade_tween:
		_bgm_fade_tween.kill()

	if _bgm_player.playing:
		# 交叉淡入淡出: 旧曲淡出，新曲淡入
		# 交换player角色
		var tmp = _bgm_player
		_bgm_player = _bgm_player2
		_bgm_player2 = tmp

		_bgm_player.stream = stream
		_bgm_player.volume_db = -40.0
		_bgm_player.play()

		_bgm_fade_tween = create_tween().set_parallel(true)
		_bgm_fade_tween.tween_property(_bgm_player, "volume_db", bgm_volume, 2.0)
		_bgm_fade_tween.tween_property(_bgm_player2, "volume_db", -40.0, 2.0)
		_bgm_fade_tween.chain().tween_callback(_bgm_player2.stop)
	else:
		# 直接淡入
		_bgm_player.stream = stream
		_bgm_player.volume_db = -40.0
		_bgm_player.play()
		_bgm_fade_tween = create_tween()
		_bgm_fade_tween.tween_property(_bgm_player, "volume_db", bgm_volume, 2.0)


## 停止BGM（淡出）
func stop_bgm():
	_current_bgm = ""
	if _bgm_fade_tween:
		_bgm_fade_tween.kill()
	if _bgm_player.playing:
		_bgm_fade_tween = create_tween()
		_bgm_fade_tween.tween_property(_bgm_player, "volume_db", -40.0, 1.5)
		_bgm_fade_tween.chain().tween_callback(_bgm_player.stop)
	if _bgm_player2.playing:
		_bgm_player2.stop()


## 播放环境音（带淡入）
func play_ambient(ambient_name):
	if ambient_name == _current_ambient and _ambient_player.playing:
		return
	var stream = _ambient_cache.get(ambient_name, null)
	if stream == null:
		return
	_current_ambient = ambient_name
	if _ambient_fade_tween:
		_ambient_fade_tween.kill()
	_ambient_player.stream = stream
	_ambient_player.volume_db = -40.0
	_ambient_player.play()
	_ambient_fade_tween = create_tween()
	_ambient_fade_tween.tween_property(_ambient_player, "volume_db", ambient_volume, 2.0)


## 停止环境音（淡出）
func stop_ambient():
	_current_ambient = ""
	if _ambient_fade_tween:
		_ambient_fade_tween.kill()
	if _ambient_player and _ambient_player.playing:
		_ambient_fade_tween = create_tween()
		_ambient_fade_tween.tween_property(_ambient_player, "volume_db", -40.0, 1.5)
		_ambient_fade_tween.chain().tween_callback(_ambient_player.stop)
