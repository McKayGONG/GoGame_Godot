extends Node2D

## 好友约战大厅 — 创建/加入房间, 匹配后进入go_board PvP模式

const GoGameScript = preload("res://scripts/go_game.gd")
const FirebaseConfig = preload("res://scripts/firebase_config.gd")
const UITheme = preload("res://scripts/ui_theme.gd")

const ROOM_CHARS = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"

var view = "menu"   # menu | creating | waiting | joining | lobby | starting | error
var room_code = ""
var is_host = false
var board_size_choice = 19
var main_time_choice = 300
var poll_timer = 0.0  # fallback polling
var _pvp_listener = null
var _sse_active = false
var opponent_name = ""
var host_color = 0
var error_msg = ""
var _join_input = null  # LineEdit
var allow_qihun = true
var handicap_choice = 0
var color_choice = "nigiri"  # nigiri | black | white
var byo_time_choice = 30
var byo_periods_choice = 3
var show_taiji_choice = true
var game_mode = "normal"  # normal | qihun_duel
var _creating = false
var _joining = false

func _ready():
	GameManager.play_bgm("bgm_menu")
	# 宣纸背景
	var bg = ColorRect.new()
	bg.color = UITheme.BG_XUAN
	bg.size = Vector2(1300, 740)
	bg.z_index = -1
	add_child(bg)

	if FirebaseConfig.PROJECT_ID == "" or FirebaseConfig.API_KEY == "":
		error_msg = "Firebase未配置，无法使用好友约战"
		view = "error"
		queue_redraw()
		return

	FirebaseClient.pvp_room_created.connect(_on_room_created)
	FirebaseClient.pvp_room_polled.connect(_on_room_polled)
	FirebaseClient.pvp_room_joined.connect(_on_room_joined)


func _exit_tree():
	_stop_sse_listener()
	if FirebaseClient.pvp_room_created.is_connected(_on_room_created):
		FirebaseClient.pvp_room_created.disconnect(_on_room_created)
	if FirebaseClient.pvp_room_polled.is_connected(_on_room_polled):
		FirebaseClient.pvp_room_polled.disconnect(_on_room_polled)
	if FirebaseClient.pvp_room_joined.is_connected(_on_room_joined):
		FirebaseClient.pvp_room_joined.disconnect(_on_room_joined)
	# 取消LineEdit
	if _join_input and is_instance_valid(_join_input):
		_join_input.queue_free()


func _process(delta):
	if (view == "waiting" or view == "lobby") and not _sse_active:
		# Fallback 轮询 (仅 SSE 断线时)
		poll_timer += delta
		if poll_timer >= 2.0:
			poll_timer = 0.0
			FirebaseClient.pvp_poll_room(room_code)


func _generate_room_code():
	var code = ""
	for i in range(4):
		code += ROOM_CHARS[randi() % ROOM_CHARS.length()]
	return code


# ---- 信号回调 ----

func _on_room_created(success, code):
	_creating = false
	if not success:
		error_msg = "创建房间失败，请重试"
		view = "error"
		queue_redraw()
		return
	room_code = code
	view = "waiting"
	poll_timer = 0.0
	_start_sse_listener()
	queue_redraw()


func _on_room_polled(data):
	if data == null:
		return
	if view == "waiting":
		# 房主等对手加入
		var guest = data.get("guest_uid", "")
		if guest != "":
			opponent_name = data.get("guest_name", "???")
			host_color = int(data.get("host_color", 0))
			view = "lobby"
			queue_redraw()
	elif view == "lobby":
		# 加入者等待开始
		if not is_host:
			var st = data.get("status", "")
			if st == "playing":
				host_color = int(data.get("host_color", 0))
				_start_game()


func _on_room_joined(success, room_data):
	_joining = false
	# 清除输入框
	if _join_input and is_instance_valid(_join_input):
		_join_input.queue_free()
		_join_input = null
	if not success or room_data == null:
		error_msg = "加入失败: 房间不存在或已满"
		view = "error"
		queue_redraw()
		return
	host_color = int(room_data.get("host_color", 0))
	opponent_name = room_data.get("host_name", "???")
	board_size_choice = int(room_data.get("board_size", 19))
	main_time_choice = int(room_data.get("main_time", 300))
	allow_qihun = room_data.get("allow_qihun", true)
	handicap_choice = int(room_data.get("handicap", 0))
	color_choice = room_data.get("color_choice", "nigiri")
	byo_time_choice = int(room_data.get("byo_time", 30))
	byo_periods_choice = int(room_data.get("byo_periods", 3))
	show_taiji_choice = room_data.get("show_taiji", true)
	game_mode = room_data.get("game_mode", "normal")
	view = "lobby"
	_start_sse_listener()
	queue_redraw()


