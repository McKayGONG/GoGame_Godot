# scenes/ui/friend_panel.gd
# 好友+聊天面板，独立 CanvasLayer 弹窗
extends CanvasLayer

const UITheme = preload("res://scripts/ui_theme.gd")

signal closed

var initial_tab = 0

var _font = null
var _overlay = null
var _content = null
var _tab = 0
var _tab_btns = []
var _friend_status_label = null
var _chat_target_uid = ""
var _chat_messages = []
var _chat_listener = null
var _chat_msg_count = 0
var _chat_scroll = null


func _ready():
	layer = 20
	_font = ThemeDB.fallback_font
	_build_ui()


func _build_ui():
	_overlay = ColorRect.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.color = UITheme.BG_XUAN
	add_child(_overlay)

	# Close X button
	var close_btn = UITheme.make_close_button(_close)
	close_btn.position = Vector2(1230, 10)
	_overlay.add_child(close_btn)

	var center = VBoxContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_left = 30
	center.offset_top = 10
	center.offset_right = -60
	center.offset_bottom = -10
	center.add_theme_constant_override("separation", 6)
	_overlay.add_child(center)

	# Tab buttons
	var tab_row = HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 16)
	center.add_child(tab_row)

	var tab_labels = ["好友", "消息"]
	for i in range(2):
		var tb = Button.new()
		tb.text = tab_labels[i]
		tb.add_theme_font_override("font", _font)
		tb.add_theme_font_size_override("font_size", 16)
		var ts = StyleBoxFlat.new()
		ts.bg_color = Color(0, 0, 0, 0)
		ts.set_content_margin_all(0)
		tb.add_theme_stylebox_override("normal", ts)
		tb.add_theme_stylebox_override("hover", ts)
		tb.add_theme_stylebox_override("pressed", ts)
		tb.custom_minimum_size = Vector2(60, 30)
		var idx = i
		tb.pressed.connect(func(): _switch_tab(idx))
		tab_row.add_child(tb)
		_tab_btns.append(tb)

	# Content area
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.add_child(scroll)

	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 6)
	scroll.add_child(_content)

	_switch_tab(initial_tab)


func _switch_tab(idx):
	_tab = idx
	_stop_chat_polling()
	_chat_target_uid = ""
	_update_tab_style()
	if _content:
		for c in _content.get_children():
			c.queue_free()
	match idx:
		0: _build_friends_tab()
		1: _build_messages_tab()


func _update_tab_style():
	for i in range(_tab_btns.size()):
		var tb = _tab_btns[i]
		if not is_instance_valid(tb):
			continue
		if i == _tab:
			tb.add_theme_color_override("font_color", UITheme.CLR_MODE)
			tb.add_theme_color_override("font_hover_color", UITheme.CLR_MODE)
		else:
			tb.remove_theme_color_override("font_color")
			tb.remove_theme_color_override("font_hover_color")


