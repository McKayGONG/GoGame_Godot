# scenes/ui/profile_panel.gd
# 个人主页面板，6标签协调器
extends CanvasLayer

const CardPanel = preload("res://scenes/ui/card_panel.gd")
const BackpackPanel = preload("res://scenes/ui/backpack_panel.gd")
const FriendPanel = preload("res://scenes/ui/friend_panel.gd")
const RecordBrowser = preload("res://scenes/ui/record_browser.gd")
const AchievementPanel = preload("res://scenes/ui/achievement_panel.gd")
const QuestPanel = preload("res://scenes/ui/quest_panel.gd")
const AchievementDataScript = preload("res://scripts/achievement_data.gd")
const QuestDataScript = preload("res://scripts/quest_data.gd")
const UITheme = preload("res://scripts/ui_theme.gd")

signal closed
signal ui_refresh_needed

var _font = null
var _panel = null
var _content = null
var _tab = 0
var _tab_btns = []
var _sub_panel = null


func _ready():
	layer = 10
	_font = ThemeDB.fallback_font
	_build_ui()


func _build_ui():
	var bg = ColorRect.new()
	bg.size = Vector2(1300, 740)
	bg.color = UITheme.BG_OVERLAY
	bg.gui_input.connect(func(ev): pass)  # Block clicks through
	add_child(bg)

	_panel = Panel.new()
	_panel.custom_minimum_size = Vector2(1200, 680)
	_panel.size = Vector2(1200, 680)
	_panel.position = Vector2(40, 20)
	var pstyle = StyleBoxFlat.new()
	pstyle.bg_color = UITheme.BG_XUAN
	pstyle.border_color = UITheme.TEXT_HINT
	pstyle.set_border_width_all(2)
	pstyle.set_corner_radius_all(6)
	pstyle.content_margin_left = 16
	pstyle.content_margin_right = 16
	pstyle.content_margin_top = 12
	pstyle.content_margin_bottom = 12
	_panel.add_theme_stylebox_override("panel", pstyle)
	add_child(_panel)

	# 关闭按钮
	var close_btn = UITheme.make_close_button(_close)
	close_btn.position = Vector2(_panel.custom_minimum_size.x - 48, 4)
	_panel.add_child(close_btn)

	# 标签按钮
	var tab_names = ["个人信息", "棋魂卡", "背包装备", "好友", "消息", "更多"]
	_tab_btns = []
	var tx = 20
	for i in range(tab_names.size()):
		var tb = Button.new()
		tb.text = tab_names[i]
		tb.custom_minimum_size = Vector2(120, 32)
		tb.position = Vector2(tx, 10)
		tb.add_theme_font_override("font", _font)
		tb.add_theme_font_size_override("font_size", 14)
		var idx = i
		tb.pressed.connect(func(): _switch_tab(idx))
		_panel.add_child(tb)
		_tab_btns.append(tb)
		tx += 128

	# 内容区域 (ScrollContainer)
	var scroll = ScrollContainer.new()
	scroll.position = Vector2(20, 50)
	scroll.custom_minimum_size = Vector2(1160, 610)
	scroll.size = Vector2(1160, 610)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(scroll)

	_content = VBoxContainer.new()
	_content.custom_minimum_size = Vector2(1140, 0)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 6)
	scroll.add_child(_content)

	_switch_tab(0)


func _switch_tab(idx):
	_tab = idx

	# 先关闭已打开的子面板
	if _sub_panel and is_instance_valid(_sub_panel):
		_sub_panel.queue_free()
		_sub_panel = null

	# 更新标签样式
	for i in range(_tab_btns.size()):
		var tb = _tab_btns[i]
		if not is_instance_valid(tb):
			continue
		if i == idx:
			tb.add_theme_color_override("font_color", UITheme.CLR_MODE)
			tb.add_theme_color_override("font_hover_color", UITheme.CLR_MODE)
		else:
			tb.remove_theme_color_override("font_color")
			tb.remove_theme_color_override("font_hover_color")

	# 清除内容
	if _content:
		for c in _content.get_children():
			c.queue_free()

	# 构建对应tab
	match idx:
		0: _build_info_tab()
		1: _open_card_panel()
		2: _open_backpack_panel()
		3: _open_friend_panel(0)
		4: _open_friend_panel(1)
		5: _build_more_tab()


