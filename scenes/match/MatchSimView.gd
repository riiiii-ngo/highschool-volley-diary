extends Control

const C_HOME := Color("#2f80ed")
const C_AWAY := Color("#e8453c")
# 試合スピード: [表示名, 演出の再生倍率, 自動モードの間隔(秒)]。高速は演出なし
const SPEEDS := [["普通", 1.0, 0.6], ["はやい", 2.0, 0.3], ["高速", 0.0, 0.15]]
const SPEED_FAST := 2

var _sim: MatchSimulator = MatchSimulator.new()
var _auto_on: bool = false
var _timer: Timer

var _home_score: Label
var _away_score: Label
var _home_serve: Label
var _away_serve: Label
var _set_lbl: Label
var _sets_won: Label
var _log_scroll: ScrollContainer
var _log: VBoxContainer
var _timeout_btn: Button
var _sub_btn: Button
var _auto_btn: Button
var _next_btn: Button
var _speed_btn: Button
var _court: Control
var _rally_anim: RallyAnimator

func _ready() -> void:
	if GameState.active_match == null or GameState.active_match_opponent == null:
		push_error("[MatchSimView] No active match set up")
		return
	var home := GameState.player_team
	var away := GameState.active_match_opponent

	# 自動モード：ラリー演出が終わってから次のラリーまでの間
	_timer = Timer.new()
	_timer.wait_time = 0.6
	_timer.one_shot = true
	_timer.timeout.connect(_on_next_rally)
	add_child(_timer)

	# 試合中は前の画面に戻れない（戻るボタンなし・端末の戻る操作も無効）
	SceneManager.lock_back = true
	var v := UITheme.screen(self, "試合")
	_build_scoreboard(v, home.team_name, away.team_name)
	_build_court(v, home, away)

	var log_card := UITheme.card(8)
	log_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(log_card)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 6)
	log_card.add_child(lv)
	lv.add_child(UITheme.section("試合経過"))
	_log_scroll = UITheme.drag_scroll()
	_log_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(_log_scroll)
	_log = VBoxContainer.new()
	_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log.add_theme_constant_override("separation", 3)
	_log_scroll.add_child(_log)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	v.add_child(actions)
	_timeout_btn = UITheme.button("TO", "secondary", 44, 13)
	_timeout_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_timeout_btn.pressed.connect(_on_timeout)
	actions.add_child(_timeout_btn)
	_sub_btn = UITheme.button("交代", "secondary", 44, 13)
	_sub_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sub_btn.pressed.connect(_on_substitution)
	actions.add_child(_sub_btn)
	_auto_btn = UITheme.button("自動: OFF", "dark", 44, 13)
	_auto_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_auto_btn.pressed.connect(_on_toggle_auto)
	actions.add_child(_auto_btn)
	_speed_btn = UITheme.button("", "dark", 44, 13)
	_speed_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speed_btn.pressed.connect(_on_speed)
	actions.add_child(_speed_btn)
	_apply_speed()

	_next_btn = UITheme.button("▶  ラリー", "primary", 56, 19)
	_next_btn.pressed.connect(_on_next_rally)
	v.add_child(_next_btn)

	_add_marker("第1セット開始")
	_refresh()

func _build_court(v: VBoxContainer, home: TeamData, away: TeamData) -> void:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UITheme.box(UITheme.NAVY, 10, Color(0, 0, 0, 0), 0, 0))
	frame.clip_contents = true
	frame.custom_minimum_size = Vector2(0, 230)
	v.add_child(frame)
	_court = load("res://scenes/match/CourtView3D.tscn").instantiate()
	frame.add_child(_court)
	_rally_anim = RallyAnimator.new()
	add_child(_rally_anim)
	_rally_anim.setup(_court, _lineup(home), _lineup(away), C_HOME, C_AWAY)
	var state := GameState.active_match
	_rally_anim.set_rotation(state.home_rotation_index, state.away_rotation_index, state.current_server_is_home, true)

func _lineup(team: TeamData) -> Array[PlayerData]:
	var list: Array[PlayerData] = []
	for pid in team.starting_rotation:
		list.append(team.get_player_by_id(pid))
	return list

func _build_scoreboard(v: VBoxContainer, home_name: String, away_name: String) -> void:
	var board := PanelContainer.new()
	board.add_theme_stylebox_override("panel", UITheme.box(UITheme.NAVY, 12, Color("#ff9f1a"), 3, 10))
	v.add_child(board)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 4)
	board.add_child(bv)

	_set_lbl = UITheme.label("第1セット", 13, Color("#ffd34d"))
	_set_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bv.add_child(_set_lbl)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	bv.add_child(row)
	var home_side := _team_side(home_name, C_HOME)
	row.add_child(home_side[0])
	_home_score = home_side[1]
	_home_serve = home_side[2]

	var mid := VBoxContainer.new()
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.custom_minimum_size = Vector2(64, 0)
	row.add_child(mid)
	var sets_cap := UITheme.label("セット", 10, Color("#9fb3c8"))
	sets_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(sets_cap)
	_sets_won = UITheme.label("0 - 0", 20, Color.WHITE)
	_sets_won.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(_sets_won)

	var away_side := _team_side(away_name, C_AWAY)
	row.add_child(away_side[0])
	_away_score = away_side[1]
	_away_serve = away_side[2]

func _team_side(team_name: String, col: Color) -> Array:
	var sv := VBoxContainer.new()
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv.add_theme_constant_override("separation", 2)
	var name_chip := UITheme.chip(team_name, col, Color.WHITE, 12)
	name_chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sv.add_child(name_chip)
	var score := UITheme.label("0", 46, Color.WHITE)
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sv.add_child(score)
	var serve := UITheme.label("🏐 サーブ", 11, Color("#ffd34d"))
	serve.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sv.add_child(serve)
	return [sv, score, serve]

