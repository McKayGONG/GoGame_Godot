# CLAUDE.md - GoRPG 项目开发指南

## 项目概述

围棋 RPG 游戏《棋魂寻道》。Godot 4.6 + KataGo AI。
玩家扮演一个"学棋的孩子"，在棋魂的辅助下穿越明清围棋鼎盛时代，与历代名家对弈。
叙事原则: 玩家始终以自己身份参与（不"化身"历史人物），由历史人物以知音、学生、举荐等方式引入剧情。
货币单位: 银两（内部变量名 `gold`/`add_gold` 保持不变）。

## 游戏架构

### 场景流转
主菜单(存档选择) → [新游戏: 打字机开场白] → 水墨地图(world_map) → 对白场景(intro) → [ch1首次: 教学关(过百龄)] → 棋盘(选卡弹窗→对弈) → 结果 → 对白(post) → 水墨地图
日本副本: 水墨地图 → "东渡扶桑"传送门 → 日本地图(japan_map) → 对白 → 棋盘 → 结果 → 日本地图

### 章节系统 & 难度曲线
- ch1: 过百龄 (9x9, 15k, 战力10) — 含教学关(可跳过)
- ch2: 徐星友 (9x9, 10k, 战力20)
- ch2_boss: 黄龙士残局 (9x9, 残局模式) — 侧线，不影响主线解锁
- ch2_danghu: 血泪篇 · 黄龙士让三子 (19x19, 5k→3d梯度, 战力30-50) — 赢3局解锁ch3
- ch3: 范西屏/施襄夏 (19x19, 1k→5d梯度, 战力40-70) — 二选一 + 当湖十局(赢5局)
- ch2_kangxi: 康熙与仁福 (19x19, 10k, 战力25) — 分支选择：全力/示弱
- ch3_qianlong: 乾隆与施襄夏 (9x9, 15k, 战力15) — 控分模式：让皇帝赢1-5目
- ch3_search: 乾隆寻范西屏 (19x19, 1d, 战力50) — 长叙事+正常对弈
- ch3_yubi: 范西屏御前大胜 (9x9, 10k, 战力15) — "人"字占点模式 + 赢后三选一对话
- ch3_japan_triple: 中日对决·车轮战 (9x9×3盘, 1k/2d/3d, 战力40-70) — 同屏三盘棋+读秒，赢2/3局通关
- ch3_japan: 施襄夏中日对决 (19x19, 3d, 战力70) — Boss战
- ch4: 你的棋魂 (9/13/19可选, 使用玩家棋魂等级, 天元开局+模仿棋手动→棋魂)
- ch_gambling: 扬州彩棋馆 · 胡铁头 — 可重复赌棋副本，4档难度(街边棋客/茶馆高手/胡铁头让二子/分先)，每吃一子赚/赔银两

**日本副本 (东渡扶桑篇)** — ch3_japan通关后解锁，独立 japan_map 场景:
- jp1: 本因坊道策 (19x19, 3d, 战力70) — 棋圣之邀
- jp2: 本因坊丈和 (19x19, 3d, 战力75) — 名人之争·血吐之局
- jp3: 幻庵因碩 (19x19, 2d, 战力60) — 渡海之梦
- jp4: 本因坊秀策 (19x19, 5d, 战力85) — 不败传说，玩家执白
- jp5: 吴清源 (19x19, 7d, 战力100) — 隐藏BOSS，超越时空

解锁链: ch1 → ch2 → ch2_danghu (+ ch2_boss侧线) → ch2_kangxi → ch3 → ch3_qianlong → ch3_search → ch3_yubi → ch3_japan_triple → ch3_japan → ch4
侧线: ch1 → ch_gambling (可重复)
日本链: ch3_japan → jp1 → jp2 → jp3 → jp4 → jp5
日本主线: jp5 → jp_oshirogo (御城碁锦标赛, 首次夺冠=通关, 之后可重复)

### 战力系统 (0-100)
统一的 power 数值系统，humanSL profile 映射:
`preaz_15k=10, preaz_10k=20, preaz_5k=30, preaz_1k=40, preaz_1d=50, preaz_3d=70, preaz_5d=85, preaz_9d=100`

多局章节使用 `danghu_difficulties` 数组实现逐局难度梯度。
Ch4 使用 `use_qihun_difficulty=true`，NPC难度 = 玩家棋魂等级。

**NPC五项能力值**: 每个主线NPC有个性化的5项属性(布局/中盘/官子/计算/灵性)，基于历史人物特点设计。
- 非梯度章节: `story_data.gd` 中直接设 `"attrs"` dict，`_get_npc_attrs()` 优先读取
- 梯度章节(当湖/血泪): 设 `"attr_weights"` 权重 dict，按当前局power乘以权重分配
- 例: 过百龄(官子最强)、范西屏(灵性+中盘)、施襄夏(计算+官子)、秀策(布局逆天)

### 全局难度系统
新游戏创建时选择难度(简单/中等/困难/宗师)，影响主线NPC等级:
- `game_difficulty`: "easy"/"medium"/"hard"/"master"，存档保存
- NPC等级映射: easy→Lv1, medium→Lv5, hard→Lv8, master→Lv10
- 主线NPC有 `npc_card_id`(如ch1→card_guobailing)，`_apply_npc_card_difficulty()` 查询卡牌在该等级的attrs → 设为 `npc_card_attrs`
- `go_board.gd` 的 `_apply_npc_ai()` 优先读取 `npc_card_attrs`，通过 `apply_npc_attrs()` 驱动AI(阶段模型+搜索量)
- `_npc_generate_move()` 封装: 每次NPC落子前调用 `_apply_npc_ai()` + `generate_move`
- **不影响**: 棋魂塔、棋力塔(不走start_chapter)、ch2_boss(残局)、ch4(qihun)、彩棋馆(自有tier)
- **不影响**: 梯度章节(ch2_danghu/ch3_fan/ch3_shi，保留原profile梯度系统)

