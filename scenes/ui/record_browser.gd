# scenes/ui/record_browser.gd
# 棋谱浏览面板，独立 CanvasLayer 弹窗
extends CanvasLayer

const UITheme = preload("res://scripts/ui_theme.gd")

signal closed


func _ready():
	layer = 20
	_build_ui()


func _build_ui():
	var _font = ThemeDB.fallback_font

	var overlay = ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = UITheme.BG_XUAN
	add_child(overlay)

	var center = VBoxContainer.new()
	center.set_anchors_preset(Control.PRESET_CENTER)
	center.offset_left = -250
	center.offset_top = -250
	center.offset_right = 250
	center.offset_bottom = 250
	center.add_theme_constant_override("separation", 8)
	overlay.add_child(center)

	# 关闭按钮
	var x_btn = UITheme.make_close_button(_close)
	x_btn.position = Vector2(1230, 10)
	overlay.add_child(x_btn)

	var title = UITheme.make_title_label("棋谱回放", 22)
	center.add_child(title)

	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(0, 10)
	center.add_child(spacer)

	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 350)
	center.add_child(scroll)

	var list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)

	var records = GameManager.get_saved_records()
	for filename in records:
		var btn = Button.new()
		var display = _format_record_display(filename)
		btn.text = display
		btn.custom_minimum_size = Vector2(400, 42)
		btn.add_theme_font_override("font", _font)
		btn.add_theme_font_size_override("font_size", 15)
		btn.pressed.connect(_on_record_selected.bind(filename))
		list.add_child(btn)


func _on_record_selected(filename):
	if GameManager.load_sgf_for_replay(filename):
		get_tree().change_scene_to_file("res://scenes/replay/replay_viewer.tscn")


func _format_record_display(filename):
	var npc_name = ""
	var result_text = ""
	var pname = GameManager.player_name if GameManager.player_name != "" else "玩家"
	var file = FileAccess.open("user://records/" + filename, FileAccess.READ)
	if file:
		var header = file.get_line()
		file.close()
		var re = RegEx.new()
		re.compile("PB\\[([^\\]]*)\\]")
		var mb = re.search(header)
		var pb = mb.get_string(1) if mb else ""
		re.compile("PW\\[([^\\]]*)\\]")
		var mw = re.search(header)
		var pw = mw.get_string(1) if mw else ""
		re.compile("RE\\[([^\\]]*)\\]")
		var mr = re.search(header)
		result_text = mr.get_string(1) if mr else ""
		if pb != "" and pb != pname:
			npc_name = pb
		elif pw != "" and pw != pname:
			npc_name = pw

	var base = filename.replace(".sgf", "").replace("game_", "")
	var date_str = ""
	var re_date = RegEx.new()
	re_date.compile("(\\d{8})_(\\d{4,6})$")
	var dm = re_date.search(base)
	if dm:
		var d = dm.get_string(1)
		var t = dm.get_string(2)
		date_str = "%s/%s/%s %s:%s" % [d.substr(0, 4), d.substr(4, 2), d.substr(6, 2), t.substr(0, 2), t.substr(2, 2)]

	var result_cn = ""
	if result_text != "":
		if result_text == "B+R":
			result_cn = "黑胜(白认输)"
		elif result_text == "W+R":
			result_cn = "白胜(黑认输)"
		elif result_text.begins_with("B+"):
			result_cn = "黑胜%s目" % result_text.substr(2)
		elif result_text.begins_with("W+"):
			result_cn = "白胜%s目" % result_text.substr(2)
		else:
			result_cn = result_text

	var parts = []
	if npc_name != "":
		parts.append(pname + " vs " + npc_name)
	if result_cn != "":
		parts.append(result_cn)
	if date_str != "":
		parts.append(date_str)
	if parts.size() == 0:
		return filename
	return "  ".join(parts)


func _close():
	closed.emit()
	queue_free()
