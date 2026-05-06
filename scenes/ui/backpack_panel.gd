# scenes/ui/backpack_panel.gd
# 背包装备面板，独立 CanvasLayer 弹窗
extends CanvasLayer

const CardDataScript = preload("res://scripts/card_data.gd")
const ItemDataScript = preload("res://scripts/item_data.gd")
const UITheme = preload("res://scripts/ui_theme.gd")

signal closed
signal equipment_changed

var _font = null
var _overlay = null
var _panel = null
var _selected_item_id = ""
var _bp_equip_popup = null
var _backpack_frag_popup = null
var _bp_tooltip = null
var _bp_tooltip_timer = null


func _ready():
	layer = 20
	_font = ThemeDB.fallback_font
	_build_ui()


func _build_ui():
	_overlay = ColorRect.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.color = UITheme.BG_OVERLAY
	add_child(_overlay)

	_panel = Panel.new()
	_panel.name = "BackpackPanel"
	var panel_style = StyleBoxFlat.new()
	panel_style.bg_color = UITheme.BG_XUAN
	panel_style.border_color = UITheme.TEXT_HINT
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(6)
	panel_style.content_margin_left = 16
	panel_style.content_margin_right = 16
	panel_style.content_margin_top = 12
	panel_style.content_margin_bottom = 12
	_panel.add_theme_stylebox_override("panel", panel_style)
	_panel.custom_minimum_size = Vector2(700, 520)
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -350
	_panel.offset_top = -260
	_panel.offset_right = 350
	_panel.offset_bottom = 260
	_overlay.add_child(_panel)

	var close_btn = UITheme.make_close_button(_close)
	close_btn.name = "CloseX"
	close_btn.position = Vector2(_panel.custom_minimum_size.x - 48, 4)
	_panel.add_child(close_btn)
	_panel.move_child(close_btn, -1)

	_selected_item_id = ""
	_rebuild_backpack_content(_panel)


func _rebuild_backpack_content(panel):
	var close_x = null
	for ch in panel.get_children():
		if ch.name == "CloseX":
			close_x = ch
			continue
		ch.queue_free()

	var scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_child(scroll)

	var vbox = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(vbox)

	# 标题
	var equip_power = GameManager.get_equipment_power()
	var title = Label.new()
	if equip_power > 0:
		title.text = "背包 (装备: +%d战力 | 🔩%d)" % [equip_power, GameManager.iron]
	else:
		title.text = "背包 (🔩%d)" % GameManager.iron
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", UITheme.TEXT_TITLE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	# ---- 物品栏 (方格图标网格) ----
	var inv_title = Label.new()
	inv_title.text = "物品栏 (%d件)" % GameManager.inventory.size()
	inv_title.add_theme_font_override("font", _font)
	inv_title.add_theme_font_size_override("font_size", 16)
	inv_title.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	vbox.add_child(inv_title)

	if GameManager.inventory.size() == 0:
		var empty_inv = Label.new()
		empty_inv.text = "还没有获得任何装备，去棋力塔闯关吧！"
		empty_inv.add_theme_font_override("font", _font)
		empty_inv.add_theme_font_size_override("font_size", 14)
		empty_inv.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
		empty_inv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(empty_inv)
	else:
		var grid = GridContainer.new()
		grid.columns = 10
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		vbox.add_child(grid)

		var rarity_order = {"legendary": 0, "rare": 1, "fine": 2, "common": 3}
		var sorted_inv = GameManager.inventory.duplicate()
		sorted_inv.sort_custom(func(a, b):
			var ia = ItemDataScript.get_item(a)
			var ib = ItemDataScript.get_item(b)
			var ra = rarity_order.get(ia["rarity"], 9) if ia else 9
			var rb = rarity_order.get(ib["rarity"], 9) if ib else 9
			return ra < rb
		)
		for item_id in sorted_inv:
			var item = ItemDataScript.get_item(item_id)
			if not item:
				continue
			var tile = Control.new()
			tile.custom_minimum_size = Vector2(56, 56)
			grid.add_child(tile)

			var item_btn = Button.new()
			item_btn.text = ""
			item_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

			# 圆角方格样式 (稀有度底色+边框)
			var rc = ItemDataScript.get_rarity_color(item["rarity"])
			var equipped_cid = GameManager.get_item_equipped_card(item_id)
			var is_sel = item_id == _selected_item_id
			var ts = StyleBoxFlat.new()
			if is_sel:
				ts.bg_color = Color(0.8, 0.6, 0.1, 0.25)
				ts.border_color = Color(0.8, 0.6, 0.1)
				ts.set_border_width_all(3)
			elif equipped_cid != "":
				ts.bg_color = Color(rc.r, rc.g, rc.b, 0.15)
				ts.border_color = rc
				ts.set_border_width_all(2)
			else:
				ts.bg_color = Color(0.92, 0.91, 0.89)
				ts.border_color = Color(rc.r, rc.g, rc.b, 0.5)
				ts.set_border_width_all(1)
			ts.set_corner_radius_all(6)
			item_btn.add_theme_stylebox_override("normal", ts)
			var ts_h = ts.duplicate()
			ts_h.bg_color = ts_h.bg_color.darkened(0.08)
			ts_h.border_color = rc
			ts_h.set_border_width_all(2)
			item_btn.add_theme_stylebox_override("hover", ts_h)

			# 图标 + 短名 (纵向排列)
			var inner_vb = VBoxContainer.new()
			inner_vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			inner_vb.add_theme_constant_override("separation", -2)
			inner_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			item_btn.add_child(inner_vb)

			var icon_lbl = Label.new()
			icon_lbl.text = item["icon"]
			icon_lbl.add_theme_font_override("font", _font)
			icon_lbl.add_theme_font_size_override("font_size", 20)
			icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			icon_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			inner_vb.add_child(icon_lbl)

			var name_short = Label.new()
			name_short.text = item["name"].substr(0, 3)
			name_short.add_theme_font_override("font", _font)
			name_short.add_theme_font_size_override("font_size", 8)
			name_short.add_theme_color_override("font_color", Color(0.35, 0.32, 0.26))
			name_short.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			name_short.mouse_filter = Control.MOUSE_FILTER_IGNORE
			inner_vb.add_child(name_short)

			# 已装备标记 (右下角小卡牌图标)
			if equipped_cid != "":
				var eq_card = CardDataScript.get_card(equipped_cid)
				if eq_card:
					var card_mark = Label.new()
					card_mark.text = eq_card["icon"]
					card_mark.add_theme_font_override("font", _font)
					card_mark.add_theme_font_size_override("font_size", 10)
					card_mark.position = Vector2(40, 40)
					card_mark.z_index = 2
					card_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
					item_btn.add_child(card_mark)

			# 等级标记 (左上角)
			var elv = GameManager.get_equipment_level(item_id)
			if elv > 1:
				var lv_mark = Label.new()
				lv_mark.text = "%d" % elv
				lv_mark.add_theme_font_override("font", _font)
				lv_mark.add_theme_font_size_override("font_size", 9)
				lv_mark.add_theme_color_override("font_color", Color(0.9, 0.7, 0.1))
				lv_mark.position = Vector2(2, 0)
				lv_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
				item_btn.add_child(lv_mark)

			# 点击 → 弹出详情
			var iid = item_id
			item_btn.pressed.connect(func():
				_bp_hide_tooltip()
				_selected_item_id = iid
				_show_equip_detail_popup(panel, iid)
			)

			# 悬停提示 (延迟0.35秒)
			var iid2 = item_id
			item_btn.mouse_entered.connect(func():
				_bp_start_tooltip(iid2, item_btn)
			)
			item_btn.mouse_exited.connect(func():
				_bp_hide_tooltip()
			)

			tile.add_child(item_btn)

	# 确保✕按钮在最上层
	if close_x:
		panel.move_child(close_x, -1)