### 核心玩法模式
- **手动对弈 (默认)**: 玩家自行落子。所有章节默认手动。
- **求助棋魂 (hint)**: 点击"求助棋魂"按钮，棋魂分析当前局面，显示最多3个建议落点(蓝色半透明圆)。无次数限制。使用棋魂等级的AI强度。
- **棋魂托管 (autopilot)**: 切换"棋魂托管"后AI持续代下(使用棋魂等级强度)，可随时"收回控制"。
- **残局模式 (puzzle)**: 找到唯一正解"神之一手"（黄龙士关卡）
- **多局古谱模式 (danghu)**: 回放真实古谱前N手，玩家从中盘接手。当湖十局(座子)和血泪篇(让三子)共用。`danghu_win_required` 控制通关需赢局数。
- **模仿棋模式 (mirror)**: Ch4 致敬吴清源，对手天元开局后5-8手中心对称镜像
- **控分模式 (controlled_loss)**: ch3_qianlong，让皇帝赢1-5目。强制手动，皇帝心情反馈
- **人字占点模式 (ren_pattern)**: ch3_yubi，在棋盘指定10点中占满7个+赢棋触发特殊结局。强制手动，太极胜率图显示，AI认输阈值加严(resignThreshold -0.99, resignConsecTurns 15)。赢后三选一("进谏"触发棋盘翻转动画：真实棋局→非人字棋子隐去→180°旋转Y→人→"以人为本")。赢了但未占够可再来一局
- **车轮战模式 (triple)**: ch3_japan_triple，同屏3盘9路棋同时对弈。3个独立KataGo实例，自由切换落子，各盘独立byo-yomi读秒(5分钟主时间+30秒×3次)。赢2/3局通关。剧情结束后弹出选卡弹窗(NPC卡在左+玩家槽在右)，每局分配一位棋魂卡。`is_triple=true` 标志，`triple_opponents` 数组定义3位对手(含个性attrs)，右侧面板显示每盘棋魂vs NPC五项能力对比条。**棋魂辅助**: 每盘棋盘下方有"求助"和"棋魂托管"按钮，使用该盘分配的棋魂卡次数(charges)。求助显示蓝色候选落点(最多3个，首选金色边框)，托管自动代下。`analysis_received` 信号per-board连接，NPC落子前恢复NPC difficulty
- **彩棋模式 (gambling)**: ch_gambling，每吃/被吃一子实时银两增减，NPC不能认输(resignThreshold -0.99)。4档难度通过 `intro_choice_data` 选择。`victory_condition: "gambling"`
- **御城碁锦标赛 (oshirogo)**: jp5通关后解锁的**主线章节**(jp_oshirogo)。16人单淘汰(玩家+15名随机选手)，4轮(八强→四强→半决→决赛)。**首次夺冠=通关章节**，之后可重复挑战。难度Lv1-10(NPC属性=卡牌该等级的attrs插值，通过`apply_npc_attrs()`驱动AI)。棋手池: "日本棋手"(19张日本卡选15) / "天下棋手"(51张卡选15)。随机选手算法: 按power降序，概率=power/100参赛，不足15人从顶部补齐。经典种子赛程(1v16, 8v9, 4v13...)。首次进入难度跟随全局难度(easy→Lv3, medium→Lv5, hard→Lv7, master→Lv10)，日本棋手池固定

### 对话系统 (Visual Novel)
- **底部面板布局**: 上2/3为InkWash水墨插画, 下1/3为半透明卷轴面板(StyleBoxFlat)
- **说话人标签**: 面板上方左侧, 解析页面文字开头的标签:
  - `[npc=过百龄]「对话内容」` → NPC (棕色名字, 深墨文字)
  - `[spirit=小棋童]「对话内容」` → 棋魂 (蓝色名字, 深蓝文字)
  - 无标签 → 旁白 (无名字, 标准墨色)
- **BBCode强调**: RichTextLabel 支持 `[color=#8B4513][b]关键词[/b][/color]`, 打字机用 `visible_characters` 避免截断标签
- **淡入淡出**: 每页切换时 dialogue_panel + speaker_label 透明度 tween 动画 (0.3s)
- **Per-page主题**: `intro_themes`/`post_win_themes`/`post_lose_themes` 数组控制每页InkWash背景和环境音
  - 主题类型: study/spiritual/duel/journey/mountain/lakeside/imperial/japanese/sea/dramatic/victory/night
  - 不足页数时用最后一个主题延续
- **环境音**: 3个程序生成WAV (ambient_rain/ambient_waves/ambient_wind), `GameManager.play_ambient()`/`stop_ambient()` API
  - 主题映射: battle/dramatic→rain, sea/japanese→waves, 其他→wind
- **show_dialogue(pages, next_scene, themes)**: GameManager API, 设置 `dialogue_pages`/`dialogue_next_scene`/`dialogue_themes` 后跳转 intro.tscn
- **对话选择分支**:
  - `intro_choice_data` / `post_win_dialogue_choice` / `post_lose_dialogue_choice` — chapter data 中定义
  - `GameManager.dialogue_choice_data` — intro.gd 在最后一页末尾显示选择按钮
  - 每个选项可有: `pages`(后续对话), `next_scene`, `unlock_achievement`, `complete_chapter`, `start_chapter`, `store_key`
  - `game_result.gd` 检测 `post_win_dialogue_choice`/`post_lose_dialogue_choice` 并设置到 GameManager
  - 已有选择: ch1(3选), ch2(2选), ch2_boss(2选), ch3_japan(3选), ch4(3选=终局分支), jp1(3选), jp4(3选)

### 棋盘功能
- **能力对比**: 右侧面板显示5属性对比条(棋魂 vs 对手)，NPC属性从power推导或chapter attrs直接读取，玩家属性=3张出战卡有效属性平均
- **右侧面板**: 使用 `$UI` CanvasLayer 中的 Label 节点(screen-space)渲染信息文字，`_build_right_panel_ui()` 构建 VBox 布局(NPC/执色/当湖/状态/手数/模式/助战)。能力对比使用 Control+draw 信号(`_draw_power_comp()`)。PvP 计时器使用独立 Labels(`_update_pvp_timer_labels()`)。按钮保持为 Node2D 子节点(local coords)
- **形势判断**: 切换领地可视化覆盖层，显示黑白目数和领先方
- **倍速**: 1x/2x/4x 切换，影响所有 AI 等待和动画延迟
- **猜先**: 非固定颜色章节开局前弹出猜先交互(猜单双→决定执黑/白)，固定颜色章节跳过。`game_manager.gd` 设 `player_color=0`(未定)，`go_board.gd` 的 `_show_nigiri()` 交互决定颜色
- **大字执色提示**: 每盘棋开局大字浮现 "● 你执黑" / "○ 你执白"(字号48, 居中棋盘, fade动画)。棋魂塔显示 "棋魂执黑 ●"。残局模式跳过
- **黑白标识**: 显示玩家/对手执黑执白
- **返回**: 确认对话框后返回章节选择
- **棋谱保存**: 对局结束后可保存为 SGF 格式到 `user://records/`，文件名含NPC名
- **棋谱浏览**: 章节选择页可浏览已保存棋谱，显示 `vs NPC名 胜负 日期`，读取SGF头部PB/PW/RE
- **棋谱回放**: 支持从对局结果直接回放（显示玩家vs NPC+比分）和从保存文件加载
- **分析模式**: 回放中任意一手进入分析模式，可在棋盘上推演变化:
  - 点击棋盘落子（黑白交替），变化手带三角标记(△)+序号
  - "AI推演"开关: 开启后KataGo自动为对方回应(懒加载引擎)
  - 形势评估: 显示胜率(黑/白百分比)+前3候选着法(蓝色半透明圆+GTP坐标)
  - "悔一手(Z)": 撤销最后一手变化手
  - "返回主线(Esc)": 清空变化，回到主线位置
  - KataGo使用最强AI(default_model，不用humanSL)
