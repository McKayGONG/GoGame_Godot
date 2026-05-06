# GoRPG UI 重构指南

> 本文档指导如何将 GoRPG 从纯 `_draw()` 渲染逐步迁移到 **_draw() + Scene Tree UI 混合架构**，大幅提升视觉质量。
> 请先阅读 `CLAUDE.md` 了解项目全貌，再按本文档执行。

## 核心原则

### 保留 `_draw()` 的场景（擅长"画画"）
- **棋盘网格、棋子、星位** — go_board.gd, practice.gd, qihun_tower.gd
- **水墨装饰** — 山水、云雾、宝塔等程序化美术
- **数据可视化** — 太极胜率图、属性对比条、领地热力图
- **世界地图节点和连线** — world_map.gd 的地图部分

### 改用 Scene Tree UI 的场景（擅长"排版"）
- **所有弹窗/面板** — 选卡、背包、商店、成就、个人主页
- **信息面板** — go_board 右侧面板、qihun_tower 楼层信息
- **列表和滚动** — 卡牌列表、装备列表、排行榜
- **按钮组** — 所有交互按钮
- **结果页面** — game_result（已经是 Control，继续优化）

---

## 第一步：建立全局视觉设计系统

### 1.1 创建 `scripts/ui_theme.gd` — 全局主题工厂

这是最关键的第一步。创建一个脚本提供统一的 StyleBox、颜色、字体尺寸：

