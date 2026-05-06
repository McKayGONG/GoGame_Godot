extends Node2D

## 天下英雄榜 — 棋魂塔全球排行榜
## 从 Firebase Firestore 加载排名数据

const CardDataScript = preload("res://scripts/card_data.gd")
const UITheme = preload("res://scripts/ui_theme.gd")

var view = "loading"  # "loading" | "list" | "error"
var current_tower = "9"
var entries = []
var player_entry = null
var player_rank = -1
var error_msg = ""
var scroll_offset = 0
var pulse_time = 0.0
var _friend_add_msg = ""
var _friend_add_time = 0.0

const TOWER_KEYS = ["9", "13", "19"]
const TOWER_LABELS = {"9": "九路塔", "13": "十三路塔", "19": "十九路塔"}
const ROW_H = 30
const VISIBLE_ROWS = 16
const TABLE_Y = 100
const TABLE_X = 60

func _ready():
	GameManager.play_bgm("bgm_menu")
	var bg = ColorRect.new()
	bg.position = Vector2(-20, -20)
	bg.size = Vector2(1300, 740)
	bg.color = UITheme.BG_XUAN
	bg.z_index = -1
	add_child(bg)

	_fetch_leaderboard()


func _process(delta):
	pulse_time += delta
	if _friend_add_time > 0:
		_friend_add_time -= delta
		if _friend_add_time <= 0:
			_friend_add_msg = ""
		queue_redraw()
	if view == "loading":
		queue_redraw()


func _on_lb_friend_sent(success, msg):
	_friend_add_msg = msg
	_friend_add_time = 3.0
	queue_redraw()


func _fetch_leaderboard():
	view = "loading"
	entries = []
	player_rank = -1
	player_entry = null
	queue_redraw()

	# 断开旧连接 (防重复)
	if FirebaseClient.leaderboard_loaded.is_connected(_on_data):
		FirebaseClient.leaderboard_loaded.disconnect(_on_data)
	if FirebaseClient.leaderboard_error.is_connected(_on_error):
		FirebaseClient.leaderboard_error.disconnect(_on_error)
	if FirebaseClient.player_rank_loaded.is_connected(_on_player_rank):
		FirebaseClient.player_rank_loaded.disconnect(_on_player_rank)

	FirebaseClient.leaderboard_loaded.connect(_on_data, CONNECT_ONE_SHOT)
	FirebaseClient.leaderboard_error.connect(_on_error, CONNECT_ONE_SHOT)

	FirebaseClient.fetch_leaderboard(current_tower, 50)

	# 同时查自己的文档
	if GameManager.player_uid != "":
		FirebaseClient.player_rank_loaded.connect(_on_player_rank, CONNECT_ONE_SHOT)
		FirebaseClient.fetch_player_doc(GameManager.player_uid)


func _on_data(data):
	entries = data
	# 在结果中找自己
	for i in range(entries.size()):
		if entries[i].get("player_uid", "") == GameManager.player_uid:
			player_rank = i + 1
			player_entry = entries[i]
			break
	view = "list"
	queue_redraw()


func _on_player_rank(_rank, entry):
	# 如果不在 top 50 里，用单独查回来的数据
	if player_rank < 0 and entry != null:
		player_entry = entry
	queue_redraw()


func _on_error(msg):
	error_msg = msg
	view = "error"
	queue_redraw()


