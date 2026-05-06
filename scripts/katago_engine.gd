extends Node

## KataGo AI 引擎接口
## 通过 GTP 协议与 KataGo 子进程通信

signal move_generated(pos)
signal engine_ready
signal engine_error(message)
signal analysis_received(candidates)
signal score_calculated(result_text)

var katago_pid = -1
var katago_io = null
var reader_thread = null
var is_ready = false
var _stop_reading = false
var _pending_move = Vector2i(-1, -1)
var _move_received = false
var board_size = 9

# final_score 相关
var _score_mode = false
var _pending_score = ""
var _score_received = false

# kata-analyze 相关
var _analysis_mode = false
var _analysis_data = []
var _analysis_done = false
var _analysis_has_data = false
var _analysis_start_time = 0.0
var _quick_analysis = false

# 灵性触发: 人类模型前3选 → 最强AI挑最优
var _creativity_pct = 0.0
var _creativity_mode = false
var _creativity_color = 1

# GTP 列字母（跳过 I）
const GTP_COLUMNS = "ABCDEFGHJKLMNOPQRST"


func _ready():
	pass


func start_engine(katago_path, config_path, model_path, human_model_path = ""):
	if katago_pid > 0:
		stop_engine()

	var args = ["gtp", "-config", config_path, "-model", model_path]
	if human_model_path != "":
		args.append_array(["-human-model", human_model_path])

	var result = OS.execute_with_pipe(katago_path, args)
	if result.is_empty():
		engine_error.emit("Failed to start KataGo")
		return false

	katago_pid = result["pid"]
	katago_io = result["stdio"]

	_stop_reading = false
	reader_thread = Thread.new()
	reader_thread.start(_reader_loop)

	_send_command("boardsize %d" % board_size)
	_send_command("clear_board")
	_send_command("komi 5.5")

	# 预热: 发一次短分析让NN完成首次推理，避免第一手卡顿
	_send_command("kata-analyze black 1")
	_send_command("stop")

	is_ready = true
	engine_ready.emit()
	return true


func stop_engine():
	_stop_reading = true
	# 先发 quit 让 KataGo 进程退出，这样 get_line() 会返回空串而非阻塞
	if katago_io and katago_io.is_open():
		_send_command("quit")
	# 等 reader 线程自然退出（KataGo 退出后 get_line 返回空串 → 循环结束）
	if reader_thread and reader_thread.is_started():
		reader_thread.wait_to_finish()
	# reader 线程结束后再安全关闭 pipe
	if katago_io and katago_io.is_open():
		katago_io.close()
	if katago_pid > 0:
		OS.kill(katago_pid)
		katago_pid = -1
	is_ready = false


func play_move(pos, color):
	var color_str = "black" if color == 1 else "white"
	var gtp_pos = board_to_gtp(pos.x, pos.y)
	_send_command("play %s %s" % [color_str, gtp_pos])


func play_pass(color):
	var color_str = "black" if color == 1 else "white"
	_send_command("play %s pass" % color_str)


func generate_move(color):
	# 如果分析还在跑，先停掉，防止响应被分析模式吃掉
	if _analysis_mode:
		_send_command("stop")
		_analysis_mode = false
		_analysis_has_data = false
		_analysis_start_time = 0.0
	# 灵性触发: creativity/2 % 概率用人类模型前3选 + 最强AI挑最优
	var creat = _creativity_pct
	_creativity_pct = 0.0
	if creat > 0 and randf() * 100.0 < creat:
		_creativity_mode = true
		_creativity_color = color
		_analysis_mode = true
		_analysis_data = []
		_analysis_done = false
		_analysis_has_data = false
		_quick_analysis = true
		_analysis_start_time = Time.get_ticks_msec()
		var color_str = "black" if color == 1 else "white"
		_send_command("kata-analyze %s 100 maxmoves 3" % color_str)
		return
	_creativity_mode = false
	var color_str = "black" if color == 1 else "white"
	_move_received = false
	_send_command("genmove %s" % color_str)


## 批量回放着手到 KataGo (用于当湖十局等古谱回放)
## moves: [[x, y, color], ...] 或 [[-1, -1, color](pass)]
func replay_moves(moves):
	for m in moves:
		var x = m[0]
		var y = m[1]
		var color = m[2]
		if x == -1 and y == -1:
			play_pass(color)
		else:
			play_move(Vector2i(x, y), color)


func clear_board():
	_send_command("clear_board")


func set_board_size(size):
	board_size = size
	_send_command("boardsize %d" % size)
	_send_command("clear_board")


func set_komi(k):
	_send_command("komi %.1f" % k)


func set_difficulty(profile):
	# profile: "preaz_1d", "preaz_3d", etc.
	# empty string = full strength KataGo (disable human simulation)
	if profile == "":
		# 关闭人类模拟，使用 KataGo 全力搜索
		_send_command("kata-set-param humanSLChosenMoveProp 0.0")
		_send_command("kata-set-param maxVisits 200")
	else:
		# 开启人类模拟并设置棋力
		_send_command("kata-set-param humanSLChosenMoveProp 1.0")
		_send_command("kata-set-param humanSLProfile %s" % profile)


