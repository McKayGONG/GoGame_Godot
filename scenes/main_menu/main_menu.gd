extends Control

## 主菜单场景 — 新游戏 / 继续游戏

const InkWash = preload("res://scripts/ink_wash.gd")
const UITheme = preload("res://scripts/ui_theme.gd")

var slot_panel = null
var continue_btn = null
var name_input_panel = null
var pending_slot = -1


func _ready():
	GameManager.play_bgm("bgm_menu")
	$Background.visible = false

	# 新游戏按钮
	$VBox/StartButton.visible = true
	$VBox/StartButton.text = "新游戏"
	$VBox/StartButton.pressed.connect(_on_new_game)

	# 继续游戏按钮（有存档时显示）
	continue_btn = Button.new()
	continue_btn.text = "继续游戏"
	continue_btn.custom_minimum_size = Vector2(0, 50)
	continue_btn.add_theme_font_size_override("font_size", 22)
	continue_btn.pressed.connect(_on_continue)
	# 插在 StartButton 之后
	var start_idx = $VBox/StartButton.get_index()
	$VBox.add_child(continue_btn)
	$VBox.move_child(continue_btn, start_idx + 1)
	continue_btn.visible = GameManager.has_any_save()

	$VBox/QuitButton.pressed.connect(_on_quit)

	queue_redraw()


func _draw():
	# 宣纸背景
	draw_rect(Rect2(0, 0, 1280, 720), UITheme.BG_XUAN)
	# 水墨插画
	InkWash.draw_mountains(self, 0, 680, 500, 4, 0.18)
	InkWash.draw_pine_tree(self, 100, 620, 140, false)
	InkWash.draw_pine_tree(self, 1100, 640, 100, true)
	InkWash.draw_scholar(self, 250, 640, 90, true)
	InkWash.draw_go_board_mini(self, 290, 580, 60)
	InkWash.draw_moon(self, 1050, 90, 45, 1)
	InkWash.draw_cloud(self, 800, 70, 130)
	InkWash.draw_cloud(self, 150, 50, 90)
	InkWash.draw_mist(self, 530, 1280, 0.06)
	InkWash.draw_bamboo(self, 1180, 680, 180, 5)
	InkWash.draw_seal_stamp(self, 1140, 600, 40, "棋")



func _on_new_game():
	# 找第一个空槽位
	for i in range(1, GameManager.max_slots + 1):
		if GameManager.get_slot_info(i) == null:
			_show_name_input(i)
			return
	# 全满，弹出选择覆盖哪个
	_show_slot_panel("new")


func _on_continue():
	_show_slot_panel("load")


func _show_name_input(slot):
	pending_slot = slot
	# 关闭存档面板（如果有）
	if slot_panel:
		slot_panel.queue_free()
		slot_panel = null

	name_input_panel = ColorRect.new()
	name_input_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	name_input_panel.color = UITheme.BG_XUAN
	add_child(name_input_panel)

	var center = VBoxContainer.new()
	center.set_anchors_preset(Control.PRESET_CENTER)
	center.offset_left = -200
	center.offset_top = -120
	center.offset_right = 200
	center.offset_bottom = 120
	center.add_theme_constant_override("separation", 18)
	name_input_panel.add_child(center)

	var title = Label.new()
	title.text = "请输入你的名字"
	title.add_theme_font_override("font", ThemeDB.fallback_font)
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", UITheme.TEXT_TITLE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(title)

	var line_edit = LineEdit.new()
	line_edit.placeholder_text = "你的名字..."
	line_edit.max_length = 12
	line_edit.custom_minimum_size = Vector2(0, 48)
	line_edit.add_theme_font_override("font", ThemeDB.fallback_font)
	line_edit.add_theme_font_size_override("font_size", 22)
	line_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(line_edit)

	var hint = Label.new()
	hint.text = "1~12个字符"
	hint.add_theme_font_override("font", ThemeDB.fallback_font)
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(hint)

	var btn_box = HBoxContainer.new()
	btn_box.add_theme_constant_override("separation", 20)
	btn_box.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(btn_box)

	var confirm_btn = Button.new()
	confirm_btn.text = "确认"
	confirm_btn.custom_minimum_size = Vector2(120, 46)
	confirm_btn.add_theme_font_size_override("font_size", 20)
	confirm_btn.pressed.connect(func():
		var pname = line_edit.text.strip_edges()
		if pname == "":
			return
		name_input_panel.queue_free()
		name_input_panel = null
		_show_difficulty_select(pending_slot, pname)
	)
	btn_box.add_child(confirm_btn)

	var cancel_btn = Button.new()
	cancel_btn.text = "取消"
	cancel_btn.custom_minimum_size = Vector2(120, 46)
	cancel_btn.add_theme_font_size_override("font_size", 20)
	cancel_btn.pressed.connect(func():
		name_input_panel.queue_free()
		name_input_panel = null
	)
	btn_box.add_child(cancel_btn)

	# 回车确认
	line_edit.text_submitted.connect(func(_t):
		confirm_btn.pressed.emit()
	)

	# 自动聚焦输入框
	line_edit.call_deferred("grab_focus")