func _input(event):
	if not (event is InputEventMouseButton and event.pressed):
		return
	var local = event.position - global_position

	if event.button_index == MOUSE_BUTTON_LEFT:
		# 塔标签
		var tab_x = 400
		for tk in TOWER_KEYS:
			if Rect2(tab_x, 15, 100, 30).has_point(local):
				if tk != current_tower:
					GameManager.play_sfx("button_click")
					current_tower = tk
					scroll_offset = 0
					_fetch_leaderboard()
				return
			tab_x += 110

		# +友 点击
		if view == "list":
			for i in range(VISIBLE_ROWS):
				var ei = scroll_offset + i
				if ei >= entries.size():
					break
				var fy = TABLE_Y + i * ROW_H
				var is_me = entries[ei].get("player_uid", "") == GameManager.player_uid
				if not is_me:
					if Rect2(TABLE_X + 915, fy - 4, 60, ROW_H).has_point(local):
						var euid = entries[ei].get("player_uid", "")
						if euid != "" and euid not in GameManager.friends_list:
							FirebaseClient.send_friend_request(GameManager.player_uid, euid)
							_friend_add_msg = "申请已发送"
							_friend_add_time = 3.0
							if not FirebaseClient.friend_request_sent.is_connected(_on_lb_friend_sent):
								FirebaseClient.friend_request_sent.connect(_on_lb_friend_sent)
						return

		# 返回按钮
		if Rect2(540, 660, 200, 38).has_point(local):
			GameManager.play_sfx("button_click")
			get_tree().change_scene_to_file("res://scenes/world_map/world_map.tscn")
			return

		# 重试按钮 (error 状态)
		if view == "error" and Rect2(540, 400, 200, 40).has_point(local):
			GameManager.play_sfx("button_click")
			_fetch_leaderboard()
			return

	# 滚轮
	var max_scroll = maxi(0, entries.size() - VISIBLE_ROWS)
	if event.button_index == MOUSE_BUTTON_WHEEL_UP:
		scroll_offset = maxi(0, scroll_offset - 3)
		queue_redraw()
	elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		scroll_offset = mini(max_scroll, scroll_offset + 3)
		queue_redraw()


func _draw():
	var font = ThemeDB.fallback_font
	var ink_dark = UITheme.TEXT_PRIMARY
	var ink_mid = UITheme.TEXT_MEDIUM
	var ink_light = UITheme.TEXT_SECONDARY
	var indigo = Color(0.2, 0.3, 0.6)
	var sep_color = Color(0.75, 0.72, 0.66)

	# 标题
	draw_string(font, Vector2(120, 42), "天 下 英 雄 榜", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, indigo)

	# 三塔标签
	var tab_x = 400
	for tk in TOWER_KEYS:
		var is_active = tk == current_tower
		var tw = 100
		var label = TOWER_LABELS[tk]
		if is_active:
			draw_rect(Rect2(tab_x, 15, tw, 30), Color(0.6, 0.45, 0.1, 0.25))
			draw_rect(Rect2(tab_x, 15, tw, 30), UITheme.CLR_GOLD, false, 2.0)
			draw_string(font, Vector2(tab_x + 14, 37), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, indigo)
		else:
			draw_rect(Rect2(tab_x, 15, tw, 30), Color(0.85, 0.83, 0.8))
			draw_string(font, Vector2(tab_x + 14, 37), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink_light)
		tab_x += tw + 10

	# 分隔线
	draw_line(Vector2(TABLE_X, 55), Vector2(1220, 55), sep_color, 1.0)

	if view == "loading":
		_draw_loading(font, ink_mid)
	elif view == "error":
		_draw_error(font, ink_mid)
	elif view == "list":
		_draw_list(font, ink_dark, ink_mid, ink_light, indigo, sep_color)

	# 返回按钮
	draw_rect(Rect2(540, 660, 200, 38), Color(0.15, 0.17, 0.2))
	draw_string(font, Vector2(600, 685), "返回", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UITheme.TEXT_INVERSE)


func _draw_loading(font, ink_mid):
	var dots = ".".repeat(int(pulse_time * 2) % 4)
	draw_string(font, Vector2(560, 360), "加载中" + dots, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, ink_mid)


func _draw_error(font, ink_mid):
	draw_string(font, Vector2(480, 350), error_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UITheme.CLR_DEFEAT)
	draw_rect(Rect2(540, 400, 200, 40), Color(0.15, 0.17, 0.2))
	draw_string(font, Vector2(610, 427), "重试", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UITheme.TEXT_INVERSE)


