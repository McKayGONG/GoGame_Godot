extends Node2D

## 棋谱回放 — 逐步显示 + 分析模式（推演变化 + AI评估）

const GoGameScript = preload("res://scripts/go_game.gd")
const UITheme = preload("res://scripts/ui_theme.gd")
const KataGoScript = preload("res://scripts/katago_engine.gd")

var board_size = 19
var cell_size = 30
var margin = 30
var stone_radius = 13.0

var board = []
var move_history = []
var setup_stones = []  # [[x, y, color], ...]
var current_step = 0
var auto_playing = false
var komi = 7.5

# UI
var step_label = null
var prev_btn = null
var next_btn = null
var auto_btn = null
var back_btn = null
var first_btn = null
var last_btn = null

# 分析模式
var analysis_mode = false
var analysis_branch_point = 0
var analysis_moves = []  # [{"x":, "y":, "color":}, ...]
var analysis_game = null  # GoGame 实例
var ai_analysis = false
var ai_thinking = false
var hover_pos = Vector2i(-1, -1)

# KataGo (懒加载)
var katago = null
var katago_started = false
var eval_candidates = []
var eval_winrate = -1.0
var eval_color = 1

# 分析模式 UI
var analysis_btn = null
var ai_toggle_btn = null
var undo_btn = null
var return_btn = null
var var_label = null
var eval_label = null
var cand_label = null

var replay_title = "棋谱回放"
var from_sgf = false


func _ready():
	# 优先从 replay_data 加载（SGF 文件）
	if GameManager.replay_data != null:
		from_sgf = true
		var rd = GameManager.replay_data
		board_size = rd["board_size"]
		komi = rd["komi"]
		move_history = rd["move_history"].duplicate(true)
		setup_stones = rd["setup_stones"].duplicate(true)
		var info = rd.get("info", {})
		var parts = []
		if info.has("black"):
			parts.append(info["black"] + "(黑)")
		if info.has("white"):
			parts.append("vs " + info["white"] + "(白)")
		if info.has("result"):
			var r = info["result"]
			if r == "B+R":
				parts.append("黑胜(白认输)")
			elif r == "W+R":
				parts.append("白胜(黑认输)")
			elif r.begins_with("B+"):
				parts.append("黑胜%s目" % r.substr(2))
			elif r.begins_with("W+"):
				parts.append("白胜%s目" % r.substr(2))
			else:
				parts.append(r)
		if parts.size() > 0:
			replay_title = " ".join(parts)
		GameManager.replay_data = null
	else:
		# 从当前对局读取
		var game = GameManager.current_game
		if game:
			board_size = game.board_size
			komi = game.komi
			move_history = game.move_history.duplicate(true)
			for s in game.setup_black:
				setup_stones.append([s[0], s[1], 1])
			for s in game.setup_white:
				setup_stones.append([s[0], s[1], 2])
			# 标题: 玩家 vs NPC
			var npc = GameManager.current_npc
			var result = GameManager.last_result
			var parts = []
			var pname = GameManager.player_name if GameManager.player_name != "" else "玩家"
			if GameManager.player_color == 1:
				parts.append("%s(黑) vs %s(白)" % [pname, npc])
			else:
				parts.append("%s(黑) vs %s(白)" % [npc, pname])
			var r = result.get("reason", "")
			if r == "score":
				var sc = result.get("scores", {})
				parts.append("黑%.1f 白%.1f" % [sc.get("black", 0), sc.get("white", 0)])
			elif r == "resign":
				var w = result.get("winner", 0)
				parts.append("黑胜(白认输)" if w == 1 else "白胜(黑认输)")
			if parts.size() > 0:
				replay_title = "  ".join(parts)

	_calc_layout()
	_build_ui()
	_goto_step(0)


func _calc_layout():
	var max_px = 560
	cell_size = int(max_px / (board_size + 1))
	stone_radius = cell_size * 0.43
	margin = int(cell_size * 0.7)


