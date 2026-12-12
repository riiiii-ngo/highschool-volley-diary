extends Control

var _engine: TournamentEngine = TournamentEngine.new()
var _current_opponent: TeamData = null

var _v: VBoxContainer
var _ladder: HFlowContainer
var _match_card: PanelContainer
var _round_lbl: Label
var _opponent_lbl: Label
var _start_btn: Button
var _status_card: PanelContainer
var _status_lbl: Label
var _results: VBoxContainer
## 今週の試合を終え、次の試合は来週という状態
var _waiting_next_week := false

func _ready() -> void:
	_v = UITheme.screen(self, "大会", _on_back)
	_build_ui()

	var tournament_id: String = GameState.active_tournament_id
	if tournament_id.is_empty():
		push_error("[TournamentBracket] No active_tournament_id set")
		return

	# ブラケット状態の復元または新規作成
	if GameState.active_bracket.is_empty() or GameState.active_bracket.get("tournament_id") != tournament_id:
		GameState.active_bracket = _engine.start_tournament(tournament_id)
		GameState.last_match_recorded = true
	if GameState.active_bracket.is_empty():
		return

	var title_lbl: Label = _v.get_meta("title_label")
	title_lbl.text = "🏆 %s" % GameState.active_bracket.get("name", "大会")

	# 前の試合結果がまだ記録されていない場合に処理
	if not GameState.last_match_recorded:
		_record_pending_result()

	_rebuild_ladder()
	_rebuild_log()
	_refresh()

func _build_ui() -> void:
	var ladder_card := UITheme.card(10)
	_v.add_child(ladder_card)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 6)
	ladder_card.add_child(lv)
	lv.add_child(UITheme.section("勝ち上がり"))
	_ladder = HFlowContainer.new()
	_ladder.add_theme_constant_override("h_separation", 4)
	_ladder.add_theme_constant_override("v_separation", 4)
	lv.add_child(_ladder)

	_match_card = UITheme.card(12, UITheme.PAPER, Color("#b8860b"), 3)
	_v.add_child(_match_card)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 8)
	_match_card.add_child(mv)
	_round_lbl = UITheme.label("---", 26, UITheme.INK)
	_round_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv.add_child(_round_lbl)
	var cap := UITheme.label("対戦相手", 11, UITheme.MUTED)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv.add_child(cap)
	_opponent_lbl = UITheme.label("---", 20, Color("#e8453c"))
	_opponent_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv.add_child(_opponent_lbl)
	_start_btn = UITheme.button("▶  試合開始！", "primary", 56, 19)
	_start_btn.pressed.connect(_on_main_button)
	mv.add_child(_start_btn)

	_status_card = UITheme.card(12, UITheme.PAPER, Color("#b8860b"), 3)
	_status_card.visible = false
	_v.add_child(_status_card)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 10)
	_status_card.add_child(sv)
	_status_lbl = UITheme.label("", 16, UITheme.INK)
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	sv.add_child(_status_lbl)
	var back := UITheme.button("次の週へ  ▶", "primary", 52, 17)
	back.pressed.connect(_go_next_week)
	sv.add_child(back)

	_v.add_child(UITheme.section("試合結果", true))
	_results = UITheme.scroll_list(_v)

## 試合は1週に1試合。試合をした週は、ここから次の週へ進む
func _go_next_week() -> void:
	GameState.advance_week()
	GameState.save_game()
	SceneManager.go_to("res://scenes/calendar/CalendarView.tscn")

func _on_back() -> void:
	# 今週の試合を終えたら、戻らずに次の週へ進む
	if _waiting_next_week or _status_card.visible:
		return
	SceneManager.go_to("res://scenes/calendar/CalendarView.tscn")

func _on_main_button() -> void:
	if _waiting_next_week:
		_go_next_week()
	else:
		_on_start_match()