func _draw_list(font, ink_dark, ink_mid, ink_light, indigo, sep_color):
	var order_field = "tower_%s" % current_tower

	# 表头
	var hy = 75
	draw_string(font, Vector2(TABLE_X + 10, hy), "#", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink_light)
	draw_string(font, Vector2(TABLE_X + 50, hy), "名字", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink_light)
	draw_string(font, Vector2(TABLE_X + 300, hy), "层数", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink_light)
	draw_string(font, Vector2(TABLE_X + 400, hy), "战力", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink_light)
	draw_string(font, Vector2(TABLE_X + 500, hy), "阵容", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink_light)
	draw_line(Vector2(TABLE_X, 82), Vector2(1220, 82), sep_color, 1.0)

	# 排行列表
	var rank_colors = [
		Color(0.6, 0.45, 0.1),    # 金
		Color(0.5, 0.48, 0.42),   # 银
		Color(0.55, 0.38, 0.2),   # 铜
	]

	for i in range(VISIBLE_ROWS):
		var ei = scroll_offset + i
		if ei >= entries.size():
			break
		var e = entries[ei]
		var y = TABLE_Y + i * ROW_H
		var rank = ei + 1
		var is_me = e.get("player_uid", "") == GameManager.player_uid

		# 自己行高亮
		if is_me:
			draw_rect(Rect2(TABLE_X, y - 4, 1160, ROW_H - 2), Color(indigo.r, indigo.g, indigo.b, 0.12))
			draw_rect(Rect2(TABLE_X, y - 4, 1160, ROW_H - 2), indigo, false, 1.5)

		# 排名
		var rank_c = ink_dark
		if rank <= 3:
			rank_c = rank_colors[rank - 1]
		draw_string(font, Vector2(TABLE_X + 10, y + 16), str(rank), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, rank_c)

		# 名字
		var name_c = indigo if is_me else ink_dark
		var display_name = e.get("player_name", "???")
		if is_me:
			display_name += " (你)"
		draw_string(font, Vector2(TABLE_X + 50, y + 16), display_name, HORIZONTAL_ALIGNMENT_LEFT, 240, 14, name_c)

		# 层数
		var floor_val = e.get(order_field, 0)
		draw_string(font, Vector2(TABLE_X + 300, y + 16), str(floor_val), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink_dark)

		# 战力
		var power_val = e.get("soul_power", 0)
		draw_string(font, Vector2(TABLE_X + 400, y + 16), str(power_val), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink_mid)

		# 阵容图标
		var lineup = e.get("lineup", [])
		var lx = TABLE_X + 500
		for card in lineup:
			if card is Dictionary:
				var icon = card.get("card_icon", "")
				var tier = card.get("card_tier", "white")
				var tc = CardDataScript.get_tier_color(tier)
				draw_string(font, Vector2(lx, y + 16), icon, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, tc)
				var cname = card.get("card_name", "")
				draw_string(font, Vector2(lx + 22, y + 16), cname, HORIZONTAL_ALIGNMENT_LEFT, 80, 11, ink_light)
				lx += 110

		# 加好友按钮
		if not is_me:
			var euid = e.get("player_uid", "")
			if euid != "" and euid in GameManager.friends_list:
				draw_string(font, Vector2(TABLE_X + 920, y + 16), "已添加", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ink_light)
			elif euid != "":
				draw_string(font, Vector2(TABLE_X + 920, y + 16), "+友", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, indigo)

	# 底部分隔线
	var bottom_y = TABLE_Y + VISIBLE_ROWS * ROW_H + 5
	draw_line(Vector2(TABLE_X, bottom_y), Vector2(1220, bottom_y), sep_color, 1.0)

	# 如果自己不在 Top 50 但有数据
	if player_rank < 0 and player_entry != null:
		var my_y = bottom_y + 10
		draw_string(font, Vector2(TABLE_X + 10, my_y + 16), "50+", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink_light)
		var my_name = player_entry.get("player_name", "???") + " (你)"
		draw_string(font, Vector2(TABLE_X + 50, my_y + 16), my_name, HORIZONTAL_ALIGNMENT_LEFT, 240, 14, indigo)
		var my_floor = player_entry.get("tower_%s" % current_tower, 0)
		draw_string(font, Vector2(TABLE_X + 300, my_y + 16), str(my_floor), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink_dark)
		var my_power = player_entry.get("soul_power", 0)
		draw_string(font, Vector2(TABLE_X + 400, my_y + 16), str(my_power), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink_mid)

	# 空列表提示
	if entries.size() == 0:
		draw_string(font, Vector2(480, 300), "暂无排行数据", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink_light)
		draw_string(font, Vector2(440, 330), "通关棋魂塔后你的成绩会出现在这里", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink_light)

	# 总人数
	if entries.size() > 0:
		var count_text = "共 %d 位英雄" % entries.size()
		draw_string(font, Vector2(1050, 75), count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink_light)

	# 好友申请反馈
	if _friend_add_msg != "":
		draw_string(font, Vector2(800, 75), _friend_add_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.15, 0.55, 0.2))
