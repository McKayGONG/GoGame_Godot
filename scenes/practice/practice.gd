extends Node2D

## 棋力塔 — 死活题+手筋闯关
## 5座塔(水墨宝塔)，逐层攀登，每10层大奖

const ProblemDataScript = preload("res://scripts/problem_data.gd")
const GoGameScript = preload("res://scripts/go_game.gd")
const ItemDataScript = preload("res://scripts/item_data.gd")
const CardDataScript = preload("res://scripts/card_data.gd")
const UITheme = preload("res://scripts/ui_theme.gd")

# 塔定义
var TOWER_DEFS = [
	{"key": "tsumego_beginner", "name": "死活·入门", "difficulty": 1, "pts": 10,
	 "milestone_gold": 100, "unlock_key": "", "unlock_need": 0, "floors": 6},
	{"key": "tsumego_intermediate", "name": "死活·进阶", "difficulty": 2, "pts": 15,
	 "milestone_gold": 150, "unlock_key": "tsumego_beginner", "unlock_need": 50, "floors": 7},
	{"key": "tsumego_advanced", "name": "死活·高段", "difficulty": 3, "pts": 20,
	 "milestone_gold": 200, "unlock_key": "tsumego_intermediate", "unlock_need": 50, "floors": 9},
	{"key": "tesuji", "name": "手筋", "difficulty": 2, "pts": 15,
	 "milestone_gold": 150, "unlock_key": "", "unlock_need": 0, "floors": 7},
	{"key": "tesuji_encyclopedia", "name": "手筋百科", "difficulty": 3, "pts": 20,
	 "milestone_gold": 200, "unlock_key": "tesuji", "unlock_need": 50, "floors": 8},
]

# 塔位置 (中心x)
var TOWER_X = [128, 360, 640, 920, 1152]

# 视图状态
var view = "select"  # "select" or "solve"
var current_tower = null
var tower_problems = []
var current_floor = 0
var current_problem = null
var go_game = null
var board = []
var answers = []
var solved = false
var wrong = false
var hover_pos = Vector2i(-1, -1)
var showing_milestone = false
var milestone_item = null
var milestone_fragment = ""
var milestone_gold = 0

# 试下(分析)模式
var analysis_mode = false
var analysis_moves = []
var analysis_first_player = 1

# 动画状态
var pulse_time = 0.0
var climbing = false
var climb_progress = 0.0  # 0→target, tween驱动
var climb_tower_index = -1
var hover_tower = -1

# 棋盘参数
var board_size = 9
var cell_size = 50
var margin = 40
var stone_radius = 22.0

# UI 节点
var title_label = null
var info_label = null
var status_label = null
var progress_label = null
var back_btn = null


func _ready():
	GameManager.play_bgm("bgm_menu")
	_build_ui()
	queue_redraw()


func _build_ui():
	var bg = ColorRect.new()
	bg.position = Vector2(-20, -20)
	bg.size = Vector2(1300, 740)
	bg.color = UITheme.BG_XUAN
	bg.z_index = -1
	add_child(bg)


func _process(delta):
	pulse_time += delta
	if view == "select" or climbing:
		queue_redraw()


func _input(event):
	if climbing:
		return

	if showing_milestone:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			showing_milestone = false
			milestone_item = null
			milestone_fragment = ""
			_load_floor(current_floor + 1)
		return

	if view == "select":
		if event is InputEventMouseMotion:
			var local = event.position - global_position
			var new_hover = _get_tower_at(local)
			if new_hover != hover_tower:
				hover_tower = new_hover
				queue_redraw()
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_handle_tower_click(event.position)
	elif view == "solve":
		if event is InputEventMouseMotion:
			var new_hover = _screen_to_board(event.position)
			if new_hover != hover_pos:
				hover_pos = new_hover
				queue_redraw()
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if solved:
				return
			var pos = _screen_to_board(event.position)
			if pos.x >= 0:
				if analysis_mode:
					_analysis_place(pos)
				else:
					_try_answer(pos)


# ============================================================
# 塔选择 — 宝塔视觉
# ============================================================

func _get_tower_at(local_pos):
	for i in range(TOWER_DEFS.size()):
		var cx = TOWER_X[i]
		var tdef = TOWER_DEFS[i]
		var nf = tdef["floors"]
		var tw = 70 + nf * 4  # 塔宽
		var base_y = 570
		var top_y = base_y - nf * 48 - 30
		if local_pos.x >= cx - tw * 0.6 and local_pos.x <= cx + tw * 0.6:
			if local_pos.y >= top_y and local_pos.y <= base_y + 40:
				return i
	return -1


