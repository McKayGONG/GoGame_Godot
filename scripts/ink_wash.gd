extends RefCounted

## 水墨画绘图工具库 — 静态方法
## 所有方法接受 node (CanvasItem) 参数，调用 node.draw_* 绘制


# ============================================================
# 色彩常量
# ============================================================
const INK_DARK = Color(0.12, 0.1, 0.06)
const INK_MID = Color(0.3, 0.26, 0.18)
const INK_LIGHT = Color(0.5, 0.46, 0.38)
const INK_FAINT = Color(0.65, 0.6, 0.52)
const BLUE_INK = Color(0.3, 0.4, 0.5)       # 花青
const OCHRE = Color(0.55, 0.4, 0.18)         # 赭石
const SEAL_RED = Color(0.7, 0.15, 0.1)       # 印泥红
const GOLD_DIM = Color(0.6, 0.45, 0.1)
const SNOW_WHITE = Color(0.95, 0.96, 0.94)


# ============================================================
# 远山 — 多层不规则三角轮廓
# ============================================================
static func draw_mountains(node, x, y, w, layers, alpha):
	# layers=层数(1~5), 越远越淡
	# y=山脚y, 山向上生长
	for i in range(layers):
		var t = float(i) / max(layers, 1)
		var layer_alpha = alpha * (0.3 + t * 0.7)  # 近山更浓
		var layer_h = (40 + i * 25) * (1.0 - t * 0.3)
		var layer_w = w * (0.5 + t * 0.5)
		var ox = x + (w - layer_w) * 0.5 + (i % 2) * 20 - 10
		var base_y = y - i * 8

		# 生成不规则山脊线
		var pts = PackedVector2Array()
		pts.append(Vector2(ox, base_y))
		var n_peaks = 3 + i
		for j in range(n_peaks + 1):
			var px = ox + layer_w * float(j) / n_peaks
			var peak_h = layer_h * (0.5 + 0.5 * sin(float(j) * 2.3 + i * 1.7))
			if j == 0 or j == n_peaks:
				peak_h *= 0.3
			pts.append(Vector2(px, base_y - peak_h))
		pts.append(Vector2(ox + layer_w, base_y))

		var c = Color(INK_MID.r, INK_MID.g, INK_MID.b, layer_alpha * 0.4)
		node.draw_colored_polygon(pts, c)
		# 山脊墨线
		var ridge = PackedVector2Array()
		for k in range(1, pts.size() - 1):
			ridge.append(pts[k])
		var line_c = Color(INK_MID.r, INK_MID.g, INK_MID.b, layer_alpha * 0.7)
		if ridge.size() >= 2:
			node.draw_polyline(ridge, line_c, 1.2 + t * 0.8)


# ============================================================
# 松树
# ============================================================
static func draw_pine_tree(node, x, y, h, flip):
	var dir = -1.0 if flip else 1.0
	var trunk_color = Color(INK_MID.r, INK_MID.g, INK_MID.b, 0.5)
	# 树干(略弯)
	var trunk_top = Vector2(x + dir * 3, y - h)
	node.draw_line(Vector2(x, y), trunk_top, trunk_color, 2.5)

	# 树冠: 3个重叠的椭圆/团
	var crown_c = Color(0.2, 0.28, 0.15, 0.25)
	var crown_outline = Color(0.15, 0.22, 0.1, 0.4)
	for i in range(3):
		var cy = y - h * (0.5 + i * 0.2)
		var cx = x + dir * (5 + i * 3)
		var rw = h * 0.25 - i * 2
		var rh = h * 0.15
		# 画椭圆(用多边形近似)
		var pts = PackedVector2Array()
		for a in range(16):
			var angle = TAU * float(a) / 16
			pts.append(Vector2(cx + cos(angle) * rw, cy + sin(angle) * rh))
		node.draw_colored_polygon(pts, crown_c)
		pts.append(pts[0])
		node.draw_polyline(pts, crown_outline, 1.0)


