extends Node2D

## 擂台战 — 在线PvP排名挑战
## 20个排名槽: 在线玩家 + NPC填充。赢了交换排名，离线也会被打下去

const GoGameScript = preload("res://scripts/go_game.gd")
const KataGoScript = preload("res://scripts/katago_engine.gd")
const CardDataScript = preload("res://scripts/card_data.gd")
const ItemDataScript = preload("res://scripts/item_data.gd")
const FirebaseConfig = preload("res://scripts/firebase_config.gd")
const CardSelectPopup = preload("res://scenes/ui/card_select_popup.gd")
const UITheme = preload("res://scripts/ui_theme.gd")

# ---- 擂台NPC数据 (rank 1=最强, rank 20=最弱) ----
const ARENA_ENTRIES = [
	# Rank 1: 最终BOSS
	{"name": "棋道至尊", "cards": ["card_wuqingyuan", "card_shusaku", "card_huanglongshi"], "levels": [10, 10, 10], "title": "天下无敌"},
	# Rank 2
	{"name": "三绝高手", "cards": ["card_shusaku", "card_huanglongshi", "card_shuei"], "levels": [9, 9, 8], "title": "近乎完美"},
	# Rank 3
	{"name": "棋圣传人", "cards": ["card_wuqingyuan", "card_dosaku", "card_jowa"], "levels": [8, 8, 8], "title": "师承棋圣"},
	# Rank 4
	{"name": "霸王棋风", "cards": ["card_dosaku", "card_jowa", "card_shixiangxia"], "levels": [8, 7, 7], "title": "力战无双"},
	# Rank 5
	{"name": "神算子", "cards": ["card_shixiangxia", "card_fanxiping", "card_shuwa"], "levels": [7, 7, 7], "title": "算无遗策"},
	# Rank 6
	{"name": "飞刀手", "cards": ["card_fanxiping", "card_akaboshi", "card_chenglanru"], "levels": [7, 6, 6], "title": "出奇制胜"},
	# Rank 7
	{"name": "铁壁先生", "cards": ["card_shuwa", "card_dosaku", "card_guobailing"], "levels": [6, 6, 6], "title": "固若金汤"},
	# Rank 8
	{"name": "当湖剑客", "cards": ["card_fanxiping", "card_shixiangxia", "card_xuxingyou"], "levels": [6, 5, 5], "title": "当湖之畔"},
	# Rank 9
	{"name": "棋坛新秀", "cards": ["card_genanyinshuo", "card_anyizhizhe", "card_chenzixian"], "levels": [5, 5, 5], "title": "后生可畏"},
	# Rank 10
	{"name": "江南才子", "cards": ["card_liangweijin", "card_zhouxiaosong", "card_linyuanmei"], "levels": [5, 5, 4], "title": "文采风流"},
	# Rank 11
	{"name": "古棋研究", "cards": ["card_guobailing", "card_xuxingyou", "card_zhoulanyu"], "levels": [5, 4, 4], "title": "复古棋风"},
	# Rank 12
	{"name": "稳扎稳打", "cards": ["card_chenzixian", "card_chenglanru", "card_linyuanmei"], "levels": [4, 4, 4], "title": "步步为营"},
	# Rank 13
	{"name": "力战派", "cards": ["card_wanghannian", "card_zhoudonghou", "card_hutietou"], "levels": [4, 4, 3], "title": "以力服人"},
	# Rank 14
	{"name": "均衡大师", "cards": ["card_hanxueyuan", "card_wuruizheng", "card_qianchangze"], "levels": [4, 3, 3], "title": "全面发展"},
	# Rank 15
	{"name": "灵性棋手", "cards": ["card_bianliyan", "card_baoyizhong", "card_chaguanqiyou"], "levels": [3, 3, 3], "title": "灵光一闪"},
	# Rank 16
	{"name": "茶馆常客", "cards": ["card_hutietou", "card_fanshixun", "card_yanlun"], "levels": [3, 3, 2], "title": "久经沙场"},
	# Rank 17
	{"name": "棋社新人", "cards": ["card_zhoudonghou", "card_qianchangze", "card_wanghannian"], "levels": [2, 2, 2], "title": "初露锋芒"},
	# Rank 18
	{"name": "街头高手", "cards": ["card_jiebianqike", "card_cunkoulaoweng", "card_yaopuxuetu"], "levels": [3, 3, 2], "title": "市井高人"},
	# Rank 19
	{"name": "书院门生", "cards": ["card_shuyuanxuesheng", "card_siyuanxiaoseng", "card_dukouchuanfu"], "levels": [2, 2, 2], "title": "勤学苦练"},
	# Rank 20: 最弱
	{"name": "棋道初心", "cards": ["card_xiaoqitong", "card_junzhongxiaozu", "card_shanyeqiaofu"], "levels": [1, 1, 1], "title": "学棋三日"},
]

const PHASE_NAMES = ["布局", "中盘", "官子"]
const PHASE_COLORS = [
	Color(0.2, 0.4, 0.7),
	Color(0.7, 0.25, 0.2),
	Color(0.15, 0.55, 0.25),
]

# 在线模式
var online_mode = false
var online_entries = []     # Firestore 拉取的在线玩家
var merged_entries = []     # 20槽: 在线玩家 + NPC填充
var is_loading = false
var arena_error_msg = ""
var opponent_is_online = false
var opponent_uid = ""
var opponent_seq = 0
var my_seq = 0
var target_entry = null     # 当前挑战对象 (unified dict)
var swap_pending = false    # 正在等待swap结果
var swap_msg = ""           # swap结果消息

# 状态机
var view = "list"  # "loading" | "list" | "challenge" | "select" | "battle" | "result"

# 挑战目标
var target_rank = -1  # 被挑战的排名 (0-based index into merged_entries)
var challenge_bs = 9  # 挑战选用棋盘大小

# 卡牌选择
var selected_cards = ["", "", ""]
var _card_select_canvas = null

# 战斗状态
var go_game = null
var katago = null
var katago_ready = false
var card_color = 1
var npc_color = 2
var whose_turn = 0
var battle_over = false
var battle_result = ""  # "win" | "lose"
var game_speed = 2.0
var battle_mode = "fast"
var _ai_think_start = 0
var awaiting_score = false
var max_moves = 200
var current_phase = ""
var record_saved = false
var battle_score_text = ""
var _npc_resign_count = 0

# 胜率追踪
var winrate_history = []
var last_phase_idx = 0
var phase_boundary_sl = [0.0, 0.0, 0.0, 0.0]

# 棋盘渲染
var board_size = 9
var cell_size = 50
var stone_radius = 22.0
var margin_board = 40
var board_offset = Vector2(30, 60)

# UI
var pulse_time = 0.0
var scroll_offset = 0
var _friend_add_msg = ""
var _friend_add_time = 0.0
var rank_changed = false  # 本局是否产生排名变化
var old_rank = 21  # 战前排名 (for result display)
var reward_gold = 0  # 本局奖励银两

# 列表布局
const ROW_H = 32
const VISIBLE_ROWS = 16
const TABLE_Y = 90
const TABLE_X = 60


func _ready():
	GameManager.play_bgm("bgm_menu")
	var bg = ColorRect.new()
	bg.position = Vector2(-20, -20)
	bg.size = Vector2(1300, 740)
	bg.color = UITheme.BG_XUAN
	bg.z_index = -1
	add_child(bg)
	# 在线模式
	if FirebaseConfig.PROJECT_ID != "" and FirebaseConfig.API_KEY != "":
		online_mode = true
		_fetch_online_arena()
	else:
		online_mode = false
		_build_offline_merged()


func _process(delta):
	pulse_time += delta
	if _friend_add_time > 0:
		_friend_add_time -= delta
		if _friend_add_time <= 0:
			_friend_add_msg = ""
	if view == "loading" or view == "list" or view == "challenge" or (view == "battle" and not battle_over):
		queue_redraw()


func _on_arena_friend_sent(success, msg):
	_friend_add_msg = msg
	_friend_add_time = 3.0
	queue_redraw()


