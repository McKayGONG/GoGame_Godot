# scenes/ui/card_panel.gd
# 棋魂卡管理面板，独立 CanvasLayer 弹窗
extends CanvasLayer

const CardDataScript = preload("res://scripts/card_data.gd")
const ItemDataScript = preload("res://scripts/item_data.gd")
const UITheme = preload("res://scripts/ui_theme.gd")

signal closed
signal cards_changed

var _font = null
var _panel = null
var _selected_card_id = ""
var _card_tab = 0
var _card_detail_popup = null
var _card_equip_popup = null
var _frag_popup = null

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
	_panel.name = "CardPanel"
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
	_panel.custom_minimum_size = Vector2(780, 640)
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -390
	_panel.offset_top = -320
	_panel.offset_right = 390
	_panel.offset_bottom = 320
	overlay.add_child(_panel)

	var close_btn = UITheme.make_close_button(_close)
	close_btn.name = "CloseX"
	close_btn.position = Vector2(_panel.custom_minimum_size.x - 48, 4)
	_panel.add_child(close_btn)
	_panel.move_child(close_btn, -1)
	_selected_card_id = ""
	_rebuild_card_content(_panel)


func _rebuild_card_content(panel):
	var close_x = null
	for ch in panel.get_children():
		if ch.name == "CloseX":
			close_x = ch
			continue
		ch.queue_free()
	_card_detail_popup = null

	var scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_child(scroll)

	var vbox = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(vbox)

	# 标题
	var all_cards = CardDataScript.get_all_cards()
	var title = Label.new()
	title.text = "棋魂卡 (%d/%d)" % [GameManager.owned_cards.size(), all_cards.size()]
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UITheme.TEXT_TITLE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	# Tab 按钮行
	var tab_row = HBoxContainer.new()
	tab_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tab_row.add_theme_constant_override("separation", 4)
	vbox.add_child(tab_row)
	var tab_names = ["棋魂卡", "碎片"]
	for ti in range(2):
		var tab_btn = Button.new()
		tab_btn.text = tab_names[ti]
		tab_btn.custom_minimum_size = Vector2(120, 30)
		tab_btn.add_theme_font_override("font", _font)
		tab_btn.add_theme_font_size_override("font_size", 14)
		var tbs = StyleBoxFlat.new()
		tbs.set_corner_radius_all(4)
		tbs.content_margin_left = 12
		tbs.content_margin_right = 12
		tbs.content_margin_top = 4
		tbs.content_margin_bottom = 4
		if ti == _card_tab:
			tbs.bg_color = Color(0.15, 0.17, 0.2)
			tab_btn.add_theme_color_override("font_color", Color(0.95, 0.94, 0.92))
			tab_btn.add_theme_color_override("font_hover_color", Color(0.95, 0.94, 0.92))
			tab_btn.add_theme_color_override("font_pressed_color", Color(0.95, 0.94, 0.92))
		else:
			tbs.bg_color = UITheme.BG_SELECTED
			tab_btn.add_theme_color_override("font_color", Color(0.15, 0.13, 0.1))
			tab_btn.add_theme_color_override("font_hover_color", Color(0.15, 0.13, 0.1))
			tab_btn.add_theme_color_override("font_pressed_color", Color(0.15, 0.13, 0.1))
		tab_btn.add_theme_stylebox_override("normal", tbs)
		var tbs_h = tbs.duplicate()
		tbs_h.bg_color = tbs_h.bg_color.lightened(0.06)
		tab_btn.add_theme_stylebox_override("hover", tbs_h)
		tab_btn.add_theme_stylebox_override("pressed", tbs)
		var idx = ti
		tab_btn.pressed.connect(func():
			_card_tab = idx
			_rebuild_card_content(panel)
		)
		tab_row.add_child(tab_btn)

	if _card_tab == 1:
		_build_card_frag_tab(vbox, panel)
	else:
		_build_card_cards_tab(vbox, panel, all_cards)

	if close_x:
		panel.move_child(close_x, -1)


