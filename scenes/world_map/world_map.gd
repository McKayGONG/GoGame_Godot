extends Node2D

## 水墨风格世界地图 — 替代线性章节选择

const StoryDataScript = preload("res://scripts/story_data.gd")
const QuestDataScript = preload("res://scripts/quest_data.gd")
const CardDataScript = preload("res://scripts/card_data.gd")
const InkWash = preload("res://scripts/ink_wash.gd")
const UITheme = preload("res://scripts/ui_theme.gd")
const CardSelectPopup = preload("res://scenes/ui/card_select_popup.gd")
const ShopPanel = preload("res://scenes/ui/shop_panel.gd")
const GachaPanel = preload("res://scenes/ui/gacha_panel.gd")
const ProfilePanel = preload("res://scenes/ui/profile_panel.gd")
const GamblingSetup = preload("res://scenes/ui/gambling_setup.gd")

# ---- 地图节点数据 ----
var map_nodes = [
	{"id": "ch1", "label": "初入江湖", "region": "京城", "pos": Vector2(200, 140)},
	{"id": "ch2", "label": "圣贤之光", "region": "京城", "pos": Vector2(380, 140)},
	{"id": "ch2_boss", "label": "棋圣残局", "region": "京城", "pos": Vector2(300, 255)},
	{"id": "ch2_danghu", "label": "血泪篇", "region": "京城", "pos": Vector2(480, 270)},
	{"id": "ch2_kangxi", "label": "木兰围场", "region": "塞外", "pos": Vector2(650, 120)},
	{"id": "ch3", "label": "当湖十局", "region": "江南", "pos": Vector2(400, 400)},
	{"id": "ch3_qianlong", "label": "御书房", "region": "京城", "pos": Vector2(700, 300)},
	{"id": "ch3_search", "label": "江湖寻踪", "region": "江南", "pos": Vector2(300, 480)},
	{"id": "ch3_yubi", "label": "御前大胜", "region": "京城", "pos": Vector2(700, 430)},
	{"id": "ch3_japan_triple", "label": "车轮战", "region": "京城", "pos": Vector2(780, 340)},
	{"id": "ch3_japan", "label": "中日对决", "region": "京城", "pos": Vector2(880, 400)},
	{"id": "ch4", "label": "天地大同", "region": "天下", "pos": Vector2(550, 570)},
	{"id": "ch_gambling", "label": "彩棋馆", "region": "扬州", "pos": Vector2(180, 340)},
	{"id": "japan_portal", "label": "东渡扶桑", "region": "海路", "pos": Vector2(1050, 350)},
	{"id": "gacha", "label": "天机坊", "region": "扬州", "pos": Vector2(60, 320)},
	{"id": "shop", "label": "百宝阁", "region": "扬州", "pos": Vector2(180, 460)},
	{"id": "leaderboard", "label": "英雄榜", "region": "天下", "pos": Vector2(60, 420)},
	{"id": "qihun_tower", "label": "棋魂塔", "region": "修炼", "pos": Vector2(60, 520)},
	{"id": "arena", "label": "擂台", "region": "天下", "pos": Vector2(60, 580)},
	{"id": "pvp_lobby", "label": "约战", "region": "天下", "pos": Vector2(60, 220)},
	{"id": "practice", "label": "棋力塔", "region": "修炼", "pos": Vector2(60, 650)},
]

# 连线 [from_id, to_id]
var connections = [
	["ch1", "ch2"],
	["ch2", "ch2_boss"],
	["ch2", "ch2_danghu"],
	["ch2_danghu", "ch2_kangxi"],
	["ch2_kangxi", "ch3"],
	["ch3", "ch3_qianlong"],
	["ch3_qianlong", "ch3_search"],
	["ch3_search", "ch3_yubi"],
	["ch3_yubi", "ch3_japan_triple"],
	["ch3_japan_triple", "ch3_japan"],
	["ch3_japan", "ch4"],
	["ch1", "ch_gambling"],
	["ch3_japan", "japan_portal"],
]

var node_radius = 22.0
var pulse_time = 0.0
var hovered_node = null

# UI panels
var task_panel = null
var choice_dialog = null
var shop_panel = null
var gacha_panel = null
var profile_panel = null
var notify_label = null

# 功能按钮
var btn_records = null
var btn_achievement = null
var btn_back = null
var btn_area = null  # 按钮区域容器

var _battle_select_canvas = null
var _gambling_setup = null

var _font = null


func _ready():
	_font = ThemeDB.fallback_font
	GameManager.play_bgm("bgm_menu")

	# 背景
	var bg = ColorRect.new()
	bg.position = Vector2(-20, -20)
	bg.size = Vector2(1300, 760)
	bg.color = UITheme.BG_XUAN
	bg.z_index = -1
	add_child(bg)

	_build_ui_buttons()
	_show_notification()


func _build_ui_buttons():
	# 右下角简洁信息区 + "个人主页"按钮
	btn_area = VBoxContainer.new()
	btn_area.position = Vector2(960, 380)
	btn_area.add_theme_constant_override("separation", 5)

	# 玩家战力 + 银两
	var lv = GameManager.get_qihun_level()
	var power = GameManager.get_soul_power()
	var power_label = Label.new()
	power_label.text = "战力: %d  (%s)  银两: %d" % [power, lv["name"], GameManager.gold]
	power_label.add_theme_font_override("font", ThemeDB.fallback_font)
	power_label.add_theme_font_size_override("font_size", 14)
	power_label.add_theme_color_override("font_color", UITheme.TEXT_TITLE)
	btn_area.add_child(power_label)

	# 出战阵容
	var card_info = Label.new()
	var lineup_names = []
	for cid in GameManager.default_battle_cards:
		var c = CardDataScript.get_card(cid)
		if c:
			lineup_names.append(c["icon"] + c["name"])
	card_info.text = "助战: %s" % " ".join(lineup_names) if lineup_names.size() > 0 else "助战: 无"
	card_info.add_theme_font_override("font", ThemeDB.fallback_font)
	card_info.add_theme_font_size_override("font_size", 13)
	var first_card = GameManager.get_active_card()
	card_info.add_theme_color_override("font_color", CardDataScript.get_tier_color(first_card["tier"]) if first_card else UITheme.TEXT_MEDIUM)
	btn_area.add_child(card_info)

	# 按钮行
	var btn_row = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)

	var btn_profile = Button.new()
	btn_profile.text = "个人主页"
	btn_profile.custom_minimum_size = Vector2(140, 32)
	btn_profile.add_theme_font_override("font", _font)
	btn_profile.add_theme_font_size_override("font_size", 15)
	btn_profile.pressed.connect(_show_profile_panel)
	btn_row.add_child(btn_profile)

	# 开发者按钮
	var dev_btn = Button.new()
	dev_btn.text = "DEV"
	dev_btn.add_theme_font_override("font", ThemeDB.fallback_font)
	dev_btn.add_theme_font_size_override("font_size", 11)
	dev_btn.custom_minimum_size = Vector2(50, 28)
	dev_btn.pressed.connect(func():
		GameManager.add_gold(1000)
		_refresh_sidebar()
	)
	btn_row.add_child(dev_btn)
	btn_area.add_child(btn_row)

	add_child(btn_area)