func _start_sse_listener():
	_stop_sse_listener()
	if room_code == "":
		return
	_pvp_listener = FirebaseClient.rtdb_listen("pvp_rooms/%s" % room_code)
	_pvp_listener.data_changed.connect(_on_sse_data)
	_pvp_listener.connection_error.connect(_on_sse_error)
	_sse_active = true


func _stop_sse_listener():
	if _pvp_listener and is_instance_valid(_pvp_listener):
		_pvp_listener.stop()
	_pvp_listener = null
	_sse_active = false


func _on_sse_data(full_data):
	if full_data == null or full_data.is_empty():
		return
	_on_room_polled(full_data)


func _on_sse_error():
	_sse_active = false
	poll_timer = 0.0


# ---- 开始对弈 ----

func _start_game():
	var my_color = 0
	if host_color == 0:
		# 猜先: go_board 会处理交互猜先
		my_color = 0
	elif is_host:
		my_color = host_color
	else:
		my_color = (3 - host_color) if host_color > 0 else 1
	var komi = 0.5 if handicap_choice > 0 else (7.5 if board_size_choice == 19 else 5.5)

	GameManager.pvp_room_code = room_code
	GameManager.pvp_is_host = is_host
	GameManager.pvp_opponent_name = opponent_name
	GameManager.pvp_main_time = main_time_choice
	GameManager.pvp_active = true
	GameManager.pvp_allow_qihun = allow_qihun
	GameManager.pvp_byo_time = byo_time_choice
	GameManager.pvp_byo_periods = byo_periods_choice
	GameManager.pvp_show_taiji = show_taiji_choice
	GameManager.pvp_game_mode = game_mode
	GameManager.pvp_color_choice = color_choice
	GameManager.pvp_handicap = handicap_choice
	GameManager.player_color = my_color
	GameManager.current_npc = opponent_name
	GameManager.chapter_data = {
		"is_pvp": true,
		"board_size": board_size_choice,
		"komi": komi,
		"npc_name": opponent_name,
		"allow_qihun": allow_qihun,
		"handicap": handicap_choice,
		"byo_time": byo_time_choice,
		"byo_periods": byo_periods_choice,
		"show_taiji": show_taiji_choice,
		"game_mode": game_mode,
	}
	GameManager.current_game = GoGameScript.new()
	GameManager.current_game.reset(board_size_choice, komi)
	GameManager.preload_katago(board_size_choice)

	if _join_input and is_instance_valid(_join_input):
		_join_input.queue_free()
		_join_input = null

	get_tree().change_scene_to_file("res://scenes/go_board/go_board.tscn")


# ---- 输入处理 ----

func _input(event):
	if not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var mx = event.position.x
	var my = event.position.y

	if view == "menu":
		_input_menu(mx, my)
	elif view == "creating":
		_input_creating(mx, my)
	elif view == "waiting":
		_input_waiting(mx, my)
	elif view == "joining":
		_input_joining(mx, my)
	elif view == "lobby":
		_input_lobby(mx, my)
	elif view == "error":
		_input_error(mx, my)


func _input_menu(mx, my):
	# 创建房间按钮
	if Rect2(440, 280, 200, 50).has_point(Vector2(mx, my)):
		GameManager.play_sfx("button_click")
		view = "creating"
		queue_redraw()
		return
	# 加入房间按钮
	if Rect2(440, 360, 200, 50).has_point(Vector2(mx, my)):
		GameManager.play_sfx("button_click")
		view = "joining"
		_setup_join_input()
		queue_redraw()
		return
	# 返回
	if Rect2(440, 460, 200, 44).has_point(Vector2(mx, my)):
		GameManager.play_sfx("button_click")
		get_tree().change_scene_to_file("res://scenes/world_map/world_map.tscn")