func start_analysis(color, max_moves, quick = false, objective = false):
	# objective=true: 关闭人类模拟，用最强AI客观评估(用于太极胜率显示)
	# 响应 "= " 会在 _reader_loop analysis 模式下被安全忽略
	if objective:
		_send_command("kata-set-param humanSLChosenMoveProp 0.0")
	_analysis_mode = true
	_analysis_data = []
	_analysis_done = false
	_analysis_has_data = false
	_quick_analysis = quick
	_analysis_start_time = Time.get_ticks_msec()
	var color_str = "black" if color == 1 else "white"
	_send_command("kata-analyze %s 100 maxmoves %d" % [color_str, max_moves])


func stop_analysis():
	_send_command("stop")


func request_final_score():
	if _analysis_mode:
		_send_command("stop")
		_analysis_mode = false
		_analysis_has_data = false
		_analysis_start_time = 0.0
	_score_mode = true
	_score_received = false
	_pending_score = ""
	_send_command("final_score")


func _parse_analysis_line(line):
	var candidates = []
	var parts = line.split("info move ")
	for i in range(1, parts.size()):
		var chunk = parts[i].strip_edges()
		var tokens = chunk.split(" ")
		if tokens.size() < 2:
			continue
		var entry = {}
		entry["gtp_move"] = tokens[0]
		entry["pos"] = gtp_to_board(tokens[0])
		# 解析 key-value 对
		var j = 1
		while j < tokens.size() - 1:
			var key = tokens[j]
			var val = tokens[j + 1]
			if key == "winrate":
				entry["winrate"] = val.to_float()
			elif key == "visits":
				entry["visits"] = val.to_int()
			elif key == "scoreLead":
				entry["scoreLead"] = val.to_float()
			elif key == "prior":
				entry["prior"] = val.to_float()
			elif key == "utility":
				entry["utility"] = val.to_float()
			elif key == "pv":
				break  # pv 后面是变化序列，不需要解析
			j += 2
		candidates.append(entry)
	return candidates


func board_to_gtp(x, y):
	var col_letter = GTP_COLUMNS[y]
	var row_number = board_size - x
	return "%s%d" % [col_letter, row_number]


func gtp_to_board(gtp):
	gtp = gtp.strip_edges().to_upper()
	if gtp == "RESIGN":
		return Vector2i(-2, -2)
	if gtp == "PASS":
		return Vector2i(-1, -1)

	var col_letter = gtp[0]
	var col = GTP_COLUMNS.find(col_letter)
	var row_number = gtp.substr(1).to_int()
	var x = board_size - row_number
	return Vector2i(x, col)


func _send_command(command):
	if katago_io and katago_io.is_open():
		katago_io.store_string(command + "\n")
		katago_io.flush()


func _reader_loop():
	while not _stop_reading:
		if katago_io == null or not katago_io.is_open():
			break
		var line = katago_io.get_line()
		if _stop_reading:
			break
		# KataGo 进程退出后 get_line 持续返回空串
		if line == "" and (katago_io == null or not katago_io.is_open()):
			break
		if _analysis_mode:
			if line.find("info move ") >= 0:
				_analysis_data = _parse_analysis_line(line)
				_analysis_has_data = true
			elif line.begins_with("=") and _analysis_has_data:
				# stop 命令的响应，且已收到分析数据，分析结束
				_analysis_done = true
				_analysis_mode = false
			# 其他 = 响应（如 boardsize/play 的残留响应）：忽略
		else:
			if line.begins_with("= "):
				var response = line.substr(2).strip_edges()
				if _score_mode:
					_pending_score = response
					_score_received = true
					_score_mode = false
				elif response.length() >= 2 and response != "":
					var pos = gtp_to_board(response)
					_pending_move = pos
					_move_received = true
			elif line.begins_with("? "):
				pass


## 用玩家棋魂卡等级设置 NPC 参数（ch4 镜像对战）
func set_soul_params(attrs, move_count):
	var sense_data = GameManager._sense_to_data(attrs["sense"])
	set_difficulty(sense_data["profile"])
	var card_lv = GameManager.get_card_level(GameManager.active_card)
	var visits = 200 + card_lv * 80
	_send_command("kata-set-param maxVisits %d" % visits)
	var temp = 0.88 + card_lv * 0.04
	_send_command("kata-set-param rootPolicyTemperature %.2f" % temp)


## 属性值(0-99) → 20档模型 + 5级搜索量
## 每5分一档: 0-4=20k, 5-9=18k, ..., 95-99=9d
## 档内5个值对应 visits: 2, 4, 8, 16, 32
var ATTR_PROFILES = [
	"preaz_20k", "preaz_18k", "preaz_16k", "preaz_14k", "preaz_12k",
	"preaz_10k", "preaz_8k",  "preaz_6k",  "preaz_5k",  "preaz_4k",
	"preaz_3k",  "preaz_2k",  "preaz_1k",  "preaz_1d",  "preaz_2d",
	"preaz_3d",  "preaz_5d",  "preaz_6d",  "preaz_7d",  "preaz_9d",
]
var ATTR_VISITS = [2, 4, 8, 16, 32]