func _refresh_sidebar():
	if btn_area:
		btn_area.queue_free()
		btn_area = null
	_build_ui_buttons()


# ============================================================
# 个人主页面板
# ============================================================

func _show_profile_panel():
	if profile_panel:
		return
	profile_panel = ProfilePanel.new()
	profile_panel.closed.connect(func():
		profile_panel = null
		_refresh_sidebar()
	)
	profile_panel.ui_refresh_needed.connect(func():
		_refresh_ui_buttons()
		if GameManager._pending_notifications.size() > 0:
			_show_notification()
	)
	add_child(profile_panel)



func _process(delta):
	pulse_time += delta
	queue_redraw()


# ============================================================
# 绘制
# ============================================================

func _draw():
	# 地理装饰
	_draw_mountains()
	_draw_river()
	_draw_lake()
	_draw_coast()
	_draw_decorations()
	_draw_region_labels()

	# 连线
	_draw_connections()

	# 节点
	for node in map_nodes:
		_draw_node(node)

	# 标题
	draw_string(_font, Vector2(960, 35), "棋魂寻道", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.45, 0.32, 0.12))
	draw_string(_font, Vector2(960, 65), "水墨棋局", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.5, 0.45, 0.35))


func _draw_node(node):
	var pos = node["pos"]
	var id = node["id"]
	var label = node["label"]

	# 英雄榜
	if id == "leaderboard":
		_draw_leaderboard_node(node)
		return

	# 擂台
	if id == "arena":
		_draw_arena_node(node)
		return

	# 好友约战
	if id == "pvp_lobby":
		_draw_pvp_node(node)
		return

	# 棋魂塔
	if id == "qihun_tower":
		_draw_qihun_tower_node(node)
		return

	# 棋力塔：画宝塔
	if id == "practice":
		_draw_practice_node(node)
		return

	# 百宝阁(商店)
	if id == "shop":
		_draw_shop_node(node)
		return

	# 天机坊(抽卡)
	if id == "gacha":
		_draw_gacha_node(node)
		return

	# 特殊传送门节点
	if id == "japan_portal":
		var portal_unlocked = GameManager.is_chapter_completed("ch3_japan")
		if not portal_unlocked:
			draw_arc(pos, node_radius, 0, TAU, 32, Color(0.6, 0.6, 0.58, 0.5), 2.0, true)
			draw_string(_font, pos + Vector2(-12, 5), "???", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.55, 0.55, 0.52))
		else:
			var pr = node_radius + sin(pulse_time * 2.0) * 4.0
			draw_circle(pos, pr, Color(0.3, 0.5, 0.7, 0.6))
			draw_arc(pos, pr, 0, TAU, 48, Color(0.2, 0.35, 0.55), 2.5)
			_draw_node_label(pos, label, Color(0.2, 0.35, 0.55))
		return

	var completed = GameManager.is_chapter_completed(id)
	var unlocked = GameManager.is_chapter_unlocked(id)
	# 可重复章节视为"未完成"（始终显示为可用）
	var ch_data = StoryDataScript.get_chapter(id)
	var is_repeatable = ch_data.get("is_repeatable", false) if ch_data else false
	if is_repeatable and unlocked:
		completed = false

	var r = node_radius
	if unlocked and not completed:
		# 可用节点脉动
		r = node_radius + sin(pulse_time * 3.0) * 3.0

	if not unlocked:
		# 锁定 — 灰色虚圆
		draw_arc(pos, r, 0, TAU, 32, Color(0.6, 0.6, 0.58, 0.5), 2.0, true)
		draw_string(_font, pos + Vector2(-12, 5), "???", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.55, 0.55, 0.52))
	elif completed:
		# 已完成 — 墨色实心圆 + 勾号
		draw_circle(pos, r, Color(0.2, 0.22, 0.25, 0.85))
		draw_arc(pos, r, 0, TAU, 48, Color(0.15, 0.12, 0.08), 2.0)
		# 勾号
		draw_string(_font, pos + Vector2(-6, 6), "\u2713", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.8, 0.85, 0.75))
		# 标签
		_draw_node_label(pos, label, Color(0.3, 0.28, 0.22))
	else:
		# 可用 — 金色实心圆
		var alpha = 0.7 + sin(pulse_time * 3.0) * 0.15
		draw_circle(pos, r, Color(0.7, 0.55, 0.2, alpha))
		draw_arc(pos, r, 0, TAU, 48, Color(0.55, 0.4, 0.1), 2.5)
		# 标签
		_draw_node_label(pos, label, Color(0.55, 0.4, 0.1))

	# 进度标记
	_draw_progress_tag(node, pos)


func _draw_node_label(pos, label, color):
	var text_w = _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_string(_font, pos + Vector2(-text_w / 2, node_radius + 18), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, color)


func _draw_progress_tag(node, pos):
	var id = node["id"]
	var unlocked = GameManager.is_chapter_unlocked(id)
	if not unlocked:
		return

	var tag = ""
	if id == "ch3" and GameManager.danghu_completed_games.size() > 0:
		var done = GameManager.danghu_completed_games.size()
		if not GameManager.is_chapter_completed(id):
			tag = "(%d/5)" % done
	elif id == "ch2_danghu" and GameManager.xuelei_completed_games.size() > 0:
		var done = GameManager.xuelei_completed_games.size()
		if not GameManager.is_chapter_completed(id):
			tag = "(%d/3)" % done

	if tag != "":
		var tw = _font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(_font, pos + Vector2(-tw / 2, node_radius + 32), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.5, 0.35, 0.15))


func _draw_leaderboard_node(node):
	var pos = node["pos"]
	var amber = Color(0.6, 0.45, 0.1)
	var alpha = 0.7 + sin(pulse_time * 2.0) * 0.15

	# 奖杯图标
	var cx = pos.x
	var cy = pos.y
	# 杯身
	draw_rect(Rect2(cx - 12, cy - 8, 24, 16), Color(amber.r, amber.g, amber.b, alpha))
	# 杯口
	draw_line(Vector2(cx - 14, cy - 8), Vector2(cx + 14, cy - 8), amber, 2.0)
	# 双耳
	draw_arc(Vector2(cx - 12, cy - 2), 6, PI * 0.5, PI * 1.5, 8, amber, 1.5)
	draw_arc(Vector2(cx + 12, cy - 2), 6, -PI * 0.5, PI * 0.5, 8, amber, 1.5)
	# 底座
	draw_rect(Rect2(cx - 8, cy + 8, 16, 4), Color(amber.r, amber.g, amber.b, alpha))
	draw_rect(Rect2(cx - 12, cy + 12, 24, 3), Color(amber.r, amber.g, amber.b, alpha * 0.8))

	# 光晕
	var glow_r = 30 + sin(pulse_time * 2.5) * 3
	draw_arc(pos, glow_r, 0, TAU, 24, Color(amber.r, amber.g, amber.b, 0.12 + sin(pulse_time * 2.0) * 0.06), 1.5)

	_draw_node_label(pos, "英雄榜", amber)


