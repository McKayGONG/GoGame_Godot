extends Control

## 通用对话场景 — 视觉小说风格
## 底部面板 + 说话人标签 + 打字机效果(BBCode兼容) + 淡入淡出 + 环境音
## 从 GameManager.dialogue_pages 读取页面
## 结束后跳转到 GameManager.dialogue_next_scene
## 支持末尾选择按钮（GameManager.dialogue_choice_data）

const InkWash = preload("res://scripts/ink_wash.gd")

# 说话人颜色
const NPC_NAME_COLOR = Color(0.55, 0.35, 0.12)
const NPC_TEXT_COLOR = Color(0.25, 0.2, 0.12)
const SPIRIT_NAME_COLOR = Color(0.2, 0.3, 0.6)
const SPIRIT_TEXT_COLOR = Color(0.2, 0.25, 0.45)
const NARRATOR_TEXT_COLOR = Color(0.2, 0.18, 0.15)

# 章节→默认插画主题
var CHAPTER_THEMES = {
	"ch1": "study", "": "study",
	"ch2": "duel",
	"ch2_boss": "dramatic",
	"ch2_danghu": "battle",
	"ch2_kangxi": "palace",
	"ch3": "lakeside",
	"ch3_qianlong": "palace",
	"ch3_search": "journey",
	"ch3_yubi": "palace",
	"ch3_japan_triple": "sea",
	"ch3_japan": "sea",
	"ch4": "spiritual",
	"ch_gambling": "town",
	"jp1": "japanese", "jp2": "japanese", "jp3": "japanese",
	"jp4": "japanese", "jp5": "japanese",
}

# 主题→环境音映射
var THEME_AMBIENT = {
	"battle": "ambient_rain",
	"dramatic": "ambient_rain",
	"sea": "ambient_waves",
	"japanese": "ambient_waves",
}

var story_pages = []
var current_page = 0
var full_text = ""  # 当前页纯文本(含BBCode)
var typing = false
var choice_showing = false
var page_themes = []  # per-page 主题
var _current_art_theme = ""

@onready var story_text = $DialoguePanel/MarginContainer/StoryText
@onready var hint = $ContinueHint
@onready var timer = $TypewriterTimer
@onready var speaker_label = $SpeakerLabel
@onready var dialogue_panel = $DialoguePanel


func _ready():
	hint.visible = false
	speaker_label.text = ""
	timer.timeout.connect(_on_type_char)
	$Background.visible = false

	# 面板样式: 半透明卷轴
	var panel_style = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.95, 0.93, 0.88, 0.88)
	panel_style.corner_radius_top_left = 8
	panel_style.corner_radius_top_right = 8
	panel_style.corner_radius_bottom_left = 8
	panel_style.corner_radius_bottom_right = 8
	panel_style.border_width_top = 2
	panel_style.border_color = Color(0.6, 0.45, 0.2, 0.6)
	dialogue_panel.add_theme_stylebox_override("panel", panel_style)

	# 字体覆盖
	var font = ThemeDB.fallback_font
	if font:
		speaker_label.add_theme_font_override("font", font)
		hint.add_theme_font_override("font", font)

	# 初始透明(淡入用)
	dialogue_panel.modulate.a = 0.0
	speaker_label.modulate.a = 0.0

	# 从 GameManager 读取对话内容
	var pname = GameManager.player_name if GameManager.player_name != "" else "少年"
	var raw = GameManager.dialogue_pages
	story_pages = []
	for page in raw:
		story_pages.append(page.replace("{name}", pname))
	if story_pages.size() == 0:
		_go_next()
		return

	# per-page 主题
	page_themes = GameManager.dialogue_themes

	# 启动环境音
	var first_theme = _get_page_theme(0)
	_start_ambient(first_theme)

	_show_page(0)


func _draw():
	# 宣纸背景
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.95, 0.96, 0.94))
	# 绘制主题插画
	var art_theme = _current_art_theme if _current_art_theme != "" else CHAPTER_THEMES.get(GameManager.current_chapter, "study")
	_draw_theme(art_theme)


