class_name TournamentEngine
extends RefCounted

var _sim: MatchSimulator = MatchSimulator.new()

func start_tournament(tournament_id: String) -> Dictionary:
	var schedule := DataLoader.get_tournament_schedule()
	var t_data: Dictionary = {}
	for t in schedule:
		if t.get("tournament_id") == tournament_id:
			t_data = t
			break
	if t_data.is_empty():
		push_error("[TournamentEngine] Unknown tournament_id: %s" % tournament_id)
		return {}

	var bracket := {
		"tournament_id": tournament_id,
		"name": t_data.get("name", "大会"),
		"rounds": t_data.get("rounds", []),
		"best_of_sets": t_data.get("best_of_sets", 3),
		"current_round_index": 0,
		"player_eliminated": false,
		"player_qualified": false,
		# 全国大会は JSON で null（上位大会なし）なので空文字にそろえる
		"qualify_to": t_data.get("qualify_to", "") if t_data.get("qualify_to") != null else "",
		"qualify_rounds": t_data.get("qualify_rounds", 0),
		"match_results": []
	}
	return bracket

func play_round(bracket: Dictionary, opponent: TeamData) -> Dictionary:
	var round_names: Array = bracket.get("rounds", [])
	var round_idx: int = bracket.get("current_round_index", 0)
	var round_name: String = round_names[round_idx] if round_idx < round_names.size() else "決勝"

	var state := MatchState.new()
	state.match_id = "%d_%d" % [Time.get_unix_time_from_system(), randi()]
	state.home_team_id = GameState.player_team.school_id
	state.away_team_id = opponent.school_id
	state.is_player_team_home = true
	state.best_of_sets = bracket.get("best_of_sets", 3)
	# 全国大会（5セットマッチ）も、決勝以外は2セット先取（3セットマッチ）で行う
	if state.best_of_sets >= 5 and round_idx < round_names.size() - 1:
		state.best_of_sets = 3
	state.current_server_is_home = true
	state.tournament_id = bracket.get("tournament_id", "")
	state.tournament_round = round_name

	GameState.active_match = state
	GameState.active_match_opponent = opponent

	var result := {
		"round": round_name,
		"round_index": round_idx,
		"opponent_name": opponent.team_name,
		"match_state": state
	}
	return result

func record_round_result(bracket: Dictionary, won: bool) -> void:
	var round_idx: int = bracket.get("current_round_index", 0)
	var round_names: Array = bracket.get("rounds", [])
	var round_name: String = round_names[round_idx] if round_idx < round_names.size() else "決勝"

	bracket["match_results"].append({
		"round": round_name,
		"won": won
	})

	if not won:
		bracket["player_eliminated"] = true
		return

	bracket["current_round_index"] = round_idx + 1

	var qualify_rounds: int = bracket.get("qualify_rounds", 0)
	var total_rounds: int = round_names.size()
	var rounds_won: int = bracket["current_round_index"]

	if qualify_rounds > 0 and rounds_won >= qualify_rounds:
		bracket["player_qualified"] = true

	if rounds_won >= total_rounds:
		bracket["player_eliminated"] = false
		bracket["player_qualified"] = true

func is_bracket_complete(bracket: Dictionary) -> bool:
	var rounds: Array = bracket.get("rounds", [])
	var won_all: bool = bracket.get("current_round_index", 0) >= rounds.size()
	return bracket.get("player_eliminated", false) or won_all

# 大会・回戦ごとの相手の能力ベース（Web版の OPPONENT_STRENGTH を回戦数に合わせて拡張）
const OPPONENT_STRENGTH := {
	"interhi_prefectural": [30, 38, 46],
	"qualifier": [36, 45, 54],
	# 全国大会：施設・スタッフをそろえれば決勝までは安定、決勝は工夫しないと勝ち切れない
	"interhi_nationals": [50, 56, 68],
	"nationals": [60, 66, 78],
}

func generate_tournament_opponent(tournament_id: String, round_index: int) -> TeamData:
	var table: Array = OPPONENT_STRENGTH.get(tournament_id, [35, 45, 55])
	var base: int = table[mini(round_index, table.size() - 1)]
	return GameState.make_opponent(GameState.random_rival_name(), base + randi_range(-3, 3))