func _draw_arena_node(node):
	var pos = node["pos"]
	var locked = not GameManager.is_chapter_completed("ch1")
	var crimson = Color(0.7, 0.2, 0.15)
	var gray = Color(0.55, 0.55, 0.55)
	var main_color = gray if locked else crimson
	var alpha = 0.7 + sin(pulse_time * 2.5) * 0.15

	var cx = pos.x
	var cy = pos.y

	# 双剑交叉图标
	# 左剑 (从左下到右上)
	draw_line(Vector2(cx - 14, cy + 10), Vector2(cx + 6, cy - 14), main_color, 2.5)
	# 左剑柄
	draw_line(Vector2(cx - 14, cy + 10), Vector2(cx - 18, cy + 14), main_color, 3.0)
	draw_line(Vector2(cx - 19, cy + 7), Vector2(cx - 11, cy + 13), main_color, 2.0)
	# 右剑 (从右下到左上)
	draw_line(Vector2(cx + 14, cy + 10), Vector2(cx - 6, cy - 14), main_color, 2.5)
	# 右剑柄
	draw_line(Vector2(cx + 14, cy + 10), Vector2(cx + 18, cy + 14), main_color, 3.0)
	draw_line(Vector2(cx + 11, cy + 13), Vector2(cx + 19, cy + 7), main_color, 2.0)

	if not locked:
		# 光晕
		var glow_r = 28 + sin(pulse_time * 3.0) * 3
		draw_arc(pos, glow_r, 0, TAU, 24, Color(crimson.r, crimson.g, crimson.b, 0.15 + sin(pulse_time * 2.5) * 0.08), 1.5)

	_draw_node_label(pos, "擂台", main_color)

	# 排名标签
	if not locked:
		var rank = GameManager.arena_rank
		if rank <= 20:
			var tag = "排名:%d" % rank
			var tw = _font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string(_font, pos + Vector2(-tw / 2, node_radius + 32), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.6, 0.2, 0.15))
	else:
		var tag = "通关初入江湖解锁"
		var tw = _font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(_font, pos + Vector2(-tw / 2, node_radius + 32), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, gray)


func _draw_pvp_node(node):
	var pos = node["pos"]
	var locked = not GameManager.is_chapter_completed("ch1")
	var blue = Color(0.2, 0.45, 0.7)
	var gray = Color(0.55, 0.55, 0.55)
	var main_color = gray if locked else blue

	var cx = pos.x
	var cy = pos.y

	# 双人图标 (两个小圆头 + 身体弧)
	draw_circle(Vector2(cx - 8, cy - 8), 5, main_color)
	draw_circle(Vector2(cx + 8, cy - 8), 5, main_color)
	draw_arc(Vector2(cx - 8, cy + 4), 8, PI, TAU, 12, main_color, 2.5)
	draw_arc(Vector2(cx + 8, cy + 4), 8, PI, TAU, 12, main_color, 2.5)

	if not locked:
		var glow_r = 28 + sin(pulse_time * 2.0) * 3
		draw_arc(pos, glow_r, 0, TAU, 24, Color(blue.r, blue.g, blue.b, 0.12 + sin(pulse_time * 2.0) * 0.06), 1.5)

	_draw_node_label(pos, "约战", main_color)

	if locked:
		var tag = "通关初入江湖解锁"
		var tw = _font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(_font, pos + Vector2(-tw / 2, node_radius + 32), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, gray)


func _draw_qihun_tower_node(node):
	var pos = node["pos"]
	var locked = not GameManager.is_chapter_completed("ch1")
	var indigo = Color(0.2, 0.3, 0.6)
	var gray = Color(0.55, 0.55, 0.55)
	var main_color = gray if locked else indigo
	var alpha = 0.7 + sin(pulse_time * 2.5) * 0.15

	# 塔形图标 (简化3层小塔，靛蓝色)
	var cx = pos.x
	var base_y = pos.y + 10
	var nf = 3
	var body_h = 14
	var base_w = 28
	var taper = 4

	var plat_w = base_w + 8
	draw_rect(Rect2(cx - plat_w * 0.5, base_y - 4, plat_w, 5), Color(main_color.r, main_color.g, main_color.b, alpha))
	var cur_y = base_y - 4

	for fl in range(nf):
		var w = base_w - fl * taper
		var floor_top = cur_y - body_h
		draw_rect(Rect2(cx - w * 0.5, floor_top, w, body_h), Color(main_color.r, main_color.g, main_color.b, alpha * 0.8))
		var eave_w = w + 10
		draw_line(Vector2(cx - eave_w * 0.5, floor_top), Vector2(cx + eave_w * 0.5, floor_top), main_color, 1.5)
		draw_line(Vector2(cx - eave_w * 0.5, floor_top), Vector2(cx - eave_w * 0.5 - 2, floor_top - 3), main_color, 1.0)
		draw_line(Vector2(cx + eave_w * 0.5, floor_top), Vector2(cx + eave_w * 0.5 + 2, floor_top - 3), main_color, 1.0)
		cur_y = floor_top - 3

	var top_w = base_w - nf * taper
	var spire_pts = PackedVector2Array([
		Vector2(cx, cur_y - 14), Vector2(cx - top_w * 0.3, cur_y), Vector2(cx + top_w * 0.3, cur_y)])
	draw_colored_polygon(spire_pts, Color(main_color.r, main_color.g, main_color.b, alpha))
	draw_circle(Vector2(cx, cur_y - 17), 3.0, main_color)

	if not locked:
		var glow_r = 35 + sin(pulse_time * 2.5) * 4
		draw_arc(pos, glow_r, 0, TAU, 32, Color(indigo.r, indigo.g, indigo.b, 0.15 + sin(pulse_time * 2.0) * 0.08), 2.0)

	_draw_node_label(pos, "棋魂塔", main_color)

	var stp = GameManager.soul_tower_progress
	var total_prog = stp["9"] + stp["13"] + stp["19"]
	if total_prog > 0:
		var tag = "9路:%d 13路:%d 19路:%d" % [stp["9"], stp["13"], stp["19"]]
		var tw = _font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(_font, pos + Vector2(-tw / 2, node_radius + 32), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.3, 0.35, 0.55))
	elif locked:
		var tag = "通关初入江湖解锁"
		var tw = _font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(_font, pos + Vector2(-tw / 2, node_radius + 32), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, gray)


