extends Node2D

## 三面棋盘同时对弈场景 — ch3_japan_triple 车轮战
## 玩家执黑同时对阵3位日本棋手，赢2/3局通关

const GoGameScript = preload("res://scripts/go_game.gd")
const KataGoScript = preload("res://scripts/katago_engine.gd")
const CardDataScript = preload("res://scripts/card_data.gd")
const ItemDataScript = preload("res://scripts/item_data.gd")
const CardSelectPopup = preload("res://scenes/ui/card_select_popup.gd")
const UITheme = preload("res://scripts/ui_theme.gd")

# 棋盘参数 (9路紧凑型)
const BOARD_SIZE = 9
var cell_size = 30
var stone_radius = 13.0
var margin = 22
var board_total = 284  # (9-1)*30 + 22*2

# 布局偏移
var board_offsets = [Vector2(15, 50), Vector2(315, 50), Vector2(615, 50)]
const PANEL_X = 920

# 颜色
const COLOR_BOARD = Color(0.87, 0.72, 0.47)
const COLOR_LINE = Color(0.15, 0.12, 0.08)
const COLOR_BLACK = Color(0.05, 0.05, 0.05)
const COLOR_WHITE = Color(0.94, 0.94, 0.91)
const COLOR_CANDIDATE = Color(0.4, 0.6, 0.9, 0.55)

var star_points = [
	Vector2i(2, 2), Vector2i(2, 6),
	Vector2i(4, 4),
	Vector2i(6, 2), Vector2i(6, 6),
]

# 游戏状态
var boards = []
var player_color = 1
var opponent_color = 2
var all_finished = false
var chapter_data = null

# UI
var _status_text = ""
var pass_buttons = []
var resign_buttons = []
var _card_select_canvas = null

# 棋魂辅助
var hint_buttons = []
var autopilot_buttons = []


func _ready():
	GameManager.play_bgm("bgm_game")

	# 背景
	var bg = ColorRect.new()
	bg.position = Vector2(-20, -20)
	bg.size = Vector2(1320, 760)
	bg.color = UITheme.BG_XUAN
	bg.z_index = -1
	add_child(bg)

	chapter_data = GameManager.chapter_data
	if chapter_data == null:
		return

	player_color = GameManager.player_color
	opponent_color = 3 - player_color

	# Show card selection popup first; game starts after confirm
	if GameManager.owned_cards.size() > 1:
		_show_card_select()
	else:
		GameManager.battle_cards = GameManager.default_battle_cards.duplicate()
		_start_game()


func _start_game():
	_init_boards()
	_build_ui()


func _init_boards():
	var opponents = chapter_data.get("triple_opponents", [])
	var main_t = float(chapter_data.get("main_time", 300))
	var byo_sec = float(chapter_data.get("byo_seconds", 30))
	var byo_per = chapter_data.get("byo_periods", 3)

	for i in range(3):
		var opp = opponents[i] if i < opponents.size() else {"name": "???", "difficulty": "preaz_1d"}
		var g = GoGameScript.new()
		g.reset(BOARD_SIZE, 6.5)

		var k = KataGoScript.new()
		add_child(k)
		k.board_size = BOARD_SIZE

		# Per-board card assignment (1 card per board)
		var bcards = GameManager.battle_cards
		var cid = bcards[i] if i < bcards.size() else ""
		var card_display = "无棋魂"
		var card_attrs = {}
		if cid != "":
			var card = CardDataScript.get_card(cid)
			if card:
				var lv = GameManager.get_card_level(cid)
				card_display = "%s Lv%d" % [card["name"], lv]
				var lv_attrs = CardDataScript.get_attrs_at_level(card, lv)
				var eq = GameManager._get_card_equip(cid)
				for akey in CardDataScript.ATTR_KEYS:
					var bv = lv_attrs.get(akey, 0)
					var eb = 0
					for eslot in eq:
						var eid = eq[eslot]
						if eid != "":
							var eitem = ItemDataScript.get_item(eid)
							if eitem:
								var elv = GameManager.get_equipment_level(eid)
								var ebonus = ItemDataScript.get_equipment_attr_bonus(eitem, elv)
								eb += ebonus.get(akey, 0)
					card_attrs[akey] = mini(99, bv + eb)
		var charges = 0
		if cid != "":
			charges = GameManager.get_card_charges(cid, BOARD_SIZE)

		# NPC attrs
		var npc_attrs = opp.get("attrs", {})
		if npc_attrs.size() == 0:
			var p = opp.get("power", 50)
			npc_attrs = {"opening": p, "midgame": p, "endgame": p, "calc": p, "creativity": p}

		var board = {
			"index": i,
			"game": g,
			"katago": k,
			"npc_name": opp.get("name", "???"),
			"difficulty": opp.get("difficulty", "preaz_1d"),
			"ai_thinking": false,
			"finished": false,
			"player_won": false,
			"winner": 0,
			"reason": "",
			"scores": {},
			"offset": board_offsets[i],
			"hover_pos": Vector2i(-1, -1),
			# 计时器
			"main_time": main_t,
			"in_byo": false,
			"byo_time": byo_sec,
			"byo_max": byo_sec,
			"byo_periods": byo_per,
			# AI连续pass计数
			"ai_pass_count": 0,
			# 读秒音效累计
			"_tick_accum": 0.0,
			# 棋魂卡 & NPC 属性
			"card_id": cid,
			"card_display": card_display,
			"card_attrs": card_attrs,
			"npc_attrs": npc_attrs,
			# 棋魂辅助
			"charges": charges,
			"autopilot": false,
			"showing_hint": false,
			"hint_moves": [],
		}
		boards.append(board)

		# 绑定信号：每个KataGo的move_generated绑定board index
		k.move_generated.connect(_on_ai_move.bind(i))
		k.analysis_received.connect(_on_analysis_for.bind(i))

		_start_katago_for(k, opp.get("difficulty", "preaz_1d"))


