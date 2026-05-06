extends Node2D

## 日本副本地图 — 东渡扶桑篇

const StoryDataScript = preload("res://scripts/story_data.gd")
const InkWash = preload("res://scripts/ink_wash.gd")
const UITheme = preload("res://scripts/ui_theme.gd")

var map_nodes = [
	{"id": "jp1", "label": "棋圣之邀", "region": "江户", "pos": Vector2(300, 150)},
	{"id": "jp2", "label": "名人之争", "region": "本因坊", "pos": Vector2(500, 250)},
	{"id": "jp3", "label": "渡海之梦", "region": "横滨", "pos": Vector2(350, 380)},
	{"id": "jp4", "label": "不败传说", "region": "御城", "pos": Vector2(600, 420)},
	{"id": "jp5", "label": "超越时空", "region": "东京", "pos": Vector2(450, 550)},
	{"id": "jp_oshirogo", "label": "御城碁", "region": "将军御前", "pos": Vector2(850, 350)},
]

var connections = [
	["jp1", "jp2"],
	["jp2", "jp3"],
	["jp3", "jp4"],
	["jp4", "jp5"],
	["jp5", "jp_oshirogo"],
]

var node_radius = 22.0
var pulse_time = 0.0
var hovered_node = null

var task_panel = null
var _font = null


func _ready():
	_font = ThemeDB.fallback_font
	GameManager.play_bgm("bgm_menu")

	# 背景
	var bg = ColorRect.new()
	bg.position = Vector2(-20, -20)
	bg.size = Vector2(1300, 760)
	bg.color = Color(0.95, 0.96, 0.94)
	bg.z_index = -1
	add_child(bg)

	# 返回中原按钮
	var back_btn = Button.new()
	back_btn.text = "返回中原"
	back_btn.position = Vector2(50, 650)
	back_btn.custom_minimum_size = Vector2(140, 42)
	back_btn.add_theme_font_size_override("font_size", 18)
	back_btn.add_theme_font_override("font", ThemeDB.fallback_font)
	back_btn.pressed.connect(func():
		get_tree().change_scene_to_file("res://scenes/world_map/world_map.tscn")
	)
	add_child(back_btn)

	# 玩家信息
	var lv = GameManager.get_qihun_level()
	var power = GameManager.get_soul_power()
	var info = Label.new()
	info.text = "战力: %d (%s)  银两: %d" % [power, lv["name"], GameManager.gold]
	info.position = Vector2(800, 650)
	info.add_theme_font_override("font", ThemeDB.fallback_font)
	info.add_theme_font_size_override("font_size", 16)
	info.add_theme_color_override("font_color", Color(0.45, 0.32, 0.12))
	add_child(info)


func _process(delta):
	pulse_time += delta
	queue_redraw()


func _draw():
	# 地理装饰
	_draw_geography()
	# 连线
	_draw_connections()
	# 节点
	for node in map_nodes:
		_draw_node(node)
	# 标题
	draw_string(_font, Vector2(880, 35), "东渡扶桑", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.45, 0.32, 0.12))
	draw_string(_font, Vector2(880, 65), "日本棋道之旅", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.5, 0.45, 0.35))


