extends Node2D

## 过百龄教学关卡
## 7步交互式教学：落子、轮流、气、吃子、连接、围地、出师
## 3D棋子渲染 + 对话面板打字机 + 脉冲目标 + 音效 + 进度指示

const GoGameScript = preload("res://scripts/go_game.gd")
const UITheme = preload("res://scripts/ui_theme.gd")

var board_size = 9
var cell_size = 60
var stone_radius = 26.0
var margin = 40

var game = null
var step = 0
var total_steps = 7
var waiting_input = false
var target_pos = Vector2i(-1, -1)
var highlight_positions = []
var highlight_w_positions = []
var hover_pos = Vector2i(-1, -1)

# 打字机
var _typing = false
var _full_text = ""
var _char_idx = 0
var _type_timer = null

# 脉冲动画
var _pulse_time = 0.0
var _pulse_alpha = 0.5

# 反馈
var _feedback_label = null

# UI
var _dialog_panel = null
var _npc_label = null
var _speech_label = null
var _next_btn = null
var _skip_btn = null

# 教学步骤数据
var steps = []


func _ready():
	_init_steps()
	_build_ui()
	_start_step(0)


func _process(delta):
	if waiting_input and target_pos.x >= 0:
		_pulse_time += delta
		_pulse_alpha = 0.3 + 0.4 * (0.5 + 0.5 * sin(_pulse_time * 4.0))
		queue_redraw()


