extends Node2D

## 棋魂塔 — 纯棋魂卡自动挑战
## 选择棋魂卡后，卡牌全自动对弈逐层递增难度的NPC

const GoGameScript = preload("res://scripts/go_game.gd")
const KataGoScript = preload("res://scripts/katago_engine.gd")
const CardDataScript = preload("res://scripts/card_data.gd")
const ItemDataScript = preload("res://scripts/item_data.gd")
const CardSelectPopup = preload("res://scenes/ui/card_select_popup.gd")
const UITheme = preload("res://scripts/ui_theme.gd")

# 三塔各300层 — 程序生成, 每个NPC有五项属性
var FLOORS_9 = []
var FLOORS_13 = []
var FLOORS_19 = []
var FLOORS = []  # 当前塔的引用
var current_tower = "9"  # "9" / "13" / "19"
const TOWER_LABELS = {"9": "九路塔", "13": "十三路塔", "19": "十九路塔"}
const TOWER_KEYS = ["9", "13", "19"]

const _PROFILES = [
	"preaz_20k","preaz_15k","preaz_14k","preaz_13k","preaz_12k",
	"preaz_11k","preaz_10k","preaz_9k","preaz_8k","preaz_7k",
	"preaz_6k","preaz_5k","preaz_4k","preaz_3k","preaz_2k",
	"preaz_1k","preaz_1d","preaz_2d","preaz_3d","preaz_4d",
	"preaz_5d","preaz_6d","preaz_7d","preaz_8d","preaz_9d",
]
const _NPC_PLACES_9 = [
	"街边","茶馆","书院","私塾","集市","城门","渡口","酒楼",
	"驿站","庙会","码头","县衙","客栈","药铺","学堂","官道",
	"山村","水乡","古镇","禅寺",
]
const _NPC_TITLES_9 = ["棋客","学子","先生","书生","居士","隐士","游人","过客","好手","门生"]
const _NPC_PLACES_13 = [
	"华山","泰山","衡山","嵩山","恒山","青城","峨眉","武当",
	"少林","昆仑","天山","终南","五台","九华","龙虎","太白",
	"崆峒","点苍","雁荡","罗浮",
]
const _NPC_TITLES_13 = ["棋手","剑客","名士","高手","长老","真人","掌门","护法","前辈","散人"]
const _NPC_PLACES_19 = [
	"蓬莱","瑶池","天宫","紫霄","玉虚","太清","灵霄","九霄",
	"洪荒","太虚","无极","星辰","天元","龙渊","凤凰","麒麟",
	"玄武","朱雀","青龙","白虎",
]
const _NPC_TITLES_19 = ["仙人","棋仙","棋圣","棋神","棋帝","真君","上仙","天尊","化身","守护"]

# 属性偏重模式 (5种风格循环)
const _ATTR_STYLES = [
	{"opening": 1.15,"midgame": 0.95,"endgame": 0.90,"calc": 1.05,"creativity": 0.95},  # 布局型
	{"opening": 0.90,"midgame": 1.15,"endgame": 0.95,"calc": 1.05,"creativity": 0.95},  # 中盘型
	{"opening": 0.95,"midgame": 0.90,"endgame": 1.15,"calc": 1.05,"creativity": 0.95},  # 官子型
	{"opening": 0.95,"midgame": 1.00,"endgame": 0.95,"calc": 1.15,"creativity": 0.95},  # 计算型
	{"opening": 0.95,"midgame": 0.95,"endgame": 0.95,"calc": 0.95,"creativity": 1.20},  # 灵性型
]

func _generate_floors():
	var towers = [
		{"arr": FLOORS_9, "bs": 9, "places": _NPC_PLACES_9, "titles": _NPC_TITLES_9, "gold_min": 10, "gold_max": 250},
		{"arr": FLOORS_13, "bs": 13, "places": _NPC_PLACES_13, "titles": _NPC_TITLES_13, "gold_min": 15, "gold_max": 400},
		{"arr": FLOORS_19, "bs": 19, "places": _NPC_PLACES_19, "titles": _NPC_TITLES_19, "gold_min": 20, "gold_max": 500},
	]
	for t in towers:
		var rng = RandomNumberGenerator.new()
		rng.seed = 20250304 + t["bs"]  # 每塔不同种子
		for i in range(300):
			var fn = i + 1
			var pi = clampi(i * (_PROFILES.size() - 1) / 299, 0, _PROFILES.size() - 1)
			var avg = 12.0 + i * 85.0 / 299.0
			var style = _ATTR_STYLES[(i + rng.randi_range(0, 2)) % _ATTR_STYLES.size()]
			var attrs = {}
			for k in ["opening","midgame","endgame","calc","creativity"]:
				var v = avg * style[k] + rng.randf_range(-3.0, 3.0)
				attrs[k] = clampi(int(v), 1, 99)
			var npc = t["places"][i % t["places"].size()] + t["titles"][(i / t["places"].size()) % t["titles"].size()]
			var gold = t["gold_min"] + i * (t["gold_max"] - t["gold_min"]) / 299
			var iron = 0
			if fn % 25 == 0:
				iron = 5 + fn / 25 * 3
			t["arr"].append({"bs":t["bs"],"profile":_PROFILES[pi],"npc":npc,"gold":gold,"iron":iron,"attrs":attrs})

# 视图状态
var view = "select"  # "select" | "battle" | "result"
var selected_floor = 0
# 三阶段棋魂卡: [布局, 中盘, 官子]
var selected_cards = ["", "", ""]
const PHASE_NAMES = ["布局", "中盘", "官子"]
const PHASE_COLORS = [
	Color(0.2, 0.4, 0.7),   # 布局蓝
	Color(0.7, 0.25, 0.2),  # 中盘红
	Color(0.15, 0.55, 0.25), # 官子绿
]

# 卡牌选择弹窗
var _card_select_canvas = null

# 战斗状态
var go_game = null
var katago = null
var katago_ready = false
var card_color = 1  # 棋魂卡执黑
var npc_color = 2
var whose_turn = 0
var battle_over = false
var battle_result = ""  # "win" | "lose"
var game_speed = 2.0
var battle_mode = "fast"  # "fast" = 毫不等待, "watch" = 观棋(1s/speed含思考)
var _ai_think_start = 0
var awaiting_score = false
var max_moves = 200  # 超时保护
var current_phase = ""  # 当前阶段 (for display)
var is_new_clear = false  # 本局是否首次通关 (决定是否发奖励)
var record_saved = false  # 棋谱是否已保存
var battle_score_text = ""  # KataGo 返回的原始结果 (如 "B+12.5")
var _npc_resign_count = 0  # NPC连续低胜率手数(手动认输判定)