func _build_friends_tab():
	var f = _font
	var has_firebase = FirebaseClient != null and GameManager.player_uid != ""

	# 标题
	var title = Label.new()
	title.text = "好友"
	title.add_theme_font_override("font", f)
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	_content.add_child(title)

	if not has_firebase:
		_add_info_line("未连接网络，好友功能不可用")
		return

	# 状态标签
	_friend_status_label = Label.new()
	_friend_status_label.text = ""
	_friend_status_label.add_theme_font_override("font", f)
	_friend_status_label.add_theme_font_size_override("font_size", 13)
	_friend_status_label.add_theme_color_override("font_color", UITheme.CLR_VICTORY)
	_content.add_child(_friend_status_label)

	_content.add_child(HSeparator.new())

	# 好友申请区
	var req_title = Label.new()
	req_title.text = "好友申请 (%d)" % GameManager.friend_requests.size()
	req_title.add_theme_font_override("font", f)
	req_title.add_theme_font_size_override("font_size", 16)
	req_title.add_theme_color_override("font_color", UITheme.TEXT_TITLE)
	_content.add_child(req_title)

	if GameManager.friend_requests.size() > 0:
		for req_uid in GameManager.friend_requests:
			var row = HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			var name_l = Label.new()
			var cached = GameManager.friends_cache.get(req_uid, null)
			name_l.text = cached["name"] if cached else req_uid
			name_l.add_theme_font_override("font", f)
			name_l.add_theme_font_size_override("font_size", 14)
			name_l.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
			name_l.custom_minimum_size = Vector2(200, 0)
			row.add_child(name_l)

			var accept_btn = Button.new()
			accept_btn.text = "接受"
			accept_btn.add_theme_font_override("font", f)
			accept_btn.add_theme_font_size_override("font_size", 13)
			accept_btn.custom_minimum_size = Vector2(60, 26)
			var uid_a = req_uid
			accept_btn.pressed.connect(func():
				_on_respond_friend(uid_a, true)
			)
			row.add_child(accept_btn)

			var reject_btn = Button.new()
			reject_btn.text = "拒绝"
			reject_btn.add_theme_font_override("font", f)
			reject_btn.add_theme_font_size_override("font_size", 13)
			reject_btn.custom_minimum_size = Vector2(60, 26)
			var uid_r = req_uid
			reject_btn.pressed.connect(func():
				_on_respond_friend(uid_r, false)
			)
			row.add_child(reject_btn)
			_content.add_child(row)
	else:
		_add_info_line("暂无好友申请")

	_content.add_child(HSeparator.new())

	# 添加好友区
	var add_title = Label.new()
	add_title.text = "添加好友"
	add_title.add_theme_font_override("font", f)
	add_title.add_theme_font_size_override("font_size", 16)
	add_title.add_theme_color_override("font_color", UITheme.TEXT_TITLE)
	_content.add_child(add_title)

	var add_row = HBoxContainer.new()
	add_row.add_theme_constant_override("separation", 8)
	var uid_input = LineEdit.new()
	uid_input.placeholder_text = "输入好友码 (UID)"
	uid_input.custom_minimum_size = Vector2(250, 30)
	uid_input.add_theme_font_override("font", f)
	uid_input.add_theme_font_size_override("font_size", 14)
	add_row.add_child(uid_input)

	var send_btn = Button.new()
	send_btn.text = "发送申请"
	send_btn.add_theme_font_override("font", f)
	send_btn.add_theme_font_size_override("font_size", 13)
	send_btn.custom_minimum_size = Vector2(90, 30)
	send_btn.pressed.connect(func():
		var target = uid_input.text.strip_edges()
		if target == "":
			return
		FirebaseClient.send_friend_request(GameManager.player_uid, target)
		send_btn.disabled = true
		send_btn.text = "发送中..."
	)
	add_row.add_child(send_btn)
	_content.add_child(add_row)

	# 连接信号(一次性)
	if not FirebaseClient.friend_request_sent.is_connected(_on_friend_request_sent):
		FirebaseClient.friend_request_sent.connect(_on_friend_request_sent)
	if not FirebaseClient.friend_request_responded.is_connected(_on_friend_responded):
		FirebaseClient.friend_request_responded.connect(_on_friend_responded)

	_content.add_child(HSeparator.new())

	# 好友列表
	var list_title = Label.new()
	list_title.text = "好友列表 (%d)" % GameManager.friends_list.size()
	list_title.add_theme_font_override("font", f)
	list_title.add_theme_font_size_override("font_size", 16)
	list_title.add_theme_color_override("font_color", UITheme.TEXT_TITLE)
	_content.add_child(list_title)

	if GameManager.friends_list.size() > 0:
		for fuid in GameManager.friends_list:
			var row = HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)

			# 在线状态圆点
			var dot = Label.new()
			var cached = GameManager.friends_cache.get(fuid, null)
			var is_online = false
			if cached and cached.has("last_active"):
				is_online = _is_recently_active(cached["last_active"])
			dot.text = "\u25cf"  # ●
			dot.add_theme_font_override("font", f)
			dot.add_theme_font_size_override("font_size", 14)
			dot.add_theme_color_override("font_color", UITheme.CLR_VICTORY if is_online else UITheme.TEXT_HINT)
			row.add_child(dot)

			var name_l = Label.new()
			name_l.text = cached["name"] if cached and cached.has("name") else fuid
			name_l.add_theme_font_override("font", f)
			name_l.add_theme_font_size_override("font_size", 14)
			name_l.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
			name_l.custom_minimum_size = Vector2(180, 0)
			row.add_child(name_l)

			var power_l = Label.new()
			power_l.text = "战力:%d" % cached.get("soul_power", 0) if cached else ""
			power_l.add_theme_font_override("font", f)
			power_l.add_theme_font_size_override("font_size", 12)
			power_l.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
			power_l.custom_minimum_size = Vector2(80, 0)
			row.add_child(power_l)

			var chat_btn = Button.new()
			chat_btn.text = "聊天"
			chat_btn.add_theme_font_override("font", f)
			chat_btn.add_theme_font_size_override("font_size", 13)
			chat_btn.custom_minimum_size = Vector2(60, 26)
			var uid_c = fuid
			chat_btn.pressed.connect(func():
				_open_chat_with(uid_c)
			)
			row.add_child(chat_btn)
			_content.add_child(row)
	else:
		_add_info_line("还没有好友，通过好友码添加吧")

	# 刷新好友资料
	if GameManager.friends_list.size() > 0:
		FirebaseClient.fetch_friends_profiles(GameManager.friends_list)
		if not FirebaseClient.friends_list_loaded.is_connected(_on_friends_profiles_loaded):
			FirebaseClient.friends_list_loaded.connect(_on_friends_profiles_loaded)

	# 刷新自己的申请
	FirebaseClient.fetch_profile(GameManager.player_uid)
	if not FirebaseClient.profile_loaded.is_connected(_on_my_profile_loaded):
		FirebaseClient.profile_loaded.connect(_on_my_profile_loaded)



