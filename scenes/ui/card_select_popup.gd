# scenes/ui/card_select_popup.gd
# 通用选卡弹窗，支持普通对弈/棋魂塔/擂台/车轮战
# 使用: var popup = CardSelectPopup.new(); popup.setup_battle(...); add_child(popup)
extends CanvasLayer

const UITheme = preload("res://scripts/ui_theme.gd")
const CardDataScript = preload("res://scripts/card_data.gd")
const ItemDataScript = preload("res://scripts/item_data.gd")

signal cards_confirmed(selected_cards)
signal cancelled

var _selected = []
var _mode = "battle"        # "battle" / "tower" / "triple"
var _npc_card = null         # NPC card data dict (battle mode, 可null)
var _npc_attrs = null        # NPC attrs dict (battle mode, 可null)
var _triple_opponents = []   # triple mode: 3 NPC opponent info dicts
var _require_full = false    # 是否要求恰好3张
var _title_text = "选择助战棋魂"
var _bsel_rebuild_fn = null  # 实例变量存rebuild函数(避免lambda值捕获问题)

var _body_box = null
var _confirm_btn = null
var _owned_list = []


# ---- 公开接口 (只设参数，不访问场景树) ----

func setup_battle(npc_card_info = null, npc_attrs_info = null):
	_mode = "battle"
	_npc_card = npc_card_info
	_npc_attrs = npc_attrs_info
	_require_full = false
	_title_text = "选择助战棋魂"

func setup_tower():
	_mode = "tower"
	_npc_card = null
	_require_full = true
	_title_text = "选择助战棋魂"

func setup_triple(opponents_info):
	_mode = "triple"
	_npc_card = null
	_triple_opponents = opponents_info
	_require_full = false
	_title_text = "选择助战棋魂 · 车轮战"


# ---- 生命周期 ----

func _ready():
	layer = 20
	_load_presets()
	_prepare_owned_list()
	_build_ui()

func _load_presets():
	var gm = get_node("/root/GameManager")
	_selected = gm.default_battle_cards.filter(func(cid): return gm.owned_cards.has(cid))

func _prepare_owned_list():
	var gm = get_node("/root/GameManager")
	var tier_order = {"gold": 0, "purple": 1, "blue": 2, "green": 3, "white": 4}
	_owned_list = []
	for cid in gm.owned_cards:
		var card = CardDataScript.get_card(cid)
		if card:
			_owned_list.append(card)
	_owned_list.sort_custom(func(a, b):
		return tier_order.get(a["tier"], 5) < tier_order.get(b["tier"], 5)
	)


# ---- UI 构建 ----