# 胜率追踪 (太极 + 阶段目差)
var winrate_history = []  # [{move, winrate, scoreLead}]
var last_phase_idx = 0
# scoreLead at boundaries: [game_start, open→mid, mid→end, game_end]
var phase_boundary_sl = [0.0, 0.0, 0.0, 0.0]

# 棋盘渲染
var board_size = 9
var cell_size = 50
var stone_radius = 22.0
var margin_board = 40
var board_offset = Vector2(30, 60)

# 动画
var pulse_time = 0.0


func _floor_power(floor_data):
	var a = floor_data.get("attrs", {})
	return int((a.get("opening",0) + a.get("midgame",0) + a.get("endgame",0) + a.get("calc",0) + a.get("creativity",0)) / 5.0)

# 楼层列表滚动
var scroll_offset = 0
var FLOOR_ROW_H = 28
var VISIBLE_ROWS = 19


func _switch_tower(tower_key):
	current_tower = tower_key
	match tower_key:
		"9": FLOORS = FLOORS_9
		"13": FLOORS = FLOORS_13
		"19": FLOORS = FLOORS_19
	var prog = GameManager.soul_tower_progress[current_tower]
	selected_floor = mini(prog, FLOORS.size() - 1)
	scroll_offset = maxi(0, selected_floor - VISIBLE_ROWS / 2)
	queue_redraw()


func _ready():
	_generate_floors()
	GameManager.play_bgm("bgm_menu")
	var bg = ColorRect.new()
	bg.position = Vector2(-20, -20)
	bg.size = Vector2(1300, 740)
	bg.color = UITheme.BG_XUAN
	bg.z_index = -1
	add_child(bg)

	_switch_tower("9")


func _process(delta):
	pulse_time += delta
	queue_redraw()


func _input(event):
	if view == "select":
		_input_select(event)
	elif view == "battle":
		_input_battle(event)
	elif view == "result":
		_input_result(event)


# ============================================================
# 选塔视图
# ============================================================

func _input_select(event):
	if _card_select_canvas:
		return  # 弹窗打开时不处理底层输入
	var max_scroll = maxi(0, FLOORS.size() - VISIBLE_ROWS)
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		# 滚轮反转: 向上滚=看更高层=scroll_offset增加
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			scroll_offset = mini(max_scroll, scroll_offset + 3)
			queue_redraw()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			scroll_offset = maxi(0, scroll_offset - 3)
			queue_redraw()
		return

	var local = event.position - global_position

	# 三塔标签点击
	var tab_x = 280
	for tk in TOWER_KEYS:
		if Rect2(tab_x, 12, 100, 30).has_point(local):
			if tk != current_tower:
				GameManager.play_sfx("button_click")
				_switch_tower(tk)
			return
		tab_x += 110

	# 返回地图按钮
	if Rect2(560, 660, 200, 38).has_point(local):
		GameManager.play_sfx("button_click")
		get_tree().change_scene_to_file("res://scenes/world_map/world_map.tscn")
		return

	# 排行榜按钮
	if Rect2(780, 600, 140, 42).has_point(local):
		GameManager.play_sfx("button_click")
		get_tree().change_scene_to_file("res://scenes/leaderboard/leaderboard.tscn")
		return

	# 开始挑战按钮 → 弹出卡牌选择
	if Rect2(560, 600, 200, 42).has_point(local):
		if selected_floor <= GameManager.soul_tower_progress[current_tower] and selected_floor < FLOORS.size():
			GameManager.play_sfx("button_click")
			_show_card_select_popup()
		return

	# 塔楼点击 (左侧 40-460, 从下往上)
	if local.x >= 40 and local.x <= 460:
		var row_y = local.y - 80
		if row_y >= 0 and row_y < VISIBLE_ROWS * FLOOR_ROW_H:
			var screen_row = int(row_y / FLOOR_ROW_H)
			var fi = scroll_offset + (VISIBLE_ROWS - 1 - screen_row)
			if fi >= 0 and fi < FLOORS.size() and fi <= GameManager.soul_tower_progress[current_tower]:
				GameManager.play_sfx("button_click")
				selected_floor = fi
				queue_redraw()
		return


# ============================================================
# 战斗
# ============================================================

func _start_battle():
	view = "battle"
	var floor_data = FLOORS[selected_floor]
	board_size = floor_data["bs"]
	_calc_board_layout()

	# 最大手数保护
	if board_size <= 9:
		max_moves = 200
	elif board_size <= 13:
		max_moves = 400
	else:
		max_moves = 600

	# 初始化棋局
	go_game = GoGameScript.new()
	go_game.reset(board_size)

	card_color = 1
	npc_color = 2
	whose_turn = card_color
	battle_over = false
	battle_result = ""
	battle_score_text = ""
	record_saved = false
	awaiting_score = false
	_npc_resign_count = 0
	winrate_history = []
	last_phase_idx = 0
	phase_boundary_sl = [0.0, 0.0, 0.0, 0.0]

	# 优先复用 GameManager 预热的引擎（与 go_board.gd 一致）
	var preloaded = GameManager.take_preloaded_katago(board_size)
	if preloaded:
		katago = preloaded
	else:
		katago = KataGoScript.new()
	if katago.get_parent() == null:
		add_child(katago)
	katago.move_generated.connect(_on_battle_move)
	katago.score_calculated.connect(_on_battle_score)
	katago.analysis_received.connect(_on_tower_analysis)

	if not katago.is_ready:
		var paths = GameManager.get_katago_paths()
		katago.board_size = board_size
		var ok = false
		if FileAccess.file_exists(paths.exe) and FileAccess.file_exists(paths.model):
			if FileAccess.file_exists(paths.human_model):
				ok = katago.start_engine(paths.exe, paths.cfg, paths.model, paths.human_model)
			else:
				ok = katago.start_engine(paths.exe, paths.cfg, paths.model)
		if not ok:
			_cleanup_battle()
			view = "select"
			return
	katago_ready = true

	GameManager.play_bgm("bgm_game")

	# 冷启动需短暂预热，复用预热引擎则直接开始
	if not preloaded:
		await get_tree().create_timer(0.5).timeout
	# 大字执色提示
	var board_total = (board_size - 1) * cell_size + margin_board * 2
	var ann = Label.new()
	ann.text = "棋魂执黑 ●"
	ann.add_theme_font_override("font", ThemeDB.fallback_font)
	ann.add_theme_font_size_override("font_size", 48)
	ann.add_theme_color_override("font_color", UITheme.TEXT_DARK_INK)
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
	tw.tween_interval(1.0)
	tw.tween_property(ann, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func():
		ann.queue_free()
		_auto_play_step()
	)


