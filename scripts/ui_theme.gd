# scripts/ui_theme.gd
# 全局 UI 样式工厂，所有场景复用
# 使用方式: const UITheme = preload("res://scripts/ui_theme.gd")

# ========== 调色板 ==========
# 背景层
const BG_XUAN       = Color(0.95, 0.96, 0.94)      # 宣纸底色
const BG_PANEL      = Color(0.97, 0.95, 0.92, 0.97) # 面板底色（微暖）
const BG_CARD       = Color(0.99, 0.97, 0.94)       # 卡片底色
const BG_OVERLAY    = Color(0, 0, 0, 0.45)          # 弹窗遮罩
const BG_HOVER      = Color(0.93, 0.91, 0.87)       # 悬停底色
const BG_SELECTED   = Color(0.88, 0.86, 0.80)       # 选中底色
const BG_PANEL_ALT  = Color(0.94, 0.94, 0.93)       # 备选面板底色
const BG_SECTION    = Color(0.9, 0.89, 0.87)        # 区块底色
const BG_RARITY_PURPLE = Color(0.95, 0.92, 0.97)    # 紫卡底色
const BG_RARITY_GREEN  = Color(0.92, 0.96, 0.92)    # 绿卡底色
const BG_RARITY_BLUE   = Color(0.92, 0.94, 0.97)    # 蓝卡底色
const BG_RARITY_GOLD   = Color(0.97, 0.95, 0.91)    # 金卡底色

# 文字层
const TEXT_TITLE     = Color(0.45, 0.32, 0.12)       # 浓墨标题
const TEXT_PRIMARY   = Color(0.20, 0.18, 0.15)       # 正文墨色
const TEXT_SECONDARY = Color(0.45, 0.42, 0.36)       # 次要文字
const TEXT_MEDIUM    = Color(0.3, 0.28, 0.22)        # 中等墨色
const TEXT_DARK_INK  = Color(0.15, 0.12, 0.08)       # 浓墨/回合提示
const TEXT_NPC       = Color(0.5, 0.35, 0.15)        # NPC对白暖棕
const TEXT_HINT      = Color(0.60, 0.56, 0.48)       # 提示淡墨
const TEXT_INVERSE   = Color(0.88, 0.92, 0.9)        # 深色背景上的浅色字

# 功能色
const CLR_VICTORY    = Color(0.1, 0.55, 0.15)        # 胜利绿
const CLR_DEFEAT     = Color(0.7, 0.15, 0.15)        # 失败红
const CLR_GOLD       = Color(0.6, 0.45, 0.1)         # 金色/成就
const CLR_ACCENT     = Color(0.25, 0.42, 0.58)       # 靛蓝强调
const CLR_MODE       = Color(0.15, 0.45, 0.2)        # 模式标签深绿
const CLR_INTERVENE  = Color(0.2, 0.25, 0.55)        # 介入标签深靛蓝
const CLR_WARNING    = Color(0.6, 0.2, 0.15)         # 警告/提示深橙
const CLR_ERROR      = Color(0.7, 0.15, 0.1)         # 错误红
const CLR_SPIRIT     = Color(0.5, 0.2, 0.65)         # 精魄紫色
const CLR_PRICE      = Color(0.55, 0.4, 0.18)        # 价格金色

# 稀有度色
const RARITY_WHITE   = Color(0.55, 0.52, 0.48)
const RARITY_GREEN   = Color(0.20, 0.55, 0.25)
const RARITY_BLUE    = Color(0.20, 0.38, 0.65)
const RARITY_PURPLE  = Color(0.50, 0.22, 0.60)
const RARITY_GOLD_BG = Color(0.65, 0.50, 0.15)

# 边框/分隔线
const BORDER_LIGHT   = Color(0.78, 0.74, 0.66, 0.5)  # 淡边框
const BORDER_MEDIUM  = Color(0.62, 0.56, 0.45, 0.6)  # 中等边框
const BORDER_DARK    = Color(0.45, 0.38, 0.28, 0.7)  # 深边框
const BORDER_HIGHLIGHT = Color(0.87, 0.72, 0.47)     # 高亮/金色边框
const SEPARATOR      = Color(0.75, 0.70, 0.62, 0.4)  # 分隔线