# ============================================================
# 竹子
# ============================================================
static func draw_bamboo(node, x, y, h, leaves):
	var stalk_c = Color(0.25, 0.35, 0.2, 0.35)
	var leaf_c = Color(0.2, 0.3, 0.15, 0.3)
	# 竹竿
	node.draw_line(Vector2(x, y), Vector2(x + 2, y - h), stalk_c, 2.0)
	# 节
	var n_joints = int(h / 30)
	for i in range(1, n_joints + 1):
		var jy = y - i * 30
		node.draw_line(Vector2(x - 3, jy), Vector2(x + 5, jy), stalk_c, 1.5)
	# 叶片
	for i in range(leaves):
		var ly = y - h * 0.4 - i * 18
		var ldir = 1.0 if i % 2 == 0 else -1.0
		var leaf_pts = PackedVector2Array([
			Vector2(x + 2, ly),
			Vector2(x + ldir * 20, ly - 5),
			Vector2(x + ldir * 22, ly - 3),
			Vector2(x + 2, ly + 2),
		])
		node.draw_colored_polygon(leaf_pts, leaf_c)


# ============================================================
# 祥云
# ============================================================
static func draw_cloud(node, x, y, w):
	var c = Color(INK_LIGHT.r, INK_LIGHT.g, INK_LIGHT.b, 0.15)
	var line_c = Color(INK_LIGHT.r, INK_LIGHT.g, INK_LIGHT.b, 0.25)
	# 一组连续弧线模拟云
	var n_arcs = max(int(w / 25), 2)
	for i in range(n_arcs):
		var cx = x + i * (w / n_arcs) + 12
		var r = 12 + (i % 2) * 5
		# 上半弧(填充)
		var pts = PackedVector2Array()
		for a in range(17):
			var angle = PI + PI * float(a) / 16
			pts.append(Vector2(cx + cos(angle) * r, y + sin(angle) * r * 0.6))
		node.draw_colored_polygon(pts, c)
		# 弧线
		node.draw_arc(Vector2(cx, y), r, PI, TAU, 16, line_c, 1.0)
	# 底部连线
	node.draw_line(Vector2(x, y), Vector2(x + w, y), line_c, 0.8)


# ============================================================
# 仙鹤
# ============================================================
static func draw_crane(node, x, y, s, flip):
	var dir = -1.0 if flip else 1.0
	var c = Color(INK_MID.r, INK_MID.g, INK_MID.b, 0.3)
	var body_c = Color(0.92, 0.9, 0.86, 0.3)
	# 身体椭圆
	var body_pts = PackedVector2Array()
	for i in range(12):
		var angle = TAU * float(i) / 12
		body_pts.append(Vector2(x + cos(angle) * s * 0.8 * dir, y + sin(angle) * s * 0.4))
	node.draw_colored_polygon(body_pts, body_c)
	# 翅膀(三角)
	var wing = PackedVector2Array([
		Vector2(x, y - s * 0.2),
		Vector2(x + dir * s * 2.0, y - s * 1.5),
		Vector2(x + dir * s * 0.5, y),
	])
	node.draw_colored_polygon(wing, c)
	node.draw_polyline(PackedVector2Array([wing[0], wing[1], wing[2]]), Color(c.r, c.g, c.b, 0.5), 1.2)
	# 颈+头
	node.draw_line(Vector2(x - dir * s * 0.5, y - s * 0.1),
		Vector2(x - dir * s * 1.2, y - s * 0.8), c, 1.5)
	# 头部小圆+红顶
	node.draw_circle(Vector2(x - dir * s * 1.2, y - s * 0.8), s * 0.2, c)
	node.draw_circle(Vector2(x - dir * s * 1.2, y - s * 0.95), s * 0.1,
		Color(0.7, 0.15, 0.1, 0.3))
	# 腿
	node.draw_line(Vector2(x, y + s * 0.3), Vector2(x - 2, y + s * 1.2), c, 1.0)
	node.draw_line(Vector2(x + dir * 3, y + s * 0.3), Vector2(x + dir * 3 + 2, y + s * 1.2), c, 1.0)


