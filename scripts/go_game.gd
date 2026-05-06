extends RefCounted

## 围棋规则逻辑 — 支持 9/13/19 路棋盘，中国规则

var board_size = 9
var komi = 5.5

var board = []  # board[x][y], 0=空, 1=黑, 2=白
var current_player = 1  # 1=黑, 2=白
var captured = {1: 0, 2: 0}
var ko_point = Vector2i(-1, -1)  # (-1,-1) = 无
var prev_board = []
var consecutive_passes = 0
var game_over = false
var winner = 0  # 0=未定, 1=黑胜, 2=白胜
var last_move = Vector2i(-1, -1)
var move_count = 0

# 棋谱记录
var move_history = []  # [{"x": x, "y": y, "color": c}, ...]
var setup_black = []   # [[x,y], ...] 预置黑子
var setup_white = []   # [[x,y], ...] 预置白子


func _init():
	reset()


func reset(size = 0, k = 0.0):
	if size > 0:
		board_size = size
	if k > 0.0:
		komi = k
	elif board_size == 19:
		komi = 7.5
	else:
		komi = 5.5

	board = []
	for x in range(board_size):
		var row = []
		row.resize(board_size)
		row.fill(0)
		board.append(row)
	current_player = 1
	captured = {1: 0, 2: 0}
	ko_point = Vector2i(-1, -1)
	prev_board = []
	consecutive_passes = 0
	game_over = false
	winner = 0
	last_move = Vector2i(-1, -1)
	move_count = 0
	move_history = []
	setup_black = []
	setup_white = []


## 设置残局局面 (用于残局挑战)
## stones: [[x, y, color], ...] 1=黑, 2=白
func setup_position(stones):
	for s in stones:
		var x = s[0]
		var y = s[1]
		var color = s[2]
		if x >= 0 and x < board_size and y >= 0 and y < board_size:
			board[x][y] = color
			# 记录预置棋子（用于 SGF 导出）
			if color == 1:
				setup_black.append([x, y])
			else:
				setup_white.append([x, y])


func _get_neighbors(x, y):
	var result = []
	for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		var nx = x + d.x
		var ny = y + d.y
		if nx >= 0 and nx < board_size and ny >= 0 and ny < board_size:
			result.append(Vector2i(nx, ny))
	return result


func _find_group(x, y):
	var color = board[x][y]
	if color == 0:
		return []
	var group = []
	var visited = {}
	var stack = [Vector2i(x, y)]
	while stack.size() > 0:
		var pos = stack.pop_back()
		if visited.has(pos):
			continue
		if board[pos.x][pos.y] != color:
			continue
		visited[pos] = true
		group.append(pos)
		for nb in _get_neighbors(pos.x, pos.y):
			if not visited.has(nb) and board[nb.x][nb.y] == color:
				stack.append(nb)
	return group


func _count_liberties(group):
	var liberties = {}
	for pos in group:
		for nb in _get_neighbors(pos.x, pos.y):
			if board[nb.x][nb.y] == 0:
				liberties[nb] = true
	return liberties.size()


func _remove_group(group):
	for pos in group:
		board[pos.x][pos.y] = 0
	return group.size()


func _deep_copy_board():
	var copy = []
	for x in range(board_size):
		var row = []
		row.resize(board_size)
		for y in range(board_size):
			row[y] = board[x][y]
		copy.append(row)
	return copy


func _boards_equal(a, b):
	if a.size() == 0 or b.size() == 0:
		return false
	for x in range(board_size):
		for y in range(board_size):
			if a[x][y] != b[x][y]:
				return false
	return true


## 尝试落子。返回空字符串表示成功，否则返回错误信息。
func try_place_stone(x, y, color):
	if game_over:
		return "Game is over"
	if current_player != color:
		return "Not your turn"
	if x < 0 or x >= board_size or y < 0 or y >= board_size:
		return "Out of bounds"
	if board[x][y] != 0:
		return "Position occupied"
	if ko_point == Vector2i(x, y):
		return "Ko rule violation"

	var saved_board = _deep_copy_board()
	board[x][y] = color
	var opponent = 3 - color

	# 检查并吃掉对方无气的棋子
	var total_captured = 0
	for nb in _get_neighbors(x, y):
		if board[nb.x][nb.y] == opponent:
			var group = _find_group(nb.x, nb.y)
			if _count_liberties(group) == 0:
				total_captured += _remove_group(group)

	# 检查自杀
	var own_group = _find_group(x, y)
	if _count_liberties(own_group) == 0:
		board = saved_board
		return "Suicide move not allowed"

	captured[color] += total_captured

	# Ko 检测
	if total_captured == 1 and prev_board.size() > 0 and _boards_equal(board, prev_board):
		board = saved_board
		return "Ko rule violation"

	# 设置 ko_point
	if total_captured == 1:
		for nb in _get_neighbors(x, y):
			if saved_board[nb.x][nb.y] == opponent and board[nb.x][nb.y] == 0:
				ko_point = nb
				break
	else:
		ko_point = Vector2i(-1, -1)

	prev_board = saved_board
	last_move = Vector2i(x, y)
	consecutive_passes = 0
	current_player = opponent
	move_count += 1
	move_history.append({"x": x, "y": y, "color": color})
	return ""