func _start_katago_for(katago, difficulty):
	var paths = GameManager.get_katago_paths()

	if FileAccess.file_exists(paths.exe) and FileAccess.file_exists(paths.model):
		if FileAccess.file_exists(paths.human_model):
			katago.start_engine(paths.exe, paths.cfg, paths.model, paths.human_model)
		else:
			katago.start_engine(paths.exe, paths.cfg, paths.model)
	else:
		print("KataGo not found for triple board")
		return

	katago.set_komi(6.5)
	katago.set_difficulty(difficulty)


# ============================================================
# UI 构建
# ============================================================

func _build_ui():
	var _font = ThemeDB.fallback_font

	# 每盘的操作按钮 (inline with board title)
	for i in range(3):
		var y_base = 88 + i * 132

		var pass_btn = Button.new()
		pass_btn.text = "虚手"
		pass_btn.position = Vector2(PANEL_X + 200, y_base - 4)
		pass_btn.size = Vector2(50, 24)
		pass_btn.add_theme_font_size_override("font_size", 12)
		pass_btn.add_theme_font_override("font", _font)
		pass_btn.pressed.connect(_on_pass_pressed.bind(i))
		add_child(pass_btn)
		pass_buttons.append(pass_btn)

		var resign_btn = Button.new()
		resign_btn.text = "认输"
		resign_btn.position = Vector2(PANEL_X + 255, y_base - 4)
		resign_btn.size = Vector2(50, 24)
		resign_btn.add_theme_font_size_override("font_size", 12)
		resign_btn.add_theme_font_override("font", _font)
		resign_btn.pressed.connect(_on_resign_pressed.bind(i))
		add_child(resign_btn)
		resign_buttons.append(resign_btn)

	# 棋魂按钮 (棋盘下方)
	for i in range(3):
		var off = board_offsets[i]
		var y_btn = off.y + board_total + 62
		var x_center = off.x + board_total / 2

		var hint_b = Button.new()
		hint_b.text = "求助(%d)" % boards[i]["charges"]
		hint_b.position = Vector2(x_center - 82, y_btn)
		hint_b.size = Vector2(78, 24)
		hint_b.add_theme_font_size_override("font_size", 12)
		hint_b.add_theme_font_override("font", _font)
		hint_b.pressed.connect(_on_hint_pressed.bind(i))
		if boards[i]["card_id"] == "":
			hint_b.visible = false
		add_child(hint_b)
		hint_buttons.append(hint_b)

		var ap_btn = Button.new()
		ap_btn.text = "棋魂托管"
		ap_btn.position = Vector2(x_center + 4, y_btn)
		ap_btn.size = Vector2(78, 24)
		ap_btn.add_theme_font_size_override("font_size", 12)
		ap_btn.add_theme_font_override("font", _font)
		ap_btn.pressed.connect(_on_autopilot_pressed.bind(i))
		if boards[i]["card_id"] == "":
			ap_btn.visible = false
		add_child(ap_btn)
		autopilot_buttons.append(ap_btn)

	# 返回按钮
	var back_btn = Button.new()
	back_btn.text = "放弃返回"
	back_btn.position = Vector2(PANEL_X, 500)
	back_btn.size = Vector2(130, 34)
	back_btn.add_theme_font_size_override("font_size", 14)
	back_btn.add_theme_font_override("font", _font)
	back_btn.pressed.connect(_on_back_pressed)
	add_child(back_btn)

	# DEV 直接赢
	var win_btn = Button.new()
	win_btn.text = "DEV: 全部赢"
	win_btn.position = Vector2(PANEL_X, 540)
	win_btn.size = Vector2(130, 34)
	win_btn.add_theme_font_size_override("font_size", 13)
	win_btn.add_theme_font_override("font", _font)
	win_btn.add_theme_color_override("font_color", Color(1, 0.3, 0.3))
	win_btn.pressed.connect(_on_dev_win_all)
	add_child(win_btn)

	_update_status()