- **SGF 解析**: `game_manager.gd` 内置 SGF 解析器(`_parse_sgf()`)，支持 SZ/KM/PB/PW/RE/AB/AW/B/W 属性
- **SGF 结果中文化**: B+R→黑胜(白认输)、W+12.5→白胜12.5目，棋谱列表和回放标题统一中文显示

### 全球排行榜 + 网络 (Firebase Firestore + Realtime Database)
- `scripts/firebase_config.gd` — Firebase 配置常量(PROJECT_ID, API_KEY, BASE_URL, RTDB_URL, RTDB_HOST)
- `scripts/firebase_client.gd` — Autoload 网络单例，双后端通信
  - **Firestore REST** (排行榜/擂台/好友/资料): `submit_tower_progress()`, `fetch_leaderboard()`, `fetch_player_doc()`, `submit_arena_entry()`, `fetch_arena_entries()`, `swap_arena_ranks()`, `upload_profile()`, `fetch_profile()`, `send_friend_request()`, `respond_friend_request()`, `fetch_friends_profiles()`
  - **Realtime Database REST** (PvP/聊天，SSE实时推送): `pvp_create_room()`, `pvp_join_room()`, `pvp_poll_room()`, `pvp_upload_move()`, `pvp_end_game()`, `pvp_heartbeat()`, `pvp_cancel_room()`, `fetch_chat()`, `send_chat_message()`
  - `rtdb_listen(path)` — 创建 SSE 监听器 Node，实时接收数据变更
  - 信号: `leaderboard_loaded`, `leaderboard_error`, `submit_completed`, `player_rank_loaded`, `arena_loaded`, `arena_error`, `arena_swap_done`, `pvp_room_created`, `pvp_room_polled`, `pvp_room_joined`, `pvp_move_uploaded`, `pvp_room_updated`, `profile_loaded`, `profile_updated`, `friend_request_sent`, `friend_request_responded`, `friends_list_loaded`, `chat_loaded`, `chat_sent`
  - 2个 HTTPRequest 节点(提交+查询) + 临时HTTPRequest(擂台swap/PvP)，10s超时，失败静默不阻塞游戏
- `scripts/rtdb_listener.gd` — Firebase RTDB SSE 监听器(extends Node)
  - HTTPClient 长连接 + 状态机(disconnected→connecting→requesting→streaming)
  - 维护 `_cached_data` dict，`put` 事件替换全量，`patch` 事件合并增量
  - 信号 `data_changed(full_data)` 每次推送完整合并数据，`connection_error()` 断线通知
  - 自动重连(2s延迟)，用于 PvP 对弈/大厅/聊天的实时同步
- `scenes/leaderboard/leaderboard.gd` — 排行榜 UI 场景(Node2D+_draw())
  - 三塔标签切换(九路塔/十三路塔/十九路塔)
  - 显示排名/#/名字/层数/战力/阵容，前三名金银铜色
  - 自己行靛蓝高亮，不在Top 50则底部显示"50+"
  - 滚轮翻页 + 返回按钮
- Firestore collection: `leaderboard`，文档ID=player_uid
  - 字段: player_name, player_uid, soul_power, tower_9/13/19, lineup[], updated_9/updated_13/updated_19 (per-tower时间戳，只在对应塔通关时更新)
- `game_manager.gd` 新增 `player_uid`(16位随机ID，存档持久化)
- 棋魂塔通关后自动提交(qihun_tower._handle_battle_end)
- 世界地图"英雄榜"节点 + 棋魂塔"排行榜"按钮

### 存档
- 3个槽位: `user://save_1.cfg` ~ `user://save_3.cfg`
- `user://meta.cfg` 记录上次使用的槽位
- 保存：已完成章节、ch3选择、当湖/血泪进度、棋力点数、已解题目、成就、教学状态、背包/装备、棋魂卡/碎片/等级、棋魂塔进度、全局难度(game_difficulty)、御城碁状态(level/pool/first_completed/participants_data)、player_uid、擂台排名(arena_rank/arena_milestones)
- 棋谱保存: `user://records/game_NPC名_YYYYMMDD_HHMMSS.sgf`

### 棋魂成长系统
- 棋力塔 (`scenes/practice/practice.gd`)：5座塔闯关，逐层攀登，每10层大奖(+银两+1棋力)
  - 死活·入门(~1063题)、死活·进阶(~1484题)、死活·高段(~3229题)、手筋(~3976题)、手筋百科(~2635题)
  - 数据源: sanderland/tsumego (MIT License), 12000+ 题
  - `tower_progress` dict 记录每座塔通关层数
- **棋魂塔** (`scenes/qihun_tower/qihun_tower.gd`)：纯棋魂卡自动挑战塔
  - **三座独立塔**: 九路塔(9x9)、十三路塔(13x13)、十九路塔(19x19)，各300层
  - 顶部三个标签按钮切换塔，当前塔金色边框高亮，各塔独立进度
  - 选择3张棋魂卡(布局/中盘/官子)后全自动对弈(双AI)
  - **三阶段配置**: 选卡弹窗复用普通对弈的3槽位拖拽UI(CanvasLayer popup)，按手数自动切换
  - 阶段判定: 9路(15/40手), 13路(30/80手), 19路(50/150手) — 同katago_engine._get_phase()
  - NPC难度: preaz_20k→preaz_9d 逐层递增，`_generate_floors()` 程序生成(每塔不同种子)
  - NPC名: 9路=街边/茶馆风格, 13路=名山/武林风格, 19路=仙界/神话风格
  - 玩家侧: 阶段对应卡牌的 profile + apply_card_attrs() (属性+装备影响AI强度)
  - NPC侧: 楼层预设 profile
  - 一个KataGo实例交替为双方落子，速度可调(1x/2x/4x/8x)
  - 奖励: 9路(10-250银两), 13路(15-400银两), 19路(20-500银两) + 铁块(每25层里程碑)
  - `soul_tower_progress` = `{"9": 0, "13": 0, "19": 0}` dict记录各塔最高通关层，旧存档int自动迁移到"9"塔
  - ch1通关后解锁，世界地图靛蓝色塔节点，显示三塔进度