func _handle_tower_click(screen_pos):
	var local = screen_pos - global_position
	# 返回按钮
	if Rect2(540, 660, 200, 40).has_point(local):
		GameManager.play_sfx("button_click")
		get_tree().change_scene_to_file("res://scenes/world_map/world_map.tscn")
		return

	var idx = _get_tower_at(local)
	if idx >= 0:
		GameManager.play_sfx("button_click")
		var tdef = TOWER_DEFS[idx]
		if _is_tower_locked(tdef):
			return
		_start_climb(idx)


func _is_tower_locked(tdef):
	if tdef["unlock_key"] == "":
		return false
	var req_progress = GameManager.tower_progress.get(tdef["unlock_key"], 0)
	return req_progress < tdef["unlock_need"]


func _start_climb(tower_index):
	var tdef = TOWER_DEFS[tower_index]
	var problems = ProblemDataScript.get_problems_by_tower(tdef["key"])
	if problems.size() == 0:
		return
	climb_tower_index = tower_index
	climbing = true
	climb_progress = 0.0
	var progress = GameManager.tower_progress.get(tdef["key"], 0)
	var total = problems.size()
	var target = clampf(float(progress) / total, 0.0, 1.0)
	if target < 0.01:
		target = 0.02  # 最少爬一点
	var tw = create_tween()
	tw.tween_property(self, "climb_progress", target, 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_interval(0.3)
	tw.tween_callback(_finish_climb)


func _finish_climb():
	climbing = false
	_enter_tower(TOWER_DEFS[climb_tower_index])
	climb_tower_index = -1


func _enter_tower(tdef):
	current_tower = tdef
	tower_problems = ProblemDataScript.get_problems_by_tower(tdef["key"])
	if tower_problems.size() == 0:
		return
	var progress = GameManager.tower_progress.get(tdef["key"], 0)
	current_floor = mini(progress, tower_problems.size() - 1)
	view = "solve"
	_clear_ui()
	_build_solve_ui()
	_load_floor(current_floor)


# ============================================================
# 解题视图
# ============================================================

func _build_solve_ui():
	var panel_x = 520

	title_label = Label.new()
	title_label.position = Vector2(panel_x, 30)
	title_label.add_theme_font_override("font", ThemeDB.fallback_font)
	title_label.add_theme_font_size_override("font_size", 22)
	title_label.add_theme_color_override("font_color", UITheme.TEXT_TITLE)
	add_child(title_label)

	info_label = Label.new()
	info_label.position = Vector2(panel_x, 65)
	info_label.add_theme_font_override("font", ThemeDB.fallback_font)
	info_label.add_theme_font_size_override("font_size", 16)
	info_label.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	add_child(info_label)

	status_label = Label.new()
	status_label.position = Vector2(panel_x, 100)
	status_label.add_theme_font_override("font", ThemeDB.fallback_font)
	status_label.add_theme_font_size_override("font_size", 20)
	add_child(status_label)

	progress_label = Label.new()
	progress_label.position = Vector2(panel_x, 140)
	progress_label.add_theme_font_override("font", ThemeDB.fallback_font)
	progress_label.add_theme_font_size_override("font_size", 14)
	progress_label.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	add_child(progress_label)

	var prev_btn = Button.new()
	prev_btn.text = "< 上一层"
	prev_btn.position = Vector2(panel_x, 185)
	prev_btn.size = Vector2(110, 38)
	prev_btn.pressed.connect(func(): _load_floor(current_floor - 1))
	prev_btn.name = "PrevBtn"
	add_child(prev_btn)

	var next_btn = Button.new()
	next_btn.text = "下一层 >"
	next_btn.position = Vector2(panel_x + 120, 185)
	next_btn.size = Vector2(110, 38)
	next_btn.pressed.connect(func(): _load_floor(current_floor + 1))
	next_btn.name = "NextBtn"
	add_child(next_btn)

	var reset_btn = Button.new()
	reset_btn.text = "重置"
	reset_btn.position = Vector2(panel_x + 240, 185)
	reset_btn.size = Vector2(70, 38)
	reset_btn.name = "ResetBtn"
	reset_btn.pressed.connect(func(): _load_floor(current_floor))
	add_child(reset_btn)

	var analysis_btn = Button.new()
	analysis_btn.text = "试下"
	analysis_btn.position = Vector2(panel_x, 232)
	analysis_btn.size = Vector2(100, 38)
	analysis_btn.name = "AnalysisBtn"
	analysis_btn.pressed.connect(func(): _enter_analysis())
	add_child(analysis_btn)

	var exit_analysis_btn = Button.new()
	exit_analysis_btn.text = "返回解题"
	exit_analysis_btn.position = Vector2(panel_x, 232)
	exit_analysis_btn.size = Vector2(100, 38)
	exit_analysis_btn.name = "ExitAnalysisBtn"
	exit_analysis_btn.visible = false
	exit_analysis_btn.pressed.connect(func(): _exit_analysis())
	add_child(exit_analysis_btn)

	back_btn = Button.new()
	back_btn.text = "返回塔选择"
	back_btn.position = Vector2(panel_x, 290)
	back_btn.size = Vector2(310, 42)
	back_btn.pressed.connect(func():
		view = "select"
		_clear_ui()
		queue_redraw()
	)
	add_child(back_btn)


func _load_floor(floor_index):
	analysis_mode = false
	analysis_moves = []
	var progress = GameManager.tower_progress.get(current_tower["key"], 0)
	floor_index = clampi(floor_index, 0, mini(progress, tower_problems.size() - 1))
	current_floor = floor_index
	current_problem = tower_problems[current_floor]
	board_size = current_problem.get("board_size", 9)

	answers = []
	var ans_arr = current_problem.get("answers", [current_problem["answer"]])
	for a in ans_arr:
		var r = int(a[0])
		var c = int(a[1])
		if r >= 0 and r < board_size and c >= 0 and c < board_size:
			answers.append(Vector2i(r, c))

	var already_solved = current_floor < progress
	solved = already_solved
	wrong = false
	hover_pos = Vector2i(-1, -1)

	_calc_layout()
	_init_board()
	_update_solve_ui()
	queue_redraw()


func _calc_layout():
	var max_px = 440
	cell_size = int(max_px / (board_size + 1))
	stone_radius = cell_size * 0.43
	margin = int(cell_size * 0.7)


func _init_board():
	go_game = GoGameScript.new()
	go_game.reset(board_size, 0.0)
	var stones = current_problem.get("stones", [])
	var valid_stones = []
	for s in stones:
		if s[2] > 0:
			valid_stones.append([int(s[0]), int(s[1]), int(s[2])])
	go_game.setup_position(valid_stones)
	var fp = int(current_problem.get("first_player", 1))
	go_game.current_player = fp
	board = go_game.board


func _update_solve_ui():
	var progress = GameManager.tower_progress.get(current_tower["key"], 0)
	var total = tower_problems.size()

	if title_label:
		title_label.text = "%s · 第%d层" % [current_tower["name"], current_floor + 1]
	if info_label:
		info_label.text = current_problem.get("hint", "黑先")
	if status_label:
		if analysis_mode:
			var n = analysis_moves.size()
			status_label.text = "试下模式 · 第%d手" % n if n > 0 else "试下模式 · 自由落子"
			status_label.add_theme_color_override("font_color", Color(0.2, 0.35, 0.6))
		elif solved:
			if current_floor < progress:
				status_label.text = "已通关"
			else:
				status_label.text = "正确！ +%d 银两" % current_problem.get("points", 0)
			status_label.add_theme_color_override("font_color", UITheme.CLR_VICTORY)
		elif wrong:
			status_label.text = "不对，再想想"
			status_label.add_theme_color_override("font_color", UITheme.CLR_DEFEAT)
		else:
			status_label.text = "请落子"
			status_label.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	if progress_label:
		var next_ms = (int(progress / 10) + 1) * 10
		progress_label.text = "进度: %d/%d | 下次大奖: 第%d层" % [progress, total, next_ms]

	var prev_btn = get_node_or_null("PrevBtn")
	var next_btn = get_node_or_null("NextBtn")
	var reset_btn = get_node_or_null("ResetBtn")
	var analysis_btn = get_node_or_null("AnalysisBtn")
	var exit_analysis_btn = get_node_or_null("ExitAnalysisBtn")
	if prev_btn:
		prev_btn.disabled = current_floor <= 0 or analysis_mode
	if next_btn:
		next_btn.disabled = current_floor >= mini(progress, total - 1) or analysis_mode
	if reset_btn:
		reset_btn.disabled = analysis_mode
	if analysis_btn:
		analysis_btn.visible = not solved and not analysis_mode
	if exit_analysis_btn:
		exit_analysis_btn.visible = analysis_mode


func _try_answer(pos):
	if pos in answers:
		solved = true
		wrong = false
		var fp = int(current_problem.get("first_player", 1))
		go_game.current_player = fp
		var result = go_game.try_place_stone(pos.x, pos.y, fp)
		if result != "":
			board[pos.x][pos.y] = fp
		GameManager.play_sfx("stone_place")
		board = go_game.board

		var progress = GameManager.tower_progress.get(current_tower["key"], 0)
		if current_floor >= progress:
			var new_floor = current_floor + 1
			var bonus_gold = current_problem.get("points", 10)
			var bonus_sense = 0
			if new_floor % 10 == 0:
				bonus_gold += current_tower["milestone_gold"]
				bonus_sense = 1
				milestone_gold = current_tower["milestone_gold"]
				showing_milestone = true
				# 检查装备掉落
				var drop_items = ItemDataScript.get_items_by_source(current_tower["key"], new_floor)
				if drop_items.size() > 0:
					milestone_item = drop_items[0]
					GameManager.add_item(milestone_item["id"])
				else:
					milestone_item = null
				# 棋魂卡碎片掉落
				var frag_drop = CardDataScript.get_fragment_drop(current_tower["key"], new_floor)
				if frag_drop != "":
					milestone_fragment = frag_drop
					GameManager.add_fragment(frag_drop)
				else:
					milestone_fragment = ""
			GameManager.advance_tower(current_tower["key"], new_floor, bonus_gold, bonus_sense)
			GameManager.unlock_achievement("first_tsumego")
			# 解题计数+成就
			GameManager.stats["total_tsumego"] += 1
			if GameManager.stats["total_tsumego"] >= 10: GameManager.unlock_achievement("tsumego_10")
			if GameManager.stats["total_tsumego"] >= 50: GameManager.unlock_achievement("tsumego_50")
			if GameManager.stats["total_tsumego"] >= 100: GameManager.unlock_achievement("tsumego_100")
			if GameManager.stats["total_tsumego"] >= 500: GameManager.unlock_achievement("tsumego_500")
			if GameManager.stats["total_tsumego"] >= 1000: GameManager.unlock_achievement("tsumego_1000")
			# 塔层级成就
			if new_floor >= 10: GameManager.unlock_achievement("tower_milestone_10")
			if new_floor >= 50: GameManager.unlock_achievement("tower_milestone_50")
			if new_floor >= 100: GameManager.unlock_achievement("tower_milestone_100")
			# 各塔通关成就
			var tp = GameManager.tower_progress
			var tower_sizes = {
				"tsumego_beginner": ProblemDataScript.get_problems_by_tower("tsumego_beginner").size(),
				"tsumego_intermediate": ProblemDataScript.get_problems_by_tower("tsumego_intermediate").size(),
				"tsumego_advanced": ProblemDataScript.get_problems_by_tower("tsumego_advanced").size(),
				"tesuji": ProblemDataScript.get_problems_by_tower("tesuji").size(),
				"tesuji_encyclopedia": ProblemDataScript.get_problems_by_tower("tesuji_encyclopedia").size(),
			}
			if tp.get("tsumego_beginner", 0) >= tower_sizes["tsumego_beginner"]:
				GameManager.unlock_achievement("tower_beginner_clear")
			if tp.get("tsumego_intermediate", 0) >= tower_sizes["tsumego_intermediate"]:
				GameManager.unlock_achievement("tower_intermediate_clear")
			if tp.get("tsumego_advanced", 0) >= tower_sizes["tsumego_advanced"]:
				GameManager.unlock_achievement("tower_advanced_clear")
			if tp.get("tesuji", 0) >= tower_sizes["tesuji"]:
				GameManager.unlock_achievement("tower_tesuji_clear")
			if tp.get("tesuji_encyclopedia", 0) >= tower_sizes["tesuji_encyclopedia"]:
				GameManager.unlock_achievement("tower_encyclopedia_clear")
			# 五塔全通
			var all_clear = true
			for k in tower_sizes:
				if tp.get(k, 0) < tower_sizes[k]:
					all_clear = false
					break
			if all_clear: GameManager.unlock_achievement("tower_all_clear")
			# 综合百层
			var total_prog = 0
			for k in tp:
				total_prog += tp[k]
			if total_prog >= 100: GameManager.unlock_achievement("tower_total_100")
			# 棋魂等级成就
			var sense = GameManager.soul_attrs["sense"]
			if sense >= 1: GameManager.unlock_achievement("qihun_lv1")
			if sense >= 3: GameManager.unlock_achievement("qihun_lv3")
			if sense >= 5: GameManager.unlock_achievement("qihun_lv5")
			if sense >= 6: GameManager.unlock_achievement("qihun_lv6")
			if sense >= 8: GameManager.unlock_achievement("qihun_lv8")
			if sense >= 10: GameManager.unlock_achievement("qihun_lv10")
			GameManager.check_quests()

		_update_solve_ui()
		queue_redraw()
	else:
		if pos.x < 0 or pos.x >= board_size or pos.y < 0 or pos.y >= board_size:
			return
		if board[pos.x][pos.y] != 0:
			return
		wrong = true
		_update_solve_ui()
		queue_redraw()


func _enter_analysis():
	analysis_mode = true
	analysis_moves = []
	analysis_first_player = int(current_problem.get("first_player", 1))
	_update_solve_ui()
	queue_redraw()


func _exit_analysis():
	analysis_mode = false
	analysis_moves = []
	_init_board()
	_update_solve_ui()
	queue_redraw()


func _analysis_place(pos):
	var color = go_game.current_player
	var result = go_game.try_place_stone(pos.x, pos.y, color)
	if result == "":
		analysis_moves.append({
			"x": pos.x, "y": pos.y, "color": color,
			"number": analysis_moves.size() + 1
		})
		board = go_game.board
		GameManager.play_sfx("stone_place")
		_update_solve_ui()
		queue_redraw()


func _clear_ui():
	for child in get_children():
		if child is Label or child is Button:
			child.queue_free()
	title_label = null
	info_label = null
	status_label = null
	progress_label = null
	back_btn = null


# ============================================================
# 渲染
# ============================================================

func _draw():
	if view == "select":
		_draw_tower_select()
	elif view == "solve":
		_draw_solve()
	if showing_milestone:
		_draw_milestone_popup()


func _draw_tower_select():
	var font = ThemeDB.fallback_font

	# 标题
	draw_string(font, Vector2(520, 42), "棋 力 塔", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, UITheme.TEXT_TITLE)

	# 棋魂信息
	var lv = GameManager.get_qihun_level()
	var info_text = "棋魂: %s | 银两: %d" % [lv["name"], GameManager.gold]
	draw_string(font, Vector2(820, 42), info_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UITheme.TEXT_MEDIUM)

	# 水墨地面线
	var ground_y = 590
	draw_line(Vector2(30, ground_y), Vector2(1250, ground_y), Color(0.35, 0.3, 0.2, 0.4), 2.0)
	# 淡墨晕染地面
	for i in range(3):
		var y = ground_y + 4 + i * 6
		var alpha = 0.08 - i * 0.02
		draw_line(Vector2(50 + i * 20, y), Vector2(1230 - i * 20, y), Color(0.35, 0.3, 0.2, alpha), 1.5)

	# 5座宝塔
	for i in range(TOWER_DEFS.size()):
		_draw_one_tower(i)

	# 返回按钮
	var back_rect = Rect2(540, 660, 200, 38)
	draw_rect(back_rect, Color(0.15, 0.17, 0.2))
	draw_string(font, Vector2(592, 685), "返回地图", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UITheme.TEXT_INVERSE)


func _draw_one_tower(idx):
	var font = ThemeDB.fallback_font
	var tdef = TOWER_DEFS[idx]
	var locked = _is_tower_locked(tdef)
	var progress = GameManager.tower_progress.get(tdef["key"], 0)
	var problems = ProblemDataScript.get_problems_by_tower(tdef["key"])
	var total = problems.size()
	var cx = TOWER_X[idx]
	var nf = tdef["floors"]  # 视觉层数
	var hovered = hover_tower == idx and not locked

	var base_y = 585
	var body_h = 32  # 每层塔身高度
	var base_w = 60 + nf * 5  # 底层宽度
	var taper = 4  # 每层收窄

	var ink_dark = UITheme.TEXT_DARK_INK
	var ink_mid = Color(0.35, 0.3, 0.22)
	var ink_light = Color(0.55, 0.5, 0.4)
	var gold_color = UITheme.CLR_GOLD
	var fill_color = Color(0.25, 0.22, 0.15, 0.7) if not locked else Color(0.6, 0.6, 0.6, 0.3)
	var outline_color = ink_mid if not locked else Color(0.65, 0.65, 0.65, 0.5)
	var outline_w = 2.5 if hovered else 1.8

	# 进度比例
	var prog_ratio = 0.0
	if total > 0:
		prog_ratio = float(progress) / total

	# 登塔动画时，只对当前塔显示攀登者
	var show_climber = false
	var climber_ratio = prog_ratio
	if climbing and climb_tower_index == idx:
		show_climber = true
		climber_ratio = climb_progress
	elif not climbing and prog_ratio > 0:
		show_climber = true

	# ---- 塔基 ----
	var plat_w = base_w + 20
	var plat_h = 12
	var plat_pts = PackedVector2Array([
		Vector2(cx - plat_w * 0.5, base_y),
		Vector2(cx + plat_w * 0.5, base_y),
		Vector2(cx + plat_w * 0.45, base_y - plat_h),
		Vector2(cx - plat_w * 0.45, base_y - plat_h),
	])
	draw_colored_polygon(plat_pts, fill_color)
	draw_polyline(PackedVector2Array([plat_pts[0], plat_pts[1], plat_pts[2], plat_pts[3], plat_pts[0]]),
		outline_color, outline_w)

	var cur_y = base_y - plat_h

	# ---- 各层塔身 + 飞檐 ----
	for fl in range(nf):
		var w = base_w - fl * taper  # 当前层宽度
		var eave_ext = 10 + (nf - fl) * 1.5  # 飞檐外挑量
		var floor_bottom = cur_y
		var floor_top = cur_y - body_h

		# 这层是否已被攀登(填充)
		var fl_ratio = float(fl + 1) / nf
		var is_climbed = fl_ratio <= prog_ratio

		# 塔身矩形
		var body_fill = fill_color if is_climbed else Color(fill_color.r, fill_color.g, fill_color.b, 0.15)
		var body_pts = PackedVector2Array([
			Vector2(cx - w * 0.5, floor_bottom),
			Vector2(cx + w * 0.5, floor_bottom),
			Vector2(cx + w * 0.5, floor_top),
			Vector2(cx - w * 0.5, floor_top),
		])
		draw_colored_polygon(body_pts, body_fill)

		# 塔身窗户(小方块)
		if w > 30:
			var win_w = 6
			var win_h = 10
			var win_y = floor_top + (body_h - win_h) * 0.5
			var win_color = Color(0.9, 0.85, 0.7, 0.5) if is_climbed else Color(0.7, 0.7, 0.7, 0.15)
			draw_rect(Rect2(cx - win_w * 0.5, win_y, win_w, win_h), win_color)

		# 飞檐
		var eave_y = floor_top
		var eave_w = w + eave_ext * 2
		# 飞檐三角形(左)
		var eave_fill = fill_color if is_climbed else Color(fill_color.r, fill_color.g, fill_color.b, 0.2)
		var eave_pts = PackedVector2Array([
			Vector2(cx - eave_w * 0.5, eave_y),
			Vector2(cx + eave_w * 0.5, eave_y),
			Vector2(cx + w * 0.5, eave_y - 6),
			Vector2(cx - w * 0.5, eave_y - 6),
		])
		draw_colored_polygon(eave_pts, eave_fill)

		# 飞檐轮廓 — 向上翘的曲线效果
		# 左翘
		draw_line(Vector2(cx - eave_w * 0.5, eave_y),
			Vector2(cx - eave_w * 0.5 - 3, eave_y - 5), outline_color, outline_w * 0.8)
		# 右翘
		draw_line(Vector2(cx + eave_w * 0.5, eave_y),
			Vector2(cx + eave_w * 0.5 + 3, eave_y - 5), outline_color, outline_w * 0.8)
		# 檐线
		draw_line(Vector2(cx - eave_w * 0.5, eave_y),
			Vector2(cx + eave_w * 0.5, eave_y), outline_color, outline_w)

		# 塔身竖线(墨线)
		draw_line(Vector2(cx - w * 0.5, floor_bottom),
			Vector2(cx - w * 0.5, floor_top), outline_color, outline_w * 0.7)
		draw_line(Vector2(cx + w * 0.5, floor_bottom),
			Vector2(cx + w * 0.5, floor_top), outline_color, outline_w * 0.7)

		cur_y = floor_top - 6  # 飞檐厚度

	# ---- 塔顶尖 ----
	var top_w = base_w - nf * taper
	var spire_h = 30
	var spire_pts = PackedVector2Array([
		Vector2(cx, cur_y - spire_h),
		Vector2(cx - top_w * 0.3, cur_y),
		Vector2(cx + top_w * 0.3, cur_y),
	])
	var spire_fill = fill_color if prog_ratio >= 0.95 else Color(fill_color.r, fill_color.g, fill_color.b, 0.2)
	draw_colored_polygon(spire_pts, spire_fill)
	draw_polyline(PackedVector2Array([spire_pts[0], spire_pts[1], spire_pts[2], spire_pts[0]]),
		outline_color, outline_w)

	# 塔刹(顶部小球)
	draw_circle(Vector2(cx, cur_y - spire_h - 5), 4.0, outline_color)

	# ---- 攀登者 ----
	if show_climber:
		var tower_total_h = base_y - plat_h - (cur_y - spire_h)
		var climber_y = base_y - plat_h - climber_ratio * tower_total_h
		var pr = 5.0 + sin(pulse_time * 3.0) * 1.5
		draw_circle(Vector2(cx, climber_y), pr, gold_color)
		draw_arc(Vector2(cx, climber_y), pr + 2, 0, TAU, 32,
			Color(gold_color.r, gold_color.g, gold_color.b, 0.3 + sin(pulse_time * 2.0) * 0.15), 1.5)

	# ---- 塔名 ----
	var name_color = ink_dark if not locked else Color(0.55, 0.55, 0.55)
	draw_string(font, Vector2(cx - 36, base_y + 18), tdef["name"],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 15, name_color)

	# ---- 进度文字 ----
	var prog_text = "%d/%d" % [progress, total]
	draw_string(font, Vector2(cx - 18, base_y + 35), prog_text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink_light)

	# ---- 锁定标记 ----
	if locked:
		var lock_y = base_y - nf * (body_h + 6) * 0.5
		# X形锁链
		draw_line(Vector2(cx - 15, lock_y - 15), Vector2(cx + 15, lock_y + 15),
			Color(0.5, 0.4, 0.3, 0.6), 3.0)
		draw_line(Vector2(cx + 15, lock_y - 15), Vector2(cx - 15, lock_y + 15),
			Color(0.5, 0.4, 0.3, 0.6), 3.0)

	# ---- 悬停信息 ----
	if hovered and not climbing:
		var tip_y = base_y - nf * (body_h + 6) - 50
		var tip_bg = Rect2(cx - 75, tip_y - 5, 150, 50)
		draw_rect(tip_bg, Color(0.95, 0.92, 0.85, 0.92))
		draw_rect(tip_bg, Color(0.5, 0.4, 0.25, 0.5), false, 1.0)
		draw_string(font, Vector2(cx - 65, tip_y + 15), "每层 +%d 银两" % tdef["pts"],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink_mid)
		draw_string(font, Vector2(cx - 65, tip_y + 35), "每10层 +%d 银两 +1棋力" % tdef["milestone_gold"],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink_light)


func _draw_solve():
	if current_problem == null:
		return

	var total = (board_size - 1) * cell_size + margin * 2

	# 棋盘底色
	draw_rect(Rect2(0, 0, total, total), Color(0.87, 0.72, 0.47))

	# 网格线
	for i in range(board_size):
		var pos = margin + i * cell_size
		var end_val = margin + (board_size - 1) * cell_size
		draw_line(Vector2(pos, margin), Vector2(pos, end_val), UITheme.TEXT_DARK_INK, 1.5)
		draw_line(Vector2(margin, pos), Vector2(end_val, pos), UITheme.TEXT_DARK_INK, 1.5)

	# 星位
	var star_points = []
	if board_size == 9:
		star_points = [Vector2i(2,2), Vector2i(2,6), Vector2i(4,4), Vector2i(6,2), Vector2i(6,6)]
	elif board_size == 13:
		for sr in [3, 6, 9]:
			for sc in [3, 6, 9]:
				star_points.append(Vector2i(sr, sc))
	elif board_size == 19:
		for sr in [3, 9, 15]:
			for sc in [3, 9, 15]:
				star_points.append(Vector2i(sr, sc))
	for sp in star_points:
		var p = Vector2(margin + sp.y * cell_size, margin + sp.x * cell_size)
		draw_circle(p, 4.0, UITheme.TEXT_DARK_INK)

	# 棋子
	for x in range(board_size):
		for y in range(board_size):
			if board[x][y] != 0:
				var p = Vector2(margin + y * cell_size, margin + x * cell_size)
				var color = Color(0.08, 0.08, 0.08) if board[x][y] == 1 else Color(0.95, 0.95, 0.92)
				draw_circle(p, stone_radius, color)
				if board[x][y] == 2:
					draw_arc(p, stone_radius, 0, TAU, 64, UITheme.TEXT_DARK_INK, 1.5)

	# 试下手数编号
	if analysis_mode and analysis_moves.size() > 0:
		var num_font = ThemeDB.fallback_font
		for m in analysis_moves:
			if board[m["x"]][m["y"]] == m["color"]:
				var p = Vector2(margin + m["y"] * cell_size, margin + m["x"] * cell_size)
				var num_str = str(m["number"])
				var text_color = Color(0.95, 0.95, 0.92) if m["color"] == 1 else Color(0.1, 0.1, 0.08)
				var text_w = num_font.get_string_size(num_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
				draw_string(num_font, Vector2(p.x - text_w * 0.5, p.y + 5), num_str,
					HORIZONTAL_ALIGNMENT_LEFT, -1, 14, text_color)

	# 正解标记
	if solved:
		for ans in answers:
			var p = Vector2(margin + ans.y * cell_size, margin + ans.x * cell_size)
			draw_circle(p, 6.0, Color(0.2, 0.9, 0.3))

	# 悬停
	if hover_pos.x >= 0 and not solved:
		if hover_pos.x < board_size and hover_pos.y < board_size:
			if board[hover_pos.x][hover_pos.y] == 0:
				var p = Vector2(margin + hover_pos.y * cell_size, margin + hover_pos.x * cell_size)
				var hp = go_game.current_player if analysis_mode else int(current_problem.get("first_player", 1))
				var hover_color = Color(0.1, 0.1, 0.1, 0.4) if hp == 1 else Color(0.9, 0.9, 0.88, 0.5)
				draw_circle(p, stone_radius, hover_color)


func _draw_milestone_popup():
	draw_rect(Rect2(-20, -20, 1300, 740), Color(0, 0, 0, 0.55))
	var has_item = milestone_item != null
	var has_frag = milestone_fragment != ""
	var popup_h = 240
	if has_item:
		popup_h += 80
	if has_frag:
		popup_h += 40
	var popup_y = 360 - popup_h / 2
	var popup = Rect2(350, popup_y, 580, popup_h)
	draw_rect(popup, Color(0.95, 0.92, 0.85))
	draw_rect(popup, UITheme.CLR_GOLD, false, 3.0)
	var font = ThemeDB.fallback_font
	var cx = popup.position.x + popup.size.x * 0.5
	draw_string(font, Vector2(cx - 80, popup.position.y + 60), "恭喜登顶第%d层！" % (current_floor + 1),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UITheme.CLR_GOLD)
	draw_string(font, Vector2(cx - 100, popup.position.y + 110), "+%d 银两  +1 棋力(感知)" % milestone_gold,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UITheme.TEXT_TITLE)
	var next_y = popup.position.y + 150
	if has_item:
		var rarity_color = ItemDataScript.get_rarity_color(milestone_item["rarity"])
		var rarity_name = ItemDataScript.get_rarity_name(milestone_item["rarity"])
		draw_string(font, Vector2(cx - 100, next_y), "获得装备:",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UITheme.TEXT_TITLE)
		draw_string(font, Vector2(cx - 100, next_y + 30),
			"%s %s [%s] +%d战力" % [milestone_item["icon"], milestone_item["name"], rarity_name, milestone_item["power_bonus"]],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 18, rarity_color)
		next_y += 70
	if has_frag:
		var frag_card = CardDataScript.get_card_by_fragment(milestone_fragment)
		if frag_card:
			var tier_color = CardDataScript.get_tier_color(frag_card["tier"])
			var tier_name = CardDataScript.get_tier_name(frag_card["tier"])
			draw_string(font, Vector2(cx - 100, next_y),
				"获得碎片: %s [%s] x1" % [frag_card["name"], tier_name],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 18, tier_color)
			next_y += 35
	var continue_y = popup.position.y + popup_h - 40
	draw_string(font, Vector2(cx - 50, continue_y), "点击继续攀登",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UITheme.TEXT_SECONDARY)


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
		if (local).distance_to(center) < cell_size * 0.45:
			return Vector2i(bx, by)
	return Vector2i(-1, -1)