# ============================================================
# 出战棋魂选择弹窗 (剧情结束后、对弈开始前)
# ============================================================

func _show_card_select():
	var popup = CardSelectPopup.new()
	popup.setup_triple(chapter_data.get("triple_opponents", []))
	popup.cards_confirmed.connect(func(cards):
		GameManager.battle_cards = cards.duplicate()
		_card_select_canvas = null
		_start_game()
	)
	add_child(popup)
	_card_select_canvas = popup

func _update_status():
	var wins = 0
	var losses = 0
	var playing = 0
	for b in boards:
		if b["finished"]:
			if b["player_won"]:
				wins += 1
			else:
				losses += 1
		else:
			playing += 1
	_status_text = "胜 %d / 负 %d / 进行中 %d" % [wins, losses, playing]

	# 更新按钮状态
	for i in range(3):
		var disabled = boards[i]["finished"] or boards[i]["ai_thinking"] or boards[i]["autopilot"]
		if i < pass_buttons.size():
			pass_buttons[i].disabled = disabled
		if i < resign_buttons.size():
			resign_buttons[i].disabled = boards[i]["finished"]

	_update_qihun_buttons()


# ============================================================
# 计时器
# ============================================================

func _process(delta):
	if all_finished:
		return

	var need_redraw = false
	for board in boards:
		if board["finished"]:
			continue
		# 只在玩家回合且AI没在思考时计时
		if board["game"].current_player != player_color:
			continue
		if board["ai_thinking"]:
			continue

		if not board["in_byo"]:
			board["main_time"] -= delta
			if board["main_time"] <= 0.0:
				board["main_time"] = 0.0
				board["in_byo"] = true
				board["byo_time"] = board["byo_max"]
				board["_tick_accum"] = 0.0
				GameManager.play_bgm("bgm_tense")
		else:
			board["byo_time"] -= delta
			# 读秒音效：每秒滴一次
			board["_tick_accum"] += delta
			if board["_tick_accum"] >= 1.0:
				board["_tick_accum"] -= 1.0
				if board["byo_periods"] <= 1:
					GameManager.play_sfx("timer_urgent")
				else:
					GameManager.play_sfx("timer_tick")
			if board["byo_time"] <= 0.0:
				board["byo_periods"] -= 1
				if board["byo_periods"] <= 0:
					_finish_board(board, "timeout")
				else:
					board["byo_time"] = board["byo_max"]

		need_redraw = true

	if need_redraw:
		queue_redraw()


# ============================================================
# 输入处理
# ============================================================

func _input(event):
	if all_finished:
		return

	if event is InputEventMouseMotion:
		var any_changed = false
		for board in boards:
			var new_hover = _screen_to_board_for(event.position, board)
			if new_hover != board["hover_pos"]:
				board["hover_pos"] = new_hover
				any_changed = true
		if any_changed:
			queue_redraw()

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for board in boards:
			if board["finished"] or board["ai_thinking"] or board["autopilot"]:
				continue
			if board["game"].current_player != player_color:
				continue
			var pos = _screen_to_board_for(event.position, board)
			if pos.x >= 0:
				_player_place_stone(board, pos)
				return