func _build_ui():
	var total = (board_size - 1) * cell_size + margin * 2

	# 背景
	var bg = ColorRect.new()
	bg.position = Vector2(-20, -20)
	bg.size = Vector2(1300, 740)
	bg.color = UITheme.BG_XUAN
	bg.z_index = -1
	add_child(bg)

	# 标题
	var title = Label.new()
	title.position = Vector2(total + 20, 15)
	title.text = replay_title
	title.add_theme_font_override("font", ThemeDB.fallback_font)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", UITheme.TEXT_TITLE)
	add_child(title)

	# 步数
	step_label = Label.new()
	step_label.position = Vector2(total + 20, 55)
	step_label.text = "0 / %d" % move_history.size()
	step_label.add_theme_font_override("font", ThemeDB.fallback_font)
	step_label.add_theme_font_size_override("font_size", 18)
	step_label.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	add_child(step_label)

	# 按钮
	var btn_x = total + 20
	var btn_w = 100

	first_btn = Button.new()
	first_btn.text = "|< 开局"
	first_btn.position = Vector2(btn_x, 90)
	first_btn.size = Vector2(btn_w, 38)
	first_btn.pressed.connect(func():
		_exit_analysis_if_active()
		auto_playing = false
		_goto_step(0)
	)
	add_child(first_btn)

	last_btn = Button.new()
	last_btn.text = "终局 >|"
	last_btn.position = Vector2(btn_x + btn_w + 10, 90)
	last_btn.size = Vector2(btn_w, 38)
	last_btn.pressed.connect(func():
		_exit_analysis_if_active()
		auto_playing = false
		_goto_step(move_history.size())
	)
	add_child(last_btn)

	prev_btn = Button.new()
	prev_btn.text = "< 上一手"
	prev_btn.position = Vector2(btn_x, 138)
	prev_btn.size = Vector2(btn_w, 38)
	prev_btn.pressed.connect(func():
		_exit_analysis_if_active()
		auto_playing = false
		_goto_step(current_step - 1)
	)
	add_child(prev_btn)

	next_btn = Button.new()
	next_btn.text = "下一手 >"
	next_btn.position = Vector2(btn_x + btn_w + 10, 138)
	next_btn.size = Vector2(btn_w, 38)
	next_btn.pressed.connect(func():
		_exit_analysis_if_active()
		auto_playing = false
		_goto_step(current_step + 1)
	)
	add_child(next_btn)

	auto_btn = Button.new()
	auto_btn.text = "自动播放"
	auto_btn.position = Vector2(btn_x, 190)
	auto_btn.size = Vector2(btn_w * 2 + 10, 38)
	auto_btn.pressed.connect(_on_auto)
	add_child(auto_btn)

	# --- 分析模式按钮 ---
	var sep_y = 245

	analysis_btn = Button.new()
	analysis_btn.text = "分析模式"
	analysis_btn.position = Vector2(btn_x, sep_y)
	analysis_btn.size = Vector2(btn_w * 2 + 10, 38)
	analysis_btn.pressed.connect(_on_analysis_toggle)
	add_child(analysis_btn)

	ai_toggle_btn = Button.new()
	ai_toggle_btn.text = "AI推演: 关"
	ai_toggle_btn.position = Vector2(btn_x, sep_y + 48)
	ai_toggle_btn.size = Vector2(btn_w * 2 + 10, 38)
	ai_toggle_btn.pressed.connect(_on_ai_toggle)
	ai_toggle_btn.visible = false
	add_child(ai_toggle_btn)

	undo_btn = Button.new()
	undo_btn.text = "悔一手 (Z)"
	undo_btn.position = Vector2(btn_x, sep_y + 96)
	undo_btn.size = Vector2(btn_w, 38)
	undo_btn.pressed.connect(_analysis_undo)
	undo_btn.visible = false
	add_child(undo_btn)

	return_btn = Button.new()
	return_btn.text = "返回主线"
	return_btn.position = Vector2(btn_x + btn_w + 10, sep_y + 96)
	return_btn.size = Vector2(btn_w, 38)
	return_btn.pressed.connect(_analysis_return)
	return_btn.visible = false
	add_child(return_btn)

	var_label = Label.new()
	var_label.position = Vector2(btn_x, sep_y + 142)
	var_label.text = ""
	var_label.add_theme_font_override("font", ThemeDB.fallback_font)
	var_label.add_theme_font_size_override("font_size", 16)
	var_label.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
	var_label.visible = false
	add_child(var_label)

	eval_label = Label.new()
	eval_label.position = Vector2(btn_x, sep_y + 165)
	eval_label.text = ""
	eval_label.add_theme_font_override("font", ThemeDB.fallback_font)
	eval_label.add_theme_font_size_override("font_size", 16)
	eval_label.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	eval_label.visible = false
	add_child(eval_label)

	cand_label = Label.new()
	cand_label.position = Vector2(btn_x, sep_y + 188)
	cand_label.text = ""
	cand_label.add_theme_font_override("font", ThemeDB.fallback_font)
	cand_label.add_theme_font_size_override("font_size", 14)
	cand_label.add_theme_color_override("font_color", UITheme.TEXT_HINT)
	cand_label.visible = false
	add_child(cand_label)

	# --- 返回按钮 ---
	var back_y = sep_y + 220

	back_btn = Button.new()
	back_btn.position = Vector2(btn_x, back_y)
	back_btn.size = Vector2(btn_w * 2 + 10, 38)

	var ret_scene = GameManager.replay_return_scene
	if ret_scene != "":
		back_btn.text = "返回"
		back_btn.pressed.connect(func():
			_cleanup()
			GameManager.replay_return_scene = ""
			get_tree().change_scene_to_file(ret_scene)
		)
	elif from_sgf:
		back_btn.text = "返回地图"
		back_btn.pressed.connect(func():
			_cleanup()
			get_tree().change_scene_to_file("res://scenes/world_map/world_map.tscn")
		)
	else:
		back_btn.text = "返回结果"
		back_btn.pressed.connect(func():
			_cleanup()
			get_tree().change_scene_to_file("res://scenes/result/game_result.tscn")
		)
	add_child(back_btn)

	if ret_scene == "" and not from_sgf:
		var menu_btn = Button.new()
		menu_btn.text = "返回地图"
		menu_btn.position = Vector2(btn_x, back_y + 48)
		menu_btn.size = Vector2(btn_w * 2 + 10, 38)
		menu_btn.pressed.connect(func():
			_cleanup()
			get_tree().change_scene_to_file("res://scenes/world_map/world_map.tscn")
		)
		add_child(menu_btn)