func _draw_geography():
	# 海洋淡蓝
	var sea_color = Color(0.75, 0.82, 0.88, 0.12)
	draw_rect(Rect2(0, 0, 1280, 720), sea_color)

	# 本州岛轮廓（不规则多边形）
	var island_color = Color(0.88, 0.86, 0.82, 0.25)
	var island_outline = Color(0.5, 0.48, 0.4, 0.3)
	var island_pts = PackedVector2Array([
		Vector2(200, 250), Vector2(280, 180), Vector2(400, 160),
		Vector2(520, 200), Vector2(620, 240), Vector2(700, 300),
		Vector2(720, 380), Vector2(680, 460), Vector2(600, 520),
		Vector2(480, 540), Vector2(360, 500), Vector2(260, 430),
		Vector2(220, 350),
	])
	draw_colored_polygon(island_pts, island_color)
	draw_polyline(PackedVector2Array([island_pts[0], island_pts[1], island_pts[2],
		island_pts[3], island_pts[4], island_pts[5], island_pts[6], island_pts[7],
		island_pts[8], island_pts[9], island_pts[10], island_pts[11], island_pts[12],
		island_pts[0]]), island_outline, 1.8)

	# 富士山
	InkWash.draw_fuji(self, 80, 280, 200, 160)
	# 鸟居
	InkWash.draw_torii(self, 260, 230, 50)
	# 樱花散落
	InkWash.draw_cherry_blossom(self, 500, 100, 12)
	InkWash.draw_cherry_blossom(self, 800, 160, 8)
	InkWash.draw_cherry_blossom(self, 350, 480, 10)
	# 海浪
	InkWash.draw_waves(self, 0, 650, 1280, 16)
	InkWash.draw_waves(self, 50, 680, 1200, 12)
	# 薄雾
	InkWash.draw_mist(self, 400, 800, 0.05)
	# 松树
	InkWash.draw_pine_tree(self, 700, 320, 60, true)

	# 地名标注
	draw_string(_font, Vector2(780, 100), "日本", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.5, 0.45, 0.38, 0.35))
	draw_string(_font, Vector2(850, 500), "海", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.6, 0.7, 0.75, 0.25))


func _draw_node(node):
	var pos = node["pos"]
	var id = node["id"]
	var label = node["label"]

	# 御城碁特殊处理
	if id == "jp_oshirogo":
		_draw_oshirogo_node(node)
		return

	var completed = GameManager.is_chapter_completed(id)
	var unlocked = GameManager.is_chapter_unlocked(id)

	var r = node_radius
	if unlocked and not completed:
		r = node_radius + sin(pulse_time * 3.0) * 3.0

	if not unlocked:
		draw_arc(pos, r, 0, TAU, 32, Color(0.6, 0.6, 0.58, 0.5), 2.0, true)
		draw_string(_font, pos + Vector2(-12, 5), "???", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.55, 0.55, 0.52))
	elif completed:
		draw_circle(pos, r, Color(0.2, 0.22, 0.25, 0.85))
		draw_arc(pos, r, 0, TAU, 48, Color(0.15, 0.12, 0.08), 2.0)
		draw_string(_font, pos + Vector2(-6, 6), "\u2713", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.8, 0.85, 0.75))
		_draw_node_label(pos, label, Color(0.3, 0.28, 0.22))
	else:
		var alpha = 0.7 + sin(pulse_time * 3.0) * 0.15
		draw_circle(pos, r, Color(0.7, 0.55, 0.2, alpha))
		draw_arc(pos, r, 0, TAU, 48, Color(0.55, 0.4, 0.1), 2.5)
		_draw_node_label(pos, label, Color(0.55, 0.4, 0.1))

	# 区域名
	var region = node.get("region", "")
	if region != "" and unlocked:
		var tw = _font.get_string_size(region, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(_font, pos + Vector2(-tw / 2, node_radius + 32), region, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.5, 0.45, 0.38))