func _on_friend_request_sent(success, msg):
	if _friend_status_label and is_instance_valid(_friend_status_label):
		_friend_status_label.text = msg
		_friend_status_label.add_theme_color_override("font_color",
			UITheme.CLR_VICTORY if success else UITheme.CLR_DEFEAT)



func _on_friend_responded(success):
	if success and _tab == 0:
		# 刷新好友tab
		_switch_tab(0)
	GameManager.save_progress()


func _on_respond_friend(from_uid, accept):
	FirebaseClient.respond_friend_request(GameManager.player_uid, from_uid, accept)
	if accept:
		if from_uid not in GameManager.friends_list:
			GameManager.friends_list.append(from_uid)
	var new_reqs = []
	for r in GameManager.friend_requests:
		if r != from_uid:
			new_reqs.append(r)
	GameManager.friend_requests = new_reqs
	GameManager.save_progress()
	if _tab == 0:
		_switch_tab(0)


func _on_my_profile_loaded(data):
	if data == null:
		return
	var changed = false
	var server_reqs = data.get("friend_requests", [])
	if str(server_reqs) != str(GameManager.friend_requests):
		GameManager.friend_requests = server_reqs
		changed = true
	var server_friends = data.get("friends", [])
	if str(server_friends) != str(GameManager.friends_list):
		GameManager.friends_list = server_friends
		changed = true
	if changed:
		GameManager.save_progress()
		if _tab == 0 and _content and is_instance_valid(_content):
			_switch_tab(0)


func _on_friends_profiles_loaded(profiles):
	for p in profiles:
		var uid = p.get("player_uid", "")
		if uid != "":
			GameManager.friends_cache[uid] = {
				"name": p.get("player_name", uid),
				"soul_power": p.get("soul_power", 0),
				"last_active": p.get("last_active", ""),
			}
	# 如果好友申请的UID也在结果中，更新cache
	if _tab == 0 and _content and is_instance_valid(_content):
		_switch_tab(0)


func _is_recently_active(ts_str):
	if ts_str == "":
		return false
	var now = Time.get_datetime_string_from_system(true)
	# Simple comparison: if both ISO strings, check last 5 minutes
	# Parse timestamps
	var now_unix = Time.get_unix_time_from_system()
	var ts_dict = Time.get_datetime_dict_from_datetime_string(ts_str, false)
	if ts_dict.has("year"):
		var ts_unix = Time.get_unix_time_from_datetime_dict(ts_dict)
		return (now_unix - ts_unix) < 300  # 5 minutes
	return false


func _build_messages_tab():
	var f = _font
	var has_firebase = FirebaseClient != null and GameManager.player_uid != ""

	if _chat_target_uid != "":
		_build_chat_view()
		return

	# 消息列表
	var title = Label.new()
	title.text = "消息"
	title.add_theme_font_override("font", f)
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	_content.add_child(title)

	if not has_firebase:
		_add_info_line("未连接网络，消息功能不可用")
		return

	if GameManager.friends_list.size() == 0:
		_add_info_line("还没有好友，添加好友后可以开始聊天")
		return

	for fuid in GameManager.friends_list:
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)

		var cached = GameManager.friends_cache.get(fuid, null)
		var name_l = Label.new()
		name_l.text = cached["name"] if cached and cached.has("name") else fuid
		name_l.add_theme_font_override("font", f)
		name_l.add_theme_font_size_override("font_size", 14)
		name_l.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
		name_l.custom_minimum_size = Vector2(200, 0)
		row.add_child(name_l)

		var msg_btn = Button.new()
		msg_btn.text = "发消息"
		msg_btn.add_theme_font_override("font", f)
		msg_btn.add_theme_font_size_override("font_size", 13)
		msg_btn.custom_minimum_size = Vector2(80, 28)
		var uid_m = fuid
		msg_btn.pressed.connect(func():
			_open_chat_with(uid_m)
		)
		row.add_child(msg_btn)
		_content.add_child(row)