func _build_info_tab():
	var f = _font
	# 名字
	var pname = GameManager.player_name if GameManager.player_name != "" else "未命名棋手"
	var name_label = UITheme.make_title_label(pname, 24, UITheme.TEXT_PRIMARY)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_content.add_child(name_label)

	# UID 行
	var uid_row = HBoxContainer.new()
	uid_row.add_theme_constant_override("separation", 8)
	var uid_label = Label.new()
	uid_label.text = "好友码: %s" % GameManager.player_uid
	uid_label.add_theme_font_override("font", f)
	uid_label.add_theme_font_size_override("font_size", 14)
	uid_label.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	uid_row.add_child(uid_label)
	var copy_btn = Button.new()
	copy_btn.text = "复制"
	copy_btn.add_theme_font_override("font", f)
	copy_btn.add_theme_font_size_override("font_size", 12)
	copy_btn.custom_minimum_size = Vector2(50, 24)
	copy_btn.pressed.connect(func():
		DisplayServer.clipboard_set(GameManager.player_uid)
		copy_btn.text = "已复制"
	)
	uid_row.add_child(copy_btn)
	_content.add_child(uid_row)

	# 分隔
	_content.add_child(HSeparator.new())

	# 战力 + 等级
	var lv = GameManager.get_qihun_level()
	var power = GameManager.get_soul_power()
	_add_info_line("棋魂等级: %s (战力 %d)" % [lv["name"], power])
	_add_info_line("难度: %s" % _difficulty_name())

	_content.add_child(HSeparator.new())

	# 货币
	_add_info_line("银两: %d  |  精魄: %d  |  铁块: %d" % [GameManager.gold, GameManager.spirit_essence, GameManager.iron])

	_content.add_child(HSeparator.new())

	# 统计
	var s = GameManager.stats
	var total = s.get("total_games", 0)
	var wins = s.get("total_wins", 0)
	var rate = "%.0f%%" % (100.0 * wins / total) if total > 0 else "0%"
	_add_info_line("总对局: %d  |  胜率: %s (%d胜 %d负)" % [total, rate, wins, s.get("total_losses", 0)])
	_add_info_line("最长连胜: %d  |  总落子: %d  |  总提子: %d" % [s.get("best_streak", 0), s.get("total_stones", 0), s.get("total_captures", 0)])
	_add_info_line("解题数: %d  |  收集卡牌: %d/40" % [GameManager.solved_problems.size(), GameManager.owned_cards.size()])

	# 分路胜场
	_add_info_line("9路胜: %d  |  13路胜: %d  |  19路胜: %d" % [s.get("wins_9x9", 0), s.get("wins_13x13", 0), s.get("wins_19x19", 0)])

	_content.add_child(HSeparator.new())

	# 章节进度
	var ch_count = GameManager.completed_chapters.size()
	_add_info_line("已完成章节: %d" % ch_count)

	# 棋魂塔进度
	var stp = GameManager.soul_tower_progress
	_add_info_line("棋魂塔: 九路%d层 / 十三路%d层 / 十九路%d层" % [stp.get("9", 0), stp.get("13", 0), stp.get("19", 0)])


func _open_card_panel():
	_sub_panel = CardPanel.new()
	_sub_panel.closed.connect(func(): _sub_panel = null)
	_sub_panel.cards_changed.connect(func(): ui_refresh_needed.emit())
	add_child(_sub_panel)


func _open_backpack_panel():
	_sub_panel = BackpackPanel.new()
	_sub_panel.closed.connect(func(): _sub_panel = null)
	_sub_panel.equipment_changed.connect(func(): ui_refresh_needed.emit())
	add_child(_sub_panel)