# ========== 字号体系 ==========
const FONT_TITLE_L   = 32   # 大标题（页面标题）
const FONT_TITLE_M   = 24   # 中标题（区块标题）
const FONT_TITLE_S   = 20   # 小标题（卡片标题）
const FONT_BODY      = 16   # 正文
const FONT_CAPTION   = 14   # 注释/次要
const FONT_SMALL     = 12   # 极小文字

# ========== 间距体系 ==========
const SPACING_XL     = 24
const SPACING_L      = 16
const SPACING_M      = 12
const SPACING_S      = 8
const SPACING_XS     = 4

# ========== 圆角 ==========
const RADIUS_L       = 12   # 大面板
const RADIUS_M       = 8    # 卡片/按钮
const RADIUS_S       = 4    # 小元素


# ========== StyleBox 工厂方法 ==========

static func make_panel_style():
	# 主面板样式：宣纸底+淡边框+圆角+阴影
	var s = StyleBoxFlat.new()
	s.bg_color = BG_PANEL
	s.set_corner_radius_all(RADIUS_L)
	s.border_color = BORDER_MEDIUM
	s.set_border_width_all(2)
	s.shadow_color = Color(0, 0, 0, 0.08)
	s.shadow_size = 6
	s.shadow_offset = Vector2(2, 3)
	s.set_content_margin_all(SPACING_L)
	return s

static func make_card_style(rarity_color = null):
	# 卡片样式：浅底+细边框+顶部色带
	var s = StyleBoxFlat.new()
	s.bg_color = BG_CARD
	s.set_corner_radius_all(RADIUS_M)
	s.border_color = BORDER_LIGHT
	s.set_border_width_all(1)
	if rarity_color:
		s.border_width_top = 3
		s.border_color = rarity_color
	s.set_content_margin_all(SPACING_M)
	s.content_margin_top = SPACING_L if rarity_color else SPACING_M
	return s

static func make_button_style_normal():
	# 墨色按钮（正常态）
	var s = StyleBoxFlat.new()
	s.bg_color = Color(0.18, 0.20, 0.24)
	s.set_corner_radius_all(RADIUS_M)
	s.set_content_margin_all(SPACING_S)
	s.content_margin_left = SPACING_L
	s.content_margin_right = SPACING_L
	return s

static func make_button_style_hover():
	var s = make_button_style_normal()
	s.bg_color = Color(0.28, 0.30, 0.36)
	return s

static func make_button_style_pressed():
	var s = make_button_style_normal()
	s.bg_color = Color(0.12, 0.14, 0.18)
	return s

static func make_button_style_disabled():
	var s = StyleBoxFlat.new()
	s.bg_color = Color(0.78, 0.76, 0.72)
	s.set_corner_radius_all(RADIUS_M)
	s.set_content_margin_all(SPACING_S)
	s.content_margin_left = SPACING_L
	s.content_margin_right = SPACING_L
	return s

static func make_flat_button_normal():
	# 透明按钮（文字按钮/标签按钮）
	var s = StyleBoxFlat.new()
	s.bg_color = Color(0, 0, 0, 0)
	s.set_corner_radius_all(RADIUS_S)
	s.set_content_margin_all(SPACING_XS)
	return s

static func make_flat_button_hover():
	var s = StyleBoxFlat.new()
	s.bg_color = BG_HOVER
	s.set_corner_radius_all(RADIUS_S)
	s.set_content_margin_all(SPACING_XS)
	return s

static func make_section_separator():
	# 水墨分隔线样式
	var s = StyleBoxFlat.new()
	s.bg_color = SEPARATOR
	s.set_content_margin_all(0)
	return s

static func make_input_style():
	# 输入框样式
	var s = StyleBoxFlat.new()
	s.bg_color = Color(1, 1, 1, 0.6)
	s.set_corner_radius_all(RADIUS_S)
	s.border_color = BORDER_MEDIUM
	s.set_border_width_all(1)
	s.set_content_margin_all(SPACING_S)
	return s

static func make_tab_active():
	var s = StyleBoxFlat.new()
	s.bg_color = BG_PANEL
	s.set_corner_radius_all(0)
	s.corner_radius_top_left = RADIUS_M
	s.corner_radius_top_right = RADIUS_M
	s.border_color = BORDER_MEDIUM
	s.border_width_top = 2
	s.border_width_left = 2
	s.border_width_right = 2
	s.border_width_bottom = 0
	s.set_content_margin_all(SPACING_S)
	return s