func _build_ui():
	var _font = ThemeDB.fallback_font
	var gm = get_node("/root/GameManager")

	# 遮罩
	var overlay = ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = UITheme.BG_OVERLAY
	add_child(overlay)

	# 面板尺寸
	var pw = 880 if _mode != "triple" else 820
	var ph = 690 if _mode != "triple" else 620

	var ps = StyleBoxFlat.new()
	ps.bg_color = UITheme.BG_XUAN
	ps.border_color = UITheme.TEXT_HINT
	ps.set_border_width_all(2)
	ps.set_corner_radius_all(6)
	ps.content_margin_left = 16
	ps.content_margin_right = 16
	ps.content_margin_top = 12
	ps.content_margin_bottom = 12

	var panel = Panel.new()
	panel.add_theme_stylebox_override("panel", ps)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -pw / 2
	panel.offset_top = -ph / 2
	panel.offset_right = pw / 2
	panel.offset_bottom = ph / 2
	add_child(panel)

	var content_vbox = VBoxContainer.new()
	content_vbox.position = Vector2(16, 12)
	content_vbox.size = Vector2(pw - 32, ph - 24)
	content_vbox.add_theme_constant_override("separation", 6)
	panel.add_child(content_vbox)

	# 标题
	var title = Label.new()
	title.text = _title_text
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", UITheme.TEXT_TITLE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content_vbox.add_child(title)

	# 副标题 (仅triple)
	if _mode == "triple":
		var sub = Label.new()
		sub.text = "每局分配一位棋魂 · 点击卡牌添加或移除"
		sub.add_theme_font_override("font", _font)
		sub.add_theme_font_size_override("font_size", 12)
		sub.add_theme_color_override("font_color", Color(0.5, 0.45, 0.38))
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		content_vbox.add_child(sub)

	# 预设按钮行 (非triple)
	if _mode != "triple":
		var preset_hbox = HBoxContainer.new()
		preset_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
		preset_hbox.add_theme_constant_override("separation", 8)
		content_vbox.add_child(preset_hbox)

		for pi in range(3):
			var p = gm.battle_presets[pi]
			var p_btn = Button.new()
			p_btn.text = p.get("name", "阵容%d" % (pi + 1))
			p_btn.add_theme_font_override("font", _font)
			p_btn.add_theme_font_size_override("font_size", 13)
			p_btn.custom_minimum_size = Vector2(100, 28)
			var p_cards = p.get("cards", []).filter(func(cid2): return gm.owned_cards.has(cid2))
			var p_style = StyleBoxFlat.new()
			p_style.set_corner_radius_all(4)
			p_style.set_content_margin_all(4)
			if p_cards.size() > 0:
				p_style.bg_color = Color(0.88, 0.86, 0.82)
				p_style.border_color = UITheme.TEXT_HINT
			else:
				p_style.bg_color = Color(0.92, 0.91, 0.9)
				p_style.border_color = Color(0.75, 0.72, 0.66)
			p_style.set_border_width_all(1)
			p_btn.add_theme_stylebox_override("normal", p_style)
			p_btn.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
			p_btn.add_theme_color_override("font_hover_color", UITheme.TEXT_PRIMARY)
			p_btn.add_theme_color_override("font_pressed_color", UITheme.TEXT_PRIMARY)
			var _pidx = pi
			p_btn.pressed.connect(func():
				_selected.clear()
				for cc in p_cards:
					_selected.append(cc)
				_bsel_rebuild_fn.call()
			)
			preset_hbox.add_child(p_btn)

	content_vbox.add_child(HSeparator.new())

	# 内容区域 (expandable)
	_body_box = VBoxContainer.new()
	_body_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_box.add_theme_constant_override("separation", 6 if _mode != "triple" else 4)
	content_vbox.add_child(_body_box)

	# 确认按钮
	_confirm_btn = Button.new()
	_confirm_btn.text = "出战"
	_confirm_btn.add_theme_font_override("font", _font)
	_confirm_btn.add_theme_font_size_override("font_size", 18)
	_confirm_btn.custom_minimum_size = Vector2(200, 40)
	_confirm_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content_vbox.add_child(_confirm_btn)

	# 设置 rebuild 函数
	_bsel_rebuild_fn = func(): _rebuild_content()
	_rebuild_content()

	_confirm_btn.pressed.connect(func():
		_on_confirm()
	)


# ---- 内容重建 ----

func _rebuild_content():
	for ch in _body_box.get_children():
		ch.queue_free()

	if _mode == "triple":
		_build_triple_slots()
	else:
		_build_standard_slots()

	_body_box.add_child(HSeparator.new())

	_build_card_grid()

	if _require_full:
		_confirm_btn.disabled = _selected.size() < 3
	else:
		_confirm_btn.disabled = _selected.size() == 0


# ---- 标准槽位 (battle/tower: NPC卡+箭头+3拖拽槽) ----