func _draw_practice_node(node):
	var pos = node["pos"]
	var gold_color = Color(0.6, 0.45, 0.1)
	var outline = Color(0.45, 0.35, 0.15)
	var alpha = 0.7 + sin(pulse_time * 3.0) * 0.15

	var cx = pos.x
	var base_y = pos.y + 10
	var nf = 3  # 3层宝塔
	var body_h = 14
	var base_w = 30
	var taper = 4

	# 塔基
	var plat_w = base_w + 8
	draw_rect(Rect2(cx - plat_w * 0.5, base_y - 4, plat_w, 5), Color(gold_color.r, gold_color.g, gold_color.b, alpha))
	var cur_y = base_y - 4

	# 各层
	for fl in range(nf):
		var w = base_w - fl * taper
		var floor_top = cur_y - body_h
		var fill = Color(gold_color.r, gold_color.g, gold_color.b, alpha * 0.8)
		draw_rect(Rect2(cx - w * 0.5, floor_top, w, body_h), fill)
		# 飞檐
		var eave_w = w + 10
		draw_line(Vector2(cx - eave_w * 0.5, floor_top), Vector2(cx + eave_w * 0.5, floor_top), outline, 1.5)
		draw_line(Vector2(cx - eave_w * 0.5, floor_top), Vector2(cx - eave_w * 0.5 - 2, floor_top - 3), outline, 1.0)
		draw_line(Vector2(cx + eave_w * 0.5, floor_top), Vector2(cx + eave_w * 0.5 + 2, floor_top - 3), outline, 1.0)
		cur_y = floor_top - 3

	# 塔尖
	var top_w = base_w - nf * taper
	var spire_pts = PackedVector2Array([
		Vector2(cx, cur_y - 14),
		Vector2(cx - top_w * 0.3, cur_y),
		Vector2(cx + top_w * 0.3, cur_y),
	])
	draw_colored_polygon(spire_pts, Color(gold_color.r, gold_color.g, gold_color.b, alpha))
	draw_circle(Vector2(cx, cur_y - 17), 3.0, outline)

	# 脉搏光晕
	var glow_r = 35 + sin(pulse_time * 2.5) * 4
	draw_arc(pos, glow_r, 0, TAU, 32, Color(gold_color.r, gold_color.g, gold_color.b, 0.15 + sin(pulse_time * 2.0) * 0.08), 2.0)

	# 标签
	_draw_node_label(pos, "棋力塔", gold_color)

	# 总进度
	var total = 0
	for k in GameManager.tower_progress:
		total += GameManager.tower_progress[k]
	if total > 0:
		var tag = "已解%d题" % total
		var tw = _font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(_font, pos + Vector2(-tw / 2, node_radius + 32), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.5, 0.4, 0.25))


func _draw_shop_node(node):
	var pos = node["pos"]
	var gold_c = Color(0.65, 0.5, 0.15)
	var outline = Color(0.5, 0.38, 0.1)
	var alpha = 0.75 + sin(pulse_time * 2.5) * 0.12
	var cx = pos.x
	var cy = pos.y
	# 店铺屋顶 (三角)
	var roof = PackedVector2Array([
		Vector2(cx, cy - 20),
		Vector2(cx - 18, cy - 6),
		Vector2(cx + 18, cy - 6),
	])
	draw_colored_polygon(roof, Color(gold_c.r, gold_c.g, gold_c.b, alpha))
	# 店铺主体
	draw_rect(Rect2(cx - 14, cy - 6, 28, 18), Color(gold_c.r, gold_c.g, gold_c.b, alpha * 0.7))
	# 门
	draw_rect(Rect2(cx - 5, cy + 2, 10, 10), Color(0.4, 0.3, 0.1, alpha))
	# 轮廓
	draw_polyline(roof, outline, 1.5)
	draw_rect(Rect2(cx - 14, cy - 6, 28, 18), outline, false, 1.0)
	# 光晕
	var glow_r = 28 + sin(pulse_time * 2.0) * 3
	draw_arc(pos, glow_r, 0, TAU, 32, Color(gold_c.r, gold_c.g, gold_c.b, 0.15), 2.0)
	_draw_node_label(pos, "百宝阁", gold_c)


func _draw_gacha_node(node):
	var pos = node["pos"]
	var purple_c = Color(0.55, 0.2, 0.7)
	var alpha = 0.75 + sin(pulse_time * 2.5) * 0.12
	# 外圈
	var r1 = 16 + sin(pulse_time * 1.8) * 2
	draw_arc(pos, r1, 0, TAU, 48, Color(purple_c.r, purple_c.g, purple_c.b, alpha), 2.0)
	# 内圈
	var r2 = 10 + sin(pulse_time * 2.5) * 1.5
	draw_arc(pos, r2, 0, TAU, 32, Color(purple_c.r, purple_c.g, purple_c.b, alpha * 0.7), 1.5)
	# 旋转光点
	var angle = pulse_time * 1.5
	var dot_pos = pos + Vector2(cos(angle), sin(angle)) * r1
	draw_circle(dot_pos, 3.0, Color(purple_c.r, purple_c.g, purple_c.b, alpha))
	var dot_pos2 = pos + Vector2(cos(angle + PI), sin(angle + PI)) * r1
	draw_circle(dot_pos2, 2.5, Color(purple_c.r, purple_c.g, purple_c.b, alpha * 0.6))
	# 中心
	draw_circle(pos, 4.0, Color(purple_c.r, purple_c.g, purple_c.b, alpha * 0.5))
	_draw_node_label(pos, "天机坊", purple_c)


func _draw_connections():
	for conn in connections:
		var from_pos = _get_node_pos(conn[0])
		var to_pos = _get_node_pos(conn[1])
		if from_pos == null or to_pos == null:
			continue

		var from_unlocked = GameManager.is_chapter_unlocked(conn[0])
		var to_unlocked = GameManager.is_chapter_unlocked(conn[1])

		# 连线颜色
		var line_color = Color(0.3, 0.28, 0.22, 0.6)
		if not from_unlocked and not to_unlocked:
			line_color = Color(0.6, 0.58, 0.55, 0.3)

		# 水墨笔触风格：粗细变化
		var dir = (to_pos - from_pos).normalized()
		var start = from_pos + dir * node_radius
		var end = to_pos - dir * node_radius

		# 画虚线段
		var total_dist = start.distance_to(end)
		var dash_len = 12.0
		var gap_len = 8.0
		var d = 0.0
		while d < total_dist:
			var seg_start = start + dir * d
			var seg_end_d = min(d + dash_len, total_dist)
			var seg_end = start + dir * seg_end_d
			# 笔触粗细变化
			var t = d / total_dist
			var w = 2.0 + sin(t * PI) * 1.5
			draw_line(seg_start, seg_end, line_color, w)
			d += dash_len + gap_len


func _get_node_pos(id):
	for node in map_nodes:
		if node["id"] == id:
			return node["pos"]
	return null


# ---- 地理元素 ----

func _draw_mountains():
	# 左上方 — 多层水墨远山
	InkWash.draw_mountains(self, -20, 330, 350, 4, 0.2)
	# 右上 — 塞外方向较小山
	InkWash.draw_mountains(self, 720, 150, 200, 2, 0.12)
	# 松树点缀
	InkWash.draw_pine_tree(self, 50, 280, 80, false)
	InkWash.draw_pine_tree(self, 170, 310, 60, true)


func _draw_decorations():
	# 江南区域 — 柳树+拱桥
	InkWash.draw_willow(self, 330, 500, 80)
	InkWash.draw_bridge(self, 200, 480, 70)
	# 京城区域 — 小宫殿飞檐
	InkWash.draw_palace_roof(self, 550, 80, 80)
	# 海岸附近 — 帆船
	InkWash.draw_boat(self, 980, 300, 60, false)
	# 祥云
	InkWash.draw_cloud(self, 600, 30, 90)
	InkWash.draw_cloud(self, 100, 60, 70)
	# 薄雾
	InkWash.draw_mist(self, 540, 920, 0.04)