func _cleanup():
	auto_playing = false
	_stop_katago()


func _goto_step(step):
	current_step = clampi(step, 0, move_history.size())
	_rebuild_board()
	if step_label:
		step_label.text = "第 %d / %d 手" % [current_step, move_history.size()]
	queue_redraw()


func _rebuild_board():
	# 用 GoGame 重新模拟到当前步数（正确处理提子）
	var sim = GoGameScript.new()
	sim.reset(board_size, komi)
	if setup_stones.size() > 0:
		sim.setup_position(setup_stones)

	for i in range(current_step):
		var m = move_history[i]
		sim.current_player = m["color"]
		if m["x"] == -1:
			sim.pass_turn(m["color"])
		else:
			sim.try_place_stone(m["x"], m["y"], m["color"])

	board = sim.board


func _on_auto():
	if analysis_mode:
		return
	auto_playing = not auto_playing
	if auto_btn:
		auto_btn.text = "暂停" if auto_playing else "自动播放"
	if auto_playing:
		_auto_step()


func _auto_step():
	if not auto_playing or current_step >= move_history.size():
		auto_playing = false
		if auto_btn:
			auto_btn.text = "自动播放"
		return
	_goto_step(current_step + 1)
	await get_tree().create_timer(0.5).timeout
	_auto_step()


## ---- 分析模式 ----

func _on_analysis_toggle():
	if analysis_mode:
		_exit_analysis()
	else:
		_enter_analysis()


func _enter_analysis():
	auto_playing = false
	if auto_btn:
		auto_btn.text = "自动播放"
	analysis_mode = true
	analysis_branch_point = current_step
	analysis_moves = []

	# 创建分析局面
	_rebuild_analysis_game()

	# 更新 UI
	analysis_btn.text = "退出分析"
	ai_toggle_btn.visible = true
	undo_btn.visible = true
	return_btn.visible = true
	var_label.visible = true
	eval_label.visible = true
	cand_label.visible = true
	_update_analysis_ui()

	# 启动 KataGo 进行评估
	_ensure_katago()
	if katago_started:
		_sync_katago_state()
		_request_eval()

	queue_redraw()


