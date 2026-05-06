extends Node

## Firebase Firestore REST API 客户端
## 排行榜提交 / 查询 / 玩家排名

const FirebaseConfig = preload("res://scripts/firebase_config.gd")
const RtdbListenerScript = preload("res://scripts/rtdb_listener.gd")

signal leaderboard_loaded(entries)
signal leaderboard_error(msg)
signal submit_completed(success)
signal player_rank_loaded(rank, entry)
signal arena_loaded(entries)
signal arena_error(msg)
signal arena_swap_done(success, msg)
signal pvp_room_created(success, code)
signal pvp_room_polled(room_data)
signal pvp_room_joined(success, room_data)
signal pvp_move_uploaded(success)
signal pvp_room_updated(success)
signal profile_loaded(data)
signal profile_updated(success)
signal friend_request_sent(success, msg)
signal friend_request_responded(success)
signal friends_list_loaded(friends_data)
signal chat_loaded(chat_data)
signal chat_sent(success)

var _submitting = false
var _http_submit = null
var _http_fetch = null

func _ready():
	_http_submit = HTTPRequest.new()
	_http_submit.timeout = 10.0
	add_child(_http_submit)
	_http_fetch = HTTPRequest.new()
	_http_fetch.timeout = 10.0
	add_child(_http_fetch)


# ============================================================
# 提交成绩 (PATCH upsert)
# ============================================================

func submit_tower_progress(player_uid, player_name, soul_power, tower_progress, lineup_data, current_tower = ""):
	if FirebaseConfig.PROJECT_ID == "" or FirebaseConfig.API_KEY == "":
		return  # 未配置 Firebase
	if _submitting:
		return
	_submitting = true

	var doc_url = "%s/leaderboard/%s?key=%s" % [
		FirebaseConfig.BASE_URL, player_uid, FirebaseConfig.API_KEY
	]

	var now = Time.get_datetime_string_from_system()
	var fields = {
		"player_name": {"stringValue": player_name},
		"player_uid": {"stringValue": player_uid},
		"soul_power": {"integerValue": str(soul_power)},
		"tower_9": {"integerValue": str(tower_progress.get("9", 0))},
		"tower_13": {"integerValue": str(tower_progress.get("13", 0))},
		"tower_19": {"integerValue": str(tower_progress.get("19", 0))},
		"lineup": _build_lineup_value(lineup_data),
	}
	# 只更新当前通关塔的时间戳，不影响其他塔的排名
	if current_tower != "":
		fields["updated_%s" % current_tower] = {"stringValue": now}
	else:
		# 兼容旧调用：全部更新
		fields["updated_9"] = {"stringValue": now}
		fields["updated_13"] = {"stringValue": now}
		fields["updated_19"] = {"stringValue": now}

	var body = JSON.stringify({"fields": fields})
	var headers = ["Content-Type: application/json"]

	if _http_submit.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_http_submit.cancel_request()
	_http_submit.request_completed.connect(_on_submit_complete, CONNECT_ONE_SHOT)
	_http_submit.request(doc_url, headers, HTTPClient.METHOD_PATCH, body)


func _on_submit_complete(result, response_code, _headers, _body):
	_submitting = false
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		print("[Firebase] Submit failed: result=%d code=%d" % [result, response_code])
		submit_completed.emit(false)
		return
	submit_completed.emit(true)


# ============================================================
# 查询排行榜 (structuredQuery)
# ============================================================

func fetch_leaderboard(tower_key, page_size = 50):
	if FirebaseConfig.PROJECT_ID == "" or FirebaseConfig.API_KEY == "":
		leaderboard_error.emit("Firebase 未配置")
		return

	# runQuery 端点在 database 层级 (不含 /documents)
	var db_url = "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents:runQuery?key=%s" % [
		FirebaseConfig.PROJECT_ID, FirebaseConfig.API_KEY
	]

	var order_field = "tower_%s" % tower_key

	var query = {
		"structuredQuery": {
			"from": [{"collectionId": "leaderboard"}],
			"orderBy": [
				{"field": {"fieldPath": order_field}, "direction": "DESCENDING"},
				{"field": {"fieldPath": "updated_%s" % tower_key}, "direction": "ASCENDING"},
			],
			"limit": page_size,
		}
	}

	var body = JSON.stringify(query)
	var headers = ["Content-Type: application/json"]

	if _http_fetch.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_http_fetch.cancel_request()

	var cb = func(result, code, _h, body_bytes):
		_on_leaderboard_received(result, code, body_bytes, tower_key)
	_http_fetch.request_completed.connect(cb, CONNECT_ONE_SHOT)
	_http_fetch.request(db_url, headers, HTTPClient.METHOD_POST, body)


