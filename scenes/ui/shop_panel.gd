# scenes/ui/shop_panel.gd
# 百宝阁（碎片商店 + 装备商店），独立 CanvasLayer 弹窗
extends CanvasLayer

const CardDataScript = preload("res://scripts/card_data.gd")
const ItemDataScript = preload("res://scripts/item_data.gd")
const UITheme = preload("res://scripts/ui_theme.gd")

signal closed
signal purchase_made

var _font = null
var _panel = null
var _tab = "frag_shop"
var _detail_popup = null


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
	_panel.name = "ShopPanel"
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
	title.text = "百宝阁    银两: %d" % GameManager.gold
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UITheme.TEXT_TITLE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	# Tab 按钮
	var tab_row = HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	tab_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(tab_row)

	var tabs = [
		{"key": "frag_shop", "label": "碎片商店"},
		{"key": "equip_shop", "label": "装备商店"},
	]
	for t in tabs:
		var tab_btn = Button.new()
		tab_btn.text = t["label"]
		tab_btn.custom_minimum_size = Vector2(120, 30)
		tab_btn.add_theme_font_override("font", _font)
		tab_btn.add_theme_font_size_override("font_size", 15)
		if _tab == t["key"]:
			var sel_s = StyleBoxFlat.new()
			sel_s.bg_color = Color(0.55, 0.4, 0.1, 0.2)
			sel_s.border_color = UITheme.CLR_PRICE
			sel_s.set_border_width_all(2)
			sel_s.content_margin_left = 10
			sel_s.content_margin_right = 10
			sel_s.content_margin_top = 4
			sel_s.content_margin_bottom = 4
			sel_s.set_corner_radius_all(4)
			tab_btn.add_theme_stylebox_override("normal", sel_s)
		var tk = t["key"]
		tab_btn.pressed.connect(func():
			_tab = tk
			_rebuild_content()
		)
		tab_row.add_child(tab_btn)

	var sep1 = HSeparator.new()
	vbox.add_child(sep1)

	if _tab == "frag_shop":
		_build_frag_shop_tab(vbox)
	elif _tab == "equip_shop":
		_build_equip_shop_tab(vbox)

	if close_x:
		_panel.move_child(close_x, -1)


# ============================================================
# 碎片商店
# ============================================================

func _build_frag_shop_tab(vbox):
	_detail_popup = null
	var shop_frags = CardDataScript.get_shop_fragments()
	var tiers = ["white", "green", "blue", "purple", "gold"]

	for tier in tiers:
		var tier_frags = []
		for sf in shop_frags:
			if sf["tier"] == tier:
				tier_frags.append(sf)
		if tier_frags.size() == 0:
			continue

		var tier_lbl = Label.new()
		tier_lbl.text = "— %s —" % CardDataScript.get_tier_name(tier)
		tier_lbl.add_theme_font_override("font", _font)
		tier_lbl.add_theme_font_size_override("font_size", 14)
		tier_lbl.add_theme_color_override("font_color", CardDataScript.get_tier_color(tier))
		tier_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(tier_lbl)

		var grid = GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		vbox.add_child(grid)

		for sf in tier_frags:
			var fid = sf["fragment_id"]
			var card = CardDataScript.get_card_by_fragment(fid)
			var icon = card["icon"] if card else "?"
			var name_text = card["name"] if card else fid
			var cur_amt = GameManager.fragments.get(fid, 0)
			var tc = CardDataScript.get_tier_color(tier)

			var tile = _make_shop_tile(icon, "%s碎片" % name_text, "%d/10" % cur_amt, "%d两" % sf["price"], tc)
			var buy_fid = fid
			var price = sf["price"]
			var card_ref = card
			tile.pressed.connect(func():
				_show_frag_detail(buy_fid, price, card_ref)
			)
			grid.add_child(tile)


