extends Node2D

## 御城碁 — 16人单淘汰锦标赛
## 主线章节(jp_oshirogo): 首次夺冠 = complete_chapter
## 可重复: 完成后可选难度(Lv1-10) + 棋手池(日本/天下)
## 参赛者随机生成: 按power降序, prob=power/100参赛, 不足从顶补齐

const StoryDataScript = preload("res://scripts/story_data.gd")
const CardDataScript = preload("res://scripts/card_data.gd")
const InkWash = preload("res://scripts/ink_wash.gd")
const UITheme = preload("res://scripts/ui_theme.gd")

var _font = null
var pulse_time = 0.0

# 赛程数据
var participants = []    # 16人 [{name, house, icon, power, attrs, npc_card_attrs, board_lines}, ...]
var bracket = []         # 八强赛对阵 [[slot_a, slot_b], ...]
var round_winners = []   # [R1胜者slots, R2胜者slots, R3胜者slots, R4胜者slot]

# 按钮
var _start_btn = null
var _back_btn = null

# 状态提示
var _status_text = ""

# 选择UI
var _select_panel = null
var _select_preview_lbl = null
var _selected_level = 5
var _selected_pool = "japan"

# 日本卡牌ID
const JAPAN_CARD_IDS = [
	"card_genanyinshuo", "card_linyuanmei", "card_anyizhizhe",
	"card_dosaku", "card_jowa", "card_shuwa", "card_akaboshi",
	"card_shusaku", "card_shuei", "card_wuqingyuan",
	"card_xicun",
	"card_lintieyuanfang", "card_anyisuanying", "card_jingshangyinda",
	"card_linmenru", "card_anyixianjiao",
	"card_jingshangchunce", "card_jingshangdaojie", "card_anyisuanzhi",
]

# 家纹颜色
const HOUSE_COLORS = {
	"本因坊": Color(0.45, 0.2, 0.55),
	"安井": Color(0.2, 0.35, 0.65),
	"井上": Color(0.15, 0.5, 0.3),
	"林": Color(0.65, 0.25, 0.2),
	"中原": Color(0.7, 0.55, 0.15),
}

# 卡牌→家纹映射
const CARD_HOUSE = {
	"card_dosaku": "本因坊", "card_jowa": "本因坊",
	"card_shuwa": "本因坊", "card_shusaku": "本因坊",
	"card_shuei": "本因坊", "card_akaboshi": "本因坊",
	"card_genanyinshuo": "井上",
	"card_linyuanmei": "林", "card_anyizhizhe": "安井",
	"card_wuqingyuan": "中原",
	"card_lintieyuanfang": "林", "card_linmenru": "林",
	"card_anyisuanying": "安井", "card_anyixianjiao": "安井", "card_anyisuanzhi": "安井",
	"card_jingshangyinda": "井上", "card_jingshangchunce": "井上", "card_jingshangdaojie": "井上",
}

# 布局常量
const BRACKET_LEFT = 40
const BRACKET_TOP = 85
const SLOT_W = 120
const SLOT_H = 28
const ROUND_GAP = 170
const MATCH_GAP_V = 8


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

	# 检查是否刚被淘汰返回
	if GameManager.oshirogo_active:
		GameManager.oshirogo_active = false

	var rd = GameManager.oshirogo_round

	if rd == -1:
		# 未在锦标赛中
		if not GameManager.oshirogo_first_completed:
			# 首次: 显示intro, 然后固定设置开始
			if GameManager.oshirogo_best == -1:
				GameManager.oshirogo_best = 0
				GameManager.save_progress()
				_show_intro_dialogue()
				return
			else:
				# intro已看过但还没夺冠 → 直接用固定设置开始
				_start_first_tournament()
		else:
			# 已完成过: 显示选择UI
			_show_selection_ui()
		return
	else:
		# 正在锦标赛中: 恢复参赛者数据
		_restore_tournament()


func _start_first_tournament():
	# 首次: 难度跟随全局设定, 固定日本棋手
	var level_map = {"easy": 3, "medium": 5, "hard": 7, "master": 10}
	var lv = level_map.get(GameManager.game_difficulty, 5)
	GameManager.oshirogo_level = lv
	GameManager.oshirogo_pool = "japan"
	_start_new_tournament(lv, "japan")


