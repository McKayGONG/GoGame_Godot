extends Node2D

## 围棋棋盘场景 — 绘制棋盘 + 处理落子 + AI 对弈
## 支持 9/13/19 路棋盘、求助棋魂、棋魂托管、残局模式

signal game_ended(winner, reason, scores)

const GoGameScript = preload("res://scripts/go_game.gd")
const KataGoScript = preload("res://scripts/katago_engine.gd")
const ProblemDataScript = preload("res://scripts/problem_data.gd")
const CardDataScript = preload("res://scripts/card_data.gd")
const ItemDataScript = preload("res://scripts/item_data.gd")
const CardSelectPopup = preload("res://scenes/ui/card_select_popup.gd")
const UITheme = preload("res://scripts/ui_theme.gd")

# profile→能力值映射(与katago_engine 20档对齐, 取每档中间值)
var PROFILE_POWER = {
	"preaz_20k": 2, "preaz_18k": 7, "preaz_16k": 12, "preaz_14k": 17,
	"preaz_12k": 22, "preaz_10k": 27, "preaz_8k": 32, "preaz_6k": 37,
	"preaz_5k": 42, "preaz_4k": 47, "preaz_3k": 52, "preaz_2k": 57,
	"preaz_1k": 62, "preaz_1d": 67, "preaz_2d": 72, "preaz_3d": 77,
	"preaz_5d": 82, "preaz_6d": 87, "preaz_7d": 92, "preaz_9d": 97,
	"preaz_15k": 12, "preaz_7k": 32, "preaz_9k": 27,
}

# 棋盘参数（根据 board_size 动态计算）
var board_size = 9
var cell_size = 60
var stone_radius = 26.0
var margin = 40
const STAR_RADIUS = 4.0

# 棋盘颜色
const COLOR_BOARD = Color(0.87, 0.72, 0.47)
const COLOR_LINE = Color(0.15, 0.12, 0.08)
const COLOR_BLACK = Color(0.08, 0.08, 0.08)
const COLOR_WHITE = Color(0.95, 0.95, 0.92)
const COLOR_HOVER = Color(0.5, 0.5, 0.5, 0.4)
const COLOR_LAST_MOVE = Color(0.85, 0.2, 0.2)
const COLOR_CANDIDATE = Color(0.4, 0.6, 0.9, 0.55)
const COLOR_PUZZLE_CORRECT = Color(0.2, 0.9, 0.3, 0.7)

var game = null
var katago = null
var player_color = 1
var ai_thinking = false
var hover_pos = Vector2i(-1, -1)

# 棋魂辅助（求助建议 + 托管代下）
var autopilot = false
var showing_hint = false
var hint_moves = []
var winrate_history = []
var _silent_analysis_color = 0  # 记录静默分析时用的颜色，用于结果转换
var _analysis_timer = null

# 出战棋魂卡系统
var battle_cards = []
var battle_charges = {}
var _card_buttons = []
var _card_select_canvas = null
var _current_hint_card = ""

# 残局模式
var is_puzzle = false
var puzzle_answer = Vector2i(-1, -1)
var puzzle_solved = false

# 当湖十局模式
var is_danghu = false
var danghu_game_title = ""

# 模仿棋模式 (Ch4 致敬吴清源)
var is_mirror = false
var mirror_moves_remaining = 0

# 太极胜率图
var show_taiji = true

# 倍速
var game_speed = 1.0
var _ai_think_start = 0  # generate_move 发出时的时间戳 (msec)

# 回合控制
var _turn_notice = null          # 回合提示Label
var _silent_analysis = false     # 静默分析（只更新胜率）

# 开局台词
var _board_dialogue_panel = null
var _board_dialogue_active = false

# 控分模式 (和棋挑战)
var is_controlled_loss = false
var max_point_diff = 5.0
var mood_label = null
var _mood_move_counter = 0

# "人"字占点模式 (ch3_yubi)
var is_ren_pattern = false
var ren_target_points = []
var ren_required = 7

# 彩棋赌棋模式 (ch_gambling)
var is_gambling = false
var gambling_config = {}
var gambling_balance = 0
var gambling_player_captures = 0
var gambling_opponent_captures = 0

# 好友约战 PvP 模式
var is_pvp = false
var pvp_room_code = ""
var pvp_is_host = false
var pvp_moves_string = ""
var _pvp_applied_count = 0
var _pvp_listener = null
var _pvp_poll_timer = 0.0  # fallback polling (SSE断线时使用)
var _pvp_sse_active = false
var _pvp_waiting_opponent = false
var _pvp_uploading = false
var _pvp_seq = 0
var _pvp_game_ending = false
var _pvp_heartbeat_timer = 0.0
var _pvp_nigiri_waiting = false  # host等待guest猜先
var _pvp_nigiri_overlay = null
# PvP 计时器
var pvp_my_main = 300.0
var pvp_my_in_byo = false
var pvp_my_byo = 30.0
var pvp_my_byo_n = 3
var pvp_opp_main = 300.0
var pvp_opp_in_byo = false
var pvp_opp_byo = 30.0
var pvp_opp_byo_n = 3
var _pvp_byo_time = 30.0  # 每次读秒秒数
var _pvp_tick_played = false  # 读秒音效去重

# 章节数据
var chapter_data = null

# 星位坐标
var star_points = []

# Right panel Labels (in $UI CanvasLayer, screen-space)
var _rx = 760  # 右侧面板 x 坐标 (Node2D local coords, 用于按钮定位)
var _lbl_npc = null
var _lbl_color = null
var _lbl_danghu = null
var _lbl_info = null
var _lbl_move = null
var _lbl_capture = null
var _lbl_mode = null
var _lbl_stats = null
var _power_comp = null
var _pvp_timer_box = null
var _lbl_pvp_my_name = null
var _lbl_pvp_my_time = null
var _lbl_pvp_opp_name = null
var _lbl_pvp_opp_time = null
var _lbl_pvp_room = null

# 按钮引用 (Node2D 子节点, 非 CanvasLayer)
var pass_btn = null
var resign_btn = null
var autopilot_btn = null
var hint_btn = null
var _score_btn = null
var _speed_btn = null
var _back_btn = null
var _win_btn = null


func _ready():
	GameManager.play_bgm("bgm_game")

	# 全屏深色背景
	var bg = ColorRect.new()
	bg.position = Vector2(-20, -20)
	bg.size = Vector2(1300, 740)
	bg.color = UITheme.BG_XUAN
	bg.z_index = -1
	add_child(bg)


	chapter_data = GameManager.chapter_data
	game = GameManager.current_game
	player_color = GameManager.player_color
	autopilot = false

	if game == null:
		game = GoGameScript.new()

	# 从章节或游戏读取棋盘大小
	board_size = game.board_size

	# Ch4: 玩家选择的棋盘大小
	if chapter_data and chapter_data.get("board_size_choice", false):
		var bs = int(GameManager.ch4_board_size)
		if bs in [9, 13, 19]:
			board_size = bs
			game.reset(bs, game.komi)

	_calc_board_layout()
	_calc_star_points()

	# 残局模式
	if chapter_data and chapter_data.get("is_puzzle", false):
		is_puzzle = true
		var pd = chapter_data.get("puzzle_data", {})
		var ans = pd.get("answer", [-1, -1])
		puzzle_answer = Vector2i(ans[0], ans[1])
		# 残局模式：固定黑先
		player_color = 1
		GameManager.player_color = 1

	# 当湖十局模式
	if chapter_data and chapter_data.get("is_danghu", false):
		is_danghu = true
		var games = chapter_data.get("danghu_games", [])
		var gi = GameManager.get_current_danghu_index()
		if gi >= 0 and gi < games.size():
			danghu_game_title = games[gi].get("title", "当湖十局 · 第%d局" % (gi + 1))

	# Ch4 模仿棋模式：前几手玩家手动下，对手镜像模仿
	if chapter_data and chapter_data.get("is_mirror", false):
		is_mirror = true
		mirror_moves_remaining = randi_range(5, 8)

	# 控分模式（和棋挑战）
	if chapter_data and chapter_data.get("victory_condition", "") == "controlled_loss":
		is_controlled_loss = true
		max_point_diff = chapter_data.get("max_point_diff", 5.0)

	# "人"字占点模式
	if chapter_data and chapter_data.get("victory_condition", "") == "ren_pattern":
		is_ren_pattern = true
		var pts = chapter_data.get("ren_target_points", [])
		for p in pts:
			ren_target_points.append(Vector2i(p[0], p[1]))
		ren_required = chapter_data.get("ren_required", 7)

	# 彩棋赌棋模式
	if chapter_data and chapter_data.get("victory_condition", "") == "gambling":
		is_gambling = true
		var tier_key = GameManager.gambling_tier
		if tier_key == null or tier_key == "":
			tier_key = "tier1"
		var tiers = chapter_data.get("gambling_tiers", {})
		gambling_config = tiers.get(tier_key, tiers.get("tier1", {})).duplicate()
		# 应用赌注倍率
		var bet_multi = GameManager.gambling_bet_multi
		if bet_multi > 1:
			gambling_config["capture_earn"] = gambling_config.get("capture_earn", 1) * bet_multi
			gambling_config["capture_lose"] = gambling_config.get("capture_lose", 1) * bet_multi
			gambling_config["win_bonus"] = gambling_config.get("win_bonus", 0) * bet_multi
			gambling_config["lose_penalty"] = gambling_config.get("lose_penalty", 0) * bet_multi
		# 覆盖棋盘参数
		var gc_bs = gambling_config.get("board_size", 9)
		if gc_bs != board_size:
			board_size = gc_bs
			game.reset(gc_bs, gambling_config.get("komi", 5.5))
			_calc_board_layout()
			_calc_star_points()
		# 覆盖NPC名和难度
		GameManager.current_npc = gambling_config.get("npc_name", "胡铁头")
		chapter_data["difficulty"] = gambling_config.get("difficulty", "preaz_15k")
		# 让子
		var handicap = gambling_config.get("handicap_stones", [])
		if handicap.size() > 0:
			game.setup_position(handicap)
			player_color = 1
			GameManager.player_color = 1

	# PvP 模式检测
	if chapter_data and chapter_data.get("is_pvp", false):
		is_pvp = true
		pvp_room_code = GameManager.pvp_room_code
		pvp_is_host = GameManager.pvp_is_host
		var mt = GameManager.pvp_main_time
		pvp_my_main = float(mt)
		pvp_opp_main = float(mt)
		# 读取新PvP设置
		_pvp_byo_time = float(GameManager.pvp_byo_time)
		pvp_my_byo = _pvp_byo_time
		pvp_opp_byo = _pvp_byo_time
		pvp_my_byo_n = GameManager.pvp_byo_periods
		pvp_opp_byo_n = GameManager.pvp_byo_periods
		show_taiji = GameManager.pvp_show_taiji
		# 让子
		var pvp_hc = chapter_data.get("handicap", 0)
		if pvp_hc > 0:
			var hc_stones = _get_standard_handicap(board_size, pvp_hc)
			if hc_stones.size() > 0:
				game.setup_position(hc_stones)
				player_color = GameManager.player_color

	# 判断是否需要选卡弹窗（特殊模式跳过）
	var pvp_no_qihun = is_pvp and not chapter_data.get("allow_qihun", true)
	var skip_card_select = (
		is_puzzle or
		is_controlled_loss or
		is_ren_pattern or
		pvp_no_qihun or
		GameManager.owned_cards.size() <= 1
	)
	if not skip_card_select:
		_show_card_select()
		return

	# 跳过选卡时，用默认阵容
	GameManager.battle_cards = GameManager.default_battle_cards.duplicate()
	_finish_ready()