func _open_chat_with(target_uid):
	_tab = 1
	_update_tab_style()
	_chat_target_uid = target_uid
	_chat_messages = []
	_chat_msg_count = 0
	# Clear and rebuild as chat view
	if _content:
		for c in _content.get_children():
			c.queue_free()
	_build_chat_view()
	# Start polling
	_start_chat_polling()
	# Initial fetch
	var chat_id = _get_chat_id(target_uid)
	if not FirebaseClient.chat_loaded.is_connected(_on_initial_chat_loaded):
		FirebaseClient.chat_loaded.connect(_on_initial_chat_loaded)
	FirebaseClient.fetch_chat(chat_id)


func _on_initial_chat_loaded(data):
	if FirebaseClient.chat_loaded.is_connected(_on_initial_chat_loaded):
		FirebaseClient.chat_loaded.disconnect(_on_initial_chat_loaded)
	if data == null:
		return
	_on_chat_data_received(data)


func _get_chat_id(other_uid):
	var a = GameManager.player_uid
	var b = other_uid
	if a < b:
		return "%s_%s" % [a, b]
	else:
		return "%s_%s" % [b, a]


func _build_chat_view():
	var f = _font
	var cached = GameManager.friends_cache.get(_chat_target_uid, null)
	var partner_name = cached["name"] if cached and cached.has("name") else _chat_target_uid

	# 顶部: 返回 + 名字
	var top_row = HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	var back_btn = Button.new()
	back_btn.text = "\u2190 返回"
	back_btn.add_theme_font_override("font", f)
	back_btn.add_theme_font_size_override("font_size", 13)
	back_btn.custom_minimum_size = Vector2(70, 28)
	back_btn.pressed.connect(func():
		_stop_chat_polling()
		_chat_target_uid = ""
		_switch_tab(1)
	)
	top_row.add_child(back_btn)
	var name_l = Label.new()
	name_l.text = partner_name
	name_l.add_theme_font_override("font", f)
	name_l.add_theme_font_size_override("font_size", 18)
	name_l.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	top_row.add_child(name_l)
	_content.add_child(top_row)

	# 消息区域
	_chat_scroll = ScrollContainer.new()
	_chat_scroll.custom_minimum_size = Vector2(1100, 480)
	_chat_scroll.size = Vector2(1100, 480)
	_chat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_content.add_child(_chat_scroll)

	var msg_box = VBoxContainer.new()
	msg_box.custom_minimum_size = Vector2(1080, 0)
	msg_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	msg_box.add_theme_constant_override("separation", 6)
	_chat_scroll.add_child(msg_box)

	# 渲染消息
	_render_chat_messages(msg_box)

	# 底部输入
	var input_row = HBoxContainer.new()
	input_row.add_theme_constant_override("separation", 8)
	var msg_input = LineEdit.new()
	msg_input.placeholder_text = "输入消息..."
	msg_input.custom_minimum_size = Vector2(950, 34)
	msg_input.add_theme_font_override("font", f)
	msg_input.add_theme_font_size_override("font_size", 14)
	msg_input.name = "ChatInput"
	input_row.add_child(msg_input)

	var send_btn = Button.new()
	send_btn.text = "发送"
	send_btn.add_theme_font_override("font", f)
	send_btn.add_theme_font_size_override("font_size", 14)
	send_btn.custom_minimum_size = Vector2(80, 34)
	send_btn.pressed.connect(func():
		_send_chat_message(msg_input)
	)
	input_row.add_child(send_btn)

	# Enter key send
	msg_input.text_submitted.connect(func(_text):
		_send_chat_message(msg_input)
	)
	_content.add_child(input_row)