func _attr_to_profile_visits(val):
	val = clampi(val, 0, 99)
	var tier = val / 5   # 0-19
	var sub = val % 5    # 0-4
	return [ATTR_PROFILES[tier], ATTR_VISITS[sub]]

## 根据raw attrs调整 KataGo 参数（NPC对弈时调用）
## 不含装备加成，不查卡等级——直接用传入的attrs
func apply_npc_attrs(attrs, move_count, bs):
	var phase = _get_phase(move_count, bs)
	var phase_val = attrs.get(phase, 50)
	var pv = _attr_to_profile_visits(phase_val)
	var calc_val = attrs.get("calc", 20)
	var visits = maxi(1, ceili(pv[1] * calc_val / 20.0))
	_creativity_pct = attrs.get("creativity", 0) / 2.0
	_send_command("kata-set-param humanSLChosenMoveProp 1.0")
	_send_command("kata-set-param humanSLProfile %s" % pv[0])
	_send_command("kata-set-param maxVisits %d" % visits)
	return visits


## 根据棋魂卡属性调整 KataGo 参数（求助/托管时调用）
## 布局/中盘/官子属性值 → 对应阶段的模型档位 + 搜索量
func apply_card_attrs(card_id, move_count, bs):
	var CardDataScript = preload("res://scripts/card_data.gd")
	var ItemDataScript = preload("res://scripts/item_data.gd")
	var card = CardDataScript.get_card(card_id)
	if not card or not card.has("attrs"):
		return 200
	var card_lv = GameManager.get_card_level(card_id)
	var attrs = CardDataScript.get_attrs_at_level(card, card_lv)

	# 装备加成 (per-card equipment)
	var equip = GameManager._get_card_equip(card_id)
	for slot in equip:
		var item_id = equip[slot]
		if item_id != "":
			var item = ItemDataScript.get_item(item_id)
			if item:
				var elv = GameManager.get_equipment_level(item_id)
				var bonus = ItemDataScript.get_equipment_attr_bonus(item, elv)
				for key in bonus:
					if attrs.has(key):
						attrs[key] = min(99, attrs[key] + bonus[key])

	return apply_npc_attrs(attrs, move_count, bs)


func _get_phase(move_count, bs):
	if bs <= 9:
		if move_count < 15: return "opening"
		elif move_count < 40: return "midgame"
		else: return "endgame"
	elif bs <= 13:
		if move_count < 30: return "opening"
		elif move_count < 80: return "midgame"
		else: return "endgame"
	else:
		if move_count < 50: return "opening"
		elif move_count < 150: return "midgame"
		else: return "endgame"


func _process(_delta):
	if _move_received:
		_move_received = false
		move_generated.emit(_pending_move)
	if _score_received:
		_score_received = false
		score_calculated.emit(_pending_score)
	if _analysis_done:
		_analysis_done = false
		_analysis_has_data = false
		var data = _analysis_data.duplicate()
		_analysis_data = []
		if _creativity_mode:
			_creativity_pick(data)
		else:
			analysis_received.emit(data)
	# 分析模式：数据到达后自动停止，或超时强制停止
	if _analysis_mode and _analysis_start_time > 0:
		var elapsed = Time.get_ticks_msec() - _analysis_start_time
		var min_ms = GameManager.get_analysis_duration(GameManager.current_game.move_count if GameManager.current_game else 0) * 1000.0
		if _analysis_has_data and (_quick_analysis or elapsed >= min_ms):
			# 已有数据且等了足够久，停止分析
			_send_command("stop")
			_analysis_mode = false
			_analysis_start_time = 0.0
			_analysis_has_data = false
			var data = _analysis_data.duplicate()
			_analysis_data = []
			if _creativity_mode:
				_creativity_pick(data)
			else:
				analysis_received.emit(data)
		elif elapsed > 10000:
			# 超时保护：10秒后强制停止
			_send_command("stop")
			_analysis_mode = false
			_analysis_start_time = 0.0
			_analysis_has_data = false
			var data = _analysis_data.duplicate()
			_analysis_data = []
			if _creativity_mode:
				_creativity_pick(data)
			else:
				analysis_received.emit(data)


## 灵性触发: 从人类模型的前3候选中，挑 utility 最高的(最强AI评价)
func _creativity_pick(candidates):
	_creativity_mode = false
	if candidates.size() == 0:
		# 无候选，回退到普通 genmove
		_move_received = false
		var color_str = "black" if _creativity_color == 1 else "white"
		_send_command("genmove %s" % color_str)
		return
	# 选 utility 最高的候选
	var best = candidates[0]
	for c in candidates:
		if c.get("utility", -999.0) > best.get("utility", -999.0):
			best = c
	# 在 KataGo 棋盘上落子
	var color_str = "black" if _creativity_color == 1 else "white"
	_send_command("play %s %s" % [color_str, best["gtp_move"]])
	# 触发 move_generated 信号
	_pending_move = best["pos"]
	_move_received = true


func _exit_tree():
	stop_engine()