func _finish_ready():
	# ---- 右侧面板 UI (Labels in $UI CanvasLayer) ----
	_build_right_panel_ui()
	# ---- 创建右侧面板按钮 (Node2D 子节点, 非 CanvasLayer) ----
	_create_right_panel_buttons()

	# NPC + 双方数值对比
	var npc_name = GameManager.current_npc
	var npc_power_text = ""
	if is_pvp:
		_lbl_npc.text = "好友约战 vs %s" % GameManager.pvp_opponent_name
	elif chapter_data:
		if chapter_data.get("use_qihun_difficulty", false):
			npc_power_text = "战力%d" % GameManager.get_soul_power()
		elif chapter_data.get("is_puzzle", false):
			npc_power_text = "残局"
		else:
			var np = chapter_data.get("power", 0)
			var npm = chapter_data.get("power_max", 0)
			if npm > 0:
				npc_power_text = "战力%d~%d" % [np, npm]
			elif np > 0:
				npc_power_text = "战力%d" % np
	if not is_pvp:
		var player_power = GameManager.get_soul_power()
		var lv_name = GameManager.get_qihun_level()["name"]
		if is_danghu:
			_lbl_npc.text = "%s(%s) vs 你(%s·战力%d)" % [npc_name, npc_power_text, lv_name, player_power]
			_lbl_danghu.text = danghu_game_title
			if _lbl_danghu:
				_lbl_danghu.visible = true
		else:
			_lbl_npc.text = "%s(%s) vs 你(%s·战力%d)" % [npc_name, npc_power_text, lv_name, player_power]

	# 出战棋魂卡初始化
	battle_cards = GameManager.battle_cards.duplicate()
	for cid in battle_cards:
		battle_charges[cid] = GameManager.get_card_charges(cid, board_size)
	_create_card_buttons()

	# 出战阵容信息
	var card_names = []
	for cid in battle_cards:
		var c = CardDataScript.get_card(cid)
		if c: card_names.append(c["icon"] + c["name"])
	_lbl_stats.text = "助战: %s" % (" | ".join(card_names)) if card_names.size() > 0 else "助战: 无"

	# PvP模式：隐藏部分按钮，连接Firebase信号
	if is_pvp:
		var qihun_allowed = chapter_data.get("allow_qihun", true)
		if not qihun_allowed:
			# 禁用棋魂: 隐藏托管+卡牌按钮
			if autopilot_btn:
				autopilot_btn.visible = false
			for cb in _card_buttons:
				if cb and is_instance_valid(cb):
					cb.visible = false
		if _speed_btn:
			_speed_btn.visible = false
		if _win_btn:
			_win_btn.visible = false
		FirebaseClient.pvp_move_uploaded.connect(_on_pvp_upload_done)
		# SSE 实时监听房间变化 (替代轮询)
		_pvp_listener = FirebaseClient.rtdb_listen("pvp_rooms/%s" % pvp_room_code)
		_pvp_listener.data_changed.connect(_on_pvp_sse_data)
		_pvp_listener.connection_error.connect(_on_pvp_sse_error)
		_pvp_sse_active = true

	# 控分模式：创建皇帝心情标签 + 隐藏托管按钮
	if is_controlled_loss:
		if autopilot_btn:
			autopilot_btn.visible = false
		mood_label = Label.new()
		mood_label.name = "MoodLabel"
		mood_label.text = "皇帝心情：旗鼓相当"
		mood_label.add_theme_font_override("font", ThemeDB.fallback_font)
		mood_label.add_theme_font_size_override("font_size", 16)
		mood_label.add_theme_color_override("font_color", UITheme.TEXT_NPC)
		mood_label.position = Vector2(10, 680)
		add_child(mood_label)

	# 不是残局才初始化 KataGo
	if not is_puzzle:
		_try_start_katago()
		if katago == null:
			katago = KataGoScript.new()
		if katago.get_parent() == null:
			add_child(katago)
		var pvp_qihun = is_pvp and chapter_data.get("allow_qihun", true)
		if not is_pvp or pvp_qihun:
			katago.move_generated.connect(_on_ai_move)
		katago.analysis_received.connect(_on_analysis_received)
		if not katago.is_ready:
			_start_katago_fresh()

		# PvP让子: 同步让子棋子到KataGo
		if is_pvp and katago.is_ready:
			var pvp_hc = chapter_data.get("handicap", 0)
			if pvp_hc > 0:
				var hc_stones = _get_standard_handicap(board_size, pvp_hc)
				for s in hc_stones:
					katago.play_move(Vector2i(s[0], s[1]), s[2])

		# 按棋盘大小设置认输参数: 大棋盘需更多连续低胜率手才认输
		if katago.is_ready and not is_pvp:
			var resign_turns = 5
			if board_size >= 19:
				resign_turns = 12
			elif board_size >= 13:
				resign_turns = 8
			katago._send_command("kata-set-param resignConsecTurns %d" % resign_turns)

		# 当湖/血泪多局模式：NPC几乎不认输（应下到终局）
		if is_danghu and katago.is_ready:
			katago._send_command("kata-set-param resignThreshold -0.99")
			katago._send_command("kata-set-param resignConsecTurns 20")

		# "人"字模式：加严认输条件
		if is_ren_pattern and katago.is_ready:
			katago._send_command("kata-set-param resignThreshold -0.99")
			katago._send_command("kata-set-param resignConsecTurns 20")

		# 彩棋模式：NPC不认输（赌棋需下到底）
		if is_gambling and katago.is_ready:
			katago._send_command("kata-set-param resignThreshold -0.99")
			katago._send_command("kata-set-param resignConsecTurns 999")

		# 初始胜率分析（太极图开局就显示，快速模式，客观评估）
		if katago.is_ready:
			_silent_analysis = true
			_silent_analysis_color = game.current_player
			katago.start_analysis(game.current_player, 1, true, true)

	_update_ui()

	if is_pvp:
		# 棋魂对战模式: 强制托管
		var pvp_game_mode = chapter_data.get("game_mode", "normal")
		if pvp_game_mode == "qihun_duel":
			autopilot = true
			if pass_btn: pass_btn.visible = false
			if resign_btn: resign_btn.visible = false
			if hint_btn: hint_btn.visible = false
			if autopilot_btn:
				autopilot_btn.text = "观战中"
				autopilot_btn.disabled = true
			if _lbl_mode: _lbl_mode.text = "棋魂对战"
		# PvP猜先 or 直接显示执色
		if player_color == 0:
			_show_pvp_nigiri()
		else:
			_show_color_announcement()
		return

	# 开局台词（自管理3秒后消失，不影响游戏流程）
	_show_board_dialogue()

	# 猜先 / 大字提示 / 直接开始
	if player_color == 0 and not is_puzzle:
		_show_nigiri()
	elif not is_puzzle:
		_show_color_announcement()
	else:
		_begin_game()


func _show_card_select():
	# 找NPC对应的棋魂卡(按名字匹配)
	var npc_card = null
	for c in CardDataScript.get_all_cards():
		if c["name"] == GameManager.current_npc:
			npc_card = c
			break

	var popup = CardSelectPopup.new()
	popup.setup_battle(npc_card)
	popup.cards_confirmed.connect(func(cards):
		GameManager.battle_cards = cards
		_card_select_canvas = null
		_finish_ready()
	)
	add_child(popup)
	_card_select_canvas = popup


func _calc_board_layout():
	# 根据棋盘大小计算格子尺寸，保证棋盘在屏幕内
	# 可用区域约 600px 高度
	var max_board_px = 640
	cell_size = int(max_board_px / (board_size + 1))
	stone_radius = cell_size * 0.43
	margin = int(cell_size * 0.7)


func _calc_star_points():
	star_points = []
	if board_size == 9:
		star_points = [
			Vector2i(2, 2), Vector2i(2, 6),
			Vector2i(4, 4),
			Vector2i(6, 2), Vector2i(6, 6),
		]
	elif board_size == 13:
		star_points = [
			Vector2i(3, 3), Vector2i(3, 9),
			Vector2i(6, 6),
			Vector2i(9, 3), Vector2i(9, 9),
		]
	elif board_size == 19:
		star_points = [
			Vector2i(3, 3), Vector2i(3, 9), Vector2i(3, 15),
			Vector2i(9, 3), Vector2i(9, 9), Vector2i(9, 15),
			Vector2i(15, 3), Vector2i(15, 9), Vector2i(15, 15),
		]


func _create_right_panel_buttons():
	var _f = ThemeDB.fallback_font
	var rx = _rx

	# 虚手
	pass_btn = Button.new()
	pass_btn.text = "虚手 (Pass)"
	pass_btn.add_theme_font_override("font", _f)
	pass_btn.add_theme_font_size_override("font_size", 14)
	pass_btn.position = Vector2(rx, 284)
	pass_btn.size = Vector2(120, 36)
	pass_btn.pressed.connect(_on_pass_pressed)
	add_child(pass_btn)

	# 认输
	resign_btn = Button.new()
	resign_btn.text = "认输 (Resign)"
	resign_btn.add_theme_font_override("font", _f)
	resign_btn.add_theme_font_size_override("font_size", 14)
	resign_btn.position = Vector2(rx + 128, 284)
	resign_btn.size = Vector2(120, 36)
	resign_btn.pressed.connect(_on_resign_pressed)
	add_child(resign_btn)

	# 胜率
	_score_btn = Button.new()
	_score_btn.text = "隐藏胜率" if show_taiji else "显示胜率"
	_score_btn.add_theme_font_override("font", _f)
	_score_btn.add_theme_font_size_override("font_size", 13)
	_score_btn.position = Vector2(rx, 326)
	_score_btn.size = Vector2(100, 32)
	_score_btn.pressed.connect(_on_taiji_toggle)
	add_child(_score_btn)

	# 倍速
	_speed_btn = Button.new()
	_speed_btn.text = "1x"
	_speed_btn.add_theme_font_override("font", _f)
	_speed_btn.add_theme_font_size_override("font_size", 13)
	_speed_btn.position = Vector2(rx + 108, 326)
	_speed_btn.size = Vector2(60, 32)
	_speed_btn.pressed.connect(_on_speed_pressed)
	add_child(_speed_btn)

	# 返回
	_back_btn = Button.new()
	_back_btn.text = "返回"
	_back_btn.add_theme_font_override("font", _f)
	_back_btn.add_theme_font_size_override("font_size", 13)
	_back_btn.position = Vector2(rx + 176, 326)
	_back_btn.size = Vector2(80, 32)
	_back_btn.pressed.connect(_on_back_pressed)
	add_child(_back_btn)

	# DEV 直接赢
	_win_btn = Button.new()
	_win_btn.text = "DEV: 直接赢"
	_win_btn.add_theme_font_override("font", _f)
	_win_btn.add_theme_font_size_override("font_size", 13)
	_win_btn.add_theme_color_override("font_color", Color(1, 0.3, 0.3))
	_win_btn.position = Vector2(rx, 364)
	_win_btn.size = Vector2(120, 32)
	_win_btn.pressed.connect(_on_win_pressed)
	add_child(_win_btn)



func _build_right_panel_ui():
	var f = ThemeDB.fallback_font
	var rx = 780  # screen-space x (GoBoard at 20,20 + _rx=760)
	var vbox = VBoxContainer.new()
	vbox.position = Vector2(rx, 18)
	vbox.custom_minimum_size = Vector2(350, 540)
	vbox.size = Vector2(350, 540)
	vbox.add_theme_constant_override("separation", 2)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$UI.add_child(vbox)

	# NPC信息
	_lbl_npc = Label.new()
	_lbl_npc.add_theme_font_override("font", f)
	_lbl_npc.add_theme_font_size_override("font_size", 14)
	_lbl_npc.add_theme_color_override("font_color", UITheme.TEXT_NPC)
	vbox.add_child(_lbl_npc)

	# 执色
	_lbl_color = Label.new()
	_lbl_color.add_theme_font_override("font", f)
	_lbl_color.add_theme_font_size_override("font_size", 13)
	_lbl_color.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	vbox.add_child(_lbl_color)

	# 当湖标题
	_lbl_danghu = Label.new()
	_lbl_danghu.add_theme_font_override("font", f)
	_lbl_danghu.add_theme_font_size_override("font_size", 12)
	_lbl_danghu.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
	_lbl_danghu.visible = false
	vbox.add_child(_lbl_danghu)

	# 分隔线
	var sep1 = HSeparator.new()
	sep1.add_theme_constant_override("separation", 4)
	vbox.add_child(sep1)

	if is_pvp:
		# PvP 计时器区域
		_pvp_timer_box = VBoxContainer.new()
		_pvp_timer_box.add_theme_constant_override("separation", 2)
		vbox.add_child(_pvp_timer_box)

		var my_row = HBoxContainer.new()
		my_row.add_theme_constant_override("separation", 8)
		_pvp_timer_box.add_child(my_row)
		_lbl_pvp_my_name = Label.new()
		_lbl_pvp_my_name.add_theme_font_override("font", f)
		_lbl_pvp_my_name.add_theme_font_size_override("font_size", 14)
		_lbl_pvp_my_name.custom_minimum_size = Vector2(160, 0)
		my_row.add_child(_lbl_pvp_my_name)
		_lbl_pvp_my_time = Label.new()
		_lbl_pvp_my_time.add_theme_font_override("font", f)
		_lbl_pvp_my_time.add_theme_font_size_override("font_size", 16)
		my_row.add_child(_lbl_pvp_my_time)

		var opp_row = HBoxContainer.new()
		opp_row.add_theme_constant_override("separation", 8)
		_pvp_timer_box.add_child(opp_row)
		_lbl_pvp_opp_name = Label.new()
		_lbl_pvp_opp_name.add_theme_font_override("font", f)
		_lbl_pvp_opp_name.add_theme_font_size_override("font_size", 14)
		_lbl_pvp_opp_name.custom_minimum_size = Vector2(160, 0)
		opp_row.add_child(_lbl_pvp_opp_name)
		_lbl_pvp_opp_time = Label.new()
		_lbl_pvp_opp_time.add_theme_font_override("font", f)
		_lbl_pvp_opp_time.add_theme_font_size_override("font_size", 16)
		opp_row.add_child(_lbl_pvp_opp_time)

		_lbl_pvp_room = Label.new()
		_lbl_pvp_room.add_theme_font_override("font", f)
		_lbl_pvp_room.add_theme_font_size_override("font_size", 11)
		_lbl_pvp_room.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
		_pvp_timer_box.add_child(_lbl_pvp_room)
	else:
		# 能力对比 (自定义绘制 Control)
		_power_comp = Control.new()
		_power_comp.custom_minimum_size = Vector2(350, 110)
		_power_comp.draw.connect(_draw_power_comp)
		vbox.add_child(_power_comp)

	# 分隔线
	var sep2 = HSeparator.new()
	sep2.add_theme_constant_override("separation", 4)
	vbox.add_child(sep2)

	# 回合状态
	_lbl_info = Label.new()
	_lbl_info.add_theme_font_override("font", f)
	_lbl_info.add_theme_font_size_override("font_size", 15)
	_lbl_info.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	vbox.add_child(_lbl_info)

	# 手数 + 提子
	var move_row = HBoxContainer.new()
	move_row.add_theme_constant_override("separation", 16)
	vbox.add_child(move_row)
	_lbl_move = Label.new()
	_lbl_move.add_theme_font_override("font", f)
	_lbl_move.add_theme_font_size_override("font_size", 13)
	_lbl_move.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	move_row.add_child(_lbl_move)
	_lbl_capture = Label.new()
	_lbl_capture.add_theme_font_override("font", f)
	_lbl_capture.add_theme_font_size_override("font_size", 13)
	_lbl_capture.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
	move_row.add_child(_lbl_capture)

	# 模式
	_lbl_mode = Label.new()
	_lbl_mode.add_theme_font_override("font", f)
	_lbl_mode.add_theme_font_size_override("font_size", 13)
	_lbl_mode.add_theme_color_override("font_color", UITheme.CLR_MODE)
	vbox.add_child(_lbl_mode)

	# 弹性间距
	var spacer = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	# 助战信息 (底部)
	_lbl_stats = Label.new()
	_lbl_stats.add_theme_font_override("font", f)
	_lbl_stats.add_theme_font_size_override("font_size", 13)
	_lbl_stats.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
	vbox.add_child(_lbl_stats)

	# 所有右侧面板UI元素不拦截鼠标，让下方 Node2D 按钮(卡牌/托管)可以接收点击
	_set_mouse_ignore(vbox)