func _restore_tournament():
	# 从存档恢复参赛者
	if GameManager.oshirogo_participants_data.size() == 16:
		participants = GameManager.oshirogo_participants_data.duplicate(true)
	else:
		# 存档损坏, 用当前设置重新生成
		participants = _generate_participants(GameManager.oshirogo_level, GameManager.oshirogo_pool)
		GameManager.oshirogo_participants_data = participants.duplicate(true)

	# 重建赛程
	bracket = _build_bracket(participants)
	_rebuild_round_winners()

	# 如果刚赢了上一轮(advance_oshirogo已+1), 处理
	var rd = GameManager.oshirogo_round
	if rd > 0 and rd <= 4:
		_finalize_player_win(rd - 1)
		if rd <= 3:
			_resolve_npc_matches(rd)
			GameManager.save_progress()
		_rebuild_round_winners()

	_create_buttons()
	_update_status()


func _start_new_tournament(level, pool):
	# 生成参赛者 + 赛程
	participants = _generate_participants(level, pool)
	bracket = _build_bracket(participants)

	# 保存到GameManager
	GameManager.oshirogo_participants_data = participants.duplicate(true)
	GameManager.oshirogo_round = 0
	GameManager.oshirogo_results = []
	_resolve_npc_matches(0)
	GameManager.save_progress()

	_rebuild_round_winners()
	_create_buttons()
	_update_status()


func _process(delta):
	pulse_time += delta
	queue_redraw()


# ============================================================
# 参赛者生成
# ============================================================

func _generate_participants(level, pool):
	var candidates = []

	# 1. 从卡牌系统构建候选
	if pool == "japan":
		# 日本卡牌(10张)
		for c in CardDataScript.get_all_cards():
			if c["id"] in JAPAN_CARD_IDS:
				var attrs = CardDataScript.get_attrs_at_level(c, level)
				var avg = _attrs_avg(attrs)
				candidates.append({
					"name": c["name"], "icon": c.get("icon", ""),
					"house": CARD_HOUSE.get(c["id"], ""),
					"power": avg, "attrs": attrs,
					"npc_card_attrs": attrs,
					"card_id": c["id"],
					"board_lines": _card_board_lines(c["name"]),
				})
	else:
		# 天下棋手(全部51张卡)
		for c in CardDataScript.get_all_cards():
			var attrs = CardDataScript.get_attrs_at_level(c, level)
			var avg = _attrs_avg(attrs)
			var house = CARD_HOUSE.get(c["id"], "中原")
			candidates.append({
				"name": c["name"], "icon": c.get("icon", ""),
				"house": house,
				"power": avg, "attrs": attrs,
				"npc_card_attrs": attrs,
				"card_id": c["id"],
				"board_lines": _card_board_lines(c["name"]),
			})

	# 2. 按power降序
	candidates.sort_custom(func(a, b): return a["power"] > b["power"])

	# 3. 随机选择: 概率 = power/100
	var selected = []
	for c in candidates:
		if selected.size() >= 15:
			break
		if randf() < c["power"] / 100.0:
			selected.append(c)

	# 4. 不足15人从顶部补齐
	for c in candidates:
		if selected.size() >= 15:
			break
		var already = false
		for s in selected:
			if s["name"] == c["name"]:
				already = true
				break
		if not already:
			selected.append(c)

	# 5. 构建16人(slot 0=玩家)
	var pname = GameManager.player_name if GameManager.player_name != "" else "你"
	var player_power = GameManager.get_soul_power()
	var result = [{
		"name": pname, "house": "中原", "icon": "🀄",
		"power": player_power, "attrs": {},
		"npc_card_attrs": {}, "card_id": "", "board_lines": [],
	}]
	for s in selected:
		result.append(s)

	return result



func _attrs_avg(attrs):
	if attrs.size() == 0:
		return 0
	var total = 0
	for v in attrs.values():
		total += v
	return roundi(float(total) / attrs.size())


func _card_board_lines(npc_name):
	return ["%s：「御城碁之上，一决胜负。」" % npc_name]


# ============================================================
# 经典种子赛程
# ============================================================