func _input_creating(mx, my):
	# 棋盘大小 (y=190)
	var bs_opts = [9, 13, 19]
	for i in range(3):
		if Rect2(440 + i * 100, 190, 90, 30).has_point(Vector2(mx, my)):
			GameManager.play_sfx("button_click")
			board_size_choice = bs_opts[i]
			queue_redraw()
			return
	# 时间 (y=228)
	var time_opts = [180, 300, 600]
	for i in range(3):
		if Rect2(440 + i * 100, 228, 90, 30).has_point(Vector2(mx, my)):
			GameManager.play_sfx("button_click")
			main_time_choice = time_opts[i]
			queue_redraw()
			return
	# 读秒秒数 (y=266)
	var byo_t_opts = [15, 30, 60]
	for i in range(3):
		if Rect2(440 + i * 70, 266, 60, 28).has_point(Vector2(mx, my)):
			GameManager.play_sfx("button_click")
			byo_time_choice = byo_t_opts[i]
			queue_redraw()
			return
	# 读秒次数 (y=266, 右侧)
	var byo_p_opts = [1, 3, 5]
	for i in range(3):
		if Rect2(680 + i * 55, 266, 45, 28).has_point(Vector2(mx, my)):
			GameManager.play_sfx("button_click")
			byo_periods_choice = byo_p_opts[i]
			queue_redraw()
			return
	# 执色 (y=304)
	var cc_opts = ["nigiri", "black", "white"]
	for i in range(3):
		if Rect2(440 + i * 100, 304, 90, 30).has_point(Vector2(mx, my)):
			GameManager.play_sfx("button_click")
			color_choice = cc_opts[i]
			queue_redraw()
			return
	# 让子 − (y=342)
	if Rect2(440, 342, 40, 30).has_point(Vector2(mx, my)):
		GameManager.play_sfx("button_click")
		handicap_choice = max(0, handicap_choice - 1)
		queue_redraw()
		return
	# 让子 +
	if Rect2(560, 342, 40, 30).has_point(Vector2(mx, my)):
		GameManager.play_sfx("button_click")
		handicap_choice = min(9, handicap_choice + 1)
		queue_redraw()
		return
	# 棋魂 (y=380) — 棋魂对战模式时灰化
	if game_mode != "qihun_duel":
		if Rect2(440, 380, 90, 30).has_point(Vector2(mx, my)):
			GameManager.play_sfx("button_click")
			allow_qihun = true
			queue_redraw()
			return
		if Rect2(550, 380, 90, 30).has_point(Vector2(mx, my)):
			GameManager.play_sfx("button_click")
			allow_qihun = false
			queue_redraw()
			return
	# 模式 (y=418)
	if Rect2(440, 418, 90, 30).has_point(Vector2(mx, my)):
		GameManager.play_sfx("button_click")
		game_mode = "normal"
		queue_redraw()
		return
	if Rect2(550, 418, 90, 30).has_point(Vector2(mx, my)):
		GameManager.play_sfx("button_click")
		game_mode = "qihun_duel"
		allow_qihun = true  # 棋魂对战必须允许棋魂
		queue_redraw()
		return
	# 胜率 (y=456)
	if Rect2(440, 456, 90, 30).has_point(Vector2(mx, my)):
		GameManager.play_sfx("button_click")
		show_taiji_choice = true
		queue_redraw()
		return
	if Rect2(550, 456, 90, 30).has_point(Vector2(mx, my)):
		GameManager.play_sfx("button_click")
		show_taiji_choice = false
		queue_redraw()
		return
	# 创建按钮 (y=500)
	if Rect2(480, 500, 160, 44).has_point(Vector2(mx, my)) and not _creating:
		GameManager.play_sfx("button_click")
		_creating = true
		is_host = true
		room_code = _generate_room_code()
		var komi = 0.5 if handicap_choice > 0 else (7.5 if board_size_choice == 19 else 5.5)
		FirebaseClient.pvp_create_room(
			room_code,
			GameManager.player_uid,
			GameManager.player_name,
			board_size_choice,
			main_time_choice,
			komi,
			allow_qihun,
			handicap_choice,
			color_choice,
			byo_time_choice,
			byo_periods_choice,
			show_taiji_choice,
			game_mode
		)
		queue_redraw()
		return
	# 返回 (y=555)
	if Rect2(480, 555, 160, 40).has_point(Vector2(mx, my)):
		GameManager.play_sfx("button_click")
		view = "menu"
		queue_redraw()