func _build_standard_slots():
	var _font = ThemeDB.fallback_font

	var top_hbox = HBoxContainer.new()
	top_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	top_hbox.add_theme_constant_override("separation", 8)
	_body_box.add_child(top_hbox)

	# NPC 卡 (仅battle模式且有npc_card)
	if _npc_card:
		var npc_tile = _make_card_tile(_npc_card)
		npc_tile.disabled = true
		npc_tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var npc_s = StyleBoxFlat.new()
		npc_s.bg_color = UITheme.get_rarity_bg_color(_npc_card["tier"])
		npc_s.border_color = Color(0.6, 0.25, 0.2)
		npc_s.set_border_width_all(3)
		npc_s.set_corner_radius_all(6)
		npc_s.content_margin_left = 4
		npc_s.content_margin_right = 4
		npc_s.content_margin_top = 2
		npc_s.content_margin_bottom = 4
		npc_tile.add_theme_stylebox_override("normal", npc_s)
		npc_tile.add_theme_stylebox_override("disabled", npc_s)
		top_hbox.add_child(npc_tile)

	# 箭头
	if _npc_card:
		var arrow = Label.new()
		arrow.text = "→"
		arrow.add_theme_font_override("font", _font)
		arrow.add_theme_font_size_override("font_size", 28)
		arrow.add_theme_color_override("font_color", Color(0.5, 0.45, 0.35))
		arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		top_hbox.add_child(arrow)

	# 3个玩家槽位
	for i in range(3):
		var filled = i < _selected.size()
		var slot_btn = Button.new()
		slot_btn.custom_minimum_size = Vector2(160, 250)
		slot_btn.clip_text = false
		slot_btn.text = ""
		slot_btn.add_theme_font_override("font", _font)

		if filled:
			var cid = _selected[i]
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

				_build_card_content_in_slot(sv, card, cid)

				# 拖拽: 填充槽位可拖出
				var slot_idx = i
				var drag_cid = cid
				var drag_card_data = card
				var drag_slot_ref = slot_btn
				slot_btn.set_drag_forwarding(
					func(_at_pos): return null,
					func(_at_pos, data):
						return data is Dictionary and data.has("card_id") and get_node("/root/GameManager").owned_cards.has(data["card_id"]),
					func(_at_pos, data):
						_drop_on_slot(slot_idx, data)
				)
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
								var pv = _make_card_tile(drag_card_data)
								pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
								pv.modulate = Color(1, 1, 1, 0.85)
								pv.size = drag_slot_ref.size
								pv.position = -_ds["p"]
								w.add_child(pv)
								drag_slot_ref.force_drag({"card_id": drag_cid, "from_slot": slot_idx}, w)
							_ds["p"] = null
				)
				slot_btn.pressed.connect(func():
					if _selected.has(drag_cid):
						_selected.erase(drag_cid)
					_bsel_rebuild_fn.call()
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

			# 空槽可接收拖拽
			var slot_idx2 = i
			slot_btn.set_drag_forwarding(
				func(_at_pos): return null,
				func(_at_pos, data):
					return data is Dictionary and data.has("card_id") and get_node("/root/GameManager").owned_cards.has(data["card_id"]),
				func(_at_pos, data):
					_drop_on_slot(slot_idx2, data)
			)

		top_hbox.add_child(slot_btn)


# ---- 车轮战槽位 (triple: 3NPC+箭头+3点击槽) ----

func _build_triple_slots():
	var _font = ThemeDB.fallback_font

	var top_row = HBoxContainer.new()
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	top_row.add_theme_constant_override("separation", 6)
	_body_box.add_child(top_row)

	# 3个NPC卡
	for oi in range(mini(3, _triple_opponents.size())):
		var opp = _triple_opponents[oi]
		var npc_panel = Panel.new()
		npc_panel.custom_minimum_size = Vector2(105, 190)
		var ns = StyleBoxFlat.new()
		ns.bg_color = Color(0.94, 0.90, 0.85)
		ns.border_color = Color(0.6, 0.25, 0.2)
		ns.set_border_width_all(2)
		ns.set_corner_radius_all(4)
		ns.set_content_margin_all(4)
		npc_panel.add_theme_stylebox_override("panel", ns)
		top_row.add_child(npc_panel)

		var nv = VBoxContainer.new()
		nv.position = Vector2(4, 4)
		nv.size = Vector2(97, 182)
		nv.add_theme_constant_override("separation", 1)
		npc_panel.add_child(nv)

		var n_board = Label.new()
		n_board.text = "棋盘 %d" % (oi + 1)
		n_board.add_theme_font_override("font", _font)
		n_board.add_theme_font_size_override("font_size", 9)
		n_board.add_theme_color_override("font_color", Color(0.5, 0.45, 0.35))
		n_board.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nv.add_child(n_board)

		var n_name = Label.new()
		n_name.text = opp.get("name", "???")
		n_name.add_theme_font_override("font", _font)
		n_name.add_theme_font_size_override("font_size", 13)
		n_name.add_theme_color_override("font_color", Color(0.6, 0.2, 0.15))
		n_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nv.add_child(n_name)

		var opp_attrs = opp.get("attrs", {})
		var opp_avg = 0
		if opp_attrs.size() > 0:
			var total = 0
			for akey in CardDataScript.ATTR_KEYS:
				total += opp_attrs.get(akey, 0)
			opp_avg = int(total / 5.0)
		else:
			opp_avg = opp.get("power", 50)
		var n_pow = Label.new()
		n_pow.text = "能力 %d" % opp_avg
		n_pow.add_theme_font_override("font", _font)
		n_pow.add_theme_font_size_override("font_size", 11)
		n_pow.add_theme_color_override("font_color", Color(0.4, 0.35, 0.28))
		n_pow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nv.add_child(n_pow)

		var n_sep = HSeparator.new()
		n_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nv.add_child(n_sep)

		for akey in CardDataScript.ATTR_KEYS:
			var aname = CardDataScript.get_attr_name(akey)
			var aval = opp_attrs.get(akey, opp.get("power", 50))
			var a_lbl = Label.new()
			a_lbl.text = "%s  %d" % [aname, aval]
			a_lbl.add_theme_font_override("font", _font)
			a_lbl.add_theme_font_size_override("font_size", 11)
			a_lbl.add_theme_color_override("font_color", Color(0.5, 0.35, 0.25))
			a_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nv.add_child(a_lbl)

	# 箭头
	var arrow = Label.new()
	arrow.text = "→"
	arrow.add_theme_font_override("font", _font)
	arrow.add_theme_font_size_override("font_size", 28)
	arrow.add_theme_color_override("font_color", Color(0.5, 0.45, 0.35))
	arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_row.add_child(arrow)

	# 3个玩家槽位 (click-only)
	for si in range(3):
		var filled = si < _selected.size()
		var slot_btn = Button.new()
		slot_btn.custom_minimum_size = Vector2(105, 190)
		slot_btn.clip_text = false
		slot_btn.text = ""
		slot_btn.add_theme_font_override("font", _font)

		if filled:
			var cid = _selected[si]
			var card = CardDataScript.get_card(cid)
			if card:
				var tc = CardDataScript.get_tier_color(card["tier"])
				var sbs = StyleBoxFlat.new()
				sbs.bg_color = Color(0.96, 0.95, 0.93)
				sbs.border_color = tc
				sbs.set_border_width_all(2)
				sbs.set_corner_radius_all(4)
				sbs.set_content_margin_all(4)
				slot_btn.add_theme_stylebox_override("normal", sbs)
				var sbs_h = sbs.duplicate()
				sbs_h.bg_color = sbs_h.bg_color.darkened(0.05)
				slot_btn.add_theme_stylebox_override("hover", sbs_h)
				slot_btn.add_theme_stylebox_override("pressed", sbs)

				var sv = VBoxContainer.new()
				sv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				sv.add_theme_constant_override("separation", 1)
				sv.mouse_filter = Control.MOUSE_FILTER_IGNORE
				slot_btn.add_child(sv)

				var s_board = Label.new()
				s_board.text = "棋盘 %d" % (si + 1)
				s_board.add_theme_font_override("font", _font)
				s_board.add_theme_font_size_override("font_size", 9)
				s_board.add_theme_color_override("font_color", Color(0.5, 0.45, 0.35))
				s_board.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				s_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
				sv.add_child(s_board)

				var s_icon = Label.new()
				s_icon.text = card["icon"]
				s_icon.add_theme_font_override("font", _font)
				s_icon.add_theme_font_size_override("font_size", 22)
				s_icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				s_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
				sv.add_child(s_icon)

				var s_name = Label.new()
				s_name.text = card["name"]
				s_name.add_theme_font_override("font", _font)
				s_name.add_theme_font_size_override("font_size", 12)
				s_name.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
				s_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				s_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
				sv.add_child(s_name)

				var lv = get_node("/root/GameManager").get_card_level(cid)
				var s_lv = Label.new()
				s_lv.text = "Lv%d" % lv
				s_lv.add_theme_font_override("font", _font)
				s_lv.add_theme_font_size_override("font_size", 10)
				s_lv.add_theme_color_override("font_color", Color(0.4, 0.38, 0.32))
				s_lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				s_lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
				sv.add_child(s_lv)

				var s_sep = HSeparator.new()
				s_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
				sv.add_child(s_sep)

				var lv_attrs = CardDataScript.get_attrs_at_level(card, lv)
				var eq = get_node("/root/GameManager")._get_card_equip(cid)
				for akey in CardDataScript.ATTR_KEYS:
					var bv = lv_attrs.get(akey, 0)
					var eb = 0
					for eslot in eq:
						var eid = eq[eslot]
						if eid != "":
							var eitem = ItemDataScript.get_item(eid)
							if eitem:
								var elv = get_node("/root/GameManager").get_equipment_level(eid)
								var ebonus = ItemDataScript.get_equipment_attr_bonus(eitem, elv)
								eb += ebonus.get(akey, 0)
					var aname = CardDataScript.get_attr_name(akey)
					var a_lbl = Label.new()
					if eb > 0:
						a_lbl.text = "%s %d+%d" % [aname, bv, eb]
					else:
						a_lbl.text = "%s  %d" % [aname, bv]
					a_lbl.add_theme_font_override("font", _font)
					a_lbl.add_theme_font_size_override("font_size", 11)
					a_lbl.add_theme_color_override("font_color", Color(0.2, 0.45, 0.35))
					a_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
					a_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
					sv.add_child(a_lbl)

				var _cid_ref = cid
				slot_btn.pressed.connect(func():
					_selected.erase(_cid_ref)
					_bsel_rebuild_fn.call()
				)
			else:
				filled = false

		if not filled:
			var empty_s = StyleBoxFlat.new()
			empty_s.bg_color = Color(0.92, 0.91, 0.9)
			empty_s.border_color = Color(0.7, 0.68, 0.62)
			empty_s.set_border_width_all(2)
			empty_s.set_corner_radius_all(4)
			slot_btn.add_theme_stylebox_override("normal", empty_s)
			var empty_h = empty_s.duplicate()
			empty_h.border_color = Color(0.5, 0.45, 0.35)
			slot_btn.add_theme_stylebox_override("hover", empty_h)

			var sv2 = VBoxContainer.new()
			sv2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			sv2.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot_btn.add_child(sv2)

			var s_board2 = Label.new()
			s_board2.text = "棋盘 %d" % (si + 1)
			s_board2.add_theme_font_override("font", _font)
			s_board2.add_theme_font_size_override("font_size", 10)
			s_board2.add_theme_color_override("font_color", Color(0.5, 0.45, 0.35))
			s_board2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			s_board2.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sv2.add_child(s_board2)

			var plus_lbl = Label.new()
			plus_lbl.text = "+"
			plus_lbl.add_theme_font_override("font", _font)
			plus_lbl.add_theme_font_size_override("font_size", 36)
			plus_lbl.add_theme_color_override("font_color", Color(0.7, 0.68, 0.62))
			plus_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			plus_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			plus_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
			plus_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sv2.add_child(plus_lbl)

		top_row.add_child(slot_btn)


# ---- 卡牌网格 ----

func _build_card_grid():
	var _font = ThemeDB.fallback_font
	var is_triple = _mode == "triple"

	var card_scroll = ScrollContainer.new()
	card_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_box.add_child(card_scroll)

	if not is_triple:
		# 标准模式: 带drop_zone包装
		var drop_zone = PanelContainer.new()
		var dz_style = StyleBoxEmpty.new()
		drop_zone.add_theme_stylebox_override("panel", dz_style)
		drop_zone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		drop_zone.set_drag_forwarding(
			func(_at_pos): return null,
			func(_at_pos, data):
				return data is Dictionary and data.has("from_slot"),
			func(_at_pos, data):
				if _selected.has(data["card_id"]):
					_selected.erase(data["card_id"])
				_bsel_rebuild_fn.call()
		)
		card_scroll.add_child(drop_zone)

		var grid = GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		drop_zone.add_child(grid)

		for card in _owned_list:
			var cid = card["id"]
			var in_sel = _selected.has(cid)
			var tile = _make_card_tile(card)
			if in_sel:
				tile.modulate = Color(1, 1, 1, 0.35)

			var drag_card = card
			var drag_tile = tile
			tile.set_drag_forwarding(
				func(_at_pos): return null,
				func(_at_pos, data):
					return data is Dictionary and data.has("from_slot"),
				func(_at_pos, data):
					if _selected.has(data["card_id"]):
						_selected.erase(data["card_id"])
					_bsel_rebuild_fn.call()
			)
			if not in_sel:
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
							var pv = _make_card_tile(drag_card)
							pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
							pv.modulate = Color(1, 1, 1, 0.85)
							pv.size = drag_tile.size
							pv.position = -_ds["p"]
							w.add_child(pv)
							drag_tile.force_drag({"card_id": cid}, w)
							_ds["p"] = null
				)
			tile.pressed.connect(func():
				if _selected.has(cid):
					_selected.erase(cid)
				elif _selected.size() < 3:
					_selected.append(cid)
				_bsel_rebuild_fn.call()
			)
			grid.add_child(tile)
	else:
		# 车轮战模式: 紧凑瓷砖 + 6列
		var grid = GridContainer.new()
		grid.columns = 6
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		card_scroll.add_child(grid)

		for card in _owned_list:
			var cid = card["id"]
			var in_sel = _selected.has(cid)
			var tile = _make_compact_tile(card, in_sel)
			tile.pressed.connect(func():
				if _selected.has(cid):
					_selected.erase(cid)
				elif _selected.size() < 3:
					_selected.append(cid)
				_bsel_rebuild_fn.call()
			)
			grid.add_child(tile)