func _record_pending_result() -> void:
	var state := GameState.active_match
	if state == null:
		GameState.last_match_recorded = true
		return
	var won := state.winner_team_id == GameState.player_team.school_id
	var bracket := GameState.active_bracket
	var round_idx: int = bracket.get("current_round_index", 0)
	var round_count: int = (bracket.get("rounds", []) as Array).size()
	var rep := GameState.apply_tournament_rep(bracket.get("tournament_id", ""), round_idx, round_count, won)
	var coins := GameState.tournament_coin_reward(bracket.get("tournament_id", ""), round_idx, round_count, won)
	GameState.player_team.coins += coins
	_engine.record_round_result(bracket, won)
	GameState.last_match_recorded = true
	var results: Array = bracket["match_results"]
	if not results.is_empty():
		var last: Dictionary = results[results.size() - 1]
		last["rep"] = rep
		last["coins"] = coins
		last["opponent"] = GameState.active_match_opponent.team_name if GameState.active_match_opponent else "対戦校"
		var sets: Array[String] = []
		for s in state.set_scores:
			sets.append("%d-%d" % [s.get("home", 0), s.get("away", 0)])
		last["sets"] = "  ".join(sets)
	if won:
		GameState.player_team.season_wins += 1
	else:
		GameState.player_team.season_losses += 1

func _rebuild_ladder() -> void:
	UITheme.clear(_ladder)
	var bracket := GameState.active_bracket
	var rounds: Array = bracket.get("rounds", [])
	var cur: int = bracket.get("current_round_index", 0)
	var eliminated: bool = bracket.get("player_eliminated", false)
	for i in rounds.size():
		var bg := Color("#dfe6ee")
		var fg := UITheme.MUTED
		var mark := ""
		if i < cur:
			bg = Color("#27ae60")
			fg = Color.WHITE
			mark = "✓ "
		elif i == cur and not eliminated:
			bg = UITheme.ORANGE
			fg = Color.WHITE
			mark = "▶ "
		elif i == cur and eliminated:
			bg = UITheme.INK
			fg = Color.WHITE
			mark = "✕ "
		_ladder.add_child(UITheme.chip(mark + str(rounds[i]), bg, fg, 11))

func _rebuild_log() -> void:
	UITheme.clear(_results)
	for r in GameState.active_bracket.get("match_results", []):
		var won: bool = r.get("won", false)
		var row := UITheme.card(8, Color.WHITE, Color("#27ae60") if won else Color("#e8453c"), 2)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		row.add_child(hb)
		hb.add_child(UITheme.chip("勝利" if won else "敗北", Color("#27ae60") if won else Color("#e8453c"), Color.WHITE, 12))
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info)
		# 長い校名やセットスコアで画面からはみ出さないよう折り返す
		var vs_lbl := UITheme.label("%s  vs %s" % [r.get("round", ""), r.get("opponent", "対戦校")], 13, UITheme.INK)
		vs_lbl.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		info.add_child(vs_lbl)
		var sets: String = r.get("sets", "")
		if not sets.is_empty():
			var sets_lbl := UITheme.label(sets, 11, UITheme.MUTED)
			sets_lbl.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
			info.add_child(sets_lbl)
		var rewards := VBoxContainer.new()
		rewards.add_theme_constant_override("separation", 2)
		rewards.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(rewards)
		var rep: int = r.get("rep", 0)
		if rep != 0:
			rewards.add_child(UITheme.chip("評判 %+d" % rep, Color("#27ae60") if rep > 0 else UITheme.MUTED, Color.WHITE, 11))
		var coins: int = r.get("coins", 0)
		if coins > 0:
			rewards.add_child(UITheme.chip("🪙 +%d" % coins, Color("#c9a227"), Color.WHITE, 11))
		_results.add_child(row)
	if _results.get_child_count() == 0:
		_results.add_child(UITheme.label("まだ試合はありません", 12, Color.WHITE))

func _refresh() -> void:
	var bracket := GameState.active_bracket
	if _engine.is_bracket_complete(bracket):
		_show_final_result()
		return
	var round_idx: int = bracket.get("current_round_index", 0)
	var rounds: Array = bracket.get("rounds", [])
	var round_name: String = rounds[round_idx] if round_idx < rounds.size() else "決勝"
	_waiting_next_week = int(bracket.get("played_week", -1)) == GameState.week_key()
	_start_btn.disabled = false
	if _waiting_next_week:
		# 今週はもう試合をした。次の試合は来週
		_round_lbl.text = "次は%s" % round_name
		_opponent_lbl.text = "試合は来週！"
		_start_btn.text = "次の週へ  ▶"
		return
	_round_lbl.text = round_name
	_current_opponent = _engine.generate_tournament_opponent(bracket.get("tournament_id", ""), round_idx)
	_opponent_lbl.text = _current_opponent.team_name
	_start_btn.text = "▶  試合開始！"