func _exit_analysis():
	analysis_mode = false
	analysis_moves = []
	analysis_game = null
	ai_analysis = false
	ai_thinking = false
	eval_candidates = []
	eval_winrate = -1.0
	hover_pos = Vector2i(-1, -1)

	# 恢复主线棋盘
	_rebuild_board()

	# 更新 UI
	analysis_btn.text = "分析模式"
	ai_toggle_btn.visible = false
	ai_toggle_btn.text = "AI推演: 关"
	undo_btn.visible = false
	return_btn.visible = false
	var_label.visible = false
	eval_label.visible = false
	cand_label.visible = false

	queue_redraw()


func _exit_analysis_if_active():
	if analysis_mode:
		_exit_analysis()


func _rebuild_analysis_game():
	analysis_game = GoGameScript.new()
	analysis_game.reset(board_size, komi)
	if setup_stones.size() > 0:
		analysis_game.setup_position(setup_stones)

	# 回放主线到分支点
	for i in range(analysis_branch_point):
		var m = move_history[i]
		analysis_game.current_player = m["color"]
		if m["x"] == -1:
			analysis_game.pass_turn(m["color"])
		else:
			analysis_game.try_place_stone(m["x"], m["y"], m["color"])

	# 回放变化手
	for m in analysis_moves:
		analysis_game.current_player = m["color"]
		if m["x"] == -1:
			analysis_game.pass_turn(m["color"])
		else:
			analysis_game.try_place_stone(m["x"], m["y"], m["color"])

	board = analysis_game.board


func _analysis_place_stone(pos):
	if not analysis_mode or ai_thinking:
		return
	if analysis_game == null:
		return

	var color = analysis_game.current_player
	var error = analysis_game.try_place_stone(pos.x, pos.y, color)
	if error != "":
		return

	analysis_moves.append({"x": pos.x, "y": pos.y, "color": color})
	board = analysis_game.board
	GameManager.play_sfx("stone_place")
	_update_analysis_ui()
	queue_redraw()

	# 同步给 KataGo
	if katago_started:
		katago.play_move(pos, color)

	# AI推演: 让AI回应对手
	if ai_analysis and katago_started and not analysis_game.game_over:
		ai_thinking = true
		_update_analysis_ui()
		katago.generate_move(analysis_game.current_player)
	elif katago_started:
		_request_eval()


func _analysis_undo():
	if not analysis_mode or analysis_moves.size() == 0 or ai_thinking:
		return

	analysis_moves.pop_back()
	_rebuild_analysis_game()

	# 重新同步 KataGo
	if katago_started:
		_sync_katago_state()
		_request_eval()

	_update_analysis_ui()
	queue_redraw()


func _analysis_return():
	_exit_analysis()


func _update_analysis_ui():
	if var_label:
		if analysis_moves.size() > 0:
			var_label.text = "变化: 第 %d 手" % analysis_moves.size()
		else:
			var_label.text = "点击棋盘落子推演"

	if eval_label:
		if ai_thinking:
			eval_label.text = "AI思考中..."
		elif eval_winrate >= 0:
			var bwr = eval_winrate * 100.0
			eval_label.text = "胜率: 黑 %.1f%% | 白 %.1f%%" % [bwr, 100.0 - bwr]
		else:
			eval_label.text = ""

	if cand_label:
		if eval_candidates.size() > 0 and not ai_thinking:
			var parts = []
			for i in range(min(3, eval_candidates.size())):
				var c = eval_candidates[i]
				var gtp = c.get("gtp_move", "?")
				var wr = c.get("winrate", 0) * 100.0
				parts.append("%s=%.0f%%" % [gtp, wr])
			cand_label.text = "候选: " + " ".join(parts)
		else:
			cand_label.text = ""

	if undo_btn:
		undo_btn.disabled = analysis_moves.size() == 0 or ai_thinking