func _draw_river():
	# 河流 — 从上到下蜿蜒曲线
	var river_color = Color(0.35, 0.45, 0.55, 0.25)
	var points = PackedVector2Array([
		Vector2(500, 0), Vector2(480, 60), Vector2(520, 130),
		Vector2(490, 200), Vector2(460, 280), Vector2(440, 340),
		Vector2(470, 420), Vector2(450, 500), Vector2(480, 580),
		Vector2(460, 660), Vector2(490, 720),
	])
	# 主河道
	draw_polyline(points, river_color, 4.0, true)
	# 辅助河道（稍偏移）
	var offset_points = PackedVector2Array()
	for p in points:
		offset_points.append(p + Vector2(8, 3))
	draw_polyline(offset_points, Color(0.38, 0.48, 0.58, 0.12), 2.0, true)


func _draw_lake():
	# 当湖 — ch3 附近的小湖
	var lake_pos = Vector2(420, 385)
	draw_circle(lake_pos, 35, Color(0.4, 0.52, 0.6, 0.12))
	draw_arc(lake_pos, 35, 0, TAU, 48, Color(0.35, 0.45, 0.55, 0.2), 1.5)
	draw_string(_font, lake_pos + Vector2(-12, -40), "当湖", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.4, 0.5, 0.55, 0.35))


func _draw_coast():
	# 右侧海岸线
	var coast_color = Color(0.35, 0.48, 0.58, 0.2)
	var points = PackedVector2Array([
		Vector2(920, 0), Vector2(910, 80), Vector2(925, 160),
		Vector2(900, 250), Vector2(915, 340), Vector2(895, 430),
		Vector2(910, 520), Vector2(900, 600), Vector2(920, 720),
	])
	draw_polyline(points, coast_color, 3.0, true)
	# 波纹
	for i in range(points.size() - 1):
		var mid = (points[i] + points[i + 1]) / 2 + Vector2(15, 0)
		draw_arc(mid, 8, PI * 0.3, PI * 0.7, 8, Color(0.35, 0.48, 0.58, 0.12), 1.0)


func _draw_region_labels():
	var label_color = Color(0.5, 0.48, 0.4, 0.3)
	var sz = 16
	draw_string(_font, Vector2(240, 100), "京师", HORIZONTAL_ALIGNMENT_LEFT, -1, sz, label_color)
	draw_string(_font, Vector2(270, 440), "江南", HORIZONTAL_ALIGNMENT_LEFT, -1, sz, label_color)
	draw_string(_font, Vector2(620, 80), "塞外", HORIZONTAL_ALIGNMENT_LEFT, -1, sz, label_color)
	draw_string(_font, Vector2(930, 280), "东海", HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(0.4, 0.5, 0.58, 0.25))


# ============================================================
# 交互
# ============================================================

func _input(event):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# 如果有弹出面板，先检查是否点在面板外
		if task_panel or choice_dialog or profile_panel or shop_panel or gacha_panel:
			return

		var click_pos = event.position
		for node in map_nodes:
			if click_pos.distance_to(node["pos"]) <= node_radius + 5:
				_on_node_clicked(node)
				return

	if event is InputEventMouseMotion:
		var old_hover = hovered_node
		hovered_node = null
		for node in map_nodes:
			if event.position.distance_to(node["pos"]) <= node_radius + 5:
				hovered_node = node
				break
		if hovered_node != old_hover:
			queue_redraw()


func _on_node_clicked(node):
	var id = node["id"]

	# 英雄榜
	if id == "leaderboard":
		GameManager.play_sfx("button_click")
		get_tree().change_scene_to_file("res://scenes/leaderboard/leaderboard.tscn")
		return

	# 擂台
	if id == "arena":
		if not GameManager.is_chapter_completed("ch1"):
			return
		GameManager.play_sfx("button_click")
		get_tree().change_scene_to_file("res://scenes/arena/arena.tscn")
		return

	# 好友约战
	if id == "pvp_lobby":
		if not GameManager.is_chapter_completed("ch1"):
			return
		GameManager.play_sfx("button_click")
		get_tree().change_scene_to_file("res://scenes/pvp_lobby/pvp_lobby.tscn")
		return

	# 棋魂塔
	if id == "qihun_tower":
		if not GameManager.is_chapter_completed("ch1"):
			return
		GameManager.play_sfx("button_click")
		get_tree().change_scene_to_file("res://scenes/qihun_tower/qihun_tower.tscn")
		return

	# 棋力塔
	if id == "practice":
		GameManager.play_sfx("button_click")
		get_tree().change_scene_to_file("res://scenes/practice/practice.tscn")
		return

	# 百宝阁(商店)
	if id == "shop":
		GameManager.play_sfx("button_click")
		_show_shop_panel()
		return

	# 天机坊(抽卡)
	if id == "gacha":
		GameManager.play_sfx("button_click")
		_show_gacha_panel()
		return

	# 日本传送门
	if id == "japan_portal":
		if GameManager.is_chapter_completed("ch3_japan"):
			get_tree().change_scene_to_file("res://scenes/japan_map/japan_map.tscn")
		return

	var unlocked = GameManager.is_chapter_unlocked(id)
	if not unlocked:
		return

	_show_task_panel(node)