```gdscript
# scripts/ui_theme.gd
# 全局 UI 样式工厂，所有场景复用

# ========== 调色板 ==========
# 背景层
const BG_XUAN       = Color(0.95, 0.96, 0.94)      # 宣纸底色
const BG_PANEL      = Color(0.97, 0.95, 0.92, 0.97) # 面板底色（微暖）
const BG_CARD       = Color(0.99, 0.97, 0.94)       # 卡片底色
const BG_OVERLAY    = Color(0, 0, 0, 0.45)          # 弹窗遮罩
const BG_HOVER      = Color(0.93, 0.91, 0.87)       # 悬停底色
const BG_SELECTED   = Color(0.88, 0.86, 0.80)       # 选中底色

# 文字层
const TEXT_TITLE     = Color(0.35, 0.25, 0.10)       # 浓墨标题
const TEXT_PRIMARY   = Color(0.20, 0.18, 0.15)       # 正文墨色
const TEXT_SECONDARY = Color(0.45, 0.42, 0.36)       # 次要文字
const TEXT_HINT      = Color(0.60, 0.56, 0.48)       # 提示淡墨
const TEXT_INVERSE   = Color(0.93, 0.91, 0.88)       # 深色背景上的浅色字

# 功能色
const CLR_VICTORY    = Color(0.12, 0.52, 0.18)       # 胜利绿
const CLR_DEFEAT     = Color(0.65, 0.15, 0.15)       # 失败红
const CLR_GOLD       = Color(0.62, 0.48, 0.12)       # 金色/成就
const CLR_ACCENT     = Color(0.25, 0.42, 0.58)       # 靛蓝强调

# 稀有度色
const RARITY_WHITE   = Color(0.55, 0.52, 0.48)
const RARITY_GREEN   = Color(0.20, 0.55, 0.25)
const RARITY_BLUE    = Color(0.20, 0.38, 0.65)
const RARITY_PURPLE  = Color(0.50, 0.22, 0.60)
const RARITY_GOLD_BG = Color(0.65, 0.50, 0.15)

# 边框/分隔线
const BORDER_LIGHT   = Color(0.78, 0.74, 0.66, 0.5)  # 淡边框
const BORDER_MEDIUM  = Color(0.62, 0.56, 0.45, 0.6)  # 中等边框
const BORDER_DARK    = Color(0.45, 0.38, 0.28, 0.7)  # 深边框
const SEPARATOR      = Color(0.75, 0.70, 0.62, 0.4)  # 分隔线

# ========== 字号体系 ==========
const FONT_TITLE_L   = 32   # 大标题（页面标题）
const FONT_TITLE_M   = 24   # 中标题（区块标题）
const FONT_TITLE_S   = 20   # 小标题（卡片标题）
const FONT_BODY      = 16   # 正文
const FONT_CAPTION   = 14   # 注释/次要
const FONT_SMALL     = 12   # 极小文字

# ========== 间距体系 ==========
const SPACING_XL     = 24
const SPACING_L      = 16
const SPACING_M      = 12
const SPACING_S      = 8
const SPACING_XS     = 4

# ========== 圆角 ==========
const RADIUS_L       = 12   # 大面板
const RADIUS_M       = 8    # 卡片/按钮
const RADIUS_S       = 4    # 小元素


# ========== StyleBox 工厂方法 ==========

static func make_panel_style():
    # 主面板样式：宣纸底+淡边框+圆角+阴影
    var s = StyleBoxFlat.new()
    s.bg_color = BG_PANEL
    s.set_corner_radius_all(RADIUS_L)
    s.border_color = BORDER_MEDIUM
    s.set_border_width_all(2)
    s.shadow_color = Color(0, 0, 0, 0.08)
    s.shadow_size = 6
    s.shadow_offset = Vector2(2, 3)
    s.set_content_margin_all(SPACING_L)
    return s

static func make_card_style(rarity_color = null):
    # 卡片样式：浅底+细边框+顶部色带
    var s = StyleBoxFlat.new()
    s.bg_color = BG_CARD
    s.set_corner_radius_all(RADIUS_M)
    s.border_color = BORDER_LIGHT
    s.set_border_width_all(1)
    if rarity_color:
        # 顶部用稀有度色做色带，左右下保持淡边框
        s.border_width_top = 3
        # StyleBoxFlat 只有一个 border_color，所以用嵌套实现：
        # 外层卡片用淡边框，内部顶部画一条稀有度色的 ColorRect
        # 简化方案：四边统一用稀有度色（视觉上顶部3px明显，侧边1px很淡）
        s.border_color = rarity_color
    s.set_content_margin_all(SPACING_M)
    s.content_margin_top = SPACING_L if rarity_color else SPACING_M
    return s

static func make_button_style_normal():
    # 墨色按钮（正常态）
    var s = StyleBoxFlat.new()
    s.bg_color = Color(0.18, 0.20, 0.24)
    s.set_corner_radius_all(RADIUS_M)
    s.set_content_margin_all(SPACING_S)
    s.content_margin_left = SPACING_L
    s.content_margin_right = SPACING_L
    return s

static func make_button_style_hover():
    var s = make_button_style_normal()
    s.bg_color = Color(0.28, 0.30, 0.36)
    return s

static func make_button_style_pressed():
    var s = make_button_style_normal()
    s.bg_color = Color(0.12, 0.14, 0.18)
    return s

static func make_button_style_disabled():
    var s = StyleBoxFlat.new()
    s.bg_color = Color(0.78, 0.76, 0.72)
    s.set_corner_radius_all(RADIUS_M)
    s.set_content_margin_all(SPACING_S)
    s.content_margin_left = SPACING_L
    s.content_margin_right = SPACING_L
    return s

static func make_flat_button_normal():
    # 透明按钮（文字按钮/标签按钮）
    var s = StyleBoxFlat.new()
    s.bg_color = Color(0, 0, 0, 0)
    s.set_corner_radius_all(RADIUS_S)
    s.set_content_margin_all(SPACING_XS)
    return s

static func make_flat_button_hover():
    var s = StyleBoxFlat.new()
    s.bg_color = BG_HOVER
    s.set_corner_radius_all(RADIUS_S)
    s.set_content_margin_all(SPACING_XS)
    return s

static func make_section_separator():
    # 水墨分隔线样式
    var s = StyleBoxFlat.new()
    s.bg_color = SEPARATOR
    s.set_content_margin_all(0)
    return s

static func make_input_style():
    # 输入框样式
    var s = StyleBoxFlat.new()
    s.bg_color = Color(1, 1, 1, 0.6)
    s.set_corner_radius_all(RADIUS_S)
    s.border_color = BORDER_MEDIUM
    s.set_border_width_all(1)
    s.set_content_margin_all(SPACING_S)
    return s

static func make_tab_active():
    var s = StyleBoxFlat.new()
    s.bg_color = BG_PANEL
    s.set_corner_radius_all(0)
    s.corner_radius_top_left = RADIUS_M
    s.corner_radius_top_right = RADIUS_M
    s.border_color = BORDER_MEDIUM
    s.border_width_top = 2
    s.border_width_left = 2
    s.border_width_right = 2
    s.border_width_bottom = 0
    s.set_content_margin_all(SPACING_S)
    return s

static func make_tab_inactive():
    var s = StyleBoxFlat.new()
    s.bg_color = Color(0.88, 0.86, 0.82)
    s.set_corner_radius_all(0)
    s.corner_radius_top_left = RADIUS_M
    s.corner_radius_top_right = RADIUS_M
    s.border_color = BORDER_LIGHT
    s.set_border_width_all(1)
    s.set_content_margin_all(SPACING_S)
    return s


# ========== 组件工厂方法 ==========

static func make_title_label(text, size = FONT_TITLE_M, color = TEXT_TITLE):
    # 创建标题 Label
    var label = Label.new()
    label.text = text
    label.add_theme_font_override("font", ThemeDB.fallback_font)
    label.add_theme_font_size_override("font_size", size)
    label.add_theme_color_override("font_color", color)
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    return label

static func make_body_label(text, color = TEXT_PRIMARY):
    # 创建正文 Label（自动换行）
    var label = Label.new()
    label.text = text
    label.add_theme_font_override("font", ThemeDB.fallback_font)
    label.add_theme_font_size_override("font_size", FONT_BODY)
    label.add_theme_color_override("font_color", color)
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    return label

static func make_caption_label(text, color = TEXT_SECONDARY):
    var label = Label.new()
    label.text = text
    label.add_theme_font_override("font", ThemeDB.fallback_font)
    label.add_theme_font_size_override("font_size", FONT_CAPTION)
    label.add_theme_color_override("font_color", color)
    return label

static func make_ink_button(text, callback = null):
    # 创建墨色主按钮
    var btn = Button.new()
    btn.text = text
    btn.add_theme_font_override("font", ThemeDB.fallback_font)
    btn.add_theme_font_size_override("font_size", FONT_BODY)
    btn.add_theme_color_override("font_color", TEXT_INVERSE)
    btn.add_theme_color_override("font_hover_color", Color(1, 1, 1))
    btn.add_theme_color_override("font_pressed_color", TEXT_INVERSE)
    btn.add_theme_color_override("font_disabled_color", Color(0.5, 0.48, 0.45))
    btn.add_theme_stylebox_override("normal", make_button_style_normal())
    btn.add_theme_stylebox_override("hover", make_button_style_hover())
    btn.add_theme_stylebox_override("pressed", make_button_style_pressed())
    btn.add_theme_stylebox_override("disabled", make_button_style_disabled())
    btn.custom_minimum_size = Vector2(0, 40)
    if callback:
        btn.pressed.connect(callback)
    return btn

static func make_flat_button(text, callback = null):
    # 创建透明文字按钮
    var btn = Button.new()
    btn.text = text
    btn.add_theme_font_override("font", ThemeDB.fallback_font)
    btn.add_theme_font_size_override("font_size", FONT_BODY)
    btn.add_theme_color_override("font_color", CLR_ACCENT)
    btn.add_theme_color_override("font_hover_color", TEXT_TITLE)
    btn.add_theme_stylebox_override("normal", make_flat_button_normal())
    btn.add_theme_stylebox_override("hover", make_flat_button_hover())
    btn.add_theme_stylebox_override("pressed", make_flat_button_normal())
    if callback:
        btn.pressed.connect(callback)
    return btn

static func make_hseparator():
    # 水墨风分隔线
    var sep = HSeparator.new()
    sep.add_theme_stylebox_override("separator", make_section_separator())
    sep.add_theme_constant_override("separation", SPACING_M)
    return sep

static func make_spacer(height = SPACING_M):
    var spacer = Control.new()
    spacer.custom_minimum_size = Vector2(0, height)
    return spacer

static func make_scroll_container(min_size = Vector2(0, 300)):
    # 带样式的滚动容器
    var scroll = ScrollContainer.new()
    scroll.custom_minimum_size = min_size
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    return scroll

static func make_overlay_bg(callback = null):
    # 弹窗半透明遮罩（点击可关闭）
    var bg = ColorRect.new()
    bg.color = BG_OVERLAY
    bg.set_anchors_preset(Control.PRESET_FULL_RECT)
    if callback:
        bg.gui_input.connect(func(event):
            if event is InputEventMouseButton and event.pressed:
                callback.call()
        )
    return bg

static func make_close_button(callback):
    # 右上角关闭按钮
    var btn = Button.new()
    btn.text = "X"
    btn.add_theme_font_override("font", ThemeDB.fallback_font)
    btn.add_theme_font_size_override("font_size", FONT_BODY)
    btn.add_theme_color_override("font_color", TEXT_SECONDARY)
    btn.add_theme_color_override("font_hover_color", CLR_DEFEAT)
    var s_normal = StyleBoxFlat.new()
    s_normal.bg_color = Color(0, 0, 0, 0)
    s_normal.set_content_margin_all(SPACING_XS)
    btn.add_theme_stylebox_override("normal", s_normal)
    var s_hover = StyleBoxFlat.new()
    s_hover.bg_color = Color(0.65, 0.15, 0.15, 0.12)
    s_hover.set_corner_radius_all(RADIUS_S)
    s_hover.set_content_margin_all(SPACING_XS)
    btn.add_theme_stylebox_override("hover", s_hover)
    btn.add_theme_stylebox_override("pressed", s_normal)
    btn.custom_minimum_size = Vector2(32, 32)
    btn.pressed.connect(callback)
    return btn
```