func _set_mouse_ignore(node):
	if node is Control:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_set_mouse_ignore(child)


func _draw_power_comp():
	var npc_a = _get_npc_attrs()
	var player_a = _get_player_avg_attrs()
	if npc_a.size() == 0:
		return

	var font = ThemeDB.fallback_font
	var comp_y = 0.0
	var bar_w = 70.0
	var ink_mid = Color(0.3, 0.28, 0.22)
	var card_bar_color = Color(0.2, 0.5, 0.4)
	var npc_bar_color = Color(0.6, 0.25, 0.2)

	var col_card = 0
	var col_card_bar = 22
	var col_name = 22 + bar_w + 4
	var col_npc_bar = col_name + 30
	var col_npc = col_npc_bar + bar_w + 4

	_power_comp.draw_string(font, Vector2(col_card_bar + 15, comp_y + 8), "棋魂",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.15, 0.45, 0.2))
	_power_comp.draw_string(font, Vector2(col_npc_bar + 15, comp_y + 8), "对手",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.6, 0.2, 0.15))
	comp_y += 12

	for akey in CardDataScript.ATTR_KEYS:
		var cv = player_a.get(akey, 0)
		var nv = npc_a.get(akey, 0)
		var aname = CardDataScript.get_attr_name(akey)

		_power_comp.draw_string(font, Vector2(col_name, comp_y + 11), aname,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ink_mid)

		_power_comp.draw_rect(Rect2(col_card_bar, comp_y + 2, bar_w, 9), Color(0.9, 0.89, 0.87))
		_power_comp.draw_rect(Rect2(col_card_bar, comp_y + 2, cv / 99.0 * bar_w, 9), card_bar_color)
		_power_comp.draw_string(font, Vector2(col_card, comp_y + 11), str(cv),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 10, card_bar_color)

		_power_comp.draw_rect(Rect2(col_npc_bar, comp_y + 2, bar_w, 9), Color(0.9, 0.89, 0.87))
		_power_comp.draw_rect(Rect2(col_npc_bar, comp_y + 2, nv / 99.0 * bar_w, 9), npc_bar_color)
		_power_comp.draw_string(font, Vector2(col_npc, comp_y + 11), str(nv),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 10, npc_bar_color)

		if cv > nv:
			_power_comp.draw_string(font, Vector2(col_card - 10, comp_y + 11), "▸",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 8, card_bar_color)
		elif nv > cv:
			_power_comp.draw_string(font, Vector2(col_npc + 16, comp_y + 11), "◂",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 8, npc_bar_color)

		comp_y += 17

	comp_y += 2
	var card_total = 0
	var npc_total = 0
	for akey in CardDataScript.ATTR_KEYS:
		card_total += player_a.get(akey, 0)
		npc_total += npc_a.get(akey, 0)
	var card_avg = int(card_total / 5.0)
	var npc_avg = int(npc_total / 5.0)
	var avg_color = Color(0.15, 0.45, 0.2) if card_avg >= npc_avg else Color(0.6, 0.2, 0.15)
	_power_comp.draw_string(font, Vector2(0, comp_y + 12), "能力 %d vs %d" % [card_avg, npc_avg],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 13, avg_color)


func _update_pvp_timer_labels():
	var you_name = GameManager.player_name if GameManager.player_name != "" else "你"
	var opp_name = GameManager.pvp_opponent_name
	var my_turn = (game.current_player == player_color) and not _pvp_waiting_opponent
	var active_color = UITheme.CLR_VICTORY
	var inactive_color = UITheme.TEXT_SECONDARY
	var urgent_color = UITheme.CLR_DEFEAT

	var my_color = active_color if my_turn else inactive_color
	var my_time_str = _pvp_format_time(pvp_my_main, pvp_my_in_byo, pvp_my_byo, pvp_my_byo_n)
	if my_turn and pvp_my_in_byo and pvp_my_byo <= 10:
		my_color = urgent_color
	var my_sym = "●" if player_color == 1 else "○"
	_lbl_pvp_my_name.text = "%s %s" % [my_sym, you_name]
	_lbl_pvp_my_name.add_theme_color_override("font_color", my_color)
	_lbl_pvp_my_time.text = my_time_str
	_lbl_pvp_my_time.add_theme_color_override("font_color", my_color)

	var opp_turn = not my_turn and not game.game_over
	var opp_color = active_color if opp_turn else inactive_color
	var opp_time_str = _pvp_format_time(pvp_opp_main, pvp_opp_in_byo, pvp_opp_byo, pvp_opp_byo_n)
	var opp_sym = "●" if player_color == 2 else "○"
	_lbl_pvp_opp_name.text = "%s %s" % [opp_sym, opp_name]
	_lbl_pvp_opp_name.add_theme_color_override("font_color", opp_color)
	_lbl_pvp_opp_time.text = opp_time_str
	_lbl_pvp_opp_time.add_theme_color_override("font_color", opp_color)

	_lbl_pvp_room.text = "房间: %s" % pvp_room_code



func _show_board_dialogue():
	if chapter_data == null:
		return
	var lines = chapter_data.get("board_lines", [])
	if lines.size() == 0:
		return

	var pname = GameManager.player_name if GameManager.player_name != "" else "少年"
	var text = ""
	for line in lines:
		if text != "":
			text += "\n\n"
		text += line.replace("{name}", pname)

	_board_dialogue_active = true

	var board_total = (board_size - 1) * cell_size + margin * 2
	_board_dialogue_panel = Panel.new()
	_board_dialogue_panel.position = Vector2(board_total * 0.1, board_total * 0.35)
	_board_dialogue_panel.size = Vector2(board_total * 0.8, board_total * 0.3)

	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.95, 0.93, 0.88, 0.92)
	style.border_color = Color(0.6, 0.5, 0.3, 0.6)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 15
	style.content_margin_bottom = 15
	_board_dialogue_panel.add_theme_stylebox_override("panel", style)

	var lbl = Label.new()
	lbl.text = text
	lbl.add_theme_font_override("font", ThemeDB.fallback_font)
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", UITheme.TEXT_NPC)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_board_dialogue_panel.add_child(lbl)

	var hint = Label.new()
	hint.text = "（点击继续）"
	hint.add_theme_font_override("font", ThemeDB.fallback_font)
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	hint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hint.offset_right = -10
	hint.offset_bottom = -8
	_board_dialogue_panel.add_child(hint)

	add_child(_board_dialogue_panel)

	# 3秒后自动消失（独立于游戏流程）
	await get_tree().create_timer(3.0).timeout
	_dismiss_board_dialogue()


func _dismiss_board_dialogue():
	_board_dialogue_active = false
	if _board_dialogue_panel:
		var tw = create_tween()
		tw.tween_property(_board_dialogue_panel, "modulate:a", 0.0, 0.5)
		tw.tween_callback(func():
			if _board_dialogue_panel:
				_board_dialogue_panel.queue_free()
				_board_dialogue_panel = null
		)


func _try_start_katago():
	# 优先复用 GameManager 预热的引擎（对话期间已启动+预热完毕）
	var preloaded = GameManager.take_preloaded_katago(board_size)
	if preloaded:
		katago = preloaded
		# 贴目（预热引擎默认 5.5，非 5.5 需额外设置）
		var k = game.komi
		if k != 5.5:
			katago.set_komi(k)
		if chapter_data:
			_apply_npc_ai()


func _start_katago_fresh():
	var paths = GameManager.get_katago_paths()

	# 设置棋盘大小
	katago.board_size = board_size

	if FileAccess.file_exists(paths.exe) and FileAccess.file_exists(paths.model):
		if FileAccess.file_exists(paths.human_model):
			var ok = katago.start_engine(paths.exe, paths.cfg, paths.model, paths.human_model)
			if not ok:
				print("KataGo failed to start, AI disabled")
				return
		else:
			var ok = katago.start_engine(paths.exe, paths.cfg, paths.model)
			if not ok:
				print("KataGo failed to start, AI disabled")
				return
	else:
		print("KataGo not found at: ", paths.exe)
		print("Playing without AI (manual mode)")
		return

	# 贴目（start_engine 默认发 5.5，非 5.5 需额外设置）
	var k = game.komi
	if k != 5.5:
		katago.set_komi(k)

	# 设置难度（初始，多局模式后续会动态调整）
	if chapter_data:
		_apply_npc_ai()


func _play_tengen_first():
	# 对手在天元落子
	var center = board_size / 2
	var tengen = Vector2i(center, center)
	var opp = GameManager.get_opponent_color()
	var error = game.try_place_stone(tengen.x, tengen.y, opp)
	if error == "":
		if katago:
			katago.play_move(tengen, opp)
	ai_thinking = false
	queue_redraw()
	_update_ui()
	_show_turn_notice("--- 轮到你了 ---")


func _input(event):
	# 开局台词显示中，点击提前消除（不阻塞其他输入）
	if _board_dialogue_active and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_dismiss_board_dialogue()

	if event is InputEventMouseMotion:
		var new_hover = _screen_to_board(event.position)
		if new_hover != hover_pos:
			hover_pos = new_hover
			queue_redraw()

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if game.game_over or ai_thinking:
			return

		# PvP: 等待对手或上传中不接受落子
		if is_pvp and (_pvp_waiting_opponent or _pvp_uploading):
			return

		# 残局模式：只接受一手
		if is_puzzle and not puzzle_solved:
			var board_pos = _screen_to_board(event.position)
			if board_pos.x >= 0:
				_puzzle_try_move(board_pos)
			return

		# 托管中不接受手动落子
		if autopilot:
			return

		# 玩家回合才能落子
		if game.current_player != player_color:
			return

		var board_pos = _screen_to_board(event.position)
		if board_pos.x >= 0:
			# 落子后清除棋魂建议
			if showing_hint:
				showing_hint = false
				hint_moves = []
			_player_place_stone(board_pos)


## ---- 残局模式 ----

func _puzzle_try_move(pos):
	if pos == puzzle_answer:
		# 正确！
		puzzle_solved = true
		game.try_place_stone(pos.x, pos.y, 1)
		GameManager.play_sfx("stone_place")
		queue_redraw()
		_update_ui()
		# 延迟后结算
		await get_tree().create_timer(1.5 / game_speed).timeout
		game.game_over = true
		game.winner = 1
		_handle_game_over("puzzle")
	else:
		# 错误 — 不修改棋盘，只判断是否是合法位置
		if pos.x < 0 or pos.x >= board_size or pos.y < 0 or pos.y >= board_size:
			return
		if game.board[pos.x][pos.y] != 0:
			return
		# 合法空位但不是正解
		queue_redraw()
		_lbl_info.text = "不对……再想想"


## ---- 普通落子 ----

func _player_place_stone(pos):
	var cap_before = game.captured[player_color]
	var error = game.try_place_stone(pos.x, pos.y, player_color)
	if error != "":
		return

	# 音效: 落子 + 提子
	if game.captured[player_color] > cap_before:
		GameManager.play_sfx("stone_capture")
	else:
		GameManager.play_sfx("stone_place")

	GameManager.unlock_achievement("first_stone")
	GameManager.stats["total_stones"] += 1
	if GameManager.stats["total_stones"] == 1000: GameManager.unlock_achievement("stones_1000")
	if GameManager.stats["total_stones"] == 5000: GameManager.unlock_achievement("stones_5000")
	if GameManager.stats["total_stones"] == 10000: GameManager.unlock_achievement("stones_10000")
	if game.captured[player_color] > cap_before:
		GameManager.unlock_achievement("first_capture")

	_update_gambling_balance()
	queue_redraw()
	_update_ui()

	if is_pvp:
		# PvP: 上传落子 + 同步katago + 等待对手
		if katago and katago.is_ready:
			katago.play_move(pos, player_color)
		_pvp_append_move(player_color, pos)
		_pvp_applied_count += 1
		# 读秒重置
		if pvp_my_in_byo:
			pvp_my_byo = _pvp_byo_time
		_pvp_tick_played = false
		_pvp_upload_current_state()
		if game.game_over:
			# 双虚手终局
			_pvp_handle_game_over("score")
			return
		_pvp_waiting_opponent = true
		_show_turn_notice("--- 等待对手落子 ---")
		_update_ui()
		# 静默胜率分析（客观评估，用当前落子方=game.current_player）
		if katago and katago.is_ready:
			_silent_analysis = true
			_silent_analysis_color = game.current_player
			katago.start_analysis(game.current_player, 1, true, true)
		return

	if game.game_over:
		_handle_game_over("score")
		return

	if katago and katago.is_ready:
		katago.play_move(pos, player_color)
		ai_thinking = true
		_update_ui()
		if is_mirror and mirror_moves_remaining > 0:
			# 模仿棋：延迟后镜像
			await get_tree().create_timer(0.8 / game_speed).timeout
			_play_mirror_move()
		else:
			_npc_generate_move()


func _on_ai_move(pos):
	# 模拟思考：凑满 1s/speed（含真实计算时间）
	if _ai_think_start > 0:
		var elapsed = (Time.get_ticks_msec() - _ai_think_start) / 1000.0
		var target = 1.0 / game_speed
		if elapsed < target:
			await get_tree().create_timer(target - elapsed).timeout
		_ai_think_start = 0
	ai_thinking = false

	# 判断这一手是谁的：托管模式下可能是玩家方的棋
	var move_color = game.current_player

	# 托管模式且轮到玩家：这是棋魂代下的棋
	if autopilot and move_color == player_color:
		_on_autopilot_move(pos)
		return

	# NPC 落子
	var ai_color = GameManager.get_opponent_color()

	if pos == Vector2i(-2, -2):
		game.resign(ai_color)
		_handle_game_over("resign")
		return
	elif pos == Vector2i(-1, -1):
		game.pass_turn(ai_color)
		GameManager.play_sfx("pass_move")
	else:
		var cap_before = game.captured[ai_color]
		var error = game.try_place_stone(pos.x, pos.y, ai_color)
		if error != "":
			game.pass_turn(ai_color)
		elif game.captured[ai_color] > cap_before:
			GameManager.play_sfx("stone_capture")
		else:
			GameManager.play_sfx("stone_place")

	_update_gambling_balance()
	queue_redraw()
	_update_ui()

	if game.game_over:
		_handle_game_over("score")
		return

	# 控分模式：定期更新皇帝心情
	if is_controlled_loss:
		_mood_move_counter += 1

	# 每手更新胜率（所有模式，客观评估，用正确的落子方）
	if katago and katago.is_ready:
		_silent_analysis = true
		_silent_analysis_color = game.current_player
		if autopilot:
			katago.start_analysis(game.current_player, 1, true, true)
			await katago.analysis_received
		else:
			katago.start_analysis(game.current_player, 1, false, true)

	# 托管模式：自动继续下棋
	if autopilot:
		_start_autopilot_move()
	else:
		_show_turn_notice("--- 轮到你了 ---")