func _show_task_panel(node):
	if task_panel:
		task_panel.queue_free()
		task_panel = null

	var id = node["id"]
	var completed = GameManager.is_chapter_completed(id)

	# 获取章节数据
	var ch = null
	if id == "ch3":
		var choice = GameManager.ch3_choice if GameManager.ch3_choice != "" else "fanxiping"
		ch = StoryDataScript.get_chapter_3(choice)
	else:
		ch = StoryDataScript.get_chapter(id)

	task_panel = ColorRect.new()
	task_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	task_panel.color = UITheme.BG_OVERLAY
	# 需要把 CanvasLayer 作为容器以便 Control 正常布局
	var canvas = CanvasLayer.new()
	canvas.layer = 20
	add_child(canvas)
	canvas.add_child(task_panel)

	# 面板
	var panel = Panel.new()
	panel.add_theme_stylebox_override("panel", UITheme.make_panel_style())
	panel.custom_minimum_size = Vector2(480, 400)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -240
	panel.offset_top = -200
	panel.offset_right = 240
	panel.offset_bottom = 200
	task_panel.add_child(panel)

	var vbox = VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var spacer_top = Control.new()
	spacer_top.custom_minimum_size = Vector2(0, 4)
	vbox.add_child(spacer_top)

	# 标题
	var title = Label.new()
	var title_text = ch.get("title", "") if ch else node["label"]
	var subtitle = ch.get("subtitle", "") if ch else ""
	title.text = title_text + "  " + subtitle if subtitle != "" else title_text
	title.add_theme_font_override("font", ThemeDB.fallback_font)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", UITheme.TEXT_TITLE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	# 双方数值对比
	if ch:
		var npc = ch.get("npc_name", "")
		var npc_power = ch.get("power", 0)
		var npc_power_max = ch.get("power_max", 0)
		var is_ch4 = ch.get("use_qihun_difficulty", false)
		var is_puz = ch.get("is_puzzle", false)

		var player_power = GameManager.get_soul_power()
		var lv_name = GameManager.get_qihun_level()["name"]
		var pname = GameManager.player_name if GameManager.player_name != "" else "你"

		# ---- 对手行 ----
		var npc_line = Label.new()
		if is_puz:
			npc_line.text = "对手: %s  [残局]" % npc
		elif is_ch4:
			npc_line.text = "对手: %s  战力 %d (= 你的棋魂)" % [npc, player_power]
		elif npc_power_max > 0:
			npc_line.text = "对手: %s  战力 %d ~ %d" % [npc, npc_power, npc_power_max]
		elif npc_power > 0:
			npc_line.text = "对手: %s  战力 %d" % [npc, npc_power]
		else:
			npc_line.text = "对手: %s" % npc
		npc_line.add_theme_font_override("font", ThemeDB.fallback_font)
		npc_line.add_theme_font_size_override("font_size", 16)
		npc_line.add_theme_color_override("font_color", UITheme.TEXT_NPC)
		npc_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(npc_line)

		# ---- 玩家行 ----
		var player_line = Label.new()
		player_line.text = "%s: 战力 %d (%s)" % [pname, player_power, lv_name]
		player_line.add_theme_font_override("font", ThemeDB.fallback_font)
		player_line.add_theme_font_size_override("font_size", 16)
		player_line.add_theme_color_override("font_color", UITheme.CLR_MODE)
		player_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(player_line)

		# ---- 出战阵容 ----
		var lineup_parts = []
		for cid in GameManager.default_battle_cards:
			var c = CardDataScript.get_card(cid)
			if c:
				lineup_parts.append(c["icon"] + c["name"])
		var attr_line = Label.new()
		attr_line.text = "助战: %s" % " ".join(lineup_parts) if lineup_parts.size() > 0 else "助战: 无"
		attr_line.add_theme_font_override("font", ThemeDB.fallback_font)
		attr_line.add_theme_font_size_override("font_size", 14)
		attr_line.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
		attr_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(attr_line)

	# 状态
	var status = Label.new()
	var is_repeatable = ch.get("is_repeatable", false) if ch else false
	if is_repeatable:
		status.text = "可重复挑战"
		status.add_theme_color_override("font_color", UITheme.CLR_GOLD)
	elif completed:
		status.text = "已通关"
		status.add_theme_color_override("font_color", UITheme.CLR_VICTORY)
	else:
		# 进度
		if id == "ch3" and GameManager.danghu_completed_games.size() > 0:
			status.text = "进行中 (%d/5)" % GameManager.danghu_completed_games.size()
		elif id == "ch2_danghu" and GameManager.xuelei_completed_games.size() > 0:
			status.text = "进行中 (%d/3)" % GameManager.xuelei_completed_games.size()
		else:
			status.text = "未通关"
		status.add_theme_color_override("font_color", UITheme.CLR_GOLD)
	status.add_theme_font_override("font", ThemeDB.fallback_font)
	status.add_theme_font_size_override("font_size", 16)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(status)

	# 相关任务提示
	for q in QuestDataScript.get_all_quests():
		if GameManager.completed_quests.has(q["id"]):
			continue
		if q["check_type"] == "chapter_complete" and q.get("check_target", "") == id:
			var quest_hint = Label.new()
			quest_hint.text = "相关任务: %s (+%d两)" % [q["title"], q.get("reward_gold", 0)]
			quest_hint.add_theme_font_override("font", ThemeDB.fallback_font)
			quest_hint.add_theme_font_size_override("font_size", 14)
			quest_hint.add_theme_color_override("font_color", UITheme.TEXT_NPC)
			quest_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			vbox.add_child(quest_hint)
			break

	var spacer_mid = Control.new()
	spacer_mid.custom_minimum_size = Vector2(0, 10)
	vbox.add_child(spacer_mid)

	# 按钮行
	var btn_box = HBoxContainer.new()
	btn_box.add_theme_constant_override("separation", 20)
	btn_box.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(btn_box)

	var enter_btn = Button.new()
	if is_repeatable:
		enter_btn.text = "进入彩棋馆"
	elif completed:
		enter_btn.text = "再来一局"
	elif id == "ch3" and GameManager.danghu_completed_games.size() > 0:
		enter_btn.text = "继续"
	elif id == "ch2_danghu" and GameManager.xuelei_completed_games.size() > 0:
		enter_btn.text = "继续"
	else:
		enter_btn.text = "进入"
	enter_btn.custom_minimum_size = Vector2(120, 42)
	enter_btn.add_theme_font_override("font", _font)
	enter_btn.add_theme_font_size_override("font_size", 18)
	enter_btn.pressed.connect(func():
		_close_task_panel()
		_enter_from_panel(id)
	)
	btn_box.add_child(enter_btn)

	var close_btn = Button.new()
	close_btn.text = "关闭"
	close_btn.custom_minimum_size = Vector2(120, 42)
	close_btn.add_theme_font_override("font", _font)
	close_btn.add_theme_font_size_override("font_size", 18)
	close_btn.pressed.connect(_close_task_panel)
	btn_box.add_child(close_btn)


func _close_task_panel():
	if task_panel:
		var canvas = task_panel.get_parent()
		task_panel.queue_free()
		task_panel = null
		if canvas is CanvasLayer:
			canvas.queue_free()


func _enter_from_panel(chapter_id):
	# ch3 有进度 → 直接继续
	if chapter_id == "ch3" and GameManager.ch3_choice != "" and GameManager.danghu_completed_games.size() > 0:
		_resume_danghu()
		return

	# 血泪篇：显示选择弹窗
	if chapter_id == "ch2_danghu":
		_show_xuelei_choice()
		return

	# 彩棋馆：专属设置面板
	if chapter_id == "ch_gambling":
		_show_gambling_setup()
		return

	_enter_chapter(chapter_id)


# ============================================================
# 章节逻辑 (从 chapter_select.gd 迁移)
# ============================================================

func _enter_chapter(chapter_id):
	GameManager.start_chapter(chapter_id)

	var ch = GameManager.chapter_data
	if ch == null:
		return

	# 选卡已移至对弈场景(go_board/triple_board)内，剧情结束后显示
	GameManager.battle_cards = GameManager.default_battle_cards.duplicate()
	_proceed_to_chapter(chapter_id)