# ============================================================
# 月亮 — phase: 0=满月 1=弦月
# ============================================================
static func draw_moon(node, cx, cy, r, phase):
	var moon_c = Color(0.9, 0.88, 0.78, 0.2)
	var outline_c = Color(0.75, 0.7, 0.58, 0.3)
	if phase == 0:
		# 满月
		node.draw_circle(Vector2(cx, cy), r, moon_c)
		node.draw_arc(Vector2(cx, cy), r, 0, TAU, 32, outline_c, 1.2)
	else:
		# 弦月: 画满月后用背景色覆盖一侧
		node.draw_circle(Vector2(cx, cy), r, moon_c)
		node.draw_arc(Vector2(cx, cy), r, 0, TAU, 32, outline_c, 1.2)
		# 用宣纸色遮挡右半形成弦月
		var mask = PackedVector2Array()
		for i in range(17):
			var angle = -PI / 2 + PI * float(i) / 16
			mask.append(Vector2(cx + cos(angle) * r * 0.7, cy + sin(angle) * r))
		for i in range(17):
			var angle = PI / 2 - PI * float(i) / 16
			mask.append(Vector2(cx + cos(angle) * r * 1.1, cy + sin(angle) * r * 1.1))
		node.draw_colored_polygon(mask, SNOW_WHITE)


# ============================================================
# 文人剪影
# ============================================================
static func draw_scholar(node, x, y, h, seated):
	var c = Color(INK_MID.r, INK_MID.g, INK_MID.b, 0.2)
	var outline = Color(INK_MID.r, INK_MID.g, INK_MID.b, 0.35)
	# 头
	var head_r = h * 0.1
	var head_y = y - h + head_r
	node.draw_circle(Vector2(x, head_y), head_r, c)
	node.draw_arc(Vector2(x, head_y), head_r, 0, TAU, 16, outline, 1.0)
	# 发髻(小圆在头顶)
	node.draw_circle(Vector2(x, head_y - head_r * 0.8), head_r * 0.4, c)

	if seated:
		# 坐姿: 身体较宽较矮
		var body = PackedVector2Array([
			Vector2(x - h * 0.12, head_y + head_r),
			Vector2(x + h * 0.12, head_y + head_r),
			Vector2(x + h * 0.2, y - h * 0.15),
			Vector2(x + h * 0.25, y),
			Vector2(x - h * 0.25, y),
			Vector2(x - h * 0.2, y - h * 0.15),
		])
		node.draw_colored_polygon(body, c)
		node.draw_polyline(PackedVector2Array([body[0], body[1], body[2], body[3],
			body[4], body[5], body[0]]), outline, 1.0)
	else:
		# 站姿: 瘦长袍
		var body = PackedVector2Array([
			Vector2(x - h * 0.08, head_y + head_r),
			Vector2(x + h * 0.08, head_y + head_r),
			Vector2(x + h * 0.15, y),
			Vector2(x - h * 0.15, y),
		])
		node.draw_colored_polygon(body, c)
		node.draw_polyline(PackedVector2Array([body[0], body[1], body[2],
			body[3], body[0]]), outline, 1.0)


# ============================================================
# 小棋盘 + 散子
# ============================================================
static func draw_go_board_mini(node, x, y, sz):
	var board_c = Color(0.75, 0.6, 0.35, 0.15)
	var line_c = Color(INK_MID.r, INK_MID.g, INK_MID.b, 0.15)
	# 棋盘底色
	node.draw_rect(Rect2(x, y, sz, sz), board_c)
	# 网格(5x5)
	var n = 5
	var gap = sz / (n - 1)
	for i in range(n):
		node.draw_line(Vector2(x + i * gap, y), Vector2(x + i * gap, y + sz), line_c, 0.8)
		node.draw_line(Vector2(x, y + i * gap), Vector2(x + sz, y + i * gap), line_c, 0.8)
	# 散子(固定几颗)
	var stone_r = gap * 0.35
	var stones = [
		[1, 1, 1], [2, 2, 1], [3, 1, 1], [1, 3, 2], [2, 3, 2], [3, 3, 2], [3, 2, 2],
	]
	for s in stones:
		var sx = x + s[1] * gap
		var sy = y + s[0] * gap
		if s[2] == 1:
			node.draw_circle(Vector2(sx, sy), stone_r, Color(0.1, 0.1, 0.08, 0.2))
		else:
			node.draw_circle(Vector2(sx, sy), stone_r, Color(0.9, 0.88, 0.82, 0.2))
			node.draw_arc(Vector2(sx, sy), stone_r, 0, TAU, 12, Color(0.3, 0.28, 0.2, 0.15), 0.8)