## 批量回放着手 (用于当湖十局等古谱回放)
## moves: [[x, y, color], ...] 或 [[x, y, color], [-1, -1, color](pass)]
func replay_moves(moves):
	for m in moves:
		var x = m[0]
		var y = m[1]
		var color = m[2]
		if x == -1 and y == -1:
			pass_turn(color)
		else:
			try_place_stone(x, y, color)


## 虚手（Pass）
func pass_turn(color):
	if game_over:
		return "Game is over"
	if current_player != color:
		return "Not your turn"

	consecutive_passes += 1
	ko_point = Vector2i(-1, -1)
	last_move = Vector2i(-1, -1)
	current_player = 3 - color
	move_history.append({"x": -1, "y": -1, "color": color})

	if consecutive_passes >= 2:
		_end_game_by_score()

	return ""


## 认输
func resign(color):
	if game_over:
		return
	game_over = true
	winner = 3 - color


## 计分（中国规则）
func calculate_score():
	var visited = []
	for x in range(board_size):
		var row = []
		row.resize(board_size)
		row.fill(false)
		visited.append(row)

	var black_score = 0.0
	var white_score = 0.0

	# 计算棋盘上的子
	for x in range(board_size):
		for y in range(board_size):
			if board[x][y] == 1:
				black_score += 1.0
			elif board[x][y] == 2:
				white_score += 1.0

	# 计算空地归属
	for i in range(board_size):
		for j in range(board_size):
			if board[i][j] == 0 and not visited[i][j]:
				var region = []
				var border_colors = {}
				var stack = [Vector2i(i, j)]
				var region_visited = {}

				while stack.size() > 0:
					var pos = stack.pop_back()
					if region_visited.has(pos):
						continue
					region_visited[pos] = true

					if board[pos.x][pos.y] != 0:
						border_colors[board[pos.x][pos.y]] = true
						continue

					region.append(pos)
					visited[pos.x][pos.y] = true

					for nb in _get_neighbors(pos.x, pos.y):
						if not region_visited.has(nb):
							stack.append(nb)

				# 只被一种颜色包围的空地归该方
				if border_colors.size() == 1:
					if border_colors.has(1):
						black_score += region.size()
					elif border_colors.has(2):
						white_score += region.size()

	white_score += komi

	return {"black": black_score, "white": white_score}


func _end_game_by_score():
	game_over = true
	var scores = calculate_score()
	if scores["black"] > scores["white"]:
		winner = 1
	elif scores["white"] > scores["black"]:
		winner = 2
	else:
		winner = 0


## 导出 SGF 棋谱
func export_sgf(black_name, white_name, result_text):
	var sgf = "(;GM[1]FF[4]CA[UTF-8]SZ[%d]KM[%.1f]" % [board_size, komi]
	sgf += "PB[%s]PW[%s]" % [black_name, white_name]
	if result_text != "":
		sgf += "RE[%s]" % result_text
	var now = Time.get_datetime_dict_from_system()
	sgf += "DT[%04d-%02d-%02d]" % [now["year"], now["month"], now["day"]]
	sgf += "AP[GoRPG:1.0]"

	# 预置棋子
	if setup_black.size() > 0:
		sgf += "\n;AB"
		for s in setup_black:
			sgf += "[%s]" % _sgf_pos(s[0], s[1])
	if setup_white.size() > 0:
		if setup_black.size() == 0:
			sgf += "\n;"
		sgf += "AW"
		for s in setup_white:
			sgf += "[%s]" % _sgf_pos(s[0], s[1])

	# 着手
	for m in move_history:
		var c = "B" if m["color"] == 1 else "W"
		if m["x"] == -1:
			sgf += "\n;%s[]" % c
		else:
			sgf += "\n;%s[%s]" % [c, _sgf_pos(m["x"], m["y"])]

	sgf += ")\n"
	return sgf


func _sgf_pos(row, col):
	var a = "a".unicode_at(0)
	return String.chr(a + col) + String.chr(a + row)
