extends Control

## 对局结果场景
## 显示胜负 + 比分 + 章节对白
## 赢 → 完成章节 → 显示胜利对白 → 返回地图
## 输 → 显示失败对白 → 可重试
## 当湖十局：赢 → 下一局 / 全部完成

const InkWash = preload("res://scripts/ink_wash.gd")
const CardDataScript = preload("res://scripts/card_data.gd")
const UITheme = preload("res://scripts/ui_theme.gd")

@onready var result_title = $Scroll/VBox/ResultTitle
@onready var result_detail = $Scroll/VBox/ResultDetail
@onready var npc_dialogue = $Scroll/VBox/NpcDialogue
@onready var next_btn = $Scroll/VBox/NextButton
@onready var replay_btn = $Scroll/VBox/ReplayButton
@onready var save_record_btn = $Scroll/VBox/SaveRecordButton
@onready var retry_btn = $Scroll/VBox/RetryButton

var is_danghu = false
var danghu_all_done = false
var is_oshirogo = false
var gold_earned = 0
var _player_won = false


func _ready():
	$Background.visible = false
	GameManager.stop_bgm()
	var result = GameManager.last_result

	next_btn.pressed.connect(_on_next)
	retry_btn.pressed.connect(_on_retry)
	var menu_btn = get_node_or_null("Scroll/VBox/MenuButton")
	if menu_btn:
		menu_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/world_map/world_map.tscn"))
	if replay_btn:
		replay_btn.pressed.connect(_on_replay)
		# 残局模式隐藏回放
		if result.get("reason", "") == "puzzle":
			replay_btn.visible = false
	if save_record_btn:
		save_record_btn.pressed.connect(_on_save_record)
		if result.get("reason", "") == "puzzle":
			save_record_btn.visible = false

	var winner = result.get("winner", 0)
	var reason = result.get("reason", "")
	var scores = result.get("scores", {})
	var player_won = (winner == GameManager.player_color)
	var ch = GameManager.chapter_data

	# 残局特殊处理
	if reason == "puzzle":
		player_won = (winner == 1)

	# 控分模式：特殊胜负判定
	if result.get("controlled_loss_success") != null:
		player_won = result["controlled_loss_success"]

	# 车轮战：根据三盘棋结果判胜负
	var is_triple = (reason == "triple_board")
	if is_triple:
		var triple = result.get("triple_results", [])
		var t_wins = 0
		for tr in triple:
			if tr.get("player_won", false):
				t_wins += 1
		player_won = t_wins >= 2

	# 检测当湖十局模式
	if ch and ch.get("is_danghu", false):
		is_danghu = true

	# 检测御城碁模式
	if GameManager.oshirogo_active:
		is_oshirogo = true

	# 保存胜负状态供 _draw 使用
	_player_won = player_won
	queue_redraw()

	# 音效：胜利/失败
	if player_won:
		GameManager.play_sfx("victory")
	else:
		GameManager.play_sfx("defeat")

	# PvP 模式：简化结果，不触发章节/成就
	if result.get("is_pvp", false):
		var opp = result.get("pvp_opponent", "对手")
		var score_str = result.get("pvp_score_str", "")
		if player_won:
			result_title.text = "你赢了！"
			result_title.add_theme_color_override("font_color", UITheme.CLR_VICTORY)
		else:
			result_title.text = "你输了"
			result_title.add_theme_color_override("font_color", UITheme.CLR_DEFEAT)
		result_detail.text = "好友约战 vs %s\n%s" % [opp, score_str]
		npc_dialogue.text = ""
		next_btn.text = "返回"
		next_btn.visible = true
		retry_btn.visible = false
		if replay_btn:
			replay_btn.visible = true
		if save_record_btn:
			save_record_btn.visible = true
		return

	if player_won:
		if is_triple:
			var t_wins = 0
			for tr in result.get("triple_results", []):
				if tr.get("player_won", false):
					t_wins += 1
			if t_wins == 3:
				result_title.text = "施襄夏 大获全胜！"
			else:
				result_title.text = "施襄夏 以%d:%d获胜！" % [t_wins, 3 - t_wins]
		elif result.get("controlled_loss_success") == true:
			result_title.text = "和棋成功！"
		else:
			result_title.text = "你赢了！"
		result_title.add_theme_color_override("font_color", UITheme.CLR_VICTORY)
		if is_oshirogo:
			# 御城碁: 每轮递增奖金, 不走 complete_chapter
			var round_rewards = [50, 100, 150, 200]
			var rd = GameManager.oshirogo_round
			if rd >= 0 and rd < round_rewards.size():
				gold_earned = round_rewards[rd]
				GameManager.add_gold(gold_earned)
			# advance 会在 _on_next 中调用
		elif is_danghu:
			# 多局模式：每赢一局发金币
			var per_win = ch.get("danghu_gold_per_win", 0) if ch else 0
			if per_win > 0:
				gold_earned = per_win
				GameManager.add_gold(per_win)
			danghu_all_done = GameManager.complete_danghu_game()
			if danghu_all_done:
				GameManager.complete_chapter(ch.get("id", ""))
				# 成就触发
				var ch_id = ch.get("id", "")
				if ch_id == "ch2_danghu":
					GameManager.unlock_achievement("meet_xuelei")
				elif ch_id == "ch3":
					GameManager.unlock_achievement("meet_danghu")
		else:
			if ch:
				# 通关金币奖励
				var first_time = not GameManager.is_chapter_completed(ch.get("id", ""))
				GameManager.complete_chapter(ch.get("id", ""))
				var reward = ch.get("gold_reward", 0) if first_time else 15
				if reward > 0:
					gold_earned = reward
					GameManager.add_gold(reward)
				# 成就触发
				var ch_id = ch.get("id", "")
				if ch_id == "ch1":
					GameManager.unlock_achievement("meet_guobailing")
				elif ch_id == "ch2":
					GameManager.unlock_achievement("meet_xuxingyou")
				elif ch_id == "ch2_boss":
					GameManager.unlock_achievement("meet_huanglongshi")
				elif ch_id == "ch2_kangxi":
					GameManager.unlock_achievement("meet_kangxi")
				elif ch_id == "ch3_qianlong":
					GameManager.unlock_achievement("meet_qianlong")
				elif ch_id == "ch3_search":
					GameManager.unlock_achievement("meet_fanxiping_search")
				elif ch_id == "ch3_yubi":
					GameManager.unlock_achievement("meet_yubi")
				elif ch_id == "ch3_japan_triple":
					GameManager.unlock_achievement("meet_japan_triple")
				elif ch_id == "ch3_japan":
					GameManager.unlock_achievement("meet_japan")
				elif ch_id == "ch4":
					GameManager.unlock_achievement("meet_qihun")
	else:
		if is_triple:
			var t_wins = 0
			for tr in result.get("triple_results", []):
				if tr.get("player_won", false):
					t_wins += 1
			result_title.text = "施襄夏 以%d:%d落败" % [t_wins, 3 - t_wins]
		elif result.get("controlled_loss_success") == false:
			result_title.text = "和棋失败"
		else:
			result_title.text = "你输了"
		result_title.add_theme_color_override("font_color", UITheme.CLR_DEFEAT)

	# 里程碑成就 + 统计
	var g = GameManager.current_game
	if g:
		if g.move_count >= 100:
			GameManager.unlock_achievement("hundred_moves")
		if g.move_count >= 200:
			GameManager.unlock_achievement("two_hundred_moves")
		if g.move_count >= 300:
			GameManager.unlock_achievement("three_hundred_moves")
		if g.move_count > GameManager.stats["longest_game"]:
			GameManager.stats["longest_game"] = g.move_count
		var total_cap = g.captured.get(GameManager.player_color, 0)
		if total_cap >= 10:
			GameManager.unlock_achievement("big_capture")
		if total_cap >= 30:
			GameManager.unlock_achievement("massive_capture")
		if total_cap > GameManager.stats["biggest_capture"]:
			GameManager.stats["biggest_capture"] = total_cap
		# 累计提子成就
		GameManager.stats["total_captures"] += total_cap
		if GameManager.stats["total_captures"] >= 100:
			GameManager.unlock_achievement("capture_100")
		if GameManager.stats["total_captures"] >= 500:
			GameManager.unlock_achievement("capture_500")
		if GameManager.stats["total_captures"] >= 1000:
			GameManager.unlock_achievement("capture_1000")

	# 对局统计
	GameManager.stats["total_games"] += 1
	var ch_id = ch.get("id", "") if ch else ""

	# 棋盘尺寸记录
	var bs = g.board_size if g else 9
	if player_won:
		if bs == 9: GameManager.stats["wins_9x9"] += 1
		elif bs == 13: GameManager.stats["wins_13x13"] += 1
		elif bs == 19: GameManager.stats["wins_19x19"] += 1

	if player_won:
		GameManager.stats["total_wins"] += 1
		GameManager.stats["consecutive_wins"] += 1
		if GameManager.stats["consecutive_wins"] > GameManager.stats["best_streak"]:
			GameManager.stats["best_streak"] = GameManager.stats["consecutive_wins"]
		if GameManager.player_color == 1:
			GameManager.stats["wins_as_black"] += 1
		else:
			GameManager.stats["wins_as_white"] += 1
		GameManager.unlock_achievement("first_win")
		if GameManager.stats["total_wins"] >= 10: GameManager.unlock_achievement("wins_10")
		if GameManager.stats["total_wins"] >= 30: GameManager.unlock_achievement("wins_30")
		if GameManager.stats["total_wins"] >= 50: GameManager.unlock_achievement("wins_50")
		if GameManager.stats["consecutive_wins"] >= 3: GameManager.unlock_achievement("streak_3")
		if GameManager.stats["consecutive_wins"] >= 5: GameManager.unlock_achievement("streak_5")
		if GameManager.stats["consecutive_wins"] >= 10: GameManager.unlock_achievement("streak_10")
		if GameManager.player_color == 2:
			GameManager.unlock_achievement("win_as_white")
		if GameManager.stats["wins_as_black"] > 0 and GameManager.stats["wins_as_white"] > 0:
			GameManager.unlock_achievement("win_both_colors")
		if GameManager.stats["wins_9x9"] > 0 and GameManager.stats["wins_13x13"] > 0 and GameManager.stats["wins_19x19"] > 0:
			GameManager.unlock_achievement("win_all_sizes")
	else:
		GameManager.stats["total_losses"] += 1
		GameManager.stats["consecutive_wins"] = 0
		GameManager.unlock_achievement("first_loss")

	# 对局数成就
	if GameManager.stats["total_games"] >= 10: GameManager.unlock_achievement("games_10")
	if GameManager.stats["total_games"] >= 30: GameManager.unlock_achievement("games_30")
	if GameManager.stats["total_games"] >= 50: GameManager.unlock_achievement("games_50")
	if GameManager.stats["total_games"] >= 100: GameManager.unlock_achievement("games_100")

	# 不认输成就
	if GameManager.stats["total_wins"] >= 20 and GameManager.stats["total_resignations"] == 0:
		GameManager.unlock_achievement("never_resign")

	# 险胜
	if player_won and reason == "score" and scores.size() > 0:
		var b_score = scores.get("black", 0.0)
		var w_score = scores.get("white", 0.0)
		if abs(b_score - w_score) <= 3.0:
			GameManager.unlock_achievement("close_win")

	# 对手认输
	if player_won and reason == "resign":
		GameManager.unlock_achievement("opponent_resign")

	# 赌棋统计
	var is_gambling = result.get("is_gambling", false)
	if is_gambling:
		GameManager.stats["gambling_games"] += 1
		GameManager.unlock_achievement("first_gambling")
		if player_won:
			GameManager.unlock_achievement("gambling_win")
		var gp = result.get("gambling_balance", 0)
		GameManager.stats["gambling_profit"] += gp
		if GameManager.stats["gambling_profit"] >= 100:
			GameManager.unlock_achievement("gambling_profit_100")
		if GameManager.stats["gambling_profit"] >= 500:
			GameManager.unlock_achievement("gambling_profit_500")

	# 日本章节成就
	if ch_id == "jp1" and player_won: GameManager.unlock_achievement("meet_dosaku")
	if ch_id == "jp2" and player_won: GameManager.unlock_achievement("meet_jouwa")
	if ch_id == "jp3" and player_won: GameManager.unlock_achievement("meet_inseki")
	if ch_id == "jp4" and player_won: GameManager.unlock_achievement("meet_shusaku")
	if ch_id == "jp5" and player_won: GameManager.unlock_achievement("meet_goseigen")

	# 全通关成就
	var china_ids = ["ch1", "ch2", "ch2_boss", "ch2_danghu", "ch2_kangxi", "ch3",
		"ch3_qianlong", "ch3_search", "ch3_yubi", "ch3_japan_triple", "ch3_japan", "ch4"]
	var japan_ids = ["jp1", "jp2", "jp3", "jp4", "jp5"]
	var all_china = true
	for cid in china_ids:
		if not GameManager.is_chapter_completed(cid):
			all_china = false
			break
	if all_china: GameManager.unlock_achievement("all_china")
	var all_jp = true
	for jid in japan_ids:
		if not GameManager.is_chapter_completed(jid):
			all_jp = false
			break
	if all_jp: GameManager.unlock_achievement("all_japan")
	if all_china and all_jp: GameManager.unlock_achievement("all_chapters")

	# 康熙选择成就
	if ch_id == "ch2_kangxi" and player_won:
		if GameManager.kangxi_choice == "yield": GameManager.unlock_achievement("kangxi_yield")
		if GameManager.kangxi_choice == "fight": GameManager.unlock_achievement("kangxi_fight")

	# 控分成就
	if result.get("controlled_loss_success") == true:
		GameManager.unlock_achievement("controlled_loss")

	# 人字成就
	if result.get("ren_pattern_achieved") == true:
		GameManager.unlock_achievement("ren_pattern")

	GameManager.save_progress()
	GameManager.check_quests()

	# 车轮战：隐藏回放和保存按钮，显示三盘棋战绩
	if is_triple:
		if replay_btn:
			replay_btn.visible = false
		if save_record_btn:
			save_record_btn.visible = false
		var detail_parts = []
		for tr in result.get("triple_results", []):
			var mark = "胜" if tr.get("player_won", false) else "负"
			var r = tr.get("reason", "")
			var suffix = ""
			if r == "timeout":
				suffix = "(超时)"
			elif r == "resign_player":
				suffix = "(认输)"
			elif r == "resign_ai":
				suffix = "(对手认输)"
			elif r == "score":
				var sc = tr.get("scores", {})
				if sc.size() > 0:
					suffix = "(黑%.1f 白%.1f)" % [sc.get("black", 0), sc.get("white", 0)]
			detail_parts.append("vs %s: %s %s" % [tr.get("npc_name", "?"), mark, suffix])
		result_detail.text = "\n".join(detail_parts)

	# 比分详情
	elif reason == "score" and scores.size() > 0:
		var detail = ""
		var rt = scores.get("result_text", "")
		if rt != "":
			# KataGo final_score 结果
			if rt.begins_with("B+"):
				detail = "黑方胜 %s 目" % rt.substr(2)
			elif rt.begins_with("W+"):
				detail = "白方胜 %s 目" % rt.substr(2)
			else:
				detail = "和棋"
		else:
			detail = "黑方: %.1f 目  白方: %.1f 目" % [scores.get("black", 0), scores.get("white", 0)]
		if is_danghu:
			var gi = GameManager.get_current_danghu_index()
			var title = ch.get("subtitle", "第%d局" % (gi + 1))
			detail = "%s · 第%d局  %s" % [title, gi + 1, detail]
		result_detail.text = detail
	elif reason == "resign":
		var detail = "%s认输" % GameManager.current_npc if player_won else "你认输了"
		if is_danghu:
			var gi = GameManager.get_current_danghu_index()
			var title = ch.get("subtitle", "第%d局" % (gi + 1))
			detail = "%s · 第%d局  %s" % [title, gi + 1, detail]
		result_detail.text = detail
	elif reason == "puzzle":
		result_detail.text = "找到了「神之一手」！"
	else:
		result_detail.text = ""

	# 金币奖励显示
	if gold_earned > 0:
		var gold_label = Label.new()
		gold_label.text = "+%d 银两" % gold_earned
		gold_label.add_theme_font_size_override("font_size", 20)
		gold_label.add_theme_color_override("font_color", UITheme.CLR_GOLD)
		gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		$Scroll/VBox.add_child(gold_label)
		$Scroll/VBox.move_child(gold_label, result_detail.get_index() + 1)

	# 彩棋赌棋结算显示
	if GameManager.last_result.get("is_gambling", false):
		var gc = GameManager.last_result.get("gambling_config", {})
		var pc = GameManager.last_result.get("gambling_player_captures", 0)
		var oc = GameManager.last_result.get("gambling_opponent_captures", 0)
		var balance = GameManager.last_result.get("gambling_balance", 0)
		var earn_rate = gc.get("capture_earn", 1)
		var lose_rate = gc.get("capture_lose", 1)
		var gambling_label = Label.new()
		var lines = "吃子收入: +%d银两 (吃%d子×%d)\n" % [pc * earn_rate, pc, earn_rate]
		lines += "被吃支出: -%d银两 (被吃%d子×%d)\n" % [oc * lose_rate, oc, lose_rate]
		if player_won:
			lines += "胜利奖金: +%d银两\n" % gc.get("win_bonus", 0)
		else:
			var pen = gc.get("lose_penalty", 0)
			if pen > 0:
				lines += "败局罚金: -%d银两\n" % pen
		var prefix = "+" if balance >= 0 else ""
		lines += "总计: %s%d银两" % [prefix, balance]
		gambling_label.text = lines
		gambling_label.add_theme_font_size_override("font_size", 16)
		gambling_label.add_theme_color_override("font_color", UITheme.CLR_GOLD if balance >= 0 else UITheme.CLR_DEFEAT)
		gambling_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		$Scroll/VBox.add_child(gambling_label)
		$Scroll/VBox.move_child(gambling_label, result_detail.get_index() + 1)

	# 精魄奖励（出战卡每张各得）
	var bc = GameManager.battle_cards
	if bc.size() > 0 and reason != "puzzle":
		var bsize = g.board_size if g else 9
		var spirit_per_card = GameManager.get_battle_spirit_reward(bsize, player_won)
		GameManager.spirit_essence += spirit_per_card * bc.size()
		GameManager.save_progress()

		var spirit_box = VBoxContainer.new()
		spirit_box.add_theme_constant_override("separation", 6)

		var sp_header = Label.new()
		sp_header.text = "· 精魄 +%d ·" % (spirit_per_card * bc.size())
		sp_header.add_theme_font_override("font", ThemeDB.fallback_font)
		sp_header.add_theme_font_size_override("font_size", 16)
		sp_header.add_theme_color_override("font_color", UITheme.CLR_SPIRIT)
		sp_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		spirit_box.add_child(sp_header)

		var card_row = HBoxContainer.new()
		card_row.add_theme_constant_override("separation", 10)
		card_row.alignment = BoxContainer.ALIGNMENT_CENTER
		spirit_box.add_child(card_row)

		for cid in bc:
			var card = CardDataScript.get_card(cid)
			if not card:
				continue
			var clv = GameManager.get_card_level(cid)
			var sp_cost = CardDataScript.get_spirit_cost(clv)
			var tc = CardDataScript.get_tier_color(card["tier"])

			# 卡牌面板
			var card_panel = PanelContainer.new()
			card_panel.custom_minimum_size = Vector2(120, 155)
			var cs = StyleBoxFlat.new()
			cs.bg_color = UITheme.get_rarity_bg_color(card["tier"])
			cs.border_color = tc
			cs.set_border_width_all(2)
			cs.set_corner_radius_all(6)
			cs.content_margin_left = 4
			cs.content_margin_right = 4
			cs.content_margin_top = 2
			cs.content_margin_bottom = 4
			card_panel.add_theme_stylebox_override("panel", cs)
			card_row.add_child(card_panel)

			var cv = VBoxContainer.new()
			cv.add_theme_constant_override("separation", 1)
			card_panel.add_child(cv)

			# 稀有度条
			var strip = ColorRect.new()
			strip.custom_minimum_size = Vector2(0, 12)
			strip.color = Color(tc.r, tc.g, tc.b, 0.25)
			cv.add_child(strip)
			var tier_lbl = Label.new()
			tier_lbl.text = CardDataScript.get_tier_name(card["tier"])
			tier_lbl.add_theme_font_override("font", ThemeDB.fallback_font)
			tier_lbl.add_theme_font_size_override("font_size", 9)
			tier_lbl.add_theme_color_override("font_color", tc)
			tier_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tier_lbl.position = Vector2(0, 0)
			tier_lbl.size = Vector2(112, 12)
			strip.add_child(tier_lbl)

			# 图标
			var icon_lbl = Label.new()
			icon_lbl.text = card["icon"]
			icon_lbl.add_theme_font_override("font", ThemeDB.fallback_font)
			icon_lbl.add_theme_font_size_override("font_size", 26)
			icon_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
			icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cv.add_child(icon_lbl)

			# 名字
			var name_lbl = Label.new()
			name_lbl.text = card["name"]
			name_lbl.add_theme_font_override("font", ThemeDB.fallback_font)
			name_lbl.add_theme_font_size_override("font_size", 12)
			name_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
			name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cv.add_child(name_lbl)

			# 精魄 +N
			var sp_lbl = Label.new()
			sp_lbl.text = "精魄 +%d" % spirit_per_card
			sp_lbl.add_theme_font_override("font", ThemeDB.fallback_font)
			sp_lbl.add_theme_font_size_override("font_size", 11)
			sp_lbl.add_theme_color_override("font_color", UITheme.CLR_SPIRIT)
			sp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cv.add_child(sp_lbl)

			# 升级进度条
			if sp_cost > 0:
				var bar = ProgressBar.new()
				bar.custom_minimum_size = Vector2(0, 10)
				bar.max_value = sp_cost
				bar.value = mini(GameManager.spirit_essence, sp_cost)
				bar.show_percentage = false
				var bar_bg = StyleBoxFlat.new()
				bar_bg.bg_color = Color(0.85, 0.82, 0.88)
				bar_bg.set_corner_radius_all(3)
				bar.add_theme_stylebox_override("background", bar_bg)
				var bar_fill = StyleBoxFlat.new()
				bar_fill.bg_color = Color(0.5, 0.25, 0.7)
				bar_fill.set_corner_radius_all(3)
				bar.add_theme_stylebox_override("fill", bar_fill)
				cv.add_child(bar)

				var prog_lbl = Label.new()
				prog_lbl.text = "%d/%d" % [mini(GameManager.spirit_essence, sp_cost), sp_cost]
				prog_lbl.add_theme_font_override("font", ThemeDB.fallback_font)
				prog_lbl.add_theme_font_size_override("font_size", 9)
				prog_lbl.add_theme_color_override("font_color", UITheme.TEXT_MEDIUM)
				prog_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				cv.add_child(prog_lbl)
			else:
				var max_lbl = Label.new()
				max_lbl.text = "(满级)"
				max_lbl.add_theme_font_override("font", ThemeDB.fallback_font)
				max_lbl.add_theme_font_size_override("font_size", 10)
				max_lbl.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
				max_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				cv.add_child(max_lbl)

		$Scroll/VBox.add_child(spirit_box)
		var sp_insert = result_detail.get_index() + 1
		if gold_earned > 0:
			sp_insert += 1
		if GameManager.last_result.get("is_gambling", false):
			sp_insert += 1
		$Scroll/VBox.move_child(spirit_box, sp_insert)

	# NPC 对白 — 赢了不显示(后面"继续"会出现完整对白), 当湖进度/御城碁除外
	if player_won:
		if is_oshirogo:
			var round_names = ["八强赛", "四强赛", "半决赛", "决赛"]
			var rd = GameManager.oshirogo_round
			var rd_name = round_names[rd] if rd >= 0 and rd < 4 else "决赛"
			if rd == 3:
				npc_dialogue.text = "御城碁 · %s 胜利！\n\n准备迎接最后的决赛！" % rd_name
			else:
				npc_dialogue.text = "御城碁 · %s 胜利！\n\n下一轮的对手更强了。" % rd_name
		elif is_danghu and not danghu_all_done and ch:
			var done = GameManager.xuelei_completed_games.size() if GameManager.current_chapter == "ch2_danghu" else GameManager.danghu_completed_games.size()
			var required = ch.get("danghu_win_required", 10)
			npc_dialogue.text = "「%s」进度：%d/%d\n\n准备下一局吧！" % [ch.get("title", "多局对弈"), done, required]
		else:
			npc_dialogue.text = ""
			npc_dialogue.visible = false
	else:
		if is_oshirogo:
			npc_dialogue.text = "你在御城碁中被淘汰了。\n\n「胜败乃兵家常事，下次再来。」—— %s" % GameManager.current_npc
		else:
			var pages = []
			if ch:
				pages = ch.get("post_lose_pages", [])
			if pages.size() > 0:
				var text = ""
				var npc = ch.get("npc_name", "")
				if npc != "":
					text = "[b]%s[/b]：\n\n" % npc
				for i in range(min(pages.size(), 2)):
					text += pages[i]
					if i < min(pages.size(), 2) - 1:
						text += "\n\n"
				npc_dialogue.text = text
			else:
				npc_dialogue.text = "[b]%s[/b]：「再来吧。」" % GameManager.current_npc

	# ch3_yubi 赢后选择（"人"字模式需达成占点条件才显示特殊选项）
	var has_post_choice = ch and ch.get("has_post_win_choice", false) and player_won
	if has_post_choice and result.get("ren_pattern_achieved", true) == false:
		has_post_choice = false
	if has_post_choice:
		next_btn.visible = false
		retry_btn.text = "返回地图"
		var choice_data = ch.get("post_win_choices", {})
		_show_post_win_choices(choice_data)

	# 按钮
	if has_post_choice:
		pass  # 按钮已由选择系统处理
	elif is_oshirogo:
		if player_won:
			next_btn.text = "返回赛程"
			next_btn.visible = true
			retry_btn.visible = false
		else:
			next_btn.text = "返回赛程（已淘汰）"
			next_btn.visible = true
			retry_btn.visible = false
	elif is_danghu:
		if player_won:
			if danghu_all_done:
				next_btn.text = "继续（查看完整对白）"
				next_btn.visible = true
				retry_btn.text = "返回地图"
			else:
				next_btn.text = "下一局"
				next_btn.visible = true
				retry_btn.text = "返回地图"
		else:
			next_btn.visible = false
			retry_btn.text = "再来一局"
	else:
		if player_won:
			next_btn.text = "继续（查看完整对白）"
			next_btn.visible = true
			retry_btn.text = "返回地图"
			# 赢了但没占够"人"字：增加再来一局
			if result.get("ren_pattern_achieved") == false:
				var ren_retry = Button.new()
				ren_retry.text = "再来一局"
				ren_retry.custom_minimum_size = Vector2(0, 42)
				ren_retry.add_theme_font_size_override("font_size", 18)
				ren_retry.pressed.connect(func():
					GameManager.start_chapter(ch.get("id", ""))
					get_tree().change_scene_to_file("res://scenes/go_board/go_board.tscn")
				)
				$Scroll/VBox.add_child(ren_retry)
				$Scroll/VBox.move_child(ren_retry, retry_btn.get_index())
		else:
			var lose_pages = ch.get("post_lose_pages", []) if ch else []
			next_btn.text = "查看对白"
			next_btn.visible = lose_pages.size() > 2
			retry_btn.text = "再来一局"

	# 赢了时 RetryButton 已变为"返回地图"，隐藏重复的 MenuButton
	var menu_btn2 = get_node_or_null("Scroll/VBox/MenuButton")
	if menu_btn2 and player_won:
		menu_btn2.visible = false