func _build_card_cards_tab(vbox, panel, all_cards):
	# 预设按钮行
	var preset_hbox = HBoxContainer.new()
	preset_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	preset_hbox.add_theme_constant_override("separation", 8)
	vbox.add_child(preset_hbox)

	for pi in range(3):
		var p = GameManager.battle_presets[pi]
		var p_btn = Button.new()
		p_btn.text = p.get("name", "阵容%d" % (pi + 1))
		p_btn.add_theme_font_override("font", _font)
		p_btn.add_theme_font_size_override("font_size", 12)
		p_btn.custom_minimum_size = Vector2(90, 26)
		var ps = StyleBoxFlat.new()
		ps.set_corner_radius_all(4)
		ps.set_content_margin_all(3)
		ps.set_border_width_all(1)
		if pi == GameManager.current_preset_idx:
			ps.bg_color = Color(0.15, 0.17, 0.2)
			ps.border_color = UITheme.TEXT_MEDIUM
			p_btn.add_theme_color_override("font_color", Color(0.95, 0.93, 0.88))
			p_btn.add_theme_color_override("font_hover_color", Color(0.95, 0.93, 0.88))
			p_btn.add_theme_color_override("font_pressed_color", Color(0.95, 0.93, 0.88))
		else:
			ps.bg_color = UITheme.BG_SELECTED
			ps.border_color = Color(0.65, 0.62, 0.55)
			p_btn.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
			p_btn.add_theme_color_override("font_hover_color", UITheme.TEXT_PRIMARY)
			p_btn.add_theme_color_override("font_pressed_color", UITheme.TEXT_PRIMARY)
		p_btn.add_theme_stylebox_override("normal", ps)
		var ps_h = ps.duplicate()
		ps_h.bg_color = ps_h.bg_color.darkened(0.05) if pi == GameManager.current_preset_idx else ps_h.bg_color.darkened(0.08)
		p_btn.add_theme_stylebox_override("hover", ps_h)
		p_btn.add_theme_stylebox_override("pressed", ps)
		var _pidx = pi
		var _panel = panel
		p_btn.pressed.connect(func():
			GameManager.apply_preset(_pidx)
			_rebuild_card_content(_panel)
			cards_changed.emit()
		)
		preset_hbox.add_child(p_btn)

	# 重命名按钮
	var rename_btn = Button.new()
	rename_btn.text = "重命名"
	rename_btn.add_theme_font_override("font", _font)
	rename_btn.add_theme_font_size_override("font_size", 11)
	rename_btn.custom_minimum_size = Vector2(60, 26)
	var rs = StyleBoxFlat.new()
	rs.bg_color = Color(0.92, 0.91, 0.9)
	rs.border_color = Color(0.7, 0.68, 0.62)
	rs.set_border_width_all(1)
	rs.set_corner_radius_all(4)
	rs.set_content_margin_all(2)
	rename_btn.add_theme_stylebox_override("normal", rs)
	rename_btn.add_theme_color_override("font_color", Color(0.35, 0.32, 0.28))
	rename_btn.add_theme_color_override("font_hover_color", Color(0.35, 0.32, 0.28))
	rename_btn.add_theme_color_override("font_pressed_color", Color(0.35, 0.32, 0.28))
	var _rpanel = panel
	rename_btn.pressed.connect(func():
		_show_preset_rename_popup(_rpanel)
	)
	preset_hbox.add_child(rename_btn)

	# 阵容标题
	var lineup_title = Label.new()
	lineup_title.text = "拖拽卡牌到槽位"
	lineup_title.add_theme_font_override("font", _font)
	lineup_title.add_theme_font_size_override("font_size", 11)
	lineup_title.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
	lineup_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(lineup_title)

	var lineup_hbox = HBoxContainer.new()
	lineup_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	lineup_hbox.add_theme_constant_override("separation", 12)
	vbox.add_child(lineup_hbox)

	for i in range(3):
		var filled = i < GameManager.default_battle_cards.size()
		var slot_btn = Button.new()
		slot_btn.custom_minimum_size = Vector2(160, 250)
		slot_btn.clip_text = false
		slot_btn.text = ""
		slot_btn.add_theme_font_override("font", _font)

		if filled:
			var cid = GameManager.default_battle_cards[i]
			var card = CardDataScript.get_card(cid)
			if card:
				var tc = CardDataScript.get_tier_color(card["tier"])
				var sbs = StyleBoxFlat.new()
				sbs.bg_color = UITheme.get_rarity_bg_color(card["tier"])
				sbs.border_color = tc
				sbs.set_border_width_all(2)
				sbs.set_corner_radius_all(6)
				sbs.set_content_margin_all(4)
				slot_btn.add_theme_stylebox_override("normal", sbs)
				var sbs_h = sbs.duplicate()
				sbs_h.bg_color = sbs_h.bg_color.darkened(0.05)
				slot_btn.add_theme_stylebox_override("hover", sbs_h)
				slot_btn.add_theme_stylebox_override("pressed", sbs)
				slot_btn.add_theme_color_override("font_color", Color(0.15, 0.13, 0.1))
				slot_btn.add_theme_color_override("font_hover_color", Color(0.15, 0.13, 0.1))

				var sv = VBoxContainer.new()
				sv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				sv.add_theme_constant_override("separation", 1)
				sv.mouse_filter = Control.MOUSE_FILTER_IGNORE
				slot_btn.add_child(sv)

				# 稀有度色条
				var s_strip = ColorRect.new()
				s_strip.custom_minimum_size = Vector2(0, 14)
				s_strip.color = Color(tc.r, tc.g, tc.b, 0.25)
				s_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
				sv.add_child(s_strip)
				var s_tier = Label.new()
				s_tier.text = CardDataScript.get_tier_name(card["tier"])
				s_tier.add_theme_font_override("font", _font)
				s_tier.add_theme_font_size_override("font_size", 10)
				s_tier.add_theme_color_override("font_color", tc)
				s_tier.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				s_tier.position = Vector2(0, 0)
				s_tier.size = Vector2(152, 14)
				s_tier.mouse_filter = Control.MOUSE_FILTER_IGNORE
				s_strip.add_child(s_tier)

				var s_icon = Label.new()
				s_icon.text = card["icon"]
				s_icon.add_theme_font_override("font", _font)
				s_icon.add_theme_font_size_override("font_size", 30)
				s_icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				s_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
				sv.add_child(s_icon)

				var s_name = Label.new()
				s_name.text = card["name"]
				s_name.add_theme_font_override("font", _font)
				s_name.add_theme_font_size_override("font_size", 13)
				s_name.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
				s_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				s_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
				sv.add_child(s_name)

				var lv = GameManager.get_card_level(cid)
				var s_prof = Label.new()
				s_prof.text = "Lv%d" % lv
				s_prof.add_theme_font_override("font", _font)
				s_prof.add_theme_font_size_override("font_size", 10)
				s_prof.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
				s_prof.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				s_prof.mouse_filter = Control.MOUSE_FILTER_IGNORE
				sv.add_child(s_prof)

				var s_lv = Label.new()
				s_lv.text = "Lv%d" % lv
				s_lv.add_theme_font_override("font", _font)
				s_lv.add_theme_font_size_override("font_size", 10)
				s_lv.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
				s_lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				s_lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
				sv.add_child(s_lv)

				# 属性条
				if card.has("attrs"):
					var s_sep = HSeparator.new()
					s_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
					sv.add_child(s_sep)
					var card_equip = GameManager._get_card_equip(cid)
					for akey in CardDataScript.ATTR_KEYS:
						var bv = CardDataScript.get_attrs_at_level(card, lv).get(akey, 50)
						var eb = 0
						for eslot in card_equip:
							var eid = card_equip[eslot]
							if eid != "":
								var eitem = ItemDataScript.get_item(eid)
								if eitem:
									var elv = GameManager.get_equipment_level(eid)
									var ebonus = ItemDataScript.get_equipment_attr_bonus(eitem, elv)
									eb += ebonus.get(akey, 0)
						UITheme.make_attr_bar(sv, CardDataScript.get_attr_name(akey), CardDataScript.get_attr_color(akey), bv, eb, 80, 8, 10)

				var detail_cid = cid
				slot_btn.pressed.connect(func():
					_show_card_detail(panel, detail_cid)
				)
			else:
				filled = false

		if not filled:
			var empty_s = StyleBoxFlat.new()
			empty_s.bg_color = Color(0.92, 0.91, 0.9)
			empty_s.border_color = Color(0.7, 0.68, 0.62)
			empty_s.set_border_width_all(2)
			empty_s.set_corner_radius_all(6)
			empty_s.set_content_margin_all(4)
			slot_btn.add_theme_stylebox_override("normal", empty_s)
			var empty_h = empty_s.duplicate()
			empty_h.border_color = Color(0.5, 0.45, 0.35)
			slot_btn.add_theme_stylebox_override("hover", empty_h)
			slot_btn.add_theme_stylebox_override("pressed", empty_s)

			var empty_lbl = Label.new()
			empty_lbl.text = "+"
			empty_lbl.add_theme_font_override("font", _font)
			empty_lbl.add_theme_font_size_override("font_size", 36)
			empty_lbl.add_theme_color_override("font_color", Color(0.7, 0.68, 0.62))
			empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			empty_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			empty_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot_btn.add_child(empty_lbl)

		# 拖放: 槽位既是拖源(filled)也是放置目标
		var slot_idx = i
		var _panel = panel
		if filled:
			var drag_cid = GameManager.default_battle_cards[i] if i < GameManager.default_battle_cards.size() else ""
			var drag_card_data = CardDataScript.get_card(drag_cid) if drag_cid != "" else null
			var drag_slot_btn = slot_btn
			slot_btn.set_drag_forwarding(
				func(_at_pos): return null,
				func(_at_pos, data):
					return data is Dictionary and data.has("card_id") and GameManager.owned_cards.has(data["card_id"]),
				func(_at_pos, data):
					_drop_card_on_slot(_panel, slot_idx, data)
			)
			# force_drag 绕过 ScrollContainer 的事件拦截
			var _ds = {"p": null}
			slot_btn.gui_input.connect(func(event):
				if event is InputEventMouseButton:
					if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
						_ds["p"] = event.position
					else:
						_ds["p"] = null
				elif event is InputEventMouseMotion and _ds["p"] != null:
					if event.position.distance_to(_ds["p"]) > 8:
						if drag_card_data != null:
							var w = Control.new()
							var pv = _make_card_tile(drag_card_data, true, false, false)
							pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
							pv.modulate = Color(1, 1, 1, 0.85)
							pv.size = drag_slot_btn.size
							pv.position = -_ds["p"]
							w.add_child(pv)
							drag_slot_btn.force_drag({"card_id": drag_cid, "from_slot": slot_idx}, w)
						_ds["p"] = null
			)
		else:
			slot_btn.set_drag_forwarding(
				func(_at_pos): return null,
				func(_at_pos, data):
					return data is Dictionary and data.has("card_id") and GameManager.owned_cards.has(data["card_id"]),
				func(_at_pos, data):
					_drop_card_on_slot(_panel, slot_idx, data)
			)

		lineup_hbox.add_child(slot_btn)

	vbox.add_child(HSeparator.new())

	# 排序: 已获得在前(高品质优先), 未获得在后(原始顺序)
	var tier_order = {"gold": 0, "purple": 1, "blue": 2, "green": 3, "white": 4}
	var owned_list = []
	var unowned_list = []
	for card in all_cards:
		if GameManager.owned_cards.has(card["id"]):
			owned_list.append(card)
		else:
			unowned_list.append(card)
	owned_list.sort_custom(func(a, b):
		return tier_order.get(a["tier"], 5) < tier_order.get(b["tier"], 5)
	)
	var sorted_cards = owned_list + unowned_list

	# 卡片网格 — 4列, 包裹在drop zone中(槽位卡拖到这里=卸下)
	var drop_zone = PanelContainer.new()
	var dz_style = StyleBoxEmpty.new()
	drop_zone.add_theme_stylebox_override("panel", dz_style)
	drop_zone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var _panel_ref = panel
	drop_zone.set_drag_forwarding(
		func(_at_pos): return null,
		func(_at_pos, data):
			return data is Dictionary and data.has("from_slot"),
		func(_at_pos, data):
			_remove_card_from_slot(_panel_ref, data["card_id"])
	)
	vbox.add_child(drop_zone)

	var grid = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	drop_zone.add_child(grid)

	for card in sorted_cards:
		var owned = GameManager.owned_cards.has(card["id"])
		var is_equipped = GameManager.default_battle_cards.has(card["id"])
		var is_selected = card["id"] == _selected_card_id
		var tile = _make_card_tile(card, owned, is_equipped, is_selected)
		var cid = card["id"]
		tile.pressed.connect(func():
			_show_card_detail(panel, cid)
		)
		# 已在槽位的卡半透明+不可拖拽
		if is_equipped:
			tile.modulate = Color(1, 1, 1, 0.35)
		var drag_card = card
		var drag_tile = tile
		var _p = panel
		tile.set_drag_forwarding(
			func(_at_pos): return null,
			func(_at_pos, data):
				return data is Dictionary and data.has("from_slot"),
			func(_at_pos, data):
				_remove_card_from_slot(_p, data["card_id"])
		)
		# force_drag 绕过 ScrollContainer 的事件拦截
		if owned and not is_equipped:
			var _ds = {"p": null}
			tile.gui_input.connect(func(event):
				if event is InputEventMouseButton:
					if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
						_ds["p"] = event.position
					else:
						_ds["p"] = null
				elif event is InputEventMouseMotion and _ds["p"] != null:
					if event.position.distance_to(_ds["p"]) > 8:
						var w = Control.new()
						var pv = _make_card_tile(drag_card, true, false, false)
						pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
						pv.modulate = Color(1, 1, 1, 0.85)
						pv.size = drag_tile.size
						pv.position = -_ds["p"]
						w.add_child(pv)
						drag_tile.force_drag({"card_id": cid}, w)
						_ds["p"] = null
			)
		grid.add_child(tile)