func _draw_oshirogo_node(node):
	var pos = node["pos"]
	var unlocked = GameManager.is_chapter_completed("jp5")
	var first_done = GameManager.oshirogo_first_completed
	var won = GameManager.oshirogo_wins > 0
	var r = node_radius + 4

	if not unlocked:
		draw_arc(pos, r, 0, TAU, 32, Color(0.6, 0.6, 0.58, 0.5), 2.0, true)
		draw_string(_font, pos + Vector2(-12, 5), "???", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.55, 0.55, 0.52))
		return

	if not first_done:
		# 未完成首次: 橙色脉冲(同其他未完成章节)
		var alpha = 0.7 + sin(pulse_time * 3.0) * 0.15
		draw_circle(pos, r, Color(0.7, 0.55, 0.2, alpha))
		draw_arc(pos, r, 0, TAU, 48, Color(0.55, 0.4, 0.1), 2.5)
		_draw_node_label(pos, "御城碁", Color(0.55, 0.4, 0.1))
	else:
		# 已完成首次: 金色 + 可重复标识
		var alpha = 0.8 + sin(pulse_time * 2.5) * 0.15
		draw_circle(pos, r, Color(0.75, 0.6, 0.15, alpha))
		draw_arc(pos, r, 0, TAU, 48, Color(0.6, 0.45, 0.1), 3.0)
		draw_arc(pos, r - 4, 0, TAU, 48, Color(0.85, 0.7, 0.2, 0.5), 1.5)
		# 棋盘小图标 (十字线)
		var s = 6
		draw_line(pos + Vector2(-s, 0), pos + Vector2(s, 0), Color(0.3, 0.2, 0.05), 1.5)
		draw_line(pos + Vector2(0, -s), pos + Vector2(0, s), Color(0.3, 0.2, 0.05), 1.5)

		var label_color = Color(0.6, 0.45, 0.1)
		if won:
			label_color = Color(0.45, 0.32, 0.12)
		_draw_node_label(pos, "御城碁", label_color)

	# 区域名
	var tw = _font.get_string_size("将军御前", HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_string(_font, pos + Vector2(-tw / 2, node_radius + 36), "将军御前", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.5, 0.45, 0.38))
	# 夺冠次数
	if won:
		var wins_text = "冠军 ×%d" % GameManager.oshirogo_wins
		var ww = _font.get_string_size(wins_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(_font, pos + Vector2(-ww / 2, -node_radius - 12), wins_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.6, 0.45, 0.1))


func _draw_node_label(pos, label, color):
	var text_w = _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_string(_font, pos + Vector2(-text_w / 2, node_radius + 18), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, color)


func _draw_connections():
	for conn in connections:
		var from_pos = _get_node_pos(conn[0])
		var to_pos = _get_node_pos(conn[1])
		if from_pos == null or to_pos == null:
			continue
		var from_unlocked = GameManager.is_chapter_unlocked(conn[0])
		var to_unlocked = GameManager.is_chapter_unlocked(conn[1])
		var line_color = Color(0.3, 0.28, 0.22, 0.6)
		if not from_unlocked and not to_unlocked:
			line_color = Color(0.6, 0.58, 0.55, 0.3)
		var dir = (to_pos - from_pos).normalized()
		var start = from_pos + dir * node_radius
		var end_pt = to_pos - dir * node_radius
		var total_dist = start.distance_to(end_pt)
		var dash_len = 12.0
		var gap_len = 8.0
		var d = 0.0
		while d < total_dist:
			var seg_start = start + dir * d
			var seg_end_d = min(d + dash_len, total_dist)
			var seg_end = start + dir * seg_end_d
			var t = d / total_dist
			var w = 2.0 + sin(t * PI) * 1.5
			draw_line(seg_start, seg_end, line_color, w)
			d += dash_len + gap_len


func _get_node_pos(id):
	for node in map_nodes:
		if node["id"] == id:
			return node["pos"]
	return null


func _input(event):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if task_panel:
			return
		var click_pos = event.position
		for node in map_nodes:
			if click_pos.distance_to(node["pos"]) <= node_radius + 5:
				_on_node_clicked(node)
				return

	if event is InputEventMouseMotion:
		var old_hover = hovered_node
		hovered_node = null
		for node in map_nodes:
			if event.position.distance_to(node["pos"]) <= node_radius + 5:
				hovered_node = node
				break
		if hovered_node != old_hover:
			queue_redraw()


func _on_node_clicked(node):
	var id = node["id"]

	# 御城碁特殊入口
	if id == "jp_oshirogo":
		if not GameManager.is_chapter_completed("jp5"):
			return
		get_tree().change_scene_to_file("res://scenes/oshirogo/oshirogo.tscn")
		return

	var unlocked = GameManager.is_chapter_unlocked(id)
	if not unlocked:
		return
	_show_task_panel(node)