func _draw_theme(art_theme):
	match art_theme:
		"study": InkWash.draw_scene_study(self)
		"duel": InkWash.draw_scene_duel(self)
		"dramatic": InkWash.draw_scene_dramatic(self)
		"battle": InkWash.draw_scene_battle(self)
		"palace": InkWash.draw_scene_palace(self)
		"lakeside": InkWash.draw_scene_lakeside(self)
		"journey": InkWash.draw_scene_journey(self)
		"sea": InkWash.draw_scene_sea(self)
		"spiritual": InkWash.draw_scene_spiritual(self)
		"japanese": InkWash.draw_scene_japanese(self)
		"town": InkWash.draw_scene_town(self)
		"victory": InkWash.draw_scene_victory(self)
		"defeat": InkWash.draw_scene_defeat(self)
		_: InkWash.draw_scene_study(self)


func _get_page_theme(page_idx):
	if page_themes.size() > page_idx:
		return page_themes[page_idx]
	elif page_themes.size() > 0:
		return page_themes[-1]
	return CHAPTER_THEMES.get(GameManager.current_chapter, "study")


func _start_ambient(theme):
	var ambient_name = THEME_AMBIENT.get(theme, "ambient_wind")
	GameManager.play_ambient(ambient_name)


func _parse_speaker(page_text):
	# 解析 [npc=XXX] 或 [spirit=XXX] 标签
	# 返回 {name, type, text}
	if page_text.begins_with("[npc="):
		var end = page_text.find("]")
		if end > 5:
			var name = page_text.substr(5, end - 5)
			var text = page_text.substr(end + 1)
			return {"name": name, "type": "npc", "text": text}
	elif page_text.begins_with("[spirit="):
		var end = page_text.find("]")
		if end > 8:
			var name = page_text.substr(8, end - 8)
			var text = page_text.substr(end + 1)
			return {"name": name, "type": "spirit", "text": text}
	return {"name": "", "type": "narrator", "text": page_text}


func _show_page(page_idx):
	current_page = page_idx

	# 更新背景主题
	var new_theme = _get_page_theme(page_idx)
	if new_theme != _current_art_theme:
		_current_art_theme = new_theme
		queue_redraw()
		# 切换环境音
		var ambient_name = THEME_AMBIENT.get(new_theme, "ambient_wind")
		if ambient_name != GameManager._current_ambient:
			_start_ambient(new_theme)

	# 解析说话人
	var parsed = _parse_speaker(story_pages[page_idx])
	full_text = parsed["text"]

	# 设置说话人标签和文字颜色
	match parsed["type"]:
		"npc":
			speaker_label.text = parsed["name"]
			speaker_label.add_theme_color_override("font_color", NPC_NAME_COLOR)
			story_text.add_theme_color_override("default_color", NPC_TEXT_COLOR)
		"spirit":
			speaker_label.text = parsed["name"]
			speaker_label.add_theme_color_override("font_color", SPIRIT_NAME_COLOR)
			story_text.add_theme_color_override("default_color", SPIRIT_TEXT_COLOR)
		_:
			speaker_label.text = ""
			story_text.add_theme_color_override("default_color", NARRATOR_TEXT_COLOR)

	# 设置文本(BBCode)
	story_text.text = full_text
	story_text.visible_characters = 0

	hint.visible = false
	typing = true

	# 淡入动画
	var tween = create_tween().set_parallel(true)
	tween.tween_property(dialogue_panel, "modulate:a", 1.0, 0.3)
	tween.tween_property(speaker_label, "modulate:a", 1.0, 0.3)

	# 启动打字机
	timer.start()


func _on_type_char():
	if story_text.visible_characters < story_text.get_total_character_count():
		story_text.visible_characters += 1
	else:
		timer.stop()
		typing = false
		hint.visible = true


func _input(event):
	if choice_showing:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if typing:
			# 点击跳过打字机 — 立即显示全部
			timer.stop()
			story_text.visible_characters = -1
			typing = false
			hint.visible = true
		else:
			if current_page < story_pages.size() - 1:
				# 淡出当前，然后淡入下一页
				_fade_to_next_page()
			else:
				# 最后一页：检查是否有选择
				if GameManager.dialogue_choice_data != null:
					_show_choices()
				else:
					GameManager.stop_ambient()
					_go_next()