func _on_leaderboard_received(result, response_code, body_bytes, _tower_key):
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		print("[Firebase] Fetch failed: result=%d code=%d" % [result, response_code])
		leaderboard_error.emit("网络错误，无法加载排行榜")
		return
	var text = body_bytes.get_string_from_utf8()
	var json = JSON.parse_string(text)
	if json == null:
		leaderboard_error.emit("数据解析失败")
		return
	var entries = []
	if json is Array:
		for item in json:
			if item.has("document"):
				entries.append(_parse_firestore_doc(item["document"]))
	leaderboard_loaded.emit(entries)


# ============================================================
# 查询玩家自己的文档 (用于排名)
# ============================================================

func fetch_player_doc(player_uid):
	if FirebaseConfig.PROJECT_ID == "" or FirebaseConfig.API_KEY == "":
		return
	if player_uid == "":
		return

	var doc_url = "%s/leaderboard/%s?key=%s" % [
		FirebaseConfig.BASE_URL, player_uid, FirebaseConfig.API_KEY
	]

	var http = HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)

	var cb = func(result, code, _h, body_bytes):
		_on_player_doc_received(result, code, body_bytes, http)
	http.request_completed.connect(cb, CONNECT_ONE_SHOT)
	http.request(doc_url, [], HTTPClient.METHOD_GET)


func _on_player_doc_received(result, response_code, body_bytes, http_node):
	http_node.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		return
	var text = body_bytes.get_string_from_utf8()
	var json = JSON.parse_string(text)
	if json == null or not json.has("fields"):
		return
	var entry = _parse_firestore_doc(json)
	player_rank_loaded.emit(-1, entry)


# ============================================================
# Firestore 格式转换
# ============================================================

func _parse_firestore_doc(doc):
	var fields = doc.get("fields", {})
	var result = {}
	for key in fields:
		var val = fields[key]
		if val.has("stringValue"):
			result[key] = val["stringValue"]
		elif val.has("integerValue"):
			result[key] = int(str(val["integerValue"]))
		elif val.has("arrayValue"):
			result[key] = _parse_array_value(val["arrayValue"])
		elif val.has("doubleValue"):
			result[key] = float(val["doubleValue"])
		elif val.has("booleanValue"):
			result[key] = val["booleanValue"]
	return result


func _parse_array_value(arr):
	var values = arr.get("values", [])
	var result = []
	for v in values:
		if v.has("mapValue"):
			result.append(_parse_firestore_doc(v["mapValue"]))
		elif v.has("stringValue"):
			result.append(v["stringValue"])
		elif v.has("integerValue"):
			result.append(int(str(v["integerValue"])))
	return result


func _build_lineup_value(lineup_data):
	var values = []
	for entry in lineup_data:
		var map_fields = {}
		for key in entry:
			if typeof(entry[key]) == TYPE_INT:
				map_fields[key] = {"integerValue": str(entry[key])}
			else:
				map_fields[key] = {"stringValue": str(entry[key])}
		values.append({"mapValue": {"fields": map_fields}})
	if values.size() == 0:
		return {"arrayValue": {}}
	return {"arrayValue": {"values": values}}


# ============================================================
# 擂台战 API
# ============================================================

var _arena_submitting = false

func submit_arena_entry(player_uid, player_name, lineup_data, rank, power, seq = -1):
	if FirebaseConfig.PROJECT_ID == "" or FirebaseConfig.API_KEY == "":
		return
	if _arena_submitting:
		return
	_arena_submitting = true

	var doc_url = "%s/arena/%s?key=%s" % [
		FirebaseConfig.BASE_URL, player_uid, FirebaseConfig.API_KEY
	]

	var actual_seq = seq if seq >= 0 else 0
	var fields = {
		"player_uid": {"stringValue": player_uid},
		"player_name": {"stringValue": player_name},
		"arena_rank": {"integerValue": str(rank)},
		"soul_power": {"integerValue": str(power)},
		"lineup": _build_lineup_value(lineup_data),
		"seq": {"integerValue": str(actual_seq)},
		"updated_at": {"stringValue": Time.get_datetime_string_from_system()},
	}

	var body = JSON.stringify({"fields": fields})
	var headers = ["Content-Type: application/json"]

	var http = HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	var cb = func(result, code, _h, _b):
		http.queue_free()
		_arena_submitting = false
		if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
			print("[Firebase] Arena submit failed: result=%d code=%d" % [result, code])
	http.request_completed.connect(cb, CONNECT_ONE_SHOT)
	http.request(doc_url, headers, HTTPClient.METHOD_PATCH, body)


