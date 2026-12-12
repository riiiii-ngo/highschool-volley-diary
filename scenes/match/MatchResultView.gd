extends Control

func _ready() -> void:
	var state := GameState.active_match
	var team := GameState.player_team
	var won := state.winner_team_id == team.school_id
	var is_tournament := not state.tournament_id.is_empty()

	# スクリメージのみここで勝敗を記録（大会はTournamentBracket._record_pending_result()が担当）
	if not is_tournament:
		if won:
			team.season_wins += 1
		else:
			team.season_losses += 1
	var mvp := _pick_mvp(team)
	if mvp:
		state.mvp_player_id = mvp.player_id

	# 出場した選手（スタメン＋リベロ）のスタミナ消費
	var sets_played := state.set_scores.size()
	var played: Array[String] = team.starting_rotation.duplicate()
	if not team.libero_id.is_empty():
		played.append(team.libero_id)
	for pid in played:
		var p := team.get_player_by_id(pid)
		if p:
			p.consume_stamina(10 + sets_played * 5 + randi_range(0, 4))

	var bg := Control.new()
	bg.set_script(load("res://scripts/ui/ScreenBackground.gd"))
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var card := UITheme.card(14, UITheme.PAPER, UITheme.INK, 3)
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.offset_left = 14
	card.offset_right = -14
	card.offset_top = 70
	card.offset_bottom = -50
	add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	var ribbon_col := Color("#f0553a") if won else Color("#4a5a70")
	var ribbon := PanelContainer.new()
	ribbon.add_theme_stylebox_override("panel", UITheme.box(ribbon_col, 10, ribbon_col.darkened(0.3), 3, 8))
	v.add_child(ribbon)
	var title := UITheme.label("勝利！" if won else "敗北…", 34, Color.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ribbon.add_child(title)

	var vs := HFlowContainer.new()
	vs.alignment = FlowContainer.ALIGNMENT_CENTER
	vs.add_theme_constant_override("h_separation", 8)
	vs.add_theme_constant_override("v_separation", 4)
	v.add_child(vs)
	vs.add_child(UITheme.chip(team.team_name, Color("#2f80ed"), Color.WHITE, 12))
	vs.add_child(UITheme.label("vs", 12, UITheme.MUTED))
	vs.add_child(UITheme.chip(GameState.active_match_opponent.team_name, Color("#e8453c"), Color.WHITE, 12))

	var sets := UITheme.label("%d - %d" % [state.home_set_wins, state.away_set_wins], 48, UITheme.INK)
	sets.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sets)

	# 5セットまであると1行に収まらないので折り返す
	var set_row := HFlowContainer.new()
	set_row.alignment = FlowContainer.ALIGNMENT_CENTER
	set_row.add_theme_constant_override("h_separation", 6)
	set_row.add_theme_constant_override("v_separation", 4)
	v.add_child(set_row)
	var i := 1
	for s in state.set_scores:
		var h: int = s.get("home", 0)
		var a: int = s.get("away", 0)
		var col := Color("#2f80ed") if h > a else Color("#e8453c")
		set_row.add_child(UITheme.chip("第%dセット %d-%d" % [i, h, a], col, Color.WHITE, 11))
		i += 1

	if mvp:
		v.add_child(UITheme.section("MVP"))
		var mvp_card := UITheme.card(8, Color.WHITE, Color("#ffb020"), 3)
		v.add_child(mvp_card)
		var mh := HBoxContainer.new()
		mh.add_theme_constant_override("separation", 10)
		mvp_card.add_child(mh)
		mh.add_child(UITheme.avatar(mvp.position, 48))
		var mv := VBoxContainer.new()
		mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mh.add_child(mv)
		mv.add_child(UITheme.label("👑 %s" % mvp.full_name, 17, UITheme.INK))
		mv.add_child(UITheme.label("%d年  総合 %d %s" % [mvp.year, mvp.get_overall(), UITheme.grade_letter(mvp.get_overall())], 12, UITheme.MUTED))

	var cond_row := HFlowContainer.new()
	cond_row.alignment = FlowContainer.ALIGNMENT_CENTER
	cond_row.add_theme_constant_override("h_separation", 6)
	cond_row.add_theme_constant_override("v_separation", 4)
	v.add_child(cond_row)
	# 大会で勝ったらコイン（付与は TournamentBracket._record_pending_result() で行う）
	if is_tournament and won:
		var b := GameState.active_bracket
		var coins := GameState.tournament_coin_reward(b.get("tournament_id", ""), b.get("current_round_index", 0), (b.get("rounds", []) as Array).size(), true)
		cond_row.add_child(UITheme.chip("🪙 +%d" % coins, Color("#c9a227"), Color.WHITE, 12))
	cond_row.add_child(UITheme.chip("💦 出場選手のスタミナ -%d前後" % (12 + sets_played * 5), Color("#e8453c"), Color.WHITE, 12))

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(spacer)

	var cont := UITheme.button("大会へ戻る  ▶" if is_tournament else "次の週へ  ▶", "primary", 56, 18)
	cont.pressed.connect(_on_continue)
	v.add_child(cont)
	UITheme.pop_in(card)

func _pick_mvp(team: TeamData) -> PlayerData:
	var best: PlayerData = null
	var best_score := -1
	for pid in team.starting_rotation:
		var p := team.get_player_by_id(pid)
		if p == null:
			continue
		var score := p.get_overall() + randi_range(0, 20)
		if score > best_score:
			best_score = score
			best = p
	return best

func _on_continue() -> void:
	var state := GameState.active_match
	if not state.tournament_id.is_empty():
		SceneManager.go_to("res://scenes/tournament/TournamentBracket.tscn")
	else:
		GameState.advance_week()
		GameState.save_game()
		SceneManager.go_to("res://scenes/calendar/CalendarView.tscn")
