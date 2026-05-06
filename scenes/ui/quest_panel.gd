# scenes/ui/quest_panel.gd
# 任务日志面板，独立 CanvasLayer 弹窗
extends CanvasLayer

const QuestDataScript = preload("res://scripts/quest_data.gd")
const UITheme = preload("res://scripts/ui_theme.gd")

signal closed


func _ready():
	layer = 20
	_build_ui()


func _build_ui():
	var _font = ThemeDB.fallback_font

	var overlay = ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0, 0, 0, 0.3)
	add_child(overlay)

	var panel = Panel.new()
	var style = StyleBoxFlat.new()
	style.bg_color = UITheme.BG_XUAN
	style.border_color = UITheme.TEXT_HINT
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size = Vector2(600, 500)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -300
	panel.offset_top = -250
	panel.offset_right = 300
	panel.offset_bottom = 250
	overlay.add_child(panel)

	var scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_child(scroll)

	var vbox = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(vbox)

	var all_q = QuestDataScript.get_all_quests()
	var done_count = GameManager.completed_quests.size()
	var title = UITheme.make_title_label("任务日志 (%d/%d)" % [done_count, all_q.size()])
	vbox.add_child(title)

	var subcats = QuestDataScript.get_subcategories()
	for sub in subcats:
		var sub_quests = QuestDataScript.get_quests_by_sub(sub)
		if sub_quests.size() == 0:
			continue
		var sub_done = 0
		for sq in sub_quests:
			if GameManager.completed_quests.has(sq["id"]):
				sub_done += 1
		var sep = Control.new()
		sep.custom_minimum_size = Vector2(0, 6)
		vbox.add_child(sep)
		var cat_label = UITheme.make_caption_label("— %s (%d/%d) —" % [sub, sub_done, sub_quests.size()], UITheme.TEXT_NPC)
		cat_label.add_theme_font_size_override("font_size", 15)
		cat_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(cat_label)
		for q in sub_quests:
			var is_done = GameManager.completed_quests.has(q["id"])
			var lbl = Label.new()
			if is_done:
				lbl.text = "%s  %s — %s  (+%d两)" % [q["icon"], q["title"], q["desc"], q.get("reward_gold", 0)]
				lbl.add_theme_color_override("font_color", UITheme.CLR_GOLD)
			else:
				lbl.text = "%s  %s — %s  (奖励%d两)" % [q["icon"], q["title"], q["desc"], q.get("reward_gold", 0)]
				lbl.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
			lbl.add_theme_font_override("font", _font)
			lbl.add_theme_font_size_override("font_size", 14)
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vbox.add_child(lbl)

	# 关闭按钮
	var close_btn = UITheme.make_close_button(_close)
	close_btn.position = Vector2(panel.custom_minimum_size.x - 48, 4)
	panel.add_child(close_btn)
	panel.move_child(close_btn, -1)


func _close():
	closed.emit()
	queue_free()