func _drop_card_on_slot(panel, slot_idx, data):
	var card_id = data["card_id"]
	var from_slot = data.get("from_slot", -1)
	var bc = GameManager.default_battle_cards

	# 如果 data 没有 from_slot 但卡已在 bc 中，找到其实际位置
	if from_slot < 0:
		var old_idx = bc.find(card_id)
		if old_idx >= 0:
			from_slot = old_idx

	if from_slot >= 0 and from_slot < bc.size():
		# 槽位间拖拽 — 交换
		if slot_idx < bc.size():
			var tmp = bc[slot_idx]
			bc[slot_idx] = bc[from_slot]
			bc[from_slot] = tmp
		else:
			bc.erase(card_id)
			bc.append(card_id)
	else:
		# 从卡片网格拖来
		if slot_idx >= bc.size():
			bc.append(card_id)
		else:
			bc[slot_idx] = card_id
		while bc.size() > 3:
			bc.pop_back()

	_sync_preset_from_lineup()
	GameManager.save_progress()
	_rebuild_card_content(panel)
	cards_changed.emit()

func _remove_card_from_slot(panel, card_id):
	var bc = GameManager.default_battle_cards
	if bc.has(card_id):
		bc.erase(card_id)
		_sync_preset_from_lineup()
		GameManager.save_progress()
		_rebuild_card_content(panel)
		cards_changed.emit()

func _sync_preset_from_lineup():
	var idx = GameManager.current_preset_idx
	if idx >= 0 and idx < GameManager.battle_presets.size():
		GameManager.battle_presets[idx]["cards"] = GameManager.default_battle_cards.duplicate()

func _show_preset_rename_popup(card_panel):
	var idx = GameManager.current_preset_idx
	var old_name = GameManager.battle_presets[idx].get("name", "阵容%d" % (idx + 1))
	var popup_data = _make_detail_popup(card_panel)
	var overlay = popup_data["overlay"]
	var popup = popup_data["popup"]
	var pvbox = popup_data["vbox"]

	popup.offset_left = -140
	popup.offset_right = 140
	popup.offset_top = -60
	popup.offset_bottom = 60

	var lbl = Label.new()
	lbl.text = "重命名当前阵容"
	lbl.add_theme_font_override("font", _font)
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pvbox.add_child(lbl)

	var input = LineEdit.new()
	input.text = old_name
	input.add_theme_font_override("font", _font)
	input.add_theme_font_size_override("font_size", 14)
	input.max_length = 8
	input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	pvbox.add_child(input)

	var ok_btn = Button.new()
	ok_btn.text = "确定"
	ok_btn.add_theme_font_override("font", _font)
	ok_btn.add_theme_font_size_override("font_size", 14)
	ok_btn.custom_minimum_size = Vector2(80, 32)
	ok_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pvbox.add_child(ok_btn)

	var _ov = overlay
	var _cp = card_panel
	ok_btn.pressed.connect(func():
		var new_name = input.text.strip_edges()
		if new_name != "":
			GameManager.save_preset(idx, GameManager.battle_presets[idx].get("cards", []), new_name)
		_ov.queue_free()
		_rebuild_card_content(_cp)
	)

	input.text_submitted.connect(func(_t):
		ok_btn.emit_signal("pressed")
	)

	input.grab_focus()


