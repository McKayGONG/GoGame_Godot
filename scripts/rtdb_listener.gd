extends Node

## Firebase Realtime Database SSE Listener
## 使用 HTTPClient 长连接接收实时推送事件

signal data_changed(full_data)
signal connection_error()

var _client = null
var _host = ""
var _path = ""
var _state = "disconnected"  # disconnected | connecting | requesting | streaming
var _buffer = ""
var _cached_data = {}
var _reconnect_timer = 0.0
var _reconnect_delay = 2.0


func setup(host, path):
	_host = host
	_path = "/%s.json" % path
	_do_connect()


func _do_connect():
	_buffer = ""
	_client = HTTPClient.new()
	var err = _client.connect_to_host(_host, 443, TLSOptions.client())
	if err != OK:
		push_warning("[RtdbListener] connect_to_host failed: %d" % err)
		_state = "disconnected"
		connection_error.emit()
		return
	_state = "connecting"


func _process(delta):
	if _state == "disconnected":
		_reconnect_timer += delta
		if _reconnect_timer >= _reconnect_delay:
			_reconnect_timer = 0.0
			_do_connect()
		return

	if _client == null:
		return

	_client.poll()
	var status = _client.get_status()

	match _state:
		"connecting":
			if status == HTTPClient.STATUS_CONNECTED:
				var headers = [
					"Accept: text/event-stream",
					"Cache-Control: no-cache",
				]
				var err = _client.request(HTTPClient.METHOD_GET, _path, headers)
				if err != OK:
					push_warning("[RtdbListener] request failed: %d" % err)
					_go_disconnected()
					return
				_state = "requesting"
			elif status == HTTPClient.STATUS_CONNECTION_ERROR or status == HTTPClient.STATUS_CANT_CONNECT:
				push_warning("[RtdbListener] connection failed")
				_go_disconnected()

		"requesting":
			if _client.has_response():
				var resp_code = _client.get_response_code()
				if resp_code >= 200 and resp_code < 300:
					_state = "streaming"
				else:
					push_warning("[RtdbListener] HTTP %d" % resp_code)
					_go_disconnected()
			elif status == HTTPClient.STATUS_CONNECTION_ERROR:
				_go_disconnected()

		"streaming":
			if status == HTTPClient.STATUS_BODY:
				var chunk = _client.read_response_body_chunk()
				if chunk.size() > 0:
					_buffer += chunk.get_string_from_utf8()
					_parse_events()
			elif status == HTTPClient.STATUS_CONNECTION_ERROR or status == HTTPClient.STATUS_DISCONNECTED:
				push_warning("[RtdbListener] stream disconnected, will reconnect")
				_go_disconnected()


func _go_disconnected():
	if _client:
		_client.close()
	_client = null
	_state = "disconnected"
	_reconnect_timer = 0.0
	connection_error.emit()


func _parse_events():
	while true:
		var idx = _buffer.find("\n\n")
		if idx < 0:
			break
		var block = _buffer.substr(0, idx)
		_buffer = _buffer.substr(idx + 2)

		var ev_type = ""
		var ev_data = ""
		for line in block.split("\n"):
			if line.begins_with("event: ") or line.begins_with("event:"):
				ev_type = line.substr(line.find(":") + 1).strip_edges()
			elif line.begins_with("data: ") or line.begins_with("data:"):
				ev_data = line.substr(line.find(":") + 1).strip_edges()

		if ev_type == "keep-alive" or ev_data == "" or ev_data == "null":
			continue

		var json = JSON.parse_string(ev_data)
		if json == null or not json is Dictionary:
			continue

		var path = json.get("path", "/")
		var data = json.get("data")

		if ev_type == "put":
			if path == "/":
				# Full replacement
				if data is Dictionary:
					_cached_data = data
				elif data == null:
					_cached_data = {}
			else:
				# Sub-path put
				var key = path.trim_prefix("/")
				if data == null:
					_cached_data.erase(key)
				else:
					_cached_data[key] = data

		elif ev_type == "patch":
			if data is Dictionary:
				if path == "/":
					for k in data:
						_cached_data[k] = data[k]
				else:
					var key = path.trim_prefix("/")
					if _cached_data.has(key) and _cached_data[key] is Dictionary and data is Dictionary:
						for k in data:
							_cached_data[key][k] = data[k]
					else:
						_cached_data[key] = data

		data_changed.emit(_normalize(_cached_data.duplicate()))


func _normalize(val):
	if val is float and val == int(val):
		return int(val)
	if val is Dictionary:
		for k in val:
			val[k] = _normalize(val[k])
	elif val is Array:
		for i in range(val.size()):
			val[i] = _normalize(val[i])
	return val


func stop():
	_state = "disconnected"
	if _client:
		_client.close()
	_client = null
	queue_free()