func _on_pass_pressed():
	if game.game_over or ai_thinking or autopilot:
		return
	if game.current_player != player_color:
		return
	if is_pvp and (_pvp_waiting_opponent or _pvp_uploading):
		return
	game.pass_turn(player_color)
	GameManager.stats["total_passes"] += 1
	GameManager.unlock_achievement("first_pass")
	GameManager.play_sfx("pass_move")
	queue_redraw()
	_update_ui()

	if is_pvp:
		if katago and katago.is_ready:
			katago.play_pass(player_color)
		_pvp_append_move(player_color, Vector2i(-1, -1))
		_pvp_applied_count += 1
		if pvp_my_in_byo:
			pvp_my_byo = _pvp_byo_time
		_pvp_tick_played = false
		_pvp_upload_current_state()
		if game.game_over:
			_pvp_handle_game_over("score")
			return
		_pvp_waiting_opponent = true
		_show_turn_notice("--- 等待对手落子 ---")
		_update_ui()
		return

	if game.game_over:
		_handle_game_over("score")
		return

	if katago and katago.is_ready:
		katago.play_pass(player_color)
		ai_thinking = true
		_update_ui()
		_npc_generate_move()


func _on_resign_pressed():
	if game.game_over:
		return
	if is_pvp:
		# PvP认输确认
		var dlg = ConfirmationDialog.new()
		dlg.dialog_text = "确定认输？"
		dlg.ok_button_text = "认输"
		dlg.cancel_button_text = "取消"
		dlg.confirmed.connect(func():
			if game.game_over or _pvp_game_ending:
				return
			game.resign(player_color)
			# 将认输写入落子记录，确保对手通过moves解析也能检测到
			_pvp_append_move(player_color, Vector2i(-2, -2))
			_pvp_applied_count += 1
			_pvp_upload_current_state()
			var score_str = "B+R" if game.winner == 1 else "W+R"
			FirebaseClient.pvp_end_game(pvp_room_code, game.winner, "resign", score_str)
			_pvp_handle_game_over("resign")
		)
		$UI.add_child(dlg)
		dlg.popup_centered()
		return
	GameManager.stats["total_resignations"] += 1
	GameManager.unlock_achievement("first_resign")
	game.resign(player_color)
	_handle_game_over("resign")


func _on_ask_hint():
	# 旧版求助棋魂 (已被出战卡系统替代，保留作为后备)
	if game.game_over or ai_thinking or autopilot:
		return
	if game.current_player != player_color:
		return
	if not katago or not katago.is_ready:
		return
	GameManager.stats["total_hints"] += 1
	GameManager.unlock_achievement("first_intervene")
	ai_thinking = true
	showing_hint = false
	hint_moves = []
	katago.set_difficulty(GameManager.get_card_profile())
	katago.start_analysis(player_color, 3)
	_update_ui()


## ---- 出战棋魂卡系统 ----

func _shorten(text):
	if text.length() > 4:
		return text.substr(0, 3) + "…"
	return text

func _create_card_buttons():
	var _font = ThemeDB.fallback_font
	var card_w = 95
	var card_h = 82
	var gap = 6
	var start_x = _rx
	var start_y = 400

	for i in range(3):
		var btn = Button.new()
		btn.text = ""
		btn.clip_text = false
		btn.position = Vector2(start_x + i * (card_w + gap), start_y)
		btn.size = Vector2(card_w, card_h)

		if i < battle_cards.size():
			var cid = battle_cards[i]
			var card = CardDataScript.get_card(cid)
			var tier = card["tier"]
			var tc = CardDataScript.get_tier_color(tier)
			var charges = battle_charges.get(cid, 0)
			var max_ch = GameManager.get_card_charges(cid, board_size)

			# 卡牌样式 — 品质底色 + 品质边框
			var style = StyleBoxFlat.new()
			style.bg_color = UITheme.get_rarity_bg_color(tier)
			style.border_color = tc
			style.set_border_width_all(2)
			style.border_width_top = 4
			style.set_corner_radius_all(6)
			style.content_margin_left = 2
			style.content_margin_right = 2
			style.content_margin_top = 0
			style.content_margin_bottom = 2
			# 阴影
			style.shadow_color = Color(0, 0, 0, 0.15)
			style.shadow_size = 3
			style.shadow_offset = Vector2(1, 2)
			btn.add_theme_stylebox_override("normal", style)

			var hover_s = style.duplicate()
			hover_s.bg_color = hover_s.bg_color.darkened(0.06)
			hover_s.shadow_size = 5
			btn.add_theme_stylebox_override("hover", hover_s)

			var pressed_s = style.duplicate()
			pressed_s.bg_color = pressed_s.bg_color.darkened(0.1)
			pressed_s.shadow_size = 1
			btn.add_theme_stylebox_override("pressed", pressed_s)

			# 卡面内容
			var vb = VBoxContainer.new()
			vb.name = "VBox"
			vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			vb.add_theme_constant_override("separation", 0)
			vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.add_child(vb)

			# 品质色条 + 品质字
			var strip = ColorRect.new()
			strip.custom_minimum_size = Vector2(0, 12)
			strip.color = Color(tc.r, tc.g, tc.b, 0.25)
			strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vb.add_child(strip)
			var tier_lbl = Label.new()
			tier_lbl.text = CardDataScript.get_tier_name(tier)
			tier_lbl.add_theme_font_override("font", _font)
			tier_lbl.add_theme_font_size_override("font_size", 9)
			tier_lbl.add_theme_color_override("font_color", tc)
			tier_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tier_lbl.position = Vector2(0, 0)
			tier_lbl.size = Vector2(card_w - 4, 12)
			tier_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			strip.add_child(tier_lbl)

			# emoji 图标
			var icon_lbl = Label.new()
			icon_lbl.text = card["icon"]
			icon_lbl.add_theme_font_override("font", _font)
			icon_lbl.add_theme_font_size_override("font_size", 26)
			icon_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
			icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			icon_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vb.add_child(icon_lbl)

			# 名字
			var name_lbl = Label.new()
			name_lbl.text = card["name"]
			name_lbl.add_theme_font_override("font", _font)
			name_lbl.add_theme_font_size_override("font_size", 12)
			name_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
			name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vb.add_child(name_lbl)

			# 次数 (大字醒目)
			var charge_lbl = Label.new()
			charge_lbl.name = "ChargeLbl"
			charge_lbl.text = "%d/%d" % [charges, max_ch]
			charge_lbl.add_theme_font_override("font", _font)
			charge_lbl.add_theme_font_size_override("font_size", 14)
			charge_lbl.add_theme_color_override("font_color", UITheme.CLR_MODE)
			charge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			charge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vb.add_child(charge_lbl)

			btn.pressed.connect(_on_card_hint.bind(cid))
		else:
			btn.visible = false

		add_child(btn)
		_card_buttons.append(btn)

	# 托管按钮 (卡牌下方)
	var ap_btn = Button.new()
	ap_btn.text = "棋魂托管"
	ap_btn.add_theme_font_override("font", ThemeDB.fallback_font)
	ap_btn.add_theme_font_size_override("font_size", 14)
	ap_btn.position = Vector2(start_x, start_y + card_h + 6)
	ap_btn.size = Vector2(150, 32)
	ap_btn.pressed.connect(_on_autopilot_toggle)
	add_child(ap_btn)
	autopilot_btn = ap_btn


func _on_card_hint(card_id):
	if game.game_over or ai_thinking or autopilot:
		return
	if game.current_player != player_color:
		return
	if not katago or not katago.is_ready:
		return
	if battle_charges.get(card_id, 0) <= 0:
		return

	battle_charges[card_id] -= 1
	_current_hint_card = card_id
	GameManager._current_analysis_card = card_id
	GameManager.stats["total_hints"] += 1
	GameManager.unlock_achievement("first_intervene")

	ai_thinking = true
	showing_hint = false
	hint_moves = []

	var card = CardDataScript.get_card(card_id)
	katago.set_difficulty(card["profile"] if card else "preaz_15k")
	katago.apply_card_attrs(card_id, game.move_count, board_size)
	katago.start_analysis(player_color, 3)
	_update_card_buttons()
	_update_ui()


func _update_card_buttons():
	for i in range(_card_buttons.size()):
		var btn = _card_buttons[i]
		if i >= battle_cards.size():
			btn.visible = false
			continue
		btn.visible = true
		var cid = battle_cards[i]
		var charges = battle_charges.get(cid, 0)
		var max_ch = GameManager.get_card_charges(cid, board_size)
		btn.disabled = charges <= 0 or game.game_over or ai_thinking or autopilot or game.current_player != player_color
		# 更新次数标签
		var charge_lbl = btn.get_node_or_null("VBox/ChargeLbl")
		if charge_lbl:
			charge_lbl.text = "%d/%d" % [charges, max_ch]
			if charges <= 0:
				charge_lbl.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
			else:
				charge_lbl.add_theme_color_override("font_color", UITheme.CLR_MODE)
		# 用完的卡整体变灰
		if charges <= 0:
			btn.modulate = Color(0.6, 0.6, 0.6, 0.7)
		else:
			btn.modulate = Color(1, 1, 1, 1)


func _on_autopilot_toggle():
	# 棋魂托管/收回控制
	if not autopilot:
		# 检查是否有卡可用
		var has_charge = false
		for cid in battle_cards:
			if battle_charges.get(cid, 0) > 0:
				has_charge = true
				break
		if not has_charge:
			return
	autopilot = not autopilot
	if autopilot:
		GameManager.stats["total_autopilot"] += 1
		GameManager.unlock_achievement("first_autopilot")
		showing_hint = false
		hint_moves = []
		if not game.game_over and game.current_player == player_color and not ai_thinking:
			_start_autopilot_move()
	_update_ui()
	queue_redraw()


func _on_back_pressed():
	var dlg = ConfirmationDialog.new()
	if is_pvp:
		dlg.dialog_text = "退出将判负，确定认输？"
	else:
		dlg.dialog_text = "放弃当前对局？"
	dlg.ok_button_text = "确定"
	dlg.cancel_button_text = "取消"
	dlg.confirmed.connect(func():
		if is_pvp and not game.game_over:
			game.resign(player_color)
			var score_str = "B+R" if game.winner == 1 else "W+R"
			FirebaseClient.pvp_end_game(pvp_room_code, game.winner, "resign", score_str)
			GameManager.pvp_active = false
		if katago:
			katago.stop_engine()
		get_tree().change_scene_to_file("res://scenes/world_map/world_map.tscn")
	)
	$UI.add_child(dlg)
	dlg.popup_centered()


func _on_speed_pressed():
	if game_speed == 1.0:
		game_speed = 2.0
	elif game_speed == 2.0:
		game_speed = 4.0
	else:
		game_speed = 1.0
	if _speed_btn:
		_speed_btn.text = "%dx" % int(game_speed)


func _on_taiji_toggle():
	show_taiji = not show_taiji
	if _score_btn:
		_score_btn.text = "显示胜率" if not show_taiji else "隐藏胜率"
	queue_redraw()


func _on_win_pressed():
	if game.game_over:
		return
	game.resign(GameManager.get_opponent_color())
	_handle_game_over("resign")


## ---- 猜先 / 大字执色提示 / 游戏启动 ----

var _nigiri_overlay = null

func _show_nigiri():
	_nigiri_overlay = CanvasLayer.new()
	_nigiri_overlay.layer = 100
	add_child(_nigiri_overlay)
	# 半透明遮罩
	var mask = ColorRect.new()
	mask.position = Vector2(0, 0)
	mask.size = Vector2(1280, 720)
	mask.color = UITheme.BG_OVERLAY
	_nigiri_overlay.add_child(mask)
	# 面板
	var panel = ColorRect.new()
	panel.size = Vector2(360, 260)
	panel.position = Vector2(460, 200)
	panel.color = UITheme.BG_XUAN
	_nigiri_overlay.add_child(panel)
	# 边框
	var border = ReferenceRect.new()
	border.size = panel.size
	border.position = panel.position
	border.border_color = Color(0.3, 0.25, 0.18)
	border.border_width = 2.0
	border.editor_only = false
	_nigiri_overlay.add_child(border)
	# 标题
	var title = Label.new()
	title.text = "猜  先"
	title.add_theme_font_override("font", ThemeDB.fallback_font)
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", UITheme.TEXT_TITLE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(460, 215)
	title.size = Vector2(360, 50)
	_nigiri_overlay.add_child(title)
	# 说明
	var desc = Label.new()
	desc.text = "对手抓了一把白子……\n你猜是单数还是双数？"
	desc.add_theme_font_override("font", ThemeDB.fallback_font)
	desc.add_theme_font_size_override("font_size", 18)
	desc.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.position = Vector2(460, 280)
	desc.size = Vector2(360, 60)
	_nigiri_overlay.add_child(desc)
	# 按钮
	var btn_odd = Button.new()
	btn_odd.text = "  单  "
	btn_odd.add_theme_font_override("font", ThemeDB.fallback_font)
	btn_odd.add_theme_font_size_override("font_size", 22)
	btn_odd.position = Vector2(520, 370)
	btn_odd.size = Vector2(100, 50)
	btn_odd.pressed.connect(func(): _on_nigiri_choice(true))
	_nigiri_overlay.add_child(btn_odd)
	var btn_even = Button.new()
	btn_even.text = "  双  "
	btn_even.add_theme_font_override("font", ThemeDB.fallback_font)
	btn_even.add_theme_font_size_override("font_size", 22)
	btn_even.position = Vector2(660, 370)
	btn_even.size = Vector2(100, 50)
	btn_even.pressed.connect(func(): _on_nigiri_choice(false))
	_nigiri_overlay.add_child(btn_even)