**注意**: 此文件不用 `class_name`，使用时用 `const UITheme = preload("res://scripts/ui_theme.gd")`。

### 1.2 更新 `game_manager.gd` 的 `_setup_global_theme()`

用 `ui_theme.gd` 的样式替换现有的全局 Theme 设置，确保所有 Control 节点自动继承统一样式。在 `_setup_global_theme()` 中：

```gdscript
const UITheme = preload("res://scripts/ui_theme.gd")

func _setup_global_theme():
    var theme = Theme.new()
    var font = ThemeDB.fallback_font

    # Button 样式
    theme.set_stylebox("normal", "Button", UITheme.make_button_style_normal())
    theme.set_stylebox("hover", "Button", UITheme.make_button_style_hover())
    theme.set_stylebox("pressed", "Button", UITheme.make_button_style_pressed())
    theme.set_stylebox("disabled", "Button", UITheme.make_button_style_disabled())
    theme.set_font("font", "Button", font)
    theme.set_font_size("font_size", "Button", UITheme.FONT_BODY)
    theme.set_color("font_color", "Button", UITheme.TEXT_INVERSE)
    theme.set_color("font_hover_color", "Button", Color(1, 1, 1))
    theme.set_color("font_disabled_color", "Button", Color(0.5, 0.48, 0.45))

    # Label 样式
    theme.set_font("font", "Label", font)
    theme.set_font_size("font_size", "Label", UITheme.FONT_BODY)
    theme.set_color("font_color", "Label", UITheme.TEXT_PRIMARY)

    # LineEdit 样式
    theme.set_stylebox("normal", "LineEdit", UITheme.make_input_style())
    theme.set_font("font", "LineEdit", font)
    theme.set_font_size("font_size", "LineEdit", UITheme.FONT_BODY)

    # Panel 样式
    theme.set_stylebox("panel", "PanelContainer", UITheme.make_panel_style())

    get_tree().root.theme = theme
```

