# GoRPG UI 视觉统一重构计划

> 给 Claude Code 窗口的执行指南。
> **前置条件**: 代码结构重构(REFACTOR_PLAN.md Phase 0~3.1)已完成。
> 本计划目标: 让所有 UI 组件统一使用 `ui_theme.gd` 的常量和工厂方法，消除硬编码。

## 现状分析

`scripts/ui_theme.gd` (300行) 已创建，提供调色板常量、字号常量、StyleBox/组件工厂方法。
但**整个项目没有一个文件在用它**（除 card_select_popup.gd 有1处引用）。

硬编码统计:
```
文件                          Color()  手动UI创建  行数
────────────────────────────  ───────  ─────────  ────
scenes/ui/card_panel.gd        114       —       2271
scenes/ui/backpack_panel.gd     55       —       1196
scenes/ui/card_select_popup.gd  50       —        973
scenes/ui/gacha_panel.gd        42       —        479
scenes/ui/shop_panel.gd         29       —        678
scenes/ui/friend_panel.gd       24       —        682
scenes/ui/profile_panel.gd      11       —        357
scenes/ui/achievement_panel.gd   9       —        121
scenes/ui/quest_panel.gd         9       —        121
scenes/ui/record_browser.gd      5       —        150
─ scenes/ui/ 合计 ─            348              7028

scenes/world_map/world_map.gd  113      136      1721
scenes/go_board/go_board.gd     90      141      2780
scenes/arena/arena.gd          110       13      1610
scenes/qihun_tower/qihun_tower  95       13      1308
scenes/practice/practice.gd     46       25       875
scenes/oshirogo/oshirogo.gd     45       38       832
scenes/tutorial/tutorial.gd     35       23       513
scenes/pvp_lobby/pvp_lobby.gd   25        2       503
scenes/result/game_result.gd    28       50       990
scenes/triple_board/triple_..   31        9       810
scenes/leaderboard/leaderbo..   19        0       319
scenes/main_menu/main_menu.gd   14       41       402
scenes/replay/replay_viewer.gd   9       15       328
─ 其他场景合计 ─               660      506
```

_draw() 调用统计: draw_string 292次, draw_rect 129次, draw_circle 79次, draw_line 61次。
这些在 Node2D 场景中用于程序化渲染，**不在本次重构范围**（颜色常量化可选）。

---

## Phase 0 (必做): 项目目录清理

REFACTOR_PLAN.md Phase 0.0 尚未执行。这些文件现在已经在 git repo 里了，需要清理。

### 0.1 删除临时实验脚本

20 个根目录下的 Python 实验脚本全部无用，删除：
```
exp_debug_filter.py  exp_filtered.py   exp_filtered2.py  exp_filtered3.py
exp_filtered_fast.py exp_filtered_fast2.py  exp_filtered_fixed.py
exp_raw_test.py ~ exp_raw_test10.py (10个)
exp_verify.py  exp_visits.py  exp_visits2.py  exp_visits_gpu.py
```

### 0.2 删除多余文件
```
GoRPG.zip              ← 已有导出产物，不需要
```

### 0.3 工具脚本移入 `tools/`
```
check_tsumego.py       ← 根目录 → tools/
data/_analyze_pairs.py ← data/ → tools/data/
data/_check_numbering.py
data/_check_skips.py
data/_fix_by_position.py
```
> 注：`generate_bgm.py`/`generate_sounds.py`/`generate_tsumego.py` 如果已在 `tools/` 则跳过。

### 0.4 文档集中到 `docs/`
```
GAME_DEV_BRIEFING.md   ← 根目录 → docs/  (如果还没有的话)
```
> CLAUDE.md、REFACTOR_PLAN.md、UI_VISUAL_PLAN.md 留根目录。

### 验证 & Commit
```bash
Godot_v4.6.1-stable_win64_console.exe --headless --quit
```
确认无 parse error → `git add -A && git commit -m "Phase 0: 清理项目目录结构"`

---

## Phase A (必做): 修正 UITheme 颜色常量

### 问题
UITheme 中的颜色值和 `CLAUDE.md` / 项目实际使用的不一致。

### A.1 修正现有常量