func _on_nigiri_choice(guessed_odd):
	if _nigiri_overlay == null:
		return
	# 清除按钮防止重复点击
	for child in _nigiri_overlay.get_children():
		if child is Button:
			child.queue_free()
	# 结果
	var stone_count = randi_range(1, 13)
	var is_odd = stone_count % 2 == 1
	var correct = (guessed_odd and is_odd) or (not guessed_odd and not is_odd)
	if correct:
		player_color = 1
	else:
		player_color = 2
	GameManager.player_color = player_color
	# 显示结果文字
	var parity_str = "单" if is_odd else "双"
	var result_str = "猜对了！" if correct else "猜错了"
	var result_label = Label.new()
	result_label.text = "白子 %d 枚 —— %s！\n%s" % [stone_count, parity_str, result_str]
	result_label.add_theme_font_override("font", ThemeDB.fallback_font)
	result_label.add_theme_font_size_override("font_size", 22)
	result_label.add_theme_color_override("font_color", UITheme.TEXT_TITLE if correct else UITheme.CLR_DEFEAT)
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_label.position = Vector2(460, 350)
	result_label.size = Vector2(360, 70)
	_nigiri_overlay.add_child(result_label)
	# 等待后关闭弹窗，进入大字提示
	await get_tree().create_timer(1.5).timeout
	if _nigiri_overlay:
		_nigiri_overlay.queue_free()
		_nigiri_overlay = null
	_show_color_announcement()


func _show_pvp_nigiri():
	if not pvp_is_host:
		# Guest: 显示猜先弹窗 (复用现有nigiri UI)
		_nigiri_overlay = CanvasLayer.new()
		_nigiri_overlay.layer = 100
		add_child(_nigiri_overlay)
		var mask = ColorRect.new()
		mask.position = Vector2(0, 0)
		mask.size = Vector2(1280, 720)
		mask.color = UITheme.BG_OVERLAY
		_nigiri_overlay.add_child(mask)
		var panel = ColorRect.new()
		panel.size = Vector2(360, 260)
		panel.position = Vector2(460, 200)
		panel.color = UITheme.BG_XUAN
		_nigiri_overlay.add_child(panel)
		var border = ReferenceRect.new()
		border.size = panel.size
		border.position = panel.position
		border.border_color = Color(0.3, 0.25, 0.18)
		border.border_width = 2.0
		border.editor_only = false
		_nigiri_overlay.add_child(border)
		var title = Label.new()
		title.text = "猜  先"
		title.add_theme_font_override("font", ThemeDB.fallback_font)
		title.add_theme_font_size_override("font_size", 36)
		title.add_theme_color_override("font_color", UITheme.TEXT_TITLE)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.position = Vector2(460, 215)
		title.size = Vector2(360, 50)
		_nigiri_overlay.add_child(title)
		var desc = Label.new()
		desc.text = "对手抓了一把白子……\n你猜是单数还是双数？"
		desc.add_theme_font_override("font", ThemeDB.fallback_font)
		desc.add_theme_font_size_override("font_size", 18)
		desc.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc.position = Vector2(460, 280)
		desc.size = Vector2(360, 60)
		_nigiri_overlay.add_child(desc)
		var btn_odd = Button.new()
		btn_odd.text = "  单  "
		btn_odd.add_theme_font_override("font", ThemeDB.fallback_font)
		btn_odd.add_theme_font_size_override("font_size", 22)
		btn_odd.position = Vector2(520, 370)
		btn_odd.size = Vector2(100, 50)
		btn_odd.pressed.connect(func(): _on_pvp_nigiri_choice(true))
		_nigiri_overlay.add_child(btn_odd)
		var btn_even = Button.new()
		btn_even.text = "  双  "
		btn_even.add_theme_font_override("font", ThemeDB.fallback_font)
		btn_even.add_theme_font_size_override("font_size", 22)
		btn_even.position = Vector2(660, 370)
		btn_even.size = Vector2(100, 50)
		btn_even.pressed.connect(func(): _on_pvp_nigiri_choice(false))
		_nigiri_overlay.add_child(btn_even)
	else:
		# Host: 显示等待遮罩
		_pvp_nigiri_waiting = true
		_pvp_nigiri_overlay = CanvasLayer.new()
		_pvp_nigiri_overlay.layer = 100
		add_child(_pvp_nigiri_overlay)
		var mask = ColorRect.new()
		mask.position = Vector2(0, 0)
		mask.size = Vector2(1280, 720)
		mask.color = UITheme.BG_OVERLAY
		_pvp_nigiri_overlay.add_child(mask)
		var panel = ColorRect.new()
		panel.size = Vector2(360, 160)
		panel.position = Vector2(460, 260)
		panel.color = UITheme.BG_XUAN
		_pvp_nigiri_overlay.add_child(panel)
		var lbl = Label.new()
		lbl.text = "等待对手猜先..."
		lbl.add_theme_font_override("font", ThemeDB.fallback_font)
		lbl.add_theme_font_size_override("font_size", 24)
		lbl.add_theme_color_override("font_color", UITheme.TEXT_TITLE)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.position = Vector2(460, 310)
		lbl.size = Vector2(360, 50)
		_pvp_nigiri_overlay.add_child(lbl)


func _on_pvp_nigiri_choice(guessed_odd):
	if _nigiri_overlay == null:
		return
	for child in _nigiri_overlay.get_children():
		if child is Button:
			child.queue_free()
	var stone_count = randi_range(1, 13)
	var is_odd = stone_count % 2 == 1
	var correct = (guessed_odd and is_odd) or (not guessed_odd and not is_odd)
	# Guest猜对→guest执黑→host执白(host_color=2)
	# Guest猜错→guest执白→host执黑(host_color=1)
	var hc = 2 if correct else 1
	if correct:
		player_color = 1
	else:
		player_color = 2
	GameManager.player_color = player_color
	# 上传host_color到RTDB
	FirebaseClient.pvp_update_host_color(pvp_room_code, hc)
	# 显示结果
	var parity_str = "单" if is_odd else "双"
	var result_str = "猜对了！" if correct else "猜错了"
	var result_label = Label.new()
	result_label.text = "白子 %d 枚 —— %s！\n%s" % [stone_count, parity_str, result_str]
	result_label.add_theme_font_override("font", ThemeDB.fallback_font)
	result_label.add_theme_font_size_override("font_size", 22)
	result_label.add_theme_color_override("font_color", UITheme.TEXT_TITLE if correct else UITheme.CLR_DEFEAT)
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_label.position = Vector2(460, 350)
	result_label.size = Vector2(360, 70)
	_nigiri_overlay.add_child(result_label)
	await get_tree().create_timer(1.5).timeout
	if _nigiri_overlay:
		_nigiri_overlay.queue_free()
		_nigiri_overlay = null
	_show_color_announcement()


func _get_standard_handicap(bs, count):
	# 返回 [[x, y, 1], ...] 标准让子位（黑子）
	var stars = []
	if bs == 19:
		stars = [[3,3],[3,15],[15,3],[15,15],[3,9],[15,9],[9,3],[9,15],[9,9]]
	elif bs == 13:
		stars = [[3,3],[3,9],[9,3],[9,9],[3,6],[9,6],[6,3],[6,9],[6,6]]
	elif bs == 9:
		stars = [[2,2],[2,6],[6,2],[6,6],[2,4],[6,4],[4,2],[4,6],[4,4]]
	else:
		return []
	var n = min(count, stars.size())
	var result = []
	# 标准顺序: 2=对角(0,1), 3=+2, 4=四角(0-3), 5=+天元(8), 6=+边(4,5), 7=+天元, 8=+边(6,7), 9=全部
	var order = []
	match n:
		2: order = [0, 1]
		3: order = [0, 1, 2]
		4: order = [0, 1, 2, 3]
		5: order = [0, 1, 2, 3, 8]
		6: order = [0, 1, 2, 3, 4, 5]
		7: order = [0, 1, 2, 3, 4, 5, 8]
		8: order = [0, 1, 2, 3, 4, 5, 6, 7]
		9: order = [0, 1, 2, 3, 4, 5, 6, 7, 8]
		_: return []
	for idx in order:
		if idx < stars.size():
			result.append([stars[idx][0], stars[idx][1], 1])
	return result


func _show_color_announcement():
	_update_ui()
	var board_total = (board_size - 1) * cell_size + margin * 2
	var ann = Label.new()
	if player_color == 1:
		ann.text = "● 你执黑"
		ann.add_theme_color_override("font_color", UITheme.TEXT_DARK_INK)
	else:
		ann.text = "○ 你执白"
		ann.add_theme_color_override("font_color", UITheme.TEXT_TITLE)
	ann.add_theme_font_override("font", ThemeDB.fallback_font)
	ann.add_theme_font_size_override("font_size", 48)
	ann.add_theme_color_override("font_shadow_color", Color(1.0, 0.98, 0.9, 0.7))
	ann.add_theme_constant_override("shadow_offset_x", 2)
	ann.add_theme_constant_override("shadow_offset_y", 2)
	ann.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ann.position = Vector2(0, board_total / 2 - 30)
	ann.size = Vector2(board_total, 60)
	ann.modulate.a = 0.0
	add_child(ann)
	var tw = create_tween()
	tw.tween_property(ann, "modulate:a", 1.0, 0.3)
	tw.tween_interval(1.5)
	tw.tween_property(ann, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func():
		ann.queue_free()
		_begin_game()
	)


func _begin_game():
	# PvP 模式：不需要AI先手，只需判断是否等待对手
	if is_pvp:
		_update_ui()
		if game.current_player != player_color:
			_pvp_waiting_opponent = true
			_show_turn_notice("--- 等待对手落子 ---")
		else:
			if autopilot:
				# 棋魂对战: 自动开始托管落子
				_start_autopilot_move()
			else:
				_show_turn_notice("--- 轮到你了 ---")
		return

	# 多局模式：回放古谱到 KataGo（座子/让子 + 颜色修正）
	if is_danghu and katago and katago.is_ready:
		var games = chapter_data.get("danghu_games", [])
		var gi = GameManager.get_current_danghu_index()
		# 预置棋子（座子或让子）— 优先用单局数据
		var g_data = games[gi] if gi >= 0 and gi < games.size() else {}
		var setup = g_data.get("setup_stones", chapter_data.get("danghu_setup_stones", []))
		if setup.size() > 0:
			katago.replay_moves(setup)
		# 回放实际着手
		var color_swap = chapter_data.get("danghu_color_swap", false)
		if gi >= 0 and gi < games.size():
			var g = games[gi]
			var raw = g["moves"].slice(0, g["takeover_move"])
			var replay = []
			for m in raw:
				if color_swap:
					replay.append([m[0], m[1], 3 - m[2]])
				else:
					replay.append(m)
			katago.replay_moves(replay)
		# 回放完成后，检查轮到谁
		_update_ui()
		await get_tree().create_timer(1.5 / game_speed).timeout
		if game.current_player != player_color:
			# NPC 先手（如血泪篇让三子白先）
			ai_thinking = true
			_update_ui()
			_npc_generate_move()
		else:
			_show_turn_notice("--- 轮到你了 ---")
	elif not is_puzzle and katago and katago.is_ready:
		# AI 先手（玩家执白）
		if player_color == 2:
			ai_thinking = true
			_update_ui()
			await get_tree().create_timer(1.0 / game_speed).timeout
			if chapter_data and chapter_data.get("opponent_tengen", false):
				_play_tengen_first()
			else:
				_npc_generate_move()
		else:
			_update_ui()
			_show_turn_notice("--- 轮到你了 ---")


## ---- PvP 实时对弈 ----

func _process(delta):
	if not is_pvp or game.game_over:
		return

	# --- PvP猜先等待中: 只轮询，不计时 ---
	if _pvp_nigiri_waiting:
		if not _pvp_sse_active:
			_pvp_poll_timer += delta
			if _pvp_poll_timer >= 1.0:
				_pvp_poll_timer = 0.0
				FirebaseClient.pvp_poll_room(pvp_room_code)
		return

	# --- 计时器 ---
	var my_turn = (game.current_player == player_color) and not _pvp_waiting_opponent
	if my_turn:
		if pvp_my_in_byo:
			pvp_my_byo -= delta
			if pvp_my_byo <= 5.0 and not _pvp_tick_played:
				GameManager.play_sfx("timer_urgent")
				_pvp_tick_played = true
			elif pvp_my_byo <= 10.0 and pvp_my_byo > 5.0 and not _pvp_tick_played:
				GameManager.play_sfx("timer_tick")
				_pvp_tick_played = true
			if pvp_my_byo <= 0:
				pvp_my_byo_n -= 1
				if pvp_my_byo_n <= 0:
					# 超时判负
					_pvp_timeout_lose()
					return
				pvp_my_byo = _pvp_byo_time
				_pvp_tick_played = false
		else:
			pvp_my_main -= delta
			if pvp_my_main <= 0:
				pvp_my_main = 0
				pvp_my_in_byo = true
				pvp_my_byo = _pvp_byo_time
				_pvp_tick_played = false
		if _lbl_pvp_my_time:
			_update_pvp_timer_labels()

	# --- Fallback 轮询 (仅 SSE 断线时启用) ---
	if not _pvp_sse_active:
		_pvp_poll_timer += delta
		if _pvp_poll_timer >= 2.0:
			_pvp_poll_timer = 0.0
			FirebaseClient.pvp_poll_room(pvp_room_code)

	# --- 心跳 ---
	_pvp_heartbeat_timer += delta
	if _pvp_heartbeat_timer >= 30.0:
		_pvp_heartbeat_timer = 0.0
		FirebaseClient.pvp_heartbeat(pvp_room_code, pvp_is_host)


