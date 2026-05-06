# GoRPG 游戏开发交接文档

> 给新 Claude 会话的完整上下文。本窗口专注游戏开发，另一个窗口在跑模型训练。

---

## 一、项目概况

**棋魂寻道 (GoRPG)** — Godot 4.6.1 水墨风围棋RPG，玩家穿越明清遇古代棋圣。

- **项目路径**: `C:\Users\ykgong\PhD\FightForIt\GoGame_Godot\`
- **引擎**: Godot 4.6.1 (GL Compatibility), 1280×720
- **必读**: `GoGame_Godot/CLAUDE.md` — 包含所有编码规范、视觉风格、场景流程、KataGo集成细节

## 二、已实现章节 (12章 + 教程)

```
ch1(过百龄9x9) → ch2(徐星友9x9) → ch2_boss(残局) → ch2_danghu(血泪篇19x19×10局)
  → ch2_kangxi(木兰围场) → ch3(当湖十局19x19×5局) → ch3_qianlong(控分和棋)
  → ch3_search(狱中对弈) → ch3_yubi(人字占点) → ch3_japan_triple(车轮战1v3)
  → ch3_japan(中日Boss战19x19) → ch4(模仿棋)
```

### 游戏模式
| 模式 | 说明 | 使用章节 |
|------|------|----------|
| 棋魂模式 | AI代下，玩家关键时刻介入 | ch1~ch3 等 |
| 手动模式 | 玩家全程操控 | 多个章节 |
| 残局 | 找唯一神之一手 | ch2_boss |
| 当湖/血泪 | 复现古谱N手后接管 | ch2_danghu, ch3 |
| 控分 | 必须让皇帝赢1-5目 | ch3_qianlong |
| 人字占点 | 占7/10特定点+赢 | ch3_yubi |
| 车轮战 | 3盘9x9同屏 | ch3_japan_triple |
| 模仿棋 | 前5-8手镜像 | ch4 |

### 已实现功能
- 264道死活题 + 棋魂成长系统(10级属性加点)
- 19个成就
- 3档存档 + SGF棋谱保存/回放
- 音效系统(8 SFX + 3 BGM古琴合成曲)
- 水墨风世界地图

## 三、关键文件

| 文件 | 作用 |
|------|------|
| `scripts/game_manager.gd` | 全局单例(~2000行): 存档、章节管理、音频、主题 |
| `scripts/go_game.gd` | 围棋规则引擎: 落子、提子、计分 |
| `scripts/katago_engine.gd` | KataGo GTP通信: 落子、分析、人类模拟 |
| `scripts/story_data.gd` | 章节数据定义(12章对话、难度、特殊模式) |
| `scripts/problem_data.gd` | 死活题加载 + 棋魂属性 |
| `scripts/achievement_data.gd` | 成就系统 |
| `scenes/go_board/go_board.gd` | 棋盘渲染 + 所有游戏模式逻辑(~3000行) |
| `scenes/world_map/world_map.gd` | 世界地图 + 章节选择 |
| `scenes/triple_board/triple_board.gd` | 车轮战场景 |
| `scenes/result/game_result.gd` | 结果画面 |
| `scenes/story/intro.gd` | 打字机对白系统 |

## 四、编码铁律 (Godot 4.6.1)

1. **禁止类型注解**: 不用 `var x: int`、`func f() -> void`、`Array[int]`、`:=`
2. **禁止 class_name**: 用 `const Script = preload("res://path.gd")`
3. **字体**: LXGW WenKai Lite，动态控件必须 `add_theme_font_override("font", ThemeDB.fallback_font)`
4. **颜色**: 宣纸白背景 `Color(0.95, 0.96, 0.94)`, 深墨色文字 `Color(0.2, 0.18, 0.15)`
5. **按钮**: 暗色背景 `Color(0.15, 0.17, 0.2)` + 浅色字 `Color(0.88, 0.92, 0.9)`
6. **CanvasLayer 会打破主题继承** → 显式设 theme_override
7. **KataGo**: GTP协议，`OS.execute_with_pipe()` 启动，reader线程无Mutex
8. **认输=Vector2i(-2,-2), 虚手=Vector2i(-1,-1)**

## 五、模型训练进展 (另一个窗口在跑)

正在为7位中国古代棋手训练独立KataGo风格模型:

| 棋手 | 棋谱数 | 状态 |
|------|--------|------|
| 施襄夏 | 212 | 训练中(writetrainingdata) |
| 范西屏 | 195 | 排队 |
| 程兰如 | 132 | 排队 |
| 陈子仙 | 125 | 排队 |
| 黄龙士 | 120 | 排队 |
| 徐星友 | 117 | 排队 |
| 梁魏今 | 106 | 排队 |

- 训练脚本: `katago_train/organize_and_train.py --train-all`
- 日志: `katago_train/train_all.log`
- 产出: `katago_train/exported_players/katago-{棋手名}.bin.gz`
- 基座模型: `b18c384nbt-humanv0-nometa.ckpt`, lr_scale=0.1, batch=32, max 50 epochs
- 训练完成后，每个NPC可用对应棋手的个人模型，而非通用古棋模型

## 六、待实现功能 (roadmap)

详见 memory 中的 `gorpg_roadmap.md`:
- 难度调整UI (让玩家微调AI强度)
- 更丰富的棋谱分析
- 在线登录+云存档 (远期)

### 当前状态

所有12章 + 教程均已实现（包括车轮战 ch3_japan_triple）。
后续功能由用户指定，按需开发。

## 七、故事素材来源

### GoGoD 数据库 (`katago_train/gogod_ancient/`)
- **`GameData.txt`** (18MB, 136K行) — 每局棋的英文注释，包含历史背景故事、对局评价、轶事
  - 搜索棋手英文名即可找到相关故事 (如 `grep "Hu Tietou" GameData.txt`)
  - 格式: 每局一段，含对局双方、年代、事件、评注
- **`NamesXML.xml`** (3.4MB) — 5000位棋手传记词典
  - 包含: 姓名、国籍(`pref=CN/JP`)、生卒年、出身地、师承、生平简介
  - 搜索: `<name>棋手名</name>` 或 `pref="CN"` 筛选中国棋手
- **`index.csv`** — 4943局古代棋谱索引 (文件名、黑白方、年代、结果)
- **`players.txt`** — 所有棋手按对局数排名

### 已知有趣故事 (已调研过但尚未入游戏)
- **胡铁头**: 以头碰墙闻名，与人下彩棋(赌棋)，每被吃一子付钱。GameData.txt有相关记载
- **过百龄**: 拒绝权臣严嵩之子的招揽，保持棋品独立
- **周懒予**: 下棋时一边看书，对手等得不耐烦
- **周小松**: 与曾国藩下棋，曾连输不服，周答"中堂大人治国有方，弈棋非其所长"
- **日本棋手**: GoGoD有大量本因坊秀策(440局)、秀和(604局)、道策(160局)等传记和对局故事

### 网络资源
- 101weiqi.com — 有古谱和棋手介绍
- 飞扬围棋网 (flygo.net) — 古棋专栏（偶尔宕机）

## 八、下一步开发计划

### 日本副本 (新章节)
- 利用GoGoD中丰富的日本棋手数据 (秀策440局、秀和604局、道策160局等)
- 模型训练也包含了日本棋手 (另一个窗口的 `organize_by_player.py` 已整理了6位日本棋手的SGF)
- 故事素材: NamesXML.xml 中有详细日本棋手传记

### 胡铁头彩棋 (新章节/特殊模式)
- 历史典故: 胡铁头与人下彩棋，每被吃一子就付钱
- 玩法设想: 引入"赌注"机制，吃子=赚金币，被吃=扣金币
- 需要在 GameData.txt 中搜索 "Hu Tietou" 获取更多细节

---

## 快速上手指令

```
# 读必读文件
Read GoGame_Godot/CLAUDE.md
# 如需了解某个场景，直接读对应 .gd 文件
```