func _build_card_frag_tab(vbox, panel):
	# 碎片标题行: "碎片 (N)    精魄: M"
	var frag_count = 0
	for fk in GameManager.fragments:
		frag_count += GameManager.fragments[fk]

	var frag_header_row = HBoxContainer.new()
	frag_header_row.add_theme_constant_override("separation", 16)
	vbox.add_child(frag_header_row)

	var frag_title = Label.new()
	frag_title.text = "碎片 (%d)" % frag_count
	frag_title.add_theme_font_override("font", _font)
	frag_title.add_theme_font_size_override("font_size", 16)
	frag_title.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	frag_header_row.add_child(frag_title)

	var spirit_lbl = Label.new()
	spirit_lbl.text = "精魄: %d" % GameManager.spirit_essence
	spirit_lbl.add_theme_font_override("font", _font)
	spirit_lbl.add_theme_font_size_override("font_size", 14)
	spirit_lbl.add_theme_color_override("font_color", UITheme.CLR_SPIRIT)
	frag_header_row.add_child(spirit_lbl)

	# 自动分解 + 一键合成 + 一键分解按钮行
	var frag_btn_row = HBoxContainer.new()
	frag_btn_row.add_theme_constant_override("separation", 8)
	vbox.add_child(frag_btn_row)

	var auto_texts = ["关", "白色", "白+绿"]
	var auto_btn = Button.new()
	auto_btn.text = "自动分解: %s" % auto_texts[GameManager.auto_decompose]
	auto_btn.custom_minimum_size = Vector2(130, 28)
	auto_btn.add_theme_font_override("font", _font)
	auto_btn.add_theme_font_size_override("font_size", 12)
	auto_btn.pressed.connect(func():
		_show_auto_decompose_popup(panel)
	)
	frag_btn_row.add_child(auto_btn)

	# 统计可合成数量
	var synth_count = 0
	for fid in GameManager.fragments:
		if GameManager.fragments[fid] >= CardDataScript.FRAGMENTS_REQUIRED:
			var fc = CardDataScript.get_card_by_fragment(fid)
			if fc and not GameManager.owned_cards.has(fc["id"]):
				synth_count += 1

	if synth_count > 0:
		var synth_all_btn = Button.new()
		synth_all_btn.text = "一键合成 (%d)" % synth_count
		synth_all_btn.custom_minimum_size = Vector2(110, 28)
		synth_all_btn.add_theme_font_override("font", _font)
		synth_all_btn.add_theme_font_size_override("font_size", 12)
		synth_all_btn.pressed.connect(func():
			var n = GameManager.synthesize_all()
			if n > 0:
				_rebuild_card_content(panel)
				cards_changed.emit()
		)
		frag_btn_row.add_child(synth_all_btn)

	if frag_count > 0:
		var decompose_all_btn = Button.new()
		decompose_all_btn.text = "一键分解"
		decompose_all_btn.custom_minimum_size = Vector2(110, 28)
		decompose_all_btn.add_theme_font_override("font", _font)
		decompose_all_btn.add_theme_font_size_override("font_size", 12)
		decompose_all_btn.pressed.connect(func():
			_show_decompose_all_popup(panel)
		)
		frag_btn_row.add_child(decompose_all_btn)

	var frag_grid = GridContainer.new()
	frag_grid.columns = 4
	frag_grid.add_theme_constant_override("h_separation", 8)
	frag_grid.add_theme_constant_override("v_separation", 8)
	vbox.add_child(frag_grid)

	var _tier_order = {"gold": 0, "purple": 1, "blue": 2, "green": 3, "white": 4}
	var sorted_frags = []
	for frag_id in GameManager.fragments:
		var amt = GameManager.fragments[frag_id]
		if amt <= 0:
			continue
		var card = CardDataScript.get_card_by_fragment(frag_id)
		if not card:
			continue
		sorted_frags.append({"frag_id": frag_id, "amt": amt, "card": card, "tier_idx": _tier_order.get(card["tier"], 9)})
	sorted_frags.sort_custom(func(a, b):
		if a["tier_idx"] != b["tier_idx"]:
			return a["tier_idx"] < b["tier_idx"]
		return a["amt"] > b["amt"]
	)
	for entry in sorted_frags:
		var frag_id = entry["frag_id"]
		var amt = entry["amt"]
		var card = entry["card"]
		var tc = CardDataScript.get_tier_color(card["tier"])
		var bg = UITheme.get_rarity_bg_color(card["tier"])
		var required = CardDataScript.FRAGMENTS_REQUIRED
		var owned = GameManager.owned_cards.has(card["id"])

		var tile_btn = Button.new()
		tile_btn.custom_minimum_size = Vector2(145, 100)
		tile_btn.clip_text = false
		var ts = StyleBoxFlat.new()
		ts.bg_color = bg
		ts.border_color = tc
		ts.set_border_width_all(1)
		ts.set_corner_radius_all(5)
		ts.set_content_margin_all(6)
		tile_btn.add_theme_stylebox_override("normal", ts)
		var ts_hover = ts.duplicate()
		ts_hover.border_width_bottom = 2
		ts_hover.border_width_top = 2
		ts_hover.border_width_left = 2
		ts_hover.border_width_right = 2
		tile_btn.add_theme_stylebox_override("hover", ts_hover)
		tile_btn.add_theme_stylebox_override("pressed", ts_hover)
		frag_grid.add_child(tile_btn)

		var tv = VBoxContainer.new()
		tv.add_theme_constant_override("separation", 2)
		tv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile_btn.add_child(tv)

		var icon_lbl = Label.new()
		icon_lbl.text = card["icon"]
		icon_lbl.add_theme_font_override("font", _font)
		icon_lbl.add_theme_font_size_override("font_size", 24)
		icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(icon_lbl)

		var name_lbl = Label.new()
		name_lbl.text = card["name"]
		name_lbl.add_theme_font_override("font", _font)
		name_lbl.add_theme_font_size_override("font_size", 12)
		name_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(name_lbl)

		var amt_lbl = Label.new()
		if owned:
			var clv = GameManager.get_card_level(card["id"])
			var max_lv = CardDataScript.MAX_CARD_LEVEL
			if clv >= max_lv:
				amt_lbl.text = "碎片 x%d (满级)" % amt
			else:
				var cost = CardDataScript.UPGRADE_COSTS[clv - 1]
				amt_lbl.text = "碎片 %d/%d" % [amt, cost]
		else:
			amt_lbl.text = "碎片 %d/%d" % [amt, required]
		amt_lbl.add_theme_font_override("font", _font)
		amt_lbl.add_theme_font_size_override("font_size", 11)
		amt_lbl.add_theme_color_override("font_color", tc)
		amt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		amt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(amt_lbl)

		var fid = frag_id
		tile_btn.pressed.connect(func():
			_show_frag_detail_popup(panel, fid)
		)

	if frag_count == 0:
		var empty_lbl = Label.new()
		empty_lbl.text = "还没有碎片，去棋力塔闯关或抽卡获取吧！"
		empty_lbl.add_theme_font_override("font", _font)
		empty_lbl.add_theme_font_size_override("font_size", 13)
		empty_lbl.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(empty_lbl)