func _proceed_to_chapter(chapter_id):
	var ch = GameManager.chapter_data
	if ch == null:
		return

	# 车轮战：三盘棋同时对弈
	if ch.get("is_triple", false):
		GameManager.show_dialogue(
			ch.get("intro_pages", []),
			"res://scenes/triple_board/triple_board.tscn",
			ch.get("intro_themes", [])
		)
		get_tree().change_scene_to_file("res://scenes/story/intro.tscn")
		return

	# 当湖十局/血泪篇：对白结束后直接进入第一局
	if ch.get("is_danghu", false):
		# ch3 首次进入：共享对白 + 剧情内选择师父
		if chapter_id == "ch3" and GameManager.ch3_choice == "":
			var shared_pages = [
				"[color=#8B4513][b]乾隆盛世[/b][/color]。\n\n围棋艺术攀至古今之巅。\n{name}来到扬州，\n这座因盐商富甲而文风鼎盛的城市。",
				"扬州棋坛有两座高峰：\n\n[color=#8B4513][b]范西屏[/b][/color]，棋风潇洒不羁，\n行棋天马行空，\n世人赞其「如羚羊挂角，无迹可寻」。\n\n[color=#8B4513][b]施襄夏[/b][/color]，棋风严谨深沉，\n算路如渊，\n世人称其「如老僧入定，滴水不漏」。",
				"二人并称[color=#8B4513][b]「棋坛双雄」[/b][/color]，\n传说中的[color=#8B4513][b]「当湖十局」[/b][/color]\n便是他们之间的旷世对决。\n\n你必须选择一位拜师——\n是灵动如风的范西屏，\n还是缜密如水的施襄夏？",
			]
			GameManager.show_dialogue(shared_pages, "res://scenes/go_board/go_board.tscn", ["lakeside", "lakeside", "lakeside"])
			GameManager.dialogue_choice_data = {
				"prompt": "{name}，你要拜谁为师？",
				"store_key": "ch3_choice",
				"choices": [
					{
						"text": "范西屏  —  灵动之风",
						"value": "fanxiping",
						"unlock_achievement": "choose_fanxiping",
						"start_chapter": "ch3",
						"start_danghu_game": 0,
						"pages": [
							"你选择了范西屏。\n\n在瘦西湖畔的棋楼中，\n你找到了这位传奇棋手。\n\n范西屏正倚窗而坐，\n手中把玩着两枚棋子，\n目光望向远处的山水。",
							"[npc=范西屏]「哦？又一个想学棋的？」\n\n范西屏回过头，\n眼中闪过一丝兴味。\n\n「棋么，最紧要的是——\n不要怕。\n\n怕输的人，永远下不出好棋。\n来，让我看看你的棋。」",
						],
						"next_scene": "res://scenes/go_board/go_board.tscn",
					},
					{
						"text": "施襄夏  —  缜密之道",
						"value": "shixiangxia",
						"unlock_achievement": "choose_shixiangxia",
						"start_chapter": "ch3",
						"start_danghu_game": 0,
						"pages": [
							"你选择了施襄夏。\n\n在扬州城东的静室中，\n你找到了这位沉默的棋手。\n\n施襄夏正独自打谱，\n棋盘上每一子都落得\n不疾不徐，如同呼吸。",
							"[npc=施襄夏]施襄夏抬起头，\n打量了你片刻。\n\n「坐。」\n\n只一个字。\n\n「棋道如水。\n水之德，在于静。\n静而后能明，明而后能断。\n\n我不多话。下棋吧。」",
						],
						"next_scene": "res://scenes/go_board/go_board.tscn",
					},
				],
			}
			get_tree().change_scene_to_file("res://scenes/story/intro.tscn")
			return
		GameManager.show_dialogue(
			ch.get("intro_pages", []),
			"res://scenes/go_board/go_board.tscn",
			ch.get("intro_themes", [])
		)
		GameManager.start_danghu_game(0)
		get_tree().change_scene_to_file("res://scenes/story/intro.tscn")
		return

	# 棋盘或教学
	var next_scene = "res://scenes/go_board/go_board.tscn"
	if chapter_id == "ch1" and not GameManager.tutorial_completed:
		next_scene = "res://scenes/tutorial/tutorial.tscn"

	GameManager.show_dialogue(
		ch.get("intro_pages", []),
		next_scene,
		ch.get("intro_themes", [])
	)

	# 含 intro 选择的章节（彩棋馆已在设置面板选好 tier，跳过选择）
	if ch.get("has_intro_choice", false) and chapter_id != "ch_gambling":
		GameManager.dialogue_choice_data = ch.get("intro_choice_data", null)

	get_tree().change_scene_to_file("res://scenes/story/intro.tscn")


func _resume_danghu():
	GameManager.start_chapter("ch3")
	var next_idx = GameManager.get_next_danghu_game()
	if next_idx < 0:
		get_tree().change_scene_to_file("res://scenes/world_map/world_map.tscn")
		return
	GameManager.start_danghu_game(next_idx)
	GameManager.battle_cards = GameManager.default_battle_cards.duplicate()
	get_tree().change_scene_to_file("res://scenes/go_board/go_board.tscn")


func _show_xuelei_choice():
	var _font = ThemeDB.fallback_font
	var has_progress = GameManager.xuelei_completed_games.size() > 0

	var canvas = CanvasLayer.new()
	canvas.layer = 20
	add_child(canvas)

	var bg = ColorRect.new()
	bg.color = UITheme.BG_OVERLAY
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			canvas.queue_free()
	)
	canvas.add_child(bg)

	var panel = Panel.new()
	panel.position = Vector2(340, 160)
	panel.size = Vector2(600, 400)
	var ps = StyleBoxFlat.new()
	ps.bg_color = UITheme.BG_XUAN
	ps.set_border_width_all(2)
	ps.border_color = UITheme.TEXT_TITLE
	ps.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", ps)
	canvas.add_child(panel)

	var title = Label.new()
	title.text = "血泪篇 · 黄龙士让三子"
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UITheme.TEXT_TITLE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(20, 15)
	title.size = Vector2(560, 35)
	panel.add_child(title)

	var y_off = 60

	# 有进度：显示继续按钮
	if has_progress:
		var done = GameManager.xuelei_completed_games.size()
		var resume_btn = Button.new()
		resume_btn.text = "继续上次对局 (%d/3)" % done
		resume_btn.add_theme_font_override("font", _font)
		resume_btn.add_theme_font_size_override("font_size", 18)
		resume_btn.position = Vector2(150, y_off)
		resume_btn.size = Vector2(300, 45)
		resume_btn.pressed.connect(func():
			canvas.queue_free()
			_resume_xuelei()
		)
		panel.add_child(resume_btn)
		y_off += 65

	# ---- 选项一：重走徐星友的路 ----
	var path_label = Label.new()
	path_label.text = "重走徐星友的路"
	path_label.add_theme_font_override("font", _font)
	path_label.add_theme_font_size_override("font_size", 17)
	path_label.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	path_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	path_label.position = Vector2(20, y_off)
	path_label.size = Vector2(560, 25)
	panel.add_child(path_label)
	y_off += 28

	var replay_btn = Button.new()
	replay_btn.text = "19路 · 古谱中盘接手"
	replay_btn.add_theme_font_override("font", _font)
	replay_btn.add_theme_font_size_override("font_size", 16)
	replay_btn.position = Vector2(150, y_off)
	replay_btn.size = Vector2(300, 40)
	replay_btn.pressed.connect(func():
		canvas.queue_free()
		_start_xuelei_replay()
	)
	panel.add_child(replay_btn)
	var desc1 = Label.new()
	desc1.text = "回放真实古谱，从中盘接手续弈"
	desc1.add_theme_font_override("font", _font)
	desc1.add_theme_font_size_override("font_size", 12)
	desc1.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
	desc1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc1.position = Vector2(20, y_off + 42)
	desc1.size = Vector2(560, 18)
	panel.add_child(desc1)
	y_off += 72

	# ---- 选项二：自己挑战黄龙士 ----
	var challenge_label = Label.new()
	challenge_label.text = "自己挑战黄龙士"
	challenge_label.add_theme_font_override("font", _font)
	challenge_label.add_theme_font_size_override("font_size", 17)
	challenge_label.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	challenge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	challenge_label.position = Vector2(20, y_off)
	challenge_label.size = Vector2(560, 25)
	panel.add_child(challenge_label)
	y_off += 30

	var sizes = [
		{"size": 9, "label": "9路", "stones": [[2, 2, 1], [4, 4, 1], [6, 6, 1]]},
		{"size": 13, "label": "13路", "stones": [[3, 3, 1], [6, 6, 1], [9, 9, 1]]},
		{"size": 19, "label": "19路", "stones": [[3, 3, 1], [9, 9, 1], [15, 15, 1]]},
	]
	var bx = 120
	for s in sizes:
		var btn = Button.new()
		btn.text = s["label"]
		btn.add_theme_font_override("font", _font)
		btn.add_theme_font_size_override("font_size", 16)
		btn.position = Vector2(bx, y_off)
		btn.size = Vector2(110, 40)
		var bs = s["size"]
		var stones = s["stones"]
		btn.pressed.connect(func():
			canvas.queue_free()
			_start_xuelei_fresh(bs, stones)
		)
		panel.add_child(btn)
		bx += 130
	var desc2 = Label.new()
	desc2.text = "让三子开局，从头对弈，无古谱回放"
	desc2.add_theme_font_override("font", _font)
	desc2.add_theme_font_size_override("font_size", 12)
	desc2.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
	desc2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc2.position = Vector2(20, y_off + 42)
	desc2.size = Vector2(560, 18)
	panel.add_child(desc2)

	# 关闭按钮
	var close_btn = Button.new()
	close_btn.text = "✕"
	close_btn.add_theme_font_override("font", _font)
	close_btn.add_theme_font_size_override("font_size", 16)
	close_btn.position = Vector2(560, 5)
	close_btn.size = Vector2(30, 30)
	close_btn.pressed.connect(func(): canvas.queue_free())
	panel.add_child(close_btn)