- **全球排行榜**: 通关棋魂塔自动上传成绩到 Firebase Firestore，排行榜场景显示各塔 Top 50
- **擂台战** (`scenes/arena/arena.gd`)：在线PvP + NPC混合排名挑战系统
  - 20个排名槽位：优先放在线玩家(Firestore)，空槽用预设NPC填充
  - 玩家从rank 21开始，挑战排名在自己之前的对手，赢了交换排名
  - 纯自动对弈: 玩家3张棋魂卡(apply_card_attrs) vs 对手卡组(apply_npc_attrs)
  - 在线对手: Firestore存储lineup(含有效属性=base+level+equip)，直接用attrs驱动AI
  - NPC对手: 20个预设卡组按强度递增(rank 20白卡Lv1→rank 1吴清源+秀策+黄龙士 Lv10)
  - 三阶段配置: 布局/中盘/官子各配一卡，阶段判定同棋魂塔
  - 棋盘大小可选(9/13/19路)
  - **乐观并发控制**: 每个文档有`seq`字段，挑战前记录双方seq，赢了后验证seq未变才交换排名
  - 里程碑奖励: Top15 +200, Top10 +500, Top5 +1000, Top1 +3000 银两
  - `arena_rank`(当前排名) + `arena_milestones`(已领取里程碑) 存档保存
  - 每次战斗后自动上传最新阵容到Firestore
  - Firebase未配置时降级为纯NPC模式
  - ch1通关后解锁，世界地图深红双剑节点
  - Firestore集合: `arena`，文档ID=player_uid，字段: player_name, arena_rank, soul_power, lineup[], seq, updated_at
- **好友约战** (`scenes/pvp_lobby/pvp_lobby.gd` + `go_board.gd` PvP模式)：实时PvP对弈
  - 4字符房间号(ABCDEFGHJKMNPQRSTUVWXYZ23456789)匹配，RTDB SSE实时推送(SSE断线时fallback 2秒轮询)
  - 大厅状态机: menu → creating(选设置) → waiting(等待加入) / joining(输入房间号) → lobby → go_board
  - `pvp_lobby.gd`: Node2D+_draw()场景，创建/加入房间，2秒轮询等待
  - **创建房间设置**: 棋盘(9/13/19路)、时间(3/5/10分钟)、读秒(15/30/60秒×1/3/5次)、执色(猜先/执黑/执白)、让子(0-9子步进)、棋魂(允许/禁用)、模式(正常/棋魂对战)、胜率(显示/隐藏)
  - `go_board.gd` PvP模式(`is_pvp=true`): 新增`_process()`处理计时+轮询+心跳
  - 落子字符串: `"B:3,4;W:5,6;B:P;W:R"` 分号分隔(P=虚手, R=认输)
  - **时间控制**: 3/5/10分钟主时间 + 可配置读秒(默认30秒×3)，本地倒计时+上传
  - **执色选择**: 猜先(go_board交互式PvP猜先) / 执黑 / 执白。猜先时guest猜单双，结果通过RTDB同步给host
  - **让子**: 0-9子，标准星位放置(`_get_standard_handicap()`)，让子时贴目自动改为0.5
  - **棋魂选项**: 房主创建房间时可选择允许/禁用棋魂(默认允许)
  - 允许棋魂: 双方对弈前弹出选卡弹窗(3张棋魂卡)，对弈中可使用提示和托管
  - 禁用棋魂: 跳过选卡，隐藏提示/托管按钮，纯手动对弈
  - **棋魂对战模式**: game_mode="qihun_duel"，双方各选3张棋魂卡后强制autopilot，KataGo用卡牌属性自动对弈，双方观战。自动设allow_qihun=true
  - **胜率太极开关**: 房间设置show_taiji，控制对弈中太极胜率图默认是否显示
  - 托管在PvP中: AI代下后自动上传落子到Firebase，等待对手响应后自动继续
  - KataGo用于求助棋魂(提示)+棋魂托管+终局计分，不驱动对手落子
  - 信号: `_on_pvp_poll()` 解析新落子并执行，`_on_pvp_upload_done()` 上传回调
  - **PvP猜先流程**: guest在go_board显示猜先弹窗(`_show_pvp_nigiri`)，host显示等待遮罩(`_pvp_nigiri_waiting`)，guest猜完上传host_color到RTDB(`pvp_update_host_color`)，host通过SSE/poll接收后进入对弈
  - 退出/返回确认弹窗"退出将判负"，`_exit_tree()`自动认输上传(猜先等待中退出不认输)
  - `game_result.gd` 检测`is_pvp`: 简化显示，不触发章节完成/成就
  - RTDB路径: `/pvp_rooms/{code}` — 纯JSON，字段: host/guest_uid/name, board_size, komi, main_time, status, host_color, moves, move_count, current_player, host/guest_time_ms/byo_periods, byo_time, byo_periods, winner, end_reason, score_result, last_active, seq, allow_qihun, handicap, color_choice, show_taiji, game_mode
  - `game_manager.gd` 临时变量: pvp_room_code, pvp_is_host, pvp_opponent_name, pvp_main_time, pvp_active, pvp_allow_qihun, pvp_byo_time, pvp_byo_periods, pvp_show_taiji, pvp_game_mode, pvp_color_choice, pvp_handicap
  - `firebase_client.gd`: pvp_create_room(扩展参数), pvp_join_room(按color_choice决定host_color), pvp_update_host_color(猜先结果)
  - ch1通关后解锁，世界地图蓝色双人图标节点
- **个人主页** (`scenes/ui/profile_panel.gd` 协调器)：6标签全屏面板，各子面板独立CanvasLayer
  - **Tab 0 个人信息**: 名字、好友码(UID可复制)、战力、等级、货币、统计数据
  - **Tab 1 棋魂卡**: 打开 `card_panel.gd`
  - **Tab 2 背包装备**: 打开 `backpack_panel.gd`
  - **Tab 3 好友**: 打开 `friend_panel.gd` 好友标签
  - **Tab 4 消息**: 打开 `friend_panel.gd` 消息标签
  - **Tab 5 更多**: 打开棋谱回放/任务日志/成就图鉴、返回主菜单
  - 信号: `closed`(关闭), `ui_refresh_needed`(卡牌/装备变更通知刷新)
  - Firestore集合: `players`(profile+friends+friend_requests+last_active)
  - RTDB路径: `/chats/{chat_id}` — SSE实时推送聊天消息(messages JSON + msg_count)
  - `game_manager.gd`: friends_list/friend_requests(存档), friends_cache(临时), `_process()` 60秒心跳
  - `firebase_client.gd`: upload_profile, fetch_profile, send_friend_request, respond_friend_request, fetch_friends_profiles, fetch_chat, send_chat_message
  - `leaderboard.gd` / `arena.gd`: 在线玩家行末尾"+友"按钮
  - 在线状态: 5分钟内last_active = 绿色在线, 超过 = 灰色离线
- 7个棋魂等级 (初学→棋圣)，每级有不同 humanSL profile 和 power 值
- "求助棋魂"和"棋魂托管"使用**装备的棋魂卡**对应的 AI 强度(profile)，NPC 侧用章节/梯度难度