func fetch_arena_entries(page_size = 50):
	if FirebaseConfig.PROJECT_ID == "" or FirebaseConfig.API_KEY == "":
		arena_error.emit("Firebase 未配置")
		return

	var db_url = "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents:runQuery?key=%s" % [
		FirebaseConfig.PROJECT_ID, FirebaseConfig.API_KEY
	]

	var query = {
		"structuredQuery": {
			"from": [{"collectionId": "arena"}],
			"orderBy": [
				{"field": {"fieldPath": "arena_rank"}, "direction": "ASCENDING"},
			],
			"limit": page_size,
		}
	}

	var body = JSON.stringify(query)
	var headers = ["Content-Type: application/json"]

	var http = HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	var cb = func(result, code, _h, body_bytes):
		_on_arena_received(result, code, body_bytes, http)
	http.request_completed.connect(cb, CONNECT_ONE_SHOT)
	http.request(db_url, headers, HTTPClient.METHOD_POST, body)


func _on_arena_received(result, response_code, body_bytes, http_node):
	http_node.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		print("[Firebase] Arena fetch failed: result=%d code=%d" % [result, response_code])
		arena_error.emit("网络错误，无法加载擂台")
		return
	var text = body_bytes.get_string_from_utf8()
	var json = JSON.parse_string(text)
	if json == null:
		arena_error.emit("数据解析失败")
		return
	var entries = []
	if json is Array:
		for item in json:
			if item.has("document"):
				entries.append(_parse_firestore_doc(item["document"]))
	arena_loaded.emit(entries)


func fetch_arena_entry(player_uid):
	if FirebaseConfig.PROJECT_ID == "" or FirebaseConfig.API_KEY == "":
		return
	var doc_url = "%s/arena/%s?key=%s" % [
		FirebaseConfig.BASE_URL, player_uid, FirebaseConfig.API_KEY
	]
	var http = HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	var cb = func(result, code, _h, body_bytes):
		http.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
			return
		var text = body_bytes.get_string_from_utf8()
		var json_data = JSON.parse_string(text)
		if json_data == null or not json_data.has("fields"):
			return
		var entry = _parse_firestore_doc(json_data)
		# 返回时用arena_loaded信号，arena.gd会在_ready中单独处理
	http.request_completed.connect(cb, CONNECT_ONE_SHOT)
	http.request(doc_url, [], HTTPClient.METHOD_GET)


func swap_arena_ranks(my_uid, my_seq, opp_uid, opp_seq, my_old_rank, opp_old_rank):
	if FirebaseConfig.PROJECT_ID == "" or FirebaseConfig.API_KEY == "":
		arena_swap_done.emit(false, "Firebase 未配置")
		return
	# Step 1: GET my doc to verify seq
	var my_url = "%s/arena/%s?key=%s" % [FirebaseConfig.BASE_URL, my_uid, FirebaseConfig.API_KEY]
	var http1 = HTTPRequest.new()
	http1.timeout = 10.0
	add_child(http1)
	var cb1 = func(result, code, _h, body_bytes):
		http1.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
			arena_swap_done.emit(false, "网络错误")
			return
		var text = body_bytes.get_string_from_utf8()
		var json_data = JSON.parse_string(text)
		if json_data == null or not json_data.has("fields"):
			arena_swap_done.emit(false, "数据错误")
			return
		var my_entry = _parse_firestore_doc(json_data)
		var cur_my_seq = my_entry.get("seq", 0)
		if cur_my_seq != my_seq:
			arena_swap_done.emit(false, "你的排名已变动，请刷新")
			return
		# Step 2: GET opponent doc
		_swap_step2(my_uid, my_seq, opp_uid, opp_seq, my_old_rank, opp_old_rank)
	http1.request_completed.connect(cb1, CONNECT_ONE_SHOT)
	http1.request(my_url, [], HTTPClient.METHOD_GET)