func _init_steps():
	# 连续教学：棋盘不重置，每步在现有局面上累加棋子
	# Step0: 空盘 → B(4,4)
	# Step1: +W(3,3) → B(5,5)
	# Step2: +B(0,0),B(0,4) 讲气
	# Step3: +B(2,3),B(3,2),B(3,4) 围W(3,3) → B(4,3)提子
	# Step4: +W(5,3),W(5,4),B(6,3),B(6,4) → B(5,2)提连接子
	# Step5: +围地示范棋子
	# Step6: 出师对白
	steps = [
		{
			"title": "第一课 · 落子",
			"desc": "围棋的棋子，要落在纵横交叉之处，\n而非格子之中。\n\n来，在棋盘正中——天元——\n落下一颗黑子试试。",
			"after": "好！这便是天元，棋盘的正中央。",
			"setup": [],
			"target": Vector2i(4, 4),
			"needs_input": true,
		},
		{
			"title": "第二课 · 轮流",
			"desc": "棋盘上黑白轮流各下一手。\n对手已经在你旁边落了一颗白子。\n\n轮到你了——在高亮处落子。",
			"after": "好！黑白交替，这便是棋局的节奏。",
			"setup": [[3, 3, 2]],
			"target": Vector2i(5, 5),
			"needs_input": true,
		},
		{
			"title": "第三课 · 气",
			"desc": "棋子旁边的空位，叫做「气」。\n\n看——角上这颗只有两口气，\n边上这颗有三口气，\n而你天元的黑子四面皆空，有四口气。\n\n记住：气尽则亡。",
			"setup": [[0, 0, 1], [0, 4, 1]],
			"highlight": [
				Vector2i(0, 1), Vector2i(1, 0),
				Vector2i(0, 3), Vector2i(0, 5), Vector2i(1, 4),
				Vector2i(3, 4), Vector2i(4, 3), Vector2i(4, 5), Vector2i(5, 4),
			],
			"target": Vector2i(-1, -1),
			"needs_input": false,
		},
		{
			"title": "第四课 · 吃子",
			"desc": "看这颗白子，被围得只剩一口气了。\n\n落子堵住最后一口气，便可提掉它！",
			"after": "妙！提子成功。\n这便是围棋攻防的根本。",
			"setup": [[2, 3, 1], [3, 2, 1], [3, 4, 1]],
			"target": Vector2i(4, 3),
			"needs_input": true,
		},
		{
			"title": "第五课 · 连接",
			"desc": "相连的棋子气脉相通，是一个整体。\n\n这两颗白子连在一起，\n共享气息——但也只剩一口气了。\n堵住它！",
			"after": "好！整块棋被你一举提掉了。",
			"setup": [[5, 3, 2], [5, 4, 2], [6, 3, 1], [6, 4, 1]],
			"target": Vector2i(5, 2),
			"needs_input": true,
		},
		{
			"title": "第六课 · 围地",
			"desc": "棋下完了，该数目了。\n\n数一数：绿色是你（黑方）的地盘，\n共35目；蓝色是对手（白方）的地盘，\n共18目。\n\n黑方35目 > 白方18目——你赢了！",
			"setup": [
				[0, 5, 1], [1, 5, 1], [2, 5, 1], [3, 5, 1],
				[4, 5, 1], [6, 5, 1], [7, 5, 1], [8, 5, 1],
				[0, 6, 2], [1, 6, 2], [2, 6, 2], [3, 6, 2],
				[4, 6, 2], [5, 6, 2], [6, 6, 2], [7, 6, 2], [8, 6, 2],
			],
			"highlight": [
				Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3),
				Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 3), Vector2i(1, 4),
				Vector2i(2, 0), Vector2i(2, 1), Vector2i(2, 2), Vector2i(2, 4),
				Vector2i(3, 0), Vector2i(3, 1), Vector2i(3, 3),
				Vector2i(4, 0), Vector2i(4, 1), Vector2i(4, 2),
				Vector2i(5, 0), Vector2i(5, 1), Vector2i(5, 3), Vector2i(5, 4),
				Vector2i(6, 0), Vector2i(6, 1), Vector2i(6, 2),
				Vector2i(7, 0), Vector2i(7, 1), Vector2i(7, 2), Vector2i(7, 3), Vector2i(7, 4),
				Vector2i(8, 0), Vector2i(8, 1), Vector2i(8, 2), Vector2i(8, 3), Vector2i(8, 4),
			],
			"highlight_w": [
				Vector2i(0, 7), Vector2i(0, 8),
				Vector2i(1, 7), Vector2i(1, 8),
				Vector2i(2, 7), Vector2i(2, 8),
				Vector2i(3, 7), Vector2i(3, 8),
				Vector2i(4, 7), Vector2i(4, 8),
				Vector2i(5, 7), Vector2i(5, 8),
				Vector2i(6, 7), Vector2i(6, 8),
				Vector2i(7, 7), Vector2i(7, 8),
				Vector2i(8, 7), Vector2i(8, 8),
			],
			"target": Vector2i(-1, -1),
			"needs_input": false,
		},
		{
			"title": "出师",
			"desc": "好！好！悟性不错。\n\n基础已经打好，\n但棋道博大精深，\n唯有在对弈中方能领悟。\n\n来吧，与老夫手谈一局！",
			"setup": [],
			"target": Vector2i(-1, -1),
			"needs_input": false,
		},
	]