func _show_equip_detail_popup(panel, item_id):
	if _bp_equip_popup:
		_bp_equip_popup.queue_free()
		_bp_equip_popup = null

	var sel_item = ItemDataScript.get_item(item_id)
	if not sel_item:
		return

	var d = _make_detail_popup(_overlay)
	_bp_equip_popup = d["overlay"]
	var vbox = d["vbox"]

	var rc = ItemDataScript.get_rarity_color(sel_item["rarity"])

	# 名称行
	var rarity_name = ItemDataScript.get_rarity_name(sel_item["rarity"])
	var name_lbl = Label.new()
	name_lbl.text = "%s %s [%s] +%d战力" % [sel_item["icon"], sel_item["name"], rarity_name, sel_item["power_bonus"]]
	name_lbl.add_theme_font_override("font", _font)
	name_lbl.add_theme_font_size_override("font_size", 18)
	name_lbl.add_theme_color_override("font_color", rc)
	vbox.add_child(name_lbl)

	# 描述
	var desc_lbl = Label.new()
	desc_lbl.text = sel_item["desc"]
	desc_lbl.add_theme_font_override("font", _font)
	desc_lbl.add_theme_font_size_override("font_size", 14)
	desc_lbl.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	vbox.add_child(desc_lbl)

	# 来源
	var tower_names = {
		"tsumego_beginner": "死活·入门",
		"tsumego_intermediate": "死活·进阶",
		"tsumego_advanced": "死活·高段",
		"tesuji": "手筋",
		"tesuji_encyclopedia": "手筋百科",
	}
	var tower_disp = tower_names.get(sel_item["source_tower"], sel_item["source_tower"])
	var src_lbl = Label.new()
	src_lbl.text = "来源: %s 第%d层" % [tower_disp, sel_item["source_floor"]]
	src_lbl.add_theme_font_override("font", _font)
	src_lbl.add_theme_font_size_override("font_size", 13)
	src_lbl.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
	vbox.add_child(src_lbl)

	# 装备状态
	var eq_card_id = GameManager.get_item_equipped_card(item_id)
	if eq_card_id != "":
		var eq_card = CardDataScript.get_card(eq_card_id)
		var eq_lbl = Label.new()
		eq_lbl.text = "已装备于: %s %s" % [eq_card["icon"] if eq_card else "", eq_card["name"] if eq_card else eq_card_id]
		eq_lbl.add_theme_font_override("font", _font)
		eq_lbl.add_theme_font_size_override("font_size", 13)
		eq_lbl.add_theme_color_override("font_color", UITheme.CLR_MODE)
		vbox.add_child(eq_lbl)
	else:
		var free_lbl = Label.new()
		free_lbl.text = "未装备 (在棋魂卡详情中装备)"
		free_lbl.add_theme_font_override("font", _font)
		free_lbl.add_theme_font_size_override("font_size", 13)
		free_lbl.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
		vbox.add_child(free_lbl)

	# 装备等级 + 属性加成
	var elv = GameManager.get_equipment_level(item_id)
	var elv_lbl = Label.new()
	elv_lbl.text = "等级: Lv%d / %d" % [elv, ItemDataScript.MAX_EQUIP_LEVEL]
	elv_lbl.add_theme_font_override("font", _font)
	elv_lbl.add_theme_font_size_override("font_size", 13)
	elv_lbl.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	vbox.add_child(elv_lbl)

	var attr_bonuses = ItemDataScript.get_equipment_attr_bonus(sel_item, elv)
	var bonus_parts = []
	for bkey in attr_bonuses:
		bonus_parts.append("%s+%d" % [CardDataScript.get_attr_name(bkey), attr_bonuses[bkey]])
	var bonus_lbl = Label.new()
	bonus_lbl.text = "属性: %s" % ", ".join(bonus_parts)
	bonus_lbl.add_theme_font_override("font", _font)
	bonus_lbl.add_theme_font_size_override("font_size", 13)
	bonus_lbl.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	vbox.add_child(bonus_lbl)

	# 升级 / 分解按钮
	var btn_row = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	vbox.add_child(btn_row)

	var up_cost = ItemDataScript.get_equip_upgrade_cost(elv)
	if up_cost > 0:
		var up_btn = Button.new()
		up_btn.text = "升级 (%d🔩)" % up_cost
		up_btn.custom_minimum_size = Vector2(130, 30)
		up_btn.add_theme_font_override("font", _font)
		up_btn.add_theme_font_size_override("font_size", 13)
		if GameManager.iron < up_cost:
			up_btn.disabled = true
		up_btn.pressed.connect(func():
			GameManager.upgrade_equipment(item_id)
			_bp_equip_popup.queue_free()
			_bp_equip_popup = null
			_rebuild_backpack_content(panel)
			_show_equip_detail_popup(panel, item_id)
		)
		btn_row.add_child(up_btn)
	else:
		var max_lbl = Label.new()
		max_lbl.text = "已满级"
		max_lbl.add_theme_font_override("font", _font)
		max_lbl.add_theme_font_size_override("font_size", 13)
		max_lbl.add_theme_color_override("font_color", Color(0.8, 0.6, 0.1))
		btn_row.add_child(max_lbl)

	var dis_iron = ItemDataScript.get_disassemble_iron(sel_item["rarity"], elv)
	var dis_btn = Button.new()
	dis_btn.text = "分解 (→%d🔩)" % dis_iron
	dis_btn.custom_minimum_size = Vector2(140, 30)
	dis_btn.add_theme_font_override("font", _font)
	dis_btn.add_theme_font_size_override("font_size", 13)
	dis_btn.pressed.connect(func():
		GameManager.disassemble_equipment(item_id)
		_selected_item_id = ""
		_bp_equip_popup.queue_free()
		_bp_equip_popup = null
		_rebuild_backpack_content(panel)
	)
	btn_row.add_child(dis_btn)