func _swap_step2(my_uid, my_seq, opp_uid, opp_seq, my_old_rank, opp_old_rank):
	var opp_url = "%s/arena/%s?key=%s" % [FirebaseConfig.BASE_URL, opp_uid, FirebaseConfig.API_KEY]
	var http2 = HTTPRequest.new()
	http2.timeout = 10.0
	add_child(http2)
	var cb2 = func(result, code, _h, body_bytes):
		http2.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
			arena_swap_done.emit(false, "网络错误")
			return
		var text = body_bytes.get_string_from_utf8()
		var json_data = JSON.parse_string(text)
		if json_data == null or not json_data.has("fields"):
			arena_swap_done.emit(false, "数据错误")
			return
		var opp_entry = _parse_firestore_doc(json_data)
		var cur_opp_seq = opp_entry.get("seq", 0)
		if cur_opp_seq != opp_seq:
			arena_swap_done.emit(false, "对手排名已变动，请刷新")
			return
		# Step 3: PATCH my doc with opponent's old rank
		_swap_step3(my_uid, my_seq, opp_uid, opp_seq, my_old_rank, opp_old_rank)
	http2.request_completed.connect(cb2, CONNECT_ONE_SHOT)
	http2.request(opp_url, [], HTTPClient.METHOD_GET)


func _swap_step3(my_uid, my_seq, opp_uid, opp_seq, my_old_rank, opp_old_rank):
	# PATCH my doc: rank = opp_old_rank, seq = my_seq + 1
	var my_url = "%s/arena/%s?key=%s" % [FirebaseConfig.BASE_URL, my_uid, FirebaseConfig.API_KEY]
	var fields = {
		"arena_rank": {"integerValue": str(opp_old_rank)},
		"seq": {"integerValue": str(my_seq + 1)},
		"updated_at": {"stringValue": Time.get_datetime_string_from_system()},
	}
	var body = JSON.stringify({"fields": fields})
	var headers = ["Content-Type: application/json"]
	var url_with_mask = my_url + "&updateMask.fieldPaths=arena_rank&updateMask.fieldPaths=seq&updateMask.fieldPaths=updated_at"

	var http3 = HTTPRequest.new()
	http3.timeout = 10.0
	add_child(http3)
	var cb3 = func(result, code, _h, _b):
		http3.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
			arena_swap_done.emit(false, "更新自己排名失败")
			return
		# Step 4: PATCH opponent doc
		_swap_step4(opp_uid, opp_seq, my_old_rank)
	http3.request_completed.connect(cb3, CONNECT_ONE_SHOT)
	http3.request(url_with_mask, headers, HTTPClient.METHOD_PATCH, body)


func _swap_step4(opp_uid, opp_seq, my_old_rank):
	# PATCH opponent doc: rank = my_old_rank, seq = opp_seq + 1
	var opp_url = "%s/arena/%s?key=%s" % [FirebaseConfig.BASE_URL, opp_uid, FirebaseConfig.API_KEY]
	var fields = {
		"arena_rank": {"integerValue": str(my_old_rank)},
		"seq": {"integerValue": str(opp_seq + 1)},
		"updated_at": {"stringValue": Time.get_datetime_string_from_system()},
	}
	var body = JSON.stringify({"fields": fields})
	var headers = ["Content-Type: application/json"]
	var url_with_mask = opp_url + "&updateMask.fieldPaths=arena_rank&updateMask.fieldPaths=seq&updateMask.fieldPaths=updated_at"

	var http4 = HTTPRequest.new()
	http4.timeout = 10.0
	add_child(http4)
	var cb4 = func(result, code, _h, _b):
		http4.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
			print("[Firebase] Arena swap step4 failed — partial swap!")
			arena_swap_done.emit(true, "排名已更新(对手侧可能延迟)")
			return
		arena_swap_done.emit(true, "")
	http4.request_completed.connect(cb4, CONNECT_ONE_SHOT)
	http4.request(url_with_mask, headers, HTTPClient.METHOD_PATCH, body)


# ============================================================
# 好友约战 PvP API (Firebase Realtime Database)
# ============================================================

func _rtdb_url(path):
	return "%s/%s.json" % [FirebaseConfig.RTDB_URL, path]


func rtdb_listen(path):
	var listener = RtdbListenerScript.new()
	listener.setup(FirebaseConfig.RTDB_HOST, path)
	add_child(listener)
	return listener