func _auto_play_step():
	if battle_over or go_game.game_over:
		_handle_battle_end()
		return

	# 超时保护
	if go_game.move_count >= max_moves:
		_force_score()
		return

	if whose_turn == card_color:
		# 根据阶段选择对应棋魂卡
		var phase_idx = _get_phase_index(go_game.move_count, board_size)
		current_phase = PHASE_NAMES[phase_idx]
		var card_id = selected_cards[phase_idx]
		var card = CardDataScript.get_card(card_id)
		var visits = 200
		if card:
			katago.set_difficulty(card["profile"])
			visits = katago.apply_card_attrs(card_id, go_game.move_count, board_size)
		# 倍速时按比例减少搜索量
		if game_speed > 1.0:
			katago._send_command("kata-set-param maxVisits %d" % maxi(2, int(visits / game_speed)))
		katago._send_command("kata-set-param resignThreshold -1.0")
		_ai_think_start = Time.get_ticks_msec()
		katago.generate_move(card_color)
	else:
		var floor_data = FLOORS[selected_floor]
		katago.set_difficulty(floor_data["profile"])
		# NPC 基础200次搜索，倍速按比例减少
		katago._send_command("kata-set-param maxVisits %d" % maxi(8, int(200 / game_speed)))
		katago._send_command("kata-set-param resignThreshold -0.98")
		_ai_think_start = Time.get_ticks_msec()
		katago.generate_move(npc_color)


func _get_phase_index(move_count, bs):
	if bs <= 9:
		if move_count < 15: return 0  # opening
		elif move_count < 40: return 1  # midgame
		else: return 2  # endgame
	elif bs <= 13:
		if move_count < 30: return 0
		elif move_count < 80: return 1
		else: return 2
	else:
		if move_count < 50: return 0
		elif move_count < 150: return 1
		else: return 2


func _on_battle_move(pos):
	if battle_over:
		return

	# 观棋模式：凑满 1s/speed（含真实计算时间）
	if battle_mode == "watch" and _ai_think_start > 0:
		var elapsed = (Time.get_ticks_msec() - _ai_think_start) / 1000.0
		var target = 1.0 / game_speed
		if elapsed < target:
			await get_tree().create_timer(target - elapsed).timeout
		_ai_think_start = 0

	var color = whose_turn
	if pos == Vector2i(-1, -1):
		# genmove 已在 KataGo 内部应用了 pass，不要再发 play_pass
		go_game.pass_turn(color)
	elif pos == Vector2i(-2, -2):
		# 认输
		if color == npc_color:
			battle_result = "win"
			battle_score_text = "B+R" if card_color == 1 else "W+R"
			if winrate_history.size() > 0:
				phase_boundary_sl[3] = winrate_history[-1].get("scoreLead", 10.0)
			else:
				phase_boundary_sl[3] = 10.0
		else:
			battle_result = "lose"
			battle_score_text = "W+R" if card_color == 1 else "B+R"
			if winrate_history.size() > 0:
				phase_boundary_sl[3] = winrate_history[-1].get("scoreLead", -10.0)
			else:
				phase_boundary_sl[3] = -10.0
		battle_over = true
		_handle_battle_end()
		return
	else:
		# genmove 已在 KataGo 内部应用了落子，不要再发 play_move
		var error = go_game.try_place_stone(pos.x, pos.y, color)
		if error != "":
			# 非法手转为虚手（与 go_board.gd 一致）
			go_game.pass_turn(color)
		else:
			GameManager.play_sfx("stone_place")

	queue_redraw()

	if go_game.game_over:
		_force_score()
		return

	# 每手棋快速分析胜率 (quick=true, 1 visit 即停)
	var new_phase = _get_phase_index(go_game.move_count, board_size)
	if katago and not battle_over:
		katago.start_analysis(1, 1, true)
		var data = await katago.analysis_received
		if data.size() > 0:
			var wr = data[0].get("winrate", 0.5)
			var sl = data[0].get("scoreLead", 0.0)
			winrate_history.append({"move": go_game.move_count, "winrate": wr, "scoreLead": sl})
			if new_phase != last_phase_idx:
				phase_boundary_sl[new_phase] = sl
				last_phase_idx = new_phase
			# NPC手动认输判定: KataGo内置resign因双方交替切threshold永远凑不够连续次数
			# 用winrate自行判断: 棋魂卡胜率>98% 连续N手 → NPC认输
			# 大棋盘需要更多连续手数和更高最低手数
			var resign_consec = 5
			var resign_min_moves = 20
			if board_size >= 19:
				resign_consec = 10
				resign_min_moves = 60
			elif board_size >= 13:
				resign_consec = 7
				resign_min_moves = 40
			var card_wr = wr if card_color == 1 else 1.0 - wr
			if card_wr > 0.98:
				_npc_resign_count += 1
			else:
				_npc_resign_count = 0
			if _npc_resign_count >= resign_consec and go_game.move_count >= resign_min_moves:
				battle_result = "win"
				battle_score_text = "B+R" if card_color == 1 else "W+R"
				phase_boundary_sl[3] = sl if card_color == 1 else -sl
				battle_over = true
				_handle_battle_end()
				return

	# 切换回合
	whose_turn = npc_color if whose_turn == card_color else card_color

	if not battle_over:
		_auto_play_step()


func _on_tower_analysis(_data):
	# 信号由 await 处理，此处仅防止未连接警告
	pass


func _force_score():
	if awaiting_score:
		return
	awaiting_score = true
	katago.request_final_score()


func _on_battle_score(result_text):
	if not awaiting_score:
		return
	awaiting_score = false

	# 解析 "B+12.5" / "W+3.5" / "0" → 记录终局 scoreLead
	battle_score_text = result_text
	if result_text.begins_with("B+"):
		var diff = result_text.substr(2).to_float()
		phase_boundary_sl[3] = diff if card_color == 1 else -diff
		battle_result = "win" if card_color == 1 else "lose"
	elif result_text.begins_with("W+"):
		var diff = result_text.substr(2).to_float()
		phase_boundary_sl[3] = -diff if card_color == 1 else diff
		battle_result = "win" if card_color == 2 else "lose"
	else:
		phase_boundary_sl[3] = 0.0
		battle_result = "lose"
	battle_over = true
	_handle_battle_end()