| 常量 | UITheme 当前值 | CLAUDE.md / 实际值 | 操作 |
|------|--------------|-------------------|------|
| `TEXT_TITLE` | `Color(0.35, 0.25, 0.10)` | `Color(0.45, 0.32, 0.12)` | 改为实际值 |
| `CLR_VICTORY` | `Color(0.12, 0.52, 0.18)` | `Color(0.1, 0.55, 0.15)` | 改为实际值 |
| `CLR_DEFEAT` | `Color(0.65, 0.15, 0.15)` | `Color(0.7, 0.15, 0.15)` | 改为实际值 |
| `CLR_GOLD` | `Color(0.62, 0.48, 0.12)` | `Color(0.6, 0.45, 0.1)` | 改为实际值 |

### A.2 新增缺失常量

项目中高频使用但 UITheme 缺少的颜色:

```gdscript
# 在 TEXT_SECONDARY 后面添加
const TEXT_MEDIUM    = Color(0.3, 0.28, 0.22)       # 中等墨色（38次）
const TEXT_DARK_INK  = Color(0.15, 0.12, 0.08)      # 浓墨/回合提示（30次）
const TEXT_NPC       = Color(0.5, 0.35, 0.15)        # NPC对白暖棕（9次）

# 在 CLR_ACCENT 后面添加
const CLR_MODE       = Color(0.15, 0.45, 0.2)        # 模式标签深绿（20次）
const CLR_INTERVENE  = Color(0.2, 0.25, 0.55)        # 介入标签深靛蓝
const CLR_WARNING    = Color(0.6, 0.2, 0.15)         # 警告/提示深橙（17次）
const CLR_ERROR      = Color(0.7, 0.15, 0.1)         # 错误红（13次）
const CLR_SPIRIT     = Color(0.5, 0.2, 0.65)         # 精魄紫色（6次，card/backpack/gacha）
const CLR_PRICE      = Color(0.55, 0.4, 0.18)        # 价格金色（6次，shop/gacha）

# 在 BG_SELECTED 后面添加
const BG_PANEL_ALT   = Color(0.94, 0.94, 0.93)      # 备选面板底色（20次）
const BG_SECTION     = Color(0.9, 0.89, 0.87)        # 区块底色（10次）
const BG_RARITY_PURPLE = Color(0.95, 0.92, 0.97)     # 紫卡底色（8次）
const BG_RARITY_GREEN  = Color(0.92, 0.96, 0.92)     # 绿卡底色（7次）
const BG_RARITY_BLUE   = Color(0.92, 0.94, 0.97)     # 蓝卡底色（7次）
const BG_RARITY_GOLD   = Color(0.97, 0.95, 0.91)     # 金卡底色（7次）

# 在 BORDER_DARK 后面添加
const BORDER_HIGHLIGHT = Color(0.87, 0.72, 0.47)     # 高亮/金色边框（8次）
```

### A.3 新增工厂方法

```gdscript
# _tier_bg dict 在 5 个文件中重复（card_select_popup, gacha_panel, card_panel, backpack_panel, go_board）
# 统一为此方法，各文件删除自己的 _tier_bg / _tier_bg_map dict
# 注意: rarity 和 tier 参数用的是同一套 key ("white"/"green"/"blue"/"purple"/"gold")
static func get_rarity_bg_color(rarity):
    match rarity:
        "green": return BG_RARITY_GREEN
        "blue": return BG_RARITY_BLUE
        "purple": return BG_RARITY_PURPLE
        "gold": return BG_RARITY_GOLD
        _: return BG_CARD  # white 和默认
```

### A.4 检查 `_setup_global_theme()` 剩余硬编码

`game_manager.gd` 的 `_setup_global_theme()` 已大部分使用 UITheme（Button StyleBox、字号、Label 颜色等）。
检查是否还有漏掉的硬编码 Color（如 `Color(0.5, 0.48, 0.45)` 禁用文字色），如有则替换为 UITheme 常量或新增常量。
> `Color(1, 1, 1)` 纯白和 `Color(0, 0, 0)` 纯黑保留不动。

### A.5 修正 make_close_button() 匹配实际代码

`UITheme.make_close_button()` 和 10 个文件中的 `_add_close_x()` 样式不一致。
以 `_add_close_x()` 为准（10 个文件一致），修改 `make_close_button()`:

```gdscript
static func make_close_button(callback):
    var btn = Button.new()
    btn.text = "✕"                                          # 改: "X" → "✕"
    btn.add_theme_font_override("font", ThemeDB.fallback_font)
    btn.add_theme_font_size_override("font_size", 18)       # 改: FONT_BODY(16) → 18
    btn.add_theme_color_override("font_color", TEXT_MEDIUM)  # 改: TEXT_SECONDARY → TEXT_MEDIUM
    btn.add_theme_color_override("font_hover_color", CLR_ERROR)
    var s_normal = StyleBoxFlat.new()
    s_normal.bg_color = Color(0, 0, 0, 0)
    s_normal.set_content_margin_all(0)                       # 改: SPACING_XS → 0
    btn.add_theme_stylebox_override("normal", s_normal)
    var s_hover = StyleBoxFlat.new()
    s_hover.bg_color = Color(0.7, 0.15, 0.1, 0.15)          # 改: alpha 0.12 → 0.15
    s_hover.set_corner_radius_all(RADIUS_S)
    s_hover.set_content_margin_all(0)                        # 改: SPACING_XS → 0
    btn.add_theme_stylebox_override("hover", s_hover)
    btn.add_theme_stylebox_override("pressed", s_hover)      # 改: s_normal → s_hover
    btn.custom_minimum_size = Vector2(32, 32)
    btn.pressed.connect(callback)
    return btn
```

### 验证
修改后运行 `Godot_v4.6.1-stable_win64_console.exe --headless --quit` 确认无 parse error。

---

## Phase B (必做): scenes/ui/ 面板全面改用 UITheme

### 通用规则

每个文件按以下步骤改造:

**Step 1** — 文件顶部加 preload（如果还没有）:
```gdscript
const UITheme = preload("res://scripts/ui_theme.gd")
```

**Step 2** — 颜色替换映射表（从左到右替换）:

| 硬编码 Color | → UITheme 常量 |
|---|---|
| `Color(0.95, 0.96, 0.94)` | `UITheme.BG_XUAN` |
| `Color(0.97, 0.95, 0.92, 0.97)` | `UITheme.BG_PANEL` |
| `Color(0.99, 0.97, 0.94)` | `UITheme.BG_CARD` |
| `Color(0.94, 0.94, 0.93)` | `UITheme.BG_PANEL_ALT` |
| `Color(0.9, 0.89, 0.87)` | `UITheme.BG_SECTION` |
| `Color(0, 0, 0, 0.45)` | `UITheme.BG_OVERLAY` |
| `Color(0.45, 0.32, 0.12)` | `UITheme.TEXT_TITLE` |
| `Color(0.2, 0.18, 0.15)` | `UITheme.TEXT_PRIMARY` |
| `Color(0.3, 0.28, 0.22)` | `UITheme.TEXT_MEDIUM` |
| `Color(0.45, 0.42, 0.36)` | `UITheme.TEXT_SECONDARY` |
| `Color(0.15, 0.12, 0.08)` | `UITheme.TEXT_DARK_INK` |
| `Color(0.5, 0.35, 0.15)` | `UITheme.TEXT_NPC` |
| `Color(0.88, 0.92, 0.9)` | `UITheme.TEXT_INVERSE` |
| `Color(0.6, 0.45, 0.1)` | `UITheme.CLR_GOLD` |
| `Color(0.1, 0.55, 0.15)` | `UITheme.CLR_VICTORY` |
| `Color(0.7, 0.15, 0.15)` | `UITheme.CLR_DEFEAT` |
| `Color(0.15, 0.45, 0.2)` | `UITheme.CLR_MODE` |
| `Color(0.6, 0.2, 0.15)` | `UITheme.CLR_WARNING` |
| `Color(0.7, 0.15, 0.1)` | `UITheme.CLR_ERROR` |
| `Color(0.15, 0.17, 0.2)` | 按钮底色，用 `UITheme.make_ink_button()` 替代整段 |
| `Color(0.87, 0.72, 0.47)` | `UITheme.BORDER_HIGHLIGHT` |
| `Color(0.5, 0.2, 0.65)` / `Color(0.55, 0.2, 0.7)` / `Color(0.45, 0.2, 0.65)` | `UITheme.CLR_SPIRIT` |
| `Color(0.55, 0.4, 0.18)` | `UITheme.CLR_PRICE` |