func _show_frag_detail(frag_id, price, card):
	if _detail_popup:
		_detail_popup.queue_free()
		_detail_popup = null

	var d = _make_detail_popup()
	_detail_popup = d["overlay"]
	var vbox = d["vbox"]

	var tc = CardDataScript.get_tier_color(card["tier"]) if card else Color(0.5, 0.5, 0.5)
	var cur_amt = GameManager.fragments.get(frag_id, 0)

	var icon_lbl = Label.new()
	icon_lbl.text = card["icon"] if card else "?"
	icon_lbl.add_theme_font_override("font", _font)
	icon_lbl.add_theme_font_size_override("font_size", 40)
	icon_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(icon_lbl)

	var name_lbl = Label.new()
	name_lbl.text = "%s碎片" % card["name"] if card else frag_id
	name_lbl.add_theme_font_override("font", _font)
	name_lbl.add_theme_font_size_override("font_size", 18)
	name_lbl.add_theme_color_override("font_color", tc)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(name_lbl)

	if card:
		var desc = Label.new()
		desc.text = card["desc"]
		desc.add_theme_font_override("font", _font)
		desc.add_theme_font_size_override("font_size", 14)
		desc.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(desc)

	vbox.add_child(HSeparator.new())

	# 碎片进度
	var prog_row = HBoxContainer.new()
	prog_row.add_theme_constant_override("separation", 10)
	prog_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(prog_row)

	var prog_lbl = Label.new()
	prog_lbl.text = "碎片: %d/10" % cur_amt
	prog_lbl.add_theme_font_override("font", _font)
	prog_lbl.add_theme_font_size_override("font_size", 14)
	prog_lbl.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	prog_row.add_child(prog_lbl)
	prog_row.add_child(_make_progress_bar(cur_amt, 10, tc, 120, 12))

	# 数量选择 + 价格
	var qty = [1]
	var max_qty = maxi(1, GameManager.gold / price) if price > 0 else 1

	var qty_row = HBoxContainer.new()
	qty_row.add_theme_constant_override("separation", 8)
	qty_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(qty_row)

	var minus_btn = Button.new()
	minus_btn.text = "-"
	minus_btn.custom_minimum_size = Vector2(36, 32)
	minus_btn.add_theme_font_override("font", _font)
	minus_btn.add_theme_font_size_override("font_size", 18)
	qty_row.add_child(minus_btn)

	var qty_lbl = Label.new()
	qty_lbl.text = "1"
	qty_lbl.add_theme_font_override("font", _font)
	qty_lbl.add_theme_font_size_override("font_size", 16)
	qty_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	qty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	qty_lbl.custom_minimum_size = Vector2(40, 0)
	qty_row.add_child(qty_lbl)

	var plus_btn = Button.new()
	plus_btn.text = "+"
	plus_btn.custom_minimum_size = Vector2(36, 32)
	plus_btn.add_theme_font_override("font", _font)
	plus_btn.add_theme_font_size_override("font_size", 18)
	qty_row.add_child(plus_btn)

	var total_lbl = Label.new()
	total_lbl.text = "= %d两" % price
	total_lbl.add_theme_font_override("font", _font)
	total_lbl.add_theme_font_size_override("font_size", 15)
	total_lbl.add_theme_color_override("font_color", UITheme.CLR_PRICE)
	qty_row.add_child(total_lbl)

	# 持有
	var gold_lbl = Label.new()
	gold_lbl.text = "(持有: %d两)" % GameManager.gold
	gold_lbl.add_theme_font_override("font", _font)
	gold_lbl.add_theme_font_size_override("font_size", 13)
	gold_lbl.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
	gold_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(gold_lbl)

	# 按钮
	var btn_row = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(btn_row)

	var buy_btn = Button.new()
	buy_btn.text = "购买"
	buy_btn.custom_minimum_size = Vector2(100, 32)
	buy_btn.add_theme_font_override("font", _font)
	buy_btn.add_theme_font_size_override("font_size", 15)
	if GameManager.gold < price:
		buy_btn.disabled = true

	var _update_qty = func():
		qty_lbl.text = str(qty[0])
		total_lbl.text = "= %d两" % (price * qty[0])
		buy_btn.disabled = GameManager.gold < price * qty[0]
		minus_btn.disabled = qty[0] <= 1
		plus_btn.disabled = qty[0] >= max_qty

	minus_btn.disabled = true
	plus_btn.disabled = max_qty <= 1
	minus_btn.pressed.connect(func():
		qty[0] = maxi(1, qty[0] - 1)
		_update_qty.call()
	)
	plus_btn.pressed.connect(func():
		qty[0] = mini(max_qty, qty[0] + 1)
		_update_qty.call()
	)

	buy_btn.pressed.connect(func():
		GameManager.shop_buy_fragment(frag_id, price, qty[0])
		_detail_popup.queue_free()
		_detail_popup = null
		_rebuild_content()
		purchase_made.emit()
	)
	btn_row.add_child(buy_btn)

	var close_btn = Button.new()
	close_btn.text = "关闭"
	close_btn.custom_minimum_size = Vector2(80, 32)
	close_btn.add_theme_font_override("font", _font)
	close_btn.add_theme_font_size_override("font_size", 14)
	close_btn.pressed.connect(func():
		if _detail_popup:
			_detail_popup.queue_free()
			_detail_popup = null
	)
	btn_row.add_child(close_btn)