func _handle_battle_end():
	if view == "result":
		return
	battle_over = true

	# 判定胜负（如果还没判定，向 KataGo 请求 final_score，不用简单计分）
	if battle_result == "":
		if not awaiting_score and katago and katago.is_ready:
			_force_score()
		return  # 等 _on_battle_score 回调再进入

	# 填充未经过的阶段边界，使未发生阶段的 delta = 0
	var end_sl = phase_boundary_sl[3]
	for i in range(last_phase_idx + 1, 3):
		phase_boundary_sl[i] = end_sl

	# 设置 GameManager 数据供回放/保存使用
	record_saved = false
	GameManager.current_game = go_game
	var floor_data = FLOORS[selected_floor]
	GameManager.current_npc = floor_data["npc"]
	GameManager.player_color = card_color
	var winner = card_color if battle_result == "win" else npc_color
	var reason = "resign" if battle_score_text.ends_with("+R") else "score"
	GameManager.last_result = {
		"winner": winner,
		"reason": reason,
		"scores": {"result_text": battle_score_text},
	}

	# 发放奖励 (仅首次通关)
	is_new_clear = false
	if battle_result == "win" and selected_floor == GameManager.soul_tower_progress[current_tower]:
		is_new_clear = true
		GameManager.gold += floor_data["gold"]
		GameManager.iron += floor_data["iron"]
		GameManager.soul_tower_progress[current_tower] = selected_floor + 1
		GameManager.save_progress()
		# 上传排行榜 (fire-and-forget)
		if GameManager.player_name != "":
			FirebaseClient.submit_tower_progress(
				GameManager.player_uid, GameManager.player_name,
				GameManager.get_soul_power(),
				GameManager.soul_tower_progress,
				GameManager.get_lineup_for_leaderboard(),
				current_tower)

	view = "result"
	queue_redraw()


func _input_battle(event):
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var local = event.position - global_position

	# 计算右侧面板位置 (与 _draw_battle 一致)
	var total = (board_size - 1) * cell_size + margin_board * 2
	var rx = board_offset.x + total + 20
	var mode_y = 337  # info_y(275) + 62
	var speed_y = mode_y + 36
	var quit_y = speed_y + 36

	# 模式按钮（快速 / 观棋）
	var modes = ["fast", "watch"]
	for i in range(modes.size()):
		var mbx = rx + 45 + i * 65
		if Rect2(mbx, mode_y - 8, 56, 28).has_point(local):
			GameManager.play_sfx("button_click")
			battle_mode = modes[i]
			queue_redraw()
			return

	# 速度按钮（仅观棋模式）
	if battle_mode == "watch":
		var speeds = [1.0, 2.0, 4.0, 8.0]
		for i in range(speeds.size()):
			var sbx = rx + 45 + i * 55
			if Rect2(sbx, speed_y - 8, 46, 28).has_point(local):
				GameManager.play_sfx("button_click")
				game_speed = speeds[i]
				queue_redraw()
				return

	# 放弃按钮
	if Rect2(rx, quit_y, 150, 34).has_point(local):
		GameManager.play_sfx("button_click")
		battle_result = "lose"
		battle_over = true
		_handle_battle_end()
		return


func _input_result(event):
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var local = event.position - global_position
	var px = 420
	var py = 110
	var ph = 430
	var act_y = py + ph - 100

	# 回放棋局
	if Rect2(px + 40, act_y, 160, 34).has_point(local):
		GameManager.play_sfx("button_click")
		GameManager.replay_data = null
		GameManager.replay_return_scene = "res://scenes/qihun_tower/qihun_tower.tscn"
		get_tree().change_scene_to_file("res://scenes/replay/replay_viewer.tscn")
		return

	# 保存棋谱
	if not record_saved and Rect2(px + 220, act_y, 160, 34).has_point(local):
		GameManager.play_sfx("button_click")
		var saved = GameManager.save_game_record()
		if saved != "":
			record_saved = true
		queue_redraw()
		return

	# 继续按钮
	var btn_y = py + ph - 52
	if Rect2(px + 110, btn_y, 200, 42).has_point(local):
		GameManager.play_sfx("button_click")
		_cleanup_battle()
		view = "select"
		selected_floor = mini(GameManager.soul_tower_progress[current_tower], FLOORS.size() - 1)
		scroll_offset = maxi(0, selected_floor - VISIBLE_ROWS / 2)
		GameManager.play_bgm("bgm_menu")
		queue_redraw()


func _cleanup_battle():
	if katago:
		katago.stop_engine()
		katago.queue_free()
		katago = null
	katago_ready = false
	go_game = null
	# 为下一局预热引擎（默认9路，start_battle 会按楼层取用/替换）
	GameManager.preload_katago()


func _calc_board_layout():
	var max_px = 440
	cell_size = int(max_px / (board_size + 1))
	stone_radius = cell_size * 0.43
	margin_board = int(cell_size * 0.7)


# ============================================================
# 卡牌选择弹窗
# ============================================================

func _show_card_select_popup():
	if _card_select_canvas:
		_card_select_canvas.queue_free()
		_card_select_canvas = null
	var popup = CardSelectPopup.new()
	popup.setup_tower()
	popup.cards_confirmed.connect(func(cards):
		selected_cards = cards.duplicate()
		while selected_cards.size() < 3:
			selected_cards.append(selected_cards[selected_cards.size() - 1])
		GameManager.battle_cards = cards.duplicate()
		_card_select_canvas = null
		_start_battle()
	)
	popup.cancelled.connect(func():
		_card_select_canvas = null
	)
	add_child(popup)
	_card_select_canvas = popup


# ============================================================
# 渲染
# ============================================================

func _draw():
	if view == "select":
		_draw_select()
	elif view == "battle":
		_draw_battle()
	elif view == "result":
		_draw_battle()  # 棋盘作为背景
		_draw_result_overlay()