# ============================================================
# 宫殿飞檐
# ============================================================
static func draw_palace_roof(node, x, y, w):
	var c = Color(INK_MID.r, INK_MID.g, INK_MID.b, 0.2)
	var outline = Color(INK_MID.r, INK_MID.g, INK_MID.b, 0.35)
	# 主屋顶(大梯形)
	var roof = PackedVector2Array([
		Vector2(x - w * 0.6, y),
		Vector2(x + w * 0.6, y),
		Vector2(x + w * 0.35, y - w * 0.25),
		Vector2(x - w * 0.35, y - w * 0.25),
	])
	node.draw_colored_polygon(roof, c)
	node.draw_polyline(PackedVector2Array([roof[0], roof[1], roof[2], roof[3], roof[0]]),
		outline, 1.5)
	# 飞檐翘角
	node.draw_line(Vector2(x - w * 0.6, y), Vector2(x - w * 0.65, y - 8), outline, 1.3)
	node.draw_line(Vector2(x + w * 0.6, y), Vector2(x + w * 0.65, y - 8), outline, 1.3)
	# 屋脊
	node.draw_line(Vector2(x - w * 0.35, y - w * 0.25),
		Vector2(x + w * 0.35, y - w * 0.25), outline, 1.8)
	# 柱子(2根)
	var col_c = Color(INK_MID.r, INK_MID.g, INK_MID.b, 0.15)
	node.draw_line(Vector2(x - w * 0.25, y), Vector2(x - w * 0.25, y + w * 0.3), col_c, 2.0)
	node.draw_line(Vector2(x + w * 0.25, y), Vector2(x + w * 0.25, y + w * 0.3), col_c, 2.0)


# ============================================================
# 帆船
# ============================================================
static func draw_boat(node, x, y, w, flip):
	var dir = -1.0 if flip else 1.0
	var c = Color(INK_MID.r, INK_MID.g, INK_MID.b, 0.2)
	var outline = Color(INK_MID.r, INK_MID.g, INK_MID.b, 0.35)
	# 船身(弧形)
	var hull = PackedVector2Array([
		Vector2(x - w * 0.5, y),
		Vector2(x - w * 0.35, y + w * 0.12),
		Vector2(x + w * 0.35, y + w * 0.12),
		Vector2(x + w * 0.5, y),
	])
	node.draw_colored_polygon(hull, c)
	node.draw_polyline(PackedVector2Array([hull[0], hull[1], hull[2], hull[3]]), outline, 1.2)
	# 桅杆
	node.draw_line(Vector2(x, y), Vector2(x, y - w * 0.6), outline, 1.5)
	# 帆(三角)
	var sail = PackedVector2Array([
		Vector2(x, y - w * 0.55),
		Vector2(x + dir * w * 0.3, y - w * 0.2),
		Vector2(x, y - w * 0.05),
	])
	node.draw_colored_polygon(sail, Color(0.9, 0.88, 0.82, 0.15))
	node.draw_polyline(PackedVector2Array([sail[0], sail[1], sail[2]]), outline, 1.0)


# ============================================================
# 海浪
# ============================================================
static func draw_waves(node, x, y, w, n):
	var c = Color(BLUE_INK.r, BLUE_INK.g, BLUE_INK.b, 0.2)
	var arc_w = w / max(n, 1)
	for i in range(n):
		var cx = x + i * arc_w + arc_w * 0.5
		node.draw_arc(Vector2(cx, y), arc_w * 0.4, PI * 0.15, PI * 0.85, 12, c, 1.2)
		# 浪花小点
		if i % 2 == 0:
			node.draw_arc(Vector2(cx - arc_w * 0.15, y - arc_w * 0.15),
				arc_w * 0.12, PI * 0.3, PI * 0.7, 6, Color(c.r, c.g, c.b, 0.12), 0.8)