func _show_frag_detail_popup(panel, frag_id):
	if _backpack_frag_popup:
		_backpack_frag_popup.queue_free()
		_backpack_frag_popup = null

	var card = CardDataScript.get_card_by_fragment(frag_id)
	if not card:
		return
	var tc = CardDataScript.get_tier_color(card["tier"])
	var bg = UITheme.get_rarity_bg_color(card["tier"])
	var owned = GameManager.owned_cards.has(card["id"])
	var frag_amt = GameManager.fragments.get(frag_id, 0)
	var required = CardDataScript.FRAGMENTS_REQUIRED

	var popup = _make_detail_popup(panel)
	_backpack_frag_popup = popup["overlay"]
	var vbox = popup["vbox"]

	# 上半: 图标 + 信息
	var top = HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	vbox.add_child(top)

	# 左侧大卡预览
	var card_preview = PanelContainer.new()
	card_preview.custom_minimum_size = Vector2(100, 130)
	var cp_style = StyleBoxFlat.new()
	cp_style.bg_color = bg
	cp_style.border_color = tc
	cp_style.set_border_width_all(2)
	cp_style.set_corner_radius_all(5)
	cp_style.set_content_margin_all(8)
	card_preview.add_theme_stylebox_override("panel", cp_style)
	top.add_child(card_preview)

	var cp_vb = VBoxContainer.new()
	cp_vb.add_theme_constant_override("separation", 4)
	card_preview.add_child(cp_vb)

	var cp_icon = Label.new()
	cp_icon.text = card["icon"]
	cp_icon.add_theme_font_override("font", _font)
	cp_icon.add_theme_font_size_override("font_size", 44)
	cp_icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cp_vb.add_child(cp_icon)

	var cp_name = Label.new()
	cp_name.text = card["name"]
	cp_name.add_theme_font_override("font", _font)
	cp_name.add_theme_font_size_override("font_size", 13)
	cp_name.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	cp_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cp_vb.add_child(cp_name)

	var tier_name = CardDataScript.get_tier_name(card["tier"])
	var cp_tier = Label.new()
	cp_tier.text = "[%s]" % tier_name
	cp_tier.add_theme_font_override("font", _font)
	cp_tier.add_theme_font_size_override("font_size", 11)
	cp_tier.add_theme_color_override("font_color", tc)
	cp_tier.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cp_vb.add_child(cp_tier)

	# 右侧信息
	var info_vb = VBoxContainer.new()
	info_vb.add_theme_constant_override("separation", 4)
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(info_vb)

	var title_lbl = Label.new()
	title_lbl.text = "%s [%s]" % [card["name"], tier_name]
	title_lbl.add_theme_font_override("font", _font)
	title_lbl.add_theme_font_size_override("font_size", 18)
	title_lbl.add_theme_color_override("font_color", tc)
	info_vb.add_child(title_lbl)

	var desc_lbl = Label.new()
	desc_lbl.text = card["desc"]
	desc_lbl.add_theme_font_override("font", _font)
	desc_lbl.add_theme_font_size_override("font_size", 14)
	desc_lbl.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	info_vb.add_child(desc_lbl)

	var profile_lbl = Label.new()
	profile_lbl.text = "棋力: %s" % card["profile"]
	profile_lbl.add_theme_font_override("font", _font)
	profile_lbl.add_theme_font_size_override("font_size", 13)
	profile_lbl.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	info_vb.add_child(profile_lbl)

	var power_lbl = Label.new()
	if owned:
		var clv = GameManager.get_card_level(card["id"])
		var total = CardDataScript.get_level_power_bonus(card, clv)
		power_lbl.text = "战力: +%d (Lv%d)" % [total, clv]
	else:
		power_lbl.text = "战力: +%d (未拥有)" % card["power_bonus"]
	power_lbl.add_theme_font_override("font", _font)
	power_lbl.add_theme_font_size_override("font_size", 13)
	power_lbl.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	info_vb.add_child(power_lbl)

	# 分隔
	vbox.add_child(HSeparator.new())

	# 碎片进度
	var frag_row = HBoxContainer.new()
	frag_row.add_theme_constant_override("separation", 10)
	vbox.add_child(frag_row)

	var frag_lbl = Label.new()
	if owned:
		var clv = GameManager.get_card_level(card["id"])
		if clv >= CardDataScript.MAX_CARD_LEVEL:
			frag_lbl.text = "满级 Lv%d  碎片: %d" % [clv, frag_amt]
		else:
			var up_cost = CardDataScript.get_upgrade_cost(clv)
			frag_lbl.text = "Lv%d  碎片: %d/%d" % [clv, frag_amt, up_cost]
	else:
		frag_lbl.text = "碎片: %d/%d" % [frag_amt, required]
	frag_lbl.add_theme_font_override("font", _font)
	frag_lbl.add_theme_font_size_override("font_size", 14)
	frag_lbl.add_theme_color_override("font_color", tc)
	frag_row.add_child(frag_lbl)

	if owned and GameManager.get_card_level(card["id"]) < CardDataScript.MAX_CARD_LEVEL:
		var clv = GameManager.get_card_level(card["id"])
		var up_cost = CardDataScript.get_upgrade_cost(clv)
		frag_row.add_child(_make_progress_bar(frag_amt, up_cost, tc, 120, 12))
	elif not owned:
		frag_row.add_child(_make_progress_bar(frag_amt, required, tc, 120, 12))

	# 精魄进度条 (仅已拥有且未满级的卡)
	if owned:
		var _clv = GameManager.get_card_level(card["id"])
		if _clv < CardDataScript.MAX_CARD_LEVEL:
			var sp_cost = CardDataScript.get_spirit_cost(_clv)
			var spirit_row = HBoxContainer.new()
			spirit_row.add_theme_constant_override("separation", 6)
			vbox.add_child(spirit_row)
			var sp_lbl = Label.new()
			sp_lbl.text = "精魄:"
			sp_lbl.add_theme_font_override("font", _font)
			sp_lbl.add_theme_font_size_override("font_size", 13)
			sp_lbl.add_theme_color_override("font_color", UITheme.CLR_SPIRIT)
			spirit_row.add_child(sp_lbl)
			spirit_row.add_child(_make_spirit_bar(GameManager.spirit_essence, sp_cost, 120, 12))
			var sp_num = Label.new()
			sp_num.text = "%d/%d" % [GameManager.spirit_essence, sp_cost]
			sp_num.add_theme_font_override("font", _font)
			sp_num.add_theme_font_size_override("font_size", 12)
			sp_num.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
			spirit_row.add_child(sp_num)

	# 操作按钮
	var btn_row = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	vbox.add_child(btn_row)

	if owned:
		# 升级
		var clv = GameManager.get_card_level(card["id"])
		if clv < CardDataScript.MAX_CARD_LEVEL:
			var up_cost = CardDataScript.get_upgrade_cost(clv)
			var sp_cost = CardDataScript.get_spirit_cost(clv)
			var up_btn = Button.new()
			up_btn.text = "升级 Lv%d→%d (%d碎片+%d精魄)" % [clv, clv + 1, up_cost, sp_cost]
			up_btn.custom_minimum_size = Vector2(220, 32)
			up_btn.add_theme_font_override("font", _font)
			up_btn.add_theme_font_size_override("font_size", 14)
			if frag_amt < up_cost or GameManager.spirit_essence < sp_cost:
				up_btn.disabled = true
			var cid = card["id"]
			up_btn.pressed.connect(func():
				GameManager.upgrade_card(cid)
				_backpack_frag_popup.queue_free()
				_backpack_frag_popup = null
				_rebuild_backpack_content(panel)
				equipment_changed.emit()
			)
			btn_row.add_child(up_btn)
		# 分解按钮
		var frag_spirit = CardDataScript.get_fragment_spirit_value(card["tier"])
		if frag_amt > 0:
			var decompose_btn = Button.new()
			decompose_btn.text = "分解 1碎片→%d精魄" % frag_spirit
			decompose_btn.custom_minimum_size = Vector2(160, 32)
			decompose_btn.add_theme_font_override("font", _font)
			decompose_btn.add_theme_font_size_override("font_size", 13)
			var fid2 = frag_id
			decompose_btn.pressed.connect(func():
				GameManager.decompose_fragments(fid2, 1)
				_backpack_frag_popup.queue_free()
				_backpack_frag_popup = null
				_rebuild_backpack_content(panel)
				equipment_changed.emit()
			)
			btn_row.add_child(decompose_btn)
	else:
		# 合成
		var syn_btn = Button.new()
		syn_btn.text = "合成 (10碎片)"
		syn_btn.custom_minimum_size = Vector2(130, 32)
		syn_btn.add_theme_font_override("font", _font)
		syn_btn.add_theme_font_size_override("font_size", 14)
		if frag_amt < required:
			syn_btn.disabled = true
		var fid = frag_id
		syn_btn.pressed.connect(func():
			GameManager.synthesize_card(fid)
			_backpack_frag_popup.queue_free()
			_backpack_frag_popup = null
			_rebuild_backpack_content(panel)
			equipment_changed.emit()
		)
		btn_row.add_child(syn_btn)
		# 未拥有卡也可分解碎片
		if frag_amt > 0:
			var frag_spirit2 = CardDataScript.get_fragment_spirit_value(card["tier"])
			var decompose_btn2 = Button.new()
			decompose_btn2.text = "分解 1碎片→%d精魄" % frag_spirit2
			decompose_btn2.custom_minimum_size = Vector2(160, 32)
			decompose_btn2.add_theme_font_override("font", _font)
			decompose_btn2.add_theme_font_size_override("font_size", 13)
			var fid3 = frag_id
			decompose_btn2.pressed.connect(func():
				GameManager.decompose_fragments(fid3, 1)
				_backpack_frag_popup.queue_free()
				_backpack_frag_popup = null
				_rebuild_backpack_content(panel)
				equipment_changed.emit()
			)
			btn_row.add_child(decompose_btn2)

	# 关闭
	var close_btn = Button.new()
	close_btn.text = "关闭"
	close_btn.custom_minimum_size = Vector2(80, 32)
	close_btn.add_theme_font_override("font", _font)
	close_btn.add_theme_font_size_override("font_size", 14)
	close_btn.pressed.connect(func():
		if _backpack_frag_popup:
			_backpack_frag_popup.queue_free()
			_backpack_frag_popup = null
	)
	btn_row.add_child(close_btn)