func _show_difficulty_select(slot, pname):
	var panel = ColorRect.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.color = UITheme.BG_XUAN
	add_child(panel)

	var center = VBoxContainer.new()
	center.set_anchors_preset(Control.PRESET_CENTER)
	center.offset_left = -280
	center.offset_top = -180
	center.offset_right = 280
	center.offset_bottom = 180
	center.add_theme_constant_override("separation", 20)
	panel.add_child(center)

	var title = Label.new()
	title.text = "请选择难度"
	title.add_theme_font_override("font", ThemeDB.fallback_font)
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", UITheme.TEXT_TITLE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(title)

	var desc = Label.new()
	desc.text = "难度影响主线NPC的棋力\n不影响棋魂塔、棋力塔、彩棋馆等"
	desc.add_theme_font_override("font", ThemeDB.fallback_font)
	desc.add_theme_font_size_override("font_size", 16)
	desc.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(desc)

	var btn_box = HBoxContainer.new()
	btn_box.add_theme_constant_override("separation", 16)
	btn_box.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(btn_box)

	var difficulties = [
		{"key": "easy", "label": "简单", "desc": "NPC Lv1\n轻松体验", "color": Color(0.2, 0.6, 0.3)},
		{"key": "medium", "label": "中等", "desc": "NPC Lv5\n标准挑战", "color": Color(0.3, 0.45, 0.65)},
		{"key": "hard", "label": "困难", "desc": "NPC Lv8\n硬核对弈", "color": Color(0.7, 0.45, 0.1)},
		{"key": "master", "label": "宗师", "desc": "NPC Lv10\n极限考验", "color": Color(0.7, 0.15, 0.15)},
	]

	for d in difficulties:
		var vbox = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 6)
		btn_box.add_child(vbox)

		var btn = Button.new()
		btn.text = d["label"]
		btn.custom_minimum_size = Vector2(120, 50)
		btn.add_theme_font_size_override("font_size", 22)
		var dkey = d["key"]
		btn.pressed.connect(func():
			GameManager.game_difficulty = dkey
			panel.queue_free()
			_start_new_game(slot, pname)
		)
		vbox.add_child(btn)

		var sub = Label.new()
		sub.text = d["desc"]
		sub.add_theme_font_override("font", ThemeDB.fallback_font)
		sub.add_theme_font_size_override("font_size", 13)
		sub.add_theme_color_override("font_color", d["color"])
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(sub)

	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(0, 10)
	center.add_child(spacer)

	var cancel_btn = Button.new()
	cancel_btn.text = "返回"
	cancel_btn.custom_minimum_size = Vector2(120, 42)
	cancel_btn.add_theme_font_size_override("font_size", 18)
	cancel_btn.pressed.connect(func():
		panel.queue_free()
	)
	center.add_child(cancel_btn)


func _start_new_game(slot, pname = ""):
	GameManager.new_game_slot(slot, pname)
	GameManager.start_chapter("ch1")
	var ch = GameManager.chapter_data
	if ch:
		var next_scene = "res://scenes/go_board/go_board.tscn"
		if not GameManager.tutorial_completed:
			next_scene = "res://scenes/tutorial/tutorial.tscn"
		GameManager.show_dialogue(ch.get("intro_pages", []), next_scene, ch.get("intro_themes", []))
		get_tree().change_scene_to_file("res://scenes/story/intro.tscn")
	else:
		get_tree().change_scene_to_file("res://scenes/world_map/world_map.tscn")