func _build_bracket(parts):
	# 按power排名1-16, 种子对阵: 1v16, 8v9, 4v13, 5v12, 2v15, 7v10, 3v14, 6v11
	var indices = range(parts.size())
	# 按power降序排名
	var sorted_idx = indices.duplicate()
	sorted_idx.sort_custom(func(a, b): return parts[a]["power"] > parts[b]["power"])

	# 种子位序
	var seed_order = [0, 15, 7, 8, 3, 12, 4, 11, 1, 14, 6, 9, 2, 13, 5, 10]
	var seeded = []
	seeded.resize(16)
	for i in range(mini(sorted_idx.size(), 16)):
		seeded[seed_order[i]] = sorted_idx[i]

	# 构建八强对阵
	var matches = []
	for i in range(0, 16, 2):
		matches.append([seeded[i], seeded[i + 1]])
	return matches


# ============================================================
# 轮次管理 (保持原有逻辑)
# ============================================================

func _rebuild_round_winners():
	round_winners = []
	var results = GameManager.oshirogo_results
	for ri in range(results.size()):
		if results[ri] is Array:
			round_winners.append(results[ri])
		else:
			round_winners.append([])


func _get_round_matchups(round_idx):
	if round_idx == 0:
		return bracket.duplicate()
	if round_idx - 1 >= round_winners.size():
		return []
	var prev = round_winners[round_idx - 1]
	var matchups = []
	for i in range(0, prev.size(), 2):
		if i + 1 < prev.size():
			matchups.append([prev[i], prev[i + 1]])
	return matchups


func _get_player_opponent_slot():
	var rd = GameManager.oshirogo_round
	if rd < 0 or rd > 3:
		return -1
	var matchups = _get_round_matchups(rd)
	for m in matchups:
		if m[0] == 0:
			return m[1]
		if m[1] == 0:
			return m[0]
	return -1


func _resolve_npc_matches(round_idx):
	var matchups = _get_round_matchups(round_idx)
	var winners = []
	for m in matchups:
		var a = m[0]
		var b = m[1]
		if a == 0 or b == 0:
			winners.append(-1)
			continue
		var pa = participants[a]["power"]
		var pb = participants[b]["power"]
		winners.append(a if pa >= pb else b)

	while GameManager.oshirogo_results.size() <= round_idx:
		GameManager.oshirogo_results.append([])
	GameManager.oshirogo_results[round_idx] = winners
	_rebuild_round_winners()


func _finalize_player_win(round_idx):
	if round_idx >= GameManager.oshirogo_results.size():
		return
	var results = GameManager.oshirogo_results[round_idx]
	for i in range(results.size()):
		if results[i] == -1:
			results[i] = 0
			break
	_rebuild_round_winners()


# ============================================================
# UI 按钮 & 状态
# ============================================================

func _create_buttons():
	var rd = GameManager.oshirogo_round

	_start_btn = Button.new()
	_start_btn.custom_minimum_size = Vector2(160, 46)
	_start_btn.add_theme_font_size_override("font_size", 20)
	_start_btn.add_theme_font_override("font", ThemeDB.fallback_font)
	_start_btn.position = Vector2(560, 660)
	add_child(_start_btn)

	if rd == -1:
		if not GameManager.oshirogo_first_completed:
			_start_btn.text = "参赛"
			_start_btn.pressed.connect(_start_first_tournament)
		else:
			_start_btn.text = "选择设置"
			_start_btn.pressed.connect(_show_selection_ui)
	elif rd >= 0 and rd <= 3:
		var round_names = ["八强赛", "四强赛", "半决赛", "决赛"]
		_start_btn.text = "开始对弈 · " + round_names[rd]
		_start_btn.pressed.connect(_on_start_match)
	elif rd >= 4:
		_start_btn.text = "再来一次"
		_start_btn.pressed.connect(func():
			GameManager.reset_oshirogo()
			if GameManager.oshirogo_first_completed:
				_show_selection_ui()
			else:
				_start_first_tournament()
		)

	_back_btn = Button.new()
	_back_btn.text = "返回日本"
	_back_btn.custom_minimum_size = Vector2(120, 42)
	_back_btn.add_theme_font_size_override("font_size", 18)
	_back_btn.add_theme_font_override("font", ThemeDB.fallback_font)
	_back_btn.position = Vector2(50, 660)
	_back_btn.pressed.connect(func():
		get_tree().change_scene_to_file("res://scenes/japan_map/japan_map.tscn")
	)
	add_child(_back_btn)