func _on_ai_toggle():
	ai_analysis = not ai_analysis
	if ai_toggle_btn:
		ai_toggle_btn.text = "AI推演: 开" if ai_analysis else "AI推演: 关"
	if ai_analysis:
		_ensure_katago()


## ---- KataGo 集成 ----

func _ensure_katago():
	if katago_started:
		return

	katago = KataGoScript.new()
	add_child(katago)

	var paths = GameManager.get_katago_paths()
	if not FileAccess.file_exists(paths.exe) or not FileAccess.file_exists(paths.model):
		print("KataGo not found, analysis disabled")
		return

	katago.board_size = board_size
	# 分析用最强AI (不用humanSL)
	var ok = katago.start_engine(paths.exe, paths.cfg, paths.model)
	if not ok:
		print("KataGo failed to start")
		return

	katago_started = true
	katago.move_generated.connect(_on_katago_move)
	katago.analysis_received.connect(_on_katago_analysis)

	# 同步当前局面
	_sync_katago_state()


func _sync_katago_state():
	if not katago_started:
		return
	katago.clear_board()

	# 置石 (让子/残局)
	if setup_stones.size() > 0:
		katago.replay_moves(setup_stones)

	# 回放主线到分支点
	var end_step = analysis_branch_point if analysis_mode else current_step
	var moves = []
	for i in range(end_step):
		var m = move_history[i]
		moves.append([m["x"], m["y"], m["color"]])
	if moves.size() > 0:
		katago.replay_moves(moves)

	# 回放变化手
	if analysis_mode:
		for m in analysis_moves:
			katago.play_move(Vector2i(m["x"], m["y"]), m["color"])


func _request_eval():
	if not katago_started or not analysis_mode:
		return
	var color = 1
	if analysis_game:
		color = analysis_game.current_player
	eval_color = color
	katago.start_analysis(color, 5, true, true)


func _on_katago_move(pos):
	if not analysis_mode or not ai_thinking:
		return
	ai_thinking = false

	if analysis_game == null:
		_update_analysis_ui()
		queue_redraw()
		return

	var color = analysis_game.current_player

	if pos == Vector2i(-2, -2):
		# AI 认输 — 跳过
		_update_analysis_ui()
		if katago_started:
			_request_eval()
		queue_redraw()
		return

	if pos == Vector2i(-1, -1):
		# 虚手
		analysis_game.pass_turn(color)
		analysis_moves.append({"x": -1, "y": -1, "color": color})
		board = analysis_game.board
		GameManager.play_sfx("pass_move")
	else:
		var error = analysis_game.try_place_stone(pos.x, pos.y, color)
		if error != "":
			analysis_game.pass_turn(color)
			analysis_moves.append({"x": -1, "y": -1, "color": color})
		else:
			analysis_moves.append({"x": pos.x, "y": pos.y, "color": color})
			GameManager.play_sfx("stone_place")
		board = analysis_game.board

	_update_analysis_ui()
	queue_redraw()
	if katago_started:
		_request_eval()


func _on_katago_analysis(candidates):
	eval_candidates = candidates
	if candidates.size() > 0:
		var best = candidates[0]
		eval_winrate = best.get("winrate", -1.0)
		# 胜率从被分析方视角，转换为黑方视角
		if eval_color == 2:
			eval_winrate = 1.0 - eval_winrate
	else:
		eval_winrate = -1.0
	_update_analysis_ui()
	queue_redraw()


func _stop_katago():
	if katago and katago_started:
		katago.stop_engine()
		katago_started = false


func _exit_tree():
	_stop_katago()


## ---- 输入 ----