---

## 第二步：逐场景重构（按优先级排序）

### 优先级 P0：弹窗面板统一（影响所有场景）

**目标**：所有弹窗面板使用统一的构建模式。

**当前问题**：world_map.gd、go_board.gd、qihun_tower.gd 各自独立实现弹窗，代码重复且样式不一致。

**统一弹窗模式**：

```gdscript
# 所有弹窗都用这个模式
func _show_popup(title_text, content_builder_fn, width = 800, height = 560):
    var canvas = CanvasLayer.new()
    canvas.layer = 20
    add_child(canvas)

    # 遮罩
    var overlay = UITheme.make_overlay_bg(func(): _close_popup(canvas))
    canvas.add_child(overlay)

    # 主面板（居中）
    var panel = PanelContainer.new()
    panel.add_theme_stylebox_override("panel", UITheme.make_panel_style())
    panel.set_anchors_preset(Control.PRESET_CENTER)
    panel.custom_minimum_size = Vector2(width, height)
    panel.size = Vector2(width, height)
    panel.position = Vector2((1280 - width) / 2, (720 - height) / 2)
    canvas.add_child(panel)

    # 内容容器
    var vbox = VBoxContainer.new()
    vbox.add_theme_constant_override("separation", UITheme.SPACING_M)
    panel.add_child(vbox)

    # 标题行 = 标题 + 关闭按钮
    var title_row = HBoxContainer.new()
    vbox.add_child(title_row)
    var title = UITheme.make_title_label(title_text)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title_row.add_child(title)
    title_row.add_child(UITheme.make_close_button(func(): _close_popup(canvas)))

    vbox.add_child(UITheme.make_hseparator())

    # 调用内容构建器
    content_builder_fn.call(vbox)

    return canvas

func _close_popup(canvas):
    if is_instance_valid(canvas):
        canvas.queue_free()
```