func _show_card_detail(panel, card_id):
	if _card_detail_popup:
		_card_detail_popup.queue_free()
		_card_detail_popup = null

	var sel_card = CardDataScript.get_card(card_id)
	if not sel_card:
		return

	_selected_card_id = card_id
	var d = _make_detail_popup(panel)
	_card_detail_popup = d["overlay"]
	var vbox = d["vbox"]

	var sel_owned = GameManager.owned_cards.has(card_id)
	var sel_lv = GameManager.get_card_level(card_id) if sel_owned else 1
	var sel_power = CardDataScript.get_level_power_bonus(sel_card, sel_lv)
	var tc = CardDataScript.get_tier_color(sel_card["tier"])
	var tn = CardDataScript.get_tier_name(sel_card["tier"])

	# 上方：大图标 + 信息
	var top_row = HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 16)
	vbox.add_child(top_row)

	# 左侧大卡预览
	var preview = PanelContainer.new()
	var pv_style = StyleBoxFlat.new()
	pv_style.bg_color = UITheme.get_rarity_bg_color(sel_card["tier"])
	pv_style.border_color = tc
	pv_style.set_border_width_all(2)
	pv_style.set_corner_radius_all(6)
	pv_style.content_margin_left = 8
	pv_style.content_margin_right = 8
	pv_style.content_margin_top = 8
	pv_style.content_margin_bottom = 8
	preview.add_theme_stylebox_override("panel", pv_style)
	preview.custom_minimum_size = Vector2(90, 110)
	top_row.add_child(preview)

	var pv_vb = VBoxContainer.new()
	pv_vb.add_theme_constant_override("separation", 2)
	preview.add_child(pv_vb)

	var pv_icon = Label.new()
	pv_icon.text = sel_card["icon"]
	pv_icon.add_theme_font_override("font", _font)
	pv_icon.add_theme_font_size_override("font_size", 36)
	pv_icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv_vb.add_child(pv_icon)

	var pv_name = Label.new()
	pv_name.text = sel_card["name"]
	pv_name.add_theme_font_override("font", _font)
	pv_name.add_theme_font_size_override("font_size", 14)
	pv_name.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	pv_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv_vb.add_child(pv_name)

	var pv_tier = Label.new()
	pv_tier.text = "[%s卡]" % tn
	pv_tier.add_theme_font_override("font", _font)
	pv_tier.add_theme_font_size_override("font_size", 11)
	pv_tier.add_theme_color_override("font_color", tc)
	pv_tier.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv_vb.add_child(pv_tier)

	# 右侧信息
	var info_vb = VBoxContainer.new()
	info_vb.add_theme_constant_override("separation", 4)
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(info_vb)

	var title_lbl = Label.new()
	if sel_owned:
		title_lbl.text = "%s Lv%d" % [sel_card["name"], sel_lv]
	else:
		title_lbl.text = sel_card["name"]
	title_lbl.add_theme_font_override("font", _font)
	title_lbl.add_theme_font_size_override("font_size", 18)
	title_lbl.add_theme_color_override("font_color", tc)
	info_vb.add_child(title_lbl)

	var desc_lbl = Label.new()
	desc_lbl.text = sel_card["desc"]
	desc_lbl.add_theme_font_override("font", _font)
	desc_lbl.add_theme_font_size_override("font_size", 13)
	desc_lbl.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.custom_minimum_size = Vector2(200, 0)
	info_vb.add_child(desc_lbl)

	var power_lbl = Label.new()
	if sel_owned:
		var equip_pw = GameManager.get_equipment_power(card_id)
		if equip_pw > 0:
			power_lbl.text = "战力: +%d (卡%d + 装备%d)" % [sel_power + equip_pw, sel_power, equip_pw]
		else:
			power_lbl.text = "战力: +%d" % sel_power
	else:
		power_lbl.text = "战力: +%d (基础)" % sel_card["power_bonus"]
	power_lbl.add_theme_font_override("font", _font)
	power_lbl.add_theme_font_size_override("font_size", 13)
	power_lbl.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	info_vb.add_child(power_lbl)

	# 属性条
	if sel_card.has("attrs"):
		var attr_sep = HSeparator.new()
		vbox.add_child(attr_sep)
		var attr_title = Label.new()
		attr_title.text = "-- 属性 --"
		attr_title.add_theme_font_override("font", _font)
		attr_title.add_theme_font_size_override("font_size", 12)
		attr_title.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
		attr_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(attr_title)

		var card_equip = GameManager._get_card_equip(card_id)
		var _disp_lv = sel_lv if sel_owned else 1
		for akey in CardDataScript.ATTR_KEYS:
			var bv = CardDataScript.get_attrs_at_level(sel_card, _disp_lv).get(akey, 50)
			var eb = 0
			for eslot in card_equip:
				var eid = card_equip[eslot]
				if eid != "":
					var eitem = ItemDataScript.get_item(eid)
					if eitem:
						var elv = GameManager.get_equipment_level(eid)
						var ebonus = ItemDataScript.get_equipment_attr_bonus(eitem, elv)
						eb += ebonus.get(akey, 0)
			UITheme.make_attr_bar(vbox, CardDataScript.get_attr_name(akey), CardDataScript.get_attr_color(akey), bv, eb, 100, 10, 12)

	# 分隔
	vbox.add_child(HSeparator.new())

	# 碎片进度
	var frag_id = sel_card["fragment_id"]
	var frag_amt = GameManager.fragments.get(frag_id, 0)

	var frag_row = HBoxContainer.new()
	frag_row.add_theme_constant_override("separation", 10)
	vbox.add_child(frag_row)

	var frag_lbl = Label.new()
	if sel_owned:
		if sel_lv >= CardDataScript.MAX_CARD_LEVEL:
			frag_lbl.text = "满级 Lv%d  碎片: %d" % [sel_lv, frag_amt]
		else:
			var up_cost = CardDataScript.get_upgrade_cost(sel_lv)
			frag_lbl.text = "Lv%d  碎片: %d/%d" % [sel_lv, frag_amt, up_cost]
		frag_lbl.add_theme_color_override("font_color", UITheme.CLR_VICTORY)
	else:
		frag_lbl.text = "碎片: %d/10" % frag_amt
		frag_lbl.add_theme_color_override("font_color", Color(0.5, 0.38, 0.15))
	frag_lbl.add_theme_font_override("font", _font)
	frag_lbl.add_theme_font_size_override("font_size", 14)
	frag_row.add_child(frag_lbl)

	# 进度条
	if sel_owned and sel_lv < CardDataScript.MAX_CARD_LEVEL:
		var up_cost = CardDataScript.get_upgrade_cost(sel_lv)
		frag_row.add_child(_make_progress_bar(frag_amt, up_cost, tc, 120, 12))
	elif not sel_owned:
		frag_row.add_child(_make_progress_bar(frag_amt, 10, tc, 120, 12))

	# 精魄进度条 (仅已拥有且未满级)
	if sel_owned and sel_lv < CardDataScript.MAX_CARD_LEVEL:
		var sp_cost = CardDataScript.get_spirit_cost(sel_lv)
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

	# 装备管理（仅已拥有的卡）
	if sel_owned:
		vbox.add_child(HSeparator.new())
		var equip_pw = GameManager.get_equipment_power(card_id)
		var equip_title = Label.new()
		equip_title.text = "装备 (+%d战力)" % equip_pw
		equip_title.add_theme_font_override("font", _font)
		equip_title.add_theme_font_size_override("font_size", 14)
		equip_title.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
		vbox.add_child(equip_title)

		var equip_grid = GridContainer.new()
		equip_grid.columns = 2
		equip_grid.add_theme_constant_override("h_separation", 8)
		equip_grid.add_theme_constant_override("v_separation", 4)
		vbox.add_child(equip_grid)

		var slot_types = ["hat", "clothes", "fan", "accessory"]
		var ceq = GameManager._get_card_equip(card_id)
		for slot in slot_types:
			var slot_btn = Button.new()
			slot_btn.custom_minimum_size = Vector2(185, 26)
			slot_btn.add_theme_font_override("font", _font)
			slot_btn.add_theme_font_size_override("font_size", 11)
			var slot_item_id = ceq[slot]
			if slot_item_id != "":
				var slot_item = ItemDataScript.get_item(slot_item_id)
				if slot_item:
					slot_btn.text = "%s %s +%d" % [ItemDataScript.get_type_icon(slot), slot_item["name"], slot_item["power_bonus"]]
					var rc = ItemDataScript.get_rarity_color(slot_item["rarity"])
					var sbs = StyleBoxFlat.new()
					sbs.bg_color = Color(rc.r, rc.g, rc.b, 0.1)
					sbs.border_color = Color(rc.r, rc.g, rc.b, 0.5)
					sbs.set_border_width_all(1)
					sbs.set_corner_radius_all(4)
					sbs.content_margin_left = 6
					sbs.content_margin_right = 6
					slot_btn.add_theme_stylebox_override("normal", sbs)
				else:
					slot_btn.text = "%s (空)" % ItemDataScript.get_type_icon(slot)
			else:
				slot_btn.text = "%s (空)" % ItemDataScript.get_type_icon(slot)
			var s = slot
			var cid = card_id
			slot_btn.pressed.connect(func():
				_show_equip_select_popup(panel, cid, s)
			)
			equip_grid.add_child(slot_btn)

		# 一键装备按钮（有装备时显示）
		if GameManager.inventory.size() > 0:
			var auto_btn = Button.new()
			auto_btn.text = "一键装备"
			auto_btn.custom_minimum_size = Vector2(120, 28)
			auto_btn.add_theme_font_override("font", _font)
			auto_btn.add_theme_font_size_override("font_size", 13)
			var auto_cid = card_id
			auto_btn.pressed.connect(func():
				GameManager.auto_equip_card(auto_cid)
				if _card_detail_popup:
					_card_detail_popup.queue_free()
					_card_detail_popup = null
				_rebuild_card_content(panel)
				_show_card_detail(panel, auto_cid)
				cards_changed.emit()
			)
			vbox.add_child(auto_btn)

	# 操作按钮 (竖排，防止横向溢出)
	vbox.add_child(HSeparator.new())

	if sel_owned:
		var in_lineup = GameManager.default_battle_cards.has(card_id)
		# 助战状态行
		var lineup_row = HBoxContainer.new()
		lineup_row.add_theme_constant_override("separation", 8)
		vbox.add_child(lineup_row)
		if in_lineup:
			var cur_lbl = Label.new()
			cur_lbl.text = "◆ 助战中"
			cur_lbl.add_theme_font_override("font", _font)
			cur_lbl.add_theme_font_size_override("font_size", 13)
			cur_lbl.add_theme_color_override("font_color", UITheme.CLR_MODE)
			lineup_row.add_child(cur_lbl)
			var rm_btn = Button.new()
			rm_btn.text = "移出助战"
			rm_btn.custom_minimum_size = Vector2(90, 28)
			rm_btn.add_theme_font_override("font", _font)
			rm_btn.add_theme_font_size_override("font_size", 13)
			rm_btn.pressed.connect(func():
				GameManager.toggle_battle_card(card_id)
				if _card_detail_popup:
					_card_detail_popup.queue_free()
					_card_detail_popup = null
				_sync_preset_from_lineup()
				_rebuild_card_content(panel)
				cards_changed.emit()
			)
			lineup_row.add_child(rm_btn)
		elif GameManager.default_battle_cards.size() < 3:
			var eq_btn = Button.new()
			eq_btn.text = "加入助战"
			eq_btn.custom_minimum_size = Vector2(90, 28)
			eq_btn.add_theme_font_override("font", _font)
			eq_btn.add_theme_font_size_override("font_size", 13)
			eq_btn.pressed.connect(func():
				GameManager.toggle_battle_card(card_id)
				if _card_detail_popup:
					_card_detail_popup.queue_free()
					_card_detail_popup = null
				_sync_preset_from_lineup()
				_rebuild_card_content(panel)
				cards_changed.emit()
			)
			lineup_row.add_child(eq_btn)
		else:
			var full_lbl = Label.new()
			full_lbl.text = "阵容已满(3/3)"
			full_lbl.add_theme_font_override("font", _font)
			full_lbl.add_theme_font_size_override("font_size", 13)
			full_lbl.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
			lineup_row.add_child(full_lbl)

		# 升级按钮 (单独一行)
		if sel_lv < CardDataScript.MAX_CARD_LEVEL:
			var up_cost = CardDataScript.get_upgrade_cost(sel_lv)
			var sp_cost = CardDataScript.get_spirit_cost(sel_lv)
			var up_btn = Button.new()
			up_btn.text = "升级 Lv%d→%d (%d碎片+%d精魄)" % [sel_lv, sel_lv + 1, up_cost, sp_cost]
			up_btn.custom_minimum_size = Vector2(0, 30)
			up_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			up_btn.add_theme_font_override("font", _font)
			up_btn.add_theme_font_size_override("font_size", 13)
			if frag_amt < up_cost or GameManager.spirit_essence < sp_cost:
				up_btn.disabled = true
			up_btn.pressed.connect(func():
				GameManager.upgrade_card(card_id)
				if _card_detail_popup:
					_card_detail_popup.queue_free()
					_card_detail_popup = null
				_rebuild_card_content(panel)
				_show_card_detail(panel, card_id)
				cards_changed.emit()
			)
			vbox.add_child(up_btn)
	elif frag_amt >= 10:
		var syn_btn = Button.new()
		syn_btn.text = "合成 (10碎片)"
		syn_btn.custom_minimum_size = Vector2(0, 30)
		syn_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		syn_btn.add_theme_font_override("font", _font)
		syn_btn.add_theme_font_size_override("font_size", 13)
		syn_btn.pressed.connect(func():
			GameManager.synthesize_card(frag_id)
			if _card_detail_popup:
				_card_detail_popup.queue_free()
				_card_detail_popup = null
			_rebuild_card_content(panel)
			cards_changed.emit()
		)
		vbox.add_child(syn_btn)

	# 分解卡牌 → 碎片 (已拥有且不是唯一的卡才能分解)
	if sel_owned and card_id != "card_xiaoqitong":
		var refund = CardDataScript.FRAGMENTS_REQUIRED
		for i in range(sel_lv - 1):
			refund += CardDataScript.UPGRADE_COSTS[i]
		var decompose_btn = Button.new()
		decompose_btn.text = "分解成碎片 (返还%d碎片)" % refund
		decompose_btn.custom_minimum_size = Vector2(0, 26)
		decompose_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		decompose_btn.add_theme_font_override("font", _font)
		decompose_btn.add_theme_font_size_override("font_size", 12)
		decompose_btn.add_theme_color_override("font_color", UITheme.CLR_DEFEAT)
		var dc_id = card_id
		decompose_btn.pressed.connect(func():
			_show_decompose_card_confirm(panel, dc_id, refund)
		)
		vbox.add_child(decompose_btn)


