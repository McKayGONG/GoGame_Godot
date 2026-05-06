# scenes/ui/gacha_panel.gd
# 天机坊（抽卡面板：棋魂卡池 + 装备卡池），独立 CanvasLayer 弹窗
extends CanvasLayer

const CardDataScript = preload("res://scripts/card_data.gd")
const ItemDataScript = preload("res://scripts/item_data.gd")
const UITheme = preload("res://scripts/ui_theme.gd")

signal closed
signal purchase_made

var _font = null
var _panel = null
var _tab = 0  # 0=棋魂卡池, 1=装备卡池
var _results = []

func _ready():
	layer = 20
	_font = ThemeDB.fallback_font
	_build_ui()


func _build_ui():
	var overlay = ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = UITheme.BG_OVERLAY
	add_child(overlay)

	_panel = Panel.new()
	_panel.name = "GachaPanel"
	var style = StyleBoxFlat.new()
	style.bg_color = UITheme.BG_XUAN
	style.border_color = UITheme.TEXT_HINT
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	_panel.add_theme_stylebox_override("panel", style)
	_panel.custom_minimum_size = Vector2(700, 550)
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -350
	_panel.offset_top = -275
	_panel.offset_right = 350
	_panel.offset_bottom = 275
	overlay.add_child(_panel)

	var close_btn = UITheme.make_close_button(_close)
	close_btn.name = "CloseX"
	close_btn.position = Vector2(_panel.custom_minimum_size.x - 48, 4)
	_panel.add_child(close_btn)
	_panel.move_child(close_btn, -1)
	_rebuild_content()


func _rebuild_content():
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
	vbox.add_theme_constant_override("separation", 5)
	scroll.add_child(vbox)

	# 标题 + 银两
	var title = Label.new()
	title.text = "天机坊    银两: %d" % GameManager.gold
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UITheme.CLR_SPIRIT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	# 卡池切换 tab
	var tab_names = ["棋魂卡池", "装备卡池"]
	var tab_row = HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 0)
	tab_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(tab_row)
	for ti in range(tab_names.size()):
		var tab_btn = Button.new()
		tab_btn.text = tab_names[ti]
		tab_btn.add_theme_font_override("font", _font)
		tab_btn.add_theme_font_size_override("font_size", 15)
		tab_btn.custom_minimum_size = Vector2(140, 34)
		var tbs = StyleBoxFlat.new()
		tbs.set_corner_radius_all(0)
		tbs.content_margin_left = 12
		tbs.content_margin_right = 12
		tbs.content_margin_top = 4
		tbs.content_margin_bottom = 4
		if ti == _tab:
			tbs.bg_color = UITheme.BG_SECTION
			tbs.border_color = Color(0.55, 0.2, 0.7, 0.6)
			tbs.border_width_bottom = 3
			tab_btn.add_theme_color_override("font_color", UITheme.CLR_SPIRIT)
		else:
			tbs.bg_color = UITheme.BG_XUAN
			tbs.border_color = Color(0.75, 0.72, 0.68)
			tbs.border_width_bottom = 1
			tab_btn.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
		tab_btn.add_theme_stylebox_override("normal", tbs)
		tab_btn.add_theme_stylebox_override("pressed", tbs)
		var idx = ti
		tab_btn.pressed.connect(func():
			_tab = idx
			_results = []
			_rebuild_content()
		)
		tab_row.add_child(tab_btn)

	var sep1 = HSeparator.new()
	vbox.add_child(sep1)

	_build_gacha_tab(vbox)

	if close_x:
		_panel.move_child(close_x, -1)


# ============================================================
# 抽卡内容
# ============================================================