func pvp_create_room(code, host_uid, host_name, bs, main_time, komi, allow_qihun = true, handicap = 0, color_choice = "nigiri", byo_time = 30, byo_periods = 3, show_taiji = true, game_mode = "normal"):
	var url = _rtdb_url("pvp_rooms/%s" % code)
	var now = Time.get_datetime_string_from_system(true)
	var time_ms = main_time * 1000
	var data = {
		"host_uid": host_uid,
		"host_name": host_name,
		"guest_uid": "",
		"guest_name": "",
		"board_size": bs,
		"komi": komi,
		"main_time": main_time,
		"status": "waiting",
		"host_color": 0,
		"moves": "",
		"move_count": 0,
		"current_player": 1,
		"host_time_ms": time_ms,
		"guest_time_ms": time_ms,
		"host_byo_periods": byo_periods,
		"guest_byo_periods": byo_periods,
		"byo_time": byo_time,
		"byo_periods": byo_periods,
		"winner": 0,
		"end_reason": "",
		"score_result": "",
		"last_active": now,
		"created_at": now,
		"seq": 0,
		"allow_qihun": allow_qihun,
		"handicap": handicap,
		"color_choice": color_choice,
		"show_taiji": show_taiji,
		"game_mode": game_mode,
	}
	var payload = JSON.stringify(data)
	var headers = ["Content-Type: application/json"]
	var http = HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	var cb = func(result, rcode, _h, _body):
		http.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or rcode < 200 or rcode >= 300:
			print("[RTDB] PvP create room failed: code=%d" % rcode)
			pvp_room_created.emit(false, code)
			return
		pvp_room_created.emit(true, code)
	http.request_completed.connect(cb, CONNECT_ONE_SHOT)
	http.request(url, headers, HTTPClient.METHOD_PUT, payload)


func pvp_check_room(code):
	pvp_poll_room(code)


func pvp_join_room(code, guest_uid, guest_name):
	var url = _rtdb_url("pvp_rooms/%s" % code)
	var http = HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	var cb = func(result, rcode, _h, body_bytes):
		http.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or rcode < 200 or rcode >= 300:
			pvp_room_joined.emit(false, null)
			return
		var data = JSON.parse_string(body_bytes.get_string_from_utf8())
		if data == null or not data is Dictionary:
			pvp_room_joined.emit(false, null)
			return
		if data.get("status", "") != "waiting":
			pvp_room_joined.emit(false, null)
			return
		# 根据 color_choice 决定 host_color
		var cc = data.get("color_choice", "nigiri")
		var host_color = 0
		if cc == "black":
			host_color = 1
		elif cc == "white":
			host_color = 2
		else:
			# nigiri: host_color 留 0，由 go_board 交互猜先
			host_color = 0
		# 把完整房间数据传给 patch，RTDB PATCH 只返回被修改的字段
		_pvp_patch_join(code, guest_uid, guest_name, host_color, data)
	http.request_completed.connect(cb, CONNECT_ONE_SHOT)
	http.request(url)


func _pvp_patch_join(code, guest_uid, guest_name, host_color, room_data):
	var url = _rtdb_url("pvp_rooms/%s" % code)
	var now = Time.get_datetime_string_from_system(true)
	var patch_data = {
		"guest_uid": guest_uid,
		"guest_name": guest_name,
		"host_color": host_color,
		"status": "playing",
		"last_active": now,
	}
	var payload = JSON.stringify(patch_data)
	var headers = ["Content-Type: application/json"]
	var http = HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	var cb = func(result, rcode, _h, _body):
		http.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or rcode < 200 or rcode >= 300:
			pvp_room_joined.emit(false, null)
			return
		# 合并: GET 的完整数据 + PATCH 的修改字段
		for k in patch_data:
			room_data[k] = patch_data[k]
		pvp_room_joined.emit(true, room_data)
	http.request_completed.connect(cb, CONNECT_ONE_SHOT)
	http.request(url, headers, HTTPClient.METHOD_PATCH, payload)


func pvp_poll_room(code):
	var url = _rtdb_url("pvp_rooms/%s" % code)
	var http = HTTPRequest.new()
	http.timeout = 5.0
	add_child(http)
	var cb = func(result, rcode, _h, body_bytes):
		http.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or rcode < 200 or rcode >= 300:
			pvp_room_polled.emit(null)
			return
		var data = JSON.parse_string(body_bytes.get_string_from_utf8())
		if data == null or not data is Dictionary:
			pvp_room_polled.emit(null)
			return
		pvp_room_polled.emit(data)
	http.request_completed.connect(cb, CONNECT_ONE_SHOT)
	http.request(url)


func pvp_upload_move(code, moves_str, move_count, current_player, time_ms, byo, seq, is_host):
	var url = _rtdb_url("pvp_rooms/%s" % code)
	var now = Time.get_datetime_string_from_system(true)
	var time_field = "host_time_ms" if is_host else "guest_time_ms"
	var byo_field = "host_byo_periods" if is_host else "guest_byo_periods"
	var patch_data = {
		"moves": moves_str,
		"move_count": move_count,
		"current_player": current_player,
		time_field: time_ms,
		byo_field: byo,
		"seq": seq,
		"last_active": now,
	}
	var payload = JSON.stringify(patch_data)
	var headers = ["Content-Type: application/json"]
	var http = HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	var cb = func(result, rcode, _h, _body):
		http.queue_free()
		pvp_move_uploaded.emit(result == HTTPRequest.RESULT_SUCCESS and rcode >= 200 and rcode < 300)
	http.request_completed.connect(cb, CONNECT_ONE_SHOT)
	http.request(url, headers, HTTPClient.METHOD_PATCH, payload)