用这个模式重写所有弹窗：选卡弹窗、背包面板、商店、抽卡、个人主页、成就、任务。

---

### 优先级 P1：go_board.gd 右侧面板

**当前**：右侧面板全部是 `draw_string()` 文字堆砌，没有层次感。

**目标**：改为 Scene Tree UI 面板，棋盘部分保留 `_draw()`。

**方案**：在 `go_board.tscn` 的 `$UI` CanvasLayer 下构建右侧面板：

```
GoBoard (Node2D)               ← _draw() 只画棋盘+棋子
  └─ UI (CanvasLayer)
      └─ RightPanel (PanelContainer)    ← 新增，固定右侧
          └─ VBox
              ├─ NpcInfoCard (PanelContainer)     ← NPC名+头像区
              │   └─ VBox: 名字Label + "Lv8"标签
              ├─ HSeparator
              ├─ ColorInfo (HBox)                 ← "你执黑 ●"
              ├─ HSeparator
              ├─ AbilityBars (VBox)               ← 5属性对比条（自定义Control或_draw子节点）
              ├─ HSeparator
              ├─ GameInfo (VBox)                  ← 手数/提子/模式
              ├─ Spacer (expanding)
              ├─ CardSlots (HBox)                 ← 3张出战卡缩略
              ├─ HSeparator
              └─ ButtonGroup (VBox)               ← 虚手/认输/形势/倍速/返回
```

**具体改法**：

1. 在 `_ready()` 中构建右侧面板节点树（替换 `_create_right_panel_buttons()`）
2. 保存关键 Label 引用为实例变量（如 `_lbl_npc_name`、`_lbl_move_count`）
3. 在游戏状态变化时更新 Label.text（替换 `queue_redraw()` + `_draw_right_panel()`）
4. `_draw()` 中删除所有 `_draw_right_panel()` 相关代码
5. 属性对比条：可以用小型 Node2D 子节点 + `_draw()` 画彩色条（混合方案），或用 `ProgressBar` + StyleBox

