class_name MatchSimulator
extends RefCounted

const MOOD_MAKER_BONUS := 1.03

const HOME_FLAVOR := [
	["{p} のスパイクが決まった！", "spike"],
	["{p} がサービスエース！", "serve"],
	["{p} がブロックで仕留めた！", "block"],
	["{p} の粘りのレシーブから得点！", "receive"],
	["{p} が鋭いフェイントで崩す！", "feint"],
]
const AWAY_FLAVOR := [
	["相手のスパイクが突き刺さる", "spike"],
	["相手サーブが乱れを誘う", "serve"],
	["相手のブロックにはじかれた", "block"],
	["相手の粘りに屈した", "receive"],
	["フェイントに引っかかった", "feint"],
]

func simulate_rally(state: MatchState, home: TeamData, away: TeamData) -> Dictionary:
	if state.match_complete:
		return {}

	var p_home = _calc_win_prob(state, home, away)
	var home_wins: bool = randf() < p_home
	var server_home := state.current_server_is_home

	var flavor := _pick_flavor(home_wins, home)
	var rally := {
		"set": state.current_set,
		"home_before": state.home_score,
		"away_before": state.away_score,
		"winner": "home" if home_wins else "away",
		"server": "home" if server_home else "away",
		"flavor": flavor[0],
		"kind": flavor[1],  # 決まり手（演出用）: spike / serve / block / receive / feint
	}

	if home_wins:
		state.home_score += 1
		if not server_home:
			state.current_server_is_home = true
			state.home_rotation_index = (state.home_rotation_index + 1) % 6
	else:
		state.away_score += 1
		if server_home:
			state.current_server_is_home = false
			state.away_rotation_index = (state.away_rotation_index + 1) % 6

	rally["home_after"] = state.home_score
	rally["away_after"] = state.away_score

	state.rally_log.append(rally)
	EventBus.match_rally_resolved.emit(rally)

	_check_set_end(state)
	return rally

const WIN_PROB_EXPONENT := 3.0

func _calc_win_prob(state: MatchState, home: TeamData, away: TeamData) -> float:
	var hp := _avg_overall(home)
	var ap := _avg_overall(away)
	# 強さの差がはっきり勝敗に出るよう3乗で比べる（強さ1.1倍でラリー勝率 約57%）
	var h3 := pow(hp, WIN_PROB_EXPONENT)
	var a3 := pow(ap, WIN_PROB_EXPONENT)
	var base_p := h3 / (h3 + a3) if h3 + a3 > 0.0 else 0.5
	var serve_bonus := 0.03 if state.current_server_is_home else -0.03
	return clampf(base_p + serve_bonus, 0.15, 0.85)

## [表示テキスト, 決まり手] を返す
func _pick_flavor(home_wins: bool, home: TeamData) -> Array:
	if home_wins:
		var entry: Array = HOME_FLAVOR[randi() % HOME_FLAVOR.size()]
		var tmpl: String = entry[0]
		var rotation := home.starting_rotation
		var player_name := "選手"
		if not rotation.is_empty():
			var pid := rotation[randi() % rotation.size()]
			var p := home.get_player_by_id(pid)
			if p:
				player_name = p.nickname
		return [tmpl.format({"p": player_name}), entry[1]]
	else:
		var entry: Array = AWAY_FLAVOR[randi() % AWAY_FLAVOR.size()]
		return [entry[0], entry[1]]

# スタメン＋リベロの「試合での強さ」（ポジション別・スタミナ込み）の平均
func _avg_overall(team: TeamData) -> float:
	var players: Array[PlayerData] = []
	var ids: Array[String] = team.starting_rotation.duplicate()
	if not team.libero_id.is_empty():
		ids.append(team.libero_id)
	for pid in ids:
		var p := team.get_player_by_id(pid)
		if p != null and not p.is_injured:
			players.append(p)
	if players.is_empty():
		players = team.get_active_players()
	if players.is_empty():
		return 30.0
	var total := 0.0
	var mood_maker := false
	for p in players:
		total += p.combat_score()
		if p.personality == "mood_maker":
			mood_maker = true
	# ムードメーカーがいるとチーム全員の強さ+3%
	return total / players.size() * (MOOD_MAKER_BONUS if mood_maker else 1.0)

func _check_set_end(state: MatchState) -> void:
	# 5セットマッチの最終セットだけ15点。3セットマッチは最終セットも25点
	var target := 15 if state.best_of_sets >= 5 and state.current_set == state.best_of_sets else 25
	var h := state.home_score
	var a := state.away_score
	var home_wins_set := h >= target and h - a >= 2
	var away_wins_set := a >= target and a - h >= 2

	if not (home_wins_set or away_wins_set):
		return

	state.set_scores.append({"set": state.current_set, "home": h, "away": a})

	if home_wins_set:
		state.home_set_wins += 1
	else:
		state.away_set_wins += 1

	var sets_to_win: int = (state.best_of_sets + 1) / 2
	if state.home_set_wins >= sets_to_win:
		state.match_complete = true
		state.winner_team_id = state.home_team_id
		EventBus.match_completed.emit(state)
	elif state.away_set_wins >= sets_to_win:
		state.match_complete = true
		state.winner_team_id = state.away_team_id
		EventBus.match_completed.emit(state)
	else:
		state.current_set += 1
		state.home_score = 0
		state.away_score = 0
		# Alternate server each set; reset per-set timeouts
		state.current_server_is_home = (state.current_set % 2 == 1)
		state.home_timeouts_used = 0
		state.away_timeouts_used = 0