func _build_gacha_tab(vbox):
	var pool_type = "card" if _tab == 0 else "equip"
	var is_card_pool = _tab == 0

	# 抽卡按钮区 — 卡片式
	var draw_row = HBoxContainer.new()
	draw_row.add_theme_constant_override("separation", 30)
	draw_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(draw_row)

	# 单抽卡片
	var single_btn = Button.new()
	single_btn.custom_minimum_size = Vector2(160, 110)
	single_btn.text = ""
	var s_style = StyleBoxFlat.new()
	if is_card_pool:
		s_style.bg_color = UITheme.BG_RARITY_PURPLE
		s_style.border_color = Color(0.55, 0.2, 0.7, 0.6)
	else:
		s_style.bg_color = UITheme.BG_RARITY_GREEN
		s_style.border_color = Color(0.3, 0.5, 0.2, 0.6)
	s_style.set_border_width_all(2)
	s_style.set_corner_radius_all(8)
	s_style.content_margin_left = 8
	s_style.content_margin_right = 8
	s_style.content_margin_top = 8
	s_style.content_margin_bottom = 8
	single_btn.add_theme_stylebox_override("normal", s_style)
	var s_hover = s_style.duplicate()
	if is_card_pool:
		s_hover.bg_color = Color(0.9, 0.86, 0.94)
		s_hover.border_color = UITheme.CLR_SPIRIT
	else:
		s_hover.bg_color = Color(0.88, 0.92, 0.86)
		s_hover.border_color = Color(0.3, 0.5, 0.2)
	s_hover.set_border_width_all(3)
	single_btn.add_theme_stylebox_override("hover", s_hover)
	if GameManager.gold < 100:
		single_btn.disabled = true

	var s_vb = VBoxContainer.new()
	s_vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s_vb.add_theme_constant_override("separation", 2)
	s_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	single_btn.add_child(s_vb)

	var s_icon = Label.new()
	s_icon.text = "🎴" if is_card_pool else "⚔️"
	s_icon.add_theme_font_override("font", _font)
	s_icon.add_theme_font_size_override("font_size", 30)
	s_icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s_vb.add_child(s_icon)
	var s_title = Label.new()
	s_title.text = "单抽"
	s_title.add_theme_font_override("font", _font)
	s_title.add_theme_font_size_override("font_size", 16)
	s_title.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	s_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s_vb.add_child(s_title)
	var s_price = Label.new()
	s_price.text = "100两"
	s_price.add_theme_font_override("font", _font)
	s_price.add_theme_font_size_override("font_size", 13)
	s_price.add_theme_color_override("font_color", UITheme.CLR_PRICE)
	s_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s_price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s_vb.add_child(s_price)

	var pt = pool_type
	single_btn.pressed.connect(func():
		var result = GameManager.do_gacha_single(pt)
		if result != null:
			_results = [result]
			_rebuild_content()
			purchase_made.emit()
	)
	draw_row.add_child(single_btn)

	# 十连卡片
	var ten_btn = Button.new()
	ten_btn.custom_minimum_size = Vector2(160, 110)
	ten_btn.text = ""
	var t_style = s_style.duplicate()
	ten_btn.add_theme_stylebox_override("normal", t_style)
	var t_hover = s_hover.duplicate()
	ten_btn.add_theme_stylebox_override("hover", t_hover)
	if GameManager.gold < 900:
		ten_btn.disabled = true

	var t_vb = VBoxContainer.new()
	t_vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t_vb.add_theme_constant_override("separation", 2)
	t_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ten_btn.add_child(t_vb)

	var t_icon = Label.new()
	t_icon.text = ("🎴 ×10" if is_card_pool else "⚔️ ×10")
	t_icon.add_theme_font_override("font", _font)
	t_icon.add_theme_font_size_override("font_size", 30)
	t_icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t_vb.add_child(t_icon)
	var t_title = Label.new()
	t_title.text = "十连抽"
	t_title.add_theme_font_override("font", _font)
	t_title.add_theme_font_size_override("font_size", 16)
	t_title.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	t_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t_vb.add_child(t_title)
	var t_price = Label.new()
	t_price.text = "900两 (省100)"
	t_price.add_theme_font_override("font", _font)
	t_price.add_theme_font_size_override("font_size", 13)
	t_price.add_theme_color_override("font_color", UITheme.CLR_PRICE)
	t_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t_price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t_vb.add_child(t_price)

	ten_btn.pressed.connect(func():
		var results = GameManager.do_gacha_ten(pt)
		if results != null:
			_results = results
			_rebuild_content()
			purchase_made.emit()
	)
	draw_row.add_child(ten_btn)

	# 概率说明
	var prob_lbl = Label.new()
	if is_card_pool:
		prob_lbl.text = "碎片~95% (白35>绿30>蓝20>紫10>金3)  整卡~5%"
	else:
		prob_lbl.text = "装备~80% (普通>精良>稀有)  铁块~20%"
	prob_lbl.add_theme_font_override("font", _font)
	prob_lbl.add_theme_font_size_override("font_size", 12)
	prob_lbl.add_theme_color_override("font_color", UITheme.TEXT_HINT)
	prob_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(prob_lbl)

	# 抽卡结果 — 卡片式展示
	if _results.size() > 0:
		vbox.add_child(HSeparator.new())

		var res_title = Label.new()
		res_title.text = "抽卡结果"
		res_title.add_theme_font_override("font", _font)
		res_title.add_theme_font_size_override("font_size", 16)
		res_title.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
		res_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(res_title)

		var is_single = _results.size() == 1
		var res_grid = GridContainer.new()
		res_grid.columns = 1 if is_single else 5
		res_grid.add_theme_constant_override("h_separation", 8)
		res_grid.add_theme_constant_override("v_separation", 8)
		vbox.add_child(res_grid)

		var tiles = []
		for i in range(_results.size()):
			var r = _results[i]
			var tile = _make_result_tile(r, is_single)
			res_grid.add_child(tile)
			tiles.append(tile)
			tile.modulate.a = 0

		# Tween 翻牌动画
		for i in range(tiles.size()):
			var tile = tiles[i]
			var tw = create_tween()
			tw.tween_interval(i * 0.12)
			tw.tween_property(tile, "modulate:a", 1.0, 0.25).set_ease(Tween.EASE_OUT)