func _on_start_match() -> void:
	if _current_opponent == null:
		return
	if GameState.player_team.starting_rotation.size() < 6:
		_opponent_lbl.text = "先発メンバーが6人そろっていません"
		return
	_start_btn.disabled = true
	GameState.active_bracket["played_week"] = GameState.week_key()
	GameState.last_match_recorded = false
	_engine.play_round(GameState.active_bracket, _current_opponent)
	SceneManager.go_to("res://scenes/match/MatchSimView.tscn")

func _show_final_result() -> void:
	_match_card.visible = false
	_status_card.visible = true
	var bracket := GameState.active_bracket
	var won_all: bool = not bracket.get("player_eliminated", true)
	var qualified: bool = bracket.get("player_qualified", false)
	var qualify_to: String = str(bracket.get("qualify_to", "")) if bracket.get("qualify_to") != null else ""

	if won_all:
		_status_lbl.text = "🏆 優勝！おめでとう！"
		for t in DataLoader.get_tournament_schedule():
			if not qualify_to.is_empty() and t.get("tournament_id", "") == qualify_to:
				_status_lbl.text += "\n%sへの出場が決まった！" % t.get("name", "")
	elif qualified:
		_status_lbl.text = "上位大会への出場権を獲得！"
	else:
		_status_lbl.text = "惜しくも敗退…\n次に向けて頑張ろう"

	# 2勝以上でスカウトチケット、優勝で金のスカウトチケット
	var wins: int = bracket.get("current_round_index", 0)
	var team := GameState.player_team
	var rewards: Array[String] = []
	if wins >= 2:
		team.scout_tickets += 1
		rewards.append("スカウトチケット ×1")
	if won_all:
		team.gold_scout_tickets += 1
		rewards.append("金のスカウトチケット ×1")
	if not rewards.is_empty():
		_status_lbl.text += "\n\n🎁 " + "、".join(rewards)
	_status_lbl.text += "\n評判: %s（%dpt）" % [team.reputation_name(), team.rep_points]

	if qualified and not qualify_to.is_empty():
		GameState.qualified_tournament_id = qualify_to

	GameState.active_tournament_id = ""
	GameState.active_bracket = {}

	var rounds_won: int = bracket.get("current_round_index", 0)
	var rounds: Array = bracket.get("rounds", [])
	var last_round := ""
	if won_all and not rounds.is_empty():
		last_round = rounds[rounds.size() - 1]
	elif rounds_won > 0 and rounds_won <= rounds.size():
		last_round = rounds[rounds_won - 1]
	elif not rounds.is_empty():
		last_round = rounds[0]

	GameState.player_team.tournament_results.append({
		"tournament_id": bracket.get("tournament_id", ""),
		"name": bracket.get("name", ""),
		"won_all": won_all,
		"qualified": qualified,
		"rounds_won": rounds_won,
		"last_round": last_round,
		"year": GameState.current_year
	})

	# 春高への道が終わったら3年生が引退する
	# （春高予選で出場権を取れずに敗退 / 春高で敗退 / 春高優勝）
	var tid: String = bracket.get("tournament_id", "")
	var has_third_years := team.roster.any(func(p: PlayerData): return p.year >= 3)
	if has_third_years and (tid == "nationals" or (tid == "qualifier" and not qualified)):
		var coins_before := team.coins
		GameState.retire_third_years()
		_status_lbl.text += "\n\n3年生が引退しました（引退ボーナス 🪙 +%d）" % (team.coins - coins_before)
	# 所持コインは引退ボーナスを足したあとで表示する
	_status_lbl.text += "\n🪙 所持コイン: %d" % team.coins