func _draw_select():
	var font = ThemeDB.fallback_font
	var ink_dark = UITheme.TEXT_TITLE
	var ink_mid = UITheme.TEXT_MEDIUM
	var ink_light = UITheme.TEXT_SECONDARY
	var indigo = Color(0.2, 0.3, 0.6)

	# 标题
	draw_string(font, Vector2(100, 38), "棋 魂 塔", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, indigo)

	# 三塔标签
	var tab_x = 280
	for tk in TOWER_KEYS:
		var is_active = tk == current_tower
		var tw = 100
		var th = 30
		var tp = GameManager.soul_tower_progress[tk]
		var label = TOWER_LABELS[tk] + " %d" % tp
		if is_active:
			draw_rect(Rect2(tab_x, 12, tw, th), Color(0.6, 0.45, 0.1, 0.25))
			draw_rect(Rect2(tab_x, 12, tw, th), UITheme.CLR_GOLD, false, 2.0)
			draw_string(font, Vector2(tab_x + 8, 34), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, indigo)
		else:
			draw_rect(Rect2(tab_x, 12, tw, th), Color(0.85, 0.83, 0.8))
			draw_string(font, Vector2(tab_x + 8, 34), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink_light)
		tab_x += tw + 10

	# 进度
	var prog_text = "进度: %d / %d" % [GameManager.soul_tower_progress[current_tower], FLOORS.size()]
	draw_string(font, Vector2(800, 38), prog_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ink_light)

	# ---- 左侧: 塔楼 (从下往上) ----
	var list_y = 80
	var list_h = VISIBLE_ROWS * FLOOR_ROW_H
	var spine_x = 65  # 塔柱 x 坐标

	# 塔柱竖线
	draw_line(Vector2(spine_x, list_y), Vector2(spine_x, list_y + list_h), Color(0.6, 0.5, 0.35, 0.5), 2.0)

	for i in range(VISIBLE_ROWS):
		# 从下往上: 屏幕底部=低层, 屏幕顶部=高层
		var fi = scroll_offset + (VISIBLE_ROWS - 1 - i)
		if fi < 0 or fi >= FLOORS.size():
			continue
		var floor_data = FLOORS[fi]
		var y = list_y + i * FLOOR_ROW_H
		var is_selected = fi == selected_floor
		var tp = GameManager.soul_tower_progress[current_tower]
		var is_cleared = fi < tp
		var is_available = fi <= tp
		var is_current = fi == tp

		# 行背景
		if is_selected:
			draw_rect(Rect2(40, y, 420, FLOOR_ROW_H - 2), Color(indigo.r, indigo.g, indigo.b, 0.12))
			draw_rect(Rect2(40, y, 420, FLOOR_ROW_H - 2), indigo, false, 1.5)
		elif is_current:
			var a = 0.06 + sin(pulse_time * 2.0) * 0.03
			draw_rect(Rect2(40, y, 420, FLOOR_ROW_H - 2), Color(0.6, 0.45, 0.1, a))

		# 塔柱节点 + 横平台线
		var node_cy = y + FLOOR_ROW_H / 2 - 1
		draw_line(Vector2(spine_x, node_cy), Vector2(spine_x + 25, node_cy),
			Color(0.5, 0.42, 0.3, 0.4), 1.0)
		if is_cleared:
			draw_circle(Vector2(spine_x, node_cy), 5.0, UITheme.CLR_VICTORY)
		elif is_current:
			var pa = 0.6 + sin(pulse_time * 3.0) * 0.3
			draw_circle(Vector2(spine_x, node_cy), 6.0, Color(0.85, 0.65, 0.15, pa))
		elif is_available:
			draw_circle(Vector2(spine_x, node_cy), 5.0, indigo)
		else:
			draw_arc(Vector2(spine_x, node_cy), 4.0, 0, TAU, 12, Color(0.6, 0.6, 0.6, 0.5), 1.0)

		# 楼层编号 (塔柱左侧)
		var num_str = "%d" % (fi + 1)
		var num_color = indigo if is_available else Color(0.65, 0.65, 0.65)
		draw_string(font, Vector2(40, node_cy + 5), num_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, num_color)

		# NPC名 (平台右侧)
		var npc_color_val = ink_dark if is_available else Color(0.65, 0.65, 0.65)
		draw_string(font, Vector2(100, node_cy + 5), floor_data["npc"],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, npc_color_val)

		# 棋盘大小
		var bs_str = "%dx%d" % [floor_data["bs"], floor_data["bs"]]
		draw_string(font, Vector2(240, node_cy + 5), bs_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ink_light)

		# 难度
		draw_string(font, Vector2(300, node_cy + 5), "能力%d" % _floor_power(floor_data),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ink_light)

		# 奖励/状态
		if is_cleared:
			draw_string(font, Vector2(370, node_cy + 5), "✓ 已通",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 10, UITheme.CLR_VICTORY)
		elif is_available:
			var reward = "%d两" % floor_data["gold"]
			if floor_data["iron"] > 0:
				reward += "+%d🔩" % floor_data["iron"]
			draw_string(font, Vector2(370, node_cy + 5), reward,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ink_light)
		else:
			draw_string(font, Vector2(370, node_cy + 5), "🔒",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.65, 0.65, 0.65))

	# 滚动条指示
	if FLOORS.size() > VISIBLE_ROWS:
		var bar_h = float(list_h)
		var max_scroll = maxi(1, FLOORS.size() - VISIBLE_ROWS)
		var thumb_h = bar_h * float(VISIBLE_ROWS) / FLOORS.size()
		# 滚动条也反转: scroll_offset 0(底层)=拇指在下, max(高层)=拇指在上
		var thumb_y = list_y + bar_h - thumb_h - bar_h * float(scroll_offset) / FLOORS.size()
		draw_rect(Rect2(465, list_y, 4, bar_h), Color(0.8, 0.78, 0.74))
		draw_rect(Rect2(465, thumb_y, 4, thumb_h), Color(0.5, 0.48, 0.42))

	# ---- 右侧: 楼层信息 ----
	var rx = 520
	if selected_floor < FLOORS.size():
		var fl = FLOORS[selected_floor]
		draw_string(font, Vector2(rx, 100), "第%d层" % (selected_floor + 1),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 22, indigo)
		draw_string(font, Vector2(rx, 130), "对手: %s" % fl["npc"],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 17, ink_dark)
		draw_string(font, Vector2(rx, 155), "棋盘: %dx%d  能力: %d" % [fl["bs"], fl["bs"], _floor_power(fl)],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink_mid)
		if selected_floor < GameManager.soul_tower_progress[current_tower]:
			draw_string(font, Vector2(rx, 178), "奖励: 已领取",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.65, 0.62, 0.55))
		else:
			var reward_txt = "奖励: %d银两" % fl["gold"]
			if fl["iron"] > 0:
				reward_txt += " + %d铁块" % fl["iron"]
			draw_string(font, Vector2(rx, 178), reward_txt,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink_mid)

		# NPC 五项属性条
		var fl_attrs = fl.get("attrs", {})
		var attr_y = 205
		for akey in CardDataScript.ATTR_KEYS:
			var av = fl_attrs.get(akey, 0)
			var ac = CardDataScript.get_attr_color(akey)
			var aname = CardDataScript.get_attr_name(akey)
			draw_string(font, Vector2(rx, attr_y + 12), aname, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink_mid)
			draw_rect(Rect2(rx + 36, attr_y + 3, 100, 10), Color(0.88, 0.87, 0.85))
			draw_rect(Rect2(rx + 36, attr_y + 3, av / 99.0 * 100, 10), ac)
			draw_string(font, Vector2(rx + 142, attr_y + 12), str(av), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ink_dark)
			attr_y += 18

	# ---- 按钮 ----
	var can_start = selected_floor <= GameManager.soul_tower_progress[current_tower] and selected_floor < FLOORS.size()
	var btn_color = Color(0.15, 0.17, 0.2) if can_start else Color(0.75, 0.78, 0.8)
	var btn_text_color = UITheme.TEXT_INVERSE if can_start else Color(0.45, 0.48, 0.5)
	draw_rect(Rect2(560, 600, 200, 42), btn_color)
	draw_string(font, Vector2(618, 627), "开始挑战", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, btn_text_color)

	# 排行榜
	draw_rect(Rect2(780, 600, 140, 42), Color(0.2, 0.3, 0.55))
	draw_string(font, Vector2(812, 627), "排行榜", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UITheme.TEXT_INVERSE)

	# 返回
	draw_rect(Rect2(560, 660, 200, 38), Color(0.15, 0.17, 0.2))
	draw_string(font, Vector2(618, 685), "返回地图", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UITheme.TEXT_INVERSE)