func _fade_to_next_page():
	hint.visible = false
	var tween = create_tween().set_parallel(true)
	tween.tween_property(dialogue_panel, "modulate:a", 0.0, 0.15)
	tween.tween_property(speaker_label, "modulate:a", 0.0, 0.15)
	tween.chain().tween_callback(_on_fade_out_done)


func _on_fade_out_done():
	_show_page(current_page + 1)


func _go_next():
	# 对白结束后赠卡（ch1棋魂觉醒等）
	var ch = GameManager.chapter_data
	if ch and ch.has("grant_card"):
		var card_id = ch["grant_card"]
		if not GameManager.owned_cards.has(card_id):
			GameManager.owned_cards.append(card_id)
			if GameManager.active_card == "":
				GameManager.active_card = card_id
			if GameManager.default_battle_cards.size() < 3:
				GameManager.default_battle_cards.append(card_id)
			for preset in GameManager.battle_presets:
				if preset["cards"].size() < 3:
					preset["cards"].append(card_id)
			GameManager.save_progress()
	var next = GameManager.dialogue_next_scene
	if next == "":
		next = "res://scenes/main_menu/main_menu.tscn"
	get_tree().change_scene_to_file(next)


func _show_choices():
	choice_showing = true
	hint.visible = false

	var data = GameManager.dialogue_choice_data
	var pname = GameManager.player_name if GameManager.player_name != "" else "少年"

	# 显示选择提示文字
	var prompt = data.get("prompt", "")
	if prompt != "":
		story_text.text = prompt.replace("{name}", pname)
		story_text.visible_characters = -1

	# 创建选择按钮容器
	var vbox = VBoxContainer.new()
	vbox.name = "ChoiceBox"
	vbox.add_theme_constant_override("separation", 12)

	# 定位在面板内下方
	var panel_pos = dialogue_panel.global_position
	var panel_size = dialogue_panel.size
	vbox.position = Vector2(panel_pos.x + 50, panel_pos.y + panel_size.y + 10)
	vbox.size = Vector2(panel_size.x - 100, 0)

	var choices = data.get("choices", [])
	for c in choices:
		var btn = Button.new()
		btn.text = c.get("text", "???").replace("{name}", pname)
		btn.custom_minimum_size = Vector2(0, 45)
		btn.add_theme_font_size_override("font_size", 18)
		btn.pressed.connect(_on_choice_selected.bind(c, data.get("store_key", "")))
		vbox.add_child(btn)

	add_child(vbox)


func _on_choice_selected(choice, store_key):
	# 1. 存储选择值
	if store_key != "":
		GameManager.set(store_key, choice.get("value", ""))

	# 2. 如果选择要求直接完成章节（跳过对弈）
	var complete_ch = choice.get("complete_chapter", "")
	if complete_ch != "":
		GameManager.complete_chapter(complete_ch)

	# 2b. 解锁成就
	var unlock_ach = choice.get("unlock_achievement", "")
	if unlock_ach != "":
		GameManager.unlock_achievement(unlock_ach)

	# 2c. 开始章节（用于 ch3 选择后重新加载正确章节数据）
	var start_ch = choice.get("start_chapter", "")
	if start_ch != "":
		GameManager.start_chapter(start_ch)

	# 2d. 开始当湖十局指定局
	var danghu_start = choice.get("start_danghu_game", -1)
	if danghu_start >= 0:
		GameManager.start_danghu_game(danghu_start)

	# 3. 清除选择数据
	GameManager.dialogue_choice_data = null

	# 4. 停止环境音
	GameManager.stop_ambient()

	# 5. 导航
	var pname = GameManager.player_name if GameManager.player_name != "" else "少年"
	var pages = choice.get("pages", [])
	var next_scene = choice.get("next_scene", GameManager.dialogue_next_scene)

	if pages.size() > 0:
		var replaced = []
		for p in pages:
			replaced.append(p.replace("{name}", pname))
		GameManager.dialogue_pages = replaced
		GameManager.dialogue_next_scene = next_scene
		GameManager.dialogue_themes = []  # 选择后的页面用默认主题
		get_tree().change_scene_to_file("res://scenes/story/intro.tscn")
	else:
		if next_scene == "":
			next_scene = "res://scenes/main_menu/main_menu.tscn"
		get_tree().change_scene_to_file(next_scene)