func _show_auto_decompose_popup(panel):
	if _backpack_frag_popup:
		_backpack_frag_popup.queue_free()
		_backpack_frag_popup = null

	var popup = _make_detail_popup(panel)
	_backpack_frag_popup = popup["overlay"]
	var vbox = popup["vbox"]

	var title = Label.new()
	title.text = "自动分解设置"
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", UITheme.TEXT_TITLE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var desc = Label.new()
	desc.text = "新获得的低稀有度碎片将自动分解为精魄\n(保留合成/升级所需数量)"
	desc.add_theme_font_override("font", _font)
	desc.add_theme_font_size_override("font_size", 13)
	desc.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(desc)

	vbox.add_child(HSeparator.new())

	var options = ["关闭自动分解", "自动分解白色碎片", "自动分解白+绿碎片"]
	var spirit_descs = ["不自动分解任何碎片", "白色碎片→2精魄/个", "白色→2精魄  绿色→5精魄"]
	var current = GameManager.auto_decompose
	var selected = [current]
	var opt_btns = []

	var _refresh_opts = func():
		for oi in range(opt_btns.size()):
			var b = opt_btns[oi]
			if oi == selected[0]:
				b.text = "● %s" % options[oi]
				var sel_s = StyleBoxFlat.new()
				sel_s.bg_color = Color(0.45, 0.2, 0.65, 0.12)
				sel_s.border_color = Color(0.45, 0.2, 0.65, 0.5)
				sel_s.set_border_width_all(2)
				sel_s.set_corner_radius_all(5)
				sel_s.content_margin_left = 10
				sel_s.content_margin_right = 10
				sel_s.content_margin_top = 4
				sel_s.content_margin_bottom = 4
				b.add_theme_stylebox_override("normal", sel_s)
			else:
				b.text = "○ %s" % options[oi]
				var norm_s = StyleBoxFlat.new()
				norm_s.bg_color = Color(0.92, 0.92, 0.91)
				norm_s.border_color = Color(0.7, 0.68, 0.64)
				norm_s.set_border_width_all(1)
				norm_s.set_corner_radius_all(5)
				norm_s.content_margin_left = 10
				norm_s.content_margin_right = 10
				norm_s.content_margin_top = 4
				norm_s.content_margin_bottom = 4
				b.add_theme_stylebox_override("normal", norm_s)

	for i in range(3):
		var opt_btn = Button.new()
		opt_btn.custom_minimum_size = Vector2(0, 36)
		opt_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		opt_btn.add_theme_font_override("font", _font)
		opt_btn.add_theme_font_size_override("font_size", 14)
		var idx = i
		opt_btn.pressed.connect(func():
			selected[0] = idx
			_refresh_opts.call()
		)
		opt_btns.append(opt_btn)
		vbox.add_child(opt_btn)

		var sd = Label.new()
		sd.text = spirit_descs[i]
		sd.add_theme_font_override("font", _font)
		sd.add_theme_font_size_override("font_size", 11)
		sd.add_theme_color_override("font_color", UITheme.CLR_SPIRIT)
		sd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(sd)

	_refresh_opts.call()

	vbox.add_child(HSeparator.new())

	var btn_row = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(btn_row)

	var confirm_btn = Button.new()
	confirm_btn.text = "确认"
	confirm_btn.custom_minimum_size = Vector2(100, 32)
	confirm_btn.add_theme_font_override("font", _font)
	confirm_btn.add_theme_font_size_override("font_size", 14)
	confirm_btn.pressed.connect(func():
		GameManager.auto_decompose = selected[0]
		GameManager.save_progress()
		# 立即对已有碎片执行自动分解
		var gained = GameManager.apply_auto_decompose()
		_backpack_frag_popup.queue_free()
		_backpack_frag_popup = null
		if gained > 0:
			GameManager._pending_notifications.append("自动分解碎片，获得 %d 精魄" % gained)
		_rebuild_backpack_content(panel)
		equipment_changed.emit()
	)
	btn_row.add_child(confirm_btn)

	var cancel_btn = Button.new()
	cancel_btn.text = "取消"
	cancel_btn.custom_minimum_size = Vector2(100, 32)
	cancel_btn.add_theme_font_override("font", _font)
	cancel_btn.add_theme_font_size_override("font_size", 14)
	cancel_btn.pressed.connect(func():
		if _backpack_frag_popup:
			_backpack_frag_popup.queue_free()
			_backpack_frag_popup = null
	)
	btn_row.add_child(cancel_btn)