### 成就系统
- 100个成就, 8个分类: 对手收集(20), 初次里程碑(10), 对局统计(12), 对局壮举(15), 棋力塔(15), 棋魂成长(12), 经济(8), 特殊(8)
- `scripts/achievement_data.gd` 定义所有成就数据（按分类静态函数 + 缓存）
- `game_manager.gd` 管理解锁/持久化 + `stats` dict 追踪22项统计数据
- 触发点: go_board.gd (落子/提子/虚手/认输/提示/托管), game_result.gd (主触发中心: 对弈统计+成就), practice.gd (解题/塔通关), world_map.gd (ch3选择+成就面板)
- 成就面板按子分类显示，每类有标题行和进度计数

### 任务系统
- 40个任务, 4个分类: 主线(15), 修行(8), 对弈(9), 探索(8)
- `scripts/quest_data.gd` 定义所有任务数据（check_type条件检查系统）
- `game_manager.gd` 管理 completed_quests[] + check_quests() 自动检查+完成
- 任务自动解锁、条件满足时自动完成并发放银两奖励
- 触发点: complete_chapter(), game_result.gd, practice.gd
- 通知队列 `_pending_notifications[]` 支持成就+任务多条通知依次弹出
- 世界地图"任务日志"按钮 + 任务面板(4类分组) + 章节面板相关任务提示

### 背包装备系统
- 30件装备, 4种类型(帽子/衣服/折扇/饰品), 4个稀有度(普通/精良/稀有/传说)
- `scripts/item_data.gd` 定义所有装备数据（静态函数 + 缓存，同 achievement/quest 模式）
- 每座棋力塔6件装备，固定楼层(10/20/30/50/80/100)里程碑掉落
- 4个装备槽(hat/clothes/fan/accessory)，装备后增加战力(+1~+8) + 棋魂卡属性加成
- 属性加成按类型: 帽子→布局+计算, 衣服→中盘+官子, 折扇→中盘+灵性, 饰品→计算+灵性; 按稀有度: 普通+2, 精良+3, 稀有+4, 传说+5
- Per-card装备: `card_equipment{}` = `{card_id: {hat, clothes, fan, accessory}}`，每张卡独立装备槽
- `game_manager.gd` 管理 `inventory[]` + `card_equipment{}` + `_get_card_equip(card_id)` + `get_equipment_power()`
- `get_soul_power()` = 默认出战3张棋魂卡的5项有效属性(base+level+equip, cap 99)平均值(四舍五入)
- 最佳装备组合: 施襄夏儒冠+7, 黄龙士墨袍+8, 诗书扇+5, 徐星友佩玉+7 = +27战力
- 世界地图"背包装备"按钮 + 背包面板(装备栏+物品栏+详情+装备/卸下)
- 棋力塔里程碑弹窗显示获得装备(稀有度颜色)
- **装备升级**: Lv1-4 (3次升级), 消耗铁块(10/25/50), 每级属性加成+1
- **装备分解**: 获得铁块(普通5/精良10/稀有20/传说40), 高等级装备额外+(level-1)*5
- **铁块货币**: `GameManager.iron`, 通过分解装备、天机坊抽卡获得, 用于装备升级
- `equipment_levels{}` = `{item_id: level}`, `get_equipment_level(item_id)` 获取
- `upgrade_equipment(item_id)` / `disassemble_equipment(item_id)` 升级/分解
- **背包装备面板**: `scenes/ui/backpack_panel.gd` 独立 CanvasLayer 组件(extends CanvasLayer)
  - 装备栏(10列网格，稀有度边框+图标+短名+已装备卡标记+等级标记) + 碎片栏(品质网格+合成/升级/分解)
  - 装备详情弹窗(名称/描述/来源/装备状态/等级属性/升级分解按钮) + 碎片详情弹窗(卡预览+进度条+合成/升级/分解)
  - 自动分解设置 + 一键分解(按品质选择) + 装备悬停提示(0.35秒延迟)
  - 信号: `closed`(关闭), `equipment_changed`(装备/碎片变更通知刷新)
  - world_map.gd 通过 `BackpackPanel.new()` + 信号连接调用，个人主页Tab 2触发
- 存档保存/加载 inventory + equipped + iron + equipment_levels，旧存档兼容(空背包)

### 棋魂卡系统
- 51张棋魂卡, 5个稀有度: 白(12张)/绿(15张)/蓝(13张)/紫(7张)/金(4张)
- `scripts/card_data.gd` 定义所有卡牌数据（静态函数 + 缓存）
- 每张卡有对应 KataGo humanSL profile，决定"求助棋魂"和"棋魂托管"的 AI 强度
- 初始免费卡: 小棋童 (preaz_15k, +0战力)，最强卡: 吴清源 (preaz_7d, +25战力)
- **个性属性 (FIFA风格 1-100)**: 每张卡5个属性 `attrs: {opening, midgame, endgame, calc, creativity}`
  - 布局/中盘/官子: 阶段属性，影响对应阶段的搜索深度
  - 计算: 影响 `maxVisits` (搜索深度)
  - 灵性: 影响 `rootPolicyTemperature` (招法多样性)
  - Lv1范围: 白卡2-10, 绿卡6-22, 蓝卡14-28, 紫卡16-34, 金卡22-40
  - Lv10范围: 白卡28-76, 绿卡38-82, 蓝卡54-86, 紫卡62-96, 金卡72-99
  - 升级成长: 每张卡每属性独立插值(attrs→attrs_max), 上限99
  - 装备加成: 帽子→布局+计算, 衣服→中盘+官子, 折扇→中盘+灵性, 饰品→计算+灵性 (普通+2/精良+3/稀有+4/传说+5)
  - `katago_engine.gd:apply_card_attrs()` 在求助/托管时调用，根据当前阶段属性值选择模型+搜索量
  - **20档模型映射**: 属性值0-99, 每5分一档, 对应 preaz_20k→preaz_9d 共20个humanSL profile
  - **档内5级搜索量**: visits = 2, 4, 8, 16, 32 (例: 属性95→9d/v2, 96→9d/v4, ..., 99→9d/v32)
  - 布局/中盘/官子各用对应阶段属性值独立选模型
  - **计算(calc)**: maxVisits = ceil(base_visits * calc / 20), min=1。calc=20为基准倍率
  - **灵性(creativity)**: creativity/2 = 每手触发概率(%)。触发时: 人类模型出前3候选 → 选utility最高的(最强AI评价)。一次性消费，generate_move后归零
  - 阶段判定 `_get_phase()`: 9路(15/40), 13路(30/80), 19路(50/150) 手数分界
  - 属性条两段显示: 实色段(base+level) + 半透明段(alpha 0.35, 装备加成), 数值格式 `xx+y`(有装备)或 `xx`(无装备)
  - 4处统一: card_panel卡牌详情/瓷砖 + qihun_tower槽位/瓷砖, 各自有 `_build_attr_bar()` 辅助函数