func _input(event):
	# 分析模式: 鼠标悬停预览
	if analysis_mode and event is InputEventMouseMotion:
		var old_hover = hover_pos
		hover_pos = _screen_to_board(event.position)
		if hover_pos != old_hover:
			queue_redraw()

	# 分析模式: 鼠标点击落子
	if analysis_mode and event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not ai_thinking:
			var pos = _screen_to_board(event.position)
			if pos.x >= 0 and pos.y >= 0:
				_analysis_place_stone(pos)

	# 键盘
	if event is InputEventKey and event.pressed:
		# 分析模式特有快捷键
		if analysis_mode:
			if event.keycode == KEY_Z:
				_analysis_undo()
				return
			elif event.keycode == KEY_ESCAPE:
				_analysis_return()
				return

		# 通用导航
		if event.keycode == KEY_LEFT:
			_exit_analysis_if_active()
			auto_playing = false
			_goto_step(current_step - 1)
		elif event.keycode == KEY_RIGHT:
			_exit_analysis_if_active()
			auto_playing = false
			_goto_step(current_step + 1)
		elif event.keycode == KEY_HOME:
			_exit_analysis_if_active()
			auto_playing = false
			_goto_step(0)
		elif event.keycode == KEY_END:
			_exit_analysis_if_active()
			auto_playing = false
			_goto_step(move_history.size())
		elif event.keycode == KEY_SPACE:
			if not analysis_mode:
				_on_auto()


func _screen_to_board(screen_pos):
	var dx = screen_pos.x - margin
	var dy = screen_pos.y - margin
	var x = int(round(dy / float(cell_size)))
	var y = int(round(dx / float(cell_size)))
	if x < 0 or x >= board_size or y < 0 or y >= board_size:
		return Vector2i(-1, -1)
	return Vector2i(x, y)


## ---- 渲染 ----

func _draw():
	var total = (board_size - 1) * cell_size + margin * 2

	# 棋盘背景
	draw_rect(Rect2(0, 0, total, total), Color(0.87, 0.72, 0.47))

	# 网格线
	for i in range(board_size):
		var pos_val = margin + i * cell_size
		var end_val = margin + (board_size - 1) * cell_size
		draw_line(Vector2(pos_val, margin), Vector2(pos_val, end_val), UITheme.TEXT_DARK_INK, 1.5)
		draw_line(Vector2(margin, pos_val), Vector2(end_val, pos_val), UITheme.TEXT_DARK_INK, 1.5)

	# 星位
	var stars = _get_star_points()
	for sp in stars:
		var p = Vector2(margin + sp.y * cell_size, margin + sp.x * cell_size)
		draw_circle(p, 4.0, UITheme.TEXT_DARK_INK)

	# 棋子
	for x in range(board_size):
		for y in range(board_size):
			if board[x][y] != 0:
				var p = Vector2(margin + y * cell_size, margin + x * cell_size)
				# 阴影
				draw_circle(p + Vector2(1.5, 1.5), stone_radius, Color(0.0, 0.0, 0.0, 0.2))
				# 棋子
				var color = Color(0.08, 0.08, 0.08) if board[x][y] == 1 else Color(0.95, 0.95, 0.92)
				draw_circle(p, stone_radius, color)
				if board[x][y] == 2:
					draw_arc(p, stone_radius, 0, TAU, 64, Color(0.15, 0.12, 0.08), 1.5)

	if analysis_mode:
		_draw_analysis_markers()
	else:
		_draw_replay_markers()

	# AI候选着法 (蓝色半透明圆)
	if analysis_mode and eval_candidates.size() > 0 and not ai_thinking:
		for i in range(min(3, eval_candidates.size())):
			var c = eval_candidates[i]
			var cpos = c.get("pos", Vector2i(-1, -1))
			if cpos.x >= 0 and cpos.y >= 0:
				if board[cpos.x][cpos.y] == 0:
					var p = Vector2(margin + cpos.y * cell_size, margin + cpos.x * cell_size)
					var alpha = 0.45 - i * 0.12
					draw_circle(p, stone_radius * 0.7, Color(0.2, 0.4, 0.8, alpha))
					# 候选序号
					var font = ThemeDB.fallback_font
					var num = str(i + 1)
					draw_string(font, p + Vector2(-4, 5), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)

	# 悬停预览 (分析模式)
	if analysis_mode and hover_pos.x >= 0 and hover_pos.y >= 0 and not ai_thinking:
		if board[hover_pos.x][hover_pos.y] == 0:
			var p = Vector2(margin + hover_pos.y * cell_size, margin + hover_pos.x * cell_size)
			var next_color = 1
			if analysis_game:
				next_color = analysis_game.current_player
			var hc = Color(0.08, 0.08, 0.08, 0.35) if next_color == 1 else Color(0.95, 0.95, 0.92, 0.45)
			draw_circle(p, stone_radius, hc)