func _draw_battle():
	var font = ThemeDB.fallback_font
	var ink_dark = UITheme.TEXT_TITLE
	var ink_mid = UITheme.TEXT_MEDIUM
	var ink_light = UITheme.TEXT_SECONDARY
	var indigo = Color(0.2, 0.3, 0.6)

	if go_game == null:
		return

	# ---- 棋盘 ----
	var bx = board_offset.x
	var by = board_offset.y
	var total = (board_size - 1) * cell_size + margin_board * 2

	# 棋盘底色
	draw_rect(Rect2(bx, by, total, total), Color(0.87, 0.72, 0.47))

	# 网格线
	for i in range(board_size):
		var p = margin_board + i * cell_size
		var end_val = margin_board + (board_size - 1) * cell_size
		draw_line(Vector2(bx + p, by + margin_board), Vector2(bx + p, by + end_val), UITheme.TEXT_DARK_INK, 1.5)
		draw_line(Vector2(bx + margin_board, by + p), Vector2(bx + end_val, by + p), UITheme.TEXT_DARK_INK, 1.5)

	# 星位
	var stars = _get_star_points()
	for sp in stars:
		var px = bx + margin_board + sp.y * cell_size
		var py = by + margin_board + sp.x * cell_size
		draw_circle(Vector2(px, py), 3.5, UITheme.TEXT_DARK_INK)

	# 棋子
	var board = go_game.board
	for x in range(board_size):
		for y in range(board_size):
			if board[x][y] != 0:
				var px = bx + margin_board + y * cell_size
				var py = by + margin_board + x * cell_size
				var stone_color = Color(0.08, 0.08, 0.08) if board[x][y] == 1 else Color(0.95, 0.95, 0.92)
				draw_circle(Vector2(px, py), stone_radius, stone_color)
				if board[x][y] == 2:
					draw_arc(Vector2(px, py), stone_radius, 0, TAU, 64, UITheme.TEXT_DARK_INK, 1.5)

	# 最后一手标记
	var lm = go_game.last_move
	if lm.x >= 0 and lm.y >= 0:
		var lx = bx + margin_board + lm.y * cell_size
		var ly = by + margin_board + lm.x * cell_size
		var mark_color = Color(0.8, 0.2, 0.2) if board[lm.x][lm.y] == 1 else Color(0.2, 0.2, 0.8)
		draw_arc(Vector2(lx, ly), stone_radius * 0.5, 0, TAU, 32, mark_color, 2.0)

	# ---- 右侧信息 ----
	var rx = bx + total + 20
	var floor_data = FLOORS[selected_floor]
	var phase_idx = _get_phase_index(go_game.move_count, board_size)

	# 标题行
	draw_string(font, Vector2(rx, 80), "第%d层  vs %s" % [selected_floor + 1, floor_data["npc"]],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 18, indigo)

	# 三阶段棋魂卡 (紧凑)
	for si in range(3):
		var sy = 90 + si * 20
		var pc = PHASE_COLORS[si]
		var is_active = si == phase_idx and not battle_over
		var cid = selected_cards[si]
		var card = CardDataScript.get_card(cid)
		if card:
			var lv = GameManager.get_card_level(cid)
			var label = "%s %s%s Lv%d" % [PHASE_NAMES[si], card["icon"], card["name"], lv]
			if is_active:
				draw_rect(Rect2(rx - 2, sy - 1, 260, 18), Color(pc.r, pc.g, pc.b, 0.12))
				draw_string(font, Vector2(rx, sy + 12), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, pc)
				draw_string(font, Vector2(rx + 230, sy + 12), "●", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, pc)
			else:
				draw_string(font, Vector2(rx, sy + 12), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ink_light)

	# ---- 能力对比 ----
	var comp_y = 158
	# 当前阶段卡牌有效属性
	var active_cid = selected_cards[phase_idx]
	var active_card = CardDataScript.get_card(active_cid)
	var card_attrs = {}
	if active_card and active_card.has("attrs"):
		var clv = GameManager.get_card_level(active_cid)
		card_attrs = CardDataScript.get_attrs_at_level(active_card, clv)
		var ceq = GameManager._get_card_equip(active_cid)
		for eslot in ceq:
			var eid = ceq[eslot]
			if eid != "":
				var eitem = ItemDataScript.get_item(eid)
				if eitem:
					var elv = GameManager.get_equipment_level(eid)
					var ebonus = ItemDataScript.get_equipment_attr_bonus(eitem, elv)
					for key in ebonus:
						if card_attrs.has(key):
							card_attrs[key] = mini(99, card_attrs[key] + ebonus[key])
	var npc_attrs = floor_data.get("attrs", {})

	# 列头: 棋魂 vs 对手
	var bar_w = 70.0
	var col_card = rx  # 棋魂数值
	var col_card_bar = rx + 22  # 棋魂条起点
	var col_name = rx + 22 + bar_w + 4  # 属性名
	var col_npc_bar = col_name + 30  # 对手条起点
	var col_npc = col_npc_bar + bar_w + 4  # 对手数值
	draw_string(font, Vector2(col_card_bar + 15, comp_y - 4), "棋魂",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UITheme.CLR_MODE)
	draw_string(font, Vector2(col_npc_bar + 15, comp_y - 4), "对手",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UITheme.CLR_WARNING)

	for akey in CardDataScript.ATTR_KEYS:
		var cv = card_attrs.get(akey, 0)
		var nv = npc_attrs.get(akey, 0)
		var ac = CardDataScript.get_attr_color(akey)
		var aname = CardDataScript.get_attr_name(akey)

		# 属性名 (居中)
		draw_string(font, Vector2(col_name, comp_y + 11), aname,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ink_mid)

		# 棋魂条 (蓝绿色调)
		var card_bar_color = Color(0.2, 0.5, 0.4)
		draw_rect(Rect2(col_card_bar, comp_y + 2, bar_w, 9), UITheme.BG_SECTION)
		draw_rect(Rect2(col_card_bar, comp_y + 2, cv / 99.0 * bar_w, 9), card_bar_color)
		# 棋魂数值
		draw_string(font, Vector2(col_card, comp_y + 11), str(cv),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 10, card_bar_color)

		# 对手条 (红褐色调)
		var npc_bar_color = Color(0.6, 0.25, 0.2)
		draw_rect(Rect2(col_npc_bar, comp_y + 2, bar_w, 9), UITheme.BG_SECTION)
		draw_rect(Rect2(col_npc_bar, comp_y + 2, nv / 99.0 * bar_w, 9), npc_bar_color)
		# 对手数值
		draw_string(font, Vector2(col_npc, comp_y + 11), str(nv),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 10, npc_bar_color)

		# 优势方标记
		if cv > nv:
			draw_string(font, Vector2(col_card - 2, comp_y + 11), "▸",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 8, card_bar_color)
		elif nv > cv:
			draw_string(font, Vector2(col_npc + 16, comp_y + 11), "◂",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 8, npc_bar_color)

		comp_y += 17

	# 总能力对比
	comp_y += 2
	var card_total = 0
	var npc_total = 0
	for akey in CardDataScript.ATTR_KEYS:
		card_total += card_attrs.get(akey, 0)
		npc_total += npc_attrs.get(akey, 0)
	var card_avg = int(card_total / 5.0)
	var npc_avg = int(npc_total / 5.0)
	var avg_color = UITheme.CLR_MODE if card_avg >= npc_avg else UITheme.CLR_WARNING
	draw_string(font, Vector2(rx, comp_y + 12), "能力 %d vs %d" % [card_avg, npc_avg],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 13, avg_color)

	# ---- 对局信息 ----
	var info_y = comp_y + 30
	draw_string(font, Vector2(rx, info_y), "棋魂执黑●  对手执白○",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink_mid)
	draw_string(font, Vector2(rx, info_y + 20), "手数: %d" % go_game.move_count,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink_dark)
	draw_string(font, Vector2(rx + 100, info_y + 20), "提子: 黑%d 白%d" % [go_game.captured[1], go_game.captured[2]],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink_light)

	# 回合指示
	if not battle_over:
		var phase_color = PHASE_COLORS[phase_idx]
		var turn_text = "%s棋魂思考中..." % current_phase if whose_turn == card_color else "对手思考中..."
		var dot = "." .repeat(int(pulse_time * 3) % 4)
		draw_string(font, Vector2(rx, info_y + 42), turn_text.replace("...", dot),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, phase_color if whose_turn == card_color else indigo)

	# 模式按钮（快速 / 观棋）
	var mode_y = info_y + 62
	draw_string(font, Vector2(rx, mode_y), "模式:", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink_dark)
	var modes = ["fast", "watch"]
	var mode_labels = ["快速", "观棋"]
	for i in range(modes.size()):
		var mbx = rx + 45 + i * 65
		var is_active = battle_mode == modes[i]
		var bg_c = indigo if is_active else Color(0.82, 0.8, 0.76)
		var tx_c = Color(0.95, 0.95, 0.92) if is_active else ink_mid
		draw_rect(Rect2(mbx, mode_y - 8, 56, 28), bg_c)
		draw_string(font, Vector2(mbx + 10, mode_y + 12), mode_labels[i],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, tx_c)

	# 速度按钮（仅观棋模式显示）
	var speed_y = mode_y + 36
	if battle_mode == "watch":
		draw_string(font, Vector2(rx, speed_y), "速度:", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink_dark)
		var speeds = [1.0, 2.0, 4.0, 8.0]
		var speed_labels = ["1x", "2x", "4x", "8x"]
		for i in range(speeds.size()):
			var sbx = rx + 45 + i * 55
			var is_active = abs(game_speed - speeds[i]) < 0.01
			var bg_c = indigo if is_active else Color(0.82, 0.8, 0.76)
			var tx_c = Color(0.95, 0.95, 0.92) if is_active else ink_mid
			draw_rect(Rect2(sbx, speed_y - 8, 46, 28), bg_c)
			draw_string(font, Vector2(sbx + 12, speed_y + 12), speed_labels[i],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 13, tx_c)

	# 放弃按钮
	var quit_y = speed_y + 36
	draw_rect(Rect2(rx, quit_y, 150, 34), Color(0.5, 0.2, 0.15))
	draw_string(font, Vector2(rx + 35, quit_y + 23), "放弃挑战", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.95, 0.9, 0.85))

	# 胜率太极
	_draw_taiji()