func _entry_power(entry):
	var total = 0
	for ci in range(3):
		var card = CardDataScript.get_card(entry["cards"][ci])
		if card:
			var attrs = CardDataScript.get_attrs_at_level(card, entry["levels"][ci])
			for akey in CardDataScript.ATTR_KEYS:
				total += attrs.get(akey, 0)
	return int(total / 15.0)


func _player_power():
	return GameManager.get_soul_power()


func _online_entry_power(entry):
	var total = 0
	var count = 0
	var lineup = entry.get("lineup", [])
	for card_info in lineup:
		for akey in CardDataScript.ATTR_KEYS:
			total += card_info.get(akey, 0)
			count += 1
	if count == 0:
		return 0
	return int(total / float(count))


func _fetch_online_arena():
	view = "loading"
	is_loading = true
	arena_error_msg = ""
	if FirebaseClient.arena_loaded.is_connected(_on_arena_data):
		FirebaseClient.arena_loaded.disconnect(_on_arena_data)
	if FirebaseClient.arena_error.is_connected(_on_arena_error):
		FirebaseClient.arena_error.disconnect(_on_arena_error)
	FirebaseClient.arena_loaded.connect(_on_arena_data, CONNECT_ONE_SHOT)
	FirebaseClient.arena_error.connect(_on_arena_error, CONNECT_ONE_SHOT)
	FirebaseClient.fetch_arena_entries(50)


func _on_arena_data(entries):
	is_loading = false
	online_entries = entries
	# 检查自己是否已注册
	var found_self = false
	for e in online_entries:
		if e.get("player_uid", "") == GameManager.player_uid:
			found_self = true
			# 同步服务器排名到本地
			GameManager.arena_rank = e.get("arena_rank", 21)
			my_seq = e.get("seq", 0)
			break
	if not found_self:
		# 首次注册: 取最大在线rank+1, 至少21
		var max_rank = 20
		for e in online_entries:
			var r = e.get("arena_rank", 0)
			if r > max_rank:
				max_rank = r
		GameManager.arena_rank = max_rank + 1
		my_seq = 0
		_upload_self()
	_merge_entries()
	view = "list"
	queue_redraw()


func _on_arena_error(msg):
	is_loading = false
	arena_error_msg = msg
	# 降级到离线模式
	_build_offline_merged()
	view = "list"
	queue_redraw()


func _build_offline_merged():
	merged_entries = []
	for i in range(ARENA_ENTRIES.size()):
		var npc = ARENA_ENTRIES[i]
		merged_entries.append({
			"name": npc["name"],
			"title": npc["title"],
			"cards": npc["cards"],
			"levels": npc["levels"],
			"is_online": false,
			"player_uid": "",
			"seq": 0,
			"lineup": [],
			"rank": i + 1,
		})


func _merge_entries():
	# 构建20个槽位: 优先放在线玩家(排除自己), NPC填充空槽
	merged_entries = []
	# 在线玩家按rank占位 (排除自己)
	var online_by_rank = {}
	for e in online_entries:
		if e.get("player_uid", "") == GameManager.player_uid:
			continue
		var r = e.get("arena_rank", 99)
		if r >= 1 and r <= 20:
			online_by_rank[r] = e
	# NPC池 (逐个填空位)
	var npc_pool_idx = 0
	for rank in range(1, 21):
		if online_by_rank.has(rank):
			var e = online_by_rank[rank]
			var lineup = e.get("lineup", [])
			merged_entries.append({
				"name": e.get("player_name", "???"),
				"title": "在线玩家",
				"cards": [],
				"levels": [],
				"is_online": true,
				"player_uid": e.get("player_uid", ""),
				"seq": e.get("seq", 0),
				"lineup": lineup,
				"rank": rank,
				"power": e.get("soul_power", 0),
			})
		else:
			if npc_pool_idx < ARENA_ENTRIES.size():
				var npc = ARENA_ENTRIES[npc_pool_idx]
				merged_entries.append({
					"name": npc["name"],
					"title": npc["title"],
					"cards": npc["cards"],
					"levels": npc["levels"],
					"is_online": false,
					"player_uid": "",
					"seq": 0,
					"lineup": [],
					"rank": rank,
				})
				npc_pool_idx += 1
			else:
				break


func _upload_self():
	var lineup = GameManager.get_arena_lineup_data()
	var power = GameManager.get_soul_power()
	var pname = GameManager.player_name if GameManager.player_name != "" else "棋手"
	FirebaseClient.submit_arena_entry(
		GameManager.player_uid, pname, lineup,
		GameManager.arena_rank, power, my_seq)


# ============================================================
# 输入
# ============================================================

func _input(event):
	if _card_select_canvas:
		return  # 弹窗打开时不响应底层输入
	if not (event is InputEventMouseButton and event.pressed):
		return
	match view:
		"list": _input_list(event)
		"challenge": _input_challenge(event)
		"battle": _input_battle(event)
		"result": _input_result(event)


func _input_list(event):
	var local = event.position - global_position
	if event.button_index == MOUSE_BUTTON_LEFT:
		# 刷新按钮 (在线模式)
		if online_mode and Rect2(330, 660, 180, 38).has_point(local):
			GameManager.play_sfx("button_click")
			_fetch_online_arena()
			return

		# 返回按钮
		if Rect2(540, 660, 200, 38).has_point(local):
			GameManager.play_sfx("button_click")
			get_tree().change_scene_to_file("res://scenes/world_map/world_map.tscn")
			return

		# +友 点击 (在线玩家)
		for i in range(VISIBLE_ROWS):
			var ri = scroll_offset + i
			if ri >= merged_entries.size():
				break
			var fy = TABLE_Y + i * ROW_H
			if Rect2(TABLE_X + 945, fy - 4, 60, ROW_H).has_point(local):
				var entry = merged_entries[ri]
				if entry.get("is_online", false):
					var euid = entry.get("player_uid", "")
					if euid != "" and euid not in GameManager.friends_list:
						FirebaseClient.send_friend_request(GameManager.player_uid, euid)
						_friend_add_msg = "申请已发送"
						_friend_add_time = 3.0
						if not FirebaseClient.friend_request_sent.is_connected(_on_arena_friend_sent):
							FirebaseClient.friend_request_sent.connect(_on_arena_friend_sent)
					return

		# 点击排名行 → 挑战
		var player_rank = GameManager.arena_rank
		var total_rows = merged_entries.size() + 1  # +1 for player row
		for i in range(VISIBLE_ROWS):
			var ri = scroll_offset + i
			if ri >= total_rows:
				break
			var y = TABLE_Y + i * ROW_H
			if Rect2(TABLE_X, y - 4, 1100, ROW_H).has_point(local):
				var display_rank = ri + 1
				if display_rank < player_rank and ri < merged_entries.size():
					GameManager.play_sfx("button_click")
					target_rank = ri
					target_entry = merged_entries[ri]
					opponent_is_online = target_entry.get("is_online", false)
					if opponent_is_online:
						opponent_uid = target_entry.get("player_uid", "")
						opponent_seq = target_entry.get("seq", 0)
					challenge_bs = 9
					view = "challenge"
					queue_redraw()
				return

	# 滚轮
	var total_rows2 = merged_entries.size() + 1
	var max_scroll = maxi(0, total_rows2 - VISIBLE_ROWS)
	if event.button_index == MOUSE_BUTTON_WHEEL_UP:
		scroll_offset = maxi(0, scroll_offset - 3)
		queue_redraw()
	elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		scroll_offset = mini(max_scroll, scroll_offset + 3)
		queue_redraw()


func _input_challenge(event):
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	var local = event.position - global_position

	# 棋盘大小选择
	var bs_options = [9, 13, 19]
	for i in range(3):
		if Rect2(380 + i * 120, 480, 100, 34).has_point(local):
			GameManager.play_sfx("button_click")
			challenge_bs = bs_options[i]
			queue_redraw()
			return

	# 选卡出战
	if Rect2(430, 540, 160, 42).has_point(local):
		GameManager.play_sfx("button_click")
		_show_card_select_popup()
		return

	# 返回
	if Rect2(620, 540, 120, 42).has_point(local):
		GameManager.play_sfx("button_click")
		view = "list"
		queue_redraw()
		return