func _start_xuelei_replay():
	# 重走徐星友的路：重置进度，使用原版19路古谱
	GameManager.xuelei_completed_games = []
	GameManager.xuelei_game_index = 0
	GameManager.save_progress()
	_enter_chapter("ch2_danghu")


func _start_xuelei_fresh(board_size, setup_stones):
	# 自己挑战黄龙士：重置进度，选择棋盘大小
	GameManager.xuelei_completed_games = []
	GameManager.xuelei_game_index = 0
	GameManager.save_progress()

	GameManager.start_chapter("ch2_danghu")
	var ch = GameManager.chapter_data
	ch["board_size"] = board_size
	ch["danghu_setup_stones"] = setup_stones

	# 生成无古谱的对局数据
	var fresh_games = []
	for i in range(10):
		fresh_games.append({"moves": [], "takeover_move": 0})
	ch["danghu_games"] = fresh_games

	GameManager.battle_cards = GameManager.default_battle_cards.duplicate()
	_proceed_to_chapter("ch2_danghu")


func _resume_xuelei():
	GameManager.start_chapter("ch2_danghu")
	var next_idx = GameManager.get_next_danghu_game()
	if next_idx < 0:
		get_tree().change_scene_to_file("res://scenes/world_map/world_map.tscn")
		return
	GameManager.start_danghu_game(next_idx)
	GameManager.battle_cards = GameManager.default_battle_cards.duplicate()
	get_tree().change_scene_to_file("res://scenes/go_board/go_board.tscn")


# ============================================================
# 出战棋魂卡选择弹窗
# ============================================================

func _show_battle_card_select(on_confirm):
	if _battle_select_canvas:
		_battle_select_canvas.queue_free()
		_battle_select_canvas = null
	var popup = CardSelectPopup.new()
	popup.setup_battle()
	popup.cards_confirmed.connect(func(cards):
		GameManager.battle_cards = cards.duplicate()
		_battle_select_canvas = null
		on_confirm.call()
	)
	popup.cancelled.connect(func():
		_battle_select_canvas = null
	)
	add_child(popup)
	_battle_select_canvas = popup





# ============================================================
# 商店 & 抽卡面板
# ============================================================

func _show_shop_panel():
	if shop_panel:
		shop_panel.queue_free()
		shop_panel = null
		return
	shop_panel = ShopPanel.new()
	shop_panel.closed.connect(func(): shop_panel = null)
	shop_panel.purchase_made.connect(_refresh_ui_buttons)
	add_child(shop_panel)

func _show_gacha_panel():
	if gacha_panel:
		gacha_panel.queue_free()
		gacha_panel = null
		return
	gacha_panel = GachaPanel.new()
	gacha_panel.closed.connect(func(): gacha_panel = null)
	gacha_panel.purchase_made.connect(_refresh_ui_buttons)
	add_child(gacha_panel)

# ============================================================
# 彩棋馆设置面板
# ============================================================

func _show_gambling_setup():
	if _gambling_setup:
		_gambling_setup.queue_free()
		_gambling_setup = null
	_gambling_setup = GamblingSetup.new()
	add_child(_gambling_setup)
	_gambling_setup.confirmed.connect(func(tier, multi):
		_gambling_setup = null
		GameManager.gambling_tier = tier
		GameManager.gambling_bet_multi = multi
		_enter_chapter("ch_gambling")
	)
	_gambling_setup.cancelled.connect(func():
		_gambling_setup = null
	)


func _refresh_ui_buttons():
	_refresh_sidebar()


# ============================================================
# 通知 (从 chapter_select.gd 迁移)
# ============================================================

func _show_notification():
	var msg = GameManager.get_pending_notification()
	if msg == "":
		return
	_show_one_notification(msg)


func _show_one_notification(msg):
	var canvas = CanvasLayer.new()
	canvas.layer = 30
	add_child(canvas)

	var lbl = Label.new()
	lbl.text = msg
	lbl.add_theme_font_override("font", ThemeDB.fallback_font)
	lbl.add_theme_font_size_override("font_size", 22)
	lbl.add_theme_color_override("font_color", UITheme.CLR_GOLD)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	lbl.offset_left = -400
	lbl.offset_top = -40
	lbl.offset_right = -10
	lbl.offset_bottom = -10
	canvas.add_child(lbl)

	var tw = create_tween()
	tw.tween_interval(2.0)
	tw.tween_property(lbl, "modulate:a", 0.0, 1.0)
	tw.tween_callback(func():
		lbl.queue_free()
		canvas.queue_free()
		# 显示队列中下一条通知
		var next = GameManager.get_pending_notification()
		if next != "":
			_show_one_notification(next)
	)