func _show_task_panel(node):
	if task_panel:
		task_panel.queue_free()
		task_panel = null

	var id = node["id"]
	var completed = GameManager.is_chapter_completed(id)
	var ch = StoryDataScript.get_chapter(id)

	task_panel = ColorRect.new()
	task_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	task_panel.color = Color(0, 0, 0, 0.3)
	var canvas = CanvasLayer.new()
	add_child(canvas)
	canvas.add_child(task_panel)

	var panel = Panel.new()
	panel.add_theme_stylebox_override("panel", UITheme.make_panel_style())
	panel.custom_minimum_size = Vector2(480, 380)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -240
	panel.offset_top = -190
	panel.offset_right = 240
	panel.offset_bottom = 190
	task_panel.add_child(panel)

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var spacer_top = Control.new()
	spacer_top.custom_minimum_size = Vector2(0, 4)
	vbox.add_child(spacer_top)

	# 标题
	var title = Label.new()
	var title_text = ch.get("title", "") if ch else node["label"]
	var subtitle = ch.get("subtitle", "") if ch else ""
	title.text = title_text + "  " + subtitle if subtitle != "" else title_text
	title.add_theme_font_override("font", ThemeDB.fallback_font)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.45, 0.32, 0.12))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	# 对手信息
	if ch:
		var npc = ch.get("npc_name", "")
		var npc_power = ch.get("power", 0)
		var player_power = GameManager.get_soul_power()
		var lv_name = GameManager.get_qihun_level()["name"]
		var pname = GameManager.player_name if GameManager.player_name != "" else "你"

		var npc_line = Label.new()
		npc_line.text = "对手: %s  战力 %d" % [npc, npc_power]
		npc_line.add_theme_font_override("font", ThemeDB.fallback_font)
		npc_line.add_theme_font_size_override("font_size", 16)
		npc_line.add_theme_color_override("font_color", Color(0.5, 0.35, 0.15))
		npc_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(npc_line)

		var player_line = Label.new()
		player_line.text = "%s: 战力 %d (%s)" % [pname, player_power, lv_name]
		player_line.add_theme_font_override("font", ThemeDB.fallback_font)
		player_line.add_theme_font_size_override("font_size", 16)
		player_line.add_theme_color_override("font_color", Color(0.15, 0.45, 0.2))
		player_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(player_line)

	# 状态
	var status = Label.new()
	if completed:
		status.text = "已通关"
		status.add_theme_color_override("font_color", Color(0.1, 0.55, 0.15))
	else:
		status.text = "未通关"
		status.add_theme_color_override("font_color", Color(0.6, 0.45, 0.1))
	status.add_theme_font_override("font", ThemeDB.fallback_font)
	status.add_theme_font_size_override("font_size", 16)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(status)

	var spacer_mid = Control.new()
	spacer_mid.custom_minimum_size = Vector2(0, 10)
	vbox.add_child(spacer_mid)

	# 按钮
	var btn_box = HBoxContainer.new()
	btn_box.add_theme_constant_override("separation", 20)
	btn_box.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(btn_box)

	var enter_btn = Button.new()
	enter_btn.text = "再来一局" if completed else "进入"
	enter_btn.custom_minimum_size = Vector2(120, 42)
	enter_btn.add_theme_font_size_override("font_size", 18)
	enter_btn.pressed.connect(func():
		_close_task_panel()
		_enter_chapter(id)
	)
	btn_box.add_child(enter_btn)

	var close_btn = Button.new()
	close_btn.text = "关闭"
	close_btn.custom_minimum_size = Vector2(120, 42)
	close_btn.add_theme_font_size_override("font_size", 18)
	close_btn.pressed.connect(_close_task_panel)
	btn_box.add_child(close_btn)


func _close_task_panel():
	if task_panel:
		var canvas = task_panel.get_parent()
		task_panel.queue_free()
		task_panel = null
		if canvas is CanvasLayer:
			canvas.queue_free()


func _enter_chapter(chapter_id):
	GameManager.start_chapter(chapter_id)
	var ch = GameManager.chapter_data
	if ch == null:
		return

	var next_scene = "res://scenes/go_board/go_board.tscn"

	GameManager.show_dialogue(
		ch.get("intro_pages", []),
		next_scene,
		ch.get("intro_themes", [])
	)

	if ch.get("has_intro_choice", false):
		GameManager.dialogue_choice_data = ch.get("intro_choice_data", null)

	get_tree().change_scene_to_file("res://scenes/story/intro.tscn")