func _draw():
	draw_rect(Rect2(0, 0, 1280, 720), UITheme.BG_XUAN)
	var reason = GameManager.last_result.get("reason", "")
	if reason == "puzzle" and _player_won:
		InkWash.draw_mountains(self, 0, 680, 500, 3, 0.12)
		InkWash.draw_moon(self, 1050, 80, 50, 0)
		InkWash.draw_pine_tree(self, 100, 620, 120, false)
		InkWash.draw_crane(self, 800, 120, 16, true)
	elif GameManager.last_result.get("is_gambling", false):
		InkWash.draw_scene_town(self)
	elif _player_won:
		InkWash.draw_scene_victory(self)
	else:
		InkWash.draw_scene_defeat(self)


func _on_replay():
	get_tree().change_scene_to_file("res://scenes/replay/replay_viewer.tscn")


func _on_save_record():
	var path = GameManager.save_game_record()
	if path != "":
		save_record_btn.text = "已保存"
		save_record_btn.disabled = true
	else:
		save_record_btn.text = "保存失败"


func _on_next():
	var ch = GameManager.chapter_data
	if ch == null or (ch and ch.get("is_pvp", false)):
		get_tree().change_scene_to_file("res://scenes/world_map/world_map.tscn")
		return

	# 御城碁: 返回赛程
	if is_oshirogo:
		GameManager.oshirogo_active = false
		if _player_won:
			var was_first = not GameManager.oshirogo_first_completed
			GameManager.advance_oshirogo()
			# 夺冠额外奖金+成就+首次对白
			if GameManager.oshirogo_round >= 4:
				GameManager.add_gold(500)
				GameManager.unlock_achievement("oshirogo_champion")
				if was_first:
					var StoryDataScript = preload("res://scripts/story_data.gd")
					var pages = StoryDataScript.get_oshirogo_champion_pages()
					GameManager.show_dialogue(pages, "res://scenes/oshirogo/oshirogo.tscn")
					get_tree().change_scene_to_file("res://scenes/story/intro.tscn")
					return
		else:
			GameManager.eliminate_oshirogo()
		get_tree().change_scene_to_file("res://scenes/oshirogo/oshirogo.tscn")
		return

	# 当湖十局：赢了 → 下一局 or 全部完成
	if is_danghu:
		if danghu_all_done:
			# 全部完成 → 显示 post_win 对白
			var pages = ch.get("post_win_pages", [])
			GameManager.show_dialogue(pages, "res://scenes/world_map/world_map.tscn", ch.get("post_win_themes", []))
			get_tree().change_scene_to_file("res://scenes/story/intro.tscn")
		else:
			# 下一局 → 找到下一局索引 → 直接进棋盘
			var next_idx = GameManager.get_next_danghu_game()
			if next_idx >= 0:
				GameManager.start_danghu_game(next_idx)
				get_tree().change_scene_to_file("res://scenes/go_board/go_board.tscn")
			else:
				get_tree().change_scene_to_file("res://scenes/world_map/world_map.tscn")
		return

	var player_won = (GameManager.last_result.get("winner", 0) == GameManager.player_color)
	if GameManager.last_result.get("reason", "") == "puzzle":
		player_won = (GameManager.last_result.get("winner", 0) == 1)
	if GameManager.last_result.get("controlled_loss_success") != null:
		player_won = GameManager.last_result["controlled_loss_success"]

	var pages = []
	var themes = []
	if player_won:
		pages = ch.get("post_win_pages", [])
		themes = ch.get("post_win_themes", [])
	else:
		pages = ch.get("post_lose_pages", [])
		themes = ch.get("post_lose_themes", [])

	GameManager.show_dialogue(pages, "res://scenes/world_map/world_map.tscn", themes)

	# 对话结束后的分支选择（通过 intro.gd 的选择系统显示）
	var choice_key = "post_win_dialogue_choice" if player_won else "post_lose_dialogue_choice"
	if ch and ch.has(choice_key):
		GameManager.dialogue_choice_data = ch.get(choice_key)

	get_tree().change_scene_to_file("res://scenes/story/intro.tscn")