func _screen_to_board_for(screen_pos, board):
	var local = screen_pos - global_position
	var off = board["offset"]
	var rel_x = local.x - off.x
	var rel_y = local.y - off.y

	if rel_x < 0 or rel_x > board_total or rel_y < 0 or rel_y > board_total:
		return Vector2i(-1, -1)

	var fx = (rel_y - margin + cell_size * 0.5) / cell_size
	var fy = (rel_x - margin + cell_size * 0.5) / cell_size
	var bx = int(fx)
	var by = int(fy)
	if bx >= 0 and bx < BOARD_SIZE and by >= 0 and by < BOARD_SIZE:
		var center = _board_to_screen(bx, by, off)
		if local.distance_to(center) < cell_size * 0.4:
			return Vector2i(bx, by)
	return Vector2i(-1, -1)


func _board_to_screen(x, y, off):
	return Vector2(off.x + margin + y * cell_size, off.y + margin + x * cell_size)


# ============================================================
# 落子 & AI
# ============================================================

func _player_place_stone(board, pos):
	var g = board["game"]
	# 清除棋魂建议
	board["showing_hint"] = false
	board["hint_moves"] = []
	var cap_before = g.captured[player_color]
	var error = g.try_place_stone(pos.x, pos.y, player_color)
	if error != "":
		return

	# 音效
	if g.captured[player_color] > cap_before:
		GameManager.play_sfx("stone_capture")
	else:
		GameManager.play_sfx("stone_place")

	# 重置读秒
	if board["in_byo"]:
		board["byo_time"] = board["byo_max"]

	board["ai_pass_count"] = 0
	queue_redraw()

	if g.game_over:
		_finish_board(board, "score")
		return

	# 告诉KataGo玩家的落子, 恢复NPC难度
	var k = board["katago"]
	if k and k.is_ready:
		k.play_move(pos, player_color)
		board["ai_thinking"] = true
		_update_status()
		k.set_difficulty(board["difficulty"])
		k.generate_move(opponent_color)
	else:
		# 无AI时自动pass让玩家继续
		g.pass_turn(opponent_color)


func _on_pass_pressed(board_idx):
	var board = boards[board_idx]
	if board["finished"] or board["ai_thinking"] or board["autopilot"]:
		return
	if board["game"].current_player != player_color:
		return

	# 清除棋魂建议
	board["showing_hint"] = false
	board["hint_moves"] = []

	var g = board["game"]
	g.pass_turn(player_color)
	GameManager.play_sfx("pass_move")

	# 重置读秒
	if board["in_byo"]:
		board["byo_time"] = board["byo_max"]

	queue_redraw()

	if g.game_over:
		_finish_board(board, "score")
		return

	var k = board["katago"]
	if k and k.is_ready:
		k.play_pass(player_color)
		board["ai_thinking"] = true
		_update_status()
		k.set_difficulty(board["difficulty"])
		k.generate_move(opponent_color)


func _on_resign_pressed(board_idx):
	var board = boards[board_idx]
	if board["finished"]:
		return
	board["autopilot"] = false
	board["game"].resign(player_color)
	_finish_board(board, "resign_player")


func _on_ai_move(pos, board_idx):
	var board = boards[board_idx]
	board["ai_thinking"] = false
	var g = board["game"]

	# 棋魂托管：如果是玩家回合且在托管中，这是棋魂代下的棋
	if board["autopilot"] and g.current_player == player_color:
		_on_autopilot_move_for(pos, board)
		return

	if pos == Vector2i(-2, -2):
		# AI 认输
		g.resign(opponent_color)
		_finish_board(board, "resign_ai")
		return
	elif pos == Vector2i(-1, -1):
		# AI pass
		g.pass_turn(opponent_color)
		GameManager.play_sfx("pass_move")
		board["ai_pass_count"] += 1
	else:
		var cap_before = g.captured[opponent_color]
		var error = g.try_place_stone(pos.x, pos.y, opponent_color)
		if error != "":
			g.pass_turn(opponent_color)
			board["ai_pass_count"] += 1
		else:
			if g.captured[opponent_color] > cap_before:
				GameManager.play_sfx("stone_capture")
			else:
				GameManager.play_sfx("stone_place")
			board["ai_pass_count"] = 0

	_update_status()
	queue_redraw()

	if g.game_over:
		_finish_board(board, "score")
		return

	# NPC走完后，如果该盘在托管中，自动继续棋魂代下
	if board["autopilot"] and g.current_player == player_color and not board["finished"]:
		_start_autopilot_for(board)


func _on_back_pressed():
	_stop_all_engines()
	get_tree().change_scene_to_file("res://scenes/world_map/world_map.tscn")