func _input_waiting(mx, my):
	# 取消
	if Rect2(480, 450, 160, 44).has_point(Vector2(mx, my)):
		GameManager.play_sfx("button_click")
		FirebaseClient.pvp_cancel_room(room_code)
		view = "menu"
		queue_redraw()


func _input_joining(mx, my):
	# 加入按钮
	if Rect2(540, 330, 120, 40).has_point(Vector2(mx, my)) and not _joining:
		if _join_input and _join_input.text.length() >= 4:
			GameManager.play_sfx("button_click")
			_joining = true
			is_host = false
			room_code = _join_input.text.to_upper().substr(0, 4)
			FirebaseClient.pvp_join_room(
				room_code,
				GameManager.player_uid,
				GameManager.player_name
			)
			queue_redraw()
		return
	# 返回
	if Rect2(480, 420, 160, 40).has_point(Vector2(mx, my)):
		GameManager.play_sfx("button_click")
		if _join_input and is_instance_valid(_join_input):
			_join_input.queue_free()
			_join_input = null
		view = "menu"
		queue_redraw()


func _input_lobby(mx, my):
	if is_host:
		# 开始对弈
		if Rect2(440, 440, 200, 48).has_point(Vector2(mx, my)):
			GameManager.play_sfx("button_click")
			_start_game()
	# 返回
	if Rect2(440, 510, 200, 40).has_point(Vector2(mx, my)):
		GameManager.play_sfx("button_click")
		FirebaseClient.pvp_cancel_room(room_code)
		if _join_input and is_instance_valid(_join_input):
			_join_input.queue_free()
			_join_input = null
		view = "menu"
		queue_redraw()


func _input_error(mx, my):
	if Rect2(440, 420, 200, 44).has_point(Vector2(mx, my)):
		GameManager.play_sfx("button_click")
		view = "menu"
		queue_redraw()


func _setup_join_input():
	if _join_input and is_instance_valid(_join_input):
		_join_input.queue_free()
	_join_input = LineEdit.new()
	_join_input.position = Vector2(400, 280)
	_join_input.size = Vector2(120, 40)
	_join_input.max_length = 4
	_join_input.placeholder_text = "房间号"
	_join_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_join_input.add_theme_font_size_override("font_size", 22)
	_join_input.add_theme_font_override("font", ThemeDB.fallback_font)
	add_child(_join_input)
	_join_input.grab_focus()


# ---- 绘制 ----

func _draw():
	var font = ThemeDB.fallback_font
	var ink_dark = UITheme.TEXT_PRIMARY
	var ink_mid = UITheme.TEXT_MEDIUM
	var ink_light = UITheme.TEXT_SECONDARY
	var indigo = Color(0.2, 0.3, 0.6)
	var btn_bg = Color(0.15, 0.17, 0.2)
	var btn_tx = UITheme.TEXT_INVERSE

	# 标题
	draw_string(font, Vector2(440, 80), "好 友 约 战", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(0.2, 0.4, 0.7))
	draw_string(font, Vector2(440, 110), "实时对弈 · 以棋会友", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink_light)

	if view == "menu":
		_draw_menu(font, ink_dark, ink_mid, ink_light, btn_bg, btn_tx)
	elif view == "creating":
		_draw_creating(font, ink_dark, ink_mid, ink_light, indigo, btn_bg, btn_tx)
	elif view == "waiting":
		_draw_waiting(font, ink_dark, ink_mid, ink_light, indigo, btn_bg, btn_tx)
	elif view == "joining":
		_draw_joining(font, ink_dark, ink_mid, ink_light, btn_bg, btn_tx)
	elif view == "lobby":
		_draw_lobby(font, ink_dark, ink_mid, ink_light, indigo, btn_bg, btn_tx)
	elif view == "error":
		_draw_error(font, ink_dark, btn_bg, btn_tx)