func _on_retry():
	var ch = GameManager.chapter_data

	# 御城碁: 返回赛程
	if is_oshirogo:
		GameManager.oshirogo_active = false
		if not _player_won:
			GameManager.eliminate_oshirogo()
		get_tree().change_scene_to_file("res://scenes/oshirogo/oshirogo.tscn")
		return

	# 当湖十局：重试当前局
	if is_danghu:
		var player_won = (GameManager.last_result.get("winner", 0) == GameManager.player_color)
		if player_won:
			# 赢了点返回 → 回章节选择
			get_tree().change_scene_to_file("res://scenes/world_map/world_map.tscn")
		else:
			# 输了 → 重新开始同一局
			GameManager.start_danghu_game(GameManager.get_current_danghu_index())
			get_tree().change_scene_to_file("res://scenes/go_board/go_board.tscn")
		return

	var player_won = false
	if ch:
		player_won = (GameManager.last_result.get("winner", 0) == GameManager.player_color)
		if GameManager.last_result.get("reason", "") == "puzzle":
			player_won = (GameManager.last_result.get("winner", 0) == 1)
		if GameManager.last_result.get("controlled_loss_success") != null:
			player_won = GameManager.last_result["controlled_loss_success"]

	if player_won:
		get_tree().change_scene_to_file("res://scenes/world_map/world_map.tscn")
	else:
		if ch:
			GameManager.start_chapter(ch.get("id", "ch1"))
		if ch and ch.get("is_triple", false):
			get_tree().change_scene_to_file("res://scenes/triple_board/triple_board.tscn")
		else:
			get_tree().change_scene_to_file("res://scenes/go_board/go_board.tscn")