func _pvp_timeout_lose():
	if game.game_over:
		return
	game.game_over = true
	game.winner = 3 - player_color  # 对手赢
	var score_str = "B+T" if game.winner == 1 else "W+T"
	FirebaseClient.pvp_end_game(pvp_room_code, game.winner, "timeout", score_str)
	_pvp_handle_game_over("timeout")


func _pvp_append_move(color, pos):
	# 追加到moves字符串
	var c = "B" if color == 1 else "W"
	var m = ""
	if pos == Vector2i(-1, -1):
		m = "%s:P" % c
	elif pos == Vector2i(-2, -2):
		m = "%s:R" % c
	else:
		m = "%s:%d,%d" % [c, pos.x, pos.y]
	if pvp_moves_string != "":
		pvp_moves_string += ";"
	pvp_moves_string += m
	_pvp_seq += 1


func _pvp_upload_current_state():
	_pvp_uploading = true
	var my_time_ms = 0
	var my_byo = pvp_my_byo_n
	if pvp_my_in_byo:
		my_time_ms = int(pvp_my_byo * 1000)
	else:
		my_time_ms = int(pvp_my_main * 1000)
	# 注意: 用 _pvp_applied_count 而非 game.move_count
	# 因为 game.move_count 只计落子不计虚手(pass)，会导致对手轮询错过虚手
	FirebaseClient.pvp_upload_move(
		pvp_room_code, pvp_moves_string, _pvp_applied_count,
		game.current_player, my_time_ms, my_byo, _pvp_seq, pvp_is_host
	)


func _on_pvp_upload_done(success):
	_pvp_uploading = false


func _on_pvp_sse_data(full_data):
	# SSE 推送到达 — 直接转发给现有的 poll handler
	if full_data == null or full_data.is_empty():
		return
	_on_pvp_poll(full_data)


func _on_pvp_sse_error():
	# SSE 断线 — 启用 fallback 轮询
	_pvp_sse_active = false
	_pvp_poll_timer = 0.0
	# 连接 fallback 轮询信号 (如果未连接)
	if not FirebaseClient.pvp_room_polled.is_connected(_on_pvp_poll):
		FirebaseClient.pvp_room_polled.connect(_on_pvp_poll)


func _on_pvp_poll(room_data):
	if room_data == null or room_data.is_empty():
		return
	# PvP猜先: host等待guest上传host_color
	if _pvp_nigiri_waiting:
		var hc = int(room_data.get("host_color", 0))
		if hc > 0:
			_pvp_nigiri_waiting = false
			player_color = hc
			GameManager.player_color = hc
			if _pvp_nigiri_overlay:
				_pvp_nigiri_overlay.queue_free()
				_pvp_nigiri_overlay = null
			_show_color_announcement()
		return
	# 检查对方是否认输/超时
	var status = room_data.get("status", "")
	var winner = int(room_data.get("winner", 0))
	var end_reason = room_data.get("end_reason", "")
	if status == "finished" and winner > 0:
		if not game.game_over:
			game.game_over = true
			game.winner = winner
			_pvp_handle_game_over(end_reason)
		return

	# 检查新落子
	var server_count = int(room_data.get("move_count", 0))
	if server_count <= _pvp_applied_count:
		# 更新对手时间
		_pvp_sync_opp_time(room_data)
		return

	# 有新手 — 解析并执行
	var moves_str = room_data.get("moves", "")
	var parts = moves_str.split(";")
	for i in range(_pvp_applied_count, parts.size()):
		var mv = parts[i].strip_edges()
		if mv == "":
			continue
		var colon = mv.find(":")
		if colon < 0:
			continue
		var c_str = mv.substr(0, colon)
		var coord = mv.substr(colon + 1)
		var color = 1 if c_str == "B" else 2

		if coord == "P":
			# 虚手
			game.pass_turn(color)
			GameManager.play_sfx("pass_move")
			if katago and katago.is_ready:
				katago.play_pass(color)
		elif coord == "R":
			# 认输
			game.resign(color)
			_pvp_applied_count = parts.size()
			pvp_moves_string = moves_str
			_pvp_handle_game_over("resign")
			return
		else:
			var comma = coord.find(",")
			if comma > 0:
				var cx = int(coord.substr(0, comma))
				var cy = int(coord.substr(comma + 1))
				var cap_before = game.captured[color]
				game.try_place_stone(cx, cy, color)
				if game.captured[color] > cap_before:
					GameManager.play_sfx("stone_capture")
				else:
					GameManager.play_sfx("stone_place")
				if katago and katago.is_ready:
					katago.play_move(Vector2i(cx, cy), color)

	_pvp_applied_count = parts.size()
	pvp_moves_string = moves_str
	_pvp_seq = int(room_data.get("seq", _pvp_seq))
	_pvp_sync_opp_time(room_data)

	if game.game_over:
		_pvp_handle_game_over("score")
		return

	# 检查是否轮到自己 — 必须在 _update_ui() 之前设置 _pvp_waiting_opponent
	if game.current_player == player_color:
		_pvp_waiting_opponent = false
		_pvp_tick_played = false
		if pvp_my_in_byo:
			pvp_my_byo = _pvp_byo_time  # 读秒重置

	queue_redraw()
	_update_ui()

	if game.current_player == player_color:
		if autopilot:
			# 托管模式：自动继续下棋 (不启动胜率分析，避免与genmove冲突)
			_start_autopilot_move()
		else:
			_show_turn_notice("--- 轮到你了 ---")
			# 胜率分析 — 仅手动模式(托管在 _on_autopilot_move 中自行分析)，客观评估
			if katago and katago.is_ready:
				_silent_analysis = true
				_silent_analysis_color = game.current_player
				katago.start_analysis(game.current_player, 1, true, true)


func _pvp_sync_opp_time(room_data):
	var key_time = "guest_time_ms" if pvp_is_host else "host_time_ms"
	var key_byo = "guest_byo_periods" if pvp_is_host else "host_byo_periods"
	var opp_ms = int(room_data.get(key_time, 0))
	var opp_byo = int(room_data.get(key_byo, 3))
	pvp_opp_byo_n = opp_byo
	if opp_ms > 0 and opp_byo < 3:
		pvp_opp_in_byo = true
		pvp_opp_byo = opp_ms / 1000.0
		pvp_opp_main = 0
	elif opp_ms > 0:
		pvp_opp_main = opp_ms / 1000.0
	queue_redraw()


func _pvp_handle_game_over(reason):
	if _pvp_game_ending:
		return
	_pvp_game_ending = true
	_update_ui()
	queue_redraw()
	game_ended.emit(game.winner, reason, {})

	var score_str = ""
	if reason == "resign":
		score_str = "黑胜(白认输)" if game.winner == 1 else "白胜(黑认输)"
	elif reason == "timeout":
		score_str = "黑胜(白超时)" if game.winner == 1 else "白胜(黑超时)"
	elif reason == "score" and katago and katago.is_ready:
		katago.request_final_score()
		var result_text = await katago.score_calculated
		# 解析胜方
		if result_text.begins_with("B"):
			game.winner = 1
		elif result_text.begins_with("W"):
			game.winner = 2
		# SGF结果转中文
		if result_text == "B+R":
			score_str = "黑胜(白认输)"
		elif result_text == "W+R":
			score_str = "白胜(黑认输)"
		elif result_text.begins_with("B+"):
			score_str = "黑胜%s目" % result_text.substr(2)
		elif result_text.begins_with("W+"):
			score_str = "白胜%s目" % result_text.substr(2)
		else:
			score_str = result_text
		# 上传
		FirebaseClient.pvp_end_game(pvp_room_code, game.winner, "score", score_str)

	GameManager.last_result = {
		"winner": game.winner,
		"reason": reason,
		"scores": {},
		"is_pvp": true,
		"pvp_opponent": GameManager.pvp_opponent_name,
		"pvp_score_str": score_str,
	}

	await get_tree().create_timer(2.0).timeout
	if katago:
		katago.stop_engine()
	GameManager.pvp_active = false
	get_tree().change_scene_to_file("res://scenes/result/game_result.tscn")


## ---- 回合提示动画 ----

func _show_turn_notice(text):
	if _turn_notice:
		_turn_notice.queue_free()
	var board_total = (board_size - 1) * cell_size + margin * 2
	_turn_notice = Label.new()
	_turn_notice.text = text
	_turn_notice.add_theme_font_override("font", ThemeDB.fallback_font)
	_turn_notice.add_theme_font_size_override("font_size", 32)
	_turn_notice.add_theme_color_override("font_color", UITheme.TEXT_DARK_INK)
	_turn_notice.add_theme_color_override("font_shadow_color", Color(1.0, 0.98, 0.9, 0.7))
	_turn_notice.add_theme_constant_override("shadow_offset_x", 2)
	_turn_notice.add_theme_constant_override("shadow_offset_y", 2)
	_turn_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_turn_notice.position = Vector2(0, board_total / 2 - 20)
	_turn_notice.size = Vector2(board_total, 50)
	_turn_notice.modulate.a = 0.0
	add_child(_turn_notice)
	var tw = create_tween()
	tw.tween_property(_turn_notice, "modulate:a", 1.0, 0.25)
	tw.tween_interval(1.2)
	tw.tween_property(_turn_notice, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func():
		if _turn_notice:
			_turn_notice.queue_free()
			_turn_notice = null
	)


## ---- 获取NPC难度（支持多局梯度 + ch4棋魂难度）----

func _get_npc_difficulty():
	if chapter_data == null:
		return ""
	# ch4: 使用玩家棋魂属性设置NPC参数
	if chapter_data.get("use_qihun_difficulty", false):
		if katago:
			katago.set_soul_params(GameManager.soul_attrs, game.move_count)
		return ""  # set_soul_params 已设置所有参数
	# 多局模式: 按当前局索引读取梯度难度
	var difficulties = chapter_data.get("danghu_difficulties", [])
	if difficulties.size() > 0:
		var gi = GameManager.get_current_danghu_index()
		if gi >= 0 and gi < difficulties.size():
			return difficulties[gi]
	# 默认章节难度
	return chapter_data.get("difficulty", "")


## 应用NPC AI设置(卡牌属性 > 棋魂参数 > 固定profile)
func _apply_npc_ai():
	if not katago or not chapter_data:
		return
	# 卡牌属性模式: 按阶段动态选模型+搜索量(同玩家棋魂卡机制)
	if chapter_data.has("npc_card_attrs"):
		katago.apply_npc_attrs(chapter_data["npc_card_attrs"], game.move_count, board_size)
		return
	# 走旧的 profile 系统
	var diff = _get_npc_difficulty()
	if diff != "":
		katago.set_difficulty(diff)


## NPC走一手: 应用阶段AI → 设定思考计时 → 生成落子
func _npc_generate_move():
	_apply_npc_ai()
	_ai_think_start = Time.get_ticks_msec()
	katago.generate_move(GameManager.get_opponent_color())


## ---- 棋魂辅助（求助建议 + 托管代下）----

func _start_autopilot_move():
	# 棋魂托管：用出战卡代替玩家落子
	if game.game_over or not katago or not katago.is_ready or not autopilot:
		return

	# 找第一个有剩余次数的卡
	var card_id = ""
	for cid in battle_cards:
		if battle_charges.get(cid, 0) > 0:
			card_id = cid
			break

	if card_id == "":
		# 所有卡次数用尽，关闭托管
		autopilot = false
		_update_ui()
		_update_card_buttons()
		_show_turn_notice("--- 棋魂力尽 · 请自行落子 ---")
		return

	battle_charges[card_id] -= 1
	_current_hint_card = card_id
	ai_thinking = true
	var card = CardDataScript.get_card(card_id)
	katago.set_difficulty(card["profile"] if card else "preaz_15k")
	katago.apply_card_attrs(card_id, game.move_count, board_size)
	# 棋魂托管不认输 — 临时禁用 resign
	katago._send_command("kata-set-param resignThreshold -1.0")
	_ai_think_start = Time.get_ticks_msec()
	katago.generate_move(player_color)
	_update_card_buttons()
	_update_ui()


func _on_autopilot_move(pos):
	# 棋魂托管落子完成 — 恢复认输阈值
	katago._send_command("kata-set-param resignThreshold -0.95")
	ai_thinking = false
	var color = player_color
	var actual_pos = pos
	# genmove 已在 KataGo 内部落子，不需要再发 play 命令
	# resignThreshold=-1.0 已禁止认输，此处不会收到resign；pass正常处理
	if pos == Vector2i(-1, -1) or pos == Vector2i(-2, -2):
		game.pass_turn(color)
		GameManager.play_sfx("pass_move")
		actual_pos = Vector2i(-1, -1)
	else:
		var cap_before = game.captured[color]
		var error = game.try_place_stone(pos.x, pos.y, color)
		if error != "":
			# 极少见: go_game规则与KataGo不一致，本地改为pass
			# KataGo已落子无法撤回，发undo保持同步
			game.pass_turn(color)
			actual_pos = Vector2i(-1, -1)
			if katago:
				katago._send_command("undo")
				katago.play_pass(color)
		else:
			if game.captured[color] > cap_before:
				GameManager.play_sfx("stone_capture")
			else:
				GameManager.play_sfx("stone_place")

	queue_redraw()
	_update_ui()
	_update_card_buttons()

	if is_pvp:
		# PvP托管: 上传落子 + 等待对手
		_pvp_append_move(color, actual_pos)
		_pvp_applied_count += 1
		if pvp_my_in_byo:
			pvp_my_byo = _pvp_byo_time
		_pvp_tick_played = false
		_pvp_upload_current_state()
		if game.game_over:
			_pvp_handle_game_over("score")
			return
		_pvp_waiting_opponent = true
		_show_turn_notice("--- 等待对手落子 ---")
		_update_ui()
		if katago and katago.is_ready:
			_silent_analysis = true
			_silent_analysis_color = game.current_player
			katago.start_analysis(game.current_player, 1, true, true)
		return

	if game.game_over:
		_handle_game_over("score")
		return

	# 托管继续：让NPC走
	if autopilot:
		ai_thinking = true
		_update_ui()
		_npc_generate_move()