func _show_slot_panel(mode):
	if slot_panel:
		slot_panel.queue_free()
		slot_panel = null

	# 全屏遮罩层
	slot_panel = ColorRect.new()
	slot_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	slot_panel.color = UITheme.BG_XUAN
	add_child(slot_panel)

	# 居中内容容器
	var center = VBoxContainer.new()
	center.set_anchors_preset(Control.PRESET_CENTER)
	center.offset_left = -220
	center.offset_top = -180
	center.offset_right = 220
	center.offset_bottom = 180
	center.add_theme_constant_override("separation", 12)
	slot_panel.add_child(center)

	var title = Label.new()
	title.text = "选择存档" if mode == "load" else "存档已满，选择覆盖"
	title.add_theme_font_override("font", ThemeDB.fallback_font)
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", UITheme.TEXT_TITLE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(title)

	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(0, 15)
	center.add_child(spacer)

	for i in range(1, GameManager.max_slots + 1):
		var hbox = HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)

		var btn = Button.new()
		btn.custom_minimum_size = Vector2(340, 52)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 20)

		var info = GameManager.get_slot_info(i)
		if info:
			btn.text = "存档 %d:  %s" % [i, _format_progress(info)]
		else:
			btn.text = "存档 %d:  --- 空 ---" % i
			if mode == "load":
				btn.disabled = true

		var slot = i
		if mode == "load":
			btn.pressed.connect(_on_load_slot.bind(slot))
		else:
			btn.pressed.connect(_on_overwrite_slot.bind(slot))
		hbox.add_child(btn)

		if info and mode == "load":
			var del_btn = Button.new()
			del_btn.text = "删除"
			del_btn.custom_minimum_size = Vector2(70, 52)
			del_btn.pressed.connect(_on_delete_slot.bind(slot))
			del_btn.add_theme_color_override("font_color", Color(0.7, 0.2, 0.15))
			hbox.add_child(del_btn)

		center.add_child(hbox)

	var spacer2 = Control.new()
	spacer2.custom_minimum_size = Vector2(0, 10)
	center.add_child(spacer2)

	var close_btn = Button.new()
	close_btn.text = "返回"
	close_btn.custom_minimum_size = Vector2(0, 50)
	close_btn.pressed.connect(func():
		slot_panel.queue_free()
		slot_panel = null
	)
	center.add_child(close_btn)


func _on_load_slot(slot):
	GameManager.set_save_slot(slot)
	get_tree().change_scene_to_file("res://scenes/world_map/world_map.tscn")


func _on_overwrite_slot(slot):
	_show_name_input(slot)


func _on_delete_slot(slot):
	GameManager.delete_save_slot(slot)
	# 刷新面板
	_show_slot_panel("load")
	# 如果没有存档了，隐藏继续按钮
	continue_btn.visible = GameManager.has_any_save()


func _on_quit():
	get_tree().quit()


func _format_progress(info):
	var pname = info.get("player_name", "")
	var prefix = pname + " · " if pname != "" else ""

	# 难度标记
	var diff_tag = ""
	var gd = info.get("game_difficulty", "medium")
	match gd:
		"easy": diff_tag = "[简] "
		"hard": diff_tag = "[困] "
		"master": diff_tag = "[宗] "

	var completed = info.get("completed", [])
	if completed.size() == 0:
		return prefix + diff_tag + "刚开始"

	var last = completed[-1]
	var text = _chapter_name(last)

	var danghu = info.get("danghu_completed", [])
	if danghu.size() > 0 and danghu.size() < 10:
		text += " 当湖(%d/10)" % danghu.size()

	if completed.has("ch4"):
		text = "全章通关"

	return prefix + diff_tag + text


func _chapter_name(id):
	match id:
		"ch1": return "第一章·过百龄"
		"ch2": return "第二章·徐星友"
		"ch2_boss": return "黄龙士残局"
		"ch2_danghu": return "血泪篇·黄龙士"
		"ch2_kangxi": return "番外·康熙"
		"ch3": return "第三章·当湖十局"
		"ch3_qianlong": return "番外·乾隆"
		"ch3_search": return "番外·寻范西屏"
		"ch3_yubi": return "番外·御前对弈"
		"ch3_japan_triple": return "中日对决·车轮战"
		"ch3_japan": return "中日对决"
		"ch4": return "终章·你的棋魂"
		"ch_gambling": return "彩棋馆"
		"jp1": return "东渡·道策"
		"jp2": return "东渡·丈和"
		"jp3": return "东渡·幻庵因碩"
		"jp4": return "东渡·秀策"
		"jp5": return "东渡·吴清源"
		_: return id