func _show_post_win_choices(data):
	var pname = GameManager.player_name if GameManager.player_name != "" else "少年"
	var prompt = data.get("prompt", "")
	if prompt != "":
		npc_dialogue.text = prompt.replace("{name}", pname)

	var vbox = VBoxContainer.new()
	vbox.name = "ChoiceBox"
	vbox.add_theme_constant_override("separation", 10)

	var choices = data.get("choices", [])
	var store_key = data.get("store_key", "")
	for c in choices:
		var btn = Button.new()
		btn.text = c.get("text", "???").replace("{name}", pname)
		btn.custom_minimum_size = Vector2(0, 42)
		btn.add_theme_font_size_override("font_size", 16)
		btn.pressed.connect(_on_post_win_choice.bind(c, store_key))
		vbox.add_child(btn)

	# 插入到 VBox 中 next_btn 之前
	var parent = $Scroll/VBox
	var idx = next_btn.get_index()
	parent.add_child(vbox)
	parent.move_child(vbox, idx)


func _on_post_win_choice(choice, store_key):
	if store_key != "":
		GameManager.set(store_key, choice.get("value", ""))

	var ch = GameManager.chapter_data

	# 选择"进谏"成就
	if choice.get("value", "") == "govern":
		GameManager.unlock_achievement("yubi_govern")

	# 选择"进谏"且有"人"字模式：播放棋盘翻转动画
	if choice.get("value", "") == "govern" and ch and ch.get("victory_condition", "") == "ren_pattern":
		# 禁用所有按钮防止重复点击
		for child in $Scroll/VBox.get_children():
			if child is Button:
				child.disabled = true
		var choice_box = $Scroll/VBox.get_node_or_null("ChoiceBox")
		if choice_box:
			for btn in choice_box.get_children():
				if btn is Button:
					btn.disabled = true
		await _show_ren_reveal(ch)

	var pname = GameManager.player_name if GameManager.player_name != "" else "少年"
	var pages = choice.get("pages", [])
	var replaced = []
	for p in pages:
		replaced.append(p.replace("{name}", pname))

	GameManager.show_dialogue(replaced, "res://scenes/world_map/world_map.tscn")
	get_tree().change_scene_to_file("res://scenes/story/intro.tscn")