func pvp_end_game(code, winner, reason, score_result):
	var url = _rtdb_url("pvp_rooms/%s" % code)
	var now = Time.get_datetime_string_from_system(true)
	var patch_data = {
		"status": "finished",
		"winner": winner,
		"end_reason": reason,
		"score_result": score_result,
		"last_active": now,
	}
	var payload = JSON.stringify(patch_data)
	var headers = ["Content-Type: application/json"]
	var http = HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	var cb = func(result, rcode, _h, _body):
		http.queue_free()
	http.request_completed.connect(cb, CONNECT_ONE_SHOT)
	http.request(url, headers, HTTPClient.METHOD_PATCH, payload)


func pvp_heartbeat(code, is_host):
	var url = _rtdb_url("pvp_rooms/%s" % code)
	var now = Time.get_datetime_string_from_system(true)
	var patch_data = {"last_active": now}
	var payload = JSON.stringify(patch_data)
	var headers = ["Content-Type: application/json"]
	var http = HTTPRequest.new()
	http.timeout = 5.0
	add_child(http)
	var cb = func(_r, _c, _h, _b):
		http.queue_free()
	http.request_completed.connect(cb, CONNECT_ONE_SHOT)
	http.request(url, headers, HTTPClient.METHOD_PATCH, payload)


func pvp_cancel_room(code):
	pvp_end_game(code, 0, "", "")


func pvp_update_host_color(code, host_color):
	var url = _rtdb_url("pvp_rooms/%s" % code)
	var patch_data = {"host_color": host_color}
	var payload = JSON.stringify(patch_data)
	var headers = ["Content-Type: application/json"]
	var http = HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	var cb = func(_r, _c, _h, _b):
		http.queue_free()
	http.request_completed.connect(cb, CONNECT_ONE_SHOT)
	http.request(url, headers, HTTPClient.METHOD_PATCH, payload)


# ============================================================
# 玩家资料 / 好友 / 聊天 API
# ============================================================

func upload_profile(uid, pname, power):
	if FirebaseConfig.PROJECT_ID == "" or FirebaseConfig.API_KEY == "":
		return
	var url = "%s/players/%s?key=%s" % [FirebaseConfig.BASE_URL, uid, FirebaseConfig.API_KEY]
	var now = Time.get_datetime_string_from_system(true)
	var fields = {
		"player_uid": {"stringValue": uid},
		"player_name": {"stringValue": pname},
		"soul_power": {"integerValue": str(power)},
		"last_active": {"stringValue": now},
		"updated_at": {"stringValue": now},
	}
	var mask = "updateMask.fieldPaths=player_uid&updateMask.fieldPaths=player_name&updateMask.fieldPaths=soul_power&updateMask.fieldPaths=last_active&updateMask.fieldPaths=updated_at"
	var full_url = url + "&" + mask
	var payload = JSON.stringify({"fields": fields})
	var headers = ["Content-Type: application/json"]
	var http = HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	var cb = func(result, rcode, _h, _body):
		http.queue_free()
		profile_updated.emit(result == HTTPRequest.RESULT_SUCCESS and rcode >= 200 and rcode < 300)
	http.request_completed.connect(cb, CONNECT_ONE_SHOT)
	http.request(full_url, headers, HTTPClient.METHOD_PATCH, payload)


func fetch_profile(uid):
	if FirebaseConfig.PROJECT_ID == "" or FirebaseConfig.API_KEY == "":
		profile_loaded.emit(null)
		return
	var url = "%s/players/%s?key=%s" % [FirebaseConfig.BASE_URL, uid, FirebaseConfig.API_KEY]
	var http = HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	var cb = func(result, rcode, _h, body_bytes):
		http.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or rcode < 200 or rcode >= 300:
			profile_loaded.emit(null)
			return
		var json = JSON.parse_string(body_bytes.get_string_from_utf8())
		if json == null or not json.has("fields"):
			profile_loaded.emit(null)
			return
		var data = _parse_firestore_doc(json)
		profile_loaded.emit(data)
	http.request_completed.connect(cb, CONNECT_ONE_SHOT)
	http.request(url)