func _on_dev_win_all():
	for board in boards:
		if not board["finished"]:
			board["autopilot"] = false
			board["game"].resign(opponent_color)
			_finish_board(board, "resign_ai")


# ============================================================
# 棋魂辅助 (求助建议 + 托管代下)
# ============================================================

func _on_hint_pressed(board_idx):
	var board = boards[board_idx]
	if board["finished"] or board["ai_thinking"] or board["autopilot"]:
		return
	if board["game"].current_player != player_color:
		return
	var k = board["katago"]
	if not k or not k.is_ready:
		return
	if board["charges"] <= 0:
		return

	board["charges"] -= 1
	board["showing_hint"] = false
	board["hint_moves"] = []
	board["ai_thinking"] = true

	var cid = board["card_id"]
	var card = CardDataScript.get_card(cid)
	k.set_difficulty(card["profile"] if card else "preaz_15k")
	k.apply_card_attrs(cid, board["game"].move_count, BOARD_SIZE)
	k.start_analysis(player_color, 3)

	GameManager.stats["total_hints"] += 1
	GameManager.unlock_achievement("first_intervene")
	_update_status()


func _on_analysis_for(cands, board_idx):
	var board = boards[board_idx]
	board["ai_thinking"] = false
	board["hint_moves"] = []
	for j in range(mini(3, cands.size())):
		var p = cands[j].get("pos", Vector2i(-1, -1))
		if p.x >= 0:
			board["hint_moves"].append(p)
	board["showing_hint"] = board["hint_moves"].size() > 0
	_update_status()
	queue_redraw()


func _on_autopilot_pressed(board_idx):
	var board = boards[board_idx]
	if board["finished"] or board["ai_thinking"]:
		return
	if not board["autopilot"]:
		# 开启托管：检查是否还有次数
		if board["charges"] <= 0:
			return
	board["autopilot"] = not board["autopilot"]
	if board["autopilot"]:
		board["showing_hint"] = false
		board["hint_moves"] = []
		GameManager.stats["total_autopilot"] += 1
		GameManager.unlock_achievement("first_autopilot")
		if board["game"].current_player == player_color and not board["ai_thinking"]:
			_start_autopilot_for(board)
	_update_status()
	queue_redraw()


func _start_autopilot_for(board):
	if board["finished"] or not board["autopilot"]:
		return
	var k = board["katago"]
	if not k or not k.is_ready:
		return
	if board["charges"] <= 0:
		board["autopilot"] = false
		_update_status()
		return

	board["charges"] -= 1
	board["ai_thinking"] = true
	var cid = board["card_id"]
	var card = CardDataScript.get_card(cid)
	k.set_difficulty(card["profile"] if card else "preaz_15k")
	k.apply_card_attrs(cid, board["game"].move_count, BOARD_SIZE)
	# 棋魂托管不认输
	k._send_command("kata-set-param resignThreshold -1.0")
	k.generate_move(player_color)
	_update_status()


func _on_autopilot_move_for(pos, board):
	# 棋魂托管落子完成 — 恢复认输阈值
	var k = board["katago"]
	if k:
		k._send_command("kata-set-param resignThreshold -0.95")
	board["ai_thinking"] = false
	var g = board["game"]

	if pos == Vector2i(-1, -1) or pos == Vector2i(-2, -2):
		g.pass_turn(player_color)
		GameManager.play_sfx("pass_move")
	else:
		var cap_before = g.captured[player_color]
		var error = g.try_place_stone(pos.x, pos.y, player_color)
		if error != "":
			g.pass_turn(player_color)
			if k:
				k._send_command("undo")
				k.play_pass(player_color)
		else:
			if g.captured[player_color] > cap_before:
				GameManager.play_sfx("stone_capture")
			else:
				GameManager.play_sfx("stone_place")

	# 重置读秒
	if board["in_byo"]:
		board["byo_time"] = board["byo_max"]

	_update_status()
	queue_redraw()

	if g.game_over:
		_finish_board(board, "score")
		return

	# 托管继续：让NPC走
	if board["autopilot"]:
		board["ai_thinking"] = true
		k.set_difficulty(board["difficulty"])
		k.generate_move(opponent_color)
		_update_status()