func _input_battle(event):
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var local = event.position - global_position

	var total = (board_size - 1) * cell_size + margin_board * 2
	var rx = board_offset.x + total + 20
	var mode_y = 337
	var speed_y = mode_y + 36
	var quit_y = speed_y + 36

	# 模式按钮
	var modes = ["fast", "watch"]
	for i in range(modes.size()):
		var mbx = rx + 45 + i * 65
		if Rect2(mbx, mode_y - 8, 56, 28).has_point(local):
			GameManager.play_sfx("button_click")
			battle_mode = modes[i]
			queue_redraw()
			return

	# 速度按钮
	if battle_mode == "watch":
		var speeds = [1.0, 2.0, 4.0, 8.0]
		for i in range(speeds.size()):
			var sbx = rx + 45 + i * 55
			if Rect2(sbx, speed_y - 8, 46, 28).has_point(local):
				GameManager.play_sfx("button_click")
				game_speed = speeds[i]
				queue_redraw()
				return

	# 放弃
	if Rect2(rx, quit_y, 150, 34).has_point(local):
		GameManager.play_sfx("button_click")
		battle_result = "lose"
		battle_over = true
		_handle_battle_end()
		return


func _input_result(event):
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var local = event.position - global_position
	var px = 420
	var py = 110
	var ph = 430
	var act_y = py + ph - 100

	# 回放棋局
	if Rect2(px + 40, act_y, 160, 34).has_point(local):
		GameManager.play_sfx("button_click")
		GameManager.replay_data = null
		GameManager.replay_return_scene = "res://scenes/arena/arena.tscn"
		get_tree().change_scene_to_file("res://scenes/replay/replay_viewer.tscn")
		return

	# 保存棋谱
	if not record_saved and Rect2(px + 220, act_y, 160, 34).has_point(local):
		GameManager.play_sfx("button_click")
		var saved = GameManager.save_game_record()
		if saved != "":
			record_saved = true
		queue_redraw()
		return

	# 返回擂台
	var btn_y = py + ph - 52
	if Rect2(px + 110, btn_y, 200, 42).has_point(local):
		GameManager.play_sfx("button_click")
		_cleanup_battle()
		GameManager.play_bgm("bgm_menu")
		if online_mode:
			_fetch_online_arena()
		else:
			view = "list"
			queue_redraw()


# ============================================================
# 战斗
# ============================================================

func _start_battle():
	view = "battle"
	board_size = challenge_bs
	_calc_board_layout()

	if board_size <= 9:
		max_moves = 200
	elif board_size <= 13:
		max_moves = 400
	else:
		max_moves = 600

	go_game = GoGameScript.new()
	go_game.reset(board_size)

	card_color = 1
	npc_color = 2
	whose_turn = card_color
	battle_over = false
	battle_result = ""
	battle_score_text = ""
	record_saved = false
	awaiting_score = false
	_npc_resign_count = 0
	winrate_history = []
	last_phase_idx = 0
	phase_boundary_sl = [0.0, 0.0, 0.0, 0.0]
	rank_changed = false
	old_rank = GameManager.arena_rank
	reward_gold = 0

	# KataGo
	var preloaded = GameManager.take_preloaded_katago(board_size)
	if preloaded:
		katago = preloaded
	else:
		katago = KataGoScript.new()
	if katago.get_parent() == null:
		add_child(katago)
	katago.move_generated.connect(_on_battle_move)
	katago.score_calculated.connect(_on_battle_score)
	katago.analysis_received.connect(_on_arena_analysis)

	if not katago.is_ready:
		var paths = GameManager.get_katago_paths()
		katago.board_size = board_size
		var ok = false
		if FileAccess.file_exists(paths.exe) and FileAccess.file_exists(paths.model):
			if FileAccess.file_exists(paths.human_model):
				ok = katago.start_engine(paths.exe, paths.cfg, paths.model, paths.human_model)
			else:
				ok = katago.start_engine(paths.exe, paths.cfg, paths.model)
		if not ok:
			_cleanup_battle()
			view = "list"
			return
	katago_ready = true

	GameManager.play_bgm("bgm_game")

	if not preloaded:
		await get_tree().create_timer(0.5).timeout

	# 大字执色提示
	var board_total = (board_size - 1) * cell_size + margin_board * 2
	var ann = Label.new()
	ann.text = "棋魂执黑 ●"
	ann.add_theme_font_override("font", ThemeDB.fallback_font)
	ann.add_theme_font_size_override("font_size", 48)
	ann.add_theme_color_override("font_color", UITheme.TEXT_DARK_INK)
	ann.add_theme_color_override("font_shadow_color", Color(1.0, 0.98, 0.9, 0.7))
	ann.add_theme_constant_override("shadow_offset_x", 2)
	ann.add_theme_constant_override("shadow_offset_y", 2)
	ann.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ann.position = Vector2(0, board_total / 2 - 30)
	ann.size = Vector2(board_total, 60)
	ann.modulate.a = 0.0
	add_child(ann)
	var tw = create_tween()
	tw.tween_property(ann, "modulate:a", 1.0, 0.3)
	tw.tween_interval(1.0)
	tw.tween_property(ann, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func():
		ann.queue_free()
		_auto_play_step()
	)


func _auto_play_step():
	if battle_over or go_game.game_over:
		_handle_battle_end()
		return

	if go_game.move_count >= max_moves:
		_force_score()
		return

	var phase_idx = _get_phase_index(go_game.move_count, board_size)
	current_phase = PHASE_NAMES[phase_idx]

	if whose_turn == card_color:
		# 玩家卡组
		var card_id = selected_cards[phase_idx]
		var card = CardDataScript.get_card(card_id)
		var visits = 200
		if card:
			katago.set_difficulty(card["profile"])
			visits = katago.apply_card_attrs(card_id, go_game.move_count, board_size)
		if game_speed > 1.0:
			katago._send_command("kata-set-param maxVisits %d" % maxi(2, int(visits / game_speed)))
		katago._send_command("kata-set-param resignThreshold -1.0")
		_ai_think_start = Time.get_ticks_msec()
		katago.generate_move(card_color)
	else:
		# 对手卡组 — 用 apply_npc_attrs
		var visits = 200
		if opponent_is_online and target_entry:
			# 在线对手: 从Firestore存储的属性直接驱动AI
			var lineup = target_entry.get("lineup", [])
			if phase_idx < lineup.size():
				var opp_card = lineup[phase_idx]
				var npc_attrs = {
					"opening": opp_card.get("opening", 20),
					"midgame": opp_card.get("midgame", 20),
					"endgame": opp_card.get("endgame", 20),
					"calc": opp_card.get("calc", 20),
					"creativity": opp_card.get("creativity", 0),
				}
				visits = katago.apply_npc_attrs(npc_attrs, go_game.move_count, board_size)
				if game_speed > 1.0:
					katago._send_command("kata-set-param maxVisits %d" % maxi(2, int(visits / game_speed)))
		else:
			# NPC对手: 从ARENA_ENTRIES查卡牌数据
			var npc_card_id = target_entry["cards"][phase_idx]
			var npc_card_lv = target_entry["levels"][phase_idx]
			var npc_card = CardDataScript.get_card(npc_card_id)
			if npc_card:
				var npc_attrs = CardDataScript.get_attrs_at_level(npc_card, npc_card_lv)
				katago.set_difficulty(npc_card["profile"])
				visits = katago.apply_npc_attrs(npc_attrs, go_game.move_count, board_size)
				if game_speed > 1.0:
					katago._send_command("kata-set-param maxVisits %d" % maxi(2, int(visits / game_speed)))
		katago._send_command("kata-set-param resignThreshold -0.98")
		_ai_think_start = Time.get_ticks_msec()
		katago.generate_move(npc_color)


func _get_phase_index(move_count, bs):
	if bs <= 9:
		if move_count < 15: return 0
		elif move_count < 40: return 1
		else: return 2
	elif bs <= 13:
		if move_count < 30: return 0
		elif move_count < 80: return 1
		else: return 2
	else:
		if move_count < 50: return 0
		elif move_count < 150: return 1
		else: return 2