func _draw_menu(font, ink_dark, ink_mid, ink_light, btn_bg, btn_tx):
	draw_string(font, Vector2(430, 220), "选择操作:", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ink_dark)

	# 创建房间
	draw_rect(Rect2(440, 280, 200, 50), Color(0.2, 0.4, 0.65))
	draw_string(font, Vector2(488, 312), "创建房间", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, btn_tx)
	# 加入房间
	draw_rect(Rect2(440, 360, 200, 50), Color(0.2, 0.5, 0.35))
	draw_string(font, Vector2(488, 392), "加入房间", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, btn_tx)
	# 返回
	draw_rect(Rect2(440, 460, 200, 44), btn_bg)
	draw_string(font, Vector2(508, 488), "返回", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, btn_tx)


func _draw_creating(font, ink_dark, ink_mid, ink_light, indigo, btn_bg, btn_tx):
	draw_string(font, Vector2(420, 155), "创建房间", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, ink_dark)
	var unsel = Color(0.82, 0.8, 0.76)
	var grey = Color(0.7, 0.7, 0.68)
	var fs = 14  # font size for options
	var bw = 90  # button width
	var bh = 30  # button height

	# 棋盘大小 (y=185)
	draw_string(font, Vector2(380, 200), "棋盘:", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink_mid)
	var bs_opts = [9, 13, 19]
	var bs_labels = ["九路", "十三路", "十九路"]
	for i in range(3):
		var bx = 440 + i * 100
		var sel = board_size_choice == bs_opts[i]
		draw_rect(Rect2(bx, 190, bw, bh), indigo if sel else unsel)
		draw_string(font, Vector2(bx + 22, 210), bs_labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, btn_tx if sel else ink_mid)

	# 时间 (y=228)
	draw_string(font, Vector2(380, 243), "时间:", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink_mid)
	var time_opts = [180, 300, 600]
	var time_labels = ["3分钟", "5分钟", "10分钟"]
	for i in range(3):
		var tx = 440 + i * 100
		var sel = main_time_choice == time_opts[i]
		draw_rect(Rect2(tx, 228, bw, bh), indigo if sel else unsel)
		draw_string(font, Vector2(tx + 18, 248), time_labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, btn_tx if sel else ink_mid)

	# 读秒 (y=266)
	draw_string(font, Vector2(380, 281), "读秒:", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink_mid)
	var byo_t_opts = [15, 30, 60]
	var byo_t_labels = ["15秒", "30秒", "60秒"]
	for i in range(3):
		var bx = 440 + i * 70
		var sel = byo_time_choice == byo_t_opts[i]
		draw_rect(Rect2(bx, 266, 60, 28), indigo if sel else unsel)
		draw_string(font, Vector2(bx + 12, 285), byo_t_labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, btn_tx if sel else ink_mid)
	draw_string(font, Vector2(660, 285), "×", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink_mid)
	var byo_p_opts = [1, 3, 5]
	var byo_p_labels = ["1次", "3次", "5次"]
	for i in range(3):
		var bx = 680 + i * 55
		var sel = byo_periods_choice == byo_p_opts[i]
		draw_rect(Rect2(bx, 266, 45, 28), indigo if sel else unsel)
		draw_string(font, Vector2(bx + 8, 285), byo_p_labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, btn_tx if sel else ink_mid)

	# 执色 (y=304)
	draw_string(font, Vector2(380, 319), "执色:", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink_mid)
	var cc_opts = ["nigiri", "black", "white"]
	var cc_labels = ["猜先", "执黑", "执白"]
	for i in range(3):
		var bx = 440 + i * 100
		var sel = color_choice == cc_opts[i]
		draw_rect(Rect2(bx, 304, bw, bh), indigo if sel else unsel)
		draw_string(font, Vector2(bx + 22, 324), cc_labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, btn_tx if sel else ink_mid)

	# 让子 (y=342)
	draw_string(font, Vector2(380, 357), "让子:", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink_mid)
	draw_rect(Rect2(440, 342, 40, bh), Color(0.5, 0.5, 0.45))
	draw_string(font, Vector2(454, 362), "−", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, btn_tx)
	draw_rect(Rect2(490, 342, 60, bh), Color(0.92, 0.9, 0.85))
	draw_rect(Rect2(490, 342, 60, bh), indigo, false, 1.5)
	var hc_txt = "%d子" % handicap_choice if handicap_choice > 0 else "无"
	draw_string(font, Vector2(505, 362), hc_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, indigo)
	draw_rect(Rect2(560, 342, 40, bh), Color(0.5, 0.5, 0.45))
	draw_string(font, Vector2(574, 362), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, btn_tx)

	# 棋魂 (y=380)
	draw_string(font, Vector2(380, 395), "棋魂:", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink_mid)
	var qh_locked = game_mode == "qihun_duel"
	var qh_sel_on = indigo if (allow_qihun and not qh_locked) else (grey if qh_locked else unsel)
	var qh_sel_off = indigo if (not allow_qihun and not qh_locked) else (grey if qh_locked else unsel)
	if qh_locked:
		qh_sel_on = indigo  # 棋魂对战时强制显示"允许"为选中
		qh_sel_off = grey
	draw_rect(Rect2(440, 380, bw, bh), qh_sel_on)
	draw_string(font, Vector2(470, 400), "允许", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, btn_tx if allow_qihun else ink_mid)
	draw_rect(Rect2(550, 380, bw, bh), qh_sel_off)
	draw_string(font, Vector2(580, 400), "禁用", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, btn_tx if (not allow_qihun and not qh_locked) else ink_mid)

	# 模式 (y=418)
	draw_string(font, Vector2(380, 433), "模式:", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink_mid)
	var gm_normal = game_mode == "normal"
	draw_rect(Rect2(440, 418, bw, bh), indigo if gm_normal else unsel)
	draw_string(font, Vector2(462, 438), "正常", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, btn_tx if gm_normal else ink_mid)
	draw_rect(Rect2(550, 418, bw, bh), indigo if not gm_normal else unsel)
	draw_string(font, Vector2(558, 438), "棋魂对战", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, btn_tx if not gm_normal else ink_mid)

	# 胜率 (y=456)
	draw_string(font, Vector2(380, 471), "胜率:", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink_mid)
	draw_rect(Rect2(440, 456, bw, bh), indigo if show_taiji_choice else unsel)
	draw_string(font, Vector2(462, 476), "显示", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, btn_tx if show_taiji_choice else ink_mid)
	draw_rect(Rect2(550, 456, bw, bh), indigo if not show_taiji_choice else unsel)
	draw_string(font, Vector2(572, 476), "隐藏", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, btn_tx if not show_taiji_choice else ink_mid)

	# 创建 (y=500)
	var cre_color = Color(0.5, 0.5, 0.45) if _creating else Color(0.2, 0.4, 0.65)
	draw_rect(Rect2(480, 500, 160, 44), cre_color)
	var cre_text = "创建中..." if _creating else "创建"
	draw_string(font, Vector2(520, 528), cre_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, btn_tx)

	# 返回 (y=555)
	draw_rect(Rect2(480, 555, 160, 40), btn_bg)
	draw_string(font, Vector2(530, 581), "返回", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, btn_tx)