**按钮改法**：
```gdscript
# 之前：手动设坐标
var btn = Button.new()
btn.position = Vector2(rx, 500)
btn.size = Vector2(160, 36)

# 之后：放入 VBoxContainer，自动排列
var btn = UITheme.make_ink_button("认输", _on_resign)
btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
button_vbox.add_child(btn)
```

**棋盘 `_draw()` 不变**，只移除右侧面板的 `draw_string()` 部分。

---

### 优先级 P2：practice.gd 塔选择视图

**当前**：纯 `_draw()` 画5座宝塔，点击检测用坐标判断，没有按钮节点。

**目标**：宝塔视觉保留 `_draw()`，但加上 Scene Tree 叠加层提供信息面板和按钮。

**方案**：

```
Practice (Node2D)          ← _draw() 画宝塔、水墨装饰
  └─ UI (CanvasLayer)
      ├─ TopBar (HBox)     ← 标题 "棋力塔" + 返回按钮
      ├─ TowerInfoPanel (PanelContainer)  ← 选中宝塔时右侧滑出
      │   └─ VBox: 塔名/难度/进度/奖励/开始按钮
      └─ MilestonePopup (PanelContainer)  ← 里程碑奖励弹窗
```

**改法**：
1. 保留 `_draw_tower_select()` 画5座塔的视觉
2. 点击塔后，不靠 `_draw()` 显示详情，而是更新右侧 `TowerInfoPanel` 的内容
3. "返回"改为真正的 Button（不再是 `draw_rect` + `draw_string` 假按钮）
4. 里程碑弹窗用 P0 的统一弹窗模式

**解题视图**：棋盘保留 `_draw()`，但底部信息（层数/提示/按钮）改为 UI 节点。

---

### 优先级 P3：qihun_tower.gd 塔选择和楼层列表

**当前**：三塔标签、楼层列表、属性条全部 `_draw()`，滚动条手动实现。

**目标**：用 Scene Tree 重做楼层列表（利用 ScrollContainer），塔标签用 TabContainer 或手动 Button 组。

**方案**：

```
QihunTower (Node2D)           ← _draw() 只画背景装饰
  └─ UI (CanvasLayer)
      ├─ TopBar: 标题 + 3个塔标签按钮 + 返回
      ├─ ContentHBox
      │   ├─ FloorList (ScrollContainer)    ← 楼层滚动列表
      │   │   └─ VBox
      │   │       └─ FloorCard × N (PanelContainer) ← 每层一个卡片
      │   │           └─ HBox: 层数 + NPC名 + 难度 + 奖励
      │   └─ FloorDetail (PanelContainer)   ← 右侧详情面板
      │       └─ VBox: NPC信息 + 属性条 + 开始按钮
      └─ CardSelectPopup (统一弹窗)
```

**关键改进**：
- 楼层列表用 `ScrollContainer` 替换手动滚动实现
- 每个楼层是一个 `PanelContainer`（卡片样式），悬停高亮
- 属性条可以用 `ProgressBar` + 自定义 StyleBox，或小 Node2D `_draw()`

---

### 优先级 P4：world_map.gd 个人主页6标签面板

**当前**：已经用 CanvasLayer + Control 做弹窗了，但内部排版粗糙。

**目标**：用统一的主题和组件重做面板内容。

**改法**：
1. 用 P0 统一弹窗模式替换现有面板创建代码
2. 标签切换用统一的 `make_tab_active/inactive` 样式
3. 卡牌列表用 `GridContainer` 或 `FlowContainer` 排列卡片
4. 每张卡片用 `make_card_style(rarity_color)` 样式
5. 好友列表/聊天用 `ScrollContainer` + `VBoxContainer`