# ============================================================
# 装备商店
# ============================================================

func _build_equip_shop_tab(vbox):
	_detail_popup = null
	var rarity_prices = CardDataScript.get_shop_equipment()
	var all_items = ItemDataScript.get_all_items()

	var any_available = false
	var rarities = ["common", "fine", "rare", "legendary"]
	for rarity in rarities:
		if not rarity_prices.has(rarity):
			continue
		var price = rarity_prices[rarity]
		var rarity_items = []
		for item in all_items:
			if item["rarity"] == rarity and not GameManager.inventory.has(item["id"]):
				rarity_items.append(item)
		if rarity_items.size() == 0:
			continue

		any_available = true
		var rarity_name = ItemDataScript.get_rarity_name(rarity)
		var rc = ItemDataScript.get_rarity_color(rarity)

		var tier_lbl = Label.new()
		tier_lbl.text = "— %s —" % rarity_name
		tier_lbl.add_theme_font_override("font", _font)
		tier_lbl.add_theme_font_size_override("font_size", 14)
		tier_lbl.add_theme_color_override("font_color", rc)
		tier_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(tier_lbl)

		var grid = GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		vbox.add_child(grid)

		for item in rarity_items:
			var type_name = ItemDataScript.get_type_name(item["type"]) if item.has("type") else ""
			var tile = _make_shop_tile(item["icon"], item["name"], "+%d战力 %s" % [item["power_bonus"], type_name], "%d两" % price, rc)
			var iid = item["id"]
			var p = price
			var item_ref = item
			tile.pressed.connect(func():
				_show_equip_detail(item_ref, p)
			)
			grid.add_child(tile)

	if not any_available:
		var all_lbl = Label.new()
		all_lbl.text = "所有装备已购买"
		all_lbl.add_theme_font_override("font", _font)
		all_lbl.add_theme_font_size_override("font_size", 14)
		all_lbl.add_theme_color_override("font_color", UITheme.CLR_VICTORY)
		all_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(all_lbl)