# ---- 槽位内卡牌内容 (标准模式) ----

func _build_card_content_in_slot(sv, card, cid):
	var _font = ThemeDB.fallback_font
	var tc = CardDataScript.get_tier_color(card["tier"])
	var gm = get_node("/root/GameManager")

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

	var lv = gm.get_card_level(cid)
	var s_prof = Label.new()
	s_prof.text = "Lv%d" % lv
	s_prof.add_theme_font_override("font", _font)
	s_prof.add_theme_font_size_override("font_size", 10)
	s_prof.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	s_prof.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s_prof.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sv.add_child(s_prof)

	# 属性条
	if card.has("attrs"):
		var attr_sep = HSeparator.new()
		attr_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sv.add_child(attr_sep)
		var card_equip = gm._get_card_equip(cid)
		for akey in CardDataScript.ATTR_KEYS:
			var bv = CardDataScript.get_attrs_at_level(card, lv).get(akey, 50)
			var eb = 0
			for eslot in card_equip:
				var eid = card_equip[eslot]
				if eid != "":
					var eitem = ItemDataScript.get_item(eid)
					if eitem:
						var elv = gm.get_equipment_level(eid)
						var ebonus = ItemDataScript.get_equipment_attr_bonus(eitem, elv)
						eb += ebonus.get(akey, 0)
			UITheme.make_attr_bar(sv, CardDataScript.get_attr_name(akey), CardDataScript.get_attr_color(akey), bv, eb, 80, 8, 10)