func _on_battle_move(pos):
	if battle_over:
		return

	if battle_mode == "watch" and _ai_think_start > 0:
		var elapsed = (Time.get_ticks_msec() - _ai_think_start) / 1000.0
		var target = 1.0 / game_speed
		if elapsed < target:
			await get_tree().create_timer(target - elapsed).timeout
		_ai_think_start = 0

	var color = whose_turn
	if pos == Vector2i(-1, -1):
		go_game.pass_turn(color)
	elif pos == Vector2i(-2, -2):
		if color == npc_color:
			battle_result = "win"
			battle_score_text = "B+R" if card_color == 1 else "W+R"
			if winrate_history.size() > 0:
				phase_boundary_sl[3] = winrate_history[-1].get("scoreLead", 10.0)
			else:
				phase_boundary_sl[3] = 10.0
		else:
			battle_result = "lose"
			battle_score_text = "W+R" if card_color == 1 else "B+R"
			if winrate_history.size() > 0:
				phase_boundary_sl[3] = winrate_history[-1].get("scoreLead", -10.0)
			else:
				phase_boundary_sl[3] = -10.0
		battle_over = true
		_handle_battle_end()
		return
	else:
		var error = go_game.try_place_stone(pos.x, pos.y, color)
		if error != "":
			go_game.pass_turn(color)
		else:
			GameManager.play_sfx("stone_place")

	queue_redraw()

	if go_game.game_over:
		_force_score()
		return

	var new_phase = _get_phase_index(go_game.move_count, board_size)
	if katago and not battle_over:
		katago.start_analysis(1, 1, true)
		var data = await katago.analysis_received
		if data.size() > 0:
			var wr = data[0].get("winrate", 0.5)
			var sl = data[0].get("scoreLead", 0.0)
			winrate_history.append({"move": go_game.move_count, "winrate": wr, "scoreLead": sl})
			if new_phase != last_phase_idx:
				phase_boundary_sl[new_phase] = sl
				last_phase_idx = new_phase
			# NPC认输判定
			var resign_consec = 5
			var resign_min_moves = 20
			if board_size >= 19:
				resign_consec = 10
				resign_min_moves = 60
			elif board_size >= 13:
				resign_consec = 7
				resign_min_moves = 40
			var card_wr = wr if card_color == 1 else 1.0 - wr
			if card_wr > 0.98:
				_npc_resign_count += 1
			else:
				_npc_resign_count = 0
			if _npc_resign_count >= resign_consec and go_game.move_count >= resign_min_moves:
				battle_result = "win"
				battle_score_text = "B+R" if card_color == 1 else "W+R"
				phase_boundary_sl[3] = sl if card_color == 1 else -sl
				battle_over = true
				_handle_battle_end()
				return

	whose_turn = npc_color if whose_turn == card_color else card_color
	if not battle_over:
		_auto_play_step()


func _on_arena_analysis(_data):
	pass


func _force_score():
	if awaiting_score:
		return
	awaiting_score = true
	katago.request_final_score()


func _on_battle_score(result_text):
	if not awaiting_score:
		return
	awaiting_score = false

	battle_score_text = result_text
	if result_text.begins_with("B+"):
		var diff = result_text.substr(2).to_float()
		phase_boundary_sl[3] = diff if card_color == 1 else -diff
		battle_result = "win" if card_color == 1 else "lose"
	elif result_text.begins_with("W+"):
		var diff = result_text.substr(2).to_float()
		phase_boundary_sl[3] = -diff if card_color == 1 else diff
		battle_result = "win" if card_color == 2 else "lose"
	else:
		phase_boundary_sl[3] = 0.0
		battle_result = "lose"
	battle_over = true
	_handle_battle_end()


func _handle_battle_end():
	if view == "result":
		return
	battle_over = true

	if battle_result == "":
		if not awaiting_score and katago and katago.is_ready:
			_force_score()
		return

	var end_sl = phase_boundary_sl[3]
	for i in range(last_phase_idx + 1, 3):
		phase_boundary_sl[i] = end_sl

	# GameManager 数据供回放/保存
	record_saved = false
	GameManager.current_game = go_game
	var opp_name = target_entry["name"] if target_entry else "???"
	GameManager.current_npc = "擂台_%s" % opp_name
	GameManager.player_color = card_color
	var winner = card_color if battle_result == "win" else npc_color
	var reason = "resign" if battle_score_text.ends_with("+R") else "score"
	GameManager.last_result = {
		"winner": winner,
		"reason": reason,
		"scores": {"result_text": battle_score_text},
	}

	# 排名交换
	rank_changed = false
	reward_gold = 0
	swap_msg = ""
	if battle_result == "win":
		var opp_rank = target_entry.get("rank", target_rank + 1)
		var player_rank = GameManager.arena_rank
		if opp_rank < player_rank:
			rank_changed = true
			GameManager.arena_rank = opp_rank
			# 里程碑奖励
			var new_rank = GameManager.arena_rank
			if new_rank <= 15 and not GameManager.arena_milestones.has("top15"):
				GameManager.arena_milestones["top15"] = true
				reward_gold += 200
			if new_rank <= 10 and not GameManager.arena_milestones.has("top10"):
				GameManager.arena_milestones["top10"] = true
				reward_gold += 500
			if new_rank <= 5 and not GameManager.arena_milestones.has("top5"):
				GameManager.arena_milestones["top5"] = true
				reward_gold += 1000
			if new_rank <= 1 and not GameManager.arena_milestones.has("top1"):
				GameManager.arena_milestones["top1"] = true
				reward_gold += 3000
			if reward_gold > 0:
				GameManager.gold += reward_gold
			GameManager.save_progress()
			# 在线对手: 发起swap
			if opponent_is_online and online_mode:
				swap_pending = true
				if FirebaseClient.arena_swap_done.is_connected(_on_swap_done):
					FirebaseClient.arena_swap_done.disconnect(_on_swap_done)
				FirebaseClient.arena_swap_done.connect(_on_swap_done, CONNECT_ONE_SHOT)
				FirebaseClient.swap_arena_ranks(
					GameManager.player_uid, my_seq,
					opponent_uid, opponent_seq,
					player_rank, opp_rank)
			elif online_mode:
				# 打赢NPC也上传自己的新排名
				my_seq += 1
				_upload_self()

	view = "result"
	queue_redraw()


func _on_swap_done(success, msg):
	swap_pending = false
	if success:
		my_seq += 1
		_upload_self()
		swap_msg = msg if msg != "" else ""
	else:
		# swap失败: 回滚本地排名
		swap_msg = msg if msg != "" else "排名同步失败"
		GameManager.arena_rank = old_rank
		rank_changed = false
		# 回收已发放的奖励
		if reward_gold > 0:
			GameManager.gold -= reward_gold
			reward_gold = 0
		GameManager.save_progress()
	queue_redraw()


func _cleanup_battle():
	if katago:
		katago.stop_engine()
		katago.queue_free()
		katago = null
	katago_ready = false
	go_game = null
	GameManager.preload_katago()


func _calc_board_layout():
	var max_px = 440
	cell_size = int(max_px / (board_size + 1))
	stone_radius = cell_size * 0.43
	margin_board = int(cell_size * 0.7)


# ============================================================
# 卡牌选择弹窗
# ============================================================

func _show_card_select_popup():
	if _card_select_canvas:
		_card_select_canvas.queue_free()
		_card_select_canvas = null
	var popup = CardSelectPopup.new()
	popup.setup_tower()
	popup.cards_confirmed.connect(func(cards):
		selected_cards = cards.duplicate()
		while selected_cards.size() < 3:
			selected_cards.append(selected_cards[selected_cards.size() - 1])
		GameManager.battle_cards = cards.duplicate()
		_card_select_canvas = null
		_start_battle()
	)
	popup.cancelled.connect(func():
		_card_select_canvas = null
	)
	add_child(popup)
	_card_select_canvas = popup