# ============================================================
# 鸟居
# ============================================================
static func draw_torii(node, x, y, h):
	var c = Color(SEAL_RED.r, SEAL_RED.g, SEAL_RED.b, 0.2)
	var w = h * 0.7
	# 两根柱子
	node.draw_line(Vector2(x - w * 0.5, y), Vector2(x - w * 0.5, y - h), c, 3.0)
	node.draw_line(Vector2(x + w * 0.5, y), Vector2(x + w * 0.5, y - h), c, 3.0)
	# 上横梁(向上翘)
	var top_pts = PackedVector2Array([
		Vector2(x - w * 0.6, y - h),
		Vector2(x, y - h - h * 0.08),
		Vector2(x + w * 0.6, y - h),
	])
	node.draw_polyline(top_pts, c, 3.5)
	# 下横梁
	node.draw_line(Vector2(x - w * 0.45, y - h * 0.85),
		Vector2(x + w * 0.45, y - h * 0.85), c, 2.0)


# ============================================================
# 樱花散落
# ============================================================
static func draw_cherry_blossom(node, cx, cy, n):
	var c = Color(0.85, 0.55, 0.6, 0.18)
	var c2 = Color(0.9, 0.7, 0.72, 0.12)
	for i in range(n):
		# 伪随机位置(基于i的确定性散布)
		var angle = float(i) * 2.39996  # 黄金角
		var dist = 15 + (i * 13) % 60
		var px = cx + cos(angle) * dist
		var py = cy + sin(angle) * dist
		var r = 2.5 + (i % 3)
		# 花瓣(5个小圆)
		for j in range(5):
			var pa = TAU * float(j) / 5
			var ppx = px + cos(pa) * r * 0.6
			var ppy = py + sin(pa) * r * 0.6
			node.draw_circle(Vector2(ppx, ppy), r * 0.5, c if j % 2 == 0 else c2)
		# 花芯
		node.draw_circle(Vector2(px, py), r * 0.25, Color(0.8, 0.4, 0.45, 0.2))


# ============================================================
# 富士山
# ============================================================
static func draw_fuji(node, x, y, w, h):
	var c = Color(BLUE_INK.r, BLUE_INK.g, BLUE_INK.b, 0.2)
	var outline = Color(BLUE_INK.r, BLUE_INK.g, BLUE_INK.b, 0.35)
	# 山体
	var mtn = PackedVector2Array([
		Vector2(x, y),
		Vector2(x + w * 0.5, y - h),
		Vector2(x + w, y),
	])
	node.draw_colored_polygon(mtn, c)
	node.draw_polyline(PackedVector2Array([mtn[0], mtn[1], mtn[2]]), outline, 1.8)
	# 雪顶
	var snow_h = h * 0.25
	var snow = PackedVector2Array([
		Vector2(x + w * 0.5, y - h),
		Vector2(x + w * 0.38, y - h + snow_h),
		Vector2(x + w * 0.42, y - h + snow_h * 0.7),
		Vector2(x + w * 0.5, y - h + snow_h * 0.9),
		Vector2(x + w * 0.58, y - h + snow_h * 0.7),
		Vector2(x + w * 0.62, y - h + snow_h),
	])
	node.draw_colored_polygon(snow, Color(0.95, 0.96, 0.94, 0.5))
	node.draw_polyline(snow, Color(0.7, 0.72, 0.68, 0.3), 1.0)


# ============================================================
# 柳树
# ============================================================
static func draw_willow(node, x, y, h):
	var trunk_c = Color(INK_MID.r, INK_MID.g, INK_MID.b, 0.3)
	var leaf_c = Color(0.3, 0.4, 0.25, 0.15)
	# 树干
	node.draw_line(Vector2(x, y), Vector2(x + 3, y - h), trunk_c, 2.5)
	# 分叉点
	var fork_y = y - h * 0.6
	node.draw_line(Vector2(x + 3, fork_y), Vector2(x - 8, fork_y - h * 0.2), trunk_c, 1.5)
	node.draw_line(Vector2(x + 3, fork_y), Vector2(x + 12, fork_y - h * 0.15), trunk_c, 1.5)
	# 垂枝(6~8条弧线)
	for i in range(7):
		var bx = x + (i - 3) * 8
		var by = y - h * 0.65
		var end_x = bx + (i - 3) * 6
		var end_y = y - h * 0.1 + (i % 3) * 8
		# 用3段折线模拟弧形垂枝
		var mid_x = (bx + end_x) * 0.5 + (i % 2 * 2 - 1) * 5
		var mid_y = (by + end_y) * 0.5
		node.draw_line(Vector2(bx, by), Vector2(mid_x, mid_y), leaf_c, 1.2)
		node.draw_line(Vector2(mid_x, mid_y), Vector2(end_x, end_y), leaf_c, 0.8)