func _show_decompose_card_confirm(panel, card_id, refund):
	# 二次确认弹窗
	if _card_detail_popup:
		_card_detail_popup.queue_free()
		_card_detail_popup = null

	var card = CardDataScript.get_card(card_id)
	if not card:
		return
	var d = _make_detail_popup(panel)
	_card_detail_popup = d["overlay"]
	var vbox = d["vbox"]

	var warn_lbl = Label.new()
	warn_lbl.text = "确认分解"
	warn_lbl.add_theme_font_override("font", _font)
	warn_lbl.add_theme_font_size_override("font_size", 18)
	warn_lbl.add_theme_color_override("font_color", UITheme.CLR_DEFEAT)
	warn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(warn_lbl)

	var clv = GameManager.get_card_level(card_id)
	var info_lbl = Label.new()
	info_lbl.text = "将 %s %s (Lv%d) 分解为 %d 个碎片\n卡牌将从收藏中移除，装备自动卸下" % [card["icon"], card["name"], clv, refund]
	info_lbl.add_theme_font_override("font", _font)
	info_lbl.add_theme_font_size_override("font_size", 14)
	info_lbl.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	vbox.add_child(info_lbl)

	vbox.add_child(HSeparator.new())

	var btn_row = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(btn_row)

	var confirm_btn = Button.new()
	confirm_btn.text = "确认分解"
	confirm_btn.custom_minimum_size = Vector2(120, 32)
	confirm_btn.add_theme_font_override("font", _font)
	confirm_btn.add_theme_font_size_override("font_size", 14)
	confirm_btn.add_theme_color_override("font_color", UITheme.CLR_DEFEAT)
	confirm_btn.pressed.connect(func():
		var got = GameManager.decompose_card(card_id)
		_card_detail_popup.queue_free()
		_card_detail_popup = null
		if got > 0:
			GameManager._pending_notifications.append("分解 %s，返还 %d 碎片" % [card["name"], got])
		_rebuild_card_content(panel)
		cards_changed.emit()
	)
	btn_row.add_child(confirm_btn)

	var cancel_btn = Button.new()
	cancel_btn.text = "取消"
	cancel_btn.custom_minimum_size = Vector2(100, 32)
	cancel_btn.add_theme_font_override("font", _font)
	cancel_btn.add_theme_font_size_override("font_size", 14)
	cancel_btn.pressed.connect(func():
		if _card_detail_popup:
			_card_detail_popup.queue_free()
			_card_detail_popup = null
	)
	btn_row.add_child(cancel_btn)