func _draw_waiting(font, ink_dark, ink_mid, ink_light, indigo, btn_bg, btn_tx):
	draw_string(font, Vector2(380, 200), "房间已创建", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, ink_dark)

	# 房间号 (大字)
	draw_string(font, Vector2(420, 290), "房间号:", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ink_mid)
	draw_rect(Rect2(420, 300, 240, 70), Color(0.92, 0.9, 0.85))
	draw_rect(Rect2(420, 300, 240, 70), indigo, false, 2.0)
	draw_string(font, Vector2(460, 350), room_code, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, indigo)

	# 设置信息
	var bs_txt = "%d路" % board_size_choice
	var time_txt = "%d分钟+%d秒×%d" % [main_time_choice / 60, byo_time_choice, byo_periods_choice]
	var qh_txt = "允许" if allow_qihun else "禁用"
	var cc_txt = "猜先" if color_choice == "nigiri" else ("执黑" if color_choice == "black" else "执白")
	var hc_txt = "  让%d子" % handicap_choice if handicap_choice > 0 else ""
	var mode_txt = "  棋魂对战" if game_mode == "qihun_duel" else ""
	draw_string(font, Vector2(420, 400), "%s  %s  棋魂:%s  %s%s%s" % [bs_txt, time_txt, qh_txt, cc_txt, hc_txt, mode_txt], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink_light)

	# 等待动画
	var dots = ""
	for i in range(int(fmod(Time.get_ticks_msec() / 500.0, 4))):
		dots += "."
	draw_string(font, Vector2(420, 430), "等待好友加入" + dots, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.4, 0.5, 0.7))

	# 取消
	draw_rect(Rect2(480, 450, 160, 44), btn_bg)
	draw_string(font, Vector2(525, 478), "取消", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, btn_tx)

	queue_redraw()  # 动画持续刷新