# ============================================================
# 渲染
# ============================================================

func _draw():
	match view:
		"loading": _draw_loading()
		"list": _draw_list()
		"challenge": _draw_challenge()
		"battle": _draw_battle()
		"result":
			_draw_battle()
			_draw_result_overlay()


func _draw_loading():
	var font = ThemeDB.fallback_font
	draw_string(font, Vector2(120, 42), "擂 台 战", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, UITheme.CLR_WARNING)
	var dots = "." .repeat(int(pulse_time * 2) % 4)
	draw_string(font, Vector2(520, 380), "加载中" + dots, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UITheme.TEXT_SECONDARY)


func _draw_list():
	var font = ThemeDB.fallback_font
	var ink_dark = UITheme.TEXT_PRIMARY
	var ink_mid = UITheme.TEXT_MEDIUM
	var ink_light = UITheme.TEXT_SECONDARY
	var indigo = Color(0.2, 0.3, 0.6)
	var sep_color = Color(0.75, 0.72, 0.66)
	var player_rank = GameManager.arena_rank

	# 标题
	draw_string(font, Vector2(120, 42), "擂 台 战", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, UITheme.CLR_WARNING)

	draw_string(font, Vector2(400, 42), "你的排名: 第%d位" % player_rank, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, indigo)
	draw_string(font, Vector2(700, 42), "战力: %d" % _player_power(), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink_mid)

	# 分隔线
	draw_line(Vector2(TABLE_X, 55), Vector2(1220, 55), sep_color, 1.0)

	# 表头
	var hy = 75
	draw_string(font, Vector2(TABLE_X + 10, hy), "#", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink_light)
	draw_string(font, Vector2(TABLE_X + 50, hy), "名号", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink_light)
	draw_string(font, Vector2(TABLE_X + 200, hy), "称号", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink_light)
	draw_string(font, Vector2(TABLE_X + 380, hy), "阵容", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink_light)
	draw_string(font, Vector2(TABLE_X + 800, hy), "战力", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink_light)
	draw_line(Vector2(TABLE_X, 82), Vector2(1220, 82), sep_color, 1.0)

	var rank_colors = [
		Color(0.6, 0.45, 0.1),
		Color(0.5, 0.48, 0.42),
		Color(0.55, 0.38, 0.2),
	]

	# 构建显示列表: merged_entries + 玩家行, 按rank排序
	var display_list = []  # [{rank, is_player, entry_idx}]
	for ei in range(merged_entries.size()):
		var e = merged_entries[ei]
		var r = e.get("rank", ei + 1)
		if r < player_rank:
			display_list.append({"rank": r, "is_player": false, "idx": ei})
	display_list.append({"rank": player_rank, "is_player": true, "idx": -1})
	for ei in range(merged_entries.size()):
		var e = merged_entries[ei]
		var r = e.get("rank", ei + 1)
		if r >= player_rank:
			display_list.append({"rank": r, "is_player": false, "idx": ei})
	display_list.sort_custom(func(a, b): return a["rank"] < b["rank"])

	for i in range(VISIBLE_ROWS):
		var ri = scroll_offset + i
		if ri >= display_list.size():
			break
		var y = TABLE_Y + i * ROW_H
		var item = display_list[ri]
		var display_rank = item["rank"]

		if item["is_player"]:
			# 玩家行
			draw_rect(Rect2(TABLE_X, y - 4, 1160, ROW_H - 2), Color(indigo.r, indigo.g, indigo.b, 0.12))
			draw_rect(Rect2(TABLE_X, y - 4, 1160, ROW_H - 2), indigo, false, 1.5)
			draw_string(font, Vector2(TABLE_X + 10, y + 18), str(display_rank), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, indigo)
			var pname = GameManager.player_name if GameManager.player_name != "" else "你"
			draw_string(font, Vector2(TABLE_X + 50, y + 18), pname + " (你)", HORIZONTAL_ALIGNMENT_LEFT, 140, 14, indigo)
			var lx = TABLE_X + 380
			for cid in GameManager.default_battle_cards:
				var card = CardDataScript.get_card(cid)
				if card:
					var tc = CardDataScript.get_tier_color(card["tier"])
					draw_string(font, Vector2(lx, y + 18), card["icon"], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, tc)
					draw_string(font, Vector2(lx + 22, y + 18), card["name"], HORIZONTAL_ALIGNMENT_LEFT, 80, 11, ink_light)
					lx += 110
			draw_string(font, Vector2(TABLE_X + 800, y + 18), str(_player_power()), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, indigo)
			continue

		var ei = item["idx"]
		if ei < 0 or ei >= merged_entries.size():
			continue
		var entry = merged_entries[ei]
		var is_challengeable = display_rank < player_rank
		var is_online = entry.get("is_online", false)

		# 排名颜色
		var rank_c = ink_dark
		if display_rank <= 3:
			rank_c = rank_colors[display_rank - 1]
		draw_string(font, Vector2(TABLE_X + 10, y + 18), str(display_rank), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, rank_c)

		# 在线标识
		if is_online:
			draw_circle(Vector2(TABLE_X + 38, y + 12), 4, Color(0.15, 0.6, 0.25))

		# 名号
		var name_c = ink_dark if is_challengeable else ink_light
		draw_string(font, Vector2(TABLE_X + 50, y + 18), entry["name"], HORIZONTAL_ALIGNMENT_LEFT, 140, 14, name_c)

		# 称号
		draw_string(font, Vector2(TABLE_X + 200, y + 18), entry["title"], HORIZONTAL_ALIGNMENT_LEFT, 160, 12, ink_light)

		# 阵容图标
		var lx = TABLE_X + 380
		if is_online:
			var lineup = entry.get("lineup", [])
			for ci in range(mini(3, lineup.size())):
				var cl = lineup[ci]
				var tier = cl.get("card_tier", "white")
				var tc = CardDataScript.get_tier_color(tier)
				draw_string(font, Vector2(lx, y + 18), cl.get("card_icon", "?"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, tc)
				var clv = cl.get("card_level", 1)
				draw_string(font, Vector2(lx + 22, y + 18), "%s Lv%d" % [cl.get("card_name", "?"), clv], HORIZONTAL_ALIGNMENT_LEFT, 100, 11, ink_light)
				lx += 130
		else:
			for ci in range(3):
				var card = CardDataScript.get_card(entry["cards"][ci])
				if card:
					var tc = CardDataScript.get_tier_color(card["tier"])
					draw_string(font, Vector2(lx, y + 18), card["icon"], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, tc)
					var clv = entry["levels"][ci]
					draw_string(font, Vector2(lx + 22, y + 18), "%s Lv%d" % [card["name"], clv], HORIZONTAL_ALIGNMENT_LEFT, 100, 11, ink_light)
					lx += 130

		# 战力
		var pw = _online_entry_power(entry) if is_online else _entry_power(entry)
		draw_string(font, Vector2(TABLE_X + 800, y + 18), str(pw), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink_mid)

		# 可挑战标记
		if is_challengeable:
			draw_string(font, Vector2(TABLE_X + 860, y + 18), "挑战 ▸", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UITheme.CLR_WARNING)

		# 加好友 (在线玩家)
		if is_online and not item["is_player"]:
			var euid = entry.get("player_uid", "")
			if euid != "" and euid in GameManager.friends_list:
				draw_string(font, Vector2(TABLE_X + 950, y + 18), "已添加", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ink_light)
			elif euid != "":
				draw_string(font, Vector2(TABLE_X + 950, y + 18), "+友", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, indigo)

	# 好友申请反馈
	if _friend_add_msg != "":
		draw_string(font, Vector2(700, 42), _friend_add_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.15, 0.55, 0.2))

	# 底部分隔线
	var bottom_y = TABLE_Y + VISIBLE_ROWS * ROW_H + 5
	draw_line(Vector2(TABLE_X, bottom_y), Vector2(1220, bottom_y), sep_color, 1.0)

	# 错误提示
	if arena_error_msg != "":
		draw_string(font, Vector2(TABLE_X, bottom_y + 20), arena_error_msg + " (离线模式)", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UITheme.CLR_DEFEAT)
	else:
		draw_string(font, Vector2(TABLE_X, bottom_y + 20), "点击排名在你之前的对手发起挑战", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink_light)

	# 按钮
	if online_mode:
		draw_rect(Rect2(330, 660, 180, 38), Color(0.2, 0.3, 0.6))
		draw_string(font, Vector2(382, 685), "刷新", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UITheme.TEXT_INVERSE)
	draw_rect(Rect2(540, 660, 200, 38), Color(0.15, 0.17, 0.2))
	draw_string(font, Vector2(600, 685), "返回", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UITheme.TEXT_INVERSE)