func _show_equip_select_popup(panel, card_id, slot):
	if _card_equip_popup:
		_card_equip_popup.queue_free()
		_card_equip_popup = null

	# 在 card_detail_popup overlay 上叠一层
	var overlay = ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0, 0, 0, 0.15)
	panel.add_child(overlay)
	_card_equip_popup = overlay

	var popup = PanelContainer.new()
	var ps = StyleBoxFlat.new()
	ps.bg_color = Color(0.97, 0.97, 0.96)
	ps.border_color = UITheme.TEXT_MEDIUM
	ps.set_border_width_all(2)
	ps.set_corner_radius_all(6)
	ps.shadow_color = Color(0, 0, 0, 0.1)
	ps.shadow_size = 6
	ps.content_margin_left = 12
	ps.content_margin_right = 12
	ps.content_margin_top = 10
	ps.content_margin_bottom = 10
	popup.add_theme_stylebox_override("panel", ps)
	popup.custom_minimum_size = Vector2(300, 0)
	popup.set_anchors_preset(Control.PRESET_CENTER)
	popup.offset_left = -150
	popup.offset_right = 150
	popup.offset_top = -100
	popup.offset_bottom = 200
	overlay.add_child(popup)

	var pvb = VBoxContainer.new()
	pvb.add_theme_constant_override("separation", 4)
	popup.add_child(pvb)

	var title = Label.new()
	title.text = "选择%s" % ItemDataScript.get_type_name(slot)
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pvb.add_child(title)

	pvb.add_child(HSeparator.new())

	# "卸下" 选项
	var ceq = GameManager._get_card_equip(card_id)
	if ceq[slot] != "":
		var unequip_btn = Button.new()
		unequip_btn.text = "卸下当前装备"
		unequip_btn.custom_minimum_size = Vector2(260, 30)
		unequip_btn.add_theme_font_override("font", _font)
		unequip_btn.add_theme_font_size_override("font_size", 13)
		unequip_btn.pressed.connect(func():
			GameManager.unequip_item(slot, card_id)
			_card_equip_popup.queue_free()
			_card_equip_popup = null
			if _card_detail_popup:
				_card_detail_popup.queue_free()
				_card_detail_popup = null
			_rebuild_card_content(panel)
			_show_card_detail(panel, card_id)
			cards_changed.emit()
		)
		pvb.add_child(unequip_btn)

	# 列出该类型所有拥有的装备
	var any_item = false
	for item_id in GameManager.inventory:
		var item = ItemDataScript.get_item(item_id)
		if not item or item["type"] != slot:
			continue
		any_item = true
		var item_btn = Button.new()
		var rc = ItemDataScript.get_rarity_color(item["rarity"])
		var btn_text = "%s %s +%d" % [item["icon"], item["name"], item["power_bonus"]]
		# 检查是否已在其他卡上
		var on_card = GameManager.get_item_equipped_card(item_id)
		if on_card == card_id:
			btn_text += " (当前)"
		elif on_card != "":
			var on_card_data = CardDataScript.get_card(on_card)
			btn_text += " (在%s)" % (on_card_data["name"] if on_card_data else on_card)
		item_btn.text = btn_text
		item_btn.custom_minimum_size = Vector2(260, 30)
		item_btn.add_theme_font_override("font", _font)
		item_btn.add_theme_font_size_override("font_size", 13)
		var ibs = StyleBoxFlat.new()
		ibs.bg_color = Color(rc.r, rc.g, rc.b, 0.08)
		ibs.border_color = Color(rc.r, rc.g, rc.b, 0.4)
		ibs.set_border_width_all(1)
		ibs.set_corner_radius_all(4)
		ibs.content_margin_left = 6
		ibs.content_margin_right = 6
		item_btn.add_theme_stylebox_override("normal", ibs)
		if on_card == card_id:
			item_btn.disabled = true
		var iid = item_id
		item_btn.pressed.connect(func():
			GameManager.equip_item(iid, card_id)
			_card_equip_popup.queue_free()
			_card_equip_popup = null
			if _card_detail_popup:
				_card_detail_popup.queue_free()
				_card_detail_popup = null
			_rebuild_card_content(panel)
			_show_card_detail(panel, card_id)
			cards_changed.emit()
		)
		pvb.add_child(item_btn)

	if not any_item and ceq[slot] == "":
		var empty_lbl = Label.new()
		empty_lbl.text = "没有%s类装备" % ItemDataScript.get_type_name(slot)
		empty_lbl.add_theme_font_override("font", _font)
		empty_lbl.add_theme_font_size_override("font_size", 13)
		empty_lbl.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pvb.add_child(empty_lbl)

	pvb.add_child(HSeparator.new())
	var cancel_btn = Button.new()
	cancel_btn.text = "取消"
	cancel_btn.custom_minimum_size = Vector2(80, 28)
	cancel_btn.add_theme_font_override("font", _font)
	cancel_btn.add_theme_font_size_override("font_size", 13)
	cancel_btn.pressed.connect(func():
		if _card_equip_popup:
			_card_equip_popup.queue_free()
			_card_equip_popup = null
	)
	pvb.add_child(cancel_btn)