func _update_qihun_buttons():
	for i in range(3):
		if i >= boards.size():
			break
		var board = boards[i]
		if i < hint_buttons.size():
			var hb = hint_buttons[i]
			hb.text = "求助(%d)" % board["charges"]
			hb.disabled = board["finished"] or board["ai_thinking"] or board["autopilot"] or board["charges"] <= 0 or board["game"].current_player != player_color
		if i < autopilot_buttons.size():
			var ab = autopilot_buttons[i]
			ab.text = "收回控制" if board["autopilot"] else "棋魂托管"
			ab.disabled = board["finished"] or (not board["autopilot"] and board["charges"] <= 0)


# ============================================================
# 棋盘结束 & 总结
# ============================================================

func _finish_board(board, reason):
	if board["finished"]:
		return
	board["finished"] = true
	board["reason"] = reason
	var g = board["game"]

	if reason == "score":
		var k = board["katago"]
		k.request_final_score()
		var result_text = await k.score_calculated
		if result_text.begins_with("B"):
			g.winner = 1
		elif result_text.begins_with("W"):
			g.winner = 2
		board["winner"] = g.winner
	elif reason == "resign_ai":
		board["winner"] = player_color
	elif reason == "resign_player":
		board["winner"] = opponent_color
	elif reason == "timeout":
		g.game_over = true
		g.winner = opponent_color
		board["winner"] = opponent_color

	board["player_won"] = (board["winner"] == player_color)

	# 停止该盘的KataGo
	if board["katago"]:
		board["katago"].stop_engine()

	_update_status()
	queue_redraw()
	_check_all_done()


func _check_all_done():
	for b in boards:
		if not b["finished"]:
			return

	all_finished = true

	# 延迟后跳转结果页
	var timer = get_tree().create_timer(2.5)
	timer.timeout.connect(_go_to_result)


func _go_to_result():
	var wins = 0
	var triple_results = []
	for b in boards:
		if b["player_won"]:
			wins += 1
		triple_results.append({
			"npc_name": b["npc_name"],
			"winner": b["winner"],
			"reason": b["reason"],
			"scores": b["scores"],
			"player_won": b["player_won"],
		})

	var player_won_overall = wins >= 2
	GameManager.last_result = {
		"winner": player_color if player_won_overall else opponent_color,
		"reason": "triple_board",
		"scores": {},
		"triple_results": triple_results,
	}

	_stop_all_engines()
	get_tree().change_scene_to_file("res://scenes/result/game_result.tscn")


func _stop_all_engines():
	for b in boards:
		if b["katago"]:
			b["katago"].stop_engine()


func _exit_tree():
	_stop_all_engines()


# ============================================================
# 渲染
# ============================================================

func _draw():
	for board in boards:
		_draw_single_board(board)
		_draw_board_info(board)
	_draw_right_panel()