func _draw_challenge():
	var font = ThemeDB.fallback_font
	var ink_dark = UITheme.TEXT_PRIMARY
	var ink_mid = UITheme.TEXT_MEDIUM
	var ink_light = UITheme.TEXT_SECONDARY
	var indigo = Color(0.2, 0.3, 0.6)

	if not target_entry:
		return
	var entry = target_entry
	var is_online = entry.get("is_online", false)

	# 标题
	var title_suffix = " (在线玩家)" if is_online else ""
	draw_string(font, Vector2(400, 60), "挑战 — %s%s" % [entry["name"], title_suffix], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UITheme.CLR_WARNING)
	draw_string(font, Vector2(400, 90), entry["title"], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink_light)

	# 对手阵容详情
	draw_string(font, Vector2(340, 135), "对手阵容:", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink_dark)

	for ci in range(3):
		var cx = 300 + ci * 180
		var cy = 155
		var card_icon = ""
		var card_name = ""
		var card_tier = "white"
		var clv = 1
		var attrs = {}

		if is_online:
			var lineup = entry.get("lineup", [])
			if ci < lineup.size():
				var cl = lineup[ci]
				card_icon = cl.get("card_icon", "?")
				card_name = cl.get("card_name", "???")
				card_tier = cl.get("card_tier", "white")
				clv = cl.get("card_level", 1)
				for akey in CardDataScript.ATTR_KEYS:
					attrs[akey] = cl.get(akey, 0)
			else:
				continue
		else:
			var card = CardDataScript.get_card(entry["cards"][ci])
			if not card:
				continue
			clv = entry["levels"][ci]
			card_icon = card["icon"]
			card_name = card["name"]
			card_tier = card["tier"]
			attrs = CardDataScript.get_attrs_at_level(card, clv)

		var tc = CardDataScript.get_tier_color(card_tier)

		# 卡片背景
		draw_rect(Rect2(cx, cy, 155, 280), UITheme.get_rarity_bg_color(card_tier))
		draw_rect(Rect2(cx, cy, 155, 280), tc, false, 2.0)

		# 阶段标签
		draw_rect(Rect2(cx, cy, 155, 18), Color(PHASE_COLORS[ci].r, PHASE_COLORS[ci].g, PHASE_COLORS[ci].b, 0.2))
		draw_string(font, Vector2(cx + 50, cy + 14), PHASE_NAMES[ci], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, PHASE_COLORS[ci])

		# 图标 + 名字
		draw_string(font, Vector2(cx + 55, cy + 60), card_icon, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, tc)
		draw_string(font, Vector2(cx + 35, cy + 90), card_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink_dark)
		draw_string(font, Vector2(cx + 45, cy + 112), "Lv%d" % clv, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink_mid)

		# 属性条
		var ay = cy + 130
		for akey in CardDataScript.ATTR_KEYS:
			var av = attrs.get(akey, 0)
			var ac = CardDataScript.get_attr_color(akey)
			var aname = CardDataScript.get_attr_name(akey)
			draw_string(font, Vector2(cx + 8, ay + 11), aname, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ink_light)
			draw_rect(Rect2(cx + 40, ay + 3, 70, 8), Color(0.88, 0.87, 0.85))
			draw_rect(Rect2(cx + 40, ay + 3, av / 99.0 * 70, 8), ac)
			draw_string(font, Vector2(cx + 115, ay + 11), str(av), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ink_dark)
			ay += 16

	# 战力对比
	var opp_power = _online_entry_power(entry) if is_online else _entry_power(entry)
	draw_string(font, Vector2(380, 460), "对手战力: %d" % opp_power, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UITheme.CLR_WARNING)
	draw_string(font, Vector2(600, 460), "你的战力: %d" % _player_power(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, indigo)

	# 棋盘大小选择
	draw_string(font, Vector2(400, 495), "棋盘:", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink_dark)
	var bs_options = [9, 13, 19]
	var bs_labels = ["九路", "十三路", "十九路"]
	for i in range(3):
		var bx = 380 + i * 120
		var is_sel = challenge_bs == bs_options[i]
		var bg_c = indigo if is_sel else Color(0.82, 0.8, 0.76)
		var tx_c = Color(0.95, 0.95, 0.92) if is_sel else ink_mid
		draw_rect(Rect2(bx, 480, 100, 34), bg_c)
		draw_string(font, Vector2(bx + 25, 503), bs_labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, tx_c)

	# 按钮
	draw_rect(Rect2(430, 540, 160, 42), UITheme.CLR_WARNING)
	draw_string(font, Vector2(468, 567), "选卡出战", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.95, 0.9, 0.85))

	draw_rect(Rect2(620, 540, 120, 42), Color(0.15, 0.17, 0.2))
	draw_string(font, Vector2(652, 567), "返回", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UITheme.TEXT_INVERSE)