# ---- 卡牌瓷砖 (标准 160x250) ----

func _make_card_tile(card):
	var tier = card["tier"]
	var tc = CardDataScript.get_tier_color(tier)
	var base = UITheme.make_card_tile_base(UITheme.get_rarity_bg_color(tier), tc)
	_build_card_content_in_slot(base["vbox"], card, card["id"])
	return base["btn"]


# ---- 紧凑瓷砖 (车轮战 115x48) ----

func _make_compact_tile(card, in_sel):
	var _font = ThemeDB.fallback_font
	var tile = Button.new()
	tile.custom_minimum_size = Vector2(115, 48)
	tile.add_theme_font_override("font", _font)
	tile.clip_text = true

	var tc = CardDataScript.get_tier_color(card["tier"])
	var ts = StyleBoxFlat.new()
	ts.set_corner_radius_all(4)
	ts.set_content_margin_all(3)
	ts.set_border_width_all(1)
	if in_sel:
		ts.bg_color = Color(0.88, 0.87, 0.85, 0.5)
		ts.border_color = Color(tc.r, tc.g, tc.b, 0.3)
		tile.modulate = Color(1, 1, 1, 0.4)
	else:
		ts.bg_color = Color(0.96, 0.95, 0.93)
		ts.border_color = tc
	tile.add_theme_stylebox_override("normal", ts)
	var ts_h = ts.duplicate()
	ts_h.bg_color = ts_h.bg_color.darkened(0.05)
	tile.add_theme_stylebox_override("hover", ts_h)
	tile.add_theme_stylebox_override("pressed", ts)

	var tv = VBoxContainer.new()
	tv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_theme_constant_override("separation", 0)
	tile.add_child(tv)

	var t_name = Label.new()
	t_name.text = "%s %s" % [card["icon"], card["name"]]
	t_name.add_theme_font_override("font", _font)
	t_name.add_theme_font_size_override("font_size", 11)
	t_name.add_theme_color_override("font_color", tc)
	t_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(t_name)

	var card_lv = get_node("/root/GameManager").get_card_level(card["id"])
	var t_info = Label.new()
	t_info.text = "Lv%d" % card_lv
	t_info.add_theme_font_override("font", _font)
	t_info.add_theme_font_size_override("font_size", 9)
	t_info.add_theme_color_override("font_color", Color(0.4, 0.38, 0.32))
	t_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(t_info)

	return tile


# ---- 拖拽放置 ----

func _drop_on_slot(slot_idx, data):
	var card_id = data["card_id"]
	var from_slot = data.get("from_slot", -1)
	if from_slot < 0:
		var old_idx = _selected.find(card_id)
		if old_idx >= 0:
			from_slot = old_idx
	if from_slot >= 0 and from_slot < _selected.size():
		if slot_idx < _selected.size():
			var tmp = _selected[slot_idx]
			_selected[slot_idx] = _selected[from_slot]
			_selected[from_slot] = tmp
		else:
			_selected.erase(card_id)
			_selected.append(card_id)
	else:
		if slot_idx >= _selected.size():
			_selected.append(card_id)
		else:
			_selected[slot_idx] = card_id
		while _selected.size() > 3:
			_selected.pop_back()
	if _bsel_rebuild_fn:
		_bsel_rebuild_fn.call()


# ---- 确认/取消 ----

func _on_confirm():
	var result = _selected.duplicate()
	# 确保tower模式恰好3张
	if _require_full:
		while result.size() < 3:
			if result.size() > 0:
				result.append(result[0])
			else:
				break
	cards_confirmed.emit(result)
	queue_free()

func _on_cancel():
	cancelled.emit()
	queue_free()