func _draw_taiji():
	var cx = 1150.0
	var cy = 50.0
	var R = 35.0
	var N = 32
	var center = Vector2(cx, cy)
	var font = ThemeDB.fallback_font

	var wr = 0.5
	if winrate_history.size() > 0:
		wr = winrate_history[-1]["winrate"]
	# wr 是黑方(棋魂卡)胜率
	var black_wr = wr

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

	# 胜率文字
	var wr_text = "棋魂 %d%%" % int(wr * 100)
	draw_string(font, Vector2(cx - 30, cy + R + 16), wr_text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.8, 0.75, 0.5))
	# 目差
	var sl = 0.0
	if winrate_history.size() > 0:
		sl = winrate_history[-1].get("scoreLead", 0.0)
	var sl_text = ""
	if sl > 0.5:
		sl_text = "领先%.1f目" % sl
	elif sl < -0.5:
		sl_text = "落后%.1f目" % (-sl)
	else:
		sl_text = "势均力敌"
	draw_string(font, Vector2(cx - 30, cy + R + 32), sl_text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.65, 0.6, 0.45))


func _draw_result_overlay():
	var font = ThemeDB.fallback_font

	# 遮罩
	draw_rect(Rect2(-20, -20, 1300, 740), Color(0, 0, 0, 0.5))

	# 弹窗
	var pw = 420
	var ph = 430
	var px = 420
	var py = 110
	draw_rect(Rect2(px, py, pw, ph), Color(0.95, 0.92, 0.85))
	draw_rect(Rect2(px, py, pw, ph), Color(0.4, 0.35, 0.25), false, 2.0)

	var floor_data = FLOORS[selected_floor]

	if battle_result == "win":
		draw_string(font, Vector2(px + 150, py + 45), "胜 利",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 28, UITheme.CLR_VICTORY)
		draw_string(font, Vector2(px + 80, py + 80), "你的棋魂击败了 %s！" % floor_data["npc"],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UITheme.TEXT_TITLE)
		if is_new_clear:
			draw_string(font, Vector2(px + 80, py + 108), "+%d 银两" % floor_data["gold"],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UITheme.CLR_GOLD)
			if floor_data["iron"] > 0:
				draw_string(font, Vector2(px + 200, py + 108), "+%d 铁块" % floor_data["iron"],
					HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UITheme.TEXT_MEDIUM)
		else:
			draw_string(font, Vector2(px + 80, py + 108), "重复挑战，无额外奖励",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UITheme.TEXT_SECONDARY)
	else:
		draw_string(font, Vector2(px + 145, py + 45), "失 败",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 28, UITheme.CLR_DEFEAT)
		draw_string(font, Vector2(px + 110, py + 80), "%s 更胜一筹" % floor_data["npc"],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UITheme.TEXT_TITLE)
		draw_string(font, Vector2(px + 80, py + 108), "试试更强的棋魂卡或升级装备",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UITheme.TEXT_SECONDARY)

	# ---- 阶段评分 ----
	draw_string(font, Vector2(px + 40, py + 145), "阶段表现  (手数: %d)" % go_game.move_count,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UITheme.TEXT_TITLE)
	draw_line(Vector2(px + 40, py + 152), Vector2(px + pw - 40, py + 152),
		Color(0.7, 0.65, 0.55), 1.0)

	for pi in range(3):
		var sy = py + 165 + pi * 55
		var pc = PHASE_COLORS[pi]
		var delta = phase_boundary_sl[pi + 1] - phase_boundary_sl[pi]
		var cid = selected_cards[pi]
		var card = CardDataScript.get_card(cid)
		var card_name = card["icon"] + card["name"] if card else "?"

		# 阶段名 + 卡名
		draw_string(font, Vector2(px + 40, sy + 14), PHASE_NAMES[pi],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14, pc)
		draw_string(font, Vector2(px + 80, sy + 14), card_name,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UITheme.TEXT_TITLE)

		# 目差条 (居中基线, 正值向右绿色, 负值向左红色)
		var bar_cx = px + 210  # 条的中心 x
		var bar_max_w = 120.0
		var bar_h = 12
		# 背景条
		draw_rect(Rect2(bar_cx - bar_max_w / 2, sy + 22, bar_max_w, bar_h), UITheme.BG_SECTION)
		# 中线
		draw_line(Vector2(bar_cx, sy + 20), Vector2(bar_cx, sy + 36), Color(0.6, 0.55, 0.45), 1.0)
		# 填充 (clamp到±30目范围)
		var ratio = clampf(delta / 30.0, -1.0, 1.0)
		if ratio > 0:
			draw_rect(Rect2(bar_cx, sy + 22, ratio * bar_max_w / 2, bar_h), Color(0.15, 0.55, 0.25))
		elif ratio < 0:
			draw_rect(Rect2(bar_cx + ratio * bar_max_w / 2, sy + 22, -ratio * bar_max_w / 2, bar_h), Color(0.65, 0.2, 0.15))

		# 数值
		var delta_text = ""
		if delta > 0.5:
			delta_text = "+%.1f目" % delta
		elif delta < -0.5:
			delta_text = "%.1f目" % delta
		else:
			delta_text = "±0"
		var delta_color = Color(0.1, 0.5, 0.2) if delta >= 0 else Color(0.65, 0.15, 0.1)
		draw_string(font, Vector2(px + 285, sy + 34), delta_text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, delta_color)

	# 回放 / 保存按钮
	var act_y = py + ph - 100
	# 回放棋局
	draw_rect(Rect2(px + 40, act_y, 160, 34), Color(0.2, 0.3, 0.55))
	draw_string(font, Vector2(px + 78, act_y + 23), "回放棋局", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UITheme.TEXT_INVERSE)
	# 保存棋谱
	var save_color = UITheme.RARITY_WHITE if record_saved else Color(0.2, 0.45, 0.25)
	var save_text = "已保存" if record_saved else "保存棋谱"
	draw_rect(Rect2(px + 220, act_y, 160, 34), save_color)
	draw_string(font, Vector2(px + 258, act_y + 23), save_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UITheme.TEXT_INVERSE)

	# 继续按钮
	var btn_y = py + ph - 52
	draw_rect(Rect2(px + 110, btn_y, 200, 42), Color(0.15, 0.17, 0.2))
	draw_string(font, Vector2(px + 178, btn_y + 27), "继  续", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UITheme.TEXT_INVERSE)


func _get_star_points():
	var pts = []
	if board_size == 9:
		pts = [Vector2i(2,2), Vector2i(2,6), Vector2i(4,4), Vector2i(6,2), Vector2i(6,6)]
	elif board_size == 13:
		for sr in [3, 6, 9]:
			for sc in [3, 6, 9]:
				pts.append(Vector2i(sr, sc))
	elif board_size == 19:
		for sr in [3, 9, 15]:
			for sc in [3, 9, 15]:
				pts.append(Vector2i(sr, sc))
	return pts


func _exit_tree():
	_cleanup_battle()
	if _card_select_canvas:
		_card_select_canvas.queue_free()
		_card_select_canvas = null