func _draw_single_board(board):
	var off = board["offset"]
	var g = board["game"]

	# 棋盘背景
	draw_rect(Rect2(off.x, off.y, board_total, board_total), COLOR_BOARD)

	# 网格线
	for i in range(BOARD_SIZE):
		var sx = off.x + margin + i * cell_size
		var sy0 = off.y + margin
		var sy1 = off.y + margin + (BOARD_SIZE - 1) * cell_size
		draw_line(Vector2(sx, sy0), Vector2(sx, sy1), COLOR_LINE, 1.2)
		var sy = off.y + margin + i * cell_size
		var sx0 = off.x + margin
		var sx1 = off.x + margin + (BOARD_SIZE - 1) * cell_size
		draw_line(Vector2(sx0, sy), Vector2(sx1, sy), COLOR_LINE, 1.2)

	# 星位
	for sp in star_points:
		var pos = _board_to_screen(sp.x, sp.y, off)
		draw_circle(pos, 3.0, COLOR_LINE)

	# 棋子阴影
	for x in range(BOARD_SIZE):
		for y in range(BOARD_SIZE):
			if g.board[x][y] != 0:
				var pos = _board_to_screen(x, y, off)
				draw_circle(pos + Vector2(1.5, 1.5), stone_radius + 0.5, Color(0, 0, 0, 0.25))

	# 棋子本体
	for x in range(BOARD_SIZE):
		for y in range(BOARD_SIZE):
			if g.board[x][y] != 0:
				var pos = _board_to_screen(x, y, off)
				if g.board[x][y] == 1:
					draw_circle(pos, stone_radius, COLOR_BLACK)
					draw_circle(pos + Vector2(-2, -2), stone_radius * 0.4, Color(0.25, 0.25, 0.28, 0.35))
					draw_circle(pos + Vector2(-1, -1), stone_radius * 0.18, Color(0.45, 0.45, 0.5, 0.3))
				else:
					draw_circle(pos, stone_radius, COLOR_WHITE)
					draw_arc(pos, stone_radius, 0, TAU, 48, Color(0.4, 0.38, 0.35), 1.2)
					draw_circle(pos + Vector2(-2, -2), stone_radius * 0.35, Color(1, 1, 1, 0.45))

	# 最后一手标记
	if g.last_move.x >= 0:
		var pos = _board_to_screen(g.last_move.x, g.last_move.y, off)
		var mc = COLOR_WHITE if g.board[g.last_move.x][g.last_move.y] == 1 else COLOR_BLACK
		draw_circle(pos, 4.0, mc)

	# 悬停预览
	var hp = board["hover_pos"]
	if hp.x >= 0 and not board["finished"] and not board["ai_thinking"]:
		if g.current_player == player_color and g.board[hp.x][hp.y] == 0:
			var pos = _board_to_screen(hp.x, hp.y, off)
			draw_circle(pos, stone_radius, Color(0.08, 0.08, 0.08, 0.3))

	# 棋魂建议 (蓝色半透明圆)
	if board["showing_hint"] and board["hint_moves"].size() > 0:
		for bp in board["hint_moves"]:
			if bp.x >= 0:
				var hpos = _board_to_screen(bp.x, bp.y, off)
				draw_circle(hpos, stone_radius, COLOR_CANDIDATE)
		# 首选建议金色边框
		if board["hint_moves"][0].x >= 0:
			var best_pos = _board_to_screen(board["hint_moves"][0].x, board["hint_moves"][0].y, off)
			draw_arc(best_pos, stone_radius + 2, 0, TAU, 32, Color(0.85, 0.65, 0.15, 0.7), 2.0)

	# 结束覆盖
	if board["finished"]:
		var overlay_c = Color(0.1, 0.55, 0.15, 0.12) if board["player_won"] else Color(0.7, 0.15, 0.15, 0.12)
		draw_rect(Rect2(off.x, off.y, board_total, board_total), overlay_c)