# ============================================================
# 拱桥
# ============================================================
static func draw_bridge(node, x, y, w):
	var c = Color(INK_MID.r, INK_MID.g, INK_MID.b, 0.2)
	var outline = Color(INK_MID.r, INK_MID.g, INK_MID.b, 0.35)
	# 拱形
	node.draw_arc(Vector2(x + w * 0.5, y), w * 0.5, PI, TAU, 20, outline, 1.8)
	# 桥面(在拱顶)
	node.draw_line(Vector2(x, y), Vector2(x + w, y), outline, 1.5)
	# 栏杆
	var n_rails = 5
	for i in range(n_rails):
		var t = float(i + 1) / (n_rails + 1)
		var rx = x + t * w
		var ry = y - sin(t * PI) * w * 0.5
		node.draw_line(Vector2(rx, ry), Vector2(rx, ry + 6), c, 1.0)
	# 栏杆横线
	var rail_pts = PackedVector2Array()
	for i in range(12):
		var t = float(i) / 11
		var rx = x + t * w
		var ry = y - sin(t * PI) * w * 0.5
		rail_pts.append(Vector2(rx, ry))
	if rail_pts.size() >= 2:
		node.draw_polyline(rail_pts, c, 1.0)


# ============================================================
# 印章
# ============================================================
static func draw_seal_stamp(node, x, y, sz, text):
	var c = Color(SEAL_RED.r, SEAL_RED.g, SEAL_RED.b, 0.25)
	# 方框
	node.draw_rect(Rect2(x, y, sz, sz), Color(SEAL_RED.r, SEAL_RED.g, SEAL_RED.b, 0.08))
	node.draw_rect(Rect2(x, y, sz, sz), c, false, 2.0)
	# 文字(居中)
	var font = ThemeDB.fallback_font
	node.draw_string(font, Vector2(x + sz * 0.15, y + sz * 0.7), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz * 0.6), c)


# ============================================================
# 薄雾
# ============================================================
static func draw_mist(node, y, w, alpha):
	# 水平渐隐雾带
	for i in range(3):
		var a = alpha * (1.0 - float(i) * 0.3)
		var hy = y + i * 8
		node.draw_line(Vector2(0, hy), Vector2(w, hy),
			Color(0.92, 0.93, 0.9, a), 6.0 - i * 1.5)


# ============================================================
# 雨丝
# ============================================================
static func draw_rain(node, x, y, w, h, density):
	var c = Color(BLUE_INK.r, BLUE_INK.g, BLUE_INK.b, 0.1)
	for i in range(density):
		var rx = x + (i * 37) % int(w)
		var ry = y + (i * 53) % int(h)
		node.draw_line(Vector2(rx, ry), Vector2(rx - 4, ry + 18), c, 0.8)


# ============================================================
# 组合场景预设
# ============================================================

static func draw_scene_study(node):
	# 书房/学棋场景
	draw_mountains(node, 0, 650, 500, 3, 0.15)
	draw_pine_tree(node, 80, 600, 120, false)
	draw_scholar(node, 200, 610, 80, true)
	draw_go_board_mini(node, 230, 560, 55)
	draw_mist(node, 520, 1280, 0.06)
	draw_cloud(node, 900, 80, 120)

static func draw_scene_duel(node):
	# 对弈场景
	draw_mountains(node, 0, 660, 600, 3, 0.12)
	draw_moon(node, 1100, 80, 40, 0)
	draw_scholar(node, 480, 620, 70, true)
	draw_scholar(node, 720, 620, 70, true)
	draw_go_board_mini(node, 570, 565, 60)
	draw_mist(node, 500, 1280, 0.05)