func _render_chat_messages(container):
	var f = _font
	var my_uid = GameManager.player_uid
	for msg in _chat_messages:
		var is_mine = msg.get("from", "") == my_uid
		var bubble_row = HBoxContainer.new()
		bubble_row.custom_minimum_size = Vector2(1080, 0)

		if is_mine:
			# 右对齐: 左侧spacer
			var spacer = Control.new()
			spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bubble_row.add_child(spacer)

		var bubble = PanelContainer.new()
		var style = StyleBoxFlat.new()
		if is_mine:
			style.bg_color = Color(0.2, 0.4, 0.65, 0.2)
		else:
			style.bg_color = Color(0.5, 0.48, 0.45, 0.15)
		style.set_corner_radius_all(8)
		style.content_margin_left = 10
		style.content_margin_right = 10
		style.content_margin_top = 6
		style.content_margin_bottom = 6
		bubble.add_theme_stylebox_override("panel", style)
		bubble.custom_minimum_size = Vector2(100, 0)
		bubble.custom_maximum_size = Vector2(750, 0)

		var vbox = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 2)
		var text_l = Label.new()
		text_l.text = msg.get("text", "")
		text_l.add_theme_font_override("font", f)
		text_l.add_theme_font_size_override("font_size", 14)
		text_l.add_theme_color_override("font_color", UITheme.TEXT_DARK_INK)
		text_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(text_l)

		var time_l = Label.new()
		var ts = msg.get("ts", "")
		time_l.text = ts.substr(11, 5) if ts.length() >= 16 else ""
		time_l.add_theme_font_override("font", f)
		time_l.add_theme_font_size_override("font_size", 10)
		time_l.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
		time_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if is_mine else HORIZONTAL_ALIGNMENT_LEFT
		vbox.add_child(time_l)

		bubble.add_child(vbox)
		bubble_row.add_child(bubble)

		if not is_mine:
			var spacer2 = Control.new()
			spacer2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bubble_row.add_child(spacer2)

		container.add_child(bubble_row)


func _send_chat_message(input_node):
	if not is_instance_valid(input_node):
		return
	var text = input_node.text.strip_edges()
	if text == "":
		return
	input_node.text = ""

	var now = Time.get_datetime_string_from_system(true)
	var new_msg = {"from": GameManager.player_uid, "text": text, "ts": now}
	_chat_messages.append(new_msg)
	_chat_msg_count += 1

	# Re-render messages
	_refresh_chat_messages()

	# Upload
	var chat_id = _get_chat_id(_chat_target_uid)
	var json_str = JSON.stringify(_chat_messages)
	FirebaseClient.send_chat_message(chat_id, json_str, _chat_msg_count)


func _refresh_chat_messages():
	if _chat_scroll == null or not is_instance_valid(_chat_scroll):
		return
	var msg_box = _chat_scroll.get_child(0) if _chat_scroll.get_child_count() > 0 else null
	if msg_box == null:
		return
	for c in msg_box.get_children():
		c.queue_free()
	_render_chat_messages(msg_box)
	# Scroll to bottom
	await get_tree().process_frame
	if is_instance_valid(_chat_scroll):
		_chat_scroll.scroll_vertical = 999999


func _start_chat_polling():
	_stop_chat_polling()
	if _chat_target_uid == "":
		return
	var chat_id = _get_chat_id(_chat_target_uid)
	_chat_listener = FirebaseClient.rtdb_listen("chats/%s" % chat_id)
	_chat_listener.data_changed.connect(_on_chat_sse_data)


func _stop_chat_polling():
	if _chat_listener and is_instance_valid(_chat_listener):
		_chat_listener.stop()
	_chat_listener = null


func _on_chat_sse_data(full_data):
	if full_data == null:
		return
	_on_chat_data_received(full_data)


func _on_chat_data_received(data):
	if data == null:
		return
	var server_count = data.get("msg_count", 0)
	if server_count <= _chat_msg_count:
		return
	# New messages from server
	var msgs_str = data.get("messages", "[]")
	var parsed = JSON.parse_string(msgs_str)
	if parsed == null:
		return
	_chat_messages = parsed
	_chat_msg_count = server_count
	_refresh_chat_messages()


func _exit_tree():
	_stop_chat_polling()
	if FirebaseClient.chat_loaded.is_connected(_on_initial_chat_loaded):
		FirebaseClient.chat_loaded.disconnect(_on_initial_chat_loaded)


func _close():
	_stop_chat_polling()
	closed.emit()
	queue_free()


func _add_info_line(text):
	var l = Label.new()
	l.text = text
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
	_content.add_child(l)