- 碎片系统: 10碎片 → 合成1张卡，碎片通过棋力塔里程碑(每10层)、任务奖励、商店购买、抽卡获得
- 碎片掉落: 每座塔按楼层掉落不同稀有度碎片
- **卡牌升级**: MAX_CARD_LEVEL=10, 碎片费 [3,4,5,6,8,10,12,15,20] (共83碎片满级), 精魄费 [10,20,30,50,80,120,180,260,400] (共1150精魄)
  - 每级加战力: 白/绿+1, 蓝/紫+1, 金+2
  - **逐级属性表**: 每张卡有 `attrs`(Lv1值) + `attrs_max`(Lv10值), `get_attrs_at_level(card, level)` 线性插值
  - 各属性成长速率不同，体现棋手风格（如过百龄官子成长快，范西屏灵性成长快）
  - 总评(avg attrs): 白卡 Lv1≈5→Lv10≈50, 绿≈12→60, 蓝≈20→72, 紫≈25→82, 金≈32→92
  - `card_levels{}` dict 记录每张卡等级 (默认1)
  - 分析时间: `1.7 + card_lv * 0.3`s (Lv1=2.0s, Lv10=4.7s)
- **阵容预设**: 3套预设阵容 `battle_presets[]`, 可自定义名称, 一键切换
  - `current_preset_idx` 记录当前激活预设
  - **选卡弹窗**: `scenes/ui/card_select_popup.gd` 共用组件(extends CanvasLayer)，支持3种模式:
    - `setup_battle(npc_card, npc_attrs)` — 普通对弈: NPC卡+箭头+3拖拽槽+预设按钮
    - `setup_tower()` — 棋魂塔/擂台: 无NPC卡, 要求恰好3张, 拖拽+预设
    - `setup_triple(opponents_info)` — 车轮战: 3个NPC面板+箭头+3点击槽, 紧凑瓷砖
  - 信号: `cards_confirmed(selected_cards)`, `cancelled`
  - 5个调用方: go_board, world_map, qihun_tower, arena, triple_board 均通过 `CardSelectPopup.new()` + `setup_*()` + 信号连接
  - 对弈前弹窗: 拖拽式3槽位 + 预设快速切换, 确认后只影响本局 `battle_cards`
  - 棋魂卡面板: 阵容区预设按钮行, 拖拽修改自动同步当前预设
- **商店面板**: `scenes/ui/shop_panel.gd` 独立 CanvasLayer 组件(extends CanvasLayer)
  - 碎片商店 + 装备商店双标签切换
  - 碎片按稀有度定价 (白30两~金1500两)，装备按稀有度定价 (普通100两~传说2000两)
  - 信号: `closed`(关闭时通知外部), `purchase_made`(购买成功后通知刷新)
  - world_map.gd 通过 `ShopPanel.new()` + 信号连接调用，地图百宝阁节点触发
- **抽卡面板**: `scenes/ui/gacha_panel.gd` 独立 CanvasLayer 组件(extends CanvasLayer)
  - 棋魂卡池 + 装备卡池双标签切换，单抽100两/十连900两
  - 碎片~95% + 整卡~5% (卡池), 装备~80% + 铁块~20% (装备池)
  - 翻牌动画(Tween fade), 信号: `closed`, `purchase_made`
  - world_map.gd 通过 `GachaPanel.new()` + 信号连接调用，地图天机坊节点触发
- 重复整卡→转3碎片, 重复装备→转铁块
- 装备池: 现有30件(非传说), common=3w/fine=2w/rare=1w; 铁块池: 10个/25个/50个
- `game_manager.gd` 管理 `fragments{}` + `owned_cards[]` + `active_card` + `card_levels{}` + `battle_presets[]` + 抽卡/商店/升级函数
- **卡牌管理面板**: `scenes/ui/card_panel.gd` 独立 CanvasLayer 组件(extends CanvasLayer)
  - 棋魂卡Tab: 阵容预设切换+拖拽槽位+卡片网格(4列)+卡牌详情(属性条/装备/升级/合成/分解)
  - 碎片Tab: 碎片瓷砖网格+自动分解设置+一键合成/分解+碎片详情弹窗
  - 信号: `closed`(关闭), `cards_changed`(阵容/卡牌变更通知刷新)
  - world_map.gd 通过 `CardPanel.new()` + 信号连接调用，个人主页Tab 1触发
- 存档保存/加载 fragments + owned_cards + active_card + card_levels + battle_presets，旧存档兼容(默认小棋童Lv1)

### 教学关
- `scenes/tutorial/` — 7步教学(落子/轮流/气/吃子/连接/围地/出师)，4步交互+3步讲解
- 3D棋子渲染(同go_board.gd: 阴影+高光), 脉冲金圈目标标记, 悬停预览
- 对话面板(StyleBoxFlat, 仿board_dialogue样式) + 打字机效果(0.04s/字, 点击跳过)
- 进度指示器(7圆点: 已完成深棕/当前金色/未到空心), 步骤标题显示在棋盘下方
- 音效: 落子stone_place + 提子stone_capture
- 反馈: 正确落子后棋盘上大字浮现"好！"/"妙！"(fade动画)
- 跳过按钮: 右上角小字"跳过教学 ▸"(扁平透明样式)
- 集成在ch1流程中：ch1对白(intro)结束后进入教学，教学完成后进棋盘
- 可随时跳过，跳过后也标记教学完成

### 新游戏开场
- 新建存档槽位时播放打字机开场白(3页世界观介绍)
- 使用 `intro.gd` 的打字机效果，结束后进章节选择
- `main_menu.gd` 中 `_opening_pages()` 定义开场文本

## 视觉风格 — 水墨画 (Chinese Ink Wash)

### 色彩体系
以宣纸白为基底，墨色为主色调，模拟传统水墨画效果。

| 角色 | 颜色值 | 说明 |
|------|--------|------|
| 背景(宣纸) | `Color(0.95, 0.96, 0.94)` | 所有场景统一背景 |
| 标题(浓墨) | `Color(0.45, 0.32, 0.12)` | 深棕书法墨色 |
| 正文(墨色) | `Color(0.2, 0.18, 0.15)` | 深墨，CanvasLayer标签用 |
| 次要文字 | `Color(0.3, 0.28, 0.22)` | 中等墨色 |
| 提示文字 | `Color(0.45, 0.42, 0.36)` | 淡墨 |
| NPC对白 | `Color(0.5, 0.35, 0.15)` | 暖棕墨色 |
| 成就金 | `Color(0.6, 0.45, 0.1)` | 暗琥珀色 |
| 胜利绿 | `Color(0.1, 0.55, 0.15)` | 深绿 |
| 失败红 | `Color(0.7, 0.15, 0.15)` | 深红 |
| 模式标签 | `Color(0.15, 0.45, 0.2)` | 深绿(棋魂/手动) |
| 介入标签 | `Color(0.2, 0.25, 0.55)` | 深靛蓝 |
| 回合提示 | `Color(0.15, 0.12, 0.08)` | 浓墨+浅色阴影(棋盘上) |