func _show_decompose_all_popup(panel):
	if _backpack_frag_popup:
		_backpack_frag_popup.queue_free()
		_backpack_frag_popup = null

	var popup = _make_detail_popup(panel)
	_backpack_frag_popup = popup["overlay"]
	var vbox = popup["vbox"]

	var title = Label.new()
	title.text = "一键分解碎片"
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", UITheme.TEXT_TITLE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var desc = Label.new()
	desc.text = "选择要分解的碎片品质"
	desc.add_theme_font_override("font", _font)
	desc.add_theme_font_size_override("font_size", 13)
	desc.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(desc)

	vbox.add_child(HSeparator.new())

	# 品质选择按钮
	var tier_keys = ["white", "green", "blue", "purple", "gold"]
	var tier_names = {"white": "白", "green": "绿", "blue": "蓝", "purple": "紫", "gold": "金"}
	var selected_tiers = {}  # tier -> bool
	var tier_btns = {}

	# 统计每个品质的碎片数和精魄
	var tier_info = {}
	for frag_id in GameManager.fragments.keys():
		var cur = GameManager.fragments[frag_id]
		if cur <= 0:
			continue
		var card = CardDataScript.get_card_by_fragment(frag_id)
		if not card:
			continue
		var t = card["tier"]
		if not tier_info.has(t):
			tier_info[t] = {"count": 0, "spirit": 0}
		tier_info[t]["count"] += cur
		tier_info[t]["spirit"] += CardDataScript.get_fragment_spirit_value(t) * cur

	# 预览区和合计标签（后面动态更新）
	var preview_box = VBoxContainer.new()
	preview_box.add_theme_constant_override("separation", 3)
	var total_lbl = Label.new()
	total_lbl.add_theme_font_override("font", _font)
	total_lbl.add_theme_font_size_override("font_size", 15)
	total_lbl.add_theme_color_override("font_color", UITheme.CLR_SPIRIT)
	total_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var confirm_btn = Button.new()

	# 刷新预览
	var _refresh_preview = func():
		for ch in preview_box.get_children():
			ch.queue_free()
		var total_sp = 0
		for t in tier_keys:
			if not selected_tiers.get(t, false):
				continue
			if not tier_info.has(t):
				continue
			var info = tier_info[t]
			var row = HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			preview_box.add_child(row)
			var tc = CardDataScript.get_tier_color(t)
			var lbl = Label.new()
			lbl.text = "[%s] %d碎片 → %d精魄" % [tier_names[t], info["count"], info["spirit"]]
			lbl.add_theme_font_override("font", _font)
			lbl.add_theme_font_size_override("font_size", 13)
			lbl.add_theme_color_override("font_color", tc)
			row.add_child(lbl)
			total_sp += info["spirit"]
		if total_sp > 0:
			total_lbl.text = "合计: %d 精魄" % total_sp
		else:
			total_lbl.text = "请选择要分解的品质"
		confirm_btn.disabled = total_sp == 0

	# 品质选择行
	var tier_row = HBoxContainer.new()
	tier_row.add_theme_constant_override("separation", 6)
	tier_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(tier_row)

	for t in tier_keys:
		var tc = CardDataScript.get_tier_color(t)
		var has_frags = tier_info.has(t)
		var btn = Button.new()
		btn.text = "○ %s" % tier_names[t]
		btn.custom_minimum_size = Vector2(58, 32)
		btn.add_theme_font_override("font", _font)
		btn.add_theme_font_size_override("font_size", 13)
		if not has_frags:
			btn.disabled = true
		selected_tiers[t] = false
		tier_btns[t] = btn
		var tk = t
		btn.pressed.connect(func():
			selected_tiers[tk] = not selected_tiers[tk]
			if selected_tiers[tk]:
				tier_btns[tk].text = "● %s" % tier_names[tk]
				var sel_s = StyleBoxFlat.new()
				sel_s.bg_color = Color(CardDataScript.get_tier_color(tk).r, CardDataScript.get_tier_color(tk).g, CardDataScript.get_tier_color(tk).b, 0.15)
				sel_s.border_color = CardDataScript.get_tier_color(tk)
				sel_s.set_border_width_all(2)
				sel_s.set_corner_radius_all(4)
				sel_s.content_margin_left = 4
				sel_s.content_margin_right = 4
				sel_s.content_margin_top = 2
				sel_s.content_margin_bottom = 2
				tier_btns[tk].add_theme_stylebox_override("normal", sel_s)
			else:
				tier_btns[tk].text = "○ %s" % tier_names[tk]
				tier_btns[tk].remove_theme_stylebox_override("normal")
			_refresh_preview.call()
		)
		tier_row.add_child(btn)

	vbox.add_child(preview_box)
	vbox.add_child(total_lbl)

	vbox.add_child(HSeparator.new())

	var btn_row = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(btn_row)

	confirm_btn.text = "确认分解"
	confirm_btn.custom_minimum_size = Vector2(120, 32)
	confirm_btn.add_theme_font_override("font", _font)
	confirm_btn.add_theme_font_size_override("font_size", 14)
	confirm_btn.disabled = true
	confirm_btn.pressed.connect(func():
		var tiers = []
		for t in tier_keys:
			if selected_tiers.get(t, false):
				tiers.append(t)
		var gained = GameManager.decompose_all_excess(tiers)
		_backpack_frag_popup.queue_free()
		_backpack_frag_popup = null
		if gained > 0:
			GameManager._pending_notifications.append("分解碎片，获得 %d 精魄" % gained)
		_rebuild_backpack_content(panel)
		equipment_changed.emit()
	)
	btn_row.add_child(confirm_btn)

	var cancel_btn = Button.new()
	cancel_btn.text = "取消"
	cancel_btn.custom_minimum_size = Vector2(100, 32)
	cancel_btn.add_theme_font_override("font", _font)
	cancel_btn.add_theme_font_size_override("font_size", 14)
	cancel_btn.pressed.connect(func():
		if _backpack_frag_popup:
			_backpack_frag_popup.queue_free()
			_backpack_frag_popup = null
	)
	btn_row.add_child(cancel_btn)

	_refresh_preview.call()