func _draw_joining(font, ink_dark, ink_mid, ink_light, btn_bg, btn_tx):
	draw_string(font, Vector2(400, 220), "加入房间", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, ink_dark)
	draw_string(font, Vector2(400, 260), "请输入好友的4位房间号:", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ink_mid)

	# LineEdit 位于 (400, 280) — 由 _setup_join_input() 创建

	# 加入按钮
	var join_color = Color(0.5, 0.5, 0.45) if _joining else Color(0.2, 0.5, 0.35)
	draw_rect(Rect2(540, 330, 120, 40), join_color)
	var join_text = "加入中..." if _joining else "加入"
	draw_string(font, Vector2(570, 356), join_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, btn_tx)

	# 返回
	draw_rect(Rect2(480, 420, 160, 40), btn_bg)
	draw_string(font, Vector2(530, 446), "返回", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, btn_tx)


func _draw_lobby(font, ink_dark, ink_mid, ink_light, indigo, btn_bg, btn_tx):
	draw_string(font, Vector2(380, 190), "对弈准备", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, ink_dark)

	draw_line(Vector2(380, 210), Vector2(700, 210), Color(0.75, 0.72, 0.66), 1.0)

	# 双方信息
	var my_name = GameManager.player_name
	var my_color_txt = ""
	var opp_color_txt = ""
	if host_color > 0:
		if is_host:
			my_color_txt = " (执黑)" if host_color == 1 else " (执白)"
			opp_color_txt = " (执白)" if host_color == 1 else " (执黑)"
		else:
			my_color_txt = " (执白)" if host_color == 1 else " (执黑)"
			opp_color_txt = " (执黑)" if host_color == 1 else " (执白)"
	elif color_choice == "nigiri":
		my_color_txt = " (猜先)"
		opp_color_txt = " (猜先)"

	draw_string(font, Vector2(400, 260), "你: %s%s" % [my_name, my_color_txt], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, indigo)
	draw_string(font, Vector2(400, 300), "对手: %s%s" % [opponent_name, opp_color_txt], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UITheme.CLR_WARNING)

	# 设置
	var bs_txt = "%d路棋盘" % board_size_choice
	var time_txt = "%d分钟 + %d秒×%d读秒" % [main_time_choice / 60, byo_time_choice, byo_periods_choice]
	var qh_txt = "棋魂: 允许" if allow_qihun else "棋魂: 禁用"
	draw_string(font, Vector2(400, 350), bs_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ink_mid)
	draw_string(font, Vector2(400, 375), time_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ink_mid)
	var line3 = qh_txt
	if handicap_choice > 0:
		line3 += "    让%d子" % handicap_choice
	if game_mode == "qihun_duel":
		line3 += "    棋魂对战"
	draw_string(font, Vector2(400, 400), line3, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ink_mid)

	if is_host:
		# 开始对弈
		draw_rect(Rect2(440, 440, 200, 48), Color(0.2, 0.4, 0.65))
		draw_string(font, Vector2(478, 471), "开始对弈", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, btn_tx)
	else:
		var dots = ""
		for i in range(int(fmod(Time.get_ticks_msec() / 500.0, 4))):
			dots += "."
		draw_string(font, Vector2(440, 465), "等待房主开始" + dots, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.4, 0.5, 0.7))
		queue_redraw()

	# 返回
	draw_rect(Rect2(440, 510, 200, 40), btn_bg)
	draw_string(font, Vector2(500, 536), "退出", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, btn_tx)


func _draw_error(font, ink_dark, btn_bg, btn_tx):
	draw_string(font, Vector2(380, 300), error_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UITheme.CLR_DEFEAT)
	draw_rect(Rect2(440, 420, 200, 44), btn_bg)
	draw_string(font, Vector2(508, 448), "返回", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, btn_tx)