### 按钮样式(全局Theme)
- 正常: 墨色底 `(0.15, 0.17, 0.2)` + 浅色文字 `(0.88, 0.92, 0.9)`
- 悬停: 稍亮 `(0.22, 0.25, 0.3)`
- 禁用: 灰底 `(0.75, 0.78, 0.8)` + 暗文字 `(0.45, 0.48, 0.5)`
- 全局Theme通过 `_setup_global_theme()` 应用到 `get_tree().root.theme`

### 字体 & 资源
- 字体: LXGW WenKai Lite (霞鹜文楷轻便版, SIL OFL 开源)
  - `assets/fonts/LXGWWenKaiLite-Regular.ttf`
  - 通过 `FileAccess` 运行时加载（非 preload，因 Godot 未导入时 preload 报错）
  - 全局 Theme 中为 Label/Button/RichTextLabel(含bold/italic/mono) 显式设置字体类型
  - `ThemeDB.fallback_font` 也设为此字体作为兜底
  - **所有动态创建的 Label/Button/LineEdit 必须加 `add_theme_font_override("font", ThemeDB.fallback_font)`**
- 棋盘贴图: `assets/textures/board_wood.jpg` (CC0, Poly Haven)
  - 通过 `Image.load()` + `ImageTexture.create_from_image()` 运行时加载
- 棋子: 阴影(偏移半透明圆) + 渐变高光(叠加圆模拟3D)
- 音效: `assets/audio/*.wav` (程序生成, 44100Hz 16bit mono)
  - 通过 `FileAccess` + 手动WAV解析 → `AudioStreamWAV` 运行时加载
  - 8个音效: stone_place(落子), stone_capture(提子), timer_tick(读秒), timer_urgent(紧急读秒), victory(胜利), defeat(失败), button_click(按钮), pass_move(虚手)
  - 4个 `AudioStreamPlayer` 池支持多音效同时播放
  - `GameManager.play_sfx(name)` 全局API
  - 所有 Button 自动添加点击音效 (通过 `node_added` 信号)
- BGM: 古琴风格背景音乐 (Karplus-Strong拨弦合成 + 五声音阶, 程序生成)
  - 3首BGM: bgm_menu(悠远空灵50s), bgm_game(沉稳内敛65s), bgm_tense(紧张读秒35s)
  - 2个 `AudioStreamPlayer` 实现交叉淡入淡出切换
  - `GameManager.play_bgm(name)` / `stop_bgm()` 全局API
  - 循环播放 (`AudioStreamWAV.LOOP_FORWARD`)
  - 场景映射: 主菜单/世界地图/练习→bgm_menu, 对弈→bgm_game, byo-yomi→bgm_tense, 结果→停止

### Theme 继承注意
- `get_tree().root.theme` 沿 Control 链向下继承
- **CanvasLayer 会打断继承链**（CanvasLayer 不是 Control）
- CanvasLayer 内的 Label 必须显式设置 `theme_override_colors/font_color`
- go_board.gd `_ready()` 中遍历 `$UI` 子节点强制设置字体覆盖
- 受影响的文件: `go_board.tscn`（UI CanvasLayer 下的 InfoLabel/MoveLabel/CaptureLabel 等）

## 关键约束

### GDScript 规范 (Godot 4.6.1)
- **禁止所有类型注解**: 不用 `var x: int`, `func f() -> void`, `Array[int]`, `:=` 等
- **禁止 `class_name`**: 用 `const Script = preload("res://path.gd")` 代替
- **变量声明**: 一律 `var x = value`
- **函数声明**: 一律 `func name(param):`，不加参数类型和返回类型

### KataGo 集成
- 通过 `OS.execute_with_pipe()` 启动子进程
- GTP 协议通信 (stdin/stdout)
- 读取线程: `Thread` + 直接变量读写 (不用 Mutex)
- `_reader_loop()` 用 `get_line()` 阻塞读取，不加 `OS.delay_msec()`
- `_process()` 每帧检查 `_move_received` / `_analysis_done` 标志
- `start_engine()` 是同步函数，不用 `await`
- 使用 `-human-model b18c384nbt-humanv0.bin.gz` 启用人类模拟
- `humanSLProfile` 控制 NPC 棋力 (preaz_20k ~ preaz_9d)
- `set_difficulty(profile)` 运行时切换难度
- `set_board_size(size)` 运行时切换棋盘大小
- **绝对不要** 在 `gtp.cfg` 中关闭 `logAllGTPCommunication` 或移除 `logDir`

### kata-analyze 分析模式
- `start_analysis(color, max_moves)` 发送 `kata-analyze` 命令
- `_reader_loop()` 在 `_analysis_mode` 下识别 `info move ...` 行
- 必须 `_analysis_has_data = true` 后才认可 `=` 为 stop 响应
- `_process()` 在数据到达且 >=1.5s 后自动 `stop` 并 emit `analysis_received`
- 10s 超时保护
- `Vector2i(-2, -2)` = RESIGN，`Vector2i(-1, -1)` = PASS
- **`generate_move()` 必须先停分析**: 若 `_analysis_mode` 为 true 时直接发 `genmove`，响应会被分析模式吃掉导致 AI 卡死。`generate_move()` 已内置 `stop` + 重置逻辑

### 场景文件 (.tscn)
- 不手写 UID (如 `uid://xxx`)，让 Godot 自动生成
- 场景引用用 `res://` 路径
- 所有 .tscn Background ColorRect 使用宣纸色 `Color(0.95, 0.96, 0.94, 1)`
- Node2D 场景（tutorial/practice/replay/go_board）在代码中创建背景，size = `Vector2(1300, 740)` 覆盖 1280x720 视窗

## 文件说明