func _close():
	_bp_hide_tooltip()
	if _backpack_frag_popup:
		_backpack_frag_popup.queue_free()
		_backpack_frag_popup = null
	if _bp_equip_popup:
		_bp_equip_popup.queue_free()
		_bp_equip_popup = null
	closed.emit()
	queue_free()


func _bp_start_tooltip(item_id, anchor_ctrl):
	_bp_hide_tooltip()
	# 立即快照位置，避免 lambda 捕获 control 引用（可能被 rebuild 释放）
	var anchor_rect = Rect2(anchor_ctrl.global_position, anchor_ctrl.size)
	var timer = get_tree().create_timer(0.35)
	_bp_tooltip_timer = timer
	var iid = item_id
	var arect = anchor_rect
	timer.timeout.connect(func():
		if _bp_tooltip_timer != timer:
			return
		_bp_tooltip_timer = null
		_bp_show_tooltip(iid, arect)
	)


func _bp_show_tooltip(item_id, anchor_rect):
	_bp_hide_tooltip()
	var item = ItemDataScript.get_item(item_id)
	if not item:
		return
	if not is_inside_tree():
		return

	var rc = ItemDataScript.get_rarity_color(item["rarity"])
	var elv = GameManager.get_equipment_level(item_id)
	var equipped_cid = GameManager.get_item_equipped_card(item_id)

	# 提示面板
	var tip = PanelContainer.new()
	var ts = StyleBoxFlat.new()
	ts.bg_color = Color(0.98, 0.97, 0.95)
	ts.border_color = Color(rc.r, rc.g, rc.b, 0.6)
	ts.set_border_width_all(2)
	ts.set_corner_radius_all(6)
	ts.set_content_margin_all(10)
	tip.add_theme_stylebox_override("panel", ts)
	tip.z_index = 100

	var vb = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	tip.add_child(vb)

	# 名称
	var name_lbl = Label.new()
	name_lbl.text = "%s %s [%s]" % [item["icon"], item["name"], ItemDataScript.get_rarity_name(item["rarity"])]
	name_lbl.add_theme_font_override("font", _font)
	name_lbl.add_theme_font_size_override("font_size", 14)
	name_lbl.add_theme_color_override("font_color", rc)
	vb.add_child(name_lbl)

	# 战力 + 等级
	var pw_lbl = Label.new()
	pw_lbl.text = "+%d战力  Lv%d" % [item["power_bonus"], elv]
	pw_lbl.add_theme_font_override("font", _font)
	pw_lbl.add_theme_font_size_override("font_size", 12)
	pw_lbl.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	vb.add_child(pw_lbl)

	# 属性加成
	var attr_bonuses = ItemDataScript.get_equipment_attr_bonus(item, elv)
	var parts = []
	for bkey in attr_bonuses:
		parts.append("%s+%d" % [CardDataScript.get_attr_name(bkey), attr_bonuses[bkey]])
	if parts.size() > 0:
		var attr_lbl = Label.new()
		attr_lbl.text = ", ".join(parts)
		attr_lbl.add_theme_font_override("font", _font)
		attr_lbl.add_theme_font_size_override("font_size", 11)
		attr_lbl.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
		vb.add_child(attr_lbl)

	# 装备状态
	if equipped_cid != "":
		var eq_card = CardDataScript.get_card(equipped_cid)
		var eq_lbl = Label.new()
		eq_lbl.text = "装备于 %s%s" % [eq_card["icon"] if eq_card else "", eq_card["name"] if eq_card else ""]
		eq_lbl.add_theme_font_override("font", _font)
		eq_lbl.add_theme_font_size_override("font_size", 11)
		eq_lbl.add_theme_color_override("font_color", UITheme.CLR_MODE)
		vb.add_child(eq_lbl)

	# 描述
	var desc_lbl = Label.new()
	desc_lbl.text = item["desc"]
	desc_lbl.add_theme_font_override("font", _font)
	desc_lbl.add_theme_font_size_override("font_size", 11)
	desc_lbl.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	desc_lbl.custom_minimum_size = Vector2(200, 0)
	vb.add_child(desc_lbl)

	add_child(tip)
	_bp_tooltip = tip

	# 定位到按钮上方（使用快照的 anchor_rect，无需 await）
	await get_tree().process_frame
	if not is_instance_valid(tip):
		return
	var tip_x = anchor_rect.position.x + anchor_rect.size.x / 2 - tip.size.x / 2
	var tip_y = anchor_rect.position.y - tip.size.y - 6
	if tip_y < 4:
		tip_y = anchor_rect.position.y + anchor_rect.size.y + 6
	tip_x = clampf(tip_x, 4, get_viewport().get_visible_rect().size.x - tip.size.x - 4)
	tip.global_position = Vector2(tip_x, tip_y)