func send_friend_request(my_uid, target_uid):
	if FirebaseConfig.PROJECT_ID == "" or FirebaseConfig.API_KEY == "":
		friend_request_sent.emit(false, "未连接网络")
		return
	if my_uid == target_uid:
		friend_request_sent.emit(false, "不能添加自己")
		return
	# Step 1: GET target doc
	var url = "%s/players/%s?key=%s" % [FirebaseConfig.BASE_URL, target_uid, FirebaseConfig.API_KEY]
	var http = HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	var cb = func(result, rcode, _h, body_bytes):
		http.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or rcode < 200 or rcode >= 300:
			if rcode == 404:
				friend_request_sent.emit(false, "玩家不存在")
			else:
				friend_request_sent.emit(false, "网络错误")
			return
		var json = JSON.parse_string(body_bytes.get_string_from_utf8())
		if json == null or not json.has("fields"):
			friend_request_sent.emit(false, "玩家不存在")
			return
		var data = _parse_firestore_doc(json)
		# Check if already friends
		var friends = data.get("friends", [])
		if my_uid in friends:
			friend_request_sent.emit(false, "已经是好友了")
			return
		# Check if already requested
		var reqs = data.get("friend_requests", [])
		if my_uid in reqs:
			friend_request_sent.emit(false, "已发送过申请")
			return
		# Step 2: PATCH append to friend_requests
		reqs.append(my_uid)
		_patch_friend_requests(target_uid, reqs)
	http.request_completed.connect(cb, CONNECT_ONE_SHOT)
	http.request(url)


func _patch_friend_requests(uid, reqs_array):
	var url = "%s/players/%s?key=%s&updateMask.fieldPaths=friend_requests" % [
		FirebaseConfig.BASE_URL, uid, FirebaseConfig.API_KEY
	]
	var values = []
	for r in reqs_array:
		values.append({"stringValue": r})
	var fields = {}
	if values.size() > 0:
		fields["friend_requests"] = {"arrayValue": {"values": values}}
	else:
		fields["friend_requests"] = {"arrayValue": {}}
	var payload = JSON.stringify({"fields": fields})
	var headers = ["Content-Type: application/json"]
	var http = HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	var cb = func(result, rcode, _h, _body):
		http.queue_free()
		if result == HTTPRequest.RESULT_SUCCESS and rcode >= 200 and rcode < 300:
			friend_request_sent.emit(true, "申请已发送")
		else:
			friend_request_sent.emit(false, "发送失败")
	http.request_completed.connect(cb, CONNECT_ONE_SHOT)
	http.request(url, headers, HTTPClient.METHOD_PATCH, payload)


func respond_friend_request(my_uid, from_uid, accept):
	if FirebaseConfig.PROJECT_ID == "" or FirebaseConfig.API_KEY == "":
		friend_request_responded.emit(false)
		return
	# Step 1: GET my doc
	var my_url = "%s/players/%s?key=%s" % [FirebaseConfig.BASE_URL, my_uid, FirebaseConfig.API_KEY]
	var http = HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	var cb = func(result, rcode, _h, body_bytes):
		http.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or rcode < 200 or rcode >= 300:
			friend_request_responded.emit(false)
			return
		var json = JSON.parse_string(body_bytes.get_string_from_utf8())
		if json == null or not json.has("fields"):
			friend_request_responded.emit(false)
			return
		var my_data = _parse_firestore_doc(json)
		var my_reqs = my_data.get("friend_requests", [])
		var my_friends = my_data.get("friends", [])
		# Remove from_uid from requests
		var new_reqs = []
		for r in my_reqs:
			if r != from_uid:
				new_reqs.append(r)
		if accept:
			if from_uid not in my_friends:
				my_friends.append(from_uid)
			_respond_step2_patch_my(my_uid, my_friends, new_reqs, from_uid)
		else:
			# Just remove from requests
			_patch_fields_friends_reqs(my_uid, null, new_reqs, true)
	http.request_completed.connect(cb, CONNECT_ONE_SHOT)
	http.request(my_url)


func _respond_step2_patch_my(my_uid, my_friends, my_reqs, from_uid):
	# PATCH my doc: friends + friend_requests
	_patch_fields_friends_reqs(my_uid, my_friends, my_reqs, false)
	# Step 3: GET from_uid doc to add me to their friends
	var from_url = "%s/players/%s?key=%s" % [FirebaseConfig.BASE_URL, from_uid, FirebaseConfig.API_KEY]
	var http = HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	var cb = func(result, rcode, _h, body_bytes):
		http.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or rcode < 200 or rcode >= 300:
			friend_request_responded.emit(true)  # My side done at least
			return
		var json = JSON.parse_string(body_bytes.get_string_from_utf8())
		if json == null or not json.has("fields"):
			friend_request_responded.emit(true)
			return
		var from_data = _parse_firestore_doc(json)
		var from_friends = from_data.get("friends", [])
		if my_uid not in from_friends:
			from_friends.append(my_uid)
		_patch_fields_friends_reqs(from_uid, from_friends, null, true)
	http.request_completed.connect(cb, CONNECT_ONE_SHOT)
	http.request(from_url)