# ============================================================
# 结果瓷砖
# ============================================================

func _make_result_tile(r, is_large):
	var card = null
	var item_data = null
	var tier = r.get("tier", "white")
	var is_equipment = r["type"] == "equipment"
	var is_iron = r["type"] == "iron"

	if r["type"] == "card":
		card = CardDataScript.get_card(r["id"])
	elif is_equipment:
		item_data = ItemDataScript.get_item(r["id"])
	elif not is_iron:
		card = CardDataScript.get_card_by_fragment(r["id"])

	var tc = UITheme.TEXT_HINT
	if is_iron:
		tc = UITheme.TEXT_HINT
	elif is_equipment and item_data:
		tc = ItemDataScript.get_rarity_color(item_data["rarity"])
	else:
		tc = CardDataScript.get_tier_color(tier)

	var w = 170 if is_large else 125
	var h = 200 if is_large else 155
	var icon_size = 40 if is_large else 28
	var name_size = 14 if is_large else 11
	var info_size = 13 if is_large else 10

	var container = PanelContainer.new()
	var style = StyleBoxFlat.new()
	if is_iron:
		style.bg_color = UITheme.BG_SECTION
	elif is_equipment and item_data:
		style.bg_color = Color(tc.r * 0.1 + 0.88, tc.g * 0.1 + 0.88, tc.b * 0.1 + 0.87)
	else:
		style.bg_color = UITheme.get_rarity_bg_color(tier)
	style.border_color = tc
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	container.add_theme_stylebox_override("panel", style)
	container.custom_minimum_size = Vector2(w, h)

	var vb = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	container.add_child(vb)

	# 稀有度色条
	var strip = ColorRect.new()
	strip.custom_minimum_size = Vector2(0, 14)
	strip.color = Color(tc.r, tc.g, tc.b, 0.25)
	vb.add_child(strip)
	var tier_lbl = Label.new()
	if is_iron:
		tier_lbl.text = "素材"
	elif is_equipment and item_data:
		tier_lbl.text = ItemDataScript.get_rarity_name(item_data["rarity"])
	else:
		tier_lbl.text = CardDataScript.get_tier_name(tier)
	tier_lbl.add_theme_font_override("font", _font)
	tier_lbl.add_theme_font_size_override("font_size", 9)
	tier_lbl.add_theme_color_override("font_color", tc)
	tier_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tier_lbl.size = Vector2(w - 12, 14)
	strip.add_child(tier_lbl)

	# 图标
	var icon_lbl = Label.new()
	if is_iron:
		icon_lbl.text = "🔩"
	elif is_equipment and item_data:
		icon_lbl.text = item_data["icon"]
	else:
		icon_lbl.text = card["icon"] if card else "?"
	icon_lbl.add_theme_font_override("font", _font)
	icon_lbl.add_theme_font_size_override("font_size", icon_size)
	icon_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(icon_lbl)

	# 名字
	var name_lbl = Label.new()
	if is_iron:
		name_lbl.text = "铁块"
	elif is_equipment and item_data:
		name_lbl.text = item_data["name"]
	else:
		name_lbl.text = card["name"] if card else "?"
	name_lbl.add_theme_font_override("font", _font)
	name_lbl.add_theme_font_size_override("font_size", name_size)
	name_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(name_lbl)

	# 类型信息
	var type_lbl = Label.new()
	if is_iron:
		type_lbl.text = "+%d🔩" % r.get("amount", 10)
		if r.get("from_duplicate", false):
			type_lbl.text += " (重复)"
		type_lbl.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
	elif is_equipment:
		type_lbl.text = "★ 装备!"
		type_lbl.add_theme_color_override("font_color", Color(0.2, 0.5, 0.3))
	elif r["type"] == "card":
		type_lbl.text = "★ 整卡!"
		type_lbl.add_theme_color_override("font_color", UITheme.CLR_ERROR)
	elif r["type"] == "fragment_convert":
		type_lbl.text = "碎片 x%d (重复)" % r.get("amount", 3)
		type_lbl.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
	else:
		type_lbl.text = "碎片 +1"
		type_lbl.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	type_lbl.add_theme_font_override("font", _font)
	type_lbl.add_theme_font_size_override("font_size", info_size)
	type_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(type_lbl)

	return container


# ============================================================
# 关闭
# ============================================================

func _close():
	closed.emit()
	queue_free()