func _update_status():
	var rd = GameManager.oshirogo_round
	if rd == -1:
		if GameManager.oshirogo_best >= 0:
			var round_names = ["八强赛", "四强赛", "半决赛", "决赛"]
			var best_name = round_names[mini(GameManager.oshirogo_best, 3)]
			_status_text = "Lv%d · 历史最佳: %s  夺冠: %d次" % [GameManager.oshirogo_level, best_name, GameManager.oshirogo_wins]
		else:
			_status_text = ""
	elif rd >= 4:
		_status_text = "恭喜夺冠！ 累计 %d 次" % GameManager.oshirogo_wins
	else:
		var opp_slot = _get_player_opponent_slot()
		if opp_slot > 0 and opp_slot < participants.size():
			var opp = participants[opp_slot]
			_status_text = "下一个对手: %s (战力%d)" % [opp["name"], opp["power"]]
		else:
			_status_text = ""


func _on_start_match():
	var opp_slot = _get_player_opponent_slot()
	if opp_slot <= 0 or opp_slot >= participants.size():
		return
	var opp = participants[opp_slot]
	GameManager.start_oshirogo_match(opp)
	get_tree().change_scene_to_file("res://scenes/go_board/go_board.tscn")


func _refresh_buttons():
	if _start_btn:
		_start_btn.queue_free()
		_start_btn = null
	if _back_btn:
		_back_btn.queue_free()
		_back_btn = null
	_create_buttons()


func _show_intro_dialogue():
	var pages = StoryDataScript.get_oshirogo_intro()
	GameManager.show_dialogue(pages, "res://scenes/oshirogo/oshirogo.tscn")
	get_tree().change_scene_to_file("res://scenes/story/intro.tscn")


# ============================================================
# 选择UI (重复参赛时)
# ============================================================

func _show_selection_ui():
	if _select_panel:
		_select_panel.queue_free()
	_selected_level = GameManager.oshirogo_level
	_selected_pool = GameManager.oshirogo_pool

	_select_panel = CanvasLayer.new()
	add_child(_select_panel)

	var bg = ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = UITheme.BG_XUAN
	_select_panel.add_child(bg)

	var center = VBoxContainer.new()
	center.set_anchors_preset(Control.PRESET_CENTER)
	center.offset_left = -320
	center.offset_top = -240
	center.offset_right = 320
	center.offset_bottom = 240
	center.add_theme_constant_override("separation", 14)
	bg.add_child(center)

	# 标题
	var title = Label.new()
	title.text = "御城碁 · 参赛设置"
	title.add_theme_font_override("font", ThemeDB.fallback_font)
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", UITheme.TEXT_TITLE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(title)

	# 难度选择
	var diff_label = Label.new()
	diff_label.text = "NPC等级"
	diff_label.add_theme_font_override("font", ThemeDB.fallback_font)
	diff_label.add_theme_font_size_override("font_size", 18)
	diff_label.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	center.add_child(diff_label)

	var diff_box = HBoxContainer.new()
	diff_box.add_theme_constant_override("separation", 6)
	diff_box.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(diff_box)

	var _level_btns = []
	for lv in range(1, 11):
		var btn = Button.new()
		btn.text = "Lv%d" % lv
		btn.custom_minimum_size = Vector2(52, 38)
		btn.add_theme_font_size_override("font_size", 14)
		var lvv = lv
		btn.pressed.connect(func():
			_selected_level = lvv
			_update_level_buttons(_level_btns)
			_update_preview()
		)
		diff_box.add_child(btn)
		_level_btns.append(btn)
	_update_level_buttons(_level_btns)

	# 棋手池
	var pool_label = Label.new()
	pool_label.text = "棋手池"
	pool_label.add_theme_font_override("font", ThemeDB.fallback_font)
	pool_label.add_theme_font_size_override("font_size", 18)
	pool_label.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	center.add_child(pool_label)

	var pool_box = HBoxContainer.new()
	pool_box.add_theme_constant_override("separation", 12)
	pool_box.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(pool_box)

	var _pool_btns = []
	var pools = [["japan", "日本棋手 (19选15)"], ["all", "天下棋手 (51选15)"]]
	for p in pools:
		var btn = Button.new()
		btn.text = p[1]
		btn.custom_minimum_size = Vector2(200, 42)
		btn.add_theme_font_size_override("font_size", 16)
		var pkey = p[0]
		btn.pressed.connect(func():
			_selected_pool = pkey
			_update_pool_buttons(_pool_btns)
			_update_preview()
		)
		pool_box.add_child(btn)
		_pool_btns.append(btn)
	_update_pool_buttons(_pool_btns)

	# 预览
	_select_preview_lbl = Label.new()
	_select_preview_lbl.add_theme_font_override("font", ThemeDB.fallback_font)
	_select_preview_lbl.add_theme_font_size_override("font_size", 15)
	_select_preview_lbl.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
	_select_preview_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(_select_preview_lbl)

	# 历史
	var history = Label.new()
	if GameManager.oshirogo_best >= 0:
		var rnames = ["八强赛", "四强赛", "半决赛", "决赛"]
		history.text = "最佳: %s · 冠军 ×%d" % [rnames[mini(GameManager.oshirogo_best, 3)], GameManager.oshirogo_wins]
	else:
		history.text = ""
	history.add_theme_font_override("font", ThemeDB.fallback_font)
	history.add_theme_font_size_override("font_size", 14)
	history.add_theme_color_override("font_color", Color(0.5, 0.45, 0.35))
	history.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(history)

	# 按钮行
	var btn_box = HBoxContainer.new()
	btn_box.add_theme_constant_override("separation", 20)
	btn_box.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(btn_box)

	var confirm = Button.new()
	confirm.text = "开始抽签"
	confirm.custom_minimum_size = Vector2(140, 46)
	confirm.add_theme_font_size_override("font_size", 20)
	confirm.pressed.connect(func():
		GameManager.oshirogo_level = _selected_level
		GameManager.oshirogo_pool = _selected_pool
		_select_panel.queue_free()
		_select_panel = null
		_select_preview_lbl = null
		_start_new_tournament(_selected_level, _selected_pool)
	)
	btn_box.add_child(confirm)

	var cancel = Button.new()
	cancel.text = "返回日本"
	cancel.custom_minimum_size = Vector2(120, 46)
	cancel.add_theme_font_size_override("font_size", 18)
	cancel.pressed.connect(func():
		get_tree().change_scene_to_file("res://scenes/japan_map/japan_map.tscn")
	)
	btn_box.add_child(cancel)

	_update_preview()