func _draw_board_info(board):
	var off = board["offset"]
	var _font = ThemeDB.fallback_font
	var cx = off.x + board_total * 0.5

	# 对手名
	var name_text = board["npc_name"]
	var nw = _font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	draw_string(_font, Vector2(cx - nw * 0.5, off.y + board_total + 18),
		name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UITheme.TEXT_NPC)

	# 计时器
	var timer_text = _format_timer(board)
	var tw = _font.get_string_size(timer_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var timer_color = UITheme.TEXT_MEDIUM
	if board["in_byo"]:
		if board["byo_periods"] <= 1:
			timer_color = UITheme.CLR_DEFEAT
		else:
			timer_color = Color(0.7, 0.5, 0.1)
	draw_string(_font, Vector2(cx - tw * 0.5, off.y + board_total + 36),
		timer_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, timer_color)

	# 状态 (手数 或 胜/负)
	var status_text = ""
	var status_color = UITheme.TEXT_MEDIUM
	if board["finished"]:
		if board["player_won"]:
			status_text = "胜"
			status_color = UITheme.CLR_VICTORY
		else:
			var reason = board["reason"]
			if reason == "timeout":
				status_text = "负 (超时)"
			elif reason == "resign_player":
				status_text = "负 (认输)"
			else:
				status_text = "负"
			status_color = UITheme.CLR_DEFEAT
	else:
		if board["autopilot"]:
			if board["ai_thinking"]:
				status_text = "棋魂托管中..."
			else:
				status_text = "棋魂托管 · 手数: %d" % board["game"].move_count
			status_color = Color(0.2, 0.25, 0.55)
		elif board["ai_thinking"]:
			status_text = "对手思考中..."
		elif board["showing_hint"]:
			status_text = "棋魂建议 · 请落子"
			status_color = Color(0.2, 0.25, 0.55)
		else:
			status_text = "手数: %d" % board["game"].move_count
	var sw = _font.get_string_size(status_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_string(_font, Vector2(cx - sw * 0.5, off.y + board_total + 54),
		status_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, status_color)


func _draw_right_panel():
	if boards.size() < 3:
		return
	var font = ThemeDB.fallback_font
	var rx = float(PANEL_X)
	var ink_dark = UITheme.TEXT_PRIMARY
	var ink_mid = UITheme.TEXT_MEDIUM
	var ink_light = UITheme.TEXT_SECONDARY
	var card_color = Color(0.2, 0.5, 0.4)
	var npc_color = Color(0.6, 0.25, 0.2)
	var sep_color = Color(0.7, 0.65, 0.55, 0.5)

	# Title
	draw_string(font, Vector2(rx, 32), "中日对决 · 车轮战",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UITheme.TEXT_TITLE)
	# Subtitle
	draw_string(font, Vector2(rx, 52), "一人对三 · 执黑 · 每局一位棋魂",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink_light)
	# Score
	draw_string(font, Vector2(rx, 74), _status_text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ink_dark)

	# Separator
	draw_line(Vector2(rx, 82), Vector2(rx + 310, 82), sep_color, 1.0)

	var bar_w = 45.0

	for i in range(3):
		var board = boards[i]
		var y = 88.0 + i * 132.0

		# Board title with result
		var title_text = "棋盘%d: vs %s" % [i + 1, board["npc_name"]]
		var title_color = UITheme.TEXT_NPC
		if board["finished"]:
			if board["player_won"]:
				title_text += "  胜"
				title_color = UITheme.CLR_VICTORY
			else:
				title_text += "  负"
				title_color = UITheme.CLR_DEFEAT
		draw_string(font, Vector2(rx, y + 13), title_text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, title_color)

		# Card name
		var card_text = "棋魂: %s" % board.get("card_display", "无棋魂")
		draw_string(font, Vector2(rx, y + 28), card_text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 11, card_color)

		# Column headers
		draw_string(font, Vector2(rx + 20, y + 40), "棋魂",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 9, card_color)
		draw_string(font, Vector2(rx + 92, y + 40), "对手",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 9, npc_color)

		# 5 attr comparison bars
		var comp_y = y + 44.0
		var ca = board.get("card_attrs", {})
		var na = board.get("npc_attrs", {})

		for akey in CardDataScript.ATTR_KEYS:
			var cv = ca.get(akey, 0)
			var nv = na.get(akey, 0)
			var aname = CardDataScript.get_attr_name(akey)

			# Card value + bar
			draw_string(font, Vector2(rx, comp_y + 10), str(cv),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 10, card_color)
			draw_rect(Rect2(rx + 18, comp_y + 2, bar_w, 8), UITheme.BG_SECTION)
			draw_rect(Rect2(rx + 18, comp_y + 2, cv / 99.0 * bar_w, 8), card_color)

			# Attr name
			draw_string(font, Vector2(rx + 66, comp_y + 10), aname,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ink_mid)

			# NPC bar + value
			draw_rect(Rect2(rx + 88, comp_y + 2, bar_w, 8), UITheme.BG_SECTION)
			draw_rect(Rect2(rx + 88, comp_y + 2, nv / 99.0 * bar_w, 8), npc_color)
			draw_string(font, Vector2(rx + 136, comp_y + 10), str(nv),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 10, npc_color)

			# Advantage indicator
			if cv > nv:
				draw_string(font, Vector2(rx - 6, comp_y + 10), "▸",
					HORIZONTAL_ALIGNMENT_LEFT, -1, 7, card_color)
			elif nv > cv:
				draw_string(font, Vector2(rx + 150, comp_y + 10), "◂",
					HORIZONTAL_ALIGNMENT_LEFT, -1, 7, npc_color)

			comp_y += 13.0

		# Total ability
		var card_total = 0
		var npc_total = 0
		for akey in CardDataScript.ATTR_KEYS:
			card_total += ca.get(akey, 0)
			npc_total += na.get(akey, 0)
		var card_avg = int(card_total / 5.0)
		var npc_avg = int(npc_total / 5.0)
		var avg_color = card_color if card_avg >= npc_avg else npc_color
		draw_string(font, Vector2(rx, comp_y + 12), "能力 %d vs %d" % [card_avg, npc_avg],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 11, avg_color)

		# Separator between boards
		if i < 2:
			draw_line(Vector2(rx, y + 128), Vector2(rx + 310, y + 128), sep_color, 1.0)


func _format_timer(board):
	if board["finished"]:
		return "--:--"
	if board["in_byo"]:
		return "读秒 %ds (%d)" % [int(ceil(board["byo_time"])), board["byo_periods"]]
	else:
		var t = int(board["main_time"])
		@warning_ignore("integer_division")
		var m = t / 60
		var s = t % 60
		return "%d:%02d" % [m, s]