**近似匹配**（颜色值相近但不完全一致的也替换）:
| 硬编码 Color | 最近 UITheme 常量 | 说明 |
|---|---|---|
| `Color(0.4, 0.38, 0.32)` | `UITheme.TEXT_MEDIUM` | 偏暖中灰 → 统一为中等墨色 |
| `Color(0.4, 0.38, 0.35)` | `UITheme.TEXT_MEDIUM` | 同上 |
| `Color(0.5, 0.48, 0.42)` | `UITheme.TEXT_SECONDARY` | 淡墨 |
| `Color(0.55, 0.5, 0.4)` | `UITheme.TEXT_SECONDARY` | 淡墨 |
| `Color(0.4, 0.3, 0.2)` | `UITheme.TEXT_TITLE` | 标题墨色变体 |
| `Color(0.3, 0.22, 0.1)` | `UITheme.TEXT_TITLE` | 标题墨色变体 |
| `Color(0.6, 0.55, 0.45)` | `UITheme.TEXT_HINT` | 提示色 |
| `Color(0.45, 0.4, 0.3)` | `UITheme.TEXT_MEDIUM` | 中等墨色变体 |
| `Color(0.5, 0.45, 0.35)` | `UITheme.TEXT_SECONDARY` | 次要文字变体 |
| `Color(0.95, 0.95, 0.92)` | `UITheme.BG_XUAN` | 宣纸底色变体 |
| `Color(0.82, 0.8, 0.76)` | `UITheme.BG_SELECTED` | 选中色变体 |
| `Color(0.2, 0.3, 0.6)` | `UITheme.CLR_ACCENT` | 靛蓝变体 |
| `Color(0.45, 0.2, 0.65)` | `UITheme.RARITY_PURPLE` | 紫色 |

**Step 3** — 工厂方法替换:

把手动创建 Label + 设字体/字号/颜色的模式:
```gdscript
# 替换前 (3-5行):
var label = Label.new()
label.text = "标题"
label.add_theme_font_override("font", ThemeDB.fallback_font)
label.add_theme_font_size_override("font_size", 24)
label.add_theme_color_override("font_color", Color(0.45, 0.32, 0.12))

# 替换后 (1行):
var label = UITheme.make_title_label("标题")
```

把手动创建 Button + 设墨色样式的模式:
```gdscript
# 替换前 (10+行):
var btn = Button.new()
btn.text = "确认"
btn.add_theme_font_override("font", ThemeDB.fallback_font)
btn.add_theme_font_size_override("font_size", 16)
btn.add_theme_color_override("font_color", Color(0.88, 0.92, 0.9))
var normal_style = StyleBoxFlat.new()
normal_style.bg_color = Color(0.15, 0.17, 0.2)
# ... hover, pressed, disabled styles ...
btn.pressed.connect(callback)

# 替换后 (1行):
var btn = UITheme.make_ink_button("确认", callback)
```

把手动创建 StyleBoxFlat 面板底色的模式:
```gdscript
# 替换前 (6+行):
var panel_style = StyleBoxFlat.new()
panel_style.bg_color = Color(0.97, 0.95, 0.92, 0.97)
panel_style.set_corner_radius_all(12)
panel_style.border_color = Color(...)
# ...

# 替换后 (1行):
var panel_style = UITheme.make_panel_style()
```

**Step 4** — 消除重复辅助函数:

以下函数在多个文件中逐行重复，全部删除并改用 UITheme：

| 重复函数 | 出现文件数 | 替换为 |
|---------|-----------|--------|
| `_add_close_x()` | **10个文件** (shop/gacha/achievement/quest/record/card/backpack/profile/friend/world_map) | `UITheme.make_close_button(callback)` + 保留定位代码(见下方说明) |
| `_make_light_panel_style()` | 3个文件 (card/backpack/profile) | `UITheme.make_panel_style()` |
| `_make_detail_popup()` | 3个文件 (shop/card/backpack) | `UITheme.make_overlay_bg()` + `UITheme.make_panel_style()` 组合 |
| `_tier_bg` / `_tier_bg_map` dict | 5个文件 (card_select/gacha/card/backpack/go_board) | `UITheme.get_rarity_bg_color(rarity)` |

`_add_close_x()` 替换说明:
```gdscript
# 替换前: _add_close_x(panel, _close)
# 替换后:
var close_btn = UITheme.make_close_button(_close)
close_btn.position = Vector2(panel.custom_minimum_size.x - 48, 4)
panel.add_child(close_btn)
```
注意: `UITheme.make_close_button()` 只创建按钮，定位和 add_child 仍需在调用方写。
删除文件中的 `func _add_close_x(...)` 函数定义。

**Step 5** — 稀有度颜色统一:
```gdscript
# 边框/文字稀有度色:
color = UITheme.get_rarity_color(rarity)

# 背景稀有度色:
bg_color = UITheme.get_rarity_bg_color(rarity)

# _tier_bg dict 替换:
# 替换前: var bg = _tier_bg.get(tier, Color(...))
# 替换后: var bg = UITheme.get_rarity_bg_color(tier)
```