static func make_tab_inactive():
	var s = StyleBoxFlat.new()
	s.bg_color = Color(0.88, 0.86, 0.82)
	s.set_corner_radius_all(0)
	s.corner_radius_top_left = RADIUS_M
	s.corner_radius_top_right = RADIUS_M
	s.border_color = BORDER_LIGHT
	s.set_border_width_all(1)
	s.set_content_margin_all(SPACING_S)
	return s


# ========== 组件工厂方法 ==========

static func make_title_label(text, size = FONT_TITLE_M, color = TEXT_TITLE):
	var label = Label.new()
	label.text = text
	label.add_theme_font_override("font", ThemeDB.fallback_font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label

static func make_body_label(text, color = TEXT_PRIMARY):
	var label = Label.new()
	label.text = text
	label.add_theme_font_override("font", ThemeDB.fallback_font)
	label.add_theme_font_size_override("font_size", FONT_BODY)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

static func make_caption_label(text, color = TEXT_SECONDARY):
	var label = Label.new()
	label.text = text
	label.add_theme_font_override("font", ThemeDB.fallback_font)
	label.add_theme_font_size_override("font_size", FONT_CAPTION)
	label.add_theme_color_override("font_color", color)
	return label

static func make_ink_button(text, callback = null):
	# 创建墨色主按钮
	var btn = Button.new()
	btn.text = text
	btn.add_theme_font_override("font", ThemeDB.fallback_font)
	btn.add_theme_font_size_override("font_size", FONT_BODY)
	btn.add_theme_color_override("font_color", TEXT_INVERSE)
	btn.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	btn.add_theme_color_override("font_pressed_color", TEXT_INVERSE)
	btn.add_theme_color_override("font_disabled_color", Color(0.5, 0.48, 0.45))
	btn.add_theme_stylebox_override("normal", make_button_style_normal())
	btn.add_theme_stylebox_override("hover", make_button_style_hover())
	btn.add_theme_stylebox_override("pressed", make_button_style_pressed())
	btn.add_theme_stylebox_override("disabled", make_button_style_disabled())
	btn.custom_minimum_size = Vector2(0, 40)
	if callback:
		btn.pressed.connect(callback)
	return btn

static func make_flat_button(text, callback = null):
	# 创建透明文字按钮
	var btn = Button.new()
	btn.text = text
	btn.add_theme_font_override("font", ThemeDB.fallback_font)
	btn.add_theme_font_size_override("font_size", FONT_BODY)
	btn.add_theme_color_override("font_color", CLR_ACCENT)
	btn.add_theme_color_override("font_hover_color", TEXT_TITLE)
	btn.add_theme_stylebox_override("normal", make_flat_button_normal())
	btn.add_theme_stylebox_override("hover", make_flat_button_hover())
	btn.add_theme_stylebox_override("pressed", make_flat_button_normal())
	if callback:
		btn.pressed.connect(callback)
	return btn

static func make_hseparator():
	# 水墨风分隔线
	var sep = HSeparator.new()
	sep.add_theme_stylebox_override("separator", make_section_separator())
	sep.add_theme_constant_override("separation", SPACING_M)
	return sep

static func make_spacer(height = SPACING_M):
	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(0, height)
	return spacer

static func make_scroll_container(min_size = Vector2(0, 300)):
	# 带样式的滚动容器
	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = min_size
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	return scroll

static func make_overlay_bg(callback = null):
	# 弹窗半透明遮罩（点击可关闭）
	var bg = ColorRect.new()
	bg.color = BG_OVERLAY
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	if callback:
		bg.gui_input.connect(func(event):
			if event is InputEventMouseButton and event.pressed:
				callback.call()
		)
	return bg

static func make_close_button(callback):
	# 右上角关闭按钮 (匹配 _add_close_x 样式)
	var btn = Button.new()
	btn.text = "\u2715"
	btn.add_theme_font_override("font", ThemeDB.fallback_font)
	btn.add_theme_font_size_override("font_size", 18)
	btn.add_theme_color_override("font_color", TEXT_MEDIUM)
	btn.add_theme_color_override("font_hover_color", CLR_ERROR)
	var s_normal = StyleBoxFlat.new()
	s_normal.bg_color = Color(0, 0, 0, 0)
	s_normal.set_content_margin_all(0)
	btn.add_theme_stylebox_override("normal", s_normal)
	var s_hover = StyleBoxFlat.new()
	s_hover.bg_color = Color(0.7, 0.15, 0.1, 0.15)
	s_hover.set_corner_radius_all(RADIUS_S)
	s_hover.set_content_margin_all(0)
	btn.add_theme_stylebox_override("hover", s_hover)
	btn.add_theme_stylebox_override("pressed", s_hover)
	btn.custom_minimum_size = Vector2(32, 32)
	btn.pressed.connect(callback)
	return btn

static func get_rarity_color(rarity):
	match rarity:
		"white": return RARITY_WHITE
		"green": return RARITY_GREEN
		"blue": return RARITY_BLUE
		"purple": return RARITY_PURPLE
		"gold": return RARITY_GOLD_BG
		_: return BORDER_LIGHT


static func get_rarity_bg_color(rarity):
	match rarity:
		"green": return BG_RARITY_GREEN
		"blue": return BG_RARITY_BLUE
		"purple": return BG_RARITY_PURPLE
		"gold": return BG_RARITY_GOLD
		_: return BG_CARD


static func make_attr_bar(parent, attr_name, attr_color, base_lv, equip_bonus, bar_w, bar_h, font_size):
	var f = ThemeDB.fallback_font
	var arow = HBoxContainer.new()
	arow.add_theme_constant_override("separation", 4)
	arow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(arow)
	var aname = Label.new()
	aname.text = attr_name
	aname.add_theme_font_override("font", f)
	aname.add_theme_font_size_override("font_size", font_size)
	aname.add_theme_color_override("font_color", TEXT_MEDIUM)
	aname.custom_minimum_size = Vector2(28 if font_size <= 10 else 36, 0)
	aname.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arow.add_child(aname)
	var bar_wrap = Control.new()
	bar_wrap.custom_minimum_size = Vector2(bar_w, bar_h)
	bar_wrap.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bar_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arow.add_child(bar_wrap)
	var bar_bg = ColorRect.new()
	bar_bg.position = Vector2(0, 0)
	bar_bg.size = Vector2(bar_w, bar_h)
	bar_bg.color = Color(0.88, 0.87, 0.85)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_wrap.add_child(bar_bg)
	var base_capped = min(99, base_lv)
	var base_w = float(base_capped) / 99.0 * bar_w
	var bar_base = ColorRect.new()
	bar_base.position = Vector2(0, 0)
	bar_base.size = Vector2(base_w, bar_h)
	bar_base.color = attr_color
	bar_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_wrap.add_child(bar_base)
	if equip_bonus > 0 and base_capped < 99:
		var equip_w = float(min(equip_bonus, 99 - base_capped)) / 99.0 * bar_w
		var bar_eq = ColorRect.new()
		bar_eq.position = Vector2(base_w, 0)
		bar_eq.size = Vector2(equip_w, bar_h)
		bar_eq.color = Color(attr_color.r, attr_color.g, attr_color.b, 0.35)
		bar_eq.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar_wrap.add_child(bar_eq)
	var aval = Label.new()
	if equip_bonus > 0:
		aval.text = "%d+%d" % [base_lv, equip_bonus]
	else:
		aval.text = str(base_lv)
	aval.add_theme_font_override("font", f)
	aval.add_theme_font_size_override("font_size", font_size)
	aval.add_theme_color_override("font_color", TEXT_PRIMARY)
	aval.custom_minimum_size = Vector2(20 if font_size <= 10 else 24, 0)
	aval.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arow.add_child(aval)


## 卡牌瓷砖按钮骨架 (160x250 默认, 品质底色+品质边框+VBox)
## 返回 {"btn": Button, "vbox": VBoxContainer, "style": StyleBoxFlat}
static func make_card_tile_base(bg_color, border_color, tile_w = 160, tile_h = 250):
	var btn = Button.new()
	btn.custom_minimum_size = Vector2(tile_w, tile_h)
	btn.clip_text = false
	btn.text = ""
	var style = StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = border_color
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 2
	style.content_margin_bottom = 4
	btn.add_theme_stylebox_override("normal", style)
	var hover_s = style.duplicate()
	hover_s.bg_color = hover_s.bg_color.darkened(0.05)
	btn.add_theme_stylebox_override("hover", hover_s)
	var vb = VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.add_theme_constant_override("separation", 1)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(vb)
	return {"btn": btn, "vbox": vb, "style": style}