func _patch_fields_friends_reqs(uid, friends_arr, reqs_arr, emit_done):
	var mask_parts = []
	var fields = {}
	if friends_arr != null:
		mask_parts.append("updateMask.fieldPaths=friends")
		var vals = []
		for f in friends_arr:
			vals.append({"stringValue": f})
		if vals.size() > 0:
			fields["friends"] = {"arrayValue": {"values": vals}}
		else:
			fields["friends"] = {"arrayValue": {}}
	if reqs_arr != null:
		mask_parts.append("updateMask.fieldPaths=friend_requests")
		var vals = []
		for r in reqs_arr:
			vals.append({"stringValue": r})
		if vals.size() > 0:
			fields["friend_requests"] = {"arrayValue": {"values": vals}}
		else:
			fields["friend_requests"] = {"arrayValue": {}}
	var mask = "&".join(mask_parts)
	var url = "%s/players/%s?key=%s&%s" % [FirebaseConfig.BASE_URL, uid, FirebaseConfig.API_KEY, mask]
	var payload = JSON.stringify({"fields": fields})
	var headers = ["Content-Type: application/json"]
	var http = HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	var cb = func(result, rcode, _h, _body):
		http.queue_free()
		if emit_done:
			friend_request_responded.emit(result == HTTPRequest.RESULT_SUCCESS and rcode >= 200 and rcode < 300)
	http.request_completed.connect(cb, CONNECT_ONE_SHOT)
	http.request(url, headers, HTTPClient.METHOD_PATCH, payload)


func fetch_friends_profiles(uid_list):
	if uid_list.size() == 0:
		friends_list_loaded.emit([])
		return
	if FirebaseConfig.PROJECT_ID == "" or FirebaseConfig.API_KEY == "":
		friends_list_loaded.emit([])
		return
	var results = []
	var pending = [uid_list.size()]  # Use array to allow mutation in closure
	for uid in uid_list:
		var url = "%s/players/%s?key=%s" % [FirebaseConfig.BASE_URL, uid, FirebaseConfig.API_KEY]
		var http = HTTPRequest.new()
		http.timeout = 10.0
		add_child(http)
		var cb = func(result, rcode, _h, body_bytes):
			http.queue_free()
			if result == HTTPRequest.RESULT_SUCCESS and rcode >= 200 and rcode < 300:
				var json = JSON.parse_string(body_bytes.get_string_from_utf8())
				if json != null and json.has("fields"):
					results.append(_parse_firestore_doc(json))
			pending[0] -= 1
			if pending[0] <= 0:
				friends_list_loaded.emit(results)
		http.request_completed.connect(cb, CONNECT_ONE_SHOT)
		http.request(url)


func fetch_chat(chat_id):
	if FirebaseConfig.RTDB_URL == "":
		chat_loaded.emit(null)
		return
	var url = _rtdb_url("chats/%s" % chat_id)
	var http = HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	var cb = func(result, rcode, _h, body_bytes):
		http.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or rcode < 200 or rcode >= 300:
			chat_loaded.emit(null)
			return
		var data = JSON.parse_string(body_bytes.get_string_from_utf8())
		if data == null or not data is Dictionary:
			chat_loaded.emit({"messages": "[]", "msg_count": 0})
			return
		chat_loaded.emit(data)
	http.request_completed.connect(cb, CONNECT_ONE_SHOT)
	http.request(url)


func send_chat_message(chat_id, messages_json, new_count):
	if FirebaseConfig.RTDB_URL == "":
		chat_sent.emit(false)
		return
	var url = _rtdb_url("chats/%s" % chat_id)
	var now = Time.get_datetime_string_from_system(true)
	var patch_data = {
		"messages": messages_json,
		"msg_count": new_count,
		"updated_at": now,
	}
	var payload = JSON.stringify(patch_data)
	var headers = ["Content-Type: application/json"]
	var http = HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	var cb = func(result, rcode, _h, _body):
		http.queue_free()
		chat_sent.emit(result == HTTPRequest.RESULT_SUCCESS and rcode >= 200 and rcode < 300)
	http.request_completed.connect(cb, CONNECT_ONE_SHOT)
	http.request(url, headers, HTTPClient.METHOD_PATCH, payload)