**注意事项**:
- **精确匹配**: 纯变量替换，视觉效果完全不变
- **近似匹配**: 会有轻微色差（目的是统一风格），这是预期行为。但如果某个颜色明显是刻意与标准色不同（如 alpha 通道不同、特殊用途如"敌方红框"），保留原值不替换
- `Color(0, 0, 0, 0)` 是透明色，保留原样不替换
- `Color(1, 1, 1)` / `Color(0, 0, 0)` 等纯黑白保留原样
- `Color(0.7, 0.15, 0.1, 0.15)` 这种带自定义 alpha 的，不要替换（alpha 不同于常量定义的值）

### B.1 — B.10 逐文件改造

按文件大小从小到大，先改简单的练手:

| 编号 | 文件 | Color数 | 优先级 |
|------|------|---------|--------|
| B.1 | record_browser.gd | 5 | 最简单，热身 |
| B.2 | achievement_panel.gd | 9 | 简单 |
| B.3 | quest_panel.gd | 9 | 简单 |
| B.4 | profile_panel.gd | 11 | 简单 |
| B.5 | friend_panel.gd | 24 | 中等 |
| B.6 | shop_panel.gd | 29 | 中等 |
| B.7 | gacha_panel.gd | 42 | 中等 |
| B.8 | card_select_popup.gd | 50 | 较大，含拖拽逻辑不要碰 |
| B.9 | backpack_panel.gd | 55 | 较大 |
| B.10 | card_panel.gd | 114 | 最大，最复杂 |

**每个文件改完后**:
1. 运行 `Godot_v4.6.1-stable_win64_console.exe --headless --quit` 确认无 parse error
2. `git add` + `git commit` （提交信息: `Phase B.X: xxx_panel.gd 改用 UITheme`）

### 特别注意

**card_select_popup.gd (B.8)**:
- 含 `force_drag()` + `gui_input` 拖拽逻辑，不要碰这部分代码
- 只替换颜色和 Label/Button/StyleBox 创建

**card_panel.gd (B.10)**:
- 114 处 Color，但很多是 `_build_attr_bar()` 中属性条的渐变色，这些是功能性颜色，按映射表能对上的就替换，对不上的保留
- 拖拽相关代码（`_drop_card_on_slot` 等）不要碰逻辑

**backpack_panel.gd (B.9)**:
- 装备详情弹窗中有按稀有度显示不同底色，用 `UITheme.get_rarity_bg_color()` 和 `UITheme.get_rarity_color()` 统一

---

## Phase C (建议做): 主场景 Control 节点改用 UITheme

范围: `world_map.gd` 和 `go_board.gd` 中通过代码创建的 Label/Button/StyleBox 节点。
**不改** `_draw()` 中的 draw_string/draw_rect 调用（那些是程序化渲染，有自己的坐标和布局逻辑）。

### C.1 world_map.gd (113 Color, 136 manual UI)

1. 加 `const UITheme = preload("res://scripts/ui_theme.gd")`
2. 替换所有 `Label.new()` + `add_theme_*` 模式为 `UITheme.make_title_label()` / `make_body_label()` / `make_caption_label()`
3. 替换所有 `Button.new()` + 墨色样式为 `UITheme.make_ink_button()`
4. 替换所有 `StyleBoxFlat.new()` 面板样式为 `UITheme.make_panel_style()` / `make_card_style()`
5. 替换颜色常量（同 Phase B 映射表）
6. `_draw()` 中的 Color 保留不动

### C.2 go_board.gd (90 Color, 141 manual UI)

1. 加 `const UITheme = preload("res://scripts/ui_theme.gd")`
2. `_build_right_panel_ui()` 中的 Label 创建改用工厂方法
3. 棋盘渲染颜色（棋子、星位、坐标、领地等）**保留不动**
4. 右侧面板按钮改用 `UITheme.make_ink_button()`
5. 对弈信息标签颜色替换

**不要碰的区域**:
- `_draw()` 中的棋盘/棋子渲染代码
- KataGo 通信相关代码
- 猜先/残局/模仿棋等特殊模式逻辑

### 验证
每个文件改完后 headless 测试 + git commit。

---

## Phase D (可选): 其他场景颜色常量化

只替换 Color 常量，不改代码结构。按工作量排序:

| 文件 | Color数 | 主要内容 |
|------|---------|---------|
| arena.gd | 110 | 大量 _draw() 渲染，只改 Control 部分 |
| qihun_tower.gd | 95 | 同上 |
| practice.gd | 46 | 解题界面 |
| oshirogo.gd | 45 | 锦标赛界面 |
| tutorial.gd | 35 | 教学关 |
| triple_board.gd | 31 | 车轮战 |
| game_result.gd | 28 | 结果页 |
| pvp_lobby.gd | 25 | PvP大厅 |
| leaderboard.gd | 19 | 排行榜 |
| main_menu.gd | 14 | 主菜单 |
| replay_viewer.gd | 9 | 回放 |

每个文件:
1. 加 `const UITheme = preload("res://scripts/ui_theme.gd")`
2. 按映射表替换能对上的 Color
3. `_draw()` 中的渲染颜色只替换通用色（文字、背景），场景特有色保留
4. headless 测试 + commit

---

## Phase E (建议做): 共用 UI 组件提取

Phase B/C 完成后，多个文件中仍有结构相同的 UI 构建代码。提取为 UITheme 工厂方法进一步减少重复。

### E.1 提取 `UITheme.make_card_tile()`

卡牌瓷砖（缩略卡片）在以下文件中各有一份实现：
- `card_panel.gd` → `_make_card_tile()` (line ~1396, ~130行)
- `card_select_popup.gd` → `_make_card_tile()` (line ~784, ~90行)

两者功能相同：创建一个 PanelContainer，显示卡名/稀有度边框/等级/属性条缩略/已装备标记。

**操作**：
1. 在 `ui_theme.gd` 新增 `static func make_card_tile(card, level, owned, is_equipped, is_selected)`
2. 以 `card_panel.gd` 版本为基准（更完整），合并 `card_select_popup.gd` 版本的差异
3. 两个文件中的 `_make_card_tile()` 调用全部改为 `UITheme.make_card_tile()`
4. 删除两个文件中的 `_make_card_tile()` 函数定义

### E.2 提取 `UITheme.make_attr_bar()`

属性条（5项能力的单条渲染）在以下文件中重复：
- `card_panel.gd` → `_build_attr_bar()` (line ~1337, ~50行, 被调用3次)
- `card_select_popup.gd` → `_build_attr_bar()` (line ~874, ~50行, 被调用1次)

两者功能相同：创建一行 HBox（属性名 + 实色条 + 半透明装备条 + 数值）。

**操作**：
1. 在 `ui_theme.gd` 新增 `static func make_attr_bar(parent, attr_key, base_val, equip_bonus, bar_w, bar_h, font_size)`
2. 两个文件的 `_build_attr_bar()` 调用改为 `UITheme.make_attr_bar()`
3. 删除两个文件中的 `_build_attr_bar()` 函数定义

**注意**：
- `go_board.gd` 的 `_draw_power_comp()` 和 `qihun_tower.gd` 的属性条渲染都在 `_draw()` 中用 `draw_rect`/`draw_string` 实现，属于程序化渲染，**不在此处统一**（它们不是 Control 节点）
- 只统一 Control 节点版本（card_panel + card_select_popup）

### 验证 & Commit
每个子步骤完成后 headless 测试 + `git commit`。

---

## 优先级总结

| Phase | 内容 | 优先级 | 预估改动量 |
|-------|------|--------|-----------|
| 0 | 项目目录清理 | **必做** | 删除20+文件，移动5+文件 |
| A | 修正 UITheme 常量 | **必做** | ~30 行改动 |
| B.1-B.4 | 4个简单面板 | **必做** | ~34 处 Color |
| B.5-B.7 | 3个中等面板 | **必做** | ~95 处 Color |
| B.8-B.10 | 3个复杂面板 | **必做** | ~219 处 Color |
| C | world_map + go_board | **建议做** | ~203 处 Color + 277 处 manual UI |
| D | 其他 11 个场景 | **可选** | ~457 处 Color |
| E | card_tile + attr_bar 组件提取 | **建议做** | 2个文件各删50-130行，ui_theme +180行 |

**执行顺序**: 0 → A → B.1 → B.2 → ... → B.10 → E → C.1 → C.2 → D（按编号顺序）
> E 放在 B 之后、C 之前，因为 E 只涉及 scenes/ui/ 文件（已完成 UITheme 迁移），且提取后 C 阶段可以直接用 `UITheme.make_card_tile()`。

每完成一个 Phase 都要:
1. `Godot_v4.6.1-stable_win64_console.exe --headless --quit` 测试
2. `git commit`
3. 更新 `CLAUDE.md` 中相关文件行数（如果变化显著）