func _show_equip_detail(item, price):
	if _detail_popup:
		_detail_popup.queue_free()
		_detail_popup = null

	var d = _make_detail_popup()
	_detail_popup = d["overlay"]
	var vbox = d["vbox"]

	var rc = ItemDataScript.get_rarity_color(item["rarity"])

	var icon_lbl = Label.new()
	icon_lbl.text = item["icon"]
	icon_lbl.add_theme_font_override("font", _font)
	icon_lbl.add_theme_font_size_override("font_size", 40)
	icon_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(icon_lbl)

	var name_lbl = Label.new()
	name_lbl.text = "%s [%s]" % [item["name"], ItemDataScript.get_rarity_name(item["rarity"])]
	name_lbl.add_theme_font_override("font", _font)
	name_lbl.add_theme_font_size_override("font_size", 18)
	name_lbl.add_theme_color_override("font_color", rc)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(name_lbl)

	var desc = Label.new()
	desc.text = item.get("desc", "")
	desc.add_theme_font_override("font", _font)
	desc.add_theme_font_size_override("font_size", 14)
	desc.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(desc)

	vbox.add_child(HSeparator.new())

	var info_lbl = Label.new()
	var type_name = ItemDataScript.get_type_name(item["type"]) if item.has("type") else ""
	info_lbl.text = "+%d战力  类型: %s" % [item["power_bonus"], type_name]
	info_lbl.add_theme_font_override("font", _font)
	info_lbl.add_theme_font_size_override("font_size", 14)
	info_lbl.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(info_lbl)

	var price_lbl = Label.new()
	price_lbl.text = "价格: %d两  (持有: %d两)" % [price, GameManager.gold]
	price_lbl.add_theme_font_override("font", _font)
	price_lbl.add_theme_font_size_override("font_size", 15)
	price_lbl.add_theme_color_override("font_color", UITheme.CLR_PRICE)
	price_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(price_lbl)

	var btn_row = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(btn_row)

	var buy_btn = Button.new()
	buy_btn.text = "购买"
	buy_btn.custom_minimum_size = Vector2(100, 32)
	buy_btn.add_theme_font_override("font", _font)
	buy_btn.add_theme_font_size_override("font_size", 15)
	if GameManager.gold < price:
		buy_btn.disabled = true
	var iid = item["id"]
	buy_btn.pressed.connect(func():
		GameManager.shop_buy_equipment(iid, price)
		_detail_popup.queue_free()
		_detail_popup = null
		_rebuild_content()
		purchase_made.emit()
	)
	btn_row.add_child(buy_btn)

	var close_btn = Button.new()
	close_btn.text = "关闭"
	close_btn.custom_minimum_size = Vector2(80, 32)
	close_btn.add_theme_font_override("font", _font)
	close_btn.add_theme_font_size_override("font_size", 14)
	close_btn.pressed.connect(func():
		if _detail_popup:
			_detail_popup.queue_free()
			_detail_popup = null
	)
	btn_row.add_child(close_btn)


# ============================================================
# 关闭
# ============================================================

func _close():
	closed.emit()
	queue_free()


# ============================================================
# 辅助函数
# ============================================================


func _make_shop_tile(icon, title_text, subtitle, price_text, border_color):
	var btn = Button.new()
	btn.custom_minimum_size = Vector2(155, 135)
	btn.clip_text = false
	btn.text = ""

	var bg_c = Color(border_color.r * 0.1 + 0.9, border_color.g * 0.1 + 0.9, border_color.b * 0.1 + 0.88)
	var style = StyleBoxFlat.new()
	style.bg_color = bg_c
	style.border_color = Color(border_color.r, border_color.g, border_color.b, 0.6)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	btn.add_theme_stylebox_override("normal", style)

	var hover = style.duplicate()
	hover.bg_color = hover.bg_color.darkened(0.06)
	hover.border_color = border_color
	btn.add_theme_stylebox_override("hover", hover)

	var vb = VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(vb)

	var icon_lbl = Label.new()
	icon_lbl.text = icon
	icon_lbl.add_theme_font_override("font", _font)
	icon_lbl.add_theme_font_size_override("font_size", 28)
	icon_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(icon_lbl)

	var name_lbl = Label.new()
	name_lbl.text = title_text
	name_lbl.add_theme_font_override("font", _font)
	name_lbl.add_theme_font_size_override("font_size", 12)
	name_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(name_lbl)

	var sub_lbl = Label.new()
	sub_lbl.text = subtitle
	sub_lbl.add_theme_font_override("font", _font)
	sub_lbl.add_theme_font_size_override("font_size", 11)
	sub_lbl.add_theme_color_override("font_color", border_color)
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(sub_lbl)

	var price_lbl = Label.new()
	price_lbl.text = price_text
	price_lbl.add_theme_font_override("font", _font)
	price_lbl.add_theme_font_size_override("font_size", 13)
	price_lbl.add_theme_color_override("font_color", UITheme.CLR_PRICE)
	price_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	price_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(price_lbl)

	return btn