func _build_ui():
	var board_total = (board_size - 1) * cell_size + margin * 2
	var panel_x = board_total + 20

	# 全屏背景
	var bg = ColorRect.new()
	bg.position = Vector2(-20, -20)
	bg.size = Vector2(1300, 740)
	bg.color = UITheme.BG_XUAN
	bg.z_index = -1
	add_child(bg)

	# 对话面板
	_dialog_panel = Panel.new()
	_dialog_panel.position = Vector2(panel_x, 60)
	_dialog_panel.size = Vector2(630, 360)
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.95, 0.93, 0.88, 0.92)
	style.border_color = Color(0.6, 0.5, 0.3, 0.6)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	_dialog_panel.add_theme_stylebox_override("panel", style)
	add_child(_dialog_panel)

	# NPC名
	_npc_label = Label.new()
	_npc_label.text = "过百龄"
	_npc_label.add_theme_font_override("font", ThemeDB.fallback_font)
	_npc_label.add_theme_font_size_override("font_size", 20)
	_npc_label.add_theme_color_override("font_color", UITheme.TEXT_TITLE)
	_npc_label.position = Vector2(24, 12)
	_npc_label.size = Vector2(200, 30)
	_dialog_panel.add_child(_npc_label)

	# 对白文字
	_speech_label = Label.new()
	_speech_label.add_theme_font_override("font", ThemeDB.fallback_font)
	_speech_label.add_theme_font_size_override("font_size", 18)
	_speech_label.add_theme_color_override("font_color", UITheme.TEXT_NPC)
	_speech_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_speech_label.position = Vector2(24, 48)
	_speech_label.size = Vector2(582, 250)
	_dialog_panel.add_child(_speech_label)

	# 继续按钮
	_next_btn = Button.new()
	_next_btn.text = "继续"
	_next_btn.add_theme_font_override("font", ThemeDB.fallback_font)
	_next_btn.add_theme_font_size_override("font_size", 18)
	_next_btn.position = Vector2(panel_x + 480, 430)
	_next_btn.size = Vector2(150, 45)
	_next_btn.pressed.connect(_on_next)
	_next_btn.visible = false
	add_child(_next_btn)

	# 跳过按钮 (右上角小字)
	_skip_btn = Button.new()
	_skip_btn.text = "跳过教学 ▸"
	_skip_btn.add_theme_font_override("font", ThemeDB.fallback_font)
	_skip_btn.add_theme_font_size_override("font_size", 14)
	_skip_btn.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
	# 扁平样式
	var flat_style = StyleBoxFlat.new()
	flat_style.bg_color = Color(0, 0, 0, 0)
	flat_style.set_border_width_all(0)
	_skip_btn.add_theme_stylebox_override("normal", flat_style)
	var hover_style = StyleBoxFlat.new()
	hover_style.bg_color = Color(0.6, 0.5, 0.3, 0.15)
	hover_style.set_border_width_all(0)
	hover_style.set_corner_radius_all(4)
	_skip_btn.add_theme_stylebox_override("hover", hover_style)
	_skip_btn.position = Vector2(1120, 0)
	_skip_btn.size = Vector2(120, 30)
	_skip_btn.pressed.connect(_on_skip)
	add_child(_skip_btn)

	# 打字机 Timer
	_type_timer = Timer.new()
	_type_timer.wait_time = 0.04
	_type_timer.timeout.connect(_on_type_tick)
	add_child(_type_timer)


func _start_step(idx):
	step = idx
	if step >= steps.size():
		_complete_tutorial()
		return

	var s = steps[step]

	# 首步初始化棋盘，后续步骤保留已有棋子
	if step == 0:
		game = GoGameScript.new()
		game.reset(board_size, 0.0)

	# 累加本步骤的预设棋子
	for stone in s.get("setup", []):
		game.board[stone[0]][stone[1]] = stone[2]
	game.current_player = 1

	target_pos = s["target"]
	highlight_positions = s.get("highlight", [])
	highlight_w_positions = s.get("highlight_w", [])
	waiting_input = s["needs_input"]
	_pulse_time = 0.0

	# 打字机启动
	_start_typewriter(s["desc"])

	# 按钮
	if waiting_input:
		_next_btn.visible = false
	# 非交互步: 打字完成后才显示按钮 (在 _on_type_tick 中处理)

	queue_redraw()


func _start_typewriter(text):
	_typing = true
	_full_text = text
	_char_idx = 0
	_speech_label.text = ""
	_next_btn.visible = false
	_type_timer.start()


func _on_type_tick():
	if _char_idx < _full_text.length():
		_char_idx += 1
		_speech_label.text = _full_text.substr(0, _char_idx)
	else:
		_type_timer.stop()
		_typing = false
		# 非交互步: 显示继续按钮
		if not waiting_input:
			_next_btn.visible = true
			if step >= total_steps - 1:
				_next_btn.text = "出师对弈"
			else:
				_next_btn.text = "继续"


func _on_next():
	_start_step(step + 1)


func _on_skip():
	_complete_tutorial()


func _complete_tutorial():
	GameManager.tutorial_completed = true
	GameManager.save_progress()
	get_tree().change_scene_to_file("res://scenes/go_board/go_board.tscn")