func _draw_replay_markers():
	# 主线当前手标记
	if current_step > 0 and current_step <= move_history.size():
		var m = move_history[current_step - 1]
		if m["x"] >= 0 and m["y"] >= 0:
			var p = Vector2(margin + m["y"] * cell_size, margin + m["x"] * cell_size)
			var mc = Color.WHITE if board[m["x"]][m["y"]] == 1 else Color.BLACK
			draw_circle(p, 6.0, mc)

	# 手数标记（最近10手）
	var font = ThemeDB.fallback_font
	var start = max(0, current_step - 10)
	for i in range(start, current_step):
		var m = move_history[i]
		if m["x"] >= 0 and m["y"] >= 0 and board[m["x"]][m["y"]] != 0:
			var p = Vector2(margin + m["y"] * cell_size, margin + m["x"] * cell_size)
			var num_str = str(i + 1)
			var fc = Color.WHITE if board[m["x"]][m["y"]] == 1 else Color.BLACK
			draw_string(font, p + Vector2(-6, 5), num_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, fc)


func _draw_analysis_markers():
	# 分支点之前的最后一手标记
	if analysis_moves.size() == 0 and analysis_branch_point > 0:
		var m = move_history[analysis_branch_point - 1]
		if m["x"] >= 0 and m["y"] >= 0:
			var p = Vector2(margin + m["y"] * cell_size, margin + m["x"] * cell_size)
			var mc = Color.WHITE if board[m["x"]][m["y"]] == 1 else Color.BLACK
			draw_circle(p, 6.0, mc)

	if analysis_moves.size() == 0:
		return

	# 变化手序号 + 三角标记
	var font = ThemeDB.fallback_font
	# 追踪每个位置上的棋子，用于判断是否还在棋盘上
	for i in range(analysis_moves.size()):
		var m = analysis_moves[i]
		if m["x"] < 0 or m["y"] < 0:
			continue
		# 只标记还在棋盘上的棋子
		if board[m["x"]][m["y"]] == 0:
			continue
		var p = Vector2(margin + m["y"] * cell_size, margin + m["x"] * cell_size)
		# 变化手序号
		var num_str = str(i + 1)
		var fc = Color.WHITE if m["color"] == 1 else Color.BLACK
		draw_string(font, p + Vector2(-6, 5), num_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, fc)
		# 小三角标记 (区分变化手)
		var tri_color = Color(0.3, 0.6, 0.9, 0.8) if m["color"] == 1 else Color(0.9, 0.5, 0.2, 0.8)
		_draw_triangle(p + Vector2(0, -stone_radius * 0.5), 4.0, tri_color)

	# 最后一手红色圆标记
	var last_m = analysis_moves[-1]
	if last_m["x"] >= 0 and last_m["y"] >= 0 and board[last_m["x"]][last_m["y"]] != 0:
		var p = Vector2(margin + last_m["y"] * cell_size, margin + last_m["x"] * cell_size)
		draw_circle(p, 6.0, Color(0.9, 0.15, 0.15))


func _draw_triangle(center, sz, color):
	var points = PackedVector2Array([
		center + Vector2(0, -sz),
		center + Vector2(-sz * 0.87, sz * 0.5),
		center + Vector2(sz * 0.87, sz * 0.5),
	])
	draw_colored_polygon(points, color)


func _get_star_points():
	if board_size == 9:
		return [Vector2i(2,2), Vector2i(2,6), Vector2i(4,4), Vector2i(6,2), Vector2i(6,6)]
	elif board_size == 13:
		return [Vector2i(3,3), Vector2i(3,9), Vector2i(6,6), Vector2i(9,3), Vector2i(9,9)]
	elif board_size == 19:
		return [
			Vector2i(3,3), Vector2i(3,9), Vector2i(3,15),
			Vector2i(9,3), Vector2i(9,9), Vector2i(9,15),
			Vector2i(15,3), Vector2i(15,9), Vector2i(15,15),
		]
	return []