---

### 优先级 P5：world_map.gd 地图主视图

**当前**：地图节点和连线全部 `_draw()`。

**建议**：这部分保留 `_draw()` 是合理的（程序化地图绘制）。但可以改进：
- 地图节点悬停时弹出的信息框改为 Scene Tree 的 `PanelContainer`（tooltip 样式）
- 底部按钮栏改为 Scene Tree 的 `HBoxContainer`

---

### 优先级 P6：game_result.gd 优化

**当前**：已经是 Control + .tscn，基础不错。

**改进**：
- 用 `make_panel_style()` 包装结果信息
- 胜负标题用更大字号 + 对应颜色
- 奖励展示用卡片样式

---

## 第三步：通用组件（按需创建）

以下组件在多个场景中重复出现，应该提取为可复用函数（放在 `ui_theme.gd` 或单独的 `ui_components.gd`）：

### 3.1 属性对比条

```gdscript
# 5属性对比条（棋魂 vs NPC），用于 go_board、qihun_tower、triple_board
static func make_ability_bars(player_attrs, npc_attrs):
    var vbox = VBoxContainer.new()
    vbox.add_theme_constant_override("separation", SPACING_XS)
    var keys = ["opening", "midgame", "endgame", "calc", "creativity"]
    var names = ["布局", "中盘", "官子", "计算", "灵性"]
    for i in range(5):
        var row = HBoxContainer.new()
        row.add_theme_constant_override("separation", SPACING_S)
        # 属性名
        var name_lbl = make_caption_label(names[i])
        name_lbl.custom_minimum_size = Vector2(36, 0)
        row.add_child(name_lbl)
        # 玩家条（向左长）
        var p_bar = ProgressBar.new()
        p_bar.max_value = 99
        p_bar.value = player_attrs.get(keys[i], 0)
        p_bar.custom_minimum_size = Vector2(60, 14)
        p_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        p_bar.show_percentage = false
        # 设置 ProgressBar 样式...
        row.add_child(p_bar)
        # 数值
        var val_lbl = make_caption_label(str(int(player_attrs.get(keys[i], 0))))
        val_lbl.custom_minimum_size = Vector2(24, 0)
        val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
        row.add_child(val_lbl)
        # vs
        row.add_child(make_caption_label("vs", TEXT_HINT))
        # NPC 数值 + 条（类似）
        var npc_val = make_caption_label(str(int(npc_attrs.get(keys[i], 0))))
        npc_val.custom_minimum_size = Vector2(24, 0)
        row.add_child(npc_val)
        vbox.add_child(row)
    return vbox
```

### 3.2 卡牌瓷砖

```gdscript
# 卡牌瓷砖组件（用于选卡弹窗、卡牌面板、棋魂塔）
static func make_card_tile(card_data, card_level, show_attrs = true):
    var panel = PanelContainer.new()
    var rarity_color = get_rarity_color(card_data.get("rarity", "white"))
    panel.add_theme_stylebox_override("panel", make_card_style(rarity_color))
    panel.custom_minimum_size = Vector2(140, 0)

    var vbox = VBoxContainer.new()
    vbox.add_theme_constant_override("separation", SPACING_XS)
    panel.add_child(vbox)

    # 名字
    var name_lbl = make_body_label(card_data.get("name", "???"))
    name_lbl.add_theme_font_size_override("font_size", FONT_TITLE_S)
    name_lbl.add_theme_color_override("font_color", rarity_color)
    name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    vbox.add_child(name_lbl)

    # 等级
    var lv_lbl = make_caption_label("Lv." + str(card_level), TEXT_SECONDARY)
    lv_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    vbox.add_child(lv_lbl)

    if show_attrs:
        vbox.add_child(make_hseparator())
        # 简略属性（可展开为完整属性条）
        var attrs = card_data.get("attrs", {})
        for key in ["opening", "midgame", "endgame"]:
            var attr_names = {"opening": "布局", "midgame": "中盘", "endgame": "官子"}
            var row = HBoxContainer.new()
            row.add_child(make_caption_label(attr_names.get(key, key)))
            var spacer = Control.new()
            spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            row.add_child(spacer)
            row.add_child(make_caption_label(str(int(attrs.get(key, 0)))))
            vbox.add_child(row)

    return panel

static func get_rarity_color(rarity):
    match rarity:
        "green": return RARITY_GREEN
        "blue": return RARITY_BLUE
        "purple": return RARITY_PURPLE
        "gold": return RARITY_GOLD_BG
        _: return RARITY_WHITE
```