func _input(event):
	if event is InputEventMouseMotion:
		var new_hover = _screen_to_board(event.position)
		if new_hover != hover_pos:
			hover_pos = new_hover
			queue_redraw()

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# 点击跳过打字机
		if _typing:
			_type_timer.stop()
			_char_idx = _full_text.length()
			_speech_label.text = _full_text
			_typing = false
			if not waiting_input:
				_next_btn.visible = true
				if step >= total_steps - 1:
					_next_btn.text = "出师对弈"
				else:
					_next_btn.text = "继续"
			return

		if not waiting_input:
			return
		var pos = _screen_to_board(event.position)
		if pos.x >= 0 and pos == target_pos:
			_handle_correct_input(pos)


func _handle_correct_input(pos):
	waiting_input = false
	game.current_player = 1
	var captured = game.try_place_stone(pos.x, pos.y, 1)
	queue_redraw()

	# 音效
	GameManager.play_sfx("stone_place")
	if captured and captured.size() > 0:
		await get_tree().create_timer(0.3).timeout
		GameManager.play_sfx("stone_capture")

	# 棋盘上显示反馈
	var s = steps[step]
	var fb_text = s.get("after", "好！")
	_show_feedback(fb_text)

	# 显示后续对白 (打字完成后 _on_type_tick 会显示"继续"按钮)
	await get_tree().create_timer(1.5).timeout
	_start_typewriter(fb_text)


func _show_feedback(text):
	if _feedback_label:
		_feedback_label.queue_free()
	var board_total = (board_size - 1) * cell_size + margin * 2
	_feedback_label = Label.new()
	_feedback_label.text = text.split("\n")[0]  # 只取第一行
	_feedback_label.add_theme_font_override("font", ThemeDB.fallback_font)
	_feedback_label.add_theme_font_size_override("font_size", 28)
	_feedback_label.add_theme_color_override("font_color", UITheme.TEXT_TITLE)
	_feedback_label.add_theme_color_override("font_shadow_color", Color(1.0, 0.98, 0.9, 0.7))
	_feedback_label.add_theme_constant_override("shadow_offset_x", 2)
	_feedback_label.add_theme_constant_override("shadow_offset_y", 2)
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.position = Vector2(0, board_total / 2 - 20)
	_feedback_label.size = Vector2(board_total, 50)
	_feedback_label.modulate.a = 0.0
	add_child(_feedback_label)
	var tw = create_tween()
	tw.tween_property(_feedback_label, "modulate:a", 1.0, 0.2)
	tw.tween_interval(1.0)
	tw.tween_property(_feedback_label, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func():
		if _feedback_label:
			_feedback_label.queue_free()
			_feedback_label = null
	)


## ---- 渲染 ----