func _on_next_rally() -> void:
	# 演出中に押されたら早送り
	if _rally_anim.is_playing():
		_rally_anim.hurry()
		return
	var state := GameState.active_match
	if state.match_complete:
		_end_match()
		return
	var old_set := state.current_set
	var rally := _sim.simulate_rally(state, GameState.player_team, GameState.active_match_opponent)
	if rally.is_empty():
		return
	var fast := GameState.match_speed == SPEED_FAST
	if not fast:
		# 得点表示は演出のあとで更新する
		_rally_anim.play(rally)
		await _rally_anim.finished
	_add_rally_log(rally)
	if state.current_set != old_set and not state.match_complete:
		_add_marker("第%dセット開始" % state.current_set)
	_refresh()
	if state.match_complete:
		_end_match()
		return
	# 高速では選手は動かず、次のサーバーがサーブ位置にいるだけ
	_rally_anim.set_rotation(state.home_rotation_index, state.away_rotation_index,
		state.current_server_is_home, GameState.match_speed == SPEED_FAST)
	if _auto_on:
		_timer.start()

func _on_toggle_auto() -> void:
	_auto_on = not _auto_on
	_auto_btn.text = "自動: ON" if _auto_on else "自動: OFF"
	UITheme.style_button(_auto_btn, "accent" if _auto_on else "dark", 13)
	if _auto_on:
		if not _rally_anim.is_playing():
			_on_next_rally()
	else:
		_timer.stop()

func _on_speed() -> void:
	GameState.match_speed = (GameState.match_speed + 1) % SPEEDS.size()
	_apply_speed()

func _apply_speed() -> void:
	var sp: Array = SPEEDS[GameState.match_speed]
	_speed_btn.text = "▶ " + str(sp[0])
	UITheme.style_button(_speed_btn, "dark" if GameState.match_speed == 0 else "accent", 13)
	_timer.wait_time = sp[2]
	if GameState.match_speed == SPEED_FAST:
		_rally_anim.hurry()  # 再生中の演出はすぐ終わらせる
	else:
		_rally_anim.speed_scale = sp[1]

func _on_substitution() -> void:
	var state := GameState.active_match
	if state.match_complete or state.home_subs_used >= 6:
		return
	var popup = load("res://scenes/match/SubstitutionPopup.tscn").instantiate()
	popup.substitution_made.connect(func(_o, _i):
		_refresh()
		_add_marker("🔄 選手交代（残%d回）" % (6 - state.home_subs_used))
	)
	SceneManager.push_overlay_node(popup)

func _on_timeout() -> void:
	var state := GameState.active_match
	if state.home_timeouts_used >= 2 or state.match_complete:
		return
	state.home_timeouts_used += 1
	_refresh()
	_add_marker("⏱ タイムアウト（残%d）" % (2 - state.home_timeouts_used))

func _end_match() -> void:
	_timer.stop()
	_auto_on = false
	_next_btn.disabled = true

	var state := GameState.active_match
	var home := GameState.player_team
	var won := state.winner_team_id == home.school_id
	_add_marker("試合終了  %d - %d" % [state.home_set_wins, state.away_set_wins])

	if state.tournament_id.is_empty():
		home.tournament_results.append({
			"type": "scrimmage",
			"opponent": GameState.active_match_opponent.team_name,
			"result": "win" if won else "loss"
		})

	await get_tree().create_timer(0.8).timeout
	SceneManager.go_to("res://scenes/match/MatchResultView.tscn")

func _refresh() -> void:
	var state := GameState.active_match
	_home_score.text = str(state.home_score)
	_away_score.text = str(state.away_score)
	_sets_won.text = "%d - %d" % [state.home_set_wins, state.away_set_wins]
	_set_lbl.text = "第%dセット" % state.current_set
	_home_serve.modulate.a = 1.0 if state.current_server_is_home else 0.0
	_away_serve.modulate.a = 0.0 if state.current_server_is_home else 1.0
	var to_rem := 2 - state.home_timeouts_used
	_timeout_btn.text = "⏱ TO 残%d" % to_rem
	_timeout_btn.disabled = to_rem <= 0 or state.match_complete
	var sub_rem := 6 - state.home_subs_used
	_sub_btn.text = "🔄 交代 残%d" % sub_rem
	_sub_btn.disabled = sub_rem <= 0 or state.match_complete

func _add_rally_log(rally: Dictionary) -> void:
	var home_won: bool = rally.get("winner") == "home"
	var h: int = rally.get("home_after", 0)
	var a: int = rally.get("away_after", 0)
	var flavor: String = rally.get("flavor", "")

	var row := PanelContainer.new()
	var col := C_HOME if home_won else C_AWAY
	var st := UITheme.box(Color.WHITE, 6, UITheme.LINE, 1, 4)
	st.border_width_left = 5
	st.border_color = col
	row.add_theme_stylebox_override("panel", st)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	row.add_child(hb)
	hb.add_child(UITheme.chip("%d - %d" % [h, a], col, Color.WHITE, 11))
	var text := UITheme.label(flavor if not flavor.is_empty() else ("得点！" if home_won else "失点"), 12, UITheme.INK)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	hb.add_child(text)
	_append(row)

func _add_marker(text: String) -> void:
	var c := UITheme.chip(text, UITheme.INK, Color.WHITE, 11)
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_append(c)

func _append(node: Control) -> void:
	_log.add_child(node)
	await get_tree().process_frame
	if is_instance_valid(_log_scroll):
		_log_scroll.scroll_vertical = int(_log_scroll.get_v_scroll_bar().max_value)