### 3.3 楼层卡片

```gdscript
# 棋魂塔/棋力塔 楼层列表项
static func make_floor_item(floor_num, npc_name, power, is_cleared, is_current):
    var panel = PanelContainer.new()
    var style = make_card_style()
    if is_current:
        style.border_color = CLR_GOLD
        style.set_border_width_all(2)
    elif is_cleared:
        style.bg_color = Color(0.93, 0.95, 0.92)  # 微绿
    panel.add_theme_stylebox_override("panel", style)

    var hbox = HBoxContainer.new()
    hbox.add_theme_constant_override("separation", SPACING_M)
    panel.add_child(hbox)

    # 层数
    var floor_lbl = make_body_label(str(floor_num) + "层")
    floor_lbl.custom_minimum_size = Vector2(50, 0)
    hbox.add_child(floor_lbl)

    # NPC名
    var name_lbl = make_body_label(npc_name)
    name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    hbox.add_child(name_lbl)

    # 战力
    hbox.add_child(make_caption_label("战力 " + str(power), TEXT_SECONDARY))

    # 状态标记
    if is_cleared:
        hbox.add_child(make_caption_label("[已通关]", CLR_VICTORY))

    return panel
```

---

## GDScript 约束提醒

所有新代码必须遵守（详见 CLAUDE.md）：

```gdscript
# 禁止
var x: int = 5              # ✗ 类型注解
func f() -> void:           # ✗ 返回类型
var arr: Array[int] = []    # ✗ 泛型
class_name MyClass           # ✗ class_name

# 正确
var x = 5                   # ✓
func f():                   # ✓
var arr = []                # ✓
const Script = preload("res://scripts/xxx.gd")  # ✓
```

**CanvasLayer 内所有动态创建的 Control 必须加 font override**：
```gdscript
label.add_theme_font_override("font", ThemeDB.fallback_font)
```

---

## 执行顺序总结

```
Step 1: 创建 scripts/ui_theme.gd（全局设计系统）
Step 2: 更新 game_manager.gd _setup_global_theme()
Step 3: 测试——启动游戏确认主菜单按钮样式生效
        测试命令: Godot_v4.6.1-stable_win64_console.exe --headless -s test_script.gd

然后逐个重构（每完成一个就 git commit）：
  P0: 统一弹窗模式（先在 world_map 的一个面板上试点）
  P1: go_board 右侧面板
  P2: practice 塔选择
  P3: qihun_tower 楼层列表
  P4: world_map 个人主页
  P5: world_map 地图交互
  P6: game_result 优化
```

**每次改动后必须**：
1. 用 `Godot_v4.6.1-stable_win64_console.exe --headless` 检查无 parse error
2. 更新 `CLAUDE.md` 相关章节
3. git commit 保存

---

## 风格参考

目标是 **"精致的水墨文房"** 感：
- 宣纸色底 + 淡墨边框 = 纸张感
- 圆角卡片 + 微阴影 = 层次感
- 统一字号体系 = 排版感
- 稀有度色带 = 品质区分
- 充足留白 + 合理间距 = 呼吸感

避免：
- 高饱和度色块（破坏水墨感）
- 过多装饰边框（保持简洁）
- 文字密密麻麻（留白很重要）
- 不同场景不同风格（全局统一）