func _show_ren_reveal(ch):
	var target_points = ch.get("ren_target_points", [])
	if target_points.size() == 0:
		return

	var result = GameManager.last_result
	var board_state = result.get("board_state", [])
	var pc = result.get("player_color", 1)
	var bs = ch.get("board_size", 9)

	if board_state.size() == 0:
		return

	# 构建"人"字坐标集合
	var ren_set = {}
	for pt in target_points:
		ren_set[Vector2i(pt[0], pt[1])] = true

	var cell = 50
	var mpx = 30
	var board_px = (bs - 1) * cell + mpx * 2
	var vp = get_viewport_rect().size
	var stone_r = cell * 0.4

	# 全屏暗色遮罩
	var overlay = ColorRect.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0.08, 0.07, 0.05, 0)
	add_child(overlay)

	var tw1 = create_tween()
	tw1.tween_property(overlay, "color:a", 0.95, 0.6)
	await tw1.finished

	# 棋盘容器（将被旋转）
	var container = Control.new()
	container.position = Vector2((vp.x - board_px) / 2, (vp.y - board_px) / 2)
	container.size = Vector2(board_px, board_px)
	container.pivot_offset = Vector2(board_px / 2, board_px / 2)
	overlay.add_child(container)

	# 棋盘底色
	var bg = ColorRect.new()
	bg.size = Vector2(board_px, board_px)
	bg.color = Color(0.87, 0.72, 0.47)
	container.add_child(bg)

	# 网格线
	for i in range(bs):
		var vline = ColorRect.new()
		vline.position = Vector2(mpx + i * cell - 0.75, mpx)
		vline.size = Vector2(1.5, (bs - 1) * cell)
		vline.color = Color(0.15, 0.12, 0.08)
		container.add_child(vline)
		var hline = ColorRect.new()
		hline.position = Vector2(mpx, mpx + i * cell - 0.75)
		hline.size = Vector2((bs - 1) * cell, 1.5)
		hline.color = Color(0.15, 0.12, 0.08)
		container.add_child(hline)

	# 绘制真实棋局的所有棋子
	var non_ren_stones = []
	for x in range(bs):
		for y in range(bs):
			if board_state[x][y] == 0:
				continue
			var sx = mpx + y * cell
			var sy = mpx + x * cell
			var stone = Panel.new()
			stone.position = Vector2(sx - stone_r, sy - stone_r)
			stone.size = Vector2(stone_r * 2, stone_r * 2)
			var style = StyleBoxFlat.new()
			if board_state[x][y] == 1:
				style.bg_color = Color(0.08, 0.08, 0.08)
			else:
				style.bg_color = Color(0.94, 0.94, 0.91)
				style.border_color = Color(0.4, 0.38, 0.35)
				style.set_border_width_all(1)
			style.set_corner_radius_all(int(stone_r))
			stone.add_theme_stylebox_override("panel", style)
			container.add_child(stone)

			# 判断是否属于"人"字
			var is_ren = (board_state[x][y] == pc) and ren_set.has(Vector2i(x, y))
			if not is_ren:
				non_ren_stones.append(stone)

	# 淡入完整棋局
	container.modulate.a = 0
	var tw2 = create_tween()
	tw2.tween_property(container, "modulate:a", 1.0, 0.5)
	await tw2.finished

	await get_tree().create_timer(1.2).timeout

	# 非"人"字棋子逐渐隐去
	var tw_fade = create_tween()
	tw_fade.set_parallel(true)
	for stone in non_ren_stones:
		tw_fade.tween_property(stone, "modulate:a", 0.0, 1.8)
	await tw_fade.finished

	await get_tree().create_timer(0.8).timeout

	# 旋转 180°（Y → 人）
	var tw3 = create_tween()
	tw3.set_trans(Tween.TRANS_CUBIC)
	tw3.set_ease(Tween.EASE_IN_OUT)
	tw3.tween_property(container, "rotation", PI, 1.8)
	await tw3.finished

	await get_tree().create_timer(0.3).timeout

	# 显示"以人为本"
	var ren_label = Label.new()
	ren_label.text = "以 人 为 本"
	ren_label.add_theme_font_override("font", ThemeDB.fallback_font)
	ren_label.add_theme_font_size_override("font_size", 48)
	ren_label.add_theme_color_override("font_color", Color(0.9, 0.8, 0.5))
	ren_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ren_label.position = Vector2(0, (vp.y + board_px) / 2 + 15)
	ren_label.size = Vector2(vp.x, 60)
	ren_label.modulate.a = 0
	overlay.add_child(ren_label)
	var tw4 = create_tween()
	tw4.tween_property(ren_label, "modulate:a", 1.0, 0.8)
	await tw4.finished

	await get_tree().create_timer(2.0).timeout

	# 淡出
	var tw5 = create_tween()
	tw5.tween_property(overlay, "modulate:a", 0.0, 0.8)
	await tw5.finished
	overlay.queue_free()