static func draw_scene_dramatic(node):
	# 浓墨戏剧场景
	draw_mountains(node, 0, 640, 800, 4, 0.25)
	draw_pine_tree(node, 100, 580, 140, false)
	draw_moon(node, 1050, 70, 55, 0)
	draw_mist(node, 450, 1280, 0.1)
	draw_mist(node, 380, 1280, 0.06)

static func draw_scene_battle(node):
	# 血泪/对战
	draw_mountains(node, 0, 650, 700, 4, 0.2)
	draw_rain(node, 0, 0, 1280, 720, 40)
	draw_scholar(node, 400, 620, 75, true)
	draw_scholar(node, 750, 620, 75, true)
	draw_go_board_mini(node, 540, 570, 55)
	draw_mist(node, 480, 1280, 0.08)

static func draw_scene_palace(node):
	# 宫廷
	draw_palace_roof(node, 640, 100, 200)
	draw_cloud(node, 300, 70, 100)
	draw_cloud(node, 850, 90, 80)
	draw_moon(node, 1100, 60, 35, 1)
	draw_mist(node, 550, 1280, 0.05)

static func draw_scene_lakeside(node):
	# 当湖/江南
	draw_mountains(node, 0, 660, 500, 3, 0.12)
	draw_bridge(node, 850, 580, 100)
	draw_willow(node, 750, 600, 110)
	draw_willow(node, 1000, 610, 90)
	draw_mist(node, 500, 1280, 0.07)
	draw_mist(node, 440, 1280, 0.04)

static func draw_scene_journey(node):
	# 旅途/寻访
	draw_mountains(node, 0, 650, 600, 4, 0.15)
	draw_pine_tree(node, 100, 590, 130, false)
	draw_scholar(node, 300, 610, 75, false)
	draw_cloud(node, 700, 70, 130)
	draw_cloud(node, 200, 100, 90)
	draw_mist(node, 480, 1280, 0.06)

static func draw_scene_sea(node):
	# 东渡
	draw_mountains(node, 800, 660, 400, 2, 0.1)
	draw_waves(node, 0, 600, 1280, 18)
	draw_waves(node, 0, 630, 1280, 14)
	draw_boat(node, 400, 540, 100, false)
	draw_mist(node, 480, 1280, 0.06)
	draw_cloud(node, 200, 60, 100)

static func draw_scene_spiritual(node):
	# 棋魂/精神
	draw_moon(node, 640, 100, 60, 0)
	draw_crane(node, 300, 150, 20, false)
	draw_crane(node, 900, 180, 15, true)
	draw_cloud(node, 400, 200, 150)
	draw_cloud(node, 750, 220, 120)
	draw_mist(node, 400, 1280, 0.08)
	draw_mist(node, 300, 1280, 0.05)
	draw_mist(node, 500, 1280, 0.06)

static func draw_scene_japanese(node):
	# 日本风
	draw_fuji(node, 50, 650, 350, 280)
	draw_torii(node, 900, 580, 80)
	draw_cherry_blossom(node, 700, 120, 15)
	draw_cherry_blossom(node, 1100, 200, 10)
	draw_waves(node, 0, 640, 1280, 12)
	draw_mist(node, 480, 1280, 0.05)

static func draw_scene_town(node):
	# 市井/赌棋
	draw_mountains(node, 0, 660, 400, 2, 0.1)
	draw_bridge(node, 150, 590, 90)
	draw_willow(node, 100, 600, 90)
	draw_willow(node, 300, 610, 70)
	draw_mist(node, 520, 1280, 0.05)

static func draw_scene_victory(node):
	# 胜利
	draw_mountains(node, 0, 660, 500, 3, 0.1)
	draw_crane(node, 350, 120, 18, false)
	draw_crane(node, 900, 150, 14, true)
	draw_cloud(node, 500, 80, 120)
	draw_cloud(node, 200, 100, 80)

static func draw_scene_defeat(node):
	# 失败
	draw_mountains(node, 0, 660, 500, 3, 0.15)
	draw_willow(node, 150, 600, 120)
	draw_rain(node, 0, 0, 1280, 720, 35)
	draw_mist(node, 450, 1280, 0.08)
	draw_mist(node, 380, 1280, 0.06)