func _bp_hide_tooltip():
	_bp_tooltip_timer = null
	if _bp_tooltip:
		_bp_tooltip.queue_free()
		_bp_tooltip = null


# ============================================================
# 辅助函数 (CanvasLayer 打断 Theme 继承)
# ============================================================

func _make_detail_popup(parent_panel):
	# 半透明遮罩 (点击遮罩区域关闭弹窗)
	var overlay = ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0, 0, 0, 0.2)
	parent_panel.add_child(overlay)

	# 点击遮罩外区域关闭
	var _ov = overlay
	overlay.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed:
			_ov.queue_free()
			if _bp_equip_popup == _ov:
				_bp_equip_popup = null
			if _backpack_frag_popup == _ov:
				_backpack_frag_popup = null
	)

	# 弹窗面板
	var popup = PanelContainer.new()
	var ps = StyleBoxFlat.new()
	ps.bg_color = Color(0.98, 0.98, 0.97)
	ps.border_color = Color(0.45, 0.4, 0.3)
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

	# 阻止弹窗内点击传递到遮罩
	popup.mouse_filter = Control.MOUSE_FILTER_STOP

	# X 关闭按钮 — 放在 overlay 上而非 PanelContainer 内，避免被容器拉伸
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
		if _bp_equip_popup == _ov:
			_bp_equip_popup = null
		if _backpack_frag_popup == _ov:
			_backpack_frag_popup = null
	)

	var scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	popup.add_child(scroll)

	var vbox = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 4)
	scroll.add_child(vbox)

	return {"overlay": overlay, "popup": popup, "vbox": vbox}


func _make_spirit_bar(current, maximum, bar_width, bar_height):
	var container = PanelContainer.new()
	var track_style = StyleBoxFlat.new()
	track_style.bg_color = Color(0.85, 0.82, 0.88)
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
	fill.color = Color(0.5, 0.25, 0.7)
	container.add_child(fill)
	return container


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