| 文件 | 作用 |
|------|------|
| `scripts/game_manager.gd` | Autoload 单例，章节管理、存档、成就、全局Theme、SGF解析 |
| `scripts/go_game.gd` | 围棋规则，支持 9/13/19 路 |
| `scripts/katago_engine.gd` | KataGo GTP 通信，动态棋盘/难度，`apply_card_attrs()` 按卡牌属性调参 |
| `scripts/story_data.gd` | 全部章节数据（对白、难度、梯度、残局、古谱） |
| `scripts/problem_data.gd` | 棋力塔题库(sanderland/tsumego 12000+题, 死活+手筋) + 棋魂等级 + 战力映射 |
| `scripts/achievement_data.gd` | 成就定义（100个成就，8个分类） |
| `scripts/quest_data.gd` | 任务定义（40个任务，4个分类） |
| `scripts/item_data.gd` | 装备定义（30件装备，4类型4稀有度，棋力塔掉落，属性加成） |
| `scripts/card_data.gd` | 棋魂卡定义（51张卡，5稀有度，个性属性1-100，碎片掉落表，商店/抽卡数据，升级系统） |
| `scripts/ui_theme.gd` | 全局UI设计系统（调色板、字号、间距、StyleBox/组件工厂方法） |
| `scripts/firebase_config.gd` | Firebase 配置常量(PROJECT_ID, API_KEY, RTDB_URL) |
| `scripts/firebase_client.gd` | Autoload 网络单例，Firestore REST(排行榜+擂台+好友) + RTDB REST(PvP+聊天) + SSE监听 |
| `scripts/rtdb_listener.gd` | Firebase RTDB SSE 监听器(HTTPClient长连接, 自动重连, put/patch合并) |
| `scenes/leaderboard/leaderboard.gd` | 全球排行榜 UI (三塔标签+Top50+自己排名) |
| `scenes/main_menu/` | 主菜单（存档选择 + 新游戏开场白） |
| `scenes/world_map/world_map.gd` | 水墨风格世界地图（Node2D+_draw()）：节点地图+地理装饰+章节入口+商店/抽卡/个人主页入口 |
| `docs/` | 故事大纲、plot、GAME_DEV_BRIEFING 等设计文档 |
| `tools/` | 生成/转换工具脚本 (generate_bgm/sounds/tsumego, check_tsumego) |
| `tools/data/` | 数据分析/修复工具 (_analyze_pairs, _check_numbering 等) |
| `scenes/ui/card_select_popup.gd` | 通用选卡弹窗(extends CanvasLayer)：battle/tower/triple 3种模式，拖拽+预设，5个场景共用 |
| `scenes/ui/shop_panel.gd` | 百宝阁商店面板(extends CanvasLayer)：碎片/装备双标签，详情弹窗+数量选择+购买，world_map调用 |
| `scenes/ui/gacha_panel.gd` | 天机坊抽卡面板(extends CanvasLayer)：棋魂卡/装备双卡池，单抽/十连+翻牌动画+结果展示，world_map调用 |
| `scenes/ui/achievement_panel.gd` | 成就图鉴面板(extends CanvasLayer)：按子分类显示100个成就解锁状态，world_map调用 |
| `scenes/ui/quest_panel.gd` | 任务日志面板(extends CanvasLayer)：按分类显示40个任务完成状态+奖励，world_map调用 |
| `scenes/ui/record_browser.gd` | 棋谱浏览面板(extends CanvasLayer)：列表显示已保存SGF棋谱(解析PB/PW/RE)，点击进入回放，world_map调用 |
| `scenes/ui/card_panel.gd` | 棋魂卡管理面板(extends CanvasLayer)：卡牌/碎片双标签，阵容拖拽+预设+卡牌详情(属性条/装备/升级/合成/分解)+碎片管理，world_map调用 |
| `scenes/ui/backpack_panel.gd` | 背包装备面板(extends CanvasLayer)：装备栏网格+碎片栏+装备/碎片详情弹窗+自动分解+一键分解+悬停提示，world_map调用 |
| `scenes/ui/friend_panel.gd` | 好友聊天面板(extends CanvasLayer)：好友/消息双标签，好友申请+列表+在线状态+气泡聊天(1.5s轮询)，profile_panel调用 |
| `scenes/ui/profile_panel.gd` | 个人主页协调器(extends CanvasLayer)：6标签(信息/卡牌/装备/好友/消息/更多)，子面板管理，world_map调用 |
| `scenes/ui/gambling_setup.gd` | 赌棋设置弹窗(extends CanvasLayer)：4档对手+4档倍率选择+赌局预览，信号confirmed/cancelled，world_map调用 |
| `scenes/story/intro.gd` | 视觉小说对话场景（底部面板+说话人+BBCode打字机+淡入淡出+环境音+选择分支） |
| `scenes/japan_map/japan_map.gd` | 日本副本地图（Node2D+_draw()）：5个jp章节节点+返回中原 |
| `scenes/go_board/go_board.gd` | 棋盘渲染 + 对弈 + 手动/提示/托管/残局/当湖/模仿棋/彩棋 + 形势判断 + 倍速, 右侧面板Scene Tree Labels(非draw_string) |
| `scenes/result/game_result.gd` | 对局结果 + 章节对白 + 多局进度 + 成就触发 |
| `scenes/practice/practice.gd` | 棋力塔场景：5座塔选择+解题双视图，逐层闯关，每10层大奖 |
| `scenes/qihun_tower/qihun_tower.gd` | 棋魂塔：三座独立塔(9/13/19路各300层)，三阶段棋魂卡自动挑战(布局/中盘/官子各配一卡)，双AI对弈 |
| `scenes/replay/replay_viewer.gd` | 棋谱回放场景 + 分析模式（推演变化+AI评估+悔一手+返回主线） |
| `scenes/triple_board/triple_board.gd` | 车轮战：同屏3盘9路棋，3个KataGo实例，byo-yomi读秒，每盘1棋魂卡+NPC能力对比+求助/托管 |
| `scenes/arena/arena.gd` | 擂台战：在线PvP+NPC混合排名挑战，Firestore同步阵容+乐观并发排名交换(Node2D+_draw()) |
| `scenes/pvp_lobby/pvp_lobby.gd` | 好友约战大厅：创建/加入房间，RTDB SSE实时匹配(Node2D+_draw()) |
| `scenes/oshirogo/oshirogo.gd` | 御城碁锦标赛：主线章节+可重复，Lv1-10动态难度，日本/天下棋手池，随机选手+种子赛程(Node2D+_draw()) |
| `scenes/tutorial/tutorial.gd` | 过百龄教学关（5步交互式教学） |
| `assets/fonts/` | LXGW文楷Lite字体 (SIL OFL) |
| `assets/textures/` | 棋盘木纹贴图 (CC0) |
| `assets/audio/` | 游戏音效WAV (落子/提子/读秒/胜负/按钮, 程序生成) |
| `engines/katago/gtp.cfg` | KataGo 配置 |

## 常见问题

- **AI 不下棋**: 检查 `engines/katago/` 下是否有 `katago.exe`、`default_model.bin.gz` 和 `b18c384nbt-humanv0.bin.gz`
- **Parse Error**: 检查是否误加了类型注解或 `class_name`
- **场景加载失败**: 检查 .tscn 文件中是否有无效 UID
- **字体/贴图 preload 报错**: Godot 编辑器未导入的文件不能 preload/load，需用 `FileAccess` + `FontFile.data` 或 `Image.load()` + `ImageTexture.create_from_image()` 运行时加载
- **CanvasLayer 下文字白色**: Theme 继承被 CanvasLayer 打断，需在 .tscn 中显式设置 `theme_override_colors/font_color`
- **KataGo Pipe 报错(快速退出)**: 场景切换前需调用 `katago.stop_engine()`，reader 线程需检查 `get_line()` 返回值