func _draw_battle():
	var font = ThemeDB.fallback_font
	var ink_dark = UITheme.TEXT_TITLE
	var ink_mid = UITheme.TEXT_MEDIUM
	var ink_light = UITheme.TEXT_SECONDARY
	var indigo = Color(0.2, 0.3, 0.6)

	if go_game == null:
		return

	# ---- 棋盘 ----
	var bx = board_offset.x
	var by = board_offset.y
	var total = (board_size - 1) * cell_size + margin_board * 2

	draw_rect(Rect2(bx, by, total, total), Color(0.87, 0.72, 0.47))

	for i in range(board_size):
		var p = margin_board + i * cell_size
		var end_val = margin_board + (board_size - 1) * cell_size
		draw_line(Vector2(bx + p, by + margin_board), Vector2(bx + p, by + end_val), UITheme.TEXT_DARK_INK, 1.5)
		draw_line(Vector2(bx + margin_board, by + p), Vector2(bx + end_val, by + p), UITheme.TEXT_DARK_INK, 1.5)

	var stars = _get_star_points()
	for sp in stars:
		var px = bx + margin_board + sp.y * cell_size
		var py = by + margin_board + sp.x * cell_size
		draw_circle(Vector2(px, py), 3.5, UITheme.TEXT_DARK_INK)

	var board = go_game.board
	for x in range(board_size):
		for y in range(board_size):
			if board[x][y] != 0:
				var px = bx + margin_board + y * cell_size
				var py = by + margin_board + x * cell_size
				var stone_color = Color(0.08, 0.08, 0.08) if board[x][y] == 1 else Color(0.95, 0.95, 0.92)
				draw_circle(Vector2(px, py), stone_radius, stone_color)
				if board[x][y] == 2:
					draw_arc(Vector2(px, py), stone_radius, 0, TAU, 64, UITheme.TEXT_DARK_INK, 1.5)

	var lm = go_game.last_move
	if lm.x >= 0 and lm.y >= 0:
		var lx = bx + margin_board + lm.y * cell_size
		var ly = by + margin_board + lm.x * cell_size
		var mark_color = Color(0.8, 0.2, 0.2) if board[lm.x][lm.y] == 1 else Color(0.2, 0.2, 0.8)
		draw_arc(Vector2(lx, ly), stone_radius * 0.5, 0, TAU, 32, mark_color, 2.0)

	# ---- 右侧信息 ----
	var rx = bx + total + 20
	if not target_entry:
		return
	var entry = target_entry
	var is_online = entry.get("is_online", false)
	var phase_idx = _get_phase_index(go_game.move_count, board_size)

	# 标题
	var title_suffix = " (在线)" if is_online else ""
	draw_string(font, Vector2(rx, 80), "擂台战  vs %s%s" % [entry["name"], title_suffix],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UITheme.CLR_WARNING)

	# 三阶段棋魂卡
	for si in range(3):
		var sy = 90 + si * 20
		var pc = PHASE_COLORS[si]
		var is_active = si == phase_idx and not battle_over
		var cid = selected_cards[si]
		var card = CardDataScript.get_card(cid)
		if card:
			var lv = GameManager.get_card_level(cid)
			var label = "%s %s%s Lv%d" % [PHASE_NAMES[si], card["icon"], card["name"], lv]
			if is_active:
				draw_rect(Rect2(rx - 2, sy - 1, 260, 18), Color(pc.r, pc.g, pc.b, 0.12))
				draw_string(font, Vector2(rx, sy + 12), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, pc)
				draw_string(font, Vector2(rx + 230, sy + 12), "●", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, pc)
			else:
				draw_string(font, Vector2(rx, sy + 12), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ink_light)

	# 能力对比
	var comp_y = 158
	var active_cid = selected_cards[phase_idx]
	var active_card = CardDataScript.get_card(active_cid)
	var card_attrs = {}
	if active_card and active_card.has("attrs"):
		var clv = GameManager.get_card_level(active_cid)
		card_attrs = CardDataScript.get_attrs_at_level(active_card, clv)
		var ceq = GameManager._get_card_equip(active_cid)
		for eslot in ceq:
			var eid = ceq[eslot]
			if eid != "":
				var eitem = ItemDataScript.get_item(eid)
				if eitem:
					var elv = GameManager.get_equipment_level(eid)
					var ebonus = ItemDataScript.get_equipment_attr_bonus(eitem, elv)
					for key in ebonus:
						if card_attrs.has(key):
							card_attrs[key] = mini(99, card_attrs[key] + ebonus[key])

	# NPC当前阶段卡属性
	var npc_attrs = {}
	if is_online:
		var lineup = entry.get("lineup", [])
		if phase_idx < lineup.size():
			var cl = lineup[phase_idx]
			for akey in CardDataScript.ATTR_KEYS:
				npc_attrs[akey] = cl.get(akey, 0)
	else:
		var npc_card_id = entry["cards"][phase_idx]
		var npc_card_lv = entry["levels"][phase_idx]
		var npc_card = CardDataScript.get_card(npc_card_id)
		if npc_card:
			npc_attrs = CardDataScript.get_attrs_at_level(npc_card, npc_card_lv)

	var bar_w = 70.0
	var col_card = rx
	var col_card_bar = rx + 22
	var col_name = rx + 22 + bar_w + 4
	var col_npc_bar = col_name + 30
	var col_npc = col_npc_bar + bar_w + 4
	draw_string(font, Vector2(col_card_bar + 15, comp_y - 4), "棋魂",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UITheme.CLR_MODE)
	draw_string(font, Vector2(col_npc_bar + 15, comp_y - 4), "对手",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UITheme.CLR_WARNING)

	for akey in CardDataScript.ATTR_KEYS:
		var cv = card_attrs.get(akey, 0)
		var nv = npc_attrs.get(akey, 0)
		var aname = CardDataScript.get_attr_name(akey)
		var card_bar_color = Color(0.2, 0.5, 0.4)
		draw_string(font, Vector2(col_name, comp_y + 11), aname, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ink_mid)
		draw_rect(Rect2(col_card_bar, comp_y + 2, bar_w, 9), UITheme.BG_SECTION)
		draw_rect(Rect2(col_card_bar, comp_y + 2, cv / 99.0 * bar_w, 9), card_bar_color)
		draw_string(font, Vector2(col_card, comp_y + 11), str(cv), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, card_bar_color)
		var npc_bar_color = Color(0.6, 0.25, 0.2)
		draw_rect(Rect2(col_npc_bar, comp_y + 2, bar_w, 9), UITheme.BG_SECTION)
		draw_rect(Rect2(col_npc_bar, comp_y + 2, nv / 99.0 * bar_w, 9), npc_bar_color)
		draw_string(font, Vector2(col_npc, comp_y + 11), str(nv), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, npc_bar_color)
		if cv > nv:
			draw_string(font, Vector2(col_card - 2, comp_y + 11), "▸", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, card_bar_color)
		elif nv > cv:
			draw_string(font, Vector2(col_npc + 16, comp_y + 11), "◂", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, npc_bar_color)
		comp_y += 17

	comp_y += 2
	var card_total = 0
	var npc_total = 0
	for akey in CardDataScript.ATTR_KEYS:
		card_total += card_attrs.get(akey, 0)
		npc_total += npc_attrs.get(akey, 0)
	var card_avg = int(card_total / 5.0)
	var npc_avg = int(npc_total / 5.0)
	var avg_color = UITheme.CLR_MODE if card_avg >= npc_avg else UITheme.CLR_WARNING
	draw_string(font, Vector2(rx, comp_y + 12), "能力 %d vs %d" % [card_avg, npc_avg],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 13, avg_color)

	# 对局信息
	var info_y = comp_y + 30
	draw_string(font, Vector2(rx, info_y), "棋魂执黑●  对手执白○", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink_mid)
	draw_string(font, Vector2(rx, info_y + 20), "手数: %d" % go_game.move_count, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink_dark)
	draw_string(font, Vector2(rx + 100, info_y + 20), "提子: 黑%d 白%d" % [go_game.captured[1], go_game.captured[2]],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink_light)

	if not battle_over:
		var phase_color = PHASE_COLORS[phase_idx]
		var turn_text = "%s棋魂思考中..." % current_phase if whose_turn == card_color else "对手思考中..."
		var dot = ".".repeat(int(pulse_time * 3) % 4)
		draw_string(font, Vector2(rx, info_y + 42), turn_text.replace("...", dot),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, phase_color if whose_turn == card_color else UITheme.CLR_WARNING)

	# 模式按钮
	var mode_y = info_y + 62
	draw_string(font, Vector2(rx, mode_y), "模式:", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink_dark)
	var modes = ["fast", "watch"]
	var mode_labels = ["快速", "观棋"]
	for i in range(modes.size()):
		var mbx = rx + 45 + i * 65
		var is_active = battle_mode == modes[i]
		var bg_c = indigo if is_active else Color(0.82, 0.8, 0.76)
		var tx_c = Color(0.95, 0.95, 0.92) if is_active else ink_mid
		draw_rect(Rect2(mbx, mode_y - 8, 56, 28), bg_c)
		draw_string(font, Vector2(mbx + 10, mode_y + 12), mode_labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, tx_c)

	var speed_y = mode_y + 36
	if battle_mode == "watch":
		draw_string(font, Vector2(rx, speed_y), "速度:", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink_dark)
		var speeds = [1.0, 2.0, 4.0, 8.0]
		var speed_labels = ["1x", "2x", "4x", "8x"]
		for i in range(speeds.size()):
			var sbx = rx + 45 + i * 55
			var is_active = abs(game_speed - speeds[i]) < 0.01
			var bg_c = indigo if is_active else Color(0.82, 0.8, 0.76)
			var tx_c = Color(0.95, 0.95, 0.92) if is_active else ink_mid
			draw_rect(Rect2(sbx, speed_y - 8, 46, 28), bg_c)
			draw_string(font, Vector2(sbx + 12, speed_y + 12), speed_labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, tx_c)

	# 放弃
	var quit_y = speed_y + 36
	draw_rect(Rect2(rx, quit_y, 150, 34), Color(0.5, 0.2, 0.15))
	draw_string(font, Vector2(rx + 35, quit_y + 23), "放弃挑战", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.95, 0.9, 0.85))

	_draw_taiji()