func _update_level_buttons(btns):
	for i in range(btns.size()):
		var lv = i + 1
		if lv == _selected_level:
			btns[i].add_theme_color_override("font_color", Color(0.9, 0.85, 0.7))
			var sb = StyleBoxFlat.new()
			var t = float(lv - 1) / 9.0
			sb.bg_color = Color(0.15 + t * 0.55, 0.5 - t * 0.35, 0.3 - t * 0.15)
			sb.set_corner_radius_all(4)
			btns[i].add_theme_stylebox_override("normal", sb)
		else:
			btns[i].remove_theme_color_override("font_color")
			btns[i].remove_theme_stylebox_override("normal")


func _update_pool_buttons(btns):
	for i in range(btns.size()):
		var key = "japan" if i == 0 else "all"
		if key == _selected_pool:
			var sb = StyleBoxFlat.new()
			sb.bg_color = Color(0.25, 0.35, 0.55)
			sb.set_corner_radius_all(4)
			btns[i].add_theme_stylebox_override("normal", sb)
			btns[i].add_theme_color_override("font_color", Color(0.9, 0.9, 0.85))
		else:
			btns[i].remove_theme_stylebox_override("normal")
			btns[i].remove_theme_color_override("font_color")


func _update_preview():
	if not _select_preview_lbl or not is_instance_valid(_select_preview_lbl):
		return
	var your_power = GameManager.get_soul_power()
	var pool_name = "日本棋手" if _selected_pool == "japan" else "天下棋手"
	_select_preview_lbl.text = "Lv%d · %s · 你的战力: %d" % [_selected_level, pool_name, your_power]


# ============================================================
# 绘制
# ============================================================

func _draw():
	if _select_panel:
		return  # 选择UI时不画bracket
	if participants.size() < 16:
		_draw_decorations()
		_draw_title()
		return
	_draw_decorations()
	_draw_title()
	_draw_bracket()
	_draw_status()


func _draw_decorations():
	var border_color = Color(0.7, 0.55, 0.2, 0.15)
	draw_rect(Rect2(10, 10, 1260, 700), border_color, false, 3.0)
	draw_rect(Rect2(15, 15, 1250, 690), Color(0.75, 0.6, 0.25, 0.08), false, 1.5)
	InkWash.draw_mist(self, 640, 360, 0.03)
	InkWash.draw_waves(self, 100, 640, 1080, 8)