func _make_detail_popup():
	var overlay = ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0, 0, 0, 0.2)
	_panel.add_child(overlay)

	var _ov = overlay
	overlay.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed:
			_ov.queue_free()
			if _detail_popup == _ov:
				_detail_popup = null
	)

	var popup = PanelContainer.new()
	var ps = StyleBoxFlat.new()
	ps.bg_color = Color(0.98, 0.98, 0.97)
	ps.border_color = UITheme.TEXT_MEDIUM
	ps.set_border_width_all(2)
	ps.set_corner_radius_all(8)
	ps.shadow_color = Color(0, 0, 0, 0.15)
	ps.shadow_size = 8
	ps.content_margin_left = 18
	ps.content_margin_right = 18
	ps.content_margin_top = 14
	ps.content_margin_bottom = 14
	popup.add_theme_stylebox_override("panel", ps)
	popup.custom_minimum_size = Vector2(420, 50)
	popup.set_anchors_preset(Control.PRESET_CENTER)
	popup.offset_left = -210
	popup.offset_top = -270
	popup.offset_right = 210
	popup.offset_bottom = 270
	overlay.add_child(popup)

	popup.mouse_filter = Control.MOUSE_FILTER_STOP

	var close_x = Button.new()
	close_x.text = "✕"
	close_x.add_theme_font_override("font", _font)
	close_x.add_theme_font_size_override("font_size", 16)
	close_x.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	close_x.add_theme_color_override("font_hover_color", UITheme.CLR_DEFEAT)
	close_x.add_theme_color_override("font_pressed_color", Color(0.5, 0.1, 0.1))
	var x_style = StyleBoxEmpty.new()
	close_x.add_theme_stylebox_override("normal", x_style)
	close_x.add_theme_stylebox_override("hover", x_style)
	close_x.add_theme_stylebox_override("pressed", x_style)
	close_x.add_theme_stylebox_override("focus", x_style)
	close_x.size = Vector2(28, 28)
	close_x.set_anchors_preset(Control.PRESET_CENTER)
	close_x.position = Vector2(210 - 32, -270 + 4)
	close_x.z_index = 10
	overlay.add_child(close_x)
	close_x.pressed.connect(func():
		_ov.queue_free()
		if _detail_popup == _ov:
			_detail_popup = null
	)

	var scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	popup.add_child(scroll)

	var vbox = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 4)
	scroll.add_child(vbox)

	return {"overlay": overlay, "popup": popup, "vbox": vbox}


func _make_progress_bar(current, maximum, fill_color, bar_width, bar_height):
	var container = PanelContainer.new()
	var track_style = StyleBoxFlat.new()
	track_style.bg_color = Color(0.76, 0.77, 0.75)
	track_style.set_corner_radius_all(3)
	track_style.content_margin_left = 0
	track_style.content_margin_right = 0
	track_style.content_margin_top = 0
	track_style.content_margin_bottom = 0
	container.add_theme_stylebox_override("panel", track_style)
	container.custom_minimum_size = Vector2(bar_width, bar_height)

	var ratio = clampf(float(current) / float(maximum), 0.0, 1.0) if maximum > 0 else 0.0
	var fill = ColorRect.new()
	fill.custom_minimum_size = Vector2(bar_width * ratio, bar_height)
	fill.color = fill_color
	container.add_child(fill)

	return container