func _draw_taiji():
	var cx = 1150.0
	var cy = 50.0
	var R = 35.0
	var N = 32
	var center = Vector2(cx, cy)
	var font = ThemeDB.fallback_font
	var wr = 0.5
	if winrate_history.size() > 0:
		wr = winrate_history[-1]["winrate"]
	var black_wr = wr
	var dark_val = clampf(1.0 - 2.0 * black_wr, 0.0, 1.0) * 0.5
	var light_val = 1.0 - clampf(2.0 * black_wr - 1.0, 0.0, 1.0) * 0.5
	var dark_color = Color(dark_val, dark_val, dark_val)
	var light_color = Color(light_val, light_val, light_val)
	var upper_c = center + Vector2(0, -R / 2.0)
	var lower_c = center + Vector2(0, R / 2.0)
	draw_circle(center, R, light_color)
	var left_points = PackedVector2Array()
	for i in range(N + 1):
		var angle = PI / 2.0 + PI * float(i) / N
		left_points.append(center + Vector2(cos(angle), sin(angle)) * R)
	draw_polygon(left_points, PackedColorArray([dark_color]))
	var upper_points = PackedVector2Array()
	for i in range(N + 1):
		var angle = -PI / 2.0 + PI * float(i) / N
		upper_points.append(upper_c + Vector2(cos(angle), sin(angle)) * R / 2.0)
	draw_polygon(upper_points, PackedColorArray([dark_color]))
	var lower_points = PackedVector2Array()
	for i in range(N + 1):
		var angle = PI / 2.0 + PI * float(i) / N
		lower_points.append(lower_c + Vector2(cos(angle), sin(angle)) * R / 2.0)
	draw_polygon(lower_points, PackedColorArray([light_color]))
	var eye_r = R / 7.0
	draw_circle(upper_c, eye_r, dark_color)
	draw_circle(lower_c, eye_r, light_color)
	draw_arc(center, R, 0, TAU, 64, Color(0.3, 0.25, 0.15), 2.0)
	var qihun_wr = wr if card_color == 1 else 1.0 - wr
	var wr_text = "棋魂 %d%%" % int(qihun_wr * 100)
	draw_string(font, Vector2(cx - 30, cy + R + 16), wr_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.8, 0.75, 0.5))
	var sl = 0.0
	if winrate_history.size() > 0:
		sl = winrate_history[-1].get("scoreLead", 0.0)
	var qihun_sl = sl if card_color == 1 else -sl
	var sl_text = ""
	if qihun_sl > 0.5:
		sl_text = "领先%.1f目" % qihun_sl
	elif qihun_sl < -0.5:
		sl_text = "落后%.1f目" % (-qihun_sl)
	else:
		sl_text = "势均力敌"
	draw_string(font, Vector2(cx - 30, cy + R + 32), sl_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.65, 0.6, 0.45))


func _draw_result_overlay():
	var font = ThemeDB.fallback_font
	draw_rect(Rect2(-20, -20, 1300, 740), Color(0, 0, 0, 0.5))

	var pw = 420
	var ph = 430
	var px = 420
	var py = 110
	draw_rect(Rect2(px, py, pw, ph), Color(0.95, 0.92, 0.85))
	draw_rect(Rect2(px, py, pw, ph), Color(0.4, 0.35, 0.25), false, 2.0)

	var entry = target_entry if target_entry else {}
	var opp_name = entry.get("name", "???")

	if battle_result == "win":
		draw_string(font, Vector2(px + 150, py + 45), "胜 利",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 28, UITheme.CLR_VICTORY)
		draw_string(font, Vector2(px + 80, py + 80), "你击败了 %s！" % opp_name,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UITheme.TEXT_TITLE)
		if rank_changed:
			draw_string(font, Vector2(px + 80, py + 108), "排名 %d → %d" % [old_rank, GameManager.arena_rank],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.2, 0.3, 0.6))
			if reward_gold > 0:
				draw_string(font, Vector2(px + 250, py + 108), "+%d 银两" % reward_gold,
					HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UITheme.CLR_GOLD)
		else:
			if swap_msg != "":
				draw_string(font, Vector2(px + 80, py + 108), swap_msg,
					HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.7, 0.4, 0.1))
			else:
				draw_string(font, Vector2(px + 80, py + 108), "排名不变 (已超越此对手)",
					HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UITheme.TEXT_SECONDARY)
	else:
		draw_string(font, Vector2(px + 145, py + 45), "失 败",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 28, UITheme.CLR_DEFEAT)
		draw_string(font, Vector2(px + 110, py + 80), "%s 更胜一筹" % opp_name,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UITheme.TEXT_TITLE)
		draw_string(font, Vector2(px + 80, py + 108), "排名不变，再试试！",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UITheme.TEXT_SECONDARY)

	# 阶段评分
	draw_string(font, Vector2(px + 40, py + 145), "阶段表现  (手数: %d)" % go_game.move_count,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UITheme.TEXT_TITLE)
	draw_line(Vector2(px + 40, py + 152), Vector2(px + pw - 40, py + 152), Color(0.7, 0.65, 0.55), 1.0)

	for pi in range(3):
		var sy = py + 165 + pi * 55
		var pc = PHASE_COLORS[pi]
		var delta = phase_boundary_sl[pi + 1] - phase_boundary_sl[pi]
		var cid = selected_cards[pi]
		var card = CardDataScript.get_card(cid)
		var card_name = card["icon"] + card["name"] if card else "?"
		draw_string(font, Vector2(px + 40, sy + 14), PHASE_NAMES[pi], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, pc)
		draw_string(font, Vector2(px + 80, sy + 14), card_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UITheme.TEXT_TITLE)
		var bar_cx = px + 210
		var bar_max_w = 120.0
		var bar_h = 12
		draw_rect(Rect2(bar_cx - bar_max_w / 2, sy + 22, bar_max_w, bar_h), UITheme.BG_SECTION)
		draw_line(Vector2(bar_cx, sy + 20), Vector2(bar_cx, sy + 36), Color(0.6, 0.55, 0.45), 1.0)
		var ratio = clampf(delta / 30.0, -1.0, 1.0)
		if ratio > 0:
			draw_rect(Rect2(bar_cx, sy + 22, ratio * bar_max_w / 2, bar_h), Color(0.15, 0.55, 0.25))
		elif ratio < 0:
			draw_rect(Rect2(bar_cx + ratio * bar_max_w / 2, sy + 22, -ratio * bar_max_w / 2, bar_h), Color(0.65, 0.2, 0.15))
		var delta_text = ""
		if delta > 0.5:
			delta_text = "+%.1f目" % delta
		elif delta < -0.5:
			delta_text = "%.1f目" % delta
		else:
			delta_text = "±0"
		var delta_color = Color(0.1, 0.5, 0.2) if delta >= 0 else Color(0.65, 0.15, 0.1)
		draw_string(font, Vector2(px + 285, sy + 34), delta_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, delta_color)

	# 回放/保存按钮
	var act_y = py + ph - 100
	draw_rect(Rect2(px + 40, act_y, 160, 34), Color(0.2, 0.3, 0.55))
	draw_string(font, Vector2(px + 78, act_y + 23), "回放棋局", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UITheme.TEXT_INVERSE)
	var save_color = UITheme.RARITY_WHITE if record_saved else Color(0.2, 0.45, 0.25)
	var save_text = "已保存" if record_saved else "保存棋谱"
	draw_rect(Rect2(px + 220, act_y, 160, 34), save_color)
	draw_string(font, Vector2(px + 258, act_y + 23), save_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UITheme.TEXT_INVERSE)

	# 返回擂台
	var btn_y = py + ph - 52
	draw_rect(Rect2(px + 110, btn_y, 200, 42), Color(0.15, 0.17, 0.2))
	draw_string(font, Vector2(px + 158, btn_y + 27), "返回擂台", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UITheme.TEXT_INVERSE)


func _get_star_points():
	var pts = []
	if board_size == 9:
		pts = [Vector2i(2,2), Vector2i(2,6), Vector2i(4,4), Vector2i(6,2), Vector2i(6,6)]
	elif board_size == 13:
		for sr in [3, 6, 9]:
			for sc in [3, 6, 9]:
				pts.append(Vector2i(sr, sc))
	elif board_size == 19:
		for sr in [3, 9, 15]:
			for sc in [3, 9, 15]:
				pts.append(Vector2i(sr, sc))
	return pts