func _open_friend_panel(initial_tab):
	_sub_panel = FriendPanel.new()
	_sub_panel.initial_tab = initial_tab
	_sub_panel.closed.connect(func(): _sub_panel = null)
	add_child(_sub_panel)


func _build_more_tab():
	var f = _font

	# 标题
	var title = UITheme.make_title_label("更多", 20, UITheme.TEXT_PRIMARY)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_content.add_child(title)

	_content.add_child(HSeparator.new())

	# 棋谱回放
	var records = GameManager.get_saved_records()
	if records.size() > 0:
		var btn_rec = Button.new()
		btn_rec.text = "棋谱回放"
		btn_rec.custom_minimum_size = Vector2(300, 36)
		btn_rec.add_theme_font_override("font", f)
		btn_rec.add_theme_font_size_override("font_size", 15)
		btn_rec.pressed.connect(_show_records)
		_content.add_child(btn_rec)

	# 任务日志
	var all_quests = QuestDataScript.get_all_quests()
	var quest_done = GameManager.completed_quests.size()
	var btn_quest = Button.new()
	btn_quest.text = "任务日志 (%d/%d)" % [quest_done, all_quests.size()]
	btn_quest.custom_minimum_size = Vector2(300, 36)
	btn_quest.add_theme_font_override("font", f)
	btn_quest.add_theme_font_size_override("font_size", 15)
	btn_quest.pressed.connect(_show_quest_panel)
	_content.add_child(btn_quest)

	# 成就图鉴
	var all_ach = AchievementDataScript.get_all_achievements()
	var unlocked_count = GameManager.unlocked_achievements.size()
	var btn_ach = Button.new()
	btn_ach.text = "成就图鉴 (%d/%d)" % [unlocked_count, all_ach.size()]
	btn_ach.custom_minimum_size = Vector2(300, 36)
	btn_ach.add_theme_font_override("font", f)
	btn_ach.add_theme_font_size_override("font_size", 15)
	btn_ach.pressed.connect(_show_achievements)
	_content.add_child(btn_ach)

	_content.add_child(HSeparator.new())

	# 返回主菜单
	var btn_menu = Button.new()
	btn_menu.text = "返回主菜单"
	btn_menu.custom_minimum_size = Vector2(300, 36)
	btn_menu.add_theme_font_override("font", f)
	btn_menu.add_theme_font_size_override("font_size", 15)
	btn_menu.pressed.connect(func():
		_close()
		get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn")
	)
	_content.add_child(btn_menu)


func _show_records():
	if _sub_panel and is_instance_valid(_sub_panel):
		_sub_panel.queue_free()
		_sub_panel = null
	_sub_panel = RecordBrowser.new()
	_sub_panel.closed.connect(func(): _sub_panel = null)
	add_child(_sub_panel)


func _show_quest_panel():
	if _sub_panel and is_instance_valid(_sub_panel):
		_sub_panel.queue_free()
		_sub_panel = null
	_sub_panel = QuestPanel.new()
	_sub_panel.closed.connect(func(): _sub_panel = null)
	add_child(_sub_panel)


func _show_achievements():
	if _sub_panel and is_instance_valid(_sub_panel):
		_sub_panel.queue_free()
		_sub_panel = null
	_sub_panel = AchievementPanel.new()
	_sub_panel.closed.connect(func(): _sub_panel = null)
	add_child(_sub_panel)


func _close():
	if _sub_panel and is_instance_valid(_sub_panel):
		_sub_panel.queue_free()
	closed.emit()
	queue_free()


func _add_info_line(text):
	var l = UITheme.make_caption_label(text, UITheme.TEXT_MEDIUM)
	_content.add_child(l)


func _difficulty_name():
	match GameManager.game_difficulty:
		"easy": return "简单"
		"medium": return "中等"
		"hard": return "困难"
		"master": return "宗师"
	return "中等"