func _draw_title():
	draw_string(_font, Vector2(440, 40), "御城碁 · 将军御前棋战", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, UITheme.TEXT_TITLE)
	var pool_name = "日本棋手" if GameManager.oshirogo_pool == "japan" else "天下棋手"
	var sub = "Lv%d · %s · 十六人淘汰" % [GameManager.oshirogo_level, pool_name]
	draw_string(_font, Vector2(480, 68), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.5, 0.45, 0.35))


func _draw_status():
	if _status_text == "":
		return
	draw_string(_font, Vector2(350, 650), _status_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.45, 0.35, 0.15))


func _draw_bracket():
	var rd = GameManager.oshirogo_round

	var round_names = ["八强赛", "四强赛", "半决赛", "决赛"]
	for ri in range(4):
		var rx = BRACKET_LEFT + ri * ROUND_GAP + SLOT_W / 2 - 20
		draw_string(_font, Vector2(rx, BRACKET_TOP - 5), round_names[ri], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UITheme.TEXT_MEDIUM)

	var champion_x = BRACKET_LEFT + 4 * ROUND_GAP
	draw_string(_font, Vector2(champion_x, BRACKET_TOP - 5), "冠军", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UITheme.CLR_GOLD)

	# Round 1
	for mi in range(bracket.size()):
		var match_a = bracket[mi][0]
		var match_b = bracket[mi][1]
		var y_base = BRACKET_TOP + mi * (SLOT_H * 2 + MATCH_GAP_V + 12)
		var x = BRACKET_LEFT

		var is_player_match = (match_a == 0 or match_b == 0)
		var is_current = (rd == 0 and is_player_match)

		_draw_slot(x, y_base, match_a, is_current, 0)
		_draw_slot(x, y_base + SLOT_H + 2, match_b, is_current, 0)

		var mid_y = y_base + SLOT_H + 1
		var line_x = x + SLOT_W + 4
		draw_line(Vector2(line_x, y_base + SLOT_H / 2), Vector2(line_x, mid_y), Color(0.4, 0.38, 0.3, 0.5), 1.5)
		draw_line(Vector2(line_x, mid_y), Vector2(line_x, y_base + SLOT_H + 2 + SLOT_H / 2), Color(0.4, 0.38, 0.3, 0.5), 1.5)
		var next_x = BRACKET_LEFT + ROUND_GAP
		draw_line(Vector2(line_x, mid_y), Vector2(next_x - 4, mid_y), Color(0.4, 0.38, 0.3, 0.5), 1.5)

	# Round 2-4
	for ri in range(1, 4):
		var prev_count = 8 >> ri
		var matchups = _get_round_matchups(ri)
		var x = BRACKET_LEFT + ri * ROUND_GAP

		for mi in range(prev_count):
			var feeder_mi_a = mi * 2
			var feeder_mi_b = mi * 2 + 1
			var ya = _get_match_center_y(ri - 1, feeder_mi_a)
			var yb = _get_match_center_y(ri - 1, feeder_mi_b)
			var center_y = (ya + yb) / 2.0

			if mi < matchups.size():
				var slot_a = matchups[mi][0]
				var slot_b = matchups[mi][1]
				var is_player_match = (slot_a == 0 or slot_b == 0)
				var is_current = (rd == ri and is_player_match)

				_draw_slot(x, center_y - SLOT_H - 1, slot_a, is_current, ri)
				_draw_slot(x, center_y + 1, slot_b, is_current, ri)

				if ri < 3:
					var line_x = x + SLOT_W + 4
					draw_line(Vector2(line_x, center_y - SLOT_H / 2 - 1), Vector2(line_x, center_y + SLOT_H / 2 + 1), Color(0.4, 0.38, 0.3, 0.5), 1.5)
					var next_x = BRACKET_LEFT + (ri + 1) * ROUND_GAP
					draw_line(Vector2(line_x, center_y), Vector2(next_x - 4, center_y), Color(0.4, 0.38, 0.3, 0.5), 1.5)
			else:
				_draw_empty_slot(x, center_y - SLOT_H / 2)

	# 冠军
	if rd >= 4 and round_winners.size() >= 4 and round_winners[3].size() > 0:
		var winner_slot = round_winners[3][0]
		var cy = _get_match_center_y(3, 0)
		var cx = champion_x
		var rect = Rect2(cx, cy - SLOT_H / 2, SLOT_W, SLOT_H)
		draw_rect(rect, Color(0.75, 0.6, 0.15, 0.3))
		draw_rect(rect, UITheme.CLR_GOLD, false, 2.5)
		var pname = _get_participant_name(winner_slot)
		draw_string(_font, Vector2(cx + 6, cy + 5), pname, HORIZONTAL_ALIGNMENT_LEFT, SLOT_W - 12, 13, UITheme.TEXT_TITLE)
		var prev_cy = _get_match_center_y(2, 0)
		var prev_cy2 = _get_match_center_y(2, 1)
		var final_cy = (prev_cy + prev_cy2) / 2.0
		draw_line(Vector2(BRACKET_LEFT + 3 * ROUND_GAP + SLOT_W + 4, final_cy), Vector2(cx - 4, cy), Color(0.6, 0.45, 0.1, 0.5), 1.5)


