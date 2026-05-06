extends CanvasLayer

## 扬州彩棋馆 — 赌棋设置弹窗

const StoryDataScript = preload("res://scripts/story_data.gd")
const UITheme = preload("res://scripts/ui_theme.gd")

signal confirmed(tier, multiplier)
signal cancelled

var _font = null
var _panel = null
var _sel_tier = ["tier1"]
var _sel_multi = [1]


func _ready():
	_font = ThemeDB.fallback_font

	var overlay = ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = UITheme.BG_OVERLAY
	add_child(overlay)

	_panel = Panel.new()
	_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style())
	_panel.custom_minimum_size = Vector2(720, 520)
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -360
	_panel.offset_top = -260
	_panel.offset_right = 360
	_panel.offset_bottom = 260
	overlay.add_child(_panel)

	var close_x = UITheme.make_close_button(func():
		cancelled.emit()
		queue_free()
	)
	close_x.position = Vector2(_panel.custom_minimum_size.x - 48, 4)
	close_x.name = "CloseX"
	_panel.add_child(close_x)

	_rebuild()


func _rebuild():
	var close_x = null
	for ch in _panel.get_children():
		if ch.name == "CloseX":
			close_x = ch
			continue
		ch.queue_free()

	var scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(scroll)

	var vbox = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(vbox)

	# 标题
	var title = Label.new()
	title.text = "扬州彩棋馆"
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", UITheme.TEXT_TITLE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var gold_lbl = Label.new()
	gold_lbl.text = "银两: %d" % GameManager.gold
	gold_lbl.add_theme_font_override("font", _font)
	gold_lbl.add_theme_font_size_override("font_size", 14)
	gold_lbl.add_theme_color_override("font_color", UITheme.CLR_PRICE)
	gold_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(gold_lbl)

	vbox.add_child(HSeparator.new())

	# ---- 选择对手 ----
	var opp_title = Label.new()
	opp_title.text = "选择对手"
	opp_title.add_theme_font_override("font", _font)
	opp_title.add_theme_font_size_override("font_size", 16)
	opp_title.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	opp_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(opp_title)

	var ch_data = StoryDataScript.get_chapter("ch_gambling")
	var tiers = ch_data.get("gambling_tiers", {})
	var tier_keys = ["tier1", "tier2", "tier3", "tier4"]
	var tier_labels = ["街边棋客", "茶馆高手", "胡铁头·让二子", "胡铁头·分先"]
	var tier_descs = [
		"9路 · 初学 · 每子1两",
		"9路 · 中级 · 每子2两",
		"19路 · 进阶 · 每子5两 · 让二子",
		"19路 · 高手 · 每子10两",
	]
	var tier_icons = ["🏚️", "🍵", "🏛️", "⚔️"]

	var tier_grid = GridContainer.new()
	tier_grid.columns = 4
	tier_grid.add_theme_constant_override("h_separation", 8)
	tier_grid.add_theme_constant_override("v_separation", 4)
	vbox.add_child(tier_grid)

	for i in range(tier_keys.size()):
		var tk = tier_keys[i]
		var is_sel = (_sel_tier[0] == tk)
		var tier_btn = Button.new()
		tier_btn.text = ""
		tier_btn.custom_minimum_size = Vector2(155, 90)

		var bs = StyleBoxFlat.new()
		bs.set_corner_radius_all(8)
		bs.content_margin_left = 6
		bs.content_margin_right = 6
		bs.content_margin_top = 6
		bs.content_margin_bottom = 6
		if is_sel:
			bs.bg_color = Color(0.92, 0.88, 0.78)
			bs.border_color = Color(0.55, 0.35, 0.1)
			bs.set_border_width_all(3)
		else:
			bs.bg_color = Color(0.96, 0.95, 0.93)
			bs.border_color = Color(0.75, 0.72, 0.68)
			bs.set_border_width_all(1)
		tier_btn.add_theme_stylebox_override("normal", bs)
		var bh = bs.duplicate()
		bh.bg_color = Color(0.93, 0.9, 0.84) if is_sel else Color(0.94, 0.93, 0.9)
		tier_btn.add_theme_stylebox_override("hover", bh)

		var bvb = VBoxContainer.new()
		bvb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bvb.add_theme_constant_override("separation", 1)
		bvb.alignment = BoxContainer.ALIGNMENT_CENTER
		bvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tier_btn.add_child(bvb)

		var icon_l = Label.new()
		icon_l.text = tier_icons[i]
		icon_l.add_theme_font_override("font", _font)
		icon_l.add_theme_font_size_override("font_size", 22)
		icon_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bvb.add_child(icon_l)

		var name_l = Label.new()
		name_l.text = tier_labels[i]
		name_l.add_theme_font_override("font", _font)
		name_l.add_theme_font_size_override("font_size", 13)
		name_l.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY if is_sel else UITheme.TEXT_MEDIUM)
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bvb.add_child(name_l)

		var desc_l = Label.new()
		desc_l.text = tier_descs[i]
		desc_l.add_theme_font_override("font", _font)
		desc_l.add_theme_font_size_override("font_size", 10)
		desc_l.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
		desc_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bvb.add_child(desc_l)

		var tkey = tk
		tier_btn.pressed.connect(func():
			_sel_tier[0] = tkey
			_rebuild()
		)
		tier_grid.add_child(tier_btn)

	vbox.add_child(HSeparator.new())

	# ---- 赌注倍率 ----
	var multi_title = Label.new()
	multi_title.text = "赌注倍率"
	multi_title.add_theme_font_override("font", _font)
	multi_title.add_theme_font_size_override("font_size", 16)
	multi_title.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	multi_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(multi_title)

	var multi_row = HBoxContainer.new()
	multi_row.add_theme_constant_override("separation", 12)
	multi_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(multi_row)

	var multis = [1, 2, 3, 5]
	var multi_names = ["×1 稳扎稳打", "×2 小试身手", "×3 豪赌一场", "×5 梭哈！"]
	for mi in range(multis.size()):
		var m = multis[mi]
		var is_m_sel = (_sel_multi[0] == m)
		var m_btn = Button.new()
		m_btn.text = multi_names[mi]
		m_btn.custom_minimum_size = Vector2(130, 36)
		m_btn.add_theme_font_override("font", _font)
		m_btn.add_theme_font_size_override("font_size", 13)

		var ms = StyleBoxFlat.new()
		ms.set_corner_radius_all(6)
		ms.content_margin_left = 8
		ms.content_margin_right = 8
		ms.content_margin_top = 4
		ms.content_margin_bottom = 4
		if is_m_sel:
			ms.bg_color = Color(0.88, 0.82, 0.7)
			ms.border_color = Color(0.55, 0.35, 0.1)
			ms.set_border_width_all(2)
			m_btn.add_theme_color_override("font_color", UITheme.TEXT_DARK_INK)
		else:
			ms.bg_color = Color(0.96, 0.95, 0.93)
			ms.border_color = Color(0.75, 0.72, 0.68)
			ms.set_border_width_all(1)
			m_btn.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
		m_btn.add_theme_stylebox_override("normal", ms)
		var mh = ms.duplicate()
		mh.bg_color = Color(0.92, 0.88, 0.78) if is_m_sel else Color(0.94, 0.93, 0.9)
		m_btn.add_theme_stylebox_override("hover", mh)

		var mv = m
		m_btn.pressed.connect(func():
			_sel_multi[0] = mv
			_rebuild()
		)
		multi_row.add_child(m_btn)

	vbox.add_child(HSeparator.new())

	# ---- 赌局预览 ----
	var cur_tier = tiers.get(_sel_tier[0], tiers.get("tier1", {}))
	var multi = _sel_multi[0]
	var earn_per = cur_tier.get("capture_earn", 1) * multi
	var lose_per = cur_tier.get("capture_lose", 1) * multi
	var win_bonus = cur_tier.get("win_bonus", 0) * multi
	var lose_pen = cur_tier.get("lose_penalty", 0) * multi
	var bs_text = "%d路" % cur_tier.get("board_size", 9)

	var preview_lbl = Label.new()
	var preview_text = "赌局规则:\n"
	preview_text += "棋盘: %s    " % bs_text
	preview_text += "吃子赚: %d两/子    被吃赔: %d两/子\n" % [earn_per, lose_per]
	if win_bonus > 0:
		preview_text += "胜利奖金: +%d两    " % win_bonus
	if lose_pen > 0:
		preview_text += "落败罚金: -%d两" % lose_pen
	preview_lbl.text = preview_text
	preview_lbl.add_theme_font_override("font", _font)
	preview_lbl.add_theme_font_size_override("font_size", 14)
	preview_lbl.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	preview_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(preview_lbl)

	# ---- 按钮行 ----
	var btn_row = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 20)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(btn_row)

	var enter_btn = Button.new()
	enter_btn.text = "开赌！"
	enter_btn.custom_minimum_size = Vector2(150, 44)
	enter_btn.add_theme_font_override("font", _font)
	enter_btn.add_theme_font_size_override("font_size", 20)
	enter_btn.pressed.connect(func():
		confirmed.emit(_sel_tier[0], _sel_multi[0])
		queue_free()
	)
	btn_row.add_child(enter_btn)

	var cancel_btn = Button.new()
	cancel_btn.text = "算了"
	cancel_btn.custom_minimum_size = Vector2(100, 44)
	cancel_btn.add_theme_font_override("font", _font)
	cancel_btn.add_theme_font_size_override("font_size", 18)
	cancel_btn.pressed.connect(func():
		cancelled.emit()
		queue_free()
	)
	btn_row.add_child(cancel_btn)

	if close_x:
		_panel.move_child(close_x, -1)