func _draw():
	var total = (board_size - 1) * cell_size + margin * 2

	# 棋盘背景
	draw_rect(Rect2(0, 0, total, total), Color(0.87, 0.72, 0.47))

	# 网格线
	for i in range(board_size):
		var pos = margin + i * cell_size
		var line_end = margin + (board_size - 1) * cell_size
		draw_line(Vector2(pos, margin), Vector2(pos, line_end), Color(0.15, 0.12, 0.08), 1.5)
		draw_line(Vector2(margin, pos), Vector2(line_end, pos), Color(0.15, 0.12, 0.08), 1.5)

	# 星位
	for sp in [Vector2i(2, 2), Vector2i(2, 6), Vector2i(4, 4), Vector2i(6, 2), Vector2i(6, 6)]:
		var p = _board_to_screen(sp.x, sp.y)
		draw_circle(p, 4.0, Color(0.15, 0.12, 0.08))

	# 棋子 (3D渲染)
	_draw_stones()

	# 高亮位置（气的可视化 / 黑方领地 — 绿色）
	for h in highlight_positions:
		var p = _board_to_screen(h.x, h.y)
		draw_circle(p, stone_radius * 0.45, Color(0.3, 0.8, 0.4, 0.55))
		draw_arc(p, stone_radius * 0.45, 0, TAU, 24, Color(0.2, 0.65, 0.3, 0.4), 1.5)

	# 白方领地高亮（蓝色）
	for h in highlight_w_positions:
		var p = _board_to_screen(h.x, h.y)
		draw_circle(p, stone_radius * 0.45, Color(0.3, 0.5, 0.9, 0.55))
		draw_arc(p, stone_radius * 0.45, 0, TAU, 24, Color(0.2, 0.4, 0.75, 0.4), 1.5)

	# 目标标记 (脉冲金圈)
	if waiting_input and target_pos.x >= 0:
		var tp = _board_to_screen(target_pos.x, target_pos.y)
		# 半透明黑子预览
		draw_circle(tp, stone_radius, Color(0.08, 0.08, 0.08, 0.25))
		# 脉冲金圈
		draw_arc(tp, stone_radius + 3, 0, TAU, 32, Color(0.85, 0.65, 0.15, _pulse_alpha), 2.5)

	# 悬停
	if hover_pos.x >= 0 and waiting_input and hover_pos == target_pos:
		var p = _board_to_screen(hover_pos.x, hover_pos.y)
		draw_circle(p + Vector2(2, 2), stone_radius + 1, Color(0, 0, 0, 0.15))
		draw_circle(p, stone_radius, Color(0.08, 0.08, 0.08, 0.4))

	# 进度指示器
	_draw_progress()

	# 步骤标题 (棋盘上方)
	if step < steps.size():
		var font = ThemeDB.fallback_font
		draw_string(font, Vector2(margin, total + 28), steps[step]["title"],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UITheme.TEXT_TITLE)


func _draw_stones():
	if game == null:
		return
	for x in range(board_size):
		for y in range(board_size):
			if game.board[x][y] == 0:
				continue
			var pos = _board_to_screen(x, y)
			if game.board[x][y] == 1:
				# 黑子: 阴影 + 主体 + 高光
				draw_circle(pos + Vector2(2, 2), stone_radius + 1, Color(0, 0, 0, 0.3))
				draw_circle(pos, stone_radius, Color(0.05, 0.05, 0.05))
				draw_circle(pos + Vector2(-3, -3), stone_radius * 0.5, Color(0.25, 0.25, 0.28, 0.4))
				draw_circle(pos + Vector2(-2, -2), stone_radius * 0.2, Color(0.45, 0.45, 0.5, 0.3))
			else:
				# 白子: 阴影 + 主体 + 边弧 + 高光
				draw_circle(pos + Vector2(2, 2), stone_radius + 1, Color(0, 0, 0, 0.3))
				draw_circle(pos, stone_radius, Color(0.94, 0.94, 0.91))
				draw_arc(pos, stone_radius, 0, TAU, 64, Color(0.4, 0.38, 0.35), 1.5)
				draw_circle(pos + Vector2(-3, -3), stone_radius * 0.45, Color(1, 1, 1, 0.5))
				draw_circle(pos + Vector2(-2, -2), stone_radius * 0.15, Color(1, 1, 1, 0.6))


func _draw_progress():
	# 7个圆点，棋盘下方右侧
	var board_total = (board_size - 1) * cell_size + margin * 2
	var start_x = board_total - total_steps * 18
	var cy = board_total + 24
	for i in range(total_steps):
		var cx = start_x + i * 18
		var center = Vector2(cx, cy)
		if i < step:
			# 已完成: 填充深色
			draw_circle(center, 5.0, UITheme.TEXT_TITLE)
		elif i == step:
			# 当前: 金色
			draw_circle(center, 6.0, Color(0.85, 0.65, 0.15))
		else:
			# 未到: 空心淡色
			draw_arc(center, 5.0, 0, TAU, 16, Color(0.7, 0.65, 0.55), 1.5)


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
		if local.distance_to(center) < cell_size * 0.45:
			return Vector2i(bx, by)
	return Vector2i(-1, -1)