func _on_analysis_received(cands):
	# 静默分析：只更新胜率
	if _silent_analysis:
		_silent_analysis = false
		if cands.size() > 0:
			var wr = cands[0].get("winrate", 0.5)
			var sl = cands[0].get("scoreLead", 0.0)
			# kata-analyze 返回的是 _silent_analysis_color 的视角，转换为玩家视角
			if _silent_analysis_color != player_color and _silent_analysis_color > 0:
				wr = 1.0 - wr
				sl = -sl
			winrate_history.append({"move": game.move_count, "winrate": wr, "scoreLead": sl})
			# 控分模式：更新皇帝心情 (基于目数差)
			if is_controlled_loss and mood_label:
				_update_mood(sl)
			queue_redraw()
		return

	# 求助棋魂：显示建议
	ai_thinking = false
	GameManager._current_analysis_card = ""
	if cands.size() == 0:
		_update_ui()
		_update_card_buttons()
		return

	var best_wr = cands[0].get("winrate", 0.5)
	var best_sl = cands[0].get("scoreLead", 0.0)
	winrate_history.append({"move": game.move_count, "winrate": best_wr, "scoreLead": best_sl})

	hint_moves = []
	for i in range(min(3, cands.size())):
		var pos = cands[i].get("pos", Vector2i(-1, -1))
		if pos.x >= 0:
			hint_moves.append(pos)
	showing_hint = hint_moves.size() > 0
	queue_redraw()
	_update_ui()
	_update_card_buttons()
	if showing_hint:
		var hint_card = CardDataScript.get_card(_current_hint_card)
		var hint_name = hint_card["name"] if hint_card else "棋魂"
		_show_turn_notice("--- %s建议 · 请落子 ---" % hint_name)


## ---- 模仿棋 (Ch4) ----

func _play_mirror_move():
	var last = game.last_move
	if last.x < 0:
		_end_mirror_phase()
		return

	var mx = board_size - 1 - last.x
	var my = board_size - 1 - last.y

	# 检查镜像位置是否可用
	if mx < 0 or mx >= board_size or my < 0 or my >= board_size:
		_end_mirror_phase()
		return
	if game.board[mx][my] != 0:
		_end_mirror_phase()
		return

	var opp = GameManager.get_opponent_color()
	var error = game.try_place_stone(mx, my, opp)
	if error != "":
		_end_mirror_phase()
		return

	# 镜像成功
	GameManager.play_sfx("stone_place")
	katago.play_move(Vector2i(mx, my), opp)
	mirror_moves_remaining -= 1
	if mirror_moves_remaining <= 0:
		is_mirror = false

	ai_thinking = false
	queue_redraw()
	_update_ui()

	if is_mirror:
		_lbl_info.text = "棋魂模仿了你的棋……"

	if game.game_over:
		_handle_game_over("score")
		return

	# 模仿棋结束后恢复正常对弈
	if not is_mirror:
		_show_turn_notice("--- 棋魂觉醒 · 真正的对弈开始 ---")
		await get_tree().create_timer(0.5 / game_speed).timeout
		# 轮到玩家或NPC
		if game.current_player == player_color:
			_show_turn_notice("--- 轮到你了 ---")
		else:
			_npc_generate_move()
			ai_thinking = true
			_update_ui()
	else:
		await get_tree().create_timer(0.5 / game_speed).timeout
		# 镜像继续：等NPC下一手
		_npc_generate_move()
		ai_thinking = true
		_update_ui()


func _end_mirror_phase():
	is_mirror = false
	mirror_moves_remaining = 0
	ai_thinking = false
	_update_ui()
	_show_turn_notice("--- 棋魂觉醒 · 真正的对弈开始 ---")
	await get_tree().create_timer(0.8 / game_speed).timeout
	# 恢复正常对弈
	if game.current_player == player_color:
		_show_turn_notice("--- 轮到你了 ---")
	else:
		_npc_generate_move()
		ai_thinking = true
		_update_ui()


## ---- 彩棋赌棋模式 ----

func _update_gambling_balance():
	if not is_gambling:
		return
	var new_player_cap = game.captured[player_color]
	var new_opp_cap = game.captured[GameManager.get_opponent_color()]
	if new_player_cap > gambling_player_captures:
		var diff = new_player_cap - gambling_player_captures
		gambling_balance += diff * gambling_config.get("capture_earn", 1)
		gambling_player_captures = new_player_cap
	if new_opp_cap > gambling_opponent_captures:
		var diff = new_opp_cap - gambling_opponent_captures
		gambling_balance -= diff * gambling_config.get("capture_lose", 1)
		gambling_opponent_captures = new_opp_cap


## ---- "人"字占点模式 ----

func _count_ren_occupied():
	var count = 0
	for pt in ren_target_points:
		if pt.x < board_size and pt.y < board_size and game.board[pt.x][pt.y] == player_color:
			count += 1
	return count


func _draw_ren_markers():
	for pt in ren_target_points:
		if pt.x >= board_size or pt.y >= board_size:
			continue
		var pos = _board_to_screen(pt.x, pt.y)
		if game.board[pt.x][pt.y] == 0:
			# 空位：浅色圆点标记
			draw_circle(pos, stone_radius * 0.25, Color(0.65, 0.5, 0.25, 0.35))
		elif game.board[pt.x][pt.y] == player_color:
			# 己方棋子在目标点：金色光环
			draw_arc(pos, stone_radius + 3, 0, TAU, 32, Color(0.85, 0.65, 0.15, 0.6), 2.5)


func _parse_katago_score(result_text):
	# 解析 KataGo final_score 结果 "B+5.5" / "W+3.5" / "0"
	# 返回 {"black": X, "white": Y, "result_text": "B+5.5"}
	var scores = {"black": 0.0, "white": 0.0, "result_text": result_text}
	if result_text.begins_with("B+"):
		var diff = result_text.substr(2).to_float()
		scores["black"] = diff
		scores["white"] = 0.0
	elif result_text.begins_with("W+"):
		var diff = result_text.substr(2).to_float()
		scores["black"] = 0.0
		scores["white"] = diff
	return scores


func _handle_game_over(reason):
	var scores = {}
	if reason == "score":
		katago.request_final_score()
		var result_text = await katago.score_calculated
		scores = _parse_katago_score(result_text)
		if result_text.begins_with("B"):
			game.winner = 1
		elif result_text.begins_with("W"):
			game.winner = 2

	# 控分模式：特殊胜负判定
	var controlled_loss_success = null
	if is_controlled_loss and reason == "resign":
		# 乾隆认输 = 你赢太多了，失败
		controlled_loss_success = false
	elif is_controlled_loss and reason == "score":
		var emperor_score = scores.get("black", 0)  # 乾隆执黑
		var player_score = scores.get("white", 0)    # 施襄夏执白
		var diff = emperor_score - player_score       # >0 = 皇帝赢
		if diff >= 0.5 and diff <= max_point_diff:
			# 成功：皇帝小赢
			controlled_loss_success = true
			game.winner = 1  # 黑方(皇帝)赢
		elif diff > max_point_diff:
			# 失败：输太多了
			controlled_loss_success = false
			game.winner = 1
		else:
			# 失败：赢了皇帝 or 平局差距不对
			controlled_loss_success = false
			game.winner = 2

	_update_ui()
	queue_redraw()
	game_ended.emit(game.winner, reason, scores)

	GameManager.last_result = {
		"winner": game.winner,
		"reason": reason,
		"scores": scores,
	}
	if controlled_loss_success != null:
		GameManager.last_result["controlled_loss_success"] = controlled_loss_success
	if is_ren_pattern:
		GameManager.last_result["ren_pattern_achieved"] = (game.winner == player_color) and (_count_ren_occupied() >= ren_required)
		# 保存棋盘快照供动画使用
		var board_copy = []
		for x in range(board_size):
			var row = []
			for y in range(board_size):
				row.append(game.board[x][y])
			board_copy.append(row)
		GameManager.last_result["board_state"] = board_copy
		GameManager.last_result["player_color"] = player_color

	# 彩棋结算
	if is_gambling:
		var player_won = (game.winner == player_color)
		if player_won:
			gambling_balance += gambling_config.get("win_bonus", 0)
		else:
			gambling_balance -= gambling_config.get("lose_penalty", 0)
		if gambling_balance > 0:
			GameManager.add_gold(gambling_balance)
		GameManager.last_result["is_gambling"] = true
		GameManager.last_result["gambling_balance"] = gambling_balance
		GameManager.last_result["gambling_player_captures"] = gambling_player_captures
		GameManager.last_result["gambling_opponent_captures"] = gambling_opponent_captures
		GameManager.last_result["gambling_config"] = gambling_config

	await get_tree().create_timer(2.0 / game_speed).timeout
	if katago:
		katago.stop_engine()
	get_tree().change_scene_to_file("res://scenes/result/game_result.tscn")


func _update_mood(sl):
	# sl = 玩家(白方)的领先目数. 负值 = 皇帝(黑方)领先
	# 目标：让皇帝赢1-5目 → sl 应在 -5 ~ -1 之间
	if not mood_label:
		return
	if sl > 3:
		mood_label.text = "皇帝心情：面色铁青——你领先约%d目！" % maxi(1, int(round(abs(sl))))
		mood_label.add_theme_color_override("font_color", UITheme.CLR_DEFEAT)
	elif sl > 0:
		mood_label.text = "皇帝心情：微蹙眉头——朕似乎没有优势"
		mood_label.add_theme_color_override("font_color", UITheme.CLR_GOLD)
	elif sl >= -6:
		mood_label.text = "皇帝心情：龙颜舒展——朕领先约%d目" % maxi(1, int(round(abs(sl))))
		mood_label.add_theme_color_override("font_color", UITheme.CLR_VICTORY)
	elif sl >= -12:
		mood_label.text = "皇帝心情：得意忘形——差距是否太大？"
		mood_label.add_theme_color_override("font_color", UITheme.CLR_GOLD)
	else:
		mood_label.text = "皇帝心情：疑虑——输得太假了"
		mood_label.add_theme_color_override("font_color", UITheme.CLR_DEFEAT)


func _update_ui():
	# 状态文字 (右侧 Labels)
	if game.game_over:
		var winner_str = "黑方" if game.winner == 1 else "白方"
		_lbl_info.text = "对局结束 - %s胜" % winner_str
	elif is_puzzle:
		_lbl_info.text = "残局：请找到「神之一手」"
	elif showing_hint:
		_lbl_info.text = "棋魂建议 — 点击落子"
	elif is_pvp and _pvp_waiting_opponent:
		_lbl_info.text = "等待 %s 落子..." % GameManager.pvp_opponent_name
	elif ai_thinking:
		if autopilot and game.current_player == player_color:
			var ap_card = CardDataScript.get_card(_current_hint_card)
			var ap_name = ap_card["name"] if ap_card else "棋魂"
			_lbl_info.text = "%s托管中..." % ap_name
		elif _current_hint_card != "":
			var hc = CardDataScript.get_card(_current_hint_card)
			var hc_name = hc["name"] if hc else "棋魂"
			_lbl_info.text = "%s分析中..." % hc_name
		else:
			_lbl_info.text = "%s思考中..." % GameManager.current_npc
	else:
		var turn_str = "黑方" if game.current_player == 1 else "白方"
		var opp_name = GameManager.pvp_opponent_name if is_pvp else GameManager.current_npc
		var is_you = " (你)" if game.current_player == player_color else " (%s)" % opp_name
		_lbl_info.text = "当前: %s%s" % [turn_str, is_you]

	_lbl_move.text = "手数: %d" % game.move_count
	_lbl_capture.text = "提子 黑:%d 白:%d" % [game.captured[1], game.captured[2]]

	if is_puzzle:
		_lbl_color.text = "● 黑先"
	else:
		var p_sym = "●" if player_color == 1 else "○"
		var o_sym = "○" if player_color == 1 else "●"
		var p_name = "黑方" if player_color == 1 else "白方"
		var you = GameManager.player_name if GameManager.player_name != "" else "你"
		_lbl_color.text = "%s: %s %s | %s: %s %s" % [you, p_sym, p_name, GameManager.current_npc, o_sym, "白方" if player_color == 1 else "黑方"]

	if is_pvp:
		_lbl_mode.text = "模式: 好友约战"
	elif is_gambling:
		var prefix = "+" if gambling_balance >= 0 else ""
		var multi_tag = " ×%d" % GameManager.gambling_bet_multi if GameManager.gambling_bet_multi > 1 else ""
		_lbl_mode.text = "彩棋%s | 银两: %s%d" % [multi_tag, prefix, gambling_balance]
	elif is_puzzle:
		_lbl_mode.text = "模式: 残局挑战"
	elif is_ren_pattern:
		_lbl_mode.text = "占点: %d/%d | 胜利条件: 赢棋" % [_count_ren_occupied(), ren_required]
	elif is_controlled_loss:
		_lbl_mode.text = "模式: 和棋挑战"
	elif autopilot:
		_lbl_mode.text = "模式: 棋魂托管"
	else:
		_lbl_mode.text = "模式: 手动对弈"

	# 模式标签颜色
	if _lbl_mode:
		var mc = UITheme.CLR_MODE
		if is_pvp:
			mc = UITheme.CLR_ACCENT
		elif is_gambling:
			mc = UITheme.CLR_GOLD
		elif autopilot:
			mc = UITheme.CLR_INTERVENE
		_lbl_mode.add_theme_color_override("font_color", mc)

	# 按钮状态
	if pass_btn:
		if autopilot or is_puzzle:
			pass_btn.disabled = true
		elif is_pvp:
			pass_btn.disabled = game.game_over or _pvp_waiting_opponent or _pvp_uploading or game.current_player != player_color
		else:
			pass_btn.disabled = game.game_over or ai_thinking or game.current_player != player_color
	if resign_btn:
		resign_btn.disabled = game.game_over or is_puzzle

	# 出战卡按钮 + 托管按钮
	var pvp_no_qihun = is_pvp and not chapter_data.get("allow_qihun", true)
	var hide_cards = is_puzzle or is_controlled_loss or is_ren_pattern or pvp_no_qihun
	if _lbl_stats:
		_lbl_stats.visible = not pvp_no_qihun
	for btn in _card_buttons:
		btn.visible = not hide_cards
	if autopilot_btn:
		if hide_cards:
			autopilot_btn.visible = false
		else:
			autopilot_btn.visible = true
			var has_any_charge = false
			for cid in battle_cards:
				if battle_charges.get(cid, 0) > 0:
					has_any_charge = true
					break
			autopilot_btn.disabled = game.game_over or (not autopilot and not has_any_charge)
			autopilot_btn.text = "收回控制" if autopilot else "棋魂托管"
	if not hide_cards:
		_update_card_buttons()

	if _score_btn:
		_score_btn.visible = not is_puzzle
	if _speed_btn:
		_speed_btn.visible = not is_puzzle and not is_pvp

	# 更新 PvP 计时器 Labels
	if is_pvp and _lbl_pvp_my_time:
		_update_pvp_timer_labels()

	# 更新能力对比
	if _power_comp and not is_pvp:
		_power_comp.queue_redraw()

	queue_redraw()