func _make_card_tile(card, owned, is_equipped, is_selected):
	var tier = card["tier"]
	var tc = CardDataScript.get_tier_color(tier)
	var has_frag = GameManager.fragments.get(card["fragment_id"], 0) > 0
	var revealed = owned or has_frag

	# 根据状态决定底色/边框
	var bg_c = UITheme.get_rarity_bg_color(tier)
	var bd_c = tc
	if not owned and not has_frag:
		bg_c = Color(0.84, 0.84, 0.83)
		bd_c = Color(0.6, 0.6, 0.58)
	elif not owned and has_frag:
		bg_c = Color(tc.r * 0.08 + 0.84, tc.g * 0.08 + 0.84, tc.b * 0.08 + 0.83)
		bd_c = Color(tc.r * 0.5 + 0.3, tc.g * 0.5 + 0.3, tc.b * 0.5 + 0.28)
	elif is_selected:
		bg_c = Color(0.96, 0.94, 0.88)
		bd_c = Color(0.8, 0.6, 0.1)

	var base = UITheme.make_card_tile_base(bg_c, bd_c)
	var btn = base["btn"]
	var vb = base["vbox"]
	if is_selected:
		base["style"].set_border_width_all(3)

	# 稀有度色条
	var strip = ColorRect.new()
	strip.custom_minimum_size = Vector2(0, 14)
	strip.color = Color(tc.r, tc.g, tc.b, 0.25) if revealed else Color(0.7, 0.7, 0.68, 0.2)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(strip)
	var tier_lbl = Label.new()
	tier_lbl.text = CardDataScript.get_tier_name(tier) if revealed else "?"
	tier_lbl.add_theme_font_override("font", _font)
	tier_lbl.add_theme_font_size_override("font_size", 10)
	tier_lbl.add_theme_color_override("font_color", tc if revealed else Color(0.55, 0.55, 0.52))
	tier_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tier_lbl.position = Vector2(0, 0)
	tier_lbl.size = Vector2(152, 14)
	tier_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(tier_lbl)

	# emoji 图标
	var icon_lbl = Label.new()
	icon_lbl.text = card["icon"] if revealed else "?"
	icon_lbl.add_theme_font_override("font", _font)
	icon_lbl.add_theme_font_size_override("font_size", 30)
	icon_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY if revealed else Color(0.5, 0.48, 0.44))
	icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(icon_lbl)

	# 名字
	var name_lbl = Label.new()
	name_lbl.text = card["name"] if revealed else "???"
	name_lbl.add_theme_font_override("font", _font)
	name_lbl.add_theme_font_size_override("font_size", 13)
	name_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY if revealed else Color(0.5, 0.5, 0.48))
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(name_lbl)

	if owned:
		var lv = GameManager.get_card_level(card["id"])
		# 棋力 + Lv + 装备 (合一行，同出战界面)
		var eq_count = 0
		var ceq = GameManager._get_card_equip(card["id"])
		for sl in ceq:
			if ceq[sl] != "":
				eq_count += 1
		var info_text = "Lv%d" % lv
		if eq_count > 0:
			info_text += "  🎒%d" % eq_count
		var info_lbl = Label.new()
		info_lbl.text = info_text
		info_lbl.add_theme_font_override("font", _font)
		info_lbl.add_theme_font_size_override("font_size", 10)
		info_lbl.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
		info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		info_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(info_lbl)

		# 属性条 (两段: 基础实色 + 装备半透明)
		if card.has("attrs"):
			var attr_sep = HSeparator.new()
			attr_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vb.add_child(attr_sep)

			var card_equip = GameManager._get_card_equip(card["id"])
			for akey in CardDataScript.ATTR_KEYS:
				var bv = CardDataScript.get_attrs_at_level(card, lv).get(akey, 50)
				var eb = 0
				for eslot in card_equip:
					var eid = card_equip[eslot]
					if eid != "":
						var eitem = ItemDataScript.get_item(eid)
						if eitem:
							var elv = GameManager.get_equipment_level(eid)
							var ebonus = ItemDataScript.get_equipment_attr_bonus(eitem, elv)
							eb += ebonus.get(akey, 0)
				UITheme.make_attr_bar(vb, CardDataScript.get_attr_name(akey), CardDataScript.get_attr_color(akey), bv, eb, 80, 8, 10)
		# 可升级指示
		if lv < CardDataScript.MAX_CARD_LEVEL:
			var up_cost = CardDataScript.get_upgrade_cost(lv)
			var sp_cost = CardDataScript.get_spirit_cost(lv)
			var fa = GameManager.fragments.get(card["fragment_id"], 0)
			if fa >= up_cost and GameManager.spirit_essence >= sp_cost:
				var up_lbl = Label.new()
				up_lbl.text = "⬆ 可升级"
				up_lbl.add_theme_font_override("font", _font)
				up_lbl.add_theme_font_size_override("font_size", 10)
				up_lbl.add_theme_color_override("font_color", UITheme.CLR_SPIRIT)
				up_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				up_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				vb.add_child(up_lbl)
	else:
		var frag_amt = GameManager.fragments.get(card["fragment_id"], 0)
		if frag_amt > 0:
			var frag_lbl = Label.new()
			frag_lbl.text = "碎片 %d/10" % frag_amt
			frag_lbl.add_theme_font_override("font", _font)
			frag_lbl.add_theme_font_size_override("font_size", 10)
			frag_lbl.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
			frag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			frag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vb.add_child(frag_lbl)
			# 可合成指示
			if frag_amt >= CardDataScript.FRAGMENTS_REQUIRED:
				var syn_lbl = Label.new()
				syn_lbl.text = "⬆ 可合成"
				syn_lbl.add_theme_font_override("font", _font)
				syn_lbl.add_theme_font_size_override("font_size", 10)
				syn_lbl.add_theme_color_override("font_color", UITheme.CLR_VICTORY)
				syn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				syn_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				vb.add_child(syn_lbl)

	# 出战标志 (显示在阵容中的位置)
	if is_equipped:
		var pos_idx = GameManager.default_battle_cards.find(card["id"])
		var pos_marks = ["①", "②", "③"]
		var eq_lbl = Label.new()
		eq_lbl.text = "%s助战" % pos_marks[pos_idx] if pos_idx >= 0 and pos_idx < 3 else "◆助战"
		eq_lbl.add_theme_font_override("font", _font)
		eq_lbl.add_theme_font_size_override("font_size", 10)
		eq_lbl.add_theme_color_override("font_color", UITheme.CLR_MODE)
		eq_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		eq_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(eq_lbl)

	return btn



func _show_frag_detail_popup(panel, frag_id):
	if _frag_popup:
		_frag_popup.queue_free()
		_frag_popup = null

	var card = CardDataScript.get_card_by_fragment(frag_id)
	if not card:
		return
	var tc = CardDataScript.get_tier_color(card["tier"])
	var bg = UITheme.get_rarity_bg_color(card["tier"])
	var owned = GameManager.owned_cards.has(card["id"])
	var frag_amt = GameManager.fragments.get(frag_id, 0)
	var required = CardDataScript.FRAGMENTS_REQUIRED

	var popup = _make_detail_popup(panel)
	_frag_popup = popup["overlay"]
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
				_frag_popup.queue_free()
				_frag_popup = null
				_rebuild_card_content(panel)
				cards_changed.emit()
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
				_frag_popup.queue_free()
				_frag_popup = null
				_rebuild_card_content(panel)
				cards_changed.emit()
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
			_frag_popup.queue_free()
			_frag_popup = null
			_rebuild_card_content(panel)
			cards_changed.emit()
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
				_frag_popup.queue_free()
				_frag_popup = null
				_rebuild_card_content(panel)
				cards_changed.emit()
			)
			btn_row.add_child(decompose_btn2)

	# 关闭
	var close_btn = Button.new()
	close_btn.text = "关闭"
	close_btn.custom_minimum_size = Vector2(80, 32)
	close_btn.add_theme_font_override("font", _font)
	close_btn.add_theme_font_size_override("font_size", 14)
	close_btn.pressed.connect(func():
		if _frag_popup:
			_frag_popup.queue_free()
			_frag_popup = null
	)
	btn_row.add_child(close_btn)


func _show_auto_decompose_popup(panel):
	if _frag_popup:
		_frag_popup.queue_free()
		_frag_popup = null

	var popup = _make_detail_popup(panel)
	_frag_popup = popup["overlay"]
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
		_frag_popup.queue_free()
		_frag_popup = null
		if gained > 0:
			GameManager._pending_notifications.append("自动分解碎片，获得 %d 精魄" % gained)
		_rebuild_card_content(panel)
		cards_changed.emit()
	)
	btn_row.add_child(confirm_btn)

	var cancel_btn = Button.new()
	cancel_btn.text = "取消"
	cancel_btn.custom_minimum_size = Vector2(100, 32)
	cancel_btn.add_theme_font_override("font", _font)
	cancel_btn.add_theme_font_size_override("font_size", 14)
	cancel_btn.pressed.connect(func():
		if _frag_popup:
			_frag_popup.queue_free()
			_frag_popup = null
	)
	btn_row.add_child(cancel_btn)

func _show_decompose_all_popup(panel):
	if _frag_popup:
		_frag_popup.queue_free()
		_frag_popup = null

	var popup = _make_detail_popup(panel)
	_frag_popup = popup["overlay"]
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
		_frag_popup.queue_free()
		_frag_popup = null
		if gained > 0:
			GameManager._pending_notifications.append("分解碎片，获得 %d 精魄" % gained)
		_rebuild_card_content(panel)
		cards_changed.emit()
	)
	btn_row.add_child(confirm_btn)

	var cancel_btn = Button.new()
	cancel_btn.text = "取消"
	cancel_btn.custom_minimum_size = Vector2(100, 32)
	cancel_btn.add_theme_font_override("font", _font)
	cancel_btn.add_theme_font_size_override("font_size", 14)
	cancel_btn.pressed.connect(func():
		if _frag_popup:
			_frag_popup.queue_free()
			_frag_popup = null
	)
	btn_row.add_child(cancel_btn)

	_refresh_preview.call()



func _make_detail_popup(parent_panel):
	var overlay = ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0, 0, 0, 0.2)
	parent_panel.add_child(overlay)
	var _ov = overlay
	overlay.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed:
			_ov.queue_free()
			if _card_detail_popup == _ov:
				_card_detail_popup = null
			if _frag_popup == _ov:
				_frag_popup = null
	)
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
	popup.mouse_filter = Control.MOUSE_FILTER_STOP
	var close_x = Button.new()
	close_x.text = "\u2715"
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
		if _card_detail_popup == _ov:
			_card_detail_popup = null
		if _frag_popup == _ov:
			_frag_popup = null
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


func _close():
	closed.emit()
	queue_free()