func _get_match_center_y(round_idx, match_idx):
	if round_idx == 0:
		var y_base = BRACKET_TOP + match_idx * (SLOT_H * 2 + MATCH_GAP_V + 12)
		return y_base + SLOT_H + 1
	var feeder_a = match_idx * 2
	var feeder_b = match_idx * 2 + 1
	var ya = _get_match_center_y(round_idx - 1, feeder_a)
	var yb = _get_match_center_y(round_idx - 1, feeder_b)
	return (ya + yb) / 2.0


func _draw_slot(x, y, slot_idx, is_current_match, round_idx):
	var rect = Rect2(x, y, SLOT_W, SLOT_H)
	var is_eliminated = _is_slot_eliminated(slot_idx, round_idx)

	var bg_color = Color(0.92, 0.93, 0.91, 0.6)
	if slot_idx == 0:
		bg_color = Color(0.85, 0.8, 0.65, 0.5)
	if is_eliminated:
		bg_color = Color(0.85, 0.85, 0.83, 0.3)
	draw_rect(rect, bg_color)

	var border_color = Color(0.5, 0.48, 0.4, 0.6)
	if is_current_match and not is_eliminated:
		var a = 0.6 + sin(pulse_time * 3.0) * 0.3
		border_color = Color(0.7, 0.55, 0.15, a)
	draw_rect(rect, border_color, false, 1.5)

	if slot_idx >= 0 and slot_idx < participants.size():
		var house = participants[slot_idx].get("house", "")
		var hc = HOUSE_COLORS.get(house, Color(0.5, 0.5, 0.5))
		if is_eliminated:
			hc = Color(hc.r, hc.g, hc.b, 0.3)
		draw_rect(Rect2(x, y, 4, SLOT_H), hc)

	var pname = _get_participant_name(slot_idx)
	var text_color = UITheme.TEXT_PRIMARY
	if is_eliminated:
		text_color = Color(0.55, 0.55, 0.52)
	if slot_idx == 0:
		text_color = Color(0.5, 0.35, 0.1)
	draw_string(_font, Vector2(x + 8, y + SLOT_H - 8), pname, HORIZONTAL_ALIGNMENT_LEFT, SLOT_W - 14, 12, text_color)


func _draw_empty_slot(x, y):
	var rect = Rect2(x, y, SLOT_W, SLOT_H)
	draw_rect(rect, Color(0.9, 0.9, 0.88, 0.3))
	draw_rect(rect, Color(0.6, 0.58, 0.55, 0.3), false, 1.0)
	draw_string(_font, Vector2(x + 8, y + SLOT_H - 8), "—", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.6, 0.58, 0.55))


func _get_participant_name(slot_idx):
	if slot_idx < 0 or slot_idx >= participants.size():
		return "—"
	return participants[slot_idx]["name"]


func _is_slot_eliminated(slot_idx, shown_round):
	if shown_round >= round_winners.size():
		return false
	var winners = round_winners[shown_round]
	var matchups = _get_round_matchups(shown_round)
	var in_round = false
	for m in matchups:
		if m[0] == slot_idx or m[1] == slot_idx:
			in_round = true
			break
	if not in_round:
		return false
	return not winners.has(slot_idx) and winners.size() > 0 and not winners.has(-1)