## ---- 渲染 ----

func _draw():
	_draw_board_background()
	_draw_grid_lines()
	_draw_star_points()
	if is_ren_pattern:
		_draw_ren_markers()
	_draw_stones()
	_draw_last_move_marker()
	_draw_hints()
	_draw_hover()
	if is_puzzle and not puzzle_solved:
		_draw_puzzle_hint()
	if not is_puzzle and show_taiji:
		_draw_taiji()


func _get_npc_attrs():
	if chapter_data == null:
		return {}
	# 如果章节数据有 attrs，直接用
	if chapter_data.has("attrs"):
		return chapter_data["attrs"]

	# 确定基础 power
	var base_power = 0
	var difficulties = chapter_data.get("danghu_difficulties", [])
	if difficulties.size() > 0:
		var gi = GameManager.get_current_danghu_index()
		if gi >= 0 and gi < difficulties.size():
			base_power = PROFILE_POWER.get(difficulties[gi], 50)
	elif chapter_data.get("use_qihun_difficulty", false):
		base_power = mini(99, GameManager.get_soul_power())
	else:
		base_power = chapter_data.get("power", 0)
		if base_power <= 0:
			base_power = PROFILE_POWER.get(chapter_data.get("difficulty", ""), 50)

	var p = mini(99, base_power)

	# 如果有 attr_weights，按权重分配
	var weights = chapter_data.get("attr_weights", {})
	if weights.size() > 0:
		return {
			"opening": clampi(int(p * weights.get("opening", 1.0)), 1, 99),
			"midgame": clampi(int(p * weights.get("midgame", 1.0)), 1, 99),
			"endgame": clampi(int(p * weights.get("endgame", 1.0)), 1, 99),
			"calc": clampi(int(p * weights.get("calc", 1.0)), 1, 99),
			"creativity": clampi(int(p * weights.get("creativity", 1.0)), 1, 99),
		}

	return {"opening": p, "midgame": p, "endgame": p, "calc": p, "creativity": p}


func _get_player_avg_attrs():
	var result = {}
	for akey in CardDataScript.ATTR_KEYS:
		result[akey] = 0
	if battle_cards.size() == 0:
		return result
	var count = 0
	for cid in battle_cards:
		var card = CardDataScript.get_card(cid)
		if not card or not card.has("attrs"):
			continue
		count += 1
		var lv = GameManager.get_card_level(cid)
		var lv_attrs = CardDataScript.get_attrs_at_level(card, lv)
		var eq = GameManager._get_card_equip(cid)
		for akey in CardDataScript.ATTR_KEYS:
			var bv = lv_attrs.get(akey, 50)
			var eb = 0
			for eslot in eq:
				var eid = eq[eslot]
				if eid != "":
					var eitem = ItemDataScript.get_item(eid)
					if eitem:
						var elv = GameManager.get_equipment_level(eid)
						var ebonus = ItemDataScript.get_equipment_attr_bonus(eitem, elv)
						eb += ebonus.get(akey, 0)
			result[akey] += mini(99, bv + eb)
	if count > 0:
		for akey in result:
			result[akey] = roundi(float(result[akey]) / count)
	return result


func _pvp_format_time(main_s, in_byo, byo_s, byo_n):
	if in_byo:
		return "%ds ×%d" % [ceili(byo_s), byo_n]
	else:
		var total = int(main_s)
		var mm = total / 60
		var ss = total % 60
		return "%d:%02d" % [mm, ss]


func _draw_board_background():
	var total = (board_size - 1) * cell_size + margin * 2
	draw_rect(Rect2(0, 0, total, total), COLOR_BOARD)


func _draw_grid_lines():
	for i in range(board_size):
		var start_x = margin + i * cell_size
		var start_y = margin
		var end_y = margin + (board_size - 1) * cell_size
		draw_line(Vector2(start_x, start_y), Vector2(start_x, end_y), COLOR_LINE, 1.5)
		draw_line(Vector2(start_y, start_x), Vector2(end_y, start_x), COLOR_LINE, 1.5)


func _draw_star_points():
	for sp in star_points:
		var pos = _board_to_screen(sp.x, sp.y)
		draw_circle(pos, STAR_RADIUS, COLOR_LINE)


func _draw_stones():
	# 先画所有阴影
	for x in range(board_size):
		for y in range(board_size):
			if game.board[x][y] != 0:
				var pos = _board_to_screen(x, y)
				draw_circle(pos + Vector2(2, 2), stone_radius + 1, Color(0, 0, 0, 0.3))
	# 再画棋子本体
	for x in range(board_size):
		for y in range(board_size):
			if game.board[x][y] != 0:
				var pos = _board_to_screen(x, y)
				if game.board[x][y] == 1:
					# 黑子：深色底 + 高光
					draw_circle(pos, stone_radius, Color(0.05, 0.05, 0.05))
					draw_circle(pos + Vector2(-3, -3), stone_radius * 0.5, Color(0.25, 0.25, 0.28, 0.4))
					draw_circle(pos + Vector2(-2, -2), stone_radius * 0.2, Color(0.45, 0.45, 0.5, 0.3))
				else:
					# 白子：浅色底 + 边框 + 高光
					draw_circle(pos, stone_radius, Color(0.94, 0.94, 0.91))
					draw_arc(pos, stone_radius, 0, TAU, 64, Color(0.4, 0.38, 0.35), 1.5)
					draw_circle(pos + Vector2(-3, -3), stone_radius * 0.45, Color(1, 1, 1, 0.5))
					draw_circle(pos + Vector2(-2, -2), stone_radius * 0.15, Color(1, 1, 1, 0.6))


func _draw_last_move_marker():
	if game.last_move.x >= 0:
		var pos = _board_to_screen(game.last_move.x, game.last_move.y)
		var marker_color = COLOR_WHITE if game.board[game.last_move.x][game.last_move.y] == 1 else COLOR_BLACK
		draw_circle(pos, 6.0, marker_color)


func _draw_hints():
	if not showing_hint or hint_moves.size() == 0:
		return
	for bp in hint_moves:
		if bp.x < 0:
			continue
		var screen_pos = _board_to_screen(bp.x, bp.y)
		# 蓝色半透明圆表示棋魂建议
		draw_circle(screen_pos, stone_radius, COLOR_CANDIDATE)
		# 第一个建议用金色边框标注为首选
	if hint_moves.size() > 0 and hint_moves[0].x >= 0:
		var best_pos = _board_to_screen(hint_moves[0].x, hint_moves[0].y)
		draw_arc(best_pos, stone_radius + 2, 0, TAU, 32, Color(0.85, 0.65, 0.15, 0.7), 2.5)


func _draw_hover():
	if hover_pos.x < 0 or game.game_over or ai_thinking or autopilot:
		return
	if is_puzzle:
		if puzzle_solved:
			return
		if game.board[hover_pos.x][hover_pos.y] != 0:
			return
	else:
		if game.current_player != player_color:
			return
	if hover_pos.x >= 0 and hover_pos.x < board_size and hover_pos.y >= 0 and hover_pos.y < board_size:
		if game.board[hover_pos.x][hover_pos.y] != 0:
			return
		var pos = _board_to_screen(hover_pos.x, hover_pos.y)
		if game.current_player == 1:
			draw_circle(pos, stone_radius, Color(0.08, 0.08, 0.08, 0.35))
		else:
			draw_circle(pos, stone_radius, Color(0.92, 0.92, 0.88, 0.5))
			draw_arc(pos, stone_radius, 0, TAU, 48, Color(0.4, 0.38, 0.35, 0.35), 1.2)


func _draw_puzzle_hint():
	# 残局模式下画一个小标记提示区域
	var font = ThemeDB.fallback_font
	var total = (board_size - 1) * cell_size + margin * 2
	var hint_text = chapter_data.get("puzzle_data", {}).get("hint", "")
	if hint_text != "":
		draw_string(font, Vector2(total + 20, margin + 30), "提示:", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.8, 0.6, 0.3))
		# 分行显示提示
		var lines = hint_text.split("\n")
		for i in range(lines.size()):
			draw_string(font, Vector2(total + 20, margin + 55 + i * 22), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.7, 0.65, 0.5))


func _draw_taiji():
	# 页面右上角 (屏幕1280x720, Node2D偏移20,20)
	var cx = 1160.0
	var cy = 45.0
	var R = 40.0
	var N = 32
	var center = Vector2(cx, cy)

	var wr = 0.5
	if winrate_history.size() > 0:
		wr = winrate_history[-1]["winrate"]
	# wr 是玩家方胜率，转换为黑方胜率
	var black_wr = wr if player_color == 1 else 1.0 - wr

	# 50-50时纯黑纯白；黑赢→白方变灰；白赢→黑方变灰
	var dark_val = clampf(1.0 - 2.0 * black_wr, 0.0, 1.0) * 0.5
	var light_val = 1.0 - clampf(2.0 * black_wr - 1.0, 0.0, 1.0) * 0.5
	var dark_color = Color(dark_val, dark_val, dark_val)
	var light_color = Color(light_val, light_val, light_val)

	var upper_c = center + Vector2(0, -R / 2.0)
	var lower_c = center + Vector2(0, R / 2.0)

	draw_circle(center, R, light_color)

	var left_points = PackedVector2Array()
	for i in range(N + 1):
		var angle = PI / 2.0 + PI * float(i) / N
		left_points.append(center + Vector2(cos(angle), sin(angle)) * R)
	draw_polygon(left_points, PackedColorArray([dark_color]))

	var upper_points = PackedVector2Array()
	for i in range(N + 1):
		var angle = -PI / 2.0 + PI * float(i) / N
		upper_points.append(upper_c + Vector2(cos(angle), sin(angle)) * R / 2.0)
	draw_polygon(upper_points, PackedColorArray([dark_color]))

	var lower_points = PackedVector2Array()
	for i in range(N + 1):
		var angle = PI / 2.0 + PI * float(i) / N
		lower_points.append(lower_c + Vector2(cos(angle), sin(angle)) * R / 2.0)
	draw_polygon(lower_points, PackedColorArray([light_color]))

	var eye_r = R / 7.0
	draw_circle(upper_c, eye_r, dark_color)
	draw_circle(lower_c, eye_r, light_color)

	draw_arc(center, R, 0, TAU, 64, Color(0.3, 0.25, 0.15), 2.0)

	var font = ThemeDB.fallback_font
	var side = "黑" if player_color == 1 else "白"
	var wr_text = "%s %d%%" % [side, int(wr * 100)]
	draw_string(font, Vector2(cx - 22, cy + R + 16), wr_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.8, 0.75, 0.5))
	# 目差
	var sl = 0.0
	if winrate_history.size() > 0:
		sl = winrate_history[-1].get("scoreLead", 0.0)
	var sl_text = ""
	if sl > 0:
		sl_text = "领先%.1f目" % sl
	elif sl < 0:
		sl_text = "落后%.1f目" % (-sl)
	else:
		sl_text = "领先0.0目"
	draw_string(font, Vector2(cx - 30, cy + R + 32), sl_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.65, 0.6, 0.45))



## ---- 坐标转换 ----

func _board_to_screen(x, y):
	return Vector2(margin + y * cell_size, margin + x * cell_size)


func _screen_to_board(screen_pos):
	var local = screen_pos - global_position
	var fx = (local.y - margin + cell_size * 0.5) / cell_size
	var fy = (local.x - margin + cell_size * 0.5) / cell_size
	var bx = int(fx)
	var by = int(fy)
	if bx >= 0 and bx < board_size and by >= 0 and by < board_size:
		var center = _board_to_screen(bx, by)
		if (screen_pos - global_position).distance_to(center) < cell_size * 0.45:
			return Vector2i(bx, by)
	return Vector2i(-1, -1)


func _exit_tree():
	if is_pvp:
		# 停止SSE监听
		if _pvp_listener and is_instance_valid(_pvp_listener):
			_pvp_listener.stop()
			_pvp_listener = null
		# 断开Firebase信号
		if FirebaseClient.pvp_room_polled.is_connected(_on_pvp_poll):
			FirebaseClient.pvp_room_polled.disconnect(_on_pvp_poll)
		if FirebaseClient.pvp_move_uploaded.is_connected(_on_pvp_upload_done):
			FirebaseClient.pvp_move_uploaded.disconnect(_on_pvp_upload_done)
		# 如果游戏还没结束且已确定颜色，认输
		if not game.game_over and player_color > 0 and not _pvp_nigiri_waiting:
			game.resign(player_color)
			_pvp_append_move(player_color, Vector2i(-2, -2))
			_pvp_applied_count += 1
			FirebaseClient.pvp_upload_move(
				pvp_room_code, pvp_moves_string, _pvp_applied_count,
				game.current_player, 0, 0, _pvp_seq, pvp_is_host
			)
			var score_str = "B+R" if game.winner == 1 else "W+R"
			FirebaseClient.pvp_end_game(pvp_room_code, game.winner, "resign", score_str)
		GameManager.pvp_active = false
